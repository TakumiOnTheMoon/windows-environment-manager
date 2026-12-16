# SOP: Clean Application Removal

**Status:** Implemented 2026-12-16 · First verified on qBittorrent 5.3.1
**Scope:** Removing a third-party Windows application completely — program + leftovers — while keeping it auditable and reversible.

## 1. What it does

Windows' own uninstaller removes the program but usually leaves per-user data behind
(`%APPDATA%\<App>`, `%LOCALAPPDATA%\<App>`, sometimes `%ProgramData%\<App>`). This SOP
removes the program with its **own official uninstaller**, then **quarantines** the
leftovers instead of deleting them, and writes a record.

Two rules inherited from the storage standard:

- The official uninstaller is always used first — never delete `Program Files\<App>` by hand.
- Leftovers are **moved to `quarantine/` with a manifest**, not deleted. Restore is one command.

## 2. Flow (ten-step flow applied to one app)

| # | Step | Script / command |
|---|---|---|
| 1 | Discover (read-only) | `pwsh ./scripts/audit/Get-AppInventory.ps1 -Name <App>` |
| 2 | Propose + **wait for explicit approval** | (agent / user) |
| 3 | Preview the exact plan (dry run) | `pwsh ./scripts/cleanup/Remove-AppClean.ps1 -Name <App>` |
| 4 | Backup `.reg` + file manifests | automatic in step 5 |
| 5 | Official uninstaller + quarantine leftovers | `pwsh ./scripts/cleanup/Remove-AppClean.ps1 -Name <App> -Execute -Quiet -Elevate` |
| 6 | Verify + write record to `reports/` | automatic in step 5 |
| 7 | Rollback if needed | `pwsh ./scripts/restore/Restore-Quarantine.ps1 -Directory ./quarantine/<Item>` |

`Remove-AppClean.ps1` is a **dry run unless `-Execute` is passed** — this enforces the
approval gate at the script level, not only by convention.

## 3. What is protected

`scripts/lib/AppLifecycle.psm1` refuses to quarantine:

- `C:\Windows`, `Program Files`, `Program Files (x86)`, `ProgramData`
- `%USERPROFILE%`, `%APPDATA%`, `%LOCALAPPDATA%`
- Known Folders (Desktop, Documents, Downloads, Pictures, Music, Video)
- Any drive root (`C:\`)

Only paths *below* those roots are candidates, and only the ones the discovery step
actually found (install location + `%APPDATA%\<App>` + `%LOCALAPPDATA%\<App>` + `%ProgramData%\<App>`).

## 4. Data policy

| Artifact | Default |
|---|---|
| Install directory | Removed by the official uninstaller; leftover quarantined |
| `%APPDATA%\<App>` (settings) | Quarantined — pass `-KeepData` to leave it in place |
| `%LOCALAPPDATA%\<App>` (cache, session data) | Quarantined — pass `-KeepData` to leave it in place |
| Startup entries / scheduled tasks / services | Reported by discovery; **not** touched automatically |
| Registry file-association classes | Reported by discovery; **not** touched automatically |

## 5. Files

| File | Role |
|---|---|
| `scripts/lib/AppLifecycle.psm1` | Shared module: `Get-AppUninstallEntry`, `Get-AppArtifacts`, `Test-ProtectedPath`, `New-AppBackup`, `Invoke-OfficialUninstall`, `Move-ToQuarantine`, `Get-QuarantineItem`, `Restore-QuarantineItem` |
| `scripts/audit/Get-AppInventory.ps1` | Read-only inventory for one app |
| `scripts/cleanup/Remove-AppClean.ps1` | Dry-run by default; `-Execute` performs backup → uninstall → quarantine → verify → record |
| `scripts/restore/Restore-Quarantine.ps1` | Lists quarantine / restores items from `manifest.json` |
| `tests/AppLifecycle.Tests.ps1` | Pester tests (temporary directories only) |

## 6. Reference implementation

The design (evidence per leftover, quarantine + undo, hard guardrails on system areas)
follows patterns documented by **RID-Uninstaller** (MIT) and **Bulk-Crap-Uninstaller**
(Apache-2.0). No third-party code is vendored or executed — this is an independent
PowerShell implementation. See `docs/tool-research.md`.
