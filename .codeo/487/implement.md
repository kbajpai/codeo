# Issue #487 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/487 |
| Branch | `docs/487-close-documentation-leftovers-483-release` |
| Updated | 2026-12-18 |

## Where this stands

Tasks 1-8 of `docs/plans/2026-12-18-close-documentation-leftovers-487.md` are built, reviewed task by task and as a whole branch, and committed on this branch (not pushed beyond this dossier commit's push). The build command (`true`, suite `shell`) exits 0. Nothing is open. Next is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-18 — No shared environment, no lease, no overlap with another workflow (`sync-main.sh`: the branch already contains `origin/main`; `overlap.sh 487`: nothing).
- 2026-12-18 — **Parked minors** (cosmetic, from the task reviews): two long lines in `docs/release-checklist.md` step 5; the `ssh` sentence in `CONTRIBUTING.md` is long; "printed as `ok`" is true of the plain-text output only (`--markdown` keeps `unverified`); `scripts/clock.sh:11` comment line mixes the `--since` and `CODEO_CLOCK_NOW` sentences.
- 2026-12-18 — **Promises for `/codeo:triage`** (from the plan's Notes; none filed, `/codeo:issue` is refused in this container): nothing runs `doctor`'s `ruleset-claims` check under `gate.mode: local`; `doctor`'s `plugin-pin` row misses an older installed plugin when run directly as `bash scripts/doctor.sh` from a `codeo` checkout (through `/codeo:doctor` it catches it).

## Outcome

**Built.** All of the plan's tasks, one commit each (`224a5db` … `88225c5`), subagents on `sonnet`:
1. `docs/release-checklist.md` step 5: under `gate.mode: local` the seven `ruleset` rows read `not checked`, `bash tools/rulesets.sh check` is the only ruleset check (no `ruleset-claims`), run `doctor` on the Linux gatekeeper or in a dev container because a macOS host checkout fails its `gate` row.
2. `CONTRIBUTING.md`: every command whose absence fails the `gate` row, the `setsid --wait` and shellcheck-pin failures, macOS host checkouts fail it, and `ssh` is looked at only when `macMode` is not `off` (missing `ssh` fails under `required`, `unverified` under `advisory`).
3. `docs/gate.md` "First run": the dry-run and `--no-merge` (with its proof comment, Mac host from `gate.macHost`) have run; a merge through the gate and `codeo gate watch` have not.
4. `docs/installing.md`: the replaced-command lines and the two failed-write lines, in fenced blocks.
5. `docs/setting-up.md` and `.devcontainer/README.md`: the overlay home-sync pointer.
6. `docs/clock.md`, `docs/handoff.md` and the comments in `scripts/clock.sh`, `scripts/usage.sh`, `lib/epoch.jq`, `lib/clock.jq`: the `usage.sh` agy-runs stderr line, and the zone forms `Z`, `±HH:MM`, `±HHMM`.
7. `changelog.d/487.md`.
8. The whole suite.

**Documentation pages changed:** `docs/release-checklist.md`, `CONTRIBUTING.md`, `docs/gate.md`, `docs/installing.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `docs/clock.md`, `docs/handoff.md`.

**Build:** `true` (suite `shell`) exits 0. `bash tests/run.sh`: one failure only, the known sandbox case `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (want 15, got 127). `git diff 41c5d6b HEAD -- scripts lib` has no non-comment line changed.

**Deviations from the plan:** Task 4's first commit quoted the installer lines inline in backticks, which `tests/install.test.sh` (`t_readme_install_blocks_match_the_script`) rejects unless a scenario prints each one. Its review caught it; the fix (`2905887`) shows the lines in fenced blocks, as the page already does for the refusal lines, and leaves the test and `install.sh` untouched. One changelog bullet lost a mention of the test (`88225c5`). Task 6's implementer found no further statement of the offset forms beyond the plan's list.

## Log

- 2026-12-18 — implemented: plan Tasks 1-8, build exit 0 · cost: codeo 1.4.0 · 21m · sonnet-5-5 660k in + 14.7M cached / 64k out · time: model 20m55s · tools 0m12s · network 0m03s · engineer 0m00s · idle 0m00s · wall 21m10s · on linux-x86_64
