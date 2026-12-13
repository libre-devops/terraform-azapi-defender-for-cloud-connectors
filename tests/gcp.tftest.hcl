# GCP connectors against a mocked azapi provider: no cloud, no credentials, nothing billed. azapi
# validates every body against its embedded schema while these run.
#
# Needs Terraform 1.11.4 or later to run: 1.11.0's mock provider mishandles write-only arguments.

mock_provider "azapi" {
  override_during = plan

  mock_resource "azapi_resource" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001/providers/Microsoft.Security/securityConnectors/mock"
      output = {
        hierarchy_identifier_trial_end_date = null
        workload_identity_pool_id           = "6c78da41157548d3b1d8b3c72effdf8c"
      }
    }
  }
}

variables {
  resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001"
  location          = "northeurope"
  tags              = { environment = "tst" }
}

run "a_project_connector_uses_the_project_number_as_hierarchy_identifier" {
  command = plan

  variables {
    gcp_connectors = {
      gcp-ldo-prd-001 = {
        project_number      = "123456789012"
        project_id          = "ldo-prd-001"
        scan_interval_hours = 12
        offerings = {
          cspm_monitor = {
            workload_identity_provider_id = "cspm"
            service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com"
          }
        }
      }
    }
  }

  assert {
    condition = jsonencode(azapi_resource.connector["gcp-ldo-prd-001"].body) == jsonencode({
      properties = {
        environmentName     = "GCP"
        hierarchyIdentifier = "123456789012"
        environmentData = {
          environmentType = "GcpProject"
          projectDetails  = { projectNumber = "123456789012", projectId = "ldo-prd-001" }
          scanInterval    = 12
        }
        offerings = [{
          offeringType = "CspmMonitorGcp"
          nativeCloudConnection = {
            workloadIdentityProviderId = "cspm"
            serviceAccountEmailAddress = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com"
          }
        }]
      }
    })
    error_message = "A GCP project connector sends the project, the scan interval and the CSPM monitor offering."
  }

  assert {
    condition     = output.gcp_workload_identity_pool_ids["gcp-ldo-prd-001"] == "6c78da41157548d3b1d8b3c72effdf8c"
    error_message = "The workload identity pool id the service reports is exported for the gcloud setup."
  }
}

run "an_organisation_connector_sends_its_organisation_data" {
  command = plan

  variables {
    gcp_connectors = {
      gcp-ldo-org-001 = {
        project_number       = "123456789012"
        project_id           = "ldo-mgmt-001"
        hierarchy_identifier = "998877665544"
        organization = {
          service_account_email_address = "mdc-onboarding-sa@ldo-mgmt-001.iam.gserviceaccount.com"
          workload_identity_provider_id = "auto-provisioner"
          excluded_project_numbers      = ["111111111111"]
        }
        offerings = {
          cspm_monitor = {
            workload_identity_provider_id = "cspm"
            service_account_email_address = "microsoft-defender-cspm@ldo-mgmt-001.iam.gserviceaccount.com"
          }
        }
      }
    }
  }

  assert {
    condition     = azapi_resource.connector["gcp-ldo-org-001"].body.properties.hierarchyIdentifier == "998877665544"
    error_message = "hierarchy_identifier overrides the project number."
  }

  assert {
    condition = jsonencode(azapi_resource.connector["gcp-ldo-org-001"].body.properties.environmentData.organizationalData) == jsonencode({
      organizationMembershipType = "Organization"
      serviceAccountEmailAddress = "mdc-onboarding-sa@ldo-mgmt-001.iam.gserviceaccount.com"
      workloadIdentityProviderId = "auto-provisioner"
      excludedProjectNumbers     = ["111111111111"]
    })
    error_message = "An organisation connector sends membership type Organization with its service account, provider and exclusions."
  }
}

run "a_member_project_connector_names_its_organisation" {
  command = plan

  variables {
    gcp_connectors = {
      gcp-ldo-mbr-001 = {
        project_number = "222222222222"
        member = {
          parent_hierarchy_id       = "998877665544"
          management_project_number = "123456789012"
        }
        offerings = {
          cspm_monitor = {
            workload_identity_provider_id = "cspm"
            service_account_email_address = "microsoft-defender-cspm@ldo-mgmt-001.iam.gserviceaccount.com"
          }
        }
      }
    }
  }

  assert {
    condition = jsonencode(azapi_resource.connector["gcp-ldo-mbr-001"].body.properties.environmentData) == jsonencode({
      environmentType = "GcpProject"
      projectDetails  = { projectNumber = "222222222222" }
      organizationalData = {
        organizationMembershipType = "Member"
        parentHierarchyId          = "998877665544"
        managementProjectNumber    = "123456789012"
      }
    })
    error_message = "A member project connector sends membership type Member with its organisation and management project."
  }
}

run "every_gcp_offering_is_built_in_the_apis_field_names" {
  command = plan

  variables {
    gcp_connectors = {
      gcp-ldo-prd-002 = {
        project_number = "123456789012"
        project_id     = "ldo-prd-002"
        offerings = {
          cspm_monitor = {
            workload_identity_provider_id = "cspm"
            service_account_email_address = "microsoft-defender-cspm@ldo-prd-002.iam.gserviceaccount.com"
          }
          defender_cspm = {
            ciem_discovery = {
              workload_identity_provider_id   = "ciem-discovery"
              service_account_email_address   = "microsoft-defender-ciem@ldo-prd-002.iam.gserviceaccount.com"
              azure_active_directory_app_name = "mciem-gcp-oidc-app"
            }
            ciem = {
              oidc = {
                workload_identity_provider_id = "ciem-oidc"
                service_account_email_address = "microsoft-defender-ciem@ldo-prd-002.iam.gserviceaccount.com"
              }
              audit_log_ingestion = {
                provisioning_type          = "BringYourOwn"
                pub_sub_subscription_names = ["projects/ldo-prd-002/subscriptions/mdc-audit-logs"]
              }
            }
            vm_scanners = { exclusion_tags = { scan = "false" } }
            data_sensitivity_discovery = {
              workload_identity_provider_id = "data-security-posture-storage"
              service_account_email_address = "mdc-data-sec-posture-storage@ldo-prd-002.iam.gserviceaccount.com"
            }
            mdc_containers_image_assessment = {
              workload_identity_provider_id = "containers"
              service_account_email_address = "mdc-containers-k8s-operator@ldo-prd-002.iam.gserviceaccount.com"
              security_findings_enabled     = false
            }
            mdc_containers_agentless_discovery_k8s = {
              workload_identity_provider_id = "containers"
              service_account_email_address = "mdc-containers-k8s-operator@ldo-prd-002.iam.gserviceaccount.com"
            }
          }
          defender_for_servers = {
            workload_identity_provider_id = "defender-for-servers"
            service_account_email_address = "microsoft-defender-for-servers@ldo-prd-002.iam.gserviceaccount.com"
            sub_plan                      = "P1"
            arc_auto_provisioning         = { proxy = "http://proxy.example.com:3128" }
            mde_auto_provisioning         = { enabled = false }
            vm_scanners                   = {}
          }
          defender_for_containers = {
            native_cloud_connection = {
              workload_identity_provider_id = "containers"
              service_account_email_address = "mdc-containers-k8s-operator@ldo-prd-002.iam.gserviceaccount.com"
            }
            data_pipeline_native_cloud_connection = {
              workload_identity_provider_id = "containers-streams"
              service_account_email_address = "ms-defender-containers-stream@ldo-prd-002.iam.gserviceaccount.com"
            }
            installation_method              = "Helm"
            audit_logs_auto_provisioning     = true
            defender_agent_auto_provisioning = true
            policy_agent_auto_provisioning   = false
          }
          defender_for_databases = {
            arc_auto_provisioning = {}
            defender_for_databases_arc_auto_provisioning = {
              workload_identity_provider_id = "defender-for-databases-arc-ap"
              service_account_email_address = "microsoft-databases-arc-ap@ldo-prd-002.iam.gserviceaccount.com"
            }
          }
        }
      }
    }
  }

  assert {
    condition     = output.connectors["gcp-ldo-prd-002"].offering_types == ["CspmMonitorGcp", "DefenderCspmGcp", "DefenderForServersGcp", "DefenderForContainersGcp", "DefenderForDatabasesGcp"]
    error_message = "All five GCP offerings are sent, in a stable order."
  }

  assert {
    condition = jsonencode(azapi_resource.connector["gcp-ldo-prd-002"].body.properties.offerings[1]) == jsonencode({
      offeringType = "DefenderCspmGcp"
      ciemDiscovery = {
        workloadIdentityProviderId  = "ciem-discovery"
        serviceAccountEmailAddress  = "microsoft-defender-ciem@ldo-prd-002.iam.gserviceaccount.com"
        azureActiveDirectoryAppName = "mciem-gcp-oidc-app"
      }
      ciem = {
        ciemOidc = {
          workloadIdentityProviderId = "ciem-oidc"
          serviceAccountEmailAddress = "microsoft-defender-ciem@ldo-prd-002.iam.gserviceaccount.com"
        }
        gcpAuditLogIngestion = {
          provisioningType = "BringYourOwn"
          resourceSets     = [{ pubSubSubscriptionName = "projects/ldo-prd-002/subscriptions/mdc-audit-logs" }]
        }
      }
      vmScanners = { enabled = true, configuration = { scanningMode = "Default", exclusionTags = { scan = "false" } } }
      dataSensitivityDiscovery = {
        enabled                    = true
        workloadIdentityProviderId = "data-security-posture-storage"
        serviceAccountEmailAddress = "mdc-data-sec-posture-storage@ldo-prd-002.iam.gserviceaccount.com"
      }
      mdcContainersImageAssessment = {
        enabled                    = true
        workloadIdentityProviderId = "containers"
        serviceAccountEmailAddress = "mdc-containers-k8s-operator@ldo-prd-002.iam.gserviceaccount.com"
        securityFindingsEnabled    = false
      }
      mdcContainersAgentlessDiscoveryK8s = {
        enabled                    = true
        workloadIdentityProviderId = "containers"
        serviceAccountEmailAddress = "mdc-containers-k8s-operator@ldo-prd-002.iam.gserviceaccount.com"
      }
    })
    error_message = "The GCP Defender CSPM offering carries every feature in the API's names."
  }

  assert {
    condition = jsonencode(azapi_resource.connector["gcp-ldo-prd-002"].body.properties.offerings[2]) == jsonencode({
      offeringType = "DefenderForServersGcp"
      defenderForServers = {
        workloadIdentityProviderId = "defender-for-servers"
        serviceAccountEmailAddress = "microsoft-defender-for-servers@ldo-prd-002.iam.gserviceaccount.com"
      }
      subPlan             = { type = "P1" }
      arcAutoProvisioning = { enabled = true, configuration = { proxy = "http://proxy.example.com:3128" } }
      mdeAutoProvisioning = { enabled = false }
      vmScanners          = { enabled = true, configuration = { scanningMode = "Default", exclusionTags = {} } }
    })
    error_message = "The GCP Defender for Servers offering is built in the API's names."
  }

  assert {
    condition = jsonencode(azapi_resource.connector["gcp-ldo-prd-002"].body.properties.offerings[3]) == jsonencode({
      offeringType = "DefenderForContainersGcp"
      nativeCloudConnection = {
        workloadIdentityProviderId = "containers"
        serviceAccountEmailAddress = "mdc-containers-k8s-operator@ldo-prd-002.iam.gserviceaccount.com"
      }
      dataPipelineNativeCloudConnection = {
        workloadIdentityProviderId = "containers-streams"
        serviceAccountEmailAddress = "ms-defender-containers-stream@ldo-prd-002.iam.gserviceaccount.com"
      }
      installationMethod                  = "Helm"
      enableAuditLogsAutoProvisioning     = true
      enableDefenderAgentAutoProvisioning = true
      enablePolicyAgentAutoProvisioning   = false
    })
    error_message = "The GCP Defender for Containers offering is built in the API's names."
  }

  assert {
    condition = jsonencode(azapi_resource.connector["gcp-ldo-prd-002"].body.properties.offerings[4]) == jsonencode({
      offeringType        = "DefenderForDatabasesGcp"
      arcAutoProvisioning = { enabled = true }
      defenderForDatabasesArcAutoProvisioning = {
        workloadIdentityProviderId = "defender-for-databases-arc-ap"
        serviceAccountEmailAddress = "microsoft-databases-arc-ap@ldo-prd-002.iam.gserviceaccount.com"
      }
    })
    error_message = "The GCP Defender for Databases offering is built in the API's names, and an empty Arc configuration is left out."
  }
}

run "audit_log_ingestion_can_be_provisioned_by_the_service" {
  command = plan

  variables {
    gcp_connectors = {
      gcp-ldo-prd-003 = {
        project_number = "123456789012"
        offerings = {
          defender_cspm = {
            ciem = {
              audit_log_ingestion = { provisioning_type = "ManualProvisioning", resource_name_prefix = "mdc" }
            }
          }
        }
      }
    }
  }

  assert {
    condition = jsonencode(azapi_resource.connector["gcp-ldo-prd-003"].body.properties.offerings) == jsonencode([{
      offeringType = "DefenderCspmGcp"
      ciem         = { gcpAuditLogIngestion = { provisioningType = "ManualProvisioning", resourceNamePrefix = "mdc" } }
    }])
    error_message = "Manual provisioning sends the prefix and no resource sets."
  }

  # This connector leaves foundational CSPM out on purpose, so the check warns.
  expect_failures = [check.aws_and_gcp_connectors_include_foundational_cspm]
}

run "warns_when_foundational_cspm_is_missing" {
  command = plan

  variables {
    gcp_connectors = {
      gcp-ldo-prd-004 = {
        project_number = "123456789012"
        offerings = {
          defender_for_servers = {
            workload_identity_provider_id = "defender-for-servers"
            service_account_email_address = "microsoft-defender-for-servers@ldo-prd-004.iam.gserviceaccount.com"
          }
        }
      }
    }
  }

  expect_failures = [check.aws_and_gcp_connectors_include_foundational_cspm]
}
