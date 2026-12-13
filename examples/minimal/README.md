<!--
  Header for the minimal example README. Edit this file, then run `just docs`
  (or ./Sort-LdoTerraform.ps1 -IncludeExamples) to regenerate the section between the markers.
  The example's main.tf is embedded into the README automatically (see .terraform-docs.yml).
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="200">
    </picture>
  </a>
</div>


# Minimal example

One AWS account connector with foundational CSPM, the free plan, in its own resource group in North
Europe. The providers sign in as a managed identity.

The IAM role it names, `CspmMonitorAws`, must exist in the AWS account first: create it with the
CloudFormation template the portal generates for foundational CSPM. The default account id,
`123456789012`, is AWS's documentation value; replace it with your own.

Applying it creates a real connector. Foundational CSPM is free, but `just e2e minimal` applies then
always destroys, and needs `DEFENDER_ACCEPT_BILLING=yes` like every apply in this repository.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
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
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11.0, < 2.0.0 |
| <a name="requirement_azapi"></a> [azapi](#requirement\_azapi) | >= 2.14.0, < 3.0.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 5.0.0, < 6.0.0 |

## Providers

No providers.

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_connectors"></a> [connectors](#module\_connectors) | ../../ | n/a |
| <a name="module_rg"></a> [rg](#module\_rg) | libre-devops/rg/azurerm | ~> 5.0 |
| <a name="module_tags"></a> [tags](#module\_tags) | libre-devops/tags/azurerm | ~> 4.0 |

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_aws_account_id"></a> [aws\_account\_id](#input\_aws\_account\_id) | The AWS account to connect. The default, 123456789012, is AWS's documentation account id: replace it with your own. | `string` | `"123456789012"` | no |
| <a name="input_deployed_branch"></a> [deployed\_branch](#input\_deployed\_branch) | Git branch the deployment came from, for the DeployedBranch tag. | `string` | `""` | no |
| <a name="input_deployed_repo"></a> [deployed\_repo](#input\_deployed\_repo) | Repository URL the deployment came from, for the DeployedRepo tag. | `string` | `""` | no |
| <a name="input_loc"></a> [loc](#input\_loc) | Outfix: short Azure region code used in resource names. | `string` | `"eun"` | no |
| <a name="input_managed_identity_client_id"></a> [managed\_identity\_client\_id](#input\_managed\_identity\_client\_id) | Client id of the user-assigned managed identity Terraform signs in as. Null for a system-assigned identity. | `string` | `null` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | Map of short region codes to Azure region slugs. | `map(string)` | <pre>{<br/>  "eun": "northeurope",<br/>  "euw": "westeurope",<br/>  "sdc": "swedencentral",<br/>  "uks": "uksouth"<br/>}</pre> | no |
| <a name="input_short"></a> [short](#input\_short) | Infix: short product code used in resource names. | `string` | `"ldo"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_connector_ids"></a> [connector\_ids](#output\_connector\_ids) | Resource ids of the security connectors. |
| <a name="output_connectors"></a> [connectors](#output\_connectors) | Each connector's environment, hierarchy identifier and offering types. |
<!-- END_TF_DOCS -->
