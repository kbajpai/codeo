# Issue #687 — qc

| | |
|---|---|
| Issue | [#687](https://github.com/kbajpai/codeo/issues/687) — Release should pin plugin.sha itself after publishing |
| Branch | `feat/687-release-should-pin-plugin-sha` |
| Updated | 2026-12-27 |

## Where this stands

Round 1 clear. Forward to `/codeo:close`.

## Questions

None.

## Notes

- All test files in `tests/run.sh` and all 31 test files in `tests/mac-check.sh` passed in a clean detached environment (`setsid --wait env -i ...`).
- `scripts/containers.sh --check` (22/22 ok), `tools/shellcheck.sh` (0 warnings), `scripts/dossier-check.sh .codeo/687` (0 FAIL), and `scripts/overlap.sh --outside 687 --base origin/main` (empty) all passed.

## Outcome

### Round 1

2026-12-27

#### Checks

- `bash scripts/containers.sh --check` — pass (all 22 files ok)
- `bash tools/shellcheck.sh` — pass (0 warnings)
- `bash scripts/dossier-check.sh .codeo/687` — pass (0 FAIL findings)
- `bash scripts/overlap.sh --outside 687 --base origin/main` — pass (empty; all changed paths inside footprint)
- `bash tests/mac-check.sh` — pass (31/31 test files, all syntax checks ok, 193s)
- `bash tests/run.sh` — pass (all cases passed)
- Targeted suites: `tests/release-runner.test.sh`, `tests/release-skill.test.sh`, `tests/release.test.sh`, `tests/gnu-free.test.sh`, `tests/skills-doc.test.sh`, `tests/env-docs.test.sh` — pass

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| After a successful release, `plugin.sha` on `main` equals the tag's commit, with no manual step. | met | `scripts/release.sh` Step 8 (`pin-sha`) runs automatically after `tools/release.sh publish` under the single release approval (disclosed in the Release Summary before the `[y/N]` prompt), opens `chore/pin-sha-<tag>` via `tools/release.sh pin-sha`, runs `codeo gate run <PR> --no-merge`, enforces `recheck_release_refs` + `recheck_bypass` + `recheck_release_refs`, posts `codeo/gate` `success` in `local` mode via `post_gate_status`, squash-merges via `merge_release_pr`, verifies `origin/main:.codeo/config.json` has `plugin.sha == tag_sha`, deletes `origin/chore/pin-sha-<tag>`, and fast-forwards the home checkout. Verified by `full_release_pins_plugin_sha_and_passes_doctor_plugin_allow` in `tests/release-runner.test.sh`. |
| A release whose pin did not merge exits non-zero and names the way to finish. | met | Any failure in pin preparation, push, PR creation, gate, bypass check, status post, merge, or post-merge verification exits non-zero (3 on ref movement, 1 otherwise), suppresses completion output, states that the tag is already published, and names `codeo release <tag>` to finish. Verified by `pin_gate_failure_exits_nonzero_and_names_recovery` and `pin_merge_failure_and_fresh_pin_resume_plus_already_pinned_refusal` in `tests/release-runner.test.sh`. |
| Running it again completes the pin without republishing. | met | `check_pending_pin` in Step 2 (and `--preview`) detects an already-published tag on `origin` with missing or mismatched `plugin.sha` on `origin/<base>` and runs `run_pin_only_resume`, resuming an open `chore/pin-sha-<tag>` PR (or pushed branch) or opening a fresh one, gating and merging it without calling `prepare` or `publish`, and refusing re-release once `plugin.sha` matches. Verified by `rerun_resumes_open_pin_pr_without_republishing`, `pin_merge_failure_and_fresh_pin_resume_plus_already_pinned_refusal`, and `pin_only_resume_enforces_solo_bypass_guard` in `tests/release-runner.test.sh`. |
| `/codeo:doctor` passes `plugin-allow` on `main` after a release. | met | Real `scripts/doctor.sh` executed against the post-release `main` checkout with `CODEO_PLUGIN_BASE` pointed at the scratch bare origin reports `ok plugin-allow: kbajpai/codeo@v1.10.0, plugin.sha set` in `full_release_pins_plugin_sha_and_passes_doctor_plugin_allow`. |

#### Findings

- Blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-27 — qc round 1 clear: full test suite, mac-check (31/31), shellcheck, containers, dossier-check, and overlap checks passed · cost: unavailable
