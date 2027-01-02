# Issue #763 — QC

| Field | Value |
|---|---|
| Issue | #763 |
| Branch | `fix/763-fix-install-single-engine-agy` |
| Step | qc |
| Status | send-back |

## Where this stands

Round 1 caught macOS/BSD portability defects in the new tests in `tests/spinner-stops.test.sh` (BSD `ps -o comm=` path prefix and BSD BRE `\?` in `grep`) that would fail the `mac` gate on macOS; routed back to `/codeo:implement`.

## Questions

None.

## Outcome

### Round 1

Graded base: 37f51c99ef07c03bdc9fb66ffbbc1b293e242a1e

**Scope (`scope.sh origin/main HEAD`):** `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.
**Build & suites run:**
- `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh install.sh tests/spinner-stops.test.sh` — pass
- `bash scripts/containers.sh --check` — pass
- `bash tests/spinner-stops.test.sh` — pass (`ok: spinner-stops.test.sh`)
- `bash tests/install.test.sh` — pass (`all cases passed`)
- `bash tests/gnu-free.test.sh`, `bash tests/pipefail-safe.test.sh`, `bash tests/system-path.test.sh`, `bash tests/changelog.test.sh` — all passed
- `overlap.sh 763` and `overlap.sh --outside 763` — empty

**Acceptance criteria:**
| Criterion | Verdict | Evidence |
|---|---|---|
| Single-engine `install.sh --plugin-only --engine agy` on TTY leaves zero lingering spinner/`sleep` on success & failure | met | `install.sh` (`clone_and_install_agy*`, `cli_cleanup`, `install_plugins`); `t_install_agy_single_engine_tty_lifecycle` |
| No `Killed` output, clean `agy plugin install` output without spinner overlap, cursor restored | met | `install.sh` (`run_step`, `inst_spin_stop`); `t_install_agy_single_engine_tty_lifecycle` |
| Subshell `run_step`/`say`/`inst_spin_start` while parent spinner active spawns no orphan | met | `install.sh` (`say`, `run_step`, `inst_spin_start`); `t_install_subshell_say_run_step_no_orphan` |
| Automated regression tests + `tests/mac-check.sh` passes | not met (macOS test portability) | Independent review identified macOS BSD `ps -o comm=` path prefix and BSD BRE `\?` in `tests/spinner-stops.test.sh` |

**Independent review (`pro`, `QC review: #763`):**
- Summary verdict: `Ready to merge: Yes` on production `install.sh` changes, with Minor test portability findings that are load-bearing for `tests/mac-check.sh` on macOS.

**Findings:**
- **F1 (blocking, owner: `/codeo:implement`):** `tests/spinner-stops.test.sh:436-439,459,496-535,543-568` — macOS BSD `ps -Ao ... comm=` prints full paths (e.g., `/usr/bin/script`), so `$4 != "script"` false-positives on macOS; `grep -q $'\033\[\?25h'` relies on GNU BRE `\?` instead of `grep -qF $'\033[?25h'`; `gh` should be stubbed in `$d/bin/gh` for hermeticity; and `t_install_agy_single_engine_tty_lifecycle` should wait on `$runner` with bounded timeout and kill survivors if `$runner` hangs. Also add `|| true` after `rm -rf "$agy_clone_tmp"` in `install.sh:1674` and remove the `sed | head -n 1` pipe in `tests/spinner-stops.test.sh:461-462`.

**Verdict: not clear — send back to `/codeo:implement` to fix F1.**

## Log

- 2027-01-02 — qc round 1 send-back (F1: macOS BSD test portability in tests/spinner-stops.test.sh) · cost: codeo 1.15.0 · 10m · gemini-4-neon-high 98k in + 3.9M cached / 26k out · gemini-helium-tiered-xhigh 119k in + 1.2M cached / 41k out ·  · time: model 1m31s · tools 2m49s · network 0m28s · engineer 0m00s · idle 5m16s · wall 10m04s · on unrecorded
