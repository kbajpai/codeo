# Close the `producer | awk … exit` SIGPIPE race Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `tests/image-verify.test.sh` stops failing at random, and a test statement that pipes a producer into an early-exiting `awk` or `sed` fails `tests/pipefail-safe.test.sh` before it can turn `main` red.

**Architecture:** `agy_comment` reads the Dockerfile itself in one `awk`, so no writer is left to be killed. The four other `producer | awk … exit` statements in `tests/` stop closing a pipe early. `tests/fixtures/pipefail-safe/hits.awk`, which `tests/pipefail-safe.test.sh` already runs for `grep -q`, learns two more consumers: `awk` with `exit` outside `END`, and `sed` with a `q` command.

**Tech Stack:** bash, POSIX awk (BSD awk, mawk and gawk all run `hits.awk`; the `macos` CI job runs it on BSD awk), the repository's own `tests/run.sh`.

**Spec:** the issue, https://github.com/kbajpai/codeo/issues/439, and `.codeo/439/plan.md` Q1-Q4 (the choices below are the answered ones). No reference doc.

## Cause, in two lines

`head -n $((n - 1)) "$1" | tac | awk '/^#/ { print; next } { exit }'` (`tests/image-verify.test.sh:82`) feeds `awk` 6-9 kB, more than one pipe write; `awk` leaves at the first non-comment line, `tac` writes into a closed pipe, and `pipefail` fails the function (CI: `tac: failed to write to stdout: Broken pipe`). It passes on an idle machine: 300 runs, 16 at a time, did not fail here.

## Global Constraints

- **No invariants document, no shared environment, no wiki module** are configured, so there is no invariant to restate, no `Needs lease:` task and no wiki page. Every task is proved in this checkout with the `shell` suite (`bash tests/run.sh <pattern>`).
- **Exclusive resource:** `tests/cleanup-skill.test.sh` matches `tests/*-skill.test.sh`, so the plan holds the lease `skill:cleanup` from the hand-off to the clear QC verdict.
- **Portability:** `hits.awk` stays POSIX awk and keeps working under BSD awk and mawk (`tests/readme.test.sh` and `tests/pipefail-safe.test.sh` run it on every CI shard and on macOS). No `gensub`, no `\y`, no `[[:<:]]`.
- **Tests keep running under `set -euo pipefail`.** A fix for a pipe removes the early-exiting reader; it never adds `|| true` or `2>/dev/null` to hide a 141.
- **Scope:** `| head` and `grep -m` consumers stay out of the guard (#220 Q9 declined that for its cost). The `wiki-fingerprint` flake (#420) and what `image-verify.test.sh` checks are untouched.
- **Documentation this change moves:** `CONTRIBUTING.md`'s pipefail paragraph (Task 6) and the `Limits:` comments in `hits.awk`, `tests/pipefail-safe.test.sh` and `tests/readme.test.sh` (Task 2). No page under `docs/` describes the guard; nothing else moves.
- **Order:** the guard is added first (Task 2), so the suite is red on `tests/pipefail-safe.test.sh` between Task 2 and Task 5, and green again from Task 5. All of it is committed before QC; nothing is pushed for review in between.
- Commits end with the trailer lines the session gives, as in the rest of the history; subjects use `test:` or `docs:`.

## Review Focus

Inputs the guard or the rewrite could get wrong that no task would otherwise exercise; each has its test in the task named.

1. `awk 'END { exit !found }'` (the file's own idiom for a check) must not be flagged: Task 2, `clean.sh`.
2. `sed 's/q/x/'`, `sed 'y/q/x/'` and `sed -n '/q/p'` must not be flagged; only a `q` command is: Task 2, `clean.sh` and the self-check sample (the engineer's note on Q2).
3. An `awk` with `exit` that reads a file operand, which is what the new `agy_comment` is, must not be flagged: Task 2, `clean.sh`.
4. A consumer on the continuation line of a statement ending in `|` must be flagged: Task 2, the self-check sample.
5. `agy_comment` must keep returning only the comment lines directly above the first `ARG AGY_URL_AMD64=`, nearest line first, when other comment blocks sit higher up the Dockerfile: Task 3, the byte comparison against Task 1's baseline.

---

## File Structure

| File | Change |
|---|---|
| `tests/fixtures/pipefail-safe/hits.awk` | Modify: two new consumer rules, the `only` value renamed `hard`, `Limits:` updated |
| `tests/fixtures/pipefail-safe/flagged.sh`, `clean.sh` | Modify: lines for the new rules |
| `tests/pipefail-safe.test.sh` | Modify: `only=hard`, sample, expected list, fixture counts, header comment |
| `tests/readme.test.sh` | Modify: the fixture count for `flagged.sh` and the `Limits:` comment |
| `tests/image-verify.test.sh` | Modify: `agy_comment`, and the `fpr` statement at :168 |
| `tests/pins.test.sh` | Modify: the `fpr` statement at :508 |
| `tests/cleanup-skill.test.sh` | Modify: :140-141 |
| `CONTRIBUTING.md` | Modify: the pipefail paragraph |
| `changelog.d/439.md` | Create: one bullet |

```mermaid
flowchart LR
    T1[Task 1<br/>baseline of agy_comment] --> T3
    T2[Task 2<br/>guard: awk exit, sed q] -->|"lists 5 statements"| T3[Task 3<br/>image-verify.test.sh x2]
    T2 --> T4[Task 4<br/>pins.test.sh]
    T2 --> T5[Task 5<br/>cleanup-skill.test.sh]
    T3 --> T6
    T4 --> T6
    T5 --> T6[Task 6<br/>CONTRIBUTING, changelog]
    T6 --> T7[Task 7<br/>200 runs, full suite]
```

---

### Task 1: Save what `agy_comment` returns today

**Files:** none in the repository; writes `${TMPDIR:-/tmp}/codeo-439-agy-comment.before`.

**Interfaces:** Produces the baseline Task 3 compares against. Nothing else reads it.

- [ ] **Step 1: Capture** the output of the current function for the three Dockerfiles, before any edit:

```bash
for f in templates/containers/.devcontainer/Dockerfile .devcontainer/Dockerfile examples/csharp-angular/.devcontainer/Dockerfile; do echo "== $f"; (source <(sed -n '/^agy_comment() {/,/^}/p' tests/image-verify.test.sh); agy_comment "$f"); done > "${TMPDIR:-/tmp}/codeo-439-agy-comment.before"
```

- [ ] **Step 2: Proof of done.** `grep -c '^==' "${TMPDIR:-/tmp}/codeo-439-agy-comment.before"` prints `3`, and `grep -c '^#' "${TMPDIR:-/tmp}/codeo-439-agy-comment.before"` prints a number of at least 3 (each Dockerfile has comment lines above the `ARG`). If a later session finds the file gone, `git stash`-free recovery is `git show b4e4650:tests/image-verify.test.sh` for the original function.

No commit.

### Task 2: The guard learns `producer | awk … exit` and `producer | sed … q`

**Files:**
- Modify: `tests/fixtures/pipefail-safe/hits.awk`, `tests/fixtures/pipefail-safe/flagged.sh`, `tests/fixtures/pipefail-safe/clean.sh`, `tests/pipefail-safe.test.sh`, `tests/readme.test.sh`

**Interfaces:**
- Consumes: `hits.awk`'s `strip(s)`, `early(seg)`, `check(text, line)` and the `only` variable, as on `main`.
- Produces: `awk [-v only=hard] -f hits.awk <file>` prints `<line>:<text>` per statement whose pipeline ends in an early-exit consumer. Default (no `only`): every consumer, as before plus the two new ones. `only=hard`: `grep -q`/`--quiet`/`--silent`, `awk` with `exit` outside `END`, and `sed` with a `q` command; `head` and `grep -m` are not reported. `only=hard` replaces `only=quiet`; `tests/pipefail-safe.test.sh` is its only caller.

- [ ] **Step 1: Write the failing checks.**
  - `tests/fixtures/pipefail-safe/flagged.sh` gains three statements: `produce | awk '{ exit }'`, `produce | sed -n 3q`, `produce | sed -n '/x/{p;q}'`; its header comment says nine statements.
  - `clean.sh` gains four: `produce | awk 'END { exit !f }'`, `produce | sed 's/q/x/'`, `awk '{ exit }' file`, `produce | awk '{ print }'`.
  - `tests/pipefail-safe.test.sh`: `pipefail_hits` passes `-v only=hard`; the self-check sample gains these lines, flagged: `p | awk '{ exit }'`, `p | awk -F: '$1=="x" {print; exit}'`, `p | sed -n 3q`, `p | sed '/x/q'`, `p | sed -n '/x/{p;q}'`, and a two-line `p |` with `    awk '{ exit }'` on the next; clean: `p | awk 'END { exit !f }'`, `p | awk '/a|b/ { print }'`, `p | sed 's/q/x/'`, `p | sed 'y/q/x/'`, `p | sed -n '/q/p'`, `awk '{ exit }' file`; and `expected` lists the six new flagged statements after the five existing. The fixture pairs become `flagged.sh:7` and `clean.sh:0`. The header comment says "grep -q, awk with exit, sed with q".
  - `tests/readme.test.sh`: the pair `flagged.sh:6` becomes `flagged.sh:9`.

- [ ] **Step 2: Run to see them fail.** `bash tests/pipefail-safe.test.sh` exits 1 with `FAIL self-check` and `FAIL fixture flagged.sh: 4 statements … expected 7`; `bash tests/readme.test.sh` exits 1 with `pipefail-safe-self` naming `flagged.sh` (6, want 9).

- [ ] **Step 3: Implement in `hits.awk`.**
  - New function `marks(body)`, called by `strip()` for the text of each quoted string (it now collects the string's body instead of dropping it) and returning what replaces the string in the stripped text: `" AWKEXIT_ "` when the body has `exit` after one `END[ \t]*\{[^}]*\}` block is removed; else `" SEDQ_ "` when the body, after `s/…/…/flags`, `y/…/…/` and `/…/` are removed, has a `q` or `Q` command (`/(^|[^A-Za-z0-9_])[0-9$]*[qQ][0-9]*[ \t]*(;|}|$)/`); else `" "`. This is what the prototype in the scratchpad ran: it flagged the five real statements and none of the clean forms above.
  - `early(seg)` returns 1 for a segment whose first word matches `/^[gmn]?awk$/` and which contains `AWKEXIT_`, and for a first word `sed` when an unquoted word matches `/^[0-9$]*[qQ][0-9]*$/` or the segment contains `SEDQ_`. `only=hard` returns 1 for those two as in default mode.
  - Rename the `quiet` value to `hard` everywhere it is read.
  - Header `Limits:` (and the identical sentences in `tests/pipefail-safe.test.sh` and `tests/readme.test.sh`) gain: `awk -f`/`sed -f` programs are not read; a quoted string with the word `exit` anywhere outside a one-level `END { … }` block flags an `awk` consumer (`BEGIN { exit }` and `-v x=exit` included); `sed` with a delimiter other than `/` in `s` or `y` is read as code; a `}` nested inside an `END` block can leave an `exit` visible.

- [ ] **Step 4: Run to see them pass.**
  - `bash tests/readme.test.sh` exits 0.
  - `bash tests/pipefail-safe.test.sh | grep -c 'FAIL self-check\|FAIL fixture'` prints `0`.
  - `bash tests/pipefail-safe.test.sh | grep '^FAIL pipefail-safe'` prints exactly these five, in this order: `image-verify.test.sh:82`, `image-verify.test.sh:168`, `cleanup-skill.test.sh:140`, `cleanup-skill.test.sh:141`, `pins.test.sh:508` (the suite files are read alphabetically: cleanup-skill first; the order is not part of the proof, the set is). The scan is red on real statements, which is the red Tasks 3-5 turn green. If it prints more than five, each extra is a real `producer | awk … exit` or `| sed … q` the earlier audit's `grep` missed; add it to the task of its file (Task 3, 4 or 5) or, for a file not named there, a new task before Task 6.

- [ ] **Step 5: Commit** `tests/fixtures/pipefail-safe/{hits.awk,flagged.sh,clean.sh}`, `tests/pipefail-safe.test.sh`, `tests/readme.test.sh`, subject `test: the pipefail guard flags a producer piped into awk with exit or sed with q (#439)`.

### Task 3: `agy_comment` reads the file itself; the `fpr` statement leaves at no point it cannot

**Files:** Modify `tests/image-verify.test.sh` (:79-83 and :168).

**Interfaces:**
- Consumes: Task 1's baseline; Task 2's guard.
- Produces: `agy_comment <Dockerfile>` prints the contiguous `#` lines directly above the first `^ARG AGY_URL_AMD64=`, nearest line first, as before; nothing when no such `ARG`. Its one caller, `agy_install_failure_is_explained`, is unchanged.

- [ ] **Step 1: The failing check is Task 2's scan** (it names `image-verify.test.sh:82` and `:168`) and the byte comparison below, which passes before the change too (it guards against changing behaviour).

- [ ] **Step 2: Implement.** Replace the body of `agy_comment` with one `awk` over `"$1"` and no pipe: lines matching `/^#/` are appended to an array and counted, any other line resets the count to 0, and at the first line matching `/^ARG AGY_URL_AMD64=/` it prints the array from the last entry to the first and exits (`exit` in an `awk` that reads a file kills nothing). Drop `local n`, the `grep | head | cut` line, `head`, `tac` and the pipe. At :168 replace the program `$1=="fpr"{print $10; exit}` with `$1=="fpr" && !f { print $10; f = 1 }`, so `awk` reads `gpg`'s output to the end and prints the first `fpr` record as before.

- [ ] **Step 3: Proof of done.**
  - `diff <(for f in templates/containers/.devcontainer/Dockerfile .devcontainer/Dockerfile examples/csharp-angular/.devcontainer/Dockerfile; do echo "== $f"; (source <(sed -n '/^agy_comment() {/,/^}/p' tests/image-verify.test.sh); agy_comment "$f"); done) "${TMPDIR:-/tmp}/codeo-439-agy-comment.before"` prints nothing and exits 0 (criterion 2).
  - `bash tests/run.sh image-verify` exits 0.
  - `bash tests/pipefail-safe.test.sh | grep -c 'image-verify'` prints `0`.

- [ ] **Step 4: Commit** `tests/image-verify.test.sh`, subject `test: agy_comment reads the Dockerfile in one awk, so no writer is killed by an early exit (#439)`.

### Task 4: `tests/pins.test.sh` takes the first `fpr` without leaving early

**Files:** Modify `tests/pins.test.sh:508`.

- [ ] **Step 1:** Replace `awk -F: '$1=="fpr"{print $10; exit}'` with `awk -F: '$1=="fpr" && !f { print $10; f = 1 }'` in the `fixture_fp=` statement. Nothing else in the file changes.
- [ ] **Step 2: Proof of done.** `bash tests/run.sh ^pins` exits 0, and `bash tests/pipefail-safe.test.sh | grep -c 'pins.test.sh'` prints `0`.
- [ ] **Step 3: Commit** `tests/pins.test.sh`, subject `test: pins.test.sh reads gpg's whole listing instead of leaving at the first fpr (#439)`.

### Task 5: `tests/cleanup-skill.test.sh` hands `$step3` over as a here-string

**Files:** Modify `tests/cleanup-skill.test.sh:140-141`. The lease `skill:cleanup` is held for this file.

- [ ] **Step 1:** `p1=$(printf '%s\n' "$step3" | awk '…')` and `p2=…` become `p1=$(awk '…' <<<"$step3")` and `p2=$(awk '…' <<<"$step3")`, programs unchanged. A here-string adds the one trailing newline `printf '%s\n'` added, so `p1` and `p2` are byte-identical.
- [ ] **Step 2: Proof of done.** `bash tests/run.sh cleanup-skill` exits 0; and `bash tests/pipefail-safe.test.sh` exits 0 printing `all cases passed` (the scan is now green: the five statements are fixed).
- [ ] **Step 3: Commit** `tests/cleanup-skill.test.sh`, subject `test: cleanup-skill.test.sh passes step 3 to awk as a here-string (#439)`.

### Task 6: Documentation and the changelog fragment

**Files:** Modify `CONTRIBUTING.md` (the paragraph that starts "Tests run under `set -euo pipefail`"); create `changelog.d/439.md`.

- [ ] **Step 1: `CONTRIBUTING.md`.** After the existing sentence on `grep -q`, add: the same holds for `producer | awk '… exit …'` and `producer | sed '…q'`, because the reader leaves while the producer is still writing; write the reader over a here-string or a file (`awk '…' <<<"$v"`), or let it read to the end (`awk '$1=="x" && !f { print; f = 1 }'`), and say that `tests/pipefail-safe.test.sh` now fails such a statement as well as `grep -q`, `--quiet` and `--silent`. One sentence adds that `| head` and `grep -m` are not scanned, and are safe only while the producer's output fits one pipe write (4 kB) or the statement ends in `|| true`.
- [ ] **Step 2: `changelog.d/439.md`**, one bullet in the form of the neighbouring fragments: the flake (`tac: failed to write to stdout: Broken pipe` on `main`), the `agy_comment` rewrite, the three other test files, and the guard, ending `(#439)`.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh changelog links readme` exits 0 (the fragment's form, `CONTRIBUTING.md`'s links, the guard's self-checks).
- [ ] **Step 4: Commit** both files, subject `docs: CONTRIBUTING and the changelog name the awk and sed pipefail guard (#439)`.

### Task 7: Prove it holds (criterion 1) and nothing else moved

**Files:** none.

- [ ] **Step 1: 200 runs under parallel load.** `seq 200 | xargs -P16 -I{} bash -c 'bash tests/image-verify.test.sh >/dev/null 2>&1 || echo FAIL' | wc -l` prints `0`. (On an idle machine the unfixed file passes too; the proof that the pattern is gone is Tasks 2-5's scan, this run is the criterion's own check.)
- [ ] **Step 2: The whole suite.** `bash tests/run.sh` exits 0, and `bash tests/pipefail-safe.test.sh` prints `all cases passed`.
- [ ] **Step 3:** `git status --short` lists nothing unstaged and no file outside the File Structure table.

Criterion 4 (the CI run on `main` after the merge is green) cannot be read before the merge; `/codeo:close` records it, and no task here stands in for it.

---

## Decisions and options rejected

| | Chosen | Rejected |
|---|---|---|
| Q1 `agy_comment` | one `awk` over the file (no pipe, no `tac`) | `tac \| awk` without the exit (keeps GNU-only `tac` and the three-process pipe); capture then here-string (two statements, keeps `tac`) |
| Q2 guard | `awk … exit` and `sed … q`, not `head`/`grep -m` | guard `head` and `grep -m` too (85 rewrites or waivers, declined in #220); no guard (this defect has now cost two red runs on `main`, #363 and #439) |
| Q3 other pipes | fix the four other `awk … exit`; list the `head`/`grep -m` statements as audited and safe | fix only `agy_comment`; convert every `head` |
| Q4 proof | the guard as the red step, a byte comparison, 200 runs; `main` CI left to `/codeo:close` | a permanent slow-pipe test (the function has no pipe left to exercise); 200 runs alone |

The audited `| head` / `grep -m` list: 85 statements in 31 files, found with `awk -f tests/fixtures/pipefail-safe/hits.awk` over `tests/*.test.sh` and `tests/fixtures/*-lib.sh` before the change. Each producer is a `grep`, `printf` or `sed` over a file or string under 1 kB (the three largest, measured: 757, 712 and 480 bytes), or the statement ends in `|| true`. Seven more hits are the guard's own sample, two are `head -c -1` (not an early exit).
