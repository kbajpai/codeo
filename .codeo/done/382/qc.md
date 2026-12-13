# Issue #382 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/382 |
| Branch | `feat/382-enforce-single-controller-worker-only` |
| Updated | 2026-12-13 |

## Where this stands

Round 5 is written and clear: round 4's F22 is fixed, every criterion is met, the whole suite and both checks pass. The non-blocking findings F27-F30 go to the engineer and `/codeo:triage`. The next step is `/codeo:close`.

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

### Round 2 — 2026-12-13

Graded base: 25240bf53fecada62a56d5bf218809947c7c6fb1
The branch already contained origin/main (the merge `175fa08` of #364's changes was made by `/codeo:implement`, which resolved `docs/troubleshooting.md`'s entry count to 43).

**Commands and output.**
- `sync-main.sh --abort-on-conflict`: exit 0, `sync-main: the branch already contains origin/main`.
- `overlap.sh 382`: nothing, exit 0. `overlap.sh --outside 382`: `docs/quickstart.md`, exit 0. Plan round 1 only, so the rule makes it non-blocking; see F10.
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the templates, the manifest, `changelog.d/382.md`, the dossiers).
- Build (`true`, suite `shell`): exit 0.
- Suite `shell` (`bash tests/run.sh`, whole, not parallel): `all cases passed`, `suite-exit=0`.
- `bash scripts/containers.sh --check`: every file `ok`, `containers-exit=0`. `bash tools/man-embed.sh --check`: `man-exit=0`.
- No invariants file and no overlay rules (`overlay.sh qc invariants-extra` and `wiki-rules` exit 3); no shared environment, so no environment block.

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `install` on an enrolled worker exits 1, touches nothing, explains removal | met | `t_install_refuses_on_a_worker`, `t_install_refuses_on_a_worker_whose_serve_conf_is_gone` |
| 2 | `authorize` on a controller exits 1, touches nothing | met | `t_authorize_refuses_on_a_controller` |
| 3 | `authorize` on a worker with another key exits 1, touches nothing; same key and name idempotent | met | `t_authorize_refuses_another_key_on_a_worker`, `t_authorize_same_key_and_name_on_a_worker_changes_nothing` |
| 4 | `add`, `remove`, `hosts`, `home`, `go`, `done` on a worker exit 1 and direct to the controller | met | `t_add_remove_and_hosts_refuse_on_a_worker`, `t_home_go_and_done_refuse_on_a_worker` |
| 5 | `check` on a healthy worker prints `role: worker (<name>)`, exit 0, no home container or volume needed | met | `t_check_on_a_healthy_worker` |
| 6 | Removing a worker (`remove`, or `uninstall` without `gh`/Docker) returns the host to unconfigured | met | `t_uninstall_on_a_worker_needs_neither_gh_nor_docker`, `t_deauthorize_of_the_last_key_returns_a_worker_to_unconfigured` |
| 7 | Legacy controller and worker files recognised; controller stays in rotation as `local` | met | `t_legacy_serve_conf_shapes_get_their_role` |
| 8 | Tests cover transitions, refusals, legacy detection, `check` for both roles; three commands pass | met | suite exit 0, `containers.sh --check` exit 0, `man-embed.sh --check` exit 0 |

**Round 1's findings.** F2, F3 and F4 are fixed and read true on the pages named (F2 (blocking in round 1) — fixed by `1154b2b` in the code message, the test and `docs/setting-up.md`, but two more pages repeat the old advice: F12; F3 (blocking in round 1) — fixed by `1154b2b`; F4 (blocking in round 1) — fixed by `1154b2b`). F1 (blocking in round 1) — fixed by `1154b2b` for a worker, but the fix reads a controller that lost `serve.conf` as a worker: F11.

**Documentation check.** The pages touched by `1154b2b` say what the code does, and the added sentences use none of the banned words. Two pages the diff touches or should have touched still describe the old behaviour: F12.

#### Review

Reviewer verdict, in plain text: with fixes. Its two Important items were each checked against the code and the pages here; items 3-6 are recorded as non-blocking.

- **F11 — blocking, `/codeo:implement`'s.** The no-`serve.conf` branch of `machine_role` (`codeo-serve.sh:618-626`) answers `worker` whenever `our_line_count > 0`, without looking at `serve.known_hosts`, which only `install` writes (`codeo-serve.sh:879`) and `uninstall` never removes. A controller whose `serve.conf` was lost therefore reads as `worker (unnamed)`: `install` refuses with `this host is a worker (unnamed) of another controller's pool: run codeo serve remove unnamed on that controller`, though no other controller exists; `check` prints `role: worker (unnamed)`; and `uninstall` takes the worker branch, returns before `init_names` and the volume step, and leaves `codeo-serve-<owner>` with its private key. Before the branch, `install` repaired a lost `serve.conf` (`has_line && has_volume`), and `docs/troubleshooting.md:30` still advises it. The reviewer reproduced it; I read the code and the `known_hosts` write. Root cause: the Round 1 fix for F1 (a worker with a lost `serve.conf`) gave the missing-file branch one signal, the key line, while the file's own rule for a present `serve.conf` already treats `serve.known_hosts` as the controller's mark. The test `t_install_refuses_on_a_worker_whose_serve_conf_is_gone` pins the worker reading but has no controller counterpart. The plan's Q2 answer (a legacy host is read by its signals) covers it.
- **F12 — blocking, `/codeo:implement`'s.** `.devcontainer/README.md:456` and `docs/troubleshooting.md:29` quote the old refusal (`run codeo serve install here as <sent>, or codeo serve uninstall first`; the code prints `run codeo serve uninstall here first`), and both, with the end of `docs/troubleshooting.md:29`, still say the way out is `codeo serve install` there as the login that owns the key, which on a worker is refused and on any other host makes a controller that `add` then refuses. `docs/troubleshooting.md:30` says to run `codeo serve install` "when it reports something missing", which is refused on a worker. Round 1's F2 named only `codeo-serve.sh:909` and `docs/setting-up.md:105`; these pages carry the same advice. Verified by grep in the files above.
- **F13 — non-blocking.** The three role readers disagree for a worker with a key line and no `serve.conf`: `codeo-serve.sh` says `worker`, `codeo` and `codeo-pool.sh` say `unconfigured`, so `codeo home`, `go`, `done` run there. `.devcontainer/README.md:424` says roles are read from `serve.conf` only. Same family as round 1's F9.
- **F14 — non-blocking.** `codeo-pool.sh` `cmd_remove` (~466) reports a refused `deauthorize` on a host that also ran `install` as `did not answer`, and the command it prints is refused too. Documented way out: delete the line by hand.
- **F15 — non-blocking.** An upgraded host that once installed, was uninstalled and then authorized as a worker by old code keeps `serve.known_hosts` and reads as a controller. Documented way out: `serve uninstall`, then `add`.
- **F16 — non-blocking.** `codeo-pool.sh` help (~44) says `hosts` runs only on the controller, while it also runs on an unconfigured host (`.devcontainer/README.md:451`); `README.md:450` says `deauthorize` makes the host forget the name, but it now also deletes `serve.conf` and `docker-config` with the last key.
- **F10 — non-blocking.** `docs/quickstart.md` is outside the plan's footprint (`overlap.sh --outside`), added by `/codeo:implement` round 2 to fix round 1's F4; the plan's round 1 does not name it. The change is right; the footprint is the plan's, and only a plan round 2 could add it, so it is recorded, not routed.
- Carried from rounds before (non-blocking, already recorded): F5-F9 of round 1 and the deferred minors in `implement.md`.

No issue was filed for this pass.

**Routing.** F11 is a defect in the code `/codeo:implement` wrote in round 2 (a worker/controller reading with one signal); F12 is text the change left untrue. Both are `/codeo:implement`'s; the plan was right.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-13

Graded base: 25240bf53fecada62a56d5bf218809947c7c6fb1
The branch already contained origin/main.

**Commands and output.**
- `sync-main.sh --abort-on-conflict`: exit 0, `sync-main: the branch already contains origin/main`.
- `overlap.sh 382`: nothing, exit 0. `overlap.sh --outside 382`: `docs/quickstart.md`, exit 0 (plan round 1 only, so non-blocking; F10 of round 2).
- `scope.sh origin/main HEAD`: `suite.shell=true`.
- Build (`true`, suite `shell`): exit 0.
- Suite `shell` (`bash tests/run.sh`, whole, not parallel): `all cases passed`, `suite-exit=0`.
- `bash scripts/containers.sh --check`: `containers-exit=0`. `bash tools/man-embed.sh --check`: `man-exit=0`.
- No invariants file and no overlay rules (exit 3); no shared environment, so no environment block.

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `install` on an enrolled worker exits 1, touches nothing, explains removal | met | `t_install_refuses_on_a_worker`, `t_install_refuses_on_a_worker_whose_serve_conf_is_gone` |
| 2 | `authorize` on a controller exits 1, touches nothing | met | `t_authorize_refuses_on_a_controller`, `t_a_controller_whose_serve_conf_is_gone_is_not_a_worker` |
| 3 | `authorize` on a worker with another key exits 1, touches nothing; same key and name idempotent | met | `t_authorize_refuses_another_key_on_a_worker`, `t_authorize_same_key_and_name_on_a_worker_changes_nothing` |
| 4 | `add`, `remove`, `hosts`, `home`, `go`, `done` on a worker exit 1 and direct to the controller | met | `t_add_remove_and_hosts_refuse_on_a_worker`, `t_home_go_and_done_refuse_on_a_worker` |
| 5 | `check` on a healthy worker prints `role: worker (<name>)`, exit 0, no home container or volume needed | met | `t_check_on_a_healthy_worker` |
| 6 | Removing a worker (`remove`, or `uninstall` without `gh`/Docker) returns the host to unconfigured | met | `t_uninstall_on_a_worker_needs_neither_gh_nor_docker`, `t_deauthorize_of_the_last_key_returns_a_worker_to_unconfigured` |
| 7 | Legacy controller and worker files recognised; controller stays in rotation as `local` | met | `t_legacy_serve_conf_shapes_get_their_role` |
| 8 | Tests cover transitions, refusals, legacy detection, `check` for both roles; three commands pass | met | suite exit 0, `containers.sh --check` exit 0, `man-embed.sh --check` exit 0 |

**Round 2's findings.** F11 (blocking in round 2) — fixed by `8c2322a` (a controller with no `serve.conf` reads as a controller when `serve.known_hosts` and a key line exist; the new test pins it). F12 (blocking in round 2) — fixed by `8c2322a`; the README and troubleshooting pages quote the refusal as the code prints it. The same pages, however, give advice that fails in a different way: F18.

**Documentation check.** The added lines of `8c2322a` use none of "now", "no longer", "yet", "still" and no issue number (grep of the added lines). Pages that advise a sequence the code refuses: F18.

#### Review

Reviewer verdict, in plain text: with fixes. Its two Important items were each checked against the code here; items 3-5 are recorded as non-blocking.

- **F18 — blocking, `/codeo:implement`'s.** The advice "uninstall there (or fix it there), then run `codeo serve add` from the controller" fails while the controller still lists the worker: `cmd_add` (`codeo-pool.sh:402`) stops with `the name <name> is already in the pool` before it contacts the host. The sequence that works is `serve uninstall` on the host, `serve remove <name>` on the controller, then `serve add`. The advice appears in `codeo-serve.sh:1059` (the `check` fix text for a login mismatch, with `serve.conf name: missing` and `no login recorded` beside it), `docs/setting-up.md` (the mismatch sentence), `.devcontainer/README.md:456` and `docs/troubleshooting.md:29-30`, all of which round 2's fix pointed at. Verified by reading the code at those lines. The plan did not prescribe this wording, so it is the implementer's.
- **F17 — non-blocking.** `machine_role` (`codeo-serve.sh:643`, and the same order in `codeo-pool.sh` and the `codeo` dispatcher) tests `kind=installed` or `serve.known_hosts` before `name=`. `uninstall` keeps `serve.known_hosts`, so a host that was once a controller, was uninstalled, and was then enrolled as a worker by an older codeo (a `serve.conf` with `name=box1` and neither `role=` nor `kind=`) reads as a controller after the upgrade. The reviewer reproduced `authorize` and `deauthorize` refusing there and `codeo-pool.sh hosts` listing it as `local`; and `serve install` on that host finds the key line and no volume and drops the line, which is the controller's key. I confirmed the order in the code. It extends round 2's F15, and it needs three earlier states in sequence on one host; it follows the plan's answer to Q2 (`kind=installed` or `serve.known_hosts` is a controller), so changing it is the engineer's call. Recommended fix if raised: test `name=` other than `local` before the `serve.known_hosts` signal, or have `uninstall` remove `serve.known_hosts`; route it to `/codeo:plan` since it changes Q2's rule.
- **F19 — non-blocking.** The `unnamed` placeholder is substituted into a command (`codeo-serve.sh` 844, 907, 1012: `run codeo serve remove unnamed`), which cannot work; round 1's F5.
- **F20 — non-blocking.** `codeo-pool.sh` `cmd_remove` (~468) prints `did not answer; … run this there: codeo serve deauthorize …` when the host answered and refused; round 2's F14.
- **F21 — non-blocking.** `.devcontainer/README.md` (Roles) says `codeo serve` reads a host without `serve.conf` by its key line; only `codeo-serve.sh` does, while `codeo-pool.sh` and the dispatcher read it as `unconfigured`; round 2's F13.
- Carried (non-blocking, already recorded): F5-F9, F10, F13-F16.

No issue was filed for this pass.

**Routing.** F18 is advice the implementer wrote that the code refuses, so it is `/codeo:implement`'s; the plan was right. F17 is recorded, not routed: it is the plan's rule and the engineer's to raise.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-13

Graded base: 25240bf53fecada62a56d5bf218809947c7c6fb1
The branch already contained origin/main.

**Commands and output.**
- `sync-main.sh --abort-on-conflict`: exit 0, `sync-main: the branch already contains origin/main`.
- `overlap.sh 382`: nothing, exit 0. `overlap.sh --outside 382`: `docs/quickstart.md`, exit 0 (plan round 1 only, so non-blocking; F10).
- `scope.sh origin/main HEAD`: `suite.shell=true`.
- Build (`true`, suite `shell`): exit 0.
- Suite `shell` (`bash tests/run.sh`, whole, not parallel): `all cases passed`, `suite-exit=0`.
- `bash scripts/containers.sh --check`: `containers-exit=0`. `bash tools/man-embed.sh --check`: `man-exit=0`.
- No invariants file and no overlay rules (exit 3); no shared environment, so no environment block.

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `install` on an enrolled worker exits 1, touches nothing, explains removal | met | `t_install_refuses_on_a_worker`, `t_install_refuses_on_a_worker_whose_serve_conf_is_gone` |
| 2 | `authorize` on a controller exits 1, touches nothing | met | `t_authorize_refuses_on_a_controller`, `t_a_controller_whose_serve_conf_is_gone_is_not_a_worker` |
| 3 | `authorize` on a worker with another key exits 1, touches nothing; same key and name idempotent | met | `t_authorize_refuses_another_key_on_a_worker`, `t_authorize_same_key_and_name_on_a_worker_changes_nothing` |
| 4 | `add`, `remove`, `hosts`, `home`, `go`, `done` on a worker exit 1 and direct to the controller | met | `t_add_remove_and_hosts_refuse_on_a_worker`, `t_home_go_and_done_refuse_on_a_worker` |
| 5 | `check` on a healthy worker prints `role: worker (<name>)`, exit 0, no home container or volume needed | met | `t_check_on_a_healthy_worker` |
| 6 | Removing a worker (`remove`, or `uninstall` without `gh`/Docker) returns the host to unconfigured | met | `t_uninstall_on_a_worker_needs_neither_gh_nor_docker`, `t_deauthorize_of_the_last_key_returns_a_worker_to_unconfigured` |
| 7 | Legacy controller and worker files recognised; controller stays in rotation as `local` | met for the shapes the tests pin (`kind=installed`, `role=`, `serve.known_hosts`, `name=local`); see F22 for two controller states that read as a worker | `t_legacy_serve_conf_shapes_get_their_role` |
| 8 | Tests cover transitions, refusals, legacy detection, `check` for both roles; three commands pass | met | suite exit 0, `containers.sh --check` exit 0, `man-embed.sh --check` exit 0 |

**Round 3's finding.** F18 (blocking in round 3) — fixed by `795fe30`: the `check` messages and the three pages now name `serve remove <name>` before `serve add` (read in `codeo-serve.sh` and the pages; the three `check` assertions match).

**Documentation check.** The added lines of the round-4 fix use none of "now", "no longer", "yet", "still" and no issue number (grep of the added lines). Pages that repeat an untrue statement: F24 and F25.

#### Review

Reviewer verdict, in plain text: with fixes. Its Important items were each checked against the code here.

- **F22 — blocking, `/codeo:plan`'s.** `machine_role` (`codeo-serve.sh:618-650`) answers `worker` for a host that has a codeo-serve line in `authorized_keys`, no `name=` and no `serve.known_hosts`, whether `serve.conf` is missing (`:623-631`) or present without a name (`:646`). Two controller states meet that rule: (a) a controller installed before the pool existed, whose `serve.conf` has `repo_url`, `container_script`, `user`, `port`, `owner` and no `name`, `kind` or `serve.known_hosts`; (b) a first `serve install` that dies between `add_key_line` (`:875`) and `write_conf` (`:881`), which leaves the key line and the volume with the private key and no `serve.conf`. I read the order of the two calls in `cmd_install`. On such a host `serve install` refuses with `this host is a worker (unnamed) of another controller's pool: run codeo serve remove unnamed on that controller`; `serve add` refuses with `run codeo serve install here first`; `check` prints `role: worker (unnamed)`; and `serve uninstall` takes the worker branch, which returns before the volume step and leaves the private key on `codeo-serve-<owner>`, contradicting the comment above `cmd_uninstall`. `.devcontainer/README.md:529` still says `serve install` once fixes an install made before the pool, which now refuses on exactly that host. Root cause: the legacy reading is by file signals (`kind`, `serve.known_hosts`, `name`, the key line), and no signal separates a nameless controller from a nameless worker; the code follows the plan's answer to Q2 (`with no name, a worker when authorized_keys holds a line of ours`), so the plan's rule is what must change. This is the third round in which a legacy or lost-file host is read the wrong way (round 1's F1, round 2's F11, round 3's F17); the rule needs one reading that uses a signal that does separate them: a controller owns the private key on the `codeo-serve-<owner>` volume and a worker never does, and `install` and `uninstall` already need Docker, so the volume can settle the nameless case there, while the conf-only readers (`codeo-pool.sh`, the dispatcher) keep reading a nameless host as `unconfigured`.
- **F23 — non-blocking.** A host that holds another controller's key and reads as a controller (a host both installed and authorized by the old `authorize`, or a legacy worker with a stale `serve.known_hosts`) has no command that removes only that key: `deauthorize` refuses on a controller (`codeo-serve.sh:950`), `serve remove` on the other controller prints `did not answer … run this there: codeo serve deauthorize …` although the host answered and refused (`codeo-pool.sh:468`), and `serve install` there with its volume missing runs `drop_line` with no key (`:858`) and deletes the foreign key. The same family as F17, F20 and round 2's F15; the way out is documented (delete the line by hand, or `serve uninstall`). Part of the same plan decision as F22.
- **F24 — non-blocking.** `.devcontainer/README.md:440` lists `sync` among the controller's `serve` commands; `codeo serve sync` is a usage error (`codeo` `cmd_serve` has no `sync` case).
- **F25 — non-blocking.** `.devcontainer/README.md:424` and `:379`: the missing-`serve.conf` sentence holds only for `codeo-serve.sh` (F21), and `:379` gives only the controller's text for the login mismatch while a worker's `check` prints different advice.
- **F26 — non-blocking.** A worker's `check` asks `gh` and compares the local login with the recorded owner, which is the login the controller sent; with another account on the worker the advised sequence re-records the controller's login and the check keeps failing, and a worker with no `gh` cannot run `check` at all. The criterion exempts only the volume and the home container.
- Carried (non-blocking, already recorded): F5-F9, F10, F13-F16, F19-F21.

No issue was filed for this pass.

**Routing.** F22 is the plan's: the code does what Q2's rule says, and that rule cannot tell a nameless controller from a nameless worker. A new plan round should replace the rule for a host with a key line and no name, or accept that read, and it should say what `install` and `uninstall` do there (the volume is the candidate signal). Everything else is recorded for the engineer; none of it blocks on its own.

**Verdict: back to `/codeo:plan`.**

### Round 5 — 2026-12-13

Graded base: 27312a2e4b5da708abf174208398fe7c0bca3699
Behind: merged 1 commit(s) from origin/main before grading

**Commands and output.**
- `sync-main.sh --abort-on-conflict`: exit 0, `sync-main: merged origin/main (1 commit(s))`, `also changed on main: docs/troubleshooting.md`. Re-checked against this branch's work: the merge was clean and the section still holds 43 entries (43 bold entries counted under `During a workflow`), the count the branch set.
- `overlap.sh 382`: nothing, exit 0. `overlap.sh --outside 382`: nothing, exit 0 (round 2's footprint adds `docs/quickstart.md`).
- `scope.sh origin/main HEAD`: `suite.shell=true`.
- Build (`true`, suite `shell`): exit 0.
- Suite `shell` (`bash tests/run.sh`, whole): `all cases passed`, `suite-exit=0`.
- `bash scripts/containers.sh --check`: `containers-exit=0`. `bash tools/man-embed.sh --check`: `man-exit=0`.
- No invariants file and no overlay rules (exit 3); no shared environment, so no environment block.

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `install` on an enrolled worker exits 1, touches nothing, explains removal | met | `t_install_refuses_on_a_worker`, `t_install_refuses_an_unnamed_host_without_the_key_volume` |
| 2 | `authorize` on a controller exits 1, touches nothing | met | `t_authorize_refuses_on_a_controller`, `t_a_controller_whose_serve_conf_is_gone_is_not_a_worker` |
| 3 | `authorize` on a worker with another key exits 1, touches nothing; same key and name idempotent | met | `t_authorize_refuses_another_key_on_a_worker`, `t_authorize_same_key_and_name_on_a_worker_changes_nothing` |
| 4 | `add`, `remove`, `hosts`, `home`, `go`, `done` on a worker exit 1 and direct to the controller | met | `t_add_remove_and_hosts_refuse_on_a_worker`, `t_home_go_and_done_refuse_on_a_worker` |
| 5 | `check` on a healthy worker prints `role: worker (<name>)`, exit 0, no home container or volume needed | met | `t_check_on_a_healthy_worker` |
| 6 | Removing a worker (`remove`, or `uninstall` without `gh`/Docker) returns the host to unconfigured | met for a worker with a name and an unnamed worker without gh (`t_uninstall_on_a_worker_needs_neither_gh_nor_docker`, `t_uninstall_on_an_unnamed_worker_needs_neither_gh_nor_docker`, `t_deauthorize_of_the_last_key_returns_a_worker_to_unconfigured`) |
| 7 | Legacy controller and worker files recognised; controller stays in rotation as `local` | met for the shapes the tests pin (`kind=installed`, `role=`, `serve.known_hosts`, `name=local`, a pre-pool controller with no name, an authorize-only worker); one older shape reads as a controller, see F27 | `t_legacy_serve_conf_shapes_get_their_role`, `t_install_completes_a_pre_pool_controller` |
| 8 | Tests cover transitions, refusals, legacy detection, `check` for both roles; three commands pass | met | suite exit 0, `containers.sh --check` exit 0, `man-embed.sh --check` exit 0 |

**Round 4's finding.** F22 (blocking in round 4) — fixed by `5ea078a`, `a2b09d2` and `d61d971`: `install` writes `serve.conf` first and completes an unnamed host that holds the key volume (`t_install_completes_a_pre_pool_controller`, `t_a_half_done_install_is_repaired_by_the_next_install`), refuses with advice that works when it does not; `uninstall` and `check` on an unnamed worker follow. Read in `codeo-serve.sh` and run through the new tests in the suite.

**Documentation check.** The lines the round adds to the pages, the README, the man page and the changelog carry no issue number and none of "now", "no longer", "yet", "still" (grep of the added lines outside `docs/plans/`: no output). The pages agree with `cmd_install`, `cmd_uninstall` and `cmd_check`: a worker with a name is cleaned without gh or Docker and told to run `remove <name>` on the controller; an unnamed worker clears the volume when they answer; the roles table no longer lists `sync`; the missing-`serve.conf` sentence lists `deauthorize`. Pages that say something untrue or thin: F28 to F30.

#### Review

Reviewer verdict, in plain text: with fixes. Its Important item was reproduced by the reviewer and read against the code here.

- **F27 — non-blocking, `/codeo:plan`'s.** `machine_role` (`codeo-serve.sh:642`, and the same order in `codeo-pool.sh` and the `codeo` dispatcher) reads `kind=installed` or a `serve.known_hosts` file as a controller before it reads `name=`. `uninstall` keeps `serve.known_hosts`, so a host that ran `install`, then `uninstall`, then was added to another controller's pool before the upgrade has `name=foo` with no `kind=` or `role=` and a stale `serve.known_hosts`, and reads as a controller. On it `check` prints `role: controller`, `home`, `go` and `done` are not refused, `deauthorize` is refused (so the other controller's `serve remove foo` fails to take its key off and prints a warning that recommends the same refused command), and `install` is not refused and drops the other controller's key with its own. This is round 3's F17 with the reviewer's reproduction. It is non-blocking because the order is the plan's answer to Q2 and the criteria's own wording of a legacy controller; the `install` that drops the key behaves as `install` did before the change; the shape needs three steps before the upgrade, none of the tests' shapes; and the way out is a manual edit of `authorized_keys` or `serve uninstall` on that host. Two changes would close it: read `name=` (other than `local`) ahead of the `serve.known_hosts` test when `kind=` is absent, and have `uninstall` remove `serve.known_hosts`. Both change the plan's reading of a legacy file, so they are the plan's, and worth a round if the engineer holds hosts like this.
- **F28 — non-blocking.** `codeo-serve.sh:913-915`: `authorize` of the same key under another name says `run codeo serve remove <cur> on the controller first`; when the controller has already dropped `<cur>` that fails with `<cur> is not in the pool`, and an unnamed worker produces `remove unnamed`, a host that does not exist. `serve uninstall` here works and is not offered.
- **F29 — non-blocking.** `codeo-serve.sh:1053`: `serve check` asks `gh` before it prints `platform:` and `role:`, so a worker with no `gh` exits 1 without the role line; with a different `gh` login the advised sequence re-records the controller's login and the check keeps failing. This is round 4's F26, unchanged and left out by Q10 (a).
- **F30 — non-blocking.** `codeo-serve.sh:1067`: with more than one `codeo-serve` line `check` says `delete it from authorized_keys by hand` without saying which line is the controller's own; `uninstall` then `install` is a sequence that works and is not offered.
- Carried (non-blocking, already recorded): F5-F10, F13-F16, F17 (see F27), F19-F21, F23-F25 in part (F24 fixed, F25 fixed, F23's message fixed by `c18f5db`).

No issue was filed for this pass.

**Routing.** No blocking finding: round 4's F22 is fixed and verified by the whole suite, every criterion is met, and what remains is recorded for the engineer and for `/codeo:triage` (F27 first).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-13 — round 1: back to implement (F1-F4 blocking) · cost: codeo 1.1.1 · 13m · opus-5-5 326k in + 5.3M cached / 28k out · sonnet-5-5 195k in + 1.3M cached / 6k out · time: model 11m05s · tools 1m59s · network 0m00s · engineer 0m00s · idle 0m00s · wall 13m04s · on linux-x86_64
- 2026-12-13 — round 2: back to implement (F11, F12 blocking) · cost: codeo 1.1.1 · 13m · opus-5-5 310k in + 4.1M cached / 25k out · sonnet-5-5 191k in + 2.1M cached / 6k out · time: model 12m40s · tools 0m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 12m45s · on linux-x86_64
- 2026-12-13 — round 3: back to implement (F18 blocking) · cost: codeo 1.1.1 · 14m · opus-5-5 374k in + 3.1M cached / 20k out · sonnet-5-5 35k in + 1.7M cached / 7k out · time: model 13m54s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 14m00s · on linux-x86_64
- 2026-12-13 — round 4: back to plan (F22 blocking) · cost: codeo 1.1.1 · 12m · opus-5-5 458k in + 4.2M cached / 28k out · sonnet-5-5 33k in + 2M cached / 6k out · time: model 12m07s · tools 0m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 12m12s · on linux-x86_64
- 2026-12-13 — round 5: clear (F27-F30 non-blocking) · cost: codeo 1.1.1 · 12m · opus-5-5 361k in + 3.3M cached / 22k out · sonnet-5-5 268k in + 1.7M cached / 7k out · time: · time: model 12m00s · tools 0m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 12m10s · on linux-x86_64
