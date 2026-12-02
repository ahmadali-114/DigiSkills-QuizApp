locals {
  name_prefix = "${var.project_name}-${var.environment}"
}

# Azure resource modules are added incrementally. The next module creates the
# platform resource group, virtual network, subnets, route tables, and NSGs.
