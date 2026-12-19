# hybrid-ad-lab

[![Lint](https://github.com/mathisrouzaud/hybrid-ad-lab/actions/workflows/lint.yml/badge.svg)](https://github.com/mathisrouzaud/hybrid-ad-lab/actions/workflows/lint.yml)

Hybrid Active Directory lab being built with PowerShell, Ansible, Docker and Terraform.

## Scripts

### Get-ServerReport.ps1

Creates an HTML report for one or more Windows computers: system, memory, disks and stopped automatic services. It works with PowerShell 7 and Windows PowerShell 5.1.

```powershell
New-Item -ItemType Directory -Path .\reports -Force
.\powershell\Get-ServerReport.ps1 -OutputPath .\reports | Invoke-Item
```

Querying remote computers requires WinRM to be configured.

I wrote it to learn PowerShell. For continuous monitoring, a dedicated tool such as Zabbix is a better choice.

![Sample report](docs/server-report.png)