variable "project_name" {
  description = "Short lowercase identifier used in Azure resource names."
  type        = string
  default     = "digiquiz"
}

variable "environment" {
  description = "Deployment environment name."
  type        = string
  default     = "dev"
}

variable "location" {
  description = "Azure region for DigiQuiz platform resources."
  type        = string
  default     = "southeastasia"
}

variable "vnet_address_space" {
  description = "CIDR range for the DigiQuiz development virtual network."
  type        = string
  default     = "10.20.0.0/16"
}

variable "application_gateway_subnet_cidr" {
  description = "Dedicated subnet for Application Gateway, added in a later phase."
  type        = string
  default     = "10.20.1.0/24"
}

variable "aks_system_subnet_cidr" {
  description = "Subnet for AKS system node pool."
  type        = string
  default     = "10.20.2.0/24"
}

variable "aks_workload_subnet_cidr" {
  description = "Subnet for AKS workload node pool."
  type        = string
  default     = "10.20.4.0/22"
}

variable "mysql_subnet_cidr" {
  description = "Delegated subnet for private Azure Database for MySQL Flexible Server."
  type        = string
  default     = "10.20.8.0/24"
}

variable "private_endpoints_subnet_cidr" {
  description = "Subnet reserved for private endpoints."
  type        = string
  default     = "10.20.9.0/24"
}

variable "mysql_admin_username" {
  description = "Administrator login for the private MySQL Flexible Server."
  type        = string
  default     = "dqadmin"
}

variable "mysql_admin_password" {
  description = "Write-only MySQL administrator password supplied at apply time, never committed."
  type        = string
  sensitive   = true
}

variable "mysql_sku_name" {
  description = "Azure MySQL Flexible Server SKU for the development platform."
  type        = string
  default     = "B_Standard_B1ms"
}

variable "mysql_version" {
  description = "MySQL Flexible Server engine version supported by the selected Azure region."
  type        = string
  default     = "8.0.21"
}

variable "aks_system_node_vm_size" {
  description = "VM size for the single non-HA AKS system node."
  type        = string
  default     = "Standard_B2s"
}

variable "aks_workload_node_vm_size" {
  description = "VM size for the single non-HA AKS workload node."
  type        = string
  default     = "Standard_B2s"
}

variable "aks_kubernetes_version" {
  description = "Optional AKS version. Null lets Azure select the supported default."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags applied to all supported Azure resources."
  type        = map(string)
  default = {
    project     = "digiquiz"
    environment = "dev"
    managed_by  = "terraform"
  }
}
