output "connector_ids" {
  description = "Resource ids of the security connectors."
  value       = module.connectors.connector_ids
}

output "connectors" {
  description = "Each connector's environment, hierarchy identifier and offering types."
  value       = module.connectors.connectors
}
