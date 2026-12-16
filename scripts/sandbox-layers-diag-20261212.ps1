# Diagnostic: why are Layers dirs locked? (read-only probe + one delete attempt with error capture)
$ProgressPreference = 'SilentlyContinue'
$out = Join-Path (Split-Path $PSScriptRoot -Parent) 'reports\sandbox-layers-diag-20261212.txt'
$log = New-Object System.Collections.Generic.List[string]

$d = Get-ChildItem 'C:\ProgramData\Microsoft\Windows\Containers\Layers' -Directory | Select-Object -First 1
$log += "Probe dir: $($d.FullName)"
$log += "Attributes: $($d.Attributes)"

# 1. Try a plain delete, capture the real error
try {
    Remove-Item -LiteralPath $d.FullName -Recurse -Force -ErrorAction Stop
    $log += 'PLAIN DELETE: SUCCEEDED'
} catch {
    $log += "PLAIN DELETE ERROR: $($_.Exception.GetType().Name): $($_.Exception.Message)"
}

# 2. ACL on the dir
$log += '--- icacls ---'
& icacls $d.FullName 2>&1 | ForEach-Object { $log += $_.ToString() }

# 3. Open one file inside and try delete
$f = Get-ChildItem $d.FullName -Recurse -File -Force -ErrorAction SilentlyContinue | Select-Object -First 1
if ($f) {
    $log += "Probe file: $($f.FullName) (Len=$($f.Length), Attr=$($f.Attributes))"
    try {
        Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop
        $log += 'FILE DELETE: SUCCEEDED'
    } catch {
        $log += "FILE DELETE ERROR: $($_.Exception.GetType().Name): $($_.Exception.Message)"
    }
} else { $log += 'No file enumerable inside (access denied on enumerate).' }

# 4. Filter drivers (wcifs?)
$log += '--- fltmc filters ---'
& fltmc filters 2>&1 | ForEach-Object { $log += $_.ToString() }

$log | Set-Content -LiteralPath $out -Encoding UTF8
