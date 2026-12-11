variable "res_prefix" {
  type        = string
  description = "Enter your prefix for resource naming rule"
}

variable "rg_name" {
  type        = string
  description = "Enter the resource group name"
}

variable "location" {
  type        = string
  description = "Enter the Azure region"
  default     = "Japan East"
}

variable "tags" {
  type        = map(any)
  description = "Enter tags for the resource group if necessary"
  default     = {}
}

variable "my_ip" {
  type        = string
  description = "Enter your global IP address (allowed to RDP to the bastion)"
}

variable "enable_public_access" {
  type        = bool
  description = "Allow HTTPS access to Automation Suite (gateway VM public IP) from the internet"
  default     = false
}

### Network

variable "vnet_address" {
  type        = string
  description = "Enter your VNet address space"
  default     = "10.1.0.0/16"
}

variable "public_subnet_address" {
  type        = string
  description = "Subnet for the VMs with a public IP address (bastion, gateway)"
  default     = "10.1.0.0/24"
}

variable "private_subnet_address" {
  type        = string
  description = "Subnet for the VMs without a public IP address (Automation Suite nodes, SQL Server, PostgreSQL, NFS). Outbound traffic is routed to the gateway VM"
  default     = "10.1.1.0/24"
}

variable "internal_domain" {
  type        = string
  description = "Internal DNS domain served by the gateway VM (dnsmasq) for the SQL Server / PostgreSQL / NFS VMs"
  default     = "lab.test"
}

### VMs (common)

variable "vm_username" {
  type        = string
  description = "Enter an admin user name of the VMs"
}

variable "vm_password" {
  type        = string
  description = "Enter an admin password of the VMs"
  sensitive   = true
}

variable "as_fqdn" {
  type        = string
  description = "Enter a FQDN for Automation Suite (lowercase only)"
}

variable "availability_zones" {
  type        = list(string)
  description = "Availability zones to spread the nodes (one server node per zone). The infrastructure VMs are deployed to the first zone"
  default     = ["1", "2", "3"]
}

variable "rhel_image_sku" {
  type        = string
  description = "SKU of the RHEL image (publisher: RedHat, offer: RHEL). Automation Suite 2.2610.0 supports RHEL 8.8/8.9/8.10/9.2/9.4/9.5/9.6/9.7/10.0"
  default     = "97-gen2"
}

### Automation Suite nodes

variable "server_vm_size" {
  type        = string
  description = "Enter the VM size for server nodes"
  default     = "Standard_D32ls_v5"
}

variable "number_of_server_nodes" {
  type        = number
  description = "Number of server nodes (3 or more). UiPath recommends an odd number for etcd quorum"
  default     = 3

  validation {
    condition     = var.number_of_server_nodes >= 3 && var.number_of_server_nodes <= 9
    error_message = "number_of_server_nodes must be between 3 and 9 (private IP .11 - .19)."
  }
}

variable "agent_vm_size" {
  type        = string
  description = "Enter the VM size for agent nodes (not dedicated to Automation Suite Robots). Standard_D32ls_v5: 32 vCPU / 64 GiB"
  default     = "Standard_D32ls_v5"
}

variable "number_of_agent_nodes" {
  type        = number
  description = "Number of agent nodes (not dedicated to Automation Suite Robots, 0 to disable)"
  default     = 1

  validation {
    condition     = var.number_of_agent_nodes >= 0 && var.number_of_agent_nodes <= 49
    error_message = "number_of_agent_nodes must be between 0 and 49 (private IP .51 - .99)."
  }
}

variable "asrobot_vm_size" {
  type        = string
  description = "Enter the VM size for Automation Suite Robots agent nodes"
  default     = "Standard_D16ls_v5"
}

variable "number_of_asrobot_nodes" {
  type        = number
  description = "Number of dedicated agent nodes for Automation Suite Robots (0 to disable)"
  default     = 2
}

variable "cluster_disk_size" {
  type        = number
  description = "Cluster disk size in GB (/var/lib/rancher, /var/lib/kubelet, /opt/UiPathAutomationSuite). Used by all node types (server / agent / AS Robots)"
  default     = 256
}

variable "etcd_disk_size" {
  type        = number
  description = "etcd disk size in GB (server nodes only). Premium SSD 64 GB (P6) is used to meet 240 IOPS"
  default     = 64
}

variable "data_disk_size" {
  type        = number
  description = "Data disk size in GB (server nodes only)"
  default     = 512
}

variable "ceph_disk_size" {
  type        = number
  description = "Raw disk size in GB for the in-cluster objectstore (Ceph, server nodes only)"
  default     = 512
}

variable "package_cache_disk_size" {
  type        = number
  description = "Package cache disk size in GB (Automation Suite Robots nodes only, 15 GB or more, calculator: 35 GB). Premium SSD 64 GB (P6) is billed for 33-64 GB"
  default     = 64
}

### Infrastructure VMs (instead of managed services)

variable "gateway_vm_size" {
  type        = string
  description = "VM size of the gateway VM (HAProxy load balancer / dnsmasq DNS / NAT)"
  default     = "Standard_D2s_v5"
}

variable "sql_vm_size" {
  type        = string
  description = "VM size of the SQL Server VM"
  default     = "Standard_D8s_v5"
}

variable "sql_data_disk_size" {
  type        = number
  description = "Data disk size in GB of the SQL Server VM (mounted on /mssql)"
  default     = 256
}

variable "postgres_vm_size" {
  type        = string
  description = "VM size of the PostgreSQL VM"
  default     = "Standard_D4s_v5"
}

variable "postgres_data_disk_size" {
  type        = number
  description = "Data disk size in GB of the PostgreSQL VM (mounted on /var/lib/pgsql, calculator: 228 GB / 600 IOPS). Premium SSD 256 GB (P15) provides 1100 IOPS"
  default     = 256
}

variable "nfs_vm_size" {
  type        = string
  description = "VM size of the NFS server VM"
  default     = "Standard_D4ls_v5"
}

variable "nfs_data_disk_size" {
  type        = number
  description = "Data disk size in GB of the NFS server VM (mounted on /export, calculator: 450 GB for Studio Web). The backup export is also placed on this disk"
  default     = 1024
}
