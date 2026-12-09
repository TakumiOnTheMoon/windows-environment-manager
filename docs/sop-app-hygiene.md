# SOP: Windows App Hygiene & Cache Governance

**Status:** Draft 2026-12-09 · **Goal:** a repeatable, machine-agnostic SOP for taming where Windows apps scatter installs, configs, data, and caches ("app sprawl"), so the same standard can be applied to any other PC.

## 1. The problem being governed

Windows apps routinely scatter artifacts across `Program Files`, `ProgramData`, `%APPDATA%`, `%LOCALAPPDATA%`, `%TEMP%`, Known Folders, and custom roots (`D:\Games`, launcher libraries, etc.). Unmanaged, this causes: C:-drive bloat, undeletable mystery folders, broken updates after manual moves, and non-portable setups. This SOP turns that chaos into an **inventory → policy → action → verify → record** loop driven by declarative config, so it is repeatable and portable.

## 2. Standing rules (inherited)

All rules in `docs/storage-and-application-management.md` apply. Additions specific to this SOP:

- Never clean or redirect a path that is not in the registry/approved config.
- Every cache path in the registry must carry a **safety level** and a **cleanup method**; unknown = do-not-touch.
- Scripts in `scripts/` are read-only until the config entry for a target is approved.

## 3. Per-app governance loop (the SOP itself)

For every significant app, run this loop and record the result:

1. **Locate** — find all artifacts: install, per-user config, shared data, cache, temp, plugins, services/tasks, launcher libraries. Tools: uninstall-registry query, Known Folder API, dir sizing, per-app official docs.
2. **Classify** — map each artifact to a logical category (see classification table in the storage standard) and mark: regenerable? important? migratable?
3. **Policy** — assign exactly one:
   - **Leave** — protected/system-managed (Windows components, MSIX packages, OneDrive-redirected Known Folders).
   - **Redirect** — move via the app's own settings only (game library manager, browser profile location, app "data folder" option).
   - **Clean** — regenerable cache; register path + method + cadence in `config/cache-registry.yaml`.
   - **Backup** — configs/data to `backups/` on a cadence (config exports, dotfiles → chezmoi later).
   - **Watch** — important but not actionable; revisit when the app updates.
4. **Approve** — user approves each policy change individually.
5. **Act** — one independent change per step; official mechanism first; fallback to registered cleanup script only for entries marked safe-clean.
6. **Verify** — app launches, settings persist, update path works, data intact.
7. **Record** — update the software storage inventory (`docs/software-inventory.md`, Phase 2 output of the storage standard) and the change log.

## 4. Cache registry (config-driven, portable)

`config/cache-registry.yaml` is the machine-independent core: an entry per managed cache path.

```yaml
- app: VS Code
  path: "%LOCALAPPDATA%/Microsoft/vscode-cachetmp"   # example shape
  category: Cache & Temporary
  safety: safe-clean          # safe-clean | ask-first | do-not-touch | unknown
  method: delete-contents     # never delete the folder itself unless noted
  cadence: monthly
  size_reported_gb: null      # filled by discovery script
  notes: regenerated on launch
```

Rules: `unknown` entries are never cleaned; `safe-clean` entries still require per-run approval unless the user pre-approves the cadence; `do-not-touch` exists to document what must be left alone. A new machine is onboarded by re-running discovery and diffing against the registry template.

## 5. Default policy starting points (evidence-based, adjust per machine)

| Artifact | Default policy |
|---|---|
| `C:\Windows\*`, WinSxS, Installer | Leave (only DISM/component cleanup with approval) |
| Store/MSIX packages | Leave (manage via Settings/winget only) |
| Known Folders (OneDrive-redirected here) | Leave; manage via OneDrive/Storage Sense |
| Browser caches | Clean via browser's own clear function (registered, safe-clean) |
| Package-manager caches (winget, scoop) | Clean via official `--clean` / cache commands |
| Dev caches (npm, pip, .NET NuGet, conda) | Redirect via official env/settings; clean via official commands |
| Game launcher libraries (Steam, Epic, Ubisoft, WeGame) | Redirect via launcher's own library management — never cut-paste |
| `%TEMP%`, Delivery Optimization, thumbnails | Registered safe-clean, standard Windows mechanisms |
| Launcher/anti-cheat data in AppData | Watch; verify update/anti-cheat before any change |

## 6. Transferable artifact set (what moves to another PC)

1. `docs/storage-and-application-management.md` + this SOP (principles).
2. `scripts/` read-only discovery toolkit (per-machine audit).
3. `config/cache-registry.yaml` template + per-machine instance.
4. Software storage inventory format.
5. Change-log format (before/after/rollback).

Onboarding a new machine = run discovery → diff against templates → adapt policies → approve → execute one change at a time.

## 7. Enforcement via tools & MCP

See `docs/tool-research.md` for evaluated candidates. Intended integration, all pending approval:

- **WinGet Configuration** (first-party): declare "desired state" per machine (packages, Git config) — this is the officially supported declarative layer and the safest portability mechanism.
- **MCP layer (optional, later):** a Windows-management MCP server (filesystem + process + PowerShell tools) would let Cline run the discovery/cleanup scripts through structured, permissioned tool calls instead of raw shell — but any MCP server is arbitrary code execution on this machine; introduce only a vetted one, least-privilege, after review. Candidates to vet: a maintained `windows-mcp`-style server (need to re-verify upstream repo — earlier fetch of the popular one failed) plus the generic official `filesystem` MCP server.
