# Issue #239 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/239 |
| Branch | `docs/239-close-low-priority-qc-leftovers` |
| Updated | 2026-11-29 |

## Where this stands

All 12 tasks of `docs/plans/2026-11-29-close-low-qc-leftovers-239.md` are done and each passed its own review. The whole suite (`bash tests/run.sh`) ends `all cases passed`, and `bash scripts/containers.sh --check` prints only `containers: ok` lines. A final whole-branch review found nothing blocking. Next: `/codeo:qc`.

## Questions

None.

## Notes

- The subagent model was `sonnet` for every dispatch, the final whole-branch review included (`models.subagent`, never escalated).
- The whole-suite run after Task 11 caught one defect no task review had: the Command Line Tools guard in `templates/containers/.sbx/codeo-sandbox.sh` hardcoded `codeo-$1` instead of `@CODENAME@-$1` (`tests/containers.test.sh` leak scan). Fixed in cd5ca31 and the suite re-run is clean.

## Outcome

**Built, in order (one commit per task unless noted):**

| Task | Commit | What |
|---|---|---|
| 1 | 2d42d65 | `scripts/cleanup.sh` refuses a placeholder with `-` or `.` inside the braces (`{issue-number}`, `{a.b}`, `{1..3}`); `{a,b}` and `{{.Names}}` still pass; `record ""` and `record 0` tests |
| 2 | 2a1b375 | the real reason a rebuilt intake push is safe (`commit` only adds and updates, and deletes only what `--drop` names) in `scripts/intake.sh` and `docs/dossier.md`; the hand-verified two-step removal-record delete in `docs/skills.md`; two tests pin both |
| 3 | 4cd214d | `scripts/inflight.sh`'s `waits:` reads `done/<N>/close.md`: `/codeo:close` until a `— pull request opened` round with a `#<N> <url>` line exists, then `review — dossier archived`; the `(PR open)` label and `pr-open` token are unchanged |
| 4 | 3c6d60b | `scripts/lock.sh` keeps the first line of the fetch's stderr in the refusal (`could not update refs/codeo/verify/<branch>: …`); the verify flowchart in `docs/handoff.md` gains the no-owner and could-not-check edges; tests for a stale parent and child ref, the web `take` with an unverified login, the live signal with a failing `/user`, and the weak `assert_contains "local" "local"` tightened |
| 5 | 6b72ca0 | `session-title.sh`'s `seq_file` needs no `--path-format` (git 2.31); header and README say the next fresh number follows the last given out; `<id8>` defined; `/clear` with an inherited title pinned |
| 6 | 445c119 | one identical `Limits:` sentence in `hits.awk`, `tests/pipefail-safe.test.sh` and `tests/readme.test.sh` |
| 7 | dfb7cbe | `README.md` read against the code: doctor skips and `priority-labels`/`schema`, the missing `baseBranch`, step 6's watch and `web`, the `codeo-root:` first symptom, stash/abandon removes the recorded owner, the `mismatch` example, the refused git writes and exemptions, NAT-mode WSL; two doctor pins |
| 8 | d120db9 | `.devcontainer/README.md`, `docs/container-templates.md`, `.sbx/README.md` read against the code (home-directory command list, a container's `open`, the `rm --force` stop-failure sentence, NAT-mode WSL, `## On every host`, the curl line under `## The host record`); two `codeo-command` tests |
| 9 | eb922d8 | `/codeo:meta`'s no-record advice says `from the clone's root`; shared footer suffix factored; uid-0 skip note; `*` in `sbx version` text |
| 10 | b12dcbd, cd5ca31 | macOS Command Line Tools hint before the clone (both sandbox copies); the `uname` and no-`code` tests; the hook's comments and a pinning test; T14, `flock`, release-checklist step 6 |
| 11 | bd614fa, fb4f9f0, 4801c8e | `changelog.d/239.md` |
| 12 | — | whole suite, run by this skill |

**Documentation pages changed:** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/dossier.md`, `docs/skills.md`, `docs/handoff.md`, `docs/container-templates.md`, `docs/home-checkout.md`, `docs/release-checklist.md`, `docs/dev-environment-sbx-evaluation.md`. `docs/extension-points.md` needed no edit (it does not list the allowed placeholder characters).

**Build:** the `shell` suite's `build` is `true` and exits 0.

**Deviations from the plan, and why:**
- Task 1: `record ""` and `record 0` print `cleanup: not an issue number: <arg>; nothing recorded`, so the tests pin that text, not the plan's shorter form. `README.md:512` and `docs/extension-points.md:593` say only `{word}`, so they were not edited.
- Task 2: the new tests pin behaviour the code already had, as the plan allowed.
- Task 5: a `/clear` with an inherited numbered title gets a fresh number each time (`01`, then `02`), not `01` for both; the test pins that. No linked-worktree test for `seq_file` was added (accepted gap: the plan's Review Focus asked for the `../../.git` relative form and the stub-git test covers the relative case in a normal clone only).
- Task 7: there is no separate cleanup entry in the README, so the `/codeo:cleanup` placeholder sentence moved into the `codeo done` entry.
- Task 9: the plan said four `has` lines carry the old advice; there were three.
- Task 11: the #181, #176 and #224 corrections were reworded after review (an addition rather than a correction for #176; macOS-only for the `xcode-select` condition).
- The plan's Task 12 step 3 (the pull-request ledger text) is not written here: the findings ledger is in the plan, and `/codeo:close` pastes it into the pull request description (ruling below).

**Left, as the plan said:** the two `skills/close/SKILL.md` "the assignee" wording edits (`:759`, `:815`) and the pin in `tests/close-skill.test.sh`, to #240; F13, F18 and R2-F5 are dismissed with reasons in the plan's ledger.

**Deferred minors from the task reviews, all accepted by the final review:** `docs/dossier.md`'s `commit` bullet does not mention `--drop` deleting a removal record (documented in `docs/skills.md`); no negative-path inflight fixtures; a network drop between `ls-remote` and `fetch` now reads `could not update …` (still fails closed; the changelog bullet says so); `tests/pipefail-safe.test.sh` lost its "those of hits.awk" attribution; `README.md:553` is a long sentence; `.sbx/README.md:171` repeats "read inside"; the `v0.54.1 *` case in `tests/host-launch.test.sh` passes with or without `set -f` (only `sbx version *` is load-bearing); `tests/sandbox.test.sh` symlinks `/usr/bin` per run for `SB_PATH`.

**Rulings made:**
1. Task 12 step 3 not done here: the ledger lives in the plan and `/codeo:close` writes the pull request body from it (costs nothing if wrong).
2. Tests run per file as the plan says, the whole suite once at Task 12 (cost: the one defect the per-file runs missed was caught there and fixed).

## Log

- 2026-11-29 — implemented: 12 tasks, 14 commits (2d42d65..4801c8e), whole suite clean · cost: 96m · sonnet-5-5 1.3M in + 47.5M cached / 201k out
