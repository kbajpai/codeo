# Issue #292 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/292 |
| Branch | `fix/292-fix-open-findings-local-build` |
| Updated | 2026-12-07 |

## Where this stands

Round 3 is clear: no blocking finding. Build passes; the suite passes with the container's image variables unset (`init.test.sh` fails inside a codeo container on `origin/main` too); the independent review found only minor items (F9-F13). Next: `/codeo:close`.

## Questions

### Q1 — #299 (`fix/299-codeo-serve-authorize-refuses-pool`, kbajpai, step qc, sent back to /codeo:implement) overlaps this plan at `tests/codeo-help.test.sh`. How do we proceed?

**Why it matters:** `overlap.sh 292` printed `299	tests/codeo-help.test.sh`. Plan Q6 settled the overlap with #299 on eight other files; this path was not among them. This branch's footprint names `tests/codeo-help.test.sh` (Task 6 might have had to update a pinned help line), but the branch does not change it: `git diff --stat origin/main...HEAD -- tests/codeo-help.test.sh` prints nothing. So there is nothing to merge against; the question only records the decision.

**Options:** *proceed and coordinate* (my recommendation, as for Q6: nothing on this branch touches the file) · *sequence after #299* · *re-scope*.

**Answer:**
Proceed and coordinate. Chosen by the engineer with the question tool: "Proceed and coordinate (Recommended)" (2026-12-07).

### Q2 — #293 (`fix/293-fix-open-doctor-ruleset-documentation`, kbajpai, step implement) overlaps this branch at `docs/updating.md`. How do we proceed?

**Why it matters:** `overlap.sh 292` printed `293	docs/updating.md`. Round 2 changed one command on line 126 of that page; plan Q4 settled the other pages shared with #293, not this one.

**Options:** *proceed and coordinate* (recommended, as for plan Q4) · *sequence after #293* · *re-scope*.

**Answer:**
Proceed and coordinate. Chosen by the engineer with the question tool: "Proceed and coordinate (Recommended)" (2026-12-07).

## Notes

- Later work, not filed (no issue number): `tests/init.test.sh` (`an_unattended_run_adopts_another_project`) fails inside any codeo container, on `origin/main` too; the test should neutralise `CODEO_CMD_MODE`, `CODEO_IMAGE_DOCKERFILE_SHA256` and `CODEO_IMAGE_REF`, as `tests/doctor.test.sh` does. File it with `/codeo:issue` in the checkout the role check allows.
- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. Graded base would be `c075be94475a608b57f70955b7466087f71b656f`.
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths include `templates/containers/.devcontainer/*`, `examples/csharp-angular/scripts/host-run.sh`, `changelog.d/292.md`).

## Outcome

### Round 1 — 2026-12-07

Graded base: c075be94475a608b57f70955b7466087f71b656f

Graded tree: `7a4a959` (the branch already contained `origin/main`; no merge, no `also changed on main` lines). Overlap with #299 on `tests/codeo-help.test.sh` was asked as Q1 and answered *proceed and coordinate*; this branch does not change that file. `overlap.sh --outside 292` printed nothing and exited 0: no changed file lies outside the footprint.

**Commands and output**

- `scope.sh origin/main HEAD`: `suite.shell=true`, no `deploy=` line. No shared environment is configured (`.environment.resource` is absent), so step 9 does not apply.
- Build: the `shell` suite's build is `true`; exit 0.
- `bash tests/run.sh`, as run in this container: `=== FAIL: init.test.sh`, `failed: init.test.sh`, exit 1; every other file passed. The failing line is the real doctor's `fail image: the image was built from a different Dockerfile than this clone's (image 39f275956c94 … clone 84049f81bdbb)`. The same file fails the same way on a detached worktree of `origin/main`, so the failure is not this branch's.
- `env -u CODEO_CMD_MODE -u CODEO_IMAGE_DOCKERFILE_SHA256 -u CODEO_IMAGE_REF bash tests/run.sh`: `all cases passed`, exit 0.
- Reviewer (opus, `QC review:`) ran `cmd-mode`, `image-check` and `manpage` focused; all passed. `manpage` prints `skip: no man renderer` here, so `mandoc -W warning` on `codeo.1` has not run anywhere yet.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| After `gh pr checkout <n>`, `codeo home --rebuild` refuses or says which branch it builds from | `choose_context` in `templates/containers/.devcontainer/codeo-container.sh`: `home` builds the remote base branch and prints `the remote branch <ref>: the local checkout is on <branch>`; cases in `tests/cmd-mode.test.sh` (focused run passed) | met |
| An exported `CDPATH` with a relative checkout path no longer falls back to the remote | `CDPATH= cd -- "$dir"` in `choose_context`; the CDPATH case in `tests/cmd-mode.test.sh` | met |
| Interrupting a build leaves no export directory in `$TMPDIR` | `cleanup_export` on EXIT/INT/TERM; `an_interrupted_build_leaves_no_export_directory` in `tests/cmd-mode.test.sh` | met |
| A `.dockerignore` that excludes `Dockerfile` still builds | the no-Dockerfile export falls back to the remote with a note; its case in `tests/cmd-mode.test.sh` | met |
| The fix text in the issue form is accepted for a sandbox default | `t_the_image_check_fix_text_is_accepted_with_a_sandbox_default`; the three fix texts in `image-check.sh` | met |
| `bash tests/run.sh` passes | the clean-environment run above (exit 0); inside this container `init.test.sh` fails identically on `origin/main` | met — with the container's image variables unset; see F6 |

**Documentation check**

The plan's four pages and the changelog describe the new rule and match the code (flowchart, six reasons, ssh order, export-limit sentence, fix texts); none speaks of the issue. Three pages are not right:

- `docs/quickstart.md:168` tells the reader to run `codeo home --rebuild` in the clone, "the image is built from that clone, whatever branch it is on". Untrue now: on any branch but the base branch the build is the remote base branch. The plan named no page for it.
- `docs/updating.md:126` still tells the reader to rebuild with `codeo issue <N> --rebuild`, which is refused for a sandbox default, the case the image-check fix text was changed for.
- `.devcontainer/README.md` (the `unverifiable` "When" cell, ~line 186) and `docs/troubleshooting.md:306` list only a failed fetch as the cause of an unrecorded image; an export holding no Dockerfile also produces one.

**Independent review** (plain text of its verdict): "With fixes (all minor; none blocking)", no Critical or Important issues; its minor items are F2-F5 and F7 below.

**Findings**

- F1 — blocking — plan's. `docs/quickstart.md:168` says the image is built from the clone "whatever branch it is on", which this change makes false. The code does what the plan says; the plan named no page for this procedure and `docs/quickstart.md` is outside its footprint, so only a new plan round can add it.
- F2 — non-blocking — plan's. `docs/updating.md:126` names `codeo issue <N> --rebuild`; use `codeo issue <N> --container --rebuild`. Same gap as F1 (page not in the plan or footprint).
- F3 — non-blocking — implement's. The README `unverifiable` "When" cell and `docs/troubleshooting.md:306` omit the export-with-no-Dockerfile cause; add ", or whose export held no Dockerfile".
- F4 — non-blocking — implement's. `changelog.d/292.md` line 1 presents "`codeo` passes a clone on only when its `origin` is this repository" as part of this change; `local_checkout` already checked the origin slug. Drop or reword.
- F5 — non-blocking — implement's. `tests/doctor.test.sh:717-722` expects the fix text by the glob `*-[0-9]*`, while `image-check.sh` uses the regex `-([0-9]+)$`; a folder like `x-1a` would diverge. Match the regex.
- F6 — non-blocking — implement's. The INT half of `an_interrupted_build_leaves_no_export_directory` fails when the suite is started asynchronously with SIGINT inherited as ignored (reproduced by the reviewer: rc 130 in the foreground, rc 0 under `bash -c 'bash i.sh & wait'`); `run.sh` uses `xargs -P`, so it passes today. Skip that half when SIGINT is ignored.
- F7 — non-blocking — pre-existing, not this change's. `tests/init.test.sh` (`an_unattended_run_adopts_another_project`) fails inside any codeo container, on `origin/main` too, because the scratch clone's Dockerfile hash can never equal the image's. Not filed: to be filed in a checkout the role check allows, with `/codeo:issue`; the unfiled item is promised under `## Notes`.

Not run anywhere yet: `mandoc -W warning` on `codeo.1` (no renderer in this container). Left to the first container built from the merged Dockerfile.

No issue was filed in this pass.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-07

Graded tree: `1ecac02` (round 2 of `implement.md`, commits `4745052` and `2642e53`).

**Commands and output**

- `sync-main.sh --abort-on-conflict`: `sync-main: conflict: docs/quickstart.md`, `sync-main: conflict: templates/containers.manifest`, exit 2. The merge was aborted; `git status --short` prints nothing. `origin/main` gained `423f6ba fix: authorize records the login add sends, so a pool host needs no install (#299) (#311)`, which changes both files (`docs/quickstart.md` 1 line, `templates/containers.manifest` 4 lines). The quickstart conflict is the one plan Q7 foresaw: both branches edit line 168.
- `overlap.sh 292`: `293	docs/updating.md`, raised as Q2 and answered *proceed and coordinate*.
- `overlap.sh --outside 292`: nothing, exit 0.
- `scope.sh origin/main HEAD`: `suite.shell=true`.

No build, suite run or review in this round: the pass stops at step 2 because the branch does not merge with `origin/main`.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| After `gh pr checkout <n>`, `codeo home --rebuild` refuses or says which branch it builds from | — | not yet checkable — pass stopped at step 2 |
| An exported `CDPATH` with a relative checkout path no longer falls back to the remote | — | not yet checkable — pass stopped at step 2 |
| Interrupting a build leaves no export directory in `$TMPDIR` | — | not yet checkable — pass stopped at step 2 |
| A `.dockerignore` that excludes `Dockerfile` still builds | — | not yet checkable — pass stopped at step 2 |
| The fix text in the issue form is accepted for a sandbox default | — | not yet checkable — pass stopped at step 2 |
| `bash tests/run.sh` passes | — | not yet checkable — pass stopped at step 2 |

**Findings**

- F1 (blocking in round 1) — fixed by `4745052` (not re-graded: pass stopped at step 2).
- F8 — blocking — implement's. The branch conflicts with `origin/main` in `docs/quickstart.md` and `templates/containers.manifest` after #299 merged (`423f6ba`). `/codeo:implement` merges `origin/main` (its step 2a): keep both edits on `docs/quickstart.md:168` (#299's text and this branch's parenthesis), and regenerate the manifest rather than hand-merge it (`bash scripts/containers.sh --stamp`, then `--force`, then `--check`), then record how each was resolved.
- F2-F6 from round 1 were answered by round 2's tasks; F7 stays promised under Notes. None is re-graded in this round.

No issue was filed in this pass.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-07

Graded base: 423f6ba6c3942284e9006cfc59501e3a89adb4a5

Graded tree: `9d9c919`, which contains `origin/main` as merged by `implement.md` round 3 (`1787e9d`, #299). Nothing came in after: `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, exit 0.

**Commands and output**

- `overlap.sh 292` and `overlap.sh --outside 292`: nothing printed, exit 0 (the #293 overlap on `docs/updating.md` was answered in Q2).
- `scope.sh origin/main HEAD`: `suite.shell=true`; no `deploy=` line, and no shared environment is configured, so step 9 does not apply.
- Build: the `shell` suite's build is `true`; exit 0.
- `bash tests/run.sh` as run in this container: `=== FAIL: init.test.sh`, `failed: init.test.sh`, exit 1; every other file passed. It is the failure round 1 recorded and reproduced on `origin/main` (F7 below).
- `env -u CODEO_CMD_MODE -u CODEO_IMAGE_DOCKERFILE_SHA256 -u CODEO_IMAGE_REF bash tests/run.sh`: `all cases passed`, exit 0.
- `bash scripts/containers.sh --check`: exit 0, no `edited`, `older` or `newer` line.
- Round 1's documentation findings, re-checked on this tree: `grep -rn "whatever branch it is on" docs .devcontainer/README.md README.md` prints only the plan files; no live page names the bare `codeo issue <N> --rebuild` as a fix; the README `unverifiable` row and `docs/troubleshooting.md` each carry "export held no Dockerfile"; `git diff origin/main -- docs/quickstart.md` is one changed line.
- Reviewer (opus, `QC review:`) ran `template-manifest` and `cmd-mode`, both passing, and checked the interrupt test by mutation: with the three traps removed both halves fail, with only the EXIT trap the INT half fails. It found the merge `1787e9d` lost nothing on either side: `docs/quickstart.md:168` keeps #299's text and this branch's parenthesis; `codeo.1` and `codeo` keep #299's authorize text and this branch's ENVIRONMENT sentence; every template equals its `.devcontainer/` copy once the placeholders are substituted; `tools/man-embed.sh --check` passes.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| After `gh pr checkout <n>`, `codeo home --rebuild` refuses or says which branch it builds from | `choose_context` in `templates/containers/.devcontainer/codeo-container.sh`: `home` builds `<url>#main:.devcontainer` and prints `the remote branch main: the local checkout is on <branch>`; `home_off_the_base_branch_builds_from_the_remote` in `tests/cmd-mode.test.sh` (suite passes) | met |
| An exported `CDPATH` with a relative checkout path no longer falls back to the remote | `CDPATH= cd -- "$dir"`; `an_exported_cdpath_does_not_hide_a_relative_checkout` in `tests/cmd-mode.test.sh` | met |
| Interrupting a build leaves no export directory in `$TMPDIR` | `cleanup_export` on EXIT, INT and TERM; `an_interrupted_build_leaves_no_export_directory` in `tests/cmd-mode.test.sh`, confirmed by the reviewer's mutation run | met |
| A `.dockerignore` that excludes `Dockerfile` still builds | an export without a Dockerfile falls back to the remote with a note; `an_export_without_a_dockerfile_builds_from_the_remote` in `tests/cmd-mode.test.sh` | met |
| The fix text in the issue form is accepted for a sandbox default | `t_the_image_check_fix_text_is_accepted_with_a_sandbox_default`; `image-check.sh` names `codeo issue <N> --container --rebuild` | met |
| `bash tests/run.sh` passes | the clean-environment run above (exit 0); in this container `init.test.sh` fails identically on `origin/main`, see F7 | met — with the container's image variables unset |

**Documentation check**

`.devcontainer/README.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`, `docs/quickstart.md`, `docs/updating.md`, `codeo`'s help text and `codeo.1` state the rule the code applies: no page still says the image is built from the clone "whatever branch it is on", and none speaks of the issue (the changelog fragment alone carries `(#292)`). Two wording points are F10 and F11 below. `mandoc -W warning` on `codeo.1` has still not run anywhere: this container has no man renderer, so the `manpage` render case prints `skip`.

**Findings**

- F1 (blocking in round 1) — fixed by `4745052`.
- F8 (blocking in round 2) — fixed by `1787e9d`.
- F9 — non-blocking — implement's. `changelog.d/292.md:1` says `Safe to bump mid-workflow: yes`, but the change bumps three managed templates (`codeo-container.sh`, `devcontainer-start.sh`, `image-check.sh`), so a project's files read `older` in doctor until `containers.sh --force`. Earlier fragments that changed templates say so; #299's fragment says plain `yes` too, so the convention is not uniform.
- F10 — non-blocking — implement's. `docs/setting-up.md:116` attaches "and its `origin` is this repository" to both the script-run-from case and the `codeo`-started case; the origin check is `local_checkout`'s, made only when `codeo` passes the clone. `docs/container-templates.md:224` words it correctly.
- F11 — non-blocking — implement's. The comment above `remote_ref` (`codeo-container.sh:463-466`) says git runs with prompts off; with only `GIT_SSH` set no BatchMode is added, which the README row says honestly.
- F12 — non-blocking — implement's. `tests/doctor.test.sh:717-726` repeats `image-check.sh`'s folder-to-command mapping, so a mapping bug would be copied; `tests/image-check.test.sh` covers the mapping itself.
- F13 — non-blocking — plan's. SIGHUP is not trapped. bash 5 removes the export directory on HUP through the EXIT trap; bash 3.2 on macOS was not checked. The criterion says "interrupting"; beyond it.
- F7 — non-blocking — pre-existing, not this change's. `tests/init.test.sh` (`an_unattended_run_adopts_another_project`) fails inside any codeo container, on `origin/main` too. Promised under Notes for `/codeo:issue`; no issue was filed in this pass.

Reviewer's verdict, in plain text: "With fixes (all minor)", no Critical or Important findings. QC does not open another round for non-blocking polish: F9-F13 are recorded here for `/codeo:triage`.

**Verdict: clear — forward to `/codeo:close`.**

## Log
- 2026-12-07 — round 1: build and suite run, review done, 1 blocking finding (docs page outside the plan's footprint), back to /codeo:plan · cost: codeo 1.1.0 · 19m · opus-5-5 455k in + 5.7M cached / 25k out · sonnet-5-5 448k in + 2.2M cached / 6k out
- 2026-12-07 — round 2: stopped at step 2 on a merge conflict with origin/main (#299 merged); Q2 (#293, docs/updating.md) answered beside; back to /codeo:implement · cost: codeo 1.1.0 · 1m · opus-5-5 207k in + 705k cached / 3k out
- 2026-12-07 — round 3: build and suite run, review done, no blocking finding, clear to /codeo:close; minor F9-F13 recorded · cost: codeo 1.1.0 · 17m · opus-5-5 378k in + 3.9M cached / 31k out · sonnet-5-5 27k in + 1.1M cached / 4k out
