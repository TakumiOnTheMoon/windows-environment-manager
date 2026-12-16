#Requires -Version 7.0
<#
.SYNOPSIS
    Shared helpers for clean application removal (discovery, backup, quarantine, restore).
.DESCRIPTION
    Independent implementation for Windows-Environment-Manager (no third-party code).
    Discovery functions are read-only. Functions that change the machine are explicit:
    New-AppBackup, Invoke-OfficialUninstall, Move-ToQuarantine, Restore-QuarantineItem.
    See docs/storage-and-application-management.md and docs/sop-app-hygiene.md.
#>

$script:UninstallRoots = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'
)

function Get-RepoRoot {
    # scripts/lib -> scripts -> repo root
    Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent
}

function Get-AppUninstallEntry {
    <#
    .SYNOPSIS
        Find uninstall-registry entries whose DisplayName matches -Name (read-only).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Name,
        [switch]$Exact
    )
    foreach ($root in $script:UninstallRoots) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue | ForEach-Object {
            $p = Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue
            if (-not $p) { return }
            $dn = $p.DisplayName
            if (-not $dn) { return }
            $isMatch = if ($Exact) { $dn -ieq $Name } else { $dn -like "*$Name*" }
            if (-not $isMatch) { return }
            [pscustomobject]@{
                DisplayName          = $dn
                DisplayVersion       = $p.DisplayVersion
                Publisher            = $p.Publisher
                InstallLocation      = $p.InstallLocation
                UninstallString      = $p.UninstallString
                QuietUninstallString = $p.QuietUninstallString
                EstimatedSizeKB      = $p.EstimatedSize
                RegistryPath         = ($_.Name -replace '^HKEY_LOCAL_MACHINE', 'HKLM' -replace '^HKEY_CURRENT_USER', 'HKCU')
                RegistryPsPath       = $_.PSPath
            }
        }
    }
}

function Get-ProtectedPath {
    <#
    .SYNOPSIS
        System areas that must never be moved or quarantined as a whole.
    #>
    [CmdletBinding()]
    param()
    $list = [System.Collections.Generic.List[string]]::new()
    foreach ($p in @($env:WINDIR, $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData, $env:USERPROFILE, $env:APPDATA, $env:LOCALAPPDATA)) {
        if ($p) { $list.Add($p) }
    }
    $usf = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction SilentlyContinue
    if ($usf) {
        foreach ($k in @('Desktop', 'Personal', 'My Pictures', 'My Video', 'My Music', '{374DE290-123F-4565-9164-39C4925E467B}')) {
            $v = $usf.$k
            if ($v) { $list.Add([Environment]::ExpandEnvironmentVariables($v)) }
        }
    }
    $list | Where-Object { $_ } | ForEach-Object { [IO.Path]::GetFullPath($_).TrimEnd('\') } | Select-Object -Unique
}

function Test-ProtectedPath {
    <#
    .SYNOPSIS
        True when the path is a protected system area or a drive root.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Path)
    try { $full = [IO.Path]::GetFullPath($Path).TrimEnd('\') } catch { return $true }
    if ($full -match '^[A-Za-z]:$') { return $true }
    foreach ($p in (Get-ProtectedPath)) {
        if ($full -ieq $p) { return $true }
    }
    $false
}

function Get-AppArtifacts {
    <#
    .SYNOPSIS
        Read-only scan of an application's candidate artifacts: directories, shortcuts,
        startup entries, scheduled tasks, services, file-association classes.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Name,
        [string[]]$InstallLocation = @(),
        [string[]]$ExtraDirectory = @()
    )
    $result = [System.Collections.Generic.List[object]]::new()

    $candidates = [System.Collections.Generic.List[string]]::new()
    foreach ($p in @("$env:APPDATA\$Name", "$env:LOCALAPPDATA\$Name", "$env:ProgramData\$Name")) { $candidates.Add($p) }
    foreach ($p in $InstallLocation) { if ($p) { $candidates.Add($p) } }
    foreach ($p in $ExtraDirectory) { if ($p) { $candidates.Add($p) } }

    foreach ($dir in ($candidates | Select-Object -Unique)) {
        $exists = Test-Path -LiteralPath $dir
        $sizeMB = $null
        $files = $null
        if ($exists) {
            $m = Get-ChildItem -LiteralPath $dir -Recurse -Force -File -ErrorAction SilentlyContinue |
                Measure-Object -Property Length -Sum
            $sizeMB = [math]::Round(($m.Sum / 1MB), 2)
            $files = $m.Count
        }
        $result.Add([pscustomobject]@{
                Type      = 'Directory'
                Path      = $dir
                Exists    = $exists
                SizeMB    = $sizeMB
                Files     = $files
                Protected = (Test-ProtectedPath -Path $dir)
            })
    }

    # Start menu / desktop shortcuts
    foreach ($menuRoot in @("$env:APPDATA\Microsoft\Windows\Start Menu", "$env:ProgramData\Microsoft\Windows\Start Menu", "$env:USERPROFILE\Desktop")) {
        if (-not (Test-Path -LiteralPath $menuRoot)) { continue }
        Get-ChildItem -LiteralPath $menuRoot -Recurse -Force -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like "*$Name*" } | ForEach-Object {
                $result.Add([pscustomobject]@{ Type = 'Shortcut'; Path = $_.FullName; Exists = $true; SizeMB = $null; Files = $null; Protected = $false })
            }
    }

    # Startup (Run keys)
    foreach ($runKey in @(
            'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
            'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run',
            'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run')) {
        if (-not (Test-Path -LiteralPath $runKey)) { continue }
        $props = Get-ItemProperty -LiteralPath $runKey -ErrorAction SilentlyContinue
        if (-not $props) { continue }
        foreach ($prop in $props.PSObject.Properties) {
            if ($prop.Name -like 'PS*') { continue }
            if ($prop.Name -like "*$Name*" -or ($prop.Value -is [string] -and $prop.Value -like "*$Name*")) {
                $result.Add([pscustomobject]@{ Type = 'StartupEntry'; Path = "$runKey\$($prop.Name)"; Exists = $true; SizeMB = $null; Files = $null; Protected = $false })
            }
        }
    }

    # Scheduled tasks
    Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object {
        $_.TaskName -like "*$Name*" -or (($_.Actions | ForEach-Object { $_.Execute }) -join ' ') -like "*$Name*"
    } | ForEach-Object {
        $result.Add([pscustomobject]@{ Type = 'ScheduledTask'; Path = "$($_.TaskPath)$($_.TaskName)"; Exists = $true; SizeMB = $null; Files = $null; Protected = $false })
    }

    # Services
    Get-Service -ErrorAction SilentlyContinue | Where-Object {
        $_.Name -like "*$Name*" -or $_.DisplayName -like "*$Name*"
    } | ForEach-Object {
        $result.Add([pscustomobject]@{ Type = 'Service'; Path = $_.Name; Exists = $true; SizeMB = $null; Files = $null; Protected = $false })
    }

    # File-association classes
    foreach ($cls in @('HKCU:\Software\Classes', 'HKLM:\Software\Classes')) {
        if (-not (Test-Path -LiteralPath $cls)) { continue }
        Get-ChildItem -LiteralPath $cls -ErrorAction SilentlyContinue |
            Where-Object { $_.PSChildName -like "*$Name*" } | ForEach-Object {
                $result.Add([pscustomobject]@{ Type = 'RegistryClass'; Path = $_.PSPath; Exists = $true; SizeMB = $null; Files = $null; Protected = $false })
            }
    }

    $result
}

function New-AppBackup {
    <#
    .SYNOPSIS
        Export uninstall-registry keys (.reg) and file manifests (.csv) to backups/<Name>_<timestamp>/.
        Does not copy program binaries.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Name,
        [object[]]$UninstallEntry = @(),
        [string[]]$Path = @(),
        [string]$BackupRoot
    )
    if (-not $BackupRoot) { $BackupRoot = Join-Path (Get-RepoRoot) 'backups' }
    $ts = Get-Date -Format 'yyyyMMdd_HHmmss'
    $safe = ($Name -replace '[^A-Za-z0-9._-]', '_')
    $dir = Join-Path $BackupRoot ("{0}_{1}" -f $safe, $ts)
    New-Item -ItemType Directory -Path $dir -Force | Out-Null

    $i = 0
    foreach ($e in $UninstallEntry) {
        $i++
        if ($e.RegistryPath) {
            $regFile = Join-Path $dir ("uninstall_{0}_{1}.reg" -f $safe, $i)
            & reg.exe export $e.RegistryPath $regFile /y 2>$null | Out-Null
        }
    }
    $manifests = @()
    foreach ($p in ($Path | Select-Object -Unique)) {
        if (-not $p -or -not (Test-Path -LiteralPath $p)) { continue }
        $csv = Join-Path $dir ("manifest_{0}.csv" -f (($p -replace '[^A-Za-z0-9]', '_')))
        Get-ChildItem -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue |
            Select-Object FullName, Length, LastWriteTime |
            Export-Csv -LiteralPath $csv -Encoding UTF8
        $manifests += $csv
    }
    [pscustomobject]@{
        Directory       = $dir
        RegistryExports = @(Get-ChildItem -LiteralPath $dir -Filter *.reg -ErrorAction SilentlyContinue | ForEach-Object FullName)
        Manifests       = $manifests
    }
}

function Invoke-OfficialUninstall {
    <#
    .SYNOPSIS
        Run the application's own uninstaller (official mechanism) and wait for it.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][object]$UninstallEntry,
        [switch]$Quiet,
        [switch]$Elevate,
        [int]$TimeoutSeconds = 600,
        [switch]$WhatIf
    )
    $cmd = if ($Quiet -and $UninstallEntry.QuietUninstallString) { $UninstallEntry.QuietUninstallString } else { $UninstallEntry.UninstallString }
    if (-not $cmd) { throw 'No UninstallString found on the uninstall entry.' }
    $cmd = $cmd.Trim()

    $exe = $null
    $argLine = ''
    if ($cmd -match '^\s*msiexec(\.exe)?\s+(.*)$') {
        $exe = Join-Path $env:WINDIR 'System32\msiexec.exe'
        $rest = $Matches[2]
        if ($rest -match '(?i)/I\s*(\{[^}]+\})') {
            $guid = $Matches[1]
            $argLine = "/x $guid"
            if ($Quiet) { $argLine += ' /qn /norestart' }
        }
        else { $argLine = $rest }
    }
    elseif ($cmd -match '^"([^"]+)"\s*(.*)$') {
        $exe = $Matches[1]
        $argLine = $Matches[2]
    }
    else {
        $parts = $cmd -split '\s+', 2
        $exe = $parts[0]
        $argLine = if ($parts.Count -gt 1) { $parts[1] } else { '' }
    }
    if ($Quiet -and $exe -match '(?i)uninst\.exe$' -and $argLine -notmatch '(?i)/S\b') {
        $argLine = ($argLine + ' /S').Trim()
    }

    if ($WhatIf) {
        return [pscustomobject]@{ Executable = $exe; Arguments = $argLine; ExitCode = $null; WhatIf = $true }
    }
    if (-not (Test-Path -LiteralPath $exe)) { throw "Uninstaller not found: $exe" }

    $sp = @{ FilePath = $exe; PassThru = $true; Wait = $true }
    if ($argLine) { $sp.ArgumentList = $argLine }
    if ($Elevate) { $sp.Verb = 'RunAs' }
    $p = Start-Process @sp
    $p | Wait-Process -Timeout $TimeoutSeconds -ErrorAction SilentlyContinue
    [pscustomobject]@{ Executable = $exe; Arguments = $argLine; ExitCode = $p.ExitCode; WhatIf = $false }
}

function Move-ToQuarantine {
    <#
    .SYNOPSIS
        Move leftover paths into quarantine/<Name>_<timestamp>/ with a manifest.json (restorable).
        Refuses protected system areas.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string[]]$Path,
        [string]$QuarantineRoot,
        [switch]$WhatIf
    )
    if (-not $QuarantineRoot) { $QuarantineRoot = Join-Path (Get-RepoRoot) 'quarantine' }
    $ts = Get-Date -Format 'yyyyMMdd_HHmmss'
    $safe = ($Name -replace '[^A-Za-z0-9._-]', '_')
    $dir = Join-Path $QuarantineRoot ("{0}_{1}" -f $safe, $ts)

    $planned = [System.Collections.Generic.List[object]]::new()
    foreach ($p in ($Path | Select-Object -Unique)) {
        if (-not $p -or -not (Test-Path -LiteralPath $p)) { continue }
        if (Test-ProtectedPath -Path $p) { throw "Refusing to quarantine protected path: $p" }
        $leaf = Split-Path -Path $p -Leaf
        $alias = ($leaf -replace '[^A-Za-z0-9._-]', '_')
        $planned.Add([pscustomobject]@{ Alias = $alias; OriginalPath = $p })
    }
    if ($planned.Count -eq 0) {
        return [pscustomobject]@{ Directory = $null; Entries = @(); WhatIf = [bool]$WhatIf }
    }
    if ($WhatIf) {
        return [pscustomobject]@{ Directory = $dir; Entries = $planned; WhatIf = $true }
    }

    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $manifest = [System.Collections.Generic.List[object]]::new()
    foreach ($item in $planned) {
        $target = Join-Path $dir $item.Alias
        $n = 2
        while (Test-Path -LiteralPath $target) { $target = Join-Path $dir ("{0}_{1}" -f $item.Alias, $n); $n++ }
        $m = Get-ChildItem -LiteralPath $item.OriginalPath -Recurse -Force -File -ErrorAction SilentlyContinue |
            Measure-Object -Property Length -Sum
        Move-Item -LiteralPath $item.OriginalPath -Destination $target -Force -ErrorAction Stop
        $manifest.Add([pscustomobject]@{
                Alias        = (Split-Path -Path $target -Leaf)
                OriginalPath = $item.OriginalPath
                Type         = $(if (Test-Path -LiteralPath $target -PathType Container) { 'Directory' } else { 'File' })
                Files        = $m.Count
                SizeBytes    = [long]$m.Sum
                MovedAt      = (Get-Date).ToString('o')
            })
    }
    $manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $dir 'manifest.json') -Encoding UTF8
    [pscustomobject]@{ Directory = $dir; Entries = $manifest; WhatIf = $false }
}

function Get-QuarantineItem {
    <#
    .SYNOPSIS
        List quarantine folders and their manifests (read-only).
    #>
    [CmdletBinding()]
    param([string]$QuarantineRoot)
    if (-not $QuarantineRoot) { $QuarantineRoot = Join-Path (Get-RepoRoot) 'quarantine' }
    if (-not (Test-Path -LiteralPath $QuarantineRoot)) { return }
    Get-ChildItem -LiteralPath $QuarantineRoot -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        $mf = Join-Path $_.FullName 'manifest.json'
        $hasManifest = Test-Path -LiteralPath $mf
        $entries = @()
        if ($hasManifest) {
            try { $entries = @(Get-Content -LiteralPath $mf -Raw | ConvertFrom-Json) } catch { $entries = @() }
        }
        [pscustomobject]@{
            Name        = $_.Name
            Directory   = $_.FullName
            HasManifest = $hasManifest
            Entries     = $entries
        }
    }
}

function Restore-QuarantineItem {
    <#
    .SYNOPSIS
        Move quarantined items back to their original paths (from manifest.json).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Directory,
        [string]$Alias,
        [switch]$WhatIf
    )
    $mf = Join-Path $Directory 'manifest.json'
    if (-not (Test-Path -LiteralPath $mf)) { throw "No manifest.json in $Directory" }
    $entries = @(Get-Content -LiteralPath $mf -Raw | ConvertFrom-Json)
    if ($Alias) { $entries = @($entries | Where-Object { $_.Alias -eq $Alias }) }

    $restored = [System.Collections.Generic.List[string]]::new()
    foreach ($e in $entries) {
        $src = Join-Path $Directory $e.Alias
        if (-not (Test-Path -LiteralPath $src)) { Write-Warning "Missing quarantine item: $src"; continue }
        if (Test-Path -LiteralPath $e.OriginalPath) { Write-Warning "Destination already exists, skipped: $($e.OriginalPath)"; continue }
        if ($WhatIf) { $restored.Add($e.OriginalPath); continue }
        $parent = Split-Path -Path $e.OriginalPath -Parent
        if ($parent -and -not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }
        Move-Item -LiteralPath $src -Destination $e.OriginalPath -Force -ErrorAction Stop
        $restored.Add($e.OriginalPath)
    }

    if (-not $WhatIf) {
        $remaining = @($entries | Where-Object { Test-Path -LiteralPath (Join-Path $Directory $_.Alias) })
        if ($remaining.Count -eq 0) { Remove-Item -LiteralPath $mf -Force -ErrorAction SilentlyContinue }
        else { $remaining | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $mf -Encoding UTF8 }
    }
    $restored
}

Export-ModuleMember -Function Get-AppUninstallEntry, Get-ProtectedPath, Test-ProtectedPath, Get-AppArtifacts,
New-AppBackup, Invoke-OfficialUninstall, Move-ToQuarantine, Get-QuarantineItem, Restore-QuarantineItem
