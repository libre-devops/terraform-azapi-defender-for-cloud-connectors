<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform Azure Defender for Cloud Connectors (azapi)

Microsoft Defender for Cloud multicloud and DevOps connectors as code: AWS accounts, GCP projects and
organisations, Azure DevOps, GitHub and GitLab, with their Defender plans, through the
[Azure/azapi](https://registry.terraform.io/providers/Azure/azapi/latest) provider.

[![CI](https://github.com/libre-devops/terraform-azapi-defender-for-cloud-connectors/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azapi-defender-for-cloud-connectors/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azapi-defender-for-cloud-connectors?sort=semver&label=release)](https://github.com/libre-devops/terraform-azapi-defender-for-cloud-connectors/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azapi-defender-for-cloud-connectors)](./LICENSE)

---

## Overview

There is no `azurerm` resource for security connectors, so everything here is azapi.

| What | ARM resource | How this module manages it |
|---|---|---|
| One connector per AWS account, GCP project or organisation, Azure DevOps, GitHub or GitLab estate, with its offerings (Defender plans), environment data, hierarchy identifier, scan interval and tags | `Microsoft.Security/securityConnectors` | `azapi_resource`, from `aws_connectors`, `gcp_connectors` and `devops_connectors` |
| The DevOps configuration: auto discovery, the onboarded inventory, agentless code scanning | `securityConnectors/devops/default` | `azapi_resource_action` (PATCH) for a connector authorised in the portal, or `azapi_resource` with a one-time OAuth code |
| Pull request annotation settings on Azure DevOps organisations, projects and repositories | `devops/default/azureDevOpsOrgs[/projects[/repos]]` | `azapi_resource_action` (PATCH) |

The offerings are typed per plan, so a misspelt field or a plan that does not exist for that cloud
fails at plan, not in ARM:

| Cloud | Offerings (input name, API offering type) |
|---|---|
| AWS | `cspm_monitor` (CspmMonitorAws), `defender_cspm` (DefenderCspmAws), `defender_for_servers` (DefenderForServersAws), `defender_for_containers` (DefenderForContainersAws), `defender_for_databases` (DefenderForDatabasesAws) |
| GCP | `cspm_monitor` (CspmMonitorGcp), `defender_cspm` (DefenderCspmGcp), `defender_for_servers` (DefenderForServersGcp), `defender_for_containers` (DefenderForContainersGcp), `defender_for_databases` (DefenderForDatabasesGcp) |
| Azure DevOps, GitHub, GitLab | CspmMonitorAzureDevOps, CspmMonitorGithub, CspmMonitorGitLab, set by the module from `environment` |

## What it does not do

A connector is only half of the setup. The other half lives in the other cloud or DevOps platform,
and Microsoft provides no Azure API for it.

- **AWS.** The IAM roles the offerings name, and the OIDC identity provider that trusts Microsoft's
  Entra application, are created by a CloudFormation template (or Terraform) that the portal
  generates for the plans you choose. Microsoft's guidance for automating connectors still has you
  download that template from the portal, and it changes when the plans change. Create the AWS side
  first, then pass the role ARNs here.
- **GCP.** The workload identity pool, a provider per plan, the service accounts and their bindings
  are created by a gcloud script the portal generates. The pool id the connector expects is
  exported as `gcp_workload_identity_pool_ids`. Create the GCP side, then pass the provider ids and
  service account addresses here.
- **DevOps authorisation.** Connecting Azure DevOps or GitLab means an OAuth consent in the portal,
  and GitHub means installing Microsoft's GitHub app. Microsoft documents both only as portal steps.
  See [DevOps connectors](#devops-connectors).
- **Member connectors.** An AWS management account or GCP organisation connector makes the service
  create a connector for each member account or project. Those are not in this module's state.
- **GitHub and GitLab inventory.** `gitHubOwners`, `gitHubOwners/repos`, `gitLabGroups` and
  `gitLabGroups/projects` are read only in the API (GET only in 2025-03-01), so there is nothing to
  manage.
- **Docker Hub and JFrog Artifactory connectors.** The API has them, but they authenticate with
  access tokens and are outside this module's scope.
- **Defender plans on Azure subscriptions** (`Microsoft.Security/pricings`) are a separate resource
  and a separate module.

## Cost

Foundational CSPM (`cspm_monitor`) is free, and Microsoft says Azure DevOps and GitLab repositories
are onboarded at no extra cost. Everything else is a paid Defender plan, billed for the resources it
covers in the other cloud: Defender CSPM, Defender for Servers, Containers and Databases on an AWS
account or GCP project bill per server, cluster, database or other resource there, per the
[Defender for Cloud pricing page](https://azure.microsoft.com/pricing/details/defender-for-cloud/).
The DevOps capabilities that go beyond foundational CSPM, pull request annotations among them, need
Defender CSPM enabled on an Azure subscription, AWS connector or GCP connector in the same tenant.

Defender CSPM queries the AWS resource APIs several times a day. Those calls are free, but they are
recorded in CloudTrail if you log read events, which can raise ingestion costs if you export the
trail to a SIEM.

Nothing in this repository creates a connector by itself. CI runs offline gates only (no live
self-test job, no deploy workflow), and `just apply` and `just e2e` refuse to run unless
`DEFENDER_ACCEPT_BILLING=yes` is set. Destroy what you apply.

## Usage

```hcl
module "rg" {
  source  = "libre-devops/rg/azurerm"
  version = "~> 5.0"

  resource_groups = [{ name = local.rg_name, location = local.location, tags = module.tags.tags }]
}

module "connectors" {
  source  = "libre-devops/defender-for-cloud-connectors/azapi"
  version = "~> 4.0"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  aws_connectors = {
    (local.aws_connector_name) = {
      account_id = var.aws_account_id
      offerings = {
        cspm_monitor = { cloud_role_arn = var.aws_cspm_role_arn }
      }
    }
  }

  devops_connectors = {
    (local.ado_connector_name) = {
      environment   = "AzureDevOps"
      configuration = { auto_discovery = true }
    }
  }
}
```

Connector names are the map keys. Connectors default to the module's `location`; each connector
can set its own `location` and `tags` (merged with the module's). See
[`examples/minimal`](./examples/minimal) for one free AWS connector and
[`examples/complete`](./examples/complete) for AWS with paid plans, GCP and Azure DevOps.

## Prerequisites and permissions

| Side | What Microsoft documents |
|---|---|
| Azure | Contributor on the subscription to create a connector. Owner for Arc auto provisioning on AWS. Security Admin plus Application.ReadWrite.All for CIEM. Microsoft.Security registered on the subscription. |
| AWS | The management account for an organisation connector (a delegated administrator account is not supported), and rights to deploy the CloudFormation stack or StackSet. Not available in Azure Government or 21Vianet. |
| GCP | Rights to run the onboarding script: create the workload identity pool and providers, service accounts and bindings, with the IAM, STS, Cloud Resource Manager, IAM Credentials and Compute APIs enabled. |
| Azure DevOps | Project Collection Administrator in the organisation, Basic access level, and third-party application access through OAuth enabled. An organisation can be onboarded to one connector per tenant. |
| GitHub | Organisation Owner, to install the GitHub app. |
| GitLab | Group Owner, and GitLab Ultimate for the group. |

Defender for Cloud acts in Azure DevOps as the identity that authorised the connector, and its
reads and pull request annotations are attributed to it, so Microsoft recommends a dedicated service
account rather than a personal one for the OAuth step.

## AWS connectors

`account_id` is the hierarchy identifier, as Microsoft defines it for AWS. Every `cloud_role_arn` is
an IAM role ARN from the stack Microsoft's template created; the default role for foundational
CSPM is `arn:aws:iam::<account>:role/CspmMonitorAws`.

- `organization` makes it a management account connector: `stackset_name` and
  `excluded_account_ids` go to the API, and the service creates member connectors itself.
  `parent_account_id` makes it a member account connector. Never both.
- `regions` limits scanning to those AWS regions; empty scans all of them.
- `scan_interval_hours` is the scan interval, a whole number from 1 to 24. The portal offers 4, 6,
  12 and 24.
- `defender_cspm.ciem.cloud_trail_audit_log_ingestion` takes `provisioning_type` `BringYourOwn`
  (with `resource_sets`: region, S3 bucket ARN, SQS queue ARN), `ManualProvisioning` or
  `AutoProvisioning` (with `deployment_region`).
- `defender_for_servers.vulnerability_assessment_auto_provisioning.type` defaults to `TVM`
  (Defender Vulnerability Management); `Qualys` is also accepted by the API.

## GCP connectors

`project_number` is the hierarchy identifier unless `hierarchy_identifier` is set. Microsoft defines
the hierarchy identifier as the project number for a GCP connector and does not document it for an
organisation connector; set `hierarchy_identifier` to the organisation id there.

- `organization` makes it an organisation connector (`service_account_email_address`,
  `workload_identity_provider_id`, `excluded_project_numbers`); `member` makes it a member project
  connector (`parent_hierarchy_id`, `management_project_number`). Never both.
- Every offering names a workload identity provider id and service account from the onboarding
  script's output.
- `defender_cspm.ciem.audit_log_ingestion` takes `provisioning_type` `BringYourOwn` (with
  `pub_sub_subscription_names`), `ManualProvisioning` or `AutoProvisioning` (with
  `resource_name_prefix`).

## DevOps connectors

`devops_connectors` creates the connector for `AzureDevOps`, `Github` or `GitLab` (spelt as the API
spells them). Microsoft offers DevOps connectors in eastasia, australiaeast, canadacentral,
westeurope, northeurope, swedencentral, uksouth, eastus and centralus; the module refuses any other
region. Without a `configuration` block the module leaves the DevOps configuration alone. Microsoft
says resources can take up to eight hours to appear after onboarding.

### Authorising, and the two management modes

Onboarding a DevOps estate needs an OAuth authorisation, which Microsoft documents only as the
portal's Authorize step. The API accepts it as `properties.authorization.code` on the PUT of
`devops/default`, a one-time code the service exchanges and never returns. So `configuration` has
two modes:

- **`management = "update"`** (the default) changes a configuration that already exists, which the
  portal's Authorize step created. The module sends a PATCH, as Microsoft's own example for
  changing a configuration does, so the stored authorisation is never sent back or replaced. The
  usual routes are:
  1. Create and authorise the connector in the portal, then bring the connector under Terraform with
     an `import` block (id `<connector id>?api-version=<connector_api_version>`), and manage its
     configuration here.
  2. Let Terraform create the connector without `configuration`, authorise it in the portal, then
     add `configuration` (the complete example's `azure_devops_authorised` switch does this).

  The configuration is read at plan, and a check warns when there is none to update, before the
  PATCH fails with the API's not found error.
- **`management = "create"`** creates the configuration here, with the code from
  `devops_authorization_codes`, an ephemeral and sensitive input. The code only goes into azapi's
  write-only `sensitive_body`, and it is sent on create and again only when the connector's entry in
  `devops_authorization_code_versions` changes (absent means `"1"`). Destroying the configuration
  offboards the estate. Use it only if you have a way to obtain a fresh code, which Microsoft does
  not document outside the portal.

  The code stays out of state and plan files when you pass it from an ephemeral source: a root
  module variable declared with `ephemeral = true` (set it again at apply, since a saved plan does
  not keep it), or an ephemeral resource such as `ephemeral "azurerm_key_vault_secret"`. Passed from
  an ordinary variable it is saved in your plan files, and read with a data source it is saved in
  your state.

  ```hcl
  ephemeral "azurerm_key_vault_secret" "ado_oauth_code" {
    name         = "ado-oauth-code"
    key_vault_id = module.key_vault.id
  }

  module "connectors" {
    # ...
    devops_authorization_codes = { (local.ado_connector_name) = ephemeral.azurerm_key_vault_secret.ado_oauth_code.value }
  }
  ```

The configuration is read back on every plan, and a check warns when it reports a `Failed`
provisioning state (an expired authorisation, for instance), with the service's message in the
`devops_configurations` output. Reauthorise in the portal to fix it.

`auto_discovery = true` onboards everything the authorising identity can see, current and future;
`false` with `top_level_inventory` onboards only the listed organisations, owners or groups. The
API ignores the list when auto discovery is on, and a check warns if you set both. `agentless`
configures agentless code scanning (Azure DevOps and GitHub only), with the same rule between its
own `auto_discovery` and `inventory`. Microsoft names the scanners it runs (Template Analyzer,
Checkov, Trivy and others) but does not document the values `scanners` takes; leave it empty for the
service's default.

### Pull request annotations (Azure DevOps)

`azure_devops_orgs` sets the pull request annotation settings (`actionableRemediation`) on an
organisation, its projects and its repositories. Each level takes `categories` (a map of category to
minimum severity), `branch_names`, `annotate_default_branch` and `inherit_from_parent`.

- Microsoft's guidance says only the IaC category is supported today, with severities High, Medium
  and Low. The API accepts Code, Artifacts, Dependencies, Secrets, IaC and Containers, so the module
  does too, and a check warns about anything but IaC.
- The organisation, project or repository must have been discovered by the connector first. The
  keys are their names as the connector lists them, and go into the resource path as given; names
  with spaces or other characters that need URL encoding have not been tested.
- The API has no DELETE for these, so removing one from `azure_devops_orgs` leaves its last setting
  in place. Set `enabled = false` and apply first to turn annotations off.
- The organisation's pipelines still need the Microsoft Security DevOps extension, and Defender
  CSPM must be enabled in the tenant.

## API versions

Every api-version is a variable, so a root module can move one without waiting for a module release.

| Variable | Default | Used for |
|---|---|---|
| `connector_api_version` | `2026-08-01-preview` | `Microsoft.Security/securityConnectors` (preview versions only exist) |
| `devops_api_version` | `2025-03-01` | `securityConnectors/devops` and the Azure DevOps organisation, project and repository types |

azapi validates bodies at plan against a schema embedded in the provider, and refuses an api-version
that schema lacks. The module needs azapi 2.14.0 or later, the first release that embeds
`2026-08-01-preview`; for a newer api-version than your azapi knows, upgrade azapi or set
`schema_validation_enabled = false`. Older api-versions remain selectable: the module sends only the
fields you set, so an older connector api-version works for the fields it has; 2026-08-01-preview
added CloudTrail and GCP audit log ingestion, log collection OIDC, GCP CIEM, serverless containers,
agentless serverless posture, container anti-malware, the containers installation method and
security gating.

The PATCHes are `azapi_resource_action` calls, which azapi never validates; ARM validates them. The
module's tests plan the same bodies as `azapi_resource` bodies to check them against the embedded
schema.

Microsoft's example for a connector PUT says an etag "must be supplied for update". The spec neither
requires it nor defines an If-Match header, and azapi sends none; this has not been tested against
the live API.

## What the module enforces

At plan: the resource group id; connector names that are unique and URL safe; 12 digit AWS account
ids and IAM role ARNs; AWS region codes; GCP project numbers, project ids and service account
addresses; scan intervals of 1 to 24 whole hours; at least one offering per AWS or GCP connector;
organisation or member, never both; every enum the API defines (sub plans, vulnerability assessment
types, installation methods, provisioning types, DevOps environments, inventory kinds per
environment, annotation categories and severities); the fields each provisioning type needs;
DevOps regions; no agentless scanning for GitLab; codes and code versions only for, and a code always
for, `create` mode connectors; and api-version shapes.

Checks that warn after plan and apply, for a configuration that deploys but does less than it
looks: an AWS or GCP connector without foundational CSPM; a top level or agentless inventory list
that auto discovery makes the API ignore; a GitHub connector name over the portal's 20 character
limit; pull request annotation categories other than IaC; a portal-authorised DevOps configuration
that does not exist; and a DevOps configuration in a `Failed` state.

## Requirements

Terraform 1.11 or later, because the module sets a write-only argument (`sensitive_body`), and
Terraform 1.10 and older refuse to validate any configuration that does, even with no create mode
connector. azapi 2.14.0 or later, the first release whose embedded schema has the default connector
api-version. Running the tests needs Terraform 1.11.4 or later.

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `security_connector_has_foundational_cspm` | `azapi_resource` | Add the CspmMonitor offering for the environment, such as CspmMonitorAws, so that the connector gives security recommendations for what it covers. Foundational CSPM is free. |
| `security_connector_servers_use_defender_scanner` | `azapi_resource` | Set configuration.type to TVM in `vaAutoProvisioning` (type in `vulnerability_assessment_auto_provisioning` in the Libre DevOps module), so that servers are scanned by Defender Vulnerability Management. The built-in Qualys scanner has been retired. |
| `devops_connector_code_not_in_body` | `azapi_resource` | Move properties.authorization.code from body to `sensitive_body`, so that the OAuth code is not kept in the state. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module, and **[uv](https://docs.astral.sh/uv/)** for the schema coverage recipe. Run
`just` to list recipes. The ones that need no cloud access:

- `just validate`: format check, validate, tflint and Trivy over the module and both examples.
- `just test`: the Terraform tests, against a mocked azapi provider. azapi still checks every body
  against its embedded schema, so the tests prove the property names for the default api-versions.
- `just schema-coverage`: every azapi argument is set or excluded with a reason in
  `.schema-coverage.yaml`.
- `just docs`: regenerate this README from `HEADER.md`.

`just plan`, `just apply`, `just destroy` and `just e2e` mirror the `libre-devops/terraform-azure`
action against the remote state; the two that apply need `DEFENDER_ACCEPT_BILLING=yes` (see Cost).
Releasing is `just increment-release [patch|minor|major]`, and the Terraform Registry picks up the
tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) (the
machine-applied source of truth, passed to Trivy with `--ignorefile`) and are mirrored in the table
below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| _None_   |          |         |               |

## Sources

- API specifications (azure-rest-api-specs):
  [securityConnectors 2026-08-01-preview](https://github.com/Azure/azure-rest-api-specs/blob/main/specification/security/resource-manager/Microsoft.Security/Security/preview/2026-08-01-preview/securityConnectors.json),
  [securityConnectors 2024-08-01-preview](https://github.com/Azure/azure-rest-api-specs/blob/main/specification/security/resource-manager/Microsoft.Security/Security/preview/2024-08-01-preview/securityConnectors.json),
  [securityConnectorsDevOps 2025-03-01](https://github.com/Azure/azure-rest-api-specs/blob/main/specification/security/resource-manager/Microsoft.Security/Security/stable/2025-03-01/securityConnectorsDevOps.json)
  and its examples.
- Microsoft Learn:
  [Connect AWS](https://learn.microsoft.com/azure/defender-for-cloud/quickstart-onboard-aws),
  [AWS authentication architecture](https://learn.microsoft.com/azure/defender-for-cloud/concept-authentication-architecture-aws),
  [Connect GCP](https://learn.microsoft.com/azure/defender-for-cloud/quickstart-onboard-gcp),
  [GCP authentication architecture](https://learn.microsoft.com/azure/defender-for-cloud/concept-authentication-architecture-gcp),
  [Automate connector deployment](https://learn.microsoft.com/azure/defender-for-cloud/plan-multicloud-security-automate-connector-deployment),
  [Connect Azure DevOps](https://learn.microsoft.com/azure/defender-for-cloud/quickstart-onboard-devops),
  [Connect GitHub](https://learn.microsoft.com/azure/defender-for-cloud/quickstart-onboard-github),
  [Connect GitLab](https://learn.microsoft.com/azure/defender-for-cloud/quickstart-onboard-gitlab),
  [Edit a DevOps connector](https://learn.microsoft.com/azure/defender-for-cloud/edit-devops-connector),
  [DevOps support](https://learn.microsoft.com/azure/defender-for-cloud/devops-support),
  [Pull request annotations](https://learn.microsoft.com/azure/defender-for-cloud/enable-pull-request-annotations),
  [Agentless code scanning](https://learn.microsoft.com/azure/defender-for-cloud/agentless-code-scanning).
- azapi: [changelog](https://github.com/Azure/terraform-provider-azapi/blob/main/CHANGELOG.md) for
  the provider floor, and the `azapi_update_resource` source for why the module PATCHes with
  `azapi_resource_action` (`azapi_update_resource` always sends a PUT).

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11.0, < 2.0.0 |
| <a name="requirement_azapi"></a> [azapi](#requirement\_azapi) | >= 2.14.0, < 3.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_azapi"></a> [azapi](#provider\_azapi) | >= 2.14.0, < 3.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [azapi_resource.connector](https://registry.terraform.io/providers/Azure/azapi/latest/docs/resources/resource) | resource |
| [azapi_resource.devops_configuration](https://registry.terraform.io/providers/Azure/azapi/latest/docs/resources/resource) | resource |
| [azapi_resource_action.azure_devops_inventory](https://registry.terraform.io/providers/Azure/azapi/latest/docs/resources/resource_action) | resource |
| [azapi_resource_action.devops_configuration](https://registry.terraform.io/providers/Azure/azapi/latest/docs/resources/resource_action) | resource |
| [azapi_resource.devops_configuration](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_aws_connectors"></a> [aws\_connectors](#input\_aws\_connectors) | AWS connectors, keyed by connector name. Each one is a Microsoft.Security/securityConnectors resource<br/>with environmentName AWS. The AWS side (the OIDC identity provider and the IAM roles Defender for<br/>Cloud assumes) is not created here: Microsoft generates it as a CloudFormation template or Terraform<br/>in the portal, and this module takes the role ARNs that setup produces. See the README.<br/><br/>- account\_id: the AWS account id, sent as the connector's hierarchyIdentifier. For an organisation<br/>  connector it is the management account (delegated administrator accounts are not supported).<br/>- location, tags: override the module's location, and add to its tags, for this connector.<br/>- regions: AWS regions to scan. Empty (the default) leaves the list out, which the portal presents<br/>  as all regions.<br/>- scan\_interval\_hours: how often to scan, 1 to 24 (the API's range; the portal offers 4, 6, 12 and<br/>  24). null leaves the service default.<br/>- organization: makes this a management account connector. stackset\_name is the onboarding StackSet;<br/>  excluded\_account\_ids are member accounts to leave out. Member connectors are then created by<br/>  Defender for Cloud itself, outside Terraform.<br/>- parent\_account\_id: makes this a member account connector of the given management account. Set<br/>  organization or parent\_account\_id, not both.<br/>- offerings: the plans to enable. cspm\_monitor is foundational CSPM (free, and always on in the<br/>  portal); the others are paid Defender plans billed per resource in AWS. Field names follow the API<br/>  (2026-08-01-preview) in snake\_case, and every cloud\_role\_arn is an IAM role ARN from the AWS setup. | <pre>map(object({<br/>    account_id          = string<br/>    location            = optional(string)<br/>    tags                = optional(map(string), {})<br/>    regions             = optional(list(string), [])<br/>    scan_interval_hours = optional(number)<br/>    organization = optional(object({<br/>      stackset_name        = optional(string)<br/>      excluded_account_ids = optional(list(string), [])<br/>    }))<br/>    parent_account_id = optional(string)<br/>    offerings = object({<br/>      cspm_monitor = optional(object({<br/>        cloud_role_arn = string<br/>      }))<br/>      defender_cspm = optional(object({<br/>        vm_scanners = optional(object({<br/>          enabled        = optional(bool, true)<br/>          cloud_role_arn = optional(string)<br/>          exclusion_tags = optional(map(string), {})<br/>        }))<br/>        data_sensitivity_discovery = optional(object({<br/>          enabled        = optional(bool, true)<br/>          cloud_role_arn = optional(string)<br/>        }))<br/>        databases_dspm = optional(object({<br/>          enabled        = optional(bool, true)<br/>          cloud_role_arn = optional(string)<br/>        }))<br/>        ciem = optional(object({<br/>          oidc = optional(object({<br/>            cloud_role_arn                  = optional(string)<br/>            azure_active_directory_app_name = optional(string)<br/>          }))<br/>          log_collection_oidc = optional(object({<br/>            cloud_role_arn = optional(string)<br/>          }))<br/>          cloud_trail_audit_log_ingestion = optional(object({<br/>            provisioning_type = string<br/>            resource_sets = optional(list(object({<br/>              resource_region = string<br/>              s3_bucket_arn   = string<br/>              sqs_queue_arn   = string<br/>              kms_key_arn     = optional(string)<br/>            })), [])<br/>            resource_name_prefix = optional(string)<br/>            deployment_region    = optional(string)<br/>          }))<br/>        }))<br/>        mdc_containers_image_assessment = optional(object({<br/>          enabled                   = optional(bool, true)<br/>          cloud_role_arn            = optional(string)<br/>          security_findings_enabled = optional(bool)<br/>        }))<br/>        mdc_containers_agentless_discovery_k8s = optional(object({<br/>          enabled        = optional(bool, true)<br/>          cloud_role_arn = optional(string)<br/>        }))<br/>        serverless_containers = optional(object({<br/>          enabled = optional(bool, true)<br/>        }))<br/>        agentless_serverless_posture = optional(object({<br/>          enabled        = optional(bool, true)<br/>          cloud_role_arn = optional(string)<br/>        }))<br/>      }))<br/>      defender_for_servers = optional(object({<br/>        cloud_role_arn = string<br/>        sub_plan       = optional(string)<br/>        arc_auto_provisioning = optional(object({<br/>          enabled               = optional(bool, true)<br/>          cloud_role_arn        = optional(string)<br/>          proxy                 = optional(string)<br/>          private_link_scope_id = optional(string)<br/>        }))<br/>        vulnerability_assessment_auto_provisioning = optional(object({<br/>          enabled = optional(bool, true)<br/>          type    = optional(string, "TVM")<br/>        }))<br/>        mde_auto_provisioning = optional(object({<br/>          enabled = optional(bool, true)<br/>        }))<br/>        vm_scanners = optional(object({<br/>          enabled        = optional(bool, true)<br/>          cloud_role_arn = optional(string)<br/>          exclusion_tags = optional(map(string), {})<br/>        }))<br/>      }))<br/>      defender_for_containers = optional(object({<br/>        kubernetes_service_cloud_role_arn         = optional(string)<br/>        kubernetes_data_collection_cloud_role_arn = optional(string)<br/>        cloud_watch_to_kinesis_cloud_role_arn     = optional(string)<br/>        kinesis_to_s3_cloud_role_arn              = optional(string)<br/>        installation_method                       = optional(string)<br/>        security_gating_enabled                   = optional(bool)<br/>        container_anti_malware_enabled            = optional(bool)<br/>        audit_logs_auto_provisioning              = optional(bool)<br/>        defender_agent_auto_provisioning          = optional(bool)<br/>        policy_agent_auto_provisioning            = optional(bool)<br/>        kube_audit_retention_days                 = optional(number)<br/>        data_collection_external_id               = optional(string)<br/>        mdc_containers_image_assessment = optional(object({<br/>          enabled                   = optional(bool, true)<br/>          cloud_role_arn            = optional(string)<br/>          security_findings_enabled = optional(bool)<br/>        }))<br/>        mdc_containers_agentless_discovery_k8s = optional(object({<br/>          enabled        = optional(bool, true)<br/>          cloud_role_arn = optional(string)<br/>        }))<br/>        vm_scanners = optional(object({<br/>          enabled        = optional(bool, true)<br/>          cloud_role_arn = optional(string)<br/>          exclusion_tags = optional(map(string), {})<br/>        }))<br/>      }))<br/>      defender_for_databases = optional(object({<br/>        arc_auto_provisioning = optional(object({<br/>          enabled               = optional(bool, true)<br/>          cloud_role_arn        = optional(string)<br/>          proxy                 = optional(string)<br/>          private_link_scope_id = optional(string)<br/>        }))<br/>        rds = optional(object({<br/>          enabled        = optional(bool, true)<br/>          cloud_role_arn = optional(string)<br/>        }))<br/>        databases_dspm = optional(object({<br/>          enabled        = optional(bool, true)<br/>          cloud_role_arn = optional(string)<br/>        }))<br/>      }))<br/>    })<br/>  }))</pre> | `{}` | no |
| <a name="input_connector_api_version"></a> [connector\_api\_version](#input\_connector\_api\_version) | api-version for Microsoft.Security/securityConnectors. The resource type has only preview versions.<br/>The default, 2026-08-01-preview, is the newest the resource provider offers and the one the typed<br/>offerings follow. Older versions remain selectable and work for the fields they have, because the<br/>module sends only what is set; a field the chosen version lacks fails azapi's schema validation at<br/>plan. | `string` | `"2026-08-01-preview"` | no |
| <a name="input_devops_api_version"></a> [devops\_api\_version](#input\_devops\_api\_version) | api-version for the DevOps configuration (Microsoft.Security/securityConnectors/devops) and the Azure DevOps organisation, project and repository settings under it. 2025-03-01 is the newest stable version, and every azapi release this module supports embeds its schema. | `string` | `"2025-03-01"` | no |
| <a name="input_devops_authorization_code_versions"></a> [devops\_authorization\_code\_versions](#input\_devops\_authorization\_code\_versions) | When to send each connector's OAuth code again, keyed by connector name: the code in<br/>devops\_authorization\_codes is sent when the configuration is created and again only when this value<br/>changes. Absent means "1". Kept apart from the codes because it must not be ephemeral: it is stored<br/>in state to compare against. | `map(string)` | `{}` | no |
| <a name="input_devops_authorization_codes"></a> [devops\_authorization\_codes](#input\_devops\_authorization\_codes) | One-time OAuth codes for DevOps connectors whose configuration.management is "create", keyed by<br/>connector name. Ephemeral and sensitive: a code only ever goes into azapi's write-only sensitive\_body,<br/>which is never stored. It stays out of state and plan files when you pass it from an ephemeral source:<br/>a root module variable declared with ephemeral = true, or an ephemeral resource such as azurerm's<br/>ephemeral "azurerm\_key\_vault\_secret". A code passed from an ordinary variable is still saved in your<br/>plan files, and one read with a data source is saved in your state. Microsoft documents getting the<br/>code only through the portal's Authorize step, so most estates use "update" instead and leave this<br/>empty. See the README. | `map(string)` | `{}` | no |
| <a name="input_devops_connectors"></a> [devops\_connectors](#input\_devops\_connectors) | Azure DevOps, GitHub and GitLab connectors, keyed by connector name. Each is a<br/>Microsoft.Security/securityConnectors resource with the environment's foundational CSPM offering<br/>(CspmMonitorAzureDevOps, CspmMonitorGithub or CspmMonitorGitLab), the only offering a DevOps<br/>connector takes. Granting Defender for Cloud access to the DevOps platform is an OAuth consent (and,<br/>for GitHub, an app installation) that Microsoft documents only as a portal step. See the README.<br/><br/>- environment: AzureDevOps, Github or GitLab, as the API spells them.<br/>- location: must be a region DevOps security runs in: eastasia, australiaeast, canadacentral,<br/>  westeurope, northeurope, swedencentral, uksouth, eastus or centralus.<br/>- hierarchy\_identifier: left out by default. Microsoft's API examples only show it pointing at a<br/>  legacy Microsoft.SecurityDevops connector.<br/>- configuration: the connector's DevOps configuration (devops/default). management "update" (the<br/>  default) changes the configuration the portal's Authorize step created, so apply it after<br/>  authorising; "create" creates it with a code from devops\_authorization\_codes. auto\_discovery<br/>  onboards all current and future organisations or groups; top\_level\_inventory lists the ones to<br/>  onboard when it is off. agentless sets agentless code scanning (Azure DevOps and GitHub only).<br/>- azure\_devops\_orgs: pull request annotation settings for Azure DevOps organisations, their projects<br/>  and repositories (Azure DevOps connectors only). These resources are discovered by the connector,<br/>  so set them once discovery has found them; removing an entry leaves its last setting in place.<br/>  Keys are the names as the connector lists them, and go into the resource path as given (names<br/>  with spaces or other characters that need URL encoding are untested). categories maps a finding category (Code, Artifacts, Dependencies, Secrets, IaC, Containers) to a<br/>  minimum severity (High, Medium or Low). Microsoft notes that only IaC is supported today. | <pre>map(object({<br/>    environment          = string<br/>    location             = optional(string)<br/>    tags                 = optional(map(string), {})<br/>    hierarchy_identifier = optional(string)<br/>    configuration = optional(object({<br/>      management          = optional(string, "update")<br/>      auto_discovery      = optional(bool)<br/>      top_level_inventory = optional(list(string), [])<br/>      agentless = optional(object({<br/>        enabled             = optional(bool, true)<br/>        auto_discovery      = optional(bool)<br/>        scanners            = optional(list(string), [])<br/>        inventory_list_type = optional(string)<br/>        inventory = optional(list(object({<br/>          kind  = string<br/>          value = string<br/>        })), [])<br/>      }))<br/>    }))<br/>    azure_devops_orgs = optional(map(object({<br/>      pull_request_annotations = optional(object({<br/>        enabled                 = optional(bool, true)<br/>        categories              = optional(map(string), {})<br/>        branch_names            = optional(list(string))<br/>        annotate_default_branch = optional(bool)<br/>        inherit_from_parent     = optional(bool)<br/>      }))<br/>      projects = optional(map(object({<br/>        pull_request_annotations = optional(object({<br/>          enabled                 = optional(bool, true)<br/>          categories              = optional(map(string), {})<br/>          branch_names            = optional(list(string))<br/>          annotate_default_branch = optional(bool)<br/>          inherit_from_parent     = optional(bool)<br/>        }))<br/>        repos = optional(map(object({<br/>          pull_request_annotations = optional(object({<br/>            enabled                 = optional(bool, true)<br/>            categories              = optional(map(string), {})<br/>            branch_names            = optional(list(string))<br/>            annotate_default_branch = optional(bool)<br/>            inherit_from_parent     = optional(bool)<br/>          }))<br/>        })), {})<br/>      })), {})<br/>    })), {})<br/>  }))</pre> | `{}` | no |
| <a name="input_gcp_connectors"></a> [gcp\_connectors](#input\_gcp\_connectors) | GCP connectors, keyed by connector name. Each one is a Microsoft.Security/securityConnectors resource<br/>with environmentName GCP. The GCP side (the workload identity pool, its providers and the service<br/>accounts Defender for Cloud impersonates) is not created here: Microsoft generates it as a gcloud<br/>script in the portal, and this module takes the provider ids and service account emails that script<br/>creates. See the README.<br/><br/>- project\_number, project\_id: the GCP project. For a project connector the project number is also<br/>  the connector's hierarchyIdentifier, as Microsoft describes it.<br/>- hierarchy\_identifier: overrides that. For an organisation connector Microsoft does not say what<br/>  it holds; the API has no other field for the organisation id, so it presumably goes here.<br/>- location, tags: override the module's location, and add to its tags, for this connector.<br/>- scan\_interval\_hours: how often to scan, 1 to 24 (the portal offers 4, 6, 12 and 24).<br/>- organization: makes this an organisation connector, with the organisation level service account<br/>  and workload identity provider, and project numbers to leave out. Defender for Cloud then creates<br/>  connectors for the organisation's projects itself, outside Terraform.<br/>- member: makes this a member project connector of an organisation. Set organization or member, not<br/>  both.<br/>- offerings: the plans to enable. cspm\_monitor is foundational CSPM; the others are paid Defender<br/>  plans billed per resource in GCP. Each workload identity provider id and service account email<br/>  comes from the gcloud setup. | <pre>map(object({<br/>    project_number       = string<br/>    project_id           = optional(string)<br/>    hierarchy_identifier = optional(string)<br/>    location             = optional(string)<br/>    tags                 = optional(map(string), {})<br/>    scan_interval_hours  = optional(number)<br/>    organization = optional(object({<br/>      service_account_email_address = string<br/>      workload_identity_provider_id = string<br/>      excluded_project_numbers      = optional(list(string), [])<br/>    }))<br/>    member = optional(object({<br/>      parent_hierarchy_id       = string<br/>      management_project_number = string<br/>    }))<br/>    offerings = object({<br/>      cspm_monitor = optional(object({<br/>        workload_identity_provider_id = string<br/>        service_account_email_address = string<br/>      }))<br/>      defender_cspm = optional(object({<br/>        ciem_discovery = optional(object({<br/>          workload_identity_provider_id   = optional(string)<br/>          service_account_email_address   = optional(string)<br/>          azure_active_directory_app_name = optional(string)<br/>          audit_log_ingestion_enabled     = optional(bool)<br/>        }))<br/>        ciem = optional(object({<br/>          oidc = optional(object({<br/>            workload_identity_provider_id = string<br/>            service_account_email_address = string<br/>          }))<br/>          log_collection_oidc = optional(object({<br/>            workload_identity_provider_id = string<br/>            service_account_email_address = string<br/>          }))<br/>          audit_log_ingestion = optional(object({<br/>            provisioning_type          = string<br/>            pub_sub_subscription_names = optional(list(string), [])<br/>            resource_name_prefix       = optional(string)<br/>          }))<br/>        }))<br/>        vm_scanners = optional(object({<br/>          enabled        = optional(bool, true)<br/>          exclusion_tags = optional(map(string), {})<br/>        }))<br/>        data_sensitivity_discovery = optional(object({<br/>          enabled                       = optional(bool, true)<br/>          workload_identity_provider_id = optional(string)<br/>          service_account_email_address = optional(string)<br/>        }))<br/>        mdc_containers_image_assessment = optional(object({<br/>          enabled                       = optional(bool, true)<br/>          workload_identity_provider_id = optional(string)<br/>          service_account_email_address = optional(string)<br/>          security_findings_enabled     = optional(bool)<br/>        }))<br/>        mdc_containers_agentless_discovery_k8s = optional(object({<br/>          enabled                       = optional(bool, true)<br/>          workload_identity_provider_id = optional(string)<br/>          service_account_email_address = optional(string)<br/>        }))<br/>      }))<br/>      defender_for_servers = optional(object({<br/>        workload_identity_provider_id = string<br/>        service_account_email_address = string<br/>        sub_plan                      = optional(string)<br/>        arc_auto_provisioning = optional(object({<br/>          enabled               = optional(bool, true)<br/>          proxy                 = optional(string)<br/>          private_link_scope_id = optional(string)<br/>        }))<br/>        vulnerability_assessment_auto_provisioning = optional(object({<br/>          enabled = optional(bool, true)<br/>          type    = optional(string, "TVM")<br/>        }))<br/>        mde_auto_provisioning = optional(object({<br/>          enabled = optional(bool, true)<br/>        }))<br/>        vm_scanners = optional(object({<br/>          enabled        = optional(bool, true)<br/>          exclusion_tags = optional(map(string), {})<br/>        }))<br/>      }))<br/>      defender_for_containers = optional(object({<br/>        native_cloud_connection = optional(object({<br/>          workload_identity_provider_id = string<br/>          service_account_email_address = string<br/>        }))<br/>        data_pipeline_native_cloud_connection = optional(object({<br/>          workload_identity_provider_id = string<br/>          service_account_email_address = string<br/>        }))<br/>        installation_method              = optional(string)<br/>        security_gating_enabled          = optional(bool)<br/>        container_anti_malware_enabled   = optional(bool)<br/>        audit_logs_auto_provisioning     = optional(bool)<br/>        defender_agent_auto_provisioning = optional(bool)<br/>        policy_agent_auto_provisioning   = optional(bool)<br/>        mdc_containers_image_assessment = optional(object({<br/>          enabled                       = optional(bool, true)<br/>          workload_identity_provider_id = optional(string)<br/>          service_account_email_address = optional(string)<br/>          security_findings_enabled     = optional(bool)<br/>        }))<br/>        mdc_containers_agentless_discovery_k8s = optional(object({<br/>          enabled                       = optional(bool, true)<br/>          workload_identity_provider_id = optional(string)<br/>          service_account_email_address = optional(string)<br/>        }))<br/>        vm_scanners = optional(object({<br/>          enabled        = optional(bool, true)<br/>          exclusion_tags = optional(map(string), {})<br/>        }))<br/>      }))<br/>      defender_for_databases = optional(object({<br/>        arc_auto_provisioning = optional(object({<br/>          enabled               = optional(bool, true)<br/>          proxy                 = optional(string)<br/>          private_link_scope_id = optional(string)<br/>        }))<br/>        defender_for_databases_arc_auto_provisioning = optional(object({<br/>          workload_identity_provider_id = string<br/>          service_account_email_address = string<br/>        }))<br/>      }))<br/>    })<br/>  }))</pre> | `{}` | no |
| <a name="input_location"></a> [location](#input\_location) | Azure region for the connectors, unless a connector sets its own. AWS and GCP connectors can be in any region; DevOps connectors must be in a region DevOps security runs in (see devops\_connectors). Display names such as "North Europe" are accepted too. | `string` | n/a | yes |
| <a name="input_resource_group_id"></a> [resource\_group\_id](#input\_resource\_group\_id) | Resource id of the resource group to create the connectors in (pass the rg module's ids output). Defender for Cloud shows each connector against this resource group's subscription. | `string` | n/a | yes |
| <a name="input_retry_error_message_regex"></a> [retry\_error\_message\_regex](#input\_retry\_error\_message\_regex) | Regular expressions azapi retries on when a connector, a DevOps configuration or an inventory update<br/>fails. The default covers the transient cases only: a Microsoft.Security registration that has not<br/>reached the region yet, and throttling. Set null to turn retries off. | `list(string)` | <pre>[<br/>  "(?i)MissingSubscriptionRegistration",<br/>  "(?i)NoRegisteredProviderFound",<br/>  "(?i)SubscriptionNotRegistered",<br/>  "(?i)too many requests"<br/>]</pre> | no |
| <a name="input_schema_validation_enabled"></a> [schema\_validation\_enabled](#input\_schema\_validation\_enabled) | Validate the connector bodies, and DevOps configurations created with a code, against the schema<br/>embedded in the azapi provider at plan. That schema only knows the api-versions the installed azapi<br/>release shipped with (for azapi 2.14, securityConnectors up to 2026-08-01-preview and the DevOps<br/>types up to 2025-11-01-preview), and azapi refuses any other. When you choose an api-version your<br/>azapi does not know, upgrade azapi or set this to false, and ARM validates the body on the PUT<br/>instead. The PATCHes (portal-authorised configurations and Azure DevOps inventory settings) are<br/>azapi\_resource\_action calls, which azapi never validates; ARM always does. | `bool` | `true` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to every connector, merged with each connector's own tags. The DevOps configuration and inventory settings do not take tags. | `map(string)` | `{}` | no |
| <a name="input_timeouts"></a> [timeouts](#input\_timeouts) | azapi operation timeouts for the connectors and DevOps settings, as durations such as "30m". Any left unset keep the provider's default. | <pre>object({<br/>    create = optional(string)<br/>    read   = optional(string)<br/>    update = optional(string)<br/>    delete = optional(string)<br/>  })</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_azure_devops_inventory_ids"></a> [azure\_devops\_inventory\_ids](#output\_azure\_devops\_inventory\_ids) | Resource ids of the Azure DevOps organisations, projects and repositories whose pull request annotation settings the module manages, keyed by connector/organisation[/project[/repository]]. |
| <a name="output_connector_ids"></a> [connector\_ids](#output\_connector\_ids) | Resource ids of the security connectors, keyed by connector name. |
| <a name="output_connectors"></a> [connectors](#output\_connectors) | Each connector's id, environment, hierarchy identifier, location, tags and the offering types it was sent, keyed by connector name: the set of paid plans is the thing worth reviewing in a pull request. |
| <a name="output_devops_configurations"></a> [devops\_configurations](#output\_devops\_configurations) | The DevOps configuration of each connector that has one, keyed by connector name: its resource id, how the module manages it (create or update), whether it exists, and the provisioning state and message the service reports. |
| <a name="output_gcp_workload_identity_pool_ids"></a> [gcp\_workload\_identity\_pool\_ids](#output\_gcp\_workload\_identity\_pool\_ids) | The workload identity pool id the service reports for each GCP connector, keyed by connector name. Microsoft's gcloud onboarding script creates the pool under this id. |
| <a name="output_hierarchy_identifier_trial_end_dates"></a> [hierarchy\_identifier\_trial\_end\_dates](#output\_hierarchy\_identifier\_trial\_end\_dates) | The end of the free trial the service reports for each connector's hierarchy identifier, keyed by connector name (null when it reports none). |
| <a name="output_location"></a> [location](#output\_location) | The module's default region for the connectors, normalised (each connector's own region is in connectors). |
<!-- END_TF_DOCS -->
