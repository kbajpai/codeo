# Issue #555 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/555 |
| Branch | `fix/555-only-require-unlocked-macos-login` |
| Updated | 2026-12-22 |

## Where this stands

Round 1 is written and sent back to `/codeo:plan`. The build and every suite pass, and the criteria are met in a clean environment, but the test fixture the plan mandated lets the caller's own `DOCKER_CONFIG` into the stubbed host, which breaks the suite for an engineer who exports it (F1, blocking). The plan also needs a decision on the pool race (F2).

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

## Log

- 2026-12-22 — round 1: back to /codeo:plan (F1 blocking) · cost: codeo 1.6.0 · 10m · opus-5-5 393k in + 3.9M cached / 23k out · sonnet-5-5 302k in + 974k cached / 2k out · time: model 7m18s · tools 2m42s · network 0m01s · engineer 0m00s · idle 0m00s · wall 10m01s · on macos-arm64
