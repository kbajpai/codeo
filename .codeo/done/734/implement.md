# Issue #734 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/734 |
| Branch | `fix/734-fix-doctor-plugin-allow-lookup` |
| Updated | 2026-12-30 |

## Where this stands

Round 2: `main` with #735 merged in and the docs conflict resolved. Next: `/codeo:qc`.

## Questions

### Q1 — How should this work sit beside #735, which also claims `glob:docs/troubleshooting.md`?

**Why it matters:** decides whether the build starts now, waits for #735, or drops the docs sentence. #735 is on `docs/735-docs-complete-doctor-warning-rows`, assignee `kbajpai`, step `plan (working)`.
**Options:** proceed and coordinate · sequence after #735 · re-scope.

**Answer:**
Proceed and coordinate
(given in the conversation, 2026-12-30)

### Q2 — How should this work sit beside #735, which also claims `glob:changelog.d/**`?

**Why it matters:** decides whether the build starts now, waits for #735, or drops the changelog entry. #735 is on `docs/735-docs-complete-doctor-warning-rows`, assignee `kbajpai`, step `plan (working)`.
**Options:** proceed and coordinate · sequence after #735 · re-scope.

**Answer:**
Proceed and coordinate
(given in the conversation, 2026-12-30; one answer covered Q1 and Q2)

## Notes

## Outcome

Built both tasks of `docs/plans/2026-12-30-734-doctor-plugin-allow-core-sshcommand.md`.

- `90687ed2` — `scripts/doctor.sh` adds its batch-mode `ssh` to the `plugin-allow` lookup only when `GIT_SSH`, `GIT_SSH_COMMAND` and `core.sshCommand` are all unset; new case in `tests/doctor-3.test.sh`.
- `513e384a` — `docs/troubleshooting.md` (**plugin-allow** paragraph), a test for it, and `changelog.d/734.md`.

**Build.** Every configured suite's `build` command (`true`) exits 0. No shared environment, so nothing was deployed.

**Deviations from the plan.** None in the code. The tasks' proof of done, `bash tests/run.sh` exiting 0, was not met in this checkout: `git-env.test.sh` fails here, apparently because this checkout's local `.git/config` sets `user.name`; it passes in a clean clone of the finished branch. `/codeo:qc` should confirm the full suite.

**Review notes, not acted on (both minor).** The new troubleshooting sentence is slightly broad: a failed lookup against a local-path or `file://` origin is a ❌, not ⚠️, and 20 seconds is the default limit. `GIT_SSH` together with `core.sshCommand` has no test of its own.

### Round 2 — 2026-12-30
(after qc.md Q1: sequenced after #735, which merged as PR #736)

Merged `origin/main` (`29754f8a`). One conflict, `docs/troubleshooting.md`, in the one-line **plugin-allow** paragraph: kept #735's text (the two `cannot verify` rows and the `<default-branch>` wording) and added this branch's SSH-command sentences. Dropped this branch's closing sentence about the ⚠️ row, which #735 now covers precisely; the 20-second limit reads "by default". That also settles the round 1 note that the sentence was too broad.

**Also changed on main, re-checked.** `CONTRIBUTING.md` and `docs/skills.md` merged cleanly; this branch changes neither.

**Checks on the merged tree.** `tests/doctor-3.test.sh` and `tests/links.test.sh` pass. Every suite's `build` command is `true`. No shared environment, so nothing was deployed. The full suites are `/codeo:qc`'s.

## Log

- 2026-12-30 — built tasks 1-2 (90687ed2, 513e384a) · cost: codeo 1.14.0 · 29m · sonnet-5-6 328k in + 5.5M cached / 30k out · time: model 27m46s · tools 0m09s · network 0m03s · engineer 1m10s · idle 0m00s · wall 29m08s · on linux-aarch64
- 2026-12-30 — round 2: merged main, resolved docs/troubleshooting.md · cost: codeo 1.14.0 · 4m · sonnet-5-6 34k in + 1.6M cached / 4k out · time: model 0m29s · tools 3m20s · network 0m08s · engineer 0m00s · idle 0m00s · wall 3m57s · on linux-aarch64
