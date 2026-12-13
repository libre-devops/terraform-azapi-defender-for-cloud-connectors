# Azure DevOps, GitHub and GitLab connectors, their DevOps configuration and Azure DevOps inventory
# settings, against a mocked azapi provider: no cloud, no credentials, nothing billed. azapi validates
# every body against its embedded schema while these run.
#
# Needs Terraform 1.11.4 or later to run: 1.11.0's mock provider mishandles write-only arguments.

mock_provider "azapi" {
  override_during = plan

  mock_resource "azapi_resource" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001/providers/Microsoft.Security/securityConnectors/mock"
      output = {
        hierarchy_identifier_trial_end_date = null
        workload_identity_pool_id           = null
        provisioning_state                  = "Succeeded"
        status_message                      = "OK"
      }
    }
  }

  mock_data "azapi_resource" {
    defaults = {
      exists = true
      output = {
        provisioning_state = "Succeeded"
        status_message     = "OK"
      }
    }
  }
}

variables {
  resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001"
  location          = "northeurope"
  tags              = { environment = "tst" }
}

run "each_devops_environment_gets_its_own_scope_and_cspm_offering" {
  command = plan

  variables {
    devops_connectors = {
      ado-ldo-001 = { environment = "AzureDevOps" }
      gh-ldo-001  = { environment = "Github" }
      gl-ldo-001  = { environment = "GitLab" }
    }
  }

  assert {
    condition = jsonencode(azapi_resource.connector["ado-ldo-001"].body) == jsonencode({
      properties = {
        environmentName = "AzureDevOps"
        environmentData = { environmentType = "AzureDevOpsScope" }
        offerings       = [{ offeringType = "CspmMonitorAzureDevOps" }]
      }
    })
    error_message = "An Azure DevOps connector sends AzureDevOpsScope and CspmMonitorAzureDevOps, and no hierarchyIdentifier unless set."
  }

  assert {
    condition = jsonencode(azapi_resource.connector["gh-ldo-001"].body.properties) == jsonencode({
      environmentName = "Github"
      environmentData = { environmentType = "GithubScope" }
      offerings       = [{ offeringType = "CspmMonitorGithub" }]
    })
    error_message = "A GitHub connector sends GithubScope and CspmMonitorGithub."
  }

  assert {
    condition = jsonencode(azapi_resource.connector["gl-ldo-001"].body.properties) == jsonencode({
      environmentName = "GitLab"
      environmentData = { environmentType = "GitlabScope" }
      offerings       = [{ offeringType = "CspmMonitorGitLab" }]
    })
    error_message = "A GitLab connector sends GitlabScope and CspmMonitorGitLab, as the API spells them."
  }

  assert {
    condition     = length(azapi_resource.devops_configuration) == 0 && length(azapi_resource_action.devops_configuration) == 0
    error_message = "Without a configuration block the module leaves the DevOps configuration alone."
  }
}

run "update_mode_changes_the_portal_authorised_configuration" {
  command = plan

  variables {
    devops_connectors = {
      gh-ldo-002 = {
        environment = "Github"
        configuration = {
          auto_discovery      = false
          top_level_inventory = ["libre-devops"]
          agentless = {
            auto_discovery      = false
            scanners            = ["checkov", "trivy"]
            inventory_list_type = "Inclusion"
            inventory           = [{ kind = "GitHubOwner", value = "libre-devops" }]
          }
        }
      }
    }
  }

  assert {
    condition     = azapi_resource_action.devops_configuration["gh-ldo-002"].type == "Microsoft.Security/securityConnectors/devops@2025-03-01"
    error_message = "The DevOps configuration uses the devops_api_version default."
  }

  assert {
    condition     = azapi_resource_action.devops_configuration["gh-ldo-002"].method == "PATCH"
    error_message = "update mode PATCHes, so the stored authorisation is never sent back or replaced."
  }

  assert {
    condition     = azapi_resource_action.devops_configuration["gh-ldo-002"].resource_id == "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001/providers/Microsoft.Security/securityConnectors/mock/devops/default"
    error_message = "update mode targets the connector's devops/default."
  }

  assert {
    condition = jsonencode(azapi_resource_action.devops_configuration["gh-ldo-002"].body) == jsonencode({
      properties = {
        autoDiscovery         = "Disabled"
        topLevelInventoryList = ["libre-devops"]
        agentlessConfiguration = {
          agentlessEnabled       = "Enabled"
          agentlessAutoDiscovery = "Disabled"
          scanners               = ["checkov", "trivy"]
          inventoryListType      = "Inclusion"
          inventoryList          = [{ inventoryKind = "GitHubOwner", value = "libre-devops" }]
        }
      }
    })
    error_message = "The configuration body uses the API's names and Enabled/Disabled strings."
  }

  assert {
    condition     = length(azapi_resource.devops_configuration) == 0
    error_message = "update mode creates nothing."
  }

  assert {
    condition     = output.devops_configurations["gh-ldo-002"].management == "update" && output.devops_configurations["gh-ldo-002"].provisioning_state == "Succeeded"
    error_message = "The devops_configurations output reports the mode and the provisioning state."
  }
}

run "create_mode_creates_the_configuration_with_a_write_only_code" {
  command = plan

  variables {
    devops_connectors = {
      ado-ldo-002 = {
        environment   = "AzureDevOps"
        configuration = { management = "create", auto_discovery = true }
      }
    }
    devops_authorization_codes = {
      ado-ldo-002 = "00000000000000000000"
    }
  }

  assert {
    condition     = azapi_resource.devops_configuration["ado-ldo-002"].name == "default" && azapi_resource.devops_configuration["ado-ldo-002"].parent_id == azapi_resource.connector["ado-ldo-002"].id
    error_message = "create mode creates devops/default under the connector."
  }

  assert {
    condition     = jsonencode(azapi_resource.devops_configuration["ado-ldo-002"].body) == jsonencode({ properties = { autoDiscovery = "Enabled" } })
    error_message = "The code is not in the body, which is stored in state."
  }

  assert {
    condition     = azapi_resource.devops_configuration["ado-ldo-002"].sensitive_body_version == tomap({ "properties.authorization.code" = "1" })
    error_message = "The code is versioned, so it is sent on create and only again when its version changes."
  }

  assert {
    condition     = length(azapi_resource_action.devops_configuration) == 0
    error_message = "create mode does not also update."
  }

  assert {
    condition     = azapi_resource.devops_configuration["ado-ldo-002"].list_unique_id_property == tomap({ "properties.agentlessConfiguration.inventoryList" = "inventoryKind, value" })
    error_message = "Agentless inventory entries are matched by kind and value, not position."
  }
}

run "create_mode_resends_the_code_when_its_version_changes" {
  command = plan

  variables {
    devops_connectors = {
      ado-ldo-008 = {
        environment   = "AzureDevOps"
        configuration = { management = "create", auto_discovery = false, top_level_inventory = ["contoso"] }
      }
    }
    devops_authorization_codes         = { ado-ldo-008 = "11111111111111111111" }
    devops_authorization_code_versions = { ado-ldo-008 = "2" }
  }

  assert {
    condition     = azapi_resource.devops_configuration["ado-ldo-008"].sensitive_body_version == tomap({ "properties.authorization.code" = "2" })
    error_message = "devops_authorization_code_versions sets the version that decides when the code is sent again."
  }
}

# The code from an ephemeral source: a root module whose own variable is ephemeral = true passes it
# to the module, as a caller with an ephemeral Key Vault secret or ephemeral variable would. Terraform
# refuses this unless the module's input is ephemeral too, so the plan succeeding is the proof.
run "create_mode_accepts_a_code_from_an_ephemeral_source" {
  command = plan

  module {
    source = "./tests/ephemeral_caller"
  }

  variables {
    authorization_code = "22222222222222222222"
  }

  assert {
    condition     = output.devops_configuration_management == "create"
    error_message = "The module plans a created configuration with a code that came from an ephemeral variable."
  }
}

run "azure_devops_inventory_gets_pull_request_annotation_settings" {
  command = plan

  variables {
    devops_connectors = {
      ado-ldo-003 = {
        environment = "AzureDevOps"
        azure_devops_orgs = {
          contoso = {
            pull_request_annotations = { categories = { IaC = "Medium" } }
            projects = {
              platform = {
                pull_request_annotations = {
                  categories              = { IaC = "High" }
                  branch_names            = ["main"]
                  annotate_default_branch = true
                }
                repos = {
                  infra = { pull_request_annotations = { inherit_from_parent = true } }
                }
              }
              website = {}
            }
          }
        }
      }
    }
  }

  assert {
    condition     = toset(keys(azapi_resource_action.azure_devops_inventory)) == toset(["ado-ldo-003/contoso", "ado-ldo-003/contoso/platform", "ado-ldo-003/contoso/platform/infra"])
    error_message = "Organisations, projects and repositories with settings are managed; a project without settings is not."
  }

  assert {
    condition     = alltrue([for r in values(azapi_resource_action.azure_devops_inventory) : r.method == "PATCH"])
    error_message = "Inventory settings are PATCHed, as Microsoft's examples do."
  }

  assert {
    condition     = azapi_resource_action.azure_devops_inventory["ado-ldo-003/contoso/platform/infra"].type == "Microsoft.Security/securityConnectors/devops/azureDevOpsOrgs/projects/repos@2025-03-01"
    error_message = "A repository uses the repos resource type."
  }

  assert {
    condition     = azapi_resource_action.azure_devops_inventory["ado-ldo-003/contoso/platform"].resource_id == "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001/providers/Microsoft.Security/securityConnectors/mock/devops/default/azureDevOpsOrgs/contoso/projects/platform"
    error_message = "A project is addressed under its organisation."
  }

  assert {
    condition = jsonencode(azapi_resource_action.azure_devops_inventory["ado-ldo-003/contoso"].body) == jsonencode({
      properties = { actionableRemediation = { state = "Enabled", categoryConfigurations = [{ category = "IaC", minimumSeverityLevel = "Medium" }] } }
    })
    error_message = "An organisation's annotation settings use the API's names."
  }

  assert {
    condition = jsonencode(azapi_resource_action.azure_devops_inventory["ado-ldo-003/contoso/platform"].body.properties.actionableRemediation) == jsonencode({
      state                  = "Enabled"
      categoryConfigurations = [{ category = "IaC", minimumSeverityLevel = "High" }]
      branchConfiguration    = { branchNames = ["main"], annotateDefaultBranch = "Enabled" }
    })
    error_message = "Branch settings are sent when set."
  }

  assert {
    condition     = jsonencode(azapi_resource_action.azure_devops_inventory["ado-ldo-003/contoso/platform/infra"].body.properties.actionableRemediation) == jsonencode({ state = "Enabled", inheritFromParentState = "Enabled" })
    error_message = "A repository can inherit from its project."
  }
}

run "a_devops_connector_can_sit_outside_the_modules_region" {
  command = plan

  variables {
    location = "francecentral"
    devops_connectors = {
      gh-ldo-003 = { environment = "Github", location = "West Europe" }
    }
  }

  assert {
    condition     = azapi_resource.connector["gh-ldo-003"].location == "westeurope"
    error_message = "A DevOps connector's own location is validated and normalised, whatever the module's location."
  }
}

run "devops_api_version_is_a_variable" {
  command = plan

  variables {
    devops_api_version        = "2099-01-01"
    connector_api_version     = "2099-01-01-preview"
    schema_validation_enabled = false
    devops_connectors = {
      ado-ldo-004 = {
        environment       = "AzureDevOps"
        configuration     = { auto_discovery = true }
        azure_devops_orgs = { contoso = { pull_request_annotations = {} } }
      }
    }
  }

  assert {
    condition     = azapi_resource.connector["ado-ldo-004"].type == "Microsoft.Security/securityConnectors@2099-01-01-preview"
    error_message = "connector_api_version is used as given."
  }

  assert {
    condition     = azapi_resource_action.devops_configuration["ado-ldo-004"].type == "Microsoft.Security/securityConnectors/devops@2099-01-01"
    error_message = "devops_api_version is used for the configuration."
  }

  assert {
    condition     = azapi_resource_action.azure_devops_inventory["ado-ldo-004/contoso"].type == "Microsoft.Security/securityConnectors/devops/azureDevOpsOrgs@2099-01-01"
    error_message = "devops_api_version is used for the inventory."
  }

  assert {
    condition     = azapi_resource.connector["ado-ldo-004"].schema_validation_enabled == false
    error_message = "schema_validation_enabled reaches the resources, so an api-version azapi does not know can be used."
  }
}

# --- checks ------------------------------------------------------------------------------------

run "warns_when_the_top_level_inventory_is_ignored" {
  command = plan

  variables {
    devops_connectors = {
      gh-ldo-004 = { environment = "Github", configuration = { auto_discovery = true, top_level_inventory = ["libre-devops"] } }
    }
  }

  expect_failures = [check.devops_top_level_inventory_is_used]
}

run "warns_when_the_agentless_inventory_is_ignored" {
  command = plan

  variables {
    devops_connectors = {
      gh-ldo-005 = {
        environment   = "Github"
        configuration = { agentless = { auto_discovery = true, inventory = [{ kind = "GitHubRepository", value = "libre-devops/ldo-cli" }] } }
      }
    }
  }

  expect_failures = [check.devops_agentless_inventory_is_used]
}

run "warns_when_a_github_name_is_longer_than_the_portal_allows" {
  command = plan

  variables {
    devops_connectors = {
      gh-ldo-libre-devops-organisation = { environment = "Github" }
    }
  }

  expect_failures = [check.github_connector_names_fit_the_portal]
}

run "warns_when_annotations_use_an_unsupported_category" {
  command = plan

  variables {
    devops_connectors = {
      ado-ldo-005 = {
        environment       = "AzureDevOps"
        azure_devops_orgs = { contoso = { pull_request_annotations = { categories = { Secrets = "High" } } } }
      }
    }
  }

  expect_failures = [check.pull_request_annotations_use_supported_categories]
}

run "warns_when_a_devops_configuration_failed" {
  command = plan

  variables {
    devops_connectors = {
      ado-ldo-006 = { environment = "AzureDevOps", configuration = { auto_discovery = true } }
    }
  }

  override_data {
    target = data.azapi_resource.devops_configuration["ado-ldo-006"]
    values = {
      exists = true
      output = { provisioning_state = "Failed", status_message = "Authorization code is invalid or expired." }
    }
  }

  expect_failures = [check.devops_configurations_provisioned]
}

run "warns_when_an_updated_configuration_does_not_exist" {
  command = plan

  variables {
    devops_connectors = {
      ado-ldo-007 = { environment = "AzureDevOps", configuration = { auto_discovery = true } }
    }
  }

  override_data {
    target = data.azapi_resource.devops_configuration["ado-ldo-007"]
    values = {
      exists = false
      output = { provisioning_state = null, status_message = null }
    }
  }

  assert {
    condition     = output.devops_configurations["ado-ldo-007"].exists == false
    error_message = "The devops_configurations output says the configuration is missing."
  }

  expect_failures = [check.devops_configurations_exist]
}
