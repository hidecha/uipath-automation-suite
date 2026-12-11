### Virtual Network
##
## No managed network services (Azure Load Balancer, NAT Gateway, Private DNS
## Zone) are used. Their functions are provided by the gateway VM (gateway.tf).
##
##   public subnet  : bastion (RDP), gateway VM (HAProxy / dnsmasq / NAT)
##   private subnet : Automation Suite nodes, SQL Server, PostgreSQL, NFS
##                    0.0.0.0/0 is routed to the gateway VM (NAT)

resource "azurerm_virtual_network" "vnet" {
  name                = "${var.res_prefix}-vnet"
  address_space       = [var.vnet_address]
  location            = azurerm_resource_group.resource_group.location
  resource_group_name = azurerm_resource_group.resource_group.name

  # Tags may be added by Azure Policy (e.g. inherited from the resource group)
  lifecycle {
    ignore_changes = [tags]
  }
}

resource "azurerm_subnet" "public" {
  name                 = "${var.res_prefix}-public-subnet"
  resource_group_name  = azurerm_resource_group.resource_group.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = [var.public_subnet_address]
}

resource "azurerm_subnet" "private" {
  name                            = "${var.res_prefix}-private-subnet"
  resource_group_name             = azurerm_resource_group.resource_group.name
  virtual_network_name            = azurerm_virtual_network.vnet.name
  address_prefixes                = [var.private_subnet_address]
  default_outbound_access_enabled = false
}

### Fixed private IP addresses
locals {
  gateway_ip = cidrhost(var.public_subnet_address, 10)
  bastion_ip = cidrhost(var.public_subnet_address, 11)
}

### Route table (private subnet -> gateway VM)

resource "azurerm_route_table" "private_rt" {
  name                          = "${var.res_prefix}-private-rt"
  location                      = azurerm_resource_group.resource_group.location
  resource_group_name           = azurerm_resource_group.resource_group.name
  bgp_route_propagation_enabled = false

  route {
    name                   = "default-via-gateway"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = local.gateway_ip
  }

  # Tags may be added by Azure Policy (e.g. inherited from the resource group)
  lifecycle {
    ignore_changes = [tags]
  }
}

resource "azurerm_subnet_route_table_association" "private_rt_assoc" {
  subnet_id      = azurerm_subnet.private.id
  route_table_id = azurerm_route_table.private_rt.id
}

### Network Security Group (public subnet)
##
## Traffic inside the VNet is allowed by the default rule (AllowVnetInBound).

resource "azurerm_network_security_group" "public_nsg" {
  name                = "${var.res_prefix}-public-nsg"
  location            = azurerm_resource_group.resource_group.location
  resource_group_name = azurerm_resource_group.resource_group.name

  # Tags may be added by Azure Policy (e.g. inherited from the resource group)
  lifecycle {
    ignore_changes = [tags]
  }
}

resource "azurerm_network_security_rule" "rdp" {
  name                        = "RDP-to-Bastion"
  priority                    = 1001
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = "3389"
  source_address_prefix       = var.my_ip
  destination_address_prefix  = local.bastion_ip
  resource_group_name         = azurerm_resource_group.resource_group.name
  network_security_group_name = azurerm_network_security_group.public_nsg.name
}

# Packets from the private subnet to the internet arrive at the gateway VM
# with an internet destination address (NAT). Allow them explicitly.
resource "azurerm_network_security_rule" "nat_from_private" {
  name                        = "NAT-from-Private-Subnet"
  priority                    = 1010
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "*"
  source_port_range           = "*"
  destination_port_range      = "*"
  source_address_prefix       = var.private_subnet_address
  destination_address_prefix  = "*"
  resource_group_name         = azurerm_resource_group.resource_group.name
  network_security_group_name = azurerm_network_security_group.public_nsg.name
}

resource "azurerm_network_security_rule" "https_public" {
  count = var.enable_public_access ? 1 : 0

  name                        = "AutomationSuite-HTTPS-from-Internet"
  priority                    = 1020
  direction                   = "Inbound"
  access                      = "Allow"
  protocol                    = "Tcp"
  source_port_range           = "*"
  destination_port_range      = "443"
  source_address_prefix       = "Internet"
  destination_address_prefix  = local.gateway_ip
  resource_group_name         = azurerm_resource_group.resource_group.name
  network_security_group_name = azurerm_network_security_group.public_nsg.name
}

resource "azurerm_subnet_network_security_group_association" "public_nsg_assoc" {
  subnet_id                 = azurerm_subnet.public.id
  network_security_group_id = azurerm_network_security_group.public_nsg.id
}

### Network Security Group (private subnet)
##
## Only the default rules (VNet inbound allowed, internet inbound denied).

resource "azurerm_network_security_group" "private_nsg" {
  name                = "${var.res_prefix}-private-nsg"
  location            = azurerm_resource_group.resource_group.location
  resource_group_name = azurerm_resource_group.resource_group.name

  # Tags may be added by Azure Policy (e.g. inherited from the resource group)
  lifecycle {
    ignore_changes = [tags]
  }
}

resource "azurerm_subnet_network_security_group_association" "private_nsg_assoc" {
  subnet_id                 = azurerm_subnet.private.id
  network_security_group_id = azurerm_network_security_group.private_nsg.id
}
