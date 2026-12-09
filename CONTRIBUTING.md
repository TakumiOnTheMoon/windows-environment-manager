# Contributing to Windows Environment Manager

Thanks for your interest. This project's defining feature is its **safety discipline** — please keep it intact when contributing.

## Reporting issues

- Use GitHub Issues. Describe: Windows version, PowerShell version, what you expected, what happened.
- **Never attach real audit reports, real file listings, usernames, device names, hardware identifiers, or unredacted environment variables.** Sanitize first or use synthetic examples — see `SECURITY.md`.

## Suggesting improvements

- Open an issue tagged `proposal` describing the problem before the solution.
- Proposals that touch destructive operations (deletion, registry, PATH, services, migrations) must include a rollback plan — this is a project requirement, not a nicety.

## Contributing PowerShell scripts

- Target PowerShell 7+ (`#Requires -Version 7.0`).
- Discovery/audit scripts must be **read-only by default**. Anything that writes to the system belongs in a separate, clearly named script and must require an explicit opt-in parameter.
- Every script must state in its help block: what it reads, what it writes (if anything), admin requirements.
- Test on both elevated and non-elevated sessions where feasible; document inaccessible-path behavior.
- Avoid hard-coded paths; use env vars / parameters. Never log or emit usernames or machine names.

## Contributing documentation

- Follow the existing structure in `docs/`.
- Keep machine-agnostic: examples use placeholders (`%LOCALAPPDATA%`, `<YourMachineName>`), not real paths.

## Introducing third-party open-source projects

Before any integration (Reference / Submodule / Vendor / Independent Implementation):

1. Record the upstream URL and evaluated version/commit.
2. Review the license and its compatibility with this project's final license.
3. Assess: security, admin-rights needs, scope of system modification, rollback capability.
4. Preserve copyright and license notices for vendored code.
5. Never pin to an upstream "latest main branch" and never auto-execute unreviewed third-party scripts.

See `docs/tool-research.md` for prior evaluations and the format to follow.

## Commit messages

Use conventional prefixes: `docs:`, `feat:`, `fix:`, `refactor:`, `security:`, `chore:` — e.g. `feat: add software inventory template`.

## License

By contributing, you agree your contributions are licensed under the project's final license (see `LICENSE` once decided).
