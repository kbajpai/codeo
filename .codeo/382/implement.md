# Issue #382 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/382 |
| Branch | `feat/382-enforce-single-controller-worker-only` |
| Updated | 2026-12-13 |

## Where this stands

All seven tasks of `docs/plans/2026-12-13-host-pool-roles-382.md` are built, reviewed and committed, and the whole-branch review is clean. Nothing is open; the next step is `/codeo:qc`.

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

## Log

- 2026-12-13 — implemented: docs/plans/2026-12-13-host-pool-roles-382.md, seven tasks, build exit 0 · cost: codeo 1.1.1 · 97m · sonnet-5-5 1.2M in + 33M cached / 161k out · time: model 94m27s · tools 2m18s · network 0m00s · engineer 0m00s · idle 0m00s · wall 96m45s · on linux-x86_64
