# Issue #308 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/308 |
| Branch | `feat/308-keep-host-tools-out-path` |
| Updated | 2026-12-08 |

## Where this stands

Round 1 is written and sent back to `/codeo:implement`: two blocking findings (the guard's regex misses common forms that `CONTRIBUTING.md` says it catches; the `tests/sandbox.test.sh` header still lists the wrong stubs) plus non-blocking polish. Q1 (the #290 overlap) is answered: proceed and coordinate. Nothing is open.

## Questions

### Q1 — #290 changes five of this branch's test files: proceed beside it, wait for it, or re-scope?

**Why it matters:** both branches edit the same files, so whichever merges second will have to resolve the conflict. `bash scripts/overlap.sh 308` printed, for #290 (`fix/290-close-authorization-audit-gaps-left`, assignee kbajpai, step `plan (working)`, waiting on `/codeo:implement`):

```
290	glob:tests/codeo-command.test.sh
290	glob:tests/codeo-help.test.sh
290	glob:tests/host-launch.test.sh
290	glob:tests/sandbox.test.sh
290	glob:tests/serve.test.sh
290	tests/codeo-command.test.sh
290	tests/codeo-help.test.sh
290	tests/host-launch.test.sh
290	tests/sandbox.test.sh
290	tests/serve.test.sh
```

#290's own dossier has already answered this pair as `beside #308` (its Q8 and Q10). Its branch has already changed `tests/codeo-command.test.sh` and `tests/serve.test.sh`. In those files this branch only touches a few PATH lines and the lines that source the fixture. None of these files is an exclusive resource.
**Options:**
- **Proceed and coordinate (my pick):** this branch goes to `/codeo:close` as it is. If #290 merges first, `/codeo:close` or `/codeo:implement` merges `main` back in and resolves the few PATH lines. If this branch merges first, #290 picks up the fixture and switches any new PATH line of its own to `$mirror`; `tests/system-path.test.sh` will tell it which lines.
- **Sequence after #290:** this branch waits until #290 merges, then merges `main` and is graded again.
- **Re-scope:** drop the five files from this change. This would leave criterion 1 unmet for four of the eight files.

**Answer:**
Proceed and coordinate (the engineer, in the session on 2026-12-08).

## Notes

- Later work, no issue yet: `tests/home-launch.test.sh` (four hung-host cases) and `tests/codeo-pool.test.sh` (`t_holder_gives_up_on_a_hung_host_with_exit_5`) fail with `N sleep process(es) left behind` on this machine, on the base commit too; the check counts every `sleep 1` / `sleep 59` in `ps -eo args=`, so another process's sleep trips it. To file with `/codeo:issue` or collect with `/codeo:triage`.
- Step 2: `sync-main.sh --abort-on-conflict` printed `sync-main: merged origin/main (1 commit(s))` and exited 0. It merged `47cb998` (#302), which changes no file this branch changes.
- Graded base, once grading runs: `47cb99866015852da008f6de30b8a6372bf188d5`.
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the four dossier files, `CONTRIBUTING.md`, `changelog.d/308.md`).
- `overlap.sh --outside 308` printed nothing and exited 0.
- No invariants file, no environment, no wiki module. The `invariants-extra` and `wiki-rules` overlays both exited 3: none.

## Outcome

### Round 1 — 2026-12-08

Graded base: 47cb99866015852da008f6de30b8a6372bf188d5
Behind: merged 1 commit(s) from origin/main before grading

**Scope.** `sync-main.sh --abort-on-conflict` merged `47cb998` (#302), no conflict. `overlap.sh 308` named #290 on `tests/codeo-command.test.sh`, `tests/codeo-help.test.sh`, `tests/host-launch.test.sh`, `tests/sandbox.test.sh` and `tests/serve.test.sh`: Q1, answered *proceed and coordinate*. `overlap.sh --outside 308`: nothing. `scope.sh origin/main HEAD`: `suite.shell=true`.

**Build.** Suite `shell`: build command `true`, exit 0.

**Suite `shell`** (`bash tests/run.sh`, whole): exit 1. `FAIL` lines, all of the one kind:
```
=== FAIL: codeo-pool.test.sh
FAIL t_holder_gives_up_on_a_hung_host_with_exit_5: 2 sleep process(es) left behind
=== FAIL: home-launch.test.sh
FAIL t_a_hung_docker_host_is_abandoned_and_the_next_host_starts: 2 sleep process(es) left behind
FAIL t_every_host_hung_exits_3: 1 sleep process(es) left behind
FAIL t_a_hung_host_in_ping_is_listed_not_waited_for: 2 sleep process(es) left behind
FAIL t_bounded_never_runs_the_callers_exit_trap: 2 sleep process(es) left behind
failed: codeo-pool.test.sh home-launch.test.sh
```
The same two files fail the same way on the unchanged base `f95d321` (a scratch worktree, this pass: `home-launch` four cases, `codeo-pool` one). Every other file passed, `tests/init.test.sh` included.

**With a real tool in `/usr/bin`.** A placeholder `sbx`, `docker` and `code` (each printing `HOST-TOOL-REACHED <name>` and exiting 1) were put in `/usr/bin` with `sudo` and removed afterwards (`ls` gave `No such file or directory` for all three). `bash tests/run.sh <name>` for `sandbox`, `codeo-help`, `completion`, `env-docs`, `manpage`, `quickstart`, `script-help`, `serve`, `host-launch`, `host.test`, `meta.test`, `codeo-command` and `system-path`: `ok`. `home-launch`: the four hung-host cases above, nothing else. No log contained `HOST-TOOL-REACHED`.

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Each of the eight files passes on a host with a real `sbx`, `docker` or `code` in `/usr/bin`, or is listed with the reason it cannot be affected | the placeholder run above; the three lookups carry a one-line reason each (`tests/host.test.sh:43`, `tests/meta.test.sh:258`, `tests/codeo-command.test.sh:47`) | met — all eight pass with the placeholders in place; `home-launch`'s four failures are the base's sleep-count failure, not a host tool (F8 asks for the reason to be written beside the `$PATH`-inheriting lines of `serve.test.sh`) |
| 2 | A PATH written as `"$dir/bin:/usr/bin"` in a test fails the guard | `tests/system-path.test.sh` case `a_system_directory_in_a_path_is_caught` (line 2 of its synthetic file), and my own run of `system_path_hits` on that line: flagged | met |
| 3 | The comments at `tests/sandbox.test.sh:44-45` and `:5-6` match the code | `tests/sandbox.test.sh:4-6` against `sb_setup` (`:69-119`) | not met — the header says the stubs are `sbx, sbx.exe, git, git.exe and code, and in some cases gh, ssh, uname or date`; `sb_setup` writes `gh`, `ssh`, `ssh.exe`, `cmd.exe` and `uname` in every case (`for n in sbx sbx.exe git git.exe code ssh ssh.exe cmd.exe`), and some cases add `docker` and `xcode-select`; the new comment at the mirror (`:44-45`) is accurate (F2) |
| 4 | `CONTRIBUTING.md`'s Tests section and the guard state the same rule | `CONTRIBUTING.md:39`, `tests/system-path.test.sh` header and `system_path_hits` | not met — both name the same six directories and the same words, but the guard's regex lets through forms the text says it fails: run on single lines, `(PATH=/usr/bin)`, `PATH="${PATH:-/usr/bin:/bin}"`, `PATH="$a:/usr/bin/"` and `PATH=(/usr/bin)` were all missed (F1) |
| 5 | `bash tests/run.sh` passes apart from failures already tracked (#307) | the whole-suite run above | not met as written, and not this change's: the two failing files are not #307 and fail identically on the base; non-blocking (F9) |

**Documentation.** `CONTRIBUTING.md`'s Tests section is the one page the plan named and the diff moved. Its guard sentence is untrue for the forms in F1, its "append the name before it calls `system_mirror`" is untrue for any one case (F5), and "the one exemption" is untrue (F3). No other page under `docs/` describes the test PATHs, and the plan said none moves: confirmed. No wiki module, no diagrams.

**Independent review** (reviewer model opus, given the criteria and the diff only): no Critical; two Important (F1, F2), six Minor (F3-F8). One of its examples was wrong and is not carried over: `PATH=/usr/bin:/bin; cmd` is flagged. The others in F1 were reproduced here.

**Findings.**
- **F1 — blocking, `/codeo:implement`'s.** `tests/system-path.test.sh` (`system_path_hits`, the regex at about line 33-40) requires the directory to be followed by `:`, `"`, `'`, a space or the end of the line and preceded by `=`, `:`, `"` or `'`. Missed: a directory ended by `)`, `}`, `;`, a tab or a `/` (`PATH="$a:/usr/bin/"`), one preceded by `-` or `(` (`${PATH:-/usr/bin:/bin}`, `PATH=(/usr/bin)`), plus the two-line form (a directory in a variable, then `PATH="$s:$sys"`), which a line scan cannot see. The plan specified a whole-element rule and the code does not implement it for these forms, so the code is wrong, not the plan. Fix: widen the terminators and prefixes (for example anything but a letter, digit, `_`, `.` or `-` after the directory), add a synthetic case for each form to `a_system_directory_in_a_path_is_caught`, and have `CONTRIBUTING.md` and the guard header say that a directory set in a variable on another line is outside the scan.
- **F2 — blocking, `/codeo:implement`'s.** The `tests/sandbox.test.sh:4-6` header lists the wrong stubs (criterion 3 above). Say: the stubs `sb_setup` writes (`sbx`, `sbx.exe`, `git`, `git.exe`, `code`, `gh`, `ssh`, `ssh.exe`, `cmd.exe`, `uname`) and any a case adds, plus the mirror.
- **F3 — non-blocking, `/codeo:implement`'s.** `tests/fixtures/system-mirror.sh:3` says it is "the one file that names the system directories" (`tests/release.test.sh:730`, `tests/sandbox.test.sh:115` and `tests/serve-sshd.test.sh:22` name them too), and `CONTRIBUTING.md` calls it "the one exemption" (the guard also skips itself). Reword both.
- **F4 — non-blocking, `/codeo:implement`'s.** `changelog.d/308.md:3` says the tests no longer find a real `sbx`, `docker` or `code` when they build a PATH; `tests/release.test.sh` and the `PATH="$stub:$PATH"` lines elsewhere still can. Narrow it to the files #308 names.
- **F5 — non-blocking, `/codeo:implement`'s.** `CONTRIBUTING.md:39` tells a case to append to `system_hidden` before calling `system_mirror`; every file builds its mirror once at file level (and `tests/fixtures/help-harness.sh` when sourced), so a single case cannot. Say a case builds its own mirror with the name appended.
- **F6 — non-blocking, `/codeo:plan`'s.** `tests/release.test.sh:727-739` builds its own mirror of `/usr/bin` and `/bin` without `gh` and the guard cannot see it (no `PATH` on the `for d in /usr/bin /bin` line). The plan chose to leave it (Q4); a recorded reason, or `system_hidden+=(gh)` and `system_mirror`, closes it.
- **F7 — non-blocking, `/codeo:implement`'s.** `tests/fixtures/help-harness.sh` builds the mirror when sourced, so `manpage`, `quickstart`, `script-help` and `env-docs` pay for one they never use; the reviewer timed 5.4 s under the parallel suite's load (not re-timed here). Building it in `h_setup` on first use would avoid it.
- **F8 — non-blocking, `/codeo:implement`'s.** `tests/serve.test.sh` keeps about 30 `PATH="$scratch/bin:$PATH"` lines; nothing in the file says why they cannot reach a host `sbx` or `code` (`codeo-serve.sh` never calls them, and `docker` is always stubbed). One comment near `req` and `inst` meets criterion 1's "listed with the reason".
- **F9 — non-blocking, pre-existing, out of scope.** The two sleep-count failures (the Notes line above).

**Routing.** F1 and F2 block; F3-F5 and F7-F8 ride along in the same round; F6 is the plan's and does not block. The round that follows re-runs the whole pass.

**Verdict: back to `/codeo:implement`.**


## Log

- 2026-12-08 — round 1 stopped at step 2: Q1 raised (#290 overlap) · cost: codeo 1.1.0 · 1m · opus-5-5 240k in + 534k cached / 3k out
- 2026-12-08 — round 1: back to implement (F1, F2 blocking) · cost: codeo 1.1.0 · 20m · opus-5-5 341k in + 2.1M cached / 21k out · sonnet-5-5 41k in + 2.7M cached / 12k out
