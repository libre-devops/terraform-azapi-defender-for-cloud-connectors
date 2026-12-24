# What Defender for Cloud connectors to AWS, GCP and DevOps platforms need. In an HCP Terraform or Terraform
# Enterprise policy set they check every Microsoft.Security/securityConnectors and every
# Microsoft.Security/securityConnectors/devops written with azapi_resource, whichever module or resource
# block it comes from.
policy {
  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = ">= 2.14.0, < 3.0.0"
    }
  }
}

resource_policy "azapi_resource" "security_connector_has_foundational_cspm" {
  enforcement_level = "advisory"

  # Azure compares resource types without case.
  filter = core::startswith(core::lower(attrs.type), "microsoft.security/securityconnectors@")

  locals {
    # Only the types go into try. The role of a new offering may not be known in the plan, and with the
    # whole list in try nothing would be.
    offering_types = core::try(attrs.body.properties.offerings[*].offeringType, [])
  }

  enforce {
    condition     = core::anytrue([for type in local.offering_types : core::startswith(type, "CspmMonitor")])
    error_message = "Add the CspmMonitor offering for the environment, such as CspmMonitorAws, so that the connector gives security recommendations for what it covers. Foundational CSPM is free."
  }
}

resource_policy "azapi_resource" "security_connector_servers_use_defender_scanner" {
  enforcement_level = "advisory"

  # A connector without offerings has no servers to scan.
  filter = core::startswith(core::lower(attrs.type), "microsoft.security/securityconnectors@") && core::try(core::length(attrs.body.properties.offerings), 0) > 0

  enforce {
    condition = core::alltrue([
      for offering in attrs.body.properties.offerings : core::try(offering.vaAutoProvisioning.configuration.type, null) == "TVM"
      if core::try(offering.vaAutoProvisioning.enabled, false) == true
    ])
    error_message = "Set configuration.type to TVM in vaAutoProvisioning (type in vulnerability_assessment_auto_provisioning in the Libre DevOps module), so that servers are scanned by Defender Vulnerability Management. The built-in Qualys scanner has been retired."
  }
}

resource_policy "azapi_resource" "devops_connector_code_not_in_body" {
  enforcement_level = "advisory"

  filter = core::startswith(core::lower(attrs.type), "microsoft.security/securityconnectors/devops@")

  enforce {
    condition     = core::try(attrs.body.properties.authorization.code, null) == null
    error_message = "Move properties.authorization.code from body to sensitive_body, so that the OAuth code is not kept in the state."
  }
}
