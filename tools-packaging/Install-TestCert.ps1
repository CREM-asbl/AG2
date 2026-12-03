#Requires -Version 5.1
<#
.SYNOPSIS Trust test cert machine-wide (one-time UAC), puis Add-AppxPackage sans admin.
.EXAMPLE .\tools-packaging\Install-TestCert.ps1 -CerPath $env:TEMP\ag2-leaf.cer
.EXAMPLE .\tools-packaging\Install-TestCert.ps1 -CerPath .\dist\AG2-test.cer -Install dist\AG2-2.7.2-windows.msixbundle
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory)][string]$CerPath,
  [string]$Install = ""
)
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
if (-not (Test-Path $CerPath)) { throw "CER introuvable: $CerPath" }
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
  $argList = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -CerPath `"$CerPath`""
  if ($Install) { $argList += " -Install `"$Install`"" }
  Start-Process powershell -Verb RunAs -ArgumentList $argList -Wait
  return
}
Import-Certificate -FilePath $CerPath -CertStoreLocation Cert:\LocalMachine\TrustedPeople | Out-Null
Import-Certificate -FilePath $CerPath -CertStoreLocation Cert:\LocalMachine\Root | Out-Null
Write-Output "trust-machine: OK"
if ($Install) { Add-AppxPackage $Install; Get-AppxPackage -Name CREM-asbl.AG2 | Select-Object Name,Version,Architecture,Status }
