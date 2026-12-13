terraform {
  # 1.11 for the write-only sensitive_body that sends a DevOps OAuth code without storing it in state
  # or plan. Terraform 1.10 and older refuse to validate any configuration that sets a write-only
  # argument, even a resource with no instances, so this is the floor for every caller.
  required_version = ">= 1.11.0, < 2.0.0"

  required_providers {
    # 2.14.0 is the first release whose embedded schema has securityConnectors 2026-08-01-preview, the
    # default connector_api_version. It also brings what the module relies on from earlier releases:
    # sensitive_body_version and ignore_null_property (2.5.0), the retry fix (2.6.1), ignore_not_found
    # on the azapi_resource data source (2.7.0) and list_unique_id_property (2.9.0).
    azapi = {
      source  = "Azure/azapi"
      version = ">= 2.14.0, < 3.0.0"
    }
  }
}
