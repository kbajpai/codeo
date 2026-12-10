# Issue #322 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/322 |
| Branch | `docs/322-add-user-facing-github-wiki` |
| Updated | 2026-12-10 |

## Where this stands

Round 8 graded: the build and the whole suite pass and L1-L7 hold, but the fingerprint does not watch the hooks git actually runs or the global ignore file, and the fresh clone runs a global hook (M1, M2), so the round goes back to `/codeo:implement`.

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

### Q2 — The criterion says agy "cannot modify the repo or the wiki clone": agy is not confined, so which way does it go?

**Why it matters:** round 4's review (opus) found that the criterion is not met as written, and three rounds have circled it. agy runs as the engineer's own user, `cd`'d into a scratch directory; nothing stops it writing the repository, the first wiki clone, the staged page list `pages.md`, `~/.gitconfig` or the plugin's own scripts. What the code now guarantees is narrower: `diff` and `publish` run on a fresh clone made after agy returns, with the clone's integrity checked against the remote, so a commit, ref, config or hook planted in the first clone or the repository is not pushed. The docs say so (docs/wiki.md "What agy receives": "A change agy makes to the repository's working tree is not prevented"), and the test `generate_cannot_plant_what_the_fresh_clone_would_push` has its stub commit into a separate scratch repository to show that. The acceptance criterion and its test ("proves it with a stubbed agy") were written for a stronger claim than that. Which claim the project wants decides whether `/codeo:implement` builds a sandbox or the criterion is reworded, and QC cannot choose that.

**Options:**

- **Detect and refuse (recommended).** Fingerprint what agy could reach before and after `generate` — the repository's `HEAD`, refs, `status --porcelain` and stash, `~/.gitconfig` and the XDG git config, the plugin root, the staged `pages.md` — and on any change print one `codeo:` line and stop without publishing. agy still can write; the step then fails closed, the test gives the stub the repository's absolute path and asserts the step stops, and the criterion's wording becomes "any change agy makes outside its scratch copy is detected and stops the step". Cheap, portable, no new dependency.
- **Confine agy.** Run agy under `bwrap` or `firejail` on Linux and `sandbox-exec` on macOS, or as another user or a container, with only the scratch directory writable, and prove with the stub that a write to an absolute path fails. This meets the criterion literally. It adds a platform-specific dependency, and the agy CLI may need network, `$HOME` auth files and caches that the sandbox must allow.
- **Amend the criterion.** Change the issue's wording to what the code guarantees: what is pushed comes only from the fresh clone and the pages the engineer saw, and agy is not confined. Nothing is built; the issue text changes and the engineer owns that.

**Answer:**

Detect and refuse (engineer, 2026-12-10). Before and after `generate`, fingerprint what agy could reach — the repository's `HEAD`, refs, `status --porcelain` and stash, the global and XDG git config, the plugin root and the staged `pages.md` — and on any change print one `codeo:` line and stop without publishing. The criterion is judged as: any change agy makes outside its scratch copy is detected and stops the step.

### Q3 — `/codeo:close` runs in an issue checkout, `/codeo:wiki` is home-only: where may the close-time refresh run?

**Why it matters:** acceptance criterion 1 says that after a merge that changes `docs/`, `/codeo:close` offers to refresh the wiki and shows the diff. Step 13a of `skills/close/SKILL.md` offers the refresh and, on a yes, follows the wiki skill's workflow preamble and steps 1-9. The preamble's first act is the wiki role guard, `bash .devcontainer/scripts/role.sh --check wiki`, and `role.sh` lists `wiki` as a home-only skill (plan Task 7: "`wiki` is a home-only skill"). `/codeo:close` runs in an `issue:<N>` checkout, where this repository's own guard answers (run in this checkout in this pass):

```
$ bash .devcontainer/scripts/role.sh --check wiki; echo $?
/codeo:wiki runs in a home checkout (the host clone named codeo-home, or the home container), but this checkout's role is issue:322 (issue #322).
1
$ bash .devcontainer/scripts/role.sh --check close; echo $?
0
```

So in this project the engineer is asked "Refresh the wiki?", says yes, and is refused every time; the refresh can only ever be run by hand with `/codeo:wiki` in the home checkout. `close-19` keeps the close going (one `codeo:` line), so nothing breaks, but criterion 1 is not met for the project this issue is about, and the overlay's refusal text says "nothing in this session lifts it", which a reader can take as ending the whole close. The plan describes both halves ("`/codeo:wiki` runs the whole thing on demand in the home checkout; `/codeo:close` offers it after step 13") and never says how the close-time half passes the guard. The home-only rule has a reason the diff does not show (the home checkout is where the engineer's wiki credentials and the agy sign-in live), so QC cannot say whether the close step may run in an issue container.

**Options:**

- **Close skips the wiki role guard (recommended if issue containers can reach agy and push to the wiki).** Step 13a says "the workflow preamble except its role check, and steps 1-9" (the close's own guard has already passed); `/codeo:wiki` run by hand keeps the guard. `/codeo:implement` changes the one sentence in `skills/close/SKILL.md`, the tests in `tests/close-skill.test.sh`, and the docs that describe the role. Criterion 1 is then met as written.
- **Make the close-time step an offer to run `/codeo:wiki` at home.** Step 13a, when the role is not home, prints one line naming `/codeo:wiki` in the home checkout and stops; no diff is shown at close time. This needs criterion 1 reworded ("offers to refresh the wiki" without "shows the diff") and the issue text is the engineer's, or the plan reopened: a send-back to `/codeo:plan`.
- **Allow the wiki skill in issue checkouts generally.** `role.sh` stops treating `wiki` as home-only (a managed file: restamp and `man-embed`). Widest change; it also lets `/codeo:wiki` run mid-workflow.

**Answer:**

Close skips the wiki role guard (engineer, 2026-12-10). Step 13a follows the wiki skill's workflow preamble except its role check, and steps 1-9; `/codeo:wiki` run by hand keeps the home-only guard.


## Notes

- `scope.sh origin/main HEAD`: `suite.shell=true`.

- Round 4 pass so far (no verdict yet, Q2 open): Graded base `2ca53bae2055414029b67160e95d8fd3aadd1336`; the branch already contains `origin/main`. `scope.sh origin/main HEAD` → `suite.shell=true`. Build: suite `shell` build is `true` → exit 0. Test: `bash tests/run.sh` → `all cases passed`, `exit=0`. `overlap.sh 322` → none new; `overlap.sh --outside 322` → `docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh` (F7, the plan's to record). Overlay points `qc invariants-extra`, `qc wiki-rules` → exit 3 (none).
- Independent review (opus, `QC review:`) findings, to be classified in the round once Q2 is answered: I1 (Critical in the reviewer's grading, Q2) the criterion "agy cannot modify the repo or the wiki clone" is not met as written (scripts/review.sh ~503, docs/wiki.md:66, tests/wiki.test.sh:1121-1134). I2 (Important, `/codeo:implement`'s, blocking in this pass's reading): `publish` (scripts/wiki.sh:600-621) commits whatever top-level `*.md` is in the fresh clone when the yes arrives, so page text changed between the diff and the publish — by a process that outlived agy, or any other — is pushed unseen, while docs/wiki.md:66,74 claim only the pages in the diff are pushed; `commit` and `push` also run the engineer's global `core.hooksPath` hooks and honour global `url.*.pushInsteadOf`. Fix named by the reviewer: `diff` prints the tree id (`git write-tree` after `add -A`), `publish --tree <id>` refuses a mismatch with exit 2, commit with `--no-verify -c core.hooksPath=/dev/null`, push with `--no-verify`, and the skill and docs updated. I3 (Important): the docs say the stub is given the repository's absolute path, but it is given a separate scratch repository, so `project-head-unchanged` on `$repo` cannot fail, and `tests/review-wiki.test.sh:88-116` only tries relative paths; correct the sentence and replace the vacuous assertion (with Q2's detection test, if that option is chosen). Minor, non-blocking: I4 a global `clone.defaultRemoteName` makes every clone refused (`git clone --origin origin`); I5 `stage` drops docs and skill files with non-ASCII names silently because `git ls-tree` runs without `-z` (scripts/wiki.sh:167-179); I6 `touched` exit 1 means both "not touched" and a config failure (scripts/wiki.sh:343,346; use exit 2); I7 a global `color.ui=always` puts ANSI escapes into the diff and `--out` (add `--no-color`); I8 a push that the remote accepted but `timeout` killed is undone and reported as refused (compare `ls-remote` with the local commit first); I9 "published N page(s)" counts every top-level page, not the changed ones; I10 docs/review-engine.md says only the wiki point removes `CODEO_*` though review.sh strips them for every point; I11 docs/skills.md and the skill say the step never touches the repository though `stage` runs `git fetch origin <base>`; I12 an existing `Home.textile` or `Home.mediawiki` is left beside a new `Home.md`.

- Round 6 pass so far (no verdict yet, Q3 open): Graded base `2ca53bae2055414029b67160e95d8fd3aadd1336`; the branch already contains `origin/main`. `scope.sh origin/main HEAD` → `suite.shell=true`. Build: suite `shell` build is `true` → exit 0. Test: `bash tests/run.sh` → `all cases passed`, `exit=0`. `overlap.sh 322` → none new; `overlap.sh --outside 322` → `docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`, `tests/skills.test.sh` (round 1 recorded the first three; `tests/skills.test.sh` is new, the exact-form `sha256sum` allowance of J3; plan round 1 only, non-blocking, the plan's to record). Overlay points `qc invariants-extra`, `qc wiki-rules` → exit 3 (none).
- Independent review (opus, `QC review:`) of round 6, to be classified in the round once Q3 is answered. J1-J11 all confirmed fixed with tests that fail without them; the push-URL rule is anchored (lookalike hosts and userinfo tricks refused). Findings: K1 (Critical in the reviewer's grading, Q3) the wiki role guard refuses in every issue checkout (`skills/close/SKILL.md:557`, `skills/wiki/SKILL.md` role check, `.codeo/overlays/wiki.md` role-guard, `.devcontainer/scripts/role.sh`); reproduced here. K2 (Important, blocking in this pass's reading, `/codeo:implement`'s) `fingerprint-check` passes a baseline it cannot read: `--baseline-text "nonsense"` and the real lines with spaces for tabs both exit 0 (reproduced here, scripts/wiki.sh ~880-908: a line without a tab has an empty value and the same empty lookup, keys missing from the baseline are never checked), and the skill has Claude retype 15 lines of 64 hex characters into `--baseline-text`, so a tab turned into spaces switches the detection off silently; fix: refuse (exit 2) a baseline unless every known key appears once with a 64-hex value and accept any whitespace as the separator, or print one combined digest to copy; test a space-separated and a truncated baseline. Minor, non-blocking: K3 a push the remote took whose follow-up `ls-remote` also failed is undone and reported as refused (scripts/wiki.sh ~754-765; say the outcome is unknown); K4 `docs/A B.md` and `docs/A-B.md` stage to the same `source-docs-A-B.md` with no `left out:` line (scripts/wiki.sh ~247); K5 the skill's `sha256sum` has no `shasum -a 256` fallback for stock macOS; K6 (unverified) a "don't ask again" permission prompt writes `.claude/settings.local.json` in the project before the check and could read as agy's change; K7 small gaps: the `diff` header says it writes nothing outside the clone though `clone_tree` makes a temporary index, `require_clone` with `wiki.publish` false prints an empty URL, the retry advice appears twice on a publish exit 2.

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

### Round 2 — 2026-12-10

Graded base: 2ca53bae2055414029b67160e95d8fd3aadd1336

Sync: `sync-main: the branch already contains origin/main` (no `Behind:` line). Round 1's findings F1-F12 were re-checked by this pass.

**Commands run, with output**
- `scope.sh origin/main HEAD` → `suite.shell=true`.
- Build: suite `shell` build is `true` → exit 0.
- Test: `bash tests/run.sh` (suite `shell`) → `all cases passed`, `exit=0`.
- `overlap.sh 322` → no new overlap; `overlap.sh --outside 322` → `docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh` (F7, round 1; the footprint is the plan's to correct).
- Overlay points `qc invariants-extra`, `qc wiki-rules` → exit 3 (none).

**Round 1 findings** F1 (blocking in round 1) — fixed by 37c970b; F2 (blocking in round 1) — fixed by 37c970b; F3 (blocking in round 1) — fixed by 37c970b; F4 (blocking in round 1) — fixed by 37c970b. F5, F6, F8-F12 and the minors are fixed by 37c970b; the independent review confirmed them. F7 is unchanged and stays with `/codeo:plan`.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| After a merge that changes `docs/`, `/codeo:close` offers to refresh the wiki and shows the diff | `skills/close/SKILL.md` step 13a (reads `${CLAUDE_PLUGIN_ROOT}/skills/wiki/SKILL.md`), `tests/close-skill.test.sh`, `tests/wiki.test.sh` `touched_*` | met |
| With a yes the pages are pushed; with a no nothing is pushed | `tests/wiki.test.sh` `publish_commits_and_pushes_when_confirmed`, `publish_without_confirmed_pushes_nothing`, `declining_leaves_the_wiki_untouched` | met (but see G1: a commit planted in the clone is pushed too) |
| A merge that touches no `docs/` file does not trigger the step | `tests/wiki.test.sh` `touched_when_a_docs_page_is_in_the_list`, `touched_ignores_plans_dossiers_and_other_paths`, the plansDir cases | met |
| The wiki has user-facing pages (Home, a quickstart, skills, troubleshooting) and a `_Sidebar` | `.codeo/overlays/wiki.md` lists Home, Getting-started, Skills, Troubleshooting, Configuration, `_Sidebar`; `wiki.sh check` now requires every listed page; the pages exist only after the engineer's first real run | not yet checkable — nothing is generated or published yet |
| agy runs against a scratch copy and cannot modify the repo or the wiki clone; a test proves it with a stubbed agy | `tests/review-wiki.test.sh:83-108` probes fixed relative paths (`../wiki-clone/Home.md`) that do not match the real layout (the clone is a `mktemp -d` sibling of agy's scratch directory); nothing checks that the clone's `HEAD` is unchanged before a push (G1, G2) | not met |
| With agy not installed, signed out or timed out, `/codeo:close` still completes with one `codeo:` line | close-19, `tests/close-skill.test.sh`, `tests/review-wiki.test.sh` exits 10-15 | met |
| With no `.wiki.git` yet, the step says what to do and `/codeo:doctor` reports it | `tests/wiki.test.sh` `clone_of_a_missing_wiki_says_so`; `tests/doctor.test.sh` wiki cases; `docs/troubleshooting.md` `**wiki.**` | met |
| No published page states something `docs/` or the code contradicts | needs a real generated run and the engineer's review | not yet checkable — nothing is generated or published yet |
| `bash tests/run.sh` passes | `all cases passed`, exit 0, this round | met |

**Documentation check.** The pages the round 1 fixes touched agree with the code (exit 3 for no change, `wiki.sh manifest`, the clone checks, the plansDir exclusion). Statements that say more than the code enforces are G5, G6, G9 and G10.

**Independent review** (opus, `QC review:`): no Critical; two Important, eleven Minor; assessment "With fixes". Checked against the code where possible: `require_clone` (scripts/wiki.sh:373-404) compares only the origin URL and three config entries, and `unpushed`/`publish` push `HEAD` without comparing it to the commit the clone was made at (confirmed by reading both).

**Findings**

- **G1 — blocking, `/codeo:implement`'s.** The wiki clone exists on disk while agy runs (skill step 1 clones before step 4 generates), agy is not confined, and `require_clone` is a deny-list of three things. A commit planted in the clone never shows in the diff (`diff` compares against `HEAD`), and `publish` pushes `HEAD` (scripts/wiki.sh:391-403, 429-437, 458-470), so pages the engineer never saw can be pushed. `url.<x>.pushInsteadOf` and an `include.path` holding a `pushurl` also pass the check. `docs/wiki.md` presents the check as covering this. Fix: the simplest sound way is to record the commit the clone was made at (or re-clone after `generate`) and require, at `diff` and `publish`, that `HEAD` equals it (plus only the commit `publish` makes), and to read the config through `git config --local --includes --list` as an allow-list. A re-clone after `generate` (the skill clones again before step 6) also removes the clone from agy's reach.
- **G2 — blocking, `/codeo:implement`'s.** The containment test `tests/review-wiki.test.sh:83-108` passes without testing the criterion: the misbehaving stub writes to fixed relative names that are not where the clone sits in real use (`../tmp.XXXX`), so it shows only that codeo hands agy no paths. Fix: with G1, a test in which a stub plants a commit, or writes, in a sibling `tmp.*` clone during `generate`, and `diff` and `publish` then refuse; also a direct test that a planted commit makes both refuse.
- **G3 — non-blocking, `/codeo:implement`'s.** `clone` maps every `ls-remote` failure to exit 20 ("save a first page in GitHub's wiki editor"), including network, auth and timeouts (scripts/wiki.sh:360-363; `status` at 512-513 has the same effect); only git's `Repository not found` means no wiki repository yet.
- **G4 — non-blocking, `/codeo:implement`'s.** `git archive … | tar` in `stage` (line 171) and `git add -A` in `publish` (line 458) run bare under `set -e`, so a failure exits with git's own status and raw stderr instead of one `codeo:` line (skill rule wiki-04).
- **G5 — non-blocking, `/codeo:implement`'s (documentation untrue).** "A refused push is retried with *publish* again" (docs/wiki.md "The review gate", skill step 8, Tips) does not hold for a non-fast-forward: the wiki moved, every retry fails the same way, and only a fresh `/codeo:wiki` helps.
- **G6 — non-blocking, `/codeo:implement`'s (documentation untrue).** docs/wiki.md "What agy receives" says agy writes nothing, in the same paragraph that says agy is not confined.
- **G7 — non-blocking, `/codeo:implement`'s.** `stage` accepts a page list of 8 names without `_Sidebar` (scripts/wiki.sh:204-208), but `check` then requires those 8 plus `_Sidebar`, 9, above the cap of 8.
- **G8 — non-blocking, `/codeo:implement`'s.** `touched` with an empty-string `plansDir` skips every file, so the offer never appears (scripts/wiki.sh:319; the guard should be `[[ -z "$plans" || "$f" != "$plans"/* ]]`).
- **G9 — non-blocking, `/codeo:implement`'s.** `check` refuses control characters in names and links but only NUL in content; ESC and CR sequences could hide text when the diff is shown in a terminal.
- **G10 — non-blocking, `/codeo:implement`'s (documentation gap).** `current-*.md` are the wiki's own pages, which anyone with wiki access may have edited, and the prompt says "keep what they say" — a prompt-injection path that also goes to Google; docs/wiki.md should say so and name `--fresh` as the way to avoid it.
- **G11 — non-blocking, `/codeo:implement`'s (documentation untrue).** `changelog.d/322.md` says the trigger excludes `plans/`; the code excludes the configured plans directory. Its verb list omits `manifest`.
- **G12 — non-blocking, `/codeo:implement`'s.** `tests/wiki.test.sh:533` `diff_with_nothing_changed_exits_one` asserts exit 3.
- **G13 — non-blocking, `/codeo:implement`'s.** Steps 0 and 1 of `skills/wiki/SKILL.md` say "stop" without naming step 9, although the scratch directories exist from the preamble; they should say "go to step 9".

Reviewer questions set aside ("Declined to judge"): the default page list has no Skills page (the overlay supplies it for codeo), the truth of generated pages (needs the real run), the `role.sh` manifest hash, `stage`'s `git fetch` writing remote-tracking refs, changes to README or skills alone not triggering step 13a, older `jq`, the 3000-file cap on `pulls/files`, issue numbers in `changelog.d`, and fsmonitor or filter drivers in the clone (agy already runs as the user). None changes the verdict.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-10

Graded base: 2ca53bae2055414029b67160e95d8fd3aadd1336

Sync: `sync-main: the branch already contains origin/main` (no `Behind:` line). Round 2's findings G1-G13 were re-checked by this pass.

**Commands run, with output**
- `scope.sh origin/main HEAD` → `suite.shell=true`.
- Build: suite `shell` build is `true` → exit 0.
- Test: `bash tests/run.sh` (suite `shell`) → `all cases passed`, `exit=0`.
- `overlap.sh 322` → no new overlap; `overlap.sh --outside 322` → `docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh` (F7, round 1; recorded, the footprint is the plan's to correct).
- Overlay points `qc invariants-extra`, `qc wiki-rules` → exit 3 (none).
- Reproduction of H1 in a scratch repository: with `refs/replace/<HEAD>` pointing at a commit whose `Home.md` holds different text, and the page edited to match, `git diff HEAD --stat` printed only the one new page (`N.md | 1 +`); the edited `Home.md` was absent from the diff.

**Round 2 findings** G1 (blocking in round 2) — fixed by 6356699, c658fbd, d9344dd for a planted commit, a moved branch, a planted config key, non-page files and renames (but see H1: a replace ref still defeats the diff); G2 (blocking in round 2) — the planting test now exists (`tests/wiki.test.sh` `generate_cannot_plant_what_diff_and_publish_would_push`) but the criterion it serves is still open (see H3). G3-G13 fixed by 6356699.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| After a merge that changes `docs/`, `/codeo:close` offers to refresh the wiki and shows the diff | `skills/close/SKILL.md` step 13a, `tests/close-skill.test.sh`, `tests/wiki.test.sh` `touched_*` | met |
| With a yes the pages are pushed; with a no nothing is pushed | `tests/wiki.test.sh` `publish_commits_and_pushes_when_confirmed`, `publish_without_confirmed_pushes_nothing`, `declining_leaves_the_wiki_untouched`; but H1 shows pushed content can differ from the diff shown | not met — H1 |
| A merge that touches no `docs/` file does not trigger the step | `tests/wiki.test.sh` `touched_*` cases | met |
| The wiki has user-facing pages (Home, a quickstart, skills, troubleshooting) and a `_Sidebar` | `.codeo/overlays/wiki.md` lists the six pages; `wiki.sh check` requires them | not yet checkable — nothing is generated yet |
| agy runs against a scratch copy and cannot modify the repo or the wiki clone; a test proves it with a stubbed agy | the scratch copy holds (`tests/review-wiki.test.sh`); the clone is modifiable by agy and only detected afterwards (the `pages-plant` stub commits into it), detection has the H1 hole, agy's environment names the repo path (`CODEO_PROJECT_ROOT`, lib/env.sh:81) and no test hands the stub that path | not met — H1, H3 |
| With agy not installed, signed out or timed out, `/codeo:close` still completes with one `codeo:` line | close-19, `tests/close-skill.test.sh`, `tests/review-wiki.test.sh` exits 10-15 (H12: step 4 and step 9 may print the line twice) | met |
| With no `.wiki.git` yet, the step says what to do and `/codeo:doctor` reports it | `tests/wiki.test.sh` `clone_of_a_missing_wiki_says_so`, `clone_names_any_other_ls_remote_failure`; `tests/doctor.test.sh` | met |
| No published page states something `docs/` or the code contradicts | needs a real generated run and the engineer's review | not yet checkable — nothing is generated or published yet |
| `bash tests/run.sh` passes | `all cases passed`, exit 0, this round | met |

**Documentation check.** The round 2 documentation findings are fixed except as follows: `docs/troubleshooting.md:380` still says any failing `git ls-remote` reads as "no wiki repository yet", which the code no longer does (H4); `docs/wiki.md:72` claims a planted commit is caught, which H1 contradicts for a replace ref; `docs/extension-points.md` (wiki/pages) does not say `Home` is required or that `_Sidebar` is required, not merely allowed (H6).

**Independent review** (opus, `QC review:`): no Critical; four Important, eight Minor; assessment "With fixes". Checked here: H1 reproduced as above; the reviewer's claims about `require_clone` (no `refs/replace` check) and `clone` (no `--template=`, scripts/wiki.sh:386) match the code read in this pass.

**Findings**

- **H1 — blocking, `/codeo:implement`'s.** `require_clone` never looks at `refs/replace/*` (scripts/wiki.sh:441-499), so a replace ref planted in the clone makes `git diff HEAD` compare against a replacement tree while `HEAD` still equals the remote's head; `publish`'s `add -A`, commit and push then put content on the wiki that the diff never showed (reproduced above). Content the engineer did not see in the approved diff is what the issue forbids. Cause: the design detects planted state in a clone agy could reach instead of using a clone agy never could. Fix: make `diff` and `publish` use a clone made after `generate` returns (so nothing agy could reach is pushed), and as defence in depth run every git call on a clone with `--no-replace-objects` (`GIT_NO_REPLACE_OBJECTS=1`) and refuse refs other than `refs/heads/<branch>` and `refs/remotes/origin/*`, `.git/info/grafts` and `.git/objects/info/alternates`.
- **H2 — non-blocking, `/codeo:implement`'s.** `clone` (scripts/wiki.sh:386) copies the engineer's `init.templateDir` hooks (git-secrets, Talisman, pre-commit setups) into `.git/hooks`, and `require_clone` then refuses with "it has a git hook", so the normal path fails for those users after agy has run. Fix: `git clone --template= …` so a hook found later was planted.
- **H3 — blocking, `/codeo:implement`'s.** The criterion "agy cannot modify the repo or the wiki clone" is not met as written and its test is weak: agy is unconfined, `CODEO_PROJECT_ROOT` and `CODEO_STATE_DIR` name the repo's absolute path in agy's environment, and `containment_agy_is_handed_neither_the_repo_nor_the_wiki_clone` (`tests/review-wiki.test.sh:88-116`) proves only that a stub did not guess relative paths. Fix: strip `CODEO_*` from agy's environment in `review.sh run`, make `diff`/`publish` use the post-`generate` clone (H1) so a modified earlier clone is never pushed, and add a test that gives the stub the repo's and the old clone's absolute paths and asserts the repo is unchanged and nothing planted reaches the remote. The docs' wording is "cannot change what is pushed"; make the criterion's evidence match that and say plainly that agy is not confined.
- **H4 — non-blocking, `/codeo:implement`'s (documentation untrue).** `docs/troubleshooting.md:380` says any failing `git ls-remote` reads as "no wiki repository yet"; only "Repository not found" does. `docs/wiki.md:82` says an authorization failure exits 1, but GitHub answers "Repository not found" for a private wiki the credentials cannot see, so that case reads as no repository (exit 20, `missing`); say so in both places.
- **H5 — non-blocking, `/codeo:implement`'s.** A first publish of six to eight pages can exceed what the Bash tool shows inline and `skills/wiki/SKILL.md` step 7 does not say what to do when the diff is truncated. Have `diff` write the full diff to a file under the scratch directory and have the skill show all of it before asking.
- **H6 — non-blocking, `/codeo:implement`'s.** `check` requires `Home` (scripts/wiki.sh:305) but `stage` accepts a page list without it, so the run burns an agy call and is then refused; `docs/extension-points.md` does not say `Home` is required and calls `_Sidebar` "always allowed" when it is required. Refuse such a list in `stage`, or document the rule.
- **H7 — non-blocking, `/codeo:implement`'s.** The link check scans `[[…]]` inside code (scripts/wiki.sh:286, 304), so a page showing a bash conditional is refused as a broken link. Strip fenced and inline code first.
- **H8 — non-blocking, `/codeo:implement`'s.** `check` refuses Cc control characters but not bidirectional controls (U+202A-202E, U+2066-2069, Cf), which reorder text in a terminal diff, the case `docs/wiki.md:70` gives for the rule.
- **H9 — non-blocking, `/codeo:implement`'s.** `touched` runs under `|| rc=$?` (scripts/wiki.sh:615), which disables `set -e`; if `codeo_docs_dir` or `codeo_plans_dir` fails, the empty value sends it to project-root mode and any `.md` change offers a refresh. Check both substitutions explicitly.
- **H10 — non-blocking, `/codeo:implement`'s.** The config allow-list (scripts/wiki.sh:470-476) refuses `core.symlinks`, `extensions.*` (a reftable default) and a non-`origin` `clone.defaultRemoteName`, all normal clone products on some setups; if the post-`generate` clone of H1 replaces this check these are moot, otherwise add the keys.
- **H11 — non-blocking, `/codeo:implement`'s.** A commit that fails for `commit.gpgsign` is reported as "is user.name and user.email set?" (scripts/wiki.sh:547); name git's own line.
- **H12 — non-blocking, `/codeo:implement`'s.** `skills/wiki/SKILL.md` step 4 prints the agy failure line and step 9 reports "the failure's `codeo:` line" again, so close step 13a can print two lines where the criterion asks for one.
- **F7 (round 1), non-blocking:** three files outside the footprint (`docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`), still the plan's to record.

Deferred minors carried from round 3 implement, not re-raised: CRLF in page content is refused rather than normalised; an empty remote's generic message; the empty-`plansDir` test does not discriminate.

Reviewer questions set aside ("Declined to judge"): the truth of generated pages (needs the real run), the home-only role of `/codeo:wiki`, deletion of hand-written top-level pages on refresh (documented mirror behaviour), the ASCII page-name restriction, the 8-page and 200 KB limits, sending developer docs and current wiki pages to Google (covered by the manifest and the yes), and the mechanical inventory, fixture and manifest hashes.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-10

Graded base: 2ca53bae2055414029b67160e95d8fd3aadd1336

Sync: `sync-main: the branch already contains origin/main` (no `Behind:` line). The pass ran on `1f7ac3c`; it stopped at step 10 on Q2 and resumed once Q2 was answered, with no commit since but this dossier's. Round 3's findings H1-H12 were re-checked by this pass.

**Commands run, with output**
- `scope.sh origin/main HEAD` → `suite.shell=true`.
- Build: suite `shell` build is `true` → exit 0.
- Test: `bash tests/run.sh` (suite `shell`) → `all cases passed`, `exit=0`.
- `overlap.sh 322` → no new overlap; `overlap.sh --outside 322` → `docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh` (F7, round 1; the plan's to record).
- Overlay points `qc invariants-extra`, `qc wiki-rules` → exit 3 (none).
- Q2 answered: detect and refuse.

**Round 3 findings** H1 (blocking in round 3) — fixed by 6deb017 and 1f7ac3c (the fresh clone after `generate`; replace refs, grafts, alternates, extra refs and a worktree config refused). H3 (blocking in round 3) — the narrower guarantee is in place (`CODEO_*` stripped, fresh clone), and Q2 now sets the criterion's standard, which I1 below answers. H2 and H4-H12 fixed by 6deb017.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| After a merge that changes `docs/`, `/codeo:close` offers to refresh the wiki and shows the diff | `skills/close/SKILL.md` step 13a, `tests/close-skill.test.sh`, `tests/wiki.test.sh` `touched_*` | met |
| With a yes the pages are pushed; with a no nothing is pushed | `tests/wiki.test.sh` `publish_commits_and_pushes_when_confirmed`, `publish_without_confirmed_pushes_nothing`; but `publish` pushes the fresh clone's content as it is at the yes, which nothing ties to the diff shown (I2) | not met — I2 |
| A merge that touches no `docs/` file does not trigger the step | `tests/wiki.test.sh` `touched_*` cases | met |
| The wiki has user-facing pages (Home, a quickstart, skills, troubleshooting) and a `_Sidebar` | `.codeo/overlays/wiki.md` lists the six pages; `wiki.sh check` and `stage` require Home and `_Sidebar` | not yet checkable — nothing is generated yet |
| agy runs against a scratch copy and cannot modify the repo or the wiki clone; a test proves it with a stubbed agy | judged per Q2 as "any change agy makes outside its scratch copy is detected and stops the step": no such detection exists; the stub commits into a separate repository and the step goes on (`tests/wiki.test.sh` `generate_cannot_plant_what_the_fresh_clone_would_push`) | not met — I1 |
| With agy not installed, signed out or timed out, `/codeo:close` still completes with one `codeo:` line | close-19, `tests/close-skill.test.sh`, `tests/review-wiki.test.sh` exits 10-15, `tests/wiki-skill.test.sh` (the line is printed once at step 4) | met |
| With no `.wiki.git` yet, the step says what to do and `/codeo:doctor` reports it | `tests/wiki.test.sh` `clone_of_a_missing_wiki_says_so`; `tests/doctor.test.sh` | met |
| No published page states something `docs/` or the code contradicts | needs a real generated run and the engineer's review | not yet checkable — nothing is generated or published yet |
| `bash tests/run.sh` passes | `all cases passed`, exit 0, this round | met |

**Documentation check.** Round 3's documentation findings hold as fixed (H4, H6). Untrue now: docs/wiki.md:66 and :74 say only the pages the engineer saw in the fresh clone's diff are pushed and that this holds against a change between the clone and the push (I2); docs/wiki.md:66 says the stub is given the repository's absolute path (I3); docs/review-engine.md says only the wiki point strips `CODEO_*` (I10); docs/skills.md and the skill say the step never touches the repository though `stage` fetches (I11).

**Independent review** (opus, `QC review:`): one Critical (I1, settled by Q2), two Important, nine Minor; assessment "No". Checked here: `publish` (scripts/wiki.sh:600-621) runs `require_clone`, `only_pages`, `add -A` and commits whatever is in the fresh clone, with no reference to what `diff` printed — I2 holds on reading the code.

**Findings**

- **I1 — blocking, `/codeo:implement`'s.** Per Q2's answer, the step must detect a change agy made outside its scratch copy and stop. Nothing does. Build it in `wiki.sh` (a `fingerprint` taken before `generate` and compared after, or folded into `generate`): the repository's `HEAD`, refs (`for-each-ref`), `status --porcelain` and `stash list`; the global and XDG git config files (`git config --global --list --show-origin` and the files' content hashes); the plugin root's files; the stage's `pages.md`. On any difference print one `codeo:` line naming what changed and exit with a code the skill and close step 13a treat as a stop without publishing (documented in the header, the skill, close 13a and docs/wiki.md). Test: the stub is given the repository's absolute path (and, case by case, `~/.gitconfig` under a test `HOME`, the plugin root, `pages.md`) and changes it; the step stops with one line and nothing is pushed; with no change the flow goes on. Reword docs/wiki.md's guarantee to match.
- **I2 — blocking, `/codeo:implement`'s.** `publish` can push page text that was not in the approved diff: it commits the fresh clone's content as it is when the yes arrives (scripts/wiki.sh:600-621), so a change between `diff` and `publish` — by a process that outlived agy, or any other — is pushed unseen, while docs/wiki.md:66,74 say it cannot be. `commit` and `push` also run the engineer's global `core.hooksPath` hooks and honour a global `url.*.pushInsteadOf`, which agy could have written. Fix: `diff` records the tree it showed (`git write-tree` after `add -A`, printed and kept beside `--out`), `publish --tree <id>` refuses a different tree with exit 2 and one `codeo:` line, commit runs with `--no-verify -c core.hooksPath=/dev/null` and push with `--no-verify`; skill step 8 and the docs updated; tests for a page changed between `diff` and `publish` and for a global hook.
- **I3 — non-blocking, `/codeo:implement`'s (documentation untrue, weak test).** docs/wiki.md:66 says the stub is given the repository's absolute path; it is given a separate scratch repository, so the `project-head-unchanged` assertion on `$repo` (tests/wiki.test.sh:1123-1134) cannot fail, and `tests/review-wiki.test.sh:88-116` only tries relative paths. I1's test replaces it; correct the sentence.
- **I4 — non-blocking, `/codeo:implement`'s.** A global `clone.defaultRemoteName` names the clone's remote something other than `origin` and every clone is refused (scripts/wiki.sh:409); clone with `--origin origin`.
- **I5 — non-blocking, `/codeo:implement`'s.** `stage` silently drops docs and skill files with non-ASCII names: `git ls-tree` without `-z` C-quotes them and `*.md` does not match (scripts/wiki.sh:167-179); use `-z`.
- **I6 — non-blocking, `/codeo:implement`'s.** `touched` exits 1 both for "not touched" and for a config read failure (scripts/wiki.sh:343,346), against the header's exit 2.
- **I7 — non-blocking, `/codeo:implement`'s.** A global `color.ui=always` puts ANSI escapes into the stat and `--out` (scripts/wiki.sh:577-582); pass `--no-color`.
- **I8 — non-blocking, `/codeo:implement`'s.** A push the remote accepted but `timeout` killed is undone and reported as refused (scripts/wiki.sh:621-626); compare `ls-remote` with the local commit before undoing.
- **I9 — non-blocking, `/codeo:implement`'s.** "published N page(s)" counts every top-level page, not the changed ones (scripts/wiki.sh:628).
- **I10 — non-blocking, `/codeo:implement`'s (documentation untrue).** docs/review-engine.md says the wiki point removes `CODEO_*`; review.sh strips them for every point.
- **I11 — non-blocking, `/codeo:implement`'s (documentation untrue).** docs/skills.md and the skill say the step never touches the repository; `stage` runs `git fetch origin <base>`.
- **I12 — non-blocking, `/codeo:implement`'s.** An existing `Home.textile` or `Home.mediawiki` is left beside a new `Home.md`; refuse, or name it in the diff's notes.
- **F7 (round 1), non-blocking:** three files outside the footprint (`docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`), still the plan's to record.

Reviewer questions set aside ("Declined to judge"): non-github.com hosts; deletion of hand-edited wiki pages (documented mirror behaviour, hand-written content out of scope); CR refused in page content; `[[Link]]` with spaces refused; a private wiki reading as "no repository yet" (documented); multi-line YAML descriptions; the truth of generated pages (needs the real run); `git-lfs` or other global clone filters; the default page list for other projects.

**Verdict: back to `/codeo:implement`.**

### Round 5 — 2026-12-10

Graded base: 2ca53bae2055414029b67160e95d8fd3aadd1336

Sync: `sync-main: the branch already contains origin/main` (no `Behind:` line). Round 4's findings I1-I12 were re-checked by this pass.

**Commands run, with output**
- `scope.sh origin/main HEAD` → `suite.shell=true`.
- Build: suite `shell` build is `true` → exit 0.
- Test: `bash tests/run.sh` (suite `shell`) → `all cases passed`, `exit=0`.
- `overlap.sh 322` → no new overlap; `overlap.sh --outside 322` → `docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh` (F7, round 1; the plan's to record).
- Overlay points `qc invariants-extra`, `qc wiki-rules` → exit 3 (none).
- Read in this pass: `scripts/live.sh:150-162,200-210` (on a web host the live-signal beat force-pushes `refs/heads/codeo-live/<issue>/<login>/<machine>`, which updates the local `refs/remotes/origin/codeo-live/...`), `hooks/hooks.json` (the beat runs on `UserPromptSubmit` and `PostToolUse`), `scripts/wiki.sh:756-764` (the `refs` item hashes every ref from `for-each-ref`).

**Round 4 findings** I1 (blocking in round 4) — fixed by 774f2e6 and a1c334b (the fingerprint, exit 22); I2 (blocking in round 4) — fixed by 774f2e6 (`diff` prints `tree:`, `publish --tree`). I3-I12 fixed by 774f2e6.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| After a merge that changes `docs/`, `/codeo:close` offers to refresh the wiki and shows the diff | `skills/close/SKILL.md` step 13a, `tests/close-skill.test.sh`, `tests/wiki.test.sh` `touched_*` | met |
| With a yes the pages are pushed; with a no nothing is pushed | `tests/wiki.test.sh` `publish_commits_and_pushes_when_confirmed`, `publish_without_confirmed_pushes_nothing`, `publish_refuses_pages_other_than_the_diff_showed`; but an engineer who fetches over https and pushes over ssh is refused at `diff` and `publish` (J2) | not met — J2 |
| A merge that touches no `docs/` file does not trigger the step | `tests/wiki.test.sh` `touched_*` cases | met |
| The wiki has user-facing pages (Home, a quickstart, skills, troubleshooting) and a `_Sidebar` | `.codeo/overlays/wiki.md` lists the six pages; `wiki.sh check` and `stage` require Home and `_Sidebar` | not yet checkable — nothing is generated yet |
| agy runs against a scratch copy and cannot modify the repo or the wiki clone; a test proves it with a stubbed agy | judged per Q2 ("any change agy makes outside its scratch copy is detected and stops the step"): `fingerprint_check_names_what_agy_changed` drives a stub through each target and the check exits 22; but the refs item also trips on the live-signal beat of a web session with no agy involved (J1), so an honest refresh is stopped | not met — J1 |
| With agy not installed, signed out or timed out, `/codeo:close` still completes with one `codeo:` line | close-19, `tests/close-skill.test.sh`, `tests/review-wiki.test.sh` exits 10-15 | met |
| With no `.wiki.git` yet, the step says what to do and `/codeo:doctor` reports it | `tests/wiki.test.sh` `clone_of_a_missing_wiki_says_so`; `tests/doctor.test.sh` | met |
| No published page states something `docs/` or the code contradicts | needs a real generated run and the engineer's review | not yet checkable — nothing is generated or published yet |
| `bash tests/run.sh` passes | `all cases passed`, exit 0, this round | met |

**Documentation check.** Untrue now: docs/home-checkout.md says `/codeo:wiki` writes nothing in the repository (the `stage` fetch updates `origin/<base>`); docs/wiki.md says `stage` prints a `left out:` line for each file it skips (symlinked docs and wiki pages and pages with whitespace in the name are skipped silently, scripts/wiki.sh:189,196,258-260); the `diff` comment (scripts/wiki.sh:54-55) says nothing under `.git` is written but the index and tree objects (blob objects are written too); `docs/extension-points.md` says "letters" for page names, which reads as including accented ones, while the page-list parser takes `[A-Za-z0-9_.-]` only (J10). No troubleshooting entry covers exit 22 or the push-URL refusal (J11).

**Independent review** (opus, `QC review:`, given Q2's ruling as the standard): no Critical, three Important, eight Minor; assessment "With fixes". Checked here: J1 holds on reading the code (the web beat pushes a branch, git updates the remote-tracking ref, the fingerprint hashes every ref); J2's refusal is in `require_clone`'s push-URL comparison (scripts/wiki.sh:504-510).

**Findings**

- **J1 — blocking, `/codeo:implement`'s.** On a web host the live-signal beat (`hooks/hooks.json`: `UserPromptSubmit` and `PostToolUse` run `live-signal.sh beat`, throttled to one per 300 s) force-pushes `refs/heads/codeo-live/...`, and git updates `refs/remotes/origin/codeo-live/...` locally as a side effect. The fingerprint's `refs` item (scripts/wiki.sh:760) hashes every ref, so a beat landing between `fingerprint` and `fingerprint-check` — the engineer's "yes" message, the throttle expiring on a tool call, or any prompt typed during the up-to-ten-minute agy run — stops an honest refresh with exit 22 ("agy changed the repository's refs"). `/codeo:close` holds `.codeo/active`, so beats are live during step 13a. VS Code autofetch and `git maintenance` prefetch refs are the same class. Fix: fingerprint only refs agy could use against the step — `HEAD`, `refs/heads/`, `refs/tags/`, `refs/stash`, `refs/replace/` — and leave out `refs/remotes/*` and `refs/codeo/*`; add a test in which a remote-tracking ref changes between the two calls and the check stays silent.
- **J2 — blocking, `/codeo:implement`'s.** `require_clone` refuses any clone whose `remote get-url --push origin` differs from the fetch URL (scripts/wiki.sh:504-510). An engineer who fetches over https and pushes over ssh (global `url."git@github.com:".pushInsteadOf "https://github.com/"`, a common setup) is refused by `diff` and `publish` every time with "its push URL is not the wiki's", with no workaround short of editing global config; the fingerprint already covers `~/.gitconfig` and the XDG config, so an agy-added `pushInsteadOf` is detected anyway. Fix: accept a push URL that resolves to the same `owner/name.wiki` on github.com over https, `git@github.com:` or `ssh://git@github.com/`, and refuse a different host or path; tests for the three forms and for a different host.
- **J3 — non-blocking, `/codeo:implement`'s.** The fingerprint's baseline (`<scratch>/fingerprint`) and the checker (`scripts/wiki.sh`) are where agy can write, so an agy that targets the detector (re-runs `fingerprint` after its edits, or edits `wiki.sh`) defeats it; `docs/wiki.md` itself says a hostile agy is in scope. Q2 chose detection knowingly with an unconfined agy, so this is a limit to state, with a cheap mitigation: have `fingerprint` print the lines for the skill to keep in context and `fingerprint-check` take them as an argument or on stdin, and compare `sha256sum` of `scripts/wiki.sh`, `scripts/review.sh` and `lib/env.sh` directly before and after `generate`; at minimum say in docs/wiki.md that the detection assumes agy does not target the detector.
- **J4 — non-blocking, `/codeo:implement`'s.** The second tree check in `publish` re-reads the working tree through a temporary index, not the index that is committed (scripts/wiki.sh:684-690), and its comment overclaims; compare `write-tree` of the real index with `tree_want`.
- **J5 — non-blocking, `/codeo:implement`'s.** The fingerprint misses parts of the git config it claims: in a linked worktree `--absolute-git-dir` is `.git/worktrees/<x>`, so the common config and hooks read as absent (use `--git-common-dir`); files pulled in by `include.path` and `includeIf`, `GIT_CONFIG_GLOBAL` and `GIT_CONFIG_SYSTEM`, and a system config other than `/etc/gitconfig` are not followed (take the paths from `git config --show-origin --list`).
- **J6 — non-blocking, `/codeo:implement`'s.** The fingerprint fails open: each git call is hashed with `2>&1`, so a git that errors (empty `CODEO_PROJECT_ROOT`, wrong directory) hashes the same error text both times and passes. Exit non-zero when `rev-parse` fails.
- **J7 — non-blocking, `/codeo:implement`'s.** `touched` misses a file moved out of the docs directory: `scripts/github.sh` `pr files` prints `.[].filename` only, so a pull request that moves `docs/x.md` away lists only the new path; also emit `previous_filename`.
- **J8 — non-blocking, `/codeo:implement`'s (documentation untrue).** The three statements named under the documentation check above.
- **J9 — non-blocking, `/codeo:implement`'s.** Close step 13a never tells the model to create `<scratch>`; it says to follow the wiki skill's steps 1-9, but `<scratch>` is made in the preamble before step 0, and step 4 needs `<scratch>/fingerprint`. Say "the workflow preamble and steps 1-9".
- **J10 — non-blocking, `/codeo:implement`'s.** `stage`'s name-counting regex and `check`'s `listed` regex take `[A-Za-z0-9_.-]+` only, so an overlay line such as `Démarrage: …` is neither counted nor allowed and every answer is refused as "not in the page list" with the cause never named; refuse unparseable `Name:` lines in `stage`, or say "ASCII letters" in docs/extension-points.md.
- **J11 — non-blocking, `/codeo:implement`'s.** Add `docs/troubleshooting.md` entries for exit 22 (what it means, do not edit the checkout while agy runs, rerun) and for the push-URL refusal.
- **F7 (round 1), non-blocking:** three files outside the footprint (`docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`), still the plan's to record.

Reviewer questions set aside ("Declined to judge"): a process agy leaves running after `generate` (Q2's window is the generate window); agy changes outside the listed places (`~/.bashrc`, other repositories, credentials); prompt injection through current wiki pages (documented, `--fresh` and the diff review); the truth of generated pages (needs the real run); deletion of hand-written wiki pages (documented, visible in the diff); an interactive `gpgsign` or ssh passphrase prompt; the `role.sh` manifest hash (the suite covers it).

**Verdict: back to `/codeo:implement`.**

### Round 6 — 2026-12-10

Graded base: 2ca53bae2055414029b67160e95d8fd3aadd1336

Sync: `sync-main: the branch already contains origin/main` (no `Behind:` line). Round 5's findings J1-J11 were re-checked by this pass; Q3 was raised in this round and answered.

**Commands run, with output**
- `scope.sh origin/main HEAD` → `suite.shell=true`.
- Build: suite `shell` build is `true` → exit 0.
- Test: `bash tests/run.sh` (suite `shell`) → `all cases passed`, `exit=0`.
- `overlap.sh 322` → no new overlap; `overlap.sh --outside 322` → `docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`, `tests/skills.test.sh` (the first three are F7, round 1; `tests/skills.test.sh` is new: the exact-form `sha256sum` allowance of J3).
- Overlay points `qc invariants-extra`, `qc wiki-rules` → exit 3 (none).
- `bash .devcontainer/scripts/role.sh --check wiki` → exit 1, "/codeo:wiki runs in a home checkout … but this checkout's role is issue:322"; `--check close` → exit 0 (K1).
- `wiki.sh fingerprint-check --baseline-text "nonsense" <stage>` → exit 0; the real 15 lines with spaces for tabs → exit 0; the real lines → exit 0 (K2).

**Round 5 findings** J1 (blocking in round 5) — fixed by a8da3cd: the fingerprint hashes `HEAD`, `refs/heads`, `refs/tags`, `refs/stash` and `refs/replace` only, and `fingerprint_ignores_the_refs_git_updates_by_itself` leaves remote-tracking and `refs/codeo/*` updates silent. J2 (blocking in round 5) — fixed by a8da3cd and ccab2e9: `push_url_ok` is anchored and accepts the same wiki over https, `git@github.com:` and `ssh://git@github.com/`; lookalike hosts, userinfo tricks, other repositories, `file://` and local paths are refused (a unit test with 9 accepted and 15 refused forms, and a real publish through an ssh stub). J3-J11 fixed by a8da3cd.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| After a merge that changes `docs/`, `/codeo:close` offers to refresh the wiki and shows the diff | `skills/close/SKILL.md` step 13a, `tests/close-skill.test.sh`, `tests/wiki.test.sh` `touched_*`; but 13a runs the wiki skill's role guard, which refuses in every `issue:<N>` checkout where `/codeo:close` runs (K1) | not met — K1 |
| With a yes the pages are pushed; with a no nothing is pushed | `tests/wiki.test.sh` `publish_commits_and_pushes_when_confirmed`, `publish_without_confirmed_pushes_nothing`, `publish_refuses_pages_other_than_the_diff_showed`, `diff_and_publish_accept_a_push_url_over_ssh_for_the_same_wiki` | met |
| A merge that touches no `docs/` file does not trigger the step | `tests/wiki.test.sh` `touched_*` cases, including a page moved out of `docs/` (J7) | met |
| The wiki has user-facing pages (Home, a quickstart, skills, troubleshooting) and a `_Sidebar` | `.codeo/overlays/wiki.md` lists the six pages; `wiki.sh check` and `stage` require Home and `_Sidebar` | not yet checkable — nothing is generated yet |
| agy runs against a scratch copy and cannot modify the repo or the wiki clone; a test proves it with a stubbed agy | judged per Q2 ("any change agy makes outside its scratch copy is detected and stops the step"): `fingerprint_check_names_what_agy_changed` and `fingerprint_ignores_the_refs_git_updates_by_itself`; but a baseline that is unreadable or retyped with spaces passes silently (K2), so the detection can be off on the normal path | not met — K2 |
| With agy not installed, signed out or timed out, `/codeo:close` still completes with one `codeo:` line | close-19, `tests/close-skill.test.sh`, `tests/review-wiki.test.sh` exits 10-15 | met |
| With no `.wiki.git` yet, the step says what to do and `/codeo:doctor` reports it | `tests/wiki.test.sh` `clone_of_a_missing_wiki_says_so`; `tests/doctor.test.sh` | met |
| No published page states something `docs/` or the code contradicts | needs a real generated run and the engineer's review | not yet checkable — nothing is generated or published yet |
| `bash tests/run.sh` passes | `all cases passed`, exit 0, this round | met |

**Documentation check.** J8's untrue statements are corrected (docs/handoff.md, docs/wiki.md, the `diff` header comment) and the push-URL paragraph in docs/wiki.md now matches the code and docs/troubleshooting.md. Still untrue or missing: step 13a, docs/wiki.md and docs/skills.md do not say the close-time refresh skips the wiki role guard (K1, once fixed); the `diff` header comment says it writes nothing outside the clone though `clone_tree` makes a temporary index under `$TMPDIR` (K7).

**Independent review** (opus, `QC review:`): one Critical (K1, settled by Q3), one Important (K2), five Minor; assessment "With fixes". Checked here: K1 and K2 both reproduce (commands above).

**Findings**

- **K1 — blocking, `/codeo:implement`'s (Q3 answered: the close skips the wiki role guard).** Step 13a (`skills/close/SKILL.md:557`) follows the wiki skill's preamble, whose first act is `role.sh --check wiki`, home-only; the close runs in an `issue:<N>` checkout, so the refresh is refused every time and criterion 1 is not met. Fix: 13a says "the workflow preamble except its role check, and steps 1-9" (the close's own guard has already passed); `/codeo:wiki` by hand keeps the guard; a test in `tests/close-skill.test.sh` that 13a excludes the wiki role check; docs/skills.md and docs/wiki.md say so; the overlay refusal text does not end the close (close-19 already says so).
- **K2 — blocking, `/codeo:implement`'s.** `fingerprint-check` (scripts/wiki.sh ~880-908) passes a baseline it cannot read: a line without a tab has an empty value and an empty lookup, and keys missing from the baseline are never checked; the skill has Claude retype 15 lines of 64 hex characters into `--baseline-text`, so a tab turned into spaces, a truncation or nonsense switches the detection off with exit 0. Fix: exit 2 with one `codeo:` line unless every known key appears exactly once with a 64-hex value, accepting any run of spaces or tabs as the separator; better, `fingerprint` also prints one combined digest line and the skill copies that one value; tests for a space-separated, a truncated and a nonsense baseline (each exit 2) and a space-separated complete one (exit 0 when unchanged, 22 when changed).
- **K3 — non-blocking, `/codeo:implement`'s.** When `publish`'s push fails and the follow-up `ls-remote` fails too, the commit is undone and the step exits 21 although the remote may have taken the push; the retry then fails `require_clone`. Say the outcome is unknown and keep the commit (scripts/wiki.sh ~754-765).
- **K4 — non-blocking, `/codeo:implement`'s.** `docs/A B.md` and `docs/A-B.md` stage to the same `source-docs-A-B.md` and one is lost with no `left out:` line (scripts/wiki.sh ~247); detect the collision.
- **K5 — non-blocking, `/codeo:implement`'s.** The skill's `sha256sum` line has no `shasum -a 256` fallback for stock macOS, which the script itself has.
- **K6 — non-blocking, unverified, `/codeo:implement`'s.** A "don't ask again" permission prompt writes `.claude/settings.local.json` into the project before the check and could read as agy's change; confirm, then leave `.claude/` out of the status item or tell the engineer.
- **K7 — non-blocking, `/codeo:implement`'s.** The `diff` header says it writes nothing outside the clone though `clone_tree` makes a temporary index; `require_clone` with `wiki.publish` false prints an empty URL; the retry advice appears twice on a `publish` exit 2.
- **F7 (round 1), non-blocking:** four files outside the footprint (`docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`, `tests/skills.test.sh`), still the plan's to record.

Reviewer questions set aside ("Declined to judge"): an agy that attacks the detector itself, or a process that outlives the run and races `publish` (Q2's ruling; the docs say so); hand-written wiki pages deleted by a refresh (documented, visible in the diff); ssh host aliases and `org-<id>@github.com:` push URLs (documented trade-off); a `.gitattributes` or LFS filter planted in the wiki by someone with wiki write access; `docs/` subdirectories not staged while `touched` triggers on any depth (documented design); changelog lines carrying an issue number (changelog convention).

**Verdict: back to `/codeo:implement`.**

### Round 7 — 2026-12-10

Graded base: af7cb5595737773dfed72485bcb0baf3b2a3aec3

Sync: `sync-main: the branch already contains origin/main` (no `Behind:` line; round 7's implement merged #325 itself). Round 6's findings K1-K7 were re-checked by this pass.

**Commands run, with output**
- `scope.sh origin/main HEAD` → `suite.shell=true`.
- Build: suite `shell` build is `true` → exit 0.
- Test: `bash tests/run.sh` (suite `shell`) → `all cases passed`, `exit=0`.
- `overlap.sh 322` → no overlap; `overlap.sh --outside 322` → `docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`, `tests/skills.test.sh` (F7; the plan's to record).
- Overlay points `qc invariants-extra`, `qc wiki-rules` → exit 3 (none).
- `bash .devcontainer/scripts/role.sh --check wiki` → exit 1 in this `issue:322` checkout, as intended for `/codeo:wiki` run by hand; step 13a (skills/close/SKILL.md:557) now says "follow its workflow preamble except its role check, and steps 1-9".
- `wiki.sh fingerprint` → 15 lines ending in a `digest` line; `fingerprint-check --baseline-text` with `nonsense` → exit 2; truncated (first 5 lines) → exit 2 "lacks repoconfig"; a one-character typo → exit 2 "mistyped"; the real lines with spaces for tabs → exit 0.

**Round 6 findings** K1 (blocking in round 6) — fixed by b14c319: step 13a skips the wiki role check and the wiki skill says the close's own check stands in. K2 (blocking in round 6) — fixed by b14c319: unreadable, truncated, duplicated or mistyped baselines exit 2, and the digest line tells a typo from a change. K3-K7 fixed by b14c319 and 51f5eb7.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| After a merge that changes `docs/`, `/codeo:close` offers to refresh the wiki and shows the diff | `skills/close/SKILL.md` step 13a (role check excluded), `tests/close-skill.test.sh`, `tests/wiki.test.sh` `touched_*` | met |
| With a yes the pages are pushed; with a no nothing is pushed | `tests/wiki.test.sh` `publish_commits_and_pushes_when_confirmed`, `publish_without_confirmed_pushes_nothing`, `publish_refuses_pages_other_than_the_diff_showed`, `diff_and_publish_accept_a_push_url_over_ssh_for_the_same_wiki` | met |
| A merge that touches no `docs/` file does not trigger the step | `tests/wiki.test.sh` `touched_*` cases | met |
| The wiki has user-facing pages (Home, a quickstart, skills, troubleshooting) and a `_Sidebar` | `.codeo/overlays/wiki.md` lists the six pages; `wiki.sh check` and `stage` require Home and `_Sidebar` | not yet checkable — nothing is generated yet |
| agy runs against a scratch copy and cannot modify the repo or the wiki clone; a test proves it with a stubbed agy | judged per Q2: `fingerprint_check_names_what_agy_changed`, `fingerprint_ignores_the_refs_git_updates_by_itself`, `fingerprint_check_refuses_a_baseline_it_cannot_read`; but the skill's step 4 names the baseline fingerprint after the `generate` it must precede (L1) | not met — L1 |
| With agy not installed, signed out or timed out, `/codeo:close` still completes with one `codeo:` line | close-19, `tests/close-skill.test.sh`, `tests/review-wiki.test.sh` exits 10-15 | met |
| With no `.wiki.git` yet, the step says what to do and `/codeo:doctor` reports it | `tests/wiki.test.sh` `clone_of_a_missing_wiki_says_so`; `tests/doctor.test.sh` | met |
| No published page states something `docs/` or the code contradicts | needs a real generated run and the engineer's review | not yet checkable — nothing is generated or published yet |
| `bash tests/run.sh` passes | `all cases passed`, exit 0, this round | met |

**Documentation check.** K1's role wording is in docs/skills.md, docs/wiki.md and the skills. Untrue: the push-URL paragraph of docs/wiki.md and the troubleshooting entry say any other host is refused, but a push URL equal to the fetch URL is accepted whatever the host, so a global `url.<other>.insteadOf https://github.com/` that rewrites both passes (L3).

**Independent review** (opus, `QC review:`): no Critical, two Important, five Minor; assessment "With fixes". Checked here: `skills/wiki/SKILL.md:81-94` (step 4) reads "Run `generate` … in the background … Wait for the completion notice … Right before it, take a fingerprint", so the baseline and the direct hash are described after the launch they guard — L1 holds on reading the text.

**Findings**

- **L1 — blocking, `/codeo:implement`'s.** `skills/wiki/SKILL.md` step 4 describes the safety steps after the action they must come before: it says to run `generate` in the background and wait, and only then "right before it, take a fingerprint" and "also run `sha256sum`". The skill runs on sonnet; a model following the text in order can start agy first and take the baseline while agy is running, and a baseline taken after agy started passes any change made before it, which is the guarantee the agy criterion is judged on. Fix: write the step as a numbered order — 1 `fingerprint` (keep the printed lines), 2 the direct hash (keep its output), 3 `generate` in the background, 4 wait for the completion notice, 5 the hash again and compare, 6 `fingerprint-check` — and pin the order in `tests/wiki-skill.test.sh` with a precedes check.
- **L2 — non-blocking, `/codeo:implement`'s.** The `status` item (scripts/wiki.sh:864) hashes `status --porcelain` and the `diff` item tracked files only, so a rewrite of an untracked file that already exists, or of any ignored file, passes: `.codeo/active` (ignored) is read by close steps 14-16. Fix: hash the contents of the untracked, non-ignored files (`ls-files -o --exclude-standard -z`) and of `.codeo/` (the state directory), leaving `.claude/settings.local.json` out, with a case in `fingerprint_check_names_what_agy_changed`; or say in docs/wiki.md and troubleshooting.md that file contents of untracked and ignored files are not watched.
- **L3 — non-blocking, `/codeo:implement`'s (documentation untrue).** docs/wiki.md:74 and the push-URL troubleshooting entry say any other host, owner, name or scheme is refused; `require_clone` (scripts/wiki.sh ~587) also accepts a push URL equal to the resolved fetch URL, so a global `url.<other>.insteadOf` that rewrites both is accepted. Agy cannot set it undetected (the global config is fingerprinted). Reword: "a push URL that differs from the fetch URL is accepted only when …".
- **L4 — non-blocking, `/codeo:implement`'s.** `check` (scripts/wiki.sh ~386, 405) refuses valid GitHub wiki links `[[Getting started]]` (spaces become hyphens) and `[[Troubleshooting#section]]`; each refusal costs another agy run. Map spaces to `-` and strip `#…` before comparing.
- **L5 — non-blocking, `/codeo:implement`'s.** In step 13a the failure lines end "run /codeo:wiki to retry", but `/codeo:wiki` is refused in the issue checkout where the close runs; say "run /codeo:wiki from the home checkout to retry" there.
- **L6 — non-blocking, `/codeo:implement`'s (plan's design).** Step 13a runs before step 14's `lease release-all`, so a refresh (agy for up to 630 s, then the engineer reading the diff) keeps any lease and the lock that long. close-19 only forbids skipping a release; consider placing 13a after the release, or state the trade-off.
- **L7 — non-blocking, `/codeo:implement`'s.** `fingerprint` (scripts/wiki.sh ~852) hashes the plugin root from `CLAUDE_PLUGIN_ROOT` when set; prefer the script's own location (`CODEO_PLUGIN_ROOT`).
- **F7 (round 1), non-blocking:** four files outside the footprint (`docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`, `tests/skills.test.sh`), still the plan's to record.

Reviewer questions set aside ("Declined to judge"): the truth of generated pages (no pages exist yet); whether a Claude Code web session's git proxy reaches `<repo>.wiki.git`; agy changes to `~/.claude` or other `.git` files outside the ruling's list; an agy that targets the detector or a process that outlives it; hand-made wiki pages deleted by a refresh (documented, shown in the diff); a web session's `lock.sh take web` at the yes (predates this change); control characters already in the wiki's old pages.

**Verdict: back to `/codeo:implement`.**

### Round 8 — 2026-12-10

Graded base: af7cb5595737773dfed72485bcb0baf3b2a3aec3

Sync: `sync-main: the branch already contains origin/main` (no `Behind:` line). Round 7's findings L1-L7 were re-checked by this pass.

**Commands run, with output**
- `scope.sh origin/main HEAD` → `suite.shell=true`.
- Build: suite `shell` build is `true` → exit 0.
- Test: `bash tests/run.sh` (suite `shell`) → `all cases passed`, `exit=0` (`live-signal.test.sh`, which failed once for the implementer, passed).
- `overlap.sh 322` → no overlap; `overlap.sh --outside 322` → `docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`, `tests/skills.test.sh` (F7; the plan's to record).
- Overlay points `qc invariants-extra`, `qc wiki-rules` → exit 3 (none).
- Read here: `skills/wiki/SKILL.md` step 4 — it opens "Take both baselines before agy starts", then six numbered calls (the fingerprint, the direct hash, "Only then" `generate`, the wait, the hash again and the comparison, `fingerprint-check`), so L1 holds on reading.

**Round 7 findings** L1 (blocking in round 7) — fixed by 46f2771: step 4 is a numbered order with both baselines first, pinned by a precedes test that fails when the order is swapped. L2-L7 fixed by 46f2771 (untracked contents and the `.codeo` directory are fingerprinted, the push-URL docs match the code, spaces and `#` in links resolve, the retry suffix names the home checkout, the 13a trade-off is stated, the plugin root is the script's own location).

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| After a merge that changes `docs/`, `/codeo:close` offers to refresh the wiki and shows the diff | `skills/close/SKILL.md` step 13a (role check excluded), `tests/close-skill.test.sh`, `tests/wiki.test.sh` `touched_*` | met |
| With a yes the pages are pushed; with a no nothing is pushed | `tests/wiki.test.sh` `publish_commits_and_pushes_when_confirmed`, `publish_without_confirmed_pushes_nothing`, `publish_refuses_pages_other_than_the_diff_showed`, `diff_and_publish_accept_a_push_url_over_ssh_for_the_same_wiki` | met |
| A merge that touches no `docs/` file does not trigger the step | `tests/wiki.test.sh` `touched_*` cases | met |
| The wiki has user-facing pages (Home, a quickstart, skills, troubleshooting) and a `_Sidebar` | `.codeo/overlays/wiki.md` lists the six pages; `wiki.sh check` and `stage` require Home and `_Sidebar` | not yet checkable — nothing is generated yet |
| agy runs against a scratch copy and cannot modify the repo or the wiki clone; a test proves it with a stubbed agy | judged per Q2: `fingerprint_check_names_what_agy_changed` and the other fingerprint tests; but the hooks git runs when `core.hooksPath` is set and the global ignore file are not watched, so a planted file can be hidden and a planted hook is not seen, and the fresh clone runs a global hook (M1, M2) | not met — M1, M2 |
| With agy not installed, signed out or timed out, `/codeo:close` still completes with one `codeo:` line | close-19, `tests/close-skill.test.sh`, `tests/review-wiki.test.sh` exits 10-15 | met |
| With no `.wiki.git` yet, the step says what to do and `/codeo:doctor` reports it | `tests/wiki.test.sh` `clone_of_a_missing_wiki_says_so`; `tests/doctor.test.sh`; with no https credentials GitHub answers a missing wiki with an auth challenge, not "Repository not found" (M3, non-blocking) | met |
| No published page states something `docs/` or the code contradicts | needs a real generated run and the engineer's review | not yet checkable — nothing is generated yet |
| `bash tests/run.sh` passes | `all cases passed`, exit 0, this round | met |

**Documentation check.** Untrue: the header of `wiki.sh` and docs/wiki.md say the clone has no hooks (`--template=`), but a global `core.hooksPath` makes `clone` run that directory's `post-checkout` (M2); docs/troubleshooting.md (exit 22 entry) says a fetch moves only remote-tracking refs, but `git fetch` follows new tags into `refs/tags`, which the fingerprint hashes (M5); docs/wiki.md "The bootstrap" and the troubleshooting entry name only `Repository not found` (M3); changelog.d/322.md lists the `wiki.sh` verbs without `fingerprint`, `fingerprint-check` and `push-url-ok` (M10).

**Independent review** (opus, `QC review:`): no Critical, four Important, seven Minor; assessment "With fixes". Experiments run by the reviewer in scratch repositories: a planted `planted.sh` plus a line in `$XDG_CONFIG_HOME/git/ignore` after the baseline → `fingerprint-check` exit 0; with `core.hooksPath=hk` (git-ignored) a `hk/pre-push` added after the baseline → exit 0; a global `core.hooksPath` hook ran during `wiki.sh clone`; `[[images/logo.png]]` and `[[https://example.com/a.png|alt=x]]` → `check` exit 14; `git fetch origin` that follows a tag → exit 22. Checked here: the link check compares each link target with the answer's page names exactly (`index($l)`), so M4 holds on reading; the others rest on the reviewer's runs.

**Findings**

- **M1 — blocking, `/codeo:implement`'s.** The fingerprint does not watch the global ignore and attributes files (`core.excludesFile`, default `${XDG_CONFIG_HOME:-~/.config}/git/ignore`; `core.attributesFile`), so agy can add a file to the repository and hide it from the `untracked` item (scripts/wiki.sh ~872-876, ~892-897). The ruling puts the working tree, untracked files and the XDG git directory in scope. Fix: hash what git resolves — `git config --get core.excludesFile` and `core.attributesFile` (expanding `~`), plus the XDG `git/ignore` and `git/attributes` defaults — as one item; a stub-agy case for "hide a planted file via the global ignore".
- **M2 — blocking, `/codeo:implement`'s.** The `repohooks` item reads only `$cgd/hooks/*` (scripts/wiki.sh ~886-890), so with `core.hooksPath` set (husky's `.husky/_` layout, ignored by git) a hook added after the baseline is not seen, and the global `core.hooksPath` directory is unwatched; and `wiki.sh clone` (~501) runs a global `post-checkout` hook although the header and docs say the clone has no hooks. Fix: fingerprint the directory `git rev-parse --git-path hooks` resolves to and the global hooks directory (path, mode, content); clone with `-c core.hooksPath=/dev/null`; correct the header and docs; stub-agy cases for "plant into the hooksPath directory" and a test that a global hook does not run in `clone`.
- **M3 — non-blocking, `/codeo:implement`'s.** A missing wiki read without https credentials fails as "cannot reach the wiki — could not read Username…" (exit 1; doctor "not verified") instead of the bootstrap line (scripts/wiki.sh ~471-474, ~489-496, ~1041-1046). Read `could not read Username`, `Authentication failed` and HTTP 401 as "missing, or not visible without credentials", naming both remedies (save a first page; `gh auth setup-git`); say so in docs/wiki.md and troubleshooting.md.
- **M4 — non-blocking, `/codeo:implement`'s.** `check` refuses GitHub wiki image and external link syntax: `[[images/logo.png]]` and `[[https://example.com/a.png|alt=x]]` exit 14 (scripts/wiki.sh ~390, ~409), so a wiki that embeds an image cannot be refreshed. Skip link targets containing `/` or `://`, or ending in a file extension.
- **M5 — non-blocking, `/codeo:implement`'s (documentation untrue).** `git fetch origin` follows tags into `refs/tags`, which the `refs` item hashes, so a fetch inside the window gives exit 22. Correct the sentence in docs/troubleshooting.md, or leave tags that did not exist at the baseline out.
- **M6 — non-blocking.** Accented page names show octal-escaped in the stat and diff (scripts/wiki.sh ~710, ~725, ~728); pass `-c core.quotePath=false`.
- **M7 — non-blocking.** `git add -N -- . 2>/dev/null || true` (scripts/wiki.sh ~701) can leave new pages out of the diff shown while `clone_tree` includes them; make it `codeo_die`.
- **M8 — non-blocking.** The `state` item uses `find -type f` and misses a new symlink under `.codeo/` (scripts/wiki.sh ~880); include symlinks (`-type f -o -type l`, with the link target).
- **M9 — non-blocking.** When the plugin root is the project (`--plugin-dir .` while developing codeo) `tree_hash` (scripts/wiki.sh ~898) covers ignored files and `.claude/settings.local.json`, bringing back the permission-prompt false exit 22; apply the same exclusion.
- **M10 — non-blocking.** changelog.d/322.md and the `usage()` string (scripts/wiki.sh ~100) omit `fingerprint`, `fingerprint-check` and `push-url-ok`.
- **M11 — non-blocking.** The mirror deletes `_Footer.md` and `_Header.md`, which real wikis often have; say so in docs/wiki.md "The pages".
- **F7 (round 1), non-blocking:** four files outside the footprint (`docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`, `tests/skills.test.sh`), still the plan's to record.

A note for the next round: the places the fingerprint watches are now a long list, and each round has found another place git reads. The fix for M1 and M2 is to hash what git resolves instead of fixed paths, and docs/wiki.md should then state the watched list in one place as the whole of what is detected; a place outside that list is the documented limit of Q2's ruling.

Reviewer questions set aside ("Declined to judge"): whether a hosted web session's git proxy reaches `<repo>.wiki.git`; the truth of generated pages (none exist); how reliably a model retypes 18 lines (a mistyped baseline fails closed); an agy that targets the detector; ignored files in general (`node_modules`), outside the docs' stated scope; processes that outlive agy where `setsid` is missing; case-insensitive page-name collisions, multi-line YAML descriptions, ignored new wiki pages; two-sided `[[A|B]]` acceptance (documented); the lease and lock held during 13a and the home-only `/codeo:wiki` (the engineer's rulings).

**Verdict: back to `/codeo:implement`.**

### Round 9 — 2026-12-10

Graded base: af7cb5595737773dfed72485bcb0baf3b2a3aec3

Sync: `sync-main: the branch already contains origin/main` (no `Behind:` line). Round 8's findings M1-M11 were re-checked by this pass.

**Commands run, with output**
- `scope.sh origin/main HEAD` → `suite.shell=true`.
- Build: suite `shell` build is `true` → exit 0.
- Test: `bash tests/run.sh` (suite `shell`) → `all cases passed`, `exit=0`. The engineer's global git config was identical before and after the run (`git config --global --get core.hooksPath` prints nothing).
- `overlap.sh 322` → no overlap; `overlap.sh --outside 322` → `docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`, `tests/skills.test.sh` (F7; the plan's to record).
- Overlay points `qc invariants-extra`, `qc wiki-rules` → exit 3 (none). No `$ENV_RESOURCE`, no invariants file.
- Reproduced here, in a scratch repository with `HOME`, `XDG_CONFIG_HOME` and `GIT_CONFIG_GLOBAL` set to scratch paths: `wiki.sh fingerprint <out> <stage>`, then `git update-index --skip-worktree docs/a.md; echo PLANTED >> docs/a.md`, then `wiki.sh fingerprint-check <out> <stage>` → exit 0 (N1). With a global config that holds `[include] path=…/inc`, `inc` setting `core.hooksPath=…/gh`, and a local `core.hooksPath=.githooks`, a `post-checkout` created in `…/gh` after the baseline → `fingerprint-check` exit 0 (N2).

**Round 8 findings** M1 (blocking in round 8) — fixed by e3d08b5: a `gitignore` item hashes `core.excludesFile`, `core.attributesFile` and the XDG defaults, pinned by the stub-agy case `globalignore`. M2 (blocking in round 8) — fixed by e3d08b5 and bfea24a: `repohooks` follows `git rev-parse --git-path hooks`, a `globalhooks` item watches a global `core.hooksPath` directory, and every git call on the clone goes through `clone_git` (`-c core.hooksPath=/dev/null`); the reviewer ran clone, diff and publish under a global `core.hooksPath` holding 15 hooks and no client-side hook ran. M3-M11 fixed by e3d08b5 and bfea24a (credentials row in doctor, link syntax in `check`, `core.quotePath=false`, `git add -N` dies, symlinks under `.codeo`, the plugin-root exclusion in one awk pass, usage and changelog, the `_Footer.md` note, the tag sentence).

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| After a merge that changes `docs/`, `/codeo:close` offers to refresh the wiki and shows the diff | `skills/close/SKILL.md` step 13a, `tests/close-skill.test.sh`, `tests/wiki.test.sh` `touched_*` | met |
| With a yes the pages are pushed; with a no nothing is pushed | `publish_commits_and_pushes_when_confirmed`, `publish_without_confirmed_pushes_nothing`, `publish_refuses_pages_other_than_the_diff_showed`; the reviewer re-ran a refused push (exit 21, soft reset) and a clean republish | met |
| A merge that touches no `docs/` file does not trigger the step | `tests/wiki.test.sh` `touched_*` cases | met |
| The wiki has user-facing pages (Home, a quickstart, skills, troubleshooting) and a `_Sidebar` | `.codeo/overlays/wiki.md` lists the pages; `wiki.sh check` and `stage` require Home and `_Sidebar` | not yet checkable — nothing is generated yet |
| agy runs against a scratch copy and cannot modify the repo or the wiki clone; a test proves it with a stubbed agy | judged per Q2 (any change outside the scratch copy is detected and stops the step): the stub-agy cases cover the listed places, but N1 and N2 show two places the docs call watched that a change can reach unseen | not met — N1, N2 |
| With agy not installed, signed out or timed out, `/codeo:close` still completes with one `codeo:` line | close-19, `tests/close-skill.test.sh`, `tests/review-wiki.test.sh` | met |
| With no `.wiki.git` yet, the step says what to do and `/codeo:doctor` reports it | `clone_of_a_missing_wiki_says_so`, `tests/doctor.test.sh` (including the credentials case) | met |
| No published page states something `docs/` or the code contradicts | needs a real generated run and the engineer's review | not yet checkable — nothing is generated yet |
| `bash tests/run.sh` passes | `all cases passed`, exit 0, this round | met |

**Documentation check.** Untrue: docs/wiki.md says the diff of the tracked files is watched, but a `skip-worktree` or `assume-unchanged` flag hides an edit from the `status` and `diff` items (N1); it says the directory a global `core.hooksPath` names is watched, but one set through an `include.path` file is not read (N2); it says no git call on a wiki clone runs a hook, but a global `core.fsmonitor` command runs (N6); it says an inline code span is not read for links, but a double-backtick span and an indented code block are (N7); and docs/troubleshooting.md line 392 says `could not read Username`, `Authentication failed` and HTTP 401 read as `no wiki repository yet`, but doctor prints the separate credentials line, and the nested backticks around `gh auth setup-git` in that row break its rendering (N9). The watched list in docs/wiki.md otherwise matches the keys the code prints, one by one. No page in the diff says "now", "no longer" or an issue number about the system.

**Independent review** (opus, `QC review:`): no Critical, two Important, seven Minor; assessment "With fixes". It ran its experiments in scratch repositories with the global config pointed at scratch paths, and tested that publish needs `--confirmed` and the tree id, that no client-side hook runs on the clone under a global `core.hooksPath`, and that the plugin developed in place causes no false refusal.

**Findings**

- **N1 — blocking, `/codeo:implement`'s.** An edit to a tracked file is not detected after `git update-index --skip-worktree <file>` or `--assume-unchanged <file>` (reproduced here, exit 0): the `status` and `diff` items (scripts/wiki.sh ~938-939) read through the index, and `.git/index` flags are not watched. One ordinary git command hides the change, it does not target the detector, and the engineer's own `git status` then hides it too, so a changed script or Makefile would go unnoticed. The ruling is that a change outside the scratch copy is detected. Hash `git ls-files -v -s` (it shows the `h` and `S` flags and is stable under a stat refresh), or hash the content of every tracked file directly; add a stub-agy case for each flag.
- **N2 — blocking, `/codeo:implement`'s.** A global `core.hooksPath` set in a file the global config includes is not watched (reproduced here, exit 0): the `globalhooks` item reads `git config --global --get core.hooksPath` (scripts/wiki.sh ~963), which does not follow `include.path` for a named scope. Dotfile includes are common, and a hook planted there runs in all of the engineer's other repositories. Use `--includes` there (and check the other `--get` calls that name a scope); add a stub-agy case.
- **N3 — non-blocking, `/codeo:implement`'s.** A planted file can be hidden by a self-ignoring `.gitignore` inside the repository (`docs/sub/.gitignore` holding `*`, then `docs/sub/CLAUDE.md`) → exit 0. It fits the letter of "untracked files that git does not ignore", but docs/wiki.md justifies watching the global ignore file for the same reason. Hash the ignored `.gitignore` and `.gitattributes` files, or say in docs/wiki.md that this case is outside the list.
- **N4 — non-blocking.** Files inside an untracked nested git repository are not hashed (scripts/wiki.sh ~943): `ls-files -o` lists only `vendor/`, and the hash of a directory is "absent". Hash the directory's tree, or say so in the docs.
- **N5 — non-blocking (documentation).** The `refs`, `stash` and `.git/config` items are shared by every linked worktree, so a commit or a `push -u` in another worktree during `generate` gives exit 22; docs/wiki.md and docs/troubleshooting.md warn only about changes "in the checkout".
- **N6 — non-blocking (documentation untrue).** With an engineer's global `core.fsmonitor=<script>`, the script ran 30 times during clone, diff and publish; githooks(5) lists it as a hook. Add `-c core.fsmonitor=false` to `clone_git` and `clone_net_git`, or qualify the sentence.
- **N7 — non-blocking.** `check` refuses `[[` inside a double-backtick code span and an indented code block (exit 14), against docs/wiki.md ("an inline code span is not read for links"); scripts/wiki.sh ~395.
- **N8 — non-blocking.** `[[Home|Nope]]` passes `check` because either side may name a page, while GitHub links to the right-hand side, so a broken link is published. It matches the docs' own wording; the rule is looser than GitHub's.
- **N9 — non-blocking (documentation).** docs/troubleshooting.md line 392, as under the documentation check.
- **F7 (round 1), non-blocking:** four files outside the footprint (`docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`, `tests/skills.test.sh`), still the plan's to record.

Environment note, for the record: implement round 9's hook experiments left `[core] hooksPath = /tmp/tmp.PEEuc38qFU/h/hk` in the engineer's real global git config (it disabled every global hook and broke four `intake.test.sh` cases); the line was removed, and this pass's run left the config unchanged. The reviewer's experiments set `GIT_CONFIG_GLOBAL` to scratch paths.

A note for the next round: N1 and N2 are the same kind as M1 and M2 (a place git reads that the list names but the code reads through a narrower door). A scan of every `git config` call in `fingerprint_lines` for `--includes`, and of every index-reading item for flagged entries, would clear the class; the other items are small.

Reviewer questions set aside ("Declined to judge"): notes refs, `.git/info/grafts`, `objects/info/alternates` and sparse-checkout (not on the documented list, so the documented limit); already-ignored paths and `.claude/settings.local.json` (excluded in the docs); a process that outlives agy and acts after the check (documented); the engineer's own commit signing and credential helpers on publish; server-side hooks on a local bare remote (a file-transport artifact); case-insensitive page links; whether generated pages are true (none exist yet); the prose style of SKILL.md and the docs.

**Verdict: back to `/codeo:implement`.**

### Round 10 — 2026-12-10

Graded base: af7cb5595737773dfed72485bcb0baf3b2a3aec3

Sync: `sync-main: the branch already contains origin/main` (no `Behind:` line). Round 9's findings N1-N9 were re-checked by this pass.

**Commands run, with output**
- `scope.sh origin/main HEAD` → `suite.shell=true`.
- Build: suite `shell` build is `true` → exit 0.
- Test: `bash tests/run.sh` (suite `shell`) → `all cases passed`, `exit=0`. The engineer's global git config was identical before and after the run (`git config --global --get core.hooksPath` prints nothing).
- `overlap.sh 322` → no overlap; `overlap.sh --outside 322` → `docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`, `tests/skills.test.sh` (F7; the plan's to record).
- Overlay points `qc invariants-extra`, `qc wiki-rules` → exit 3 (none). No `$ENV_RESOURCE`, no invariants file.
- Read here: docs/troubleshooting.md lines 229-233 (N10) and the `check` jq filter at scripts/wiki.sh ~428 (N11).

**Round 9 findings** N1 (blocking in round 9) — fixed by c8f6ac6: an `index` item hashes `git ls-files -v -s` and the content of tracked files flagged `skip-worktree` or `assume-unchanged`; the reviewer set each flag before and during the run and edited the hidden file → exit 22. N2 (blocking in round 9) — fixed by c8f6ac6 and 4514cd6: the global `core.hooksPath` read follows `include.path`, `includeIf` and the XDG config; the reviewer saw exit 22 for a hook planted through a global include, an XDG include and a file created during the run. N3-N9 fixed by c8f6ac6 and 4514cd6 (the ignored-directory walk is bounded: about 1.0 s with a 2000-file `.venv` and a 2000-file `node_modules`, and churn in them does not refuse; list continuations are read for links; the right-hand side of `[[A|B]]` is the target; the fsmonitor and credentials rows).

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| After a merge that changes `docs/`, `/codeo:close` offers to refresh the wiki and shows the diff | `skills/close/SKILL.md` step 13a, `tests/close-skill.test.sh`, `tests/wiki.test.sh` `touched_*` | met |
| With a yes the pages are pushed; with a no nothing is pushed | `publish_commits_and_pushes_when_confirmed`, `publish_without_confirmed_pushes_nothing`, `publish_refuses_pages_other_than_the_diff_showed`; the reviewer ran clone, diff and publish under a global `core.hooksPath` with 8 marker hooks and a global `core.fsmonitor` command: publish without `--confirmed` or `--tree` exits 2, with the tree id it publishes, and no client hook ran on the clone | met |
| A merge that touches no `docs/` file does not trigger the step | `tests/wiki.test.sh` `touched_*` cases | met |
| The wiki has user-facing pages (Home, a quickstart, skills, troubleshooting) and a `_Sidebar` | `.codeo/overlays/wiki.md` lists the pages; `wiki.sh check` and `stage` require Home and `_Sidebar` | not yet checkable — nothing is generated yet |
| agy runs against a scratch copy and cannot modify the repo or the wiki clone; a test proves it with a stubbed agy | judged per Q2: the stub-agy cases and the reviewer's battery cover every place docs/wiki.md lists (hooks, global and XDG config and their includes, index flags, ignore and attributes files, the untracked and nested-repository files, `.codeo`, tags, the stash, the plugin root) and each ends in exit 22 with the right line; the documented exclusions stay silent | met |
| With agy not installed, signed out or timed out, `/codeo:close` still completes with one `codeo:` line | close-19, `tests/close-skill.test.sh`, `tests/review-wiki.test.sh` | met |
| With no `.wiki.git` yet, the step says what to do and `/codeo:doctor` reports it | `clone_of_a_missing_wiki_says_so`, `tests/doctor.test.sh` (including the credentials case) | met |
| No published page states something `docs/` or the code contradicts | needs a real generated run and the engineer's review | not yet checkable — nothing is generated yet |
| `bash tests/run.sh` passes | `all cases passed`, exit 0, this round | met |

**Documentation check.** docs/wiki.md's watched list matches the keys the code prints, and the reviewer found no listed place that an ordinary change leaves unseen. Two precision points are non-blocking (N13 below). docs/troubleshooting.md has one rendering fault (N10). No page in the diff says "now", "no longer" or an issue number about the system. Close step 13a states the lease-and-lock trade-off and skips the role guard, as ruled.

**Independent review** (opus, `QC review:`): no Critical, no Important, five Minor; assessment "with fixes" (the fixes it names are one-liners). It ran its experiments in scratch repositories with the global config pointed at scratch paths and ran `bash tests/run.sh wiki` (exit 0).

**Findings** — none blocking.

- **N10 — non-blocking, `/codeo:implement`'s (documentation).** docs/troubleshooting.md line 232: the entry heading "**The wiki step says the wiki has no repository.**" follows the previous entry's last bullet with no blank line, so Markdown renders it glued to that bullet; the file is also a wiki source. Add one blank line.
- **N11 — non-blocking, `/codeo:implement`'s.** scripts/wiki.sh ~428: the image-or-URL skip in `check` tests both sides of `[[label|Target]]`, so a `/` in the label (`[[See a/b|Missing]]`) skips the check and a broken link can be published; docs/wiki.md line 90 says only a link target containing `/` is skipped. Test the right side, and the left side only when the right is empty or starts with `alt=`. The engineer's diff review is the check that remains.
- **N12 — non-blocking.** `prose` in `check` (scripts/wiki.sh ~393-404) refuses some valid code with exit 14: a 4-backtick fence whose content holds a 3-backtick line, and an inline code span that wraps across a line. Rare; a regenerate passes.
- **N13 — non-blocking.** Files inside an untracked nested git repository are hashed with its `.git` (scripts/wiki.sh ~984-994), so `git status` or `git fetch` there during the run gives exit 22 with no edit; uncommon layout, a retry passes. Also docs/wiki.md lines 72-73 say every file the global config includes is watched, but an `includeIf` whose condition is false for the project is not, and the comment at ~1033 says git reads no relative `core.excludesFile` though it resolves one from the work tree root. Both need an existing conditional file or a hidden excludes file, so neither is an ordinary action; reword to "every file git reads for this repository" and fix the comment.
- **F7 (round 1), non-blocking:** four files outside the footprint (`docs/home-checkout.md`, `tests/inventory.test.sh`, `tests/review.test.sh`, `tests/skills.test.sh`), still the plan's to record.

Reviewer questions set aside ("Declined to judge"): an ignored project `.claude/` or an ignored `.venv` with no `.gitignore` of its own, files elsewhere on the machine and an agy that targets the detector (the documented limit); a UserPromptSubmit live-signal hook that could write `.codeo/active` if the engineer prompts during `generate` with no lock held (speculative, and the docs say not to act in the checkout during the window); filter drivers from global attributes (not hooks); a tag fetched by an IDE inside the window (documented); the truth of generated pages (none exist yet); retyping 1,400 hex digits for `--baseline-text` (a typo fails safe); the speed of `tree_hash` with a very large ignored tree when the plugin is developed in place (4.7 s); a dead `CLAUDE_PLUGIN_ROOT` fallback; `doctor.test.sh` not resetting `XDG_CONFIG_HOME` (it only reads).

Two criteria stay `not yet checkable` until the first real publish: the wiki's user-facing pages and that no page contradicts `docs/` or the code. The engineer's review of the first diff settles them; `/codeo:close` is told to decline the wiki offer for that first publish, which is run from the home checkout after the merge.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-10 — stopped at step 2: overlap with #326 raised as Q1 · cost: codeo 1.1.0 · 1m · opus-5-5 191k in + 1.1M cached / 3k out
- 2026-12-10 — round 1: four blocking findings, back to implement · cost: codeo 1.1.0 · 9m · opus-5-5 301k in + 3.3M cached / 26k out · sonnet-5-5 220k in + 3.5M cached / 7k out
- 2026-12-10 — round 2: two blocking findings (clone integrity, containment test), back to implement · cost: codeo 1.1.0 · 7m · opus-5-5 391k in + 2.8M cached / 28k out · sonnet-5-5 28k in + 1.2M cached / 5k out
- 2026-12-10 — round 3: two blocking findings (a replace ref hides pushed content from the diff; the containment criterion's evidence), ten non-blocking, back to implement · cost: codeo 1.1.0 · 8m · opus-5-5 474k in + 3.1M cached / 36k out · sonnet-5-5 131k in + 618k cached / 7k out
- 2026-12-10 — round 4: stopped at step 10, Q2 raised (the agy containment criterion) · cost: codeo 1.1.0 · 7m · opus-5-5 317k in + 2.3M cached / 31k out · sonnet-5-5 197k in + 658k cached / 4k out
- 2026-12-10 — round 4: Q2 answered (detect and refuse); two blocking findings (the detection, binding publish to the diff), back to implement · cost: codeo 1.1.0 · 1m · opus-5-5 29k in + 687k cached / 6k out
- 2026-12-10 — round 5: two blocking findings (the fingerprint trips on a web session's live-signal beat; a https-fetch ssh-push setup is refused), back to implement · cost: codeo 1.1.0 · 8m · opus-5-5 421k in + 3M cached / 40k out · sonnet-5-5 29k in + 887k cached / 6k out
- 2026-12-10 — round 6: stopped at step 10, Q3 raised (the close-time wiki step against the home-only role guard) · cost: codeo 1.1.0 · 8m · opus-5-5 490k in + 4M cached / 42k out · sonnet-5-5 122k in + 844k cached / 7k out
- 2026-12-10 — round 6: Q3 answered (the close skips the wiki role guard); two blocking findings (the close-time wiki step is refused in issue checkouts; the fingerprint check passes an unreadable baseline), back to implement · cost: codeo 1.1.0 · 9m · opus-5-5 490k in + 4M cached / 42k out · sonnet-5-5 131k in + 1.4M cached / 12k out
- 2026-12-10 — round 7: one blocking finding (the skill's step 4 names the baseline after the generate it must precede), six non-blocking, back to implement · cost: codeo 1.1.0 · 7m · opus-5-5 357k in + 4.2M cached / 43k out · sonnet-5-5 29k in + 649k cached / 5k out
- 2026-12-10 — round 8: two blocking findings (the fingerprint does not watch the hooks git runs or the global ignore file; the fresh clone runs a global hook), nine non-blocking, back to implement · cost: codeo 1.1.0 · 10m · opus-5-5 210k in + 6.3M cached / 58k out · sonnet-5-5 176k in + 585k cached / 7k out
- 2026-12-10 — round 9: two blocking findings (a tracked-file edit hidden by skip-worktree or assume-unchanged; a global hooksPath set through an included config file is not watched), seven non-blocking, back to implement · cost: codeo 1.1.0 · 11m · opus-5-5 306k in + 6.1M cached / 47k out · sonnet-5-5 154k in + 865k cached / 7k out
- 2026-12-10 — round 10: no blocking finding, four non-blocking, clear · cost: codeo 1.1.0 · 8m · opus-5-5 394k in + 5M cached / 43k out · sonnet-5-5 27k in + 498k cached / 4k out
