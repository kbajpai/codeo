# Issue #391 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/391 |
| Branch | `feat/391-close-pin-check-image-verification` |
| Updated | 2026-12-15 |

## Where this stands

Round 6 is clear: Q6 was answered (c), so F29 is non-blocking and goes to `/codeo:triage` with F30-F33. F24 and F25 are fixed (`cc3a6b2`). The build passes and the whole `bash tests/run.sh` passed (`all cases passed`, exit 0) on the code head `cc3a6b2`; nothing but dossiers has changed since. Next: `/codeo:close`, after the engineer's Task 8 host Docker builds.

## Questions

### Q1 — Must `pins.sh check` refuse a download that is used before it is checked (F1)?

**Why it matters:** decides whether this change goes to `/codeo:close` or back. Probed on a scratch copy of the template: `RUN curl -fsSL https://e.test/x -o /tmp/x && sh /tmp/x && echo "s  /tmp/x" | sha256sum -c -` exits 0, because the approved rule (Q5 rule 2: a check "before the next download or the end of the instruction") only wants some real check after the download. A bare `curl` with no check is refused (control probe, exit 1). This is the shape #344's QC called M1 (`curl … && sh … && … sha256sum -c`) and the intake's "a sha256sum -c that only appears somewhere in the instruction": the new fixtures refuse the text-only form (`true sha256sum -c`), not a real check that runs after the use. All three shipped `RUN`s already satisfy the stricter rule (curl, then its check as the next command). A fix is one rule: the first command after a download, outside its own pipe, must be its check.
**Options:**
- (a) blocking, back to `/codeo:implement` with your answer as the ruling that amends Q5 rule 2 (the plan's Task 1 stays as written; the round adds the rule and a fixture). **Recommended.**
- (b) blocking, back to `/codeo:plan`: a new plan round rewrites Task 1's rules first.
- (c) non-blocking: the approved rule stands, the header names this as a blind spot, the finding goes to `/codeo:triage`.

**Answer:** (a) blocking, back to `/codeo:implement`; the answer is the ruling that amends Q5 rule 2: the first command after a download, outside its own pipe, must be its check. (engineer, 2026-12-14)

### Q2 — Must a check that cannot fail (`… sha256sum -c - || true`) be refused (F2)?

**Why it matters:** probed on scratch copies: `pins.sh check` exits 0 for a download followed by `echo … | sha256sum -c - || true`, and the reviewer found `tests/image-verify.test.sh` also passes when both Claude checks end `|| true`. The shipped Dockerfiles never write it; it is an edit that turns verification off without deleting it, which criterion 2 ("a test fails when the checksum is dropped") does not name. The fix is small: refuse a check stage whose separator is `||` in `check_run`, and refuse `||` after each check in `claude_verified`.
**Options:**
- (a) blocking, fold it into the same send-back as Q1. **Recommended if Q1 is (a) or (b).**
- (b) non-blocking: the header names it as a blind spot; the finding goes to `/codeo:triage`. **Recommended if Q1 is (c).**

**Answer:** (a) blocking, folded into the same send-back: a check followed by `||` is refused in `check_run` and in `claude_verified`. (engineer, 2026-12-14)

### Q3 — Must a check whose exit status is thrown away by `|`, `;`, `&` or `!` be refused, as `|| true` is (F9)?

**Why it matters:** decides whether this change goes to `/codeo:close` or back for a round 3. Your Q2 ruling covered a check followed by `||`; the reviewer found the same defect in four more spellings, and I reproduced three of them here on a scratch copy of the template (all exit 0 from `pins.sh check`): `… && echo "s  /a" | sha256sum -c - | tee /log && chmod +x /a`; `… | sha256sum -c -; chmod +x /a`; `… && ! sha256sum -c /a.sha && chmod +x /a`. A `RUN` runs under `/bin/sh -c` with no `-e` and no `pipefail`, so in each the check cannot fail the build. The reviewer also changed the two Claude checks in the Dockerfiles to end `| cat` and `; chmod …`, and `tests/image-verify.test.sh` still printed `all cases passed`. The shipped Dockerfiles write none of these; the header already names `;` as a blind spot (`a check followed by ; is not refused`) and says nothing of `|`, `&` or `!`. The fix is the same shape as round 2's: in `check_run` fault a check whose next separator is `|`, `&` or a `;` that is not closing a group, or that `lead_strip` found a `!` before; `cannot_fail` in `claude_verified` rejects the same; a fixture and a mutant for each.
**Options:**
- (a) blocking, back to `/codeo:implement`: refuse all four forms in both checkers, with fixtures and mutants, and add the non-blocking F10-F13 below to the same round. **Recommended** (the same principle as Q2, one more round).
- (b) blocking for `|` and `;` only (the two a Dockerfile edit would plausibly write); the header names `&` and `!` as blind spots.
- (c) non-blocking: the header names all four as blind spots and the finding goes to `/codeo:triage`; this round's verdict is clear.

**Answer:** (a) blocking, back to `/codeo:implement`: refuse all four forms in both checkers, with fixtures and mutants, and add F10-F13 to the same round. (engineer, "go with your picks", 2026-12-15)

### Q4 — Must a check be refused when a later `|| …` or `&` in the same and-or list makes the RUN unable to fail (F18)?

**Why it matters:** decides whether this change goes to `/codeo:close` or back for a round 5. Round 3's fixes cover the separator directly after the check (and after a closing `}` or `)`), but not a `||` or `&` that comes after a later `&&`. The reviewer found it and I reproduced all four on a scratch copy of the template; each exits 0 from `pins.sh check`: `… && sha256sum -c /a.sha && chmod +x /a || true`; `… && echo "s  /a" | sha256sum -c - && tar -xzf /a -C /opt || echo optional`; `( … && sha256sum -c /a.sha && sh /a ) || true`; `… && sha256sum -c /a.sha && sh /a &`. A `RUN` runs under `/bin/sh -c` with no `-e`, so in each a failed check does not fail the build; a trailing `|| true` is the commonest way to write that. The reviewer also showed that appending ` || true` to the Claude RUN's last line in all three Dockerfiles leaves `pins.sh check` at exit 0, and `claude_verified` in `tests/image-verify.test.sh` accepts it (its mutants stop at the separator next to the check). Your Q2 ruling named "a check followed by `||`"; read literally these are not followed by it, read by purpose they are. The shipped Dockerfiles write none of these. This is the fourth spelling of the same class; the fix is to judge the whole and-or list from the check to its end (and past a closing `}` or `)`): refuse when it ends in `||` or `&`, with a fixture for each form and a `trailing_or_true` and a `wrapped_or_true` mutant for the Claude RUN.
**Options:**
- (a) blocking, back to `/codeo:implement`: judge the whole and-or list in both checkers, with fixtures and mutants, and add the non-blocking F19-F22 below to the same round. **Recommended** (it is the exact thing the ruling exists to stop, and the Claude path is the issue's headline).
- (b) blocking for the Claude RUN only: `claude_verified` in `tests/image-verify.test.sh` refuses a trailing `||` or `&` (the check that guards the shipped file), and the `pins.sh` header names the later `||` or `&` as a blind spot of the lint.
- (c) non-blocking: the header and changelog name it as a blind spot and the finding goes to `/codeo:triage`; this round's verdict is clear apart from F19 (the header's untrue `if` sentence), which still goes back for a one-line fix.

**Answer:** (a) blocking, back to `/codeo:implement`: judge the whole and-or list in both checkers, with fixtures and mutants, and add F19-F22 to the same round. (engineer, "Q4 a", 2026-12-15)

### Q5 — Must `pins.sh check` read a `\` followed by trailing whitespace, and a blank line inside a continued `RUN`, as a continuation (F24)?

**Why it matters:** decides whether this change goes to `/codeo:close` or back for a round 6. `check_instructions` treats a line as continued only when it ends exactly in a backslash. Docker accepts a backslash followed by spaces or tabs as a continuation, and drops a blank line inside a continuation, so in both the RUN is one instruction to Docker but two to the lint: the lines after the break start with `&&`, not `RUN`, and are never judged. I reproduced it on a scratch copy of the template (exit 0, no output): `RUN apt-get update \<space>` then `    && curl -fsSL https://e.test/i.sh | sh`, and the same two lines with a blank line between them. The same lines without the trailing space are refused ("pipes curl or wget into a shell"). A stray trailing space is an ordinary edit, nothing in the repository strips it, and the result is the issue's own harm, a download that runs unchecked. The header's "What it cannot see" does not name it. Different class from rounds 2-4 (where a check could not fail): here a whole instruction is unread. The shipped Dockerfiles have no trailing space after a backslash and no blank line inside a RUN.
**Options:**
- (a) blocking, back to `/codeo:implement`: match `\` followed by optional whitespace as a continuation and skip blank lines inside an instruction, with a fixture for each, and fix the changelog's gpg wording (F25) in the same round. **Recommended** (small, mechanical, and the harm is the headline one).
- (b) blocking for documentation only: the header names both spellings as blind spots and the changelog says "a `sha256sum` or `sha512sum` check"; no code change.
- (c) non-blocking: both go to `/codeo:triage`; this round's verdict is clear, with F25's wording still wrong in the changelog until triage.

**Answer:** (a) blocking, back to `/codeo:implement`: match `\` plus optional whitespace as a continuation and skip blank lines inside an instruction, with a fixture for each, and fix the changelog's gpg wording (F25) in the same round. (engineer, "Q5 - a", 2026-12-15)

### Q6 — Must `pins.sh check` refuse an ungrouped `||` after a check even when a `&&` follows it (F29)?

**Why it matters:** decides whether this change goes to `/codeo:close` or back for a round 7. Q4 ruled that the whole and-or list after a check is judged. Round 5's fix (45b4934) excused a later `||` or lone `&` whenever a `&&` follows it, because the lint cannot tell a grouped `||` from an ungrouped one and the shipped agy RUN has `&& { agy install || true; } && agy --version`. The excuse is wider than that RUN: under `sh -c`, `check && a || true && b` is `((check && a) || true) && b`, so a failed check is swallowed and `b` runs on the unverified file. The reviewer's probe, exit 0 with no output: `RUN curl -fsSL https://x/a.tgz -o /tmp/a.tgz && echo "$S  /tmp/a.tgz" | sha256sum -c - && rm -rf /opt/a || true && tar -xzf /tmp/a.tgz -C /opt`; under sh, `echo '000…0  file' | sha256sum -c - && echo x || true && echo UNVERIFIED-STEP-RAN` prints `UNVERIFIED-STEP-RAN` and exits 0. `rm -rf X || true && …` is a plausible idiom. I carried this as F26 in round 5 ("within Q4 as the header words it, no action"); that reading was mine, not yours, and the header does state the exemption (line 24), so nothing in it is untrue. The shipped Dockerfiles are not affected, and `tests/image-verify.test.sh` refuses any later `||` in the Claude RUN. The fix is to track `{`/`(` depth in `check_run`, and excuse a `||` or `&` only when it sits inside a group the check is not in.
**Options:**
- (a) blocking, back to `/codeo:implement`: group-depth tracking, with a fixture for the probe above and a fixture that the shipped agy shape still passes; header updated to say what is excused. The three false positives below (F30-F32) can ride along. **Recommended** (Q4 is the engineer's own ruling and this is a plausible edit, not a contrived spelling).
- (b) blocking for documentation only: the header's "What it cannot see" names the ungrouped `|| x && y` form as a blind spot, with no code change.
- (c) non-blocking: F29 goes to `/codeo:triage`; this round's verdict is clear.

**Answer:** (c) non-blocking: all four criteria are met, the shipped Dockerfiles are unaffected and the header already documents the exemption; F29 with F30-F33 go to `/codeo:triage` and this round is clear so Task 8 and the merge can follow. (engineer, "Q6: (c)", 2026-12-15)

## Notes

Each round's commands, criteria and findings are in `## Outcome`.

Round 4 findings carried while Q4 is open (all non-blocking unless Q4 says otherwise), from the independent review, each reproduced or read in the diff:
- F19 — `tools/pins.sh` header line 37 says a check inside `if`, `while` or `until` is refused though it works; the suite's own fixture `if true; then curl …; sha256sum -c x.sum; fi` is accepted and the header's rules say `; fi` is allowed. Only a check in the `if` or `while` condition, or one ending a loop body, is refused. The sentence is untrue as written (the header is the engineer's to correct in `/codeo:implement`).
- F20 — a missing `# ---- End project toolchain` line switches the download rules off for everything below the start marker, silently (probe: both markers' lines removed from the three files, `pins.sh check` exit 0). Fault an unclosed section.
- F21 — `url_re` stops at `&` and `;`, so `curl "https://e/x?a=1&b=2" -o /a && echo … | sha256sum -c - && sh /a` is refused as "uses the download before it is checked"; the header names only `&&` and `|` inside quotes.
- F22 — `echo "$(echo "s  /a" | sha256sum -c -)"` counts as a check; `echo` always succeeds. Unlikely; not named in the header.

Round 5 findings carried while Q5 is open (all non-blocking unless Q5 says otherwise), from the independent review:
- F25 — `changelog.d/391.md` says a check "followed by `||`, `|`, `&` or `;`" is refused; only `sha256sum` and `sha512sum` checks get the `|`, `&`, `;` and later-`||` rules, and a `gpg --show-keys` check is refused only when a `||` follows it directly (`… && gpg --show-keys /k; apt-key add /k` exits 0, reproduced by the reviewer). The header states it correctly; the changelog should say "a `sha256sum` or `sha512sum` check".
- F26 — `… && check && sh /a || true && rm -f /a` exits 0: a failed check makes the RUN exit 0 (the build silently lacks the tool). Within the engineer's Q4 ruling as the header words it (a `||` before a later `&&` is not refused, because the shipped agy RUN is built that way); no action.
- F27 — `ADD "https://e.test/x" /tmp/x` exits 0: the ADD rule reads an unquoted word. Contrived; name it in the header if touched.
- F28 — `… sha256sum -c - && echo "done; ok"` is refused ("followed later by ;"): a quoted `;` is cut like any other. The header names quoted `&&` and `|` and a `;` or `&` in a URL, not a `;` in other quoted text.
- Disclosure: the review brief I wrote for the reviewer listed a "ruling 3" (spellings the lint cannot read are acceptable when the header names them). That was my reading of the option (c) offered at Q3 and the note in round 3, not an answer the engineer gave; the engineer's rulings are Q1-Q4 as recorded above. The reviewer's findings are judged on that basis here.

Round 6 findings carried while Q6 is open (non-blocking unless Q6 says otherwise), from the independent review, which also found no Critical issue and confirmed F24/F25 fixed:
- F29 — see Q6 (the same case as round 5's F26, which Q6 reclassifies from "no action").
- F30 — `tools/pins.sh:172,174`: `RUN curl -o /a.deb … && echo "$S  /a.deb" | sha256sum -c - && apt-get install -y /a.deb >/dev/null 2>&1` is refused ("a check is followed later by &"): `apt_re` strips up to the first `&`, the one in `2>&1`. Fails closed; the message is untrue; `… >/dev/null 2>&1 && tar` without apt passes.
- F31 — `tools/pins.sh:207-211`: a `;` after a check inside a later `if …; then …; fi` or `{ a; b; }` is refused ("followed later by ;"), e.g. `check && if [ -d /x ]; then rm -rf /x; fi && tar xf /a`, `check && { tar xf /a; rm -f /a; } && true`, and `if …; then curl … && check; else curl … && check; fi && tar xf /a`. None can mask the check; the header states the rule, so only the message is untrue. Fails closed.
- F32 — `tools/pins.sh:103-122`: `lead_strip` does not strip a `(` glued to the command word, so `curl … && (echo "$S  /a" | sha256sum -c -) && tar xf /a` is refused as "uses the download before it is checked" (`has_bang` handles glued `{`/`(`). Fails closed.
- F33 — header "What it cannot see": `ONBUILD RUN curl …` is not read (exit 0; implausible in this image), and the ungrouped `|| x && y` gap (Q6) is not listed.
- Carried from round 5, non-blocking: F27 (`ADD "https://…"` quoted), F28 (a quoted `;` after a check is falsely refused), F8, F23.

## Outcome

### Round 1 — 2026-12-14

Graded base: 421fced6884f05610757a413ff5620ee15bf8a5c

`sync-main.sh --abort-on-conflict`, run at the start of the pass and again when Q1-Q2 were answered: `sync-main: the branch already contains origin/main` both times. Graded head `1992d4d` (only `qc.md` changed since).

**Commands run and their output**
- `overlap.sh 391`: exit 0, nothing printed. `overlap.sh --outside 391`: exit 0, nothing printed (every changed path is inside the footprint).
- `scope.sh origin/main HEAD`: exit 0, `suite.shell=true` (unclassified paths: the `.codeo/391` dossiers, `changelog.d/391.md`, the template and example Dockerfiles, `tools/pins.sh`); no `deploy=` line, and no environment is configured.
- Build (`true`, suite `shell`): exit 0.
- Test, `bash tests/run.sh`, whole, twice: both exit 1 with exactly one failing file, `wiki-fingerprint.test.sh` (`fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`, an 8 s budget), every other file passed both times. `bash tests/run.sh wiki-fingerprint` alone, three times: `all cases passed`. The machine's load average was 25.6, 37.0 and 39.4 (1, 5 and 15 minutes) at the second failure. The diff touches nothing the wiki fingerprint reads; the same load-dependent class as #363, so recorded as load flakiness, not a finding against this change.
- `bash tools/pins.sh check`: exit 0, nothing printed. The reviewer ran `pins`, `image-verify`, `template-manifest`, `devcontainer`, `agy-image` and `example` and shellcheck on the three scripts: all clean.
- Probes on scratch copies of the three Dockerfiles (inserted before the toolchain marker): download then `sh` then a real check: exit 0 (F1); a check ending `|| true`: exit 0 (F2); a bare download: exit 1.

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Each `pins.sh check` shape has a fixture that fails the check | `tests/pins.test.sh`: `check_refuses_a_remote_add`, `check_refuses_a_path_qualified_curl_or_wget`, `check_refuses_two_downloads_with_one_check`, `check_refuses_a_second_from_without_a_digest`, `check_refuses_a_check_that_is_only_text`, `check_refuses_a_download_piped_through_a_chain` | not met — the shapes as worded each have a failing fixture, but F1 (a real check after the download is used) is the intake's "check that only appears somewhere in the instruction" and passes (Q1: blocking) |
| 2 | A test fails when the checksum is dropped from the `claude install` path | `tests/image-verify.test.sh` `claude_verified_fails_when_the_checksum_is_dropped` (four mutants) and, at the checker, the pins mutation case | not met — a dropped check fails the tests, but a check neutralised with `|| true` passes both checkers (Q2: blocking) |
| 3 | N3-N6 each covered by a test or a doc line | N3 `gh_snippet_*` (run under `sh`); N4 line 4 and `header_comment_says_apt_is_signature_checked`; N5 `refresh_asks_the_registry_for_both_manifest_list_types`; N6 the header line and `pins_sh_header_states_its_floor_and_its_rules` | met |
| 4 | `bash tests/run.sh` passes | see above | not yet checkable: two whole-suite runs failed only on `wiki-fingerprint`'s timing case under load, and that file passes alone; a clean whole run is owed in the next round |

**Documentation check.** `docs/installing.md` describes the new build-time row, the key-rotation hand copy and the diagram's second check, in present tense with no history words or issue numbers; `docs/container-templates.md` already names `tools/pins.sh` and `seed`. No wiki module. See F4, F6 and F7.

**Review.** Independent review by an opus reviewer on the criteria and the diff, without the implementer's account. No Critical finding; verdict "with fixes".

**Findings**
- **F1 — blocking, `/codeo:implement`'s (by the engineer's ruling in Q1, which amends plan Q5 rule 2), a download used before its check passes** (`tools/pins.sh` `check_run`, about lines 155-172). Reproduced: `RUN curl -fsSL https://e.test/x -o /tmp/x && sh /tmp/x && echo "s  /tmp/x" | sha256sum -c -` exits 0. Cause: the rule as built asks for a check before the next download or the end of the instruction, not before use. Must change: the first command after a download, outside its own pipe, is its check, else a fault; a fixture for the probe line fails the check.
- **F2 — blocking, `/codeo:implement`'s (Q2), a check neutralised with `|| true` is accepted** by `check_run` and `claude_verified`. Reproduced (pins: exit 0; image-verify: the reviewer's probe passed). Must change: a check stage followed by `||` is refused in `check_run`, and `claude_verified` refuses `||` after either Claude `sha256sum -c -`; a fixture and a mutant for each.
- **F3 — non-blocking, `/codeo:implement`'s.** A heredoc `RUN <<EOT` body is not read, and the header's blind-spot list does not say so (reviewer probe: `RUN <<EOT / curl … | bash / EOT` exits 0).
- **F4 — non-blocking, `/codeo:implement`'s.** `changelog.d/391.md` says refresh "keeps a Dockerfile's final newline"; the old code kept an existing one and added one where none existed, so the change is "leaves the last line as it was, with or without a final newline".
- **F5 — non-blocking, `/codeo:implement`'s.** The bash 4.3 floor is stated only under `refresh` (`tools/pins.sh:31`); `check` needs it too (`local -A`, `${w,,}`).
- **F6 — non-blocking, `/codeo:implement`'s.** `docs/installing.md:167` reads as if the agy binary on `PATH` is checked like Claude's; only the archive is checked, before `agy install` runs.
- **F7 — non-blocking, `/codeo:implement`'s.** Line 4 of the three Dockerfiles still says every download outside the toolchain section is "pinned and checked" while `docs/installing.md` says what `claude install` and `agy install` fetch besides the binary is not.
- **F8 — non-blocking, `/codeo:implement`'s.** `is_check` rejects `sha256sum --check` and a check after `if`/`while`/`until` (documented as "sha256sum -c"); a false positive, not a hole.
- **Task 8 is still the engineer's.** The second `sha256sum -c` on `readlink -f "$(command -v claude)"` assumes `claude install` leaves a byte-identical binary; no test here can show it, and it fails closed (a broken template build, not an unverified binary). Its three host commands are in `implement.md` and must be run before merge.
- The #344 deferred minors `implement.md` already lists stay promised for `/codeo:triage`.
- Promised later work (no issue number yet, for `/codeo:triage`): `wiki-fingerprint.test.sh`'s 8 s timing case fails in a whole-suite run under heavy machine load; the non-blocking findings F3-F8 if they are not fixed in a later round.

**Routing.** Back to `/codeo:implement`: fix F1 and F2 with a fixture each (both blocking); F3-F8 are non-blocking and may be fixed in the same round or left for `/codeo:triage`. The next QC round owes a clean whole `bash tests/run.sh`. Task 8's host builds stay the engineer's before merge.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-15

Graded base: 421fced6884f05610757a413ff5620ee15bf8a5c

`sync-main.sh --abort-on-conflict` at the start of the pass and again when Q3 was answered: the branch already contains origin/main both times. Graded head `e2136cb` (only `qc.md` changed since).
- `overlap.sh 391` and `overlap.sh --outside 391`: exit 0, nothing printed. `scope.sh origin/main HEAD`: exit 0, `suite.shell=true`. Overlays `invariants-extra` and `wiki-rules`: exit 3 (none).
- Build `true`: exit 0. Whole `bash tests/run.sh` on a quieter machine (load average 10.0, 18.7, 25.5 at the end): `all cases passed`, exit 0, no `=== FAIL` line. Round 1's `wiki-fingerprint` timing failure did not recur.
- Probes on scratch copies of the three Dockerfiles: round 1's F1 line exits 1 (`uses the download before it is checked`); F2's line exits 1 (`a check is followed by ||, which cannot fail the build`); the correct form (`… | sha256sum -c - && sh /tmp/x`) exits 0. Q3's three probe lines each exit 0.
- Documentation: `docs/installing.md`'s new row, the `pins.sh` header, Dockerfile line 4 and `changelog.d/391.md` describe the code in present tense with no history words or issue numbers in the page; the three Dockerfiles are identical outside the toolchain section.
- Review: independent opus reviewer, criteria and diff only. No Critical finding; verdict "with fixes".

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Each `pins.sh check` shape has a fixture that fails the check | the six round 1 fixtures, plus `check_refuses_a_download_used_before_its_check` and `check_refuses_a_check_that_cannot_fail` | met |
| 2 | A test fails when the checksum is dropped from the `claude install` path | `tests/image-verify.test.sh` `claude_verified_fails_when_the_checksum_is_dropped` (seven mutants, three of them `\|\| true` and `\|\| echo`) and the pins mutation case | met for a dropped check and for `\|\|`; Q3 asks about `\|`, `;`, `&`, `!` |
| 3 | N3-N6 each covered by a test or a doc line | N3 `gh_snippet_*`; N4 line 4 and `header_comment_says_apt_is_signature_checked`; N5 `refresh_asks_the_registry_for_both_manifest_list_types`; N6 `pins_sh_header_states_its_floor_and_its_rules` | met |
| 4 | `bash tests/run.sh` passes | the whole run above: `all cases passed`, exit 0 | met |

**Findings**
- **F1, F2 (blocking in round 1)** — fixed by 995012c, both reproduced as refused above.
- **F3-F7 (non-blocking in round 1)** — fixed by 995012c and 6aed7df; F8 stays deferred.
- **F9 — blocking, `/codeo:implement`'s (Q3, extends the Q2 ruling):** a check whose status is thrown away by `|`, `;`, `&` or `!` passes `check_run` and `cannot_fail` (`tools/pins.sh` about lines 166-170, `tests/image-verify.test.sh` lines 31-35). Reproduced. Must change: `check_run` faults a check whose next separator is `|` or `&`, or a `;` that is not closing a group, or that has a `!` before it; `cannot_fail` in `claude_verified` refuses the same; a fixture and a mutant for each form; the header drops these from its blind spots.
- **F10 — non-blocking, `/codeo:implement`'s:** `gpg --show-keys` counts as a check but verifies nothing; in the gh `RUN` the real check is the `[ "$fp" = … ]` compare, and deleting it leaves `pins.sh check` at exit 0 (image-verify's gh snippet tests do catch it in the shipped files). The header could say `gpg --show-keys` counts only together with that compare.
- **F11 — non-blocking, `/codeo:implement`'s:** `RUN \curl -o /a https://x/a` passes (`run_re` has no `\` in its prefix class); `ADD git@github.com:x/y.git /y` and `COPY --from=<image>` without a digest are not read (the intake names only `FROM`).
- **F12 — non-blocking, `/codeo:implement`'s:** false positives: `sha256sum --check` is not a check; `if ! echo … | sha256sum -c -; then exit 1; fi` and `curl … | tee /tmp/a >/dev/null && echo … | sha256sum -c -` are refused.
- **F13 — non-blocking, `/codeo:implement`'s:** a single fault can print several lines (`| tee f | bash` prints three); the faults are right, the output is noisy.
- **N3 is executable only for the gh fingerprint;** the Claude and agy mismatches are shown by text and order checks, which criterion 3 allows ("a test or a doc line"). Not a finding.
- **Task 8 is still the engineer's** before merge (commands in `implement.md` round 1); the reviewer notes the second check fails closed.
- Promised later work (no issue number, for `/codeo:triage`): F8 and F10-F13 if not fixed in a later round.

**Routing.** Back to `/codeo:implement`: fix F9 (blocking) in `check_run` and `cannot_fail`, and F10-F13 in the same round. The next QC round owes a clean whole `bash tests/run.sh`; Task 8's host builds stay the engineer's before merge.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-15

Graded base: 421fced6884f05610757a413ff5620ee15bf8a5c

`sync-main.sh --abort-on-conflict`: the branch already contains origin/main. Graded head `420fbff` (the code is `7a1ba79`; only dossiers changed after it).

**Commands run and their output**
- `overlap.sh 391` and `overlap.sh --outside 391`: exit 0, nothing printed. `scope.sh origin/main HEAD`: exit 0, `suite.shell=true`. Overlays `invariants-extra` and `wiki-rules`: exit 3 (none).
- Build `true`: exit 0. Whole `bash tests/run.sh` (load average 8.2 at the end): `all cases passed`, exit 0, no `=== FAIL` line.
- Probes on scratch copies of the three Dockerfiles (inserted before the toolchain marker). Refused with one line each: a check followed by `|`, `;`, `&` or `||`; a bare `! sha256sum -c`; a download used before its check. Passed, as they should: `2>&1` and `>/dev/null` redirections around a download and its check. Passed, which they should not (F14, F15, F16): `&& ! echo "s  /a" | sha256sum -c - && chmod +x /a`; `&& { ! sha256sum -c /a.sha; } && chmod +x /a`; `&& { echo "s  /a" | sha256sum -c -; } || true`; `&& ( echo "s  /a" | sha256sum -c - ; ) | cat && chmod +x /a`; `&& { echo "s  /a" | sha256sum -c -; } ; chmod +x /a`; `ADD ${AGY_URL_AMD64} /tmp/agy.tar.gz`.
- Documentation: the `tools/pins.sh` header, Dockerfile line 4, `docs/installing.md` and `changelog.d/391.md` use present tense with no history words or issue numbers in the pages; the three Dockerfiles are identical outside the toolchain section. The header and the changelog claim a check followed by `||`, `|`, `&` or `;`, or negated by `!`, is refused: not true for F14 and F15.
- Review: independent opus reviewer, criteria and diff only. No Critical finding; verdict "with fixes".

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Each `pins.sh check` shape has a fixture that fails the check | the six round 1 fixtures, `check_refuses_a_download_used_before_its_check`, `check_refuses_a_check_that_cannot_fail`, `check_refuses_a_check_whose_status_is_thrown_away` | met |
| 2 | A test fails when the checksum is dropped from the `claude install` path | `tests/image-verify.test.sh` `claude_verified_fails_when_the_checksum_is_dropped` (eleven mutants) and the pins mutation case | met |
| 3 | N3-N6 each covered by a test or a doc line | N3 `gh_snippet_*`; N4 line 4 and `header_comment_says_apt_is_signature_checked`; N5 `refresh_asks_the_registry_for_both_manifest_list_types`; N6 `pins_sh_header_states_its_floor_and_its_rules` | met |
| 4 | `bash tests/run.sh` passes | the whole run above: `all cases passed`, exit 0 | met |

**Findings**
- **F1, F2 (blocking in round 1), F3-F7 (non-blocking in round 1)** — fixed in 995012c and 6aed7df.
- **F9 (blocking in round 2)** — fixed by 7a1ba79 for a check followed by `|`, `&`, `;` or `||` and for a leading `!` on the check's own stage; F10-F13 fixed there too.
- **F14 — blocking, `/codeo:implement`'s (the code does not do what the Q3 ruling says):** a `!` that is not on the check's own stage passes. `! echo "s  /a" | sha256sum -c -` (the form the Dockerfiles use for their checks) and `{ ! sha256sum -c … ; }` exit 0, because `lead_strip` drops the `!` from the producer stage or the group opener before the test looks. Must change: fault when the `!` stands on an `echo` or `printf` stage that feeds a check, or on a group opener (`{`, `(`) before it; fixtures for both forms in `check_refuses_a_check_whose_status_is_thrown_away`, and the matching mutant for the Claude RUN.
- **F15 — blocking, `/codeo:implement`'s (Q2 and Q3):** the group-close exemption (`; }`, `; )`, `; fi`, `; done`) judges nothing after the group, so `{ … sha256sum -c -; } || true`, `( … ; ) | cat` and `{ … ; } ; chmod +x /a` exit 0. Must change: when a `;` closes a group, apply the `||`, `|`, `&`, `;` rule to the separator after the closing stage; fixtures for the three forms.
- **F16 — non-blocking, `/codeo:implement`'s:** `ADD ${AGY_URL_AMD64} /tmp/agy.tar.gz` passes: `check_add` reads only a literal scheme, and these Dockerfiles keep URLs in `ARG`s. Refuse an `ADD` source starting with `$` and no `--checksum`, or name the gap in the header.
- **F17 — non-blocking, `/codeo:implement`'s:** `; done` is allowed after a check, but a loop's status is its last iteration's, so `for u in a b; do …; sha256sum -c /$u.sha; done` hides an early failure. Unlikely in these files; drop `done` from the exemption or name it in the header.
- **N3 is executable only for the gh fingerprint** (reviewer note, not a finding): the Claude and agy mismatches are shown by text and order checks, which criterion 3 allows.
- **Task 8 is still the engineer's** before merge: no test here shows that `claude install` leaves a byte-identical binary at `readlink -f "$(command -v claude)"`; the check fails closed.
- Promised later work (no issue number, for `/codeo:triage`): F8 and F16-F17 if not fixed in a later round.

**Note for the engineer.** This is the third round to find a spelling of "a check that cannot fail" that a text lint does not read. The lint is not a shell parser and its header says so; each round has been a real gap, but each fix opens a smaller one. Round 4 should fix F14 and F15 and state in the header what the lint still misses, and the engineer may then rule any further spelling a documented blind spot (as Q3 option (c) would have) instead of opening a round 5.

**Routing.** Back to `/codeo:implement`: fix F14 and F15 (blocking), F16 and F17 in the same round. The next QC round owes a clean whole `bash tests/run.sh`; Task 8's host builds stay the engineer's before merge.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-15

Graded base: 639bd57ed47405c96b4659f88289eea7b6d9c9e9

`sync-main.sh --abort-on-conflict`: the branch already contains origin/main (run again after Q4 was answered: same). Graded code head `8eff560`; the dossier commits after it change no code. Q4 was raised and answered in this round, before this verdict.

**Commands run and their output**
- `overlap.sh 391` and `overlap.sh --outside 391`: exit 0, nothing printed. `scope.sh origin/main HEAD`: exit 0, `suite.shell=true`. Overlays `invariants-extra` and `wiki-rules`: none.
- Build `true`: exit 0. Whole `bash tests/run.sh` (load average 29-35 from the machine's other work, the reviewer's probes included): `=== FAIL: wiki-fingerprint.test.sh`, `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`, `1 case(s) failed`, exit 1; every other file passed. `bash tests/run.sh wiki-fingerprint` alone, load average 22-28: `all cases passed`. This is the 8-second timing case recorded in round 1 (F23 below), in a file this change does not touch.
- Probes on scratch copies of the three Dockerfiles: refused with one line each, as round 3 left them: negated echo-piped check, `{ ! sha256sum -c …; }`, `{ …; } || true`, `( …; ) | cat`, `{ …; } ; chmod`, a check ending a loop, `ADD ${VAR}`. Passing, as they should: `{ …; } && chmod`, a redirection after a check, `if …; then curl …; sha256sum -c x.sum; fi`. Passing, which they should not (F18, exit 0 each): `… && sha256sum -c /a.sha && chmod +x /a || true`; `… && echo "s  /a" | sha256sum -c - && tar -xzf /a -C /opt || echo optional`; `( … && sha256sum -c /a.sha && sh /a ) || true`; `… && sha256sum -c /a.sha && sh /a &`.
- Documentation: `docs/installing.md`, Dockerfile line 4 and `changelog.d/391.md` are present tense with no history words; the three Dockerfiles are identical outside the toolchain section. The `tools/pins.sh` header and the changelog say a check followed by `||`, `|`, `&` or `;` is refused: not true for F18 (and the header's `if` sentence is untrue, F19).
- Review: independent opus reviewer, criteria and diff only. No Critical finding; verdict "with fixes".

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Each `pins.sh check` shape has a fixture that fails the check | the six round 1 fixtures, `check_refuses_a_download_used_before_its_check`, `check_refuses_a_check_that_cannot_fail`, `check_refuses_a_check_whose_status_is_thrown_away`, `check_refuses_an_add_whose_source_is_a_variable` | met |
| 2 | A test fails when the checksum is dropped from the `claude install` path | `tests/image-verify.test.sh` `claude_verified_fails_when_the_checksum_is_dropped` (eleven mutants) | met |
| 3 | N3-N6 each covered by a test or a doc line | N3 `gh_snippet_*`; N4 line 4 and `header_comment_says_apt_is_signature_checked`; N5 `refresh_asks_the_registry_for_both_manifest_list_types`; N6 `pins_sh_header_states_its_floor_and_its_rules` | met |
| 4 | `bash tests/run.sh` passes | the whole run above: exit 1 on one timing case under load; `pins`, `image-verify`, `template-manifest` and the changed files pass; the case passes alone | not met on this run (load flake, F23); a clean whole run is owed |

**Findings**
- **F1-F9 (blocking in rounds 1-3), F10-F13, F14, F15** — fixed by 995012c, 6aed7df, 7a1ba79 and 8eff560.
- **F18 — blocking, `/codeo:implement`'s (engineer's Q4 (a)):** a `||` or `&` after a later `&&` in the same and-or list, or after a group that holds the check, makes the check unable to fail and passes both checkers. The four probes above reproduce it; appending ` || true` to the Claude RUN's last line in the three Dockerfiles leaves `pins.sh check` at exit 0, and `claude_verified` accepts it. Must change: after a check, judge the whole and-or list to its end (and past a closing `}` or `)`): refuse when it ends in `||` or `&`, in `check_run` and in `cannot_fail`; a fixture for each form above; `trailing_or_true` and `wrapped_or_true` mutants for the Claude RUN, shown to pass in all three Dockerfiles with the guard removed.
- **F19 — non-blocking, `/codeo:implement`'s:** the `tools/pins.sh` header says a check inside `if`, `while` or `until` is refused though it works; only a check in the condition, or one ending a loop body, is refused (`if …; then …; sha256sum -c …; fi` is accepted). Correct the sentence.
- **F20 — non-blocking, `/codeo:implement`'s:** a missing `# ---- End project toolchain` line silently switches the download rules off below the start marker. Fault an unclosed section, with a fixture.
- **F21 — non-blocking, `/codeo:implement`'s:** a quoted URL holding `&` or `;` is falsely refused ("uses the download before it is checked"); name it in the header.
- **F22 — non-blocking, `/codeo:implement`'s:** a check inside `echo "$(… | sha256sum -c -)"` counts as a check; name it in the header.
- **F23 — non-blocking, not this change's (qc-02):** the `wiki-fingerprint` 8-second case fails under load average above about 25; passes alone. Promised for `/codeo:triage`; no issue filed here.
- **Task 8 is still the engineer's** before merge: the host Docker builds, and the check that `claude install` leaves a byte-identical binary at `readlink -f "$(command -v claude)"`.

**Routing.** Back to `/codeo:implement`: fix F18 (blocking), with F19-F22. Round 5 owes a clean whole `bash tests/run.sh`; if the timing case recurs under load, QC re-runs it alone and says so.

**Verdict: back to `/codeo:implement`.**

### Round 5 — 2026-12-15

Graded base: 639bd57ed47405c96b4659f88289eea7b6d9c9e9

`sync-main.sh --abort-on-conflict` at the start of the round: the branch already contained origin/main, and the build, the whole suite and the review graded that tree. Run again after Q5 was answered it merged one new commit from origin/main (`254a593`, #417, doctor fixes; changed files: `scripts/doctor.sh`, `skills/doctor/SKILL.md`, `docs/skills.md`, `docs/troubleshooting.md`, `changelog.d/417.md`, `.codeo/done/417/*`, and the tests `closing-block`, `doctor`, `init`, `readme` and `env-allow.tsv`), none of them a file this branch touches, so the grade above stands for this branch's own files; the merged tree was not graded and round 6 grades it. Graded code head `45b4934`; the dossier commits after it change no code. Q5 was raised and answered in this round, before this verdict.

**Commands run and their output**
- `overlap.sh 391` and `overlap.sh --outside 391`: exit 0, nothing printed. `scope.sh origin/main HEAD`: exit 0, `suite.shell=true`. Overlays `invariants-extra` and `wiki-rules`: none.
- Build `true`: exit 0. Whole `bash tests/run.sh` (load average 12-17 at the end): `all cases passed`, exit 0, no `=== FAIL` line.
- Probes on scratch copies of the three Dockerfiles: refused as round 4 left them, and F18's four forms now refused (reviewer's and my own probes): `… && check && chmod +x /a || true`, `( … && check && sh /a ) || true`, a final `&`, a later `; true`. Passing, as they should: the shipped gh, Claude and agy RUNs, `{ …; } && chmod`, redirections, `if …; then …; check; fi`. Passing, which it should not (F24, exit 0 each): `RUN apt-get update \<space>` then `&& curl -fsSL https://e.test/i.sh | sh`; the same two lines with a blank line between; the control without the trailing space is refused ("pipes curl or wget into a shell").
- Documentation: the `tools/pins.sh` header states the rules and blind spots accurately for the forms it names; Dockerfile line 4 and `docs/installing.md` are present tense with no history words; the three Dockerfiles are identical outside the toolchain section. `changelog.d/391.md` says a check followed by `||`, `|`, `&` or `;` is refused: true for `sha256sum` and `sha512sum` checks only (F25).
- Review: independent opus reviewer, criteria and diff only. No Critical finding; verdict "with fixes".

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Each `pins.sh check` shape has a fixture that fails the check | the six round 1 fixtures, `check_refuses_a_download_used_before_its_check`, `check_refuses_a_check_that_cannot_fail`, `check_refuses_a_check_whose_status_is_thrown_away`, `check_refuses_an_add_whose_source_is_a_variable`, `check_refuses_a_toolchain_section_that_is_not_closed` | met |
| 2 | A test fails when the checksum is dropped from the `claude install` path | `tests/image-verify.test.sh` `claude_verified_fails_when_the_checksum_is_dropped` (fifteen mutants, including `trailing_or_true` and `wrapped_or_true`) | met |
| 3 | N3-N6 each covered by a test or a doc line | N3 `gh_snippet_*`; N4 line 4 and `header_comment_says_apt_is_signature_checked`; N5 `refresh_asks_the_registry_for_both_manifest_list_types`; N6 `pins_sh_header_states_its_floor_and_its_rules` | met |
| 4 | `bash tests/run.sh` passes | the whole run above: `all cases passed`, exit 0 | met |

**Findings**
- **F1-F9 (blocking in rounds 1-3), F10-F15, F18 (blocking in round 4), F19-F22** — fixed by 995012c, 6aed7df, 7a1ba79, 8eff560 and 45b4934.
- **F24 — blocking, `/codeo:implement`'s (engineer's Q5 (a)):** `check_instructions` treats a line as continued only when it ends exactly in `\`; Docker also accepts a backslash followed by spaces or tabs and drops a blank line inside a continuation, so such a RUN is cut in two for the lint and the part after the break (it starts with `&&`, not `RUN`) is never judged. Reproduced above. Must change: match `\` followed by optional whitespace as a continuation and skip blank lines while inside an instruction; a fixture for each spelling that fails the check, and the header updated if it names the continuation rule.
- **F25 — non-blocking, `/codeo:implement`'s (with Q5 (a), same round):** `changelog.d/391.md` should say a `sha256sum` or `sha512sum` check, not any check, for the `|`, `&`, `;` and later-`||` rules; a `gpg --show-keys` check is refused only when a `||` follows it directly.
- **F26 — non-blocking, no action:** `… && check && sh /a || true && rm -f /a` exits 0; it is the `||`-before-a-later-`&&` case the header names and the shipped agy RUN needs.
- **F27 — non-blocking:** `ADD "https://e.test/x" /tmp/x` is not refused (the ADD rule reads an unquoted word); contrived; name it in the header if touched.
- **F28 — non-blocking:** a quoted `;` after a check (`… && echo "done; ok"`) is falsely refused; the header names quoted `&&`, `|` and a URL's `;` or `&`, not this.
- **Task 8 is still the engineer's** before merge: the host Docker builds, and the check that `claude install` leaves a byte-identical binary at `readlink -f "$(command -v claude)"` (the check fails closed if it does not).
- Promised later work (no issue number, for `/codeo:triage`): F8, F23 (the `wiki-fingerprint` timing case; passed this round), F26-F28 if not fixed in a later round.

**Routing.** Back to `/codeo:implement`: fix F24 (blocking) and F25. Round 6 owes a clean whole `bash tests/run.sh`.

**Verdict: back to `/codeo:implement`.**

### Round 6 — 2026-12-15

Graded base: 254a59359ec4ba5efb6e24944ba9b2fe976b782b

`sync-main.sh --abort-on-conflict` at the start of the round and again after Q6 was answered: the branch already contained origin/main both times, so no `Behind:` line. The build, the whole suite and the review graded the merged tree that round 5's sync produced, at code head `cc3a6b2`; `git diff cc3a6b2 HEAD` outside `.codeo` is empty, so they stand. Q6 was raised and answered (c) in this round, before this verdict.

**Commands run and their output**
- Preflight: role check, `lock.sh verify` and the `role-guard` overlay exit 0. `overlap.sh 391` and `overlap.sh --outside 391`: exit 0, nothing printed. `scope.sh origin/main HEAD`: `suite.shell=true`. Overlays `invariants-extra` and `wiki-rules`: none (exit 3).
- Build `true`: exit 0. Whole `bash tests/run.sh` (load average 17-24 while the reviewer probed): `all cases passed`, exit 0, no `=== FAIL` line.
- Probes on scratch copies of the three Dockerfiles, as expected: refused, a trailing space or tab after the continuation backslash, a blank line, a whitespace-only line, a comment line inside a continuation, a CRLF continuation, and F18's `… sha256sum -c - && chmod +x /a || true` ("followed later by ||"). Passing, as they should: a legitimate continued check with a trailing space and a blank line, and `echo a\\ `.
- Documentation: the `tools/pins.sh` header states the rules and the exemption accurately for the forms it names (it says a later `||` or lone `&` is refused only when no `&&` follows it); `changelog.d/391.md` now says a `sha256sum` or `sha512sum` check, with the gpg case apart (F25 fixed); Dockerfile line 4 and `docs/installing.md` are present tense with no history words; the three Dockerfiles are identical outside the toolchain section.
- Review: independent opus reviewer, criteria and diff only. No Critical finding; it confirmed F24 and F25 fixed, that the mutation tests are not vacuous, that no bash 4.4+ feature is used, and that about sixty probes behaved. It declined to judge whether `claude install` leaves a byte-identical binary, and real bash 4.3 behaviour.

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Each `pins.sh check` shape has a fixture that fails the check | the round 1 fixtures plus `check_refuses_a_download_used_before_its_check`, `check_refuses_a_check_that_cannot_fail`, `check_refuses_a_check_whose_status_is_thrown_away`, `check_refuses_an_add_whose_source_is_a_variable`, `check_refuses_a_toolchain_section_that_is_not_closed`, and round 6's `check_reads_a_continuation_with_trailing_blanks_or_a_blank_line` | met |
| 2 | A test fails when the checksum is dropped from the `claude install` path | `tests/image-verify.test.sh` `claude_verified_fails_when_the_checksum_is_dropped` (fifteen mutants) | met |
| 3 | N3-N6 each covered by a test or a doc line | N3 `gh_snippet_*`; N4 Dockerfile line 4 and `header_comment_says_apt_is_signature_checked`; N5 `refresh_asks_the_registry_for_both_manifest_list_types`; N6 `pins_sh_header_states_its_floor_and_its_rules` | met |
| 4 | `bash tests/run.sh` passes | the whole run above: `all cases passed`, exit 0 | met |

**Findings**
- **F1-F22 (blocking in rounds 1-4 where marked)** — fixed, as recorded in rounds 1-5.
- **F24 (blocking in round 5)** — fixed by `cc3a6b2`: `\` plus optional whitespace is a continuation and a blank line inside an instruction is skipped; the fixtures fail on the old `pins.sh`.
- **F25 (blocking in round 5, with F24)** — fixed by `cc3a6b2`: the changelog names `sha256sum` and `sha512sum` checks.
- **F29 — non-blocking, `/codeo:implement`'s, deferred to triage (engineer's Q6 (c)):** `check && x || true && y` passes `pins.sh check` because a later `||` is excused whenever a `&&` follows it, and the lint cannot tell a grouped `||` from an ungrouped one. Under sh a failed check is then swallowed and `y` runs on the unverified file. The shipped Dockerfiles are not affected (the shipped agy RUN has its `||` inside `{ … }`, and `tests/image-verify.test.sh` refuses any later `||` in the Claude RUN); the header states the exemption.
- **F30-F32 — non-blocking, all fail closed:** F30 `2>&1` after an `apt-get install` that follows a check is refused as a lone `&` (untrue message); F31 a `;` inside a later `if …; fi` or `{ a; b; }` is refused; F32 a `(` glued to the check's `echo` is refused as "used before checked".
- **F33 — non-blocking:** the header's "What it cannot see" omits `ONBUILD RUN curl …` and the ungrouped `|| x && y` gap.
- **F27, F28, F8, F23 — non-blocking, carried:** `ADD "https://…"` quoted is not refused; a quoted `;` after a check is falsely refused; the `wiki-fingerprint` timing case (passed this round).
- Promised later work (no issue number, for `/codeo:triage`): F29, F30, F31, F32 and F33 (group-depth tracking in `check_run`, a fixture for the probe and one that the shipped agy shape passes, then the three messages and the header's blind spots); F27, F28, F8 and F23.
- **Task 8 is still the engineer's** before merge: the host Docker builds, and the check that `claude install` leaves a byte-identical binary at `readlink -f "$(command -v claude)"` (the check fails closed if it does not).

**Routing.** No blocking finding; forward to `/codeo:close`, after Task 8.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-14 — qc round 1 held: Q1-Q2 raised (F1, F2); build and tests run, criteria mapped, independent review done · cost: codeo 1.1.1 · 54m · opus-5-5 436k in + 3.3M cached / 26k out · sonnet-5-5 47k in + 4.9M cached / 12k out · time: model 51m59s · tools 2m21s · network 0m00s · engineer 0m00s · idle 0m00s · wall 54m20s · on linux-x86_64
- 2026-12-14 — qc round 1: Q1-Q2 answered (blocking); back to `/codeo:implement` for F1, F2 · cost: codeo 1.1.1 · 1m · opus-5-5 159k in + 894k cached / 5k out · time: model 0m42s · tools 0m03s · network 0m00s · engineer 0m18s · idle 0m00s · wall 1m03s · on linux-x86_64
- 2026-12-15 — qc round 2 held: Q3 raised (F9); build and the whole suite pass, criteria 1-4 met, independent review done · cost: codeo 1.1.1 · 16m · opus-5-5 357k in + 2.4M cached / 29k out · sonnet-5-5 35k in + 1.3M cached / 6k out · time: model 15m23s · tools 0m27s · network 0m00s · engineer 0m00s · idle 0m00s · wall 15m50s · on linux-x86_64
- 2026-12-15 — qc round 2: Q3 answered (blocking); back to `/codeo:implement` for F9 · cost: codeo 1.1.1 · 22m · opus-5-5 357k in + 2.4M cached / 29k out · sonnet-5-5 43k in + 2.2M cached / 10k out · time: model 15m52s · tools 0m35s · network 0m00s · engineer 5m15s · idle 0m00s · wall 21m42s · on linux-x86_64
- 2026-12-15 — qc round 3: build and the whole suite pass, criteria 1-4 met, independent review done; back to `/codeo:implement` for F14, F15 · cost: codeo 1.1.1 · 9m · opus-5-5 426k in + 1.6M cached / 21k out · sonnet-5-5 35k in + 1.8M cached / 6k out · time: model 8m29s · tools 0m17s · network 0m00s · engineer 0m00s · idle 0m00s · wall 8m46s · on linux-x86_64
- 2026-12-15 — qc round 4: held on Q4 (F18) before a verdict; build passes, independent review done · cost: codeo 1.1.1 · 7m · opus-5-5 324k in + 1.4M cached / 25k out · sonnet-5-5 32k in + 463k cached / 4k out · time: model 7m10s · tools 0m13s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m23s · on linux-x86_64
- 2026-12-15 — qc round 4 resumed after Q4 (a): whole suite 1 timing case under load (passes alone), criteria 1-3 met, back to `/codeo:implement` for F18 · cost: codeo 1.1.1 · 23m · opus-5-5 324k in + 1.4M cached / 25k out · sonnet-5-5 43k in + 3.3M cached / 12k out · time: model 15m10s · tools 2m33s · network 0m00s · engineer 4m51s · idle 0m00s · wall 22m34s · on linux-x86_64
- 2026-12-15 — qc round 5: held on Q5 (F24) before a verdict; build and the whole suite pass, independent review done · cost: codeo 1.1.1 · 13m · opus-5-5 417k in + 1.9M cached / 30k out · sonnet-5-5 31k in + 1.7M cached / 5k out · time: model 12m24s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 12m38s · on linux-x86_64
- 2026-12-15 — qc round 5 resumed after Q5 (a): build and whole suite pass, criteria 1-4 met, back to `/codeo:implement` for F24, F25 · cost: codeo 1.1.1 · 15m · opus-5-5 417k in + 1.9M cached / 30k out · sonnet-5-5 35k in + 2.4M cached / 10k out · time: model 12m54s · tools 0m23s · network 0m00s · engineer 1m20s · idle 0m00s · wall 14m37s · on linux-x86_64
- 2026-12-15 — qc round 6: held on Q6 (F29) before a verdict; build and the whole suite pass, independent review done, F24 and F25 confirmed fixed · cost: codeo 1.1.1 · 16m · opus-5-5 285k in + 2.1M cached / 32k out · sonnet-5-5 35k in + 1.6M cached / 5k out · time: model 15m21s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 15m35s · on linux-x86_64
- 2026-12-15 — qc round 6 resumed after Q6 (c): code unchanged since the graded head `cc3a6b2`, criteria 1-4 met, clear; F29-F33 to `/codeo:triage` · cost: codeo 1.1.1 · 479m · opus-5-5 285k in + 2.1M cached / 32k out · sonnet-5-5 157k in + 2.1M cached / 8k out · time: model 15m43s · tools 0m29s · network 0m00s · engineer 463m02s · idle 0m00s · wall 479m14s · on linux-x86_64
