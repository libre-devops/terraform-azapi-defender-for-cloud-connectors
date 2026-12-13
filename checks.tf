# Configurations that deploy cleanly and then do less than they look like they do. A check block
# warns at plan and apply; it never stops the run.

check "aws_and_gcp_connectors_include_foundational_cspm" {
  assert {
    condition = alltrue(concat(
      [for c in values(var.aws_connectors) : c.offerings.cspm_monitor != null],
      [for c in values(var.gcp_connectors) : c.offerings.cspm_monitor != null],
    ))
    error_message = "An AWS or GCP connector has no cspm_monitor offering. Foundational CSPM is free and the portal always enables it; without it the connector produces no posture recommendations for that account or project."
  }
}

check "devops_top_level_inventory_is_used" {
  assert {
    condition = alltrue([
      for c in values(var.devops_connectors) : try(c.configuration.auto_discovery, null) != true || length(try(c.configuration.top_level_inventory, [])) == 0
    ])
    error_message = "A DevOps connector sets top_level_inventory with auto_discovery on. The API ignores the inventory list when auto discovery is enabled."
  }
}

check "devops_agentless_inventory_is_used" {
  assert {
    condition = alltrue([
      for c in values(var.devops_connectors) : try(c.configuration.agentless.auto_discovery, null) != true || length(try(c.configuration.agentless.inventory, [])) == 0
    ])
    error_message = "A DevOps connector sets an agentless inventory list with agentless auto_discovery on. The API ignores the list when agentless auto discovery is enabled."
  }
}

check "github_connector_names_fit_the_portal" {
  assert {
    condition     = alltrue([for name, c in var.devops_connectors : c.environment != "Github" || length(name) <= 20])
    error_message = "A GitHub connector name is longer than 20 characters, the limit the portal sets for GitHub connectors. Microsoft does not say whether the API enforces it too."
  }
}

check "pull_request_annotations_use_supported_categories" {
  assert {
    condition     = alltrue([for item in values(local.ado_inventory) : alltrue([for category in keys(item.annotations.categories) : category == "IaC"])])
    error_message = "Pull request annotations are configured for a category other than IaC. Microsoft's documentation says only IaC is supported today, so the others may not annotate anything."
  }
}

check "devops_configurations_exist" {
  assert {
    condition     = alltrue([for r in values(data.azapi_resource.devops_configuration) : r.exists])
    error_message = "A connector with configuration.management = \"update\" has no DevOps configuration to update, so the PATCH will fail. Authorise the connector in the portal first, or use management = \"create\" with a code."
  }
}

check "devops_configurations_provisioned" {
  assert {
    condition = alltrue(concat(
      [for r in values(azapi_resource.devops_configuration) : try(r.output.provisioning_state, "Succeeded") != "Failed"],
      [for r in values(data.azapi_resource.devops_configuration) : try(r.output.provisioning_state, "Succeeded") != "Failed"],
    ))
    error_message = "A DevOps configuration reports provisioningState Failed. The devops_configurations output carries the service's status message; an expired or reused OAuth code is a common cause, fixed by authorising again in the portal."
  }
}
