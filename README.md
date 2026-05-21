# Azure Windows Server 2025 – Web/App Server IaC

Terraform project that deploys a production-ready **Windows Server 2025 Datacenter Azure Edition**
VM configured as a Web/App Server on Azure, with IIS, .NET, common tooling, and hardening applied
automatically on first boot.

---

## What gets deployed

| Component | Details |
|---|---|
| **OS** | Windows Server 2025 Datacenter – Azure Edition (latest, auto-resolved) |
| **VM SKU** | Standard_D4s_v5 (4 vCPU / 16 GB RAM) – configurable |
| **OS Disk** | 128 GB Premium SSD |
| **Data Disk** | 256 GB Premium SSD → auto-formatted as `D:\` |
| **Networking** | VNet, Subnet, NSG with least-privilege rules |
| **Key Vault** | Admin password stored as a secret |
| **Monitoring** | Log Analytics Workspace + Azure Monitor Agent + CPU/Memory alerts |
| **Antimalware** | Microsoft IaaSAntimalware extension with scheduled scans |
| **Identity** | System-assigned Managed Identity |

### Installed apps (via Chocolatey)
- Google Chrome + Microsoft Edge
- 7-Zip
- Visual Studio Code
- SQL Server Management Studio (SSMS)
- Notepad++, Git, PowerShell Core
- .NET Framework, VC++ Redistributables

### Windows Features enabled
- **IIS** (Web-Server) + ASP.NET 4.5, compression, logging, tracing, URL filtering
- **IIS Manager** console
- .NET Framework 4.5 Core + ASPNET
- RSAT Active Directory Tools

### OS Hardening applied
- SMBv1 disabled; SMB signing enforced
- LLMNR and NetBIOS over TCP/IP disabled
- TLS 1.0/1.1 disabled; TLS 1.2/1.3 enforced
- RC4 cipher disabled
- WDigest credential caching disabled
- UAC enforced (ConsentPromptBehaviorAdmin = 2)
- Password policy: 14-char min, complexity, 90-day max age
- Account lockout: 5 attempts, 30-min lockout
- Windows Defender real-time protection + cloud protection
- Audit policies (CIS Benchmark subset)
- Windows Firewall: all profiles enabled, default-deny inbound
- IIS security headers (HSTS, X-Frame-Options, X-Content-Type-Options, X-XSS-Protection)
- IIS Server header removed
- WinRM over HTTPS configured

---

## Prerequisites

1. **Terraform** ≥ 1.6 — [Install guide](https://developer.hashicorp.com/terraform/install)
2. **Azure CLI** — [Install guide](https://learn.microsoft.com/cli/azure/install-azure-cli)
3. An Azure subscription with Contributor rights

```bash
az login
az account set --subscription "<your-subscription-id>"
```

---

## Quick start

```bash
# 1. Clone / copy this project
cd azure-winserver

# 2. Copy and edit the example vars file
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars – set allowed_rdp_cidrs and admin_password at minimum

# 3. Initialise
terraform init

# 4. Review the plan
terraform plan

# 5. Deploy
terraform apply
```

After ~10-15 minutes the VM will be running and the bootstrap script will have completed.

---

## Connecting via RDP

```bash
# Get the public IP from Terraform output
terraform output rdp_connection_string
# -> mstsc /v:x.x.x.x

# Retrieve the admin password from Key Vault
az keyvault secret show \
  --vault-name "$(terraform output -raw key_vault_name)" \
  --name vm-admin-password \
  --query value -o tsv
```

---

## Security recommendations for production

| # | Recommendation |
|---|---|
| 1 | **Restrict `allowed_rdp_cidrs`** to your VPN gateway or Azure Bastion – never `0.0.0.0/0` |
| 2 | **Deploy Azure Bastion** instead of a public IP for RDP access |
| 3 | Set `enable_public_ip = false` and put the VM behind an Azure Application Gateway or Load Balancer |
| 4 | Store `admin_password` in a CI/CD secret store; inject via `-var` flag, not the tfvars file |
| 5 | Enable **Microsoft Defender for Servers** (Plan 2) in Azure Security Center |
| 6 | Replace the self-signed WinRM cert with a CA-issued certificate |
| 7 | Configure the remote **Terraform state backend** (see commented block in `main.tf`) |
| 8 | Add **Microsoft Entra ID** join and enforce MFA for RDP via Conditional Access |
| 9 | Enable **Just-In-Time VM access** in Microsoft Defender for Cloud |
| 10 | Review and tighten NSG outbound rules once you know your app's external dependencies |

---

## Project structure

```
azure-winserver/
├── main.tf                        # Root – resources, modules, Key Vault, monitoring
├── variables.tf                   # All input variable declarations
├── outputs.tf                     # Connection info, IDs, etc.
├── terraform.tfvars.example       # Copy to terraform.tfvars and fill in
├── scripts/
│   └── bootstrap.ps1.tpl          # Terraform-templated PowerShell bootstrap
└── modules/
    └── windows-vm/
        ├── main.tf                # VNet, NSG, NIC, VM, extensions
        ├── variables.tf
        └── outputs.tf
```

---

## Customisation

### Change VM size
```hcl
vm_size = "Standard_E4s_v5"   # Memory-optimised for SQL workloads
```

### Add more Chocolatey packages
```hcl
chocolatey_packages = [
  "googlechrome", "7zip", "vscode", "sql-server-management-studio",
  "slack", "postman", "nodejs-lts"   # <-- add here
]
```

### Add Windows features
```hcl
windows_features = [
  "Web-Server", "Web-Asp-Net45",
  "MSMQ",    # Message Queuing
  "FS-DFS-Namespace"
]
```

### Disable public IP (behind load balancer)
```hcl
enable_public_ip = false
```

---

## Destroying

```bash
terraform destroy
```

> Note: Key Vault has `purge_protection_enabled = true`. If you need to re-use the same name, you
> must wait for the soft-delete retention period or purge it manually via the Azure Portal.
