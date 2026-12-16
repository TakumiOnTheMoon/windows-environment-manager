#Requires -Version 7.0
<#
.SYNOPSIS
    Read-only inventory of one application's artifacts (install, data, cache, startup, tasks, services).
.DESCRIPTION
    Step 1 (Discover) of the ten-step flow. Makes NO changes to the machine.
    Matches the uninstall registry by name and scans the usual artifact locations.
.PARAMETER Name
    Application name fragment as shown in Apps & Features (e.g. qBittorrent).
.PARAMETER ReportPath
    Optional markdown report path. Default: reports/<date>_<name>_APP_INVENTORY.md
.EXAMPLE
    pwsh ./scripts/audit/Get-AppInventory.ps1 -Name qBittorrent
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)][string]$Name,
    [string]$ReportPath,
    [switch]$NoReport
)

Import-Module (Join-Path $PSScriptRoot '..' 'lib' 'AppLifecycle.psm1') -Force

$entries = @(Get-AppUninstallEntry -Name $Name)
$installLocations = @($entries | ForEach-Object { $_.InstallLocation } | Where-Object { $_ })
$artifacts = @(Get-AppArtifacts -Name $Name -InstallLocation $installLocations)

Write-Host ""
Write-Host "=== Uninstall registry entries for '$Name' ===" -ForegroundColor Cyan
if ($entries.Count -eq 0) {
    Write-Host "  (none found)"
}
else {
    $entries | Format-Table DisplayName, DisplayVersion, Publisher, UninstallString -AutoSize | Out-String | Write-Host
}

Write-Host "=== Artifacts (read-only) ===" -ForegroundColor Cyan
$artifacts | Format-Table Type, Exists, SizeMB, Files, Protected, Path -AutoSize | Out-String | Write-Host

if (-not $NoReport) {
    if (-not $ReportPath) {
        $safe = ($Name -replace '[^A-Za-z0-9._-]', '_')
        $ReportPath = Join-Path (Split-Path $PSScriptRoot -Parent | Split-Path -Parent) 'reports' ("{0}_{1}_APP_INVENTORY.md" -f (Get-Date -Format 'yyyy-MM-dd'), $safe)
    }
    $out = [System.Collections.Generic.List[string]]::new()
    $out.Add("# App inventory (read-only): $Name")
    $out.Add("")
    $out.Add(("**Generated:** {0} · **User:** {1} · **Admin:** {2}" -f (Get-Date), $env:USERNAME, ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)))
    $out.Add("")
    $out.Add("## Uninstall registry entries")
    $out.Add("")
    if ($entries.Count -eq 0) {
        $out.Add("_None found._")
    }
    else {
        $out.Add("| DisplayName | Version | Publisher | InstallLocation | UninstallString | RegistryPath |")
        $out.Add("|---|---|---|---|---|---|")
        foreach ($e in $entries) {
            $out.Add(("| {0} | {1} | {2} | {3} | {4} | `{5}` |" -f $e.DisplayName, $e.DisplayVersion, $e.Publisher, $(if ($e.InstallLocation) { $e.InstallLocation } else { '-' }), $e.UninstallString, $e.RegistryPath))
        }
    }
    $out.Add("")
    $out.Add("## Artifacts")
    $out.Add("")
    $out.Add("| Type | Exists | SizeMB | Files | Protected | Path |")
    $out.Add("|---|---|---|---|---|---|")
    foreach ($a in $artifacts) {
        $out.Add(("| {0} | {1} | {2} | {3} | {4} | `{5}` |" -f $a.Type, $a.Exists, $(if ($null -ne $a.SizeMB) { $a.SizeMB } else { '-' }), $(if ($null -ne $a.Files) { $a.Files } else { '-' }), $a.Protected, $a.Path))
    }
    $out.Add("")
    $out.Add("> Read-only discovery. No changes were made. Any removal requires explicit approval.")
    New-Item -ItemType Directory -Force -Path (Split-Path $ReportPath) | Out-Null
    ($out -join "`r`n") | Set-Content -LiteralPath $ReportPath -Encoding UTF8
    Write-Host ""
    Write-Host "Report written (READ-ONLY): $ReportPath"
}
