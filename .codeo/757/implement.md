# Issue #757 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/757 |
| Branch | `fix/757-fix-update-pool-update-can` |
| Updated | 2027-01-01 |

## Where this stands

Round 2 (Tasks 5-7) is built, reviewed and committed. Next: `/codeo:qc`.

## Questions

None.

## Notes

- Later work, not filed: `tests/agy-spike-fixtures.test.sh` case F29 (`item_env workspace fallback removes $work/.agents`) fails on a clean `origin/main` checkout in this container; it passed in the last two full runs on this branch, so it looks intermittent.
- Later work, not filed: two help and docs wording points left from review (the `PATH` sentence omits serve.conf's `path=`; the man page's `-q` option entry does not mention the controller exception; one help line is 134 columns).
- Later work, not filed: no test covers the running-home-container sync note, `-q --check` hiding a worker's stderr, the HOME-unset completion note, or `hash -r` behaviourally.

The behind hint (`codeo update --host local`) looks up a worker's `codeo` without `serve.conf`'s `path=`, so it can name another install than a pool update updates; file it as its own issue later.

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

## Log

- 2026-12-31 — implemented: 4 tasks, build ok · cost: codeo 1.15.0 · 165m · sonnet-5-6 1.5M in + 20.9M cached / 127k out · time: model 87m13s · tools 1m16s · network 0m00s · engineer 76m06s · idle 0m00s · wall 164m35s · on linux-aarch64
- 2027-01-01 — implemented round 2: 3 tasks, build ok · cost: codeo 1.15.0 · 56m · sonnet-5-6 517k in + 12.8M cached / 78k out · time: model 55m22s · tools 0m53s · network 0m07s · engineer 0m00s · idle 0m00s · wall 56m22s · on linux-aarch64
