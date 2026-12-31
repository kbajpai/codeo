# Issue #746 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/746 |
| Branch | `fix/746-fix-ui-remaining-spinner-stops` |
| Updated | 2026-12-31 |

## Where this stands

Plan written and ready for `/codeo:implement`.

## Questions

None. All design choices follow the proven `#733` (`lib/ui.sh`) pattern directly.

## Notes

- Checked every `<> <(:)` and `*_spin_stop` site across the repo; `scripts/gate-mac.sh:99` and `scripts/gate-linux.sh:211` already capture `rr=$?` and are outside `#746`'s listed sites.
- Adding `^spinner-stops` to `tests/mac-check.sh` ensures real macOS `/bin/bash` 3.2 + BSD coverage during `codeo gate`.

## Outcome

Plan: `docs/plans/2026-12-31-746-spinner-stops-and-ticks.md` (one pull request, four tasks).

**Decided.** Apply `#733`'s `kill -STOP` + `pgrep -P` child `kill -KILL` + `kill -KILL` + `wait` pattern to `inst_spin_stop`, `prog_spin_stop`, `pool_spin_stop`, and `cap_spin_stop` (plus child cleanup in `gate_prog_spin_stop` and `kill -STOP` before `_codeo_kill_tree KILL` in `rel_dry_test_watch_stop`); guard all six listed `read -r -t <> <(:)` tick sites with `2>/dev/null <> <(:) || rr=$?` and `((rr <= 128))` `sleep` fallback; widen `lib/ui.sh:93` comment beyond Bash 5.2.

**Documentation.** No user doc page changes; add `changelog.d/746.md`.

### Footprint

```
files:      lib/ui.sh, install.sh, scripts/gate.sh, scripts/release.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-pool.sh, templates/containers/.devcontainer/codeo-container.sh, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo-pool.sh, .devcontainer/codeo-container.sh, tests/spinner-stops.test.sh, tests/mac-check.sh, tests/cmd-mode.test.sh, tests/serve-portable.test.sh, changelog.d/746.md, docs/plans/2026-12-31-746-spinner-stops-and-ticks.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-31 — planned: docs/plans/2026-12-31-746-spinner-stops-and-ticks.md · cost: unavailable · time: unavailable
