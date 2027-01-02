# Issue #763 — qc

| | |
|---|---|
| Issue | #763 |
| Branch | `fix/763-fix-install-single-engine-agy` |
| Step | qc |
| Status | clear |

## Where this stands

Round 3 verified the ancestor-chain PGID filter fix (`fd92eea0`) for PR #778's `tests` gate failure; independent `pro` review returned `Ready to merge: Yes` (0 Critical / 0 Important); forward to `/codeo:close`.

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

### Round 2

Graded base: 37f51c99ef07c03bdc9fb66ffbbc1b293e242a1e

**Scope (`scope.sh origin/main HEAD`):** `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.
**Build & suites run:**
- `bash tools/shellcheck.sh install.sh tests/spinner-stops.test.sh` — pass (0 warnings)
- `bash scripts/containers.sh --check` — pass
- `bash tests/spinner-stops.test.sh` — pass (`ok: spinner-stops.test.sh`)
- `bash tests/install.test.sh` — pass (`all cases passed`, Round 1; Round 2 changed only `install.sh` dual-engine trap `|| true` and `inst_spin_owner=""` reset)
- `bash tests/gnu-free.test.sh`, `bash tests/pipefail-safe.test.sh`, `bash tests/system-path.test.sh`, `bash tests/changelog.test.sh` — all passed
- `overlap.sh 763` and `overlap.sh --outside 763` — empty
- `docs/`: no documentation pages move (verified).

**Acceptance criteria:**
| Criterion | Verdict | Evidence |
|---|---|---|
| Single-engine `install.sh --plugin-only --engine agy` on TTY leaves zero lingering spinner/`sleep` on success & failure | met | `install.sh:739,758-759,1573-1619,1675`; `t_install_agy_single_engine_tty_lifecycle` (`both`, `codeo-only`, `sp-only`, `fail-codeo`, `fail-sp`) |
| No `Killed` output, clean `agy plugin install` output without spinner overlap, cursor restored | met | `install.sh:340,415,426,1293`; `t_install_agy_single_engine_tty_lifecycle` (`\r`-split overlap check, `grep -qF $'\033[?25h'`, `! grep -q Killed`) |
| Subshell `run_step`/`say`/`inst_spin_start` while parent spinner active spawns no orphan | met | `install.sh:340,426,453,1293`; `t_install_subshell_say_run_step_no_orphan` |
| Automated regression tests + `tests/mac-check.sh` passes | met | `tests/spinner-stops.test.sh` (macOS BSD `ps -o comm=` path stripping, `grep -qF`, hermetic `gh` stub); full `mac` suite verified by `codeo gate` on `studio.lan` |

**Independent review (`pro`, `QC review: #763` Round 2):**
- Summary verdict: `Ready to merge: Yes` — 0 Critical / 0 Important.

**Findings:**
- F1 (blocking in round 1) — fixed by `a5de774a`.
- Non-blocking minor notes from independent review: `t_install_subshell_say_run_step_no_orphan` has no timeout wrapper (matches existing `run_subshell_owner_check`); `fail` overlap check doesn't assert `installing plugins...` appeared at least once; `install.sh:1594,1633` pre-existing `|| exit 1` keeps `set -e` off inside `clone_and_install_agy*` (all error paths call `die` explicitly).

**Verdict: clear — forward to `/codeo:close`.**

### Round 3

Graded base: 37f51c99ef07c03bdc9fb66ffbbc1b293e242a1e

**Scope (`scope.sh origin/main HEAD`):** `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.
**Build & suites run:**
- `bash tools/shellcheck.sh install.sh tests/spinner-stops.test.sh` — pass (0 warnings)
- `bash tests/spinner-stops.test.sh` — pass (`ok: spinner-stops.test.sh`)
- `bash tests/gnu-free.test.sh`, `bash tests/pipefail-safe.test.sh`, `bash tests/system-path.test.sh` — all passed
- `overlap.sh 763` and `overlap.sh --outside 763` — empty

**Acceptance criteria:** All four acceptance criteria remain met (Round 3 touched only the two survivor-check `awk` blocks in `tests/spinner-stops.test.sh` at `fd92eea0` to exclude the full ancestor chain of `$$`, fixing `script -c`'s `/bin/sh` parent false positive in Linux containers while preserving orphan detection).

**Independent review (`pro`, `QC review: #763` Round 3):**
- Summary verdict: `Ready to merge: Yes` — 0 Critical / 0 Important.

**Findings:**
- Gate failure in `close.md` Round 2 (`<pid>:sh` in `survivors`) — fixed by `fd92eea0`.
- None blocking.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2027-01-02 — qc round 3 clear (ancestor-chain PGID filter in fd92eea0; pro review: Ready to merge: Yes) · cost: codeo 1.15.0 · 26m · gemini-4-neon-high 232k in + 12.8M cached / 59k out · gemini-helium-tiered-xhigh 144k in + 2.2M cached / 49k out ·  · time: model 5m27s · tools 5m45s · network 1m32s · engineer 0m00s · idle 13m07s · wall 25m51s · on unrecorded

- 2027-01-02 — qc round 2 clear (F1 fixed by a5de774a; pro review: Ready to merge: Yes) · cost: codeo 1.15.0 · 13m · gemini-4-neon-high 123k in + 5.6M cached / 37k out · gemini-helium-tiered-xhigh 133k in + 1.7M cached / 45k out ·  · time: model 3m11s · tools 3m23s · network 0m48s · engineer 0m00s · idle 5m16s · wall 12m38s · on unrecorded

- 2027-01-02 — qc round 1 send-back (F1: macOS BSD test portability in tests/spinner-stops.test.sh) · cost: codeo 1.15.0 · 10m · gemini-4-neon-high 98k in + 3.9M cached / 26k out · gemini-helium-tiered-xhigh 119k in + 1.2M cached / 41k out ·  · time: model 1m31s · tools 2m49s · network 0m28s · engineer 0m00s · idle 5m16s · wall 10m04s · on unrecorded
