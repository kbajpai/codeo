# Issue #220 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/220 |
| Branch | `fix/220-make-shell-tests-deterministic-under` |
| Updated | 2026-11-29 |

## Where this stands

Phase 1, before the pull request: Q1 (the overlap with #233) is answered, "proceed and coordinate". QC round 2's verdict is clear, the tree is clean and pushed, and the branch merges cleanly with `origin/main`. Next: archive the dossier, push, open the pull request.

## Questions

### Q1 — Overlap with #233: four test files this branch changes

**Why it matters:** `overlap.sh 220` printed four pairs not yet raised in this issue's dossiers: #233 `glob:tests/cmd-mode.test.sh`, #233 `glob:tests/codeo-command.test.sh`, #233 `glob:tests/install.test.sh`, #233 `glob:tests/sandbox.test.sh` (and the same four as plain paths: #233 `tests/cmd-mode.test.sh`, #233 `tests/codeo-command.test.sh`, #233 `tests/install.test.sh`, #233 `tests/sandbox.test.sh`). #233 (branch `docs/233-make-codeo-command-s-help`, assignee kbajpai, step `plan (working)`, waiting on `/codeo:implement`) plans POSIX-like help, a man page and a quick start for the `codeo` command, and its footprint already records `sequenced:  beside #220 — tests/codeo-command.test.sh, tests/install.test.sh, tests/sandbox.test.sh, tests/cmd-mode.test.sh (Q5)`; its branch has changed only its plan so far (`changed: docs/plans/2026-11-29-posix-help-quickstart-233.md`). This branch changes the `producer | grep -q` lines in `tests/cmd-mode.test.sh` (13), `tests/codeo-command.test.sh` (2) and `tests/install.test.sh` (1), and adds `isolate_git_config` and a case to `tests/sandbox.test.sh`. Whichever merges second rebases; a textual conflict is possible where #233 adds assertions near those lines, and a `| grep -q` pipeline that #233 adds fails `tests/pipefail-safe.test.sh` once this branch has merged.

**Options:** proceed and coordinate · sequence after #233 · re-scope (drop this branch's changes to those four files).

*Recommendation:* proceed and coordinate. #233 has already chosen to run beside this issue, its branch changes no file yet, and re-scoping or waiting would hold back the fix for the flakes that cost the reruns; #233's author writes new assertions as `grep -q X <(producer)` or a here-string, which `tests/pipefail-safe.test.sh` enforces after the merge.

**Answer:**
Proceed and coordinate (engineer, in the conversation: "go with your picks", 2026-11-29; recorded here by the skill).

## Notes

- Checks at step 3: `git status --porcelain` empty; `git status -sb` shows nothing ahead of or behind `origin/fix/220-make-shell-tests-deterministic-under`; 35 commits ahead of `origin/main`; `git merge-tree --write-tree --name-only origin/main HEAD` exit 0 (clean merge).
- `qc.md` latest round: `### Round 2 — 2026-11-29`, `**Verdict: clear — forward to `/codeo:close`.**`; no send-back round in `close.md`, so any clear round passes step 2's number check.
- The pull request will carry, from QC round 2's Q3 answer, the known limit: `tests/devcontainer.test.sh:1360` and `tests/live.test.sh:365` catch an unbounded hang but no longer a fall-back to the script's default timeout, and are for `/codeo:triage`.

## Outcome

### Round 1 — pull request opened

2026-11-29

#235 https://github.com/kbajpai/codeo/pull/235

Opened on `qc.md` round 2 (2026-11-29), verdict **clear**, with no override. Q1 (the overlap with #233: `tests/cmd-mode.test.sh`, `tests/codeo-command.test.sh`, `tests/install.test.sh`, `tests/sandbox.test.sh`) was answered "proceed and coordinate". The pull request body carries the criteria as QC settled them, the Q3 known limit and the triage items.

## Log

- 2026-11-29 — close started: Q1 raised (overlap with #233) · cost: 0m · sonnet-5-5 28k in + 1.6M cached / 1k out
- 2026-11-29 — opened #235 on qc round 2 (clear); card moved to In review (board.sh: #220 In progress → In review on #3 Codeo ) · cost: 32m · sonnet-5-5 36k in + 6.1M cached / 9k out
