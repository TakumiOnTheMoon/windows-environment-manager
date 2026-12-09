# License Evaluation — MIT vs Apache-2.0 vs GPL-3.0

**Status: recommendation only. Final choice awaits maintainer confirmation. No LICENSE file has been added yet.**

## Comparison

| Aspect | MIT | Apache-2.0 | GPL-3.0 |
|---|---|---|---|
| Type | Permissive | Permissive | Copyleft (strong) |
| Permission to reuse in closed-source projects | Yes | Yes | No — derivatives must be GPL |
| Patent grant | None explicit | Explicit patent grant | Implicit via GPLv3 § |
| State changes required | Keep notice | Keep notice + state changes | Keep notice + disclose source |
| Trademark protection | No | Yes (§6) | No |
| Complexity / length | Very short | Long, precise | Very long |
| Risk of silent patent litigation | Higher | Lowest | Medium |
| Typical fit | Small tools, scripts, examples | Libraries/tools that may attract corporate use | Projects wanting all derivatives to stay open |

## Fit for this project

This project is: mostly **documentation + PowerShell scripts + config templates**, with real value in the *standards and SOP text*, and it explicitly studies/references third-party projects (including AGPL/GPL ones like privacy.sexy).

- **MIT** — simplest, maximally friendly for a community how-to/standards repo. Risk: someone could close-source a fork; acceptable for guidance/scripts of this kind.
- **Apache-2.0** — nearly as permissive, plus explicit patent protection and change-notice duty; a good middle ground if the project grows real automation code. Slight downside: longer text, and its notice mechanics are heavier for a docs-heavy repo.
- **GPL-3.0** — would force any derivative tool to stay open. That conflicts with the project's "Reference/Submodule/Vendor" adoption modes and its role as reference material others may want to embed in diverse setups.

## Recommendation

**MIT** as the primary choice: shortest friction for a standards + scripts repository, no patent trap concerns meaningful at this scale, and consistent with the licenses of the tools we most likely adopt patterns from (WinUtil MIT, Bloatynosy MIT, chezmoi MIT, Scoop Unlicense/MIT-family).

**Apache-2.0** is the runner-up if the project evolves into substantial automation code where patent protection matters.

Note: `docs/tool-research.md` flags that privacy.sexy is **AGPL-3.0** — its code must not be vendored into an MIT project; we only reference its ideas (already the case).

**Awaiting user decision before adding LICENSE.**
