# Issue #322 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/322 |
| Branch | `docs/322-add-user-facing-github-wiki` |
| Updated | 2026-12-10 |

## Where this stands

Round 1 graded: the suite passes, but four blocking findings (F1-F4) go back to `/codeo:implement`. Nothing is open.

## Questions

### Q1 — #326 now lists five files this branch also changes: how do they go together?

**Why it matters:** `overlap.sh 322` printed:

```
326	tests/fixtures/agy/README.md
326	tests/fixtures/agy/pages-sample.json
326	tests/fixtures/agy/pages-spike.txt
326	tests/fixtures/agy/stub-agy.sh
326	tests/review.test.sh
```

#326 is `feat/326-widen-agy-beyond-review-context` (assignee kbajpai; it has changed only its plan, `scripts/spec-tests.sh` and `tests/spec-tests.test.sh` so far). Its footprint lists `tests/fixtures/agy/**` and `tests/review.test.sh`. Plan Q12 already covered `tests/fixtures/agy/**` as a glob, so the first four are the same overlap named file by file. `tests/review.test.sh` is new: this branch changes one line there, the usage line, which gains the `wiki` point. Here is what this branch does to each file:
- `tests/fixtures/agy/README.md`: adds 2 lines, one row per new fixture.
- `pages-sample.json` and `pages-spike.txt`: new files.
- `stub-agy.sh`: adds the `pages` and `pages-write` modes (15 lines, one replaced).
- `tests/review.test.sh`: one line changed.

**Options:**

- **Proceed and coordinate (recommended).** The fixture changes are new files and added lines, and the `review.test.sh` change is one line. Whichever of #322 and #326 merges second resolves at most that one line.
- **Sequence after #326.** Wait for #326 to merge, then merge main into this branch and re-run QC. #326 has only started, so this could take a long time.
- **Re-scope.** Drop the usage-line change from `tests/review.test.sh`. Not recommended: the test pins the usage text `review.sh` prints, and that text now names `wiki`.

**Answer:**
Proceed and coordinate (engineer, 2026-12-10). Whichever of #322 and #326 merges second resolves at most the one `tests/review.test.sh` line; the fixture changes are new files and added lines.

## Notes

- `scope.sh origin/main HEAD`: `suite.shell=true`.

## Outcome

### Round 1 — 2026-12-10

Graded base: 2ca53bae2055414029b67160e95d8fd3aadd1336

Sync: `sync-main: the branch already contains origin/main` (no `Behind:` line). Overlap with #326 (five files) answered at Q1: proceed and coordinate.

**Commands run, with output**
- `scope.sh origin/main HEAD` → `suite.shell=true` (the diff touches unclassified paths, so the suite runs).
- Build: suite `shell` build is `true` → exit 0.
- Test: `bash tests/run.sh` (suite `shell`) → `all cases passed`, `exit=0`.
- `overlap.sh --outside 322` → three paths outside the footprint: `docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh` (F7).
- Overlay points `qc invariants-extra` and `qc wiki-rules` → exit 3 (none); no `$INVARIANTS`, no environment, no `wiki` module.
- Reproduced for F3: `wiki.sh stage <dir> <clone> --fresh` writes no `current-*.md`; `review.sh manifest wiki <stage>/source-*.md <stage>/current-*.md <stage>/pages.md` then prints `codeo: not a readable file: <stage>/current-*.md`.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| After a merge that changes `docs/`, `/codeo:close` offers to refresh the wiki and shows the diff | `skills/close/SKILL.md` step 13a (offer, then `/codeo:wiki` steps incl. diff); `tests/close-skill.test.sh`; `wiki.sh touched` tests. See F1: the step's path to the wiki skill is project-relative | met in codeo itself; not met in a consumer project until F1 is fixed |
| With a yes the pages are pushed; with a no nothing is pushed | `tests/wiki.test.sh` `publish_commits_and_pushes_when_confirmed`, `publish_without_confirmed_pushes_nothing`, `declining_leaves_the_wiki_untouched`; `skills/wiki/SKILL.md` step 8 | met |
| A merge that touches no `docs/` file does not trigger the step | `tests/wiki.test.sh` `touched_when_a_docs_page_is_in_the_list`, `touched_ignores_plans_dossiers_and_other_paths` (F6: a configured plans directory other than `docs/plans/` is not excluded) | met |
| The wiki has user-facing pages (Home, a quickstart, skills, troubleshooting) and a `_Sidebar` | this repository's overlay lists Home, Getting-started, Skills, Troubleshooting, Configuration, `_Sidebar`; `wiki.sh check` requires only Home and `_Sidebar` (F5); the pages themselves do not exist until the first real run | not yet checkable — pages are generated at the engineer's first `/codeo:wiki` run |
| agy runs against a scratch copy and cannot modify the repo or the wiki clone; a test proves it with a stubbed agy | `tests/review-wiki.test.sh` (`pages-write` stub mode; repository and clone untouched); `repo_context_true_never_exports_the_repository_for_wiki`. Plan mode and the scratch directory are layers the CLI offers, as `docs/review-engine.md` says; F8 notes the clone's `.git` is outside what the diff shows | met |
| With agy not installed, signed out or timed out, `/codeo:close` still completes and prints one `codeo:` line | `skills/close/SKILL.md` rule close-19; `tests/close-skill.test.sh`; `tests/review-wiki.test.sh` exit cases 10-15 | met |
| With no `.wiki.git` yet, the step says what to do and `/codeo:doctor` reports it | `tests/wiki.test.sh` `clone_of_a_missing_wiki_says_so`; `tests/doctor.test.sh` wiki cases; `docs/troubleshooting.md` `**wiki.**` | met |
| No published page states something `docs/` or the code contradicts | needs a real generated run and the engineer's review (plan Task 10) | not yet checkable — nothing is generated or published yet |
| `bash tests/run.sh` passes | `all cases passed`, exit 0, this round | met |

**Documentation check.** Every changed behaviour has a page: `docs/wiki.md`, `docs/skills.md` (`## wiki`, close 13a), `docs/review-engine.md`, `docs/configuration.md`, `docs/extension-points.md`, `docs/handoff.md`, `docs/home-checkout.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, `README.md`. Pages that say something untrue are findings F9-F12.

**Independent review** (opus, `QC review:`): no Critical; seven Important, nine Minor; assessment "With fixes". Every finding below was checked against the code where it could be.

**Findings**

- **F1 — blocking, `/codeo:implement`'s.** `skills/close/SKILL.md:557` says "read `skills/wiki/SKILL.md`", a path relative to the project. Every other cross-file reference uses `${CLAUDE_PLUGIN_ROOT}/…`. In any project but codeo the file does not exist, so step 13a cannot follow the wiki steps after a yes. Fix: `${CLAUDE_PLUGIN_ROOT}/skills/wiki/SKILL.md` and pin it in `tests/close-skill.test.sh`.
- **F2 — blocking, `/codeo:implement`'s.** `skills/wiki/SKILL.md:45-46` tells the skill to make `<scratch>` with `mktemp -d` "and in it a `clone` and a `stage` directory", while steps 1, 2 and 9 make each with its own `mktemp -d`. `wiki.sh clean` (scripts/wiki.sh:429-432) refuses a directory whose parent is not exactly `$TMPDIR`, so following the preamble prints two `codeo: refusing to remove` lines on every run, success included. Fix: make `<clone>` and `<stage>` siblings from `mktemp -d` in the preamble, and pin it in `tests/wiki-skill.test.sh`.
- **F3 — blocking, `/codeo:implement`'s.** Step 3 of the skill runs the manifest over `<stage>/current-*.md`; with `--fresh`, or a wiki with no `*.md` pages, that glob matches nothing and `review.sh manifest` exits with `not a readable file` (reproduced above), so the documented `--fresh` path fails at the offer. `generate` avoids it with a `-f` test (scripts/wiki.sh:208). Fix: a `wiki.sh manifest <stage>` verb that builds the same file list as `generate`, called by the skill, with a test of `stage --fresh` followed by that call.
- **F4 — blocking, `/codeo:implement`'s.** `wiki.sh publish` exits 1 both for `wiki: no change` (line 409-410) and for `codeo: cannot commit to the wiki clone (is user.name and user.email set?)` (line 405-406); the skill's step 8 maps publish exit 1 to "there was nothing to push". A container without a git identity is told nothing changed when the commit failed. `diff` shares the overload (exit 1 for no change, and for an unexpected `set -e` failure). Fix: give "no change" its own exit code in `diff` and `publish`, update the skill and docs, and add a test with no identity.
- **F5 — non-blocking, `/codeo:implement`'s.** `wiki.sh check` requires only `Home` and `_Sidebar` (scripts/wiki.sh:259-260). An answer that omits a listed page (Skills, Troubleshooting) passes, and `diff` then deletes the existing page from the wiki; only the engineer noticing a deletion in the diff prevents it. Fix: refuse an answer lacking any page in the page list.
- **F6 — non-blocking, `/codeo:implement`'s.** `wiki.sh touched` excludes the literal `<docs>/plans/` (scripts/wiki.sh:282), not the configured `plansDir`; a project with `plansDir: docs/design` gets the offer on almost every close.
- **F7 — non-blocking, `/codeo:plan`'s.** The change touches three files outside the footprint, `docs/home-checkout.md` (lists the home-only skills), `tests/inventory.test.sh` (its skill list) and `tests/review.test.sh` (the usage line); each was needed, and a first-round plan makes this non-blocking.
- **F8 — non-blocking, `/codeo:implement`'s.** The wiki clone exists in `$TMPDIR` while agy runs (step 1 precedes step 4) and `current-*.md` are pages anyone with wiki access may have edited. A write to the clone's `.git/config` (`remote.origin.pushurl`) or `.git/hooks/*` does not show in the diff the engineer approves, and `require_clone` checks only `remote.origin.url`. Hardening: refuse a clone with a local `remote.origin.pushurl`, a `core.hooksPath`, or hooks other than `*.sample`, or re-clone after `generate`.
- **F9 — non-blocking, `/codeo:implement`'s (documentation untrue).** `docs/wiki.md` "The review gate" says `publish` mirrors the pages into the clone; `diff` does the mirroring and `publish` commits and pushes.
- **F10 — non-blocking, `/codeo:implement`'s (documentation untrue).** `docs/wiki.md` "Settings" says every git call is cut off after 60 seconds; that holds only where `timeout` exists.
- **F11 — non-blocking, `/codeo:implement`'s (documentation untrue).** `docs/extension-points.md` `wiki/pages` says names use letters, digits, `-` and `_`; `check`'s pattern also accepts `.`.
- **F12 — non-blocking, `/codeo:implement`'s (documentation untrue).** `docs/review-engine.md`'s status line counts "the four skills that call" the engine; `wiki.sh` (from `/codeo:wiki` and close 13a) is now a fifth caller.
- **Minor, non-blocking, `/codeo:implement`'s.** A nested `skills/a/b/SKILL.md` crashes `stage` with a raw `cp` error instead of a `codeo:` line (scripts/wiki.sh:154,173-178); a missing `iconv` is reported as "not valid UTF-8" (line 235); `generate` prints the manifest twice (lines 212-213); a folded `description: >` is read as `>` (lines 94-100); `clean`'s message says "made by mktemp -d" but accepts any direct child of `$TMPDIR`.

Reviewer questions set aside ("Declined to judge"): generated page accuracy (criterion 8, awaits the real run), diagram rendering and prose style, wiki subdirectories and other markup extensions, staged-name collisions, escape sequences in the diff, the `containers.manifest` body hash and `ls-remote` authorization reads. None changes the verdict.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-10 — stopped at step 2: overlap with #326 raised as Q1 · cost: codeo 1.1.0 · 1m · opus-5-5 191k in + 1.1M cached / 3k out
- 2026-12-10 — round 1: four blocking findings, back to implement · cost: codeo 1.1.0 · 9m · opus-5-5 301k in + 3.3M cached / 26k out · sonnet-5-5 220k in + 3.5M cached / 7k out
