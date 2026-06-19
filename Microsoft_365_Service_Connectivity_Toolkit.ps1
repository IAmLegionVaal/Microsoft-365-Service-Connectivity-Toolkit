#requires -Version 5.1
[CmdletBinding()]
param([string[]]$Targets=@('login.microsoftonline.com','outlook.office.com','teams.microsoft.com','graph.microsoft.com','www.office.com'),[string]$OutputPath)
$stamp=Get-Date -Format 'yyyyMMdd_HHmmss'
if([string]::IsNullOrWhiteSpace($OutputPath)){$OutputPath=Join-Path ([Environment]::GetFolderPath('Desktop')) 'M365_Connectivity_Reports'}
New-Item -ItemType Directory -Path $OutputPath -Force|Out-Null
$rows=@()
foreach($target in $Targets){$dnsOk=$false;$addresses=$null;$tcpOk=$false;$ms=$null;try{$answers=Resolve-DnsName $target -Type A -ErrorAction Stop;$addresses=($answers.IPAddress -join ', ');$dnsOk=$true}catch{};$sw=[Diagnostics.Stopwatch]::StartNew();try{$tcpOk=Test-NetConnection -ComputerName $target -Port 443 -InformationLevel Quiet -WarningAction SilentlyContinue}catch{};$sw.Stop();$ms=$sw.ElapsedMilliseconds;$rows+=[PSCustomObject]@{Target=$target;DnsSuccess=$dnsOk;Addresses=$addresses;Https443Reachable=$tcpOk;TestTimeMs=$ms;TestedAt=Get-Date}}
$rows|Export-Csv (Join-Path $OutputPath "m365_connectivity_$stamp.csv") -NoTypeInformation -Encoding UTF8
$rows|ConvertTo-Json -Depth 5|Set-Content (Join-Path $OutputPath "m365_connectivity_$stamp.json") -Encoding UTF8
$html="<h1>Microsoft 365 Service Connectivity</h1><p>Generated $(Get-Date)</p>$($rows|ConvertTo-Html -Fragment)"
$html|ConvertTo-Html -Title 'Microsoft 365 Connectivity'|Set-Content (Join-Path $OutputPath "m365_connectivity_$stamp.html") -Encoding UTF8
$rows|Format-Table -AutoSize
Write-Host "Reports saved to: $OutputPath" -ForegroundColor Green
