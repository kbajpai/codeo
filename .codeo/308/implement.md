# Issue #308 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/308 |
| Branch | `feat/308-keep-host-tools-out-path` |
| Updated | 2026-12-08 |

## Where this stands

All eight tasks of `docs/plans/2026-12-08-keep-host-tools-out-path-308.md` are done and the suite's build step (`true`) passes. Next step: `/codeo:qc`.

## Questions

None.

## Notes

- The base branch was already merged in (`sync-main.sh`: nothing to merge); `overlap.sh` printed nothing.

## Outcome

**Built** (commits `cd4a319`..`403bdf9`, nothing pushed to the plan's task list beyond these):
- `tests/system-path.test.sh` (new): flags any line of `tests/*.sh` or `tests/fixtures/*.sh` that mentions `PATH` with `/usr/bin`, `/bin`, `/usr/sbin`, `/sbin`, `/usr/local/bin` or `/opt/homebrew/bin` as a whole PATH element, `"$dir/bin:/usr/bin"` included; two synthetic cases and the scan.
- `tests/fixtures/system-mirror.sh` (new): `system_hidden` and `system_mirror`, moved out of `tests/sandbox.test.sh`, whose own guard case went and whose two comments now match the code.
- `PATH="<stubs>:$mirror"` in `tests/fixtures/help-harness.sh` (so `codeo-help`, `completion`, `env-docs`, `manpage`, `quickstart`, `script-help`), `home-launch`, `serve`, `host-launch` (the two heredoc stubs read the mirror from a file the setup writes), `codeo-command` (:1930, :2013) and the three `command -v` lookups in `host`, `meta` and `codeo-command`.
- `CONTRIBUTING.md` Tests section and `changelog.d/308.md`.

**Documentation pages changed.** `CONTRIBUTING.md` (Tests section). No wiki module.

**Build result.** The configured suite's `build` command is `true`: exit 0.

**Proof (Task 1 and Task 8, with placeholder `sbx`, `docker` and `code` in `/usr/bin`, removed afterwards).** The ten files and the guard pass with the change; no `HOST-TOOL-REACHED` marker appears anywhere. The full suite, with and without load, fails only `tests/codeo-pool.test.sh` (`t_holder_gives_up_on_a_hung_host_with_exit_5`) and `tests/home-launch.test.sh` (four hung-host cases), all `N sleep process(es) left behind`. The same failures occur on the base `f95d321` (and before the change, in Task 1); the check counts every `sleep 1` / `sleep 59` on the machine (`ps -eo args=`, `tests/home-launch.test.sh:520`), so another process's sleep trips it. They are not #307 and not tracked yet; `/codeo:qc` or `/codeo:triage` can file them. `tests/init.test.sh` passed here.

**Deviations from the plan.**
- The guard's scan does not flag `tests/sandbox.test.sh` at Task 2 as the plan expected (its old guard case split the literal across two strings); no effect once Task 3 removed the case.
- The `sandbox.test.sh` header comment needed one more rewording after the final review (commit `403bdf9`), and `CONTRIBUTING.md` gained the scan scope and the one exemption.
- Task 7 had no separate task review; the controller read the whole diff and the whole-branch review covered it.

**Left as the plan says.** `PATH="$scratch/bin:$PATH"` lines (`tests/serve.test.sh`, `codeo-pool`, `serve-sshd`, others) inherit the caller's PATH and are not flagged; `tests/release.test.sh:730` keeps its own mirror. Possible follow-up issues, not filed.

## Log

- 2026-12-08 — implemented: 8 tasks, build ok, suite shows only the sleep-count failures above · cost: codeo 1.1.0 · 65m · sonnet-5-5 503k in + 13.3M cached / 65k out
