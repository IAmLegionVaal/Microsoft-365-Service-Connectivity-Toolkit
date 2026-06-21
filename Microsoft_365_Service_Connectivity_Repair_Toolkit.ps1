[CmdletBinding()]
param(
    [switch]$FlushDns,
    [switch]$ResetWinHttpProxy,
    [switch]$EnableTls12,
    [switch]$RestartNetworkServices,
    [string]$AdapterName,
    [switch]$RestartAdapter,
    [switch]$DryRun,
    [switch]$Yes,
    [string]$OutputPath = (Join-Path $env:ProgramData 'M365ConnectivityRepair')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$script:Failures = 0
$script:VerificationFailures = 0
$script:Actions = 0

function Test-Administrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if ($env:OS -ne 'Windows_NT') { Write-Error 'This tool requires Windows.'; exit 3 }
if (-not ($FlushDns -or $ResetWinHttpProxy -or $EnableTls12 -or $RestartNetworkServices -or $RestartAdapter)) { Write-Error 'Choose at least one repair action.'; exit 2 }
if ($RestartAdapter -and [string]::IsNullOrWhiteSpace($AdapterName)) { Write-Error '-AdapterName is required with -RestartAdapter.'; exit 2 }
$privilegedAction = $FlushDns -or $ResetWinHttpProxy -or $RestartNetworkServices -or $RestartAdapter
if ($privilegedAction -and -not $DryRun -and -not (Test-Administrator)) { Write-Error 'Run from an elevated PowerShell session.'; exit 4 }
foreach ($command in 'Resolve-DnsName','Test-NetConnection','Get-NetAdapter','netsh.exe') {
    if (-not (Get-Command $command -ErrorAction SilentlyContinue)) { Write-Error "$command is required."; exit 3 }
}
if ($RestartAdapter) {
    try { Get-NetAdapter -Name $AdapterName -ErrorAction Stop | Out-Null } catch { Write-Error "Network adapter '$AdapterName' was not found."; exit 2 }
}

$runPath = Join-Path $OutputPath (Get-Date -Format 'yyyyMMdd_HHmmss')
$backupPath = Join-Path $runPath 'backup'
New-Item -ItemType Directory -Path $backupPath -Force | Out-Null
$logPath = Join-Path $runPath 'repair.log'
$beforePath = Join-Path $runPath 'before.json'
$afterPath = Join-Path $runPath 'after.json'
$endpoints = @('login.microsoftonline.com','graph.microsoft.com','outlook.office365.com','teams.microsoft.com')

function Write-Log([string]$Message) {
    "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Message" | Tee-Object -FilePath $logPath -Append
}
function Get-ConnectivityState {
    $endpointResults = foreach ($hostName in $endpoints) {
        [pscustomobject]@{
            Host = $hostName
            Dns = [bool](Resolve-DnsName $hostName -ErrorAction SilentlyContinue)
            Https = [bool](Test-NetConnection $hostName -Port 443 -InformationLevel Quiet -WarningAction SilentlyContinue)
        }
    }
    [pscustomobject]@{
        Collected = Get-Date
        Tls = [Net.ServicePointManager]::SecurityProtocol.ToString()
        WinHttpProxy = (& netsh.exe winhttp show proxy 2>&1 | Out-String)
        DnsServers = @(Get-DnsClientServerAddress -AddressFamily IPv4 | Select-Object InterfaceAlias,ServerAddresses)
        Adapters = @(Get-NetAdapter | Select-Object Name,Status,LinkSpeed)
        Services = @(Get-Service Dnscache,NlaSvc,WinHttpAutoProxySvc -ErrorAction SilentlyContinue | Select-Object Name,Status,StartType)
        Endpoints = @($endpointResults)
    }
}
function Invoke-RepairAction([string]$Description,[scriptblock]$Script) {
    $script:Actions++
    Write-Log "ACTION: $Description"
    if ($DryRun) { Write-Log "DRY-RUN: $Description"; return }
    try {
        $result = & $Script 2>&1
        if ($null -ne $result) { $result | Out-String | Add-Content $logPath }
        Write-Log "SUCCESS: $Description"
    } catch {
        $script:Failures++
        Write-Log "FAILED: $Description - $($_.Exception.Message)"
    }
}

$beforeState = Get-ConnectivityState
$beforeState | ConvertTo-Json -Depth 8 | Set-Content $beforePath -Encoding UTF8
if ($ResetWinHttpProxy -and -not $DryRun) {
    $proxyDump = & netsh.exe winhttp dump 2>&1
    if ($LASTEXITCODE -ne 0) { Write-Error 'Could not back up the WinHTTP proxy configuration.'; exit 20 }
    $proxyDump | Set-Content (Join-Path $backupPath 'winhttp-proxy-dump.txt') -Encoding UTF8
}
Write-Log "Saved pre-repair connectivity evidence to $beforePath"

if (-not $DryRun -and -not $Yes) {
    if ((Read-Host 'Apply selected Microsoft 365 connectivity repairs? Type YES') -cne 'YES') { Write-Log 'Repair cancelled.'; exit 10 }
}

if ($EnableTls12) {
    Invoke-RepairAction 'Enabling TLS 1.2 for the current PowerShell process' {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    }
}
if ($FlushDns) { Invoke-RepairAction 'Flushing the DNS resolver cache' { Clear-DnsClientCache } }
if ($ResetWinHttpProxy) {
    Invoke-RepairAction 'Resetting WinHTTP proxy to direct access' {
        $output = & netsh.exe winhttp reset proxy 2>&1
        $output | Set-Content (Join-Path $runPath 'winhttp-reset.txt') -Encoding UTF8
        if ($LASTEXITCODE -ne 0) { throw "netsh winhttp reset proxy exited with code $LASTEXITCODE." }
    }
}
if ($RestartNetworkServices) {
    foreach ($serviceName in 'Dnscache','NlaSvc','WinHttpAutoProxySvc') {
        if (Get-Service $serviceName -ErrorAction SilentlyContinue) {
            Invoke-RepairAction "Starting or restarting $serviceName" {
                $service = Get-Service $serviceName -ErrorAction Stop
                if ($service.Status -eq 'Running') { Restart-Service $serviceName -Force } else { Start-Service $serviceName }
            }
        }
    }
}
if ($RestartAdapter) {
    Invoke-RepairAction "Restarting network adapter $AdapterName" {
        Restart-NetAdapter -Name $AdapterName -Confirm:$false
        (Get-NetAdapter -Name $AdapterName).Status | Out-Null
    }
}

if (-not $DryRun) { Start-Sleep -Seconds 5 }
$afterState = Get-ConnectivityState
$afterState | ConvertTo-Json -Depth 8 | Set-Content $afterPath -Encoding UTF8

if (-not $DryRun) {
    if ($EnableTls12 -and [Net.ServicePointManager]::SecurityProtocol.ToString() -notmatch 'Tls12') { $script:VerificationFailures++; Write-Log 'VERIFY FAILED: TLS 1.2 is not enabled in the current PowerShell process.' }
    if ($ResetWinHttpProxy -and $afterState.WinHttpProxy -notmatch 'Direct access') { $script:VerificationFailures++; Write-Log 'VERIFY FAILED: WinHTTP proxy is not set to direct access.' }
    if ($RestartAdapter) {
        $adapter = $afterState.Adapters | Where-Object Name -eq $AdapterName | Select-Object -First 1
        if (-not $adapter -or $adapter.Status -ne 'Up') { $script:VerificationFailures++; Write-Log "VERIFY FAILED: adapter $AdapterName is not Up." }
    }
    if ($RestartNetworkServices) {
        foreach ($service in $afterState.Services) {
            if ($service.StartType -ne 'Disabled' -and $service.Status -ne 'Running') { $script:VerificationFailures++; Write-Log "VERIFY FAILED: $($service.Name) is not running." }
        }
    }
    foreach ($endpoint in $afterState.Endpoints) {
        if (-not $endpoint.Dns -or -not $endpoint.Https) { $script:VerificationFailures++; Write-Log "VERIFY FAILED: $($endpoint.Host) DNS=$($endpoint.Dns) HTTPS=$($endpoint.Https)." }
    }
}

if ($script:Failures -gt 0) { exit 20 }
if ($script:VerificationFailures -gt 0) { exit 30 }
Write-Log "Workflow completed. Actions: $script:Actions; DryRun: $DryRun"
exit 0
