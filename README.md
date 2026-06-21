# Microsoft 365 Service Connectivity Toolkit

PowerShell tooling for Microsoft 365 DNS and HTTPS endpoint testing plus guarded local connectivity repairs.

## Scripts

- `Microsoft_365_Service_Connectivity_Toolkit.ps1` — read-only DNS, TCP 443, response-time, and failure reporting.
- `Microsoft_365_Service_Connectivity_Repair_Toolkit.ps1` — local resolver, proxy, service, adapter, and PowerShell TLS recovery.

## Repair actions

- `-EnableTls12` — adds TLS 1.2 to the current PowerShell process only.
- `-FlushDns` — clears the Windows DNS resolver cache.
- `-ResetWinHttpProxy` — backs up the WinHTTP proxy dump and resets WinHTTP to direct access.
- `-RestartNetworkServices` — starts or restarts DNS Client, Network Location Awareness, and WinHTTP Auto-Proxy services when present.
- `-RestartAdapter -AdapterName <name>` — restarts one selected network adapter.

DNS, proxy, service, and adapter actions require elevation. Adapter and service restarts can interrupt active network sessions.

## Examples

Preview DNS and proxy repair:

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Microsoft_365_Service_Connectivity_Repair_Toolkit.ps1 `
  -FlushDns -ResetWinHttpProxy -DryRun
```

Apply selected repairs:

```powershell
powershell.exe -ExecutionPolicy Bypass -File .\Microsoft_365_Service_Connectivity_Repair_Toolkit.ps1 `
  -EnableTls12 -FlushDns -RestartNetworkServices `
  -RestartAdapter -AdapterName "Ethernet" -Yes
```

Omit `-Yes` to require typing `YES`.

## Evidence, backup, and verification

Each run creates a timestamped directory under `%ProgramData%\M365ConnectivityRepair` unless `-OutputPath` is supplied. It contains:

- `before.json` and `after.json` with TLS, proxy, DNS, adapter, service, and endpoint state;
- `backup\winhttp-proxy-dump.txt` before a proxy reset;
- command output such as `winhttp-reset.txt`;
- `repair.log`.

Verification checks requested local state and tests DNS plus TCP 443 connectivity to key Microsoft 365 endpoints. A local repair can complete while external connectivity remains blocked by upstream DNS, proxy, firewall, ISP, or Microsoft service conditions; that result is reported with exit code 30 rather than claimed as repaired.

`-DryRun` logs intended actions without applying or verifying them.

## Exit codes

| Code | Meaning |
|---:|---|
| 0 | Completed successfully, including a successful dry run |
| 2 | Invalid arguments or missing adapter |
| 3 | Unsupported platform or missing required commands |
| 4 | Elevation required |
| 10 | User cancelled |
| 20 | One or more repair actions failed |
| 30 | Post-repair connectivity or state verification failed |

## Validation status

The scripts were source-reviewed during this update. They were not runtime-tested on a Windows endpoint or against a live Microsoft 365 tenant.

## Author

Dewald Pretorius — L2 IT Support Engineer
