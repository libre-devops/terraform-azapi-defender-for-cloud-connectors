policytest {
  targets = ["azapi_defender_for_cloud_connectors.policy.hcl"]
}

locals {
  connector = "Microsoft.Security/securityConnectors@2026-08-01-preview"
  devops    = "Microsoft.Security/securityConnectors/devops@2025-03-01"
  role      = "arn:aws:iam::000000000000:role/example"
}

# What the module builds for an AWS account with foundational CSPM alone.
resource "azapi_resource" "aws_foundational_cspm" {
  attrs = {
    type = local.connector
    body = {
      properties = {
        environmentName     = "AWS"
        hierarchyIdentifier = "000000000000"
        environmentData     = { environmentType = "AwsAccount" }
        offerings = [
          { offeringType = "CspmMonitorAws", nativeCloudConnection = { cloudRoleArn = local.role } },
        ]
      }
    }
  }
}

# What the module builds for a DevOps platform.
resource "azapi_resource" "azure_devops" {
  attrs = {
    type = local.connector
    body = {
      properties = {
        environmentName = "AzureDevOps"
        environmentData = { environmentType = "AzureDevOpsScope" }
        offerings       = [{ offeringType = "CspmMonitorAzureDevOps" }]
      }
    }
  }
}

resource "azapi_resource" "no_foundational_cspm" {
  expect_failure = true
  attrs = {
    type = local.connector
    body = {
      properties = {
        environmentName = "AWS"
        offerings       = [{ offeringType = "DefenderForServersAws", defenderForServers = { cloudRoleArn = local.role } }]
      }
    }
  }
}

resource "azapi_resource" "no_offerings" {
  expect_failure = true
  attrs = {
    type = local.connector
    body = { properties = { environmentName = "AWS" } }
  }
}

resource "azapi_resource" "offerings_null" {
  expect_failure = true
  attrs = {
    type = local.connector
    body = { properties = { environmentName = "AWS", offerings = null } }
  }
}

# Azure takes the type in any case, and so does the policy.
resource "azapi_resource" "connector_type_in_lower_case" {
  expect_failure = true
  attrs = {
    type = "microsoft.security/securityconnectors@2024-08-01-preview"
    body = { properties = { environmentName = "GCP", offerings = [] } }
  }
}

resource "azapi_resource" "servers_scanned_by_defender" {
  attrs = {
    type = local.connector
    body = {
      properties = {
        environmentName = "AWS"
        offerings = [
          { offeringType = "CspmMonitorAws" },
          { offeringType = "DefenderForServersAws", vaAutoProvisioning = { enabled = true, configuration = { type = "TVM" } } },
        ]
      }
    }
  }
}

# With provisioning off, the type does nothing.
resource "azapi_resource" "server_scanning_not_provisioned" {
  attrs = {
    type = local.connector
    body = {
      properties = {
        environmentName = "AWS"
        offerings = [
          { offeringType = "CspmMonitorAws" },
          { offeringType = "DefenderForServersAws", vaAutoProvisioning = { enabled = false, configuration = { type = "Qualys" } } },
        ]
      }
    }
  }
}

resource "azapi_resource" "servers_scanned_by_qualys" {
  expect_failure = true
  attrs = {
    type = local.connector
    body = {
      properties = {
        environmentName = "GCP"
        offerings = [
          { offeringType = "CspmMonitorGcp" },
          { offeringType = "DefenderForServersGcp", vaAutoProvisioning = { enabled = true, configuration = { type = "Qualys" } } },
        ]
      }
    }
  }
}

resource "azapi_resource" "server_scanner_not_named" {
  expect_failure = true
  attrs = {
    type = local.connector
    body = {
      properties = {
        environmentName = "AWS"
        offerings = [
          { offeringType = "CspmMonitorAws" },
          { offeringType = "DefenderForServersAws", vaAutoProvisioning = { enabled = true } },
        ]
      }
    }
  }
}

# The module sends the code in sensitive_body, so it is not in body.
resource "azapi_resource" "devops_configuration" {
  attrs = {
    type = local.devops
    body = { properties = { autoDiscovery = "Enabled" } }
  }
}

resource "azapi_resource" "devops_code_in_body" {
  expect_failure = true
  attrs = {
    type = local.devops
    body = { properties = { autoDiscovery = "Enabled", authorization = { code = "example" } } }
  }
}

# Other azapi resources are left alone.
resource "azapi_resource" "something_else" {
  attrs = {
    type = "Microsoft.Security/pricings@2024-01-01"
    body = {
      properties = {
        offerings     = [{ offeringType = "DefenderForServersAws", vaAutoProvisioning = { enabled = true, configuration = { type = "Qualys" } } }]
        authorization = { code = "example" }
      }
    }
  }
}
