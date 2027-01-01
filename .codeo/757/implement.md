# Issue #757 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/757 |
| Branch | `fix/757-fix-update-pool-update-can` |
| Updated | 2027-01-01 |

## Where this stands

Round 4 built. Next: `/codeo:qc`.

## Questions

None.

## Notes

- Later work, not filed: `tests/agy-spike-fixtures.test.sh` case F29 (`item_env workspace fallback removes $work/.agents`) fails on a clean `origin/main` checkout in this container; it passed in the last two full runs on this branch, so it looks intermittent.
- Later work, not filed: no test covers `-q --check` hiding a worker's stderr or the HOME-unset completion note.

- Later work, not filed: the behind hint (`codeo update --host local`) looks up a worker's `codeo` without `serve.conf`'s `path=`, so it can name another install than a pool update updates.

## Outcome

Built as planned, in four tasks:

- A pool controller finds a worker's `codeo` on its login `PATH` first, then `~/.local/bin` and the Homebrew directories.
- A worker is counted updated or unchanged only when the version it reports after the update is the requested tag.
- A worker's failed steps reach the controller, under `-q` too.
- Documentation changed: `docs/updating.md`, `.devcontainer/README.md`, `codeo.1`, `codeo help update`, `changelog.d/757.md`.

**Build result.** Each configured suite's build command (`true`) exits 0; `containers.sh --check` exits 0. No shared environment.

**Deviations from the plan.**

- `tests/codeo-command-update-2.test.sh` changed (one assertion of the sent command). It is outside `plan.md`'s footprint, and #758 also changes that file: `overlap.sh` prints `758 tests/codeo-command-update-2.test.sh`. `qc-verdict` needs the footprint to list it, which is `/codeo:plan`'s to add.
- Test helpers differ from the plan's listing: the fake `codeo`'s version parsing was wrong, and the fake login shell sets an absolute `PATH` so that no real `codeo` can be reached.
- The documentation says two things the plan's facts did not: a failed host plugin update can fail a worker (both engines, or an unverifiable `install.sh`), and a rerun does not repeat a `plugins.sh did not finish` line.
- Commits made here are authored `x <x@x>`, from this container's global git config.

**Not tried.** No real worker and no macOS host. On an Apple Silicon worker whose login `PATH` puts `/bin` before Homebrew only, the new order would run `codeo` under bash 3.2 (from the final review's reading of the code).

### Round 2

2027-01-01
(after plan.md round 2)

Tasks 5-7 built: 27033e7a and 192cc1f8 (Task 5), 17ffa8cf (Task 6), 67117c1e and e308c8f8 (Task 7).

- A worker's `codeo` is looked up in the `serve.conf` `path=` directories, the login `PATH`, then the three install directories, and run with those directories first on `PATH`.
- The home container's sync notes on a remote run have a test.
- Documentation changed: `docs/updating.md`, `.devcontainer/README.md`, `codeo.1`, `codeo help update`, `changelog.d/757.md`.

**Build result.** Each configured suite's build command (`true`) exits 0; `containers.sh --check` exits 0; `overlap.sh --outside` prints nothing. No shared environment.

**Deviations from the plan.**

- Task 7 item 4 and Q7 rested on a wrong premise: the current updater cannot install a release older than v1.0.12 (no `codeo-host.sh`), so no version is ever unreadable. The pages say such a worker keeps its `codeo` and is reported `failed: codeo update exited 1`. No code change, as Q7 chose.
- Task 7 item 2 was imprecise: v1.15.0 reports a failed plugin update under `-q`, and the pages say so.
- With no `codeo` anywhere the command falls back to the bare name, so a `set -e` login profile still reports `codeo not found on its PATH`.

**Not tried.** No real worker and no macOS host; `tests/run.sh` and `mac-check.sh` were not run. The new no-codeo case passes without testing anything on a machine with `codeo` in `/usr/local/bin` or `/opt/homebrew/bin`.

### Round 3

2027-01-01
(after plan.md round 3)

**Built.** Plan Tasks 8-10: `63d9030c` (a worker's `codeo` is found with `type -P`, F11, F14, F15), `fe7d9b73` (`tests/update-live.sh` uses the updater's lookup, F10), `bdfffcdd` (documentation, F12, F13), then `ef82d170` (three minor findings of the review: help wrapping, the `upd_remote` comment, the live script's header).

**Base merge.** `sync-main` conflicted with #758 in `.devcontainer/codeo`, `templates/containers.manifest` and `templates/containers/.devcontainer/codeo`: only the template revision stamp and its manifest line. Resolved by restamping (`37cc0d2a`). `also changed on main` with this branch's files: `docs/updating.md`, `tests/codeo-command-update-2.test.sh`, `tests/codeo-command-update-3.test.sh`; both test files passed on the merged tree.

**Documentation changed.** `docs/updating.md`, `.devcontainer/README.md`, `codeo.1`, `codeo help update`.

**Build result.** Every suite's build exits 0; `containers.sh --check` and `tools/shellcheck.sh` exit 0; `overlap.sh --outside` prints nothing. `tests/run.sh` and `tests/mac-check.sh` were not run.

**Deviations.**

- The drift-check sentence says what the code does: a worker with one `codeo` in a `path=` directory and another outside them can be named as behind.
- One implementer for the three tasks and one review of the round, not one per task.

**Noted, not fixed.**

- `codeo-pool.sh` adds no install directories, so a worker's `codeo` found only there is updated but the pool scripts cannot run it.
- A worker whose only `codeo` is in a `path=` directory is reported by the drift check as `could not check pool worker <name>` (by reading, not run).

### Round 4

2027-01-01
(send-back from qc.md round 3)

**Built.** F16 held: line 6103 of `.devcontainer/codeo`, in the comment above `upd_remote`, was 122 columns. `afc00c49` moves one word to the next line in the template; the copy, the stamp and the manifest follow. No code change. Done in the session, with no subagent.

**Base merge.** None: the branch already contained `origin/main`.

**Documentation changed.** None.

**Build result.** Every suite's build exits 0; `containers.sh --check` exits 0; `overlap.sh --outside` prints nothing. To check the fix, `bash tests/codeo-command.test.sh` (all cases passed) and `tools/shellcheck.sh` (exit 0) were run. `tests/run.sh` and `tests/mac-check.sh` were not run.

**Deviations.** None. F17-F21 are non-blocking and routed to `/codeo:plan`; none was worked on in this round.

## Log

- 2026-12-31 — implemented: 4 tasks, build ok · cost: codeo 1.15.0 · 165m · sonnet-5-6 1.5M in + 20.9M cached / 127k out · time: model 87m13s · tools 1m16s · network 0m00s · engineer 76m06s · idle 0m00s · wall 164m35s · on linux-aarch64
- 2027-01-01 — implemented round 2: 3 tasks, build ok · cost: codeo 1.15.0 · 56m · sonnet-5-6 517k in + 12.8M cached / 78k out · time: model 55m22s · tools 0m53s · network 0m07s · engineer 0m00s · idle 0m00s · wall 56m22s · on linux-aarch64
- 2027-01-01 — round 3 implemented (Tasks 8-10) · cost: codeo 1.15.0 · 120m · fable-5-2 325k in + 701k cached / 4k out · opus-5-6 443k in + 2.1M cached / 21k out · sonnet-5-6 1M in + 25.9M cached / 133k out · time: model 84m45s · tools 5m34s · network 1m42s · engineer 27m37s · idle 0m00s · wall 119m38s · on linux-aarch64
- 2027-01-01 — implemented round 4: F16, one comment line, build ok · cost: codeo 1.15.0 · 2m · sonnet-5-6 143k in + 811k cached / 4k out · time:  · time: model 0m28s · tools 1m41s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m09s · on linux-aarch64
