#Requires -Version 7.0
<#
.SYNOPSIS
    Restore quarantined items back to their original paths (or list the quarantine).
.DESCRIPTION
    Reads quarantine/<Name>_<timestamp>/manifest.json and moves items back.
    Without -Directory: lists all quarantine folders (read-only).
.PARAMETER Directory
    Quarantine folder to restore from.
.PARAMETER Alias
    Restore only one item by its alias (stored file/folder name).
.PARAMETER WhatIf
    Preview what would be restored.
.EXAMPLE
    pwsh ./scripts/restore/Restore-Quarantine.ps1
.EXAMPLE
    pwsh ./scripts/restore/Restore-Quarantine.ps1 -Directory ./quarantine/qBittorrent_20261216_191527 -WhatIf
#>
[CmdletBinding()]
param(
    [string]$Directory,
    [string]$Alias,
    [switch]$WhatIf
)

Import-Module (Join-Path $PSScriptRoot '..' 'lib' 'AppLifecycle.psm1') -Force

if (-not $Directory) {
    Write-Host "Quarantine items:" -ForegroundColor Cyan
    $items = @(Get-QuarantineItem)
    if ($items.Count -eq 0) { Write-Host "  (none)"; return }
    foreach ($i in $items) {
        Write-Host ("{0}  manifest={1}" -f $i.Name, $i.HasManifest)
        foreach ($e in $i.Entries) {
            Write-Host ("    {0} -> {1} ({2}, {3} files, {4:N2} MB)" -f $e.Alias, $e.OriginalPath, $e.Type, $e.Files, ($e.SizeBytes / 1MB))
        }
    }
    return
}

if (-not (Test-Path -LiteralPath $Directory)) { throw "Quarantine directory not found: $Directory" }
$restored = @(Restore-QuarantineItem -Directory $Directory -Alias $Alias -WhatIf:$WhatIf)
if ($WhatIf) {
    Write-Host "Would restore:" -ForegroundColor Yellow
    $restored | ForEach-Object { Write-Host "  $_" }
}
else {
    Write-Host "Restored:" -ForegroundColor Green
    $restored | ForEach-Object { Write-Host "  $_" }
}
