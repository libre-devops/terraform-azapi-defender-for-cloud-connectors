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
