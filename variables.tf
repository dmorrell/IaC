###############################################################################
# Variables
###############################################################################

variable "prefix" {
  description = "Short prefix used in all resource names (3-8 chars, lowercase)"
  type        = string
  default     = "winapp"

  validation {
    condition     = can(regex("^[a-z0-9]{2,8}$", var.prefix))
    error_message = "prefix must be 2-8 lowercase alphanumeric characters."
  }
}

variable "environment" {
  description = "Deployment environment (dev / staging / prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be dev, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "eastus2"
}

# ── Networking ─────────────────────────────────────────────────────────────────

variable "vnet_address_space" {
  description = "CIDR block for the Virtual Network"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "subnet_prefixes" {
  description = "CIDR prefixes for subnets (index 0 = server subnet)"
  type        = list(string)
  default     = ["10.0.1.0/24"]
}

variable "allowed_rdp_cidrs" {
  description = "List of CIDRs allowed to connect via RDP (port 3389). RESTRICT THIS."
  type        = list(string)
  default     = []  # Empty by default – you must explicitly allow RDP sources

  validation {
    condition     = length(var.allowed_rdp_cidrs) > 0
    error_message = "You must specify at least one CIDR in allowed_rdp_cidrs. Use your VPN/bastion IP, not 0.0.0.0/0."
  }
}

variable "allowed_http_cidrs" {
  description = "CIDRs allowed on HTTP(S) ports 80/443. Use * or specific CIDRs."
  type        = list(string)
  default     = ["*"]
}

variable "enable_public_ip" {
  description = "Assign a public IP to the VM. Set false behind a load balancer."
  type        = bool
  default     = true
}

# ── Virtual Machine ────────────────────────────────────────────────────────────

variable "vm_size" {
  description = "Azure VM SKU"
  type        = string
  default     = "Standard_D4s_v5"   # 4 vCPU / 16 GB – balanced web/app workload
}

variable "admin_username" {
  description = "Local administrator username"
  type        = string
  default     = "azureadmin"

  validation {
    condition     = !contains(["administrator", "admin", "user", "guest"], lower(var.admin_username))
    error_message = "admin_username cannot be a reserved Windows name."
  }
}

variable "admin_password" {
  description = "Local administrator password (min 12 chars, upper+lower+digit+special)"
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.admin_password) >= 12
    error_message = "admin_password must be at least 12 characters."
  }
}

variable "os_disk_size_gb" {
  description = "OS disk size in GB"
  type        = number
  default     = 128
}

variable "data_disk_size_gb" {
  description = "Size of the attached data disk in GB (0 = no data disk)"
  type        = number
  default     = 256
}

variable "timezone" {
  description = "Windows timezone identifier"
  type        = string
  default     = "UTC"
}

variable "patch_mode" {
  description = "VM Guest patching mode: AutomaticByOS or AutomaticByPlatform"
  type        = string
  default     = "AutomaticByPlatform"
}

# ── Software ───────────────────────────────────────────────────────────────────

variable "chocolatey_packages" {
  description = "Chocolatey package IDs to install during bootstrap"
  type        = list(string)
  default = [
    "googlechrome",
    "microsoft-edge",
    "7zip",
    "vscode",
    "sql-server-management-studio",
    "notepadplusplus",
    "git",
    "powershell-core",
    "dotnetfx",
    "vcredist-all",
  ]
}

variable "windows_features" {
  description = "Windows Server features to enable via Install-WindowsFeature"
  type        = list(string)
  default = [
    "Web-Server",           # IIS
    "Web-Asp-Net45",        # ASP.NET 4.5
    "Web-Http-Logging",
    "Web-Log-Libraries",
    "Web-Request-Monitor",
    "Web-Http-Tracing",
    "Web-Stat-Compression",
    "Web-Dyn-Compression",
    "Web-Filtering",
    "Web-Mgmt-Console",     # IIS Manager
    "NET-Framework-45-Core",
    "NET-Framework-45-ASPNET",
    "RSAT-AD-Tools",
  ]
}

# ── Monitoring ─────────────────────────────────────────────────────────────────

variable "alert_email_addresses" {
  description = "Email addresses to receive monitoring alerts"
  type        = list(string)
  default     = []
}

# ── Tagging ────────────────────────────────────────────────────────────────────

variable "tags" {
  description = "Additional tags to apply to all resources"
  type        = map(string)
  default     = {}
}
