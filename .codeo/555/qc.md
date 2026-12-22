# Issue #555 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/555 |
| Branch | `fix/555-only-require-unlocked-macos-login` |
| Updated | 2026-12-22 |

## Where this stands

Round 4 is written and sent back to `/codeo:implement`. Every check passes and the criteria are met, but one blocking defect remains: with a locked keychain, a missing home script and a failing download, `codeo go` exits 1 with no output (F1). Two non-blocking findings are recorded (F2, F3).

## Questions

None.

## Notes

- Review: Claude only (no `agy` cue; `CODEO_REVIEW_DEFAULT` is unset). The reviewer ran on `opus` (`models.reviewer`).
- `#### Review — Claude` below holds the reviewer's findings as it reported them; the classification is this pass's.

## Outcome

### Round 1 — 2026-12-22

Graded base: 59166e9ad85560c2b52201456e314ae9b2c206b3
Behind: merged 1 commit(s) from origin/main before grading

`sync-main` merged `origin/main` (#554's merge) cleanly; its `also changed on main:` lines are `docs/setting-up.md` and `docs/troubleshooting.md`. Both were re-checked against this branch's passages: the keychain entry and the `go`/`done` paragraph are intact, the `During a workflow` count (49) still matches `tests/review-docs.test.sh`, and the full suite passes on the merged tree.

**Scope.** `overlap.sh 555`: nothing printed. `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths `.codeo/555/*`, `changelog.d/555.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`). `overlap.sh --outside 555` prints `templates/containers.manifest`, a path outside the footprint (F3).

**Build.** Suite `shell`: build `true`, exit 0.

**Tests.**
- `bash tests/run.sh`: `all cases passed`, exit 0.
- `bash tests/mac-check.sh`: `all cases passed`, `mac-check: suites ok (101s)`, exit 0.
- `bash tools/shellcheck.sh`: exit 0.
- `bash scripts/containers.sh --check`: 19 files, all `ok`, exit 0. `bash tools/man-embed.sh --check`: exit 0.
- `DOCKER_CONFIG=/nonexistent-dc bash tests/codeo-command-go-done-serve.test.sh`: 9 `FAIL` lines, the first `t_go_keychain_locked_container_local_start_with_a_credential_free_config_goes_on: refused with {"auths":{"codeo.invalid":{}}}: codeo: the login keychain is locked, and docker on this host reads it` (F1).

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| `codeo done <N>` in container mode with a locked keychain succeeds without failing on the keychain check | met | `t_done_locked_keychain_in_container_mode_goes_on` (exit 0, `prove` ran, no `security` call); clone mode too: `t_done_locked_keychain_in_clone_mode_goes_on` |
| `codeo go <N>` in container mode succeeds when host Docker does not depend on the keychain (credential-free `DOCKER_CONFIG`, pool/serve path) and fails with an accurate message when it does | met — one edge is open (F2, non-blocking) | `t_go_keychain_locked_container_service_answers_goes_on`, `..._local_start_with_a_credential_free_config_goes_on`, `..._local_start_refuses_naming_docker` (10 configs × ping 3 and 127), `..._honours_docker_config_env`, `..._without_jq_stops_on_jq`, `t_go_keychain_locked_container_sandbox_refuses_naming_sbx` |
| With `CODEO_HOME_CLONE` and a locked keychain, `codeo go <N>` still refuses before running host `claude` | met | `t_go_keychain_locked_clone_mode_refuses_naming_claude` (exactly one call, `security`); with `--sandbox` it still names `claude` |
| Managed templates re-stamped and re-rendered, docs and man page match | met | `scripts/containers.sh --check` 19 `ok`; `tools/man-embed.sh --check` 0; `go --help`, `done --help`, `codeo.1`, `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md` read against `go_keychain_gate` |
| `tests/codeo-command-go-done-serve.test.sh`, `tests/mac-check.sh`, `tools/shellcheck.sh` and `bash tests/run.sh` pass | met — in this environment; they fail when the caller exports `DOCKER_CONFIG` (F1, blocking) | run output above |

**Documentation.** Every changed behaviour has its page: the `go`/`done` section and flowchart and *The keychain over SSH on macOS* in `.devcontainer/README.md`, the `go`/`done` paragraph in `docs/setting-up.md`, one entry in `docs/troubleshooting.md`, the `go` and `done` help and `codeo.1`, and `changelog.d/555.md`. The pages are present tense with no issue numbers. Two statements are inaccurate or incomplete (F5, F6).

#### Review — Claude

Reviewer verdict, quoted in plain text: ready to merge with fixes. Strengths it named: the jq test matches how Docker chooses its credential store; the checks run in the cheapest order (an unlocked keychain costs one `security` call); clone mode refuses before any host `claude`; the new code is bash 3.2 safe; the tests cover each criterion; the docs say nothing was verified on a real Mac. It declined to judge: whether `credsStore: desktop` needs the keychain for a `docker start` that pulls nothing (the gate is conservative), a pool host on the same Mac, `codeo issue`'s own pool forwarding on the fallback path, `CODEO_LAUNCH=caller` in the home environment, host `git`/`gh` in clone-mode `done`, and `ensure_home` downloads.

**Findings.**

- **F1 (blocking) — plan's.** `tests/fixtures/codeo-command-lib.sh:200` passes the caller's `DOCKER_CONFIG` into the stubbed host. The new tests write their config under `$cm_dir/h/.docker` and expect it read, so with `DOCKER_CONFIG` exported the go/done suite fails (reproduced: 9 `FAIL` lines with `DOCKER_CONFIG=/nonexistent-dc`), and a value that pointed at a reaching config would make the refusal matrix pass whatever the HOME config held. `tests/run.sh` states that the suite "stays hermetic whatever the caller's environment holds". The code does what the plan's Task 2 Step 1 says (pass `DOCKER_CONFIG` through `cm_run`), so the plan was wrong; the fix is a fixture-specific variable that only the cases that set a config use, with a case that proves an exported `DOCKER_CONFIG` is ignored.
- **F2 (non-blocking) — plan's.** `go_starts_here` asks `home-launch.sh ping`, which exits 0 when any pool host answered, including one whose Docker is unavailable or that timed out. `start` exits 3 when no host is usable, and `go_start_container` then runs `codeo issue` on this machine. So when every pool host answers but none can take the start, or the service stops answering during the `init` run, the gate has passed and the container build runs with a locked keychain, ending in Docker's own keychain error after the branch is pushed. The plan named this race as the cost of Q2 option A. If it is to be closed: re-check `keychain_locked && docker_reaches_keychain` on the fallback path in `go_start_container` (status 3 or 127, kind container), which needs a plan decision.
- **F3 (non-blocking) — plan's.** `templates/containers.manifest` changed (two lines, the stamp bumps `scripts/containers.sh --stamp` writes) and is outside the footprint. The plan's File Structure omitted it; #556's footprint names it. This is the first round of `plan.md`, so it is not blocking by rule; a new plan round adds it to `files:`.
- **F4 (non-blocking) — implement's.** `keychain_refuse` uses `die`, so the refusal is not in the `codeo: go: <step>: <reason>` form and leaves the `[1/7] home` progress line neither done nor failed, while the help, man page and README say it happens "at the home step". Cosmetic.
- **F5 (non-blocking) — plan's.** `docs/troubleshooting.md` lists `gh auth login --insecure-storage` as a fix for this refusal. The refusal is raised only for `claude`, `sbx` or `docker`; changing `gh`'s storage removes none of them.
- **F6 (non-blocking) — plan's.** The docs say `codeo done` never needs the keychain, but `done --sandbox` removes a sandbox through `sbx`, which `go` refuses to start without the keychain; the docs do not say `sbx` may still need it for the removal.
- **F7 (non-blocking) — plan's.** `prog_spin_stop` runs before the gate, so the `ping` (up to `CODEO_POOL_TIMEOUT`, 20 s by default, per pool host) runs with no progress line.
- **F8 (non-blocking) — plan's.** `tests/mac-check.sh` does not syntax-check `.devcontainer/codeo` or run the codeo-command suites, so criterion 5's `mac-check` gives no bash 3.2 coverage for this change; reading the code found no 3.2 problem.

No `/codeo:issue` was filed.

**Routing.** F1 is blocking and is the plan's: the plan mandated the pass-through. F2 needs the engineer's decision in the re-plan (close the race on the fallback path, or keep the cost the plan named); F3, F5 to F8 are non-blocking and are folded into the same plan round if the engineer wants them, and F4 is `/codeo:implement`'s if the engineer wants it.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-22
(send-back answered: implement.md round 2, after plan.md round 2)

Graded base: 59166e9ad85560c2b52201456e314ae9b2c206b3

`sync-main` printed `the branch already contains origin/main`: nothing was merged and there are no `also changed on main` lines, so no `Behind:` line.

**Scope.** `overlap.sh 555`: nothing printed. `scope.sh origin/main HEAD`: `suite.shell=true`, for the unclassified paths `.codeo/555/*`, `changelog.d/555.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo` and `templates/containers/.devcontainer/codeo.1`. `overlap.sh --outside 555` prints one path, `docs/home-checkout.md` (F1). `overlay.sh qc invariants-extra` and `wiki-rules`: exit 3, none.

**Build and tests, on this pass's tree (`6e42a7a`).**
- Suite `shell` build `true`: exit 0.
- `bash tests/run.sh`: `all cases passed`, exit 0.
- `bash tests/mac-check.sh`: `mac-check: suites ok (83s)`, exit 0.
- `bash tools/shellcheck.sh`: exit 0.
- `bash scripts/containers.sh --check`: 19 `ok`, exit 0. `bash tools/man-embed.sh --check`: exit 0.
- `DOCKER_CONFIG=/nonexistent-dc bash tests/run.sh codeo-command-go-done-serve`: `all cases passed`, exit 0 (round 1 printed 9 `FAIL` lines). The reviewer ran the same with `codeo-command.test`: passed.
- `go --help` and `done --help` read against the code: the go help says the line starts `codeo: go: home:`; the done help says it needs no keychain check.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| `codeo done <N>` in container mode with a locked keychain succeeds without failing on the keychain check | met | `t_done_locked_keychain_in_container_mode_goes_on` (and the clone-mode case): exit 0, `prove` ran, no `security` call |
| `codeo go <N>` in container mode succeeds when host Docker does not depend on the keychain, and fails with an accurate message when it does | met — the fallback message wording is F2 (non-blocking) | `t_go_keychain_locked_container_service_answers_goes_on`, `..._local_start_with_a_credential_free_config_goes_on`, `..._local_start_refuses_naming_docker` (10 configs, ping 3 and 127), the fallback cases from round 2 (`..._fallback_after_a_ping_refuses_naming_docker`, `..._unlocked_at_the_gate_and_locked_at_the_fallback_...`) |
| With `CODEO_HOME_CLONE` and a locked keychain, `codeo go <N>` still refuses before running host `claude` | met | `t_go_keychain_locked_clone_mode_refuses_naming_claude` (one call, `security`, then `codeo: go: home: … claude on this host reads it`) |
| Managed templates re-stamped and re-rendered, docs and man page match | met | `containers.sh --check` 19 ok; `man-embed.sh --check` 0; help, `codeo.1`, README, troubleshooting, setting-up, home-checkout and changelog read against `go_keychain_gate`, `keychain_line`, `go_start_container` |
| The four suites pass | met — and hermetic against an exported `DOCKER_CONFIG` | output above |

**Documentation.** Every changed behaviour has its page and the pages say what the code does, in present tense and with no issue number outside the changelog fragment. `docs/home-checkout.md` line 28, which still said `go` and `done` "stop before any change on a locked keychain", was corrected at the engineer's word after `/codeo:implement`'s review found it; it was not in either round's plan, which is F1. Two other passages are wrong (F5, F6).

#### Review — Claude

Reviewer (`opus`, `QC review:`), verdict in plain text: ready to merge with optional fixes; no Critical or Important findings. Strengths it named: `done` has no check in either mode and two tests pin it; the gate runs after `home_pick` and before the home sync; clone mode refuses before any host `claude`; the Docker-config test matches the CLI's own credential-store choice and treats unreadable JSON as reaching the keychain; the fallback re-check closes the ping/start gap and the `hl_lock` case covers a keychain that locks during `init`; an unlocked keychain costs one `security` call; the fixture ignores the caller's `DOCKER_CONFIG`; no bash 4 construct was added. It judged out of scope (`gh` authentication): `home_pick`'s `container_name home` and `codeo rm` call host `gh`, which can fail on a Mac whose token sits in the locked keychain.

**Findings.**

- **F1 (blocking) — plan's.** `docs/home-checkout.md` is changed by the branch (line 28, corrected on the engineer's word) and is not in `plan.md`'s round 2 footprint. `overlap.sh --outside 555` prints it, and `plan.md` has a `### Round 2`, so the `qc-verdict` check fails the pull request that archives the dossier on this path. Only a new plan round can add a path to `files:`. The page edit is right and stays; the footprint was written before it.
- **F2 (non-blocking) — plan's.** The fallback refusal at the `container` step reuses `keychain_line`, so it ends `unlock it, then run this again: security -v unlock-keychain …; the branch is pushed: retry with codeo issue <N> <branch>`. By then `init` has pushed the branch, so "run this again" would mean `codeo go` and a second `codeo go` stops at the `branch` step. The last clause is the right instruction, and the line carries both (`templates/containers/.devcontainer/codeo` lines 4260 and 4451). The plan told the implementer to reuse the one sentence.
- **F3 (non-blocking) — plan's.** The fallback check can name `docker on this host` when docker would never have run: the ping answered, `start` exits 3 because a pool host stopped answering, and `codeo issue` would refuse on that host before running docker. The message is conservative, not wrong in effect; the user unlocks and gets the pool refusal.
- **F4 (non-blocking) — plan's.** `.devcontainer/README.md`, the `codeo done <N>` paragraph: "a failure stops it at `prove` with that tool's line, before anything is removed" overstates. The reviewer reports `git fetch` output goes to `/dev/null` with `done: could not fetch in <clone>; nothing removed`, `codeo rm` runs host `gh` at the remove step, and the `intake.sh commit` push after the removal only warns. I checked the `cmd_done` header comment, which says the same as the reviewer; I did not run the failure paths.
- **F5 (non-blocking) — implement's.** The `cmd_go` header comment (`templates/containers/.devcontainer/codeo:4477`) still says `in steps (keychain, home, branch, …)`; `keychain` is no longer a step.
- **F6 (non-blocking) — plan's.** `docs/troubleshooting.md:77`: "On macOS the refusal comes before the keychain check." `done` has no keychain check, and for `go` the worker refusal comes before the home is picked.
- **F7 (non-blocking) — implement's.** `changelog.d/555.md`: the clause about re-stamping sits between two clauses about `go`'s behaviour. Polish.
- **F8 (non-blocking, note).** The README says a pool or service start "never stops `go`" because it runs under `sshd` with the credential-free `docker-config/config.json`; that holds when `serve install` wrote that file, which `serve check` verifies.

Round 1's findings: F1 (blocking in round 1) — fixed by `fac1269`. F2 — fixed by `a6196c4` and `85ea4e0`. F3 — the manifest is in the round 2 footprint. F4 to F7 — fixed by `aabf65b` and `b49f2c7`; F5 and F6 — fixed by `b49f2c7`. Round 1's F8 (`tests/mac-check.sh` runs neither a syntax check of `.devcontainer/codeo` nor the codeo-command suites) is still to be filed with `/codeo:issue`; no issue was filed in this pass.

**Routing.** F1 is blocking and is the plan's: the work needs `docs/home-checkout.md` and the footprint left it out, so a new plan round must add that path to `files:`. The round is small: the footprint, plus whichever of F2 to F7 the engineer wants taken (each is a line or two). Nothing else needs to change.

**Verdict: back to `/codeo:plan`.**

### Round 3 — 2026-12-22

The pass stopped at step 2. `bash scripts/sync-main.sh --abort-on-conflict` exited 2: `origin/main` gained `8bb7df6 feat(cli): keep codeo go/issue/home progress output quiet on success (#556) (#560)`, and merging it into this branch (HEAD `2393060`, base `59166e9`) conflicts. The merge was aborted and the tree is as before. Its output:

```
sync-main: conflict: .devcontainer/codeo
sync-main: conflict: .devcontainer/codeo.1
sync-main: conflict: templates/containers.manifest
sync-main: conflict: templates/containers/.devcontainer/codeo
sync-main: conflict: templates/containers/.devcontainer/codeo.1
sync-main: conflict: tests/codeo-command-go-done-serve.test.sh
sync-main: conflict: tests/fixtures/codeo-command-lib.sh
```

This is the overlap Q7, Q8 and Q11 in `plan.md` anticipated (*proceed and coordinate* beside #556): whichever of #555 and #556 lands second merges `cmd_go` and the fixture by hand and re-runs `tools/man-embed.sh`, `scripts/containers.sh --stamp` and `--force`. #556 landed first. No build, suite, criterion check or review ran on a tree that a merge would replace, and the round records no `Graded base:` line.

| Criterion | Verdict | Settled by |
|---|---|---|
| `codeo done <N>` in container mode with a locked keychain succeeds without failing on the keychain check | not yet checkable — pass stopped at step 2 | — |
| `codeo go <N>` in container mode succeeds when host Docker does not depend on the keychain, and fails with an accurate message when it does | not yet checkable — pass stopped at step 2 | — |
| With `CODEO_HOME_CLONE` and a locked keychain, `codeo go <N>` still refuses before running host `claude` | not yet checkable — pass stopped at step 2 | — |
| Managed templates re-stamped and re-rendered, docs and man page match | not yet checkable — pass stopped at step 2 | — |
| The four suites pass | not yet checkable — pass stopped at step 2 | — |

#### Findings

- **F1 — blocking, `/codeo:implement`'s.** The branch conflicts with `origin/main` after #556 (`8bb7df6`) merged, in the seven files above. Resolve each against both changes' intent: #556's quiet-on-success progress output and this branch's keychain gate in `go_keychain_gate`, the transient `checking keychain...` line, and the `container`-step re-check in `go_start_container`; #556's and this branch's test cases and fixture changes (`CM_DOCKER_CONFIG`) both kept. Do not hand-merge the rendered `.devcontainer/codeo`, `.devcontainer/codeo.1` or `templates/containers.manifest`: take the templates' merge, then re-run `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`. Then this pass runs again from step 0 as round 4.

Round 2's F1 (blocking in round 2) is answered by `plan.md` round 3, which added `docs/home-checkout.md` to the footprint; this round did not reach the footprint check, so round 4 re-checks it.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-22

Graded base: 8bb7df6270eb7f19e9ddec0fcb8c05d8fc8f5f54

`sync-main.sh --abort-on-conflict` exited 0: the branch already contains `origin/main` (the merge `60d6f1a` of #556 made in round 4 of implement), so there is no `Behind:` line and no `also changed on` lines. HEAD `cdfecfd`.

- `overlap.sh 555`: nothing printed. `inflight.sh --except 555`: no other workflow in flight.
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossier files, `changelog.d/555.md`, the manifest and the two templates).
- `overlap.sh --outside 555`: nothing printed, so round 2's F1 (`docs/home-checkout.md`) is closed by `plan.md` round 3 (F1 (blocking in round 2) — fixed by the round-3 footprint).
- Build: suite `shell` build is `true`, exit 0. Overlay points `invariants-extra` and `wiki-rules`: exit 3, none.
- Tests, on the merged tree: `bash tests/run.sh` exit 0, `all cases passed`; `bash tests/mac-check.sh` exit 0, `run.sh: files 15, workers 18, total file seconds 467`, `all cases passed`, `mac-check: suites ok (94s)`; `bash tools/shellcheck.sh` exit 0; `bash scripts/containers.sh --check` exit 0, 19 `ok`; `bash tools/man-embed.sh --check` exit 0; `DOCKER_CONFIG=/nonexistent-dc bash tests/run.sh codeo-command-go-done-serve` exit 0, `all cases passed`.

| Criterion | Verdict | Settled by |
|---|---|---|
| `codeo done <N>` in container mode with a locked keychain succeeds without failing on the keychain check | met | `t_done_locked_keychain_in_container_mode_goes_on` and the clone-mode case: `cmd_done` has no keychain call; exit 0, `prove` ran, no `security` call |
| `codeo go <N>` in container mode succeeds when host Docker does not depend on the keychain, and fails with an accurate message when it does | met for the refusals and the goes-on paths; one path fails with no message at all (F1, blocking) | `go_keychain_gate` and `go_start_container` in the template; `t_go_keychain_locked_*` cases (service answers, credential-free config, refuses naming docker, the fallback re-check); F1's reproduction |
| With `CODEO_HOME_CLONE` and a locked keychain, `codeo go <N>` still refuses before running host `claude` | met | `t_go_keychain_locked_clone_mode_refuses_naming_claude`: one `security` call, then `codeo: go: home: … claude on this host reads it` |
| Managed templates re-stamped and re-rendered; docs and man page match | met | `containers.sh --check` 19 ok, `man-embed.sh --check` 0; help, `codeo.1`, `.devcontainer/README.md`, `docs/troubleshooting.md`, `docs/home-checkout.md` read against `go_keychain_gate`, `keychain_line`, `go_start_container`, `cmd_done` |
| The four suites pass | met, and hermetic against an exported `DOCKER_CONFIG` | output above |

**Documentation check.** The pages read against the code say what it does: the container-step line (`unlock it with …; the branch is pushed: then retry with codeo issue <N> <branch>`, no "run this again"), the `home` line, "before the home is picked", the `codeo done` failure sentence, and `docs/home-checkout.md`'s locked-keychain sentence. No page talks about the issue, and none uses "now", "no longer" or an issue number. No diagram was changed in this round; the README flowchart's keychain nodes match the gate's order.

#### Review — Claude

An opus reviewer (`QC review:`), given the criteria and the diff and nothing of the implementer's account, found no Critical issue, one Important and two Minor. It ran `tests/run.sh codeo-command-go-done-serve`, the full suite, `shellcheck.sh` and `containers.sh --check`, all passing, and judged the quiet-progress merge sound: refusals settle `[1/7] home failed`, the `checking keychain...` line is cleared before the Docker refusal, and the `kind` move is harmless. Its assessment: ready to merge with one fix.

#### Findings

- **F1 — blocking, `/codeo:implement`'s.** With a locked keychain, a container-mode home whose scripts are missing from `CODEO_HOME`, and the download failing (offline or an unreachable `CODEO_RAW_URL`), `codeo go <N>` exits 1 with nothing on stderr. Root cause: `go_starts_here` runs `home_exec bash .devcontainer/scripts/home-launch.sh ping >/dev/null 2>&1`, and `home_exec` calls `ensure_home` in the current shell first, so `ensure_home`'s `die` (`codeo: could not download …`) goes to `/dev/null` and ends the program; the `[1/7] home` step never settles as failed and no `go: home:` line is printed. Confirmed here, not only reported: with the keychain unlocked the same setup prints `codeo: go: home: could not download file:///nonexistent/.devcontainer/codeo-container.sh`; with it locked, `STATUS=1 ERR=[] OUT=[]`. The plan asked the refusals to be accurate and nothing to be swallowed; the gate's ping swallows an error that every other path reports. The fix is for `/codeo:implement`: make the ping's own stop visible (run `ensure_home`/the download outside the redirected call, or run the ping so that its error becomes a `go_fail home` line), with a test for the locked-keychain, missing-script, failing-download case.
- **F2 — non-blocking, `/codeo:implement`'s.** `docker_reaches_keychain` stops with `go_fail home "jq is not installed"`, and the re-check at the `container` step calls it too, so a missing `jq` there would settle `[7/7] container` as failed but print `codeo: go: home: jq is not installed`. It cannot happen today, because the `home` step already needs `jq`. This is the round-2 deferred minor, seen again by the reviewer.
- **F3 — non-blocking, `/codeo:implement`'s.** The help text, `codeo.1` and the README describe the "claude on this host" refusal as `CODEO_HOME_CLONE`'s, but it also fires when the current directory is picked as the home with no `CODEO_HOME_CLONE` (`t_go_keychain_check_follows_home_pick` covers that). The wording narrows the condition slightly; nothing in it is false.

Carried over, unchanged and not findings of this round: round 2's F3 and F7 (left at Q12), and round 1's F8 (`tests/mac-check.sh` gives the host command no bash 3.2 coverage), which is a promise line in `plan.md` `## Notes`, to be filed with `/codeo:issue`.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-22 — round 1: back to /codeo:plan (F1 blocking) · cost: codeo 1.6.0 · 10m · opus-5-5 393k in + 3.9M cached / 23k out · sonnet-5-5 302k in + 974k cached / 2k out · time: model 7m18s · tools 2m42s · network 0m01s · engineer 0m00s · idle 0m00s · wall 10m01s · on macos-arm64
- 2026-12-22 — round 2: back to /codeo:plan (F1 blocking) · cost: codeo 1.6.0 · 7m · opus-5-5 375k in + 3.6M cached / 20k out · sonnet-5-5 35k in + 1.4M cached / 6k out · time: model 6m25s · tools 0m22s · network 0m03s · engineer 0m00s · idle 0m00s · wall 6m50s · on macos-arm64
- 2026-12-22 — round 3: stopped at step 2, merge conflict with origin/main (#556); back to /codeo:implement · cost: codeo 1.6.0 · 1m · opus-5-5 163k in + 743k cached / 3k out · time: model 0m29s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m33s · on macos-arm64
- 2026-12-22 — round 4: build and suites pass, criteria met; F1 blocking (silent exit in the keychain ping); back to /codeo:implement · cost: codeo 1.6.0 · 11m · opus-5-5 327k in + 3.8M cached / 20k out · sonnet-5-5 38k in + 2.3M cached / 5k out · time: model 11m09s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 11m15s · on macos-arm64
