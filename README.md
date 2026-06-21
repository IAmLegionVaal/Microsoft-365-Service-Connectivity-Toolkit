# Microsoft 365 Service Connectivity Toolkit

PowerShell tools for Microsoft 365 DNS and endpoint connectivity testing and guarded local connectivity repairs.

## Diagnostic tests

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Microsoft_365_Service_Connectivity_Toolkit.ps1
```

## Repair

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Microsoft_365_Service_Connectivity_Repair_Toolkit.ps1 -FlushDns -DryRun
```

Examples:

```powershell
.\Microsoft_365_Service_Connectivity_Repair_Toolkit.ps1 -EnableTls12
.\Microsoft_365_Service_Connectivity_Repair_Toolkit.ps1 -FlushDns
.\Microsoft_365_Service_Connectivity_Repair_Toolkit.ps1 -ResetWinHttpProxy
.\Microsoft_365_Service_Connectivity_Repair_Toolkit.ps1 -RestartNetworkServices
.\Microsoft_365_Service_Connectivity_Repair_Toolkit.ps1 -AdapterName Ethernet -RestartAdapter
```

The repair script captures TLS, proxy, DNS, adapter and Microsoft 365 endpoint state before and after changes. It supports `-DryRun`, confirmation, logs and clear exit codes. Adapter and service restarts can interrupt active connectivity.

## Author

Dewald Pretorius — L2 IT Support Engineer
