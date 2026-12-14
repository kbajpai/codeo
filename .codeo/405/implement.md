# Issue #405 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/405 |
| Branch | `feat/405-make-codeo-home-single-home` |
| Updated | 2026-12-14 |

## Where this stands

Round 1 is built. All nine tasks of the plan (`docs/plans/2026-12-14-home-container-single-home-405.md`) are done, task-reviewed and passed a whole-branch review; the shell suite's build is `true` and exits 0. Nothing is open: Q1 (overlap with #427) is answered, proceed and coordinate. Next is `/codeo:qc`.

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

## Log

- 2026-12-14 — Q1 raised (overlap with #427) · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 754k cached / 1k out · time: model 0m20s · tools 0m13s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m33s · on linux-x86_64
- 2026-12-14 — implemented: 9 tasks, 22 commits, build `true` ok · cost: codeo 1.1.1 · 133m · sonnet-5-5 1.9M in + 47.9M cached / 255k out · time: model 129m41s · tools 2m39s · network 0m00s · engineer 0m30s · idle 0m00s · wall 132m50s · on linux-x86_64
