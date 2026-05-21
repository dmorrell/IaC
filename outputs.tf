###############################################################################
# Outputs
###############################################################################

output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "vm_id" {
  description = "Azure resource ID of the Windows VM"
  value       = module.windows_vm.vm_id
}

output "vm_name" {
  description = "Name of the Windows VM"
  value       = module.windows_vm.vm_name
}

output "public_ip_address" {
  description = "Public IP of the VM (if enabled)"
  value       = module.windows_vm.public_ip_address
}

output "private_ip_address" {
  description = "Private IP of the VM"
  value       = module.windows_vm.private_ip_address
}

output "rdp_connection_string" {
  description = "RDP connection target"
  value       = "mstsc /v:${module.windows_vm.public_ip_address}"
}

output "key_vault_name" {
  description = "Key Vault storing the admin password secret"
  value       = azurerm_key_vault.main.name
}

output "key_vault_secret_uri" {
  description = "URI of the admin password secret"
  value       = azurerm_key_vault_secret.admin_password.id
  sensitive   = true
}

output "log_analytics_workspace_id" {
  description = "Log Analytics Workspace ID for diagnostics"
  value       = azurerm_log_analytics_workspace.main.id
}

output "vnet_id" {
  description = "Virtual Network ID"
  value       = module.network.vnet_id
}

output "subnet_id" {
  description = "Server subnet ID"
  value       = module.network.subnet_id
}
