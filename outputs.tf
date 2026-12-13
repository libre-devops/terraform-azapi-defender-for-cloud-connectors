output "azure_devops_inventory_ids" {
  description = "Resource ids of the Azure DevOps organisations, projects and repositories whose pull request annotation settings the module manages, keyed by connector/organisation[/project[/repository]]."
  value       = { for k, r in azapi_resource_action.azure_devops_inventory : k => r.resource_id }
}

output "connector_ids" {
  description = "Resource ids of the security connectors, keyed by connector name."
  value       = { for k, c in azapi_resource.connector : k => c.id }
}

output "connectors" {
  description = "Each connector's id, environment, hierarchy identifier, location, tags and the offering types it was sent, keyed by connector name: the set of paid plans is the thing worth reviewing in a pull request."
  value = {
    for k, c in local.connectors : k => {
      id                   = azapi_resource.connector[k].id
      environment          = c.environment
      hierarchy_identifier = c.hierarchy_identifier
      location             = c.location
      tags                 = c.tags
      offering_types       = [for o in c.offerings : o.offeringType]
    }
  }
}

output "devops_configurations" {
  description = "The DevOps configuration of each connector that has one, keyed by connector name: its resource id, how the module manages it (create or update), whether it exists, and the provisioning state and message the service reports."
  value = merge(
    {
      for k, r in azapi_resource.devops_configuration : k => {
        id                 = r.id
        management         = "create"
        exists             = true
        provisioning_state = try(r.output.provisioning_state, null)
        status_message     = try(r.output.status_message, null)
      }
    },
    {
      for k, r in azapi_resource_action.devops_configuration : k => {
        id                 = r.resource_id
        management         = "update"
        exists             = data.azapi_resource.devops_configuration[k].exists
        provisioning_state = try(data.azapi_resource.devops_configuration[k].output.provisioning_state, null)
        status_message     = try(data.azapi_resource.devops_configuration[k].output.status_message, null)
      }
    },
  )
}

output "gcp_workload_identity_pool_ids" {
  description = "The workload identity pool id the service reports for each GCP connector, keyed by connector name. Microsoft's gcloud onboarding script creates the pool under this id."
  value       = { for k in keys(var.gcp_connectors) : k => try(azapi_resource.connector[k].output.workload_identity_pool_id, null) }
}

output "hierarchy_identifier_trial_end_dates" {
  description = "The end of the free trial the service reports for each connector's hierarchy identifier, keyed by connector name (null when it reports none)."
  value       = { for k, c in azapi_resource.connector : k => try(c.output.hierarchy_identifier_trial_end_date, null) }
}

output "location" {
  description = "The module's default region for the connectors, normalised (each connector's own region is in connectors)."
  value       = local.location
}
