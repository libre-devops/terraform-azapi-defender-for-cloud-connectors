# Test helper, not part of the module. azapi_resource_action does not check its body against azapi's
# embedded schema, so tests/schema_proof.tftest.hcl plans the PATCH bodies the module builds (each
# asserted exactly in tests/devops.tftest.hcl) as azapi_resource bodies here, which azapi does check.

terraform {
  required_providers {
    azapi = {
      source = "Azure/azapi"
    }
  }
}

variable "connector_id" {
  type = string
}

variable "devops_api_version" {
  type = string
}

variable "configuration_body" {
  type = any
}

variable "org_body" {
  type = any
}

variable "project_body" {
  type = any
}

variable "repo_body" {
  type = any
}

resource "azapi_resource" "configuration" {
  type      = "Microsoft.Security/securityConnectors/devops@${var.devops_api_version}"
  name      = "default"
  parent_id = var.connector_id
  body      = var.configuration_body
}

resource "azapi_resource" "org" {
  type      = "Microsoft.Security/securityConnectors/devops/azureDevOpsOrgs@${var.devops_api_version}"
  name      = "contoso"
  parent_id = "${var.connector_id}/devops/default"
  body      = var.org_body
}

resource "azapi_resource" "project" {
  type      = "Microsoft.Security/securityConnectors/devops/azureDevOpsOrgs/projects@${var.devops_api_version}"
  name      = "platform"
  parent_id = "${var.connector_id}/devops/default/azureDevOpsOrgs/contoso"
  body      = var.project_body
}

resource "azapi_resource" "repo" {
  type      = "Microsoft.Security/securityConnectors/devops/azureDevOpsOrgs/projects/repos@${var.devops_api_version}"
  name      = "infra"
  parent_id = "${var.connector_id}/devops/default/azureDevOpsOrgs/contoso/projects/platform"
  body      = var.repo_body
}
