# Issue #772 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/772 |
| Branch | `fix/772-fix-update-failed-removal-ends` |
| Owner | kbajpai |
| Updated | 2027-01-02 |

## Where this stands

Initialized branch `fix/772-fix-update-failed-removal-ends` off `origin/main` at `bb9bea9af60d9bb54737bc5a01d6864e6884cc22`, claimed `#772`, and handed off to `/codeo:plan`.

## Questions

None.

## Notes

- 2027-01-02 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/772 — fix(update): a failed removal ends codeo update's exit cleanup early and changes the exit status |
| State | open · labels `bug`, `priority: low` |
| Branch | `fix/772-fix-update-failed-removal-ends` off `main` at `bb9bea9af60d9bb54737bc5a01d6864e6884cc22` |
| Board | Ready → In progress |

**Problem.** `upd_cleanup` in `templates/containers/.devcontainer/codeo` runs its removals (`rm -rf "$upd_tmp"` and `rm -f "$upd_new"`) sequentially under `set -euo pipefail`. When the first removal fails, `set -e` aborts the `EXIT` trap early: the second removal is skipped and the run exits with the failed `rm`'s status (1) instead of preserving its own exit status (0 on success, 130 on SIGINT, 143 on SIGTERM, or any other failure exit code).

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With a failing first removal, the second removal still runs.
- [ ] A run interrupted by SIGINT exits 130, and by SIGTERM 143, when a removal fails.
- [ ] A successful run exits 0 when a removal fails.
- [ ] A run that fails for another reason keeps that exit status.
- [ ] The failed removal's error appears on stderr.
- [ ] A test with a removal that fails covers these cases.

**Out of scope.** The exit traps of other commands; the other #757 and #758 leftovers (#768 covers the #757 ones).

**Open at intake.** None.

## Log

- 2027-01-02 — initialized: branch fix/772-fix-update-failed-removal-ends off main at bb9bea9af60d9bb54737bc5a01d6864e6884cc22 · cost: codeo 1.15.0 · 81m · gemini-4-neon-high 1.2M in + 10.4M cached / 32k out · time: model 7m36s · tools 2m12s · network 2m45s · engineer 61m46s · idle 6m11s · wall 80m30s · on unrecorded
