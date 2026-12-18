# Issue #403 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/403 |
| Branch | `feat/403-auto-fast-forward-home-checkout` |
| Updated | 2026-12-17 |

## Where this stands

Round 1 is graded and clear: no blocking finding. Ten non-blocking findings are recorded below for `/codeo:triage`. The next step is `/codeo:close`.

## Questions

None.

## Notes

Non-blocking findings are recorded in the round. The project has no invariants file, no `qc/invariants-extra` or `qc/wiki-rules` overlay (exit 3 both) and no shared environment (`.environment.resource` absent, so step 9 does not apply). Findings F1-F9 are follow-up work that no issue covers yet; they are promised here with no issue number for `/codeo:triage` to collect.

## Outcome

### Round 1 — 2026-12-17

Graded base: 6d7dad7a456ec3264dcbac334114c1dcd267d034

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0, so no `Behind:` line and no `also changed on main:` lines). `overlap.sh 403`: no output, exit 0. `overlap.sh --outside 403` printed two paths, exit 0:

```
tests/containers.test.sh
tests/fixtures/codeo-command-lib.sh
```

Both are test files the plan's code tasks needed (the manifest count 18 to 19 after `home-sync.sh` joined the manifest; the `done_setup`/`cm_run` fixture changes the go/done tests need). The footprint left them out; first-round plan, so non-blocking (F8).

`scope.sh origin/main HEAD`:

```
suite.shell=true
```

(with the unclassified-paths note: dossiers, `changelog.d/403.md`, `templates/containers.manifest` and the `templates/containers/**` sources.) The diff plainly alters shell code, so the suite runs whole.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (whole, 23:24:05 to 23:44:56 UTC): exit 1, one failing file.

```
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: review.test.sh
```

Cause (Phase 1): the test builds an `rm` shim from `command -v rm`, which in this container is the harness's rm-guard wrapper, so the shim exits 127. The branch changes no review or agy file, and the same case fails the same way on a clean `origin/main` worktree (run during this pass: `want [15] got [127]`). Pre-existing and environmental, so out of scope (qc-02) and not blocking (F10).

**Criteria**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Clean, behind: `codeo shell home` and `codeo home` fast-forward, one concise line | met | `home-sync.sh` (`merge --ff-only`, then `home: fast-forwarded <base> (<old7> → <new7>)`); `tests/home-sync.test.sh` `case_ff_clean_behind`; `tests/cmd-mode.test.sh` `home_syncs_before_start_script`, `shell_home_syncs_then_opens` |
| 2 | Clean, current: no noisy output | met | `case_already_current_is_silent` (empty stdout, status 0). Exception: F2 (macOS host with neither `timeout` nor `gtimeout`) |
| 3 | Dirty, ahead or diverged: nothing modified, one non-fatal notice | met | `case_dirty_tracked_is_skipped` (no fetch ran, snapshot of HEAD, branch ref, status and diff checksum unchanged), `case_ahead_is_skipped`, `case_diverged_is_skipped`. A fetch moves only `refs/remotes/origin/<base>` and `FETCH_HEAD`, which `docs/home-checkout.md` discloses; the reviewer and this pass read the criterion as protecting the worktree, index, HEAD and local branches |
| 4 | Unreachable or timed-out origin: still succeeds, within the bound | met | `case_offline_unreachable_origin`, `case_fetch_timeout` (stub exit 124, `timeout 3 git … fetch`), `t_sync_failure_does_not_stop_go`, `sync_failure_is_not_fatal`; the real clock bound is exercised only through a stub (F8) |
| 5 | In the container, a moved `plugin.ref` or `plugin.sha` runs `plugins.sh` | met | `case_pin_moved_runs_plugins_in_container` (ref move and sha-only move), `case_pin_unchanged_or_no_plugins_flag_or_host`, `open_home_syncs` |
| 6 | Home skills see the synced base without a manual pull | met | the `## role-guard` sentence in `.codeo/overlays/{init,triage,wiki,cleanup,issue}.md` and the four seeds, pinned verbatim and in position by `tests/home-sync-overlays.test.sh`. `wiki` has no seed overlay (F6), but `wiki.sh` reads `origin/<base>` itself |
| 7 | `containers.sh --check` and `tests/run.sh` pass, with tests for fast-forward, current, dirty, diverged, offline and pin refresh | met | `containers.sh --check` and `man-embed --check` exit 0 (shown at implement and again by the whole-branch review); all six named cases exist in `tests/home-sync.test.sh`; the suite's only failure is F10, identical on `origin/main` |

**Documentation.** `docs/home-checkout.md` (new section, table, mermaid), `.devcontainer/README.md`, `docs/troubleshooting.md`, the `codeo` help text, `codeo.1` and `changelog.d/403.md` all describe the behaviour. The plan's claim for each page holds. Two statements are untrue or loose (F3, F7, F9, and F1's remedy row); none is wrong enough to block. No page speaks of the issue or says "now"/"no longer" about this behaviour.

#### Review

Independent review on the reviewer model (opus), given the criteria and the diff only. Verdict in plain text: ready with fixes, no Critical or Important findings; it called F1 and F3 the closest to Important.

**Findings** (all non-blocking; ownership is the routing decision)

- F1 — non-blocking, `/codeo:plan`'s: a `merge --ff-only` that fails on a strict fast-forward (usually an untracked file the incoming commits would overwrite) prints the `diverged from origin/<base>` notice, and the docs row's remedy (`git pull --rebase`) does not fit. The code does what the plan's output contract lists; the contract has no reason for this case. `home-sync.sh:112-117`; `case_ff_merge_failure_is_one_notice` pins only the prefix.
- F2 — non-blocking, `/codeo:plan`'s: with neither `timeout` nor `gtimeout` (stock macOS host clone) every run prints the "brew install coreutils" notice, so a current checkout is not quiet there. The issue itself names the `gtimeout` fallback. `home-sync.sh:73-77`.
- F3 — non-blocking, `/codeo:implement`'s: the help text says `CODEO_HOME_SYNC_TIMEOUT` "bounds its network steps"; it bounds only the fetch (`plugins.sh` is unbounded, as `docs/home-checkout.md` says). `templates/containers/.devcontainer/codeo-container.sh:204`.
- F4 — non-blocking, `/codeo:plan`'s: the `plugins.sh` refresh is unbounded and silent before `shell home`/`open home` opens, so a slow install looks like a hang. `home-sync.sh:127`.
- F5 — non-blocking, `/codeo:plan`'s: on a freshly cloned private-repo home container the sync fetches before `gh auth setup-git` has run, so the first `codeo home` prints `could not fetch origin/<base>` for a current checkout.
- F6 — non-blocking, `/codeo:plan`'s: no `wiki.md` seed overlay, so a `--containers` project's `/codeo:wiki` does not run the sync (documented; `wiki.sh` still reads `origin/<base>`).
- F7 — non-blocking, `/codeo:implement`'s: `docs/troubleshooting.md` says the sync "never changes a checkout it does not fast-forward", but a fetch still moves `refs/remotes/origin/<base>`, which `docs/home-checkout.md` discloses.
- F8 — non-blocking, `/codeo:implement`'s: test gaps. `case_bounded_under_load` uses a stub that exits 124 at once; no test lets a real fetch hang under coreutils `timeout`; `home-sync.sh` is not in `tests/mac-check.sh`'s `bash -n` list; no clone-mode `done` case and no off-with-script case; the two test files above sit outside the plan's footprint.
- F9 — non-blocking, `/codeo:implement`'s: `.devcontainer/README.md` says the sync prints "one line starting `home:`", but a pin move prints two.
- F10 — non-blocking, neither skill's (pre-existing): `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails here and on `origin/main`.

No issue was filed by this pass (F1-F9 are promised follow-up work with no number yet).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-17 — qc round 1: clear, 10 non-blocking findings · cost: codeo 1.3.0 · 22m · opus-5-5 637k in + 3.8M cached / 30k out · sonnet-5-5 168k in + 582k cached / 6k out · time: model 12m23s · tools 9m24s · network 0m01s · engineer 0m00s · idle 0m00s · wall 21m48s · on linux-x86_64
