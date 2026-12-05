locals {
  name_prefix = "${var.project_name}-${var.environment}"
  # Remove spaces because several Azure global resource names allow only letters
  # and numbers. Including the region prevents name conflicts during migration.
  location_slug       = lower(replace(var.location, " ", ""))
  subscription_suffix = substr(replace(data.azurerm_client_config.current.subscription_id, "-", ""), 0, 8)
}

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "platform" {
  name     = "rg-${local.name_prefix}-${var.location}"
  location = var.location
  tags     = var.tags
}

resource "azurerm_virtual_network" "platform" {
  name                = "vnet-${local.name_prefix}-${var.location}"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  address_space       = [var.vnet_address_space]
  tags                = var.tags
}

resource "azurerm_subnet" "application_gateway" {
  name                            = "snet-appgw"
  resource_group_name             = azurerm_resource_group.platform.name
  virtual_network_name            = azurerm_virtual_network.platform.name
  address_prefixes                = [var.application_gateway_subnet_cidr]
  default_outbound_access_enabled = false
}

resource "azurerm_subnet" "aks_system" {
  name                            = "snet-aks-system"
  resource_group_name             = azurerm_resource_group.platform.name
  virtual_network_name            = azurerm_virtual_network.platform.name
  address_prefixes                = [var.aks_system_subnet_cidr]
  default_outbound_access_enabled = false
}

resource "azurerm_subnet" "aks_workload" {
  name                            = "snet-aks-workload"
  resource_group_name             = azurerm_resource_group.platform.name
  virtual_network_name            = azurerm_virtual_network.platform.name
  address_prefixes                = [var.aks_workload_subnet_cidr]
  default_outbound_access_enabled = false
}

# This subnet is delegated to Azure Database for MySQL Flexible Server. The
# database will have private VNet access and will never receive a public IP.
resource "azurerm_subnet" "mysql" {
  name                            = "snet-mysql"
  resource_group_name             = azurerm_resource_group.platform.name
  virtual_network_name            = azurerm_virtual_network.platform.name
  address_prefixes                = [var.mysql_subnet_cidr]
  default_outbound_access_enabled = false

  delegation {
    name = "mysql-flexible-server"

    service_delegation {
      name = "Microsoft.DBforMySQL/flexibleServers"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/join/action",
      ]
    }
  }
}

# Reserved for ACR, Key Vault, and other private endpoints in a later module.
resource "azurerm_subnet" "private_endpoints" {
  name                              = "snet-private-endpoints"
  resource_group_name               = azurerm_resource_group.platform.name
  virtual_network_name              = azurerm_virtual_network.platform.name
  address_prefixes                  = [var.private_endpoints_subnet_cidr]
  default_outbound_access_enabled   = false
  private_endpoint_network_policies = "Disabled"
}

# Workload-profile Container Apps environments require their own delegated
# subnet. A /23 keeps the environment scalable and allows it to use the
# platform NAT Gateway for controlled outbound traffic.
resource "azurerm_subnet" "container_apps" {
  name                            = "snet-container-apps"
  resource_group_name             = azurerm_resource_group.platform.name
  virtual_network_name            = azurerm_virtual_network.platform.name
  address_prefixes                = [var.container_apps_subnet_cidr]
  default_outbound_access_enabled = false

  delegation {
    name = "container-apps-environment"

    service_delegation {
      name = "Microsoft.App/environments"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/join/action",
      ]
    }
  }
}

resource "azurerm_network_security_group" "aks_workload" {
  name                = "nsg-${local.name_prefix}-aks-workload"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  tags                = var.tags

  security_rule {
    name                       = "allow-appgw-http"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = var.application_gateway_subnet_cidr
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "aks_workload" {
  subnet_id                 = azurerm_subnet.aks_workload.id
  network_security_group_id = azurerm_network_security_group.aks_workload.id
}

# AKS nodes need explicit outbound access to pull images, receive updates, and
# reach Azure control-plane dependencies. NAT Gateway replaces Azure's implicit
# default outbound access and is attached only to AKS node subnets.
resource "azurerm_public_ip" "nat_gateway" {
  name                = "pip-${local.name_prefix}-nat"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.tags
}

resource "azurerm_nat_gateway" "platform" {
  name                    = "nat-${local.name_prefix}-${var.location}"
  location                = azurerm_resource_group.platform.location
  resource_group_name     = azurerm_resource_group.platform.name
  sku_name                = "Standard"
  idle_timeout_in_minutes = 10
  tags                    = var.tags
}

resource "azurerm_nat_gateway_public_ip_association" "platform" {
  nat_gateway_id       = azurerm_nat_gateway.platform.id
  public_ip_address_id = azurerm_public_ip.nat_gateway.id
}

resource "azurerm_subnet_nat_gateway_association" "aks_system" {
  subnet_id      = azurerm_subnet.aks_system.id
  nat_gateway_id = azurerm_nat_gateway.platform.id
}

resource "azurerm_subnet_nat_gateway_association" "aks_workload" {
  subnet_id      = azurerm_subnet.aks_workload.id
  nat_gateway_id = azurerm_nat_gateway.platform.id
}

resource "azurerm_subnet_nat_gateway_association" "container_apps" {
  subnet_id      = azurerm_subnet.container_apps.id
  nat_gateway_id = azurerm_nat_gateway.platform.id
}

# ACR stores immutable DigiQuiz web and app container images. The admin account
# stays disabled: Azure identities receive pull/push access by RBAC instead.
resource "azurerm_container_registry" "platform" {
  name                          = "${var.project_name}${var.environment}${local.location_slug}${local.subscription_suffix}"
  resource_group_name           = azurerm_resource_group.platform.name
  location                      = azurerm_resource_group.platform.location
  sku                           = "Basic"
  admin_enabled                 = false
  public_network_access_enabled = true
  tags                          = var.tags
}

# Key Vault is the sole future location for application secrets. RBAC is used
# instead of legacy access policies so AKS workload identities can be granted
# precise permissions later.
resource "azurerm_key_vault" "platform" {
  # Key Vault names are globally unique but limited to 24 alphanumeric/dash
  # characters. The compact region fragment avoids the soft-deleted East US
  # name while remaining within that limit.
  name                       = "kv${var.project_name}${var.environment}${substr(local.location_slug, 0, 3)}${local.subscription_suffix}"
  location                   = azurerm_resource_group.platform.location
  resource_group_name        = azurerm_resource_group.platform.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  purge_protection_enabled   = false
  soft_delete_retention_days = 7

  public_network_access_enabled = true
  tags                          = var.tags
}

# This assignment lets the bootstrap operator add the initial MySQL password and
# JWT secret through Azure CLI without using Key Vault access policies.
resource "azurerm_role_assignment" "bootstrap_key_vault_secrets" {
  scope                            = azurerm_key_vault.platform.id
  role_definition_name             = "Key Vault Secrets Officer"
  principal_id                     = data.azurerm_client_config.current.object_id
  principal_type                   = "User"
  skip_service_principal_aad_check = true
}

# MySQL VNet integration requires a private DNS zone and a delegated subnet.
# The database endpoint resolves only to a private IP from the DigiQuiz VNet.
resource "azurerm_private_dns_zone" "mysql" {
  name                = "${local.name_prefix}.mysql.database.azure.com"
  resource_group_name = azurerm_resource_group.platform.name
  tags                = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "mysql" {
  name                  = "${local.name_prefix}-mysql-vnet-link"
  resource_group_name   = azurerm_resource_group.platform.name
  private_dns_zone_name = azurerm_private_dns_zone.mysql.name
  virtual_network_id    = azurerm_virtual_network.platform.id
  registration_enabled  = false
  tags                  = var.tags
}

# No high availability is enabled in this phase. The administrator password is
# write-only so Terraform does not retain it in state; it is supplied at apply
# time through TF_VAR_mysql_admin_password and then stored in Key Vault.
resource "azurerm_mysql_flexible_server" "platform" {
  name                              = "mysql-${local.name_prefix}-${local.location_slug}-${local.subscription_suffix}"
  resource_group_name               = azurerm_resource_group.platform.name
  location                          = azurerm_resource_group.platform.location
  administrator_login               = var.mysql_admin_username
  administrator_password_wo         = var.mysql_admin_password
  administrator_password_wo_version = 1
  sku_name                          = var.mysql_sku_name
  version                           = var.mysql_version
  backup_retention_days             = 7
  geo_redundant_backup_enabled      = false
  delegated_subnet_id               = azurerm_subnet.mysql.id
  private_dns_zone_id               = azurerm_private_dns_zone.mysql.id
  public_network_access             = "Disabled"
  tags                              = var.tags

  storage {
    size_gb           = 20
    auto_grow_enabled = true
  }

  depends_on = [azurerm_private_dns_zone_virtual_network_link.mysql]
}

resource "azurerm_mysql_flexible_database" "digiquiz" {
  name                = "digiquiz"
  resource_group_name = azurerm_resource_group.platform.name
  server_name         = azurerm_mysql_flexible_server.platform.name
  charset             = "utf8mb4"
  collation           = "utf8mb4_unicode_ci"
}

# Container Apps sends logs to this workspace. The environment itself has no
# running application yet, so this is only a low-volume observability base.
resource "azurerm_log_analytics_workspace" "platform" {
  name                = "log-${local.name_prefix}-${local.location_slug}"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

# A workload-profile environment supports VNet access and the existing NAT
# Gateway. The front-end will later expose external ingress; the API will use
# internal ingress within this same environment.
resource "azurerm_container_app_environment" "platform" {
  name                           = "cae-${local.name_prefix}-${local.location_slug}"
  location                       = azurerm_resource_group.platform.location
  resource_group_name            = azurerm_resource_group.platform.name
  log_analytics_workspace_id     = azurerm_log_analytics_workspace.platform.id
  infrastructure_subnet_id       = azurerm_subnet.container_apps.id
  internal_load_balancer_enabled = false
  zone_redundancy_enabled        = false

  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }

  tags = var.tags

  depends_on = [azurerm_subnet_nat_gateway_association.container_apps]
}

# Separate identities keep the web tier from reading Key Vault secrets. Both
# identities pull their own immutable image from ACR without an admin password.
resource "azurerm_user_assigned_identity" "container_app_web" {
  name                = "id-${local.name_prefix}-web"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  tags                = var.tags
}

resource "azurerm_user_assigned_identity" "container_app_api" {
  name                = "id-${local.name_prefix}-api"
  location            = azurerm_resource_group.platform.location
  resource_group_name = azurerm_resource_group.platform.name
  tags                = var.tags
}

resource "azurerm_role_assignment" "container_app_web_acr_pull" {
  scope                            = azurerm_container_registry.platform.id
  role_definition_name             = "AcrPull"
  principal_id                     = azurerm_user_assigned_identity.container_app_web.principal_id
  principal_type                   = "ServicePrincipal"
  skip_service_principal_aad_check = true
}

resource "azurerm_role_assignment" "container_app_api_acr_pull" {
  scope                            = azurerm_container_registry.platform.id
  role_definition_name             = "AcrPull"
  principal_id                     = azurerm_user_assigned_identity.container_app_api.principal_id
  principal_type                   = "ServicePrincipal"
  skip_service_principal_aad_check = true
}

# Only the API identity can resolve the MySQL password and JWT secret. The web
# identity is deliberately excluded because it never connects to the database.
resource "azurerm_role_assignment" "container_app_api_key_vault_secrets_user" {
  scope                            = azurerm_key_vault.platform.id
  role_definition_name             = "Key Vault Secrets User"
  principal_id                     = azurerm_user_assigned_identity.container_app_api.principal_id
  principal_type                   = "ServicePrincipal"
  skip_service_principal_aad_check = true
}

# This manual job seeds the private MySQL schema once and creates the restricted
# database account used by the API. It shares the API identity because that
# identity alone is allowed to read database credentials from Key Vault.
resource "azurerm_container_app_job" "database_initializer" {
  name                         = "caj-${local.name_prefix}-db-init"
  location                     = azurerm_resource_group.platform.location
  resource_group_name          = azurerm_resource_group.platform.name
  container_app_environment_id = azurerm_container_app_environment.platform.id
  replica_timeout_in_seconds   = 600
  replica_retry_limit          = 1
  workload_profile_name        = "Consumption"

  manual_trigger_config {
    parallelism              = 1
    replica_completion_count = 1
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.container_app_api.id]
  }

  registry {
    server   = azurerm_container_registry.platform.login_server
    identity = azurerm_user_assigned_identity.container_app_api.id
  }

  secret {
    name                = "mysql-admin-password"
    identity            = azurerm_user_assigned_identity.container_app_api.id
    key_vault_secret_id = "${azurerm_key_vault.platform.vault_uri}secrets/mysql-admin-password"
  }

  secret {
    name                = "mysql-app-password"
    identity            = azurerm_user_assigned_identity.container_app_api.id
    key_vault_secret_id = "${azurerm_key_vault.platform.vault_uri}secrets/mysql-app-password"
  }

  template {
    container {
      name    = "db-init"
      # Pin to the CI-produced commit SHA so a manual re-run is reproducible.
      image   = "${azurerm_container_registry.platform.login_server}/digiquiz-app:64acd8f3d2fc2f7c58ec15f4ccaf200859d6350f"
      cpu     = 0.25
      memory  = "0.5Gi"
      command = ["node"]
      args    = ["db-init.js"]

      env {
        name  = "DB_HOST"
        value = azurerm_mysql_flexible_server.platform.fqdn
      }
      env {
        name  = "DB_PORT"
        value = "3306"
      }
      env {
        name  = "DB_ADMIN_USER"
        value = var.mysql_admin_username
      }
      env {
        name        = "DB_ADMIN_PASSWORD"
        secret_name = "mysql-admin-password"
      }
      env {
        name  = "DB_SSL"
        value = "true"
      }
      env {
        name  = "APP_DB_USER"
        value = "digiquiz_app"
      }
      env {
        name        = "APP_DB_PASSWORD"
        secret_name = "mysql-app-password"
      }
    }
  }

  tags = var.tags

  depends_on = [
    azurerm_role_assignment.container_app_api_acr_pull,
    azurerm_role_assignment.container_app_api_key_vault_secrets_user,
  ]
}

# Private API: only this workload receives database and JWT secrets.
resource "azurerm_container_app" "api" {
  name                         = "digiquiz-api"
  resource_group_name          = azurerm_resource_group.platform.name
  container_app_environment_id = azurerm_container_app_environment.platform.id
  revision_mode                = "Single"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.container_app_api.id]
  }

  registry {
    server   = azurerm_container_registry.platform.login_server
    identity = azurerm_user_assigned_identity.container_app_api.id
  }

  secret {
    name                = "mysql-app-password"
    identity            = azurerm_user_assigned_identity.container_app_api.id
    key_vault_secret_id = "${azurerm_key_vault.platform.vault_uri}secrets/mysql-app-password"
  }

  secret {
    name                = "jwt-secret"
    identity            = azurerm_user_assigned_identity.container_app_api.id
    key_vault_secret_id = "${azurerm_key_vault.platform.vault_uri}secrets/jwt-secret"
  }

  template {
    min_replicas = 1
    max_replicas = 1

    container {
      name   = "api"
      image  = "${azurerm_container_registry.platform.login_server}/digiquiz-app:64acd8f3d2fc2f7c58ec15f4ccaf200859d6350f"
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name  = "NODE_ENV"
        value = "production"
      }
      env {
        name  = "PORT"
        value = "4000"
      }
      env {
        name  = "DB_ENGINE"
        value = "mysql"
      }
      env {
        name  = "DB_HOST"
        value = azurerm_mysql_flexible_server.platform.fqdn
      }
      env {
        name  = "DB_PORT"
        value = "3306"
      }
      env {
        name  = "DB_NAME"
        value = azurerm_mysql_flexible_database.digiquiz.name
      }
      env {
        name  = "DB_USER"
        value = "digiquiz_app"
      }
      env {
        name        = "DB_PASSWORD"
        secret_name = "mysql-app-password"
      }
      env {
        name  = "DB_SSL"
        value = "true"
      }
      env {
        name        = "JWT_SECRET"
        secret_name = "jwt-secret"
      }
      env {
        name  = "JWT_EXPIRES_IN"
        value = "2h"
      }
      env {
        name  = "DB_POOL_SIZE"
        value = "5"
      }
    }
  }

  ingress {
    external_enabled           = false
    target_port                = 4000
    transport                  = "auto"
    allow_insecure_connections = false
    traffic_weight {
      latest_revision = true
      percentage       = 100
    }
  }

  tags = var.tags
  lifecycle { ignore_changes = [secret] }

  depends_on = [
    azurerm_container_app_job.database_initializer,
    azurerm_role_assignment.container_app_api_acr_pull,
    azurerm_role_assignment.container_app_api_key_vault_secrets_user,
  ]
}

# Public web tier: it has no Key Vault or MySQL access and forwards requests to
# the private API by its environment-local Container Apps service name.
resource "azurerm_container_app" "web" {
  name                         = "digiquiz-web"
  resource_group_name          = azurerm_resource_group.platform.name
  container_app_environment_id = azurerm_container_app_environment.platform.id
  revision_mode                = "Single"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.container_app_web.id]
  }

  registry {
    server   = azurerm_container_registry.platform.login_server
    identity = azurerm_user_assigned_identity.container_app_web.id
  }

  template {
    min_replicas = 1
    max_replicas = 1

    container {
      name   = "web"
      image  = "${azurerm_container_registry.platform.login_server}/digiquiz-web:e5770430485f6f6beb7641728af0d928cdd3d828"
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name  = "NODE_ENV"
        value = "production"
      }
      env {
        name  = "PORT"
        value = "8080"
      }
      env {
        name  = "APP_URL"
        value = "http://digiquiz-api"
      }
      env {
        name  = "PUBLIC_API_BASE"
        value = ""
      }
      env {
        name  = "ALLOWED_ORIGIN"
        value = "*"
      }
      env {
        name  = "UPSTREAM_TIMEOUT_MS"
        value = "8000"
      }
      env {
        name  = "SERVE_STATIC_DIR"
        value = "/opt/digiquiz/public"
      }
    }
  }

  ingress {
    external_enabled           = true
    target_port                = 8080
    transport                  = "auto"
    allow_insecure_connections = false
    traffic_weight {
      latest_revision = true
      percentage       = 100
    }
  }

  tags = var.tags

  depends_on = [
    azurerm_container_app.api,
    azurerm_role_assignment.container_app_web_acr_pull,
  ]
}
