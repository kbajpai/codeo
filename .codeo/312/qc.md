# Issue #312 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/312 |
| Branch | `feat/312-add-agy-antigravity-cli-opt` |
| Updated | 2026-12-08 |

## Where this stands

Round 4 is written and the verdict is back to `/codeo:implement`: F26 to F30 of round 3 are fixed and the criteria still hold, but the two reviewers together found two blocking defects (F44, F45), both small. Nothing is open as a question; the image build's dependence on agy's installer (F13) is put to the engineer in the report. This round was reviewed by Claude and by agy (`agy & claude`). Next step: `/codeo:implement`.

## Questions

None open. `overlap.sh 312` printed nothing.

## Outcome

### Round 1 — 2026-12-08

**Sync and scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0. `overlap.sh 312`: nothing, exit 0. `overlap.sh --outside 312` printed eight paths, none of them a conflict with another workflow: `examples/csharp-angular/.devcontainer/Dockerfile`, `scripts/dossier-check.sh`, `tests/containers.test.sh`, `tests/dossier-check.test.sh`, `tests/env-allow.tsv`, `tests/example.test.sh`, `tests/init.test.sh`, `tests/rulesets.test.sh`; all eight are the deviations `implement.md` records, on a first-round plan (not blocking by rule). `git diff origin/main...HEAD --stat`: 85 files changed, 3395 insertions, 30 deletions. `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossier files, `CONTRIBUTING.md`, `README.md`, `changelog.d/312.md`, the two Dockerfiles, `templates/containers.manifest`).

Graded base: 5d54a9f19f8c24411a21d3c5e0e275cc2c6531ff

**Build.** Suite `shell`, build `true`: exit 0.

**Suites.** `bash tests/run.sh` (suite `shell`, run whole because the diff changes the code its criteria depend on): ends `all cases passed`, exit 0. A logging fake `agy` first on `PATH` over the ten suites that do not hide agy themselves (cmd-mode, devcontainer, readme, role, meta-skill, owner, sandbox, host-launch, issue-skill, meta): every one `all cases passed`, and the fake's log file was never created, so no call reached an `agy`. The reviewer repeated this over eleven further suites with the same result.

**Acceptance criteria**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | qc with no cue as before; `agy` dispatches no Claude reviewer and classifies agy findings at step 8; `agy & claude` runs both with labelled blocks | met | `skills/qc/SKILL.md` qc-17/qc-18, step 7, step 8 (`source: agy`), step 11 (`#### Review — Claude` / `#### Review — agy`); `tests/qc-skill.test.sh`, `tests/agy-cue.test.sh`, fixture `good-qc-two-reviewers`. Skill text, not executable (see F3) |
| 2 | A round whose only requested reviewer failed says it had no independent review and does not pass | met | qc-19; `dossier-check.sh` `route_of` returns `rerun`; `tests/qc-verdict.test.sh` `case_no_independent_review_is_not_clear`; fixtures `good-qc-no-independent-review`, `bad-verdict-rerun-unfounded`. Step 12 has no route for that verdict: F3 |
| 3 | plan, issue and triage show agy's findings at the gate and record them; the draft is unchanged unless asked | met | plan-12, issue-10, triage-11 and the three skill tests. Triage's duplicate check has no input for the titles: F5 |
| 4 | No input includes `implement.md` or another dossier file; a test fails if one does | met | `tests/review.test.sh` `run_refuses_dossier_files`, `manifest_refuses_dossier_files_like_run`, the header and size variants. Triage's quotes are dossier-derived text, not a dossier file: F4 |
| 5 | agy runs from a scratch directory outside the repository holding only the input, removed afterwards; `repoContext` adds a committed-tree export without `.codeo/` | met | `review.sh` `mktemp -d`, trap cleanup, `git archive HEAD` with strip and recheck; `tests/review.test.sh` scratch-removal cases (success, failure, SIGTERM) and the repoContext cases |
| 6 | Before every agy call the engineer is told which files and how many bytes | met | `review.sh manifest` plus the manifest step in all four skills; `run` repeats the list on stderr. An invalid setting exits 1, not 2: F1 |
| 7 | Each failure cause gives a distinct named message, each tested against the stub | met | exits 10 to 15, `tests/review.test.sh` `run_failure_messages_are_distinct` and the per-cause cases |
| 8 | "agy" said to a skill without a review point stops with one line | met | the Engine-cue paragraph in init, implement, close, cleanup, setup, meta, doctor; `tests/agy-cue.test.sh` |
| 9 | Settings documented in `docs/configuration.md`, the README key list and the config-key table; documentation tests pass | met | `lib/config-keys.tsv` (7 `review` rows), `docs/configuration.md` (5 `review.agy` rows), `tests/readme.test.sh` `known_keys`; the README lists keys through `docs/configuration.md` (its Configuration row), which the readme suite pins; suites pass |
| 10 | `doctor` reports agy and never fails because of it | met | `scripts/doctor.sh` `agy` row always `ok`; `tests/doctor.test.sh` |
| 11 | Tests never call a real `agy` | met | the logging-shim run above and the reviewer's eleven-suite run: no call |
| 12 | Every documentation surface reviewed; the record lists each page as updated or reviewed-and-unchanged | met | see Documentation below |
| 13 | No page, diagram or man-page line still describes the review as Claude-only or without an engine choice | met | `grep` over README, `docs/*.md`, `.devcontainer/README.md`, `codeo.1`: no such line. Two inaccurate lines remain (F10, F12) |

**Documentation.** Updated (14 files in the diff): `CONTRIBUTING.md`, `README.md`, `changelog.d/312.md`, `docs/configuration.md`, `docs/container-templates.md`, `docs/dossier.md`, `docs/extension-points.md`, `docs/first-workflow.md`, `docs/handoff.md`, `docs/quickstart.md`, `docs/review-engine.md` (new), `docs/setting-up.md`, `docs/skills-inventory.md`, `docs/skills.md`, `docs/troubleshooting.md`. Reviewed and unchanged: `docs/installing.md`, `docs/updating.md`, `docs/uninstalling.md`, `docs/home-checkout.md`, `docs/release-checklist.md`, `docs/dev-environment-sbx-evaluation.md`, `.devcontainer/codeo.1`, `hooks/hooks.json` (the list `implement.md` gives; none describes the review). `wiki-rules` has no overlay (exit 3), so the conventions are the existing pages'. The Mermaid diagrams in `docs/review-engine.md` were not rendered (no `mmdc` here) and are read by eye only. Pages say something untrue in five places: F1, F4, F10, F11, F12 below.

**Independent review** (Opus, given the criteria only). No Critical finding; assessment "Ready to merge? With fixes". It confirmed every testable criterion and raised five Important and nine Minor points, which are classified below. It declined to judge the `.codeo/` record, the real agy behaviour (fixtures only), macOS paths and the same-user TOCTOU.

**Findings**

- F1 — blocking, `/codeo:implement`'s: `scripts/review.sh:278-288`. `settings` runs inside `done < <(settings)`, so its `bad_setting` exit 2 is lost in the process substitution, `command` stays unset and `set -u` aborts. Reproduced here with `review.agy.timeout: 0`: `codeo: review.agy.timeout must be a positive integer`, then `review.sh: line 288: command: unbound variable`, `rc=1`. The header comment, `docs/review-engine.md` (Settings, exit table) and qc-19 all say exit 2. Root cause: the exit status of a process substitution is never read. Safe (agy is never called), but a documented exit code is false and the engineer sees a bash internal.
- F2 — blocking, `/codeo:implement`'s: `skills/qc/SKILL.md:245-247` and `skills/plan/SKILL.md` plan-12 say the criteria come "from the GitHub issue body, as `/codeo:init` stored it, never from `init.md`", but init stores them only in `init.md` (`skills/init/SKILL.md:430-445`) and no fetch command is named, so an agent either copies from the file the text forbids or invents a fetch. The Claude reviewer's template takes the criteria from `init.md`, so "the same input" (qc-17) is untrue when the issue body was edited after init. Fix: name the command (for example `gh api repos/<owner>/<name>/issues/<N> --jq .body`, keeping the acceptance-criteria section) in both skills, and say which source the Claude reviewer uses.
- F3 — blocking, `/codeo:implement`'s: the verdict `not clear — no independent review; re-run /codeo:qc` that qc-19 introduces has no route. Step 12 still says "State the verdict plainly, and exactly one of" three routes, the closing-block rule covers only those three, the Hand-off section says "exactly one of three routes", and step 8 requires every finding to be implement's or plan's while the `No independent review:` finding is neither. An agent at step 12 has no route, no closing-block goal and no owner for the finding it was told to write. Fix: add the fourth route (goal: a real review; first step `/codeo:qc`) to step 12, the closing block and the Hand-off, and exempt that finding from step 8's "whose it is".
- F4 — blocking, `/codeo:implement`'s: `skills/triage/SKILL.md` triage-11 has `items.md` carry a short quote of each finding or deviation, which is text from `qc.md` and `implement.md`, while `docs/review-engine.md:125` (privacy) says triage sends "never dossier prose" and `docs/skills.md` repeats it. No dossier file is sent (criterion 4 holds), but the privacy claim overstates. Fix: say that triage sends one-line titles and short quotes taken from the dossiers, and state the exact bound.
- F5 — blocking, `/codeo:implement`'s: `skills/triage/SKILL.md:298` says to write "`items.md`, and the titles of the open issues", but the command passes only `<items.md>`, and `lib/review/prompt-triage.txt` asks agy to check duplicates against those titles. An agent may write the titles to a second file never passed, so the duplicate check has no input. Fix: put the titles inside `items.md` (as `docs/review-engine.md` implies), or pass a second file and say so in the manifest step.
- F6 — non-blocking, `/codeo:implement`'s: `review.sh:121` lets the header match have leading whitespace, so a qc diff whose context line is ` # Issue #12 — qc` is refused with exit 15 (reproduced by the reviewer); any diff within three lines of a quoted header (this repository's `docs/dossier.md:180`) cannot use agy. A recorded ruling, documented in troubleshooting; for the `qc` point consider skipping lines that start with a diff marker.
- F7 — non-blocking, `/codeo:implement`'s: under `repoContext`, `strip_dossiers` drops files that quote a header (here `docs/dossier.md`) and the manifest does not say what was dropped; add a "removed N files" line.
- F8 — non-blocking, `/codeo:implement`'s: `strip_dossiers` runs `tr` and `grep` twice per file, so `manifest` and `run` are slow on a large repository.
- F9 — non-blocking, `/codeo:implement`'s: `review.sh:205` looks for `Authentication required` in all output of any failed run, so reviewed text that contains the phrase could make a failure read as "not signed in".
- F10 — non-blocking, `/codeo:implement`'s: `docs/review-engine.md` "The cue" omits `doctor` from the skills with no review point; `skills/doctor/SKILL.md` has the line.
- F11 — non-blocking, `/codeo:implement`'s: `docs/skills.md` plan and issue bullets were copied from one another; issue sends `draft.md` and `request.md`, not the criteria.
- F12 — non-blocking, `/codeo:implement`'s: `changelog.d/312.md` says `agy & claude` or `both` runs agy beside the Claude reviewer; that holds at qc only, and at plan, issue and triage those words mean the same as `agy`.
- F13 — non-blocking, recorded as a ruling already made (image build fails if the installer is unreachable; documented in `docs/container-templates.md`); the reviewer would prefer a warning. Not re-opened.
- F14 — non-blocking, `/codeo:implement`'s: `docs/review-engine.md` "The manifest" omits that `manifest` also exits 10 when agy is not installed.
- F15 — non-blocking, `/codeo:implement`'s: three wording slips to fix with F10 to F12: `docs/plans/2026-12-07-agy-second-reviewer-312.md:97` still has the pre-`manifest` usage line; the `triage-11` sentence says the engineer can answer "go on without agy" before the call, which overstates the no-pause case (`repoContext` off); `docs/review-engine.md` says "`run` waits for an explicit yes" where the skill waits.

No issue was filed from this pass.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-08

**Sync and scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0. `overlap.sh 312`: nothing, exit 0. `overlap.sh --outside 312` printed the same eight paths as round 1 (the deviations `implement.md` records; a first-round plan, not blocking by rule). `git diff origin/main...HEAD --stat`: 86 files changed, 3563 insertions, 39 deletions. `scope.sh origin/main HEAD`: `suite.shell=true`.

Graded base: 5d54a9f19f8c24411a21d3c5e0e275cc2c6531ff

**Build.** Suite `shell`, build `true`: exit 0.

**Suites.** `bash tests/run.sh` (suite `shell`, whole): ends `all cases passed`, exit 0, on `d862170`.

**Round 1 findings, rechecked on this tree.**
- F1 (blocking in round 1) — fixed by `0920e4b`: `review.sh manifest qc in.txt` with `review.agy.timeout` 0 prints `codeo: review.agy.timeout must be a positive integer` and exits 2.
- F2 (blocking in round 1) — fixed by `9354b10`: qc line 249 and plan-12 name `gh api repos/<owner>/<name>/issues/<N> --jq .body`.
- F3 (blocking in round 1) — fixed by `8a44836`: qc step 12 says "exactly one of four outcomes", the Hand-off "four routes"; `docs/skills.md` agrees.
- F4 (blocking in round 1) — fixed by `7c8cbef`: `grep -rn "never dossier prose" skills docs README.md` finds nothing.
- F5 (blocking in round 1) — fixed by `7c8cbef`: triage-11 writes a final `## Open issues` list inside `items.md`.
- F10, F11, F12, F14, F15 (non-blocking in round 1) — fixed by `7c8cbef`. F6 to F9 and F13 were left, as recorded.

**Acceptance criteria**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | qc with no cue as before; `agy` dispatches no Claude reviewer; `agy & claude` runs both with labelled blocks | met | qc-17, qc-18, step 7, step 8 (`source: agy`), step 11 blocks; `tests/qc-skill.test.sh`, `tests/agy-cue.test.sh`, fixture `good-qc-two-reviewers`. Skill text; F17 is about the outcome after a failure |
| 2 | A round whose only requested reviewer failed says it had no independent review and does not pass | met | qc-19, `dossier-check.sh` `rerun` route, `tests/qc-verdict.test.sh` `case_no_independent_review_is_not_clear`; the fourth outcome is now in step 12. F17: the wording does not say which choice it applies to |
| 3 | plan, issue and triage show agy's findings at the gate and record them; draft unchanged | met | plan-12, issue-10, triage-11 and their skill tests |
| 4 | No dossier file reaches agy; a test fails if one does | met | `tests/review.test.sh` `run_refuses_dossier_files`, `manifest_refuses_dossier_files_like_run` and the header cases |
| 5 | Scratch directory outside the repository, removed afterwards; `repoContext` adds an export without `.codeo/` | met | `review.sh` scratch and trap cleanup, `git archive HEAD` with strip and recheck; the reviewer probed 537 tracked files becoming 446 after the strip |
| 6 | Before every agy call the engineer is told which files and how many bytes | met | `review.sh manifest` and the manifest step in all four skills; `run` repeats the list on stderr |
| 7 | Each failure cause distinct, each tested against the stub | met | exits 10 to 15, `run_failure_messages_are_distinct`. F16: a relative `review.agy.command` is reported as exit 10 |
| 8 | "agy" said to a skill without a review point stops with one line | met | the Engine-cue paragraph in seven skills; `tests/agy-cue.test.sh` |
| 9 | Settings documented; documentation tests pass | met | `lib/config-keys.tsv`, `docs/configuration.md`, `tests/readme.test.sh`; the suite passes |
| 10 | `doctor` reports agy and never fails because of it | met | `scripts/doctor.sh` `agy` row always `ok`; `tests/doctor.test.sh` |
| 11 | Tests never call a real `agy` | met | the round 1 logging-fake run (ten suites, no call) and the reviewer's run over four suites; the suite passes |
| 12 | Every documentation surface reviewed; the record lists each page | met | round 1 lists them; the round 2 diff adds no page beyond `docs/review-engine.md`, `docs/skills.md`, `docs/handoff.md`, `docs/skills-inventory.md` and `changelog.d/312.md` |
| 13 | No page still describes the review as Claude-only | met | `grep` over README, `docs/*.md`, `.devcontainer/README.md`, `codeo.1`; the qc skill's frontmatter `description` lists three routes (F23) |

**Documentation.** Pages as in round 1; the Mermaid diagrams in `docs/review-engine.md` were still not rendered (no `mmdc`).

**Independent review** (Opus, given the criteria only). No Critical finding; assessment "Ready to merge? With fixes": three Important (F16, F17 and the image build, which is F13 again) and eight Minor, classified below.

**Findings**

- F16 — blocking, `/codeo:implement`'s: `scripts/review.sh:290-294` tests `-x "$command"` from the caller's directory, and line 353 runs it after `cd "$scratch"`, so a relative `review.agy.command` (`./bin/agy`) always fails. Reproduced here with the stub: `status` prints `installed=yes`, `run` prints the manifest and then `codeo: agy not run: not installed — the command could not be run (exit 127)`, exit 10. `docs/configuration.md` says the key takes "a name found on `PATH` or a path", and `doctor` reports `installed` for the same value. Root cause: the path is resolved against two different working directories. Fix: resolve a value containing `/` to an absolute path in `settings` (so `status`, `doctor`, `manifest` and `run` agree), or refuse a value that is neither absolute nor a bare name with exit 2; add a test.
- F17 — blocking, `/codeo:implement`'s: `skills/qc/SKILL.md` qc-19 and `docs/review-engine.md` (the failure section) leave two outcomes undefined. With `agy & claude`, *stop* is offered but no verdict, round or closing block is named for it; none of the four routes covers it. With `agy` alone, the sentence "A round whose only requested reviewer did not run has had no independent review: record the blocking finding …" is unconditional, so it can be read to apply after the engineer chose *switch to Claude* and Claude reviewed. Fix: say that the finding and the `not clear — no independent review` verdict apply only when the engineer chose *stop* (or the round ends with no reviewer having run), that *switch to Claude* and *go on with Claude's review alone* give an ordinary round with agy's block recorded `not run: <cause>`, and name what *stop* with `agy & claude` writes (the same finding and verdict, since no independent review ran if Claude's review is also declined); pin it in `tests/qc-skill.test.sh`.
- F18 — non-blocking, `/codeo:implement`'s: `docs/troubleshooting.md`, refused input, says a qc diff touching a dossier-shaped document "is refused"; the header match refuses only an unchanged context line (` # Issue #12 — init`), and added or removed lines (`+# Issue …`) never match. State that, or match the diff markers.
- F19 — non-blocking, `/codeo:implement`'s: `docs/review-engine.md` Privacy says triage sends "only one-line titles and short neutral quotes"; triage-11 and the receives table also send the open issues' titles, and `criteria.md` carries overlay rules from `.codeo/overlays/qc.md` and the plan draft comes from `.codeo/<N>/plan-draft.md`. These are disclosed in the table; Privacy and the hand-off wording should not read as if no `.codeo` content leaves the machine.
- F20 — non-blocking, `/codeo:implement`'s: `docs/skills.md`, the `/codeo:plan` bullet, says agy gets the criteria "(or the engineer's own words)"; plan-12 passes `draft.md` and `criteria.md` from the issue body only.
- F21 — non-blocking, `/codeo:implement`'s: with `repoContext` on, a failed export (an unborn HEAD, outside a repository, `review.sh:315`) prints raw `fatal:` or `tar:` lines and exits 2, which the skills read as a bad setting. Give it its own `codeo:` message.
- F22 — non-blocking, `/codeo:implement`'s: triage-11 says the skill reports "which files and how many bytes" before `review.sh manifest` has produced them, and repeats it two lines later; drop the first.
- F23 — non-blocking, `/codeo:implement`'s: the qc skill's frontmatter `description` names three routes; the re-run route is missing.
- F24 — non-blocking, `/codeo:implement`'s: the `doctor.sh` agy-block comment says status "runs unbounded" without `timeout`; it gets 127 from the missing `timeout` and reports `unknown`.
- F25 — non-blocking, `/codeo:implement`'s: a plain question about agy to a skill without a review point ("/codeo:doctor — is agy signed in?") gets the refusal line; those skills have no ask-when-ambiguous clause.
- F13 (round 1, non-blocking), raised again: the image build fails when the agy installer is unreachable, through the template. A recorded ruling, documented in `docs/container-templates.md`; not re-opened. F6 to F9 stand as in round 1.

No issue was filed from this pass.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-08

Reviewers: `agy & claude` (the engineer's words for this invocation). Both ran on the same criteria and the same diff; neither saw the other's output, and nothing is merged or de-duplicated between them.

**Sync and scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0. `overlap.sh 312`: nothing, exit 0. `overlap.sh --outside 312` printed the same eight paths as rounds 1 and 2 (deviations `implement.md` records; a first-round plan, not blocking by rule). `git diff origin/main...HEAD --stat`: 86 files changed, 3708 insertions, 40 deletions. `scope.sh origin/main HEAD`: `suite.shell=true`.

Graded base: 5d54a9f19f8c24411a21d3c5e0e275cc2c6531ff

**Build.** Suite `shell`, build `true`: exit 0.

**Suites.** `bash tests/run.sh` (suite `shell`, whole): ends `all cases passed`, exit 0, on `83ede35`.

**Round 2 findings, rechecked on this tree.**
- F16 (blocking in round 2) — fixed by `94f5853`: `review.sh settings` resolves a `review.agy.command` containing `/` to an absolute path once; both reviewers' probes with the stub and `./bin/agy` agree (`status` installed, `run` exits 0).
- F17 (blocking in round 2) — fixed by `8672f64` in part: *switch to Claude* and *go on with Claude's review alone* now give an ordinary round; the wording for *stop* with `agy & claude` still contradicts itself, which is F26 below.
- F18 to F24 (non-blocking in round 2) — fixed by `94f5853`, `8672f64` and `5f4dfa3`. F25, F6 to F9 and F13 stand as recorded.

**The agy call.** `review.sh manifest qc` listed `criteria.md` 2111 bytes, `diff.patch` 321381 bytes, `description.txt` 129 bytes, total 323621 bytes (`repoContext` false, so no repository copy). `criteria.md` was read from the GitHub issue body with `gh api repos/<owner>/<name>/issues/312 --jq .body` and holds the same 13 criteria as `init.md` (compared line by line); `diff.patch` excludes `.codeo`. `review.sh run qc …`: exit 0, a findings document of 6 findings, scratch directory removed. The engineer asked for agy in the invocation; the same manifest was printed to the session before the call.

**Acceptance criteria**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | qc with no cue as before; `agy` dispatches no Claude reviewer; `agy & claude` runs both with labelled blocks | met | qc-17, qc-18, step 7, step 11 blocks; `tests/qc-skill.test.sh`, `tests/agy-cue.test.sh`; this round ran both reviewers and records two labelled blocks. A no-cue round now also carries the new headings (F36) |
| 2 | A round whose only requested reviewer failed says it had no independent review and does not pass | met | qc-19, `dossier-check.sh` `rerun` route, `tests/qc-verdict.test.sh`. The rule for *stop* with `agy & claude` contradicts itself: F26 |
| 3 | plan, issue and triage show agy's findings at the gate and record them; draft unchanged | met | plan-12, issue-10, triage-11 and their skill tests |
| 4 | No dossier file reaches agy; a test fails if one does | met | `tests/review.test.sh` `run_refuses_dossier_files`, `manifest_refuses_dossier_files_like_run`, the header cases; this round's real call carried no dossier file |
| 5 | Scratch directory outside the repository, removed afterwards; `repoContext` adds an export without `.codeo/` | met | `review.sh` scratch and trap cleanup, `git archive HEAD` with strip and recheck. The export crashes on macOS (F30) and the scratch directory follows `TMPDIR` (F38) |
| 6 | Before every agy call the engineer is told which files and how many bytes | met | `review.sh manifest` before `run`; the skills do not say what a refusal leads to (F29) |
| 7 | Each failure cause distinct, each tested against the stub | met | exits 10 to 15, `run_failure_messages_are_distinct` |
| 8 | "agy" said to a skill without a review point stops with one line | met | the Engine-cue paragraph in seven skills; `tests/agy-cue.test.sh` |
| 9 | Settings documented; documentation tests pass | met | `lib/config-keys.tsv`, `docs/configuration.md`, `tests/readme.test.sh`; the suite passes. The `repoContext` row overclaims (F28) |
| 10 | `doctor` reports agy and never fails because of it | met | `scripts/doctor.sh` `agy` row always `ok`; `tests/doctor.test.sh` |
| 11 | Tests never call a real `agy` | met | the round 1 logging-fake run, both reviewers' runs, and the suite; this round's one real call came from this skill, not a test |
| 12 | Every documentation surface reviewed; the record lists each page | met | rounds 1 and 2 list them; `docs/first-workflow.md` has two stale lines (F37) and `docs/skills.md` omits one refusal bullet (F32) |
| 13 | No page still describes the review as Claude-only | met | `grep` over README, `docs/*.md`, `.devcontainer/README.md`, `codeo.1` |

**Documentation.** Pages as in rounds 1 and 2. The Mermaid diagrams in `docs/review-engine.md` were still not rendered (no `mmdc`).

#### Review — Claude

Opus, given the criteria only; one pass in three parts. No Critical finding; assessment "Ready to merge? With fixes" for the four Important findings, which are F26 to F29, plus eight Minor ones, F36 to F43. It ran six suites (all passed) and probed the helper with the stub; it declined to judge the troubleshooting-documented refusal of a diff context line, the template's build failure, a failing Claude reviewer under the default cue, and `curl | bash` supply chain.

#### Review — agy

agy (1.5.25, default model), given the criteria and the diff. Summary: "meets the acceptance criteria on Linux", one blocking portability bug and five non-blocking findings (F30 to F35). One of the six, F31, shows no failure (the suite passes), see below.

**Findings**

Blocking (all `/codeo:implement`'s):
- F26 — blocking, source: claude. `skills/qc/SKILL.md` qc-19 (lines 281-284), `docs/review-engine.md:121` and `docs/dossier.md`: *stop* "means no independent review ran, in both modes", and "the finding is recorded only when no reviewer reviewed". With `agy & claude` the Claude reviewer has normally already reviewed, so the first sentence makes the agent write "no reviewer ran", which is false, and the second forbids the finding; the agent improvises the verdict. Fix: say what *stop* writes in `agy & claude` mode without claiming no reviewer ran, and make the three places agree.
- F27 — blocking, source: claude. `docs/review-engine.md:131` says "The only `.codeo`-derived content that goes is the project's qc overlay rules … and the plan draft", but triage's `items.md` carries quotes from the dossiers (the section's first paragraph says so), the issue skill's `draft.md` is the intake draft, and `criteria.md` carries the `$INVARIANTS` file's text wherever it lives. A privacy statement understates what is sent. Fix: list every `.codeo`-derived source, or drop the "only".
- F28 — blocking, source: claude. `docs/configuration.md:98` ("Whether agy may read the repository around the files it reviews") and `lib/env.sh:69` ("true lets agy read the repository") contradict `docs/review-engine.md` Limits: agy runs as the same user, unconfined, and can read the repository either way; `repoContext` only decides whether codeo hands it, and sends Google, a copy of the committed tree. The same class of overclaim as the one an earlier round removed. Fix: reword both.
- F29 — blocking, source: claude. `skills/qc/SKILL.md` qc-18, `skills/plan/SKILL.md` plan-12 and `skills/issue/SKILL.md` issue-10 say to "wait for an explicit yes" (with `repoContext` true) and not what a "no" leads to; only triage says "if they object, skip agy". At qc with `agy` alone a "no" decides the verdict. Fix: treat a declined send like a failure (qc: the qc-19 choices with the cause "declined by the engineer"; plan and issue: *go on without agy*).
- F30 — blocking, source: agy. `scripts/review.sh:338`, `find "$scratch/repo" -type f -printf` with a `%s` format: `-printf` is GNU-only. On macOS `find` exits non-zero, so with `repoContext` true both `manifest` and `run` abort under `set -euo pipefail`, although the script carries macOS fallbacks elsewhere (a `realpath -m` fallback, optional `setsid` and `timeout`). BSD `wc` also pads the counts it prints. Checked here: line 338 holds the `-printf` call. Fix: count bytes portably (`wc -c` summed over the files, or `stat`) and strip the padding.

Non-blocking:
- F31 — non-blocking, source: agy, `/codeo:implement`'s: `tests/doctor.test.sh` calls `path_without` with one argument (line 306) while the sourced fixture's takes a destination first. The file defines its own one-argument `path_without` at line 1266 and the suite passes, so no failure is shown; the duplicate name is a trap. Rename the local one.
- F32 — non-blocking, source: agy: `docs/skills.md` has the refusal bullet under init, implement, close, cleanup, setup and meta, and not under doctor. Checked here.
- F33 — non-blocking, source: agy: `scripts/review.sh:61` reads each setting with `// empty`, so `"timeout": false` or `""` falls back to 600 and is not rejected with exit 2 (`repoContext` already avoids this). Checked here.
- F34 — non-blocking, source: agy: `tests/review.test.sh` runs `git init`, `add` and `commit` without the `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_NOSYSTEM` and `XDG_CONFIG_HOME` that `CONTRIBUTING.md:37` asks of a new test, so a host setting such as `commit.gpgsign` can change a result. Checked here: none of the three appears in the file.
- F35 — non-blocking, source: agy: `tests/fixtures/path-without.sh` loops with `for n in "$@"` and leaves `n` global, so it can overwrite a caller's `n`. Checked here.
- F36 — non-blocking, source: claude: step 11 records every round's review under `#### Review — Claude` with `source:` marks, so a no-cue round gains new headings, and `docs/dossier.md` calls this "the Claude block alone, as before", which no earlier round had. Who reviews, what is classified and the routes are unchanged, so criterion 1 holds; apply the labels only when agy was asked for, or drop "as before".
- F37 — non-blocking, source: claude: `docs/first-workflow.md:83` still says qc "asks nothing in the conversation" and line 86's Next line omits the re-run route.
- F38 — non-blocking, source: claude: `scripts/review.sh:311`, `mktemp -d` follows `TMPDIR`, so a `TMPDIR` inside the repository puts the scratch directory inside it.
- F39 — non-blocking, source: claude: agy inherits the session's whole environment (`scripts/review.sh:373`), including any `GH_TOKEN` or `ANTHROPIC_API_KEY`; Limits does not say so.
- F40 — non-blocking, source: claude: `scripts/review.sh:221` reads exit 3 as a timeout; only the stub produces it, and the fixtures README records no real agy exit 3.
- F41 — non-blocking, source: claude: `skills/triage/SKILL.md`'s Engine cue says the mechanics are in step 4; triage-11 is in step 3.
- F42 — non-blocking, source: claude: plan-12 sends "a copy of `plan-draft.md`" and does not say which draft goes when the output is a reference document.
- F43 — non-blocking, source: claude: the `repoContext` export runs `tr` and `grep` twice per file and is not under the agy timeout (F8 again).
- F13 and F25, F6 to F9 stand as recorded; not re-opened.

No issue was filed from this pass.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-08

Reviewers: `agy & claude` (the engineer's words for this invocation). Both ran on the same criteria and the same diff; neither saw the other's output, and nothing is merged or de-duplicated between them.

**Sync and scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0. `overlap.sh 312`: nothing, exit 0. `overlap.sh --outside 312` printed the same eight paths as earlier rounds (deviations `implement.md` records; a first-round plan, not blocking by rule). `git diff origin/main...HEAD --stat`: 86 files changed, 3944 insertions, 45 deletions. `scope.sh origin/main HEAD`: `suite.shell=true`.

Graded base: 5d54a9f19f8c24411a21d3c5e0e275cc2c6531ff

**Build.** Suite `shell`, build `true`: exit 0.

**Suites.** `bash tests/run.sh` (suite `shell`, whole): ends `all cases passed`, exit 0, on `b20a27b`.

**Round 3 findings, rechecked on this tree.**
- F26 to F30 (blocking in round 3) — fixed by `1790b6b`, `5790eee` and `2d263b8`; both reviewers re-read the *stop* rule, the privacy and `repoContext` wording, the declined-send wording and the portable count, and found them consistent.
- F31 to F39, F41 and F42 (non-blocking in round 3) — fixed by `aed69ac` to `72edb7e`. F40 and F43 stand as recorded.

**The agy call.** `review.sh manifest qc` listed `criteria.md` 2111 bytes, `diff.patch` 336112 bytes, `description.txt` 129 bytes, total 338352 bytes (`repoContext` false, so no repository copy). `criteria.md` was read from the GitHub issue body with `gh api repos/<owner>/<name>/issues/312 --jq .body` and holds the same 13 criteria as `init.md` (compared line by line); `diff.patch` excludes `.codeo`. The manifest was printed to the session before the call. `review.sh run qc …`: exit 0, a findings document of 6 findings, scratch directory removed.

**Acceptance criteria**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | qc with no cue as before; `agy` dispatches no Claude reviewer; `agy & claude` runs both with labelled blocks | met | qc-17, qc-18, step 7, step 11; `tests/qc-skill.test.sh`, `tests/agy-cue.test.sh`; this round ran both reviewers and records two labelled blocks |
| 2 | A round whose only requested reviewer failed says it had no independent review and does not pass | met | qc-19, `dossier-check.sh` `rerun` route, `tests/qc-verdict.test.sh`; both reviewers re-read the *stop* rule and found it consistent |
| 3 | plan, issue and triage show agy's findings at the gate and record them; draft unchanged | met | plan-12, issue-10, triage-11 and their skill tests |
| 4 | No dossier file reaches agy; a test fails if one does | met | `tests/review.test.sh` `run_refuses_dossier_files`, `manifest_refuses_dossier_files_like_run`, the header cases. The verification of the repository copy fails open when `find` errors (F45) |
| 5 | Scratch directory outside the repository, removed afterwards; `repoContext` adds an export without `.codeo/` | met | `review.sh` scratch and trap cleanup, `git archive HEAD` with strip, the `TMPDIR` refusal; the counts are portable. F45 concerns the strip's final check |
| 6 | Before every agy call the engineer is told which files and how many bytes | met | `review.sh manifest` before `run`, and `run` repeats the list on stderr; the retry path does not say to announce again (F57) |
| 7 | Each failure cause distinct, each tested against the stub | met | exits 10 to 15, `run_failure_messages_are_distinct`. A call longer than the Bash tool allows never reaches these exits (F44) |
| 8 | "agy" said to a skill without a review point stops with one line | met | the Engine-cue paragraph in seven skills; `tests/agy-cue.test.sh` |
| 9 | Settings documented; documentation tests pass | met | `lib/config-keys.tsv`, `docs/configuration.md` (types stated), `tests/readme.test.sh`; the suite passes |
| 10 | `doctor` reports agy and never fails because of it | met | `scripts/doctor.sh` `agy` row always `ok`; `tests/doctor.test.sh` |
| 11 | Tests never call a real `agy` | met | the round 1 logging-fake run, both reviewers' runs, and the suite; this round's one real call came from this skill, not a test |
| 12 | Every documentation surface reviewed; the record lists each page | met | rounds 1 to 3 list them; `.devcontainer/README.md` omits the new to-do (F54) and the `docs/skills.md` diagram omits the re-run route (F55) |
| 13 | No page still describes the review as Claude-only | met | `grep` over README, `docs/*.md`, `.devcontainer/README.md`, `codeo.1` |

**Documentation.** Pages as in earlier rounds. The Mermaid diagrams in `docs/review-engine.md` were still not rendered (no `mmdc`).

#### Review — Claude

Opus, given the criteria only; two passes (the helper, prompts, doctor and containers; then the skills, docs and tests). No Critical finding; assessment "Ready to merge? With fixes" for two Important findings (F44, and the image build, recorded again as F13) and twelve Minor ones. It ran five suites (all passed) and probed the helper with the stub; it declined to judge a committed `review.agy.command` run by doctor, a changed cue on resume, agy's own behaviour, the criteria difference by design, unvalidated `model` and `effort`, exit 137 counted as a timeout, and a bad config falling back to defaults.

#### Review — agy

agy (1.5.25, default model), given the criteria and the diff. Summary: the diff meets the criteria "with one blocking defect" (F45) and five non-blocking findings (F46 to F50).

**Findings**

Blocking (both `/codeo:implement`'s):
- F44 — blocking, source: claude. `skills/qc/SKILL.md:262`, `skills/plan/SKILL.md` plan-12, `skills/issue/SKILL.md` issue-10, `skills/triage/SKILL.md` triage-11: `review.agy.timeout` defaults to 600 s and the helper's own limit is that plus 30 s (`scripts/review.sh:41`, `:391`), 630 s, which is more than the Bash tool's maximum of 600 s and far more than its 120 s default. Checked here: no skill and no page says how to run `review.sh run` (a Bash timeout of at least `(timeout + 30) × 1000` ms, or the background), and the only "background" in `skills/qc/SKILL.md` is for the test suites. When the harness ends the command first, the agent never sees exit 10 to 15 or the `codeo: agy not run:` line that each skill's failure routing keys on, and improvises (retries, or records nothing). This pass hit it: the real call had to be run in the background. Fix: in each of the four skills, say to run `run` in the background (or with a Bash timeout of `(review.agy.timeout + 30) × 1000` ms, capped at what the tool allows) and wait for it to finish, and what to do when the tool itself times out first (treat it as `timed out` and offer the usual choices); document it in `docs/review-engine.md`.
- F45 — blocking, source: agy. `scripts/review.sh:198`, the last check of `strip_dossiers`: `[[ -z "$(find "$dir" \( -type l -o -name .codeo \) -print -quit)" ]] || refuse …`. `-quit` is a GNU find primary (BSD and macOS `find` reject it), and because `find` runs inside `$(…)` its exit status is discarded, so on macOS, or on any `find` error on Linux, the test reads an empty result and passes: the documented "refuses the run if anything was left" fails open, although the helper claims to fail closed here. The two earlier loops use `done < <(find …)` and swallow a `find` error the same way. Checked here: line 198 holds the call. Fix: run `find … -print` without `-quit`, refuse when `find` exits non-zero, and refuse when its output is non-empty; give the two loops the same treatment; add a test with a `find` shim that fails.

Non-blocking:
- F46 — non-blocking, source: agy, `/codeo:implement`'s: qc, plan, issue and triage end the manifest step with "Only on a yes run …", while the documentation says an explicit yes is needed only when `repoContext` is true (otherwise the skill tells the engineer what is sent and proceeds); read literally the sentence forces a pause with the default and, at qc with `agy & claude`, conflicts with running both in one turn. Triage also says "the gate proceeds" though it has no draft gate. Checked here: the sentence is at `skills/qc/SKILL.md:263`, plan:310, issue:176, triage:308. Say the wait applies only with `repoContext` true.
- F47 — non-blocking, source: agy: `docs/setting-up.md:179` quotes the start-script to-do inside single backticks while the text itself contains `agy` in backticks, which closes the code span early; use double backticks. Not found at that line number here (line 179 is not the quote); locate it by its text.
- F48 — non-blocking, source: agy: `guard_path` (`scripts/review.sh:150-160`) checks `.codeo` only on the resolved path, so a symlink placed inside `.codeo/` that points outside it passes, though the comment says "as passed or as resolved". Its content is then outside `.codeo`, so nothing dossier-shaped is sent; check the path as passed too, to match the contract.
- F49 — non-blocking, source: agy: several new test assertions compare raw `wc -l` or `wc -c` output (`tests/review-docs.test.sh:73`; `tests/review.test.sh:211-212, 586, 626, 695-696`) and would fail on BSD `wc`'s padded counts; strip the padding.
- F50 — non-blocking, source: agy: with a missing or malformed `.codeo/config.json`, or a non-object `.review.agy`, `settings` reports `review.agy.repoContext must be true or false` instead of the config failure, because `codeo_cfg` errors are swallowed (`scripts/review.sh:64, 97-98`).
- F51 — non-blocking, source: claude: triage-11 says to quote "the finding or deviation, a quote taken from the dossiers" and also "never paste implement.md prose"; deviations live in `implement.md`. Allow a one-line quote of a deviation entry and nothing beyond it.
- F52 — non-blocking, source: claude: the exit 15 row of the failure table in `docs/review-engine.md` offers "or *stop*" at every skill; only qc offers it, plan, issue and triage offer *go on without agy*.
- F53 — non-blocking, source: claude: `skills/qc/SKILL.md:516-520` says "A reviewer that did not run has its block read `not run: <cause>`", which with `agy` alone suggests a `#### Review — Claude` block with an invented cause; use `docs/dossier.md`'s "asked for and did not run".
- F54 — non-blocking, source: claude: `.devcontainer/README.md`, "What the start script does" (about line 535), omits the new agy sign-in to-do that `docs/container-templates.md` lists.
- F55 — non-blocking, source: claude: the `docs/skills.md` flow diagram (lines 11 to 14) lacks the qc re-run route.
- F56 — non-blocking, source: claude: the seven no-review-point skills say "if the engineer's words ask for agy" and do not name the four cue words that `docs/skills.md` names.
- F57 — non-blocking, source: claude: after "sign in now and retry" no skill says to announce what is sent again before the second call.
- F58 — non-blocking, source: claude: `docs/review-engine.md` scratch-directory section says the directory is removed "whether it … was signalled" and that the group is "killed together with every process it started"; neither holds for SIGKILL or for a descendant that calls `setsid` itself. Qualify both.
- F59 — non-blocking, source: claude: `scripts/review.sh:393`, `"${group[@]}"` and `"${bound[@]}"` raise "unbound variable" under `set -u` on bash 4.3, the documented minimum, when `setsid` or `timeout` is absent; use `${arr[@]+"${arr[@]}"}` as `doctor.sh` does.
- F13 (recorded ruling) — non-blocking, source: claude, raised again: the Dockerfile's `curl … | bash && agy --version` fails the image build when the installer is unreachable, for every adopting project, although agy is optional and doctor and the start script already handle its absence. This is the third round in which a reviewer has raised it; it stays a recorded ruling, documented in `docs/container-templates.md`, and is put to the engineer in the report that follows this round.
- F6, F8 and F9 stand as before (the header check refusing a diff context line, the slow export, the signed-out phrase matched in all output); F25 and F40, F43 as recorded.

No issue was filed from this pass.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-08 — Round 1: build ok; shell suite `all cases passed`; 13 of 13 criteria met on the evidence above; independent review (Opus) found no Critical, five Important (F1 to F5 blocking), nine Minor; verdict back to implement · cost: codeo 1.1.0 · 9m · opus-5-5 484k in + 7.8M cached / 33k out · sonnet-5-5 120k in + 1.1M cached / 8k out
- 2026-12-08 — Round 2: build ok; shell suite `all cases passed`; round 1 findings F1 to F5 fixed and rechecked; 13 of 13 criteria met; independent review (Opus) found no Critical and two blocking Important (F16 relative command, F17 undefined qc-19 outcomes); verdict back to implement · cost: codeo 1.1.0 · 8m · opus-5-5 317k in + 4.2M cached / 34k out · sonnet-5-5 29k in + 795k cached / 6k out
- 2026-12-08 — Round 3 (agy & claude): build ok; shell suite `all cases passed`; F16 and F17 rechecked; agy ran once (323621 bytes, exit 0, 6 findings) beside the Opus reviewer (4 Important, 8 Minor); 13 of 13 criteria met; five blocking findings (F26 to F30); verdict back to implement · cost: codeo 1.1.0 · 11m · opus-5-5 411k in + 5.5M cached / 38k out · sonnet-5-5 268k in + 1.9M cached / 17k out
- 2026-12-08 — Round 4 (agy & claude): build ok; shell suite `all cases passed`; F26 to F30 rechecked; agy ran once (338352 bytes, exit 0, 6 findings) beside the Opus reviewer (2 Important, 12 Minor); 13 of 13 criteria met; two blocking findings (F44, F45); verdict back to implement · cost: codeo 1.1.0 · 9m · opus-5-5 487k in + 6.7M cached / 35k out · sonnet-5-5 36k in + 2.5M cached / 10k out
