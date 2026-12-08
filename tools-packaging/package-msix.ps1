#Requires -Version 5.1
<#
.SYNOPSIS Prototype MSIX: staging depuis build Xojo + manifest + assets, pack makeappx, bundle x64+x86.
Prototype local non signé (signature via Partner Center/Store). Placeholders Identity/Publisher à corriger.
.EXAMPLE .\tools-packaging\package-msix.ps1 -Arch x64 -NoPack
.EXAMPLE .\tools-packaging\package-msix.ps1 -Arch both
#>
[CmdletBinding()]
param(
  [ValidateSet("x64", "x86", "both")][string]$Arch = "x64",
  [string]$IdentityName = "CREM-asbl.AG2",
  [string]$Publisher = "CN=89C46E1C-1D29-4D0D-8D34-C74DC047F135",
  [switch]$NoPack,
  [string]$StageDir = "",
  [string]$SrcDir = "",
  [string]$OutDir = "",
  [string]$BuildsDir = "",
  [string]$SignThumbprint = "",
  [switch]$ExportCer
)
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$tp = $PSScriptRoot
$root = Split-Path $tp -Parent
$msixDir = Join-Path $tp "msix"
$ver = (Get-Content (Join-Path $root "VERSION") -Raw).Trim()
function ToQuad([string]$v) {
  $parts = @($v.Trim() -split '\.')
  while ($parts.Count -lt 4) { $parts += "0" }
  ($parts[0..3] -join ".")
}
$quad = ToQuad $ver
$tpl = Join-Path $msixDir "AppxManifest.template.xml"
if (-not (Test-Path $tpl)) { throw "Template introuvable: $tpl" }
$logo = Join-Path $root "LogoAG.ico"
if (-not (Test-Path $logo)) { throw "LogoAG.ico introuvable: $logo" }

function FindMakeAppx() {
  foreach ($fixed in @("C:\Tools\MSIX-Toolkit\makeappx.exe")) {
    if (Test-Path $fixed) { return $fixed }
  }
  foreach ($kit in @("C:\Program Files (x86)\Windows Kits\10\bin")) {
    if (-not (Test-Path $kit)) { continue }
    $hit = Get-ChildItem -Path $kit -Recurse -Filter "makeappx.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($hit) { return $hit.FullName }
  }
  return $null
}

function Get-OutDir() {
  if ($OutDir) { return $OutDir }
  $buildsRoot = if ($BuildsDir) { $BuildsDir } elseif ($env:AG2_BUILDS) { $env:AG2_BUILDS } else { Join-Path $root "Builds - AG" }
  return (Join-Path $buildsRoot "dist")
}

function Build-One([string]$a, [string]$stageOverride, [string]$srcOverride, [string]$buildsOverride) {
  $t0 = Get-Date
  $buildName = if ($a -eq "x64") { "Windows 64 bit" } else { "Windows" }
  $buildsRoot = if ($buildsOverride) { $buildsOverride } elseif ($env:AG2_BUILDS) { $env:AG2_BUILDS } else { Join-Path $root "Builds - AG" }
  $src = if ($srcOverride) { $srcOverride } else { Join-Path (Join-Path $buildsRoot $buildName) "AG2" }
  if (-not (Test-Path $src -PathType Container)) { throw "Dossier build Windows introuvable: $src (lancer build IDE d'abord ou -BuildsDir)" }
  $exe = Get-ChildItem -Path $src -Filter "AG2.exe" | Select-Object -First 1
  if (-not $exe) { throw "AG2.exe introuvable sous $src" }
  $stage = if ($stageOverride) { $stageOverride } else { Join-Path $env:TEMP "ag2-msix-$a" }
  Remove-Item -Recurse -Force $stage -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force -Path $stage | Out-Null
  Copy-Item (Join-Path $src "*") $stage -Recurse -Force
  Copy-Item (Join-Path $root "Changelog.md") (Join-Path $stage "Changelog.md") -Force -ErrorAction SilentlyContinue
  $manifest = (Get-Content $tpl -Raw).
    Replace("__IDENTITY_NAME__", $IdentityName).
    Replace("__PUBLISHER__", $Publisher).
    Replace("__VERSION_QUAD__", $quad).
    Replace("__ARCH__", $a)
  Set-Content (Join-Path $stage "AppxManifest.xml") $manifest -Encoding UTF8
  $assets = Join-Path $stage "Assets"
  New-Item -ItemType Directory -Force -Path $assets | Out-Null
  $sizes = @(
    @("Square150x150Logo.png", "150x150"),
    @("Square44x44Logo.png", "44x44"),
    @("Wide310x150Logo.png", "310x150"),
    @("SplashScreen.png", "620x300"),
    @("StoreLogo.png", "50x50")
  )
  foreach ($s in $sizes) {
    & magick $logo -background none -resize "$($s[1])!" (Join-Path $assets $s[0]) 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path (Join-Path $assets $s[0]))) { throw "Asset Echec: $($s[0])" }
  }
  if ($NoPack) { Write-Output "package-msix ${a}: stage $stage"; return $stage }
  $makeappx = FindMakeAppx
  if (-not $makeappx) { throw "makeappx.exe introuvable: installer Windows SDK (App packaging tools) ou MSIX Packaging Tool" }
  $out = Get-OutDir
  New-Item -ItemType Directory -Path $out -Force | Out-Null
  $msix = Join-Path $out "AG2-$ver-windows-$a.msix"
  if (Test-Path $msix) { Remove-Item $msix -Force }
  & $makeappx pack /d $stage /p $msix /nv 2>&1 | Out-String | Write-Host
  if ($LASTEXITCODE -ne 0 -or -not (Test-Path $msix)) { throw "makeappx pack Echec ($a)" }
  $sec = [math]::Round(((Get-Date) - $t0).TotalSeconds, 1)
  Write-Host "package-msix ${a}: $msix (${sec}s)"
  return $msix
}

function Sign-Package([string]$pkg, [string]$thumb) {
  if (-not $thumb) { return }
  $sign = Join-Path (Split-Path (FindMakeAppx) -Parent) "signtool.exe"
  if (-not (Test-Path $sign)) { throw "signtool.exe introuvable pres de makeappx" }
  & $sign sign /fd SHA256 /sha1 $thumb $pkg 2>&1 | Out-String | Write-Output
  if ($LASTEXITCODE -ne 0 -and -not (Test-Path $pkg)) { throw "sign Echec: $pkg" }
}

if ($Arch -eq "both") {
  $m64 = Build-One "x64" "" "" $BuildsDir
  $m86 = Build-One "x86" "" "" $BuildsDir
  Sign-Package $m64 $SignThumbprint
  Sign-Package $m86 $SignThumbprint
  if ($NoPack) { return }
  $makeappx = FindMakeAppx
  if (-not $makeappx) { throw "makeappx.exe introuvable: installer Windows SDK (App packaging tools) ou MSIX Packaging Tool" }
  $out = Get-OutDir
  New-Item -ItemType Directory -Path $out -Force | Out-Null
  $bundleIn = Join-Path $env:TEMP "ag2-msix-bundle-in"
  Remove-Item -Recurse -Force $bundleIn -ErrorAction SilentlyContinue
  New-Item -ItemType Directory -Force -Path $bundleIn | Out-Null
  Copy-Item $m64, $m86 $bundleIn -Force
  $bundle = Join-Path $out "AG2-$ver-windows.msixbundle"
  if (Test-Path $bundle) { Remove-Item $bundle -Force }
  & $makeappx bundle /d $bundleIn /p $bundle /bv $quad 2>&1 | Out-String | Write-Output
  if ($LASTEXITCODE -ne 0 -or -not (Test-Path $bundle)) { throw "makeappx bundle Echec (voir log ci-dessus)" }
  Sign-Package $bundle $SignThumbprint
  Write-Output "package-msix bundle: $bundle"
} else {
  $single = Build-One $Arch $StageDir $SrcDir $BuildsDir | Select-Object -Last 1
  Sign-Package $single $SignThumbprint
}
