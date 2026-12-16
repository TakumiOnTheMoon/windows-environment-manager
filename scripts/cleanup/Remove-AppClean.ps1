#Requires -Version 7.0
<#
.SYNOPSIS
    Cleanly uninstall an application: official uninstaller first, then quarantine leftovers.
.DESCRIPTION
    Implements the ten-step flow for one app:
      1. Discover (uninstall entry + artifacts)         [always, read-only]
      2. Backup (.reg exports + file manifests)          [-Execute]
      3. Official uninstaller (UninstallString)          [-Execute]
      4. Quarantine leftovers (restorable, manifest.json)[-Execute]
      5. Verify + write execution record                 [-Execute]

    DEFAULT IS A DRY RUN. Nothing changes unless -Execute is passed.
    Requires explicit user approval before -Execute (see AGENTS.md stage 4).
    Protected system areas are never quarantined.
.PARAMETER Name
    Application name as shown in Apps & Features (e.g. qBittorrent).
.PARAMETER Execute
    Perform backup, uninstall and quarantine. Without it: preview only.
.PARAMETER Quiet
    Pass silent switches to the uninstaller (/S for NSIS, /qn for msiexec).
.PARAMETER Elevate
    Start the uninstaller elevated (UAC prompt).
.PARAMETER KeepData
    Keep %APPDATA%/%LOCALAPPDATA% app data (only quarantine install-dir leftovers).
.PARAMETER Exact
    Require an exact DisplayName match instead of a substring match.
.EXAMPLE
    pwsh ./scripts/cleanup/Remove-AppClean.ps1 -Name qBittorrent
.EXAMPLE
    pwsh ./scripts/cleanup/Remove-AppClean.ps1 -Name qBittorrent -Execute -Quiet -Elevate
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)][string]$Name,
    [switch]$Execute,
    [switch]$Quiet,
    [switch]$Elevate,
    [switch]$KeepData,
    [switch]$Exact
)

Import-Module (Join-Path $PSScriptRoot '..' 'lib' 'AppLifecycle.psm1') -Force

$repoRoot = Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent
$mode = if ($Execute) { 'EXECUTE' } else { 'DRY-RUN (preview only)' }

Write-Host ""
Write-Host "=== Remove-AppClean: $Name [$mode] ===" -ForegroundColor Cyan

# --- 1. Discover -------------------------------------------------------------
$entries = @(Get-AppUninstallEntry -Name $Name -Exact:$Exact)
if ($entries.Count -eq 0) {
    Write-Host "No uninstall registry entry matches '$Name'. Nothing to do." -ForegroundColor Yellow
    return
}
$installLocations = @($entries | ForEach-Object { $_.InstallLocation } | Where-Object { $_ })
$artifacts = @(Get-AppArtifacts -Name $Name -InstallLocation $installLocations)

Write-Host ""
Write-Host "Uninstall entry:" -ForegroundColor Cyan
$entries | Format-List DisplayName, DisplayVersion, Publisher, UninstallString, QuietUninstallString, RegistryPath | Out-String | Write-Host
Write-Host "Artifacts:" -ForegroundColor Cyan
$artifacts | Format-Table Type, Exists, SizeMB, Files, Protected, Path -AutoSize | Out-String | Write-Host

if (-not $Execute) {
    Write-Host "DRY RUN: no changes made. Re-run with -Execute after explicit approval." -ForegroundColor Yellow
    return
}

# --- 2. Backup ---------------------------------------------------------------
$dataDirs = @($artifacts | Where-Object { $_.Type -eq 'Directory' -and $_.Exists } | ForEach-Object { $_.Path })
$backup = New-AppBackup -Name $Name -UninstallEntry $entries -Path $dataDirs
Write-Host "Backup: $($backup.Directory)" -ForegroundColor Green

# --- 3. Official uninstaller -------------------------------------------------
$uninstallResults = @()
foreach ($e in $entries) {
    Write-Host "Running official uninstaller: $($e.UninstallString)" -ForegroundColor Cyan
    $r = Invoke-OfficialUninstall -UninstallEntry $e -Quiet:$Quiet -Elevate:$Elevate
    $uninstallResults += $r
    Write-Host ("  -> exit code: {0}" -f $r.ExitCode)
}

# --- 4. Quarantine leftovers -------------------------------------------------
$leftover = @()
foreach ($e in $entries) {
    if ($e.InstallLocation -and (Test-Path -LiteralPath $e.InstallLocation)) { $leftover += $e.InstallLocation }
}
$leftover += @("$env:APPDATA\$Name", "$env:LOCALAPPDATA\$Name", "$env:ProgramData\$Name")
if ($KeepData) {
    $leftover = @($leftover | Where-Object { $_ -ne "$env:APPDATA\$Name" -and $_ -ne "$env:LOCALAPPDATA\$Name" })
}
$leftover = @($leftover | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique)

$quarantine = $null
if ($leftover.Count -gt 0) {
    Write-Host "Quarantining leftovers:" -ForegroundColor Cyan
    $leftover | ForEach-Object { Write-Host "  $_" }
    $quarantine = Move-ToQuarantine -Name $Name -Path $leftover
    Write-Host "Quarantine: $($quarantine.Directory)" -ForegroundColor Green
}
else {
    Write-Host "No leftovers found after uninstall." -ForegroundColor Green
}

# --- 5. Verify ---------------------------------------------------------------
$afterEntries = @(Get-AppUninstallEntry -Name $Name -Exact:$Exact)
$afterArtifacts = @(Get-AppArtifacts -Name $Name -InstallLocation $installLocations)
$stillThere = @($afterArtifacts | Where-Object { $_.Exists })

Write-Host ""
Write-Host "=== Verify ===" -ForegroundColor Cyan
Write-Host ("Uninstall entry remaining: {0}" -f $afterEntries.Count)
Write-Host ("Artifacts still present:   {0}" -f $stillThere.Count)
if ($stillThere.Count -gt 0) { $stillThere | Format-Table Type, Path -AutoSize | Out-String | Write-Host }

# --- 6. Record ---------------------------------------------------------------
$safeName = ($Name -replace '[^A-Za-z0-9._-]', '_')
$reportName = "{0}_{1}_UNINSTALL.md" -f (Get-Date -Format 'yyyy-MM-dd'), $safeName
$reportPath = Join-Path (Join-Path $repoRoot 'reports') $reportName
$out = [System.Collections.Generic.List[string]]::new()
$out.Add("# $Name - clean uninstall record")
$out.Add("")
$out.Add(("- **Date:** {0}" -f (Get-Date)))
$out.Add(("- **User:** {0} | **Elevated:** {1}" -f $env:USERNAME, ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)))
$out.Add(("- **Mode:** Execute | Quiet=$Quiet | Elevate=$Elevate | KeepData=$KeepData"))
$out.Add("")
$out.Add("## Discovered")
$out.Add("")
$out.Add('| DisplayName | Version | Publisher | UninstallString | RegistryPath |')
$out.Add('|---|---|---|---|---|')
foreach ($e in $entries) { $out.Add(('| {0} | {1} | {2} | `{3}` | `{4}` |' -f $e.DisplayName, $e.DisplayVersion, $e.Publisher, $e.UninstallString, $e.RegistryPath)) }
$out.Add('')
$out.Add('## Artifacts before')
$out.Add('')
$out.Add('| Type | Exists | SizeMB | Files | Protected | Path |')
$out.Add('|---|---|---|---|---|---|')
foreach ($a in $artifacts) { $out.Add(('| {0} | {1} | {2} | {3} | {4} | `{5}` |' -f $a.Type, $a.Exists, $a.SizeMB, $a.Files, $a.Protected, $a.Path)) }
$out.Add('')
$out.Add('## Backup')
$out.Add('')
$out.Add(('- Directory: `{0}`' -f $backup.Directory))
foreach ($f in @($backup.RegistryExports) + @($backup.Manifests)) { $out.Add(('- `{0}`' -f $f)) }
$out.Add('')
$out.Add('## Official uninstaller')
$out.Add('')
foreach ($r in $uninstallResults) { $out.Add(('- `{0} {1}` -> exit code {2}' -f $r.Executable, $r.Arguments, $r.ExitCode)) }
$out.Add('')
$out.Add('## Quarantine (restorable)')
$out.Add('')
if ($quarantine -and $quarantine.Directory) {
    $out.Add(('- Directory: `{0}`' -f $quarantine.Directory))
    foreach ($q in $quarantine.Entries) {
        $out.Add(('- `{0}` -> `{1}` ({2}, {3} files, {4:N2} MB)' -f $q.OriginalPath, $q.Alias, $q.Type, $q.Files, ($q.SizeBytes / 1MB)))
    }
    $out.Add('')
    $out.Add(('- Restore: `pwsh ./scripts/restore/Restore-Quarantine.ps1 -Directory "{0}"`' -f $quarantine.Directory))
}
else { $out.Add('_None._') }
$out.Add('')
$out.Add('## Verify after')
$out.Add('')
$out.Add(('- Uninstall entry remaining: {0}' -f $afterEntries.Count))
$out.Add(('- Artifacts still present: {0}' -f $stillThere.Count))
foreach ($s in $stillThere) { $out.Add(('  - {0}: `{1}`' -f $s.Type, $s.Path)) }
New-Item -ItemType Directory -Force -Path (Split-Path $reportPath) | Out-Null
($out -join "`r`n") | Set-Content -LiteralPath $reportPath -Encoding UTF8
Write-Host ""
Write-Host "Record written: $reportPath" -ForegroundColor Green
