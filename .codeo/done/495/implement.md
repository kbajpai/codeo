# Issue #495 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/495 |
| Branch | `fix/495-stop-doctor-skipping-base-branch` |
| Updated | 2026-12-19 |

## Where this stands

Round 1 is done. All nine tasks of `docs/plans/2026-12-19-doctor-ruleset-rows-follow-committed-gate-mode-495.md` are built and committed, the build passes, and nothing is open. The next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-19 — `sync-main.sh` found the branch already contained `origin/main`; `overlap.sh` printed nothing at the start of the round.

## Outcome

**Built.** Tasks 1-9, on the subagent model `sonnet`, each reviewed before the next:
- `77f39a0` (Task 1): `scripts/doctor.sh` keeps the committed `gate.mode` in `gate_repo_mode`; it alone drives the ruleset fetch guard and the seven-row skip. The `(your user setting)` suffix and `gate_mode_src` are gone; the `gate` row still follows the effective mode; the header comment is corrected. `tests/doctor-3.test.sh`: two cases rewritten, three added (weak ruleset, user `local` over committed `local`, committed mode absent), the invalid-user-file case strengthened, helper `gate_all_skipped`.
- `302713d` (Tasks 2-8): the pin `doctor_gate_docs_say_the_committed_mode_decides`, and one sentence or clause in each of `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md` (one hunk, the `**gate.**` entry), `docs/setting-up.md`, `docs/skills.md`, `docs/release-checklist.md` (step 5, two sentences).
- `12cfade`: two wording fixes the batch review asked for, a comma splice in `docs/configuration.md` and a clause in `docs/troubleshooting.md` that said every row fails on a repository with no rulesets (two rows stay ok).
- `cde1627` (Task 9): `changelog.d/495.md`.
- Task 9 Step 2 was run by the controller, not a subagent: the note on #491 is posted (https://github.com/kbajpai/codeo/issues/491#issuecomment-7874025905).

**Documentation pages changed.** The six pages above, one task each, and the header comment of `scripts/doctor.sh`. No page outside the plan was written; no behaviour went undocumented.

**Build.** The `shell` suite's build is `true`: exit 0. For information only (QC grades the suites): `bash tests/doctor-3.test.sh` prints `all cases passed`, and `bash tests/run.sh` failed only the known container-only `review.test.sh` case (`run_repo_context_fails_closed_when_a_header_file_cannot_be_removed`, want 15 got 127).

**Deviations from the plan.**
- Tasks 2-8 ran as one batch: one implementer, one commit, one review, because the plan says no commit may leave the suite red and Tasks 3-7 each say "commit with Task 8's commit".
- The two wording fixes in `12cfade` are not in the plan; they correct accuracy and grammar the review found in text the plan prescribed.
- The final whole-branch review ran on `sonnet`, not a more capable model, because codeo passes the configured subagent model on every dispatch.
- Deferred minors, accepted: `gate_rows` in `tests/doctor-3.test.sh` is a global used only by `gate_all_skipped`; the older `doctor_gate_local_skips_the_ruleset_reads` still lists the seven rows itself instead of calling `gate_all_skipped`; `docs/skills.md` puts the ruleset-row clause inside the `gate`-row parenthetical, as the plan placed it; the pin's positive check could be satisfied by an unrelated mention (it fails on every old page, so it is a real guard today).

## Log

- 2026-12-19 — implemented: plan tasks 1-9 (5 commits), build ok · cost: codeo 1.4.0 · 53m · sonnet-5-5 413k in + 10.6M cached / 48k out · time: model 50m32s · tools 2m15s · network 0m05s · engineer 0m00s · idle 0m00s · wall 52m52s · on linux-x86_64
