# Azure infrastructure

Terraform in this directory provisions the DigiQuiz Azure platform.

## State backend

State is stored in the Azure Storage account created during bootstrap:

- Resource group: `rg-digiquiz-tfstate-eastus`
- Storage account: `digiquiztfstate3931`
- Blob container: `tfstate`
- State key: `digiquiz-dev.tfstate`

The backend uses Microsoft Entra ID authentication. It does not use or store storage account access keys.

## Initialize from Azure Cloud Shell

```bash
cd infra
terraform init \
  -backend-config="resource_group_name=rg-digiquiz-tfstate-eastus" \
  -backend-config="storage_account_name=digiquiztfstate3931" \
  -backend-config="container_name=tfstate" \
  -backend-config="key=digiquiz-dev.tfstate" \
  -backend-config="use_azuread_auth=true"
```

Run `terraform plan` before every apply. Do not run `terraform apply` until the plan has been reviewed and the cost-impacting resources are approved.

## First platform module

The first module creates the development platform resource group, a virtual
network (`10.20.0.0/16`), five dedicated subnets, and an AKS workload NSG.
It deliberately does **not** create AKS, NAT Gateway, Application Gateway,
MySQL, Key Vault, Front Door, or any public endpoint yet.

## Explicit AKS outbound access

The NAT module creates one Standard NAT Gateway and one static Standard public
IP, associated only with the AKS system and workload subnets. It is required
before private AKS node pools are created because implicit default outbound
access is disabled. NAT Gateway is billable, so its Terraform plan must be
reviewed before apply.
