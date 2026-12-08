# Issue #309 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/309 |
| Branch | `docs/309-tighten-wording-notes-left-over` |
| Updated | 2026-12-08 |

## Where this stands

Round 1 done. The engineer approved the plan (`docs/plans/2026-12-08-tighten-wording-notes-309.md`, unstaged). Q1 is answered; Q2 is answered (proceed beside #291) and `## Outcome` is written. Next: review and commit the plan, then `/codeo:implement`.

## Questions

### Q1 — F17: make the `issue` qualifier exact, or record the looseness as accepted?

**Why it matters:** the sentence "`issue` does not ask with `--sandbox` or when `codeo default sandbox` saved the sandbox as the default" sits in `docs/quickstart.md:62`, `.devcontainer/README.md:632` and the man page (`codeo.1:202`). Making it exact in the man page adds the managed-file cycle (template `codeo.1`, `tools/man-embed.sh`, a new revision stamp, `templates/containers.manifest`, this repository's own copies) to the footprint; accepting the looseness adds nothing.
**Options:** exact everywhere (recommended) · exact in the docs only, the man page left loose · accept the looseness.

**Answer:**
Exact everywhere (engineer, with the question tool in the conversation, 2026-12-08: "Exact everywhere (Recommended)").

### Q2 — #291 plans to change nine of the same files: proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh` found #291 (`fix/291-fix-open-findings-host-launch`, assignee kbajpai, step `plan`, waiting on `/codeo:implement`) and this plan both listing `glob:.devcontainer/README.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:docs/setting-up.md`, `glob:docs/troubleshooting.md`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1` and `glob:tests/manpage.test.sh`. The managed-file ones are the real cost: both branches restamp `codeo`, `codeo.1` and the manifest, which do not merge cleanly by diff alone; whichever merges second rebases and re-runs `tools/man-embed.sh`, `containers.sh --stamp` and `containers.sh --force`. Sequencing #309 after #291 would let the stamp be taken once, at the price of waiting; proceeding beside it leaves every sentence edit independent (they touch different lines) and the rebase to the second merger. Also in flight: #314 (`fix/314-remove-empty-pp-codeo-man`, kbajpai, at `init`, no footprint yet) will remove the empty `.PP` at `codeo.1:196`, the base failure this plan leaves alone, so it will touch `codeo.1` and the stamp too. Neither answer changes the plan's tasks; it changes the order they merge in and what `sequenced:` records.
**Options:** proceed and coordinate (recommended: the sentences do not collide, and the restamp is three commands) · sequence after #291 · re-scope (drop Task 5, the man page edit, and accept the F17 looseness in the man page only).

**Answer:**
Go with your picks (engineer, in the conversation, 2026-12-08: "Go with your picks & /codeo:plan"): proceed and coordinate.

## Notes

Findings from reading the code, each the planner's call unless the engineer says otherwise at the review gate:

- F13/F16 — the issue's own wording is not what the code does. The message's prefix follows the script that asks `gh`: `codeo:` from the launcher (`list`, `open`, and `rm <N>` and `shell <N>` through `need_login`, `.devcontainer/codeo:1586`, `1632`, `1840`, and `container_name`, `1055`); `codeo-container:` from `codeo-container.sh` (`home`, `issue` and `shell home`, lines 773, 813, 838); `serve:` from `codeo-serve.sh` (`serve install`, `check`, `uninstall`); `pool:` from `codeo-pool.sh` (`serve add`, `serve remove`, and `rm <N>` and `shell <N>` when `pool.conf` lists a host and `docker` is installed: `pool_holder` runs `codeo-pool.sh holder`, whose `local_has` asks at line 420, before the launcher's own `need_login`). So `shell <N>` prints `codeo:` or `pool:`, never `codeo-container:`; the plan writes the sentence from the code.
- F21 — the words "leaves only the volume" are in `docs/troubleshooting.md:58` and `.devcontainer/README.md:632`, not in the root `README.md` or `docs/quickstart.md` (line 62 lists what was removed and claims nothing about what is left). The plan corrects the two places that carry the words. `cmd_uninstall` (`codeo-serve.sh:691-709`) never removes `serve.known_hosts`, `pool.conf` or `pool.known_hosts`, so the corrected sentence names the volume and those files.
- F20 — only `docs/setting-up.md:98` carries the sentence; `.devcontainer/README.md:377` already says it right.
- Other workflows in flight (`inflight.sh --except 309`, 2026-12-08): #291 (`fix/291-fix-open-findings-host-launch`, kbajpai) and #310 (`fix/310-apply-checked-rulesets-so-codeo`, kbajpai), both at `init` with `changed: none`. Neither has a footprint yet, so there is nothing to compare beyond that line; `overlap.sh` runs again once this footprint is committed.

- 2026-12-08 — approved by the engineer at the review gate ("Approved"); plan written, unstaged, at `docs/plans/2026-12-08-tighten-wording-notes-309.md`.


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-08-tighten-wording-notes-309.md` (unstaged, awaiting the engineer's commit) |
| Shape | an executable plan under `docs/plans/`; no reference doc (nothing here is a standing decision) |

**Decisions.** Five tasks, one per page, the man page last because it restamps managed files: (1) `docs/troubleshooting.md` login-message prefixes by script and what `serve uninstall` leaves (F13, F16, F21); (2) the second-`/codeo:init` bullets qualified by assignee (F18, F19); (3) `docs/setting-up.md` `serve check` login line (F20); (4) `docs/quickstart.md` and `.devcontainer/README.md`: `issue` qualifier exact (`--container`), Docker checked first, what `serve uninstall` leaves (F17, F21); (5) man page `CODEO_OWNER` entry via a failing test first, then the template, `man-embed`, `--stamp`, `--force`, plus `changelog.d/309.md` (F17).

**Answered.** Q1: F17 made exact everywhere, man page included. Q2: proceed beside #291 (and note #314 will also touch `codeo.1`).

**Corrections to the issue's wording, from the code.** `shell <N>` prints `codeo:` or `pool:`, never `codeo-container:`; "leaves only the volume" is in `docs/troubleshooting.md` and `.devcontainer/README.md`, not in the root README or the quickstart; `serve uninstall` also leaves `pool.conf` and `pool.known_hosts`.

**Rejected.** Accepting the F17 looseness; fixing it in the docs only; sequencing after #291; fixing the empty `.PP` at `codeo.1:196` (the base failure `manpage.test.sh` `case_renders_when_a_renderer_exists`, out of scope, #314's).

**Documentation pages the plan changes.** `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/quickstart.md`, `.devcontainer/README.md`, the man page. No wiki module.

### Footprint

```
files:      docs/troubleshooting.md, docs/setting-up.md, docs/quickstart.md, .devcontainer/README.md, tests/manpage.test.sh, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/codeo, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, changelog.d/309.md, docs/plans/2026-12-08-tighten-wording-notes-309.md
wiki:       none
exclusive:  none
sequenced:  beside #291 — both restamp templates/containers/.devcontainer/codeo, codeo.1 and templates/containers.manifest, and edit .devcontainer/README.md, docs/setting-up.md, docs/troubleshooting.md and tests/manpage.test.sh in other sentences (Q2)
```

## Log
- 2026-12-08 — planned: docs/plans/2026-12-08-tighten-wording-notes-309.md · cost: codeo 1.1.0 · 0m · sonnet-5-5 843 in + 307k cached / 1k out
