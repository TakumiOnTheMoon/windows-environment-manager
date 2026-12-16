# Plan A (approved): stop container services -> delete orphaned Layers/ContainerStorages -> restart services
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$out = Join-Path (Split-Path $PSScriptRoot -Parent) 'reports\sandbox-layers-cleanup2-20261212.txt'
$log = New-Object System.Collections.Generic.List[string]

$freeBefore = [math]::Round((Get-PSDrive C).Free / 1GB, 2)
$log += "Free C: before = $freeBefore GB"

$svcs = 'CmService', 'hns'
$states = @{}
foreach ($s in $svcs) {
    $svc = Get-Service -Name $s -ErrorAction SilentlyContinue
    if ($svc) {
        $states[$s] = $svc.StartType
        $log += "Service $s : Status=$($svc.Status), StartType=$($svc.StartType)"
        Stop-Service -Name $s -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 3
        $log += "  after stop: $((Get-Service -Name $s).Status)"
    } else { $log += "Service $s : NOT PRESENT" }
}

$targets = @(
    'C:\ProgramData\Microsoft\Windows\Containers\Layers',
    'C:\ProgramData\Microsoft\Windows\Containers\ContainerStorages',
    'C:\ProgramData\Microsoft\Windows\Containers\Snapshots'
)
$failCount = 0
foreach ($t in $targets) {
    Get-ChildItem -LiteralPath $t -Force -ErrorAction SilentlyContinue | ForEach-Object {
        Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $_.FullName) { $failCount++; $log += "FAILED-TO-DELETE: $($_.FullName)" }
        else { $log += "DELETED: $($_.FullName)" }
    }
}
$log += "Failed deletions: $failCount"

foreach ($s in $svcs) {
    if ($states.ContainsKey($s) -and $states[$s] -ne 'Disabled') {
        Start-Service -Name $s -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 3
        $log += "Service $s restarted: $((Get-Service -Name $s).Status), StartType=$((Get-Service -Name $s).StartType)"
    }
}

Start-Sleep -Seconds 5
$freeAfter = [math]::Round((Get-PSDrive C).Free / 1GB, 2)
$log += "Free C: after  = $freeAfter GB (reclaimed ~$([math]::Round($freeAfter - $freeBefore, 2)) GB)"
$log | Set-Content -LiteralPath $out -Encoding UTF8
