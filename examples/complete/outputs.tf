output "azure_devops_inventory_ids" {
  description = "Resource ids of the Azure DevOps organisations whose pull request annotation settings are managed."
  value       = module.connectors.azure_devops_inventory_ids
}

output "connector_ids" {
  description = "Resource ids of the security connectors."
  value       = module.connectors.connector_ids
}

output "connectors" {
  description = "Each connector's environment, hierarchy identifier and offering types: the paid plans are the thing to review."
  value       = module.connectors.connectors
}

output "devops_configurations" {
  description = "The Azure DevOps connector's configuration and its provisioning state, once authorised."
  value       = module.connectors.devops_configurations
}

output "gcp_workload_identity_pool_ids" {
  description = "The workload identity pool id the service reports for the GCP connector."
  value       = module.connectors.gcp_workload_identity_pool_ids
}
