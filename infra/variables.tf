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
  default     = "eastus"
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

variable "tags" {
  description = "Tags applied to all supported Azure resources."
  type        = map(string)
  default = {
    project     = "digiquiz"
    environment = "dev"
    managed_by  = "terraform"
  }
}
