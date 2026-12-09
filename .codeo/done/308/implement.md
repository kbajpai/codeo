# Issue #308 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/308 |
| Branch | `feat/308-keep-host-tools-out-path` |
| Updated | 2026-12-08 |

## Where this stands

Round 2 (the send-back from `qc.md` round 1) is done: F1, F2, F3, F4, F5, F7 and F8 are fixed, F6 and F9 are left as `qc.md` routed them, and the suite's build step (`true`) passes. Next step: `/codeo:qc`.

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

### Round 2

2026-12-08
(send-back from qc.md round 1)

`sync-main.sh` found nothing to merge and `overlap.sh` printed nothing. Each finding was checked against the code first: F1 (reproduced on single lines: `(PATH=/usr/bin)`, `PATH="${PATH:-/usr/bin:/bin}"`, `PATH="$a:/usr/bin/"` and `PATH=(/usr/bin)` passed the guard) and F2 (`sb_setup` writes `gh`, `ssh`, `ssh.exe`, `cmd.exe` and `uname` in every case) held; the review's example `PATH=/usr/bin:/bin; cmd` was already flagged and is not part of the fix.

**Built** (commits `f35304f`, `7a2f0a4`, `8c4ba6e`):
- F1 — `tests/system-path.test.sh`: the regex takes `(`, `-` and `+` before a system directory and a `)`, `}`, `;`, tab, backtick or one trailing `/` after it; nine more positive lines and five more negative ones (`/usr/bin/stat`, `/usr/binx` among them) in the two synthetic cases; its header and `CONTRIBUTING.md` say a directory held in a variable on another line is outside the scan.
- F2 — `tests/sandbox.test.sh` header lists the stubs `sb_setup` writes and those a case adds (`docker`, `xcode-select`, `date`, `mycode`, which two cases write).
- F3, F5 — `tests/fixtures/system-mirror.sh` header and `CONTRIBUTING.md`: the guard exempts the fixture and itself; a test that needs another name absent appends it before it builds its mirror, a single case by building its own.
- F4 — `changelog.d/308.md` names the eight files and the shared help harness.
- F7 — `tests/fixtures/help-harness.sh` builds the mirror on the first `h_setup`, so `manpage`, `quickstart`, `script-help` and `env-docs` no longer pay for it; every `$h_mirror` use follows an `h_setup`.
- F8 — a comment at `req` in `tests/serve.test.sh` saying why the `PATH="$scratch/bin:$PATH"` lines cannot reach a host tool (`codeo-serve.sh` never calls `sbx` or `code`, `docker` is stubbed, the `mk_nodocker` cases hide it).

**Not done, as routed.** F6 (`tests/release.test.sh` keeps its own mirror; the plan's call, Q4) and F9 (the two sleep-count failures, pre-existing).

**Documentation pages changed.** `CONTRIBUTING.md` (Tests section).

**Build result.** The configured suite's `build` command is `true`: exit 0. Not graded here; the one-file runs of `system-path`, `sandbox`, the six help-harness files, `serve`, `changelog` and `pipefail-safe` each ended `all cases passed` under the fix agent, and `/codeo:qc` runs the whole pass again.

**Deviations from the plan.** The fix round edited `tests/system-path.test.sh`'s own text beyond Task 2's wording, which the finding required; the plan's Global Constraints rule for the guard (a whole PATH element) is unchanged.

## Log

- 2026-12-08 — implemented: 8 tasks, build ok, suite shows only the sleep-count failures above · cost: codeo 1.1.0 · 65m · sonnet-5-5 503k in + 13.3M cached / 65k out
- 2026-12-08 — round 2 implemented: qc.md round 1 F1-F5, F7, F8 fixed; build ok · cost: codeo 1.1.0 · 6m · sonnet-5-5 115k in + 3.9M cached / 20k out
