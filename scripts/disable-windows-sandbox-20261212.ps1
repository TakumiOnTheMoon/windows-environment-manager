# Disable Windows Sandbox (approved by user 2026-12-12)
# Rollback: Enable-WindowsOptionalFeature -Online -FeatureName 'Containers-DisposableClientVM'
$ErrorActionPreference = 'Continue'
$out = 'D:\Developers\Windows-Environment-Manager\reports\sandbox-disable-20261212.txt'
$log = New-Object System.Collections.Generic.List[string]

$before = (Get-ChildItem 'C:\ProgramData\Microsoft\Windows\Containers' -Recurse -File -ErrorAction SilentlyContinue |
    Measure-Object Length -Sum).Sum / 1GB
$log += ('Containers size before: {0:N2} GB' -f $before)
$log += ('Feature state before: {0}' -f (Get-WindowsOptionalFeature -Online -FeatureName 'Containers-DisposableClientVM').State)

$r = Disable-WindowsOptionalFeature -Online -FeatureName 'Containers-DisposableClientVM' -NoRestart
$log += ('Disable executed. RestartNeeded: {0}' -f $r.RestartNeeded)
$log += ('Feature state after: {0} (DisablePending = reboot required to free space)' -f (Get-WindowsOptionalFeature -Online -FeatureName 'Containers-DisposableClientVM').State)
$log += 'NOTE: space is reclaimed after reboot. Rollback: Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM'

$log | Set-Content -LiteralPath $out -Encoding UTF8
