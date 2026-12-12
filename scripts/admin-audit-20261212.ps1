# Admin read-only audit - SMART/reliability, exact C: sizes, Hyper-V inventory
# NO changes are made by this script. Output: reports\admin-audit-20261212.txt
$ErrorActionPreference = 'SilentlyContinue'
$log = New-Object System.Collections.Generic.List[string]
function Log { param($s) $script:log.Add([string]$s) }

Log "=== Admin audit $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ==="
Log "IsAdmin: $([Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators'))"

# --- 1. Disk reliability counters (SMART) ---
Log ''
Log '=== 1. Storage Reliability Counters (SMART) ==='
Get-PhysicalDisk | ForEach-Object {
    $rc = $_ | Get-StorageReliabilityCounter
    Log ('{0} | Temp={1}C | Wear={2}% | PowerOnHours={3} | ReadErrTotal={4} | WriteErrTotal={5} | ReadErrCorrected={6} | WearProvider=N/A' -f `
        $_.FriendlyName, $rc.Temperature, $rc.Wear, $rc.PowerOnHours, $rc.ReadErrorsTotal, $rc.WriteErrorsTotal, $rc.ReadErrorsCorrected)
}

# --- 2. Exact directory sizes (reparse points NOT followed) ---
function Get-DirSize {
    param([string]$path)
    $stack = New-Object System.Collections.Generic.Stack[string]
    $stack.Push($path); $sum = [long]0
    while ($stack.Count -gt 0) {
        $d = $stack.Pop()
        try {
            $di = [System.IO.DirectoryInfo]::new($d)
            foreach ($f in $di.EnumerateFiles()) { $sum += $f.Length }
            foreach ($s in $di.EnumerateDirectories()) {
                if (-not ($s.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) { $stack.Push($s.FullName) }
            }
        } catch {}
    }
    return $sum
}

Log ''
Log '=== 2. Exact C: sizes (GB, junctions excluded) ==='
$targets = @(
    'C:\Windows',
    'C:\Users',
    'C:\ProgramData',
    'C:\Program Files',
    'C:\Program Files (x86)',
    'C:\Users\Haoxiang\AppData\Local',
    'C:\Users\Haoxiang\AppData\Roaming',
    'C:\Users\Haoxiang\AppData\Local\Temp',
    'C:\Windows\Installer',
    'C:\Windows\SoftwareDistribution'
)
foreach ($t in $targets) {
    if (Test-Path -LiteralPath $t) {
        $gb = (Get-DirSize $t) / 1GB
        Log ('{0,10:N2} GB  {1}' -f $gb, $t)
    } else { Log ("MISSING  $t") }
}

Log ''
Log '--- Per-user profile sizes ---'
Get-ChildItem 'C:\Users' -Directory | ForEach-Object {
    $gb = (Get-DirSize $_.FullName) / 1GB
    Log ('{0,10:N2} GB  C:\Users\{1}' -f $gb, $_.Name)
}

# --- 3. Hyper-V / VM inventory ---
Log ''
Log '=== 3. Hyper-V inventory ==='
$feat = Get-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-All
Log ('Hyper-V feature State: {0}' -f $feat.State)
$vmModule = Get-Module -ListAvailable Hyper-V
if ($vmModule) {
    Import-Module Hyper-V
    $vms = Get-VM
    if ($vms) {
        foreach ($v in $vms) {
            Log ('VM: {0} | State={1} | Path={2}' -f $v.Name, $v.State, $v.Path)
            foreach ($hdd in (Get-VMHardDiskDrive -VM $v)) {
                $vhdx = Get-VHD -Path $hdd.Path
                Log ('  Disk: {0} | {1:N2} GB | {2}' -f $hdd.Path, ($vhdx.FileSize/1GB), $vhdx.VhdFormat)
            }
        }
    } else { Log 'Get-VM: Hyper-V module present, no VMs defined.' }
} else { Log 'Hyper-V PowerShell module not installed.' }

Log ''
Log '--- vhdx search (public + Hyper-V system dirs) ---'
foreach ($p in @('C:\Users\Public\Documents\Hyper-V', 'C:\ProgramData\Microsoft\Windows\Hyper-V', 'C:\Users\Public\Documents')) {
    Get-ChildItem -LiteralPath $p -Recurse -Include *.vhdx, *.avhdx -ErrorAction SilentlyContinue | ForEach-Object {
        Log ('{0,10:N2} GB  {1}' -f ($_.Length/1GB), $_.FullName)
    }
}

$log | Set-Content -LiteralPath 'D:\Developers\Windows-Environment-Manager\reports\admin-audit-20261212.txt' -Encoding UTF8
