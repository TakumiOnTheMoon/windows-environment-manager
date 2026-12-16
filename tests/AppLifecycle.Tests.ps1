#Requires -Version 7.0
<#
.SYNOPSIS
    Pester tests for scripts/lib/AppLifecycle.psm1.
.DESCRIPTION
    Runs against temporary directories only. No real application is touched.
.EXAMPLE
    pwsh -NoProfile -Command "Invoke-Pester ./tests/AppLifecycle.Tests.ps1"
#>

$modulePath = Join-Path $PSScriptRoot '..' 'scripts' 'lib' 'AppLifecycle.psm1'
Import-Module $modulePath -Force

Describe 'Test-ProtectedPath' {
    It 'protects Windows and Program Files' {
        Test-ProtectedPath 'C:\Windows' | Should Be $true
        Test-ProtectedPath 'C:\Program Files' | Should Be $true
        Test-ProtectedPath 'C:\' | Should Be $true
    }
    It 'allows an application folder' {
        Test-ProtectedPath 'C:\Program Files\qBittorrent' | Should Be $false
    }
}

Describe 'Move-ToQuarantine / Restore-QuarantineItem' {
    It 'moves a folder out and restores it from the manifest' {
        $root = Join-Path $env:TEMP ('pester_q_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
        $src = Join-Path $root 'appdata'
        New-Item -ItemType Directory -Path (Join-Path $src 'cache') -Force | Out-Null
        'data' | Set-Content -LiteralPath (Join-Path $src 'cache\file.txt')

        $qroot = Join-Path $root 'quarantine'
        $r = Move-ToQuarantine -Name 'PesterApp' -Path @($src) -QuarantineRoot $qroot

        (Test-Path -LiteralPath $src) | Should Be $false
        (Test-Path -LiteralPath (Join-Path $r.Directory 'manifest.json')) | Should Be $true

        $restored = @(Restore-QuarantineItem -Directory $r.Directory)
        $restored.Count | Should Be 1
        (Test-Path -LiteralPath (Join-Path $src 'cache\file.txt')) | Should Be $true

        Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
    }
    It 'refuses protected system paths' {
        $root = Join-Path $env:TEMP ('pester_q2_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
        $threw = $false
        try { Move-ToQuarantine -Name 'Bad' -Path @($env:WINDIR) -QuarantineRoot $root -ErrorAction Stop | Out-Null }
        catch { $threw = $true }
        $threw | Should Be $true
        (Test-Path -LiteralPath $env:WINDIR) | Should Be $true
        Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Describe 'New-AppBackup' {
    It 'creates a backup folder with a manifest' {
        $root = Join-Path $env:TEMP ('pester_b_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
        $data = Join-Path $root 'data'
        New-Item -ItemType Directory -Path $data -Force | Out-Null
        'x' | Set-Content -LiteralPath (Join-Path $data 'f.txt')

        $b = New-AppBackup -Name 'PesterApp' -Path @($data) -BackupRoot (Join-Path $root 'backups')

        (Test-Path -LiteralPath $b.Directory) | Should Be $true
        @(Get-ChildItem -LiteralPath $b.Directory -Filter 'manifest_*.csv').Count | Should Be 1

        Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Invoke-OfficialUninstall (WhatIf)' {
    It 'builds NSIS and msiexec commands without executing' {
        $nsis = [pscustomobject]@{ UninstallString = '"C:\Program Files\App\uninst.exe"'; QuietUninstallString = $null }
        $r1 = Invoke-OfficialUninstall -UninstallEntry $nsis -Quiet -WhatIf
        $r1.Executable | Should Be 'C:\Program Files\App\uninst.exe'
        $r1.Arguments | Should Match '/S'
        $r1.WhatIf | Should Be $true

        $msi = [pscustomobject]@{ UninstallString = 'MsiExec.exe /I{12345678-1234-1234-1234-123456789012}'; QuietUninstallString = $null }
        $r2 = Invoke-OfficialUninstall -UninstallEntry $msi -Quiet -WhatIf
        $r2.Executable | Should Match 'msiexec\.exe$'
        $r2.Arguments | Should Match '/x \{12345678-1234-1234-1234-123456789012\}'
        $r2.Arguments | Should Match '/qn'
    }
}
