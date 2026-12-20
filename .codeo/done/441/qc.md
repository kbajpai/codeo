# Issue #441 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/441 |
| Branch | `fix/441-close-tools-pins-sh-check` |
| Updated | 2026-12-20 |

## Where this stands

Round 5 is written and clears: round 4's blocking finding is fixed and agy found nothing blocking. The four acceptance criteria are met, and the whole suite's one failure is unrelated and also fails on `origin/main`. One fail-open shape remains in the family the header already names, recorded below as non-blocking.

## Questions

None.

## Notes

- 2026-12-20 — agy asked for (`/codeo:qc agy`): ran, no Claude reviewer (agy alone). Sent `criteria.md` 392 bytes, `diff.patch` 42197 bytes, `description.txt` 103 bytes; `repoContext` false.

## Outcome

### Round 1 — 2026-12-20

Graded base: 408712eb242449959c6a344776155dff91b38a4f

Graded head: `80b8273` (code head `dcc50cc`). `sync-main.sh --abort-on-conflict`: "the branch already contains origin/main". `overlap.sh 441` and `overlap.sh --outside 441`: nothing printed, exit 0.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true` ("suite shell needed for unclassified paths: .codeo/441/implement.md, .codeo/441/init.md, .codeo/441/plan.md, changelog.d/441.md, tools/pins.sh"), exit 0. No `deploy=` line: no shared environment is configured.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh` (whole suite, the one suite): `=== FAIL: review.test.sh`, `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `1 case(s) failed`, `failed: review.test.sh`. Every other file passed, `pins.test.sh` and `image-verify.test.sh` included. The failure is not this change's: the diff touches neither `review.sh` nor `review.test.sh`, and the same file fails the same way on a throwaway worktree of `origin/main` (`1 case(s) failed`, `failed: review.test.sh`); the case shims `rm`, and `rm` in this container is a guard wrapper (`type rm` names `/workspaces/.claude/rm-guard/…/rm`).

| Criterion | Verdict | Settled by |
|---|---|---|
| A fixture for `check && x \|\| true && y` fails the check, and a fixture for the shipped agy shape passes it | met | `tests/pins.test.sh` `check_refuses_a_check_whose_status_is_thrown_away` (ungrouped line) and `check_accepts_a_later_or_that_a_final_and_still_guards` (shipped shape); probes on a scratch copy: ungrouped `exit=1 … followed later by \|\|`, grouped agy shape `exit=0` |
| Each of F30, F31 and F32 has a fixture that passes, or a header line that names it | met | `check_accepts_a_redirection_after_an_apt_install`, `check_accepts_a_semicolon_inside_a_later_group`, `check_accepts_a_paren_glued_to_the_checks_echo`; each probe `exit=0` here |
| The `tools/pins.sh` header lists `ONBUILD RUN` and the ungrouped `\|\| x && y` case if they remain unseen | met | both are now read and refused (probes `exit=1`); the header says so (`tools/pins.sh:16`, `:26`) and no longer lists either as unseen |
| `bash tests/run.sh pins image-verify` passes | met | the whole `bash tests/run.sh` above reported only `review.test.sh` failing, so `pins` and `image-verify` passed |

**Documentation.** The plan says no page under `docs/` moves; checked: no page under `docs/` describes the lint's rules, only the header of `tools/pins.sh` does. The header is accurate about the depth rule, `ONBUILD`, and the listed false refusals, but it documents, as an accepted limit, the very gap F2 below turns into a regression. `changelog.d/441.md` is in the form of `392.md`; it omits the ungrouped later `;` (minor, F6). Overlay rules (`invariants-extra`) and wiki rules: none (exit 3).

#### Review — agy

source: agy — summary: all four criteria are addressed; one blocking regression and two non-blocking issues.

- F1 (source: agy, verified here) — `tools/pins.sh:219` `hand_re` includes `then|do`, so a `;` before `then` or `do` is treated as a hand-over and a check in the condition of an `if`, `while` or `until` is no longer refused.
- F3 (source: agy, non-blocking, not reproduced here) — `tools/pins.sh:201` `group_depth` iterates `for w in $t` unquoted: pathname expansion against the working directory, so a glob in a `RUN` stage (`rm -rf /var/lib/apt/lists/*`) can miscount depth if an entry is named `if`, `fi`, `{` and so on.
- F4 (source: agy, non-blocking) — `tools/pins.sh:219` `[[:space:]\\)}]` holds a literal backslash, and `tools/pins.sh:255` `fi([[:space:]]|$)` does not match `fi)`, so `curl … && (if [ -f /k ]; then sha256sum -c /a.sha; fi) && tar -xzf /a` is falsely refused (it was refused on the base commit too).

#### Findings

- **F1 — blocking, `/codeo:implement`'s.** A check in the condition of an `if` or `while` passes again: `RUN if curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && chmod +x /a; then /a; fi` and `RUN while curl … && sha256sum -c /a.sha && chmod +x /a; do ( break ) done` exit 1 on the base commit (`a963478`) and exit 0 here. A failed checksum there only skips the `then`, so the RUN still exits 0 and the build goes on. Root cause: the implementer's ruling 2 for Task 2 (`;` before `then`/`do` is never refused) became `then|do` in `hand_re` (`tools/pins.sh:219`, used at `:262-263`, `:277`). The plan asked only for a check that ends a `then` or `else` branch to count like one that ends a group, and its own Global Constraints say fail-open comes before fail-closed. agy's note that `then|do` is not needed for any valid fixture (an opener's `;` is already at a deeper depth, and `elif … ; then` is skipped by `sib`) is the direction.
- **F2 — blocking, `/codeo:implement`'s (found by this pass's probes, not by a reviewer).** An ordinary word after a check opens a phantom group and hides a thrown-away `||`, `&` or `;`. On the base commit each line below exits 1; here each exits 0: `C && echo "waiting for it" || true`, `C && echo done for now; sh /a`, `C && echo if || true`, `C && echo while & sh /a`, `C && printf "(%s" x || true`, `C && echo "(" ; sh /a`, `C && echo { ; sh /a` (`C` being `curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c -`). Root cause: Task 2's ruling 2 made `group_depth` (`tools/pins.sh:193-208`) count `if`, `for`, `while`, `until` at any word position; the plan's Task 2 said at a stage's start or after `;`, `then`, `do`, `else`. The header documents it (`tools/pins.sh:38-39`) as a limit, but the limit is new and is hit by plain English in an `echo`, which is the thing the lint exists to stop. The shape of the fix is the plan's: openers only where a command word stands, and the quoted text of a stage not counted for `(`, `{`, `)`, `}`; the header then says what remains.
- **F3 — non-blocking** (agy, above): glob expansion in `group_depth`.
- **F4 — non-blocking** (agy, above): the `fi)` false refusal (pre-existing) and the stray backslash.
- **F5 — non-blocking, neither skill's:** `tests/review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails in this container on `origin/main` too (the `rm` guard wrapper). Pre-existing; not this change's.
- **F6 — non-blocking, `/codeo:implement`'s:** `changelog.d/441.md` omits the ungrouped later `;` among what is now refused; the header's "cannot see" paragraph is one dense run-on; `(npx --yes pkg@x.y.z)` is falsely refused; `--checksum="sha256:…"` quoted inside the flag is falsely refused. All named in `implement.md`; none blocks.

No issue was filed from this pass.

**Routing.** F1 and F2 are blocking and are the code's, not the plan's: each is a widening the implementer ruled for beyond what Task 2 said, and each lets through a thrown-away check the base commit refused. Fix both with a fixture each (the lines above), and re-run `bash tests/run.sh pins image-verify`; then `/codeo:qc` again. F3, F4 and F6 may ride along.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-20

Graded base: ac2ea69aeb2a83e2e76548a0f755549643cfe7e2

Behind: merged 1 commit(s) from origin/main before grading

`sync-main.sh --abort-on-conflict`: "merged origin/main (1 commit(s))", exit 0. Also changed on `origin/main`: `ac2ea69` (#518, doctor and version tests); it touches 21 files, none of them `tools/pins.sh`, `tests/pins.test.sh` or `changelog.d/441.md`, so there is nothing of this branch's work to re-check against it. Graded head: `ba79c2a` (code head `7952de5`). `overlap.sh 441` and `overlap.sh --outside 441`: nothing printed, exit 0.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true` (suite shell needed for unclassified paths: `.codeo/441/{implement,init,plan,qc}.md`, `changelog.d/441.md`, `tools/pins.sh`), exit 0. No `deploy=` line: no shared environment is configured.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh` (whole suite): `=== FAIL: review.test.sh`, `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `1 case(s) failed`, `failed: review.test.sh`; every other file passed, `pins.test.sh` and `image-verify.test.sh` included. The failure is not this change's (finding F5, and round 1: same case, same result on `origin/main`; the `rm` in this container is a guard wrapper).

| Criterion | Verdict | Settled by |
|---|---|---|
| A fixture for `check && x \|\| true && y` fails the check, and a fixture for the shipped agy shape passes it | met | `tests/pins.test.sh` `check_refuses_a_check_whose_status_is_thrown_away` and `check_accepts_a_later_or_that_a_final_and_still_guards`; probes on a scratch copy: ungrouped `C && tar xf /a \|\| true && echo y` exit 1, shipped shape `C && tar xf /a && { agy install \|\| true; } && agy --version` exit 0 |
| Each of F30, F31 and F32 has a fixture that passes, or a header line that names it | met | `check_accepts_a_redirection_after_an_apt_install`, `check_accepts_a_semicolon_inside_a_later_group`, `check_accepts_a_paren_glued_to_the_checks_echo`; the three pass in the suite run above |
| The `tools/pins.sh` header lists `ONBUILD RUN` and the ungrouped `\|\| x && y` case if they remain unseen | met | both are now read and refused; the header (`tools/pins.sh:16`, `:26-29`) says so and lists neither as unseen |
| `bash tests/run.sh pins image-verify` passes | met | the whole-suite run above: only `review.test.sh` failed, so `pins` and `image-verify` passed |

**Round 1's blocking findings.** F1 (blocking in round 1) — fixed by `756b519`: `RUN if curl … && sha256sum -c /a.sha && chmod +x /a; then /a; fi` exits 1 (prev head 0, base 1), as does the `until` form. F2 (blocking in round 1) — fixed by `756b519`: `C && echo "waiting for it" || true`, `echo done for now; sh /a`, `echo do if || true` all exit 1 (prev 0, base 1). The real `if … fi`, `for … done`, `{ …; }` and `$(… || …)` after a check still pass.

**Documentation.** The plan moves no page under `docs/`; checked: none describes these rules, the header of `tools/pins.sh` does. The header agrees with the code on the depth rule, command-position openers, `ONBUILD` and the listed gaps, except one stale line (F3). `changelog.d/441.md` now names the later `;` and a check in a condition. Overlay rules (`invariants-extra`) and wiki rules: none (exit 3).

#### Review — agy

source: agy — summary: criteria met; one blocking fail-open regression, two non-blocking.

- F1 (source: agy, verified here) — `tools/pins.sh:228-232`: `apt_re` and `url_re` run over the whole RUN before `group_depth` counts, and neither character class excludes `)`.
- F2 (source: agy, non-blocking, not reproduced here) — `tools/pins.sh:228`: `apt_re` skips `>&` and `&>` but not `<&`, so `apt-get install -y /a.deb 0<&-` cuts at a lone `&` and is refused (fail-closed).
- F3 (source: agy, non-blocking, verified by reading) — `tools/pins.sh:273-274` comment says a `;` "that precedes then or do, hands over", which the code (`hand_re`), the header and the tests no longer do.

#### Findings

- **F1 — blocking, `/codeo:implement`'s (source: agy; also reproduced by this pass's probes).** A closing `)` eaten by the apt or URL stripper leaves group depth above the check's, hiding a later `||`, `&` or `;`. On a scratch copy each line below exits 1 on the base commit (`a963478`) and 0 here (and 0 on the previous head): `C && (apt-get install -y /a.deb) || true`, `C && (apt-get install -y /a.deb); sh /a`, `C && (echo https://e.test/ok) || true`, `C && v=$(apt-get install -y /a.deb) || true` (`C` being `curl -fsSL https://e.test/a.deb -o /a.deb && echo "s  /a.deb" | sha256sum -c -`). `{ apt-get install -y /a.deb; } || true` is still refused, because the `;` stops the stripper before the `}`. Root cause: `check_run` replaces `apt_re` (`[^;&|]`) and `url_re` (`[^[:space:]"'';&|]*`) matches over the full text before the cutting loop, and both classes match `)`, so the `)` never reaches `group_depth` while its `(` or `$(` does. Not mentioned in `implement.md` or the header. The shape of the fix: neither class may consume `)`, then a fixture each (subshell and `$(…)` around an `apt-get install` and around a bare URL, refused after the check), and an accepting twin where the closed group is followed by `&&`.
- **F2 — non-blocking, `/codeo:implement`'s (source: agy):** `<&` input redirections after an `apt-get install` are falsely refused (fail-closed). Fold it into `apt_re` with `>&` if F1's change touches it anyway.
- **F3 — non-blocking, `/codeo:implement`'s (source: agy):** the comment at `tools/pins.sh:273-274` still says a `;` before `then` or `do` hands over. Remove the clause.
- **F4 — non-blocking, `/codeo:implement`'s:** the gaps the header already names (a literal `$(` that is single-quoted, in `$'…'` or backslash-escaped, and an opener after a quoted `&&`, `||` or `|`) still pass shapes the base commit refused (`C && echo '$(' || true`, `C && echo "a | if b" || true`: base 1, head 0). They are documented as limits of a text lint and the plan rules out a shell parser, so they are recorded, not blocking.
- **F5 — non-blocking, neither skill's:** `tests/review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails here and on `origin/main` (the `rm` guard wrapper). Pre-existing; not this change's.

No issue was filed from this pass.

**Routing.** F1 is blocking and the code's: the plan asked for depth tracking, and the pre-strip it runs on is what loses the `)`. Fix it with a fixture per shape and re-run `bash tests/run.sh pins image-verify`; F2 and F3 may ride along; then `/codeo:qc` again.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-20

Graded base: ac2ea69aeb2a83e2e76548a0f755549643cfe7e2

`sync-main.sh --abort-on-conflict`: "the branch already contains origin/main", exit 0, so no `Behind:` line and no files to re-check. Graded head: `9c1cc70` (code head `85fee10`). `overlap.sh 441` and `overlap.sh --outside 441`: nothing printed, exit 0.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true` (suite shell needed for unclassified paths: `.codeo/441/{implement,init,plan,qc}.md`, `changelog.d/441.md`, `tools/pins.sh`), exit 0. No `deploy=` line: no shared environment is configured.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh` (whole suite): `=== FAIL: review.test.sh`, `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `1 case(s) failed`, `failed: review.test.sh`; every other file passed, `pins.test.sh` and `image-verify.test.sh` included. The failure is the one rounds 1 and 2 recorded (F5 below): it fails the same way on `origin/main`.

| Criterion | Verdict | Settled by |
|---|---|---|
| A fixture for `check && x \|\| true && y` fails the check, and a fixture for the shipped agy shape passes it | met | `tests/pins.test.sh` `check_refuses_a_check_whose_status_is_thrown_away` and `check_accepts_a_later_or_that_a_final_and_still_guards`; probes on a scratch copy: `C && tar xf /a \|\| true && echo y` exit 1, `C && tar xf /a && { agy install \|\| true; } && agy --version` exit 0 |
| Each of F30, F31 and F32 has a fixture that passes, or a header line that names it | met | `check_accepts_a_redirection_after_an_apt_install`, `check_accepts_a_semicolon_inside_a_later_group`, `check_accepts_a_paren_glued_to_the_checks_echo`; all pass in the suite run above |
| The `tools/pins.sh` header lists `ONBUILD RUN` and the ungrouped `\|\| x && y` case if they remain unseen | met | both are read and refused; the header (`tools/pins.sh:16`, `:26-29`) says so and lists neither as unseen |
| `bash tests/run.sh pins image-verify` passes | met | the whole-suite run above: only `review.test.sh` failed, so `pins` and `image-verify` passed |

**Earlier blocking findings.** F1 of round 2 (blocking in round 2) — fixed by `85fee10`: `C && (apt-get install -y /a.deb) || true`, `C && (apt-get install -y /a.deb); sh /a`, `C && (echo https://e.test/ok) || true` and `C && v=$(apt-get install -y /a.deb) || true` all exit 1 now (base 1, previous head 0). Round 1's F1 and F2 (blocking in round 1) stay fixed (`756b519`): the `if`/`while` condition lines and `echo "waiting for it" || true` still exit 1. This pass re-ran 45 probe lines on scratch copies of the three Dockerfiles against the base commit `a963478` and this head; none of the shapes round 1 and 2 reported is accepted by this head except the documented ones (see F4).

**Documentation.** The plan moves no page under `docs/`; checked: none describes these rules, the header of `tools/pins.sh` does. The header is accurate except for two points: the closers it says are counted "wherever they stand" are not when a redirection is glued to them (F1), and it calls `&>file` a redirection (F2). `changelog.d/441.md` is in the form of `392.md`. Overlay rules (`invariants-extra`) and wiki rules: none (exit 3).

#### Review — Claude

source: claude (opus reviewer, `QC review:`) — verdict "With fixes": one Critical, one Important, three Minor; every acceptance criterion met with real fixtures.

- F1 (source: claude, reproduced here) — Critical, `tools/pins.sh:209-218` (`group_depth`): only `(` and `)` are split out into their own words, so `}`, `fi` and `done` count only when they stand alone as words.
- F2 (source: claude, reproduced here) — Important, `tools/pins.sh:31-32` and `apt_re` at `:228`: `&>file` is described as a redirection.
- F3 (source: claude, non-blocking) — Minor, `changelog.d/441.md`: lists the tightenings but not the few shapes now accepted that the base refused.
- F4 (source: claude, non-blocking) — Minor, `tools/pins.sh:141`: `(npx --yes pkg@1.2.3)` is refused with a confusing message.
- F5 (source: claude, non-blocking) — Minor, `check_add`: a fully quoted `ADD "--checksum=sha256:<hex>" https://… /x` is accepted, which Docker rejects.

The reviewer set aside, with reasons: a gpg `--show-keys` check followed by `|| true && y` (predates this change and the header says `--show-keys` verifies nothing), `wget -qO- URL | sha256sum -c -` taken as a check (predates, in the header), a quoted `;` and `case … esac` after a check (fail-closed, in the header), heredoc and JSON-form `ADD` (in the header), the shasum fallback and the example Dockerfile (out of scope), header wording density.

#### Findings

- **F1 — blocking, `/codeo:implement`'s (source: claude, reproduced here).** A closer glued to a redirection is not counted, so depth stays above the check's and a later top-level `||`, `&` or `;` is let through. On a scratch copy each line below exits 1 on the base commit (`a963478`) and 0 here, with the prefix `curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && `: `while read l; do echo $l; done</list || true`, `if [ -f /k ]; then rm /k; fi>/dev/null || true`, `{ rm /k; }>/dev/null || true`, `for f in a; do rm $f; done>/dev/null; sh /a`. With a space before the redirection (`done </list || true`) it is refused, so the miss is in the word split. These are valid shell: a redirection operator ends a word, so `}>/dev/null`, `fi>/dev/null` and `done</list` close their groups in dash (`/bin/sh` here and in the images). Root cause: `group_depth` (`tools/pins.sh:209-218`) pads only `(` and `)` before `read -ra` splits the stage on whitespace, so `}`, `fi` and `done` are recognised only as whole words; the header's "it counts the closers ) } fi done wherever they stand" is untrue for them. The shape of the fix: pad `<` and `>` (and `&`-redirections' `>`) with spaces the way `(` and `)` are, or match a closer followed by a redirection; then a fixture each (`}>`, `fi>`, `done<`, `done>`) refused after a check, and an accepting twin with `&&` after the redirected group. Also give the header's depth sentence the same words.
- **F2 — non-blocking, `/codeo:implement`'s (source: claude, reproduced here).** `&>file` is a lone `&` under `/bin/sh` (dash): `sh -c 'false && echo hi &>/dev/null'` exits 0. The header (`tools/pins.sh:31-32`) says a redirection (`2>&1`, `&>file`) after `apt-get install` is skipped "not taken for a lone `&`", and `apt_re` now consumes `&>>?`. Behaviour is the same as on the base commit (`… sha256sum -c /a.sha &>/dev/null` base 0, head 0, and likewise after `apt-get install -y x`), so this is not a regression; but the text and the regex present a fail-open as sound. Fold into F1's change: either treat `&>` as a lone `&` (drop `&>>?` from `apt_re` and the `!= '>'` exception in the cut), or, if that widens the round, correct the header and list `&>` under what it cannot see.
- **F3 — non-blocking, `/codeo:implement`'s (source: claude):** the changelog says only what is now refused and no longer falsely refused; one line could say a literal `$(` or a quoted `&&` before an opener can hide a later `||` (the header lists them).
- **F4 — non-blocking, `/codeo:implement`'s (source: claude):** `RUN (npx --yes pkg@1.2.3)` is refused (base 0, head 1) with the message `npx runs pkg@1.2.3) with no pinned version`; fail-closed and named in the header. Stripping a trailing `)` from the package word would fix it.
- **F5 — non-blocking, `/codeo:implement`'s (source: claude):** a fully quoted `ADD "--checksum=sha256:<hex>" https://… /x` is accepted by `check_add` (base 1, head 0), a form Docker takes as a missing local source and fails; not a fail-open for a download, but the lint endorses it.
- **F6 — non-blocking, `/codeo:implement`'s:** the gaps the header already names (a literal `$(` that is single-quoted, in `$'…'` or backslash-escaped, an opener after a quoted `&&`, `||` or `|`: base 1, head 0 for `C && echo '$(' || true`, `C && echo "a | if b" || true`) stay recorded as limits of a text lint; the plan rules out a shell parser.
- **F7 — non-blocking, neither skill's:** `tests/review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails here and on `origin/main` (the `rm` guard wrapper). Pre-existing; not this change's.

No issue was filed from this pass.

**Routing.** F1 is blocking and the code's: the plan asked for group depth tracking, and its word split loses closers glued to a redirection. Fix it with a fixture per shape and re-run `bash tests/run.sh pins image-verify`; F2 should ride along, F3-F5 may; then `/codeo:qc` again.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-20

Graded base: ac2ea69aeb2a83e2e76548a0f755549643cfe7e2

`sync-main.sh --abort-on-conflict`: "the branch already contains origin/main", exit 0, so no `Behind:` line and no files to re-check. Graded head: `a06d1be` (code head `0163ad1`). `overlap.sh 441` and `overlap.sh --outside 441`: nothing printed, exit 0.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true` (suite shell needed for unclassified paths: `.codeo/441/{implement,init,plan,qc}.md`, `changelog.d/441.md`, `tools/pins.sh`), exit 0. No `deploy=` line: no shared environment is configured.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh` (whole suite): `=== FAIL: review.test.sh`, `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `1 case(s) failed`, `failed: review.test.sh`; every other file passed, `pins.test.sh` and `image-verify.test.sh` included. Same failure as rounds 1-3 (F5 below): the same case fails the same way on `origin/main`.

| Criterion | Verdict | Settled by |
|---|---|---|
| A fixture for `check && x \|\| true && y` fails the check, and a fixture for the shipped agy shape passes it | met | `tests/pins.test.sh` `check_refuses_a_check_whose_status_is_thrown_away` and `check_accepts_a_later_or_that_a_final_and_still_guards`; probes on a scratch copy: `C && tar xf /a \|\| true && echo y` exit 1, the shipped shape `C && tar xf /a && { agy install \|\| true; } && agy --version` exit 0 |
| Each of F30, F31 and F32 has a fixture that passes, or a header line that names it | met | `check_accepts_a_redirection_after_an_apt_install`, `check_accepts_a_semicolon_inside_a_later_group`, `check_accepts_a_paren_glued_to_the_checks_echo`; all pass in the suite run above |
| The `tools/pins.sh` header lists `ONBUILD RUN` and the ungrouped `\|\| x && y` case if they remain unseen | met | both are read and refused; the header (`tools/pins.sh:16`, `:26-29`) says so and lists neither as unseen |
| `bash tests/run.sh pins image-verify` passes | met | the whole-suite run above: only `review.test.sh` failed, so `pins` and `image-verify` passed |

**Earlier blocking findings.** F1 of round 3 (blocking in round 3) — fixed by `0163ad1`: `while read l; do echo $l; done</list || true`, `if [ -f /k ]; then rm /k; fi>/dev/null || true`, `{ rm /k; }>/dev/null || true` and `for f in a; do rm $f; done>/dev/null; sh /a` after a check all exit 1 (base 1, previous head 0), and `&>file` is a lone `&`. F1 of round 2 (blocking in round 2) — fixed by `85fee10`, and F1 and F2 of round 1 (blocking in round 1) — fixed by `756b519`: their probe lines still exit 1. This pass re-ran about 70 probe lines (rounds 1-4's lists and new shapes) on scratch copies of the three Dockerfiles against the base commit `a963478` and this head. The only shapes this head accepts that the base refused are the sound `if … fi`, `for … done`, `{ …; }` groups, `0<&-`, the documented quoted-opener and escaped-`$(` gaps, `C && then if x || true` (a shell syntax error), and the quoted `; else` shape in F1 below. `{ …; }2>/dev/null || true` (accepted) is a syntax error in dash, so it is no gap.

**Documentation.** The plan moves no page under `docs/`; checked: none describes these rules, the header of `tools/pins.sh` does. The header agrees with the code on the depth rule, redirections, `ONBUILD` and the listed gaps, except that it presents the refusal of a check in an `if`/`while`/`until` condition under "What it cannot see" (F3). `changelog.d/441.md` is in the form of `392.md` and now names what a text lint cannot see. Overlay rules (`invariants-extra`) and wiki rules: none (exit 3).

#### Review — agy

source: agy — summary: criteria met; one blocking fail-open, two non-blocking.

- F1 (source: agy, reproduced here) — `tools/pins.sh:272,283-289`: a `;` followed by a stage starting with `else` or `elif` sets `sib=$dd` without requiring depth above 0, so a quoted `; else` at depth 0 sets `sib=0` and every later separator is skipped.
- F2 (source: agy, non-blocking) — `tools/pins.sh:232` `hand_re`: `fi` is not followed by `<` or `>` in the closer test, so a check ending an `if` branch with a glued redirection is falsely refused.
- F3 (source: agy, non-blocking) — `tools/pins.sh:42` and `tests/pins.test.sh:1030`: the header lists a refusal under "What it cannot see".

#### Findings

- **F1 — blocking, `/codeo:implement`'s (source: agy, reproduced here).** A quoted `; else` or `; elif` at group depth 0 hides every later `||`, `&` and `;`. On a scratch copy each line below exits 1 on the base commit (`a963478`) and 0 here, with the prefix `curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && `: `echo "ok; else fail" || true`, `echo "ok; elif fail" && x || true && y`, `echo "ok; else fail"; sh /a`, `echo "x;  else y" || true`. The same line with `; fi`, `; }` or `; )` in the quotes is still refused, so the miss is the sibling skip alone. Root cause: the cutting loop cuts the quoted `;`, and the stage that follows starts with `else` or `elif`; the code at `tools/pins.sh:272` (`nxt=""`) and `:283-289` (`sib=$dd`) treats it as the end of a then-branch although no `if` is open, and because `group_depth` clamps at 0, `sib=0` makes `[[ $sib -ge 0 && $dd -ge $sib ]]` true for every later stage. An `else` or `elif` branch can exist only inside an `if`, so both uses need depth above 0 (`depth[e]` for the first, `$dd` for the second). The shape of the fix: guard both with a depth test, then a fixture each (the four lines above, refused) and an accepting twin that keeps the real `if …; then check; else …; fi` shapes passing; add the header's wording for it only if something remains unseen.
- **F2 — non-blocking, `/codeo:implement`'s (source: agy):** `RUN if [ -f /k ]; then curl -o /a https://e.test/1 && sha256sum -c /a.sha; fi>/dev/null && tar -xzf /a` is refused (base 1, head 1, so not a regression); `hand_re` takes `}` and `)` followed by a redirection but `fi` only before whitespace, `)`, `}` or end. Allow `<` and `>` after `fi`.
- **F3 — non-blocking, `/codeo:implement`'s (source: agy):** the header sentence "a ; before then or do is not a hand-over, so a check in an if, while or until condition is refused" describes a refusal, not a limit, and sits under "What it cannot see". Move it to the rules paragraph.
- **F4 — non-blocking, `/codeo:implement`'s:** the gaps the header already names (a literal `$(` that is single-quoted, in `$'…'` or backslash-escaped, and an opener after a quoted `&&`, `||` or `|`) stay recorded as limits of a text lint; `(npx --yes pkg@x.y.z)` and a quoted `--checksum` flag in `ADD` (round 3's F4, F5) are likewise unchanged and non-blocking.
- **F5 — non-blocking, neither skill's:** `tests/review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails here and on `origin/main` (the `rm` guard wrapper). Pre-existing; not this change's.

No issue was filed from this pass. Four rounds in a row have each found one more way a quoted or glued token skews the group-depth bookkeeping; every fix so far was local and correct. The next round could also add a short list of "quoted `;` followed by an else, elif, fi, `}` or `)` word" fixtures, so the whole family is pinned once.

**Routing.** F1 is blocking and the code's: the plan's depth tracking has to treat `else`/`elif` as sibling markers only inside an open `if`. Fix it with a fixture per shape and re-run `bash tests/run.sh pins image-verify`; F2 and F3 may ride along; then `/codeo:qc` again.

**Verdict: back to `/codeo:implement`.**

### Round 5 — 2026-12-20

Graded base: ac2ea69aeb2a83e2e76548a0f755549643cfe7e2

`sync-main.sh --abort-on-conflict`: "the branch already contains origin/main", exit 0, so no `Behind:` line and no files to re-check. Graded head: `9d97461` (code head `a551614`). `overlap.sh 441` and `overlap.sh --outside 441`: nothing printed, exit 0.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true` (suite shell needed for unclassified paths: `.codeo/441/{implement,init,plan,qc}.md`, `changelog.d/441.md`, `tools/pins.sh`), exit 0. No `deploy=` line: no shared environment is configured. Diff: 8 files changed, 971 insertions, 48 deletions.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh` (whole suite): `=== FAIL: review.test.sh`, `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `1 case(s) failed`, `failed: review.test.sh`; every other file passed, `pins.test.sh` and `image-verify.test.sh` included. The same case fails the same way on `origin/main` (F4 below).

| Criterion | Verdict | Settled by |
|---|---|---|
| A fixture for `check && x \|\| true && y` fails the check, and a fixture for the shipped agy shape passes it | met | `tests/pins.test.sh` `check_refuses_a_check_whose_status_is_thrown_away` and `check_accepts_a_later_or_that_a_final_and_still_guards`; this pass's probes on a scratch copy: `C && x \|\| true && y` exit 1, the shipped shape `C && tar xf /a && { agy install \|\| true; } && test -x /usr/bin/agy` exit 0 |
| Each of F30, F31 and F32 has a fixture that passes, or a header line that names it | met | `check_accepts_a_redirection_after_an_apt_install`, `check_accepts_a_semicolon_inside_a_later_group`, `check_accepts_a_paren_glued_to_the_checks_echo`; all pass in the suite run above |
| The `tools/pins.sh` header lists `ONBUILD RUN` and the ungrouped `\|\| x && y` case if they remain unseen | met | both are read and refused, so neither is listed as unseen; the header (`tools/pins.sh:16`, `:26-29`) says how |
| `bash tests/run.sh pins image-verify` passes | met | the whole-suite run above: only `review.test.sh` failed, so `pins` and `image-verify` passed |

**Earlier blocking findings.** F1 of round 4 (blocking in round 4) — fixed by `a551614`: with the prefix `curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && `, `echo "ok; else fail" || true`, `echo "ok; elif fail" && x || true && y`, `echo "ok; else fail"; sh /a`, `echo "x;  else y" || true` and `echo "ok" ; else true || true` all exit 1 on the base commit `a963478` and now. Round 3's F1 (blocking in round 3) — fixed by `0163ad1`; round 2's F1 (blocking in round 2) — fixed by `85fee10`; round 1's F1 and F2 (blocking in round 1) — fixed by `756b519`. Their probe lines still exit 1. This pass re-ran about 90 probe lines on scratch copies of the Dockerfiles against the base commit and this head; the shapes the head accepts that the base refused are the sound `if … fi`, `for … done` and `{ …; }` groups, `0<&-`, `fi>/dev/null`, the documented quoted-opener and escaped-`$(` gaps, a shell syntax error, and the shape in F1 below.

**Documentation.** No page under `docs/` describes these rules; the header of `tools/pins.sh` does, and it agrees with the code on depth, redirections, `ONBUILD` and the listed gaps, except for F1's shape and F2's duplicate sentence. `changelog.d/441.md` is in the form of `392.md`. Overlay rules (`invariants-extra`) and wiki rules: none (exit 3).

#### Review — agy

source: agy — summary: criteria met; two non-blocking findings, none blocking.

- F1 (source: agy, reproduced here, non-blocking) — `tools/pins.sh:273,289`: a quoted `; else` or `; elif` inside a group that is not an `if` still sets the sibling skip.
- F2 (source: agy, non-blocking) — the header names a check in an `if` condition in two places.

#### Findings

- **F1 — non-blocking, `/codeo:implement`'s (source: agy, reproduced here).** With a group open, a quoted `; else` or `; elif` is taken for the end of a then-branch, since depth is one integer for `(`, `{`, `if`, `for` and `while` alike. On a scratch copy, each line below exits 1 on the base commit and 0 now: `{ C && echo "a; else b" || true; } && sh /a`, `( C && echo "ok; else fail" || true )`, `for u in a b; do C && echo "ok; else fail"; done` (agy's two) and `if [ -f /k ]; then C && echo "x; else y" || true; fi`. The same text with `; fi`, `; }` or `; )` quoted stays refused. A real `then check; else …; fi` is textually identical to the quoted form, so telling them apart needs the quote tracking the plan rules out (a text lint, not a shell parser). It sits with the quoted-opener gaps the header already names, needs a string literal holding `; else` inside a group right after a check, and the round 4 blocking shape (the same text at depth 0, no group) is fixed. Not blocking; the header should name it beside them.
- **F2 — non-blocking, `/codeo:implement`'s (source: agy).** The header says a check in the condition of an `if`, `while` or `until` is refused in the rules paragraph (the sentence moved there) and again under "What it cannot see" (`tools/pins.sh:51`). The two agree, so nothing contradicts; the second is redundant. Cosmetic.
- **F3 — non-blocking, `/codeo:implement`'s:** the gaps the header already names, `(npx --yes pkg@x.y.z)` and a quoted `--checksum` flag in `ADD` stay recorded as in rounds 3 and 4.
- **F4 — non-blocking, neither skill's:** `tests/review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails here and on `origin/main` (the `rm` guard wrapper). Pre-existing; not this change's.

No issue was filed from this pass. Five rounds in a row have each found one more shape of a quoted or glued token skewing the lint's group bookkeeping, and the plan rules out the parser that would end the series. F1 is the one to name in the header or take to `/codeo:triage`; it does not stop the merge.

**Routing.** Nothing blocks: round 4's fix holds, the four criteria are met, and what remains is documented limits of a text lint.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-20 — qc round 1: back to implement (2 blocking) · cost: codeo 1.4.0 · 33m · opus-5-5 296k in + 1.6M cached / 5k out · sonnet-5-5 302k in + 2.6M cached / 8k out · agy 27k in + 12k cached / 50k out (49k thinking, 5m23s, 1 run) · time: model 29m37s · tools 3m37s · network 0m02s · engineer 0m00s · idle 0m00s · wall 33m16s · on linux-x86_64
- 2026-12-20 — qc round 2: back to implement (1 blocking) · cost: codeo 1.4.0 · 12m · opus-5-5 191k in + 1.9M cached / 7k out · sonnet-5-5 193k in + 1.3M cached / 6k out · agy 31k in + 38k cached / 54k out (52k thinking, 5m38s, 1 run) · time: model 6m23s · tools 5m25s · network 0m01s · engineer 0m00s · idle 0m00s · wall 11m49s · on linux-x86_64
- 2026-12-20 — qc round 3: back to implement (1 blocking) · cost: codeo 1.4.0 · 13m · opus-5-5 351k in + 2.2M cached / 27k out · sonnet-5-5 36k in + 1.1M cached / 6k out · time: model 11m06s · tools 1m50s · network 0m01s · engineer 0m00s · idle 0m00s · wall 12m57s · on linux-x86_64
- 2026-12-20 — qc round 4: back to implement (1 blocking) · cost: codeo 1.4.0 · 12m · opus-5-5 326k in + 1.4M cached / 3k out · sonnet-5-5 35k in + 3.8M cached / 8k out · agy 32k in + 38k cached / 52k out (51k thinking, 5m32s, 1 run) · time: model 4m25s · tools 7m26s · network 0m04s · engineer 0m19s · idle 0m00s · wall 12m14s · on linux-x86_64
- 2026-12-20 — qc round 5: clear (0 blocking) · cost: codeo 1.4.0 · 12m · opus-5-5 182k in + 815k cached / 6k out · sonnet-5-5 31k in + 1.2M cached / 5k out · agy 33k in + 38k cached / 49k out (48k thinking, 5m21s, 1 run) · time: model 5m27s · tools 6m18s · network 0m06s · engineer 0m00s · idle 0m00s · wall 11m51s · on linux-x86_64
