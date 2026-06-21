#requires -Version 5.1
<# Created by Dewald Pretorius. Guarded Microsoft 365 endpoint and DNS recovery. #>
[CmdletBinding(SupportsShouldProcess=$true)]
param([ValidateSet('Diagnose','FlushDns')][string]$Action='Diagnose',[string[]]$Endpoints=@('login.microsoftonline.com','graph.microsoft.com','outlook.office.com','teams.microsoft.com'),[string]$OutputPath=(Join-Path ([Environment]::GetFolderPath('Desktop')) 'M365_Connectivity_Repair'))
$ErrorActionPreference='Stop';New-Item -ItemType Directory $OutputPath -Force|Out-Null;$s=Get-Date -Format yyyyMMdd_HHmmss
function Test-Endpoints{foreach($e in $Endpoints){[pscustomobject]@{Endpoint=$e;DNS=[bool](Resolve-DnsName $e -ErrorAction SilentlyContinue);HTTPS443=(Test-NetConnection $e -Port 443 -InformationLevel Quiet -WarningAction SilentlyContinue)}}}
$before=@(Test-Endpoints);$before|Export-Csv (Join-Path $OutputPath "before_$s.csv") -NoTypeInformation
if($Action-eq'FlushDns'-and$PSCmdlet.ShouldProcess('DNS client cache','Clear')){try{Clear-DnsClientCache}catch{Write-Error $_;exit 5}}
$after=@(Test-Endpoints);$after|Export-Csv (Join-Path $OutputPath "after_$s.csv") -NoTypeInformation;if(@($after|Where-Object{$_.DNS-and$_.HTTPS443}).Count-eq 0){exit 6};exit 0
