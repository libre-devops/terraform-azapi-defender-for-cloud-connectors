# Minimal call: one AWS account with foundational CSPM, the free plan, in its own resource group.
# The IAM role must exist in the AWS account first: Microsoft's portal generates the CloudFormation
# template that creates it (see the module README).
locals {
  location = lookup(var.regions, var.loc, "northeurope")
  rg_name  = "rg-${var.short}-${var.loc}-${terraform.workspace}-001"
  aws_name = "sc-aws-${var.short}-${var.loc}-${terraform.workspace}-001"
}

module "tags" {
  source  = "libre-devops/tags/azurerm"
  version = "~> 4.0"

  cost_centre     = "1888/67"
  owner           = "security@example.com"
  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo
}

module "rg" {
  source  = "libre-devops/rg/azurerm"
  version = "~> 5.0"

  resource_groups = [{ name = local.rg_name, location = local.location, tags = module.tags.tags }]
}

module "connectors" {
  source = "../../"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  aws_connectors = {
    (local.aws_name) = {
      account_id = var.aws_account_id
      offerings = {
        cspm_monitor = { cloud_role_arn = "arn:aws:iam::${var.aws_account_id}:role/CspmMonitorAws" }
      }
    }
  }
}
