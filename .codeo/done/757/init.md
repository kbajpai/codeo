# Issue #757 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/757 |
| Branch | `fix/757-fix-update-pool-update-can` |
| Owner | kbajpai |
| Base | `main` @ `200400be` |
| Updated | 2026-12-31 |

## Where this stands

Initialized on `fix/757-fix-update-pool-update-can` off `main` @ `200400be`. Ready for `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-31 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/757 — fix(update): a pool update can report a worker updated when it was not |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/757-fix-update-pool-update-can` off `main` at `200400be` |
| Board | Ready → In progress |

**Problem.** A pool update can count a worker as updated when it was not fully updated. The controller runs the worker's `codeo update -q`, which drops the notes for a failed home checkout sync or completion update, and the run exits 0. The new version is assumed from exit 0 and never read back. The remote `PATH` puts `~/.local/bin` and the Homebrew paths first, so a worker with two installs can have the wrong `codeo` updated.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A failed home checkout sync or completion update on a worker is shown on the controller.
- [ ] A worker whose version after the update is not the requested tag is not counted as updated.
- [ ] On a worker with two installs, the one the pool scripts use is updated.
- [ ] `docs/updating.md` matches the behaviour, including for older workers.

**Out of scope.** `--check` and interrupt handling (filed separately).

**Open at intake.** Nothing. The issue notes it was found by reading the code and by the #745 QC reviews, and was not tried on a real worker. Its key requirements also say that workers on older releases keep working, and what they cannot report is documented. Code pointers: `.devcontainer/codeo` (`upd_worker`, `upd_remote`, `upd_note`); `.codeo/done/745/qc.md` F26, F28, F29, F33.

## Log

- 2026-12-31 — initialized: branch fix/757-fix-update-pool-update-can off main at 200400be · cost: codeo 1.15.0 · 0m · sonnet-5-6 61k in + 292k cached / 4k out · time:  · time: model 0m23s · tools 0m00s · network 0m05s · engineer 0m00s · idle 0m00s · wall 0m28s · on unrecorded
