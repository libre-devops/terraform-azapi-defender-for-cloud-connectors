<!--
  Header for the complete example README. Edit this file, then run `just docs`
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


# Complete example

An AWS account with Defender CSPM and Defender for Servers Plan 2, a GCP project with Defender CSPM,
and an Azure DevOps connector, in their own resource group in North Europe (a region DevOps
connectors are offered in). The providers sign in as a managed identity.

Everything the connectors name must exist on the other side first: the IAM roles from the
CloudFormation template the portal generates for these plans, and the workload identity providers
and service accounts from the portal's gcloud script. The role names, provider ids and service
accounts in `main.tf` are the ones the example assumes; use the values your stack and script
produced. The account id, project and organisation defaults are documentation values.

The Azure DevOps connector is created without a configuration. Authorise it in the portal, wait for
the organisation to be discovered (Microsoft says up to eight hours), then set
`azure_devops_authorised = true` to manage its auto discovery and pull request annotations.

The paid plans bill for every server, database and other resource they cover in the AWS account and
GCP project. `just e2e complete` applies then always destroys, and needs
`DEFENDER_ACCEPT_BILLING=yes`.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
# Complete call: an AWS account with paid Defender plans, a GCP project, and an Azure DevOps
# connector. Every role ARN, workload identity provider and service account must exist on the other
# cloud first: Microsoft's portal generates the CloudFormation template and gcloud script that create
# them for the plans chosen (see the module README). Paid plans bill per resource they cover.
locals {
  location = lookup(var.regions, var.loc, "northeurope")
  rg_name  = "rg-${var.short}-${var.loc}-${terraform.workspace}-001"
  aws_name = "sc-aws-${var.short}-${var.loc}-${terraform.workspace}-001"
  gcp_name = "sc-gcp-${var.short}-${var.loc}-${terraform.workspace}-001"
  ado_name = "sc-ado-${var.short}-${var.loc}-${terraform.workspace}-001"

  aws_role = "arn:aws:iam::${var.aws_account_id}:role"
  gcp_sa   = "iam.gserviceaccount.com"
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
      account_id          = var.aws_account_id
      regions             = var.aws_regions
      scan_interval_hours = 12
      offerings = {
        cspm_monitor = { cloud_role_arn = "${local.aws_role}/CspmMonitorAws" }
        defender_cspm = {
          vm_scanners                = { cloud_role_arn = "${local.aws_role}/DefenderForCloud-AgentlessScanner" }
          data_sensitivity_discovery = { cloud_role_arn = "${local.aws_role}/SensitiveDataDiscovery" }
          ciem = {
            oidc = { cloud_role_arn = "${local.aws_role}/DefenderForCloud-OidcCiem", azure_active_directory_app_name = "mciem-aws-oidc-app" }
          }
        }
        defender_for_servers = {
          cloud_role_arn        = "${local.aws_role}/DefenderForCloud-DefenderForServers"
          sub_plan              = "P2"
          arc_auto_provisioning = { cloud_role_arn = "${local.aws_role}/DefenderForCloud-ArcAutoProvisioning" }
          mde_auto_provisioning = {}
          vm_scanners           = { cloud_role_arn = "${local.aws_role}/DefenderForCloud-AgentlessScanner" }
        }
      }
    }
  }

  gcp_connectors = {
    (local.gcp_name) = {
      project_number = var.gcp_project_number
      project_id     = var.gcp_project_id
      offerings = {
        cspm_monitor = {
          workload_identity_provider_id = "cspm"
          service_account_email_address = "microsoft-defender-cspm@${var.gcp_project_id}.${local.gcp_sa}"
        }
        defender_cspm = {
          vm_scanners = { exclusion_tags = { defender-scan = "false" } }
        }
      }
    }
  }

  devops_connectors = {
    (local.ado_name) = {
      environment = "AzureDevOps"

      # Set azure_devops_authorised = true once the connector has been authorised in the portal. Until
      # then there is no DevOps configuration to change, and these would fail.
      configuration = var.azure_devops_authorised ? { auto_discovery = true } : null
      azure_devops_orgs = var.azure_devops_authorised ? {
        (var.azure_devops_org) = {
          pull_request_annotations = { categories = { IaC = "Medium" }, annotate_default_branch = true }
        }
      } : {}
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
| <a name="input_aws_account_id"></a> [aws\_account\_id](#input\_aws\_account\_id) | The AWS account to connect. The default, 123456789012, is AWS's documentation account id: replace it with your own. The role names under it are the ones the example assumes; copy the real ARNs from the CloudFormation stack Microsoft's template created. | `string` | `"123456789012"` | no |
| <a name="input_aws_regions"></a> [aws\_regions](#input\_aws\_regions) | AWS regions to scan. Empty scans every region. | `list(string)` | <pre>[<br/>  "eu-west-2"<br/>]</pre> | no |
| <a name="input_azure_devops_authorised"></a> [azure\_devops\_authorised](#input\_azure\_devops\_authorised) | Whether the Azure DevOps connector has been authorised in the portal. Leave false for the first apply, authorise the connector, then set true to manage its configuration and pull request annotations. | `bool` | `false` | no |
| <a name="input_azure_devops_org"></a> [azure\_devops\_org](#input\_azure\_devops\_org) | Azure DevOps organisation whose pull request annotation settings to manage. It must have been discovered by the connector first, which Microsoft says can take up to eight hours. The default is a documentation name. | `string` | `"contoso"` | no |
| <a name="input_deployed_branch"></a> [deployed\_branch](#input\_deployed\_branch) | Git branch the deployment came from, for the DeployedBranch tag. | `string` | `""` | no |
| <a name="input_deployed_repo"></a> [deployed\_repo](#input\_deployed\_repo) | Repository URL the deployment came from, for the DeployedRepo tag. | `string` | `""` | no |
| <a name="input_gcp_project_id"></a> [gcp\_project\_id](#input\_gcp\_project\_id) | Id of the GCP project to connect. The default is a documentation value: replace it with your own. | `string` | `"example-project"` | no |
| <a name="input_gcp_project_number"></a> [gcp\_project\_number](#input\_gcp\_project\_number) | Number of the GCP project to connect. The default is a documentation value: replace it with your own. | `string` | `"123456789012"` | no |
| <a name="input_loc"></a> [loc](#input\_loc) | Outfix: short Azure region code used in resource names. DevOps connectors are offered in a short list of regions, which North Europe is in. | `string` | `"eun"` | no |
| <a name="input_managed_identity_client_id"></a> [managed\_identity\_client\_id](#input\_managed\_identity\_client\_id) | Client id of the user-assigned managed identity Terraform signs in as. Null for a system-assigned identity. | `string` | `null` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | Map of short region codes to Azure region slugs, limited to regions DevOps connectors run in. | `map(string)` | <pre>{<br/>  "eun": "northeurope",<br/>  "euw": "westeurope",<br/>  "sdc": "swedencentral",<br/>  "uks": "uksouth"<br/>}</pre> | no |
| <a name="input_short"></a> [short](#input\_short) | Infix: short product code used in resource names. | `string` | `"ldo"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_azure_devops_inventory_ids"></a> [azure\_devops\_inventory\_ids](#output\_azure\_devops\_inventory\_ids) | Resource ids of the Azure DevOps organisations whose pull request annotation settings are managed. |
| <a name="output_connector_ids"></a> [connector\_ids](#output\_connector\_ids) | Resource ids of the security connectors. |
| <a name="output_connectors"></a> [connectors](#output\_connectors) | Each connector's environment, hierarchy identifier and offering types: the paid plans are the thing to review. |
| <a name="output_devops_configurations"></a> [devops\_configurations](#output\_devops\_configurations) | The Azure DevOps connector's configuration and its provisioning state, once authorised. |
| <a name="output_gcp_workload_identity_pool_ids"></a> [gcp\_workload\_identity\_pool\_ids](#output\_gcp\_workload\_identity\_pool\_ids) | The workload identity pool id the service reports for the GCP connector. |
<!-- END_TF_DOCS -->
