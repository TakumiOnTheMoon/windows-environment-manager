# Security Policy

## What this project is

A Windows environment management framework whose core scripts are read-only by design. Because the domain is system administration, information hygiene matters as much as code safety.

## Never post publicly (Issues, Discussions, PRs, screenshots)

- Real system audit reports or complete file listings
- Real disk/partition layouts or personal directory trees
- Real software installation path inventories tied to your identity
- Usernames, device names, serial numbers, MAC/IP addresses, hardware IDs
- Environment variable values (unredacted)
- API keys, tokens, passwords, certificates, any credentials
- Personal files, backups, or logs

**Sanitize before sharing:** replace your hostname with `<YourMachineName>`, usernames with `%USERPROFILE%`-style placeholders, and real paths with generic examples. When in doubt, don't post it.

## Reporting a vulnerability

Do **not** open a public issue for security problems (e.g., a script that could delete data, inject commands, or leak credentials).

Instead use GitHub's **"Report a vulnerability"** (Security tab → Private vulnerability reporting). If unavailable, contact the maintainer directly and allow time for a fix before public disclosure.

## Scope

In scope: anything in `scripts/` and any shipped automation that could cause data loss, privilege escalation, credential exposure, or unauthorized system modification.

Out of scope: the user's own Windows configuration; issues caused by unreviewed third-party scripts run against project guidance.

## Handling of private data in this repository

`reports/`, `backups/`, and local config instances (`config/cache-registry.yaml`, `*.local.*`) are git-ignored by policy. Templates in `config/*.example.*` are the only config files intended to be public. If private data is ever committed accidentally, treat it as leaked: rotate credentials, scrub Git history (not just the latest commit), and document the incident.
