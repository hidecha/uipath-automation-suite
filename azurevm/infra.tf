### Infrastructure VMs (RHEL) instead of managed services
##
##   sql01 : SQL Server 2022 on Linux     (instead of Azure SQL Database)
##   pg01  : PostgreSQL 16                (instead of Azure Database for PostgreSQL)
##   nfs01 : NFS server (NFS v4.1)        (instead of Azure Files NFS)
##
## Each VM has one data disk on LUN 0. The middleware is installed manually
## (see the article). They are resolved as <dns_name>.<internal_domain> by the
## gateway VM (dnsmasq).
##
## NOTE: Each VM is a single instance in the first availability zone.

locals {
  infra_zone = length(var.availability_zones) > 0 ? var.availability_zones[0] : null

  infra_vms = {
    sql01 = { dns_name = "sql", size = var.sql_vm_size, disk_size = var.sql_data_disk_size, ip = cidrhost(var.private_subnet_address, 21) }
    pg01  = { dns_name = "pg", size = var.postgres_vm_size, disk_size = var.postgres_data_disk_size, ip = cidrhost(var.private_subnet_address, 22) }
    nfs01 = { dns_name = "nfs", size = var.nfs_vm_size, disk_size = var.nfs_data_disk_size, ip = cidrhost(var.private_subnet_address, 23) }
  }
}

resource "azurerm_network_interface" "infra_nic" {
  for_each = local.infra_vms

  name                           = "${var.res_prefix}-${each.key}-nic"
  location                       = azurerm_resource_group.resource_group.location
  resource_group_name            = azurerm_resource_group.resource_group.name
  accelerated_networking_enabled = true
  dns_servers                    = [local.gateway_ip]

  ip_configuration {
    name                          = "ipconfig"
    subnet_id                     = azurerm_subnet.private.id
    private_ip_address_allocation = "Static"
    private_ip_address            = each.value.ip
  }

  # Tags may be added by Azure Policy (e.g. inherited from the resource group)
  lifecycle {
    ignore_changes = [tags]
  }
}

resource "azurerm_linux_virtual_machine" "infra" {
  for_each = local.infra_vms

  name                  = "${var.res_prefix}-${each.key}"
  location              = azurerm_resource_group.resource_group.location
  resource_group_name   = azurerm_resource_group.resource_group.name
  network_interface_ids = [azurerm_network_interface.infra_nic[each.key].id]
  size                  = each.value.size
  zone                  = local.infra_zone

  computer_name                   = lower("${var.res_prefix}-${each.key}")
  admin_username                  = var.vm_username
  admin_password                  = var.vm_password
  disable_password_authentication = false

  os_disk {
    name                 = "${var.res_prefix}-${each.key}-osdisk"
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
    disk_size_gb         = 64
  }

  source_image_reference {
    publisher = "RedHat"
    offer     = "RHEL"
    sku       = var.rhel_image_sku
    version   = "latest"
  }

  # Tags may be added by Azure Policy (e.g. inherited from the resource group)
  lifecycle {
    ignore_changes = [tags]
  }
}

resource "azurerm_managed_disk" "infra_disk" {
  for_each = local.infra_vms

  name                 = "${var.res_prefix}-${each.key}-data"
  location             = azurerm_resource_group.resource_group.location
  resource_group_name  = azurerm_resource_group.resource_group.name
  storage_account_type = "Premium_LRS"
  create_option        = "Empty"
  disk_size_gb         = each.value.disk_size
  zone                 = local.infra_zone

  # Tags may be added by Azure Policy (e.g. inherited from the resource group)
  lifecycle {
    ignore_changes = [tags]
  }
}

resource "azurerm_virtual_machine_data_disk_attachment" "infra_disk_attach" {
  for_each = local.infra_vms

  managed_disk_id    = azurerm_managed_disk.infra_disk[each.key].id
  virtual_machine_id = azurerm_linux_virtual_machine.infra[each.key].id
  lun                = 0
  caching            = "None"
}
