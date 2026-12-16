# Windows Environment Manager

A systematic, safe, and incremental approach to managing Windows environments — storage, applications, development tools, and configurations.

> This is **not** a one-click "optimizer". It is a documented, auditable operating standard plus a set of read-first tools, designed so every change is understood, approved, backed up, and reversible.

## Why

Windows apps scatter installs, configs, data, and caches across `Program Files`, `ProgramData`, `%APPDATA%`, `%LOCALAPPDATA%`, launcher libraries, and custom roots. Over time this means bloated system drives, mystery folders, broken updates after manual moves, and setups that cannot be reproduced. This project turns that chaos into a repeatable process.

## Goals

- Audit the real machine before proposing anything (read-only first, always).
- Establish a durable storage & application management standard.
- Govern third-party software across its full lifecycle: install → config → data → cache → backup → migration → removal.
- Keep every change small, approved, verified, and rollback-ready.
- Make the whole system portable: the same SOP, config templates, and scripts can onboard a new machine.

## Scope

1. Windows system environment auditing and management
2. Disk, partition, and storage space management
3. File & directory management standards
4. Third-party software installation, data, and lifecycle management
5. Development environment and tooling management
6. Environment variables and system configuration
7. Software caches, temporary files, and logs
8. Data / configuration backup and recovery
9. Windows security, performance, and maintenance
10. Research, evaluation, and safe integration of mature open-source projects

## Core principles

1. **Discover before designing** — audit the real machine; never assume its contents.
2. **Analyze before changing** — every change: discovery → analysis → proposal → **explicit approval** → backup → apply → verify → document.
3. **Incremental optimization** — small, independent, verifiable tasks.
4. **Preserve existing functionality** — improve, never destroy and rebuild.
5. **Respect Windows-native mechanisms** — Known Folders, Program Files, ProgramData, AppData are system areas, not ordinary folders.
6. **Install ≠ data** — a program's storage footprint is never judged from its executable path alone; unknowns are recorded as `Unknown`, never guessed.
7. **Prefer official mechanisms** — use each app's own settings/tools for relocation and cleanup.
8. **Reversible changes** — if safety cannot be determined, stop and explain.

## Safety policy

- All discovery is read-only.
- Destructive or system-affecting operations (deletion, registry, PATH, services, migrations, Known Folder moves, bulk cache cleanup, installs) require explicit approval every time.
- Cache cleanup is config-driven: every path carries a safety level (`safe-clean` / `ask-first` / `do-not-touch` / `unknown`); `unknown` is never touched.
- No third-party script is downloaded, run, or integrated without review — see `docs/tool-research.md`.
- Private machine data (audit reports, backups, local configs) is never committed; see `SECURITY.md`.

## Repository structure

```text
windows-environment-manager/
├── README.md               # this file
├── PROJECT_INIT.md         # project charter
├── AGENTS.md               # operating rules for AI agents (Cline)
├── docs/
│   ├── storage-and-application-management.md  # governing storage standard
│   ├── sop-app-hygiene.md                     # portable SOP: app sprawl & cache governance
│   ├── tool-research.md                       # evaluated external tools & MCP candidates
│   └── troubleshooting-dns-fakeip.md          # SOP: fake-IP DNS hijack diagnosis (IPv6 + apps)
├── scripts/
│   ├── audit/                 # read-only discovery (Get-StorageAudit.ps1, Get-AppInventory.ps1)
│   ├── cleanup/               # config-driven cleanup executors (Remove-AppClean.ps1)
│   ├── restore/               # rollback / restore scripts (Restore-Quarantine.ps1)
│   └── lib/                   # shared PowerShell modules (.psm1: AppLifecycle.psm1)
├── config/
│   └── cache-registry.example.yaml  # cache governance template (copy → local instance)
├── inventory/                 # per-machine read-only inventory snapshots (git-ignored)
├── tests/                     # Pester tests
├── reports/                   # machine-local audit output (git-ignored)
├── backup/                    # machine-local backups (git-ignored)
├── state/                     # script run-state / cursors (git-ignored, .gitkeep kept)
├── logs/                      # run logs, separate from reports (git-ignored, .gitkeep kept)
└── quarantine/                # staged files pending deletion (git-ignored)
```

## Usage

Requires Windows 10/11 and PowerShell 7.

```powershell
# Read-only audit of the current machine (no changes, no elevation required)
pwsh ./scripts/audit/Get-StorageAudit.ps1
```

The report is written to `reports/` and stays on your machine. Copy `config/cache-registry.example.yaml` to `config/cache-registry.yaml` and classify your own machine's cache paths before considering any cleanup.

Clean removal of a single application (read-only discovery → dry run → **approval** → execution):

```powershell
# 1. Read-only inventory of one app (install / config / data / startup / tasks / services)
pwsh ./scripts/audit/Get-AppInventory.ps1 -Name "App Name"

# 2. Preview the exact removal plan — no changes are made
pwsh ./scripts/cleanup/Remove-AppClean.ps1 -Name "App Name"

# 3. ONLY after explicit approval: official uninstaller + quarantine leftovers
pwsh ./scripts/cleanup/Remove-AppClean.ps1 -Name "App Name" -Execute -Quiet -Elevate

# 4. Roll back if needed
pwsh ./scripts/restore/Restore-Quarantine.ps1 -Directory ./quarantine/<Item>
```

See `docs/clean-app-removal.md` for the full SOP, protected paths, and rollback rules.

## Current stage

Discovery tooling v1 complete (storage audit + cache registry). Next: software storage dependency survey, mature-solution research write-ups, and target-architecture design. See the roadmap below.

## Roadmap

- [x] Read-only audit toolkit (`scripts/audit/Get-StorageAudit.ps1`)
- [x] Cache governance SOP + registry template
- [x] Tool research & license review (`docs/tool-research.md`)
- [x] Clean single-app removal toolkit (discovery → dry run → execute → quarantine → restore)
- [ ] Software storage inventory (per-app install/config/data/cache records)
- [ ] Elevated audit pass (ProgramData, nonstandard roots)
- [ ] Target-architecture design templates (per-machine, evidence-based)
- [ ] WinGet Configuration desired-state examples
- [ ] Change-log / rollback record formats
- [ ] New-machine onboarding guide

## License

Distributed under the MIT License — see `LICENSE`. The choice and its alternatives are documented in `docs/license-evaluation.md`.

## Disclaimer

This project manages **your own** Windows environment. You are responsible for reviewing every script before running it, keeping backups before any change, and confirming actions on your machine. The authors accept no liability for data loss or system damage. Never run automation against machines you do not own or administer.

