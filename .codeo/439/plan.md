# Issue #439 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/439 |
| Branch | `fix/439-fix-image-verify-test-sh` |
| Updated | 2026-12-15 |

## Where this stands

Q1-Q4 are answered (all four recommended options). The plan is approved and written to `docs/plans/2026-12-15-pipefail-awk-sigpipe-439.md` (unstaged); nothing is open. Next: `/codeo:implement`. The fix itself is small and understood (Notes has the cause and a reproduction); the questions decide how `agy_comment` is rewritten, how far the guard goes, which other pipes are changed, and what counts as proof. The footprint check against #359, #402, #416 and #420 waits for these answers, because they decide which test files the plan touches.

## Questions

### Q1 — How is `agy_comment` rewritten?

**Why it matters:** this is the fix. Today `tests/image-verify.test.sh:81-82` is `grep -n … | head -n1 | cut`, then `head -n $((n - 1)) "$1" | tac | awk '/^#/ { print; next } { exit }'`. The text before the `ARG` is 6.0-8.7 kB in the three Dockerfiles, more than one 4 kB write, so `tac` is still writing when `awk` exits. The choice decides whether a pipe is left in the function at all, and whether `tac` stays (it is GNU-only; no other test or script uses it).
**Options:**
- **(a) One `awk` that reads the file itself, no pipe (recommended).** It keeps the current run of `#` lines in an array, clears it on a non-comment line, and at the first `^ARG AGY_URL_AMD64=` prints the array last line first and exits. Reading a file, an early `exit` kills nothing. Same lines in the same order as today; `grep | head | cut`, `head` and `tac` all go.
- **(b) Keep the pipe, drop the early exit:** `… | tac | awk '!/^#/ { done = 1 } !done'`. Smallest diff; `awk` reads to the end so nothing is killed. Keeps `tac` and the three-process pipe.
- **(c) Capture first, then a here-string:** `rev=$(head … | tac)`, then `awk '…exit' <<<"$rev"`. The form `CONTRIBUTING.md` prescribes for `grep -q`; two statements, keeps `tac`.

**Answer:**
Option (a) (the engineer, in the conversation, 2026-12-15, "go with all four picks"): one `awk` that reads the file itself, no pipe, no `tac`; same lines in the same order as before.

### Q2 — Does the guard learn `producer | awk … exit`, and how far does it go?

**Why it matters:** the third acceptance criterion wants a failing scan or a recorded reason for none. `tests/pipefail-safe.test.sh` already fails `producer | grep -q` through `tests/fixtures/pipefail-safe/hits.awk` (`only=quiet`); the awk form is the one that just turned `main` red. One catch decides the design: `hits.awk` blanks quoted strings before it looks, so it cannot see `exit` inside `'…'` today and needs a second look at the unblanked text of an `awk` segment. The answer sets the size of the plan: (a) is one scanner rule and five statements; (b) is about 85 more.
**Options:**
- **(a) Extend the guard to an `awk` consumer whose program has `exit` outside `END`, and to `sed … q` (recommended).** `hits.awk` gains the rule under `only=quiet`'s set (the variable is renamed or a second value added, the plan says which), with sample lines and fixture lines for it; `END { exit !found }` and an `awk` that reads a file stay clean. It flags five statements today (Q3) and nothing else. `CONTRIBUTING.md`'s sentence and the `Limits:` comments are updated.
- **(b) Also make it the guard for `| head` and `grep -m` suite-wide.** Closes the whole class, but 85 statements in 31 files must be rewritten or waived, and #220's Q9 already rejected this for that cost. Every one I checked is safe today (Q3).
- **(c) No guard; record why.** The reason would be that the quoted-program limit makes the rule approximate. I do not recommend it: the approximation errs towards flagging, and this defect has now cost two red runs on `main` (#363, #439).

**Answer:**
Option (a) (the engineer, in the conversation, 2026-12-15, "go with all four picks"): extend `tests/pipefail-safe.test.sh` / `hits.awk` to flag `| awk … exit` (outside `END`) and `| sed … q`; `| head` and `grep -m` stay out. Update `CONTRIBUTING.md` and the `Limits:` comments. The engineer's note: match `sed`'s `q` command only, never the letter `q` inside a pattern or substitution.

### Q3 — Which of the other early-exit pipes in `tests/` are changed?

**Why it matters:** the issue says to check the other `| awk … { exit }`, `| head -n1` and `| grep -q` pipes and fix or list them. I checked all of them (Notes has the method). `| grep -q`: none left, the guard holds. That leaves two groups, and the answer decides whether the plan touches two more test files, one of which (`tests/cleanup-skill.test.sh`) falls under the exclusive resource `skill:cleanup` and so needs its lease.
**Options:**
- **Fix the four other `| awk … exit` statements, list the `| head` ones as checked and safe (recommended).** `tests/image-verify.test.sh:168` and `tests/pins.test.sh:508` (`gpg --with-colons … | awk -F: '$1=="fpr"{print $10; exit}'`): `gpg` writes several records and `awk` leaves at the first `fpr`, the same race with a narrower window; they become `awk -F: '$1=="fpr" && !f { print $10; f = 1 }'`. `tests/cleanup-skill.test.sh:140-141` (`printf '%s\n' "$step3" | awk …exit`): safe in practice, one small write from a builtin, but they become here-strings so the Q2 guard passes without a waiver. The 85 `| head` / `grep -m` statements are listed in the plan as checked: each producer writes under 4 kB in a single write before it exits (the largest measured are 757, 712 and 480 bytes), or the statement already ends in `|| true`.
- **Fix only `agy_comment`; list everything else.** Keeps the issue's narrowest reading, but Q2 (a) cannot then pass without waivers for four statements, and the `gpg` pair is a real, if rare, race.
- **Convert the `| head` statements too.** Only with Q2 (b).

**Answer:**
Fix the four other `| awk … exit` statements (`tests/image-verify.test.sh:168`, `tests/pins.test.sh:508`, `tests/cleanup-skill.test.sh:140-141`, the last under the `skill:cleanup` lease) (the engineer, in the conversation, 2026-12-15, "go with all four picks"), and list the 85 `| head` / `grep -m` statements as audited and safe.

### Q4 — What proves the fix, given the race does not show on this machine?

**Why it matters:** 300 runs of the unfixed file here, 16 at a time on 8 CPUs, all passed, with SIGPIPE default and with it ignored. So the first criterion's 200 runs pass before the fix too and cannot show the fix did anything on their own. The local `awk` is `mawk`, which reads a 4 kB block before it acts; I could force the failure only with both a slow `tac` and `mawk -W interactive` (the pipe then reports `0 141 0`). The answer decides the red step of the fix task and whether anything permanent is added for it.
**Options:**
- **Structural red, statistical green (recommended).** Red/green for the fix is the Q2 guard itself: it fails on `image-verify.test.sh:82` before the rewrite and passes after. The second criterion is proved by saving `agy_comment`'s output for the three Dockerfiles before the rewrite (outside the repository) and comparing after: byte-identical. The first criterion is the final task: 200 runs, 16 at a time, all `all cases passed`. The slow-`tac` reproduction is written into the plan as a note, not a test.
- **Also keep a permanent slow-pipe test** (a fixture `tac` and `awk` on `PATH` that rerun the file). Once (a) of Q1 lands the function has no `tac` and no pipe, so the test would exercise nothing.
- **200 runs only.** Meets the criterion's words; proves nothing about the change.

The fourth criterion (the CI run on `main` after the fix is green) can only be read after the merge, so the plan names it as `/codeo:close`'s check, not a task; say so here if you want it handled differently.

**Answer:**
Structural red through the Q2 guard, a byte-identical comparison of `agy_comment`'s output for the three Dockerfiles, a 200-run parallel pass as the final check; the post-merge `main` CI check is left to `/codeo:close` (the engineer, in the conversation, 2026-12-15, "go with all four picks").

## Notes

- 2026-12-15 — Cause, confirmed by reading and by the reproduction below: `tac` writes its 6-9 kB in more than one `write`; `awk` exits at the first non-comment line, which is in the first block; the next `write` hits a closed pipe. CI's message (`tac: failed to write to stdout: Broken pipe`) means SIGPIPE was ignored there and `tac` exited 1 on `EPIPE`; with SIGPIPE default it dies with 141. Either way `pipefail` fails the function.
- 2026-12-15 — Reproduction (read-only, shim kept outside the repository): with `tac` replaced by one that writes a line every 0.02 s, and `mawk -W interactive` as the reader, `head -n 89 .devcontainer/Dockerfile | tac | awk '/^#/ { print; next } { exit }'` gives `PIPESTATUS` `0 141 0`. With plain `mawk` the same shim passes, because `mawk` fills a 4 kB buffer before acting. 300 plain runs of `tests/image-verify.test.sh`, 16 at a time, passed.
- 2026-12-15 — Audit method: `awk -f tests/fixtures/pipefail-safe/hits.awk` with no `only` over `tests/*.test.sh` and `tests/fixtures/*-lib.sh` gives 96 statements in 32 files; 7 are the guard's own sample, 2 are `head -c -1` (not an early exit), 1 is `agy_comment`'s `grep | head`. `grep -nE 'awk.*exit'` gives the five `producer | awk … exit` statements named in Q1 and Q3; every other `awk … exit` reads a file or exits only in `END`.
- 2026-12-15 — Other workflows in flight: #359, #402 and #416 at `implement`, #420 at `close` (PR open). None lists `tests/image-verify.test.sh`, `tests/pins.test.sh`, `tests/pipefail-safe.test.sh` or `hits.awk` in the footprint lines read so far; the full comparison runs once Q1-Q4 fix the file list.
- 2026-12-15 — No invariants document, no shared environment, no `wiki` module; the `plan/plan-shape`, `plan/proof-of-done` and `plan/wiki-rules` overlay points do not exist (exit 3). Expected output shape: a plan under `docs/plans/`, no reference doc. Documentation the change moves: `CONTRIBUTING.md`'s pipefail paragraph, with Q2 (a) or (b).

## Outcome

Plan: `docs/plans/2026-12-15-pipefail-awk-sigpipe-439.md` (unstaged, for the engineer to commit). Shape: an executable plan under `docs/plans/`, no reference doc.

**Decisions** (Q1-Q4, "go with all four picks"): `agy_comment` becomes one `awk` over the file, with no pipe and no `tac` (Q1); `hits.awk` and `tests/pipefail-safe.test.sh` learn `producer | awk … exit` (outside `END`) and `producer | sed … q`, matching `sed`'s `q` command only, and `| head` / `grep -m` stay out of the guard (Q2); the four other `awk … exit` statements (`image-verify.test.sh:168`, `pins.test.sh:508`, `cleanup-skill.test.sh:140-141`) are fixed and the 85 `head` / `grep -m` statements are listed as audited and safe (Q3); the guard is the red step, `agy_comment`'s output is compared byte for byte with a baseline, 200 parallel runs are the final check, and the post-merge `main` CI check is left to `/codeo:close` (Q4).

**Rejected:** `tac | awk` without the exit; capture then here-string; guarding `head` and `grep -m` suite-wide; no guard; a permanent slow-pipe test.

**Documentation the plan changes:** `CONTRIBUTING.md`'s pipefail paragraph, and the `Limits:` comments in `hits.awk`, `tests/pipefail-safe.test.sh` and `tests/readme.test.sh`. No page under `docs/` describes the guard; no wiki module.

**Intake questions resolved:** none. No `/codeo:issue` filed. The optional `engineering:system-design` and `engineering:architecture` skills were not used: no new component and no technology choice.

**Lease:** `skill:cleanup` taken (`tests/cleanup-skill.test.sh`); `overlap.sh 439` printed nothing against #359, #402, #416 and #420.

### Footprint

```
files:      tests/image-verify.test.sh, tests/pins.test.sh, tests/cleanup-skill.test.sh, tests/pipefail-safe.test.sh, tests/readme.test.sh, tests/fixtures/pipefail-safe/**, CONTRIBUTING.md, changelog.d/439.md, docs/plans/2026-12-15-pipefail-awk-sigpipe-439.md
wiki:       none
exclusive:  skill:cleanup
sequenced:  none
```

## Log

- 2026-12-15 — Q1-Q4 raised · cost: codeo 1.1.1 · 8m · fable-5-2 105k in + 1.5M cached / 17k out · time: model 2m59s · tools 5m02s · network 0m00s · engineer 0m00s · idle 0m00s · wall 8m01s · on linux-x86_64
- 2026-12-15 — planned: docs/plans/2026-12-15-pipefail-awk-sigpipe-439.md · cost: codeo 1.1.1 · 16m · fable-5-2 110k in + 1.6M cached / 19k out · sonnet-5-5 141k in + 1.3M cached / 27k out · time: model 6m19s · tools 5m39s · network 0m00s · engineer 3m58s · idle 0m00s · wall 15m56s · on linux-x86_64
