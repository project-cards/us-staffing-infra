"""Nightly stop and manual start of the dev environment.

Event: {"action": "stop" | "start", "dry_run": true | false (optional, default false)}
A dry run only reads the current state, so it checks the read permissions and changes nothing.
"""
import os

import boto3

CLUSTER = os.environ["CLUSTER"]
NODEGROUP = os.environ["NODEGROUP"]
DB_ID = os.environ["DB_ID"]
MACHINES = [m for m in os.environ["MACHINE_NAMES"].split(",") if m]

eks = boto3.client("eks")
rds = boto3.client("rds")
ec2 = boto3.client("ec2")


def machines(states):
    resp = ec2.describe_instances(Filters=[
        {"Name": "tag:Name", "Values": MACHINES},
        {"Name": "instance-state-name", "Values": states},
    ])
    return [i["InstanceId"] for r in resp["Reservations"] for i in r["Instances"]]


def set_nodes(min_size, max_size, desired):
    eks.update_nodegroup_config(
        clusterName=CLUSTER,
        nodegroupName=NODEGROUP,
        scalingConfig={"minSize": min_size, "maxSize": max_size, "desiredSize": desired},
    )


def handler(event, context):
    event = event or {}
    action = event.get("action")
    dry_run = bool(event.get("dry_run", False))
    if action not in ("stop", "start"):
        raise ValueError('action must be "stop" or "start"')
    log = []

    if action == "stop":
        nodes = eks.describe_nodegroup(clusterName=CLUSTER, nodegroupName=NODEGROUP)["nodegroup"]["scalingConfig"]
        log.append(f"nodes now: {nodes}")
        if dry_run:
            log.append("dry run: would scale nodes to 0")
        else:
            set_nodes(0, 4, 0)
            log.append("nodes scaled to 0")

        status = rds.describe_db_instances(DBInstanceIdentifier=DB_ID)["DBInstances"][0]["DBInstanceStatus"]
        log.append(f"database: {status}")
        if status == "available" and not dry_run:
            rds.stop_db_instance(DBInstanceIdentifier=DB_ID)
            log.append("database stop requested")

        running = machines(["running"])
        log.append(f"machines running: {len(running)}")
        if running and not dry_run:
            ec2.stop_instances(InstanceIds=running)
            log.append("machines stop requested")

    else:
        stopped = machines(["stopped"])
        log.append(f"machines stopped: {len(stopped)}")
        if stopped and not dry_run:
            ec2.start_instances(InstanceIds=stopped)
            log.append("machines start requested")

        status = rds.describe_db_instances(DBInstanceIdentifier=DB_ID)["DBInstances"][0]["DBInstanceStatus"]
        log.append(f"database: {status}")
        if status == "stopped" and not dry_run:
            rds.start_db_instance(DBInstanceIdentifier=DB_ID)
            log.append("database start requested (takes several minutes)")

        if dry_run:
            log.append("dry run: would scale nodes to min 2, desired 3")
        else:
            set_nodes(2, 4, 3)
            log.append("nodes scaled to min 2, desired 3")

    return {"action": action, "dry_run": dry_run, "log": log}
