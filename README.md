# DigiQuiz Azure Platform

This repository contains the DigiQuiz application and its Azure platform definition.

## Phase 2 target

The existing two-container application is being upgraded from a single VM deployment to an Azure platform using Terraform, Azure Container Registry, Azure Kubernetes Service, Azure Key Vault, private Azure Database for MySQL, GitHub Actions, and Azure Monitor.

High availability and cross-region disaster recovery are intentionally out of scope for the first platform release. The infrastructure will still be modular so that those capabilities can be added later.

## Repository layout

- `app-tier/` - Node.js API and database business logic.
- `web-tier/` - Node.js web/API gateway and admin UI.
- `sql/` - MySQL schema and seed data.
- `infra/` - Terraform for Azure infrastructure.
- `k8s/` - Kubernetes manifests or Helm chart (added in a later phase).
- `.github/workflows/` - CI/CD workflows (added in a later phase).

## Terraform state

Terraform state is stored remotely in a private Azure Storage container using Microsoft Entra ID authentication. State files, plans, and variable files are excluded from Git.

Never commit passwords, connection strings, client secrets, `.env` files, `terraform.tfvars`, or Terraform state.
