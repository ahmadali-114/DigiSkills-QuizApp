output "name_prefix" {
  description = "Naming prefix used by DigiQuiz Azure resources."
  value       = local.name_prefix
}

output "platform_resource_group_name" {
  description = "Resource group for the DigiQuiz development platform."
  value       = azurerm_resource_group.platform.name
}

output "virtual_network_id" {
  description = "Resource ID of the DigiQuiz development virtual network."
  value       = azurerm_virtual_network.platform.id
}

output "subnet_ids" {
  description = "Subnet IDs consumed by Container Apps, MySQL, and private endpoints."
  value = {
    application_gateway = azurerm_subnet.application_gateway.id
    aks_system          = azurerm_subnet.aks_system.id
    aks_workload        = azurerm_subnet.aks_workload.id
    mysql               = azurerm_subnet.mysql.id
    private_endpoints   = azurerm_subnet.private_endpoints.id
    container_apps      = azurerm_subnet.container_apps.id
  }
}

output "nat_gateway_public_ip" {
  description = "Static outbound public IP address used by AKS node subnets."
  value       = azurerm_public_ip.nat_gateway.ip_address
}

output "container_registry_login_server" {
  description = "ACR login server used by CI/CD and AKS image pulls."
  value       = azurerm_container_registry.platform.login_server
}

output "key_vault_uri" {
  description = "Key Vault URI used by future secret-management components."
  value       = azurerm_key_vault.platform.vault_uri
}

output "mysql_server_fqdn" {
  description = "Private DNS name for the DigiQuiz MySQL Flexible Server."
  value       = azurerm_mysql_flexible_server.platform.fqdn
}

output "container_apps_environment_id" {
  description = "Container Apps environment where the DigiQuiz web and API apps will run."
  value       = azurerm_container_app_environment.platform.id
}

output "database_initializer_job_name" {
  description = "Manual Container Apps Job that safely initializes the private DigiQuiz database."
  value       = azurerm_container_app_job.database_initializer.name
}

output "api_internal_fqdn" {
  description = "Private API hostname, reachable only by Container Apps in this environment."
  value       = azurerm_container_app.api.ingress[0].fqdn
}

output "web_application_url" {
  description = "Public HTTPS URL for the deployed DigiQuiz web tier."
  value       = "https://${azurerm_container_app.web.ingress[0].fqdn}"
}
