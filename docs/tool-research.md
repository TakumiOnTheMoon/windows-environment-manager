# Tool Research Report — Windows management candidates

**Date:** 2026-12-09 · Research only; nothing installed or executed. Adoption requires your explicit approval (mode: Reference first, Vendor/Submodule only where justified).

## Evaluated candidates

| Tool | Purpose | License | Maintenance | Admin | System impact | Rollback | Verdict |
|---|---|---|---|---|---|---|---|
| **WinGet Configuration** (Microsoft first-party) | Declarative desired-state for packages + settings | Part of Windows | Actively maintained | Per action | Official mechanism | Config is idempotent/re-runnable | **Adopt (Reference → use)** — safest portability layer |
| **WinUtil** (ChrisTitusTech, 67k★) | Installs, debloat tweaks, update config | MIT | Very active, signed releases | Required (system-wide changes) | High if presets misused | Tweaks documented; no full auto-rollback | **Reference now; adopt selectively** — use only for audit insight; avoid blind presets |
| **Bloatynosy / Origin** (builtbybel, 6k★) | Debloat GUI, JSON profiles exportable to other PCs | MIT | Active (rewritten "Origin") | Yes for machine hive | Registry tweaks | Profile = state record; per-entry ignore | **Reference** — profile concept is a good model for our config; GUI tool itself optional |
| **privacy.sexy** (6.2k★) | Generates transparent, reversible PowerShell scripts for privacy/cleanup tweaks | AGPL-3.0 | Active | Per script | Script-level, fully visible | Built-in revert scripts | **Reference** — excellent for script patterns; AGPL means do NOT vendor code into this repo without license implications review |
| **Cleanmgr+** (builtbybel) | Disk-cleanup replacement with custom clean scripts | **Closed source** | Low activity | Some | Uses Windows resources | Manual | **Not adopted** — closed source conflicts with our reviewability requirement |
| **Scoop** | Per-user portable package manager, installs under `%USERPROFILE%\scoop` | MIT (Unlicense) | Very active | No | No registry, trivially portable | Uninstall = remove folder | **Adopt later on demand** for future dev tooling (machine currently lacks dev stack) |
| **chezmoi** | Dotfile/config management, cross-machine | MIT | Very active | No | Manages only its own files | Git-based history | **Adopt later** once we actually have configs to sync (Git missing today) |
| **OneDrive KFM** | Known Folder Move — official folder redirection | First-party | N/A | Yes | Official mechanism | Can revert in OneDrive settings | Already active on this machine (Desktop/Documents/Pictures) — leave as-is |

## MCP integration candidates (needs further vetting)

- **Official `@modelcontextprotocol/server-filesystem`** — filesystem read/write with configurable allowed roots; lowest-risk starting point for letting Cline inspect paths through structured tool calls. Restrict roots to this project + audit targets.
- **Windows-control MCP servers** (e.g., `windows-mcp`-family projects exposing process, window, and PowerShell tools). Upstream repo link needs re-verification (the popular repo URL did not resolve during research). Risk: they are arbitrary code execution on this machine with broad surface — vet license, code, permission model, and pin a version before any install. Not adopted yet.

## Recommended adoption order (pending approval)

1. Now: keep everything Reference-mode; build our own read-only discovery scripts (independent implementation, no third-party execution).
2. Next (low risk): WinGet Configuration file declaring baseline tooling (e.g., Git first — currently missing).
3. Later (on demand): Scoop for dev tools; chezmoi for config sync; MCP filesystem server (restricted roots) to formalize Cline's access.
4. Never without review: preset "debloat" runs (WinUtil/Bloatynosy) or any downloaded optimization script.
