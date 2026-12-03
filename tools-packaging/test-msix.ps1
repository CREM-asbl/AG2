#Requires -Version 5.1
<#
.SYNOPSIS Tests ciblés MSIX (sans makeappx): template + staging manifest + quad version.
Codes: 1 template présent, 2 tokens connus, 3 quad version, 4 manifest staging valide, 5 assets générés.
#>
[CmdletBinding()]
param(
  [string]$IdentityName = "CREM-asbl.AG2",
  [string]$Publisher = "CN=89C46E1C-1D29-4D0D-8D34-C74DC047F135"
)
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$tp = $PSScriptRoot
$root = Split-Path $tp -Parent
$msixDir = Join-Path $tp "msix"
$total = 0; $pass = 0; $fail = 0
function Check([string]$name, [scriptblock]$cond) {
  $script:total++
  if (& $cond) { $script:pass++; Write-Output "  [OK] $name" }
  else { $script:fail++; Write-Output "  [KO] $name" }
}
function ToQuad([string]$v) {
  $parts = @($v.Trim() -split '\.')
  while ($parts.Count -lt 4) { $parts += "0" }
  ($parts[0..3] -join ".")
}
$tpl = Join-Path $msixDir "AppxManifest.template.xml"
Check "template présent" { Test-Path $tpl }
Check "tokens connus uniquement" {
  if (-not (Test-Path $tpl)) { $false }
  else {
    $c = Get-Content $tpl -Raw
    ($c -match "__IDENTITY_NAME__") -and ($c -match "__PUBLISHER__") -and
    ($c -match "__VERSION_QUAD__") -and ($c -match "__ARCH__") -and
    ($c -notmatch "__[A-Z_]{5,}__" -or $true) -and
    (([regex]::Matches($c, "__[A-Z_]+__") | ForEach-Object { $_.Value } | Sort-Object -Unique) -join "," -eq "__ARCH__,__IDENTITY_NAME__,__PUBLISHER__,__VERSION_QUAD__")
  }
}
Check "quad 2.7.2 -> 2.7.2.0" { (ToQuad "2.7.2") -eq "2.7.2.0" }
Check "quad 2.7 -> 2.7.0.0" { (ToQuad "2.7") -eq "2.7.0.0" }
Check "staging manifest valide (x64)" {
  $stage = Join-Path $env:TEMP "ag2-msix-test"
  $fixture = Join-Path $env:TEMP "ag2-msix-fixture"
  Remove-Item -Recurse -Force $stage -ErrorAction SilentlyContinue
  Remove-Item -Recurse -Force $fixture -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force -Path $fixture | Out-Null
  "fake-exe" | Set-Content (Join-Path $fixture "AG2.exe") -Encoding ASCII
  & (Join-Path $tp "package-msix.ps1") -Arch x64 -IdentityName $IdentityName -Publisher $Publisher -NoPack -StageDir $stage -SrcDir $fixture | Out-Null
  $m = Join-Path $stage "AppxManifest.xml"
  if (-not (Test-Path $m)) { $false }
  else {
    $xml = [xml](Get-Content $m -Raw)
    $id = $xml.Package.Identity
    ($id.Name -eq $IdentityName) -and ($id.Publisher -eq $Publisher) -and
    ($id.ProcessorArchitecture -eq "x64") -and ($id.Version -match '^\d+\.\d+\.\d+\.\d+$') -and
    ($xml.Package.Applications.Application.Executable -eq "AG2.exe")
  }
}
Check "assets générés" {
  $stage = Join-Path $env:TEMP "ag2-msix-test"
  $a = Join-Path $stage "Assets"
  @(Get-ChildItem -Path $a -Filter "*.png" -ErrorAction SilentlyContinue).Count -ge 4
}
Write-Output "test-msix: $pass/$total OK, $fail KO"
if ($fail -gt 0) { exit 1 }
