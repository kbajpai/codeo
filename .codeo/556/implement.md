# Issue #556 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/556 |
| Branch | `feat/556-keep-codeo-progress-output-quiet` |
| Updated | 2026-12-22 |

## Where this stands

Round 4 answers `qc.md` round 3 (H1, H2, fixed in `bc88920`; H3 taken with it). The suite's build passes. Nothing is open. Next is `/codeo:qc`.

## Questions

### Q1 — Overlap with #555: `templates/containers.manifest`

**Why it matters:** #555 (`fix/555-only-require-unlocked-macos-login`, assignee kbajpai, step qc) lists `templates/containers.manifest` in its footprint, and so does this branch (it is rendered by `scripts/containers.sh --stamp` and `--force` whenever a template changes). `overlap.sh 556` prints `555	glob:templates/containers.manifest`, which counts as raised only when a question names `#555` and that token. The manifest cannot merge by hand: whichever branch lands second must rebase on the other and re-run `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `--force` and `--check`, as already agreed in `plan.md` Q6 and Q9 for the launcher, the man page and the other shared paths.
**Options:** proceed and coordinate (recommended, as Q6 and Q9) · sequence after #555 · re-scope.

**Answer:**
Proceed and coordinate, as Q6 and Q9 ("Go with your picks").
(Answered in the conversation, 2026-12-22; recorded here.)


## Notes

- Base: the branch already contained `origin/main` at the start of the round (`sync-main.sh`); no merge. `overlap.sh 556` printed nothing.
- No shared environment is configured: no lease, no deploy, no `Deployed revision:`.

## Outcome

**Built** (8 task commits, 4 fix commits, one gate-fix commit; subagent model `sonnet` throughout):

- Task 1 (`ba7e9e1`): `--verbose` on `codeo go`, `issue` and `home`; `verbose_on`; `CODEO_VERBOSE` (any value but empty or `0`) exported by the flag; help text and `codeo.1`; `tests/codeo-help.test.sh` and the fixture whitelist.
- Task 2 (`80f175a`): `codeo-container.sh` captures the stderr of its image/export `docker build`, both clones, `docker run -d` and the start exec into a temp log (through `redact_stream`); success shows only the allow-list (`cap_notices`), failure prints the log whole up to 60 lines, else the last 40 plus the kept path; one `EXIT` handler (`cap_exit`), which keeps a long log after a non-zero exit including TERM.
- Task 3 (`b40e9f6`, fix `a3f64ba`): spinner label from `prog_label_file`, `prog_spin_start <label> [<offset>]`, `redact_line`; NO_COLOR frames keep one width.
- Task 4 (`08a113a`, fixes `8b013d4`, `a7c702d`): `go_start_container` captures the `home-launch.sh` stream and the local fallback (`go_capture_loop`, `go_capture_tail`, `go_notices`, prompt guard), step 7 uses `prog_step_start`, notices print beneath the step line; the fallback child runs with `CODEO_VERBOSE=1` for the child only so the spinner sees the build lines.
- Task 5 (`6ab5b46`): `.devcontainer/README.md`, `docs/quickstart.md`, `docs/troubleshooting.md` (pure append), `changelog.d/556.md`.
- Task 6 and gate fix (`61a4555`): `CODEO_VERBOSE` added to `codeo-container.sh`'s own help; early-exiting readers in new tests rewritten for `pipefail-safe`.

**Documentation pages changed:** `.devcontainer/README.md`, `docs/quickstart.md`, `docs/troubleshooting.md`; launcher help and `codeo.1`; `changelog.d/556.md`.

**Build result:** the configured suite's build (`true`) exits 0. For the record, the whole gate also passed at HEAD `a7c702d`: `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh` and `bash tests/run.sh` all exit 0. `/codeo:qc` grades the suites and criteria.

**Deviations from the plan, and why:**
- `codeo-container.sh`'s `cap_exit` uses only bash and `sed` (a test PATH lacks `wc`), and prints no header and removes the log when the log is empty on a non-zero exit, so existing one-line-stderr assertions hold.
- Two `tests/host-launch.test.sh` assertions moved to `CODEO_VERBOSE=1`; three `go` tests that pinned raw streaming now run `--verbose`.
- `tests/codeo-help.test.sh` and the issue usage line in `tests/codeo-command.test.sh` changed (the help pins each command's ENVIRONMENT set).
- Final review changed one design point: the fallback child runs verbose so there is one capture layer under `go` (the plan's Task 4 left it quiet, which stacked two layers and hid the build lines from the spinner).
- The new pty test `t_go_tty_fallback_spinner_shows_the_build_line` also passes without that change; the real change is pinned by the child-sees-`CODEO_VERBOSE=1` assertion.
- The TERM/SIGINT cleanup tests send TERM (same handler); a background job cannot receive SIGINT.

**Deferred minors** (none blocks merge; for `/codeo:qc` and `/codeo:triage`):
- spinner: `IFS= read -r cur <"$pf"` can print "No such file" if the file is removed between the `-r` test and the redirect; `${2:-0}` offset not validated and `prog_label_file` must be set before `prog_spin_start` (no comment says so); byte-based truncation in a C locale, tabs glue words, `redact_line` stricter than `redact_stream`.
- `go_capture_loop` appends one empty line to the capture file at EOF after a printed prompt with no newline; label read can race the truncating `printf`; a loose first grep alternative in `t_go_tty_quiet_spinner_shows_live_activity`; a fixed `sleep 3` in the prompt test.
- docs: README l.402 "as it always has" has history wording; the quickstart sample `TODO` text is a placeholder.
- `go_notices` and `cap_notices` are the same awk program in two files ("keep in step" comments); a drift risk.

### Round 2 — 2026-12-22
(send-back from qc.md round 1)

`sync-main.sh`: the branch already contained `origin/main`. `overlap.sh 556` printed `555	glob:templates/containers.manifest`, raised as Q1 and answered *proceed and coordinate*: whichever branch lands second merges the other and re-runs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `--force` and `--check`.

**Fixed** (one commit, `684382c`; sonnet implementer, scoped review by a sonnet reviewer: all four addressed, no new breakage):

- F1 (documentation): `--verbose` and `CODEO_VERBOSE` say they apply to the local `codeo issue` that `codeo go` falls back to and to standalone `codeo issue` and `codeo home`; a container started through a host service (a pool host, or a single-host service on this machine) keeps the service's own default, and its failure output returns through ssh into the capture. Changed in the launcher help (three option lines and the `CODEO_VERBOSE` entries), `codeo.1`, the `codeo-container.sh` help, `.devcontainer/README.md`, `docs/quickstart.md` and the `docs/troubleshooting.md` section. Forwarding verbosity through the service is not part of this fix.
- F2: the notice allow-list in `cap_notices` and `go_notices` skips lines that start `#<n> ` (BuildKit progress), so `#9 4.1 warning: …` and pip `WARNING:` lines no longer print on success. Tests `t_quiet_success_hides_buildkit_warning_lines` and `t_go_quiet_hides_buildkit_warning_lines`, both RED first.
- F3: the NO_COLOR spinner's padding and `prog_spin_stop`'s erase share one width (78 columns, the widest frame with a 5-digit elapsed count). Test `t_spinner_no_color_frame_fits_what_stop_erases`, RED first (`stop erases 72 columns but a frame is 78 wide`).
- F4 (documentation): the README and troubleshooting section say `codeo go` prints the capture before its `codeo: go:` line, and a standalone `codeo issue` or `codeo home` prints the error first and the captured output after it under `codeo-container: output of the failed run:`.

**Documentation pages changed:** `.devcontainer/README.md`, `docs/quickstart.md`, `docs/troubleshooting.md`; launcher help and `codeo.1`.

**Build result:** the configured suite's build (`true`) exits 0. The implementer also ran the affected suites (host-launch, codeo-command-go-done-serve, codeo-command, codeo-help, manpage, script-help, man-embed, pipefail-safe, shellcheck) and `containers.sh --check`, all passing; `/codeo:qc` grades the full gate.

**Deviations:** none from the plan. F5 (no sign of life for a standalone `codeo issue`/`codeo home`) and F6–F8 are recorded non-blocking in `qc.md` and not addressed here; the deferred minors of round 1 stand.

### Round 3 — 2026-12-22
(send-back from qc.md round 2)

`sync-main.sh`: the branch already contained `origin/main`; `overlap.sh 556` printed nothing.

**Fixed** (one commit, `5504bdd`; sonnet implementer, scoped review by a sonnet reviewer: all three addressed, no new breakage):

- G1: in `codeo-container.sh`, `cap_exit` prints `codeo-container: the full output is kept in <path>` right after the `codeo-container: output of the failed run:` header and before the last-40-lines tail, so a failing run's last line is Docker's own error; and when the failure came from `die`, `cap_exit` prints that message again as the last line after a dump (`die` records it in `cap_die_msg`). `codeo-serve.sh`, which takes its reason from the last line of the log, now reports the cause instead of a temp path, with no change to it. Test `t_quiet_failure_ends_with_the_reason`, RED first.
- G2: `cap_notices` and `go_notices` also show lines starting `plugins: `, except plugins.sh's three success lines (`plugins: installed …`, `plugins: superpowers, codeo …`); the two awk programs stay identical. Chosen as an exclusion list so a new plugins.sh failure message is never hidden. Tests `t_quiet_success_shows_plugins_failure_lines_only` and `t_go_quiet_shows_plugins_failure_lines_only`, RED first.
- G4 (documentation): the `docs/troubleshooting.md` symptom says a standalone start shows only `codeo-container`'s own lines and the container ID; its cause and fix also name the `plugins:` lines and the line order.

**Documentation pages changed:** `docs/troubleshooting.md` (this branch's own section only).

**Build result:** the configured suite's build (`true`) exits 0. The implementer also ran host-launch, codeo-command-go-done-serve, codeo-command, codeo-help, manpage, script-help, man-embed, pipefail-safe, shellcheck and serve, and `containers.sh --check`, all passing; `/codeo:qc` grades the full gate.

**Deviations:** none from the plan. Not verified against a real Docker/BuildKit run or a real ssh service path; only stubs ran. G3 and G5–G8 stay recorded non-blocking in `qc.md`.

### Round 4 — 2026-12-22
(send-back from qc.md round 3)

`sync-main.sh`: the branch already contained `origin/main`; `overlap.sh 556` printed nothing.

**Fixed** (one commit, `bc88920`; sonnet implementer; I read the whole diff, and the independent review is `/codeo:qc`'s):

- H1: `go_capture_loop` in the launcher calls a new `go_prompt_context` when it detects a `[y/N] ` prompt, which prints on stderr the captured lines from the last `Issue #<N> already has containers on record:` line to the end (the rows and the `A row on another host…` line), before the prompt. Nothing is printed when no such line exists, and nothing under `--verbose`, which printed each line as it came. Tests in `tests/codeo-command-go-done-serve.test.sh`: the list reaches the terminal before the prompt and an unrelated captured `#6 CACHED` line does not (RED first: the header was missing from the pty output), and under `CODEO_VERBOSE=1` the list appears once.
- H2 (documentation): the README's "Quiet output" paragraph states both orders for a long failure log: `codeo-container` prints the kept-path line before the last 40 lines, `go` prints the 40 lines and then `codeo: go: the full output is kept in <path>`.
- H3 (taken with H2): the README list of what still shows and this branch's changelog fragment name the `plugins:` failure messages.

**Documentation pages changed:** `.devcontainer/README.md` ("Quiet output" paragraph); `changelog.d/556.md`.

**Build result:** the configured suite's build (`true`) exits 0. The implementer also ran `codeo-command-go-done-serve`, `host-launch`, `codeo-command`, `codeo-help`, `manpage`, `script-help`, `man-embed`, `pipefail-safe`, `shellcheck`, the docs, readme, quickstart, changelog and env-docs tests, and `containers.sh --check`, all passing; `/codeo:qc` grades the full gate.

**Deviations:** none from the plan. No separate scoped review ran this round (the change is one launcher helper plus two documentation lines). The new pty tests reuse the helper's fixed 3 s sleep before typing the answer; their assertions run after the process exits. The verbose-once test also passes before the fix, because it guards against double printing. H4 and H5 and the earlier non-blocking findings stay recorded in `qc.md`.

## Log
- 2026-12-22 — implemented: docs/plans/2026-12-22-quiet-progress-output-556.md, 6 tasks · cost: codeo 1.6.0 · 99m · sonnet-5-5 1.3M in + 36.8M cached / 203k out · time: model 92m23s · tools 7m02s · network 0m03s · engineer 0m00s · idle 0m00s · wall 99m28s · on macos-arm64
- 2026-12-22 — implemented round 2 (send-back from qc.md round 1): F1-F4 · cost: codeo 1.6.0 · 113m · sonnet-5-5 423k in + 5.3M cached / 32k out · time: model 10m51s · tools 0m06s · network 0m08s · engineer 102m00s · idle 0m00s · wall 113m05s · on macos-arm64
- 2026-12-22 — implemented round 3 (send-back from qc.md round 2): G1, G2, G4 · cost: codeo 1.6.0 · 10m · sonnet-5-5 439k in + 3.7M cached / 23k out · time: model 10m35s · tools 0m03s · network 0m01s · engineer 0m00s · idle 0m00s · wall 10m39s · on macos-arm64
- 2026-12-22 — implemented round 4 (send-back from qc.md round 3): H1, H2, H3 · cost: codeo 1.6.0 · 7m · sonnet-5-5 91k in + 1.7M cached / 12k out · time: model 6m34s · tools 0m05s · network 0m01s · engineer 0m00s · idle 0m00s · wall 6m40s · on macos-arm64
