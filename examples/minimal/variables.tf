variable "aws_account_id" {
  description = "The AWS account to connect. The default, 123456789012, is AWS's documentation account id: replace it with your own."
  type        = string
  default     = "123456789012"
}

# Forwarded into the tags module for the DeployedBranch / DeployedRepo tags. Empty when run locally.
variable "deployed_branch" {
  description = "Git branch the deployment came from, for the DeployedBranch tag."
  type        = string
  default     = ""
}

variable "deployed_repo" {
  description = "Repository URL the deployment came from, for the DeployedRepo tag."
  type        = string
  default     = ""
}

variable "loc" {
  description = "Outfix: short Azure region code used in resource names."
  type        = string
  default     = "eun"
}

variable "managed_identity_client_id" {
  description = "Client id of the user-assigned managed identity Terraform signs in as. Null for a system-assigned identity."
  type        = string
  default     = null
}

variable "regions" {
  description = "Map of short region codes to Azure region slugs."
  type        = map(string)
  default = {
    eun = "northeurope"
    euw = "westeurope"
    uks = "uksouth"
    sdc = "swedencentral"
  }
}

variable "short" {
  description = "Infix: short product code used in resource names."
  type        = string
  default     = "ldo"
}
