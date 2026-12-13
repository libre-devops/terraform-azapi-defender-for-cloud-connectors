# The DevOps PATCH bodies against azapi's embedded schema. azapi_resource_action sends a body without
# checking it, so this plans the same bodies tests/devops.tftest.hcl asserts the module builds, as
# azapi_resource bodies in a helper module, and azapi validates them. If a body changes there, change
# it here too.
#
# Needs Terraform 1.11.4 or later to run: 1.11.0's mock provider mishandles write-only arguments.

mock_provider "azapi" {
  override_during = plan
}

run "devops_patch_bodies_match_the_embedded_schema" {
  command = plan

  module {
    source = "./tests/schema_proof"
  }

  variables {
    connector_id       = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001/providers/Microsoft.Security/securityConnectors/mock"
    devops_api_version = "2025-03-01"

    # update_mode_changes_the_portal_authorised_configuration
    configuration_body = {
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
    }

    # azure_devops_inventory_gets_pull_request_annotation_settings
    org_body = {
      properties = { actionableRemediation = { state = "Enabled", categoryConfigurations = [{ category = "IaC", minimumSeverityLevel = "Medium" }] } }
    }
    project_body = {
      properties = {
        actionableRemediation = {
          state                  = "Enabled"
          categoryConfigurations = [{ category = "IaC", minimumSeverityLevel = "High" }]
          branchConfiguration    = { branchNames = ["main"], annotateDefaultBranch = "Enabled" }
        }
      }
    }
    repo_body = {
      properties = { actionableRemediation = { state = "Enabled", inheritFromParentState = "Enabled" } }
    }
  }

  assert {
    condition     = azapi_resource.repo.type == "Microsoft.Security/securityConnectors/devops/azureDevOpsOrgs/projects/repos@2025-03-01"
    error_message = "The helper plans the bodies against the devops api-version the module defaults to."
  }
}
