# Issue #405 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/405 |
| Branch | `feat/405-make-codeo-home-single-home` |
| Updated | 2026-12-14 |

## Where this stands

Round 3 is graded clear. The full suite, the build and the three checks pass on the tree with the F13/F14 fix; the opus review found no blocking defect. The non-blocking findings (F15-F19, and the round-3 reviewer's F20-F22) are recorded and none is filed. Next step: `/codeo:close`.

## Questions

### Q1 — Overlap with #427 on `glob:tests/cmd-mode.test.sh`

**Why it matters:** `overlap.sh 405` printed `427<TAB>glob:tests/cmd-mode.test.sh`. #427 (`fix/427-fix-red-macos-ci-job`, assignee kbajpai, step plan (working), waits on `/codeo:implement`) has now changed `tests/cmd-mode.test.sh` on its branch (+19 −6: sources `tests/portable-helpers.sh`, replaces the `mktemp` link in the fixture with a TMPDIR-less wrapper, and widens `cm_calls`'s sed). This branch appends seven `exec_*` cases to the same file and registers them in `cases=( … )`. `/codeo:implement`'s Q1 raised the same file as a path and was answered *proceed and coordinate*; this is the same pair with a `glob:` token, so `overlap.sh` does not count it as raised. Evidence: `git merge-tree --write-tree --name-only HEAD origin/fix/427-fix-red-macos-ci-job` exits 0 with no conflicted file, so the two branches merge cleanly today; #427's footprint already says `sequenced: beside #405 — tests/cmd-mode.test.sh (Q5, Q6)`. One thing to watch: this branch's new `exec_*` cases call `cm_calls`, whose output #427 rewrites, so whichever merges second should re-run `bash tests/run.sh cmd-mode` after the merge.
**Options:** proceed and coordinate · sequence after #427 · re-scope.
My pick: proceed and coordinate, as at `/codeo:implement`'s Q1. The merge is clean, and the only coupling is that the second to merge re-runs `cmd-mode`.

**Answer:**
Proceed and coordinate.

## Notes

## Outcome

### Round 1 — 2026-12-15

Graded base: 421fced6884f05610757a413ff5620ee15bf8a5c

The branch already contained `origin/main` (`sync-main: the branch already contains origin/main`). Graded head: `909f1f2`, 24 commits on the base, 35 files, +1812 −384. Overlap with #427 on `tests/cmd-mode.test.sh`: Q1, answered *proceed and coordinate* (`git merge-tree --write-tree` of the two branches exits 0 with no conflict).

#### Commands and output

- `bash scripts/containers.sh --check` → exit 0 (every file `ok`).
- `bash tools/man-embed.sh --check` → exit 0.
- `bash tools/shellcheck.sh` → exit 0.
- `scope.sh origin/main HEAD` → `suite.shell=true` (unclassified paths: the dossiers, `changelog.d/405.md`, `templates/containers.manifest`, and the launcher, `codeo-container.sh`, `codeo.1` and the two overlays under `templates/containers/`).
- `overlap.sh --outside 405` → exit 0, nothing printed: no changed file outside the footprint.
- Build: the `shell` suite's `build` is `true`; it exits 0.
- Full suite `bash tests/run.sh` → **exit 1**, two failing suites out of 131: `cmd-mode.test.sh` (`issue_rebuild_on_another_branch_is_refused`: stderr carried an extra `codeo-container: note: no devcontainer.metadata: the label build failed` line between the two lines the case matches) and `wiki-fingerprint.test.sh` (`fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`). Both pass alone: `bash tests/run.sh cmd-mode` four times, exit 0 each, `all cases passed`; `bash tests/run.sh wiki-fingerprint` exit 0, `all cases passed`. Root cause (Phase 1 only): the cmd-mode note comes from `add_metadata` (`.devcontainer/codeo-container.sh:641`), which this branch does not touch (`git diff 421fced HEAD -- .devcontainer/codeo-container.sh` has no `label` line), and the wiki-fingerprint failure is a pure timing assertion; both ran while the other suites and the reviewer shared the machine. Recorded as F4.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | No host clone, no host `claude`: `codeo go <N>` and `codeo done <N>` succeed by running in `codeo-<owner>-home` | met | `home_pick`/`home_exec`/`home_root`; `t_go_runs_in_the_home_container`, `t_done_runs_in_the_home_container` (exact exec-call lists, `CODEO_HOME_CLONE` unset), the `exec_*` cases in `tests/cmd-mode.test.sh`. No test proves host-`claude` independence on its own (F10). |
| 2 | Ready-only gate: Backlog, none, unset refused before `claude`, naming the status and `/codeo:triage`; Ready starts | met | `cmd_go` board step; `t_go_refuses_a_card_that_is_not_ready` (Backlog, none, unset, In progress), `t_go_never_reads_the_backlog_name`, `t_go_ready_card_is_not_moved`. No `board.sh set`, `--from backlog` or `statuses.backlog` remains in the template (grep empty). |
| 3 | With a pool, `go` starts on the next healthy host and prints host and container | met | `go_start_container`; `t_go_starts_the_container_through_home_launch`, `t_go_runs_the_steps_in_order`, `tests/home-launch.test.sh` pool cases. The degraded pool case is F1. |
| 4 | Explicit `CODEO_HOME_CLONE`, or a home checkout in the current directory with no container, still works | met | `home_pick`; `t_done_precedence_explicit_clone_beats_the_container`, `t_done_uses_the_current_directory_without_a_container`, `t_done_docker_down_falls_to_the_clone`, and the `t_go_*` cases that set `CODEO_HOME_CLONE`. No `go` test uses the current directory as the home (F10). |
| 5 | `/codeo:close` recommends `codeo done <N>` for finished issues, `codeo rm <N>` kept for stash/abandon | met | `templates/containers/.codeo/overlays/close.md` finished paragraphs; `tests/close-removal.test.sh` (table, mutants). |
| 6 | `docs/quickstart.md` is home-container-first with no contradictory host-clone requirement | met | `docs/quickstart.md` (the clone appears only under *A home checkout on the host instead*); `case_the_clone_comes_after_its_heading`. Its "needs only the codeo command, Docker, gh and jq" is itself incomplete (F2). |
| 7 | `containers.sh --check`, `man-embed.sh --check` and `tests/run.sh` pass, with tests covering the items above | not met | The two `--check` commands exit 0, but the full `bash tests/run.sh` exited 1 on two load-dependent failures (F4); each passes alone. Re-run in the next round. |

#### Documentation check

The pages the plan named were all changed (`docs/quickstart.md`, `docs/first-workflow.md`, `docs/home-checkout.md`, `lib/issue-start.md`, `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, man page, help). No page still says `go` or `done` need a host clone or host `claude`, none says `go` promotes Backlog cards, and none uses "now", "no longer" or an issue number. Findings F2, F3 and F5, F8, F11, F12 are pages that say something untrue or incomplete. No wiki module is configured.

#### Review

The reviewer ran on opus. It found no Critical defect.

#### Findings

**F1 — blocking, `/codeo:plan`'s.** `go`'s local fallback fails exactly when a pool host does not answer. `go_start_container` runs `codeo issue` when `home-launch.sh` exits 3 (`templates/containers/.devcontainer/codeo:2954`, `:2961`), and `home-launch.sh` exits 3 for "no host answered" and "<host> did not answer" (`.devcontainer/scripts/home-launch.sh:299-300`, `:330-331`, `:366-367`). `codeo issue` now begins with `pool_holder "$n" force` (`:1652`), and `pool_holder` continues only on holder exit 3 or 4: an unanswering host (exit 5) always reaches `exit 1`, `force` or not (`:1313-1370`). So `go` stops at `container` with `codeo issue <N> <branch> failed; the branch is pushed: retry with codeo issue <N> <branch>`, and that retry fails the same way until the host answers or leaves the pool. `.devcontainer/README.md:366` ("With no service it exits 3 and `go` runs `codeo issue <N> <branch>` on this machine") and the changelog promise a fallback that does not happen then. Untested: `t_go_fallback_prints_no_pool_note` has no `codeo-pool.sh` stub, so `pool_holder` returns early, and no case combines `hl_rc=3` with holder exit 5. Whose: the code does what Task 4 and Task 5 say; the two tasks compose into a state the plan never considered, and the refusal is also a deliberate safety (a host that cannot answer might hold the container, so starting here could duplicate it). The plan must choose: accept the refusal and say so in the docs and `go`'s message, or let `go`'s fallback skip the lookup, and add the test that combines the two.

**F2 — blocking, `/codeo:plan`'s.** "Needs only the codeo command and Docker" is untrue. `go` checks `jq` on the host (`templates/containers/.devcontainer/codeo:3004`) and resolves the owner with `gh`; `.devcontainer/README.md`, `docs/quickstart.md` and `docs/home-checkout.md` already say "`codeo`, Docker, `gh` and `jq`". The untrue sentence is in `lib/issue-start.md:5` (embedded in every filed issue's *How to start this issue* section) and `docs/first-workflow.md:50`, and `tests/issue-start.test.sh:94` pins `needs only the codeo command and Docker`. Whose: Task 7 of the plan fixed that wording verbatim, so the plan has to correct it and its test.

**F3 — blocking, `/codeo:implement`'s.** `docs/setting-up.md:193` says "Both use the home container, else a home clone (`CODEO_HOME_CLONE`, else the current directory…)". `home_pick` and `docs/setting-up.md:90` put an explicit `CODEO_HOME_CLONE` before the container. A user with `export CODEO_HOME_CLONE=~/codeo-home` in their profile is told the container is used when the host clone and host `claude` still are.

**F4 — non-blocking.** Two timing-dependent failures in the full run (see Commands); neither suite's code is changed by this branch, and each passes alone. Re-run the whole suite next round.

**F5 — non-blocking.** `docs/troubleshooting.md:165`'s parenthetical says a host without `jq` meets `codeo-root: no installed codeo…` first; with a container home `codeo-root.sh` runs in the container, so the user sees `jq is not installed` directly. True only for a clone home.

**F6 — non-blocking.** A home clone without `.devcontainer/scripts/home-launch.sh` gives exit 127, which `go_start_container` treats as fatal (`:2954`), while the init overlay treats a missing script as exit 3. A rollout risk for a home container whose clone has not been pulled; the changelog says to pull it.

**F7 — non-blocking.** `go` captures `home-launch.sh`'s stdout and discards it, so a pool start's progress is invisible until it ends (`:2946`).

**F8 — non-blocking.** `host:` prints the ssh address a single-host service answers with (`.devcontainer/scripts/home-launch.sh:373`, e.g. `host.docker.internal`), while help, man, `docs/quickstart.md:118` and `.devcontainer/README.md:366` promise a pool host's name or `local`.

**F9 — non-blocking.** Help and man are incomplete: `done` omits the current-directory fallback, `go` omits that the leases and container start also run in the home, and `issue` does not mention that it refuses when a pool host does not answer.

**F10 — non-blocking.** Test gaps: host-`claude` independence (criterion 1) is shown only by the exact `exec home` call list, not by an absent host `claude`; no `go` test uses the current directory as the home; pool scheduling is tested through a `home-launch.sh` stub, with the real script's `started on <name>` line tested separately and nothing end to end.

**F11 — non-blocking, pre-existing.** The close overlay's manual fallback `docker rm -f codeo-<N>` (`templates/containers/.codeo/overlays/close.md:11`) is the wrong name for an owner-named container; and `docs`/overlay do not say `codeo done` refuses while the branch still exists on origin (deleted only on the engineer's yes).

**F12 — non-blocking.** `.devcontainer/README.md:366` and its diagram print `container: codeo-<N>`; the real name is `codeo-<owner>-<N>`.

Already known and left on purpose (from `implement.md`): the cleanup overlay still prints `codeo rm {N}` (named under *Not in this plan*, not filed yet by the engineer's word).

#### Routing

Back to `/codeo:plan` for F1 and F2; once the plan round settles them, `/codeo:implement` builds them with F3 and whichever of F5-F12 the engineer takes.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-15

Graded base: 254a59359ec4ba5efb6e24944ba9b2fe976b782b

Behind: merged 1 commit(s) from origin/main before grading

`sync-main.sh --abort-on-conflict` merged `origin/main` (#417's doctor change, `639bd57`'s successor) and printed `also changed on main: docs/troubleshooting.md` and `tests/readme.test.sh`, both files this branch edits. Re-check: the edits are in different sections; after the merge `docs/troubleshooting.md` has 46, 28 and 3 entries, matching each `<summary>` count, and `readme` and `review-docs` pass in the full run. Graded head: `745e18b` (merge), implement round 2 at `d6c0ede`. `overlap.sh 405` → nothing printed (Q1's overlap with #427 was answered; #427 has since merged).

#### Commands and output

- `bash scripts/containers.sh --check` → exit 0 (every file `ok`).
- `bash tools/man-embed.sh --check` → exit 0.
- `bash tools/shellcheck.sh` → exit 0.
- `scope.sh origin/main HEAD` → `suite.shell=true` (unclassified paths: the dossiers, `changelog.d/405.md`, `templates/containers.manifest`, and the launcher, `codeo-container.sh`, `codeo.1` and the two overlays under `templates/containers/`).
- `overlap.sh --outside 405` → exit 0, nothing printed.
- `overlay.sh qc invariants-extra` and `wiki-rules` → exit 3 (no further rules); no invariants file and no shared environment are configured, so step 9 does not apply.
- Build: the `shell` suite's `build` is `true`; exit 0.
- Full suite `bash tests/run.sh` on the merged tree → **exit 0**, `all cases passed` (including `cmd-mode` and `wiki-fingerprint`, which failed under load in round 1).

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | No host clone, no host `claude`: `go` and `done` succeed by running in `codeo-<owner>-home` | met | `home_pick`/`home_exec`/`home_root`; `t_go_runs_in_the_home_container`, `t_done_runs_in_the_home_container`, and round 2's `t_go_uses_the_claude_in_the_home_not_the_host`. The stdout contract of the local fallback is F13. |
| 2 | Ready-only gate: Backlog, none, unset refused before `claude`, naming the status and `/codeo:triage`; Ready starts | met | `cmd_go` board step; `t_go_refuses_a_card_that_is_not_ready` and the other board cases in `tests/codeo-command-go-done-serve.test.sh`. |
| 3 | With a pool, `go` starts on the next healthy host and prints host and container | met | `go_start_container`; `t_go_starts_the_container_through_home_launch`, `tests/home-launch.test.sh`; the pool-down case now ends in `t_go_fallback_names_an_unanswering_pool_host`. |
| 4 | Explicit `CODEO_HOME_CLONE`, or a home checkout in the current directory with no container, still works | met | `home_pick`; `t_done_precedence_explicit_clone_beats_the_container`, `t_done_uses_the_current_directory_without_a_container`, `t_go_with_the_current_directory_as_the_home`. |
| 5 | `/codeo:close` recommends `codeo done <N>` for finished issues, `codeo rm <N>` kept for stash/abandon | met | `templates/containers/.codeo/overlays/close.md`; `tests/close-removal.test.sh`. (F11, left out, concerns the branch-gone precondition.) |
| 6 | `docs/quickstart.md` is home-container-first with no contradictory host-clone requirement | met | `docs/quickstart.md` (the clone appears only under *A home checkout on the host instead*); `tests/quickstart.test.sh`. |
| 7 | `containers.sh --check`, `man-embed.sh --check` and `tests/run.sh` pass, with tests covering container-delegated `go`/`done`, the Ready gate, pool scheduling and host-clone fallback | met | The three commands exit 0 this pass. The tests do not cover stdout when the fallback's `codeo issue` prints to stdout (F13). |

#### Documentation check

Round 1's blocking page defects are fixed: no page says `go` "needs only the codeo command and Docker" (the `grep` finds the phrase only in unrelated lines); `docs/setting-up.md:193` gives the home order the code uses; the README, quick start, troubleshooting, changelog, help and man all describe the pool-down refusal with `codeo serve remove <name>`, and the troubleshooting entry quotes the line `go` prints (`templates/containers/.devcontainer/codeo:2970-2983`). The added text has no issue numbers, "now" or "no longer". Two statements are untrue on the fallback path: the README's "prints three lines on stdout and nothing else" and the `cmd_go` header comment (F13).

#### Review

The reviewer ran on opus (`QC review: #405 round 2 whole branch`). It found no Critical defect and two Important ones, F13 and F14, both verified against the code by this pass (old code at `254a593`-era `codeo:2991` ran the call with `>&2` and no stderr capture; the new call at `codeo:2971` has neither). Its minor items are F15-F19. Quoted in plain text, its verdict was "Not ready to merge", for F13 and F14.

#### Findings

Round 1's findings: F1 (blocking in round 1) — fixed by `3b086c0` and `7cb8173` (message, exit 127, tests) and the pages of `5e12acb`, `9066189`, `7c56c6a`; F2 (blocking in round 1) — fixed by `5e12acb`; F3 (blocking in round 1) — fixed by `9066189`; F5, F6, F8, F9, F10 (part) and F12 are fixed by the same commits; F4 passed in this pass's full run. F7 and F11 stay left out (Q14).

**F13 — blocking, `/codeo:implement`'s.** `go`'s local fallback prints `codeo issue`'s stdout on `go`'s own stdout. Task 1's rewrite of `go_start_container` (`templates/containers/.devcontainer/codeo:2971`) dropped the `>&2` the call had (`CODEO_ISSUE_QUIET_POOL_NOTE=1 "$BASH" "${BASH_SOURCE[0]}" "${issue_args[@]}" 2>"$errf"`); the plan asked only for the stderr to be captured and still relayed. `codeo-container.sh issue` writes to stdout (`docker run -d` prints the container id, `run_start`, `track_confirm`, `docker build`, `ensure_container`'s `docker start`), so on the ordinary host with no service and no pool, `codeo go 5` prints a container id and the start script's output before `container:`, `branch:` and `host:`. `.devcontainer/README.md:366` and the `cmd_go` header comment promise three lines and everything else on stderr. The tests miss it because the stubs print nothing to stdout. Cause: the dropped redirect; the code does not do what the plan and the README say. The fix is to put `>&2` back and add a case whose stub prints to stdout.

**F14 — blocking, `/codeo:implement`'s.** The fallback's progress is held back until the command exits. The same call, and the `home-launch.sh` call above it, now send stderr to a temp file that is printed only after the command ends (`codeo:2950-2951`, `:2971-2972`). `codeo-container.sh` sends the BuildKit log to stderr, so the first container build (minutes) shows nothing and `go` looks hung, after the branch is already pushed; the old fallback streamed it. Cause: capturing stderr for the "did not answer" lookup instead of copying it as it arrives. The fix is to copy stderr to the terminal as it is produced (`tee` through a process substitution) and keep the file for the lookup, and to do the same where the pool path's `home-launch.sh` output is captured, or to say in the dossier why that stays hidden (F7 left it out for round 1).

**F15 — non-blocking, `/codeo:implement`'s.** The refusal ends "mark it Ready" even when `board.statuses.ready` has another name (`codeo:3060`, pinned by `t_go_custom_ready_name_is_named_in_the_refusal`).

**F16 — non-blocking, `/codeo:implement`'s.** The `go` help and man list seven steps; `leases` is the eighth (`codeo:553`).

**F17 — non-blocking, `/codeo:implement`'s.** With a pool but a host clone as the home, `home-launch.sh` runs on the host, exits 3, and the container starts locally with the pool note suppressed (`codeo:1661`); the quick start (line 116) and `docs/setting-up.md:193` say `go` starts it on a pool host without that qualification.

**F18 — non-blocking, `/codeo:implement`'s.** When `CODEO_HOME_CLONE` is set but is not a home checkout, `home_pick`'s message ends "or set CODEO_HOME_CLONE" and does not say that unsetting it lets the home container be used.

**F19 — non-blocking, `/codeo:implement`'s.** The README's `go` flowchart lacks the exit-127 path and the pool-down refusal; and the close overlay's `codeo done` advice does not warn that it needs the branch gone from origin (the same cause as F11, left out).

No issue was filed by this pass.

#### Routing

Two blocking findings, both the code's and neither the plan's (the plan said to relay the fallback's stderr and Q12 kept the refusal; neither asked for stdout or buffered output). Back to `/codeo:implement` for F13 and F14; F15-F19 may ride along or wait.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-15

Graded base: 254a59359ec4ba5efb6e24944ba9b2fe976b782b

`sync-main.sh --abort-on-conflict` → exit 0, "the branch already contains origin/main", so no `Behind:` line. Graded head: `2d2492b` (fix commit `8da9791`, dossier). `overlap.sh 405` → nothing printed.

#### Commands and output

- `bash scripts/containers.sh --check` → exit 0.
- `bash tools/man-embed.sh --check` → exit 0.
- `bash tools/shellcheck.sh` → exit 0.
- `scope.sh origin/main HEAD` → `suite.shell=true` (unclassified paths: the dossiers, `changelog.d/405.md`, `templates/containers.manifest`, the launcher, `codeo-container.sh`, `codeo.1` and the two overlays under `templates/containers/`).
- `overlap.sh --outside 405` → exit 0, nothing printed.
- `overlay.sh qc invariants-extra` and `wiki-rules` → exit 3 (no further rules); no invariants file and no shared environment, so step 9 does not apply.
- Build: the `shell` suite's `build` is `true`; exit 0.
- Full suite `bash tests/run.sh` → **exit 0**, `all cases passed`.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | No host clone, no host `claude`: `go` and `done` succeed by running in `codeo-<owner>-home` | met | `t_go_runs_in_the_home_container`, `t_done_runs_in_the_home_container`, `t_go_uses_the_claude_in_the_home_not_the_host`. |
| 2 | Ready-only gate: Backlog, none, unset refused before `claude`, naming the status and `/codeo:triage`; Ready starts | met | `t_go_refuses_a_card_that_is_not_ready` and the other board cases in `tests/codeo-command-go-done-serve.test.sh`. |
| 3 | With a pool, `go` starts on the next healthy host and prints host and container | met | `go_start_container`; `t_go_starts_the_container_through_home_launch`, `tests/home-launch.test.sh`, `t_go_fallback_names_an_unanswering_pool_host`. |
| 4 | Explicit `CODEO_HOME_CLONE`, or a home checkout in the current directory with no container, still works | met | `home_pick`; `t_done_precedence_explicit_clone_beats_the_container`, `t_done_uses_the_current_directory_without_a_container`, `t_go_with_the_current_directory_as_the_home`. |
| 5 | `/codeo:close` recommends `codeo done <N>` for finished issues, `codeo rm <N>` kept for stash/abandon | met | `templates/containers/.codeo/overlays/close.md`; `tests/close-removal.test.sh`. |
| 6 | `docs/quickstart.md` is home-container-first with no contradictory host-clone requirement | met | `docs/quickstart.md`; `tests/quickstart.test.sh`. |
| 7 | The three commands pass, with tests for container-delegated `go`/`done`, the Ready gate, pool scheduling and host-clone fallback | met | The three commands exit 0 this pass; the fallback's stdout contract is now pinned by `t_go_fallback_keeps_stdout_clean_and_streams_stderr`. |

#### Documentation check

The round-3 change touches no page. The README's "three lines on stdout and nothing else" is true again for the local fallback (`codeo:2971` sends both streams of `codeo issue` to stderr; the new test stubs stdout and stderr and asserts stdout is exactly `container:`, `branch:`, `host:`). One sentence in `docs/setting-up.md` is loose (F22). The added text has no issue numbers, "now" or "no longer".

#### Review

The reviewer ran on opus (`QC review: #405 round 3 whole branch`). It found no Critical defect and three Important ones, all on the pool path or its edges and none in the round-3 change; this pass re-classified them below. Quoted in plain text, its verdict was "not ready to merge" for the pool-path items. It confirmed F13 and F14 are fixed (the fallback streams through `tee`).

#### Findings

Round 2's F13 (blocking in round 2) and F14 (blocking in round 2) — fixed by `8da9791`; this pass read the one-line change and its test, and the new test fails on the old code.

**F20 — non-blocking, `/codeo:implement`'s (same as round 1's F7).** `go` captures `home-launch.sh`'s stdout (the remote build log) and holds its stderr until it exits, so a first pool start shows nothing for minutes and a failed one shows a single line (`codeo:2951-2957`). The reviewer called it Important; it is the item the engineer chose to leave out (`plan.md` Q14 a), the contract on stdout holds, and it is not a regression of the round-3 fix. Not blocking.

**F21 — non-blocking, `/codeo:plan`'s.** `home-launch.sh` exits 3 (`no host answered`) also when every pool host answers but refuses the start (`pdown` 2 or 3), so `go` then starts on this machine and ends with `host: local`; the refusal lines stay on stderr. `plan.md` Q12 settled the fallback and the refusal only for a host that did not answer the lookup; a refused start was not part of it. The output says `host: local` honestly, so the change is not wrong as planned.

**F17 (recap, non-blocking)** — extended by the reviewer's third point: with a host clone as the home, or a home volume with no `pool.conf`, `home-launch.sh` exits 3 without trying the pool and the container starts locally with the pool note suppressed (`codeo:1661`).

**F22 — non-blocking, `/codeo:implement`'s.** `docs/setting-up.md` says `go` and `done` both run `claude` in the home container (`done` does not), and says `go` starts on "the pool" without "when there is one".

Smaller points from the reviewer, none blocking: the `find_container` failure says "see the line above" when no specific line precedes it; `go_name` comes from the host's `gh` login, not the serve host's `started <name>`; a home clone older than template 12 would start the container twice; a single-host service that does not answer falls back to the controller. F15, F16, F18, F19 stand from round 2.

No issue was filed by this pass.

#### Routing

No blocking finding. The two defects round 2 found are fixed and graded on a green full suite, and every criterion is met. The remaining findings are left to the engineer and `/codeo:triage`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-14 — Q1 raised (overlap with #427) · cost: codeo 1.1.1 · 1m · opus-5-5 223k in + 1.2M cached / 4k out · time: model 0m37s · tools 0m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m49s · on linux-x86_64
- 2026-12-15 — graded round 1: back to /codeo:plan (F1, F2 blocking plan; F3 blocking implement) · cost: codeo 1.1.1 · 32m · opus-5-5 172k in + 5.2M cached / 33k out · sonnet-5-5 258k in + 6.3M cached / 20k out · time: model 25m14s · tools 6m32s · network 0m00s · engineer 0m00s · idle 0m00s · wall 31m46s · on linux-x86_64
- 2026-12-15 — round 2 graded: back to /codeo:implement (F13, F14) · cost: codeo 1.1.1 · 10m · opus-5-5 408k in + 7.3M cached / 38k out · sonnet-5-5 251k in + 1.6M cached / 7k out · time: model 8m26s · tools 1m37s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m03s · on linux-x86_64
- 2026-12-15 — round 3 graded: clear, forward to /codeo:close (no blocking finding; F20-F22 non-blocking) · cost: codeo 1.1.1 · 9m · opus-5-5 260k in + 4.1M cached / 22k out · sonnet-5-5 162k in + 738k cached / 2k out · time: model 7m53s · tools 1m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 8m59s · on linux-x86_64
