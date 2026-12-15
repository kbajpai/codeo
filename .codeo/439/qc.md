# Issue #439 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/439 |
| Branch | `fix/439-fix-image-verify-test-sh` |
| Updated | 2026-12-15 |

## Where this stands

Round 2 is written (after the Copilot send-back, `close.md` round 2) and the verdict is clear: no blocking finding. Next: `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-15 — Pre-existing, outside this diff: `scripts/inflight.sh:128` has the same hazard the guard now catches in tests (`printf '%s\n' "$text" | awk '… exit'` under `set -euo pipefail`, over a dossier's text). Promised later work, no issue number: file it with `/codeo:issue` ("make inflight.sh's `touched_of` read its dossier text without a closing pipe").

## Outcome

### Round 1 — 2026-12-15

Graded base: e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`; no `Behind:` line. `overlap.sh 439` printed nothing (exit 0); `overlap.sh --outside 439` printed nothing (exit 0), so the branch changed nothing outside the plan's footprint.

**Scope** (`scope.sh origin/main HEAD`, exit 0): `suite shell needed for unclassified paths: .codeo/439/*.md, CONTRIBUTING.md, changelog.d/439.md`, `suite.shell=true`. No environment is configured, so there is no `deploy=` line and no `#### Environment` block.

**Build.** `shell` suite `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh` (the `shell` suite, whole): exit 1, one case failed, in one file: `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]` / `1 case(s) failed` / `failed: wiki-fingerprint.test.sh`. That file is unchanged on this branch (`git diff origin/main...HEAD -- tests/wiki-fingerprint.test.sh` is empty), and `bash tests/run.sh wiki-fingerprint` run alone printed `all cases passed` (exit 0); it is the timing flake #420 names (F3). Every other file passed. `bash tests/pipefail-safe.test.sh` and `bash tests/readme.test.sh` print `all cases passed`. 200 runs of `tests/image-verify.test.sh`, 16 at a time (`seq 200 | xargs -P16 … | wc -l`): `0` failures.

| Criterion | Verdict | Settled by |
|---|---|---|
| `tests/image-verify.test.sh` passes 200 runs in a row under parallel load | met | 200 runs, 16 at a time, 0 failures this pass. The unfixed file also passes on an idle machine, so the proof the race is gone is structural: `agy_comment` (`tests/image-verify.test.sh:79-81`) is one `awk` over the file with no pipe, and `:168` reads `gpg`'s whole output; the guard finds no `producer \| awk … exit` left |
| `agy_comment` returns the same comment lines as before for the three Dockerfiles | met | the reviewer ran the old and the new function on the three Dockerfiles: the same 6 lines in the same order each; the implement round's byte comparison against its pre-change baseline was identical |
| A test or a scan fails if a `producer \| awk … exit` pipe is added to a test file that runs under `pipefail` | met | `tests/pipefail-safe.test.sh` runs `tests/fixtures/pipefail-safe/hits.awk` (`only=hard`) over every test file: self-check sample (11 flagged, 6 clean), fixtures `flagged.sh` (7) and `clean.sh` (0), and the suite scan; it printed `all cases passed` |
| The CI run on `main` after the fix is green | not yet checkable — it needs the CI run on `main` after the merge; `/codeo:close` records it | — |

**Documentation.** The change moves one page: `CONTRIBUTING.md`'s pipefail paragraph (line 39), which now names `awk '… exit …'` and `sed '…q'` beside `grep -q`, says what to write instead, and says `| head` and `grep -m` are not scanned. It matches the code. The `Limits:` comments in `hits.awk`, `tests/pipefail-safe.test.sh` and `tests/readme.test.sh` agree with each other and with the code. No page under `docs/` describes the guard; the plan said so and the diff leaves none stale. `changelog.d/439.md` has the form of its neighbours. No wiki module.

**Review** (opus, `QC review:`, given the acceptance criteria and the issue title only; no dossier or plan text). Critical: none. Important: none. Its verdict: ready to merge. Its minors:
- F1 — non-blocking; `/codeo:implement`'s. `tests/fixtures/pipefail-safe/hits.awk`, `marks()`: a quoted `sed` program that contains the word `exit` gets the awk marker and never the sed one, so `p | sed '/exit/q'` and `p | sed -n '/exit/{p;q}'` are not flagged (reproduced this pass; `p | sed '/x/q'` is). A false negative only for `sed` programs that mention `exit`; the Limits do not say so. Fix: build both markers and add the case to the self-check sample.
- F2 — non-blocking; `/codeo:implement`'s. `hits.awk`, `early()`: a consumer behind an environment assignment (`p | LC_ALL=C awk '{ exit }'`) is not seen (reproduced) and the Limits do not list it, as they list `command grep`. Fix: say so in the Limits, or skip leading `NAME=value` words.
- F3 — non-blocking; neither skill's. `tests/wiki-fingerprint.test.sh` fails under whole-suite load, here and in the implement round: the timing flake #420, which this issue rules out of scope; the file is untouched.
- Pre-existing and outside the diff, recorded under `## Notes`: `scripts/inflight.sh:128`.
- Already recorded at implement: the `| {awk}`, `| (awk)`, `| env awk` wrappers; BSD awk and gawk were not run here (the `macos` CI job runs `hits.awk` on BSD awk).

**Routing.** No blocking finding: the three non-blocking findings are recorded and do not send the change back. The criterion that cannot be read yet is the post-merge CI run, which `/codeo:close` owns. No `/codeo:issue` was filed in this pass.

**Verdict: clear — forward to `/codeo:close`.**

### Round 2 — 2026-12-15

Graded base: e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`; no `Behind:` line. `overlap.sh 439` printed nothing (exit 0); `overlap.sh --outside 439` printed nothing (exit 0). Graded head: `4dc60a08f23515adb236500946f76e6a5602002f`, which includes implement round 2's commit `a510bbd` (both Copilot comments).

**Scope** (`scope.sh origin/main HEAD`, exit 0): `suite shell needed for unclassified paths: .codeo/439/*.md, CONTRIBUTING.md, changelog.d/439.md`, `suite.shell=true`. No environment is configured, so there is no `deploy=` line and step 9 does not apply. No invariants file and no overlay rules (`overlay.sh qc invariants-extra` and `qc wiki-rules` exit 3).

**Build.** `shell` suite `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh` (the `shell` suite, whole): exit 0, no failed case; the `wiki-fingerprint` flake did not fire this time. `bash tests/pipefail-safe.test.sh` and `bash tests/readme.test.sh` each print `all cases passed`. 200 runs of `bash tests/image-verify.test.sh`, 16 at a time: `failures=0`.

| Criterion | Verdict | Settled by |
|---|---|---|
| `tests/image-verify.test.sh` passes 200 runs in a row under parallel load | met | 200 runs, 16 at a time, 0 failures this pass. The proof the race is gone is structural: `agy_comment` (`tests/image-verify.test.sh:79-81`) is one `awk` over the file with no pipe, and the guard keeps a pipe like it from coming back |
| `agy_comment` returns the same comment lines as before for the three Dockerfiles | met | this pass ran the function on the three Dockerfiles and `cmp`ed the output with the pre-change baseline: identical; the reviewer ran old and new and found the same |
| A test or a scan fails if a `producer \| awk … exit` pipe is added to a test file that runs under `pipefail` | met | `tests/pipefail-safe.test.sh` runs `hits.awk` (`only=hard`) over every test file; this pass added `x=$(cat f \| awk '{ print; exit }')` to a scratch file and `hits.awk` flagged it; the fixtures `flagged.sh` (8 under `only=hard`, 10 by default, including the new `APPEND` line) and `clean.sh` (0, including `sed 'a q'` and `sed '1i q'`) are checked by the test |
| The CI run on `main` after the fix is green | not yet checkable — it needs the CI run on `main` after the merge; `/codeo:close` records it | — |

**Copilot's two comments (`close.md` round 2).** Both fixed in `a510bbd` and checked by this pass: `p | awk -v APPEND=1 'APPEND { print; exit }'` is flagged (fixture line, self-check sample); `p | sed 'a q'`, `sed '1i q'`, `sed '$a q'` and `sed '/x/c q'` are clean (fixture and sample), while `sed '/x/q'`, `sed -n '3q'` and `sed -n '/x/{p;q}'` are still flagged. The reviewer probed about 35 more statements; every true early-exit consumer was flagged except the ones under F1 and F2.

**Documentation.** The change moves one page, `CONTRIBUTING.md`'s pipefail paragraph (line 39), as in round 1; it states what the scanner does, with the limits below. The `Limits:` comments in `hits.awk`, `tests/pipefail-safe.test.sh` and `tests/readme.test.sh` agree with each other and name both of round 2's changes.

**Review** (opus, `QC review:`, given the acceptance criteria and the issue title only; no dossier or plan text). Critical: none. Its verdict: ready to merge with fixes. Findings:
- F1 — non-blocking; `/codeo:implement`'s. Reviewer's Important. `tests/fixtures/pipefail-safe/hits.awk:20`, `marks()`: a quoted `sed` program that contains the text `exit` gets the awk marker and never the sed one, so `p | sed '/exit/q'` and `p | sed -n '/^exit:/{p;q}'` are not flagged (reproduced by the reviewer). It is the same gap round 1 recorded as F1 and `implement.md` deferred. Not blocking: criterion 3 is about `awk … exit`, and a documented limit may stand; the fix is one line (return both markers) plus a sample line, and the `Limits:` text should list it until then.
- F2 — non-blocking; `/codeo:implement`'s. `hits.awk:12`, `early()`: an environment-assignment prefix (`p | LC_ALL=C awk '{ exit }'`) hides the consumer; the `Limits:` text does not list it. Same as round 1's F2.
- F3 — non-blocking; `/codeo:implement`'s. `Limits:` wording in the three files: `-v x=exit` is flagged only when quoted (`-v 'x=exit'`), and the check is the text `exit`, so `awk '/exited/'` and `awk '{ n = exitcode }'` are flagged too (a false positive, loud and easy to rewrite). Say "the text `exit`" and "a quoted `-v 'x=exit'`".
- F4 — non-blocking; `/codeo:plan`'s. `docs/plans/2026-12-15-pipefail-awk-sigpipe-439.md` (Tech Stack and Portability lines) says the `macos` CI job runs `hits.awk` on BSD awk, and `hits.awk:4` says the same. Verified: `tests/mac-check.sh:30` lists only `^gnu-free.test ^inflight ^intake ^qc-verdict ^dossier-check ^release ^portable-time ^serve-portable ^cmd-mode ^host.test ^install.test`, so neither `pipefail-safe` nor `readme` runs on BSD awk, and the regexes round 2 added (`[[:space:]]` inside a bracket list) are checked only on mawk. Nothing breaks, since macOS CI does not run these two tests; the claim is untrue and BSD portability is untested. Fix the text, or add `^pipefail-safe` to `mac-check.sh` (a footprint change).
- F5 — non-blocking; `/codeo:implement`'s. `CONTRIBUTING.md:39`: "safe only while the producer's output fits one pipe write (4 kB)" holds only when the producer writes it in one `write()`; say so.
- F6 — non-blocking; neither skill's. Pre-existing and outside the diff, recorded under `## Notes`: `scripts/inflight.sh:128`. Also pre-existing and out of scope: the `| head -1` statements (`qc-skill.test.sh:202`), which #220 Q9 declined to guard.
- Already recorded earlier: the `| {awk}`, `| (awk)`, `| env awk` wrappers.

**Routing.** No blocking finding: F1-F5 are recorded and do not send the change back; together they are one small follow-up on the scanner's text and one marker line, and the engineer may fold it into a new issue through `/codeo:issue`. The criterion that cannot be read yet is the post-merge CI run, which `/codeo:close` owns. No `/codeo:issue` was filed by this pass.

**Verdict: clear — forward to `/codeo:close`.**

### Round 3 — 2026-12-15

Graded base: e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`; no `Behind:` line. `overlap.sh 439` printed nothing (exit 0); `overlap.sh --outside 439` printed nothing (exit 0). Graded head `fc0c954` (round 3 of the scanner, `9f2f07f`, plus dossier commits). `qc round at review` for the send-back this answers was 2; this round is 3.

**Scope** (`scope.sh origin/main HEAD`, exit 0): `suite shell needed for unclassified paths: .codeo/439/*.md, CONTRIBUTING.md, changelog.d/439.md`, `suite.shell=true`. No environment is configured, so there is no `deploy=` line and no environment step.

**Build.** `shell` suite `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh` (the `shell` suite, whole): `all cases passed`, exit 0; the `wiki-fingerprint` flake did not fire. `bash tests/pipefail-safe.test.sh` and `bash tests/readme.test.sh` each print `all cases passed`. `image-verify.test.sh` run 200 times, 16 at a time: 0 failures.

| Criterion | Verdict | Settled by |
|---|---|---|
| `tests/image-verify.test.sh` passes 200 runs in a row under parallel load | met | 200 runs, 16 at a time, 0 failures this pass; the structural proof is `agy_comment` (`tests/image-verify.test.sh:79-81`), one awk reading the file, no `head \| tac \| awk` pipe |
| `agy_comment` returns the same comment lines as before for the three Dockerfiles | met | this pass ran the function on the three Dockerfiles and `cmp`ed the output with the pre-change baseline: identical; the reviewer did the same from `e10ce4b` |
| A test or a scan fails if a `producer \| awk … exit` pipe is added to a test file that runs under `pipefail` | not met for a pipe inside a double-quoted command substitution | `tests/pipefail-safe.test.sh` runs `hits.awk` (`only=hard`) over every test file and flags the bare and unquoted `$(…)` forms; this pass's probe file flagged `x=$(p \| awk '/x/{print; exit}')` and did not flag `assert_eq a b "$(p \| awk '/x/{print; exit}')"`, `[[ "$(p \| sed 3q)" == x ]]` or `echo "$(p \| awk '{ exit }')"`. See F1 |
| The CI run on `main` after the fix is green | not yet checkable — it needs the CI run on `main` after the merge; `/codeo:close` records it | — |

**Copilot's three comments (`close.md` round 4).** All fixed in `9f2f07f` and checked by this pass: `p | sed '/s/q; /x/p'`, `p | awk '$0 == "END {" { print; exit }'` and `value=$(producer | sed -n 3q)` are flagged; `sed -n '/s/p;s/a/q/'` and `awk 'END { print "}"; exit }'` are clean. The new `cut()` helper is POSIX (`match()` with a string pattern, `RSTART`, `RLENGTH`; checked by reading it: only mawk 1.3.4 runs here).

**Documentation.** The change moves one page, `CONTRIBUTING.md`'s pipefail paragraph (line 39); the `Limits:` comments in `hits.awk`, `tests/pipefail-safe.test.sh` and `tests/readme.test.sh` agree with each other. `CONTRIBUTING.md:39` says the test "fails a test statement whose pipeline ends in `grep -q`, … `awk '… exit …'` or in `sed '…q'`" with no mention that a pipe inside a double-quoted `"$(…)"` is not read: F1.

**Review** (opus, `QC review:`, given the acceptance criteria and the issue title only; no dossier or plan text). Critical: none. Its verdict: ready to merge with fixes. Findings:
- F1 (blocking) — `/codeo:implement`'s. Reviewer's Important. `tests/fixtures/pipefail-safe/hits.awk:40-55`, `strip()`: everything inside `"…"` is blanked, including a command substitution, so a pipe inside `"$(…)"` never reaches the check; reproduced this pass (see the criteria table). It is the repository's most common way to capture output (45 lines in 17 test files have the form `"$(… | awk|sed|head …)"`; none of them is an early-exiting `awk` or `sed` today, so nothing unguarded exists now), so criterion 3 holds only for the bare and unquoted forms, and `CONTRIBUTING.md:39` states the guard's reach without that caveat. What must change: either scan the text of a double-quoted `$(…)` as code instead of blanking it, with fixtures in `flagged.sh` and the self-check sample, or say in the `Limits:` comments and in `CONTRIBUTING.md:39` that a pipe inside a double-quoted `"$(…)"` is not read, and record in the dossier why that is not worth guarding; the engineer decides which at `/codeo:implement`'s question step.
- F2 — non-blocking; `/codeo:implement`'s. `hits.awk:31` and `:62`: a quoted `sed` program that contains the text `exit` gets the awk marker and never the sed one, so `p | sed '/exit/q'` is missed. Same as round 2's F1.
- F3 — non-blocking; `/codeo:implement`'s. The `Limits:` wording says the word `exit` "(not the tail of an identifier)", but the test is a substring match, so `p | awk '{ n_exit++ } END { print n_exit }'` and `awk '/exited/'` are flagged. Same as round 2's F3; it touches the same three comments F1 does.
- F4 — non-blocking; `/codeo:implement`'s. An environment-assignment or command prefix (`| LC_ALL=C awk …`, `| env awk …`, `| command sed …`) hides the consumer and is not listed in `Limits:`. Same as round 2's F2.
- F5 — non-blocking; `/codeo:plan`'s. `docs/plans/2026-12-15-pipefail-awk-sigpipe-439.md:136-139` and `:221` still say `flagged.sh:7` / `:9` and "nine statements" (now 11 / 13 and thirteen), and the "85 audited `| head` / `grep -m` statements" were found with the scanner, which does not see `"$(… | head …)"`, so that list leaves them out.
- F6 — non-blocking; `/codeo:implement`'s. From implement round 3's own review: `p | awk '{ if ($0 ~ /"/) exit; print "a" }'` was flagged before `9f2f07f` and is not now, because a `"` inside an awk regex literal pairs with the next `"`.
- Already recorded earlier and unchanged: `scripts/inflight.sh:128`, the `| head -1` statements, the `| { awk }`, `| (awk)` wrappers, and `hits.awk:4` (and the plan) saying the `macos` job runs the scanner on BSD awk when `tests/mac-check.sh` does not run `pipefail-safe` or `readme`.
- Declined to judge by the reviewer, so open: BSD awk and gawk behaviour (not installed here), and criterion 4 (after the merge).

**Routing.** F1 is blocking: the guard criterion 3 asks for does not see the repository's usual capture form, and `CONTRIBUTING.md:39` says it does. F2-F6 are recorded and would not send the change back alone; the engineer may fold F3 into the same `Limits:` edit, and F2, F4, F5 and F6 are one small follow-up. Nothing else is open: the three Copilot comments, the build, the whole suite, the 200 runs and `agy_comment` are all clear, so the send-back is one finding.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-15 — round 1: clear · cost: codeo 1.1.1 · 31m · opus-5-5 304k in + 1.6M cached / 13k out · sonnet-5-5 36k in + 1.9M cached / 6k out · time: model 16m47s · tools 1m38s · network 0m00s · engineer 13m03s · idle 0m00s · wall 31m28s · on linux-x86_64
- 2026-12-15 — round 2: clear · cost: codeo 1.1.1 · 10m · opus-5-5 287k in + 2.3M cached / 20k out · sonnet-5-5 219k in + 1.2M cached / 5k out · time: model 3m22s · tools 6m54s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m16s · on linux-x86_64
- 2026-12-15 — round 3: back to implement (F1 blocking) · cost: codeo 1.1.1 · 10m · opus-5-5 427k in + 1.9M cached / 21k out · sonnet-5-5 215k in + 977k cached / 10k out · time: model 1m55s · tools 8m37s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m32s · on linux-x86_64
