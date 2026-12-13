# Managed identity only, as on an agent running in Azure: no az login and no client secret. Leave
# managed_identity_client_id null for a system-assigned identity.
provider "azurerm" {
  features {}

  # azurerm 5 registers no resource providers by default, and the resource group needs none.
  resource_providers_to_register = []

  storage_use_azuread = true
  use_msi             = true
  use_cli             = false
  client_id           = var.managed_identity_client_id
}

# azapi creates the connectors. Microsoft.Security must already be registered on the subscription,
# which it is wherever Defender for Cloud has been used.
provider "azapi" {
  use_msi   = true
  use_cli   = false
  client_id = var.managed_identity_client_id
}
