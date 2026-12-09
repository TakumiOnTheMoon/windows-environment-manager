# Project Initialization

- **Project name:** Windows Environment Manager
- **Project type:** Personal Windows Environment Management
- **IDE:** Visual Studio Code
- **AI agent:** Cline
- **Primary automation:** PowerShell 7
- **Version control:** Git
- **Initialized:** 2026-12-09

## Scope (long-term)

Windows system configuration, installed application management, application data/cache locations, disk and storage management, environment variables and PATH, development toolchains, package managers, startup applications and scheduled tasks, performance and security, configuration backup and recovery, environment reproducibility and migration.

## Preferred technologies

- PowerShell 7 (automation)
- WinGet (package management)
- YAML / JSON (configuration)
- Markdown (documentation)
- Git (version control)

Candidate tools to *evaluate later, only on demand*: WinGet Configuration, WinUtil, Scoop, chezmoi. Do not install dependencies without a concrete requirement.

## Mandatory safety rules

1. Discovery is read-only.
2. Never modify the system without explicit user approval.
3. Never blindly move installed applications.
4. Never delete files or caches automatically.
5. Never overwrite environment variables or modify PATH without review.
6. Never modify the registry without explaining impact.
7. Never disable Defender, Firewall, Windows Update, or essential services.
8. Never run untrusted scripts; never expose credentials.
9. Never commit private system reports/backups to a public repository.
10. Always provide a backup and rollback strategy for modifications.

## Long-term standard: Windows Storage & Application Management

The project's Windows file, storage, and software management work follows the dedicated standard in **`docs/storage-and-application-management.md`**. Key mandates:

1. **Discover before designing** — audit the real machine first; never pre-assume per-drive roles or unified install/migration targets.
2. **Respect Windows-native mechanisms** — `C:\Windows`, `Program Files`, `ProgramData`, `%USERPROFILE%`, `%APPDATA%`, `%LOCALAPPDATA%`, and Known Folders are system areas; classify files as system / app / public app data / user data / per-user config / regenerable cache / temp.
3. **Separate install paths from data paths** — record install, config, data, cache, and plugin paths per program; mark anything unverified as **Unknown**.
4. **Unified logical classification** (OS / Applications / User Data / Application Data / Development / Cache & Temporary / Backup & Archive) without prematurely fixing it to disk directories.
5. **Prefer each program's own official management mechanisms** over cut-paste moves, unverified symlinks, registry hacks, or bulk env-var edits.
6. All migration/cleanup follows the ten-step flow (discover → … → rollback) and requires explicit approval for destructive or system-affecting operations.


## Related standards

- `docs/storage-and-application-management.md` — governing storage standard.
- `docs/sop-app-hygiene.md` — portable SOP for app sprawl & cache governance.
- `docs/tool-research.md` — evaluated external tools & MCP candidates (nothing adopted without approval).
## First mission status

Initial read-only audit completed 2026-12-09 → `reports/2026-12-09_INITIAL_ASSESSMENT.md`. Awaiting user review before any planning or changes.
