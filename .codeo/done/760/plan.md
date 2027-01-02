# Issue #760 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/760 |
| Branch | `fix/760-fix-ui-subshells-inherit-spinner` |
| Updated | 2027-01-02 |

## Where this stands

Planned and ready for `/codeo:implement`.

## Questions

None.

## Notes

- Checked `inflight.sh --except 760`: no other workflow in flight.
- No invariants document, no shared environment, and no `wiki` module configured.

## Outcome

Plan: `docs/plans/2027-01-02-760-spinner-subshell-ownership.md` (one pull request, three tasks: add `$BASH_SUBSHELL` spinner/cursor ownership guards across all six scripts + sync container templates, add PTY subshell regression tests in `tests/spinner-stops.test.sh`, and add `changelog.d/760.md`).
Shape: an executable implementation plan under `docs/plans/`.

**Decided.**
1. Use `${BASH_SUBSHELL:-0}` (Bash 3.0+, zero forks, macOS `/bin/bash` 3.2 portable, permitted by `serve-portable.test.sh` and `cmd-mode.test.sh`) stored in `*_spin_owner` and `*_cursor_owner` across all six spinner helpers (`codeo`, `lib/ui.sh`, `install.sh`, `scripts/gate.sh`, `codeo-pool.sh`, `codeo-container.sh`).
2. Return `0` immediately from `*_spin_stop` and `*_spin_start` when a spinner is active (`*_spin_pid` non-empty) and `${BASH_SUBSHELL:-0} != ${*_spin_owner:-0}`, leaving the parent's spinner, cursor state, and terminal line untouched; guard `*_cursor_show` with `${BASH_SUBSHELL:-0} == ${*_cursor_owner:-0}`.
3. Add PTY regression tests in `tests/spinner-stops.test.sh` covering all six spinner helpers under command substitution / subshells and the `codeo go` `prog_step_start` → `out=$(prog_transient_clear)` → `prog_step_done` flow.

**Rejected.**
- Using `$BASHPID`: Bash 4+ only, fails Bash 3.2 / `tests/serve-portable.test.sh` / `tests/cmd-mode.test.sh` portability checks.
- Using `jobs -p`: slower, behaves differently across subshells/pipelines, and does not guard `*_spin_start` or cursor state.

**Documentation.** No page under `docs/` moves; `changelog.d/760.md` is added.

**Intake questions resolved.** None.

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-pool.sh, templates/containers/.devcontainer/codeo-container.sh, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo-pool.sh, .devcontainer/codeo-container.sh, lib/ui.sh, install.sh, scripts/gate.sh, tests/spinner-stops.test.sh, changelog.d/760.md, docs/plans/2027-01-02-760-spinner-subshell-ownership.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2027-01-02 — planned: docs/plans/2027-01-02-760-spinner-subshell-ownership.md (engineering:architecture unavailable; applied options/trade-off structure directly) · cost: codeo 1.15.0 · 151m · gemini-4-neon-high 1.4M in + 35M cached / 117k out · gemini-helium-tiered-xhigh 326k in + 2.9M cached / 100k out · time: model 15m27s · tools 8m01s · network 4m49s · engineer 65m14s · idle 57m21s · wall 150m52s · on unrecorded
