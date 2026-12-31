# Issue #747 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/747 |
| Branch | `fix/747-fix-tests-gate-hangup-case` |
| Updated | 2026-12-30 |

## Where this stands

Planned and approved. Next: commit the plan file and run `/codeo:implement`.

## Questions

None.

## Notes

- Checked `inflight.sh --except 747`: `#745` (`feat/745-feat-update-update-pool-workers`) is in flight and touches container templates/codeo update files only; zero overlap with `tests/gate.test.sh` or `changelog.d/747.md`.
- Also aligned `.codeo/747/issue.md` with the dossier header/section conventions (`dossier-check.sh`).

## Outcome

Plan: `docs/plans/2026-12-30-747-tests-gate-sighup-ignored.md` (one pull request, two tasks).
Shape: a plan under `docs/plans`, with no reference document.

**Decided.**
1. Detect an ignored `SIGHUP` in pure bash via a child `bash -c 'trap "exit 42" HUP; kill -HUP $$ 2>/dev/null; exit 0'` probe (works on Linux, macOS, and Bash 3.2+ without `/proc` or external tools).
2. When `SIGHUP` is ignored on entry, restore default `SIGHUP` disposition before execing `gate.sh` via `env --default-signal=HUP` (GNU/uutils coreutils) or `perl` (macOS/Linux fallback), each verified by the same probe; if neither is available, print an explicit `SKIP:` line stating why and return cleanly.
3. Under the default `SIGHUP` disposition, keep the direct `exec bash "$plugin_root/scripts/gate.sh" run 7` path unchanged so exit 129 is always asserted.
4. Add regression case `t_hangup_under_ignored_sighup_passes` in `tests/gate.test.sh`.

**Rejected.**
- Using `python3` to reset `SIGHUP`: violates `CONTRIBUTING.md`'s rule that committed test code stays plain bash and does not require Python.
- Unconditionally skipping whenever `SIGHUP` is ignored: resetting via `env --default-signal=HUP` or `perl` allows the real exit-129 hangup check to run even inside tool shells that ignore `SIGHUP`, while still skipping cleanly if neither helper is available.
- Reading `/proc/self/status` `SigIgn`: Linux-only and not portable to macOS/BSD.

**Documentation.** No page under `docs/` moves; `changelog.d/747.md` is added.

### Footprint

```
files:      tests/gate.test.sh, changelog.d/747.md, docs/plans/2026-12-30-747-tests-gate-sighup-ignored.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-30 — planned: docs/plans/2026-12-30-747-tests-gate-sighup-ignored.md · cost: unavailable · time: unavailable
