# Issue #240 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/240 |
| Branch | `fix/240-close-medium-priority-qc-leftovers` |
| Updated | 2026-11-29 |

## Where this stands

Round 4 written: the build and the full suite pass and the review found no functional defect, but the changelog entry for the rename fix says the opposite of what the guard does and will become released text (F1, blocking), plus polish (F2-F4, F6; F5, F7, F8 no action). Verdict: back to `/codeo:implement`.

## Questions

### Q1 — Overlap with #239: proceed, sequence after, or re-scope?

**Why it matters:** `overlap.sh 240` printed 33 shared paths with #239 (`docs/239-close-low-priority-qc-leftovers`, assignee kbajpai, step plan, waits for `/codeo:implement`): `README.md`, `.devcontainer/README.md`, `docs/{container-templates,dossier,home-checkout,release-checklist,skills}.md`, `scripts/intake.sh`, 21 `tests/*.test.sh` files and `glob:tests/**`. Sequencing would hold #240, which is built and tested, behind #239, which has written no code; #239's own plan already says `beside #240` and dropped its `skills/close/SKILL.md` edits.
**Options:** proceed and coordinate · sequence after #239 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, in the conversation, 2026-11-29, choosing "Proceed and coordinate (Recommended)".)

### Q2 — Overlap with #239, raised again with every path quoted: proceed, sequence after, or re-scope?

**Why it matters:** round 1's answer (Q1) covered the paths `overlap.sh` printed then, but the check reads a pair as already raised only when a `### Q` block quotes `#M` and the printed `what` verbatim, and #239's branch (`docs/239-close-low-priority-qc-leftovers`, assignee kbajpai, step plan, waits for `/codeo:implement`) has since grown to touch more test files. Sequencing would hold this built and tested change behind a workflow that has written no code; #239's own plan already says `beside #240`. `#239` shares with this branch: `docs/container-templates.md`, `docs/dossier.md`, `docs/home-checkout.md`, `docs/release-checklist.md`, `docs/skills.md`, `glob:.devcontainer/README.md`, `glob:README.md`, `glob:docs/container-templates.md`, `glob:docs/dossier.md`, `glob:docs/home-checkout.md`, `glob:docs/release-checklist.md`, `glob:docs/skills.md`, `glob:scripts/intake.sh`, `tests/changelog.test.sh`, `tests/cleanup.test.sh`, `tests/close-skill.test.sh`, `tests/codeo-command.test.sh`, `tests/codeo-help.test.sh`, `tests/containers.test.sh`, `tests/devcontainer.test.sh`, `tests/doctor.test.sh`, `tests/home-guard.test.sh`, `tests/host-launch.test.sh`, `tests/inflight.test.sh`, `tests/init-skill.test.sh`, `tests/init.test.sh`, `tests/intake.test.sh`, `tests/inventory-pin.test.sh`, `tests/live-signal.test.sh`, `tests/live.test.sh`, `tests/lock-verify.test.sh`, `tests/lock.test.sh`, `tests/meta.test.sh`, `tests/pipefail-safe.test.sh`, `tests/readme.test.sh`, `tests/sandbox.test.sh`, `tests/scope.test.sh`, `tests/session-start-hook.test.sh`, `tests/skills.test.sh`, `tests/sync-main.test.sh`.
**Options:** proceed and coordinate · sequence after #239 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, in the conversation, 2026-11-29, again choosing "Proceed and coordinate (Recommended)" when round 2 raised it.)

### Q3 — Overlap with #239, raised again for `tests/install.test.sh`: proceed, sequence after, or re-scope?

**Why it matters:** `overlap.sh 240` printed `239	tests/install.test.sh` in round 4: #239 (`docs/239-close-low-priority-qc-leftovers`, assignee kbajpai, step plan, waits for `/codeo:implement`) has started touching a test file this branch also changes. It is a test file, not an exclusive resource; the paths of Q1 and Q2 are unchanged. Sequencing would hold this built and tested change behind a workflow that has written little code; #239's own plan already says `beside #240`.
**Options:** proceed and coordinate · sequence after #239 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, in the conversation, 2026-11-29, a third time choosing "Proceed and coordinate (Recommended)".)

## Notes

Reviewer's declined-to-judge items, ruled on here: (1) F18 names `git stage`, `update-index`, `update-ref`, `notes`, `sparse-checkout`, `clean`, `checkout -- <path>`, `branch -f`, wrappers, a redirection suffix and an attached `-C<dir>` (`.codeo/done/192/qc.md:199`); the extra commands the reviewer probed (`read-tree`, `checkout-index`, `symbolic-ref`, `commit-tree`, `filter-branch`, `checkout -f`) are not F18's and are out of scope. (2) The pull request description does not exist yet, so the criteria that require findings recorded there are `not yet checkable`; `/codeo:close` writes it. (3) The "20 of 20 under load" evidence is `implement.md`'s; this pass ran the suite once.

Build: the `shell` suite's build command is `true`; exit 0. Tests: `bash tests/run.sh` ended `all cases passed` (1m19s). `bash scripts/containers.sh --check` printed no line other than `ok`. `bash scripts/overlap.sh --outside 240` printed nothing.

## Outcome

### Round 1 — 2026-11-29

Graded base: 704063a4586f7e493ca90cadfc21aa7fe5d8cb57

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, no `also changed on main:` lines.

`scope.sh origin/main HEAD` (quoted):

```
scope: suite shell needed for unclassified paths:
  .codeo/240/implement.md  .codeo/240/init.md  .codeo/240/plan.md  CONTRIBUTING.md  README.md
  changelog.d/240.md  templates/containers/.devcontainer/Dockerfile  templates/containers/.devcontainer/codeo
  templates/containers/.devcontainer/codeo.1  tools/changelog.sh
suite.shell=true
```

**Commands run.** Build (`true`): exit 0. `bash tests/run.sh`: ends `all cases passed`, exit 0. Reproductions: `tests/intake.test.sh` (new version) against `704063a` fails `a_finished_run_on_origin_is_not_replaced_by_a_stale_local_pending_copy`, `run_file_does_not_resume_a_stale_pending_copy_of_a_finished_run`; against `1f6053d` it fails `two_logins_the_same_day_make_two_run_files` and `two_drafts_with_one_slug_do_not_overwrite` (`alice run-file exit: want [0] got [1]`, `names [] []`).

**Criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| `git commit --am -m x` refused, with a test | met | `tests/home-guard.test.sh` `bash_commit_abbreviated_options` (:345-347); `hooks/home-guard.sh` |
| A quoted `-C`/`cd` target with a space is refused from an issue checkout or listed | met (space case); see F1 for `~`/`$VAR` `-C` targets | `bash_quoted_targets_with_a_space` (:356) |
| A rename into `.codeo/` that removes a tracked source is refused, with a test | met | `hooks/home-guard.sh:112-114` (`--no-renames`), `bash_commit_rename_into_codeo` |
| Every command F18 names is refused or on the page's list | met (F5 notes `-C<dir>` is not a git form) | `hooks/home-guard.sh:69`, `docs/home-checkout.md:46,74`; list from `.codeo/done/192/qc.md:199` |
| Wizard rerun with no codename in the repo name uses the kept codename | met | `tests/init.test.sh:387` `a_rerun_uses_the_kept_codename_when_the_repo_name_gives_none` |
| After a codename change doctor or the docs say to re-seed | met | `docs/container-templates.md:66`, `README.md:424` |
| `perl` listed, or `containers.sh` renders without it | met | `scripts/containers.sh` (sed); `tests/containers.test.sh:498` `containers_render_needs_no_perl` |
| Invalid kept codename, non-object `repo`, `TODO-set-me` base refused before writing (wizard and `setup.sh --containers`) | met on the containers path; see F10 for `--env none` | `tests/containers.test.sh:453,464`, `tests/init.test.sh:412` |
| `containers.sh --force` leaves a symlink's target untouched | met | `tests/containers.test.sh:486` |
| Each wording slip corrected or dropped with a reason | met (spot-checked against the diff; the already-fixed ones are named in the plan ledger) | `README.md:269,424`, `docs/container-templates.md`, `templates/containers/.devcontainer/Dockerfile:43` |
| The full suite passes | met | `bash tests/run.sh` ended `all cases passed` this pass |
| `release-checklist.md` step 6 no longer says "remove the heading"; `assemble` refuses or the sentence leads right | met | `docs/release-checklist.md:90`, `tests/changelog.test.sh` `text_before_the_first_heading_is_refused` |
| A `yes, with one step: …` / `no — …` mix keeps the step; a test covers it | met | `tests/changelog.test.sh:291` |
| `Config schema:` and `none (…)` covered by tests; `assemble` rejects a bad version or date | met | `tests/changelog.test.sh:325` (`config_schema_arrow_is_refused`), `none_with_a_note_does_not_lead`, `:370` |
| README, `docs/skills.md`, `CONTRIBUTING.md` state what the moved-base check, the pin and the init lease read do, with no sentence claiming more than the code | not met — see F2 (isolation sentence), F8 and F9 | `CONTRIBUTING.md:29`, `docs/dossier.md:358`, `README.md:107`, `docs/skills.md:67` |
| `codeo update` prints a version line that is true when files changed and the constant did not; a test covers it | not met — see F3 | `.devcontainer/codeo:1284-1296` |
| Every #217 documentation statement matches the code; `go` makes no board write before its `jq` and `claude` checks | met | `.devcontainer/codeo:1436-1447`, `tests/codeo-command.test.sh:2743,2753` |
| Each finding fixed or recorded as accepted in the pull request description (#226) | not yet checkable — the pull request does not exist yet | — |
| `bash tests/readme.test.sh` and `bash tests/run.sh` pass | met | `tests/readme.test.sh` is part of `tests/run.sh`, which ended `all cases passed` |
| A finished triage run on origin is not replaced by a stale local `_Pending` copy; a test fails on the base | met | `tests/intake.test.sh:709`, reproduced against `704063a` |
| The two F9 naming tests fail against the old whole-directory commit | met | reproduced against `1f6053d` (`tests/intake.test.sh:436,609`) |
| Each finding fixed or recorded as accepted in the pull request description (#238) | not yet checkable — the pull request does not exist yet | — |
| README, `docs/`, help and man page lines named above match what the code prints | not met — see F3, F4 | `.devcontainer/README.md`, `README.md`, `docs/dossier.md:134`, `skills/triage/SKILL.md` |
| `bash tests/run.sh` ends `all cases passed`, and the touched tests pass 20 of 20 runs under load | not yet checkable — the full suite ended `all cases passed` this pass; the 20-run loop is `implement.md`'s evidence and was not repeated | `CONTRIBUTING.md:31` |
| Every finding above fixed or recorded as accepted in the pull request description | not yet checkable — the pull request does not exist yet | — |

**Documentation check.** Pages reviewed against the diff: `docs/home-checkout.md`, `docs/dossier.md`, `docs/skills.md`, `docs/release-checklist.md`, `docs/container-templates.md`, `README.md`, `.devcontainer/README.md`, `CONTRIBUTING.md`. The added lines carry no issue numbers or history wording (`#42` and "no longer open" are examples of the system's behaviour). Untrue statements: F1 (page), F2, F3 (README sentence), F4; imprecise: F8, F9.

**Independent review.** Opus review of `704063a..9cbb169`, no critical findings; its two Important findings are F1 and F2, its minors are F3-F11 below (F3 and F4 raised to blocking after verification here). Quoted in plain text: the reviewer called the change "close, but not ready to merge as it stands".

**Findings.** Every one is `/codeo:implement`'s: the code or text does not do what the plan and acceptance criteria say.

- **F1 — blocking, `/codeo:implement`'s.** `hooks/home-guard.sh:205-221`: when a `-C` target cannot be resolved (`$HV`, `~`, a path that does not exist), `d=` is set and line 221 `continue`s, so the whole segment is skipped even when run from inside home (`git -C "$HV" push` in a home clone is allowed; `git push` and `git -C . push` are denied). `docs/home-checkout.md` "What it does not see" lists only unresolvable `cd` targets and says a command "is judged where it was run". The issue's F16 asks for a quoted `-C` or `cd` target with `~`/`$VAR` to be judged or listed as unseen. Cause (root-cause read of the code): the unresolved-target fallthrough predates this change and the page was written for `cd` only. Fix is either to list unresolvable `-C` targets on the page and correct the sentence, or to judge them against the checkout the command ran in.
- **F2 — blocking, `/codeo:implement`'s.** `CONTRIBUTING.md:29` says "a machine's own `~/.gitconfig` and `~/.config/git/ignore` are not pinned by it". With `GIT_CONFIG_GLOBAL` and `XDG_CONFIG_HOME` set git reads neither (the reviewer showed a `user.name` and an ignore rule in them having no effect; the new test comments say the same). The sentence sends a contributor after a leak that does not exist and contradicts `tests/live.test.sh` and `tests/devcontainer.test.sh`.
- **F3 — blocking, `/codeo:implement`'s.** `.devcontainer/codeo:1284-1296` (and `templates/containers/.devcontainer/codeo`): the "identical" comparison covers `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh` and `codeo`, not `codeo.1`. When only the man page changed, `codeo update` prints `the files are identical to the installed ones`, which is untrue — the defect class the criterion exists to remove. The README sentence ("comparing each downloaded file with the installed one") repeats it.
- **F4 — blocking, `/codeo:implement`'s.** `docs/dossier.md:134` and `skills/triage/SKILL.md` tell the engineer to give up an abandoned run by writing "any text under its `## Outcome`". `run_is_open` (`scripts/intake.sh`, the `awk` at the function) reads only the first non-blank line under `## Outcome`; a run whose Outcome starts `_Pending — written at the hand-off._` (every fixture and the triage skill's own step 4) stays open when text is appended beneath it. The instruction must say to replace that line.
- **F5 — non-blocking, `/codeo:implement`'s.** `-C<dir>` (attached) is not a form git accepts (`git -C/path …` is `unknown option`); `docs/home-checkout.md:54`, `changelog.d/240.md:5` and `hooks/home-guard.sh:211-216` describe it as a form the guard follows. Harmless, but the page and entry describe a form that does not exist.
- **F6 — non-blocking, `/codeo:implement`'s.** `changelog.d/240.md:5` says the guard runs "one `jq` and one `git rev-parse` per call"; Edit/Write calls run more (`rev-parse` on the target, `--git-common-dir`, `role.sh`) and a refused call runs a second `jq` in `deny`.
- **F7 — non-blocking, `/codeo:implement`'s.** `scripts/setup.sh` (the `TODO-set-me` refusal under `--containers` with no `origin/HEAD`): both stderr lines say to "set baseBranch in .codeo/config.json", which does not exist in that state; the engineer must run plain `setup.sh` or `git remote set-head` first.
- **F8 — non-blocking, `/codeo:implement`'s.** `docs/dossier.md:358`: a bold `**Graded base:**` "is not read, and `base-moved.sh` then exits 4" holds only when no other recognised line exists; with an earlier round's bare line, `base-moved.sh` uses that older sha.
- **F9 — non-blocking, `/codeo:implement`'s.** `README.md:107` and `docs/skills.md:67` say the `holds`/`waits for` lines are not carried into `init.md` "on a headless `codeo go`", implying an interactive run carries them; step 3 of `skills/init/SKILL.md` only prints them. The actual gap (a successful `go` prints only `container:` and `branch:`) goes unstated.
- **F10 — non-blocking, `/codeo:implement`'s.** `scripts/codeo-init.sh:138-141`: with `--env none` a kept non-object `repo` or `TODO-set-me` base gets no refusal and a missing codename is still written; the criterion reads as the containers path, so arguable.
- **F11 — non-blocking, `/codeo:implement`'s.** `tests/home-guard.test.sh` `bash_unresolvable_targets_are_listed_not_refused`: the four `allow` checks pass whether or not the `cd` target is resolved (an issue checkout is never guarded; a home with only `.codeo/` staged allows the commit either way), so they prove nothing about "listed, not refused"; `tests/scope.test.sh:169`'s 30 s bound barely tests "fast".

Parked minors from `implement.md` (schema-refusal message, line-1 title assumption, no-`cmp` test, `open --help` exit list, fresh-config owner/name) are not re-raised.

No issue was filed by this pass.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-11-29

Graded base: 704063a4586f7e493ca90cadfc21aa7fe5d8cb57

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, no `also changed on main:` lines. Graded commit `96889d3`.

`scope.sh origin/main HEAD` (quoted): `scope: suite shell needed for unclassified paths:` (`.codeo/240/*.md`, `CONTRIBUTING.md`, `README.md`, `changelog.d/240.md`, `templates/containers/.devcontainer/Dockerfile`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `tools/changelog.sh`) then `suite.shell=true`.

**Commands run.** Build (`true`): exit 0. `bash tests/run.sh`: `all cases passed` (1m14s). `bash scripts/containers.sh --check`: no line other than `ok`. `overlap.sh --outside 240`: nothing. Reproductions: the new `tests/intake.test.sh` against `704063a` fails `a_finished_run_on_origin_is_not_replaced_by_a_stale_local_pending_copy` (1), `an_edited_local_copy_of_a_finished_run_stops_with_one_line` (6), `run_file_does_not_resume_a_stale_pending_copy_of_a_finished_run` (2), the two case-insensitive-login tests; against `1f6053d` it fails `two_drafts_with_one_slug_do_not_overwrite` (7) and `two_logins_the_same_day_make_two_run_files` (3). The reviewer ran HEAD's `tests/home-guard.test.sh` against the base hook: 10 failures (`stage`, `update-index`, `update-ref`, `notes`, `sparse-checkout`, `--am`, quoted targets with a space, a rename into `.codeo/`).

**Round 1 findings.** F1 (blocking in round 1) — fixed by `3ccc684`, with the page sentence corrected in `aab7f60`; F2 (blocking in round 1) — fixed by `3ccc684`; F3 (blocking in round 1) — fixed by `3ccc684`; F4 (blocking in round 1) — fixed by `3ccc684`; F5-F9 and F11 fixed by `3ccc684`; F10 accepted by the implementer (the wizard's `--env none` path takes no containers refusal), which this pass agrees with.

**Criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| `git commit --am -m x` refused, with a test | met | `tests/home-guard.test.sh` `bash_commit_abbreviated_options`; fails on the base hook |
| A quoted `-C`/`cd` target with a space refused from an issue checkout or listed | met | `bash_quoted_targets_with_a_space`; `docs/home-checkout.md:54,66` |
| A rename into `.codeo/` that removes a tracked source is refused | met | `hooks/home-guard.sh` (`--no-renames`), `bash_commit_rename_into_codeo`; fails on the base hook |
| Every command F18 names is refused or on the page's list | met | `hooks/home-guard.sh:69`, `docs/home-checkout.md:46,66-74`; attached `-C<dir>` is not a git form and the page says so |
| Wizard rerun with no codename in the repo name uses the kept codename | met | `tests/init.test.sh` `a_rerun_uses_the_kept_codename_when_the_repo_name_gives_none` |
| After a codename change doctor or the docs say to re-seed | met, with F1 for the README row's overlay list | `docs/container-templates.md:66`, `README.md:424` |
| `perl` listed, or `containers.sh` renders without it | met | `scripts/containers.sh`, `containers_render_needs_no_perl` |
| Invalid kept codename, non-object `repo`, `TODO-set-me` base refused before writing | met | `tests/containers.test.sh`, `tests/init.test.sh` `the_wizard_stops_on_a_bad_codename_before_any_write` |
| `containers.sh --force` leaves a symlink's target untouched | met | `force_does_not_write_through_a_symlink` |
| Each wording slip corrected or dropped with a reason | met | the plan ledger's already-fixed rows and the diff |
| The full suite passes | met | `bash tests/run.sh` ended `all cases passed` this pass |
| `release-checklist.md` step 6 no longer says "remove the heading"; assemble refuses or the sentence leads right | met | `docs/release-checklist.md:90`, `text_before_the_first_heading_is_refused` |
| A `yes, with one step: …` / `no — …` mix keeps the step | met | `tests/changelog.test.sh` "a yes note survives a caution" |
| `Config schema:` and `none (…)` covered by tests; bad version or date rejected | met | `config_schema_arrow_is_refused`, `none_with_a_note_does_not_lead`, `bad_version_or_date` |
| README, `docs/skills.md`, `CONTRIBUTING.md` state what the moved-base check, the pin and the init lease read do, with no sentence claiming more than the code | met for those three subjects; `CONTRIBUTING.md:37` claims more than the changelog regex (F3) | `README.md:350,391`, `docs/skills.md:67,200`, `CONTRIBUTING.md:43` |
| `codeo update` prints a version line that is true when files changed and the constant did not; a test covers it | met | `.devcontainer/codeo:1284-1303` (man page now compared), `t_update_same_version_says_so`, the man-page and identical tests |
| Every #217 documentation statement matches the code; `go` writes the board only after its `jq` and `claude` checks | met | `.devcontainer/codeo` `go`, `t_go_missing_jq_stops_before_the_board`, `t_go_missing_claude_stops_before_the_board` |
| Each finding fixed or recorded as accepted in the pull request description (#226) | not yet checkable — the pull request does not exist yet | — |
| `bash tests/readme.test.sh` and `bash tests/run.sh` pass | met | `bash tests/run.sh` ended `all cases passed` this pass |
| A finished triage run on origin is not replaced by a stale local `_Pending` copy; the test fails on the base | met | `tests/intake.test.sh` `a_finished_run_on_origin_is_not_replaced_by_a_stale_local_pending_copy`, reproduced against `704063a` |
| The two F9 naming tests fail against the old whole-directory commit | met | reproduced against `1f6053d` |
| Each finding fixed or recorded as accepted in the pull request description (#238) | not yet checkable — the pull request does not exist yet | — |
| README, `docs/`, help and man page lines named above match what the code prints | not met — F1 and F2 | `README.md:424`, `.devcontainer/README.md:115` |
| `bash tests/run.sh` ends `all cases passed`, and the touched tests pass 20 of 20 runs under load | not yet checkable — the full suite ended `all cases passed` this pass; the 20-run loop is `implement.md`'s evidence and was not repeated | `CONTRIBUTING.md:31` |
| Every finding above fixed or recorded as accepted in the pull request description | not yet checkable — the pull request does not exist yet | — |

**Documentation check.** Reviewed against the diff: `docs/home-checkout.md`, `docs/dossier.md`, `docs/skills.md`, `docs/release-checklist.md`, `docs/container-templates.md`, `README.md`, `.devcontainer/README.md`, `CONTRIBUTING.md`, `changelog.d/240.md`. The added lines carry no issue numbers or history wording. Untrue or imprecise statements: F1-F5.

**Independent review.** Opus review of `704063a..96889d3`: no critical and no important findings, "ready to merge"; its seven minors are F1-F7 below (F1 raised to blocking after verification here). Quoted in plain text.

**Findings.** All `/codeo:implement`'s.

- **F1 — blocking, `/codeo:implement`'s.** `README.md:424` (the `codename` row) says, after a codename change, to "delete the seeds that carry the name (`.devcontainer/devcontainer.json` and the `.codeo/overlays/` files)". Only `init.md`, `cleanup.md` and `close.md` in `.codeo/overlays/` carry `@CODENAME@` (`docs/container-templates.md:66` says so); the other five overlays (`plan.md`, `qc.md`, `implement.md`, `issue.md`, `triage.md`) hold no codename and are the project's own edited text, so following the README as written deletes a user's edits. The README sentence was added by this change.
- **F2 — non-blocking, `/codeo:implement`'s.** `.devcontainer/README.md:115` says the update line is the no-claim `version: <old> (same version)` "when `cmp` is not installed or the man page was not downloaded, or `HOME` is not set". In `.devcontainer/codeo:1296-1303` a missing man page or unset `HOME` only drops the claim when every script is otherwise identical; when any script differs the line is "the files differ from the installed ones" (which is true). The sentence needs "and every script is identical".
- **F3 — non-blocking, `/codeo:implement`'s.** `CONTRIBUTING.md:37` says a leading `no` is dropped "with any dash, colon, comma, full stop or semicolon after it"; `tools/changelog.sh`'s regex is `(—|-|:|,|\.|;)*`, so an en dash (`No – reason`) is kept. Say "an em dash or hyphen" or add the en dash to the regex.
- **F4 — non-blocking, `/codeo:implement`'s.** `docs/home-checkout.md:68`'s unresolvable-`cd` bullet omits `cd -- <dir>` and `cd -P <dir>`: the guard reads the first word after `cd` as the target, so `cd -- '<home>' && git push` from an issue worktree is allowed where `cd '<home>' && git push` is refused. It fits the binding decision (an unresolvable target stays allowed) but the page's examples do not cover it; add them to the list.
- **F5 — non-blocking, `/codeo:implement`'s.** `changelog.d/240.md:3` says "with one step:" and lists three steps (`codeo update`, `containers.sh --force`, re-seeding after a codename change); the text lands in the next release's assembled line. Say "steps".
- **F6 — non-blocking, no action.** `tests/scope.test.sh:169` allows 30 s instead of 5 s. The issue asked for this load margin; recorded as deliberate.
- **F7 — non-blocking, no action.** The date check accepts `2026-02-31`; `docs/release-checklist.md:90` and `CONTRIBUTING.md` say exactly what is checked (month 01-12, day 01-31), so nothing untrue is stated.

Parked from earlier rounds and not re-raised: the schema-refusal message, the line-1 title assumption, the no-`cmp` and unset-`HOME` update tests, the `open --help` exit list, the fresh-config owner/name check, F10 of round 1 (`--env none`).

No issue was filed by this pass.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-11-29

Graded base: 704063a4586f7e493ca90cadfc21aa7fe5d8cb57

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, no `also changed on main:` lines. Graded commit `31c307b`. `overlap.sh 240` printed nothing (Q2 quotes the pairs).

`scope.sh origin/main HEAD` (quoted): `scope: suite shell needed for unclassified paths:` (`.codeo/240/*.md`, `CONTRIBUTING.md`, `README.md`, `changelog.d/240.md`, `templates/containers/.devcontainer/Dockerfile`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `tools/changelog.sh`) then `suite.shell=true`.

**Commands run.** Build (`true`): exit 0. `bash tests/run.sh`: `all cases passed` (1m12s). `bash scripts/containers.sh --check`: no line other than `ok`. `overlap.sh --outside 240`: nothing. The new `tests/intake.test.sh` against `704063a` fails `a_finished_run_on_origin_is_not_replaced_by_a_stale_local_pending_copy` (1), `an_edited_local_copy_of_a_finished_run_stops_with_one_line` (6), `run_file_does_not_resume_a_stale_pending_copy_of_a_finished_run` (2); against `1f6053d` it fails `two_drafts_with_one_slug_do_not_overwrite` (7) and `two_logins_the_same_day_make_two_run_files` (3). `codeo help rm extra`, `codeo version x` and `codeo --version x` each print the overview usage and `Try 'codeo --help'` (run under `env -i`).

**Round 2 findings.** F1 (blocking in round 2) — fixed by `10ef1b9`; F2-F5 fixed by `10ef1b9`; round 2's F6 and F7 stay recorded as no action.

**Criteria.** Unchanged from round 2 except where noted; every row below was settled again this pass by the commands above and the reviewer's per-file runs.

| Criterion | Verdict | Settled by |
|---|---|---|
| `git commit --am -m x` refused, with a test | met | `tests/home-guard.test.sh` `bash_commit_abbreviated_options` |
| A quoted `-C`/`cd` target with a space refused from an issue checkout or listed | met | `bash_quoted_targets_with_a_space`; `docs/home-checkout.md` |
| A rename into `.codeo/` that removes a tracked source is refused | met | `hooks/home-guard.sh` `--no-renames`, `bash_commit_rename_into_codeo` |
| Every command F18 names is refused or on the page's list | met | `.codeo/done/192/qc.md:199`'s list against `hooks/home-guard.sh:69` and `docs/home-checkout.md`; see F6 for plumbing writes F18 does not name |
| Wizard rerun with no codename in the repo name uses the kept codename | met | `tests/init.test.sh` `a_rerun_uses_the_kept_codename_when_the_repo_name_gives_none` |
| After a codename change doctor or the docs say to re-seed | met; F7 notes the page does not mention renaming the home clone | `docs/container-templates.md:66`, `README.md:424` |
| `perl` listed, or `containers.sh` renders without it | met | `containers_render_needs_no_perl` |
| Invalid kept codename, non-object `repo`, `TODO-set-me` base refused before writing | met | `tests/containers.test.sh`, `tests/init.test.sh` |
| `containers.sh --force` leaves a symlink's target untouched | met | `force_does_not_write_through_a_symlink` |
| Each wording slip corrected or dropped with a reason | met | the diff and `docs/container-templates.md` |
| The full suite passes | met | `bash tests/run.sh` ended `all cases passed` this pass |
| `release-checklist.md` step 6 no longer says "remove the heading"; assemble refuses or the sentence leads right | met | `docs/release-checklist.md:90`, `text_before_the_first_heading_is_refused` |
| A `yes, with one step: …` / `no — …` mix keeps the step | met | `tests/changelog.test.sh` "a yes note survives a caution" |
| `Config schema:` and `none (…)` covered by tests; bad version or date rejected | met | `config_schema_arrow_is_refused`, `none_with_a_note_does_not_lead`, `bad_version_or_date` |
| README, `docs/skills.md`, `CONTRIBUTING.md` state what the moved-base check, the pin and the init lease read do, with no sentence claiming more than the code | met for those three subjects; F4 notes the leading-`no` sentence omits the bare case | `README.md:350,391`, `docs/skills.md:67,200`, `CONTRIBUTING.md:43` |
| `codeo update` prints a version line that is true when files changed and the constant did not; a test covers it | met | `.devcontainer/codeo` `cmd_update`, `t_update_same_version_says_so`, the man-page and identical tests |
| Every #217 documentation statement matches the code; `go` writes the board only after its `jq` and `claude` checks | met | `.devcontainer/codeo` `go`, `t_go_missing_jq_stops_before_the_board`, `t_go_missing_claude_stops_before_the_board` |
| Each finding fixed or recorded as accepted in the pull request description (#226) | not yet checkable — the pull request does not exist yet | — |
| `bash tests/readme.test.sh` and `bash tests/run.sh` pass | met | `bash tests/run.sh` ended `all cases passed` this pass |
| A finished triage run on origin is not replaced by a stale local `_Pending` copy; the test fails on the base | not met — F1: the stop message's own advice ("finish … the local copy by hand") leads to the overwrite | `scripts/intake.sh:415`; `tests/intake.test.sh` `a_finished_run_on_origin_is_not_replaced_by_a_stale_local_pending_copy` reproduced against `704063a` |
| The two F9 naming tests fail against the old whole-directory commit | met | reproduced against `1f6053d` |
| Each finding fixed or recorded as accepted in the pull request description (#238) | not yet checkable — the pull request does not exist yet | — |
| README, `docs/`, help and man page lines named above match what the code prints | not met — F8 (the Try-line sentence) | `.devcontainer/README.md` |
| `bash tests/run.sh` ends `all cases passed`, and the touched tests pass 20 of 20 runs under load | not yet checkable — the full suite ended `all cases passed` this pass; the 20-run loop is `implement.md`'s evidence and was not repeated | `CONTRIBUTING.md:31` |
| Every finding above fixed or recorded as accepted in the pull request description | not yet checkable — the pull request does not exist yet | — |

**Documentation check.** Reviewed against the diff: `docs/home-checkout.md`, `docs/dossier.md`, `docs/skills.md`, `docs/release-checklist.md`, `docs/container-templates.md`, `README.md`, `.devcontainer/README.md`, `CONTRIBUTING.md`, `skills/triage/SKILL.md`, `changelog.d/240.md`. The seed list that carries the codename, the `-C`/`cd` lists on the home-checkout page and the update line's three forms match the code. Untrue or incomplete statements: F3, F4, F5, F7, F8.

**Independent review.** Opus review of `704063a..31c307b`: no critical finding, one important finding (F1 below), eight minors folded into F2-F9; "ready to merge in substance, with one fix strongly advised first". Quoted in plain text.

**Findings.** All `/codeo:implement`'s.

- **F1 — blocking, `/codeo:implement`'s.** `scripts/intake.sh:415`, the `reconcile_run` stop message: "holds edits to a run that is already finished on <branch>; finish or discard the local copy by hand (nothing was overwritten)". Verified by reading `reconcile_run` (:402-416): the stop applies only while the local copy is open (`run_is_open < "$path" || return 0`, :407). If the engineer takes the "finish" half and writes an outcome locally, the local copy is no longer open, `reconcile_run` returns 0, and the next `commit triage` builds the local file over origin's finished run — the overwrite this change exists to prevent, reached by following the tool's own advice. Cause: the message names a remedy that moves the file out of the case the guard covers. The message must name a remedy that cannot overwrite origin (merge origin's version into the local copy from `git show <tip>:<path>`, or delete the local file), or `commit` must also stop on a finished local copy whose blob is not in the tip's history while origin's copy is finished.
- **F2 — non-blocking, `/codeo:implement`'s.** `scripts/intake.sh:437-449`, `run-file`: `reconcile_run` runs only for a name that beats the current best open run, and the names come from the associative array `seen`, whose iteration order is not defined; an older edited-and-finished-on-origin run beside a newer open run makes `run-file` stop or resume depending on that order, while `commit` always stops. Sorting the names first (or reconciling every name) makes it deterministic.
- **F3 — non-blocking, `/codeo:implement`'s.** `skills/triage/SKILL.md:109`: the give-up instruction says only to replace the `_Pending …` line. `run_is_open` also reads a run with an empty or missing `## Outcome` as open, where there is no `_Pending` line, and neither text says to `restore triage` first when the file exists only on origin; `docs/dossier.md` mentions dropping the `### Q` lines but the skill does not.
- **F4 — non-blocking, `/codeo:implement`'s.** `CONTRIBUTING.md:36` (the leading-`no` rule) says what follows a leading `no` is dropped for an em dash, hyphen, colon, comma, full stop or semicolon and an en dash is kept, but `tools/changelog.sh:99` strips a bare `no x` too (giving `no — x`), and `no – x` gives `no — – x`, a doubled dash.
- **F5 — non-blocking, `/codeo:implement`'s.** `changelog.d/240.md` bullet 1: "a Bash call that writes nothing runs one `jq` and one `git rev-parse`" — a Bash call with no `git` in its text returns before any `rev-parse` (`hooks/home-guard.sh:180,240`), so "at most one" is true.
- **F6 — non-blocking, no action.** `read-tree -u`, `checkout-index -f`, `symbolic-ref`, `commit-tree`, `filter-branch`, `reflog expire` and `submodule` are neither refused nor listed on `docs/home-checkout.md`; F18's list does not name them.
- **F7 — non-blocking, `/codeo:implement`'s.** `README.md` (`codename` row) and `docs/container-templates.md:66` cover `--force` and re-seeding after a codename change but not that the home clone's folder must be renamed to `<newname>-home` and that existing `<old>-N` containers and volumes keep the old name (otherwise `role.sh` reads the old folder as `stray`).
- **F8 — non-blocking, `/codeo:implement`'s.** `.devcontainer/README.md`: the sentence saying `Try 'codeo --help'` is printed "when the command is unknown or none was given" is untrue for known commands without a help page — `codeo help rm extra`, `codeo version x` and `codeo --version x` print it too (reproduced). The parallel wording "when the command has no help page of its own" is the accurate one.
- **F9 — non-blocking, no action.** `tests/scope.test.sh:169` allows 30 s and `tests/inflight.test.sh:243` dropped the leading age digit; both are the issue's requested margins and the assertions can still fail.

Parked from earlier rounds and not re-raised: the schema-refusal message, the line-1 title assumption, the no-`cmp` and unset-`HOME` update tests, the `open --help` exit list, the fresh-config owner/name check, `--env none` (round 1 F10), the 2026-02-31 date.

No issue was filed by this pass.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-11-29

Graded base: 704063a4586f7e493ca90cadfc21aa7fe5d8cb57

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, no `also changed on main:` lines. Graded commit `577e2bf`. `overlap.sh 240` printed `239	tests/install.test.sh` (raised as Q3, answered).

`scope.sh origin/main HEAD` (quoted): `scope: suite shell needed for unclassified paths:` (`.codeo/240/*.md`, `CONTRIBUTING.md`, `README.md`, `changelog.d/240.md`, `templates/containers/.devcontainer/Dockerfile`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `tools/changelog.sh`) then `suite.shell=true`.

**Commands run.** Build (`true`): exit 0. `bash tests/run.sh`: `all cases passed` (1m32s). `bash scripts/containers.sh --check`: no line other than `ok`. `overlap.sh --outside 240`: nothing. The new `tests/intake.test.sh` against `704063a` fails `a_finished_run_on_origin_is_not_replaced_by_a_stale_local_pending_copy` (1), `an_edited_local_copy_of_a_finished_run_stops_with_one_line` (6), `run_file_does_not_resume_a_stale_pending_copy_of_a_finished_run` (2); against `1f6053d` it fails `two_drafts_with_one_slug_do_not_overwrite` (7) and `two_logins_the_same_day_make_two_run_files` (3). The reviewer ran HEAD's `tests/intake.test.sh` against the base: 24 failures.

**Round 3 findings.** F1 (blocking in round 3) — fixed by `77913b1` and narrowed by `88728b2`; both stop-message remedies were exercised by the reviewer in scratch repositories and work (delete the local file; move it to another run file name). F2-F5, F7 and F8 fixed by `77913b1`/`88728b2`; round 3's F6 and F9 stay no action.

**Criteria.** Every criterion except the rows below is settled as in round 3, by this pass's commands and the reviewer's per-file runs of the touched tests.

| Criterion | Verdict | Settled by |
|---|---|---|
| `git commit --am -m x` refused; quoted target with a space; rename into `.codeo/`; every F18 command refused or listed | met | `tests/home-guard.test.sh` (`bash_commit_abbreviated_options`, `bash_quoted_targets_with_a_space`, `bash_commit_rename_into_codeo`, `bash_git_writes_refused_in_home`); `docs/home-checkout.md` |
| Wizard rerun, re-seed note, `perl`, refuse-before-write, symlink under `--force`, wording slips | met | `tests/init.test.sh`, `tests/containers.test.sh`, `docs/container-templates.md:66` |
| Release checklist step 6; yes/no mix; `Config schema:` / `none (…)` / bad date; README, skills and CONTRIBUTING statements | met | `tests/changelog.test.sh`, `docs/release-checklist.md:90`, `CONTRIBUTING.md` |
| `codeo update` version line; #217 statements and `go` order | met | `.devcontainer/codeo` `cmd_update` / `go`, `tests/codeo-command.test.sh` |
| A finished triage run on origin is not replaced by a stale local `_Pending` copy; the test fails on the base | met | `tests/intake.test.sh`, reproduced against `704063a` |
| The two F9 naming tests fail against the old whole-directory commit | met | reproduced against `1f6053d` |
| README, `docs/`, help and man page lines named above match what the code prints | not met — F1 (the changelog entry for the rename fix says the opposite of what the guard does) | `changelog.d/240.md:5` against `hooks/home-guard.sh:113` and `docs/home-checkout.md` |
| The full suite passes; `tests/readme.test.sh` and `tests/run.sh` pass | met | `bash tests/run.sh` ended `all cases passed` this pass |
| Each finding fixed or recorded as accepted in the pull request description (three rows) | not yet checkable — the pull request does not exist yet | — |
| `bash tests/run.sh` ends `all cases passed`, and the touched tests pass 20 of 20 runs under load | not yet checkable — the full suite ended `all cases passed` this pass; the 20-run loop is `implement.md`'s evidence and was not repeated | `CONTRIBUTING.md:31` |

**Documentation check.** Reviewed against the diff: all pages touched since round 3 (`docs/dossier.md`, `skills/triage/SKILL.md`, `CONTRIBUTING.md`, `README.md`, `docs/container-templates.md`, `.devcontainer/README.md`, `changelog.d/240.md`). The Try-line, leading-`no`, re-seed and give-up-a-run sentences match the code. Untrue or incomplete: F1-F4, F6.

**Independent review.** Opus review of `704063a..577e2bf`: no critical findings, one important finding (F1, verified here), the rest minor; "ready to merge after one fix". Quoted in plain text.

**Findings.** All `/codeo:implement`'s.

- **F1 — blocking, `/codeo:implement`'s.** `changelog.d/240.md:5` says the guard refuses "a rename whose source is under `.codeo`". `--no-renames` (`hooks/home-guard.sh:113`) makes the staged-set check see a rename's source, so what is newly refused is a rename whose source is OUTSIDE `.codeo/` — a project file moved into `.codeo/` (`docs/home-checkout.md` and `bash_commit_rename_into_codeo` say so). A rename out of `.codeo/` was already refused. The entry becomes released CHANGELOG text, which policy forbids editing afterwards; the fix is one word.
- **F2 — non-blocking, `/codeo:implement`'s.** `scripts/intake.sh:416` (the `reconcile_run` stop message) and the matching `docs/dossier.md` sentence say to "save its text under another run file name"; the reviewer reproduced that `cp` to `<today>.<login>.2.md` keeps the edited original and `run-file` stops again with the same line, while `mv` works. Say "move it to another run file name".
- **F3 — non-blocking, `/codeo:implement`'s.** The header of `scripts/intake.sh` (the `run-file:` section, lines 32-38, and the `commit` description) does not say that `run-file` can rewrite a stale local run file from origin and that both verbs can stop on an open edited copy; the README, docs and skills do.
- **F4 — non-blocking, `/codeo:implement`'s.** `docs/home-checkout.md`: the "allowed on purpose" list reads as exhaustive; say it is not (other working-tree and ref writers such as `read-tree -u`, `checkout-index -f`, `symbolic-ref`, `bisect`, `commit-tree` and `filter-branch` are neither refused nor listed), and that the early return for a project whose own checkout has no `.devcontainer/scripts/role.sh` means a `git -C <worktree>` target is not judged by the target's own role check.
- **F5 — non-blocking, no action.** `tests/inflight.test.sh:243` asserts the unit but no age value and `tests/scope.test.sh:169` allows 30 s; both are the load margins the issue asked for and the assertions can still fail.
- **F6 — non-blocking, `/codeo:implement`'s.** `docs/release-checklist.md` step 6 ends a parenthesis with "…its header lines first) first"; and the README/`docs/skills.md` claim "a successful `codeo go` prints only `container:` and `branch:`" is true of stdout while `codeo issue`'s own output still goes to stderr.
- **F7 — non-blocking, no action.** `skills/init/SKILL.md` rule `init-12` still says unqualified that "a failed script still stops the skill" while step 3 carves out the lease read; the inventory pin forbids rewording the rule bullet in this change and step 3 states the exception.
- **F8 — non-blocking, no action.** `--on` (git accepts it as `--only`) is not refused; predates this change, the page states the three-letter rule, and pathspecs are still checked.

Parked from earlier rounds and not re-raised: the schema-refusal message, the line-1 title assumption, the no-`cmp` and unset-`HOME` update tests, the `open --help` exit list, the fresh-config owner/name check, `--env none`, the 2026-02-31 date.

No issue was filed by this pass.

**Verdict: back to `/codeo:implement`.**

### Round 5 — 2026-11-29

Graded base: 704063a4586f7e493ca90cadfc21aa7fe5d8cb57

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, no `also changed on main:` lines. Graded commit `63d9489`. `overlap.sh 240` printed nothing; `overlap.sh --outside 240` printed nothing.

`scope.sh origin/main HEAD` (quoted): `scope: suite shell needed for unclassified paths:` (`.codeo/240/*.md`, `CONTRIBUTING.md`, `README.md`, `changelog.d/240.md`, `templates/containers/.devcontainer/Dockerfile`, `codeo`, `codeo.1`, `tools/changelog.sh`) then `suite.shell=true`.

**Commands run.** Build (`true`): exit 0. `bash tests/run.sh`: `all cases passed` (1m14s). No overlay invariants (`overlay.sh qc invariants-extra` exit 3) and no wiki rules (exit 3).

**Round 4 findings.** F1 (blocking in round 4) — fixed by `45723fd`: `changelog.d/240.md` now says a rename into `.codeo/` from a file outside it, which the reviewer confirmed against `hooks/home-guard.sh:113` and `bash_commit_rename_into_codeo`. F2, F3, F4 and F6 fixed by `45723fd` (the reviewer read each changed sentence against the code); round 4's F5, F7 and F8 stay no action.

**Criteria.** Every criterion is settled as in round 4 by this pass's full-suite run and the reviewer's reading of the diff; the two rows round 4 left open stand: the pull request description does not exist yet (`/codeo:close` writes it, and must record the accepted findings), and the 20-of-20 loop under load is `implement.md`'s evidence, not repeated here.

**Documentation check.** All pages touched since round 4 reviewed against the code. Two sentences are not exactly true (F1, F2 below); both are non-blocking.

**Independent review.** Opus review of `704063a..63d9489`: no critical, no important findings, three minor; "Ready to merge: with fixes". Quoted in plain text.

**Findings.** All non-blocking, all `/codeo:implement`'s; none sends the change back on its own.

- **F1 — non-blocking, `/codeo:implement`'s.** `docs/home-checkout.md:66`: "the hook returns early" is wrong for a `git -C <worktree>` target without `role.sh`. `guarded_role` fails and the loop `continue`s (`hooks/home-guard.sh:221-222`), so only that segment goes unjudged and later segments are still checked; the only early return (`:248`) concerns the session's own project. Verified here by reading the lines. Say "that segment is not judged".
- **F2 — non-blocking, `/codeo:implement`'s.** `changelog.d/240.md:7` (and the matching `CONTRIBUTING.md` and `docs/release-checklist.md` sentences) state the refusal of a newest `Config schema:` that is not a number as unconditional; `tools/changelog.sh:124-131` applies it only when no fragment names a schema. Verified here.
- **F3 — non-blocking, `/codeo:implement`'s.** `.devcontainer/codeo.1:65` and `go --help` say an init or verify failure is followed by the run's result text; `go_fail` prints none when the run produced none (the README says so).

Parked from earlier rounds and not re-raised: the schema-refusal message, the line-1 title assumption, the no-`cmp` and unset-`HOME` update tests, the `open --help` exit list, the fresh-config owner/name check, `--env none`, the 2026-02-31 date, `read-tree -u` and the other unlisted writers.

No issue was filed by this pass. The three findings are worth fixing in the pull request or recording as accepted in its description; none blocks the merge.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-11-29 — round 1: back to implement (F1-F4 blocking, F5-F11 non-blocking); Q1 raised and answered in the conversation · cost: 8m · opus-5-5 501k in + 8.3M cached / 40k out · sonnet-5-5 308k in + 694k cached / 736 out
- 2026-11-29 — round 2: back to implement (F1 blocking, F2-F5 non-blocking); Q2 raised and answered in the conversation · cost: 10m · opus-5-5 558k in + 9.1M cached / 37k out · sonnet-5-5 386k in + 2.1M cached / 2k out
- 2026-11-29 — round 3: back to implement (F1 blocking, F2-F5 F7 F8 non-blocking); no overlap question · cost: 10m · opus-5-5 628k in + 6.7M cached / 34k out · sonnet-5-5 26k in + 913k cached / 950 out
- 2026-11-29 — round 4: back to implement (F1 blocking, F2-F4 F6 non-blocking); Q3 raised and answered in the conversation · cost: 9m · opus-5-5 702k in + 7.5M cached / 36k out · sonnet-5-5 26k in + 1.6M cached / 770 out
- 2026-11-29 — round 5: clear (F1-F3 non-blocking) · cost: 5m · opus-5-5 227k in + 3.7M cached / 21k out · sonnet-5-5 85k in + 243k cached / 575 out
