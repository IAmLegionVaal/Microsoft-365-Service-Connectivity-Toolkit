# Microsoft 365 Service Connectivity Toolkit

A read-only PowerShell toolkit for Microsoft 365 DNS and endpoint connectivity testing.

## Features

- DNS resolution tests for key Microsoft 365 domains
- HTTPS port reachability checks
- Response-time and failure reporting
- CSV, JSON, and HTML reports

## Run

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Microsoft_365_Service_Connectivity_Toolkit.ps1
```

## Safety

Read-only connectivity tests only. No tenant or network settings are changed.
