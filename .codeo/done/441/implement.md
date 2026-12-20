# Issue #441 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/441 |
| Branch | `fix/441-close-tools-pins-sh-check` |
| Updated | 2026-12-20 |

## Where this stands

Round 4 (send-back from `qc.md` round 3) is built: the one blocking finding (a closer glued to a redirection not counted by `group_depth`) is fixed with fixtures, `&>file` is now a lone `&` as in dash, and the changelog names what the lint cannot see. The build (`true`, the `shell` suite's build command) passes. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-20 — `/codeo:implement agy` was refused once (the cue is `agy tests`); the round then ran with no cue, so no agy spec tests.

## Outcome

**Built** (commits `054715d`..`dcc50cc`, all in `tools/pins.sh`, `tests/pins.test.sh` and `changelog.d/441.md`):
1. `054715d` F29: `group_depth` and a `depth[]` array in `check_run`; a `||` or lone `&` after a check is refused when its depth is at or below the lowest depth reached since the check, whatever follows. The grouped agy shape passes; the old fixture that asserted the hole is rewritten.
2. `9440f9c` F31: `if`/`while`/`until`/`for` ... `fi`/`done` count as groups (at any word position); a `;` inside a group opened after the check, `elif cond; then`, and a check ending a `then` branch are no longer refused.
3. `75025f6` F30: `apt_re` runs through `2>&1`, `>&N`, `&>file`.
4. `a3dffc8` F32: `lead_strip` strips a `(` glued to the command word.
5. `d915122` F33, F27 and the minors: `ONBUILD RUN` and `ONBUILD ADD` are read; a quoted `ADD` source is refused; a download inside a check's own command (`sha256sum -c <(curl …)`) is refused; a negative control that a remote `ADD` in the toolchain section is refused.
6. `dcc50cc` Header documents the depth rule and what the lint still cannot see; `changelog.d/441.md`.

**Documentation pages changed:** none under `docs/` (the plan names none; the rules live in the header of `tools/pins.sh`). `changelog.d/441.md` added.

**Build result:** the one configured suite (`shell`) has `build` = `true`; it exits 0. Not graded here: the suites and the acceptance criteria are `/codeo:qc`'s. For its information: `bash tests/run.sh pins image-verify changelog` exit 0, `shellcheck tools/pins.sh tests/pins.test.sh` silent and `bash tools/pins.sh check` silent were reported by every task, and the whole suite's one failure, `tests/review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (want 15, got 127), fails the same way without this branch's changes: it shims `rm`, and `rm` in this container is a guard wrapper.

**Deviations from the plan, and why** (the rulings made at pre-flight from agy's plan review, and during execution):
- Depth is compared with the running minimum since the check, not the check's static depth (agy finding 1): a new `{ … }` group after an enclosed check closes would otherwise be falsely refused.
- Task 2 also treats `for` as an opener, counts openers at any word position, and exempts a `;` before `then`/`do` (agy finding 2). Fixtures for the running-minimum case and its static twin, the stray-closer clamp, `elif`, `for … done` and `{ if …; fi; }` were added (Task 1's review minors).
- Task 4 strips only a glued `(`; the plan's `{echo …; }` fixture was dropped because `{echo` is a shell syntax error (agy finding 3).
- Task 6's header words and assertion agree (agy finding 4).
- `/codeo:implement` ran every dispatch on `sonnet` (`models.subagent` unset), including reviewers and the final whole-branch review.

**Known remaining gaps, all named in the header, none a regression:** a bare `if`, `for`, `while` or `until` used as an argument (`check && echo "waiting for it" || true`), or a quoted `(`/`{`, opens a phantom group and can hide a later `||` or `;`: this is fail-open and follows from counting openers at any word position; the engineer may want it filed as its own issue. Fail-closed false refusals: a quoted `;`, `case … esac`, `(npx --yes pkg@x.y.z)`, `--checksum="sha256:…"` quoted inside the flag. `wget -qO- URL | sha256sum -c -` is taken as a check (pre-existing). Minors not fixed: `changelog.d/441.md` omits the ungrouped later `;`; the header's "cannot see" paragraph is dense; `ONBUILD ONBUILD RUN` is not read (Docker rejects it).

**Overlap:** none (`overlap.sh` printed nothing at the start of the round).

### Round 2
2026-12-20
(send-back from qc.md round 1)

**Base sync:** `sync-main.sh` merged `origin/main` (1 commit, `e486a2f`, #517: triage-scan, prune and plansDir work). It changed 22 files; none is `tools/pins.sh`, `tests/pins.test.sh` or `changelog.d/441.md`, so there is nothing of this branch's work to re-check against it. `overlap.sh 441`: nothing printed.

**Findings checked against the code before any change** (`superpowers:receiving-code-review`): F1 and F2 both reproduced (each probe line exits 1 on the base commit `a963478` and 0 on the graded head) and both are the implementer's: each is a widening ruled in Task 2 beyond what the plan said. F3 and F4 hold. F5 (`review.test.sh`, environmental) is not this change's and needs no work. No finding was disputed, so no question is raised.

**Built** (commits `756b519` and `7952de5`, in `tools/pins.sh`, `tests/pins.test.sh` and `changelog.d/441.md`):
1. F1: `then|do` is gone from `hand_re`; a check in an `if`, `while` or `until` condition is refused again. Two fixtures.
2. F2: `group_depth` counts `if`, `while`, `until`, `for`, `{` and `(` only where a command word stands (stage start, after `then`, `else`, `elif`, `do`, `!`, or after an opener), so `echo "waiting for it"`, `echo if`, `echo while`, `printf "(%s"`, `echo "("` and `echo {` no longer open a phantom group. Seven fixtures, each refused; accepting twins for a real `if`/`for`/`{ … }` after the check.
3. F3: the stage is split with `read -ra`, so no pathname expansion runs against the host filesystem. No fixture: none was found that fails before the fix.
4. F4: `hand_re`'s bracket expression is plain; `fi)` and `fi}` count as closers in the immediate-closer loop. The accepting fixtures hold the check inside the `if` (`(if …; then curl … && sha256sum -c …; fi) && tar …`). The QC report's literal shape `curl … && (if …; then sha256sum -c …; fi) && tar` stays refused, correctly: the check is inside the `if`, so the download is not guaranteed one.
5. `changelog.d/441.md` names the ungrouped later `;` and a check in a condition.
6. `7952de5` header wording after the review: the quoted-separator form that still hides an opener is a quoted `&&`, `||` or `|` (a quoted `;` is itself refused), and a literal `$(` hides one when single-quoted, in `$'…'` or backslash-escaped.

**Documentation pages changed:** none under `docs/`; the header of `tools/pins.sh` is the documentation and now matches the code.

**Build result:** the `shell` suite's `build` is `true`: exit 0. Not graded here. For QC's information: `bash tests/run.sh pins image-verify` printed "all cases passed" and `bash tools/pins.sh check` printed nothing (exit 0) after the last commit; `shellcheck` on both files is silent.

**Deviations from the plan, and why:** none beyond QC's findings: F2's command-position rule is what the plan's Task 2 asked for (openers where a command word stands) and the earlier any-word-position ruling is withdrawn.

**Known remaining gaps, all named in the header and all present before this round (the base commit refused them, the previous head passed them, and this head still passes them):** a literal `$(` in single quotes, `$'…'` or after a backslash, and an opener after a quoted `&&`, `||` or `|`, hide a later `||`, `&` or `;`. Not fixed here: a text lint cannot see quoting, and the plan rules out a shell parser. QC may weigh them; they are not new in this round.

### Round 3
2026-12-20
(send-back from qc.md round 2)

**Base sync:** `sync-main.sh`: the branch already contains `origin/main`; nothing to re-check. `overlap.sh 441`: nothing printed.

**Findings checked against the code before any change** (`superpowers:receiving-code-review`): F1 reproduced by QC's own probes and mine (each line below exits 1 on the base commit `a963478` and 0 on the graded head) and holds: the plan asked for depth tracking, and the pre-strip that runs ahead of it loses the closer. F2 and F3 hold. F4 (the gaps the header already names) and F5 (`review.test.sh`, environmental) need no work. No finding was disputed, so no question is raised.

**Built** (commit `85fee10`, in `tools/pins.sh` and `tests/pins.test.sh`):
1. F1: neither `apt_re` nor `url_re` consumes `)` any more (`[^;&|)]` and a `)` in the URL class), so the `)` that closes a `(` or `$(` reaches `group_depth`. Refused fixtures, each failing before the change: `C && (apt-get install -y /a.deb) || true`, `C && (apt-get install -y /a.deb); sh /a`, `C && (echo https://e.test/ok) || true`, `C && v=$(apt-get install -y /a.deb) || true`; accepting twins: the first and last with `&& …` after the group instead.
2. F2: `apt_re` skips `[0-9]*[<>]&[0-9-]*` (input as well as output redirections): `C && apt-get install -y /a.deb 0<&- && sh /a` passes.
3. F3: the comment in `check_run` no longer says a `;` before `then` or `do` hands over.

**Documentation pages changed:** none; the header and `changelog.d/441.md` already describe the rules and needed no change.

**Build result:** the `shell` suite's `build` is `true`: exit 0. Not graded here. For QC's information: `bash tests/run.sh pins image-verify` printed "all cases passed" after the last commit, `shellcheck` on both files is silent, and `bash tools/pins.sh check` printed nothing (exit 0). My probes on scratch copies of the three Dockerfiles: the four F1 lines exit 1; the shipped agy shape, `if … fi`, `for … done` and `{ …; }` after a check pass; `if curl … && sha256sum -c …; then /a; fi` and `echo "waiting for it" || true` are refused.

**Deviations from the plan, and why:** none.

**Known remaining gaps, all named in the header and all present before this round:** a literal `$(` in single quotes, `$'…'` or after a backslash, and an opener after a quoted `&&`, `||` or `|`, hide a later `||`, `&` or `;`. Not fixed: a text lint cannot see quoting, and the plan rules out a shell parser.

### Round 4
2026-12-20
(send-back from qc.md round 3)

**Base sync:** `sync-main.sh`: the branch already contains `origin/main`; nothing to re-check. `overlap.sh 441`: nothing printed.

**Findings checked against the code before any change** (`superpowers:receiving-code-review`): F1 and F2 reproduced (F1: each line below exits 1 on the base commit `a963478` and 0 on the graded head; F2: `sh -c 'false && echo hi &>/dev/null'` exits 0 under dash, `/bin/sh` here and in the images) and both hold; F3 holds. F4 (`(npx --yes pkg@x.y.z)` message), F5 (a quoted `--checksum` flag in `ADD`), F6 (the named gaps) and F7 (`review.test.sh`, environmental) are non-blocking and left for the engineer or QC; none is disputed, so no question is raised.

**Built** (commit `0163ad1`, in `tools/pins.sh`, `tests/pins.test.sh` and `changelog.d/441.md`):
1. F1: `group_depth` pads `<` and `>` with spaces, as it does `(` and `)`, so `}`, `fi` and `done` followed by a redirection are words of their own and count as closers. Refused fixtures, each failing before the change, after `curl … && sha256sum -c /a.sha && `: `while read l; do echo $l; done</list || true`, `if [ -f /k ]; then rm /k; fi>/dev/null || true`, `{ rm /k; }>/dev/null || true`, `for f in a; do rm $f; done>/dev/null; sh /a`; accepting twins with `&& sh /a` after the redirected group. The header's depth sentence now says a closer glued to a redirection counts.
2. F2: `&>file` is a lone `&`: `&>>?` is gone from `apt_re` and the `>`-follows exception from the cutting loop's lone-`&` rule (the `[<>]&` look-behind stays for `2>&1`, `>&2`, `0<&-`). `… && apt-get install -y x &>/dev/null` is refused after the check (base 0, previous head 0); no existing fixture accepted `&>`. The header says only `2>&1`, `>&N` and `<&N` are redirections there and that `&>file` is a lone `&`.
3. F3: a third bullet in `changelog.d/441.md` names what a text lint cannot see (a literal `$(` in single quotes, `$'…'` or backslash-escaped, an opener after a quoted `&&`, `||` or `|`).

**Documentation pages changed:** none under `docs/`; the header of `tools/pins.sh` and `changelog.d/441.md` are the documentation.

**Build result:** the `shell` suite's `build` is `true`: exit 0. Not graded here. For QC's information: `bash tests/run.sh pins image-verify` printed "all cases passed" after the last commit, `shellcheck` on both files is silent, and `bash tools/pins.sh check` printed nothing (exit 0). My probes on scratch copies of the three Dockerfiles, base / head: the four F1 lines 1 / 1 (previous head 0); `{ rm /k; } 2>&1 || true`, `{ rm /k; } >&2 || true`, `( cat /a )>/dev/null || true`, `cat <(echo a)>/dev/null || true` all 1 / 1; the shipped agy shape 0 / 0; `if curl … && sha256sum -c …; then /a; fi`, `echo "waiting for it" || true` and `(apt-get install -y /a.deb) || true` still 1 / 1; `{ rm /k; }>/dev/null && sh /a` 0 / 0.

**Deviations from the plan, and why:** none.

**Known remaining gaps, all named in the header and all present before this round:** a literal `$(` in single quotes, `$'…'` or after a backslash, and an opener after a quoted `&&`, `||` or `|`, hide a later `||`, `&` or `;`. Not fixed: a text lint cannot see quoting, and the plan rules out a shell parser.

### Round 5
2026-12-20
(send-back from qc.md round 4)

**Base sync:** `sync-main.sh`: the branch already contains `origin/main`; nothing to re-check. `overlap.sh 441`: nothing printed.

**Findings checked against the code before any change** (`superpowers:receiving-code-review`): F1 reproduced: with the prefix `curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && `, `echo "ok; else fail" || true`, `echo "ok; elif fail" && x || true && y`, `echo "ok; else fail"; sh /a` and `echo "x;  else y" || true` each exit 1 on the base commit `a963478` and 0 on the graded head; the same lines with `; fi`, `; }` or `; )` stay refused. F2 reproduced: `if [ -f /k ]; then curl -o /a https://e.test/1 && sha256sum -c /a.sha; fi>/dev/null && tar -xzf /a` was refused on both. F3 holds: the sentence on a check in an if, while or until condition described a refusal under "What it cannot see".

**Built** (commit `a551614`, in `tools/pins.sh` and `tests/pins.test.sh`):
1. F1: both `else`/`elif` sibling rules (the hand-over after the check's own `;`, and the sibling skip in the separator loop) now need group depth above 0, since an `else` or `elif` branch exists only inside an open `if`. Four refused fixtures (`check_refuses_a_quoted_else_or_elif_outside_any_if`), each failing before the change; the real `if …; then check; else …; fi` fixtures still pass.
2. F2: `hand_re` takes `<` and `>` after `fi`, as it does after `}` and `)`; fixture `check_accepts_a_redirection_glued_after_the_fi_that_ends_a_check` (`fi>/dev/null` and `fi</dev/null`).
3. F3: the sentence moved from "What it cannot see" into the rules paragraph, after the redirection sentence; the test's `condition of an if` word is still in the header.

**Documentation pages changed:** none under `docs/`; the header of `tools/pins.sh` is the documentation. `changelog.d/441.md` is unchanged.

**Build result:** the `shell` suite's `build` is `true`: exit 0. Not graded here. For QC's information: `bash tests/run.sh pins image-verify` printed "all cases passed", `shellcheck` on both files is silent, and the four lines of F1 and the `fi>` line of F2 probe as base 1 / head 1 and base 1 / head 0 respectively.

**Deviations from the plan, and why:** none. The fix was small and was made directly rather than through a dispatched subagent.

**Known remaining gaps:** unchanged from round 4 (the quoted-opener and escaped-`$(` cases in the header).

## Log

- 2026-12-20 — implemented: 6 plan tasks, build passes · cost: codeo 1.4.0 · 72m · sonnet-5-5 693k in + 18.2M cached / 106k out · time: model 72m11s · tools 0m13s · network 0m01s · engineer 0m00s · idle 0m00s · wall 72m25s · on linux-x86_64
- 2026-12-20 — implemented round 2 (qc round 1: F1-F4), build passes · cost: codeo 1.4.0 · 32m · sonnet-5-5 386k in + 7M cached / 42k out · time: model 12m58s · tools 3m49s · network 0m02s · engineer 14m46s · idle 0m00s · wall 31m35s · on linux-x86_64
- 2026-12-20 — implemented round 3 (qc round 2: F1-F3), build passes · cost: codeo 1.4.0 · 13m · sonnet-5-5 97k in + 2.4M cached / 14k out · time: model 11m07s · tools 2m20s · network 0m02s · engineer 0m00s · idle 0m00s · wall 13m29s · on linux-x86_64
- 2026-12-20 — implemented round 4 (qc round 3: F1-F3), build passes · cost: codeo 1.4.0 · 8m · sonnet-5-5 94k in + 2.3M cached / 15k out · time: model 6m28s · tools 1m21s · network 0m01s · engineer 0m00s · idle 0m00s · wall 7m50s · on linux-x86_64
- 2026-12-20 — implemented round 5 (qc round 4: F1-F3), build passes · cost: codeo 1.4.0 · 3m · sonnet-5-5 151k in + 1.7M cached / 6k out · time: model 1m02s · tools 2m19s · network 0m01s · engineer 0m00s · idle 0m00s · wall 3m22s · on linux-x86_64
