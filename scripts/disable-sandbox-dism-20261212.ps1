# Disable Windows Sandbox via DISM (single clean operation, no progress rendering overhead)
# Rollback: dism /online /enable-feature /featurename:Containers-DisposableClientVM
$out = 'D:\Developers\Windows-Environment-Manager\reports\sandbox-disable-20261212b.txt'
$r = & dism /online /disable-feature /featurename:Containers-DisposableClientVM /norestart 2>&1 |
    ForEach-Object { $_.ToString() } | Where-Object { $_ -match '\S' -and $_ -notmatch '^$|^\s*$|[0-9]+(\.[0-9]+)?%' }
($r | Select-Object -Last 40) | Set-Content -LiteralPath $out -Encoding UTF8
