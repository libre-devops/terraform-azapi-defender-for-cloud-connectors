variable "aws_account_id" {
  description = "The AWS account to connect. The default, 123456789012, is AWS's documentation account id: replace it with your own. The role names under it are the ones the example assumes; copy the real ARNs from the CloudFormation stack Microsoft's template created."
  type        = string
  default     = "123456789012"
}

variable "aws_regions" {
  description = "AWS regions to scan. Empty scans every region."
  type        = list(string)
  default     = ["eu-west-2"]
}

variable "azure_devops_authorised" {
  description = "Whether the Azure DevOps connector has been authorised in the portal. Leave false for the first apply, authorise the connector, then set true to manage its configuration and pull request annotations."
  type        = bool
  default     = false
}

variable "azure_devops_org" {
  description = "Azure DevOps organisation whose pull request annotation settings to manage. It must have been discovered by the connector first, which Microsoft says can take up to eight hours. The default is a documentation name."
  type        = string
  default     = "contoso"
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

variable "gcp_project_id" {
  description = "Id of the GCP project to connect. The default is a documentation value: replace it with your own."
  type        = string
  default     = "example-project"
}

variable "gcp_project_number" {
  description = "Number of the GCP project to connect. The default is a documentation value: replace it with your own."
  type        = string
  default     = "123456789012"
}

variable "loc" {
  description = "Outfix: short Azure region code used in resource names. DevOps connectors are offered in a short list of regions, which North Europe is in."
  type        = string
  default     = "eun"
}

variable "managed_identity_client_id" {
  description = "Client id of the user-assigned managed identity Terraform signs in as. Null for a system-assigned identity."
  type        = string
  default     = null
}

variable "regions" {
  description = "Map of short region codes to Azure region slugs, limited to regions DevOps connectors run in."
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
