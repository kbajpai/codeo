# Issue #261 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/261 |
| Branch | `docs/261-make-readme-short-landing-page` |
| Updated | 2026-12-02 |

## Where this stands

Round 3 is written and the verdict is clear. F1, F2 and F8 are fixed and verified. The non-blocking findings F3-F7 and F9-F12 are recorded for `/codeo:triage`. Nothing is open for the engineer.

## Questions

None.

## Outcome

### Round 1 — 2026-12-02

Graded base: 3e451395ce59c30d20e7c98c7c4b0f4f1211d7cc

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` and exited 0, so there is no `Behind:` line. `overlap.sh 261` printed nothing and exited 0. `overlap.sh --outside 261` printed nothing and exited 0, so the branch stayed inside its footprint.

**Scope.** `scope.sh origin/main HEAD` printed `scope: suite shell needed for unclassified paths:` (`.codeo/261/*`, `CONTRIBUTING.md`, `README.md`, `changelog.d/261.md`) and `suite.shell=true`. It printed no `deploy=` line, and no environment is configured, so step 9 does not apply.

**Diff.** `git diff origin/main...HEAD --stat` shows 29 files, 1595 insertions and 856 deletions. They are Markdown, tests and `changelog.d/261.md`.

**Build.** Suite `shell`, build `true`: exit 0.

**Suite.** `bash tests/run.sh` exited 0 and printed `all cases passed`. `bash tests/run.sh links` printed `all cases passed`. `wc -l README.md` printed 76.

**Completeness check.** I compared every non-blank line of the old README (794 lines, from `origin/main`) against `docs/*.md`, `README.md`, `.devcontainer/README.md` and `CONTRIBUTING.md`, ignoring link targets. 32 lines had no verbatim match. They are the old contents list (lines 7-18), the intro paragraph (3), the "Quick start for the host command" heading and paragraph (30, 32), the "More documentation" list (777-790), the Updating paragraphs (681, 696, 700) and the long `/codeo:doctor` sentence (770). Each has equivalent text on `docs/updating.md`, `docs/skills.md` or the README. The Updating transcript and the `codeo update` paragraph are on `docs/updating.md`.

**Mermaid.** The README diagram uses quoted node labels, `<br/>` inside quotes and a stadium shape. The `docs/first-workflow.md` diagram is byte-identical to the diagram on `origin/main`'s README. The GitHub markdown API (`gh api markdown`) turned both pages' blocks into `highlight-source-mermaid` blocks. That is a syntax-class check only: no renderer runs here, so the render itself is for the engineer to confirm on GitHub.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| The README is under about 200 lines | met | `wc -l README.md` printed 76 |
| Every link and anchor the repo and its docs use still resolves, checked by a link check | met | `tests/links.test.sh`; `bash tests/run.sh links` printed `all cases passed`. Its blind spots are in F6 |
| The diagram renders on GitHub | not yet checkable — syntax accepted by the markdown API; the render itself needs GitHub | the two Mermaid blocks above |
| The moved sections are complete under `docs/` | met | the line-by-line comparison above; the 32 unmatched lines have equivalent text |

#### Documentation check

The plan named eleven pages, and the diff touches all of them. F1 is a page that now says something untrue. No page speaks of the issue or says "now" or "no longer" about it. The `tests/readme.test.sh` match for `#26x` is a transcript note, not issue talk.

#### Independent review

The reviewer was `QC review: issue #261 README landing page`, on opus, handed the acceptance criteria and the diff only. Its assessment: With fixes. It found nothing Critical and two Important items, F1 and F2 below. Its minor items are F3-F7. I verified F1, F2 and F3 against the files myself.

#### Findings

- **F1 — blocking — `/codeo:implement`'s.** `docs/release-checklist.md:76` says the `marketplace add` example is in `docs/installing.md`. The example is at `docs/troubleshooting.md:183` (`claude plugin marketplace add kbajpai/codeo@v1.0.14`). On `origin/main` the same step named the README, where all of it lived. The plan's Task 8 repointed this checklist but followed the README's old contents rather than the new ones. Someone cutting a release who follows the line leaves that version stale. Related, not yet named by the checklist: the plugin-pin examples at `docs/troubleshooting.md:108` and `:114`, and the wizard transcript's `plugin pin v1.0.14` and `this plugin is 1.0.14` at `docs/setting-up.md:124` and `:128`. The fix is to name every page that carries the latest version.
- **F2 — blocking — `/codeo:implement`'s.** `tests/readme.test.sh:96-99` lists the pages the `commands` and `paths` checks cover. On `origin/main` the list was `README.md`, `docs/updating.md`, `docs/home-checkout.md`, `docs/container-templates.md` and `docs/quickstart.md`, and README.md held Troubleshooting, Installing, Your first workflow and Uninstalling. Now the list adds only `docs/configuration.md` and `docs/setting-up.md`. `docs/troubleshooting.md`, `docs/first-workflow.md`, `docs/installing.md` and `docs/uninstalling.md` are no longer checked. The reviewer ran the same logic on those four pages and they pass today, so this is lost protection and not a live bug. It breaks the plan's rule that tests are repointed, not weakened. The fix is to add the four pages to the list.
- **F3 — non-blocking — `/codeo:implement`'s.** `docs/setting-up.md:115` says `The 25-line output of a codeo-init.sh run`. The block under it is 22 lines (118-139).
- **F4 — non-blocking — `/codeo:implement`'s.** `docs/installing.md:124-125` labels the `.claude/settings.json` block "What it prints", but the text before it says it is the file's content, which you can write by hand.
- **F5 — non-blocking — `/codeo:implement`'s.** `docs/first-workflow.md` lines 51 and 94 say "see Troubleshooting" in plain text. They were same-document references in the old README and now point at another page with no link.
- **F6 — non-blocking — `/codeo:implement`'s.** `tests/links.test.sh` does not check reference-style links or HTML `<a href>`; the repo has neither today. A heading that holds a link or inline HTML gets a wrong slug, and `<angle>` targets and upper-case anchors fail falsely. `old_readme_slugs` covers only the old `##` slugs, so external deep links to old `###` slugs (`#options`, `#running-on-the-host`) now land at the top of the README. The repo uses none of them. `changelog.d/261.md` says the test checks every link and anchor, which overstates it a little.
- **F7 — non-blocking — `/codeo:implement`'s.** `docs/setting-up.md` skips a heading level: its three steps are `###` directly under the H1, while their siblings are `##`. `docs/first-workflow.md:13` links to its own page. A link such as `installing.md#installing` resolves to the H1, not the `## Installing` section.

The reviewer also noted that `README.md:25` says every step owns one file under `.codeo/<N>/`, though `issue`'s dossier lives under `.codeo/intake/<N>/` until `init` adopts it. The old README's line 322 says the same, so it is moved text and not a finding. The `docs/skills.md` paragraph that mentions itself (lines 176 and 179) is moved text for the same reason.

No issue was filed for this pass.

**Verdict: back to `/codeo:implement`.**

What must change: fix F1 (name where each latest-version example now lives in `docs/release-checklist.md`) and F2 (add the four moved pages to the `pages` list in `tests/readme.test.sh`, and show the checks still pass). F3-F7 are non-blocking: fix F3 and F4 while you are there, and leave F5-F7 to `/codeo:triage` if you prefer.

### Round 2 — 2026-12-02

This round grades `8891927`, round 2 of `/codeo:implement`, which fixes F1-F4.

`sync-main.sh --abort-on-conflict` printed `sync-main: conflict: docs/release-checklist.md` and exited 2. The merge was aborted, and `git status --short` prints nothing. `origin/main` gained `67e429a feat: add a release script that bumps the versions and plugin.ref and publishes SHA256SUMS (#265) (#274)`, which rewrites `docs/release-checklist.md` (138 lines changed). The pass stops here, by rule, so this round has no `Graded base:` line. `tools/release.sh` and `tests/release.test.sh` from #265 do not mention `README.md`, so the plan's retargeting of them has nothing to do.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| The README is under about 200 lines | not yet checkable — pass stopped at step 2 | — |
| Every link and anchor the repo and its docs use still resolves, checked by a link check | not yet checkable — pass stopped at step 2 | — |
| The diagram renders on GitHub | not yet checkable — pass stopped at step 2 | — |
| The moved sections are complete under `docs/` | not yet checkable — pass stopped at step 2 | — |

#### Findings

- **F8 — blocking — `/codeo:implement`'s.** The branch conflicts with `origin/main` in `docs/release-checklist.md`. Merge `origin/main` (no rebase), and keep #265's rewrite of the checklist. Where it still names the README for a version example or the `--version` example, apply this branch's retargeting to the new pages, including F1's fix (`docs/installing.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/updating.md`). Then re-run the suite. #265 also changed `tests/install.test.sh`, which this branch edits too; it merged cleanly, but it should be re-checked.
- F1 (blocking in round 1) — addressed by 8891927, not yet graded, because the pass stopped before grading.
- F2 (blocking in round 1) — addressed by 8891927, not yet graded, for the same reason.
- F3-F7 — non-blocking, as in round 1.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-02

Graded base: 67e429a7da40c2e552a09f9083c1d43de2cbbaec

This round grades `bbfb9ea`, which merges `origin/main` (#265, `67e429a`) into the branch. `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` and exited 0, so there is no `Behind:` line. `overlap.sh 261` and `overlap.sh --outside 261` printed nothing and exited 0.

**Scope.** `scope.sh origin/main HEAD` printed `scope: suite shell needed for unclassified paths:` (`.codeo/261/*`, `CONTRIBUTING.md`, `README.md`, `changelog.d/261.md`) and `suite.shell=true`. No `deploy=` line, and no environment is configured, so step 9 does not apply. `git diff origin/main...HEAD --stat`: 30 files changed, 1721 insertions, 855 deletions.

**Build.** Suite `shell`, build `true`: exit 0.

**Suite.** `bash tests/run.sh` exited 0 and printed `all cases passed`. `bash tests/run.sh links` printed `all cases passed`. `wc -l < README.md` printed 76.

**Completeness.** My line-by-line comparison of the old README against `docs/` again printed `missing: 32`, the same 32 lines as round 1 (contents list, intro, the host-command quick-start blurb, the "More documentation" list, the three Updating paragraphs and the long `/codeo:doctor` sentence), each with equivalent text elsewhere. The reviewer ran its own comparison and counted five non-matching lines in the moved sections, all covered by equivalent text. All 44 Configuration rows, 26 Troubleshooting entries and the six walkthrough steps are present.

**Mermaid.** The `docs/first-workflow.md` diagram is byte-identical to the old README's. The README diagram uses the same constructs. The GitHub markdown API turned both pages' blocks into `highlight-source-mermaid` blocks in round 1. No renderer runs here, so the render itself is for the engineer to confirm on GitHub.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| The README is under about 200 lines | met | `wc -l < README.md` printed 76 |
| Every link and anchor the repo and its docs use still resolves, checked by a link check | met | `tests/links.test.sh`; `bash tests/run.sh links` printed `all cases passed`, and every old `##` slug is an `<a id>` shim or a real heading |
| The diagram renders on GitHub | not yet checkable — the Mermaid syntax was accepted by the markdown API and matches constructs that already render; the render itself needs GitHub | the two Mermaid blocks above |
| The moved sections are complete under `docs/` | met | the line-by-line comparison above, and the reviewer's count of every table row and entry |

#### Documentation check

The plan named eleven pages and the diff touches all of them. `docs/release-checklist.md` now carries #265's step 6, and its README mention names the four pages that hold example versions; the reviewer counted versions on each (`docs/installing.md` 15, `docs/setting-up.md` 2, `docs/troubleshooting.md` 4, `docs/updating.md` 24) and found none in the README. The `<summary>` labels match their blocks. No page speaks of the issue.

#### Independent review

The reviewer was `QC review: issue #261 round 3`, on opus, handed the acceptance criteria and the diff only. Its assessment: With fixes, all minor. No Critical or Important finding.

#### Findings

- F1 (blocking in round 1) — fixed by 8891927; then superseded: #265's step 6 replaced the version list, and `bbfb9ea` repointed the one README mention that remained. Verified by the reviewer's version counts above.
- F2 (blocking in round 1) — fixed by 8891927: `tests/readme.test.sh` `pages` now includes `docs/installing.md`, `docs/uninstalling.md`, `docs/first-workflow.md` and `docs/troubleshooting.md`; `bash tests/run.sh` exited 0.
- F8 (blocking in round 2) — fixed by `bbfb9ea`: `origin/main` merged, `docs/release-checklist.md` resolved; this round's sync printed `the branch already contains origin/main`.
- F3 (non-blocking in round 1) — fixed by 8891927 (22-line summary). F4 — fixed by 8891927 (summary relabelled).
- F5-F7 — non-blocking, still open from round 1: two plain-text "see Troubleshooting" references in `docs/first-workflow.md`; the `tests/links.test.sh` blind spots; the skipped heading level in `docs/setting-up.md`.
- **F9 — non-blocking — `/codeo:implement`'s.** `tests/install.test.sh:1703-1705` (`t_readme_names_the_restore_command`): the absence check for `install.sh --scope project there` still covers only `README.md` and `docs/updating.md`. The Installing and Uninstalling prose it once covered now lives in `docs/installing.md` and `docs/uninstalling.md`. Neither page holds the string, so this is lost regression coverage, not a defect. The plan's rule widens absence checks and never narrows them, and this one was left as it was.
- **F10 — non-blocking — `/codeo:implement`'s.** `changelog.d/261.md:5` says the old README section anchors still resolve. Only the `##` slugs do; old `###` anchors such as `#options` and `#running-on-the-host` no longer resolve. Nothing in the repo links to them.
- **F11 — non-blocking — owned by #265's fragment.** `changelog.d/265.md:7` (merged from `main`) says the README carries example versions, which this change makes untrue. It ships in the same release notes.
- **F12 — non-blocking — `/codeo:implement`'s.** `docs/skills.md:20` calls itself another page ("[`docs/skills.md`](skills.md) describes each one"); and `README.md#start-here` lands on the Documentation table, not the Start here steps, which are on `docs/first-workflow.md`. Both resolve and read true.

No issue was filed for this pass. The non-blocking findings are for `/codeo:triage`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-02 — round 1: build and suite pass, 3 of 4 criteria settled, 2 blocking findings, back to implement · cost: codeo 1.0.14 · 32m · opus-5-5 268k in + 6.3M cached / 31k out · sonnet-5-5 101k in + 152k cached / 1k out
- 2026-12-02 — round 2: sync conflict in docs/release-checklist.md after #265 merged, back to implement · cost: codeo 1.0.14 · 3m · opus-5-5 151k in + 547k cached / 3k out
- 2026-12-02 — round 3: build and suite pass, 3 of 4 criteria met, render needs GitHub, no blocking finding, clear · cost: codeo 1.0.14 · 11m · opus-5-5 318k in + 3.2M cached / 19k out · sonnet-5-5 23k in + 408k cached / 4k out
