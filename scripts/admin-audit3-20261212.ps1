# Admin read-only follow-up 2: break down C:\ProgramData\Microsoft (43.22 GB)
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

Log "=== ProgramData\Microsoft breakdown $(Get-Date -Format 'HH:mm:ss') ==="
Get-ChildItem 'C:\ProgramData\Microsoft' -Directory -Force | ForEach-Object {
    $gb = (Get-DirSize $_.FullName) / 1GB
    if ($gb -ge 0.05) { Log ('{0,10:N2} GB  {1}' -f $gb, $_.Name) }
}
Log ''
Log '=== Deep: any subdirs >= 1GB two levels down ==='
Get-ChildItem 'C:\ProgramData\Microsoft' -Directory -Force | ForEach-Object {
    Get-ChildItem $_.FullName -Directory -Force | ForEach-Object {
        $gb = (Get-DirSize $_.FullName) / 1GB
        if ($gb -ge 1) { Log ('{0,10:N2} GB  {1}' -f $gb, $_.FullName) }
    }
}

$log | Set-Content -LiteralPath 'D:\Developers\Windows-Environment-Manager\reports\admin-audit3-20261212.txt' -Encoding UTF8
