# Test helper, not part of the module: a root module that passes the OAuth code from its own ephemeral
# variable, as a caller using an ephemeral Key Vault secret or an ephemeral variable would. Used by
# tests/devops.tftest.hcl. Terraform rejects an ephemeral value for a module input that is not
# declared ephemeral, so planning this proves devops_authorization_codes accepts one.

terraform {
  required_providers {
    azapi = {
      source = "Azure/azapi"
    }
  }
}

variable "authorization_code" {
  type      = string
  sensitive = true
  ephemeral = true
}

module "connectors" {
  source = "../.."

  resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001"
  location          = "northeurope"

  devops_connectors = {
    ado-ldo-009 = {
      environment   = "AzureDevOps"
      configuration = { management = "create", auto_discovery = true }
    }
  }

  devops_authorization_codes = { ado-ldo-009 = var.authorization_code }
}

output "devops_configuration_management" {
  value = module.connectors.devops_configurations["ado-ldo-009"].management
}
