# Issue #322 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/322 |
| Branch | `docs/322-add-user-facing-github-wiki` |
| Updated | 2026-12-09 |

## Where this stands

Round 3 answered `qc.md` round 2: G1-G13 are fixed and reviewed. Round 2 answered round 1 (F1-F12). Task 10 stays the engineer's: it needs the merged skill and a run in the home checkout. Nothing is open. The next step is `/codeo:qc`.

## Questions

None. The overlaps with #294, #325 and #326 were answered at plan time (Q9-Q12); `overlap.sh` still lists #326's `tests/fixtures/agy/*` and `tests/review.test.sh`, which Q12 covers.

## Notes

- Rebased/merged: `sync-main.sh` merged origin/main twice with no conflict. It also changed on main: `docs/setting-up.md` (#294); this branch's one-clause edit there merged cleanly.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-09-user-facing-wiki-322.md` |
| Tasks | 1-9 complete; 10 is engineer-only |
| Build | suite `shell` build is `true`: ran, exit 0 |

**Built:**
- `scripts/wiki.sh` (verbs settings, status, stage, generate, check, clone, diff, publish, clean, touched), the `wiki` point of `scripts/review.sh` plus `review.sh refuses`, `github.sh pr files`, `lib/wiki/*`.
- `/codeo:wiki` (`skills/wiki/SKILL.md`, rules wiki-01..05), step 13a of `/codeo:close` (rule close-19), the `wiki` doctor row, config keys `wiki` and `wiki.publish`, extension points `wiki/role-guard` and `wiki/pages`, `wiki` as a home-only role entry (container files restamped), this repository's overlay and `"wiki": {"publish": true}`.
- Tests: `tests/wiki.test.sh`, `review-wiki`, `wiki-skill`, `agy-fixtures`, additions to `close-skill`, `agy-cue`, `role`, `role-guard`, `doctor`, `github`, `readme`, `inventory`.

**Documentation changed:** `docs/wiki.md`, `skills.md`, `skills-inventory.md`, `review-engine.md`, `handoff.md`, `home-checkout.md`, `setting-up.md`, `troubleshooting.md`, `extension-points.md`, `configuration.md`, `README.md`, `changelog.d/322.md`.

**Deviations from the plan:**
- Extra rule `wiki-05` (the role-guard refusal has no override).
- `wiki.sh check` stops reading `pages.md` at a `## Guidance` heading so regeneration notes cannot allow a page name.
- The final review found that `review.agy.repoContext: true` would export the committed tree for the wiki point; the point now forces it off (test added).
- A `**wiki.**` entry in `docs/troubleshooting.md` and a twenty-sixth check in `tests/readme.test.sh`.
- `skills/wiki/SKILL.md` step 9 ends with the closing block, as `tests/closing-block.test.sh` requires.

**Left for the engineer (Task 10):** save a first page in the wiki editor so `<repo>.wiki.git` exists; sign agy in on their machine; run `/codeo:wiki` once and answer its offer. Not run here: a live agy call on the finished skill and any push to the wiki.

**Checks run:** whole `bash tests/run.sh` after the final merge: all cases passed. Minors the task reviews left (see the SDD ledger) are non-blocking.

### Round 2 — 2026-12-10

(send-back from qc.md round 1)

| | |
|---|---|
| Commit | `37c970b` fix(wiki): fix the QC round 1 findings in the wiki scripts, skills and docs |
| Build | suite `shell` build is `true`: ran, exit 0 |
| Review | task review: spec ✅ for F1-F12 and every minor, no Critical or Important finding |

**Fixed** (each with a test written first):
- F1: step 13a of `/codeo:close` reads `${CLAUDE_PLUGIN_ROOT}/skills/wiki/SKILL.md`.
- F2: `<clone>`, `<stage>` and `<scratch>` are three sibling `mktemp -d` directories in `skills/wiki/SKILL.md`; step 9 and close 13a clean all three.
- F3: `wiki.sh manifest <stage>` builds the list `generate` sends (one shared list-builder); the skill's step 3 calls it, so `--fresh` shows its manifest.
- F4: `wiki: no change` is exit 3 in `diff` and `publish`; a failed commit stays exit 1; `diff` no longer reads an unexpected git failure as no change.
- F5: `check` refuses an answer that lacks a listed page; `stage` refuses a page list over eight names.
- F6: `touched` excludes the configured plansDir.
- F8: `require_clone` refuses a local `pushurl`, `core.hooksPath` or a non-sample hook.
- F9-F12: four documentation sentences corrected.
- Minors: nested skill files, missing `iconv`, the manifest printed once, folded YAML descriptions, `clean`'s message.

**Deviations:** `tests/agy-cue.test.sh` changed to pin `wiki.sh manifest <stage>` in the wiki skill's step 3; `touched` in the root-as-docs case still excludes a literal `plans/`. F7 (three files outside the footprint) is the plan's to record, not changed here.

**Deferred minors from the task review:** an empty-string `plansDir` makes `touched` never fire; `require_clone` is a deny-list and does not refuse other local-config keys (`core.fsmonitor`, `core.sshCommand`, `url.*.insteadOf`); `diff_with_nothing_changed_exits_one` keeps its old name; docs say "outside `plans/`" for the root-as-docs case; one `touched` combination is untested.

**Checks run:** whole `bash tests/run.sh` by the implementer after the last change: all cases passed, exit 0.

### Round 3 — 2026-12-10

(send-back from qc.md round 2)

| | |
|---|---|
| Commits | `6356699` (G1-G13), `c658fbd` (branch and non-page changes), `d9344dd` (`-z` parsing) |
| Build | suite `shell` build is `true`: ran, exit 0 |
| Review | task review of `6356699`: all of G1-G13 ✅; scoped re-reviews of the two follow-ups |

**Fixed** (each with a test written first):
- G1: `diff` and `publish` ask the remote for its head (`ls-remote --symref origin HEAD`) and require the clone's `HEAD` to equal it and the clone to be on the branch the remote's `HEAD` names; the clone's config is read with `--includes` and accepted only from an allow-list; `publish` pushes `HEAD:refs/heads/<that branch>`; a clone with changes beyond top-level `*.md` pages (both sides of a rename, read from `git status -z`) is refused; `diff` prints page text whatever the clone's attributes say.
- G2: a stub agy commits into a sibling `tmp.*` clone during a real `generate`, and `diff` and `publish` then refuse with the remote unchanged; direct tests for a planted commit, `pushInsteadOf`, `include.path`, another branch, and non-page files.
- G3: `clone` exits 20 only when git says the repository was not found; other failures exit 1 with git's line; `status` reports `unknown` for them. G4: `codeo:` lines for failed `git archive` and `git add`. G5, G6, G10, G11: documentation corrected. G7: `_Sidebar` counts toward the cap of eight. G8: an empty plans directory guard. G9: control characters in page content other than tab and newline are refused. G12: test renamed. G13: skill steps 0 and 1 name step 9.

**Deviations:** `tests/doctor.test.sh` changed because it relied on any `ls-remote` failure reading as missing. The G8 test passes without the fix (the plans-directory lookup falls back to `docs/plans` for an empty value); the guard is fixed regardless.

**Deferred minors:** CRLF in page content is refused instead of normalised; a remote that moves between the head check and the push is rejected by the push (exit 21) and the commit undone; `clone` of an empty remote reports a generic line; from round 2, the empty-plansDir test does not discriminate.

**Checks run:** whole `bash tests/run.sh` by the implementer after each commit: all cases passed, exit 0.

## Log

- 2026-12-09 — implemented plan Tasks 1-9; Task 10 left to the engineer · cost: codeo 1.1.0 · 0m · sonnet-5-5 15k in + 608k cached / 3k out
- 2026-12-10 — round 2: QC round 1 findings fixed · cost: codeo 1.1.0 · 20m · sonnet-5-5 249k in + 7.5M cached / 45k out
- 2026-12-10 — round 3: QC round 2 findings fixed · cost: codeo 1.1.0 · 53m · sonnet-5-5 315k in + 16.2M cached / 83k out
