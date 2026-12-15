# Issue #439 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/439 |
| Branch | `fix/439-fix-image-verify-test-sh` |
| Updated | 2026-12-15 |

## Where this stands

Round 4 is done: `qc.md` round 3's blocking finding F1 is fixed in commits `f44910e` and `df96b32`, as Q1 (a) decided, and F3's wording is corrected with it. Rounds 1-3 stand. Nothing is open. Next: `/codeo:qc`.

## Questions

### Q1 — Does the guard read a pipe inside a double-quoted `"$(…)"`, or do we document that it does not?

**Why it matters:** `qc.md` round 3's blocking finding F1. `strip()` in `tests/fixtures/pipefail-safe/hits.awk` blanks everything between double quotes, so `assert_eq a b "$(p | awk '/x/{print; exit}')"`, `[[ "$(p | sed 3q)" == x ]]` and `echo "$(p | awk '{ exit }')"` are not flagged, while the unquoted `x=$(p | awk …)` is. That is how the repository usually captures output (45 lines in 17 test files; none is an early-exiting `awk` or `sed` today). Acceptance criterion 3 says a scan fails when such a pipe is added, and `CONTRIBUTING.md:39` says the test does so with no caveat. The answer decides whether this round changes the scanner (and its fixtures) or only three comments and one paragraph, and so how likely another review round finds an edge in new code.
**Options:**
- **(a) Scan it (recommended).** When `strip()` meets `$(` inside a double-quoted string it hands the text up to the matching `)` to the same pipeline check as code, tracking quotes and nesting inside it, and blanks only the rest of the string. Fixtures: the three forms above go in `flagged.sh` (count 13 to 16, `only=hard` 11 to 14) and the self-check sample; one clean case (`"$(p | awk '{ print }')"`) goes in `clean.sh`. Criterion 3 then holds for the usual form. Cost: about 20 lines of awk with a quote stack, and the most room for an edge case nobody has probed (backticks, `$((…))`, an escaped `\"`), which stay in `Limits:`.
- **(b) Document it.** The `Limits:` comments in the three files and `CONTRIBUTING.md:39` say a pipe inside a double-quoted `"$(…)"` is not read, and the reason is recorded here and in `changelog.d/439.md`: a lexical scanner cannot read nested shell quoting reliably, and the safe form (`producer > file` or a here-string) is what `CONTRIBUTING.md` already prescribes. No scanner change; criterion 3 holds only for bare and unquoted forms, on the "or the issue records why that is not worth guarding" clause.

Either way this round also corrects the `Limits:` wording on `exit` (QC's F3: the check is the text `exit`, not a whole word), since it is the same three comments. F2, F4, F5 and F6 stay recorded as non-blocking and are not touched.

**Answer:**
Option (a) (the engineer, in the conversation, 2026-12-15, "Q1 - (a)"): scan the text of a double-quoted `$(…)` as code; criterion 3 then holds for the usual capture form.

## Notes

- 2026-12-15 — No shared environment is configured, so no lease was taken or deployed. The plan's `skill:cleanup` lease (taken by `/codeo:plan`) is still held until QC's clear verdict.
- 2026-12-15 — Full `bash tests/run.sh` exited 1 on one case only: `tests/wiki-fingerprint.test.sh` (`fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`), the timing flake #420 names, out of scope for this issue. The file is unchanged on this branch and `bash tests/run.sh wiki-fingerprint` passes on its own.

## Outcome

Built the plan's seven tasks. Commits: `0db685b` guard (Task 2), `de0d41c` `agy_comment` and the `fpr` statement in `tests/image-verify.test.sh` (Task 3), `c88d28a` `tests/pins.test.sh` (Task 4), `0b497de` `tests/cleanup-skill.test.sh` (Task 5), `3ff3bd9` `CONTRIBUTING.md`, `changelog.d/439.md` and two wording fixes in `tests/pipefail-safe.test.sh` (Task 6), `45dc7d3` one clause in the guard's `Limits:` comments. Tasks 1 (baseline) and 7 (verification) write no code.

**What changed.** `agy_comment` is one `awk` over the file, with no pipe and no `tac`. `hits.awk` flags a pipeline ending in an `awk` with `exit` outside `END` or a `sed` with a `q` command (`only=quiet` is now `only=hard`); `tests/pipefail-safe.test.sh` uses it over every test file, and the three `producer | awk … exit` statements in `tests/image-verify.test.sh:168`, `tests/pins.test.sh:508` and `tests/cleanup-skill.test.sh:140-141` no longer close a pipe early.

**Documentation changed:** `CONTRIBUTING.md`'s pipefail paragraph; the `Limits:` comments in `hits.awk`, `tests/pipefail-safe.test.sh` and `tests/readme.test.sh`. No other page moves.

**Build result:** the `shell` suite's `build` is `true`; it exits 0.

**Proofs run by this skill** (QC re-grades them): `agy_comment` output for the three Dockerfiles is byte-identical to the pre-change baseline; `bash tests/pipefail-safe.test.sh` and `bash tests/readme.test.sh` print `all cases passed`; 200 runs of `tests/image-verify.test.sh`, 16 at a time, gave 0 failures (the unfixed file also passes on this machine, so the structural proof is the guard).

**Deviations from the plan:** (1) Task 6 carried two wording fixes in `tests/pipefail-safe.test.sh` (the scan's failure message and the `pipefail_hits` comment) that Task 2's review parked as minors; the file is in the plan's File Structure. (2) A final commit `45dc7d3` adds "an awk or sed program that spans several lines is not read" to the three `Limits:` comments, from the whole-branch review's minor 1. (3) Task 1 and Task 7 were run by the controller, and Tasks 4-5 were one batched dispatch.

**Deferred minors (whole-branch review, not fixed):** `| { awk … }`, `| (awk …)`, `| env awk` and `| command awk` consumers are not seen (the `Limits:` text covers `command grep` and `sudo grep` only); the "4 kB" in `CONTRIBUTING.md` is the atomic-write size, the kernel pipe buffer is larger, so the sentence errs on the safe side; one sentence in `CONTRIBUTING.md` reads awkwardly and does not say that `exit` inside `END` is exempt. BSD awk and gawk were not run here (only mawk is installed); the `macos` CI job runs `hits.awk` on BSD awk.

### Round 2

2026-12-15
(send-back from close.md round 2)

Checked both of Copilot's inline comments on `tests/fixtures/pipefail-safe/hits.awk` against the code before acting (`superpowers:receiving-code-review`); both held, and a probe reproduced them: `p | awk -v APPEND=1 'APPEND { print; exit }'` was not flagged, and `p | sed 'a q'` and `p | sed '1i q'` were. `sync-main.sh` said the branch already contains `origin/main`; `overlap.sh 439` printed nothing; `base-moved.sh` exit 0.

**What changed.** Commit `a510bbd`, one sonnet implementer, test-first (RED then GREEN): (1) the `END` exemption in `marks()` now needs a non-identifier character before `END`, so `APPEND` no longer hides an `exit`; (2) the text of a sed `a`, `i` or `c` command is dropped before `q` is looked for, so `sed 'a q'` and `sed '1i q'` are clean. `flagged.sh` gains the `APPEND` line (ten statements, eight under `only=hard`), `clean.sh` gains `sed 'a q'` and `sed '1i q'`, the self-check sample gains one flagged and four clean lines (twelve flagged), `readme.test.sh` expects `flagged.sh:10`, and the three `Limits:` comments name both changes.

**Documentation changed:** the `Limits:` comments in `hits.awk`, `tests/pipefail-safe.test.sh` and `tests/readme.test.sh`. No page under `docs/` moves.

**Build result:** the `shell` suite's `build` is `true`; it exits 0.

**Proofs run by this skill:** `bash tests/pipefail-safe.test.sh` and `bash tests/readme.test.sh` print `all cases passed`; an 8-line probe file flags exactly the expected lines; `hits.awk` in `only=hard` mode finds nothing in `image-verify.test.sh`, `pins.test.sh` or `cleanup-skill.test.sh`. A sonnet task reviewer approved spec and quality with no Critical or Important findings, and found nothing the old code flagged that is now hidden except `sed 'a foo;q'`-style text, which is correct. The full suite is `/codeo:qc`'s.

**Deviations from the plan:** none. The brief said "four files" but named five; all five are in the plan's File Structure.

**Deferred minors:** the `Limits:` comments now carry two long lines each, unwrapped (cosmetic); a multi-line `a`/`i` text is not read, which is the existing multi-line limit.

### Round 3

2026-12-15
(send-back from close.md round 4)

Checked the three Copilot comments on `tests/fixtures/pipefail-safe/hits.awk` against the code before acting (`superpowers:receiving-code-review`); all three held and were reproduced: `p | sed '/s/q; /x/p'` and `p | awk '$0 == "END {" { print; exit }'` were not flagged, and `value=$(producer | sed -n 3q)` was not flagged while the bare `producer | sed -n 3q` was. `sync-main.sh` said the branch already contains `origin/main`; `overlap.sh 439` printed nothing.

**What changed.** Commit `9f2f07f`, one sonnet implementer, test-first (RED then GREEN): (1) `s` and `y` sed commands are cut only at a command start (after `;`, `{`, `}`, `!`, an address or the start) by a new `cut()` helper, and `/…/` addresses are removed after that, so `/s/q` keeps its `q`; (2) awk string literals are blanked before `exit` and `END` are looked for, so `"END {"` no longer hides a real `exit`; (3) a `)` after `3q` is accepted, so `$(… | sed -n 3q)` is flagged. `flagged.sh` gains the three statements (thirteen, eleven under `only=hard`), `clean.sh` gains `sed -n '/s/p;s/a/q/'` and `awk 'END { print "}"; exit }'` (still 0), the self-check sample flags fifteen, `readme.test.sh` expects `flagged.sh:13`, `pipefail-safe.test.sh` expects `flagged.sh:11`, and the three `Limits:` comments carry one new sentence.

**Documentation changed:** the `Limits:` comments in `hits.awk`, `tests/pipefail-safe.test.sh` and `tests/readme.test.sh`. No page under `docs/` moves.

**Build result:** the `shell` suite's `build` is `true`; it exits 0.

**Proofs run by this skill:** `bash tests/pipefail-safe.test.sh` and `bash tests/readme.test.sh` print `all cases passed`; a 22-line probe file flags exactly the expected lines; `hits.awk` in `only=hard` mode finds nothing in the existing test files except the guard's own sample. A sonnet task reviewer approved spec and quality with no Critical or Important findings; it compared old and new on 49 statements: the three cases are newly flagged, `awk '{ print "exit" }'` and `awk '$1=="exit"'` are no longer flagged (correct), and everything else is unchanged. The full suite is `/codeo:qc`'s.

**Deviations from the plan:** none. The CI run in flight on the send-back commit was cancelled at the engineer's request before this round's push.

**Deferred minors:** (1) a `"` inside an awk regex literal pairs with the next `"`, so `p | awk '{ if ($0 ~ /"/) exit; print "a" }'` is no longer flagged (it was before); rare and not in the Limits yet. (2) A multi-line sed program is not read (existing limit). BSD awk and gawk were not run here; the reviewer read the code for portability.

### Round 4

2026-12-15
(send-back from qc.md round 3)

Checked F1 against the code before acting (`superpowers:receiving-code-review`): it held. `strip()` blanked everything between double quotes, so `assert_eq a b "$(p | awk '/x/ { print; exit }')"`, `[[ "$(p | sed 3q)" == x ]]` and `echo "$(p | awk '{ exit }')" > out` were not flagged. `sync-main.sh` said the branch already contains `origin/main`; `overlap.sh 439` printed nothing. The choice between scanning and documenting was Q1; the engineer answered (a), scan it.

**What changed.** Two commits, each by a sonnet implementer, test-first (RED then GREEN). `f44910e`: a new `subend()` finds the `)` that closes a double-quoted `$(…)`, and `strip()` reads the text inside as code. The task reviewer approved the spec and found two regressions in that design: the ` ; ` it spliced in after a substitution made `early()` cut the segment, so `p | grep "$(f)" -q` and an `exit` after a `$(…)` in a double-quoted awk program stopped being flagged; and `subend()` did not skip a nested `$(…)` inside a double-quoted string, so nested quotes could desynchronise it. `df96b32` fixes both: `strip()` blanks the substitution in the statement and pushes its stripped text to `subs[]`; a new `report()` checks the statement and then each pushed text as a statement of its own and prints one hit per statement; `subend()` skips a nested quoted `$(…)` as a unit. `flagged.sh` now holds nineteen statements (seventeen under `only=hard`) with the three F1 forms, `grep "$(f)" -q`, an awk program with an `exit` after a `$(…)`, and the nested form; `clean.sh` holds three more correct forms and still gives 0; the self-check sample flags twenty-one statements; the pairs are `flagged.sh:17` (`pipefail-safe.test.sh`) and `flagged.sh:19` (`readme.test.sh`). F3: the `Limits:` wording now says the check is the text `exit` anywhere in the program, identifiers and `/regex/` included; the three `Limits:` comments say a double-quoted `$(…)` is read as a statement of its own, and backtick substitutions and `$((…))` are not read. `CONTRIBUTING.md` line 39 says the test also reads a pipe inside a double-quoted `"$(…)"`.

**Documentation changed:** `CONTRIBUTING.md`'s pipefail paragraph; the `Limits:` comments in `hits.awk`, `tests/pipefail-safe.test.sh` and `tests/readme.test.sh`. No other page moves.

**Build result:** the `shell` suite's `build` is `true`; it exits 0.

**Proofs run by this skill:** `bash tests/pipefail-safe.test.sh` and `bash tests/readme.test.sh` print `all cases passed`; `awk -v only=hard -f hits.awk` over every other `tests/*.test.sh` and `tests/fixtures/*-lib.sh` prints nothing; the 22-line probe file from round 3 and the QC probe file flag exactly the expected lines. The task reviewer's 58-statement scratch files, scanned with the scanner before this round and with `df96b32`: nothing flagged before is missed now, and every statement newly flagged contains an early-exit `awk` or `sed` or a `grep -q` inside a quoted `$(…)`. The second commit had no second reviewer pass: its check is that comparison. The full suite is `/codeo:qc`'s.

**Deviations from the plan:** none. F2 (a `sed` program containing the text `exit`), F4 (env or command prefixes), F5 (stale figures in the plan document) and F6 (a `"` inside an awk regex literal) stay recorded as non-blocking and are untouched. BSD awk and gawk were not run here; mawk only.

## Log

- 2026-12-15 — implemented: seven tasks, build exit 0 · cost: codeo 1.1.1 · 31m · sonnet-5-5 392k in + 9.7M cached / 48k out · time: model 24m25s · tools 6m26s · network 0m00s · engineer 0m00s · idle 0m00s · wall 30m51s · on linux-x86_64
- 2026-12-15 — implemented send-back round 2 (Copilot, 2 comments), build exit 0 · cost: codeo 1.1.1 · 2m · sonnet-5-5 294k in + 3.8M cached / 17k out · time: model 2m16s · tools 0m16s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m32s · on linux-x86_64
- 2026-12-15 — implemented send-back round 3 (Copilot, 3 comments), build exit 0 · cost: codeo 1.1.1 · 4m · sonnet-5-5 129k in + 4.4M cached / 25k out · time: model 3m03s · tools 0m30s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m33s · on linux-x86_64
- 2026-12-15 — implement round 4: Q1 raised (send-back from qc.md round 3, F1) · cost: codeo 1.1.1 · 1m · sonnet-5-5 25k in + 931k cached / 3k out · time: model 0m25s · tools 0m09s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m34s · on linux-x86_64
- 2026-12-15 — implemented send-back round 4 (qc.md round 3, F1 per Q1 (a)), build exit 0 · cost: codeo 1.1.1 · 6m · sonnet-5-5 195k in + 5.2M cached / 44k out · time: model 5m33s · tools 0m23s · network 0m00s · engineer 0m36s · idle 0m00s · wall 6m32s · on linux-x86_64
