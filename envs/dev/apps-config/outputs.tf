# ----------------------------------------------------------------------------
# outputs.tf (dev / apps-config)
# ----------------------------------------------------------------------------

output "namespace" {
  value = module.apps_config.namespace
}

output "role_arns" {
  value = module.apps_config.role_arns
}
