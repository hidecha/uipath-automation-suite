variable "res_prefix" {
  type        = string
  description = "Enter your prefix for resource naming rule"
}

variable "rg_name" {
  type        = string
  description = "Enter your resource group name"
}

variable "location" {
  type        = string
  description = "Enter a location to deploy your resources on Azure"
  default     = "Japan East"
}

variable "tags" {
  type        = map(any)
  description = "Enter tags for resources to deploy if necessary"
}

variable "my_ip" {
  type        = string
  description = "Enter your global IP address"
}

variable "vnet_address" {
  type        = string
  description = "Enter your VNET address space"
}

variable "subnet_address" {
  type        = string
  description = "Enter your subnet address space"
}

variable "vm_username" {
  type        = string
  description = "Enter an admin user name of VMs"
}

variable "vm_password" {
  type        = string
  description = "Enter an admin password of VMs"
  sensitive   = true
}

variable "client_hostname" {
  type        = string
  description = "Enter a client VM hostname"
}

variable "sql_hostname" {
  type        = string
  description = "Enter a hostname of Azure SQL Server"
}

variable "sql_username" {
  type        = string
  description = "Enter an admin user name of Azure SQL Server"
}

variable "sql_password" {
  type        = string
  description = "Enter an admin password of Azure SQL Server"
  sensitive   = true
}

variable "storage_account" {
  type        = string
  description = "Enter a name of Storage Account"
}

variable "redis_hostname" {
  type        = string
  description = "Enter a name of Azure Redis Cache"
}

variable "aks_fqdn" {
  type        = string
  description = "Enter a FQDN of AKS for Automation Suite"
}

variable "aks_service_cidr" {
  type        = string
  description = "Enter the Kubernetes service CIDR for AKS (must not overlap with the VNet)"
}

variable "aks_dns_ip" {
  type        = string
  description = "Enter the cluster DNS service IP address (must be within aks_service_cidr)"
}

variable "aks_node_size" {
  type        = string
  description = "Enter your AKS Node size"
}

variable "asrobot_node_size" {
  type        = string
  description = "Enter the VM size for the AS Robot node pool"
  default     = "Standard_D16ls_v5"
}

variable "kubernetes_version" {
  type        = string
  description = "Enter the Kubernetes version for AKS"
  default     = "1.37"
}

variable "aks_sku_tier" {
  type        = string
  description = "AKS pricing tier (Free, Standard or Premium). Use Standard or higher for an uptime SLA"
  default     = "Free"

  validation {
    condition     = contains(["Free", "Standard", "Premium"], var.aks_sku_tier)
    error_message = "aks_sku_tier must be Free, Standard or Premium."
  }
}

variable "availability_zones" {
  type        = list(string)
  description = "Availability zones for the AKS node pools. Set to [] in regions without zone support"
  default     = ["1", "2", "3"]
}

variable "number_of_cpu_nodes" {
  type        = number
  description = "Number of CPU nodes in the AKS default node pool"
  default     = 3
}

variable "number_of_asrobot_nodes" {
  type        = number
  description = "Number of dedicated AKS nodes for Automation Suite Serverless Robot"
  default     = 2
}

variable "enable_public_access" {
  type        = bool
  description = "Enable public access for AKS cluster (assigns a public IP to the load balancer)"
  default     = false
}

variable "postgres_hostname" {
  type        = string
  description = "Enter a hostname of Azure Database for PostgreSQL Flexible Server"
}

variable "postgres_username" {
  type        = string
  description = "Enter an admin user name of PostgreSQL"
}

variable "postgres_password" {
  type        = string
  description = "Enter an admin password of PostgreSQL"
  sensitive   = true
}

variable "postgres_version" {
  type        = string
  description = "Enter the PostgreSQL major version (Automation Suite 2.2610 supports 12-16)"
  default     = "16"
}

variable "postgres_storage_size" {
  type        = number
  description = "Enter the PostgreSQL storage size in GB"
  default     = 128
}

variable "postgres_sku" {
  type        = string
  description = "Enter the PostgreSQL SKU name"
  default     = "GP_Standard_D4ds_v6"
}

variable "postgres_subnet_address" {
  type        = string
  description = "Enter the subnet address space for PostgreSQL delegated subnet"
}
