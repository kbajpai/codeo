# Issue #240 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/240 |
| Branch | `fix/240-close-medium-priority-qc-leftovers` |
| Updated | 2026-11-29 |

## Where this stands

Round 1 written: the build and the full suite pass and every acceptance criterion has a settling test or documented disposition, but the independent review and my own reading found three untrue statements the change itself introduces (an unresolved `git -C` target is skipped and the page says otherwise; `CONTRIBUTING.md` says the isolation leaves `~/.gitconfig` unpinned when it does not; `codeo update` says "identical" without comparing the man page) and one instruction that does not work (giving up an abandoned run). Verdict: back to `/codeo:implement`.

## Questions

### Q1 — Overlap with #239: proceed, sequence after, or re-scope?

**Why it matters:** `overlap.sh 240` printed 33 shared paths with #239 (`docs/239-close-low-priority-qc-leftovers`, assignee kbajpai, step plan, waits for `/codeo:implement`): `README.md`, `.devcontainer/README.md`, `docs/{container-templates,dossier,home-checkout,release-checklist,skills}.md`, `scripts/intake.sh`, 21 `tests/*.test.sh` files and `glob:tests/**`. Sequencing would hold #240, which is built and tested, behind #239, which has written no code; #239's own plan already says `beside #240` and dropped its `skills/close/SKILL.md` edits.
**Options:** proceed and coordinate · sequence after #239 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, in the conversation, 2026-11-29, choosing "Proceed and coordinate (Recommended)".)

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

## Log

- 2026-11-29 — round 1: back to implement (F1-F4 blocking, F5-F11 non-blocking); Q1 raised and answered in the conversation · cost: 8m · opus-5-5 501k in + 8.3M cached / 40k out · sonnet-5-5 308k in + 694k cached / 736 out
