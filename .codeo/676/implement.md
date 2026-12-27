# Issue #676 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/676 |
| Branch | `fix/676-doctor-do-not-fail-ruleset` |
| Updated | 2026-12-27 |

## Where this stands

Round 3 (gate send-back) needed no code change. Next: `/codeo:qc`.

## Questions

### Q1 — The gate failure does not come from this branch. How should #676 get past it?

`close.md` Round 2: local gate failed on the remote Linux worker.

Evidence (2026-12-26, dev container): `tests/run.sh` for the seven files the gate log names, in a checkout made as `scripts/gate-linux.sh` makes it (init, fetch, detached; no `origin`) with SIGINT ignored:

- `HEAD`: `gate`, `gnu-free-intake-lease`, `home-sync-overlays`, `init-overlay`, `intake-lease`, `role-guard` fail.
- `origin/main`: the same six fail.
- Normal checkout of `HEAD`: all seven pass.
- `serve-multiproject` did not fail here in any run; its gate failure is not explained.

Cause: `linux_remote_cmd` starts `gate-linux.sh` as a background job of a non-interactive shell, so SIGINT stays ignored (the local path resets it), and `unpack_ref` leaves no `origin/main` for overlays to be read from. The log is `tests/run.sh` output although the table marks `containers` as failed.

**Why it matters:** #676 cannot merge while the gate fails, and no change in this branch fixes it: the gate ships `gate-linux.sh` from its installed plugin.

**Options:**
- a. Run the Linux suites on the gatekeeper for now (`codeo gate config set linuxMode off`), queue #678 again, and file the gate defect as its own issue (recommended).
- b. File and fix the gate defect first, install the fix on the gate machine, then queue #678 again.

**Answer:**
A (answered in the conversation, 2026-12-27).

## Notes

- Later work: doctor's exemption ignores the `requireApproval` that `gate.sh` derives from `default-branch.json` when the key is unset, so a drifted 0-approval ruleset can pass doctor while `gate run` refuses.
- Later work: a non-boolean `gate.requireApproval` is treated as not `true` by the doctor's exemption; `gate.sh` rejects it.
- Later work: the paragraph in `CONTRIBUTING.md` on the local merge queue is stale about which ruleset rows doctor reads under `local` and about `default branch` requiring 0 approvals.
- Later work: `authz`, `manpage` and `worktree-pool` tests fail on the base commit `e8e38988`.
- Later work: the code-owner-on test does not tell `unverified` from `ok`; a markdown-mode assertion would.

- Later work: doctor reads the checkout's config and `default-branch.json`, while `gate.sh run` reads the base branch's trusted copy, so they can differ on a branch that changes either.

## Outcome

**Built.** `ruleset-review` is exempt for a repository with one push-capable collaborator under committed `gate.mode` `local` with 0 required approvals (8b12b032): `scripts/doctor.sh`, the gh stub and `tests/doctor-3.test.sh`.

**Documentation.** `docs/troubleshooting.md` (`ruleset-review`) and `changelog.d/676.md` (bd7af47d).

**Build.** Every suite's `build` (`true`) exits 0. During the tasks, `shellcheck` passed; `bash tests/run.sh` failed only in `authz`, `manpage` and `worktree-pool`, which fail the same way at `e8e38988`.

**Deviations.** The plan expected `bash tests/run.sh` to exit 0; it does not, for the reason above. Task 2 had no separate reviewer; the whole-branch review gave its verdict (no Critical or Important findings, ready to merge).

**In flight.** #665's footprint, pushed after this round started, shares `glob:changelog.d/**` with this one; each writes its own fragment.

### Round 2

2026-12-26
(send-back from qc.md round 1)

**Built.** One helper, `gate_require_approval`, gives the gate's effective approval rule to both the `ruleset-review` exemption and the `gate` row (5af10d09). Edge-case tests and doc wording from the review (68be45b2). qc F1, F3 and F4 are addressed; each was checked against the code and holds.

**Documentation.** `docs/troubleshooting.md`, `docs/skills.md`, `docs/configuration.md`, `changelog.d/676.md` (902070b6, 68be45b2); qc F2.

**Build.** Every suite's `build` exits 0. During the tasks `bash tests/run.sh doctor readme` and `shellcheck` passed. The full suites are `/codeo:qc`'s.

**Behaviour change.** The `gate` row now treats `gate.requireApproval: null` as unset and ignores a symlinked `default-branch.json`, as `gate.sh` does.

**Deviations.** One whole-branch review gated both tasks, not one per task; its four minor findings were then fixed without a second review.

### Round 3

2026-12-27
(send-back from close.md round 2)

**Built.** Nothing: the gate failure is not from this branch (Q1). No code or documentation changed.

**Gate.** Q1 answered A: the engineer runs `codeo gate config set linuxMode off` on the gatekeeper before queueing #678 again. The gate defect is drafted, not filed, on `codeo/intake` (`new-gate-linux-worker-fails-tests.kbajpai`). Whether a local gate run passes is untested.

**Build.** `main` is already contained; every suite's `build` exits 0.


## Log

- 2026-12-26 — built both tasks (`superpowers:subagent-driven-development`) · cost: codeo 1.12.0 · 18m · sonnet-5-6 311k in + 4.9M cached / 31k out · time: model 17m40s · tools 0m05s · network 0m15s · engineer 0m00s · idle 0m00s · wall 18m00s · on linux-x86_64
- 2026-12-26 — round 2: built both tasks (`superpowers:subagent-driven-development`, `receiving-code-review`) · cost: codeo 1.12.0 · 29m · sonnet-5-6 285k in + 6.5M cached / 33k out · time: model 26m56s · tools 0m04s · network 0m02s · engineer 2m02s · idle 0m00s · wall 29m04s · on linux-x86_64
- 2026-12-26 — gate failure checked, not from this branch; question raised (`receiving-code-review`, `systematic-debugging`) · cost: codeo 1.12.0 · 9m · sonnet-5-6 57k in + 2.2M cached / 7k out · time: model 0m51s · tools 0m05s · network 7m44s · engineer 0m00s · idle 0m00s · wall 8m40s · on linux-x86_64
- 2026-12-27 — round 3: Q1 answered, no code change; gate defect drafted on codeo/intake · cost: codeo 1.12.0 · 25m · sonnet-5-6 65k in + 3.3M cached / 12k out · time: model 1m19s · tools 0m09s · network 7m51s · engineer 16m06s · idle 0m00s · wall 25m25s · on linux-x86_64
