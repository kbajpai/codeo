# Issue #427 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/427 |
| Branch | `fix/427-fix-red-macos-ci-job` |
| Owner | kbajpai |
| Updated | 2026-12-15 |

## Where this stands

Round 2 is clear: the cleanup assertions round 1 sent back now bite, the full suite passed and the `macos` job is green on the graded head. Five non-blocking findings (F7-F11) go forward.

## Questions

None.

## Notes

- Beside #405 (plan Q5, Q6): both edit `tests/cmd-mode.test.sh`; whichever merges second rebases.
- `overlap.sh 427` and `overlap.sh --outside 427` printed nothing, exit 0. `overlay.sh qc invariants-extra` and `qc wiki-rules` exit 3 (no further rules). No `$INVARIANTS`, no `$ENV_RESOURCE`, no `wiki` module.

## Outcome

### Round 1 — 2026-12-15

Graded base: 421fced6884f05610757a413ff5620ee15bf8a5c

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). Graded head `8baa167`.

`scope.sh origin/main HEAD`:

```
scope: suite shell needed for unclassified paths:
  .codeo/427/implement.md … CONTRIBUTING.md, changelog.d/427.md
suite.shell=true
```

**Build.** The shell suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the suite's whole `test`; the diff alters `tests/run.sh` itself, so no narrow run): one file failed, `wiki-fingerprint.test.sh`, `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`, `suite exit=1`. The file is not in the diff (`git diff --stat origin/main...HEAD -- tests/wiki-fingerprint.test.sh` empty), the case is a wall-clock bound, and the review agent was running tests in the same checkout during the run. `bash tests/run.sh wiki-fingerprint` alone then ended `all cases passed`. The same case failed once and passed on re-run in `/codeo:implement`, so it is a load-sensitive timing case, not caused by this change.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `macos` job green on `main` for a push that changes nothing else | PR #435 `macos` job green on head `8baa167` (run 49424492642, 679 s) and on earlier runs 49413709298 (341 s) and 49422540738 (662 s); a push to `main` cannot be shown before merge | met in substance — the `main` run is for `/codeo:close` to note |
| 2 | `serve-portable` and `cmd-mode` pass on the macOS runner or leave the list with the reason | both stay in `patterns=` in `tests/mac-check.sh` and pass on the runner (169 s and 47 s); but `cmd-mode`'s cleanup checks cannot fail (F1) | met, with F1 against the strength of that pass |
| 3 | Wall time recorded and comfortably below the timeout | `CONTRIBUTING.md:71`; 341 s to 679 s against `timeout-minutes: 30` and a 900 s bar | met (the range in the doc is stale, F2) |
| 4 | No GNU-only tool or flag in a case that stays | `tests/gnu-free.test.sh` scan passes; reviewer's grep of every listed test and what they source found only `intake.test.sh:851`, a `date -d` with an echo fallback (F4) | met |

#### Review

Independent review by an opus reviewer (no agy cue). Verdict: ready to merge with fixes.

**F1 — blocking, `/codeo:implement`'s.** `tests/cmd-mode.test.sh:148-155` makes the `mktemp` stub `unset TMPDIR`, so `codeo-container.sh` now makes its export directory under `cm_mkroot` (`/tmp` or the Mac default), not `$cm_dir/tmp`. The five cleanup assertions at lines 1318, 1335, 1425, 1434 and 1446 still run `ls -A "$cm_dir/tmp"`, so they can never fail (cases `remote_build_exports_then_builds_from_the_export`, `failed_export_builds_from_the_remote_with_the_ref_label_only`, `an_interrupted_build_leaves_no_export_directory`, `a_failed_final_build_keeps_its_status_and_cleans_up`, `an_export_without_a_dockerfile_builds_from_the_remote`). Cause confirmed by reading the code: the stub (line 149-150), the probe of `cm_mkroot` (lines 153-156) and the assertions (the five lines above). The reviewer mutated `cleanup_export()` in `.devcontainer/codeo-container.sh` (the `rm -rf` removed): at base `421fced` six checks failed; at `8baa167` `bash tests/cmd-mode.test.sh` printed `all cases passed` and left about 50 directories in `/tmp`. A regression in the EXIT/INT/TERM cleanup traps would pass CI everywhere, and leaked directories go to the real `/tmp`. The plan asked for the stub to reproduce macOS (Task 5) and did not say the cleanup checks must still bite, so this is the code doing what the plan said where the plan missed a consequence; it is routed to `/codeo:implement` because the fix stays inside the plan's footprint and task 5's goal (a test that really proves cleanup), with no change to the plan's design. The stub or the stub `docker` must record the export path, and the assertions must check that path is gone.

Non-blocking findings:

- **F2 — non-blocking, `/codeo:implement`'s.** `CONTRIBUTING.md:71` says "341 s to 662 s on two runs"; the head commit's own run took 679 s (suites 653 s). Update to include it, or say "for example".
- **F3 — non-blocking, `/codeo:implement`'s.** `CONTRIBUTING.md:31` says the run "ends with" the timing block, but `tests/run.sh:149-181` prints the `=== FAIL` logs and `all cases passed` / `failed:` after it. Line 34 documents `--shard` and `--list` as taking `[pattern]` instead of `[pattern...]`.
- **F4 — non-blocking, `/codeo:implement`'s.** `tests/gnu-free.test.sh`'s `macos_tests=(cmd-mode serve serve-portable)` leaves out `intake`, `host`, `install`, `portable-time` and `gnu-free`, so criterion 4 is not self-enforcing for them; `tests/intake.test.sh:851` has a guarded `date -d` (pre-existing). Extend the scan to the whole macOS list and mark that line `# gnu-free: ok`. The scan also misses `sha256sum "$f"`, `sha256sum <f`, `sed -e … -i f` and `sed<TAB>-i` (these were already known deferred minors).
- **F5 — non-blocking, `/codeo:implement`'s.** `tests/run.sh:165-167`: the timing loop `while read …; do [[ -n "$name" ]] && echo …; done` returns 1 when its last body has an empty `name`, which may abort under `set -e` on bash 4.3 (unverified; bash 5 passes). `if [[ -n $name ]]; then …; fi` removes the doubt.
- **F6 — non-blocking, `/codeo:implement`'s.** The `cm_calls` rewrite (`tests/cmd-mode.test.sh:198`) turns any `<cm_mkroot>/tmp.X` into `TMPDIR`, so it cannot show that the export destination and the build context are the same directory (the old rule had the same blind spot). Recorded; it does not by itself send the change back.

⚠️ Cannot verify here: the `shasum` branch of `sha256_of`/`sha256_text` and BSD `mktemp`/`sed` behaviour on a real Mac (the runner image has a `sha256sum`); bash 4.3 behaviour (F5).

Pre-existing, left out: `intake-lease` takes 511 s and is the critical path of the macOS job; the job stays within both bars.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-15

Graded base: 421fced6884f05610757a413ff5620ee15bf8a5c

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). Graded head `2a3d1f8`. `overlap.sh 427` and `overlap.sh --outside 427` printed nothing, exit 0. `scope.sh origin/main HEAD` ended `suite.shell=true`.

**Build.** The shell suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the whole `test`; the diff alters `tests/run.sh` itself): `all cases passed`, exit 0. The `wiki-fingerprint` timing case that failed in round 1 passed.

**CI at the graded head.** Run 49432929708 on `2a3d1f8`: `macos` success in 670 s (job 152162608892: `files 12, workers 3, total file seconds 1844`, `mac-check: suites ok (638s)`), `containers`, `tests` and shards 1/6 to 6/6 all success.

**Round 1 findings.** F1 (blocking in round 1) — fixed by `7d2face`: the independent reviewer removed `rm -rf` from `cleanup_export()` in a scratch worktree and all four cases it ran failed; I ran the same mutation and all five cleanup cases failed (`remote_build_exports_then_builds_from_the_export`, `failed_export_builds_from_the_remote_with_the_ref_label_only`, `an_interrupted_build_leaves_no_export_directory` twice, `a_failed_final_build_keeps_its_status_and_cleans_up`, `an_export_without_a_dockerfile_builds_from_the_remote`). F2 and F3 fixed by `7342611` (`CONTRIBUTING.md` range 341 s to 679 s, timing sentence, `[pattern...]`). F5 fixed by `d863883`. F4 and F6 were left, with reasons, in `implement.md` round 2; they stay non-blocking (see F9 and F7 below).

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `macos` job green on `main` for a push that changes nothing else | PR #435 `macos` job green on head `2a3d1f8` (run 49432929708, 670 s) and on four earlier runs; a push to `main` cannot be shown before merge | met in substance — `/codeo:close` notes the first run on `main` |
| 2 | `serve-portable` and `cmd-mode` pass on the macOS runner or leave the list with the reason | both stay in `patterns=` in `tests/mac-check.sh` and pass in the run above (166 s and 44 s) | met |
| 3 | Wall time recorded and comfortably below the timeout | `CONTRIBUTING.md` macOS paragraph: 341 s to 679 s over three runs, 670 s at the head, against `timeout-minutes: 30` and a 900 s bar | met |
| 4 | No GNU-only tool or flag in a case that stays | `bash tests/gnu-free.test.sh` passes; the reviewer found no GNU-only use in the 12 selected files or the scripts they run (the only `date -d` is `tests/intake.test.sh:851`, with an echo fallback) | met today |

#### Review

Independent review by an opus reviewer (no agy cue). Verdict: ready to merge with fixes.

All findings are non-blocking. The change does what the plan says, the criteria hold, and a real cleanup regression is caught by the cleanup tests, so none of them stops the merge.

- **F7 — non-blocking, `/codeo:implement`'s.** `tests/cmd-mode.test.sh:152-156` with `:171-177`: `cm_export_gone`'s "no export directory was made" guard can never fire, because `cm_setup` probes `cm_mkroot` through the logging stub, so `mktemp-made` always holds the probe path. Confirmed by reading the stub and the probe. The reviewer set `export_dir=''` in `codeo-container.sh` and `a_failed_final_build_keeps_its_status_and_cleans_up` and `an_interrupted_build_leaves_no_export_directory` still passed. It does not let a cleanup regression through (nothing is made, so nothing is left); it only makes the helper's comment claim more than it checks. Truncating `mktemp-made` after the probe, or probing with the real `mktemp`, would restore it.
- **F8 — non-blocking, `/codeo:implement`'s.** `CONTRIBUTING.md:39` says `serve-portable.test.sh` uses `edit_in_place`, `sha256_of` and `sha256_text`, and `changelog.d/427.md:5` says it "no longer uses BSD-incompatible forms"; its only change is a `# gnu-free: ok` marker on a scan-list literal.
- **F9 — non-blocking, `/codeo:implement`'s.** `tests/gnu-free.test.sh:33`: `sha_pipe_re` flags only `sha256sum |` and `| sha256sum` and misses `sha256sum "$f" | cut` and `$(sha256sum <"$f")` (the reviewer appended one to `tests/serve.test.sh`; the scan stayed green); the scan skips `host`, `install`, `intake`, `portable-time` and the scripts they run, which are clean today. Same gap as round 1's F4.
- **F10 — non-blocking.** `tests/mac-check.sh:34-36`: the seconds printed by `suites ok` are the script's `SECONDS`, so they include the toolchain prints and the `/bin/bash -n` checks (a few seconds); `CONTRIBUTING.md`'s "suites" figures are that number.
- **F11 — non-blocking.** `tests/run.sh:157`: an empty `.secs` file would break the total; unreachable in practice (`date +%s` always writes a value).

⚠️ Cannot verify here: the `shasum` branch of the helpers and BSD `mktemp`/`sed` behaviour on a real Mac (the runner image has a `sha256sum`), and bash 4.3 behaviour of the `run.sh` timing loop.

Pre-existing, left out: `intake-lease` takes 497 s and is the critical path of the macOS job; the job stays within both bars.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-15 — round 1: back to /codeo:implement (F1 blocking; F2-F6 non-blocking) · cost: codeo 1.1.1 · 30m · opus-5-5 609k in + 3.8M cached / 26k out · sonnet-5-5 158k in + 1.1M cached / 5k out · time: model 27m06s · tools 2m38s · network 0m00s · engineer 0m00s · idle 0m00s · wall 29m44s · on linux-x86_64
- 2026-12-15 — round 2: clear, forward to /codeo:close (F7-F11 non-blocking) · cost: codeo 1.1.1 · 12m · opus-5-5 435k in + 4.8M cached / 26k out · sonnet-5-5 33k in + 1.7M cached / 4k out · time: model 11m46s · tools 0m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 11m58s · on linux-x86_64
