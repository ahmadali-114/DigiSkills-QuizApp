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
  description = "Subnet IDs consumed by later AKS, MySQL, and private-endpoint modules."
  value = {
    application_gateway = azurerm_subnet.application_gateway.id
    aks_system          = azurerm_subnet.aks_system.id
    aks_workload        = azurerm_subnet.aks_workload.id
    mysql               = azurerm_subnet.mysql.id
    private_endpoints   = azurerm_subnet.private_endpoints.id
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

output "aks_cluster_name" {
  description = "AKS cluster name used by Azure CLI and kubectl."
  value       = azurerm_kubernetes_cluster.platform.name
}

output "aks_cluster_id" {
  description = "Resource ID of the DigiQuiz AKS cluster."
  value       = azurerm_kubernetes_cluster.platform.id
}

output "aks_oidc_issuer_url" {
  description = "OIDC issuer used by future Kubernetes workload identities."
  value       = azurerm_kubernetes_cluster.platform.oidc_issuer_url
}
