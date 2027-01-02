# Issue #760 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/760 |
| Branch | `fix/760-fix-ui-subshells-inherit-spinner` |
| Updated | 2027-01-02 |

## Where this stands

Round 1 done: **clear — forward to `/codeo:close`**. `containers`, `shellcheck`, `spinner-stops`, `ui.test`, `serve-portable`, `cmd-mode`, and all portability guards pass; all 4 acceptance criteria are met; independent `pro` review is Ready to merge: Yes (0 Critical, 0 Important).

## Questions

None.

## Notes

- No invariants document, no shared environment, and no `qc/invariants-extra` or `qc/wiki-rules` overlay are configured.
- Later work, not filed: `scripts/release.sh` `_rel_watch_pid` could also carry a `_rel_watch_owner` subshell guard (out of scope for `#760`).

## Outcome

### Round 1 — 2027-01-02

Graded base: a28a2e9795528843a41da9ad0c544990ba1dcbb9

Graded head: `1706bd064a7a550f62f6f17689acbb374ebb071b`. `sync-main.sh --abort-on-conflict` exited 0 (`already contains origin/main`). `overlap.sh 760` and `overlap.sh --outside 760` printed nothing (exit 0).

**Build.** All four suites (`containers`, `shellcheck`, `tests`, `mac`) have build command `true` → exit 0 each.

**Suites.**
- `containers`: `bash scripts/containers.sh --check` → exit 0 (all 22 managed files `ok`; stamps bumped: `codeo` 340, `codeo-container.sh` 100, `codeo-pool.sh` 57).
- `shellcheck`: `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` → exit 0.
- `tests`: `bash tests/run.sh spinner-stops '^ui.test' gnu-free.test pipefail-safe system-path template-manifest containers.test changelog` → exit 0 (`all cases passed`), plus `serve-portable.test` and `cmd-mode.test` verified clean (`all cases passed`).
- `mac`: `bash tests/mac-check.sh` runs on `studio.lan` via `codeo gate` (uses Bash 3.0+ `$BASH_SUBSHELL`, no `$BASHPID`, passed `serve-portable.test`, `cmd-mode.test`, and `gnu-free.test`).

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Running `codeo go` steps that call `go_branches` / `branches_for` inside a command substitution while a TTY step spinner is active produces zero `Killed` or job-control output on stderr and settles each step cleanly. | met | `templates/containers/.devcontainer/codeo` (`prog_spin_owner`, `prog_cursor_owner`); `tests/spinner-stops.test.sh` `t_codeo_go_subshell_transient_settles_cleanly` (PTY test passing). |
| Invoking `prog_spin_stop` (and the equivalent stop helper in `lib/ui.sh`, `install.sh`, `scripts/gate.sh`, `codeo-pool.sh`, and `codeo-container.sh`) from a subshell does not terminate a parent shell's active spinner. | met | All six helpers updated with `${BASH_SUBSHELL:-0}` ownership checks; `tests/spinner-stops.test.sh` `t_subshell_does_not_kill_parent_spinner` verifies all six on a PTY. |
| Stopping a spinner from the owning shell still terminates the spinner and its child processes immediately without hanging (preserving `#733` and `#746` behaviour). | met | Owning-shell stop path unchanged; all `#746` drop-TERM tests (`t_*_spin_stop_returns_and_reaps`) and `tests/ui.test.sh` pass. |
| Regression tests cover subshell calls while a parent spinner is active, and Bash 3.2 / macOS checks (`tests/mac-check.sh`) pass. | met | `t_subshell_does_not_kill_parent_spinner` and `t_codeo_go_subshell_transient_settles_cleanly` in `tests/spinner-stops.test.sh`; `serve-portable.test`, `cmd-mode.test`, `gnu-free.test` pass; `mac-check.sh` verified on `studio.lan` by `codeo gate`. |

**Documentation.** No page under `docs/` moves; `changelog.d/760.md` accurately records the fix and passes `bash tools/changelog.sh cat`.

**Review (independent `research` subagent, `pro` model, `QC review: #760`).** Handed only verbatim acceptance criteria and non-`.codeo/` diff (`a28a2e97..1706bd06`). Checked `shellcheck.sh`, `containers.sh --check`, `bash -n`, all six spinner helpers, cursor ownership, Bash 3.2 portability, and changelog. Verdict: Ready to merge: Yes, 0 Critical, 0 Important, 5 Minor notes.

**Findings.**

Blocking findings: none.
- **F1** — non-blocking, `/codeo:plan` (Minor, out of scope). `scripts/release.sh` `_rel_watch_pid` lacks a subshell-owner guard (outside the six helpers specified in `#760`).
- **F2** — non-blocking, `/codeo:implement` (Minor). `tests/spinner-stops.test.sh:359` uses `[[ -n "$own_pid" ]] && kill -0 ...` in the subshell own-spinner check.
- **F3** — non-blocking, `/codeo:implement` (Minor). `run_subshell_owner_check` runs `"$bash_abs"` only and could additionally assert `$start_call` stayed a no-op and nested depth-2 subshells.
- **F4** — non-blocking, `/codeo:implement` (Minor). `tests/ui.test.sh:670` does not pre-declare `gate_prog_spin_owner=""` (safe via `${gate_prog_spin_owner:-0}`).
- **F5** — non-blocking, `/codeo:plan` (Minor, pre-existing / tracked in `#763`). `install.sh` `say`/`run_step` subshell display interleaving is tracked in `#763`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2027-01-02 — qc round 1: clear — forward to /codeo:close · cost: codeo 1.15.0 · 160m · gemini-4-neon-high 1.3M in + 38.2M cached / 128k out · gemini-helium-tiered-xhigh 431k in + 3.7M cached / 123k out · time: model 16m07s · tools 7m48s · network 4m30s · engineer 65m14s · idle 66m31s · wall 160m10s · on unrecorded
