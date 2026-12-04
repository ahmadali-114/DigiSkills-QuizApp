# Azure infrastructure

Terraform in this directory provisions the DigiQuiz Azure platform.

## State backend

State is stored in the Azure Storage account created during bootstrap:

- Resource group: `rg-digiquiz-tfstate-eastus`

The application platform is configured for `southeastasia`. The state backend
remains separate in East US so Terraform can safely track the platform during
a regional migration.

The compute layer uses a VNet-integrated Azure Container Apps environment. The
web container will use external ingress, while the API container will use
internal ingress and is the only app allowed to read the MySQL/JWT secrets.

## Image build pipeline

`.github/workflows/build-and-push.yml` uses GitHub Actions OIDC to build the
web and API Dockerfiles and publish immutable commit-SHA tags to ACR. The
workflow identity has only `AcrPush` on this registry; it has no access to the
database, Key Vault, or Container Apps environment.

## Private database initialization

The `caj-digiquiz-dev-db-init` Container Apps Job runs manually inside the
VNet. It seeds `sql/digiquiz.sql`, verifies the three sample quizzes, and
creates the restricted `digiquiz_app` MySQL account. The API uses that account;
the MySQL administrator password is never supplied to the long-running API.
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

## Container Registry and Key Vault

The platform module creates a Basic Azure Container Registry (ACR) for the
DigiQuiz `web` and `app` images, with the admin account disabled. It also
creates an RBAC-enabled Key Vault. Key Vault starts with a seven-day soft-delete
retention period and without purge protection because this is a learning/dev
environment that must be removable after the exercise.

Both services have public network access during the bootstrap stage so that
Cloud Shell and the future GitHub-hosted CI runner can access them through
Microsoft Entra ID and Azure RBAC. Their private endpoints and network lockdown
are added after AKS and the CI identity exist.

## Private MySQL

The MySQL Flexible Server is deployed with VNet integration into the delegated
`snet-mysql` subnet. Its public network access is disabled. A private DNS zone
and VNet link ensure that workloads in the DigiQuiz VNet resolve the database
name to its private address.

The database password is supplied only at apply time through the sensitive
`TF_VAR_mysql_admin_password` environment variable. Terraform uses the Azure
provider's write-only password property, so the password isn't retained in
Terraform state. After creation, store it manually in Key Vault with Azure CLI;
do not put it in a `.tfvars` file, GitHub secret until CI is configured, or a
shell command history.
