# Issue #405 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/405 |
| Branch | `feat/405-make-codeo-home-single-home` |
| Updated | 2026-12-14 |

## Where this stands

Round 3 is built: the two blocking findings of `qc.md` round 2 (F13, F14) are fixed in `8da9791`; the shell suite's build is `true` and exited 0. Nothing is open. The next step is `/codeo:qc`, which must re-run the full suite.

## Questions

### Q1 — Overlap with #427 on `tests/cmd-mode.test.sh`

**Why it matters:** #427 (`fix/427-fix-red-macos-ci-job`, assignee kbajpai, at init, waiting on its own Q6) lists `tests/cmd-mode.test.sh` in its footprint, and this plan's Task 1 adds seven `exec_*` cases to it and registers them in its `cases=( … )` array. #427 is fixing that file for macOS (BSD tools), so both branches edit the same file and the `cases` array is the likeliest conflict. Neither branch has changed a file yet, so nothing can be diffed. `overlap.sh` printed `427<TAB>tests/cmd-mode.test.sh`. #427's own footprint already says `beside #405 — tests/cmd-mode.test.sh (Q5, Q6)`.
**Options:** proceed and coordinate · sequence after #427 · re-scope.
My pick: proceed and coordinate. The new cases are appended functions plus array entries, #427's edits are portability fixes inside existing cases, and #427 has already chosen to go beside this branch; whoever merges second rebases.

**Answer:**
Proceed and coordinate.

## Notes

## Outcome

### Round 1

2026-12-14

**Built.** Nine tasks, each by its own sonnet implementer with a sonnet task review, then one whole-branch review (sonnet, per implement-06) and one fix wave with a scoped re-review. The branch is 22 commits ahead of `main`: 35 files, +1781 −384.

1. `codeo-container.sh exec home <cmd…>` runs a command in the home container, starts it when stopped, and keeps `docker start` off stdout (one fix round).
2. `home-launch.sh`: `CODEO_LAUNCH=caller` makes `start` print `home-launch: left to the caller` and exit 3; a successful start prints `home-launch: started on <name>` on both the pool and single-host paths.
3. `home_pick`, `home_exec`, `home_root` in the launcher, in the Q1 order (explicit `CODEO_HOME_CLONE`, then the home container or the legacy `codeo-home`, then a current directory with role `home`, then stop); `codeo done` runs in the home.
4. `codeo go` runs in the home: Ready-only gate with no Backlog promotion, lease notes on stderr, init with `CODEO_LAUNCH=caller`, container started by `home-launch.sh` with a local `codeo issue` fallback on exit 3, three stdout lines (`container|sandbox`, `branch`, `host`).
5. `codeo issue`: a note when it starts locally on a controller with `pool.conf`, and a refusal when a pool host already holds #N.
6. Close overlay recommends `codeo done <N>` for finished closes and the volume rule widens to `codeo-<slug>-<N>`; init overlay learns `left to the caller` (project and template copies).
7. Pages: `docs/quickstart.md` (five steps, home container first, host-clone section last), `docs/first-workflow.md`, `docs/home-checkout.md`, `lib/issue-start.md`.
8. Pages: `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md` (entry count 44 → 45, one fix round); the README's pool paragraph no longer says `codeo go` stays on the host.
9. Help text and man page for `go`, `done`, `issue` and `CODEO_HOME_CLONE`; man page embedded, manifest stamped, `changelog.d/405.md`.
10. Fix wave after the whole-branch review: `go`'s fallback to `codeo issue` no longer prints the pool note; the no-`started on` hint points at `codeo shell`/`codeo list`; `gh` named in the README; the `cmd_done` comment and the "when a board is configured" help wording corrected.

**Documentation pages changed:** `docs/quickstart.md`, `docs/first-workflow.md`, `docs/home-checkout.md`, `lib/issue-start.md`, `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, the man page and the in-script help.

**Build:** the `shell` suite's build is `true`; it exited 0. Configured proofs the implementers ran per task passed, and at the end `bash scripts/containers.sh --check`, `bash tools/man-embed.sh --check` and `bash tools/shellcheck.sh` exit 0. The full `bash tests/run.sh` was green apart from one stale entry count (fixed in `6fe7890`) and, in the last run under load, a timing assertion in `wiki-fingerprint` that passes on its own (re-run, exit 0). Grading is `/codeo:qc`'s.

**Deviations from the plan:**
- Task 9's `git add -A` was replaced by staging every file by name (ruling), so no dossier or scratch file rode in a commit.
- `codeo done` prefixes a bad explicit-clone message with `done:` (Task 3).
- Existing tests changed because behaviour changed: `t_go_runs_the_steps_in_order`, `t_go_none_and_unset_cards_are_set_to_ready`, `t_go_moves_the_card_only_from_backlog`, `t_go_custom_backlog_name_is_still_moved` and `t_go_refusal_names_the_configured_names` rewritten for the Ready-only gate; `t_no_pool_file_behaves_as_before` expects the new `started on` line; `t_home_clone_env_wins_over_cwd` expects the nothing-found line; four go tests set `hl_rc=3` to reach the fallback; the old `^codeo-[0-9]+$` needle in `tests/close-removal.test.sh` became the new regex.
- The quick start has five steps, not six: removing the plugin step renumbers the rest, and the one inbound anchor (`.devcontainer/README.md`) was fixed.
- A leak of codeo's name in a launcher template comment (Task 3) was found by `tests/run.sh containers` during Task 6 and fixed in `d1083ab`.
- Overlap with #427 on `tests/cmd-mode.test.sh` (Q1) and with #417 on `docs/troubleshooting.md` and `tests/readme.test.sh`: proceed and coordinate; edits stay inside the named sections.

**Left for later (not blocking):** `.codeo/overlays/cleanup.md` still prints `codeo rm {N}` (named under *Not in this plan*; not filed yet, per the engineer); `.codeo/overlays/close.md` stash and abandon paragraphs still say "the `codeo-home` container" (pre-existing); the whole-branch review's remaining minors (test naming, weak tokens, untested `--rebuild` on holder 3/4) were left.

### Round 2

2026-12-15
(send-back from qc.md round 1)

Plan: `docs/plans/2026-12-15-home-container-single-home-405-round-2.md` (six tasks, all done, each task-reviewed, then one whole-round review).

**Merged from main first.** `sync-main.sh` merged `origin/main` (1 commit, #427's macOS CI change). It also changed `tests/cmd-mode.test.sh`, a file this branch edits; the two edits are in different functions, the merge was clean, and `bash tests/run.sh cmd-mode` passes on the merged tree. `overlap.sh 405` printed nothing.

**Built.**
1. `go`'s container step names the cause when its local fallback fails because a pool host did not answer (`a pool host did not answer (<names>): retry with codeo issue <N> <branch> once it does, or drop it from the pool with codeo serve remove <first>`); any other failure keeps the old line (F1, Q12).
2. A home with no `home-launch.sh` (exit 127) starts locally after one stderr note; two new `go` tests: the current directory as the home, and `claude` only in the home (F6, F10).
3. Five pages and the pinned tests say `go` needs no host clone and no host `claude`, linking the quick start's prerequisites; the README's `container:` example is `codeo-<owner>-<N>` (F2, F12, Q13).
4. `docs/setting-up.md` gives the home order the code uses; the `jq` parenthetical in `docs/troubleshooting.md` holds only for a clone home; a new troubleshooting entry for the pool-down line (count 45 → 46); `host:` has its three meanings in the README and the quick start (F3, F5, F8, F1).
5. Help and man for `done`, `go` and `issue` say what they do in the home, what `host:` is, and that a pool host that did not answer stops the local start (F9).
6. `changelog.d/405.md`; help and man wording tidied; stamped in order (`containers.sh --force`, `man-embed.sh`, `containers.sh --stamp`, `--force`).

**Documentation pages changed:** `docs/quickstart.md`, `docs/first-workflow.md`, `docs/home-checkout.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, `.devcontainer/README.md`, `lib/issue-start.md`, the man page and `codeo help`.

**Build:** the `shell` suite's build is `true`; it exited 0. At the end of Task 6 the implementer's `bash tests/run.sh` exited 0 after a re-run (the first run failed `codeo-help`, from a rewording of mine fixed in the same task, and `wiki-fingerprint`, a load-dependent failure that passes alone); `containers.sh --check`, `man-embed.sh --check` and `shellcheck.sh` exited 0. The grading suite run is `/codeo:qc`'s.

**Deviations from the plan:**
- `docs/setting-up.md` line ~193 also points at the quick start's prerequisites instead of listing host tools (a Task 3 review note, folded into Task 4).
- The Task 5 help wording was reworded in Task 6 (a reviewer found it circular), with one test needle changed to the same facts.
- `tests/readme.test.sh` lost its old assertion that listed `gh` among the host's needs, replaced by the `no host clone` / `no host claude` / link checks.

**Parked minors (non-blocking):** `docs/troubleshooting.md:48` mentions `codeo serve hosts` only to say it lists; the 127 test does not count the notes; the `host:` and pool-down assertions are loose; the 127 note follows bash's own "No such file" line; one help line in `go` is longer than its neighbours.

**Left for later (not blocking):** F4, F7 and F11 from `qc.md` round 1, and `.codeo/overlays/cleanup.md`'s `codeo rm {N}`; none is filed. No environment is configured, so there is no deploy.

### Round 3

2026-12-15
(send-back from qc.md round 2)

`sync-main.sh` reported the branch already contains `origin/main`; `overlap.sh 405` printed nothing.

**Checked against the code first (`superpowers:receiving-code-review`).** F13 and F14 both hold: the fallback call in `go_start_container` had lost the original `>&2` and sent stderr to a temp file that was printed only after the command exited. F15-F19 are non-blocking and are not taken (see below).

**Built.** One fix task, committed as `8da9791`: the fallback `codeo issue` now runs as `{ CODEO_ISSUE_QUIET_POOL_NOTE=1 "$BASH" "${BASH_SOURCE[0]}" "${issue_args[@]}" >&2; } 2>&1 | tee "$errf" >&2 || rc=${PIPESTATUS[0]}`, so both of its streams reach stderr as they arrive, `go`'s stdout stays the three lines, a copy is kept for the "did not answer" lookup, and `rc` is `codeo issue`'s own status (the launcher runs with `pipefail`). New test `t_go_fallback_keeps_stdout_clean_and_streams_stderr` (a stub that prints to stdout and stderr; it failed before the change); `tee` added to the test fixture's tool list. The launcher template stamp moved to 107 and the manifest was re-stamped in order.

**Documentation pages changed:** none (the README's three-line stdout promise is true again).

**Build:** the `shell` suite's build is `true`; it exited 0. The implementer's full `bash tests/run.sh` exited 0, and `containers.sh --check`, `man-embed.sh --check` and `shellcheck.sh` exited 0. The grading run is `/codeo:qc`'s.

**Deviations from the plan:** none. The task is outside the plan's six tasks; it is the code correction `qc.md` round 2 asked for, within Task 1's intent (relay the fallback's stderr). The fix commit was read by the controller instead of a separate reviewer dispatch: it is a one-line change plus a test.

**Left for later (not blocking):** F15-F19 from `qc.md` round 2 (the refusal's "mark it Ready" with a custom column name; `leases` missing from the help's step list; the pool note suppressed with a host-clone home; the `CODEO_HOME_CLONE` error advice; the README flowchart's 127 and pool-down paths); the pool path's capture of `home-launch.sh` output (F7 from round 1); F4 and F11; `.codeo/overlays/cleanup.md`'s `codeo rm {N}`. None is filed.

## Log

- 2026-12-14 — Q1 raised (overlap with #427) · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 754k cached / 1k out · time: model 0m20s · tools 0m13s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m33s · on linux-x86_64
- 2026-12-14 — implemented: 9 tasks, 22 commits, build `true` ok · cost: codeo 1.1.1 · 133m · sonnet-5-5 1.9M in + 47.9M cached / 255k out · time: model 129m41s · tools 2m39s · network 0m00s · engineer 0m30s · idle 0m00s · wall 132m50s · on linux-x86_64
- 2026-12-15 — round 2: 6 tasks, 6 commits, build `true` ok · cost: codeo 1.1.1 · 56m · sonnet-5-5 924k in + 15.9M cached / 85k out · time: model 51m08s · tools 0m32s · network 0m00s · engineer 4m21s · idle 0m00s · wall 56m01s · on linux-x86_64
- 2026-12-15 — round 3: F13, F14 fixed (1 task, 1 commit), build `true` ok · cost: codeo 1.1.1 · 19m · sonnet-5-5 171k in + 5.2M cached / 16k out · time: model 19m12s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 19m18s · on linux-x86_64
