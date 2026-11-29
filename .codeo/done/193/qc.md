# Issue #193 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/193 |
| Branch | `docs/193-close-179-182-qc-leftovers` |
| Updated | 2026-11-28 |

## Where this stands

Round 1 is written: clear, forward to `/codeo:close`. Q1 (overlap with #220) was answered: proceed and coordinate.

## Questions

### Q1 — #220 overlaps on `glob:tests/install.test.sh` (and `tests/install.test.sh`): how to proceed?

**Why it matters:** `overlap.sh 193` printed `220	glob:tests/install.test.sh` and `220	tests/install.test.sh`. #220 (branch `fix/220-make-shell-tests-deterministic-under`, assignee kbajpai, step `init (working)` per `inflight.sh`, its plan dossier waiting for `/codeo:implement`) now has a footprint that lists `tests/install.test.sh`. This branch edits that file's `t_latest_installed_without_version` (lines 518-523, `5e772e4`). #220's own dossier says it changes one pipeline at line 1686, about 1,100 lines away, and it has already recorded `beside #193 — tests/install.test.sh (Q6)` on its side. Overlaps are settled per dossier, so this one has to be raised here too.

There is one related point that does not change the answer. #220 will add `tests/pipefail-safe.test.sh`, which checks every `tests/*.sh`. This branch adds `tests/fixtures/pipefail-safe/flagged.sh`, a file that exists to hold the bad forms. If #220's check globbed recursively it would flag that fixture, but `tests/*.sh` does not reach `tests/fixtures/`. Whichever branch merges second runs the whole suite, and that run shows it.

*Proceed and coordinate* grades this branch as it stands; the second branch to merge picks up the other's lines in a file they share. *Sequence after #220* holds this verdict until #220 merges. *Re-scope* would drop Task 7 (F2) from this pull request.

**Options:** proceed and coordinate (recommended: the edits are about 1,100 lines apart, and #220 already chose the same on its side) · sequence after #220 · re-scope.

**Answer:**
Proceed and coordinate. (The engineer's reply in the conversation, 2026-11-28: "go with your pick", taking the recommended option.)

## Notes

- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths `.codeo/193/*.md`, `README.md`, `changelog.d/193.md`).
- `overlap.sh --outside 193`: no output, exit 0.
- `overlay.sh qc invariants-extra` and `qc wiki-rules`: exit 3 (none).
- No invariants file and no shared environment are configured.

## Outcome

### Round 1 — 2026-11-28

Graded base: ca8683f9c24fba677f5f05ecdc2979f5fcf893f1

Sync: `sync-main: the branch already contains origin/main` (exit 0), so no `Behind:` line. `overlap.sh 193` printed #220's `glob:tests/install.test.sh`; Q1 (answered: proceed and coordinate) settled it, and the rerun printed nothing. `overlap.sh --outside 193`: nothing, exit 0.

`scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/193/*.md`, `README.md`, `changelog.d/193.md`). No `deploy=` line: no environment is configured.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh`: `all cases passed`, exit 0.

**Mutation check of the new pins.** The new `tests/readme.test.sh` run against the pre-change `README.md` and `docs/home-checkout.md` (copied from `485dc11` into a scratch copy of `HEAD`, outside this checkout) printed 17 `FAIL` lines: `start-here` (send-back, background watch), `lock-entry` (diverged, "more than one `init.md`", archived), `updating`, `home-checkout`, and `doctor-skips` for `codename`, `gh-scopes`, `board`, `suites` and `containers` on both pages. The `found 0` pin (H3) passes on the old text, as the plan expected, because the sentence was already right; the guard now fails if that sentence loses its advice. `hits.awk` over `flagged.sh` gives 6 hits, over `clean.sh` 0, over `tests/readme.test.sh` 0.

| Criterion | Verdict | Settled by |
|---|---|---|
| Each finding above is fixed, or recorded in the dossier with the reason it is not | met — H1, I2 (`README.md:524`), H2 (`:27`), H3, J3 (`lock-entry`), G4 (`setup-steps`), I1 (`:658`), J1 (`pipefail-safe`), J2 (`docs/home-checkout.md:99`), F1 (`:173`, `:562`), F2 (`tests/install.test.sh`); F3 closed by `changelog.d/193.md` per Q1 of `plan.md` | the diff; the mutation check above |
| The README lock entry's wording agrees with what `scripts/lock.sh` prints and counts | met — "the branch `HEAD` is on and `origin/<branch>` have diverged" matches `$current` (`lock.sh:313`); "several live dossiers or, when none is live, several archived … that the base branch does not have yet" matches `find_issue` (`lock.sh:57-65`) | `lock-entry` pins; reading `lock.sh` |
| `README.md:27` is true after a review send-back and with the background watch | met — step 6 names both and still says `/codeo:close` and "again" | `start-here` pins; `skills/close/SKILL.md:344-361` |
| The README skip wording for an unusable config names every check `scripts/doctor.sh` skips | met — all six `skipped: config is unusable` reports (`doctor.sh:49, 84, 102, 145, 172, 280`) are named on both pages, and the `ruleset` `baseBranch` variant; the silent skip of `priority-labels` is F4 below | `doctor-skips` check, which reads the names out of `doctor.sh` |
| `docs/home-checkout.md:49` reads "on any exit other than 0 and 1" | met — now at `:99` | `home-checkout` pin |
| The `pipefail-safe` guard catches the forms in J1 and no longer flags the correct code listed there | met — six flagged forms, eight correct forms, 6 and 0 hits; the reviewer's extra probes agree | `pipefail-safe-self` self-check |
| The lock-entry check does not depend on GNU sed's `\n` | met — `sentences()` splits with `awk` (`tests/readme.test.sh:224`); no `sed 's/\. '` remains | reading the diff; `grep` |
| `t_latest_installed_without_version` no longer treats v1.0.9 as the latest release | met — tags v1.0.11 and v1.0.12, expects v1.0.12 | `tests/install.test.sh`; `bash tests/run.sh` |
| The test suite passes | met — `all cases passed` | `bash tests/run.sh` |

**Documentation.** The pages the plan named are the ones the diff changed: `README.md` (step 6, the `/codeo:setup` paragraph, the stuck-lock entry, the `config.` entry, the *Updating* superpowers sentence) and `docs/home-checkout.md`. No page describes the corrected sentences elsewhere (`docs/handoff.md:57` says "when the two have diverged" of the same TODO, which is true as written). No issue number, "now" or "no longer" was added to a page. No `wiki-rules` or `invariants-extra` overlay exists.

**Independent review** (opus, given the criteria and the code only): no Critical and no Important issue; its own words were "Ready to merge: With fixes", and every fix it names is wording or a comment, classified below. It checked the guards by mutating a scratch copy: dropping `board` from both skip sentences, reverting the "diverged" wording, dropping "archived", turning the `found 0` advice into "run init", reverting the home-checkout sentence, and appending a `| grep -F -q` to the test file each made the right check fail.

**Findings** (all scoped to this diff):
- **F1 — non-blocking, `/codeo:implement`'s.** `README.md:173` says "the checks that read the config also fail", but `priority-labels` (`doctor.sh:122`, needs a usable config) prints nothing instead of failing, and `schema` can still report `ok`. The six it lists are exactly the six that print `skipped: config is unusable`, which is what F1 of #182 named. A reader with `issue.priority: true` and a `TODO-set-me` value gets no `priority-labels` line and no page says why.
- **F2 — non-blocking, `/codeo:implement`'s.** `README.md:562` says `skipped: baseBranch is not set` "when it is the base branch" under "Until you do". That holds for a `TODO-set-me` `baseBranch`; a missing `.baseBranch` key prints `skipped: config is unusable` (`doctor.sh:142-146`). The old sentence had the same ambiguity; "when `baseBranch` is still `TODO-set-me`" is exact.
- **F3 — non-blocking, `/codeo:implement`'s.** `tests/fixtures/pipefail-safe/hits.awk` reads each physical line alone, so a line inside a multi-line quoted string or a heredoc body can be flagged; it misses `|&`, `| command grep -q` and `| sudo grep -q`, and flags `grep -e -q x`. None is a J1 form and none occurs in `tests/readme.test.sh`. The header comment (lines 4-7) says nothing of the multi-line cases.
- **F4 — non-blocking, `/codeo:implement`'s.** `README.md:27`, "when you accept its background watch": "its" reads as the send-back's, not `/codeo:close`'s; the watch is also unavailable when the lock's `host` is `web` and is offered a second time after an approval. Loose, not false.
- **F5 — non-blocking, `/codeo:implement`'s.** `changelog.d/193.md` lists three guards; the change also adds the `doctor-skips` check and new assertions in `start-here`, `updating` and `home-checkout`. Incomplete, not untrue.
- Recaps of the plan's own accepted minors (the first-lazy-line limit of `setup_layout_problems`, `sentence_with` returning every matching sentence, the ascending tag order of the install test) stand as the plan and `implement.md` recorded them.

Nothing was filed with `/codeo:issue`; the findings above are for `/codeo:triage`, which collects them once the dossier is archived. None is blocking.

No shared environment is configured: nothing to lease, deploy or release.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-11-28 — Q1 raised (overlap with #220), stopped at step 2 · cost: 1m · opus-5-5 293k in + 657k cached / 1k out
- 2026-11-28 — qc round 1: build and suite pass, nine criteria met, five non-blocking findings, verdict clear · cost: 5m · opus-5-5 93k in + 1.2M cached / 13k out · sonnet-5-5 33k in + 2.3M cached / 6k out
