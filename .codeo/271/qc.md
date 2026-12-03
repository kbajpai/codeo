# Issue #271 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/271 |
| Branch | `feat/271-detect-when-dev-container-s` |
| Updated | 2026-12-03 |

## Where this stands

Round 2 is written and goes back to `/codeo:plan`. Build and suite pass and all seven criteria are met. Two pages are untrue and both are the plan's: the README's advice for a mismatch that survives a rebuild (`.devcontainer/README.md:170`), and `docs/setting-up.md:75`, which counts two conditional doctor checks. Round 1's findings are cleared. No question is open.

## Questions

### Q1 — #201 also changes `tests/readme.test.sh`, and the two branches conflict there: proceed, sequence or re-scope?

**Why it matters:** this branch adds `image` to `doctor_checks` and changes "fifteen" to "sixteen" (lines 26, 333, 338). #201 rewrites the same three lines: it adds its own checks and changes the word to "twenty". `git merge-tree` of the two heads reports a content conflict in `tests/readme.test.sh`. The same merge also conflicts in `docs/troubleshooting.md`, `scripts/doctor.sh` and `templates/containers.manifest`, which Q5/Q7 of `plan.md` already settled as *proceed and coordinate*. Whoever merges second must merge the two check lists and count them again, so the word is neither "twenty" nor "sixteen".
**The other workflow:** #201, branch `feat/201-add-server-side-backstop-issue`, assignee kbajpai, step qc (working).
**Options:** proceed and coordinate (recommended: the second to merge combines both check lists and recounts, as for the other three conflicting files) · sequence after #201 (rebase onto #201 once it merges, then raise the count) · re-scope (drop the troubleshooting `image` entry, which leaves the doctor check undocumented there).

**Answer:**
Proceed and coordinate (engineer, in conversation: "Proceed & Coordinate").

### Q2 — #201 also changes `tests/containers.test.sh`: proceed, sequence or re-scope?

**Why it matters:** this branch changes one line (598: the manifest has 15 files). #201 changes other hunks (around lines 265, 310 and 662). `git merge-tree` auto-merges the file. If #201 also adds a managed file, though, the count on line 598 is wrong after both merge. That decides whether proceeding needs any action beyond a rebase.
**The other workflow:** #201, branch `feat/201-add-server-side-backstop-issue`, assignee kbajpai, step qc (working).
**Options:** proceed and coordinate (recommended: the second to merge re-runs `containers.sh --stamp` and sets the count to the manifest's lines) · sequence after #201 · re-scope.

**Answer:**
Proceed and coordinate (engineer, in conversation: "Proceed & Coordinate").

## Notes

None beyond round 1.

## Outcome

### Round 1 — 2026-12-03

Graded base: 1b72fd4b084c99f6b4b18f7c7474e10499c22386

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, so no `Behind:` line and no `also changed on origin/main:` lines. Q1 and Q2 (overlaps with #201 on `tests/readme.test.sh` and `tests/containers.test.sh`) were answered *proceed and coordinate* by the engineer. After that `overlap.sh 271` printed nothing.

#### Commands and output

- `scope.sh origin/main HEAD`: `suite.shell=true` (paths needing the suite: `.codeo/271/*.md`, `changelog.d/271.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-container.sh`). The only configured suite is `shell`; it has no `deploy=` line and no shared environment is configured, so there is no `#### Environment` block.
- Build: `config.sh get '.suites[]? | select(.name=="shell") | .build'` printed `true`; running it exits 0.
- Suite `shell`: `bash tests/run.sh` printed `all cases passed` and `suite rc=0` (the whole suite, in the background, at this head).
- `overlap.sh --outside 271`: `tests/containers.test.sh`, `tests/readme.test.sh` (see F3).
- Overlays: `invariants-extra` and `wiki-rules` exit 3, so there are no further rules; no invariants file is configured.
- Independent review (opus): ready to merge *with fixes*; quoted below as findings F1, F2 and F4-F7.

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| An image built by `codeo-container.sh` carries labels `codeo.dockerfile.sha256` and `codeo.ref` | met | `.devcontainer/codeo-container.sh` `docker build … --label` in `ensure_container`; `tests/cmd-mode.test.sh` `build_labels_the_image_with_the_dockerfile_hash_and_ref` |
| The build prints a line `built from <commit>, Dockerfile <hash>` | met | `short_record` and the `codeo-container: built from …` line after the build; `build_prints_built_from_commit_and_hash` |
| `devcontainer-start.sh` prints a TODO line when the image's Dockerfile hash differs from the checkout's, naming `codeo home --rebuild` (or the issue form) | met | `devcontainer-start.sh` step 3a'' and `image-check.sh`; `start_reports_a_dockerfile_mismatch_as_a_todo_with_the_fix`, `mismatch_in_an_issue_folder_names_the_issue_form` |
| `/codeo:doctor` reports the same mismatch as a failure with the same fix | met | `scripts/doctor.sh` `image` block (`report fail image` with the script's own text); `doctor_image_fails_on_a_dockerfile_mismatch_with_the_fix` |
| With matching hashes, neither reports anything | met | `start_says_nothing_when_the_hashes_match`; doctor prints its usual `ok image:` row, which the plan reads as "no problem reported" (a call the plan lists) |
| An image with no labels is reported as unverifiable, and the report says a rebuild adds them | met | `image-check.sh` `unverifiable` text; `start_reports_an_unrecorded_image_in_cmd_mode`, `doctor_image_unrecorded_is_ok_and_says_a_rebuild_adds_it` |
| A Dockerfile edited after the image was built is reported as a mismatch, whatever the build source was | met | the check hashes the clone's Dockerfile on every run against the hash of what was built (local, `CODEO_CONTEXT` and remote export alike); `mismatch_names_both_hashes_and_the_home_fix`, `remote_build_exports_then_builds_from_the_export` |

#### Documentation check

The README subsection, the container-templates paragraph and list entry, the troubleshooting entry (count 16) and the changelog fragment match the code's texts, state names and variables (the independent review and this pass checked the verdict texts, labels and variables against `image-check.sh` and the launcher). Two statements are untrue (F1, F2).

#### Findings

- **F1 — blocking, `/codeo:implement`'s.** `.devcontainer/README.md:163` and `docs/troubleshooting.md:173` say "the rebuild builds from the Dockerfile the clone holds". `codeo home --rebuild` and `codeo issue <N> --rebuild` run on the host and build from `CODEO_CONTEXT`, the host checkout's working tree or the remote branch (`choose_context`), never from the container's clone. A Dockerfile edited in the container and not pushed, or a host checkout on another branch, keeps the mismatch after the named rebuild. Verified by reading both lines. The pages should point at *Which Dockerfile a build uses* and name those cases (push or commit the change; put the host checkout on the branch).
- **F2 — blocking, `/codeo:plan`'s.** `docs/skills.md:320` says doctor runs thirteen checks "plus two that print only in some projects" (`priority-labels`, `containers`), and its *Reads* list (line 324) does not mention the new `image` check or `image-check.sh`. The new `image` row is a third conditional check, so the page is now untrue. The plan named no page for this behaviour and its footprint lacks `docs/skills.md`; the work needs the file, so only a new plan round can add it.
- **F3 — non-blocking, `/codeo:plan`'s.** The footprint lacks `tests/containers.test.sh` (the manifest now lists 15 files) and `tests/readme.test.sh` (the doctor check list gains `image`). Both edits are minimal and forced by the new managed script and the new troubleshooting entry (`overlap.sh --outside 271`). A first-round plan, so not blocking by rule; the new plan round adds both to the footprint, and #201 edits both files too (answered in Q1, Q2).
- **F4 — non-blocking, `/codeo:implement`'s.** `remote_ref` runs `git ls-remote "$repo_url"` on the host, a network call that can prompt for a credential or ssh passphrase on a private remote (`.devcontainer/codeo-container.sh:244`). `GIT_TERMINAL_PROMPT=0` and `GIT_SSH_COMMAND='ssh -oBatchMode=yes'` would avoid it; both launcher copies and the manifest stamp would change.
- **F5 — non-blocking.** `codeo.ref` and the exported tree come from two reads, so a branch that moves between them labels a different commit than the one built; only the ref label is affected.
- **F6 — non-blocking.** No trap removes the export directory on Ctrl-C between `mktemp -d` and the `rm -rf` after the build.
- **F7 — non-blocking.** The macOS hash path (`shasum -a 256`) is not exercised: the tests symlink the host's `sha256sum`. A failed export also prints docker's own error before the script's note.
- **F8 — non-blocking.** The deferred minors in `implement.md` (no test for a failed final build, duplicated TODO text in the start script, two weak assertions, the `cannot verify, ` prefix) stand as recorded there.

`/codeo:doctor` run in this container reports `fail containers: differ from the templates: …`; the installed plugin (1.0.14) predates this branch's templates, so it is not a finding on this diff.

Routing: the plan owes `docs/skills.md` a documentation task (F2) and a footprint that names it and the two test files (F3); F1 and F4 follow in the next `/codeo:implement` round.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-03

Graded base: 0d9a668f919dd079c7f3620aada28e933012029a

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, so no `Behind:` line and no `also changed on origin/main:` lines (the merge of #262 was made by `/codeo:implement` round 2, commit `db2ebcb`, and is part of the graded tree). `overlap.sh 271` printed nothing; Q1 and Q2 stand answered.

#### Commands and output

- `scope.sh origin/main HEAD`: `suite.shell=true` (paths needing the suite: `.codeo/271/*.md`, `changelog.d/271.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-container.sh`).
- Build: the `shell` suite's `build` is `true`; it exits 0.
- Suite `shell`: `bash tests/run.sh` printed `all cases passed`, exit 0, no `FAIL` line (the whole suite, in the background, at head `7b1fccb`).
- `overlap.sh --outside 271`: nothing printed, exit 0. The footprint now covers every changed path.
- Overlays: `invariants-extra` and `wiki-rules` exit 3, so there are no further rules; no invariants file is configured.
- Independent review (opus, handed the acceptance criteria and the diff only): ready to merge with fixes; its findings are F1-F8 below, each checked against the code by this pass.

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| An image built by `codeo-container.sh` carries labels `codeo.dockerfile.sha256` and `codeo.ref` | met | `docker build … --label` in `ensure_container`; `build_labels_the_image_with_the_dockerfile_hash_and_ref`, and `remote_ref_runs_git_with_prompts_off` (the ref label from the remote) in `tests/cmd-mode.test.sh` |
| The build prints a line `built from <commit>, Dockerfile <hash>` | met | `short_record` and the `codeo-container: built from …` line; `build_prints_built_from_commit_and_hash` |
| `devcontainer-start.sh` prints a TODO line when the image's Dockerfile hash differs from the checkout's, naming `codeo home --rebuild` (or the issue form) | met | `devcontainer-start.sh` step 3a'' and `image-check.sh`; `start_reports_a_dockerfile_mismatch_as_a_todo_with_the_fix`, `mismatch_names_both_hashes_and_the_home_fix`, `mismatch_in_an_issue_folder_names_the_issue_form` |
| `/codeo:doctor` reports the same mismatch as a failure with the same fix | met | the `image` block in `scripts/doctor.sh` (`fail image` with the script's own text); `doctor_image_fails_on_a_dockerfile_mismatch_with_the_fix` |
| With matching hashes, neither reports anything | met | `start_says_nothing_when_the_hashes_match`; doctor prints its usual `ok image:` row, read as no problem (`doctor_image_is_ok_when_the_hashes_match`) |
| An image with no labels is reported as unverifiable, and the report says a rebuild adds them | met | `image-check.sh` `unverifiable` text; `start_reports_an_unrecorded_image_in_cmd_mode`, `doctor_image_unrecorded_is_ok_and_says_a_rebuild_adds_it` |
| A Dockerfile edited after the image was built is reported as a mismatch, whatever the build source was | met | the check hashes the clone's Dockerfile on every run against the recorded hash of what was built (local, `CODEO_CONTEXT`, and a remote exported and built from the copy); `match_ignores_line_endings`, `mismatch_names_both_hashes_and_the_home_fix`. Limited where Docker cannot export a remote (F5) |

#### Documentation check

- `docs/skills.md` now lists the `image` check ("plus three"), in the list and in *Reads*; the opening sentence names it. Round 1's F2 is cleared.
- `.devcontainer/README.md`, `docs/troubleshooting.md` and `changelog.d/271.md` match the code's texts, state names and variables, except the two defects below (F1, F2).
- No page talks about the issue ("now", "no longer", an issue number) outside the changelog bullet.

#### Findings

Round 1, recapped: F1 (blocking in round 1) — the "builds from the clone" wording is replaced on both pages, but the replacement README advice is wrong in two places (new F1 below); F2 (blocking in round 1) — fixed by `d2ccff5`; F3 — fixed, the footprint now names `docs/skills.md` and both test files; F4 — fixed by `1292395`; F5-F8 stay recorded and unchanged (F6, the export-directory trap, recurs as F3 below).

- **F1 — blocking, `/codeo:plan`'s.** `.devcontainer/README.md:170` ends: "When the host checkout is on another branch than the container's clone, or has uncommitted Dockerfile edits, the build source differs from the clone: put the host checkout on the branch the clone is on, or commit the edits there, then rebuild." Two parts are untrue. (a) "Commit the edits there" clears nothing: `record_of` hashes `$build_context/Dockerfile`, the working-tree file (`.devcontainer/codeo-container.sh:276`), so committing changes only `codeo.ref` (the `-dirty` suffix goes) and the hash still differs from the clone's; discarding the edits, or pushing them and pulling them into the container's clone, clears it. (b) "Another branch" matters only for `home`: for `issue` (`fresh_only` 1, `choose_context` lines 192-205) a host checkout on another branch is not used and the image is built from the remote branch. A reader who follows the advice rebuilds and sees the same `fail image`. The code does what the plan's Task 3 text says; the plan's text was wrong, so the fix is a plan round.
- **F2 — blocking, `/codeo:plan`'s.** `docs/setting-up.md:75` says "Two more checks print only in some projects: `priority-labels` … and `containers` …". `image` is a third conditional check, so the page is untrue (and `docs/skills.md:320` now says three). The plan's Global Constraints said `docs/setting-up.md` moves nothing; the claim was wrong, and the page is in no task and not in the footprint. The same page's list of checks that do not read the config (line 11) and the matching `config` entry in `docs/troubleshooting.md` do not mention `image`; that is incomplete rather than untrue, and goes with the fix.
- **F3 — non-blocking.** No `trap` removes the export directory between `mktemp -d` (`codeo-container.sh:259`) and the `rm -rf` after the build (`:338`); Ctrl-C leaves a copy of `.devcontainer` in `$TMPDIR`. Recurs from round 1's F6.
- **F4 — non-blocking.** `GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh} -oBatchMode=yes"` (`:245`) takes precedence over `core.sshCommand` and `GIT_SSH`, so a remote that needs either gives `codeo.ref=unknown`. Only the commit label is affected. Already recorded as a deferred minor in `implement.md` round 2.
- **F5 — non-blocking.** Where Docker cannot export a remote context (the legacy builder, an engine without `-o type=local`), the build goes on from the remote with no hash, so a later Dockerfile edit reads `unverifiable`, not `mismatch`. The README documents the fetch failure; it is the stated trade-off of the plan's Q-decisions.
- **F6 — non-blocking.** A `.dockerignore` that excludes `Dockerfile` makes `COPY . /` leave it out of the export, and the build from the exported directory fails where the build from the remote worked (`:261-266`). Unlikely; a fallback to the remote when `$export_dir/Dockerfile` is missing would close it.
- **F7 — non-blocking.** Run from a git worktree inside the container, `image-check.sh` takes the worktree's folder name, which ends in neither `-home` nor `-<N>`, and names both rebuild commands. A less specific message, not a wrong one.
- **F8 — non-blocking.** The first round's deferred minors (`implement.md`) and its Task 8 stand: the real BuildKit export is proven only on the engineer's host.

`/codeo:doctor` in this container still reports `fail containers: differ from the templates`, because the installed plugin (1.0.14) predates this branch's templates; not a finding on this diff.

Routing: both blocking findings are the plan's. A plan round 3 corrects the README sentence's advice and adds a task for `docs/setting-up.md` (and the config-list line there and in the troubleshooting page), with `docs/setting-up.md` added to the footprint; `/codeo:implement` then makes the two page edits. F3 and F6 may ride along in that implement round if the engineer wants them; neither blocks.

**Verdict: back to `/codeo:plan`.**


### Round 3 — 2026-12-03

`sync-main.sh --abort-on-conflict` exited 2. `origin/main` gained one commit since the branch's last merge, `f65b07f` (#201, the server-side backstop: issue-branch rules, CODEOWNERS, plugin allow-list and a full doctor ruleset check), and its merge conflicts with this branch in seven files, as the script printed:

- `sync-main: conflict: docs/setting-up.md`
- `sync-main: conflict: docs/skills.md`
- `sync-main: conflict: docs/troubleshooting.md`
- `sync-main: conflict: scripts/doctor.sh`
- `sync-main: conflict: templates/containers.manifest`
- `sync-main: conflict: tests/doctor.test.sh`
- `sync-main: conflict: tests/readme.test.sh`

The merge was aborted and the tree is as it was (clean, at the pushed head). Every file is one the footprint names, and every overlap with #201 is answered *proceed and coordinate* (Q5, Q7, Q9, Q11, Q14 in `plan.md`; Q1-Q2 here): the second to merge, now this branch, combines both sides, recounts the doctor checks and their entries, and re-runs `containers.sh --stamp`. `overlap.sh 271` printed nothing.

No build, suite, criterion check or review ran: a graded tree that a merge must still replace would grade the wrong thing.

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| An image built by `codeo-container.sh` carries labels `codeo.dockerfile.sha256` and `codeo.ref` | not yet checkable — pass stopped at step 2 | — |
| The build prints a line `built from <commit>, Dockerfile <hash>` | not yet checkable — pass stopped at step 2 | — |
| `devcontainer-start.sh` prints a TODO line when the image's Dockerfile hash differs from the checkout's, naming `codeo home --rebuild` (or the issue form) | not yet checkable — pass stopped at step 2 | — |
| `/codeo:doctor` reports the same mismatch as a failure with the same fix | not yet checkable — pass stopped at step 2 | — |
| With matching hashes, neither reports anything | not yet checkable — pass stopped at step 2 | — |
| An image with no labels is reported as unverifiable, and the report says a rebuild adds them | not yet checkable — pass stopped at step 2 | — |
| A Dockerfile edited after the image was built is reported as a mismatch, whatever the build source was | not yet checkable — pass stopped at step 2 | — |

#### Findings

Round 2, recapped: F1 (blocking in round 2) and F2 (blocking in round 2) are answered by plan round 3 and implement round 3 (`d30f8a1`); they are graded in the next round, on the merged tree. F3-F8 stay recorded as in round 2.

- **F1 — blocking, `/codeo:implement`'s.** The merge of `origin/main` (#201) conflicts in the seven files above. Resolve each keeping both sides. In particular: `scripts/doctor.sh` keeps #201's `plugin-allow` and `ruleset-*` checks and this branch's `image` block (and `tools`, from #272); `tests/readme.test.sh` and `tests/doctor.test.sh` combine both check lists and recount; the troubleshooting doctor group's `(N entries)` count and the readme test's count word follow the combined list; `docs/setting-up.md` line 11's "checks that read the config" sentence keeps #201's additions and this branch's `image`, and the conditional-checks paragraph stays at four (`priority-labels`, `containers`, `tools`, `image`) unless #201 added another conditional check; `docs/skills.md`'s doctor counts ("runs N checks … plus four") are recounted against the merged `doctor.sh`; the manifest is regenerated with `bash scripts/containers.sh --stamp`. Then the full suite.

**Verdict: back to `/codeo:implement`.**


### Round 4 — 2026-12-03

Graded base: f65b07fa88f804dbb7f3a17e2067ab21f1a88a89

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, so no `Behind:` line and no `also changed on origin/main:` lines (#201's merge was made by `/codeo:implement` round 4, `f37f9ef`, and is part of the graded tree). `overlap.sh 271` printed nothing.

#### Commands and output

- `scope.sh origin/main HEAD`: `suite.shell=true` (paths needing the suite: `.codeo/271/*.md`, `changelog.d/271.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-container.sh`).
- Build: the `shell` suite's `build` is `true`; it exits 0.
- Suite `shell`: `bash tests/run.sh` printed `all cases passed`, exit 0, no `FAIL` line (the whole suite, at head `679224a`).
- `overlap.sh --outside 271`: nothing printed, exit 0. `bash scripts/containers.sh --check` exits 0.
- Overlays: `invariants-extra` and `wiki-rules` exit 3, so there are no further rules; no invariants file is configured.
- Page counts, read against `scripts/doctor.sh`: it reports 23 check names (19 always on, plus `priority-labels`, `containers`, `tools`, `image`); `docs/troubleshooting.md` has 23 entries under *Checks from /codeo:doctor* and its heading says `(23 entries)`; `docs/skills.md` lists the nineteen always-on checks and says "plus four"; `docs/setting-up.md:81` says "Four more checks print only in some places" and names the same four.
- Independent review (opus, handed the acceptance criteria and the diff only): no Critical or Important findings, "ready to merge with fixes", five Minor items, F9-F11 and the two recurrences below. It ran the image-check, cmd-mode, devcontainer, doctor, containers and readme test files: all passed.

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| An image built by `codeo-container.sh` carries labels `codeo.dockerfile.sha256` and `codeo.ref` | met | `docker build … --label` in `ensure_container`; `build_labels_the_image_with_the_dockerfile_hash_and_ref`, `remote_ref_runs_git_with_prompts_off` in `tests/cmd-mode.test.sh` |
| The build prints a line `built from <commit>, Dockerfile <hash>` | met | `short_record` and the `codeo-container: built from …` line; `build_prints_built_from_commit_and_hash` |
| `devcontainer-start.sh` prints a TODO line when the image's Dockerfile hash differs from the checkout's, naming `codeo home --rebuild` (or the issue form) | met | `devcontainer-start.sh` step 3a'' and `image-check.sh`; `start_reports_a_dockerfile_mismatch_as_a_todo_with_the_fix`, `mismatch_names_both_hashes_and_the_home_fix`, `mismatch_in_an_issue_folder_names_the_issue_form` |
| `/codeo:doctor` reports the same mismatch as a failure with the same fix | met | the `image` block in `scripts/doctor.sh` (`fail image` with the script's own text); `doctor_image_fails_on_a_dockerfile_mismatch_with_the_fix` |
| With matching hashes, neither reports anything | met | `start_says_nothing_when_the_hashes_match`; doctor prints its usual `ok image:` row, read as no problem (`doctor_image_is_ok_when_the_hashes_match`) |
| An image with no labels is reported as unverifiable, and the report says a rebuild adds them | met | `image-check.sh` `unverifiable` text; `start_reports_an_unrecorded_image_in_cmd_mode`, `doctor_image_unrecorded_is_ok_and_says_a_rebuild_adds_it` |
| A Dockerfile edited after the image was built is reported as a mismatch, whatever the build source was | met | the check hashes the clone's Dockerfile on every run against the recorded hash of what was built; `match_ignores_line_endings`, `mismatch_names_both_hashes_and_the_home_fix`. Limited where Docker cannot export a remote (F5) |

#### Documentation check

- Round 2's two untrue pages are fixed. `.devcontainer/README.md` (the paragraph after the image-check table) says a rebuild clears the mismatch only when its build source holds the clone's Dockerfile, says committing host edits changes `codeo.ref` and not the hash (checked: `record_of` hashes the working-tree file), limits the other-branch case to `codeo home` (checked: `choose_context`, `fresh_only` 1 for `issue`), and names `CODEO_CONTEXT`. `docs/setting-up.md` counts four conditional checks and lists the checks that do not read the config with `image`.
- `docs/skills.md`, `docs/troubleshooting.md` and `.devcontainer/README.md` match the code's texts, state names and variables. No page talks about the issue ("now", "no longer", an issue number) outside the changelog bullet.
- `docs/setting-up.md` says `tools` prints "in a dev container" without excluding a sandbox: that comes from #272's change on `main`, not this diff.

#### Findings

Round 2, recapped: F1 (blocking in round 2) — fixed by `d30f8a1` (README paragraph rewritten); F2 (blocking in round 2) — fixed by `d30f8a1` and `f37f9ef` (`docs/setting-up.md`, `docs/skills.md`, `docs/troubleshooting.md` count and list `image`, with `tools` and #201's checks). F3-F8 stay recorded and unchanged: F3 (no trap removes the export directory), F4 (`core.sshCommand` and `GIT_SSH`), F5 (no hash where Docker cannot export a remote), F6 (a `.dockerignore` that excludes `Dockerfile`), F7 (worktree folder name), F8 (first round's deferred minors).

- **F9 — non-blocking.** The issue-form fix text, `codeo issue <N> --rebuild` (`.devcontainer/scripts/image-check.sh:39`), is refused when the engineer's saved default kind is a sandbox (`cmd_issue`, `.devcontainer/codeo:1076`: `--rebuild applies only to a container, and the kind here is a sandbox`). Checked against the code: true, and only for that default. The acceptance criterion names the issue form as written, so the text meets it; adding `--container` would work whatever the default. Routed to `/codeo:triage`.
- **F10 — non-blocking.** The reviewer's remark that the mismatch text only says "rebuild it with …" while a rebuild from a source behind the clone reproduces the mismatch is already covered by the README and troubleshooting entries, which now say so correctly. No action.
- **F5, F6, F3 recur in the review** (BuildKit-less hosts, `.dockerignore`, export-directory trap), all recorded above; the reviewer rates the `.dockerignore` case a regression for the few projects that list `Dockerfile` there. Non-blocking: rare, and the failure is loud (`docker build` says the Dockerfile is not found). Routed to `/codeo:triage`.

Task 8 of the first round (the real BuildKit export, `codeo home --rebuild` on the engineer's host) is still owed by the engineer; it is not a finding on this diff.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-03 — round 1 stopped at step 2: Q1-Q2 raised (overlaps with #201 on tests/readme.test.sh and tests/containers.test.sh) · cost: codeo 1.0.14 · 1m · opus-5-5 272k in + 610k cached / 3k out
- 2026-12-03 — round 1: Q1-Q2 answered; build and suite pass, 7/7 criteria met, independent review ready-with-fixes; verdict back to /codeo:plan (F2 docs/skills.md, F3 footprint) · cost: codeo 1.0.14 · 9m · opus-5-5 359k in + 2M cached / 21k out · sonnet-5-5 40k in + 4M cached / 10k out
- 2026-12-03 — qc round 2: build and suite pass, 7 of 7 criteria met, two blocking findings (README advice, setting-up.md); back to /codeo:plan · cost: codeo 1.0.14 · 7m · opus-5-5 266k in + 2.2M cached / 20k out · sonnet-5-5 179k in + 1.2M cached / 6k out
- 2026-12-03 — qc round 3 stopped at step 2: the merge of origin/main (#201, f65b07f) conflicts in seven files; back to /codeo:implement · cost: codeo 1.0.14 · 0m · opus-5-5 179k in + 426k cached / 3k out
- 2026-12-03 — qc round 4: build and suite pass, 7 of 7 criteria met, no blocking finding (F9 non-blocking); clear — forward to /codeo:close · cost: codeo 1.0.14 · 6m · opus-5-5 329k in + 3.1M cached / 22k out · sonnet-5-5 234k in + 286k cached / 4k out
