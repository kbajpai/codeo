# Issue #312 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/312 |
| Branch | `feat/312-add-agy-antigravity-cli-opt` |
| Updated | 2026-12-08 |

## Where this stands

Round 1 is written and the verdict is back to `/codeo:implement`: five blocking findings (F1 to F5), all in the code or skill text the plan called for, none in the plan. Nothing is open as a question. Next step: `/codeo:implement`.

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

## Log

- 2026-12-08 — Round 1: build ok; shell suite `all cases passed`; 13 of 13 criteria met on the evidence above; independent review (Opus) found no Critical, five Important (F1 to F5 blocking), nine Minor; verdict back to implement · cost: codeo 1.1.0 · 9m · opus-5-5 484k in + 7.8M cached / 33k out · sonnet-5-5 120k in + 1.1M cached / 8k out
