# Windows Storage & Application Management

**Status:** Adopted as a long-term project standard on 2026-12-09. This document governs all Windows file, storage, and software management work in this project. It defines *principles and process only* — every actual change to the machine still requires discovery, proposal, and explicit user approval.

## 1. Purpose and scope

Establish a durable standard for managing:

1. Windows system directories and user directories.
2. Third-party software installation locations and data storage.
3. Development tools, environments, and project files.
4. Disk space, caches, temporary files, and large data sets.
5. File migration, backup, archiving, and recovery.
6. Software dependencies and migration compatibility.

**Final goal:** a Windows file & software management system based on the *real* state of this computer, aligned with Windows-native mechanisms, respecting third-party software dependencies — auditable, backable, recoverable, and optimized incrementally.

## 2. Core design principles

### 2.1 Discover before designing

Never pre-assume the user's disk usage or directory layout. Do **not** dictate that:

- C: must hold X, D: must hold Y, other drives must serve Z.
- All third-party software must be installed into one unified directory.
- All user files must be migrated to one unified location.

Always investigate the actual disks, partitions, directories, software, and habits first; design the target architecture only from that evidence (see existing audit: `reports/2026-12-09_INITIAL_ASSESSMENT.md`).

### 2.2 Respect Windows-native mechanisms

Follow Microsoft's official directory conventions, Known Folders, application-data rules, and system management mechanisms. Treat these as system areas, never as ordinary folders to move, rename, or clean arbitrarily:

- `C:\Windows`, `C:\Program Files`, `C:\Program Files (x86)`, `C:\ProgramData`
- `%USERPROFILE%`, `%APPDATA%`, `%LOCALAPPDATA%`
- Known user folders: Desktop, Documents, Downloads, Pictures, etc.

Always distinguish: system files · application files · per-machine (public) application data · user personal data · per-user software configuration · regenerable caches · temporary files. A folder being under AppData or Temp does **not** by itself make it safe to delete.

### 2.3 Separate installation paths from data paths

Never infer a program's full storage footprint from its executable location. For every important piece of software, identify (mark **Unknown** when not verified — never guess):

- Name & version, installation source and method.
- Main install path; per-user config path; shared/public data path.
- Cache & temp paths; plugin/extension/SDK paths.
- Integration: services, drivers, scheduled tasks.
- Whether it supports custom install location, migration, config backup/restore, and whether update/repair/uninstall depends on the original path.

Software categories requiring distinct strategies:

1. Ordinary desktop software
2. System-integrated software
3. Store/MSIX apps
4. Portable software
5. Development tools & environments
6. Games and large content software
7. Launchers and plugin/extension managers

Never judge whether software can be relocated from its install directory alone.

### 2.4 Logical file classification

Use one unified logical taxonomy — **not** prematurely mapped to fixed disk directories:

| Category | Scope |
|---|---|
| OS | Windows system files, components, drivers |
| Applications | Desktop software, Store apps, portable software, games |
| User Data | Documents, pictures, video, personal files |
| Application Data | Configs, databases, user state, shared app data |
| Development | Git repos, projects, SDKs, dependencies, build artifacts |
| Cache & Temporary | Download caches, build caches, temp files, logs |
| Backup & Archive | Data backups, config backups, historical archives, recovery material |

For every item further assess: importance · regenerability · migratability · backup requirements · software dependencies · long-term retention needs.

### 2.5 Prefer each program's own management mechanisms

When software offers official install-location change, data relocation, library management, or cache management, prefer those official settings/tools. Do **not** casually use:

- Cut-and-paste of program install directories.
- Unverified symlinks/junctions.
- Registry hacks to force relocation.
- Bulk environment-variable edits.
- Forced moves of protected Store app directories.
- Deleting data folders of unknown purpose.

Any non-official migration must first be studied for dependencies, risks, and recovery paths.

## 3. Research of mature solutions (Phase 3 input)

Study established Windows storage/software-management practice. Required baseline:

1. Microsoft Known Folders — <https://learn.microsoft.com/en-us/windows/win32/shell/knownfolderid>
2. Microsoft app-data management (Packaged/Win32 guidance) — <https://learn.microsoft.com/en-us/windows/apps/develop/data-store/appdata>
3. WinGet Configuration — <https://learn.microsoft.com/en-us/windows/package-manager/configuration/>
4. Scoop — <https://github.com/ScoopInstaller/Scoop>
5. chezmoi — <https://github.com/twpayne/chezmoi>
6. OneDrive Known Folder Move — <https://learn.microsoft.com/en-us/sharepoint/redirect-known-folders>

Evaluate each candidate on: purpose · fit · Windows-version compatibility · maintenance status · licensing · security · admin-rights requirements · system-modification impact · rollback support · suitability for this project. Never judge quality by GitHub stars alone.

Distinguish four adoption modes: **Reference** (link + findings only), **Git Submodule** (pinned upstream commit), **Vendor** (reviewed partial code, license preserved), **Independent Implementation** (own implementation informed by the design). Without review and approval, never download, run, or integrate third-party optimization scripts.

## 4. Software storage records (Phase 2 output)

Gradually build a per-software storage inventory:

| Field | Meaning |
|---|---|
| SoftwareName | Name |
| Version | Version |
| InstallSource | Origin / installer |
| InstallType | Type (desktop, MSIX, portable, dev tool, game, launcher …) |
| InstallPath | Main install path |
| ConfigPath | Config path |
| DataPath | Data path |
| CachePath | Cache path |
| PluginPath | Plugin / extension path |
| Dependencies | Dependencies & integrations |
| MigrationSupport | Supports migration? |
| BackupSupport | Supports backup/restore? |
| RiskLevel | Migration risk |
| Notes | Remarks |

Unknowns must be recorded as **Unknown** — guessing is prohibited.

## 5. Migration & optimization safety rules

Every actual adjustment follows: **Discover → Analyze → Evaluate → Propose (source path, target path, method, risks, recovery plan) → Approval → Backup (verified restorable) → Execute (one independent change at a time) → Verify (launch, update, config, data, features) → Record (before/after state) → Rollback (per plan on anomaly).**

Explicit user approval is mandatory for: deleting files/directories · bulk moves · touching system directories · registry edits · PATH or other env-var changes · services/drivers/scheduled tasks · relocating software installs · changing Known Folder locations · bulk cache cleanup · installing or uninstalling software.

When safety cannot be determined: **stop**, explain to the user first.

## 6. Phased implementation

1. **Phase 1 — Audit (read-only):** disks/volumes/filesystems · Windows version & system dirs · actual Known Folder locations · top directories & space usage · installed software & locations · dev toolchains · env vars & path references · major caches and large data dirs. No modifications, cleanups, or migrations.
2. **Phase 2 — Software storage dependency survey:** install/config/data/cache locations, system dependencies, migration limits, backup & recovery capability — prioritizing high-space, high-use, high-risk software.
3. **Phase 3 — Mature-solution research:** official specs, enterprise practice, open-source projects → a research report with fit, risks, pros/cons, sources.
4. **Phase 4 — Local target architecture design:** from *real* audit data only — current-structure analysis · found problems · target principles · recommended layout · per-drive role suggestions · software install/data strategy · migration priorities · risks & recovery · directories/software to leave untouched. At least one recommended plan; alternates when genuinely distinct. NEVER fabricate paths.
5. **Phase 5 — Batched implementation & ongoing maintenance:** with approval, item by item, maintaining change records, software inventory, and recovery records.

1. Ordinary desktop software 2. System-integrated software 3. Store/MSIX apps 4. Portable software 5. Development tools & environments 6. Games and large content 7. Launchers and plugin/extension managers.

Never judge whether software can be relocated from its install directory alone.
