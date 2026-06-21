[CmdletBinding(SupportsShouldProcess=$true,ConfirmImpact='High')]
param(
 [switch]$FlushDns,
 [switch]$ResetWinHttpProxy,
 [switch]$EnableTls12,
 [switch]$RestartNetworkServices,
 [string]$AdapterName,
 [switch]$RestartAdapter,
 [switch]$DryRun,
 [switch]$Yes,
 [string]$OutputPath=(Join-Path $env:ProgramData 'M365ConnectivityRepair')
)
$ErrorActionPreference='Stop';$script:Failures=0;$script:Actions=0
$run=Join-Path $OutputPath (Get-Date -Format yyyyMMdd_HHmmss);New-Item -ItemType Directory $run -Force|Out-Null
$log=Join-Path $run 'repair.log';$before=Join-Path $run 'before.json';$after=Join-Path $run 'after.json'
function Log($m){"$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $m"|Tee-Object -FilePath $log -Append}
function Admin{$p=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent());$p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)}
function State{[pscustomobject]@{Collected=Get-Date;Tls=[Net.ServicePointManager]::SecurityProtocol.ToString();Proxy=(& netsh winhttp show proxy|Out-String);Dns=Get-DnsClientServerAddress -AddressFamily IPv4|Select-Object InterfaceAlias,ServerAddresses;Adapters=Get-NetAdapter|Select-Object Name,Status,LinkSpeed;Endpoints=@('login.microsoftonline.com','graph.microsoft.com','outlook.office365.com','teams.microsoft.com')|ForEach-Object{[pscustomobject]@{Host=$_;Dns=[bool](Resolve-DnsName $_ -ErrorAction SilentlyContinue);Https=(Test-NetConnection $_ -Port 443 -InformationLevel Quiet -WarningAction SilentlyContinue)}}}}
function Act($d,[scriptblock]$a){$script:Actions++;Log $d;if($DryRun){Log "DRY-RUN: $d";return};try{&$a;Log "SUCCESS: $d"}catch{$script:Failures++;Log "FAILED: $d - $($_.Exception.Message)"}}
State|ConvertTo-Json -Depth 7|Set-Content $before -Encoding UTF8
if(-not($FlushDns -or $ResetWinHttpProxy -or $EnableTls12 -or $RestartNetworkServices -or $RestartAdapter)){Write-Error 'Choose at least one repair action.';exit 2}
if($RestartAdapter -and -not $AdapterName){Write-Error '-AdapterName is required.';exit 2}
if(($RestartNetworkServices -or $RestartAdapter) -and -not $DryRun -and -not(Admin)){Write-Error 'Run from elevated PowerShell.';exit 4}
if(-not $Yes -and -not $DryRun){if((Read-Host 'Apply selected Microsoft 365 connectivity repairs? Type YES') -ne 'YES'){Log 'Cancelled.';exit 10}}
if($EnableTls12){Act 'Enabling TLS 1.2 for the current PowerShell session' {[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12}}
if($FlushDns){Act 'Flushing DNS resolver cache' {Clear-DnsClientCache}}
if($ResetWinHttpProxy){Act 'Resetting WinHTTP proxy' {& netsh.exe winhttp reset proxy|Out-Null;if($LASTEXITCODE){throw "netsh exited $LASTEXITCODE"}}}
if($RestartNetworkServices){foreach($s in 'Dnscache','NlaSvc','WinHttpAutoProxySvc'){if(Get-Service $s -ErrorAction SilentlyContinue){Act "Restarting $s" {Restart-Service $s -Force -ErrorAction Stop}}}}
if($RestartAdapter){Get-NetAdapter -Name $AdapterName -ErrorAction Stop|Out-Null;Act "Restarting adapter $AdapterName" {Restart-NetAdapter -Name $AdapterName -Confirm:$false}}
Start-Sleep 3;State|ConvertTo-Json -Depth 7|Set-Content $after -Encoding UTF8
if($script:Failures){exit 20};Log "Repair completed. Actions: $script:Actions";exit 0
