# Issue #758 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/758 |
| Branch | `fix/758-fix-update-check-can-refresh` |
| Owner | kbajpai |
| Updated | 2026-12-31 |

## Where this stands

Branch `fix/758-fix-update-check-can-refresh` off `main` at `200400be4617401428f6319d7b6cd62f9976e31b`.
Ready for `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-31 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/758 — fix(update): --check can refresh a git index, and an interrupted run loses cleanup errors |
| State | open · labels `bug`, `priority: low` |
| Branch | `fix/758-fix-update-check-can-refresh` off `main` at `200400be4617401428f6319d7b6cd62f9976e31b` |
| Board | Ready → In progress |

**Problem.** Two small faults in `codeo update`, both found in #745 QC. The controller's own
`--check` runs `git status` in the home checkout without `GIT_OPTIONAL_LOCKS=0`, so that index may
be refreshed, although the help says `--check` writes nothing. An INT or TERM during a worker call
exits with stderr still redirected to `/dev/null`, so anything the EXIT trap reports is lost.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] After `codeo update --check`, the home checkout's `.git/index` is unchanged.
- [ ] A cleanup error written during an INT or TERM exit appears on stderr.

**Out of scope.** Worker result reporting (filed separately).

**Open at intake.** None stated in the issue.

## Log

- 2026-12-31 — initialized: branch fix/758-fix-update-check-can-refresh off main at 200400be4617401428f6319d7b6cd62f9976e31b · cost: codeo 1.15.0 · 1m · sonnet-5-6 82k in + 550k cached / 5k out · time: model 0m35s · tools 0m00s · network 0m09s · engineer 0m00s · idle 0m00s · wall 0m44s · on unrecorded
