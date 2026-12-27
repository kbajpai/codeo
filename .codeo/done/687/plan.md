# Issue #687 — plan

| | |
|---|---|
| Issue | [#687](https://github.com/kbajpai/codeo/issues/687) — Release should pin plugin.sha itself after publishing |
| Branch | `feat/687-release-should-pin-plugin-sha` |
| Updated | 2026-12-27 |

## Where this stands

Plan complete and ready for `/codeo:implement`.

## Questions

None.

## Notes

- Per `.codeo/687/issue.md` Q1, the single release approval covers both merging the release PR and merging the post-publish `chore/pin-sha-<tag>` PR.
- `qc.requireDossier` is false on `kbajpai/codeo` (and none of the repo's suites match `.codeo/config.json` alone), so a `.codeo/config.json`-only `chore/pin-sha-<tag>` PR passes `codeo gate run <PR> --no-merge` cleanly without bypassing any gate or branch rule.
- All `codeo/gate` commit-status writes in `scripts/release.sh` are routed through a single `post_gate_status` helper to make future GitHub App token wiring (#689) straightforward.

## Outcome

Plan: `docs/plans/687-release-should-pin-plugin-sha.md`.

**Decisions.**
- Add Step 8 (`pin-sha`) in `scripts/release.sh` right after `tools/release.sh publish` succeeds, covered by the single interactive release approval (disclosed in the Release Summary before prompting): resolve the published tag's commit SHA on `origin`, verify it matches `merged_sha`, open (or resume) `chore/pin-sha-<tag>` from a detached worktree using `tools/release.sh pin-sha`, verify the diff touches only `.codeo/config.json` with `.plugin.ref == $tag` and `.plugin.sha == $tag_sha`, run `codeo gate run <pin_pr> --no-merge`, enforce `recheck_release_refs` + `recheck_bypass` + `recheck_release_refs`, post `codeo/gate` `success` in `local` mode via `post_gate_status`, squash-merge via `merge_release_pr`, verify `origin/<base>:.codeo/config.json` now carries `plugin.sha == $tag_sha`, delete `origin/chore/pin-sha-<tag>`, and fast-forward `$root`.
- Fail closed (exit non-zero, never report done) if any part of the pin PR step fails, stating that the tag is already published and naming `codeo release <tag>` to finish.
- Detect an already-published tag with missing or mismatched `plugin.sha` on `origin/<base>` in Step 2 (and `--preview`), entering an idempotent pin-only resume path (`run_pin_only_resume`) that resumes an existing open `chore/pin-sha-<tag>` PR (or pushed branch) or opens a new one, gates and merges it, and never re-runs `prepare` or `publish`. When `plugin.sha` already matches the published tag, refuse re-releasing as before.
- Extract `post_gate_status` in `scripts/release.sh` as the single place posting `codeo/gate` commit statuses.

**Rejected.** Leaving `pin-sha` as a manual post-publish command (failed twice in a row on v1.12.0 and v1.12.1); bypassing `codeo gate` or branch rules for the pin PR (explicitly prohibited by issue requirements); asking for a second interactive approval during a normal release (explicitly decided in Q1).

**Documentation.** `docs/release-checklist.md`, `skills/release/SKILL.md`, `docs/skills.md`, `changelog.d/687.md`, and `docs/plans/687-release-should-pin-plugin-sha.md`.

### Footprint

```
files:      scripts/release.sh, docs/release-checklist.md, docs/skills.md, skills/release/SKILL.md, tests/release-runner.test.sh, docs/plans/687-release-should-pin-plugin-sha.md, changelog.d/687.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-27 — planned: docs/plans/687-release-should-pin-plugin-sha.md · cost: unavailable
