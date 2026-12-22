# Issue #556 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/556 |
| Branch | `feat/556-keep-codeo-progress-output-quiet` |
| Updated | 2026-12-22 |

## Where this stands

Round 1 is written: back to `/codeo:implement` with five fixes. Nothing is open.

## Questions

_None._

## Notes

- Q4 of `plan.md` (answered: `--verbose` covers this machine only; `codeo-serve.sh` and the ssh protocol unchanged) is what settles finding F1's AC4 gap, so it is not raised again.

## Outcome

### Round 1 — 2026-12-22

Graded base: 59166e9ad85560c2b52201456e314ae9b2c206b3
Behind: merged 1 commit(s) from origin/main before grading
also changed on main: docs/troubleshooting.md (the merge was clean; this branch's change there is a pure append).

`overlap.sh 556` printed nothing; `overlap.sh --outside 556` printed `tests/codeo-help.test.sh`, a test the help change had to edit (non-blocking, finding F8). `scope.sh origin/main HEAD`: `suite.shell=true` (no `deploy=` line; no environment configured).

#### Commands and output

- Build (`shell`: `true`): exit 0.
- `bash tests/run.sh` on the merged tree: `run.sh: files 15, workers 18, total file seconds 677` / `all cases passed`, exit 0.
- `bash scripts/containers.sh --check`: exit 0. `bash tools/shellcheck.sh`: exit 0. `bash tests/mac-check.sh`: `mac-check: suites ok (105s)`, exit 0.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| A successful `codeo go` prints only the `[1/7]`–`[7/7]` lines, actionable lines and the 3 stdout lines; no BuildKit layers, container ID or fallback plumbing | not met — the notice filter's unanchored `warning:` / `WARNING` rule prints BuildKit lines such as `#9 4.123 warning: unused variable` on success (F2); otherwise met | `t_go_quiet_hides_home_launch_noise`, `t_go_quiet_fallback_hides_plumbing`; awk run on a `#9 … warning:` line (QC pass) |
| `TODO` lines from `devcontainer-start.sh` / `lock.sh` appear without `--verbose` | met | `t_go_quiet_shows_todo_lines_beneath_the_step_line`, `t_quiet_success_shows_only_actionable_lines` |
| A build, clone or start failure shows the captured output; exit code unchanged | met | `t_go_quiet_failure_shows_the_capture`, `t_go_quiet_fallback_failure_keeps_the_exit_code`, `t_quiet_failure_keeps_a_long_log_and_names_it`, `t_quiet_failure_prints_a_short_log_whole_and_removes_it` |
| `--verbose` / `CODEO_VERBOSE=1` stream the raw output live | not met on the service route — a container started through `home-launch.sh` and `codeo-serve.sh` never receives `CODEO_VERBOSE`, so `codeo go --verbose` there shows only the notices (F1); met for the local fallback and for standalone `issue`/`home` | `t_go_codeo_verbose_env_streams`, `t_verbose_streams_everything_live`, `t_issue_verbose_flag_sets_codeo_verbose_and_is_not_forwarded`; `grep CODEO_VERBOSE` over `codeo-serve.sh` finds nothing |
| A slow uncached build keeps showing live activity and elapsed time; #523 TTY, `NO_COLOR` and SIGINT rules hold | not met — in `NO_COLOR` on a TTY the frame is 76 columns once elapsed is 100 s or more, and `prog_spin_stop` clears 72, so a stray `)` is left (F3); otherwise met | `t_go_tty_quiet_spinner_shows_live_activity`, `t_spinner_no_color_frame_has_fixed_width`, `t_go_term_stops_spinner_and_removes_label_file`; `codeo:270` (`%72s`) against the frame width |
| `containers.sh --check`, `shellcheck.sh`, `mac-check.sh` and `tests/run.sh` pass | met | the commands above, this pass |

#### Documentation

`.devcontainer/README.md`, `docs/quickstart.md`, `docs/troubleshooting.md` (pure append) and `changelog.d/556.md` are present and carry no issue number in page text. Two statements are untrue: the README and troubleshooting say the captured output is printed "before the error", which holds for `codeo go` only (a standalone `codeo issue`/`home` prints the error first and the log after, under `codeo-container: output of the failed run:`) (F4); and "`--verbose` covers this machine only" reads as if a host service on this machine honours it, when any container a service starts ignores it (F1).

#### Review

Independent review (Claude, opus): Critical none; Important 3, Minor 5; its own assessment "with fixes". Findings, classified:

- **F1 (blocking, `/codeo:implement`'s — documentation) —** `codeo go --verbose` does not stream raw output when the container is started by the host service, a single-host service on this machine included: `codeo-serve.sh` sets only PATH, DOCKER_HOST and DOCKER_CONFIG and the request carries no verbosity. The plan (Q4, user-answered) kept the ssh protocol and the service unchanged, so the code does what the plan says; the untrue part is the wording. Fix: say in the README "Quiet output" paragraph, the `--verbose` / `CODEO_VERBOSE` entries of the help and `codeo.1`, and the troubleshooting section that a container started through a host service (a pool host, or a single-host service on this machine) keeps the service's own default and its failure output comes back through ssh; `--verbose` applies to the local fallback and to standalone `issue`/`home`. Forwarding verbosity through the protocol is a separate piece of work, to file with `/codeo:issue`, not part of this fix.
- **F2 (blocking, `/codeo:implement`'s) —** the allow-list awk in `cap_notices` and `go_notices` matches `warning:` / `WARNING` anywhere in a line, so raw BuildKit step output (`#9 4.123 warning: …`, a pip `WARNING: Running pip as the 'root' user`) is printed on a successful build; reproduced here. Fix: skip lines that start `#<n> ` (BuildKit plain progress) in both filters, which are documented to be kept in step, and add a test with a `#N … warning:` line in each.
- **F3 (blocking, `/codeo:implement`'s) —** NO_COLOR TTY spinner: the padded frame is 76 columns at 100 s or more elapsed and `prog_spin_stop` clears 72, leaving a `)` on the following ✓ line, in the fixed-width fix this branch added (`t_spinner_no_color_frame_has_fixed_width` does not use an elapsed of 100 s or more). Fix: clear at least the frame's width (or cap the frame), and extend the test to elapsed ≥ 100 s.
- **F4 (blocking, `/codeo:implement`'s — documentation) —** reword "printed before the error" for standalone `codeo issue`/`home` as above, in the README and `docs/troubleshooting.md`.
- **F5 (non-blocking, `/codeo:plan`'s, for `/codeo:triage`) —** a standalone `codeo issue`/`codeo home` shows no sign of life during a slow uncached build (no spinner or elapsed time outside `go`). AC5 names the progress line, which only `go` has; the plan chose to quiet standalone stderr (Q3).
- **F6 (non-blocking, `/codeo:implement`'s) —** `go_capture_loop` relies on `read -t 1` keeping partial input when it times out; bash 4.3 may discard it. Not testable here (bash 5.3 only).
- **F7 (non-blocking, `/codeo:implement`'s) —** cosmetic: an empty line after an answered prompt in the verbose fallback; ANSI fragments like `[0m` remain in the spinner label after control characters are stripped.
- **F8 (non-blocking, `/codeo:plan`'s) —** `tests/codeo-help.test.sh` is outside the plan's footprint; the help change had to edit it. Add it to the footprint at the next plan round.

The implementer's deferred minors in `implement.md` are carried as non-blocking.

No issue was filed by this pass. Routing: the code needs four fixes (F1–F4) and the plan is otherwise sound.

**Verdict: back to `/codeo:implement`.**

## Log
- 2026-12-22 — qc round 1: back to implement, F1-F4 blocking · cost: codeo 1.6.0 · 14m · opus-5-5 289k in + 4.1M cached / 28k out · sonnet-5-5 196k in + 660k cached / 6k out · time: model 6m14s · tools 7m49s · network 0m01s · engineer 0m00s · idle 0m00s · wall 14m04s · on macos-arm64
