###############################################################################
# Azure Windows Server 2025 – Web/App Server
# Terraform >= 1.6 | AzureRM >= 3.90
###############################################################################

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.90"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Uncomment to store state remotely (recommended for teams)
  # backend "azurerm" {
  #   resource_group_name  = "tfstate-rg"
  #   storage_account_name = "tfstate<unique>"
  #   container_name       = "tfstate"
  #   key                  = "winserver.tfstate"
  # }
}

provider "azurerm" {
  features {
    virtual_machine {
      delete_os_disk_on_deletion     = true
      graceful_shutdown              = false
      skip_shutdown_and_force_delete = false
    }
    key_vault {
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
    }
  }
}

###############################################################################
# Random suffix – keeps resource names globally unique
###############################################################################
resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

###############################################################################
# Resource Group
###############################################################################
resource "azurerm_resource_group" "main" {
  name     = "${var.prefix}-rg-${random_string.suffix.result}"
  location = var.location
  tags     = local.common_tags
}

###############################################################################
# Networking
###############################################################################
module "network" {
  source              = "./modules/windows-vm"
  deploy_network_only = true

  prefix              = var.prefix
  suffix              = random_string.suffix.result
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  vnet_address_space  = var.vnet_address_space
  subnet_prefixes     = var.subnet_prefixes
  allowed_rdp_cidrs   = var.allowed_rdp_cidrs
  allowed_http_cidrs  = var.allowed_http_cidrs
  tags                = local.common_tags
}

###############################################################################
# Windows Server VM
###############################################################################
module "windows_vm" {
  source              = "./modules/windows-vm"
  deploy_network_only = false

  prefix              = var.prefix
  suffix              = random_string.suffix.result
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name

  # Network references from the network module
  subnet_id          = module.network.subnet_id
  nsg_id             = module.network.nsg_id

  # VM config
  vm_size            = var.vm_size
  admin_username     = var.admin_username
  admin_password     = var.admin_password
  os_disk_size_gb    = var.os_disk_size_gb
  data_disk_size_gb  = var.data_disk_size_gb
  enable_public_ip   = var.enable_public_ip
  timezone           = var.timezone
  patch_mode         = var.patch_mode

  # App bootstrap
  chocolatey_packages = var.chocolatey_packages
  windows_features    = var.windows_features
  bootstrap_script    = local.bootstrap_script

  tags = local.common_tags

  depends_on = [module.network]
}

###############################################################################
# Key Vault – stores admin password as a secret
###############################################################################
data "azurerm_client_config" "current" {}

resource "azurerm_key_vault" "main" {
  name                       = "${var.prefix}-kv-${random_string.suffix.result}"
  location                   = var.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  purge_protection_enabled   = true
  soft_delete_retention_days = 7

  access_policy {
    tenant_id = data.azurerm_client_config.current.tenant_id
    object_id = data.azurerm_client_config.current.object_id

    secret_permissions = ["Backup", "Delete", "Get", "List", "Purge", "Recover", "Restore", "Set"]
  }

  tags = local.common_tags
}

resource "azurerm_key_vault_secret" "admin_password" {
  name         = "vm-admin-password"
  value        = var.admin_password
  key_vault_id = azurerm_key_vault.main.id

  lifecycle {
    ignore_changes = [value]
  }
}

###############################################################################
# Azure Monitor – diagnostics & alerting
###############################################################################
resource "azurerm_log_analytics_workspace" "main" {
  name                = "${var.prefix}-law-${random_string.suffix.result}"
  location            = var.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.common_tags
}

resource "azurerm_monitor_action_group" "alerts" {
  name                = "${var.prefix}-ag-${random_string.suffix.result}"
  resource_group_name = azurerm_resource_group.main.name
  short_name          = "winserver"

  dynamic "email_receiver" {
    for_each = var.alert_email_addresses
    content {
      name          = "email-${email_receiver.key}"
      email_address = email_receiver.value
    }
  }

  tags = local.common_tags
}

resource "azurerm_monitor_metric_alert" "cpu" {
  name                = "${var.prefix}-cpu-alert"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [module.windows_vm.vm_id]
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.Compute/virtualMachines"
    metric_name      = "Percentage CPU"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 85
  }

  action {
    action_group_id = azurerm_monitor_action_group.alerts.id
  }

  tags = local.common_tags
}

resource "azurerm_monitor_metric_alert" "memory" {
  name                = "${var.prefix}-mem-alert"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [module.windows_vm.vm_id]
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.Compute/virtualMachines"
    metric_name      = "Available Memory Bytes"
    aggregation      = "Average"
    operator         = "LessThan"
    threshold        = 524288000  # 500 MB
  }

  action {
    action_group_id = azurerm_monitor_action_group.alerts.id
  }

  tags = local.common_tags
}

###############################################################################
# Locals
###############################################################################
locals {
  common_tags = merge(var.tags, {
    Environment = var.environment
    ManagedBy   = "Terraform"
    CreatedAt   = timestamp()
  })

  bootstrap_script = templatefile("${path.module}/scripts/bootstrap.ps1.tpl", {
    chocolatey_packages = join(" ", var.chocolatey_packages)
    windows_features    = var.windows_features
    timezone            = var.timezone
    company_name        = var.prefix
  })
}
