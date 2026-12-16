# Plan C step 1: re-enable Windows Sandbox (approved), record Layers baseline for comparison
$ProgressPreference = 'SilentlyContinue'
$out = Join-Path (Split-Path $PSScriptRoot -Parent) 'reports\sandbox-enable-20261213.txt'
$log = New-Object System.Collections.Generic.List[string]

# Baseline: count layer dirs + physical estimate
$layerRoot = 'C:\ProgramData\Microsoft\Windows\Containers\Layers'
$dirs = Get-ChildItem $layerRoot -Directory -Force -ErrorAction SilentlyContinue
$log += ("Layers baseline: {0} layer dirs" -f $dirs.Count)
$log += "Free C: before = $([math]::Round((Get-PSDrive C).Free/1GB,2)) GB"

$r = & dism /online /enable-feature /featurename:Containers-DisposableClientVM /norestart 2>&1 |
    ForEach-Object { $_.ToString() } | Where-Object { $_ -match '\S' -and $_ -notmatch '%$' }
$log += ($r | Select-Object -Last 10)
$log += ("Feature state: {0}" -f (Get-CimInstance Win32_OptionalFeature -Filter "Name='Containers-DisposableClientVM'").InstallState)
$log += "NOTE: reboot required before Windows Sandbox can run."
$log | Set-Content -LiteralPath $out -Encoding UTF8
