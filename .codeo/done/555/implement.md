# Issue #555 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/555 |
| Branch | `fix/555-only-require-unlocked-macos-login` |
| Updated | 2026-12-22 |

## Where this stands

Round 5 fixed QC round 4's F1 (a silent exit in the keychain ping) and re-stamped the managed files; every proof passes. Nothing is open. Next is `/codeo:qc`.

## Questions

None.

## Notes

- The plan's File Structure did not name `templates/containers.manifest`; `scripts/containers.sh --stamp` rewrote its two lines (version and sha) for `codeo` and `codeo.1`. #556's footprint names that file too (Q8 of `plan.md`).
- The review rounds were run by subagents on the configured subagent model; no task was escalated.

## Outcome

**Built**, six commits on top of the plan commit `36e1112`:

| Task | Commit | What |
|---|---|---|
| 1 | `310634c` | `cmd_done` no longer calls the keychain check (container and clone mode); two new cases, two `go` cases re-pointed. |
| 2 | `947275c` | `keychain_check` replaced by `keychain_locked`, `keychain_refuse`, `docker_reaches_keychain`, `go_starts_here`, `go_keychain_gate`; `cmd_go` resolves the kind once, picks the home, then gates before `home_sync_entry`. Test matrix and fixture changes (`DOCKER_CONFIG` passed through `cm_run`, a `ping` stub). |
| 3 | `6d7f7e2` | `go` and `done` help text, `codeo.1`, `tools/man-embed.sh`, re-stamp (`codeo` 174, `codeo.1` 80), re-render. |
| 4 | `94e25df`, `20a3ef7`, `9083ce4` | `.devcontainer/README.md` (section, flowchart, keychain section), `docs/setting-up.md`, `docs/troubleshooting.md` (one entry; the page's entry count is now 49), `changelog.d/555.md`. Two fix rounds: the README's order claim ("before any `git`, `gh`, `docker` … call") was wrong because `home_pick` and the ping run first; the `review-docs` entry count. |
| 5 | none | Proof only (below). |

**Documentation pages changed:** `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, the `go` and `done` help text, `codeo.1`, `changelog.d/555.md`.

**Build result.** The one configured suite (`shell`) has `build` = `true`, which exits 0. The full suite and the other checks belong to `/codeo:qc`; as a proof of done, before the hand-off: `bash tests/run.sh` exit 0, `bash tools/shellcheck.sh` 0, `bash tests/mac-check.sh` 0, `bash scripts/containers.sh --check` 0, `bash tools/man-embed.sh --check` 0.

**Deviations from the plan:** none in behaviour. The fix round for `docs/troubleshooting.md`'s entry count and the manifest change above were not named by the plan.

**Deferred minors** (none blocks the merge, per the final whole-branch review):
- The README keychain section names `CODEO_HOME_CLONE` for the `claude on this host` case; a home checkout as the current directory is clone mode too.
- No page states that `CODEO_HOME_CLONE` with `--sandbox` names `claude`, or the non-object and non-string `credsStore` cases.
- A locked keychain with `jq` missing stops with `codeo: go: home: jq is not installed`, which no page mentions.
- The flowchart omits the `ping` exit 1 (request refused) case; `go` then fails by itself at `container`.
- A `die` at the gate leaves the `[1/7] home` progress line neither done nor failed.
- The first commit's trailer reads `Claude Fable 5.2`, the later ones `Claude Sonnet 5.5`.

Nothing was verified on a real Mac; the README says so.

### Round 2 — 2026-12-22
(after plan.md round 2)

Plan: `docs/plans/2026-12-22-keychain-only-when-needed-555-round-2.md`. Every finding was checked against the code first: F1 reproduced (9 `FAIL` lines with `DOCKER_CONFIG=/nonexistent-dc` exported); F2, F4, F5, F6, F7 hold as `/codeo:qc` described.

| Task | Commit | What |
|---|---|---|
| 1 | `fac1269` | `cm_run` passes a fixture-only `CM_DOCKER_CONFIG` as `DOCKER_CONFIG`; the caller's is dropped; new case `..._ignores_the_callers_docker_config` (the caller's config is `pass`, the HOME one `desktop`, so only a leak flips the result). |
| 2 | `aabf65b` | `keychain_refuse` goes through `go_fail home`, so `[1/7] home` settles failed and the line reads `codeo: go: home: …`; `keychain_line` helper; `checking keychain...` around the `ping`; `expect_keychain_refusal` checks the last stderr line; `tests/codeo-command.test.sh` follows. |
| 3 | `a6196c4`, `85ea4e0` | `go_start_container` re-checks `keychain_locked` and `docker_reaches_keychain` before the local `codeo issue` and stops at the `container` step with the retry hint; four new cases, including a keychain unlocked at the gate and locked at the fallback (a one-line `hl_lock` switch in the `home-launch.sh` stub). |
| 4 | `b49f2c7` | `go` and `done` help, `codeo.1`, `.devcontainer/README.md` (flowchart node and section), `docs/troubleshooting.md` (the `gh` hint dropped from the keychain entry, forms in the Symptom, `done --sandbox` sentence), `changelog.d/555.md`. |
| 5 | `afab8a2` | `tools/man-embed.sh`, `scripts/containers.sh --stamp` and `--force` (`codeo` 175, `codeo.1` 81). |

**Build and proofs this round:** `bash scripts/containers.sh --check` 19 ok, `bash tools/man-embed.sh --check` 0, `bash tools/shellcheck.sh` 0, `bash tests/mac-check.sh` 0 (`suites ok`), `bash tests/run.sh` `all cases passed`, and `DOCKER_CONFIG=/nonexistent-dc bash tests/run.sh codeo-command-go-done-serve` 0. The suite `shell` build is `true` and passes. No environment is configured, so there is no deploy.

**Deviation from the plan.** Task 3's text contradicted itself: its code called `keychain_locked` again, but its fourth test asserted one `security` call for an unlocked run. The first implementation resolved it by remembering the gate's result in a global; that would miss a keychain that auto-locks while `init` runs, which is what Q9 closes. Ruled for a true re-check: an unlocked run that starts through a service makes one `security` call, an unlocked run that falls back to a local start makes two. Cost if wrong: one more cheap `security` call on a Mac local start.

**Plan gap, fixed on the engineer's word ("Go with your picks", 2026-12-22; the page is not in the plan).** `docs/home-checkout.md` line 28 still says "`codeo go` and `codeo done` stop before any change on a locked keychain and print the unlock command". That has been untrue since round 1 (`done` never checks; `go` stops only when `claude`, `sbx` or `docker` on this host reads the keychain). The whole-branch reviewer found it; neither round's plan named the page. The engineer chose to fix it in this round; the sentence now reads, in substance: "`codeo go` stops on a locked keychain only when a program it runs on this host reads it, and names that program; `codeo done` does not check it", with the same link.

**Deferred minors (not fixed, none blocks):** `cm_run`'s header comment does not name `CM_DOCKER_CONFIG`; no test for sandbox plus locked at the fallback (the gate refuses a sandbox first); the README says the `ping` runs under `checking keychain...` without "when the keychain is locked"; the retry hint in the docs is `codeo issue <N> <branch>` while the code adds `--yes` or the kind flag when given; `docker_reaches_keychain`'s `jq is not installed` line reads `go: home:` even when the re-check at the `container` step reaches it. From round 1, still deferred: the `go_keychain_gate` precedence for `CODEO_HOME_CLONE` with `--sandbox` is undocumented, the flowchart omits ping exit 1, `mac-check` has no bash 3.2 coverage of this change (F8, to be filed with `/codeo:issue`).

### Round 3 — 2026-12-22
(after plan.md round 3)

Plan: `docs/plans/2026-12-22-keychain-only-when-needed-555-round-3.md`. Findings checked against the code first: F2 (a second `codeo go` stops at the `branch` step because `init` has pushed the branch), F5 and F6 (grep), F4 (read against `cmd_done`) hold as `/codeo:qc` round 2 described.

| Task | Commit | What |
|---|---|---|
| 1 | `3192b6c` | The fallback refusal at the `container` step reads `…unlock it with security -v unlock-keychain …; the branch is pushed: then retry with codeo issue <N> <branch>`; no "run this again". `keychain_line` and the gate's `home` line are unchanged. Both tests that assert the line follow, one also asserts the old wording is gone. |
| 2 | `a46cd9b` | The `cmd_go` header comment drops `keychain` from its step list (F5); `docs/troubleshooting.md` line 77 says "before the home is picked" (F6); the README's `codeo done` sentence says what `cmd_done` does: a failed fetch (`done: could not fetch in <clone>; nothing removed`) or a failed proof (`done: could not prove #<N> finished: …`, or the first failed check) stops it before anything is removed, and the record after the removal only warns (F4); help text, `codeo.1`, README and troubleshooting quote the new container line. |
| 3 | `220afa4` | `tools/man-embed.sh`, `scripts/containers.sh --stamp` and `--force` (`codeo` 176, `codeo.1` 82). |

**Build and proofs this round:** `bash scripts/containers.sh --check` 19 ok, `bash tools/man-embed.sh --check` 0, `bash tools/shellcheck.sh` 0, `bash tests/mac-check.sh` 0 (`suites ok`), `bash tests/run.sh` `all cases passed`, and `DOCKER_CONFIG=/nonexistent-dc bash tests/run.sh codeo-command-go-done-serve` 0. `overlap.sh --outside 555` prints nothing. The suite `shell` build is `true` and passes. No environment is configured, so there is no deploy. `docs/home-checkout.md` needed no edit this round: it is in the footprint and its sentence is already right.

**Deferred minors (none blocks):** the README `done` paragraph states the record-only-warns clause before "When all pass, it runs `codeo rm <N>`"; the Mermaid node in the README flowchart paraphrases the container line; `changelog.d/555.md` does not mention the `codeo issue` retry. Left as the engineer chose at Q12: F3 (the fallback can name docker where `codeo issue` would refuse on a pool host first) and F7 (changelog clause order). From earlier rounds, still deferred: `cm_run`'s header comment does not name `CM_DOCKER_CONFIG`, the README says the `ping` runs under `checking keychain...` without "when the keychain is locked", `mac-check` has no bash 3.2 coverage of this change (to be filed with `/codeo:issue`).

### Round 4 — 2026-12-22
(send-back from qc.md round 3)

`/codeo:qc` round 3 stopped at its sync: `origin/main` gained #556 (`8bb7df6`, quiet progress output) and merging it conflicted. F1 (a merge conflict in seven files) holds: `bash scripts/sync-main.sh` exited 2 on the same seven files. No code change was asked beyond the merge. The merge commit is `60d6f1a`; the plan is unchanged (`docs/plans/2026-12-22-keychain-only-when-needed-555-round-3.md`, tasks 1-3 done in round 3).

`also changed on origin/main:` `.devcontainer/README.md`, `.devcontainer/codeo-container.sh` and its template, `changelog.d/556.md`, `docs/quickstart.md`, `docs/troubleshooting.md`, `tests/codeo-command.test.sh`, `tests/codeo-help.test.sh`, `tests/host-launch.test.sh`, and the seven conflicted files. The README, troubleshooting and the three test files merged cleanly; I re-read this branch's keychain passages in the README and troubleshooting against them and nothing there describes progress output.

| File | Resolution |
|---|---|
| `templates/containers/.devcontainer/codeo` | `cmd_go`: #556's `EXIT`/`INT`/`TERM` traps (they also remove the label and capture files), without the old `keychain_check` call; this branch's early `kind` resolution kept above the `home` step, because the gate needs it, and removed from step 7, where #556's verbose/quiet block now starts after `kind` is set. The template stamp is re-stamped. |
| `templates/containers/.devcontainer/codeo.1` | #556's `[--verbose]` usage; the step list without `keychain`. |
| `tests/codeo-command-go-done-serve.test.sh` | Both case lists kept; this branch's `t_go_streams_home_launch_progress_to_stderr` dropped, because #556 renamed it `t_go_verbose_streams_home_launch_progress_to_stderr`. |
| `tests/fixtures/codeo-command-lib.sh` | Both environment lists kept: `CM_DOCKER_CONFIG` and `CODEO_VERBOSE`. |
| `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest` | Not hand-merged: `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `--force` (`codeo` 191, `codeo.1` 82). |

**Build and proofs, on the merged tree:** `bash scripts/containers.sh --check` 19 ok, `bash tools/man-embed.sh --check` 0, `bash tools/shellcheck.sh` 0, `bash tests/mac-check.sh` 0 (`suites ok (65s)`), `bash tests/run.sh` `all cases passed`, `DOCKER_CONFIG=/nonexistent-dc bash tests/run.sh codeo-command-go-done-serve` `all cases passed`. `overlap.sh 555` and `overlap.sh --outside 555` print nothing. The suite `shell` build is `true`. There is no environment, so no deploy.

Still deferred, unchanged: round 3's minors, F3 and F7 (left at Q12), and `mac-check`'s bash 3.2 coverage (to be filed with `/codeo:issue`).

### Round 5 — 2026-12-22
(send-back from qc.md round 4)

`/codeo:qc` round 4 found one blocking defect, F1, and two non-blocking ones. Checked against the code first: F1 holds. `go_starts_here` runs `home_exec …ping >/dev/null 2>&1`, and `home_exec` calls `ensure_home` in the current shell, so with a locked keychain, a container-mode home whose scripts are missing and a failing download, `ensure_home`'s `die` is thrown away and `go` exits 1 with an empty stderr. Reproduced before the fix (`STATUS=1 ERR=[] OUT=[]`; the same setup unlocked prints `codeo: go: home: could not download …`). `sync-main.sh`: the branch already contains `origin/main`; `overlap.sh 555` prints nothing. No plan task covers it, but the fix is a defect in the gate's own contract (a refusal or stop is always one `go: <step>:` line), inside the footprint, so it was done under the round-3 plan's scope rather than sent back to `/codeo:plan`.

| Finding | Commit | What |
|---|---|---|
| F1 (blocking) | `70edc5f` | New `go_ensure_home`: in container mode it runs `ensure_home` in a subshell with stderr captured and turns a failure into `codeo: go: home: <message>` with `[1/7] home` settled as failed, as `home_root` does for the unlocked path. `go_keychain_gate` calls it after the clone and sandbox refusals and before `checking keychain...`, so an unlocked keychain still costs one `security` call and nothing else. New case `t_go_keychain_locked_missing_home_script_names_the_download_failure` (seen failing first, with empty stderr), registered in `cases`. The managed files are re-stamped (`codeo` 192). |
| F2 (non-blocking) | — | Left: `docker_reaches_keychain`'s `go: home: jq is not installed` cannot appear at the `container` step today, because the `home` step already needs `jq`. Still deferred from round 2. |
| F3 (non-blocking) | — | Left: the help, man page and README tie the `claude on this host` refusal to `CODEO_HOME_CLONE`, which is true but narrower than the code (it also fires when the current directory is picked as the home). No page says anything false. |

**Build and proofs:** `bash scripts/containers.sh --check` 19 ok, `bash tools/man-embed.sh --check` 0, `bash tools/shellcheck.sh` 0, `bash tests/mac-check.sh` 0 (`suites ok (65s)`), `bash tests/run.sh` `all cases passed`, `bash tests/run.sh codeo-command` `all cases passed`, `DOCKER_CONFIG=/nonexistent-dc bash tests/run.sh codeo-command-go-done-serve` `all cases passed`. `overlap.sh --outside 555` prints nothing. The suite `shell` build is `true`; there is no environment, so no deploy. The man page is unchanged, so `tools/man-embed.sh` was not re-run. No documentation page changes: none describes the download failure.

Still deferred, unchanged: F3 and F7 from earlier rounds (left at Q12), round 3's minors, and `mac-check`'s bash 3.2 coverage of this change (to be filed with `/codeo:issue`).

## Log

- 2026-12-22 — implemented: 5 tasks, 6 commits, build ok · cost: codeo 1.6.0 · 26m · sonnet-5-5 548k in + 15.4M cached / 67k out · time: model 18m15s · tools 7m48s · network 0m04s · engineer 0m00s · idle 0m00s · wall 26m07s · on macos-arm64
- 2026-12-22 — round 2 implemented: 5 tasks, 6 commits, build ok · cost: codeo 1.6.0 · 24m · sonnet-5-5 526k in + 12.6M cached / 63k out · time: model 23m43s · tools 0m07s · network 0m05s · engineer 0m00s · idle 0m00s · wall 23m55s · on macos-arm64
- 2026-12-22 — round 3 implemented: 3 tasks, 3 commits, build ok · cost: codeo 1.6.0 · 11m · sonnet-5-5 275k in + 7.8M cached / 25k out · time: model 11m15s · tools 0m03s · network 0m02s · engineer 0m00s · idle 0m00s · wall 11m20s · on macos-arm64
- 2026-12-22 — round 4 implemented: merged origin/main (#556), re-rendered, build ok · cost: codeo 1.6.0 · 11m · sonnet-5-5 196k in + 2.8M cached / 8k out · time: model 1m01s · tools 9m42s · network 0m01s · engineer 0m00s · idle 0m00s · wall 10m44s · on macos-arm64
- 2026-12-22 — round 5 implemented: F1 fixed (go_ensure_home), build ok · cost: codeo 1.6.0 · 11m · sonnet-5-5 77k in + 2.3M cached / 10k out · time: model 4m28s · tools 6m31s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m59s · on macos-arm64
