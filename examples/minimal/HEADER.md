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
