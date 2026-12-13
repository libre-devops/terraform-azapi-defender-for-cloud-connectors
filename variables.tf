variable "aws_connectors" {
  description = <<DESC
AWS connectors, keyed by connector name. Each one is a Microsoft.Security/securityConnectors resource
with environmentName AWS. The AWS side (the OIDC identity provider and the IAM roles Defender for
Cloud assumes) is not created here: Microsoft generates it as a CloudFormation template or Terraform
in the portal, and this module takes the role ARNs that setup produces. See the README.

- account_id: the AWS account id, sent as the connector's hierarchyIdentifier. For an organisation
  connector it is the management account (delegated administrator accounts are not supported).
- location, tags: override the module's location, and add to its tags, for this connector.
- regions: AWS regions to scan. Empty (the default) leaves the list out, which the portal presents
  as all regions.
- scan_interval_hours: how often to scan, 1 to 24 (the API's range; the portal offers 4, 6, 12 and
  24). null leaves the service default.
- organization: makes this a management account connector. stackset_name is the onboarding StackSet;
  excluded_account_ids are member accounts to leave out. Member connectors are then created by
  Defender for Cloud itself, outside Terraform.
- parent_account_id: makes this a member account connector of the given management account. Set
  organization or parent_account_id, not both.
- offerings: the plans to enable. cspm_monitor is foundational CSPM (free, and always on in the
  portal); the others are paid Defender plans billed per resource in AWS. Field names follow the API
  (2026-08-01-preview) in snake_case, and every cloud_role_arn is an IAM role ARN from the AWS setup.
DESC
  type = map(object({
    account_id          = string
    location            = optional(string)
    tags                = optional(map(string), {})
    regions             = optional(list(string), [])
    scan_interval_hours = optional(number)
    organization = optional(object({
      stackset_name        = optional(string)
      excluded_account_ids = optional(list(string), [])
    }))
    parent_account_id = optional(string)
    offerings = object({
      cspm_monitor = optional(object({
        cloud_role_arn = string
      }))
      defender_cspm = optional(object({
        vm_scanners = optional(object({
          enabled        = optional(bool, true)
          cloud_role_arn = optional(string)
          exclusion_tags = optional(map(string), {})
        }))
        data_sensitivity_discovery = optional(object({
          enabled        = optional(bool, true)
          cloud_role_arn = optional(string)
        }))
        databases_dspm = optional(object({
          enabled        = optional(bool, true)
          cloud_role_arn = optional(string)
        }))
        ciem = optional(object({
          oidc = optional(object({
            cloud_role_arn                  = optional(string)
            azure_active_directory_app_name = optional(string)
          }))
          log_collection_oidc = optional(object({
            cloud_role_arn = optional(string)
          }))
          cloud_trail_audit_log_ingestion = optional(object({
            provisioning_type = string
            resource_sets = optional(list(object({
              resource_region = string
              s3_bucket_arn   = string
              sqs_queue_arn   = string
              kms_key_arn     = optional(string)
            })), [])
            resource_name_prefix = optional(string)
            deployment_region    = optional(string)
          }))
        }))
        mdc_containers_image_assessment = optional(object({
          enabled                   = optional(bool, true)
          cloud_role_arn            = optional(string)
          security_findings_enabled = optional(bool)
        }))
        mdc_containers_agentless_discovery_k8s = optional(object({
          enabled        = optional(bool, true)
          cloud_role_arn = optional(string)
        }))
        serverless_containers = optional(object({
          enabled = optional(bool, true)
        }))
        agentless_serverless_posture = optional(object({
          enabled        = optional(bool, true)
          cloud_role_arn = optional(string)
        }))
      }))
      defender_for_servers = optional(object({
        cloud_role_arn = string
        sub_plan       = optional(string)
        arc_auto_provisioning = optional(object({
          enabled               = optional(bool, true)
          cloud_role_arn        = optional(string)
          proxy                 = optional(string)
          private_link_scope_id = optional(string)
        }))
        vulnerability_assessment_auto_provisioning = optional(object({
          enabled = optional(bool, true)
          type    = optional(string, "TVM")
        }))
        mde_auto_provisioning = optional(object({
          enabled = optional(bool, true)
        }))
        vm_scanners = optional(object({
          enabled        = optional(bool, true)
          cloud_role_arn = optional(string)
          exclusion_tags = optional(map(string), {})
        }))
      }))
      defender_for_containers = optional(object({
        kubernetes_service_cloud_role_arn         = optional(string)
        kubernetes_data_collection_cloud_role_arn = optional(string)
        cloud_watch_to_kinesis_cloud_role_arn     = optional(string)
        kinesis_to_s3_cloud_role_arn              = optional(string)
        installation_method                       = optional(string)
        security_gating_enabled                   = optional(bool)
        container_anti_malware_enabled            = optional(bool)
        audit_logs_auto_provisioning              = optional(bool)
        defender_agent_auto_provisioning          = optional(bool)
        policy_agent_auto_provisioning            = optional(bool)
        kube_audit_retention_days                 = optional(number)
        data_collection_external_id               = optional(string)
        mdc_containers_image_assessment = optional(object({
          enabled                   = optional(bool, true)
          cloud_role_arn            = optional(string)
          security_findings_enabled = optional(bool)
        }))
        mdc_containers_agentless_discovery_k8s = optional(object({
          enabled        = optional(bool, true)
          cloud_role_arn = optional(string)
        }))
        vm_scanners = optional(object({
          enabled        = optional(bool, true)
          cloud_role_arn = optional(string)
          exclusion_tags = optional(map(string), {})
        }))
      }))
      defender_for_databases = optional(object({
        arc_auto_provisioning = optional(object({
          enabled               = optional(bool, true)
          cloud_role_arn        = optional(string)
          proxy                 = optional(string)
          private_link_scope_id = optional(string)
        }))
        rds = optional(object({
          enabled        = optional(bool, true)
          cloud_role_arn = optional(string)
        }))
        databases_dspm = optional(object({
          enabled        = optional(bool, true)
          cloud_role_arn = optional(string)
        }))
      }))
    })
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for name in keys(var.aws_connectors) : length(trimspace(name)) > 0 && !can(regex("[\\s/\\\\?#%&]", name))])
    error_message = "Each aws_connectors key is a connector name: not empty, and without spaces, /, \\, ?, #, % or & (it becomes part of a resource id)."
  }

  validation {
    condition     = alltrue([for c in values(var.aws_connectors) : can(regex("^[0-9]{12}$", c.account_id))])
    error_message = "account_id must be a 12 digit AWS account id."
  }

  validation {
    condition = alltrue([
      for c in values(var.aws_connectors) : c.parent_account_id == null || can(regex("^[0-9]{12}$", coalesce(c.parent_account_id, "x")))
    ])
    error_message = "parent_account_id must be the 12 digit id of the AWS management account."
  }

  validation {
    condition = alltrue(flatten([
      for c in values(var.aws_connectors) : [for id in try(c.organization.excluded_account_ids, []) : can(regex("^[0-9]{12}$", id))]
    ]))
    error_message = "organization.excluded_account_ids must be 12 digit AWS account ids."
  }

  validation {
    condition     = alltrue([for c in values(var.aws_connectors) : !(c.organization != null && c.parent_account_id != null)])
    error_message = "An AWS connector is either a management account connector (organization) or a member account connector (parent_account_id), not both."
  }

  validation {
    condition     = alltrue(flatten([for c in values(var.aws_connectors) : [for r in c.regions : can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]+$", r))]]))
    error_message = "regions must be AWS region codes such as eu-west-2 or us-east-1."
  }

  validation {
    condition = alltrue([
      for c in values(var.aws_connectors) : c.scan_interval_hours == null || try(c.scan_interval_hours == floor(c.scan_interval_hours) && c.scan_interval_hours >= 1 && c.scan_interval_hours <= 24, false)
    ])
    error_message = "scan_interval_hours must be a whole number of hours from 1 to 24."
  }

  validation {
    condition     = alltrue([for c in values(var.aws_connectors) : length([for o in values(c.offerings) : o if o != null]) > 0])
    error_message = "Each AWS connector needs at least one offering. A connector with none monitors nothing."
  }

  validation {
    condition = alltrue(flatten([
      for c in values(var.aws_connectors) : [
        for arn in compact([
          try(c.offerings.cspm_monitor.cloud_role_arn, null),
          try(c.offerings.defender_cspm.vm_scanners.cloud_role_arn, null),
          try(c.offerings.defender_cspm.data_sensitivity_discovery.cloud_role_arn, null),
          try(c.offerings.defender_cspm.databases_dspm.cloud_role_arn, null),
          try(c.offerings.defender_cspm.ciem.oidc.cloud_role_arn, null),
          try(c.offerings.defender_cspm.ciem.log_collection_oidc.cloud_role_arn, null),
          try(c.offerings.defender_cspm.mdc_containers_image_assessment.cloud_role_arn, null),
          try(c.offerings.defender_cspm.mdc_containers_agentless_discovery_k8s.cloud_role_arn, null),
          try(c.offerings.defender_cspm.agentless_serverless_posture.cloud_role_arn, null),
          try(c.offerings.defender_for_servers.cloud_role_arn, null),
          try(c.offerings.defender_for_servers.arc_auto_provisioning.cloud_role_arn, null),
          try(c.offerings.defender_for_servers.vm_scanners.cloud_role_arn, null),
          try(c.offerings.defender_for_containers.kubernetes_service_cloud_role_arn, null),
          try(c.offerings.defender_for_containers.kubernetes_data_collection_cloud_role_arn, null),
          try(c.offerings.defender_for_containers.cloud_watch_to_kinesis_cloud_role_arn, null),
          try(c.offerings.defender_for_containers.kinesis_to_s3_cloud_role_arn, null),
          try(c.offerings.defender_for_containers.mdc_containers_image_assessment.cloud_role_arn, null),
          try(c.offerings.defender_for_containers.mdc_containers_agentless_discovery_k8s.cloud_role_arn, null),
          try(c.offerings.defender_for_containers.vm_scanners.cloud_role_arn, null),
          try(c.offerings.defender_for_databases.arc_auto_provisioning.cloud_role_arn, null),
          try(c.offerings.defender_for_databases.rds.cloud_role_arn, null),
          try(c.offerings.defender_for_databases.databases_dspm.cloud_role_arn, null),
        ]) : can(regex("^arn:aws(-[a-z]+)*:iam::[0-9]{12}:role/[\\w+=,.@/-]+$", arn))
      ]
    ]))
    error_message = "Every cloud_role_arn must be an IAM role ARN, such as arn:aws:iam::123456789012:role/CspmMonitorAws."
  }

  validation {
    condition     = alltrue([for c in values(var.aws_connectors) : contains(["P1", "P2"], coalesce(try(c.offerings.defender_for_servers.sub_plan, null), "P2"))])
    error_message = "defender_for_servers.sub_plan must be P1 or P2."
  }

  validation {
    condition = alltrue([
      for c in values(var.aws_connectors) : contains(["TVM", "Qualys"], coalesce(try(c.offerings.defender_for_servers.vulnerability_assessment_auto_provisioning.type, null), "TVM"))
    ])
    error_message = "defender_for_servers.vulnerability_assessment_auto_provisioning.type must be TVM or Qualys, as the API spells them."
  }

  validation {
    condition     = alltrue([for c in values(var.aws_connectors) : contains(["Arc", "Helm"], coalesce(try(c.offerings.defender_for_containers.installation_method, null), "Arc"))])
    error_message = "defender_for_containers.installation_method must be Arc or Helm."
  }

  validation {
    condition = alltrue([
      for c in values(var.aws_connectors) : try(c.offerings.defender_for_containers.kube_audit_retention_days, null) == null || try(
        c.offerings.defender_for_containers.kube_audit_retention_days == floor(c.offerings.defender_for_containers.kube_audit_retention_days) && c.offerings.defender_for_containers.kube_audit_retention_days > 0,
        false,
      )
    ])
    error_message = "defender_for_containers.kube_audit_retention_days must be a whole number of days, 1 or more."
  }

  validation {
    condition = alltrue([
      for c in values(var.aws_connectors) : contains(["BringYourOwn", "ManualProvisioning", "AutoProvisioning"], try(c.offerings.defender_cspm.ciem.cloud_trail_audit_log_ingestion.provisioning_type, "BringYourOwn"))
    ])
    error_message = "cloud_trail_audit_log_ingestion.provisioning_type must be BringYourOwn, ManualProvisioning or AutoProvisioning."
  }

  validation {
    condition = alltrue([
      for c in values(var.aws_connectors) : try(c.offerings.defender_cspm.ciem.cloud_trail_audit_log_ingestion, null) == null ? true : (
        c.offerings.defender_cspm.ciem.cloud_trail_audit_log_ingestion.provisioning_type == "BringYourOwn"
        ? length(c.offerings.defender_cspm.ciem.cloud_trail_audit_log_ingestion.resource_sets) > 0
        : c.offerings.defender_cspm.ciem.cloud_trail_audit_log_ingestion.deployment_region != null
      )
    ])
    error_message = "cloud_trail_audit_log_ingestion needs resource_sets when provisioning_type is BringYourOwn, and a deployment_region when it is ManualProvisioning or AutoProvisioning (as the API describes them)."
  }
}

variable "connector_api_version" {
  description = <<DESC
api-version for Microsoft.Security/securityConnectors. The resource type has only preview versions.
The default, 2026-08-01-preview, is the newest the resource provider offers and the one the typed
offerings follow. Older versions remain selectable and work for the fields they have, because the
module sends only what is set; a field the chosen version lacks fails azapi's schema validation at
plan.
DESC
  type        = string
  default     = "2026-08-01-preview"

  validation {
    condition     = can(regex("^[0-9]{4}-[0-9]{2}-[0-9]{2}(-preview)?$", var.connector_api_version))
    error_message = "connector_api_version must be an Azure api-version such as 2026-08-01-preview."
  }
}

variable "devops_api_version" {
  description = "api-version for the DevOps configuration (Microsoft.Security/securityConnectors/devops) and the Azure DevOps organisation, project and repository settings under it. 2025-03-01 is the newest stable version, and every azapi release this module supports embeds its schema."
  type        = string
  default     = "2025-03-01"

  validation {
    condition     = can(regex("^[0-9]{4}-[0-9]{2}-[0-9]{2}(-preview)?$", var.devops_api_version))
    error_message = "devops_api_version must be an Azure api-version such as 2025-03-01."
  }
}

variable "devops_authorization_code_versions" {
  description = <<DESC
When to send each connector's OAuth code again, keyed by connector name: the code in
devops_authorization_codes is sent when the configuration is created and again only when this value
changes. Absent means "1". Kept apart from the codes because it must not be ephemeral: it is stored
in state to compare against.
DESC
  type        = map(string)
  default     = {}
  nullable    = false

  validation {
    condition     = alltrue([for name, version in var.devops_authorization_code_versions : length(trimspace(version)) > 0 && try(var.devops_connectors[name].configuration.management, "update") == "create"])
    error_message = "devops_authorization_code_versions keys must be devops_connectors entries with configuration.management = \"create\", and each version must not be empty."
  }
}

variable "devops_authorization_codes" {
  description = <<DESC
One-time OAuth codes for DevOps connectors whose configuration.management is "create", keyed by
connector name. Ephemeral and sensitive: a code only ever goes into azapi's write-only sensitive_body,
which is never stored. It stays out of state and plan files when you pass it from an ephemeral source:
a root module variable declared with ephemeral = true, or an ephemeral resource such as azurerm's
ephemeral "azurerm_key_vault_secret". A code passed from an ordinary variable is still saved in your
plan files, and one read with a data source is saved in your state. Microsoft documents getting the
code only through the portal's Authorize step, so most estates use "update" instead and leave this
empty. See the README.
DESC
  type        = map(string)
  default     = {}
  nullable    = false
  sensitive   = true
  ephemeral   = true

  validation {
    condition     = alltrue([for code in values(var.devops_authorization_codes) : length(trimspace(code)) > 0])
    error_message = "devops_authorization_codes values must not be empty."
  }
}

variable "devops_connectors" {
  description = <<DESC
Azure DevOps, GitHub and GitLab connectors, keyed by connector name. Each is a
Microsoft.Security/securityConnectors resource with the environment's foundational CSPM offering
(CspmMonitorAzureDevOps, CspmMonitorGithub or CspmMonitorGitLab), the only offering a DevOps
connector takes. Granting Defender for Cloud access to the DevOps platform is an OAuth consent (and,
for GitHub, an app installation) that Microsoft documents only as a portal step. See the README.

- environment: AzureDevOps, Github or GitLab, as the API spells them.
- location: must be a region DevOps security runs in: eastasia, australiaeast, canadacentral,
  westeurope, northeurope, swedencentral, uksouth, eastus or centralus.
- hierarchy_identifier: left out by default. Microsoft's API examples only show it pointing at a
  legacy Microsoft.SecurityDevops connector.
- configuration: the connector's DevOps configuration (devops/default). management "update" (the
  default) changes the configuration the portal's Authorize step created, so apply it after
  authorising; "create" creates it with a code from devops_authorization_codes. auto_discovery
  onboards all current and future organisations or groups; top_level_inventory lists the ones to
  onboard when it is off. agentless sets agentless code scanning (Azure DevOps and GitHub only).
- azure_devops_orgs: pull request annotation settings for Azure DevOps organisations, their projects
  and repositories (Azure DevOps connectors only). These resources are discovered by the connector,
  so set them once discovery has found them; removing an entry leaves its last setting in place.
  Keys are the names as the connector lists them, and go into the resource path as given (names
  with spaces or other characters that need URL encoding are untested). categories maps a finding category (Code, Artifacts, Dependencies, Secrets, IaC, Containers) to a
  minimum severity (High, Medium or Low). Microsoft notes that only IaC is supported today.
DESC
  type = map(object({
    environment          = string
    location             = optional(string)
    tags                 = optional(map(string), {})
    hierarchy_identifier = optional(string)
    configuration = optional(object({
      management          = optional(string, "update")
      auto_discovery      = optional(bool)
      top_level_inventory = optional(list(string), [])
      agentless = optional(object({
        enabled             = optional(bool, true)
        auto_discovery      = optional(bool)
        scanners            = optional(list(string), [])
        inventory_list_type = optional(string)
        inventory = optional(list(object({
          kind  = string
          value = string
        })), [])
      }))
    }))
    azure_devops_orgs = optional(map(object({
      pull_request_annotations = optional(object({
        enabled                 = optional(bool, true)
        categories              = optional(map(string), {})
        branch_names            = optional(list(string))
        annotate_default_branch = optional(bool)
        inherit_from_parent     = optional(bool)
      }))
      projects = optional(map(object({
        pull_request_annotations = optional(object({
          enabled                 = optional(bool, true)
          categories              = optional(map(string), {})
          branch_names            = optional(list(string))
          annotate_default_branch = optional(bool)
          inherit_from_parent     = optional(bool)
        }))
        repos = optional(map(object({
          pull_request_annotations = optional(object({
            enabled                 = optional(bool, true)
            categories              = optional(map(string), {})
            branch_names            = optional(list(string))
            annotate_default_branch = optional(bool)
            inherit_from_parent     = optional(bool)
          }))
        })), {})
      })), {})
    })), {})
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for name in keys(var.devops_connectors) : length(trimspace(name)) > 0 && !can(regex("[\\s/\\\\?#%&]", name))])
    error_message = "Each devops_connectors key is a connector name: not empty, and without spaces, /, \\, ?, #, % or & (it becomes part of a resource id)."
  }

  validation {
    condition     = alltrue([for c in values(var.devops_connectors) : contains(["AzureDevOps", "Github", "GitLab"], c.environment)])
    error_message = "environment must be AzureDevOps, Github or GitLab, as the API spells them."
  }

  validation {
    condition = alltrue([
      for c in values(var.devops_connectors) : contains(
        ["eastasia", "australiaeast", "canadacentral", "westeurope", "northeurope", "swedencentral", "uksouth", "eastus", "centralus"],
        lower(replace(coalesce(c.location, var.location), " ", "")),
      )
    ])
    error_message = "A DevOps connector must be in a region DevOps security runs in: eastasia, australiaeast, canadacentral, westeurope, northeurope, swedencentral, uksouth, eastus or centralus. Set the connector's location when the module's location is elsewhere."
  }

  validation {
    condition     = alltrue([for c in values(var.devops_connectors) : contains(["update", "create"], try(c.configuration.management, "update"))])
    error_message = "configuration.management must be update (change the configuration the portal's Authorize step created) or create (create it with a code from devops_authorization_codes)."
  }

  validation {
    condition     = alltrue([for c in values(var.devops_connectors) : alltrue([for v in try(c.configuration.top_level_inventory, []) : length(trimspace(v)) > 0])])
    error_message = "configuration.top_level_inventory entries must not be empty."
  }

  validation {
    condition     = alltrue([for c in values(var.devops_connectors) : try(c.configuration.agentless, null) == null || c.environment != "GitLab"])
    error_message = "Agentless code scanning is offered for Azure DevOps and GitHub connectors, not GitLab."
  }

  validation {
    condition = alltrue([
      for c in values(var.devops_connectors) : contains(["Inclusion", "Exclusion"], coalesce(try(c.configuration.agentless.inventory_list_type, null), "Exclusion"))
    ])
    error_message = "configuration.agentless.inventory_list_type must be Inclusion or Exclusion."
  }

  validation {
    condition = alltrue(flatten([
      for c in values(var.devops_connectors) : [
        for i in try(c.configuration.agentless.inventory, []) : contains(
          c.environment == "AzureDevOps" ? ["AzureDevOpsOrganization", "AzureDevOpsProject", "AzureDevOpsRepository"] : ["GitHubOwner", "GitHubRepository"],
          i.kind,
        ) && length(trimspace(i.value)) > 0
      ]
    ]))
    error_message = "configuration.agentless.inventory kinds must match the connector: AzureDevOpsOrganization, AzureDevOpsProject or AzureDevOpsRepository for Azure DevOps; GitHubOwner or GitHubRepository for GitHub. Values must not be empty."
  }

  validation {
    condition     = alltrue([for c in values(var.devops_connectors) : length(c.azure_devops_orgs) == 0 || c.environment == "AzureDevOps"])
    error_message = "azure_devops_orgs is for Azure DevOps connectors only. GitHub and GitLab inventory is read-only in the API."
  }

  validation {
    condition = alltrue(flatten([
      for c in values(var.devops_connectors) : [
        for o in values(c.azure_devops_orgs) : [
          for annotations in concat(
            [o.pull_request_annotations],
            [for p in values(o.projects) : p.pull_request_annotations],
            flatten([for p in values(o.projects) : [for r in values(p.repos) : r.pull_request_annotations]]),
            ) : annotations == null ? true : alltrue([
              for category, severity in annotations.categories : contains(["Code", "Artifacts", "Dependencies", "Secrets", "IaC", "Containers"], category) && contains(["High", "Medium", "Low"], severity)
          ])
        ]
      ]
    ]))
    error_message = "pull_request_annotations.categories maps a category (Code, Artifacts, Dependencies, Secrets, IaC or Containers) to a minimum severity (High, Medium or Low)."
  }

  validation {
    condition = alltrue([
      for name, c in var.devops_connectors : try(c.configuration.management, "update") != "create" || contains(keys(var.devops_authorization_codes), name)
    ])
    error_message = "A DevOps connector with configuration.management = \"create\" needs its one-time OAuth code in devops_authorization_codes under the same key."
  }

  validation {
    condition     = alltrue([for name in keys(var.devops_authorization_codes) : try(var.devops_connectors[name].configuration.management, "update") == "create"])
    error_message = "devops_authorization_codes has a code for a connector that is not a devops_connectors entry with configuration.management = \"create\". The code would never be used."
  }

  validation {
    condition     = length(setintersection(keys(var.aws_connectors), keys(var.gcp_connectors))) == 0 && length(setintersection(keys(var.aws_connectors), keys(var.devops_connectors))) == 0 && length(setintersection(keys(var.gcp_connectors), keys(var.devops_connectors))) == 0
    error_message = "Connector names must be unique across aws_connectors, gcp_connectors and devops_connectors: they are all connectors in the same resource group."
  }
}

variable "gcp_connectors" {
  description = <<DESC
GCP connectors, keyed by connector name. Each one is a Microsoft.Security/securityConnectors resource
with environmentName GCP. The GCP side (the workload identity pool, its providers and the service
accounts Defender for Cloud impersonates) is not created here: Microsoft generates it as a gcloud
script in the portal, and this module takes the provider ids and service account emails that script
creates. See the README.

- project_number, project_id: the GCP project. For a project connector the project number is also
  the connector's hierarchyIdentifier, as Microsoft describes it.
- hierarchy_identifier: overrides that. For an organisation connector Microsoft does not say what
  it holds; the API has no other field for the organisation id, so it presumably goes here.
- location, tags: override the module's location, and add to its tags, for this connector.
- scan_interval_hours: how often to scan, 1 to 24 (the portal offers 4, 6, 12 and 24).
- organization: makes this an organisation connector, with the organisation level service account
  and workload identity provider, and project numbers to leave out. Defender for Cloud then creates
  connectors for the organisation's projects itself, outside Terraform.
- member: makes this a member project connector of an organisation. Set organization or member, not
  both.
- offerings: the plans to enable. cspm_monitor is foundational CSPM; the others are paid Defender
  plans billed per resource in GCP. Each workload identity provider id and service account email
  comes from the gcloud setup.
DESC
  type = map(object({
    project_number       = string
    project_id           = optional(string)
    hierarchy_identifier = optional(string)
    location             = optional(string)
    tags                 = optional(map(string), {})
    scan_interval_hours  = optional(number)
    organization = optional(object({
      service_account_email_address = string
      workload_identity_provider_id = string
      excluded_project_numbers      = optional(list(string), [])
    }))
    member = optional(object({
      parent_hierarchy_id       = string
      management_project_number = string
    }))
    offerings = object({
      cspm_monitor = optional(object({
        workload_identity_provider_id = string
        service_account_email_address = string
      }))
      defender_cspm = optional(object({
        ciem_discovery = optional(object({
          workload_identity_provider_id   = optional(string)
          service_account_email_address   = optional(string)
          azure_active_directory_app_name = optional(string)
          audit_log_ingestion_enabled     = optional(bool)
        }))
        ciem = optional(object({
          oidc = optional(object({
            workload_identity_provider_id = string
            service_account_email_address = string
          }))
          log_collection_oidc = optional(object({
            workload_identity_provider_id = string
            service_account_email_address = string
          }))
          audit_log_ingestion = optional(object({
            provisioning_type          = string
            pub_sub_subscription_names = optional(list(string), [])
            resource_name_prefix       = optional(string)
          }))
        }))
        vm_scanners = optional(object({
          enabled        = optional(bool, true)
          exclusion_tags = optional(map(string), {})
        }))
        data_sensitivity_discovery = optional(object({
          enabled                       = optional(bool, true)
          workload_identity_provider_id = optional(string)
          service_account_email_address = optional(string)
        }))
        mdc_containers_image_assessment = optional(object({
          enabled                       = optional(bool, true)
          workload_identity_provider_id = optional(string)
          service_account_email_address = optional(string)
          security_findings_enabled     = optional(bool)
        }))
        mdc_containers_agentless_discovery_k8s = optional(object({
          enabled                       = optional(bool, true)
          workload_identity_provider_id = optional(string)
          service_account_email_address = optional(string)
        }))
      }))
      defender_for_servers = optional(object({
        workload_identity_provider_id = string
        service_account_email_address = string
        sub_plan                      = optional(string)
        arc_auto_provisioning = optional(object({
          enabled               = optional(bool, true)
          proxy                 = optional(string)
          private_link_scope_id = optional(string)
        }))
        vulnerability_assessment_auto_provisioning = optional(object({
          enabled = optional(bool, true)
          type    = optional(string, "TVM")
        }))
        mde_auto_provisioning = optional(object({
          enabled = optional(bool, true)
        }))
        vm_scanners = optional(object({
          enabled        = optional(bool, true)
          exclusion_tags = optional(map(string), {})
        }))
      }))
      defender_for_containers = optional(object({
        native_cloud_connection = optional(object({
          workload_identity_provider_id = string
          service_account_email_address = string
        }))
        data_pipeline_native_cloud_connection = optional(object({
          workload_identity_provider_id = string
          service_account_email_address = string
        }))
        installation_method              = optional(string)
        security_gating_enabled          = optional(bool)
        container_anti_malware_enabled   = optional(bool)
        audit_logs_auto_provisioning     = optional(bool)
        defender_agent_auto_provisioning = optional(bool)
        policy_agent_auto_provisioning   = optional(bool)
        mdc_containers_image_assessment = optional(object({
          enabled                       = optional(bool, true)
          workload_identity_provider_id = optional(string)
          service_account_email_address = optional(string)
          security_findings_enabled     = optional(bool)
        }))
        mdc_containers_agentless_discovery_k8s = optional(object({
          enabled                       = optional(bool, true)
          workload_identity_provider_id = optional(string)
          service_account_email_address = optional(string)
        }))
        vm_scanners = optional(object({
          enabled        = optional(bool, true)
          exclusion_tags = optional(map(string), {})
        }))
      }))
      defender_for_databases = optional(object({
        arc_auto_provisioning = optional(object({
          enabled               = optional(bool, true)
          proxy                 = optional(string)
          private_link_scope_id = optional(string)
        }))
        defender_for_databases_arc_auto_provisioning = optional(object({
          workload_identity_provider_id = string
          service_account_email_address = string
        }))
      }))
    })
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for name in keys(var.gcp_connectors) : length(trimspace(name)) > 0 && !can(regex("[\\s/\\\\?#%&]", name))])
    error_message = "Each gcp_connectors key is a connector name: not empty, and without spaces, /, \\, ?, #, % or & (it becomes part of a resource id)."
  }

  validation {
    condition     = alltrue([for c in values(var.gcp_connectors) : can(regex("^[0-9]+$", c.project_number))])
    error_message = "project_number must be the GCP project number (digits), not the project id."
  }

  validation {
    condition     = alltrue([for c in values(var.gcp_connectors) : c.project_id == null || can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", coalesce(c.project_id, "x")))])
    error_message = "project_id must be a GCP project id: 6 to 30 lowercase letters, digits and hyphens, starting with a letter."
  }

  validation {
    condition     = alltrue([for c in values(var.gcp_connectors) : c.hierarchy_identifier == null || can(regex("^[0-9]+$", coalesce(c.hierarchy_identifier, "x")))])
    error_message = "hierarchy_identifier must be a GCP project number or organisation id (digits)."
  }

  validation {
    condition     = alltrue(flatten([for c in values(var.gcp_connectors) : [for n in try(c.organization.excluded_project_numbers, []) : can(regex("^[0-9]+$", n))]]))
    error_message = "organization.excluded_project_numbers must be GCP project numbers (digits)."
  }

  validation {
    condition     = alltrue([for c in values(var.gcp_connectors) : !(c.organization != null && c.member != null)])
    error_message = "A GCP connector is either an organisation connector (organization) or a member project connector (member), not both."
  }

  validation {
    condition = alltrue([
      for c in values(var.gcp_connectors) : c.scan_interval_hours == null || try(c.scan_interval_hours == floor(c.scan_interval_hours) && c.scan_interval_hours >= 1 && c.scan_interval_hours <= 24, false)
    ])
    error_message = "scan_interval_hours must be a whole number of hours from 1 to 24."
  }

  validation {
    condition     = alltrue([for c in values(var.gcp_connectors) : length([for o in values(c.offerings) : o if o != null]) > 0])
    error_message = "Each GCP connector needs at least one offering. A connector with none monitors nothing."
  }

  validation {
    condition = alltrue(flatten([
      for c in values(var.gcp_connectors) : [
        for email in compact([
          try(c.organization.service_account_email_address, null),
          try(c.offerings.cspm_monitor.service_account_email_address, null),
          try(c.offerings.defender_cspm.ciem_discovery.service_account_email_address, null),
          try(c.offerings.defender_cspm.ciem.oidc.service_account_email_address, null),
          try(c.offerings.defender_cspm.ciem.log_collection_oidc.service_account_email_address, null),
          try(c.offerings.defender_cspm.data_sensitivity_discovery.service_account_email_address, null),
          try(c.offerings.defender_cspm.mdc_containers_image_assessment.service_account_email_address, null),
          try(c.offerings.defender_cspm.mdc_containers_agentless_discovery_k8s.service_account_email_address, null),
          try(c.offerings.defender_for_servers.service_account_email_address, null),
          try(c.offerings.defender_for_containers.native_cloud_connection.service_account_email_address, null),
          try(c.offerings.defender_for_containers.data_pipeline_native_cloud_connection.service_account_email_address, null),
          try(c.offerings.defender_for_containers.mdc_containers_image_assessment.service_account_email_address, null),
          try(c.offerings.defender_for_containers.mdc_containers_agentless_discovery_k8s.service_account_email_address, null),
          try(c.offerings.defender_for_databases.defender_for_databases_arc_auto_provisioning.service_account_email_address, null),
        ]) : can(regex("^[^@\\s]+@[^@\\s]+\\.[a-z]+$", email))
      ]
    ]))
    error_message = "Every service_account_email_address must be an email address, such as microsoft-defender-cspm@my-project.iam.gserviceaccount.com."
  }

  validation {
    condition     = alltrue([for c in values(var.gcp_connectors) : contains(["P1", "P2"], coalesce(try(c.offerings.defender_for_servers.sub_plan, null), "P2"))])
    error_message = "defender_for_servers.sub_plan must be P1 or P2."
  }

  validation {
    condition = alltrue([
      for c in values(var.gcp_connectors) : contains(["TVM", "Qualys"], coalesce(try(c.offerings.defender_for_servers.vulnerability_assessment_auto_provisioning.type, null), "TVM"))
    ])
    error_message = "defender_for_servers.vulnerability_assessment_auto_provisioning.type must be TVM or Qualys, as the API spells them."
  }

  validation {
    condition     = alltrue([for c in values(var.gcp_connectors) : contains(["Arc", "Helm"], coalesce(try(c.offerings.defender_for_containers.installation_method, null), "Arc"))])
    error_message = "defender_for_containers.installation_method must be Arc or Helm."
  }

  validation {
    condition = alltrue([
      for c in values(var.gcp_connectors) : contains(["BringYourOwn", "ManualProvisioning", "AutoProvisioning"], try(c.offerings.defender_cspm.ciem.audit_log_ingestion.provisioning_type, "BringYourOwn"))
    ])
    error_message = "ciem.audit_log_ingestion.provisioning_type must be BringYourOwn, ManualProvisioning or AutoProvisioning."
  }

  validation {
    condition = alltrue([
      for c in values(var.gcp_connectors) : try(c.offerings.defender_cspm.ciem.audit_log_ingestion, null) == null ? true : (
        c.offerings.defender_cspm.ciem.audit_log_ingestion.provisioning_type == "BringYourOwn"
        ? length(c.offerings.defender_cspm.ciem.audit_log_ingestion.pub_sub_subscription_names) > 0
        : c.offerings.defender_cspm.ciem.audit_log_ingestion.resource_name_prefix != null
      )
    ])
    error_message = "ciem.audit_log_ingestion needs pub_sub_subscription_names when provisioning_type is BringYourOwn, and a resource_name_prefix when it is ManualProvisioning or AutoProvisioning (as the API describes them)."
  }
}

variable "location" {
  description = "Azure region for the connectors, unless a connector sets its own. AWS and GCP connectors can be in any region; DevOps connectors must be in a region DevOps security runs in (see devops_connectors). Display names such as \"North Europe\" are accepted too."
  type        = string

  validation {
    condition     = length(trimspace(var.location)) > 0
    error_message = "location must not be empty."
  }
}

variable "resource_group_id" {
  description = "Resource id of the resource group to create the connectors in (pass the rg module's ids output). Defender for Cloud shows each connector against this resource group's subscription."
  type        = string

  validation {
    condition     = can(regex("^/subscriptions/[^/]+/resourceGroups/[^/]+$", var.resource_group_id))
    error_message = "resource_group_id must be a resource group id of the form /subscriptions/<sub>/resourceGroups/<name>."
  }
}

variable "retry_error_message_regex" {
  description = <<DESC
Regular expressions azapi retries on when a connector, a DevOps configuration or an inventory update
fails. The default covers the transient cases only: a Microsoft.Security registration that has not
reached the region yet, and throttling. Set null to turn retries off.
DESC
  type        = list(string)
  default     = ["(?i)MissingSubscriptionRegistration", "(?i)NoRegisteredProviderFound", "(?i)SubscriptionNotRegistered", "(?i)too many requests"]
}

variable "schema_validation_enabled" {
  description = <<DESC
Validate the connector bodies, and DevOps configurations created with a code, against the schema
embedded in the azapi provider at plan. That schema only knows the api-versions the installed azapi
release shipped with (for azapi 2.14, securityConnectors up to 2026-08-01-preview and the DevOps
types up to 2025-11-01-preview), and azapi refuses any other. When you choose an api-version your
azapi does not know, upgrade azapi or set this to false, and ARM validates the body on the PUT
instead. The PATCHes (portal-authorised configurations and Azure DevOps inventory settings) are
azapi_resource_action calls, which azapi never validates; ARM always does.
DESC
  type        = bool
  default     = true
  nullable    = false
}

variable "tags" {
  description = "Tags applied to every connector, merged with each connector's own tags. The DevOps configuration and inventory settings do not take tags."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "timeouts" {
  description = "azapi operation timeouts for the connectors and DevOps settings, as durations such as \"30m\". Any left unset keep the provider's default."
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default  = {}
  nullable = false
}
