# Issue #262 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/262 |
| Branch | `feat/262-add-codeo-update-dry-run` |
| Updated | 2026-12-03 |

## Where this stands

All six tasks of `docs/plans/2026-12-03-update-release-tags-and-check-262.md` are built, reviewed and committed, the whole-branch review is clean (Ready to merge, no Critical or Important findings), and `bash tests/run.sh` ends `all cases passed` on the tree after merging `origin/main` (commit 699a7a8). The build (`true`) has nothing to run. What is open: Q1-Q4 below. Q1-Q3 are overlaps `overlap.sh` found with workflows that started after the plan was approved or since changed; Q4 is a path outside the plan's footprint. `## Outcome` stays pending until they are answered, and this step does not hand off to `/codeo:qc` before then.

## Questions

### Q1 — #201 plans edits to three paths this branch also edits. How do you want to handle it?

**Why it matters:** #201 (branch `feat/201-add-server-side-backstop-issue`, assignee kbajpai, step `plan`, waiting on `/codeo:implement`) lists `templates/containers.manifest`, `docs/setting-up.md` and `docs/container-templates.md` in its footprint; this branch changes all three (the manifest's revisions for `codeo` and `codeo.1`, and one `CODEO_RAW_URL` sentence in each page). #201's own footprint already records `beside #262 — ... different lines (Q9)`. The manifest is the one certain conflict: whichever branch merges second resolves it by re-running `containers.sh --stamp`.
**Overlaps:** `templates/containers.manifest`, `docs/setting-up.md`, `docs/container-templates.md` (as `glob:templates/containers.manifest`, `glob:docs/setting-up.md`, `glob:docs/container-templates.md`) with #201.
**Options:** proceed and coordinate (my recommendation: different lines, and #201 recorded the same) · sequence after #201 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Go with your picks"; recorded by the skill.)

### Q2 — #263 (shell completions) is at `qc` and shares `tests/codeo-help.test.sh` with this branch. How do you want to handle it?

**Why it matters:** `plan.md` Q6 settled the rest of the overlap with #263 as *proceed and coordinate*, on the assumption that this branch merges first. #263 has since reached `qc` (its branch already changes `.devcontainer/codeo`, `codeo.1`, `tests/codeo-command.test.sh` and `tests/manpage.test.sh`), so it may merge before this one. The one path that question did not name is `tests/codeo-help.test.sh`, where this branch changed one line (the `update` ENVIRONMENT list now includes `CODEO_REPO_URL`) and #263 changed the same file. If #263 merges first, this branch merges `main` again and re-runs `bash scripts/containers.sh --stamp`, `--force` and `bash tools/man-embed.sh`, which is the same work as the merge already done once in 699a7a8.
**Overlaps:** `tests/codeo-help.test.sh` with #263 (the earlier overlap is `plan.md` Q6).
**Options:** proceed and coordinate (my recommendation, as Q6 settled: whoever merges second merges `main`, re-stamps and re-embeds) · sequence after #263 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Go with your picks"; recorded by the skill.)

### Q3 — #273 (local build context) plans edits to 12 paths this branch also edits. How do you want to handle it?

**Why it matters:** #273 (branch `feat/273-build-dev-container-image-local`, assignee kbajpai, step `plan`, waiting on `/codeo:implement`) lists `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `templates/containers.manifest`, `.devcontainer/README.md`, `tests/codeo-command.test.sh`, `docs/setting-up.md` and `docs/container-templates.md`; this branch changes every one of them. #273's footprint already records `beside #262` (Q5, Q8). The conflicts to expect are the template stamps, the manifest and the embedded man page (each resolved by `containers.sh --stamp` and `tools/man-embed.sh`); #273 changes the container launcher, not `cmd_update`.
**Overlaps:** the nine paths above (as `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:templates/containers.manifest`, `glob:.devcontainer/README.md`, `glob:tests/codeo-command.test.sh`, `glob:docs/setting-up.md`, `glob:docs/container-templates.md`) with #273.
**Options:** proceed and coordinate (my recommendation, and what #273 recorded) · sequence after #273 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Go with your picks"; recorded by the skill.)

### Q4 — This branch changed `tests/codeo-help.test.sh`, which the plan's footprint does not list. How should the footprint be corrected?

**Why it matters:** `overlap.sh --outside 262` prints `tests/codeo-help.test.sh`: the plan's `### Footprint` (`plan.md`) does not cover it, and `qc-verdict` fails the pull request when a changed path is missing from the footprint. The change is one line, the `update` entry's expected ENVIRONMENT list gaining `CODEO_REPO_URL` (Task 1's help text names it, so the test that compares the help with its expectation needs it). This step never edits `plan.md`, so the footprint cannot be corrected here.
**Options:** send it back to `/codeo:plan` for a footprint-only round that adds `tests/codeo-help.test.sh` to `files:` (my recommendation: it is one line and keeps `qc-verdict` honest) · you edit the footprint yourself and say so here · drop the test change (not possible: the help-versus-test comparison would fail).

**Answer:**
Send it back to `/codeo:plan` for a footprint-only round that adds `tests/codeo-help.test.sh` to `files:`. (Engineer, 2026-12-03: "Go with your picks"; recorded by the skill.)

## Notes

- 2026-12-03 — round 1 started from `origin/main` already merged; by the end of the round `main` had moved (#257 and #264 merged). `sync-main.sh` at the end reported conflicts in seven files; resolved against both changes' intent and committed as 699a7a8:
  - `templates/containers/.devcontainer/codeo` and `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1` and `.devcontainer/codeo.1`: the `codeo-template` stamp line (both sides had bumped it): kept this branch's, then `bash scripts/containers.sh --stamp` renumbered them to 11 and 4 and `--force` re-rendered the copies.
  - `templates/containers.manifest`: same, re-stamped.
  - `.devcontainer/README.md` and `docs/updating.md`: #264 edited the sentence this plan leaves for it ("run `codeo update` a second time"): kept this branch's rewritten `codeo update` paragraph and replaced that one sentence with #264's ("... So one `codeo update` is enough.").
  - Also changed on `main`: #264 added `tools/man-embed.sh` and an embedded copy of the man page in the `codeo` template (`codeo_man_page`), which this branch's man-page edits made stale, so it was regenerated with `bash tools/man-embed.sh` (`--check` now exits 0). `cmd_update` itself was not touched by #264. #257 changed wording in other paragraphs of the same pages and merged cleanly.
  - Re-checked against the plan after the merge: `bash tests/run.sh` ends `all cases passed`; `containers.sh --check` exits 0.
- 2026-12-03 — whole-branch review (sonnet, per `models.subagent`; no escalation): Ready to merge, no Critical or Important findings. Deferred Minors, none blocking: `Would fetch 1 files` grammar (the plan's wording says `files`); a man-page-only difference whose install fails prints `Fetched 0 files` and `(files refreshed)` rather than the already-newest line; the `cmp` check runs after the release lookup; `NO_COLOR` wording in `docs/updating.md` and the man page ("set" where the code needs a non-empty value); the man page omits the `#!` check; two vacuous assertions in `t_check_changes_nothing` and `expect_check_clean`; the sparse-array `unset` in `upd_swap`'s man-page backup branch (untested).
- 2026-12-03 — worth the engineer's eye (reviewer's Minor 1): a failed `SHA256SUMS` fetch of any kind (a timeout or a 5xx, not only a 404) is read as "this release publishes no SHA256SUMS", so the update goes ahead unverified with one note. That is what #260's criterion says ("a release without `SHA256SUMS` updates with one note") and the files still come over TLS; treating only 404 as "none" is a hardening that would be its own issue. Later work, no issue yet: harden `codeo update` so only a 404 for `SHA256SUMS` means "none" and any other fetch error refuses.
- 2026-12-03 — one deferred Minor from Task 5 proved load-bearing and was fixed in e188457: `changelog.d/262.md` said `Config schema: unchanged` where its siblings say `none`, and `tools/changelog.sh` refuses fragments that disagree (two `tests/release.test.sh` cases failed).
- 2026-12-03 — deviations from the plan, none changing what it builds: `tests/codeo-help.test.sh` changed (Q4); the `update` help text in the `codeo` template was corrected in Task 5's fix round (it carried the same wrong rollback wording as the pages); `cm_run` in `tests/codeo-command.test.sh` runs from a scratch directory and sets `TMPDIR` for the check tests.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-03 — Q1-Q4 raised after building Tasks 1-6 (commits 01b1f7f..e188457, merge 699a7a8) · cost: codeo 1.0.14 · 117m · sonnet-5-5 1.1M in + 36.7M cached / 227k out
