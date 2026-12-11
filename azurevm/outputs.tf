output "bastion_public_ip_address" {
  value = azurerm_public_ip.bastion_pip.ip_address
}

output "gateway_public_ip_address" {
  value = azurerm_public_ip.gateway_pip.ip_address
}

output "gateway_private_ip_address" {
  description = "HAProxy (load balancer) and dnsmasq (DNS) address"
  value       = local.gateway_ip
}

output "server_private_ip_addresses" {
  value = local.server_ips
}

output "agent_private_ip_addresses" {
  value = local.agent_ips
}

output "asrobot_private_ip_addresses" {
  value = { for k, v in local.asrobot_nodes : k => v.ip }
}

output "infra_private_ip_addresses" {
  value = { for k, v in local.infra_vms : k => v.ip }
}

output "as_fqdn" {
  value = var.as_fqdn
}

output "sqlserver_hostname" {
  value = "sql.${var.internal_domain}"
}

output "postgres_hostname" {
  value = "pg.${var.internal_domain}"
}

output "postgres_port" {
  value = 5432
}

output "nfs_server" {
  value = "nfs.${var.internal_domain}"
}

output "nfs_share" {
  value = "/export/studioweb"
}

output "nfs_backup_share" {
  value = "/export/backup"
}
