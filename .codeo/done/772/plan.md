# Issue #772 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/772 |
| Branch | `fix/772-fix-update-failed-removal-ends` |
| Updated | 2027-01-02 |

## Where this stands

Planned and ready for `/codeo:implement`.

## Questions

None.

## Notes

- Checked `inflight.sh --except 772`: no other workflow in flight.
- No invariants document, no shared environment, and no `wiki` module configured; `overlay.sh` defaults apply.

## Outcome

Plan: `docs/plans/2027-01-02-772-upd-cleanup-exit-status.md` (one pull request, two tasks: fix `upd_cleanup` with TDD tests + sync container templates, and add `changelog.d/772.md` + portability checks).
Shape: an executable implementation plan under `docs/plans/`.

**Decided.**
1. Capture `local status=$?` on entry to `upd_cleanup`, guard `exec 2>&"$upd_err_fd"`, `prog_spin_stop`, `rm -rf "$upd_tmp"`, and `rm -f "$upd_new"` with `|| true` (leaving stderr untouched so removal failures remain visible), and end with `return "$status"`.
2. Add `t_cleanup_failure_runs_all_removals_and_keeps_exit_status` in `tests/codeo-command-update-3.test.sh` testing both direct `upd_cleanup` EXIT-trap semantics (`exit 0`, `SIGINT`→130, `SIGTERM`→143, `exit 7`, second removal executed, error on stderr) and real `codeo update` / `codeo update --check` runs with a failing `rm` stub.

**Rejected.**
- Redirecting `rm` stderr to `/dev/null`: violates the requirement that failed removal errors stay visible on stderr.
- Replacing `set -e` globally around `cmd_update`: overly broad; guarding cleanup statements in `upd_cleanup` keeps `set -euo pipefail` intact everywhere else.

**Documentation.** No page under `docs/` moves; `changelog.d/772.md` is added.

**Intake questions resolved.** None.

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers.manifest, .devcontainer/codeo, tests/codeo-command-update-3.test.sh, changelog.d/772.md, docs/plans/2027-01-02-772-upd-cleanup-exit-status.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2027-01-02 — planned: docs/plans/2027-01-02-772-upd-cleanup-exit-status.md (engineering:architecture unavailable; applied options/trade-off structure directly) · cost: codeo 1.15.0 · 81m · gemini-4-neon-high 1.2M in + 12M cached / 37k out · time: model 7m46s · tools 2m53s · network 2m51s · engineer 61m46s · idle 6m11s · wall 81m27s · on unrecorded
