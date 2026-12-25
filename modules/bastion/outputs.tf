# ----------------------------------------------------------------------------
# outputs.tf (module: bastion)
# ----------------------------------------------------------------------------

output "instance_id" {
  description = "The bastion's instance ID, used to open a Session Manager tunnel."
  value       = aws_instance.bastion.id
}
