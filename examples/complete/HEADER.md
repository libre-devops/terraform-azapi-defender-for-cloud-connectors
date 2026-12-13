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
