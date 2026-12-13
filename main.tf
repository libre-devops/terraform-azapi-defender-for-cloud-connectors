# -------------------------------------------------------------------------------------------------
# Microsoft Defender for Cloud multicloud and DevOps connectors.
#
#   Connectors          Microsoft.Security/securityConnectors: one resource per AWS account, GCP
#                       project or organisation, Azure DevOps, GitHub or GitLab environment. azurerm
#                       has no resource for them, so they are azapi_resource.
#   DevOps config       securityConnectors/devops/default: auto discovery, the onboarded inventory and
#                       agentless scanning. Created by the portal's Authorize step and changed
#                       here by PATCH (management "update", an azapi_resource_action), or created
#                       here with a one-time OAuth code (management "create", an azapi_resource with
#                       a write-only sensitive_body).
#   Azure DevOps        devops/default/azureDevOpsOrgs[/projects[/repos]]: pull request annotation
#   inventory           settings. The connector discovers them and the API has no DELETE for them,
#                       so they are PATCH actions: destroying one changes nothing.
#
# Every body is built with its nulls stripped: azapi's schema validation rejects a null property the
# chosen api-version does not define, even with ignore_null_property, and sending only what is set
# keeps older api-versions usable.
# -------------------------------------------------------------------------------------------------

locals {
  location = lower(replace(var.location, " ", ""))
  retry    = var.retry_error_message_regex == null ? null : { error_message_regex = var.retry_error_message_regex }

  # --- AWS offerings -----------------------------------------------------------------------------
  # Each offering of each connector, built only when it is set, keyed by connector name.

  aws_cspm_monitor = {
    for k, c in var.aws_connectors : k => {
      offeringType          = "CspmMonitorAws"
      nativeCloudConnection = { cloudRoleArn = c.offerings.cspm_monitor.cloud_role_arn }
    } if c.offerings.cspm_monitor != null
  }

  aws_defender_cspm = {
    for k, c in var.aws_connectors : k => { for key, value in {
      offeringType = "DefenderCspmAws"
      vmScanners = c.offerings.defender_cspm.vm_scanners == null ? null : { for a, b in {
        enabled       = c.offerings.defender_cspm.vm_scanners.enabled
        cloudRoleArn  = c.offerings.defender_cspm.vm_scanners.cloud_role_arn
        configuration = { scanningMode = "Default", exclusionTags = c.offerings.defender_cspm.vm_scanners.exclusion_tags }
      } : a => b if b != null }
      dataSensitivityDiscovery = c.offerings.defender_cspm.data_sensitivity_discovery == null ? null : { for a, b in {
        enabled      = c.offerings.defender_cspm.data_sensitivity_discovery.enabled
        cloudRoleArn = c.offerings.defender_cspm.data_sensitivity_discovery.cloud_role_arn
      } : a => b if b != null }
      databasesDspm = c.offerings.defender_cspm.databases_dspm == null ? null : { for a, b in {
        enabled      = c.offerings.defender_cspm.databases_dspm.enabled
        cloudRoleArn = c.offerings.defender_cspm.databases_dspm.cloud_role_arn
      } : a => b if b != null }
      ciem = c.offerings.defender_cspm.ciem == null ? null : { for a, b in {
        ciemOidc = c.offerings.defender_cspm.ciem.oidc == null ? null : { for x, y in {
          cloudRoleArn                = c.offerings.defender_cspm.ciem.oidc.cloud_role_arn
          azureActiveDirectoryAppName = c.offerings.defender_cspm.ciem.oidc.azure_active_directory_app_name
        } : x => y if y != null }
        logCollectionOidc = c.offerings.defender_cspm.ciem.log_collection_oidc == null ? null : { for x, y in {
          cloudRoleArn = c.offerings.defender_cspm.ciem.log_collection_oidc.cloud_role_arn
        } : x => y if y != null }
        cloudTrailAuditLogIngestion = c.offerings.defender_cspm.ciem.cloud_trail_audit_log_ingestion == null ? null : { for x, y in {
          provisioningType = c.offerings.defender_cspm.ciem.cloud_trail_audit_log_ingestion.provisioning_type
          cloudTrailResourceSets = length(c.offerings.defender_cspm.ciem.cloud_trail_audit_log_ingestion.resource_sets) == 0 ? null : [
            for s in c.offerings.defender_cspm.ciem.cloud_trail_audit_log_ingestion.resource_sets : { for p, q in {
              resourceRegion = s.resource_region
              s3BucketArn    = s.s3_bucket_arn
              sqsQueueArn    = s.sqs_queue_arn
              kmsKeyArn      = s.kms_key_arn
            } : p => q if q != null }
          ]
          resourceNamePrefix = c.offerings.defender_cspm.ciem.cloud_trail_audit_log_ingestion.resource_name_prefix
          deploymentRegion   = c.offerings.defender_cspm.ciem.cloud_trail_audit_log_ingestion.deployment_region
        } : x => y if y != null }
      } : a => b if b != null }
      mdcContainersImageAssessment = c.offerings.defender_cspm.mdc_containers_image_assessment == null ? null : { for a, b in {
        enabled                 = c.offerings.defender_cspm.mdc_containers_image_assessment.enabled
        cloudRoleArn            = c.offerings.defender_cspm.mdc_containers_image_assessment.cloud_role_arn
        securityFindingsEnabled = c.offerings.defender_cspm.mdc_containers_image_assessment.security_findings_enabled
      } : a => b if b != null }
      mdcContainersAgentlessDiscoveryK8s = c.offerings.defender_cspm.mdc_containers_agentless_discovery_k8s == null ? null : { for a, b in {
        enabled      = c.offerings.defender_cspm.mdc_containers_agentless_discovery_k8s.enabled
        cloudRoleArn = c.offerings.defender_cspm.mdc_containers_agentless_discovery_k8s.cloud_role_arn
      } : a => b if b != null }
      serverlessContainers = c.offerings.defender_cspm.serverless_containers == null ? null : {
        enabled = c.offerings.defender_cspm.serverless_containers.enabled
      }
      agentlessServerlessPosture = c.offerings.defender_cspm.agentless_serverless_posture == null ? null : { for a, b in {
        enabled      = c.offerings.defender_cspm.agentless_serverless_posture.enabled
        cloudRoleArn = c.offerings.defender_cspm.agentless_serverless_posture.cloud_role_arn
      } : a => b if b != null }
    } : key => value if value != null } if c.offerings.defender_cspm != null
  }

  aws_defender_for_servers = {
    for k, c in var.aws_connectors : k => { for key, value in {
      offeringType       = "DefenderForServersAws"
      defenderForServers = { cloudRoleArn = c.offerings.defender_for_servers.cloud_role_arn }
      subPlan            = c.offerings.defender_for_servers.sub_plan == null ? null : { type = c.offerings.defender_for_servers.sub_plan }
      arcAutoProvisioning = c.offerings.defender_for_servers.arc_auto_provisioning == null ? null : { for a, b in {
        enabled      = c.offerings.defender_for_servers.arc_auto_provisioning.enabled
        cloudRoleArn = c.offerings.defender_for_servers.arc_auto_provisioning.cloud_role_arn
        configuration = { for x, y in {
          proxy            = c.offerings.defender_for_servers.arc_auto_provisioning.proxy
          privateLinkScope = c.offerings.defender_for_servers.arc_auto_provisioning.private_link_scope_id
        } : x => y if y != null }
      } : a => b if b != null && b != {} }
      vaAutoProvisioning = c.offerings.defender_for_servers.vulnerability_assessment_auto_provisioning == null ? null : {
        enabled       = c.offerings.defender_for_servers.vulnerability_assessment_auto_provisioning.enabled
        configuration = { type = c.offerings.defender_for_servers.vulnerability_assessment_auto_provisioning.type }
      }
      mdeAutoProvisioning = c.offerings.defender_for_servers.mde_auto_provisioning == null ? null : {
        enabled = c.offerings.defender_for_servers.mde_auto_provisioning.enabled
      }
      vmScanners = c.offerings.defender_for_servers.vm_scanners == null ? null : { for a, b in {
        enabled       = c.offerings.defender_for_servers.vm_scanners.enabled
        cloudRoleArn  = c.offerings.defender_for_servers.vm_scanners.cloud_role_arn
        configuration = { scanningMode = "Default", exclusionTags = c.offerings.defender_for_servers.vm_scanners.exclusion_tags }
      } : a => b if b != null }
    } : key => value if value != null } if c.offerings.defender_for_servers != null
  }

  aws_defender_for_containers = {
    for k, c in var.aws_connectors : k => { for key, value in {
      offeringType                        = "DefenderForContainersAws"
      kubernetesService                   = c.offerings.defender_for_containers.kubernetes_service_cloud_role_arn == null ? null : { cloudRoleArn = c.offerings.defender_for_containers.kubernetes_service_cloud_role_arn }
      kubernetesDataCollection            = c.offerings.defender_for_containers.kubernetes_data_collection_cloud_role_arn == null ? null : { cloudRoleArn = c.offerings.defender_for_containers.kubernetes_data_collection_cloud_role_arn }
      cloudWatchToKinesis                 = c.offerings.defender_for_containers.cloud_watch_to_kinesis_cloud_role_arn == null ? null : { cloudRoleArn = c.offerings.defender_for_containers.cloud_watch_to_kinesis_cloud_role_arn }
      kinesisToS3                         = c.offerings.defender_for_containers.kinesis_to_s3_cloud_role_arn == null ? null : { cloudRoleArn = c.offerings.defender_for_containers.kinesis_to_s3_cloud_role_arn }
      installationMethod                  = c.offerings.defender_for_containers.installation_method
      securityGatingEnabled               = c.offerings.defender_for_containers.security_gating_enabled
      containerAntiMalwareEnabled         = c.offerings.defender_for_containers.container_anti_malware_enabled
      enableAuditLogsAutoProvisioning     = c.offerings.defender_for_containers.audit_logs_auto_provisioning
      enableDefenderAgentAutoProvisioning = c.offerings.defender_for_containers.defender_agent_auto_provisioning
      enablePolicyAgentAutoProvisioning   = c.offerings.defender_for_containers.policy_agent_auto_provisioning
      kubeAuditRetentionTime              = c.offerings.defender_for_containers.kube_audit_retention_days
      dataCollectionExternalId            = c.offerings.defender_for_containers.data_collection_external_id
      mdcContainersImageAssessment = c.offerings.defender_for_containers.mdc_containers_image_assessment == null ? null : { for a, b in {
        enabled                 = c.offerings.defender_for_containers.mdc_containers_image_assessment.enabled
        cloudRoleArn            = c.offerings.defender_for_containers.mdc_containers_image_assessment.cloud_role_arn
        securityFindingsEnabled = c.offerings.defender_for_containers.mdc_containers_image_assessment.security_findings_enabled
      } : a => b if b != null }
      mdcContainersAgentlessDiscoveryK8s = c.offerings.defender_for_containers.mdc_containers_agentless_discovery_k8s == null ? null : { for a, b in {
        enabled      = c.offerings.defender_for_containers.mdc_containers_agentless_discovery_k8s.enabled
        cloudRoleArn = c.offerings.defender_for_containers.mdc_containers_agentless_discovery_k8s.cloud_role_arn
      } : a => b if b != null }
      vmScanners = c.offerings.defender_for_containers.vm_scanners == null ? null : { for a, b in {
        enabled       = c.offerings.defender_for_containers.vm_scanners.enabled
        cloudRoleArn  = c.offerings.defender_for_containers.vm_scanners.cloud_role_arn
        configuration = { scanningMode = "Default", exclusionTags = c.offerings.defender_for_containers.vm_scanners.exclusion_tags }
      } : a => b if b != null }
    } : key => value if value != null } if c.offerings.defender_for_containers != null
  }

  aws_defender_for_databases = {
    for k, c in var.aws_connectors : k => { for key, value in {
      offeringType = "DefenderForDatabasesAws"
      arcAutoProvisioning = c.offerings.defender_for_databases.arc_auto_provisioning == null ? null : { for a, b in {
        enabled      = c.offerings.defender_for_databases.arc_auto_provisioning.enabled
        cloudRoleArn = c.offerings.defender_for_databases.arc_auto_provisioning.cloud_role_arn
        configuration = { for x, y in {
          proxy            = c.offerings.defender_for_databases.arc_auto_provisioning.proxy
          privateLinkScope = c.offerings.defender_for_databases.arc_auto_provisioning.private_link_scope_id
        } : x => y if y != null }
      } : a => b if b != null && b != {} }
      rds = c.offerings.defender_for_databases.rds == null ? null : { for a, b in {
        enabled      = c.offerings.defender_for_databases.rds.enabled
        cloudRoleArn = c.offerings.defender_for_databases.rds.cloud_role_arn
      } : a => b if b != null }
      databasesDspm = c.offerings.defender_for_databases.databases_dspm == null ? null : { for a, b in {
        enabled      = c.offerings.defender_for_databases.databases_dspm.enabled
        cloudRoleArn = c.offerings.defender_for_databases.databases_dspm.cloud_role_arn
      } : a => b if b != null }
    } : key => value if value != null } if c.offerings.defender_for_databases != null
  }

  # --- GCP offerings -----------------------------------------------------------------------------

  gcp_cspm_monitor = {
    for k, c in var.gcp_connectors : k => {
      offeringType = "CspmMonitorGcp"
      nativeCloudConnection = {
        workloadIdentityProviderId = c.offerings.cspm_monitor.workload_identity_provider_id
        serviceAccountEmailAddress = c.offerings.cspm_monitor.service_account_email_address
      }
    } if c.offerings.cspm_monitor != null
  }

  gcp_defender_cspm = {
    for k, c in var.gcp_connectors : k => { for key, value in {
      offeringType = "DefenderCspmGcp"
      ciemDiscovery = c.offerings.defender_cspm.ciem_discovery == null ? null : { for a, b in {
        workloadIdentityProviderId  = c.offerings.defender_cspm.ciem_discovery.workload_identity_provider_id
        serviceAccountEmailAddress  = c.offerings.defender_cspm.ciem_discovery.service_account_email_address
        azureActiveDirectoryAppName = c.offerings.defender_cspm.ciem_discovery.azure_active_directory_app_name
        enableAuditLogIngestion     = c.offerings.defender_cspm.ciem_discovery.audit_log_ingestion_enabled
      } : a => b if b != null }
      ciem = c.offerings.defender_cspm.ciem == null ? null : { for a, b in {
        ciemOidc = c.offerings.defender_cspm.ciem.oidc == null ? null : {
          workloadIdentityProviderId = c.offerings.defender_cspm.ciem.oidc.workload_identity_provider_id
          serviceAccountEmailAddress = c.offerings.defender_cspm.ciem.oidc.service_account_email_address
        }
        logCollectionOidc = c.offerings.defender_cspm.ciem.log_collection_oidc == null ? null : {
          workloadIdentityProviderId = c.offerings.defender_cspm.ciem.log_collection_oidc.workload_identity_provider_id
          serviceAccountEmailAddress = c.offerings.defender_cspm.ciem.log_collection_oidc.service_account_email_address
        }
        gcpAuditLogIngestion = c.offerings.defender_cspm.ciem.audit_log_ingestion == null ? null : { for x, y in {
          provisioningType = c.offerings.defender_cspm.ciem.audit_log_ingestion.provisioning_type
          resourceSets = length(c.offerings.defender_cspm.ciem.audit_log_ingestion.pub_sub_subscription_names) == 0 ? null : [
            for n in c.offerings.defender_cspm.ciem.audit_log_ingestion.pub_sub_subscription_names : { pubSubSubscriptionName = n }
          ]
          resourceNamePrefix = c.offerings.defender_cspm.ciem.audit_log_ingestion.resource_name_prefix
        } : x => y if y != null }
      } : a => b if b != null }
      vmScanners = c.offerings.defender_cspm.vm_scanners == null ? null : {
        enabled       = c.offerings.defender_cspm.vm_scanners.enabled
        configuration = { scanningMode = "Default", exclusionTags = c.offerings.defender_cspm.vm_scanners.exclusion_tags }
      }
      dataSensitivityDiscovery = c.offerings.defender_cspm.data_sensitivity_discovery == null ? null : { for a, b in {
        enabled                    = c.offerings.defender_cspm.data_sensitivity_discovery.enabled
        workloadIdentityProviderId = c.offerings.defender_cspm.data_sensitivity_discovery.workload_identity_provider_id
        serviceAccountEmailAddress = c.offerings.defender_cspm.data_sensitivity_discovery.service_account_email_address
      } : a => b if b != null }
      mdcContainersImageAssessment = c.offerings.defender_cspm.mdc_containers_image_assessment == null ? null : { for a, b in {
        enabled                    = c.offerings.defender_cspm.mdc_containers_image_assessment.enabled
        workloadIdentityProviderId = c.offerings.defender_cspm.mdc_containers_image_assessment.workload_identity_provider_id
        serviceAccountEmailAddress = c.offerings.defender_cspm.mdc_containers_image_assessment.service_account_email_address
        securityFindingsEnabled    = c.offerings.defender_cspm.mdc_containers_image_assessment.security_findings_enabled
      } : a => b if b != null }
      mdcContainersAgentlessDiscoveryK8s = c.offerings.defender_cspm.mdc_containers_agentless_discovery_k8s == null ? null : { for a, b in {
        enabled                    = c.offerings.defender_cspm.mdc_containers_agentless_discovery_k8s.enabled
        workloadIdentityProviderId = c.offerings.defender_cspm.mdc_containers_agentless_discovery_k8s.workload_identity_provider_id
        serviceAccountEmailAddress = c.offerings.defender_cspm.mdc_containers_agentless_discovery_k8s.service_account_email_address
      } : a => b if b != null }
    } : key => value if value != null } if c.offerings.defender_cspm != null
  }

  gcp_defender_for_servers = {
    for k, c in var.gcp_connectors : k => { for key, value in {
      offeringType = "DefenderForServersGcp"
      defenderForServers = {
        workloadIdentityProviderId = c.offerings.defender_for_servers.workload_identity_provider_id
        serviceAccountEmailAddress = c.offerings.defender_for_servers.service_account_email_address
      }
      subPlan = c.offerings.defender_for_servers.sub_plan == null ? null : { type = c.offerings.defender_for_servers.sub_plan }
      arcAutoProvisioning = c.offerings.defender_for_servers.arc_auto_provisioning == null ? null : { for a, b in {
        enabled = c.offerings.defender_for_servers.arc_auto_provisioning.enabled
        configuration = { for x, y in {
          proxy            = c.offerings.defender_for_servers.arc_auto_provisioning.proxy
          privateLinkScope = c.offerings.defender_for_servers.arc_auto_provisioning.private_link_scope_id
        } : x => y if y != null }
      } : a => b if b != {} }
      vaAutoProvisioning = c.offerings.defender_for_servers.vulnerability_assessment_auto_provisioning == null ? null : {
        enabled       = c.offerings.defender_for_servers.vulnerability_assessment_auto_provisioning.enabled
        configuration = { type = c.offerings.defender_for_servers.vulnerability_assessment_auto_provisioning.type }
      }
      mdeAutoProvisioning = c.offerings.defender_for_servers.mde_auto_provisioning == null ? null : {
        enabled = c.offerings.defender_for_servers.mde_auto_provisioning.enabled
      }
      vmScanners = c.offerings.defender_for_servers.vm_scanners == null ? null : {
        enabled       = c.offerings.defender_for_servers.vm_scanners.enabled
        configuration = { scanningMode = "Default", exclusionTags = c.offerings.defender_for_servers.vm_scanners.exclusion_tags }
      }
    } : key => value if value != null } if c.offerings.defender_for_servers != null
  }

  gcp_defender_for_containers = {
    for k, c in var.gcp_connectors : k => { for key, value in {
      offeringType = "DefenderForContainersGcp"
      nativeCloudConnection = c.offerings.defender_for_containers.native_cloud_connection == null ? null : {
        workloadIdentityProviderId = c.offerings.defender_for_containers.native_cloud_connection.workload_identity_provider_id
        serviceAccountEmailAddress = c.offerings.defender_for_containers.native_cloud_connection.service_account_email_address
      }
      dataPipelineNativeCloudConnection = c.offerings.defender_for_containers.data_pipeline_native_cloud_connection == null ? null : {
        workloadIdentityProviderId = c.offerings.defender_for_containers.data_pipeline_native_cloud_connection.workload_identity_provider_id
        serviceAccountEmailAddress = c.offerings.defender_for_containers.data_pipeline_native_cloud_connection.service_account_email_address
      }
      installationMethod                  = c.offerings.defender_for_containers.installation_method
      securityGatingEnabled               = c.offerings.defender_for_containers.security_gating_enabled
      containerAntiMalwareEnabled         = c.offerings.defender_for_containers.container_anti_malware_enabled
      enableAuditLogsAutoProvisioning     = c.offerings.defender_for_containers.audit_logs_auto_provisioning
      enableDefenderAgentAutoProvisioning = c.offerings.defender_for_containers.defender_agent_auto_provisioning
      enablePolicyAgentAutoProvisioning   = c.offerings.defender_for_containers.policy_agent_auto_provisioning
      mdcContainersImageAssessment = c.offerings.defender_for_containers.mdc_containers_image_assessment == null ? null : { for a, b in {
        enabled                    = c.offerings.defender_for_containers.mdc_containers_image_assessment.enabled
        workloadIdentityProviderId = c.offerings.defender_for_containers.mdc_containers_image_assessment.workload_identity_provider_id
        serviceAccountEmailAddress = c.offerings.defender_for_containers.mdc_containers_image_assessment.service_account_email_address
        securityFindingsEnabled    = c.offerings.defender_for_containers.mdc_containers_image_assessment.security_findings_enabled
      } : a => b if b != null }
      mdcContainersAgentlessDiscoveryK8s = c.offerings.defender_for_containers.mdc_containers_agentless_discovery_k8s == null ? null : { for a, b in {
        enabled                    = c.offerings.defender_for_containers.mdc_containers_agentless_discovery_k8s.enabled
        workloadIdentityProviderId = c.offerings.defender_for_containers.mdc_containers_agentless_discovery_k8s.workload_identity_provider_id
        serviceAccountEmailAddress = c.offerings.defender_for_containers.mdc_containers_agentless_discovery_k8s.service_account_email_address
      } : a => b if b != null }
      vmScanners = c.offerings.defender_for_containers.vm_scanners == null ? null : {
        enabled       = c.offerings.defender_for_containers.vm_scanners.enabled
        configuration = { scanningMode = "Default", exclusionTags = c.offerings.defender_for_containers.vm_scanners.exclusion_tags }
      }
    } : key => value if value != null } if c.offerings.defender_for_containers != null
  }

  gcp_defender_for_databases = {
    for k, c in var.gcp_connectors : k => { for key, value in {
      offeringType = "DefenderForDatabasesGcp"
      arcAutoProvisioning = c.offerings.defender_for_databases.arc_auto_provisioning == null ? null : { for a, b in {
        enabled = c.offerings.defender_for_databases.arc_auto_provisioning.enabled
        configuration = { for x, y in {
          proxy            = c.offerings.defender_for_databases.arc_auto_provisioning.proxy
          privateLinkScope = c.offerings.defender_for_databases.arc_auto_provisioning.private_link_scope_id
        } : x => y if y != null }
      } : a => b if b != {} }
      defenderForDatabasesArcAutoProvisioning = c.offerings.defender_for_databases.defender_for_databases_arc_auto_provisioning == null ? null : {
        workloadIdentityProviderId = c.offerings.defender_for_databases.defender_for_databases_arc_auto_provisioning.workload_identity_provider_id
        serviceAccountEmailAddress = c.offerings.defender_for_databases.defender_for_databases_arc_auto_provisioning.service_account_email_address
      }
    } : key => value if value != null } if c.offerings.defender_for_databases != null
  }

  # --- connectors --------------------------------------------------------------------------------
  # One map of everything the azapi_resource needs, whatever the environment.

  aws = {
    for k, c in var.aws_connectors : k => {
      environment          = "AWS"
      hierarchy_identifier = c.account_id
      location             = lower(replace(coalesce(c.location, var.location), " ", ""))
      tags                 = merge(var.tags, c.tags)
      environment_data = { for key, value in {
        environmentType = "AwsAccount"
        regions         = length(c.regions) == 0 ? null : c.regions
        scanInterval    = c.scan_interval_hours
        # One of two shapes, or neither. A tuple and one() rather than a nested conditional, whose
        # branches would have to share a type.
        organizationalData = one([
          for o in [
            c.organization == null ? null : { for a, b in {
              organizationMembershipType = "Organization"
              stacksetName               = c.organization.stackset_name
              excludedAccountIds         = length(c.organization.excluded_account_ids) == 0 ? null : c.organization.excluded_account_ids
            } : a => b if b != null },
            c.parent_account_id == null ? null : {
              organizationMembershipType = "Member"
              parentHierarchyId          = c.parent_account_id
            },
          ] : o if o != null
        ])
      } : key => value if value != null }
      offerings = [
        for o in [
          try(local.aws_cspm_monitor[k], null),
          try(local.aws_defender_cspm[k], null),
          try(local.aws_defender_for_servers[k], null),
          try(local.aws_defender_for_containers[k], null),
          try(local.aws_defender_for_databases[k], null),
        ] : o if o != null
      ]
    }
  }

  gcp = {
    for k, c in var.gcp_connectors : k => {
      environment          = "GCP"
      hierarchy_identifier = coalesce(c.hierarchy_identifier, c.project_number)
      location             = lower(replace(coalesce(c.location, var.location), " ", ""))
      tags                 = merge(var.tags, c.tags)
      environment_data = { for key, value in {
        environmentType = "GcpProject"
        projectDetails = { for a, b in {
          projectNumber = c.project_number
          projectId     = c.project_id
        } : a => b if b != null }
        scanInterval = c.scan_interval_hours
        organizationalData = one([
          for o in [
            c.organization == null ? null : { for a, b in {
              organizationMembershipType = "Organization"
              serviceAccountEmailAddress = c.organization.service_account_email_address
              workloadIdentityProviderId = c.organization.workload_identity_provider_id
              excludedProjectNumbers     = length(c.organization.excluded_project_numbers) == 0 ? null : c.organization.excluded_project_numbers
            } : a => b if b != null },
            c.member == null ? null : {
              organizationMembershipType = "Member"
              parentHierarchyId          = c.member.parent_hierarchy_id
              managementProjectNumber    = c.member.management_project_number
            },
          ] : o if o != null
        ])
      } : key => value if value != null }
      offerings = [
        for o in [
          try(local.gcp_cspm_monitor[k], null),
          try(local.gcp_defender_cspm[k], null),
          try(local.gcp_defender_for_servers[k], null),
          try(local.gcp_defender_for_containers[k], null),
          try(local.gcp_defender_for_databases[k], null),
        ] : o if o != null
      ]
    }
  }

  # environmentType spells GitHub and GitLab differently from environmentName, as the API does.
  devops_environment_type = { AzureDevOps = "AzureDevOpsScope", Github = "GithubScope", GitLab = "GitlabScope" }

  devops = {
    for k, c in var.devops_connectors : k => {
      environment          = c.environment
      hierarchy_identifier = c.hierarchy_identifier
      location             = lower(replace(coalesce(c.location, var.location), " ", ""))
      tags                 = merge(var.tags, c.tags)
      environment_data     = { environmentType = local.devops_environment_type[c.environment] }
      offerings            = [{ offeringType = "CspmMonitor${c.environment}" }]
    }
  }

  connectors = merge(local.aws, local.gcp, local.devops)

  # --- DevOps configuration ----------------------------------------------------------------------

  devops_configurations = {
    for k, c in var.devops_connectors : k => {
      management = c.configuration.management
      body = {
        properties = { for key, value in {
          autoDiscovery         = c.configuration.auto_discovery == null ? null : (c.configuration.auto_discovery ? "Enabled" : "Disabled")
          topLevelInventoryList = length(c.configuration.top_level_inventory) == 0 ? null : c.configuration.top_level_inventory
          agentlessConfiguration = c.configuration.agentless == null ? null : { for a, b in {
            agentlessEnabled       = c.configuration.agentless.enabled ? "Enabled" : "Disabled"
            agentlessAutoDiscovery = c.configuration.agentless.auto_discovery == null ? null : (c.configuration.agentless.auto_discovery ? "Enabled" : "Disabled")
            scanners               = length(c.configuration.agentless.scanners) == 0 ? null : c.configuration.agentless.scanners
            inventoryListType      = c.configuration.agentless.inventory_list_type
            inventoryList          = length(c.configuration.agentless.inventory) == 0 ? null : [for i in c.configuration.agentless.inventory : { inventoryKind = i.kind, value = i.value }]
          } : a => b if b != null }
        } : key => value if value != null }
      }
    } if c.configuration != null
  }

  # --- Azure DevOps inventory --------------------------------------------------------------------
  # Organisations, projects and repositories flattened to one map each, keyed by their path under the
  # connector, with the actionableRemediation body (pull request annotations) for each.

  ado_orgs = merge([
    for k, c in var.devops_connectors : {
      for org, o in c.azure_devops_orgs : "${k}/${org}" => {
        connector   = k
        type        = "azureDevOpsOrgs"
        path        = "azureDevOpsOrgs/${org}"
        annotations = o.pull_request_annotations
      } if o.pull_request_annotations != null
    }
  ]...)

  ado_projects = merge(flatten([
    for k, c in var.devops_connectors : [
      for org, o in c.azure_devops_orgs : {
        for project, p in o.projects : "${k}/${org}/${project}" => {
          connector   = k
          type        = "azureDevOpsOrgs/projects"
          path        = "azureDevOpsOrgs/${org}/projects/${project}"
          annotations = p.pull_request_annotations
        } if p.pull_request_annotations != null
      }
    ]
  ])...)

  ado_repos = merge(flatten([
    for k, c in var.devops_connectors : [
      for org, o in c.azure_devops_orgs : [
        for project, p in o.projects : {
          for repo, r in p.repos : "${k}/${org}/${project}/${repo}" => {
            connector   = k
            type        = "azureDevOpsOrgs/projects/repos"
            path        = "azureDevOpsOrgs/${org}/projects/${project}/repos/${repo}"
            annotations = r.pull_request_annotations
          } if r.pull_request_annotations != null
        }
      ]
    ]
  ])...)

  ado_inventory = {
    for key, item in merge(local.ado_orgs, local.ado_projects, local.ado_repos) : key => merge(item, {
      body = {
        properties = {
          actionableRemediation = { for a, b in {
            state = item.annotations.enabled ? "Enabled" : "Disabled"
            categoryConfigurations = length(item.annotations.categories) == 0 ? null : [
              for category, severity in item.annotations.categories : { category = category, minimumSeverityLevel = severity }
            ]
            branchConfiguration = item.annotations.branch_names == null && item.annotations.annotate_default_branch == null ? null : { for x, y in {
              branchNames           = item.annotations.branch_names
              annotateDefaultBranch = item.annotations.annotate_default_branch == null ? null : (item.annotations.annotate_default_branch ? "Enabled" : "Disabled")
            } : x => y if y != null }
            inheritFromParentState = item.annotations.inherit_from_parent == null ? null : (item.annotations.inherit_from_parent ? "Enabled" : "Disabled")
          } : a => b if b != null }
        }
      }
    })
  }
}

resource "azapi_resource" "connector" {
  for_each = local.connectors

  type      = "Microsoft.Security/securityConnectors@${var.connector_api_version}"
  name      = each.key
  parent_id = var.resource_group_id
  location  = each.value.location
  tags      = each.value.tags

  body = {
    properties = { for key, value in {
      environmentName     = each.value.environment
      hierarchyIdentifier = each.value.hierarchy_identifier
      environmentData     = each.value.environment_data
      offerings           = each.value.offerings
    } : key => value if value != null }
  }

  response_export_values = {
    hierarchy_identifier_trial_end_date = "properties.hierarchyIdentifierTrialEndDate"
    workload_identity_pool_id           = "properties.environmentData.projectDetails.workloadIdentityPoolId"
  }

  # Match offerings by type, not position, when comparing with what the service returns: a connector
  # has at most one offering of each type, and the order the service lists them in is not documented.
  list_unique_id_property = { "properties.offerings" = "offeringType" }

  # The bodies carry no nulls (see the top of this file), so this only guards against a future edit.
  ignore_null_property      = true
  schema_validation_enabled = var.schema_validation_enabled

  retry = local.retry

  timeouts {
    create = var.timeouts.create
    read   = var.timeouts.read
    update = var.timeouts.update
    delete = var.timeouts.delete
  }
}

# management = "create": the DevOps configuration is created here, with the one-time OAuth code in the
# write-only sensitive_body. The code is sent on create and again only when its version (from the
# non-ephemeral devops_authorization_code_versions) changes, because an OAuth code can be exchanged
# once. for_each comes from devops_connectors, never from the codes, which may be ephemeral. Destroying this deletes the configuration, which
# offboards the connector's organisations or groups.
resource "azapi_resource" "devops_configuration" {
  for_each = { for k, c in local.devops_configurations : k => c if c.management == "create" }

  type      = "Microsoft.Security/securityConnectors/devops@${var.devops_api_version}"
  name      = "default"
  parent_id = azapi_resource.connector[each.key].id

  body = each.value.body

  # The code may be ephemeral, and an ephemeral value can only go into a write-only argument. A
  # missing code is refused at plan by the devops_connectors validation.
  sensitive_body = {
    properties = {
      authorization = {
        code = var.devops_authorization_codes[each.key]
      }
    }
  }

  sensitive_body_version = {
    "properties.authorization.code" = lookup(var.devops_authorization_code_versions, each.key, "1")
  }

  # Agentless inventory entries are unique by kind and value.
  list_unique_id_property = { "properties.agentlessConfiguration.inventoryList" = "inventoryKind, value" }

  response_export_values = {
    provisioning_state = "properties.provisioningState"
    status_message     = "properties.provisioningStatusMessage"
  }

  ignore_null_property      = true
  schema_validation_enabled = var.schema_validation_enabled

  retry = local.retry

  timeouts {
    create = var.timeouts.create
    read   = var.timeouts.read
    update = var.timeouts.update
    delete = var.timeouts.delete
  }
}

# management = "update": the configuration already exists (the portal's Authorize step created it),
# and this changes only the properties set here. A PATCH, as Microsoft's own example for changing a
# configuration is, because the stored OAuth authorisation is never sent back: azapi_update_resource
# would PUT the whole configuration without it, which the API documents only for onboarding with a
# fresh code. Sent again whenever the body changes; destroying it leaves the configuration as it is.
resource "azapi_resource_action" "devops_configuration" {
  for_each = { for k, c in local.devops_configurations : k => c if c.management == "update" }

  type        = "Microsoft.Security/securityConnectors/devops@${var.devops_api_version}"
  resource_id = "${azapi_resource.connector[each.key].id}/devops/default"
  method      = "PATCH"

  body = each.value.body

  retry = local.retry

  timeouts {
    create = var.timeouts.create
    read   = var.timeouts.read
    update = var.timeouts.update
    delete = var.timeouts.delete
  }
}

# Reads each portal-authorised configuration at plan, so a missing configuration or an authorisation
# that has stopped working shows up in the checks before the PATCH runs. Not taken from the PATCH
# response: the PATCH is a long-running operation whose final response is the operation status. The
# id is built from the inputs rather than taken from the connector resource, because Terraform defers
# a data source that refers to a resource with pending changes until apply. A configuration that does
# not exist reads as exists = false instead of failing the plan.
data "azapi_resource" "devops_configuration" {
  for_each = { for k, c in local.devops_configurations : k => c if c.management == "update" }

  type             = "Microsoft.Security/securityConnectors/devops@${var.devops_api_version}"
  resource_id      = "${var.resource_group_id}/providers/Microsoft.Security/securityConnectors/${each.key}/devops/default"
  ignore_not_found = true

  response_export_values = {
    provisioning_state = "properties.provisioningState"
    status_message     = "properties.provisioningStatusMessage"
  }

  retry = local.retry
}

# Pull request annotation settings on Azure DevOps organisations, projects and repositories that the
# connector has discovered, by PATCH, as Microsoft's examples and guidance do. The API has no DELETE
# for these, so destroying one leaves its last setting in place.
resource "azapi_resource_action" "azure_devops_inventory" {
  for_each = local.ado_inventory

  type        = "Microsoft.Security/securityConnectors/devops/${each.value.type}@${var.devops_api_version}"
  resource_id = "${azapi_resource.connector[each.value.connector].id}/devops/default/${each.value.path}"
  method      = "PATCH"

  body = each.value.body

  retry = local.retry

  timeouts {
    create = var.timeouts.create
    read   = var.timeouts.read
    update = var.timeouts.update
    delete = var.timeouts.delete
  }

  depends_on = [azapi_resource.devops_configuration, azapi_resource_action.devops_configuration]
}
