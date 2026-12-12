# Admin read-only follow-up: break down C:\ProgramData (50.4 GB) and C:\Users\Haoxiang\Videos
$ErrorActionPreference = 'SilentlyContinue'
$log = New-Object System.Collections.Generic.List[string]
function Log { param($s) $script:log.Add([string]$s) }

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

Log "=== ProgramData breakdown $(Get-Date -Format 'HH:mm:ss') ==="
Get-ChildItem 'C:\ProgramData' -Directory -Force | ForEach-Object {
    $gb = (Get-DirSize $_.FullName) / 1GB
    if ($gb -ge 0.1) { Log ('{0,10:N2} GB  {1}' -f $gb, $_.Name) }
}
Log ''
Log '=== Videos breakdown ==='
Get-ChildItem "$env:USERPROFILE\Videos" -Recurse -ErrorAction SilentlyContinue |
    Group-Object Extension |
    ForEach-Object { [PSCustomObject]@{Ext=$_.Name; Count=$_.Count; GB=[math]::Round(($_.Group | Measure-Object Length -Sum).Sum/1GB,2)} } |
    Sort-Object GB -Descending | Select-Object -First 8 |
    ForEach-Object { Log ('{0,10:N2} GB  {1,4} files  {2}' -f $_.GB, $_.Count, $_.Ext) }

$log | Set-Content -LiteralPath 'D:\Developers\Windows-Environment-Manager\reports\admin-audit2-20261212.txt' -Encoding UTF8
