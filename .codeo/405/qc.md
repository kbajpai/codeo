# Issue #405 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/405 |
| Branch | `feat/405-make-codeo-home-single-home` |
| Updated | 2026-12-14 |

## Where this stands

Round 1 is graded and sent back to `/codeo:plan`. Q1 (overlap with #427) is answered, proceed and coordinate. Three blocking findings: F1 and F2 are the plan's (a local fallback the plan's own Task 4 and Task 5 make impossible when a pool host is down, and a pinned "needs only the codeo command and Docker" sentence that is untrue), F3 is `/codeo:implement`'s (a wrong home order in `docs/setting-up.md`). A plan round must settle F1 and F2; `/codeo:implement` then fixes F3 and the non-blocking items worth taking.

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

## Log

- 2026-12-14 — Q1 raised (overlap with #427) · cost: codeo 1.1.1 · 1m · opus-5-5 223k in + 1.2M cached / 4k out · time: model 0m37s · tools 0m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m49s · on linux-x86_64
- 2026-12-15 — graded round 1: back to /codeo:plan (F1, F2 blocking plan; F3 blocking implement) · cost: codeo 1.1.1 · 32m · opus-5-5 172k in + 5.2M cached / 33k out · sonnet-5-5 258k in + 6.3M cached / 20k out · time: model 25m14s · tools 6m32s · network 0m00s · engineer 0m00s · idle 0m00s · wall 31m46s · on linux-x86_64
