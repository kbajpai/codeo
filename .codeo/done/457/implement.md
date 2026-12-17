# Issue #457 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/457 |
| Branch | `feat/457-add-codeo-gate-local-serialized` |
| Updated | 2026-12-17 |

## Where this stands

Round 3 is complete: F5 and six non-blocking items of `qc.md` round 2 are fixed, reviewed, committed and pushed, and the build passes. Rounds 2 and 1 are below, unchanged. (Round 2 was:) the four blocking findings and six non-blocking ones of `qc.md` round 1 are fixed, reviewed, committed and pushed, and the build passes. Ready for `/codeo:qc`. Round 1 (all ten plan tasks) is below, unchanged.

## Questions

None.

## Notes

- Deferred minors and the pre-existing flake are listed in the Outcome below, for `/codeo:qc` and `/codeo:triage`.
- A pre-existing flake not caused by this branch: `tests/doctor.test.sh` writes the shared `GIT_CONFIG_GLOBAL` when the environment sets it (since commit `254a5935`). Needs a separate issue; file it with `/codeo:issue`.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-17-codeo-gate-local-merge-queue-457.md` |
| Tasks | 10 of 10 complete; each reviewed (spec and quality), 5 had one fix round (tasks 2, 3, 4, 6, 7); one final whole-branch review and one fix wave, re-reviewed clean |
| Build | the `shell` suite's `build` is `true`: exit 0. Nothing else is run here (the suites are `/codeo:qc`'s). |
| Deployed revision | none (no shared environment is configured) |

**Built.** `scripts/gate.sh` (`run <PR#> [--dry-run|--no-merge]`, `next`, `watch [--interval s] [--once]`, `status`, `settings`): a flock-serialized local merge queue that vets the PR (closed, draft, wrong base, fork, author without write access: refused), builds a trusted `origin/main` worktree and a trial-merge worktree, runs `qc-verdict.sh`, `containers.sh --check`, `tools/shellcheck.sh` and `tests/run.sh`, runs `tests/mac-check.sh` on a Mac over ssh (complete git bundle plus the gatekeeper's own `scripts/gate-mac.sh` in one tar stream), optionally the agy PR review, re-fetches the base and the PR head, then merges with `gh pr merge --squash --delete-branch --match-head-commit` and posts a proof comment. Exit codes 0, 1, 2, 3, 4, 75. It never pushes to origin. `scripts/gate-mac.sh` is the stateless Mac worker. Config keys `gate.mode`, `gate.macHost`, `gate.macMode`, `gate.prReview`, `gate.queueLabel` and `CODEO_GATE_MAC_HOST`; `scripts/doctor.sh` accepts `gate.mode: local`, skips the ruleset API reads (seven `not checked` rows) and prints a conditional `gate` row. `codeo gate` in the host command (template, man page, regenerated copies, manifest and stamps).
Tests: `tests/gate.test.sh`, `tests/gate-mac.test.sh`, `tests/fixtures/gate-lib.sh`, extended `doctor`, `readme`, `codeo-help`, `manpage` and `codeo-command` tests.

**Documentation pages changed:** new `docs/gate.md`; `docs/configuration.md`, `docs/skills.md`, `docs/troubleshooting.md`, `README.md`, `.devcontainer/README.md`; `changelog.d/457.md` (new directory on this branch).

**Deviations from the plan, and why.**
- `watch` also sleeps `--interval` after exit 2, not only after 3, 4 and 75: without it a persistently refused PR is a hot loop.
- Help text and `settings` output do not start with `codeo gate: ` (the prefix applies to every other message).
- `review.sh` runs from the gatekeeper's installed plugin copy, not from the `main-<sha>` worktree: the plan's constraints say the installed copy, and a project's tree may lack `scripts/review.sh`.
- Mac infrastructure statuses are exactly ssh 255, remote 3 and timeout 124. The first build classed 127, 129, 137 and 143 as infrastructure too; review found that a PR that deletes or breaks `tests/mac-check.sh` would then never be told, so those are PR failures now.
- Under `gate.prReview: required`, every `review.sh` failure other than a validated blocking finding is infrastructure (exit 4, label kept); the first build blamed the PR for some of them.
- Added beyond the plan, from review: `setsid --wait` is a prerequisite (process-group kill on TERM); one shared comment-body helper (code fence longer than any backtick run, 60000-byte cap) used by the proof, failure and review comments, with `@`, `<` and `#N` neutralised in all text derived from PRs or the review; ssh keepalive options; doctor also checks `setsid`, `tar` and `shellcheck`.
- `tests/env-docs.test.sh` needed no `tests/env-allow.tsv` row: `CODEO_GATE_MAC_HOST` is documented. `SHA256SUMS` is not edited (the release does it).
- Overlap with #455, #456 and #463 (answered Q11-Q13, "proceed and coordinate"): the `gate*` rows sit before #463's in `docs/configuration.md`, after `review.agy.mapRepos` in `lib/config-keys.tsv`, after the `review{…}` bullet in `lib/env.sh`, and mid-list in `tests/readme.test.sh`. The host-command edits are small and contiguous. No unresolved overlap.

**Not proven, for `/codeo:qc` and the first real run.** The whole suite was not run here (implement builds only). In this container `tests/doctor.test.sh` fails on the `git-identity` row (no global git `user.email`) and `tests/review.test.sh` fails on `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (an `rm` shim versus the harness's rm guard); both fail the same way at HEAD without this branch's files, and doctor passes with a scratch `GIT_CONFIG_GLOBAL`. No test runs on a real Mac: `ssh` is stubbed, so the remote command under zsh and the dropped-connection cleanup are unproven. `review.sh run pr` is #455's and does not exist yet; only a stub exercises it. `gh pr merge --delete-branch` with `--repo` should be checked on the first real run.

**Deferred minors (all can ship):** a TERM landing between starting a background `sleep` and recording its pid in `watch` is fixed but untested (non-deterministic); multi-line failure text lacks the `codeo gate: ` prefix after its first line on stderr; `docs/gate.md` calls `tar` Mac-only while doctor fails without it; `gate.sh` does not probe `tar` itself; `gh` calls in `pr_load` and `pr_trust` lack `9>&-` (short-lived); `gate.macMode: advisory` with no host is accepted; a multibyte character can be cut at the 60000-byte boundary; `status` is described as printing settings and lock holder while it also prints the queue; `watch --once` prints an extra `next exited N` line for some statuses; the doctor fix-wave cases were not seen failing first; a PR's own `mac-check` exiting 3, 124 or 255 reads as infrastructure (fails safe, but can hold the queue); head-of-line blocking is documented.

### Round 2 — 2026-12-17
(send-back from qc.md round 1)

The round started from `origin/main` already merged (`sync-main: the branch already contains origin/main`); the earlier merge of #455's `review.sh` point stands. `overlap.sh 457` printed nothing. Each finding was checked against the code before it was fixed; all four blocking ones held (F2 was reproduced: `scripts/gate.sh settings` in a fresh `git init` directory printed nothing and exited 1).

**Build:** the `shell` suite's `build` is `true`: exit 0. The suites are `/codeo:qc`'s.

**Blocking findings fixed**
- **F1 — the required agy review read the pull request's config.** `lib/env.sh` recomputes the project root from the working directory, so `env -u CODEO_PROJECT_ROOT` never kept `review.sh` off the PR's `.codeo/config.json`. `review_pr` now calls `review_prepare` first: it refuses a `review.agy.command` that is a relative path containing a slash (exit 4, label kept, `codeo gate: ` message; a bare name or an absolute path is fine), replaces the trial worktree's `.codeo/config.json` with the gatekeeper's own file, and, because `review.sh`'s `plans_dir_at` reads `HEAD:.codeo/config.json`, commits that file on top of the trial merge (gate identity, hooks and signing off). The review's diff and repository copy exclude `.codeo` and the plans directory, so the extra commit changes nothing the reviewer sees of the PR. The commit comes after `TRIAL_SHA` is captured and after the Mac bundle is made, so the proof comment, the Mac run and the merge are unaffected. Tests: a PR whose own config names a different `review.agy.command`, a deleted or linked config, a relative command, a bare name and an absolute path. `docs/gate.md` says which config applies.
- **F2 — silent exit 1 without a usable config.** `gate_settings` now checks the config without letting `codeo_die` exit the shell. Every subcommand prints `codeo gate: no usable .codeo/config.json (is this a codeo project?)` (or `not inside a git repository`) and exits 2. Tests: no `.codeo`, invalid JSON and a non-git directory, for `settings` and `run N --dry-run`.
- **F3 — a PR-caused shellcheck exit 2 was infrastructure.** The gate probes `command -v shellcheck` itself (missing: exit 4, label kept, no comment, as before) and a trial exit 2 now follows the ordinary gate-failure path (label removed, comment, exit 1). The old test `t_shellcheck_not_installed_is_infra_exit_4` asserted the defect and was replaced by tests with a dangling `*.sh` symlink and an empty scope.
- **F4 — changelog fragment.** `changelog.d/457.md` says `Config schema: unchanged`, with the new optional keys in a bullet. `bash tests/run.sh '^release' '^gnu-free-release' '^changelog'` passes.

**Non-blocking fixed:** N1 (the "no remote dirs" assertions poll up to 10 s), N2 and N3 (`docs/gate.md`: `--match-head-commit` pins only the PR head; the lock serializes within one clone), N5 (a gate failure whose label could not be removed makes `next` exit 4 so `watch` naps; `run N` still exits 1), N6 (doctor probes `setsid --wait`; `tar` is required only when `gate.macMode` is not `off`, in doctor, `gate.sh` and the docs), N7 (every line of a multi-line failure text is prefixed; the `mac.log` tail has its control characters stripped, through one shared tail helper).

**Documentation pages changed:** `docs/gate.md`, `docs/configuration.md`, `docs/skills.md`, `docs/troubleshooting.md`, `changelog.d/457.md`.

**Deviations and notes.** The `command -v shellcheck` probe sits at the shellcheck step of `run_gates`, not in `gate_prereqs`, so the first two gates may run before a missing tool is found; cleanup is the same either way. In the N5 stuck-label case a failure comment was posted although exit 4 normally means no comment; `docs/gate.md` says so loosely (a clause on the exit table row would be clearer: deferred).

**Deferred minors (can ship):** `docs/gate.md` line 97 should say "except the stuck-label case, where the failure comment was posted"; `docs/gate.md` line 108 is worded too broadly ("never read for a setting", while `tests/run.sh` runs PR code) and says "three gates" before listing four; a PR's `.gitattributes` (`-diff`, `export-ignore`) can still change the review's input in `review.sh`'s `stage_pr` (pre-existing in #455's code, outside this change: file it with `/codeo:issue`); `review_prepare` commits everything under `.codeo` (harmless, excluded from the review). Still open from round 1, not asked for here: N4, N8, N9, N10, N11 and the `tests/doctor.test.sh` shared `GIT_CONFIG_GLOBAL` flake.

**Checks the implementer and reviewer ran (not a grade):** `bash tests/run.sh '^gate'`, the release/changelog/env-docs/readme/links patterns and `^doctor` (with a scratch `GIT_CONFIG_GLOBAL`) passed; `tools/shellcheck.sh`, `containers.sh --check` and `man-embed.sh --check` exit 0. `/codeo:qc` re-runs everything.

### Round 3 — 2026-12-17
(send-back from qc.md round 2)

**Base.** `sync-main.sh` merged `origin/main` (#463's clock work); it conflicted in `tests/readme.test.sh`'s known-keys list. Resolved against both changes' intent: the `gate.*` keys stay before #463's `clock.*` keys, as agreed at plan Q11-Q13 (merge commit `363850e`; `bash tests/readme.test.sh` passes). The other shared files (`docs/configuration.md`, `lib/config-keys.tsv`, `lib/env.sh`, `docs/skills.md`) merged cleanly with the gate rows first. `overlap.sh 457` printed nothing.

**Build:** the `shell` suite's `build` is `true`: exit 0.

**Blocking finding fixed.**
- **F5 — cancelling or interrupting a run did not stop the Mac job.** Checked against the code: with no pty, killing the local `ssh` signals nothing on the Mac. The fix is the real one, not the fallback. The tar stream is now preceded by its byte count; the remote reads exactly that many bytes (`head -c | tar -x`), so it never waits for an end-of-archive marker, then a watchdog reads the rest of stdin. The local feeder holds stdin open until `ssh` returns, so a healthy run is never mistaken for a drop; EOF (the connection died, or the local `ssh` was killed) makes the watchdog TERM the remote shell, whose trap ends the job's process group and removes the directory. New tests in `tests/gate-mac.test.sh` run the stub remote in its own session with no signal sent, and cover the gate's TERM, a cancel after a Linux suite failure, a healthy run and a closed stdin. `docs/gate.md` and the comment above `mac_remote_cmd` now state what holds, and the keepalive limit for a connection that never closes.

**Non-blocking fixed:** N12 (`next` skips pull requests it would refuse, printing `skipping PR #n: <reason>`, changes no label, and exits idle when all are refused), N13 (`gate-mac.sh` maps `mac-check.sh`'s own 3, 124 and 255 to 1, so a PR's script cannot read as an outage; round 1's N4), N14 (`gh pr list --limit 1000`), N15 (a failed `gh pr merge` whose pull request reads `MERGED` is a merge), N16 (the host `gate` help lists every exit-4 cause and `settings`; template, man page and rendered copy regenerated, `containers.sh --check` and `man-embed.sh --check` exit 0), N18 (`docs/gate.md` wording).

**Documentation pages changed:** `docs/gate.md`, and the host help text in `templates/containers/.devcontainer/codeo` with its rendered copy.

**Deviations and notes.** N17 (a fresh "will be re-validated" comment on every `watch` cycle for a pull request that keeps moving) is skipped: keying on the last head/base pair does not help when the pair changes each cycle, and a time throttle is a design decision for the engineer. Not verified here: the remote one-liner was run under dash and bash only, so a zsh login shell and the Mac's bsdtar and BSD `head` are unconfirmed (the byte-count framing was chosen so tar need not stop on its own). A `mac-check.sh` that traps or ignores TERM keeps its job alive on the Mac (no KILL escalation; the old code had the same gap).

**Deferred minors (can ship):** N8-N11 from round 1 as recorded; N17 above; the TERM-without-KILL gap above; a TERM during `gate-mac.sh`'s git setup can leave a short-lived git child. The pull request `.gitattributes` effect in #455's `stage_pr` and the `tests/doctor.test.sh` shared `GIT_CONFIG_GLOBAL` flake still want their own issues (`/codeo:issue`).

**Checks the implementer and reviewer ran (not a grade):** `bash tests/run.sh '^gate'`, the release/changelog/env-docs/readme/links/codeo-help/manpage/codeo-command patterns and `^doctor` (scratch git identity) passed; `tools/shellcheck.sh`, `containers.sh --check` and `man-embed.sh --check` exit 0. `/codeo:qc` re-runs everything.

## Log

- 2026-12-17 — implemented: 10 tasks, built, final review clean after one fix wave · cost: codeo 1.2.0 · 206m · sonnet-5-5 2.5M in + 55.5M cached / 467k out · time: model 204m02s · tools 0m22s · network 0m08s · engineer 1m26s · idle 0m00s · wall 205m58s · on linux-x86_64
- 2026-12-17 — implemented round 2: QC round 1 fixes (F1-F4, N1-N3, N5-N7), built, reviewed clean · cost: codeo 1.2.0 · 39m · sonnet-5-5 273k in + 12.8M cached / 66k out · time: model 39m11s · tools 0m11s · network 0m00s · engineer 0m00s · idle 0m00s · wall 39m22s · on linux-x86_64
- 2026-12-17 — implemented round 3: QC round 2 fixes (F5, N12-N16, N18), built, reviewed clean · cost: codeo 1.2.0 · 50m · sonnet-5-5 271k in + 11.9M cached / 81k out  · time: model 49m39s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 49m53s · on linux-x86_64
