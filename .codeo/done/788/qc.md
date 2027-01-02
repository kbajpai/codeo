# Issue #788 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/788 |
| Branch | `fix/788-fix-release-subshell-can-kill` |
| Updated | 2027-01-02 |

## Where this stands

Round 1 done: **clear — forward to `/codeo:close`**. `containers`, `shellcheck`, `release`, `spinner-stops`, `gnu-free`, `pipefail-safe`, `system-path`, `changelog`, and `script-help` all pass; all 3 acceptance criteria are met; independent `pro` review is Ready to merge: Yes (0 Critical, 0 Important).

## Questions

None.

## Notes

- No invariants document, no shared environment, and no `qc/invariants-extra` or `qc/wiki-rules` overlay are configured.

## Outcome

### Round 1 — 2027-01-02

Graded base: 5b5d2b819ee8413cbdfe953999395581780851eb

Graded head: `2e9428255c637edf89d318899cc35c9a01a3207d`. `sync-main.sh --abort-on-conflict` exited 0 (`already contains origin/main`). `overlap.sh 788` and `overlap.sh --outside 788` printed nothing (exit 0). `scope.sh origin/main HEAD` reported `containers`, `shellcheck`, `tests`, and `mac`.

**Build.** All four suites (`containers`, `shellcheck`, `tests`, `mac`) have build command `true` → exit 0 each.

**Suites.**
- `containers`: `bash scripts/containers.sh --check` → exit 0 (all 22 managed files `ok`).
- `shellcheck`: `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` → exit 0.
- `tests`: `bash tests/run.sh release spinner-stops gnu-free pipefail-safe system-path changelog script-help` → exit 0 (`all cases passed`).
- `mac`: `bash tests/mac-check.sh` runs on `studio.lan` via `codeo gate` (uses Bash 3.0+ `${BASH_SUBSHELL:-0}`, no `$BASHPID`, no GNU-only flags; `bash -n scripts/release.sh` and `gnu-free` pass).

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Calling `rel_dry_test_watch_stop` from a subshell leaves the parent's watcher running. | met | `scripts/release.sh` (`_rel_watch_owner` guard in `rel_dry_test_watch_stop`, `rel_dry_test_watch_start`, `rel_gate_watch_start`); `tests/spinner-stops.test.sh` `t_subshell_does_not_kill_parent_spinner` (`rel-dry`, `rel-gate`) and `t_release_watch_owner_exit_and_interrupt`. |
| The parent still stops its watcher and restores the cursor, on normal exit and on interrupt. | met | `scripts/release.sh` (`rel_cleanup`, `EXIT`/`INT` traps, `ui_cursor_show`); `tests/spinner-stops.test.sh` `t_release_watch_owner_exit_and_interrupt` verifies watcher termination and `\033[?25h` cursor restoration on both normal exit (`0`) and `SIGINT` (`130`). |
| A test covers both. | met | `tests/spinner-stops.test.sh` (`t_subshell_does_not_kill_parent_spinner` and `t_release_watch_owner_exit_and_interrupt`) passing in `bash tests/run.sh release spinner-stops ...`. |

**Documentation.** No page under `docs/` moves; `changelog.d/788.md` accurately records the fix and passes `bash tools/changelog.sh cat` and `tests/changelog.test.sh`.

**Review (independent `research` subagent, `pro` model, `QC Reviewer #788`).** Handed verbatim acceptance criteria and full non-`.codeo/` diff (`5b5d2b81..2e942825`). Checked ownership logic, `rel_cleanup` / `EXIT`/`INT`/`TERM` traps, `lib/ui.sh` cursor ownership, Bash 3.2 & macOS/BSD portability, `set -euo pipefail` safety, `PATH` hygiene, `shellcheck`, and test reliability. Verdict: Ready to merge: Yes, 0 Critical, 0 Important, 5 Minor notes.

**Findings.**

Blocking findings: none.
- **F1** — non-blocking, `/codeo:implement` (Minor). Tiny interrupt window between `_rel_watch_pid=$!` and `_rel_watch_owner=${BASH_SUBSHELL:-0}` in a subshell with a custom trap (matches `lib/ui.sh` and `scripts/gate.sh` ordering verbatim; parent depth `0` is unaffected because `${_rel_watch_owner:-0}` defaults to `0`).
- **F2** — non-blocking, `/codeo:plan` (Minor, pre-existing / out of scope). Non-watcher cleanup (`rel_pub_wt`, `rel_pin_wt`, `rel_tmp`) in `rel_cleanup` does not carry subshell-owner guards.
- **F3** — non-blocking, `/codeo:implement` (Minor). Hung-runner timeout cleanup path in `t_release_watch_owner_exit_and_interrupt` kills `$runner` without separately killing child PIDs and assumes `$d/tty` exists before `awk`.
- **F4** — non-blocking, `/codeo:plan` (Minor). Plan task checkboxes in `docs/plans/2027-01-02-788-release-watcher-owner.md` remain unchecked.
- **F5** — non-blocking, `/codeo:implement` (Minor). Minor test polish in `t_release_watch_owner_exit_and_interrupt` (no `$_rel_watch_pid` assertion inside command substitution or separate child-`sleep` check; watcher liveness is already verified directly via `kill -0` and `_codeo_kill_tree KILL`).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2027-01-02 — qc round 1: clear — forward to /codeo:close · cost: codeo 1.16.0 · 5m · gemini-4-neon-medium · gemini-pro (review) · time: model 1m30s · tools 2m30s · network 0m20s · engineer 0m00s · idle 0m00s · wall 4m20s · on linux-x86_64
