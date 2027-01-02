# Issue #788 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/788 |
| Branch | `fix/788-fix-release-subshell-can-kill` |
| Updated | 2027-01-02 |

## Where this stands

Plan written and committed at `docs/plans/2027-01-02-788-release-watcher-owner.md`. Ready for `/codeo:implement`.

## Questions

None.

## Notes

- Follows `#760` (`lib/ui.sh` `_ui_spin_owner` and `scripts/gate.sh` `gate_prog_spin_owner`) using Bash 3.0+ `${BASH_SUBSHELL:-0}` so `scripts/release.sh` remains Bash 3.2 and BSD safe.
- `overlap.sh 788` returned empty (no in-flight conflicts).

## Outcome

Plan: `docs/plans/2027-01-02-788-release-watcher-owner.md`.

**Approach.** Track the owning subshell nesting depth (`${BASH_SUBSHELL:-0}`) in `_rel_watch_owner` beside `_rel_watch_pid` in `scripts/release.sh`. Guard `rel_dry_test_watch_stop`, `rel_dry_test_watch_start`, and `rel_gate_watch_start` so a subshell cannot stop or replace an active parent watcher while the owning shell still stops the watcher and restores the cursor (via `lib/ui.sh`'s `_ui_cursor_owner`-guarded `ui_cursor_show`) on normal exit and `SIGINT`.

**Alternatives considered.**
- `$BASHPID`: requires Bash 4.0+, violates Bash 3.2 / macOS portability.
- `jobs -p`: slower, behaves inconsistently across subshells/pipelines, and does not guard watcher start.

**Documentation.** No page under `docs/` moves; `changelog.d/788.md` is added.

**Intake questions resolved.** None.

### Footprint

```
files:      scripts/release.sh, tests/spinner-stops.test.sh, changelog.d/788.md, docs/plans/2027-01-02-788-release-watcher-owner.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2027-01-02 — planned: docs/plans/2027-01-02-788-release-watcher-owner.md · cost: codeo 1.16.0 · 2m · gemini-4-neon-medium · time: model 0m45s · tools 0m30s · network 0m15s · engineer 0m00s · idle 0m00s · wall 1m30s · on linux-x86_64
