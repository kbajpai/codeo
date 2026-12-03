# Issue #262 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/262 |
| Branch | `feat/262-add-codeo-update-dry-run` |
| Updated | 2026-12-03 |

## Where this stands

Q1-Q4 are answered (Q1-Q3 proceed and coordinate; Q4 send the footprint back to `/codeo:plan`). All six tasks are built, reviewed and committed and the suite passes. Next: a footprint-only round of `/codeo:plan` adds `tests/codeo-help.test.sh` to the `files:` of `plan.md`'s footprint (Q4), then `/codeo:qc`. The build is `true`, which has nothing to run.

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

**Built.** All six tasks of `docs/plans/2026-12-03-update-release-tags-and-check-262.md`, as commits `01b1f7f`..`e188457` on this branch (a task's fixes are separate commits):
1. `01b1f7f` — `codeo update` resolves the highest `vX.Y.Z` release tag (`git ls-remote`, as `install.sh` does) and takes `--version`, `-q`, `--color=`, `--dry-run`/`--check`; `CODEO_RAW_URL` is the whole base and refuses `--version`.
2. `bf35181`, `bc48948` — every download is checked against the release's `SHA256SUMS` (a mismatch or an omission is refused; none published is one note), and the swap backs up, installs and rolls back, so a failure at any point changes nothing; the four part-way messages are gone.
3. `29aa338`, `73ddffa` — apt-style `Get:N`/`Hit:N`/`Fetched` output and `codeo vA → vB`, `codeo is already the newest version (vX.Y.Z).`, `-q`, colour (`auto`/`always`/`never`, `NO_COLOR`), and the closing line when the installed plugin or `plugin.ref` differs from the host command.
4. `a51ca34` — `codeo update --check` (`--dry-run`): the same resolve, fetch, verify and compare steps, `Would get`/`Hit` lines, a `Would fetch` summary, `K files would change; run codeo update`, exit 100 when an update is available and 0 when current, nothing written (staging under `$TMPDIR`).
5. `fba6c1e`, `930441b` — documentation (below) and a changelog fragment.
6. `e188457` — the whole-suite check found `changelog.d/262.md`'s `Config schema` header disagreeing with its siblings; fixed.
Then `699a7a8` merges `origin/main` (#257 and #264 had merged): stamps, manifest and two paragraphs resolved, the man page embedded in the `codeo` template regenerated (Notes above).

**Documentation changed.** `.devcontainer/README.md` (the `codeo update` paragraph, the command row, the exit-code table, the `CODEO_RAW_URL` sentences), `docs/updating.md` (*Updating the codeo host command*, with transcripts and a Mermaid flowchart), `docs/setting-up.md` and `docs/container-templates.md` (one `CODEO_RAW_URL` sentence each), the man page template `codeo.1` and the command's own `update` help text, plus `changelog.d/262.md`. The root `README.md` is unchanged as the plan said. #264's "one `codeo update` is enough" sentence is in place of the old second-run sentence.

**Build result.** The configured `shell` suite's build is `true`: nothing to run. (Not graded here: `bash tests/run.sh` was run after the last commit for the task 6 proof and again after the merge, and ends `all cases passed`; `/codeo:qc` grades.)

**Deviations from the plan.** `tests/codeo-help.test.sh` changed (one line: `CODEO_REPO_URL` in the `update` ENVIRONMENT expectation), which the plan's footprint does not list: per Q4 the footprint goes back to `/codeo:plan` for a one-path round before `/codeo:qc`, since `qc-verdict` fails a changed path the footprint lacks. The `update` help text in the template was corrected in Task 5's fix round; `cm_run` in `tests/codeo-command.test.sh` runs from a scratch directory and sets `TMPDIR` for the check tests.

**Overlaps.** Proceed and coordinate with #201 (Q1), #263 (Q2, with `plan.md` Q6) and #273 (Q3): whoever merges second merges `main`, then re-runs `bash scripts/containers.sh --stamp` and `--force` and `bash tools/man-embed.sh`; `main` had not moved since the merge at 699a7a8 when this was written.

**Whole-branch review.** Ready to merge; its Minors are listed under Notes.

## Log

- 2026-12-03 — Q1-Q4 raised after building Tasks 1-6 (commits 01b1f7f..e188457, merge 699a7a8) · cost: codeo 1.0.14 · 117m · sonnet-5-5 1.1M in + 36.7M cached / 227k out
- 2026-12-03 — Q1-Q4 answered; implemented and handed off (round 1) · cost: codeo 1.0.14 · 1m · sonnet-5-5 4k in + 1.6M cached / 5k out
