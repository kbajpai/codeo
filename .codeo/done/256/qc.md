# Issue #256 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/256 |
| Branch | `fix/256-close-239-243-code-test` |
| Updated | 2026-12-01 |

## Where this stands

Round 2 graded: the build and the full suite pass, all five criteria are met, and F1 is fixed; nothing blocks. Clear, forward to `/codeo:close`.

## Questions

None.

## Notes

- F2-F4 are non-blocking and recorded for the engineer; none sends the change back on its own.
- No issue was filed for the pre-existing stale-`rc` sites in `hook` (F1's second half): `/codeo:issue` is not called here. Promised as later work: the `hook` helper in `tests/live-signal.test.sh` sets `rc`, `out` and `err` in a subshell at eleven call sites, and their `exit`, `stdout` and `stderr` assertions read an earlier case's values (file this with `/codeo:issue` if F1 is resolved by narrowing the changelog).

## Outcome

### Round 1 — 2026-12-01

Graded base: f8d43bca4877d6a247bd33301b6171c367d140ac
(`sync-main: the branch already contains origin/main`, so no `Behind:` line.)

**Scope.** `overlap.sh 256` printed nothing, exit 0. `overlap.sh --outside 256` printed nothing, exit 0 (no file outside the footprint). `scope.sh origin/main HEAD` printed `suite.shell=true` (needed for unclassified paths: `.codeo/256/*`, `README.md`, `changelog.d/256.md`, `templates/containers/.devcontainer/codeo-host.sh`), exit 0; no `deploy=` line, and no shared environment is configured, so step 9 does not apply.

**Build.** The `shell` suite's `build` is `true`; exit 0.

**Suite.** `bash tests/run.sh` (the whole `shell` test command, not a narrow run): `all cases passed`, `run-exit=0`, no `FAIL` line. `cmp .devcontainer/codeo-host.sh templates/containers/.devcontainer/codeo-host.sh` printed nothing and exit 0 (identical).

**Criteria**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Mirrored fixture shows `lan_ip` without the note; NAT shows it | met | `tests/host.test.sh` `t_wsl2_mirrored_networking_drops_the_vm_note_from_the_address` (mirrored → `lan_ip=172.20.0.5`, `host_memory` keeps its note; nat, failing and absent `wslinfo` → note kept); passes in the full run |
| 2 | `bash tests/run.sh` passes, including template-equals-own-copy | met | the full run above, `all cases passed`, exit 0; `cmp` identical |
| 3 | Late `/codeo:meta` text has an empty line between heading and `Captured after creation`, asserted by a test | met | `scripts/meta.sh:84`; `tests/meta.test.sh` `late_record_says_captured_after_creation` asserts line 2 empty, line 3 the late line, line 4 empty |
| 4 | Making the `:333` case exit non-zero fails that test | met | mutation run in a scratch worktree (removed afterwards): `FORCE_EXIT=3` on the `live_signal_with_web_a_login_variable_and_a_failing_user_endpoint` case printed `FAIL: … — exit: want [0] got [3]`, `1 failure(s)`, exit 1. The reviewer's own mutation (exit 7 at `:337`) gave `exit: want [0] got [7]` |
| 5 | `tests/install.test.sh` has a case for two `superpowers@*` entries, first disabled | met | `tests/install.test.sh:550` `t_two_superpowers_entries_first_disabled_enables_the_first`, listed at `:1723`, untouched by this branch; expects `plugin enable superpowers@a --scope user` |

**Documentation.** The three READMEs (`README.md`, `.devcontainer/README.md`, `.sbx/README.md`) are the pages that describe `lan_ip` and the host record; each now says what the code does, and "(not checked)" is gone. A grep for `mirrored`, `WSL2 VM` and `Captured after creation` finds no other current page: the remaining hits are earlier plans and `docs/dev-environment-sbx-evaluation.md`, which does not describe this behaviour. No page describes the late-record layout of `/codeo:meta`. The plan's claim that only the three READMEs move holds. `changelog.d/256.md` is the one page that overstates (F1).

**Independent review** (opus, `QC review:`; given the acceptance criteria and the diff only). Its verdict in plain text: ready to merge with fixes; Critical none; Important one; Minor three. It confirmed criteria 1, 3, 4 and 5, the edge cases (`mirrored\r` and trailing spaces count as mirrored; an error on stdout with exit 0 keeps the note), and that the two `codeo-host.sh` copies are identical.

**Findings**

- **F1 — blocking, `/codeo:implement`'s.** `changelog.d/256.md:7` says "The live-signal tests read the exit of the case a live-signal assertion sits in, so a failing case is no longer passed over." That is true for the four `run_settings` sites only. The `hook` helper (`tests/live-signal.test.sh:96-101`) sets `rc`, `out` and `err` inside `( … )` the same way, and the assertions after it read an earlier case's values. My check found eleven such sites (a `hook beat … )` followed within two lines by `assert_eq "exit"`): lines 383, 401, 415, 425, 445, 458, 480, 497, 510, 518 and 550; the reviewer named six and proved one by mutation (`hook_takes_the_lock_in_a_web_session_when_none_exists` exiting 9 with output on both streams still passed its `exit`, `stdout` and `stderr` assertions). `plan.md` Notes said the stale `rc` is fixed "at every site", but it listed the four `run_settings` lines; the plan's own scope is the cause of the gap, and the code does what the plan says. What must change: make the changelog line say only what is true (the four `run_settings` cases), or extend the same fix to `hook`. Either clears the finding; the second is the larger change and was not asked for by any criterion. Cause: a changelog sentence written wider than the fix.
- **F2 — non-blocking, `/codeo:implement`'s.** `tests/live-signal.test.sh:310-311`: the `rc` file is never reset, so a subshell that dies before `run_settings` writes it leaves the previous case's code. (Parked at implement as a minor.)
- **F3 — non-blocking, `/codeo:implement`'s.** `tests/host.test.sh:94`: the `wslinfo` stub ignores its arguments, so calling plain `wslinfo` or a wrong flag would still pass. A `wslinfo) [[ $1 == --networking-mode ]] && …` branch would pin the flag.
- **F4 — non-blocking, `/codeo:implement`'s.** No regression test for `mirrored\r` or trailing whitespace; the behaviour is correct.

Also parked at implement and left alone, non-blocking: the two `[[ $after == yes ]] &&` lines in `scripts/meta.sh`; the READMEs say `wslinfo` "prints `mirrored`" without the exit-0 condition.

**Not run here:** a real WSL2 machine. The `wslinfo` read is stub-tested only (plan Q2); `/codeo:close` states that in the pull request.

No issue was filed in this pass.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-01

Graded base: f8d43bca4877d6a247bd33301b6171c367d140ac
(`sync-main: the branch already contains origin/main`, so no `Behind:` line.) Graded tree: `d92543f`; the change since round 1's tree is `changelog.d/256.md` (706a4af) and the dossiers.

**Scope.** `overlap.sh 256` and `overlap.sh --outside 256` printed nothing, exit 0. `scope.sh origin/main HEAD` printed `suite.shell=true`, exit 0; no `deploy=` line, no shared environment configured, so step 9 does not apply.

**Build.** The `shell` suite's `build` is `true`; exit 0.

**Suite.** `bash tests/run.sh` (whole): `all cases passed`, `run-exit=0`, no `FAIL` line. `cmp` of the two `codeo-host.sh` copies: identical.

**Criteria**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Mirrored fixture shows `lan_ip` without the note; NAT shows it | met | `tests/host.test.sh` `t_wsl2_mirrored_networking_drops_the_vm_note_from_the_address`; passes in the full run. The reviewer removed `\|\| wsl_mirrored` from `fact_lan` in a worktree and that case failed (`missing line: lan_ip=172.20.0.5`), as did the template-equals-own-copy case |
| 2 | `bash tests/run.sh` passes, including template-equals-own-copy | met | the full run above, exit 0; `cmp` identical |
| 3 | Late `/codeo:meta` text has an empty line under the heading, asserted by a test | met | `scripts/meta.sh:84`; `tests/meta.test.sh` `late_record_says_captured_after_creation`; the reviewer deleted the `echo` line and the case failed three ways |
| 4 | Making the `:333` case exit non-zero fails that test | met | this round's mutation in a scratch worktree (removed): `FORCE_EXIT=3` printed `FAIL: live_signal_with_web_a_login_variable_and_a_failing_user_endpoint — exit: want [0] got [3]`, `1 failure(s)`, exit 1; the reviewer's own mutation gave `exit: want [0] got [1]` |
| 5 | `tests/install.test.sh` has a case for two `superpowers@*` entries, first disabled | met | `tests/install.test.sh:550`, listed at `:1723`, untouched by this branch |

**Documentation.** The three READMEs say what the code does. `changelog.d/256.md` now claims only the four `run_settings` cases, which matches the four call sites (`tests/live-signal.test.sh` 318, 327, 337, 368); the reviewer found all three bullets true. No other current page describes the changed behaviour.

**Independent review** (opus, `QC review:`; criteria and diff only). Its verdict in plain text: ready to merge; Critical none; Important none; Minor three.

**Findings**

- F1 (blocking in round 1) — fixed by 706a4af: the changelog line no longer claims the `hook` call sites.
- F2 — non-blocking, `/codeo:implement`'s: `tests/live-signal.test.sh:305-312` — the `rc` file is never reset (reviewer: unreachable with a valid settings file). Carried from round 1.
- F3 — non-blocking, `/codeo:implement`'s: the `wslinfo` stub in `tests/host.test.sh:94` ignores its arguments. Carried from round 1.
- F4 — non-blocking, `/codeo:implement`'s: no test for `mirrored\r`. Carried from round 1.
- F5 — non-blocking, `/codeo:implement`'s: `README.md:304`, `.devcontainer/README.md:230` and `.sbx/README.md:171` say `wslinfo` "prints `mirrored`" without the exit-0 condition the code also requires; a `wslinfo` that exits non-zero while printing `mirrored` is not a realistic output. The changelog states the condition.
- F6 — non-blocking, `/codeo:implement`'s: the same three sentences say the mirrored address "reads plain", though a tunnel or `hostname -I` note can still follow it; "without the `(WSL2 VM, …)` note" would be exact.

Promised later work, no issue number (file with `/codeo:issue` in the checkout the role check allows): the `hook` helper in `tests/live-signal.test.sh` sets `rc`, `out` and `err` in a subshell at eleven call sites (lines 383, 401, 415, 425, 445, 458, 480, 497, 510, 518, 550), so their `exit`, `stdout` and `stderr` assertions read an earlier case's values.

**Not run here:** a real WSL2 machine. The `wslinfo` read is stub-tested only (plan Q2); `/codeo:close` states that in the pull request.

No shared environment, so nothing to release. No issue was filed in this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-01 — round 1: build ok, full suite passes, criteria 1-5 met, one blocking finding (F1), routed back to implement · cost: codeo 1.0.14 · 6m · opus-5-5 195k in + 3.2M cached / 16k out · sonnet-5-5 114k in + 575k cached / 2k out
- 2026-12-01 — round 2: build ok, full suite passes, criteria 1-5 met, F1 fixed, no blocking finding; clear · cost: codeo 1.0.14 · 5m · opus-5-5 244k in + 1.6M cached / 11k out · sonnet-5-5 24k in + 533k cached / 589 out
