# Issue #711 — plan

| | |
|---|---|
| Issue | [#711](https://github.com/kbajpai/codeo/issues/711) — fix: tests fail on the Ubuntu 24.04 arm64 pool worker (clock token table, interrupted lease, file order) |
| Branch | `fix/711-fix-tests-fail-ubuntu-24` |
| Updated | 2026-12-29 |

## Where this stands

Plan written and committed at `docs/plans/711-ubuntu-24-arm64-fixes.md`. Ready for `/codeo:implement`.

## Questions

None.

## Notes

- All four root causes were directly reproduced and proven on `spark.lan` (Ubuntu 24.04 aarch64, bash 5.2.21, jq 1.7, GNU coreutils 9.4).
- No overlap with other in-flight workflows.

## Outcome

- **Plan file:** `docs/plans/711-ubuntu-24-arm64-fixes.md`
- **Shape:** Scoped implementation plan under `docs/plans/`.
- **Decisions:**
  - Parenthesize `$rows` array sum in `scripts/clock.sh` for jq 1.7 compatibility.
  - Replace bare `return` with `return 0` in `scripts/intake.sh` for Bash 5.2 `EXIT`-trap compatibility.
  - Use `kill -KILL` + temp-file cleanup in `scripts/gate.sh`'s `gate_prog_spin_stop()` to avoid Bash 5.2 `initialize_subshell()` dropped-SIGTERM deadlocks (rejected polling `kill -0` because zombie children cause 2s stalls per phase, and rejected `SIGUSR1` after proving it also loses signals in Bash 5.2).
  - Use `LC_ALL=C ls` in multi-entry `ls` assertions in `tests/wiki.test.sh` and `tests/agy-boundary.test.sh`.
- **Documentation pages moved:** None.

### Footprint

```
files: scripts/clock.sh, scripts/intake.sh, scripts/gate.sh, tests/wiki.test.sh, tests/agy-boundary.test.sh, changelog.d/711.md, docs/plans/711-ubuntu-24-arm64-fixes.md
wiki: none
exclusive: none
sequenced: none
```

## Log

- 2026-12-29 — planned: docs/plans/711-ubuntu-24-arm64-fixes.md · cost: unavailable · time: unavailable
