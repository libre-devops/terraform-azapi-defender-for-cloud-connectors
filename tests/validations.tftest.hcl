# Every input validation, one run each, against a mocked azapi provider. Each run's variables are the
# smallest change from a valid configuration that should be refused at plan.
#
# Needs Terraform 1.11.4 or later to run: 1.11.0's mock provider mishandles write-only arguments.

mock_provider "azapi" {
  override_during = plan

  mock_resource "azapi_resource" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001/providers/Microsoft.Security/securityConnectors/mock"
    }
  }
}

variables {
  resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-eun-tst-001"
  location          = "northeurope"
}

run "resource_group_id_must_be_a_resource_group" {
  command = plan

  variables {
    resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
  }

  expect_failures = [var.resource_group_id]
}

run "location_must_not_be_empty" {
  command = plan

  variables {
    location = " "
  }

  expect_failures = [var.location]
}

run "connector_api_version_must_be_an_api_version" {
  command = plan

  variables {
    connector_api_version = "latest"
  }

  expect_failures = [var.connector_api_version]
}

run "devops_api_version_must_be_an_api_version" {
  command = plan

  variables {
    devops_api_version = "2025-3-1"
  }

  expect_failures = [var.devops_api_version]
}

run "aws_connector_names_must_be_resource_name_safe" {
  command = plan

  variables {
    aws_connectors = { "aws ldo 001" = { account_id = "123456789012"

    offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_account_id_must_be_twelve_digits" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "12345"

    offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_parent_account_id_must_be_twelve_digits" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"
      parent_account_id = "management"
    offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_excluded_account_ids_must_be_twelve_digits" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"
      organization = { excluded_account_ids = ["dev"] }
    offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_connector_is_organisation_or_member_not_both" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"
      organization      = {}
      parent_account_id = "210987654321"
    offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_regions_must_be_region_codes" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"
      regions = ["Europe (London)"]
    offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_scan_interval_must_be_whole_hours" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"
      scan_interval_hours = 1.5
    offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_scan_interval_must_be_at_most_a_day" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"
      scan_interval_hours = 25
    offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_connector_needs_an_offering" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"

    offerings = {} } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_role_arns_must_be_iam_role_arns" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"

    offerings = { cspm_monitor = { cloud_role_arn = "CspmMonitorAws" } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_sub_plan_must_be_p1_or_p2" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"

      offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" }
    defender_for_servers = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws", sub_plan = "P3" } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_vulnerability_assessment_type_is_constrained" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"

      offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" }
    defender_for_servers = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws", vulnerability_assessment_auto_provisioning = { type = "tvm" } } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_containers_installation_method_is_constrained" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"

      offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" }
    defender_for_containers = { installation_method = "Manifest" } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_kube_audit_retention_must_be_whole_days" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"

      offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" }
    defender_for_containers = { kube_audit_retention_days = 0 } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_cloudtrail_provisioning_type_is_constrained" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"

      offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" }
    defender_cspm = { ciem = { cloud_trail_audit_log_ingestion = { provisioning_type = "Automatic", deployment_region = "eu-west-2" } } } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_cloudtrail_bring_your_own_needs_resource_sets" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"

      offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" }
    defender_cspm = { ciem = { cloud_trail_audit_log_ingestion = { provisioning_type = "BringYourOwn" } } } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "aws_cloudtrail_auto_provisioning_needs_a_region" {
  command = plan

  variables {
    aws_connectors = { aws-ldo-001 = { account_id = "123456789012"

      offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" }
    defender_cspm = { ciem = { cloud_trail_audit_log_ingestion = { provisioning_type = "AutoProvisioning" } } } } } }
  }

  expect_failures = [var.aws_connectors]
}

run "gcp_connector_names_must_be_resource_name_safe" {
  command = plan

  variables {
    gcp_connectors = { "gcp/ldo" = { project_number = "123456789012"

    offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com" } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_project_number_must_be_digits" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "ldo-prd-001"

    offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com" } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_project_id_must_be_a_project_id" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "123456789012"
      project_id = "LDO_PRD"
    offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com" } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_hierarchy_identifier_must_be_digits" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "123456789012"
      hierarchy_identifier = "organizations/998877665544"
    offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com" } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_excluded_project_numbers_must_be_digits" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "123456789012"
      organization = { service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com", workload_identity_provider_id = "auto-provisioner", excluded_project_numbers = ["ldo-dev"] }
    offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com" } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_connector_is_organisation_or_member_not_both" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "123456789012"
      organization = { service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com", workload_identity_provider_id = "auto-provisioner" }
      member       = { parent_hierarchy_id = "1", management_project_number = "2" }
    offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com" } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_scan_interval_must_be_at_least_an_hour" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "123456789012"
      scan_interval_hours = 0
    offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com" } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_connector_needs_an_offering" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "123456789012"

    offerings = {} } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_service_accounts_must_be_email_addresses" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "123456789012"

    offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm" } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_sub_plan_must_be_p1_or_p2" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "123456789012"

      offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com" }
    defender_for_servers = { workload_identity_provider_id = "dfs", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com", sub_plan = "Plan1" } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_vulnerability_assessment_type_is_constrained" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "123456789012"

      offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com" }
    defender_for_servers = { workload_identity_provider_id = "dfs", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com", vulnerability_assessment_auto_provisioning = { type = "MDVM" } } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_containers_installation_method_is_constrained" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "123456789012"

      offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com" }
    defender_for_containers = { installation_method = "helm" } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_audit_log_provisioning_type_is_constrained" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "123456789012"

      offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com" }
    defender_cspm = { ciem = { audit_log_ingestion = { provisioning_type = "Auto", resource_name_prefix = "mdc" } } } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_audit_log_bring_your_own_needs_subscriptions" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "123456789012"

      offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com" }
    defender_cspm = { ciem = { audit_log_ingestion = { provisioning_type = "BringYourOwn" } } } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "gcp_audit_log_manual_provisioning_needs_a_prefix" {
  command = plan

  variables {
    gcp_connectors = { gcp-ldo-001 = { project_number = "123456789012"

      offerings = { cspm_monitor = { workload_identity_provider_id = "cspm", service_account_email_address = "microsoft-defender-cspm@ldo-prd-001.iam.gserviceaccount.com" }
    defender_cspm = { ciem = { audit_log_ingestion = { provisioning_type = "ManualProvisioning" } } } } } }
  }

  expect_failures = [var.gcp_connectors]
}

run "devops_connector_names_must_be_resource_name_safe" {
  command = plan

  variables {
    devops_connectors = { "gh ldo" = { environment = "Github" } }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_environment_is_spelled_as_the_api_spells_it" {
  command = plan

  variables {
    devops_connectors = { "gh-ldo-001" = { environment = "GitHub" } }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_connectors_must_be_in_a_devops_region" {
  command = plan

  variables {
    devops_connectors = { "gh-ldo-001" = { environment = "Github", location = "francecentral" } }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_region_check_uses_the_module_location" {
  command = plan

  variables {
    location          = "westus2"
    devops_connectors = { "gh-ldo-001" = { environment = "Github" } }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_management_is_create_or_update" {
  command = plan

  variables {
    devops_connectors = { "gh-ldo-001" = { environment = "Github", configuration = { management = "import" } } }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_top_level_inventory_entries_must_not_be_empty" {
  command = plan

  variables {
    devops_connectors = { "gh-ldo-001" = { environment = "Github", configuration = { top_level_inventory = [""] } } }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_agentless_scanning_is_not_for_gitlab" {
  command = plan

  variables {
    devops_connectors = { "gh-ldo-001" = { environment = "GitLab", configuration = { agentless = {} } } }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_agentless_inventory_list_type_is_constrained" {
  command = plan

  variables {
    devops_connectors = { "gh-ldo-001" = { environment = "Github", configuration = { agentless = { inventory_list_type = "Include" } } } }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_agentless_inventory_kind_must_match_the_connector" {
  command = plan

  variables {
    devops_connectors = { "gh-ldo-001" = { environment = "Github", configuration = { agentless = { inventory = [{ kind = "AzureDevOpsProject", value = "platform" }] } } } }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_azure_devops_orgs_are_for_azure_devops_only" {
  command = plan

  variables {
    devops_connectors = { "gh-ldo-001" = { environment = "Github", azure_devops_orgs = { contoso = {} } } }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_annotation_categories_are_constrained" {
  command = plan

  variables {
    devops_connectors = { "ado-ldo-001" = { environment = "AzureDevOps", azure_devops_orgs = { contoso = { pull_request_annotations = { categories = { Terraform = "High" } } } } } }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_annotation_severities_are_constrained" {
  command = plan

  variables {
    devops_connectors = { "ado-ldo-001" = { environment = "AzureDevOps", azure_devops_orgs = { contoso = { projects = { platform = { repos = { infra = { pull_request_annotations = { categories = { IaC = "Critical" } } } } } } } } } }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_create_mode_needs_a_code" {
  command = plan

  variables {
    devops_connectors = { "ado-ldo-001" = { environment = "AzureDevOps", configuration = { management = "create" } } }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_codes_need_a_create_mode_connector" {
  command = plan

  variables {
    devops_connectors          = { "ado-ldo-001" = { environment = "AzureDevOps" } }
    devops_authorization_codes = { "ado-ldo-001" = "00000000000000000000" }
  }

  expect_failures = [var.devops_connectors]
}

run "devops_codes_must_not_be_empty" {
  command = plan

  variables {
    devops_connectors          = { "ado-ldo-001" = { environment = "AzureDevOps", configuration = { management = "create" } } }
    devops_authorization_codes = { "ado-ldo-001" = " " }
  }

  expect_failures = [var.devops_authorization_codes]
}

run "devops_code_versions_need_a_create_mode_connector" {
  command = plan

  variables {
    devops_connectors                  = { "ado-ldo-001" = { environment = "AzureDevOps" } }
    devops_authorization_code_versions = { "ado-ldo-001" = "2" }
  }

  expect_failures = [var.devops_authorization_code_versions]
}

run "devops_code_versions_must_not_be_empty" {
  command = plan

  variables {
    devops_connectors                  = { "ado-ldo-001" = { environment = "AzureDevOps", configuration = { management = "create" } } }
    devops_authorization_codes         = { "ado-ldo-001" = "00000000000000000000" }
    devops_authorization_code_versions = { "ado-ldo-001" = "" }
  }

  expect_failures = [var.devops_authorization_code_versions]
}

run "connector_names_are_unique_across_environments" {
  command = plan

  variables {
    aws_connectors = { shared = { account_id = "123456789012"

    offerings = { cspm_monitor = { cloud_role_arn = "arn:aws:iam::123456789012:role/CspmMonitorAws" } } } }
    devops_connectors = { "shared" = { environment = "Github" } }
  }

  expect_failures = [var.devops_connectors]
}
