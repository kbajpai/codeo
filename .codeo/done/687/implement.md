# Issue #687 — implement

| | |
|---|---|
| Issue | [#687](https://github.com/kbajpai/codeo/issues/687) — Release should pin plugin.sha itself after publishing |
| Branch | `feat/687-release-should-pin-plugin-sha` |
| Updated | 2026-12-27 |

## Where this stands

Implementation complete and verified; ready for `/codeo:qc`.

## Questions

None.

## Notes

- All `codeo/gate` commit-status writes in `scripts/release.sh` now flow through `post_gate_status`, giving a single integration seam for future GitHub App token wiring (#689).
- No new `CODEO_*` environment variables were added; all tests reuse existing seams (`CODEO_RELEASE_TOOL_CMD`, `CODEO_RELEASE_GATE_CMD`, `CODEO_RELEASE_CONFIRM`, `CODEO_PLUGIN_BASE`).

## Outcome

Plan implemented: `docs/plans/687-release-should-pin-plugin-sha.md`.

**Implemented.**
- `scripts/release.sh`:
  - Added `post_gate_status` and routed all `codeo/gate` status writes (`recheck_release_refs`, `refuse_approved_merge`, `merge_release_pr`, release PR merge, pin PR merge) through it.
  - Added `resolve_origin_tag_sha`, `read_base_plugin_pin`, `check_pending_pin`, `find_open_pin_pr`, `verify_pin_commit`, `run_pin_sha_in_wt`, `prepare_pin_pr`, `run_pin_gate`, `merge_verified_pin_pr`, `cleanup_release_artifacts`, and `run_pin_only_resume`; updated `rel_cleanup` to remove `rel_pin_wt` on exit/signal.
  - Updated `main()` so Step 8 automatically opens (or resumes) `chore/pin-sha-$tag` after `tools/release.sh publish`, runs `codeo gate run <pin_pr> --no-merge`, enforces `recheck_release_refs` + `recheck_bypass` + `recheck_release_refs`, posts `codeo/gate` `success` in `local` mode, squash-merges via `merge_release_pr`, verifies `origin/$base_branch:.codeo/config.json` has `plugin.sha == tag_sha`, deletes `origin/chore/pin-sha-$tag`, and fast-forwards `$root` — all covered by the single release approval disclosed in the Release Summary.
  - Fail-closed behavior on any pin failure: exits non-zero (3 on ref movement, 1 otherwise), never prints release completion, states the tag is already published, and names `codeo release <tag>` to finish.
  - Idempotent pin-only resume in Step 2 (and `--preview`): re-running `codeo release <tag>` or bare `codeo release` when `<tag>` is published on `origin` and `origin/<base>` has missing or mismatched `plugin.sha` completes the pin (resuming an open pin PR or opening a fresh one, supporting `--dry-run` and `--prepare-only`) without calling `prepare` or `publish`, while refusing re-release once `plugin.sha` already matches.
- `docs/release-checklist.md`, `skills/release/SKILL.md`, `docs/skills.md`, `changelog.d/687.md`: documented the automated post-publish `plugin.sha` pin PR under the single release approval, failure behavior, and idempotent re-run recovery.
- `tests/release-runner.test.sh`: upgraded stub `gh`/`stub-release-tool.sh`/`stub-gate.sh` to handle both `release/*` and `chore/pin-sha-*` PRs, tag creation, and `pin-sha`, and added Cases 20–24 covering full release auto-pin + real `scripts/doctor.sh` `plugin-allow` verification, pin gate/merge failure recovery instructions, open-PR resume without republishing, fresh-PR resume with `--preview`/`--dry-run`/`--prepare-only`/already-pinned refusal, and solo bypass guard enforcement on pin-only resume.

**Deviations.** None.

## Log

- 2026-12-27 — implemented #687 per `docs/plans/687-release-should-pin-plugin-sha.md` · cost: unavailable
