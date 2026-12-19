# Issue #500 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/500 |
| Branch | `fix/500-codeo-go-aborts-before-starting` |
| Updated | 2026-12-19 |

## Where this stands

Round 2 (after a send-back from `qc.md` round 1) is built and committed: both documentation tasks of `docs/plans/2026-12-19-codeo-go-recovered-denial-500-round-2.md`. Nothing is open. Next: `/codeo:qc`, a whole new pass.

## Questions

None.

## Notes

- 2026-12-19 — `bash tests/run.sh` failed two files on the first full run. `review.test.sh` (`run_repo_context_fails_closed_when_a_header_file_cannot_be_removed`: exit 127, want 15) fails identically on a clean checkout of `origin/main`, so it predates this change. `gate-mac.test.sh` (`t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac`: leftover mac-check processes) passed when re-run alone; it counts processes machine-wide and the full run overlapped other work in this container. Neither file touches `cmd_go`. A follow-up issue for the `review.test.sh` failure is promised and carries no number yet.

## Outcome

**Plan:** `docs/plans/2026-12-19-codeo-go-recovered-denial-500.md`, tasks 1-3.

**Built.**
- Task 1 (`ae0b5ab`): `cmd_go` in `templates/containers/.devcontainer/codeo` no longer fails on `permission_denials` by itself; the `verify` lookup decides. One pushed branch plus denials prints `codeo: note: go: init: recovered from permission denial(s) (<tools>)` on stderr and starts the container; no branch plus denials is `codeo: go: init: the run was denied permission (<tools>)` through `go_fail`, so without the sign-out hint; several branches is the unchanged `verify` line. The template stamp went 135 to 136, and `.devcontainer/codeo` and `templates/containers.manifest` were regenerated with `containers.sh --stamp` and `--force`. In `tests/codeo-command-go-done-serve.test.sh` the `denied` sub-case of `t_go_stops_on_each_init_failure` now pushes no branch, and four cases were added: `t_go_recovered_denial_starts_the_container`, `t_go_denied_run_without_a_branch_has_no_sign_out_hint`, `t_go_denials_with_several_branches_is_the_verify_line`, `t_go_unsuccessful_run_in_the_home_container_keeps_the_hint`.
- Task 2 (`fc424be`): the `docs/troubleshooting.md` entry on a `codeo go` whose headless init or verify failed (symptom, cause, fix) and `changelog.d/500.md`.
- Task 3: the gate, run on the committed tree.

**Documentation pages changed:** `docs/troubleshooting.md`. `codeo.1` unchanged, as planned.

**Build / gate result.** `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh` and `bash tests/mac-check.sh` exit 0. `bash tests/codeo-command-go-done-serve.test.sh` prints `all cases passed`. `bash tests/run.sh` exits 1 on two files that this change does not touch (see Notes): `review.test.sh` fails the same way on `origin/main`; `gate-mac.test.sh` passed when re-run alone. This skill does not grade the work; `/codeo:qc` re-runs the suites.

**Deviations from the plan:** none in the code or docs. Each task was reviewed by a fresh reviewer (spec compliance and quality, both clean); the subagent skill's separate whole-branch review was left to `/codeo:qc`. No lease, deployment or shared environment applies (none configured).

### Round 2

2026-12-19
(after plan.md round 2)
(send-back from qc.md round 1)

QC round 1's two findings were checked against the files before any edit: F1 (`.devcontainer/README.md` still said a run must report "no permission denial") and F2 (`docs/troubleshooting.md` said "the container started") both held, and the round-2 plan answers exactly those two. F3, F4 and F5 were not part of this round (plan Q6; F5 is not caused by this change).

**Built.**
- Task 1 (`54499ec`): `.devcontainer/README.md`, the paragraph on `codeo go`'s steps: the sentence about what the run must report now says it must report success and that exactly one origin branch holds `.codeo/<N>/init.md`, then states that a denied run that still pushed its one branch prints `codeo: note: go: init: recovered from permission denial(s) (<tools>)` on stderr and goes on to the `container` step, and that a denied run that pushed no branch stops with `codeo: go: init: the run was denied permission (<tools>)` without a signed-out line.
- Task 2 (`f0648c5`): `docs/troubleshooting.md`, the Symptom bullet of the entry on a `codeo go` whose headless init or verify failed: the note's clause now ends "and `go` went on to the `container` step."

**Documentation pages changed:** `.devcontainer/README.md`, `docs/troubleshooting.md`. No code, template, manifest or changelog change, so `containers.sh --stamp` was not run.

**Build.** Suite `shell`, build `true`: exit 0. The proofs of done ran in the tasks: `bash tests/run.sh cmd-mode close-removal readme` and `bash tests/run.sh docs close-removal quickstart` both printed `all cases passed`. The full suites are `/codeo:qc`'s.

**Deviations from the plan:** one reviewer checked both tasks' commits together instead of one per task, because each is a single-sentence documentation edit and the controller had read each word-level diff against the plan's text; the review was clean (spec compliance and quality, no Critical or Important findings).

## Log

- 2026-12-19 — implemented tasks 1-3 of docs/plans/2026-12-19-codeo-go-recovered-denial-500.md; build and gate run · cost: codeo 1.4.0 · 40m · sonnet-5-5 220k in + 5.4M cached / 24k out · time: model 6m31s · tools 11m31s · network 0m04s · engineer 21m51s · idle 0m00s · wall 39m57s · on linux-x86_64
- 2026-12-19 — round 2: implemented the two documentation tasks of the round-2 plan; build run · cost: codeo 1.4.0 · 2m · sonnet-5-5 117k in + 4.1M cached / 12k out · time: model 2m08s · tools 0m14s · network 0m04s · engineer 0m00s · idle 0m00s · wall 2m26s · on linux-x86_64
