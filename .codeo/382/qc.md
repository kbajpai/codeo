# Issue #382 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/382 |
| Branch | `feat/382-enforce-single-controller-worker-only` |
| Updated | 2026-12-13 |

## Where this stands

Round 1 is written and goes back to `/codeo:implement`: one key-loss path left open in `serve install`, one advice message and several pages that now say something untrue. Nothing is open for the engineer.

## Questions

None.

## Notes

- Engine: Claude's review alone (no agy cue). Reviewer: opus, description `QC review: …`.

## Outcome

### Round 1 — 2026-12-13

Graded base: e472b6aae97d889b7550a3b80356b5fb8f551e04
Behind: merged 1 commit(s) from origin/main before grading
also changed on main: docs/troubleshooting.md (#372's one-line change; this branch's `42 entries` count and new entries merged without conflict)

**Commands and output.**
- `sync-main.sh --abort-on-conflict`: exit 0, `sync-main: merged origin/main (1 commit(s))`.
- `overlap.sh 382`: nothing, exit 0. `overlap.sh --outside 382`: nothing, exit 0.
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the templates, the manifest, `changelog.d/382.md`, the dossier).
- Build (`true`, suite `shell`): exit 0.
- Suite `shell` (`bash tests/run.sh`, whole, not parallel): `all cases passed`, `suite-exit=0`.
- `bash scripts/containers.sh --check`: every file `ok`, exit 0. `bash tools/man-embed.sh --check`: exit 0.
- No invariants file and no overlay rules (`overlay.sh qc invariants-extra` and `wiki-rules` exit 3); no shared environment, so no environment block.

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `install` on an enrolled worker exits 1, nothing touched, explains removal | met | `cmd_install` guard before `init_names`; `t_install_refuses_on_a_worker` (byte-for-byte files). See F1 for a host whose `serve.conf` is gone |
| 2 | `authorize` on a controller exits 1, nothing touched | met | `t_authorize_refuses_on_a_controller`, `t_legacy_serve_conf_shapes_get_their_role` |
| 3 | `authorize` with another key refused; same key and name idempotent | met | `t_authorize_refuses_another_key_on_a_worker`, `t_authorize_same_key_and_name_on_a_worker_changes_nothing` |
| 4 | `add`, `remove`, `hosts`, `home`, `go`, `done` on a worker exit 1 naming the controller | met | `t_add_remove_and_hosts_refuse_on_a_worker`, `t_home_go_and_done_refuse_on_a_worker` |
| 5 | `check` on a healthy worker prints `role: worker (<name>)`, exit 0, no volume or home container | met | `t_check_on_a_healthy_worker` (asserts no docker volume, run or inspect call) |
| 6 | Removing a worker (`remove`, or `uninstall` without `gh`/Docker) returns the host to unconfigured | met | `t_uninstall_on_a_worker_needs_neither_gh_nor_docker`, `t_deauthorize_of_the_last_key_returns_a_worker_to_unconfigured` |
| 7 | Legacy controller and worker files recognised; controller stays in rotation as `local` | met | `t_legacy_serve_conf_shapes_get_their_role`, `local_entry` via `machine_role` in `codeo-pool.sh` |
| 8 | Tests cover transitions, refusals, legacy detection, `check` for both roles; three commands pass | met | suite exit 0, `containers.sh --check` exit 0, `man-embed.sh --check` exit 0 |

**Documentation check.** The pages this change moved say what the code does, and the added sentences use none of "now", "no longer", "yet", "still" or an issue number. Pages the diff left untouched, or touched without removing a clause, now say something untrue: F2-F4.

#### Review

Reviewer verdict, in plain text: ready to merge with fixes. Every criterion is met and tested; the findings below are its Important items, each checked against the code or the page here.

- **F1 — blocking, `/codeo:implement`'s.** `machine_role` (`codeo-serve.sh:618`) prints `unconfigured` whenever `serve.conf` is missing, without reading `authorized_keys`; the `our_line_count` fallback applies only when `serve.conf` exists with no `name=`. On a worker whose `serve.conf` is gone (the directory `~/codeo` deleted by hand, say), `cmd_install` (`codeo-serve.sh:841-857`) passes the guard, finds the controller's `codeo-serve` line and no volume, and calls `drop_line` with no key, which removes every `codeo-serve` line, the controller's key included. That is the failure the issue exists to prevent, and `plan.md` Q2 answered that a legacy file is read by what is on the host. Root cause: the missing-file branch of `machine_role` does not consult the key lines, and the `drop_line` fallback in `cmd_install` is unscoped. Needs a test.
- **F2 — blocking, `/codeo:implement`'s.** The `authorize` login-mismatch message (`codeo-serve.sh:909`) says "run codeo serve install here as $sent, or codeo serve uninstall first", and `docs/setting-up.md:105` repeats "`codeo serve install` there as that login". Following it makes the host a controller, and every later `serve add` to it is refused. `uninstall` is the only way out.
- **F3 — blocking, `/codeo:implement`'s.** `docs/uninstalling.md:56` says that on a pool host that also ran `serve install`, `serve remove` takes only the pool's key off the host. Such a host reads as a controller, so `deauthorize` is refused there, `serve remove` leaves the other controller's key, and the controller's advice (`codeo-pool.sh:463`, `run this there: codeo serve deauthorize …`) is circular. The only remedy is deleting the line by hand, as `docs/troubleshooting.md` says; `uninstalling.md` and the warning text should say so.
- **F4 — blocking, `/codeo:implement`'s.** Four pages say `serve uninstall` stops with `cannot tell who you are` (and has already removed its line, `serve.conf` and `docker-config`) when `gh` is missing: `.devcontainer/README.md:666`, `templates/containers/.devcontainer/codeo.1:210` (embedded in `codeo` near line 3228), `docs/troubleshooting.md:88` and `docs/quickstart.md:62`. On a worker `uninstall` needs no `gh` and exits 0, and `serve add` and `serve remove` stop on the worker refusal before any `gh` question. `docs/setting-up.md:98` also omits the `role:` line. A template edit means the stamp order (`man-embed.sh`, `--stamp`, `--force`) again.
- **F5 — non-blocking.** `cmd_install` on an unnamed worker says "run codeo serve remove unnamed on that controller" (`codeo-serve.sh` near 371); that command cannot work, and `t_legacy_serve_conf_shapes_get_their_role` pins the wording.
- **F6 — non-blocking.** The rename refusal (`codeo-serve.sh` near 398) points at `serve remove <cur>` when an earlier `remove` half finished and the controller no longer lists the name; a rotated controller key reads as "another controller's key".
- **F7 — non-blocking.** `cmd_check` flags extra `codeo-serve` lines only on a controller; a worker left with two controllers' keys by the old `authorize` passes silently.
- **F8 — non-blocking.** A relative `CODEO_SERVE_HOME` is read against the caller's `$PWD` by `serve_role` and `need_not_worker`, while the scripts read it after `cd`.
- **F9 — non-blocking.** The dispatcher and `codeo-pool.sh` read a no-name `serve.conf` as `unconfigured`, `codeo-serve.sh` as a worker when a key line exists (documented), so a legacy unnamed worker is not blocked from `home`, `go` and `done`.
- Carried from `implement.md` (non-blocking, already deferred): `need_not_worker` re-reads `name=` with `grep -m1`; untested edges (unnamed uninstall, keyless-worker deauthorize, a legacy `name=local` without `serve.known_hosts`); the `troubleshooting.md` entry count will conflict with other branches that add entries.

No issue was filed for this pass.

**Routing.** F1 is a code defect with the plan's own answer to Q2 behind it, so it is `/codeo:implement`'s; F2-F4 are text the code change made untrue, also `/codeo:implement`'s. The plan was right.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-13 — round 1: back to implement (F1-F4 blocking) · cost: codeo 1.1.1 · 13m · opus-5-5 326k in + 5.3M cached / 28k out · sonnet-5-5 195k in + 1.3M cached / 6k out · time: model 11m05s · tools 1m59s · network 0m00s · engineer 0m00s · idle 0m00s · wall 13m04s · on linux-x86_64
