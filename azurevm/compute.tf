### Bastion VM (Windows)

resource "azurerm_public_ip" "bastion_pip" {
  name                = "${var.res_prefix}-bastion-pip"
  location            = azurerm_resource_group.resource_group.location
  resource_group_name = azurerm_resource_group.resource_group.name
  allocation_method   = "Static"
  sku                 = "Standard"

  # Tags may be added by Azure Policy (e.g. inherited from the resource group)
  lifecycle {
    ignore_changes = [tags]
  }
}

resource "azurerm_network_interface" "bastion_nic" {
  name                = "${var.res_prefix}-bastion-nic"
  location            = azurerm_resource_group.resource_group.location
  resource_group_name = azurerm_resource_group.resource_group.name

  # Resolve <as_fqdn> with the gateway VM (dnsmasq)
  dns_servers = [local.gateway_ip]

  ip_configuration {
    name                          = "ipconfig"
    subnet_id                     = azurerm_subnet.public.id
    private_ip_address_allocation = "Static"
    private_ip_address            = local.bastion_ip
    public_ip_address_id          = azurerm_public_ip.bastion_pip.id
  }

  # Tags may be added by Azure Policy (e.g. inherited from the resource group)
  lifecycle {
    ignore_changes = [tags]
  }
}

resource "azurerm_windows_virtual_machine" "bastion_vm" {
  name                  = "${var.res_prefix}-bastion"
  resource_group_name   = azurerm_resource_group.resource_group.name
  location              = azurerm_resource_group.resource_group.location
  size                  = "Standard_D2as_v4"
  computer_name         = "bastion"
  admin_username        = var.vm_username
  admin_password        = var.vm_password
  network_interface_ids = [azurerm_network_interface.bastion_nic.id]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }

  source_image_reference {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2022-datacenter-g2"
    version   = "latest"
  }

  # Tags may be added by Azure Policy (e.g. inherited from the resource group)
  lifecycle {
    ignore_changes = [tags]
  }
}

### Automation Suite nodes (RHEL)

locals {
  # Server nodes: spread across availability zones (round robin).
  # The multi-node HA-ready production profile requires at least 3 server
  # nodes. UiPath recommends an odd number (etcd quorum); 4 nodes still
  # tolerate only 1 node failure. Add agent nodes to scale out the capacity.
  # Private IP: <private subnet>.11 -
  server_nodes = {
    for i in range(var.number_of_server_nodes) : "server${format("%02d", i + 1)}" => {
      size = var.server_vm_size
      zone = length(var.availability_zones) > 0 ? var.availability_zones[i % length(var.availability_zones)] : null
      ip   = cidrhost(var.private_subnet_address, 11 + i)
    }
  }

  # Agent nodes (worker nodes, not dedicated to Automation Suite Robots):
  # spread across availability zones
  # Private IP: <private subnet>.51 -
  agent_nodes = {
    for i in range(var.number_of_agent_nodes) : "agent${format("%02d", i + 1)}" => {
      size = var.agent_vm_size
      zone = length(var.availability_zones) > 0 ? var.availability_zones[i % length(var.availability_zones)] : null
      ip   = cidrhost(var.private_subnet_address, 51 + i)
    }
  }

  # Automation Suite Robots agent nodes: spread across availability zones
  # Private IP: <private subnet>.101 -
  asrobot_nodes = {
    for i in range(var.number_of_asrobot_nodes) : "asrobot${format("%02d", i + 1)}" => {
      size = var.asrobot_vm_size
      zone = length(var.availability_zones) > 0 ? var.availability_zones[i % length(var.availability_zones)] : null
      ip   = cidrhost(var.private_subnet_address, 101 + i)
    }
  }

  all_nodes  = merge(local.server_nodes, local.agent_nodes, local.asrobot_nodes)
  server_ips = { for k, v in local.server_nodes : k => v.ip }
  agent_ips  = { for k, v in local.agent_nodes : k => v.ip }

  # Data disks per node. The LUN is fixed so that the device can be identified
  # on the OS side with /dev/disk/azure/scsi1/lun<N>.
  server_disks = {
    cluster     = { lun = 0, size = var.cluster_disk_size }
    etcd        = { lun = 1, size = var.etcd_disk_size }
    data        = { lun = 2, size = var.data_disk_size }
    objectstore = { lun = 3, size = var.ceph_disk_size }
  }
  agent_disks = {
    cluster = { lun = 0, size = var.cluster_disk_size }
  }
  asrobot_disks = {
    cluster      = { lun = 0, size = var.cluster_disk_size }
    packagecache = { lun = 1, size = var.package_cache_disk_size }
  }

  node_disks = merge(concat(
    [
      for node, n in local.server_nodes : {
        for disk, d in local.server_disks : "${node}-${disk}" => merge(d, { node = node, zone = n.zone })
      }
    ],
    [
      for node, n in local.agent_nodes : {
        for disk, d in local.agent_disks : "${node}-${disk}" => merge(d, { node = node, zone = n.zone })
      }
    ],
    [
      for node, n in local.asrobot_nodes : {
        for disk, d in local.asrobot_disks : "${node}-${disk}" => merge(d, { node = node, zone = n.zone })
      }
    ]
  )...)
}

resource "azurerm_network_interface" "node_nic" {
  for_each = local.all_nodes

  name                           = "${var.res_prefix}-${each.key}-nic"
  location                       = azurerm_resource_group.resource_group.location
  resource_group_name            = azurerm_resource_group.resource_group.name
  accelerated_networking_enabled = true

  # Resolve <as_fqdn>, *.<as_fqdn> and the infrastructure VMs with the gateway VM (dnsmasq)
  dns_servers = [local.gateway_ip]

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

resource "azurerm_linux_virtual_machine" "node" {
  for_each = local.all_nodes

  name                  = "${var.res_prefix}-${each.key}"
  location              = azurerm_resource_group.resource_group.location
  resource_group_name   = azurerm_resource_group.resource_group.name
  network_interface_ids = [azurerm_network_interface.node_nic[each.key].id]
  size                  = each.value.size
  zone                  = each.value.zone

  # Lowercase hostname (uppercase hostnames cause issues in Automation Suite)
  computer_name                   = lower("${var.res_prefix}-${each.key}")
  admin_username                  = var.vm_username
  admin_password                  = var.vm_password
  disable_password_authentication = false

  # OS disk (/var/log/pods is placed on the OS disk and needs 8 GB or more)
  os_disk {
    name                 = "${var.res_prefix}-${each.key}-osdisk"
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
    disk_size_gb         = 128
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

resource "azurerm_managed_disk" "node_disk" {
  for_each = local.node_disks

  name                 = "${var.res_prefix}-${each.key}"
  location             = azurerm_resource_group.resource_group.location
  resource_group_name  = azurerm_resource_group.resource_group.name
  storage_account_type = "Premium_LRS"
  create_option        = "Empty"
  disk_size_gb         = each.value.size
  zone                 = each.value.zone

  # Tags may be added by Azure Policy (e.g. inherited from the resource group)
  lifecycle {
    ignore_changes = [tags]
  }
}

# Data disk attachments are split by LUN and applied one LUN at a time.
# Attaching several disks to the same VM in parallel updates the VM
# concurrently and fails with 409 ConflictingConcurrentWriteNotAllowed.
# Disks of different VMs are still attached in parallel.
resource "azurerm_virtual_machine_data_disk_attachment" "node_disk_attach_lun0" {
  for_each = { for k, v in local.node_disks : k => v if v.lun == 0 }

  managed_disk_id    = azurerm_managed_disk.node_disk[each.key].id
  virtual_machine_id = azurerm_linux_virtual_machine.node[each.value.node].id
  lun                = each.value.lun
  caching            = "None"
}

resource "azurerm_virtual_machine_data_disk_attachment" "node_disk_attach_lun1" {
  for_each = { for k, v in local.node_disks : k => v if v.lun == 1 }

  managed_disk_id    = azurerm_managed_disk.node_disk[each.key].id
  virtual_machine_id = azurerm_linux_virtual_machine.node[each.value.node].id
  lun                = each.value.lun
  caching            = "None"

  depends_on = [azurerm_virtual_machine_data_disk_attachment.node_disk_attach_lun0]
}

resource "azurerm_virtual_machine_data_disk_attachment" "node_disk_attach_lun2" {
  for_each = { for k, v in local.node_disks : k => v if v.lun == 2 }

  managed_disk_id    = azurerm_managed_disk.node_disk[each.key].id
  virtual_machine_id = azurerm_linux_virtual_machine.node[each.value.node].id
  lun                = each.value.lun
  caching            = "None"

  depends_on = [azurerm_virtual_machine_data_disk_attachment.node_disk_attach_lun1]
}

resource "azurerm_virtual_machine_data_disk_attachment" "node_disk_attach_lun3" {
  for_each = { for k, v in local.node_disks : k => v if v.lun == 3 }

  managed_disk_id    = azurerm_managed_disk.node_disk[each.key].id
  virtual_machine_id = azurerm_linux_virtual_machine.node[each.value.node].id
  lun                = each.value.lun
  caching            = "None"

  depends_on = [azurerm_virtual_machine_data_disk_attachment.node_disk_attach_lun2]
}
