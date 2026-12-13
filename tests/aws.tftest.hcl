# AWS connectors against a mocked azapi provider: no cloud, no credentials, nothing billed.
#
# azapi still validates every body against the schema embedded in the provider while these run, so a
# run that passes proves the property names and discriminators for the api-version in use.
#
# Needs Terraform 1.11.4 or later to run: 1.11.0's mock provider mishandles write-only arguments.

mock_provider "azapi" {
  override_during = plan

  mock_resource "azapi_resource" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001/providers/Microsoft.Security/securityConnectors/mock"
      output = {
        hierarchy_identifier_trial_end_date = "2027-01-12T00:00:00Z"
        workload_identity_pool_id           = null
      }
    }
  }
}

variables {
  resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001"
  location          = "North Europe"
  tags              = { environment = "tst" }
}

run "nothing_is_created_by_default" {
  command = plan

  assert {
    condition     = length(azapi_resource.connector) == 0 && length(azapi_resource.devops_configuration) == 0 && length(azapi_resource_action.devops_configuration) == 0 && length(azapi_resource_action.azure_devops_inventory) == 0
    error_message = "With no connectors declared, the module creates nothing."
  }
}

run "a_single_account_connector_follows_the_pass_ids_standard" {
  command = plan

  variables {
    aws_connectors = {
      aws-ldo-prd-001 = {
        account_id = "123456789012"
        tags       = { owner = "platform" }
        offerings = {
          cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" }
        }
      }
    }
  }

  assert {
    condition     = azapi_resource.connector["aws-ldo-prd-001"].type == "Microsoft.Security/securityConnectors@2026-08-01-preview"
    error_message = "Connectors use the connector_api_version default."
  }

  assert {
    condition     = azapi_resource.connector["aws-ldo-prd-001"].parent_id == var.resource_group_id
    error_message = "The connector is created in the resource group passed by id."
  }

  assert {
    condition     = azapi_resource.connector["aws-ldo-prd-001"].location == "northeurope"
    error_message = "The location is normalised from its display name."
  }

  assert {
    condition     = azapi_resource.connector["aws-ldo-prd-001"].tags == tomap({ environment = "tst", owner = "platform" })
    error_message = "The module's tags are merged with the connector's own."
  }

  assert {
    condition = jsonencode(azapi_resource.connector["aws-ldo-prd-001"].body) == jsonencode({
      properties = {
        environmentName     = "AWS"
        hierarchyIdentifier = "123456789012"
        environmentData     = { environmentType = "AwsAccount" }
        offerings = [
          { offeringType = "CspmMonitorAws", nativeCloudConnection = { cloudRoleArn = "arn:aws:iam::123456789012:role/CspmMonitorAws" } },
        ]
      }
    })
    error_message = "A minimal AWS connector sends the account id, the environment type and the CSPM monitor offering, and nothing unset."
  }

  assert {
    condition     = azapi_resource.connector["aws-ldo-prd-001"].list_unique_id_property == tomap({ "properties.offerings" = "offeringType" })
    error_message = "Offerings are matched by type, not position, when compared with what the service returns."
  }

  assert {
    condition     = output.connectors["aws-ldo-prd-001"].offering_types == ["CspmMonitorAws"]
    error_message = "The connectors output lists the offering types sent."
  }

  assert {
    condition     = output.hierarchy_identifier_trial_end_dates["aws-ldo-prd-001"] == "2027-01-12T00:00:00Z"
    error_message = "The trial end date the service reports is exported."
  }
}

run "regions_scan_interval_and_location_override" {
  command = plan

  variables {
    aws_connectors = {
      aws-ldo-prd-002 = {
        account_id          = "123456789012"
        location            = "westeurope"
        regions             = ["eu-west-2", "us-east-1"]
        scan_interval_hours = 6
        offerings = {
          cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" }
        }
      }
    }
  }

  assert {
    condition     = azapi_resource.connector["aws-ldo-prd-002"].location == "westeurope"
    error_message = "A connector's own location overrides the module's."
  }

  assert {
    condition = jsonencode(azapi_resource.connector["aws-ldo-prd-002"].body.properties.environmentData) == jsonencode({
      environmentType = "AwsAccount"
      regions         = ["eu-west-2", "us-east-1"]
      scanInterval    = 6
    })
    error_message = "Regions and the scan interval are sent when set."
  }
}

run "a_management_account_connector_sends_organisation_data" {
  command = plan

  variables {
    aws_connectors = {
      aws-ldo-org-001 = {
        account_id = "123456789012"
        organization = {
          stackset_name        = "DefenderForCloud-Onboarding"
          excluded_account_ids = ["210987654321"]
        }
        offerings = {
          cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" }
        }
      }
    }
  }

  assert {
    condition = jsonencode(azapi_resource.connector["aws-ldo-org-001"].body.properties.environmentData.organizationalData) == jsonencode({
      organizationMembershipType = "Organization"
      stacksetName               = "DefenderForCloud-Onboarding"
      excludedAccountIds         = ["210987654321"]
    })
    error_message = "An organisation connector sends membership type Organization with its StackSet and exclusions."
  }
}

run "a_member_account_connector_names_its_parent" {
  command = plan

  variables {
    aws_connectors = {
      aws-ldo-mbr-001 = {
        account_id        = "210987654321"
        parent_account_id = "123456789012"
        offerings = {
          cspm_monitor = { cloud_role_arn = "arn:aws:iam::210987654321:role/CspmMonitorAws" }
        }
      }
    }
  }

  assert {
    condition = jsonencode(azapi_resource.connector["aws-ldo-mbr-001"].body.properties.environmentData.organizationalData) == jsonencode({
      organizationMembershipType = "Member"
      parentHierarchyId          = "123456789012"
    })
    error_message = "A member connector sends membership type Member with the management account as parent."
  }
}

run "every_aws_offering_is_built_in_the_apis_field_names" {
  command = plan

  variables {
    aws_connectors = {
      aws-ldo-prd-003 = {
        account_id = "123456789012"
        offerings = {
          cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" }
          defender_cspm = {
            vm_scanners                = { cloud_role_arn = "arn:aws:iam::123456789012:role/DefenderForCloud-AgentlessScanner", exclusion_tags = { scan = "false" } }
            data_sensitivity_discovery = { cloud_role_arn = "arn:aws:iam::123456789012:role/SensitiveDataDiscovery" }
            databases_dspm             = { cloud_role_arn = "arn:aws:iam::123456789012:role/DefenderForCloud-DataSecurityPostureDB" }
            ciem = {
              oidc                = { cloud_role_arn = "arn:aws:iam::123456789012:role/CiemOidc", azure_active_directory_app_name = "mciem-aws-oidc-app" }
              log_collection_oidc = { cloud_role_arn = "arn:aws:iam::123456789012:role/CiemLogCollection" }
              cloud_trail_audit_log_ingestion = {
                provisioning_type = "BringYourOwn"
                resource_sets = [{
                  resource_region = "eu-west-2"
                  s3_bucket_arn   = "arn:aws:s3:::cloudtrail-logs"
                  sqs_queue_arn   = "arn:aws:sqs:eu-west-2:123456789012:cloudtrail-events"
                }]
              }
            }
            mdc_containers_image_assessment        = { cloud_role_arn = "arn:aws:iam::123456789012:role/MDCContainersImageAssessmentRole", security_findings_enabled = true }
            mdc_containers_agentless_discovery_k8s = { cloud_role_arn = "arn:aws:iam::123456789012:role/MDCContainersAgentlessDiscoveryK8sRole" }
            serverless_containers                  = {}
            agentless_serverless_posture           = { enabled = false }
          }
          defender_for_servers = {
            cloud_role_arn = "arn:aws:iam::123456789012:role/DefenderForCloud-DefenderForServers"
            sub_plan       = "P2"
            arc_auto_provisioning = {
              cloud_role_arn        = "arn:aws:iam::123456789012:role/DefenderForCloud-ArcAutoProvisioning"
              private_link_scope_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001/providers/Microsoft.HybridCompute/privateLinkScopes/pls-ldo-eun-tst-001"
            }
            vulnerability_assessment_auto_provisioning = {}
            mde_auto_provisioning                      = {}
            vm_scanners                                = { cloud_role_arn = "arn:aws:iam::123456789012:role/DefenderForCloud-AgentlessScanner" }
          }
          defender_for_containers = {
            kubernetes_service_cloud_role_arn         = "arn:aws:iam::123456789012:role/MDCContainersK8sRole"
            kubernetes_data_collection_cloud_role_arn = "arn:aws:iam::123456789012:role/MDCContainersDataCollection"
            cloud_watch_to_kinesis_cloud_role_arn     = "arn:aws:iam::123456789012:role/MDCContainersCloudWatchToKinesis"
            kinesis_to_s3_cloud_role_arn              = "arn:aws:iam::123456789012:role/MDCContainersKinesisToS3"
            installation_method                       = "Arc"
            security_gating_enabled                   = true
            container_anti_malware_enabled            = true
            audit_logs_auto_provisioning              = true
            defender_agent_auto_provisioning          = true
            policy_agent_auto_provisioning            = true
            kube_audit_retention_days                 = 30
            data_collection_external_id               = "00000000-0000-0000-0000-000000000000"
          }
          defender_for_databases = {
            arc_auto_provisioning = { cloud_role_arn = "arn:aws:iam::123456789012:role/DefenderForCloud-ArcAutoProvisioning" }
            rds                   = { cloud_role_arn = "arn:aws:iam::123456789012:role/DefenderForCloud-DefenderForDatabases" }
            databases_dspm        = { enabled = false }
          }
        }
      }
    }
  }

  assert {
    condition     = output.connectors["aws-ldo-prd-003"].offering_types == ["CspmMonitorAws", "DefenderCspmAws", "DefenderForServersAws", "DefenderForContainersAws", "DefenderForDatabasesAws"]
    error_message = "All five AWS offerings are sent, in a stable order."
  }

  assert {
    condition = jsonencode(azapi_resource.connector["aws-ldo-prd-003"].body.properties.offerings[1]) == jsonencode({
      offeringType = "DefenderCspmAws"
      vmScanners = {
        enabled       = true
        cloudRoleArn  = "arn:aws:iam::123456789012:role/DefenderForCloud-AgentlessScanner"
        configuration = { scanningMode = "Default", exclusionTags = { scan = "false" } }
      }
      dataSensitivityDiscovery = { enabled = true, cloudRoleArn = "arn:aws:iam::123456789012:role/SensitiveDataDiscovery" }
      databasesDspm            = { enabled = true, cloudRoleArn = "arn:aws:iam::123456789012:role/DefenderForCloud-DataSecurityPostureDB" }
      ciem = {
        ciemOidc          = { cloudRoleArn = "arn:aws:iam::123456789012:role/CiemOidc", azureActiveDirectoryAppName = "mciem-aws-oidc-app" }
        logCollectionOidc = { cloudRoleArn = "arn:aws:iam::123456789012:role/CiemLogCollection" }
        cloudTrailAuditLogIngestion = {
          provisioningType = "BringYourOwn"
          cloudTrailResourceSets = [{
            resourceRegion = "eu-west-2"
            s3BucketArn    = "arn:aws:s3:::cloudtrail-logs"
            sqsQueueArn    = "arn:aws:sqs:eu-west-2:123456789012:cloudtrail-events"
          }]
        }
      }
      mdcContainersImageAssessment       = { enabled = true, cloudRoleArn = "arn:aws:iam::123456789012:role/MDCContainersImageAssessmentRole", securityFindingsEnabled = true }
      mdcContainersAgentlessDiscoveryK8s = { enabled = true, cloudRoleArn = "arn:aws:iam::123456789012:role/MDCContainersAgentlessDiscoveryK8sRole" }
      serverlessContainers               = { enabled = true }
      agentlessServerlessPosture         = { enabled = false }
    })
    error_message = "The Defender CSPM offering carries every feature in the API's names, defaults enabled to true, and drops what is unset."
  }

  assert {
    condition = jsonencode(azapi_resource.connector["aws-ldo-prd-003"].body.properties.offerings[2]) == jsonencode({
      offeringType       = "DefenderForServersAws"
      defenderForServers = { cloudRoleArn = "arn:aws:iam::123456789012:role/DefenderForCloud-DefenderForServers" }
      subPlan            = { type = "P2" }
      arcAutoProvisioning = {
        enabled       = true
        cloudRoleArn  = "arn:aws:iam::123456789012:role/DefenderForCloud-ArcAutoProvisioning"
        configuration = { privateLinkScope = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001/providers/Microsoft.HybridCompute/privateLinkScopes/pls-ldo-eun-tst-001" }
      }
      vaAutoProvisioning  = { enabled = true, configuration = { type = "TVM" } }
      mdeAutoProvisioning = { enabled = true }
      vmScanners = {
        enabled       = true
        cloudRoleArn  = "arn:aws:iam::123456789012:role/DefenderForCloud-AgentlessScanner"
        configuration = { scanningMode = "Default", exclusionTags = {} }
      }
    })
    error_message = "The Defender for Servers offering is built in the API's names, with TVM as the default vulnerability assessment."
  }

  assert {
    condition = jsonencode(azapi_resource.connector["aws-ldo-prd-003"].body.properties.offerings[3]) == jsonencode({
      offeringType                        = "DefenderForContainersAws"
      kubernetesService                   = { cloudRoleArn = "arn:aws:iam::123456789012:role/MDCContainersK8sRole" }
      kubernetesDataCollection            = { cloudRoleArn = "arn:aws:iam::123456789012:role/MDCContainersDataCollection" }
      cloudWatchToKinesis                 = { cloudRoleArn = "arn:aws:iam::123456789012:role/MDCContainersCloudWatchToKinesis" }
      kinesisToS3                         = { cloudRoleArn = "arn:aws:iam::123456789012:role/MDCContainersKinesisToS3" }
      installationMethod                  = "Arc"
      securityGatingEnabled               = true
      containerAntiMalwareEnabled         = true
      enableAuditLogsAutoProvisioning     = true
      enableDefenderAgentAutoProvisioning = true
      enablePolicyAgentAutoProvisioning   = true
      kubeAuditRetentionTime              = 30
      dataCollectionExternalId            = "00000000-0000-0000-0000-000000000000"
    })
    error_message = "The Defender for Containers offering is built in the API's names."
  }

  assert {
    condition = jsonencode(azapi_resource.connector["aws-ldo-prd-003"].body.properties.offerings[4]) == jsonencode({
      offeringType        = "DefenderForDatabasesAws"
      arcAutoProvisioning = { enabled = true, cloudRoleArn = "arn:aws:iam::123456789012:role/DefenderForCloud-ArcAutoProvisioning" }
      rds                 = { enabled = true, cloudRoleArn = "arn:aws:iam::123456789012:role/DefenderForCloud-DefenderForDatabases" }
      databasesDspm       = { enabled = false }
    })
    error_message = "The Defender for Databases offering is built in the API's names, and an empty Arc configuration is left out."
  }
}

run "cloudtrail_ingestion_can_be_provisioned_by_the_service" {
  command = plan

  variables {
    aws_connectors = {
      aws-ldo-prd-004 = {
        account_id = "123456789012"
        offerings = {
          cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" }
          defender_cspm = {
            ciem = {
              cloud_trail_audit_log_ingestion = {
                provisioning_type    = "AutoProvisioning"
                resource_name_prefix = "mdc"
                deployment_region    = "eu-west-2"
              }
            }
          }
        }
      }
    }
  }

  assert {
    condition = jsonencode(azapi_resource.connector["aws-ldo-prd-004"].body.properties.offerings[1].ciem) == jsonencode({
      cloudTrailAuditLogIngestion = { provisioningType = "AutoProvisioning", resourceNamePrefix = "mdc", deploymentRegion = "eu-west-2" }
    })
    error_message = "Auto provisioning sends the prefix and region and no resource sets."
  }
}

run "an_older_connector_api_version_still_validates_for_the_fields_it_has" {
  command = plan

  variables {
    connector_api_version = "2024-08-01-preview"
    aws_connectors = {
      aws-ldo-prd-005 = {
        account_id          = "123456789012"
        scan_interval_hours = 4
        offerings = {
          cspm_monitor         = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" }
          defender_for_servers = { cloud_role_arn = "arn:aws:iam::123456789012:role/DefenderForCloud-DefenderForServers", sub_plan = "P1" }
        }
      }
    }
  }

  assert {
    condition     = azapi_resource.connector["aws-ldo-prd-005"].type == "Microsoft.Security/securityConnectors@2024-08-01-preview"
    error_message = "connector_api_version moves the connector to another api-version, and a body without newer fields validates against it."
  }
}
