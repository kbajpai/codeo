# Issue #309 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/309 |
| Branch | `docs/309-tighten-wording-notes-left-over` |
| Updated | 2026-12-08 |

## Where this stands

Round 1. Q1 is answered; nothing is open. The plan is being drafted for review at `.codeo/309/plan-draft.md` (not committed); the footprint and `## Outcome` follow the engineer's approval.

## Questions

### Q1 — F17: make the `issue` qualifier exact, or record the looseness as accepted?

**Why it matters:** the sentence "`issue` does not ask with `--sandbox` or when `codeo default sandbox` saved the sandbox as the default" sits in `docs/quickstart.md:62`, `.devcontainer/README.md:632` and the man page (`codeo.1:202`). Making it exact in the man page adds the managed-file cycle (template `codeo.1`, `tools/man-embed.sh`, a new revision stamp, `templates/containers.manifest`, this repository's own copies) to the footprint; accepting the looseness adds nothing.
**Options:** exact everywhere (recommended) · exact in the docs only, the man page left loose · accept the looseness.

**Answer:**
Exact everywhere (engineer, with the question tool in the conversation, 2026-12-08: "Exact everywhere (Recommended)").

## Notes

Findings from reading the code, each the planner's call unless the engineer says otherwise at the review gate:

- F13/F16 — the issue's own wording is not what the code does. The message's prefix follows the script that asks `gh`: `codeo:` from the launcher (`list`, `open`, and `rm <N>` and `shell <N>` through `need_login`, `.devcontainer/codeo:1586`, `1632`, `1840`, and `container_name`, `1055`); `codeo-container:` from `codeo-container.sh` (`home`, `issue` and `shell home`, lines 773, 813, 838); `serve:` from `codeo-serve.sh` (`serve install`, `check`, `uninstall`); `pool:` from `codeo-pool.sh` (`serve add`, `serve remove`, and `rm <N>` and `shell <N>` when `pool.conf` lists a host and `docker` is installed: `pool_holder` runs `codeo-pool.sh holder`, whose `local_has` asks at line 420, before the launcher's own `need_login`). So `shell <N>` prints `codeo:` or `pool:`, never `codeo-container:`; the plan writes the sentence from the code.
- F21 — the words "leaves only the volume" are in `docs/troubleshooting.md:58` and `.devcontainer/README.md:632`, not in the root `README.md` or `docs/quickstart.md` (line 62 lists what was removed and claims nothing about what is left). The plan corrects the two places that carry the words. `cmd_uninstall` (`codeo-serve.sh:691-709`) never removes `serve.known_hosts`, `pool.conf` or `pool.known_hosts`, so the corrected sentence names the volume and those files.
- F20 — only `docs/setting-up.md:98` carries the sentence; `.devcontainer/README.md:377` already says it right.
- Other workflows in flight (`inflight.sh --except 309`, 2026-12-08): #291 (`fix/291-fix-open-findings-host-launch`, kbajpai) and #310 (`fix/310-apply-checked-rulesets-so-codeo`, kbajpai), both at `init` with `changed: none`. Neither has a footprint yet, so there is nothing to compare beyond that line; `overlap.sh` runs again once this footprint is committed.

- 2026-12-08 — approved by the engineer at the review gate ("Approved"); plan written, unstaged, at `docs/plans/2026-12-08-tighten-wording-notes-309.md`.

### Footprint

```
files:      docs/troubleshooting.md, docs/setting-up.md, docs/quickstart.md, .devcontainer/README.md, tests/manpage.test.sh, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/codeo, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, changelog.d/309.md, docs/plans/2026-12-08-tighten-wording-notes-309.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log
