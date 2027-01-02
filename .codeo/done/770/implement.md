# Issue #770 — implement

| | |
|---|---|
| Issue | #770 |
| Branch | `fix/770-fix-agy-make-init-overlay` |
| Step | implement |
| Status | complete |

## Where this stands

All tasks in `docs/plans/2027-01-02-770-agy-init-overlay-and-issue-start.md` and QC Round 1 F1 fixes are implemented, verified, and pushed; ready for `/codeo:qc` Round 2.

## Questions

None.

## Outcome

### Round 1

- **Plan executed:** `docs/plans/2027-01-02-770-agy-init-overlay-and-issue-start.md`
- **Task 1 — `lib/issue-start.md` and `init` overlay:**
  - Updated `lib/issue-start.md` Paths 1 and 3 to name both `claude` and `agy` and Path 5 (`--sandbox`) to note `(Claude only; agy uses --container)`.
  - Updated `templates/containers/.codeo/overlays/init.md` and rendered it into `.codeo/overlays/init.md` so `/codeo:init` tailors hand-off output to the active engine (omitting `--sandbox` and naming `agy` sign-in/launch in `agy` mode while preserving all `claude`-mode routes and instructions).
- **Task 2 — Tests and changelog:**
  - Added assertions in `tests/issue-start.test.sh` (`the_default_names_both_engines_and_marks_sandbox_claude_only`) and `tests/init-overlay.test.sh`.
  - Added `changelog.d/770.md`.
- **Verification:** `scripts/containers.sh --check`, `tools/shellcheck.sh`, `tests/issue-start.test.sh`, `tests/init-overlay.test.sh`, `tests/readme.test.sh`, `tests/sandbox.test.sh`, `tests/containers.test.sh`, `tests/template-manifest.test.sh`, and `tests/changelog.test.sh` all passed.

### Round 2
(send-back from qc.md round 1)

- **Addresses QC Round 1 F1:**
  - Updated `exit 3` and `exit 1` bullets in `templates/containers/.codeo/overlays/init.md` (and rendered into `.codeo/overlays/init.md`) to say `the ways below that apply to the active engine` instead of `the three ways below`, aligning with the engine-aware omission of `--sandbox` in `agy` mode.
  - Tightened `tests/init-overlay.test.sh` to assert `"three ways below"` is absent and `'while in \`claude\` mode print all three routes'` and `'print the ways below that apply to the active engine'` are present.
- **Verification:** `scripts/containers.sh --check`, `tools/shellcheck.sh tests/init-overlay.test.sh tests/issue-start.test.sh`, `tests/init-overlay.test.sh`, `tests/issue-start.test.sh`, `tests/containers.test.sh`, and `tests/sandbox.test.sh` all passed.

## Log

- 2027-01-02 — implement round 2 complete (F1 fixed) · cost: codeo 1.15.0 · 83m · gemini-4-neon-high 437k in + 36.4M cached / 111k out · gemini-helium-tiered-xhigh 374k in + 5.3M cached / 95k out ·  · time: model 12m59s · tools 10m20s · network 3m37s · engineer 0m00s · idle 56m14s · wall 83m10s · on unrecorded

- 2027-01-02 — implement round 1 complete (Tasks 1–2) · cost: codeo 1.15.0 · 80m · gemini-4-neon-high 416k in + 33.6M cached / 107k out · gemini-helium-tiered-xhigh 296k in + 4.9M cached / 81k out ·  · time: model 11m15s · tools 10m04s · network 3m27s · engineer 0m00s · idle 55m12s · wall 79m58s · on unrecorded
