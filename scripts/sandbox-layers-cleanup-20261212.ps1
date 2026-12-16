# Delete orphaned Windows Sandbox data (approved by user 2026-12-12)
# Scope: Containers\Layers content, Containers\ContainerStorages + Snapshots content,
#        residual "Windows Sandbox.lnk". Dir skeletons kept. Log full inventory first.
$ErrorActionPreference = 'Continue'
$out = Join-Path (Split-Path $PSScriptRoot -Parent) 'reports\sandbox-layers-cleanup-20261212.txt'
$log = New-Object System.Collections.Generic.List[string]

$freeBefore = [math]::Round((Get-PSDrive C).Free / 1GB, 2)
$log += "Free C: before = $freeBefore GB"

# Inventory first (audit trail; reports/ is git-ignored)
$targets = @(
    'C:\ProgramData\Microsoft\Windows\Containers\Layers',
    'C:\ProgramData\Microsoft\Windows\Containers\ContainerStorages',
    'C:\ProgramData\Microsoft\Windows\Containers\Snapshots'
)
foreach ($t in $targets) {
    $files = Get-ChildItem -LiteralPath $t -Recurse -File -Force -ErrorAction SilentlyContinue
    $bytes = ($files | Measure-Object Length -Sum).Sum
    $log += ('INVENTORY {0} : {1} files, {2:N2} GB' -f $t, $files.Count, ($bytes/1GB))
}

# Delete CONTENTS (keep dir skeletons)
foreach ($t in $targets) {
    Get-ChildItem -LiteralPath $t -Force -ErrorAction SilentlyContinue | ForEach-Object {
        Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $_.FullName) { $log += "FAILED-TO-DELETE: $($_.FullName)" }
        else { $log += "DELETED: $($_.FullName)" }
    }
}

# Residual Start Menu shortcut
$lnk = 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\Windows Sandbox.lnk'
if (Test-Path -LiteralPath $lnk) {
    Remove-Item -LiteralPath $lnk -Force -ErrorAction SilentlyContinue
    $log += ("Sandbox lnk deleted: {0}" -f (-not (Test-Path -LiteralPath $lnk)))
} else { $log += 'Sandbox lnk already gone.' }

Start-Sleep -Seconds 5
$freeAfter = [math]::Round((Get-PSDrive C).Free / 1GB, 2)
$log += "Free C: after  = $freeAfter GB (reclaimed ~$([math]::Round($freeAfter - $freeBefore, 2)) GB)"
$log | Set-Content -LiteralPath $out -Encoding UTF8
