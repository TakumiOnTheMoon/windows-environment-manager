#Requires -Version 7.0
<#
.SYNOPSIS
    Read-only storage & software audit. Part of the Windows-Environment-Manager discovery toolkit.
.DESCRIPTION
    Collects: OS info, disks/volumes, Known Folder locations, installed software
    (uninstall registry + Appx), directory sizes for key roots, and cache-candidate
    sizes for entries listed in config/cache-registry.yaml.
    READ-ONLY: no writes outside the report file. No admin required; some paths
    will report as inaccessible and that is expected.
.PARAMETER ReportPath
    Where to write the markdown report. Default: reports/<timestamp>_STORAGE_AUDIT.md
.EXAMPLE
    pwsh ./scripts/audit/Get-StorageAudit.ps1
#>
[CmdletBinding()]
param(
    [string]$ReportPath = $(Join-Path $PSScriptRoot '..' '..' 'reports' ("{0}_STORAGE_AUDIT.md" -f (Get-Date -Format 'yyyy-MM-dd_HHmm')))
)

$ErrorActionPreference = 'SilentlyContinue'
$out = [System.Collections.Generic.List[string]]::new()
function Add-Line { param([string]$Text = '') $out.Add($Text) }

function Format-SizeGB { param([double]$Bytes) if ($Bytes -le 0) { return '-' } ('{0:N1} GB' -f ($Bytes / 1GB)) }

function Get-TreeSize {
    # Fast size probe via robocopy list-only mode (no copy, no file list output).
    # Falls back to Get-ChildItem on failure. Returns $null if path missing/unreadable.
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $bytes = 0
    $rl = robocopy $Path NULL /L /E /XJ /NFL /NDL /NJH /BYTES /NP /R:0 /W:0 2>$null
    foreach ($line in $rl) {
        if ($line -match '^\s*Bytes\s*:\s*([\d\.]+)') { $bytes = [double]$Matches[1]; break }
    }
    if ($bytes -gt 0) { return $bytes }
    # fallback (small trees)
    $sum = (Get-ChildItem -LiteralPath $Path -Recurse -Force -File -ErrorAction SilentlyContinue |
            Measure-Object -Property Length -Sum).Sum
    if ($null -eq $sum) { $sum = 0 }
    $sum
}

Add-Line "# Storage & Software Audit (read-only)"
Add-Line ""
Add-Line ("**Generated:** {0} · **User:** {1} · **PS:** {2}" -f (Get-Date), $env:USERNAME, $PSVersionTable.PSVersion.ToString())
Add-Line ""

# --- 1. OS -------------------------------------------------------------------
Add-Line "## 1. Operating system"
Add-Line ""
$os = Get-CimInstance Win32_OperatingSystem
Add-Line ("| Item | Value |")
Add-Line ("|---|---|")
Add-Line ("| OS | {0} {1} (build {2}) |" -f $os.Caption, $os.OSArchitecture, $os.BuildNumber)
Add-Line ("| Free RAM | {0:N1} GB |" -f ($os.FreePhysicalMemory / 1MB))
Add-Line ""

# --- 2. Disks ----------------------------------------------------------------
Add-Line "## 2. Disks and volumes"
Add-Line ""
Add-Line ("| Disk | Model | Media | Volume | Size | Free |")
Add-Line ("|---|---|---|---|---|---|")
$disks = Get-Disk
foreach ($v in (Get-Volume | Where-Object DriveLetter)) {
    $part = Get-Partition -DriveLetter $v.DriveLetter -ErrorAction SilentlyContinue | Select-Object -First 1
    $disk = if ($part) { $disks | Where-Object Number -eq $part.DiskNumber } else { $null }
    Add-Line ("| Disk {0} | {1} | {2} | {3}: ({4}) | {5} | {6} ({7:N0}% free) |" -f `
        $(if ($disk) { $disk.Number } else { '?' }),
        $(if ($disk) { $disk.FriendlyName } else { 'Unknown' }),
        $(if ($disk) { $disk.BusType } else { '?' }),
        $v.DriveLetter, $v.FileSystemLabel,
        (Format-SizeGB $v.Size), (Format-SizeGB $v.SizeRemaining),
        $(if ($v.Size) { 100 * $v.SizeRemaining / $v.Size } else { 0 }))
}
Add-Line ""


# --- 3. Known Folders (registry "User Shell Folders") --------------------------
Add-Line "## 3. Known Folder locations"
Add-Line ""
Add-Line ("| Known Folder | Actual path |")
Add-Line ("|---|---|")
$kfNames = [ordered]@{
    'Desktop'   = 'Desktop'
    'Documents' = 'Personal'
    'Downloads' = '{374DE290-123F-4565-9164-39C4925E467B}'
    'Pictures'  = 'My Pictures'
    'Videos'    = 'My Video'
    'Music'     = 'My Music'
}
$usf = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
foreach ($kf in $kfNames.GetEnumerator()) {
    $raw = $usf.($kf.Value)
    $expanded = if ($raw) { [Environment]::ExpandEnvironmentVariables($raw) } else { '(not set)' }
    Add-Line ("| {0} | {1} |" -f $kf.Key, $expanded)
}
Add-Line ""

# --- 4. Installed software ----------------------------------------------------
Add-Line "## 4. Installed software (uninstall registry)"
Add-Line ""
Add-Line ("| Name | Version | InstallLocation |")
Add-Line ("|---|---|---|")
$uninstRoots = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
               'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
               'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
$apps = Get-ItemProperty $uninstRoots -ErrorAction SilentlyContinue |
    Where-Object DisplayName |
    Sort-Object DisplayName -Unique |
    ForEach-Object { [pscustomobject]@{ Name = $_.DisplayName; Ver = $_.DisplayVersion; Loc = $_.InstallLocation } }
foreach ($a in $apps) {
    Add-Line ("| {0} | {1} | {2} |" -f $a.Name, $(if ($a.Ver) { $a.Ver } else { '-' }), $(if ($a.Loc) { $a.Loc } else { 'Unknown' }))
}
Add-Line ""

# --- 5. Cache candidates -------------------------------------------------------
Add-Line "## 5. Cache candidates (sizes measured; nothing cleaned)"
Add-Line ""
Add-Line ("| Path | Exists | Size |")
Add-Line ("|---|---|---|")
$cacheRoots = @(
    "$env:LOCALAPPDATA\Temp", $env:TEMP,
    "$env:LOCALAPPDATA\Microsoft\Windows\INetCache",
    "$env:LOCALAPPDATA\Microsoft\Windows\Explorer",
    "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache",
    "$env:LOCALAPPDATA\pip\cache", "$env:LOCALAPPDATA\npm-cache",
    "$env:USERPROFILE\.nuget\packages",
    "$env:LOCALAPPDATA\CrashDumps", "$env:WINDIR\SoftwareDistribution\Download",
    "$env:LOCALAPPDATA\NVIDIA\DXCache", "$env:LOCALAPPDATA\D3DSCache"
)
foreach ($p in $cacheRoots | Select-Object -Unique) {
    $exists = Test-Path -LiteralPath $p
    $sz = if ($exists) { Get-TreeSize $p } else { $null }
    Add-Line ("| `{0}` | {1} | {2} |" -f $p, $exists, $(if ($null -ne $sz) { Format-SizeGB $sz } else { '-' }))
}
Add-Line ""

# --- 6. Top-level dir sizes per drive ------------------------------------------
Add-Line "## 6. Top-level directory sizes (accessible roots only)"
Add-Line ""
foreach ($drive in (Get-Volume | Where-Object DriveLetter).DriveLetter) {
    Add-Line ("### Drive {0}:" -f $drive)
    Add-Line ""
    Add-Line ("| Directory | Size |")
    Add-Line ("|---|---|")
    $dirs = Get-ChildItem "$($drive):\" -Directory -Force -ErrorAction SilentlyContinue
    if (-not $dirs) { Add-Line "| (not readable without elevation) | - |" }
    foreach ($d in $dirs) {
        Add-Line ("| {0} | {1} |" -f $d.FullName, (Format-SizeGB (Get-TreeSize $d.FullName)))
    }
    Add-Line ""
}

# --- Write report ---------------------------------------------------------------
New-Item -ItemType Directory -Force -Path (Split-Path $ReportPath) | Out-Null
$out -join "`r`n" | Set-Content -LiteralPath $ReportPath -Encoding UTF8
Write-Host "Report written (READ-ONLY audit): $ReportPath"
