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

variable "tags" {
  description = "Tags applied to all supported Azure resources."
  type        = map(string)
  default = {
    project     = "digiquiz"
    environment = "dev"
    managed_by  = "terraform"
  }
}
