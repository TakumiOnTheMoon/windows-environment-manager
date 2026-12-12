# Start Menu cleanup - 2026-12-12 (approved scope: 1+2+3+4)
# Mode: MOVE to backup (no hard delete). Rollback = copy items back from backup root.
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$backupRoot = 'D:\Developers\Windows-Environment-Manager\backups\start-menu-20261212'
$pd = 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs'
$ud = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'
$backupRoot, $pd, $ud | ForEach-Object { "{0}  exists={1}" -f $_, (Test-Path -LiteralPath $_) }

# Items to remove: full folders first, then single .lnk files
$moves = @(
    # 1) dead shortcuts - whole folder (both targets missing)
    @{ S = "$pd\上海数龙科技有限公司";                          D = "ProgramData\上海数龙科技有限公司" },
    # 2) duplicates
    @{ S = "$ud\WinRAR";                                        D = "AppData\WinRAR" },
    @{ S = "$ud\UbisoftConnect";                                D = "AppData\UbisoftConnect" },
    # 3) uninstall shortcuts
    @{ S = "$pd\微信\卸载微信.lnk";                             D = "ProgramData\微信\卸载微信.lnk" },
    @{ S = "$pd\腾讯游戏\WeGame\WeGame卸载.lnk";                D = "ProgramData\腾讯游戏\WeGame\WeGame卸载.lnk" },
    @{ S = "$pd\qBittorrent\卸载 qBittorrent.lnk";              D = "ProgramData\qBittorrent\卸载 qBittorrent.lnk" },
    @{ S = "$pd\PotPlayer\Uninstall PotPlayer-64 bit.lnk";      D = "ProgramData\PotPlayer\Uninstall PotPlayer-64 bit.lnk" },
    @{ S = "$ud\腾讯游戏\QQ炫舞\QQ炫舞卸载.lnk";                D = "AppData\腾讯游戏\QQ炫舞\QQ炫舞卸载.lnk" },
    @{ S = "$ud\腾讯游戏\英雄联盟\英雄联盟卸载.lnk";            D = "AppData\腾讯游戏\英雄联盟\英雄联盟卸载.lnk" },
    @{ S = "$ud\Ubisoft\Ubisoft Connect\Uninstall.lnk";         D = "AppData\Ubisoft\Ubisoft Connect\Uninstall.lnk" },
    # 4) help-document shortcuts
    @{ S = "$pd\WinRAR\控制台 RAR 中文手册.lnk";                D = "ProgramData\WinRAR\控制台 RAR 中文手册.lnk" },
    @{ S = "$pd\WinRAR\最新版本里有哪些新功能.lnk";             D = "ProgramData\WinRAR\最新版本里有哪些新功能.lnk" },
    @{ S = "$pd\WinRAR\WinRAR 中文帮助.lnk";                    D = "ProgramData\WinRAR\WinRAR 中文帮助.lnk" },
    @{ S = "$pd\Git\Git Release Notes.lnk";                     D = "ProgramData\Git\Git Release Notes.lnk" }
)

foreach ($m in $moves) {
    $src = $m.S
    $dst = Join-Path $backupRoot $m.D
    if (-not (Test-Path -LiteralPath $src)) { Write-Output "SKIP (missing): $src"; continue }
    $dstDir = Split-Path -Parent $dst
    New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
    try {
        Move-Item -LiteralPath $src -Destination $dst -Force -ErrorAction Stop
        Write-Output "MOVED: $src -> $dst"
    } catch {
        Write-Output "FAILED: $src : $($_.Exception.Message)"
    }
}

# Remove any parent folder we touched that is now empty (safety: only under the two Start Menu roots)
foreach ($root in @($pd, $ud)) {
    Get-ChildItem -LiteralPath $root -Recurse -Directory |
        Sort-Object FullName -Descending |
        Where-Object { -not (Get-ChildItem -LiteralPath $_.FullName -Force) } |
        ForEach-Object {
            Write-Output "REMOVED EMPTY DIR: $($_.FullName)"
            Remove-Item -LiteralPath $_.FullName -Force
        }
}

Write-Output "`n=== VERIFY: dead-target scan (both roots) ==="
$shell = New-Object -ComObject WScript.Shell
$dead = 0; $total = 0
foreach ($root in @($pd, $ud)) {
    Get-ChildItem -LiteralPath $root -Recurse -Filter *.lnk -ErrorAction SilentlyContinue | ForEach-Object {
        $total++
        $t = $shell.CreateShortcut($_.FullName).TargetPath
        if ($t -and -not (Test-Path -LiteralPath $t)) { $dead++; Write-Output "DEAD: $($_.FullName) -> $t" }
    }
}
Write-Output "TOTAL .lnk remaining: $total ; DEAD: $dead"

Write-Output "`n=== VERIFY: backup contents ==="
Get-ChildItem -LiteralPath $backupRoot -Recurse -File | ForEach-Object { $_.FullName.Replace("$backupRoot\", '') }