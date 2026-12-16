# Authoritative check: DISM get-featureinfo; disable again if still enabled
$ProgressPreference = 'SilentlyContinue'
$out = Join-Path (Split-Path $PSScriptRoot -Parent) 'reports\sandbox-state-check-20261213.txt'
$log = New-Object System.Collections.Generic.List[string]

$info = & dism /online /get-featureinfo /featurename:Containers-DisposableClientVM 2>&1 | ForEach-Object { $_.ToString() }
$log += $info | Where-Object { $_ -match 'State|功能|状态|名称|Feature' }

if (($info -join ' ') -match 'Enabled|已启用') {
    $log += '>>> Feature reported ENABLED by DISM. Running disable...'
    $r = & dism /online /disable-feature /featurename:Containers-DisposableClientVM /norestart 2>&1 | ForEach-Object { $_.ToString() }
    $log += $r | Where-Object { $_ -match '\S' -and $_ -notmatch '%' }
    $info2 = & dism /online /get-featureinfo /featurename:Containers-DisposableClientVM 2>&1 | ForEach-Object { $_.ToString() }
    $log += $info2 | Where-Object { $_ -match 'State|功能|状态' }
} else {
    $log += '>>> Feature reported DISABLED by DISM. WMI state was misleading; nothing to do.'
}

$log += ("Layer dirs: {0}" -f (Get-ChildItem 'C:\ProgramData\Microsoft\Windows\Containers\Layers' -Directory -Force -ErrorAction SilentlyContinue).Count)
$log += ("Free C: {0:N2} GB" -f ((Get-PSDrive C).Free/1GB))
$log | Set-Content -LiteralPath $out -Encoding UTF8
