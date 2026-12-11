### Gateway VM (RHEL)
##
## Replaces the managed network services with a single VM:
##   - Load balancer : HAProxy (L4 / TCP) 443 -> server nodes + agent nodes
##                                        6443, 9345 -> server nodes
##                     (AS Robots nodes are not registered)
##   - DNS           : dnsmasq
##                       <as_fqdn> and *.<as_fqdn> -> gateway VM (HAProxy)
##                       sql / pg / nfs .<internal_domain> -> each VM
##                       others -> Azure DNS (168.63.129.16)
##   - NAT           : IP forwarding + nftables masquerade for the private subnet
##
## Terraform only creates the VM. HAProxy / dnsmasq / NAT are configured
## manually by following the article (cloud-init is not used).
##
## HAProxy works as a TCP proxy, so the Azure internal load balancer hairpin
## limitation (a backend VM cannot reach the frontend IP when it is selected as
## the backend itself) does not apply.
##
## NOTE: The gateway VM is a single point of failure. See the article for the
##       considerations in production.

resource "azurerm_public_ip" "gateway_pip" {
  name                = "${var.res_prefix}-gw-pip"
  location            = azurerm_resource_group.resource_group.location
  resource_group_name = azurerm_resource_group.resource_group.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = local.infra_zone != null ? [local.infra_zone] : null

  # Tags may be added by Azure Policy (e.g. inherited from the resource group)
  lifecycle {
    ignore_changes = [tags]
  }
}

resource "azurerm_network_interface" "gateway_nic" {
  name                           = "${var.res_prefix}-gw01-nic"
  location                       = azurerm_resource_group.resource_group.location
  resource_group_name            = azurerm_resource_group.resource_group.name
  ip_forwarding_enabled          = true # required for NAT
  accelerated_networking_enabled = true

  ip_configuration {
    name                          = "ipconfig"
    subnet_id                     = azurerm_subnet.public.id
    private_ip_address_allocation = "Static"
    private_ip_address            = local.gateway_ip
    public_ip_address_id          = azurerm_public_ip.gateway_pip.id
  }

  # Tags may be added by Azure Policy (e.g. inherited from the resource group)
  lifecycle {
    ignore_changes = [tags]
  }
}

resource "azurerm_linux_virtual_machine" "gateway" {
  name                  = "${var.res_prefix}-gw01"
  location              = azurerm_resource_group.resource_group.location
  resource_group_name   = azurerm_resource_group.resource_group.name
  network_interface_ids = [azurerm_network_interface.gateway_nic.id]
  size                  = var.gateway_vm_size
  zone                  = local.infra_zone

  computer_name                   = lower("${var.res_prefix}-gw01")
  admin_username                  = var.vm_username
  admin_password                  = var.vm_password
  disable_password_authentication = false

  os_disk {
    name                 = "${var.res_prefix}-gw01-osdisk"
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
