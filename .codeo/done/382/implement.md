# Issue #382 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/382 |
| Branch | `feat/382-enforce-single-controller-worker-only` |
| Updated | 2026-12-13 |

## Where this stands

Round 5 built plan round 2 (Tasks 8-10), answering qc.md round 4's F22; round 4 fixed QC round 3's F18; earlier rounds fixed QC rounds 1-2. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-13 — approved in advance by the command that started this run
- Subagent model: sonnet (`models.subagent`), on every dispatch, the final review included.
- Beyond the plan: the `codeo` overview ENVIRONMENT help gained a `CODEO_SERVE_HOME` line, because the dispatcher now reads that variable and `case_every_variable_is_documented` requires it.

## Outcome

**Built** (nine commits, `cc69e40`..`0e6bbf3`; the plan file `3af55b2`):

| Task | Commit | What |
|---|---|---|
| 1 | `cc69e40` | `machine_role`, `machine_name`, `our_line_count`, `role=` in `serve.conf`; `install` and `authorize` refuse the wrong role |
| 2 | `61360f9` | `deauthorize` and `uninstall` return a worker to unconfigured (no `gh` or Docker needed) |
| 3 | `4d9b80c` | `serve check` prints the role, skips volume and home container on a worker, fails on a second `codeo-serve` line on a controller |
| 3 follow-up | `1aca1c2` | tests use portable `sed`, a nameless worker's role line reads `worker (unnamed)` |
| 4 | `18211fe` | `add`, `remove`, `hosts` controller-only; `local_entry` reads the role |
| 5 | `4d44242` | `home`, `go`, `done` refuse on a worker, before `keychain_check` |
| 6 | `e42fa26`, `e78f2b4` | README, troubleshooting, uninstalling, changelog fragment; one fix round (two sentences wrongly said `check` names the line) |
| 7 | `0e6bbf3` | man page and help, the shared sentence pinned in `tests/codeo-help.test.sh`, stamps (codeo 92, codeo.1 38, codeo-pool.sh 30, codeo-serve.sh 44) |

**Documentation changed:** `.devcontainer/README.md`, `docs/troubleshooting.md` (entries 40 to 42), `docs/uninstalling.md`, `changelog.d/382.md`, the man page and the `codeo` help. `docs/setting-up.md` was left alone: its `serve install` mentions are for the controller.

**Build:** the `shell` suite's `build` is `true`; it exits 0. The Task 7 implementer ran the whole suite (`bash tests/run.sh`, about an hour) to exit 0, and `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` to exit 0; grading them again is `/codeo:qc`'s.

**Deviations from the plan:** none of substance. Task 1 also edited `t_deauthorize_removes_only_that_key` (its guard broke it at Task 1, not Task 2); the `CODEO_SERVE_HOME` help line above.

**For `/codeo:qc`:** the review notes deferred as minors: `docs/quickstart.md:62` says `serve uninstall` stops with `cannot tell who you are` when `gh` is signed out, which is untrue on a worker; `docs/setting-up.md:98` does not list the `role:` line; `need_not_worker` re-reads `name=` with `grep -m1`, so on a file that starts with a blank `name=` its message can name a different worker than `machine_role` used; `deauthorize` of any key on a keyless worker tears it down (untested); a few tests could assert more (unnamed uninstall, `$calls` on two check cases, the `controller of a pool` wording of the home/go/done help). The `docs/troubleshooting.md` entry count conflicts with #364, #372 and #377 on merge (settled as proceed and coordinate, Q5-Q8).

### Round 2 — 2026-12-13

(send-back from qc.md round 1)

Round 1's findings F1-F4 were checked against the code and each holds. Merge: `sync-main.sh` merged origin/main with one conflict, `docs/troubleshooting.md`, only the `During a workflow` entry count (this branch 42, main 41 after #364's entry); resolved to 43, which matches the 43 bold entries in the section (`175fa08`). Also changed on main: `.github/workflows/ci.yml`, `.github/workflows/qc-verdict.yml`, `docs/handoff.md`, `docs/release-checklist.md`, `docs/setting-up.md`, `tests/rulesets.test.sh`; none touches this branch's files except `docs/setting-up.md` (merged without conflict, and re-checked here for F4).

Fixed in `1154b2b`:

| Finding | Change |
|---|---|
| F1 | `machine_role` reads a missing `serve.conf` with a `codeo-serve` line in `authorized_keys` as `worker`, so `install` refuses instead of dropping the controller's key; new test `t_install_refuses_on_a_worker_whose_serve_conf_is_gone` (refuses, host unchanged, key kept) |
| F2 | the `authorize` login-mismatch message now ends `run codeo serve uninstall here first`; `docs/setting-up.md` and `tests/serve.test.sh` match |
| F3 | `docs/uninstalling.md` says a host that ran `serve install` is a controller, that `serve remove` cannot take a key off it, and that `serve uninstall` there is the way out |
| F4 | `.devcontainer/README.md`, the man page (and its embed in `codeo`), `docs/troubleshooting.md` and `docs/quickstart.md` say `serve uninstall` on a worker does not ask `gh`; `docs/setting-up.md` lists the `role:` line |

Stamps: codeo 93, codeo.1 39, codeo-serve.sh 45 (man-embed, `--stamp`, `--force` in that order).

Build result: `bash tests/run.sh` all cases passed, `bash scripts/containers.sh --check` exit 0, `bash tools/man-embed.sh --check` exit 0 (run here as a build check only; grading is `/codeo:qc`'s).

Not changed, as QC recorded them non-blocking: F5 (the `remove unnamed` wording, pinned by a test), F6 (rename refusal after a half-finished remove), F7 (extra-line check only on controllers), F8 (relative `CODEO_SERVE_HOME`), F9 (dispatcher and pool read a no-name conf as unconfigured). F1's fix makes the install path for a lost conf print the `unnamed` worker message (F5's wording). No deviation from the plan.

### Round 3 — 2026-12-13

(send-back from qc.md round 2)

Round 2's findings F11 and F12 were checked against the code and the pages and both hold. No change on the base branch (`sync-main.sh`: the branch already contains origin/main), and `overlap.sh 382` printed nothing.

Fixed in `8c2322a`:

| Finding | Change |
|---|---|
| F11 | with no `serve.conf`, `machine_role` answers `unconfigured` without a key of ours in `authorized_keys`, `controller` with a key and a `serve.known_hosts` file, and `worker` with a key alone. `install` therefore repairs a controller whose `serve.conf` was lost (`has_line && has_volume`) and `uninstall` there runs the full path, volume included. New test `t_a_controller_whose_serve_conf_is_gone_is_not_a_worker`; `.devcontainer/README.md` (Roles) states the rule |
| F12 | `.devcontainer/README.md` and `docs/troubleshooting.md` quote the refusal as the code prints it (`run codeo serve uninstall here first`) and give `serve uninstall` then `serve add` as the way out; the pool-start entry's fix says `serve install` only on a host that is not a worker and `serve add` again from the controller on a worker |

A first attempt that read `serve.known_hosts` alone as a controller broke `t_two_projects_do_not_break_each_other`: `uninstall` keeps `serve.known_hosts`, so an uninstalled host read as a controller. The rule above needs the key line as well; the suite passes with it.

Stamps: codeo-serve.sh 46 (man-embed, `--stamp`, `--force` in that order).

Build result: `bash tests/run.sh` all cases passed, `bash scripts/containers.sh --check` exit 0, `bash tools/man-embed.sh --check` exit 0 (a build check only; grading is `/codeo:qc`'s).

Not changed, as QC recorded them non-blocking: F5-F9, F10 (`docs/quickstart.md` outside the footprint: the plan's), F13-F16. No deviation from the plan.

### Round 4 — 2026-12-13

(send-back from qc.md round 3)

Round 3's F18 was checked against the code and holds: `cmd_add` (`codeo-pool.sh:402`) stops with `the name <name> is already in the pool` before it contacts the host, so "uninstall there, then `serve add`" fails while the controller still lists the worker. No change on the base branch (`sync-main.sh`: the branch already contains origin/main); `overlap.sh 382` printed nothing.

Fixed in `795fe30`: the `check` fix text on a worker (`codeo-serve.sh`: `serve.conf name: missing`, `login: records … but gh says …`, `no login recorded`) now names the working sequence, `serve uninstall` here where the login differs, then `serve remove <name>` and `serve add` on the controller; `docs/setting-up.md`, `.devcontainer/README.md` (the login-mismatch sentence) and `docs/troubleshooting.md` (the refusal sentence and the pool-start fix) say the same. The three `check` assertions in `tests/serve.test.sh` match. Stamps: codeo-serve.sh 47.

Build result: `bash tests/run.sh` all cases passed, `bash scripts/containers.sh --check` exit 0, `bash tools/man-embed.sh --check` exit 0 (a build check only; grading is `/codeo:qc`'s).

Not changed: F17 (the `serve.known_hosts`-before-`name=` order is the plan's answer to Q2; QC recorded it non-blocking and leaves it to the engineer and `/codeo:plan`), F19-F21, and the earlier non-blocking items. No deviation from the plan.

### Round 5 — 2026-12-13

(after plan.md round 2)

Plan round 2 answered qc.md round 4's F22 (a controller whose `serve.conf` has no name read as an unnamed worker). Tasks 8-10 of `docs/plans/2026-12-13-host-pool-roles-382.md` are built, each reviewed, and a whole-round review ran over `e5f0cfb..95aad1e`. No change on the base branch (`sync-main.sh`: the branch already contains origin/main); `overlap.sh 382` printed nothing.

- **Task 8 (`5ea078a`).** `cmd_install` writes `serve.conf` (`role=controller`, `name=local`) and `serve.known_hosts` right after `conf_inputs`, before the volume and the key line, so an install that dies half way is repaired by the next one. A worker with a name is refused first, as before. An unnamed worker goes on to the docker check and `has_volume`: the key is on the volume, so it completes as a controller; docker or the volume is missing, so it refuses with `run codeo serve uninstall here, then codeo serve install` and writes nothing. Three new tests; two existing tests (`t_install_refuses_on_a_worker_whose_serve_conf_is_gone`, shape 5 of `t_legacy_serve_conf_shapes_get_their_role`) expect the new message because their fixtures have no key volume.
- **Task 9 (`a2b09d2`, `d61d971`).** `cmd_uninstall` on an unnamed worker removes the key line and `serve.conf`, then clears the volume when gh and Docker answer, and exits 0 with `serve: could not name the volume (gh gave no login?); the volume was not checked: run codeo serve uninstall again once gh answers` when gh gives no login; every other host without a login still stops with `cannot tell who you are` and exit 1 (the whole-round review caught the first version letting a controller through, fixed in `d61d971`). `cmd_check` on an unnamed worker prints `serve.conf name: missing; run codeo serve uninstall here, then codeo serve install` and the same advice for both login messages. Existing test changed: `t_check_on_a_worker_without_a_name`. New: three tests plus `t_uninstall_on_a_controller_without_a_gh_login_still_fails`.
- **Task 10 (`c18f5db`, `95aad1e`).** The `serve remove` warning reads `did not take the removal (it did not answer, or refused it)`, tested with ssh exit 255 and exit 1. `.devcontainer/README.md`, `docs/troubleshooting.md`, `docs/uninstalling.md`, `codeo.1`, the `codeo serve` help and `changelog.d/382.md`: `sync` is gone from the controller's `serve` commands; the missing-`serve.conf` sentence lists `deauthorize`; the login advice is scoped per message and per role; "needs neither gh nor Docker" holds for a worker with a name only. `docs/quickstart.md` needed no change.

Stamps: `codeo` 94, `codeo.1` 40, `codeo-pool.sh` 31, `codeo-serve.sh` 52.

Build result (a build check only; grading is `/codeo:qc`'s): build `true` exit 0; `bash scripts/containers.sh --check` exit 0; `bash tools/man-embed.sh --check` exit 0. Each task's own suite ran green in its task (`bash tests/run.sh serve` and `codeo-pool`, `codeo-help`, `codeo-command` where touched); the whole suite is `/codeo:qc`'s.

Not built, by Q10 (a): a command that removes one foreign key from a controller (F23's other half, F17), a worker `check` that works without `gh` (F26). Parked minors: no test for the docker-absent arm of an unnamed worker's `install`; `uninstall` asks gh twice on the success path. Deviations from the plan: the scoped re-review of the last fix wave was the controller's read of its three-line code diff, not a dispatch; the final whole-round review ran on the subagent model, as this skill requires.

## Log

- 2026-12-13 — implemented: docs/plans/2026-12-13-host-pool-roles-382.md, seven tasks, build exit 0 · cost: codeo 1.1.1 · 97m · sonnet-5-5 1.2M in + 33M cached / 161k out · time: model 94m27s · tools 2m18s · network 0m00s · engineer 0m00s · idle 0m00s · wall 96m45s · on linux-x86_64
- 2026-12-13 — round 2: F1-F4 fixed, build exit 0 · cost: codeo 1.1.1 · 18m · sonnet-5-5 150k in + 4.6M cached / 10k out · time: model 5m14s · tools 12m53s · network 0m00s · engineer 0m00s · idle 0m00s · wall 18m07s · on linux-x86_64
- 2026-12-13 — round 3: F11, F12 fixed, build exit 0 · cost: codeo 1.1.1 · 22m · sonnet-5-5 29k in + 3.6M cached / 6k out · time: model 1m43s · tools 4m23s · network 0m00s · engineer 15m42s · idle 0m00s · wall 21m48s · on linux-x86_64
- 2026-12-13 — round 4: F18 fixed, build exit 0 · cost: codeo 1.1.1 · 19m · sonnet-5-5 22k in + 2.8M cached / 5k out · time: model 18m56s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 19m04s · on linux-x86_64
- 2026-12-13 — round 5: plan round 2, Tasks 8-10 · cost: codeo 1.1.1 · 23m · sonnet-5-5 570k in + 13.5M cached / 85k out · time: · time: model 22m30s · tools 0m17s · network 0m00s · engineer 0m00s · idle 0m00s · wall 22m47s · on linux-x86_64
