#Requires -Version 5.1
<#
.SYNOPSIS Package Windows: zip portable (source arch-dependante).
#>
[CmdletBinding()]
param([ValidateSet("x64", "x86")][string]$Arch = "x64")
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$t0 = Get-Date
$root = Split-Path $PSScriptRoot -Parent
$ver = (Get-Content (Join-Path $root "VERSION") -Raw).Trim()
$builds = Join-Path $root "Builds - AG"
$dist = Join-Path $builds "dist"
New-Item -ItemType Directory -Path $dist -Force | Out-Null
$buildName = if ($Arch -eq "x64") { "Windows 64 bit" } else { "Windows" }
$src = Join-Path (Join-Path $builds $buildName) "AG2"
if (-not (Test-Path $src -PathType Container)) { throw "Dossier build Windows introuvable: $src (lancer build IDE d'abord)" }
$exe = Get-ChildItem -Path $src -Filter "AG2.exe" | Select-Object -First 1
if (-not $exe) { throw "AG2.exe introuvable sous $src" }
Copy-Item (Join-Path $root "Changelog.md") (Join-Path $src "Changelog.md") -Force
$zip = Join-Path $dist "AG2-$ver-windows-$Arch.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive -Path ($src + "\*") -DestinationPath $zip -CompressionLevel Optimal
$sec = [math]::Round(((Get-Date) - $t0).TotalSeconds, 1)
$mb = [math]::Round((Get-Item $zip).Length / 1MB, 1)
Write-Output "package-windows $Arch : $zip (${mb}MB, ${sec}s)"
