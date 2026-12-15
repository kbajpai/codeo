# Issue #391 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/391 |
| Branch | `feat/391-close-pin-check-image-verification` |
| Updated | 2026-12-15 |

## Where this stands

Round 5 done: F18 (a later `|| …` or `&` ending a check's RUN) is fixed in both checkers with F19-F22. Task 8 (the engineer's Docker builds on their host) is still not run. The next step is `/codeo:qc`, round 5, with a clean whole-suite run.

## Questions

None.

## Notes

- 2026-12-14 — Rulings made while executing (the ledger is deleted with its workspace): R1, the plan's Task 2 header had to hold the phrase `second download` for Task 3's test, so Task 2 was told to write it (cost if wrong: a header test fails). R2, Task 3 also guards the empty-array expansions in `check_from` and `check_add` for bash 4.3 under `set -u` (cost: a few lines the plan did not name). R3, Task 4's second Claude check made Task 1's mutation case `check_refuses_the_claude_and_agy_runs_without_their_checksum` exit 0; ruled that `pins.sh check` wants some check after each download and that order against `chmod` and the install is `claude_verified`'s job in `tests/image-verify.test.sh`, so the case now drops both Claude checks (commit cba9019; cost if wrong: `check` itself does not catch a check placed after the install). R4, the final review's cheap polish was taken: the header of `tools/pins.sh` names more blind spots (commit 802c4af).
- 2026-12-14 — Deferred minors, promised for `/codeo:triage` (no issue number): `ls /usr/bin/curl` and `which curl` are faulted as downloads (any stage holding the word); a check behind a case-branch label and `sudo -u root bash` are not seen (named in the header); a download inside `<(curl …)` in a check stage is invisible; an indented `FROM` and the JSON form of `ADD` are not read; no negative control that an `ADD` inside the toolchain section is not judged; no isolated test for the `fp="$(gpg …)"` shape beyond the repository passing; the two bash 4.3 guard tests only catch a regression and say nothing about 4.3; the multi-file mixed case of the "CHANGED under the same version" note is untested; the agy mutations in `tests/image-verify.test.sh` are built inline with a hard-coded `tar` segment; the pins mutation case loops over lines only to branch on the agy one; no non-empty guard on the generated fingerprints; the changelog does not mention `sort -u`, the bash floor or the agy comment; `docs/installing.md` says the installers fetch from "the vendor's servers", which no test or doc here verifies.
- 2026-12-14 — Task 8 is the engineer's: the second `sha256sum -c` on `readlink -f "$(command -v claude)"` assumes `claude install` leaves a byte-identical copy of the checked binary, which no test here can show. Its three commands are in the plan; a failure at the new check sends Q1 back to the engineer.
- 2026-12-15 — Round 2 deferred minors, promised for `/codeo:triage` (no issue number): `is_check` rejects `sha256sum --check` and a check after `if`, `while` or `until` (F8, named in the header as `-c`); a check followed by `;` is not refused (named in the header); a check behind `|| { …; exit 1; }` is refused although it can fail the build (the rule is any `||`). `wiki-fingerprint.test.sh`'s 8 s timing case failed in two whole-suite runs under a load average of 25-39 during qc round 1 and passes alone.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-14-close-pin-check-image-verification-391.md` |
| Commits | `5b313b8`, `a3e676a`, `a60819f`, `7b6267a`, `d9008da`, `cba9019`, `619a433`, `802c4af` |
| Build | `true` (the `shell` suite's build): exit 0. Not graded here: the suites, criteria and review are `/codeo:qc`'s |

**Built.** Task 1: `tools/pins.sh check` judges each `RUN` command by command (`check_run`): path-qualified `curl` and `wget`, a check per download, a check counts only as a command, a download piped through any chain to a shell. Task 2: `check_add` (remote `ADD` unless `--checksum=sha256:`), `check_from` (a digest on every `FROM`, toolchain section included) and the Ubuntu tag compared across the three files; the header lists the rules and the lint's blind spots. Task 3: `refresh` asks for both manifest media types, keeps a final line without a newline, judges the "CHANGED under the same version" note per file, and the EXIT trap and the `check_from`/`check_add` arrays are safe under `set -u` on bash 4.3; the header states bash 4.3. Task 4: the Claude `RUN` in the template, `.devcontainer/Dockerfile` and the example has a second `sha256sum -c` on the binary `claude install` put on `PATH`, the `agy install || true` comment, and the apt "signature-checked, not version-pinned" wording; new `tests/image-verify.test.sh` with the order rules and mutations. Task 5: the `gh` fingerprint snippet is run under `sh` against generated keyrings; `sort -u` in the three Dockerfiles; the same-text assertion in `tests/pins.test.sh`. Task 6: `docs/installing.md`, the scoped seed-file test, `changelog.d/391.md`.

**Documentation changed.** `docs/installing.md` (the unverified table, "What is pinned", the key-rotation paragraph and the Mermaid flow); `changelog.d/391.md`. `docs/container-templates.md` was not changed: its "Managed and seed files" section already names `tools/pins.sh` and `seed`. No wiki module.

**Task 7 (verification, run here).** `bash tools/pins.sh check`: no output, exit 0. `bash scripts/containers.sh --check`: exit 0. `shellcheck tools/pins.sh tests/image-verify.test.sh tests/pins.test.sh`: exit 0. `bash tests/run.sh`: `all cases passed`, exit 0, no `=== FAIL` line (run before the header-only commit 802c4af; `bash tests/run.sh pins` and `bash tools/pins.sh check` pass after it).

**To run on the engineer's host (Task 8).** Push the branch first. `docker build --no-cache -t codeo-verify-391 https://github.com/kbajpai/codeo.git#feat/391-close-pin-check-image-verification:.devcontainer` must succeed; `docker run --rm codeo-verify-391 sha256sum /home/dev/.local/share/claude/versions/2.1.346` must print the `CLAUDE_SHA256_AMD64` value (`ARM64` on an arm64 host); the same build with `--build-arg CLAUDE_SHA256_AMD64=` and 64 zeros must fail at the first `sha256sum -c`, before `chmod` and `claude install`.

**Deviations from the plan.** (1) Task 8 is not run here (no Docker). (2) The Task 1 mutation case was changed after Task 4 (R3). (3) Task 3 also guards two empty arrays (R2). (4) A header-only commit after the final review (R4). Every task passed its own spec and quality review; the final whole-branch review found no Critical or Important issue.

### Round 2 — 2026-12-15

(send-back from qc.md round 1)

| | |
|---|---|
| Commits | `995012c`, `6aed7df` |
| Build | `true` (the `shell` suite's build): exit 0. Not graded here: the suites, criteria and review are `/codeo:qc`'s |

**Findings checked against the code.** F1 and F2 reproduced here before any change (`RUN curl … && sh /tmp/x && echo … | sha256sum -c -` and `… | sha256sum -c - || true` both exit 0 on a scratch copy) and stand under the engineer's answers to Q1 and Q2. F3-F7 are true as written and non-blocking; F8 is deferred.

**Built.** F1: in `check_run`, the first command after a download must be its check, or an `echo` or `printf` piped straight into one; any other first command faults with `uses the download before it is checked`. The three shipped `RUN`s already meet it. F2: a check stage followed by `||` faults with `a check is followed by ||, which cannot fail the build`; `claude_verified` in `tests/image-verify.test.sh` refuses `||` between either Claude `sha256sum -c -` and the next `&&`. New fixtures: `check_refuses_a_download_used_before_its_check`, `check_accepts_a_download_whose_next_command_is_its_check`, `check_refuses_a_check_that_cannot_fail`; new mutants `first_or_true`, `second_or_true`, `second_or_echo`, shown to fail only because of the new guard (removing it makes all three pass in each of the three files). F3: the header names the `RUN` heredoc body and a check followed by `;` as blind spots. F4: `changelog.d/391.md` says refresh leaves a Dockerfile's last line as it was, with or without a final newline, and names the two new refusals. F5: the bash 4.3 floor now sits in the header's opening lines and covers both commands. F6: the `docs/installing.md` row says the `claude` on `PATH` is checked after `claude install`, the agy archive before `agy install`, and the `agy` that `agy install` leaves on `PATH` is not checked. F7: line 4 of the three Dockerfiles says what `claude install` and `agy install` fetch themselves is not checked; the three files stay identical outside the toolchain section.

**Documentation changed.** `docs/installing.md` (the unverified table row), `changelog.d/391.md`. No other page describes these behaviours.

**Checked here.** `bash tests/run.sh pins`, `image-verify` and `template-manifest`: `all cases passed`. `bash tools/pins.sh check`: no output, exit 0. `shellcheck` on `tools/pins.sh`, `tests/pins.test.sh` and `tests/image-verify.test.sh`: clean. The whole `bash tests/run.sh` is `/codeo:qc`'s.

**Deviations from the plan.** (1) The two fixes were made directly in this session rather than through task dispatch: they are two small edits to one function and one test helper, and the engineer's Q1 answer amends plan Q5 rule 2 (the first command after a download must be its check) without changing the plan's tasks. (2) F3-F7 were done in this round, not left for triage. (3) Task 8 is still the engineer's, with the commands in round 1.

### Round 3 — 2026-12-15

(send-back from qc.md round 2)

| | |
|---|---|
| Commits | `7a1ba79` |
| Build | `true` (the `shell` suite's build): exit 0. Not graded here: the suites, criteria and review are `/codeo:qc`'s |

**Findings checked against the code.** F9 reproduced here before any change: `... | sha256sum -c - & chmod +x /a` and `... && ! sha256sum -c /a.sha && chmod +x /a` both exit 0 on a scratch copy, as do a trailing `| tee` and a `;`; it stands under the engineer's answer to Q3. F10-F13 are true as written.

**Built.** F9: in `check_run`, a `sha256sum` or `sha512sum` check followed by `|` or `&`, or by a `;` that does not close a group (`; }`, `; )`, `; fi`, `; done`), or negated by a leading `!`, faults with `a check is followed by <sep>, which cannot fail the build` (`a check is negated by !` for `!`); `||` after any check still faults. A `gpg --show-keys` whose output is piped on is exempt, because the shipped `gh` RUN pipes it by design. A lone `&` now cuts a stage (not `>&`, `<&` or `&>`). `cannot_fail` in `tests/image-verify.test.sh` refuses the same after either Claude check, and a `!` before it. F10: the header says `gpg --show-keys` counts as a check but verifies nothing by itself. F11: `run_re` accepts a backslash before `curl` or `wget`; `check_add` refuses `git://`, `ssh://` and `user@host:` sources like `http(s)://`; the header names `COPY --from=<image>` without a digest as unread. F12: `sha256sum --check` counts as a check; a check inside `if`, `while` or `until`, and a download piped through `tee file` before its check, stay refused and the header says so (accepting `if sha256sum -c x; then :; fi` would reopen the hole). F13: `uses the download before it is checked` prints once per download. New fixtures: `check_refuses_a_check_whose_status_is_thrown_away` (six forms), `check_accepts_a_check_that_ends_a_group_or_is_spelled_check` (four), `check_refuses_a_backslash_curl_and_a_git_add`, `check_prints_one_line_for_a_download_used_before_its_check`; new mutants `first_pipe_cat`, `second_semicolon_true`, `first_background`, `first_negated`, shown to pass in all three Dockerfiles when the guard is removed.

**Documentation changed.** `changelog.d/391.md` (the refusals bullet). The `tools/pins.sh` header states the rules and the blind spots. No page under `docs/` describes `pins.sh check`'s rules, so none moved.

**Checked here.** `bash tests/run.sh pins`, `image-verify` and `template-manifest`: `all cases passed`. `bash tools/pins.sh check`: no output, exit 0. `shellcheck` on `tools/pins.sh`, `tests/pins.test.sh` and `tests/image-verify.test.sh`: clean. The whole `bash tests/run.sh` is `/codeo:qc`'s.

**Deviations from the plan.** (1) The fix was made directly in this session, not through task dispatch: one function, one test helper and fixtures, under Q3's ruling that extends Q2's. (2) F8 stays deferred. (3) `COPY --from=<image>` without a digest is named in the header, not refused: the intake names only `FROM`. (4) Task 8 is still the engineer's, with the commands in round 1.

### Round 4 — 2026-12-15

(send-back from qc.md round 3)

| | |
|---|---|
| Commits | `8eff560` |
| Build | `true` (the `shell` suite's build): exit 0. Not graded here: the suites, criteria and review are `/codeo:qc`'s |

**Base sync.** `sync-main.sh` merged 1 commit from origin/main (#435, the macOS CI job; merge commit `eb901e2`). None of its files is one this branch touches, so nothing to re-check; no overlap with another workflow.

**Findings checked against the code.** F14 and F15 reproduced here before any change: `&& ! echo "s  /a" | sha256sum -c - && chmod +x /a`, `{ ! sha256sum -c /a.sha; }`, `{ ...; } || true`, `( ...; ) | cat` and `{ ...; } ; chmod +x /a` all exited 0 on a scratch copy. F16 (`ADD ${AGY_URL_AMD64} ...` exits 0) and F17 (`; done` after a check) are true as written.

**Built.** F14: new `has_bang` in `tools/pins.sh` strips group openers (`{`, `(`, `if`, `then`, `do`, `else`, `elif`, `while`, `until`) and looks for `!`; `check_run` applies it to the check's own stage and to the first stage of the pipeline that feeds it, so the `! echo ... | sha256sum -c -` form and `{ ! ...; }` are refused. F15: a `;` that closes a group (`}`, `)`, `fi`) no longer exempts the check: the loop walks past the closers and judges the separator after the group, so `{ ...; } || true`, `( ...; ) | cat` and `{ ...; } ; chmod` are refused while `{ ...; } && chmod` still passes. F17: `; done` is no longer a closer, so a check at the end of a loop body is refused; the header says why. F16: `check_add` refuses an `ADD` source that starts with `$` (all non-flag words but the destination), unless `--checksum=sha256:<64 hex>` is given; the header says a variable source is not read. New fixtures: seven forms in `check_refuses_a_check_whose_status_is_thrown_away` and the new `check_refuses_an_add_whose_source_is_a_variable`; the header test also looks for `loop body` and `a variable`. With the new `tools/pins.sh` stashed, the new fixtures fail (13 failures); with it, `pins` passes. The Claude check in `tests/image-verify.test.sh` already refuses a leading `!` and anything after the check up to the next `&&` (its `first_negated` mutant is the `! echo | sha256sum -c -` form), so it needed no change.

**Documentation changed.** `changelog.d/391.md` (the refusals bullet) and the `tools/pins.sh` header (rules and blind spots). No page under `docs/` describes `pins.sh check`'s rules.

**Checked here.** `bash tests/run.sh pins`, `image-verify` and `template-manifest`: `all cases passed`. `bash tools/pins.sh check`: no output, exit 0. `shellcheck` on `tools/pins.sh`, `tests/pins.test.sh` and `tests/image-verify.test.sh`: clean. Probes on scratch copies: the F14, F15 and F17 forms refused with one line each; `{ ...; } && chmod`, `{ ...; } 2>&1`, `if true; then curl ...; sha256sum -c x.sum; fi` and a check followed by a redirection accepted. The whole `bash tests/run.sh` is `/codeo:qc`'s.

**Deviations from the plan.** (1) As in rounds 2 and 3, the fix was made directly in this session, not through task dispatch: one function, one helper and fixtures, under Q3's ruling. (2) F8 stays deferred. (3) The header lists what the lint still misses (a `$(...)` or backtick body is cut like any stage, a quoted separator is cut, a check inside `if`, `while` or `until` is refused though it works); per the note in qc round 3, a further spelling of "a check that cannot fail" is the engineer's to rule a documented blind spot. (4) Task 8 is still the engineer's, with the commands in round 1.

### Round 5 — 2026-12-15

(send-back from qc.md round 4)

| | |
|---|---|
| Commits | the fix (subject: "fix: refuse a check whose RUN ends in || or &, and an unclosed toolchain section") |
| Build | `true` (the `shell` suite's build): exit 0. Not graded here: the suites, criteria and review are `/codeo:qc`'s |

**Base sync.** `sync-main.sh`: the branch already contains origin/main; no overlap with another workflow.

**Findings checked against the code.** F18 reproduced here before any change (the four probes exit 0 on a scratch copy): `check && chmod +x /a || true`, `echo | sha256sum -c - && tar … || echo optional`, `( … && check && sh /a ) || true`, `check && sh /a &`. F19 (the header's `if` sentence) is untrue: the suite's own fixture `if …; then curl …; sha256sum -c x.sum; fi` is accepted. F20-F22 are true as written.

**Built.** F18, `pins.sh`: after a `sha256sum` or `sha512sum` check, `check_run` scans the rest of the RUN: a `;` that closes no group is refused; a `||` or lone `&` is refused when no `&&` follows the last one. The exception is deliberate and found by running the check on the repository: the shipped agy RUN keeps `agy install || true && agy --version` because agy is optional, and its final `&&` command fails the build when nothing installed, so a `||` before a later `&&` is not refused (`check && x || true && y` passes when `y` cannot tell; the header says so). F18, `tests/image-verify.test.sh`: `cannot_fail` is stricter than `pins.sh` because the Claude RUN has no `||`, lone `&` or `;` after its checks: any of them anywhere after a check refuses it. New mutants `trailing_or_true`, `wrapped_or_true`, `trailing_background` and `later_semicolon`; with the new guard line removed, the first three pass in all three Dockerfiles (`later_semicolon` was already caught by the older segment rule). F19-F22: the header now says only a check in the condition of an `if`, `while` or `until` is refused (a check inside an `if` body is allowed), names a `&` or `;` inside a quoted URL as cutting it, and names `echo "$(… | sha256sum -c -)"` as counted a check; F20: `check_instructions` faults a toolchain section with no `# ---- End project toolchain` line. New fixtures: five more forms in `check_refuses_a_check_whose_status_is_thrown_away`, `check_accepts_a_later_or_that_a_final_and_still_guards` (the agy shape), `check_refuses_a_toolchain_section_that_is_not_closed`; the header test also looks for `quoted URL`, `condition of an if` and `End project toolchain`. With the new `tools/pins.sh` stashed, the new `pins` fixtures fail; with it, they pass.

**Documentation changed.** The `tools/pins.sh` header (rules and blind spots). `changelog.d/391.md` is unchanged: its bullet already says a check that cannot fail is refused (`||`, `|`, `&`, `;`, `!`, also after a closing `}` or `)`), which is now true of a later `||` or `&`. No page under `docs/` describes the lint's rules.

**Checked here.** `bash tests/run.sh pins`, `image-verify` and `template-manifest`: `all cases passed`. `bash tools/pins.sh check`: no output, exit 0. `shellcheck` on `tools/pins.sh`, `tests/pins.test.sh` and `tests/image-verify.test.sh`: clean. The whole `bash tests/run.sh` is `/codeo:qc`'s; the `wiki-fingerprint` timing case (F23) is `/codeo:triage`'s.

**Deviations from the plan.** (1) As in rounds 2-4, the fix was made directly in this session, not through task dispatch: one function, one helper and fixtures, under Q4's ruling. (2) F18's rule stops at "no `&&` after the last `||` or `&`", not at any later `||`, because the shipped agy RUN is built that way on purpose. (3) F8 stays deferred. (4) Task 8 is still the engineer's, with the commands in round 1.

### Round 6 — 2026-12-15

(send-back from qc.md round 5)

Base sync: `sync-main.sh` reported the branch already contains origin/main (the #417 merge was made at the end of QC round 5). `overlap.sh 391`: nothing printed, exit 0.

**Checked each finding against the code first.** F24 holds: `check_instructions` read a line as continued only when it ended exactly in a backslash, so a trailing space or tab after it, or a blank line inside the instruction, ended the RUN early and the `&& curl … | sh` lines after it were never judged (reproduced on a scratch copy before the change). F25 holds: only `sha256sum` and `sha512sum` checks get the `|`, `&`, `;` and later-`||` rules.

**Built.** Commit cc3a6b2.
- F24 (blocking): `check_instructions` in `tools/pins.sh` joins a line that ends in a backslash followed by optional blanks, and skips a blank line while inside an instruction (Docker drops it too; a comment line inside one was already skipped). Fixtures in `tests/pins.test.sh` `check_reads_a_continuation_with_trailing_blanks_or_a_blank_line`: `curl … | sh` after a backslash with a trailing space, with a trailing tab, and after a blank line, each refused with "pipes curl or wget into a shell"; and a continuation with a trailing blank, a blank line and a comment, with nothing downloaded, passes. With the old `pins.sh` the fixtures fail.
- F25: `changelog.d/391.md` says a `sha256sum` or `sha512sum` check cannot fail when followed by `||`, `|`, `&` or `;` and that a `gpg --show-keys` check is refused when `||` follows it directly.
- F26 (no action, as QC said), F27 and F28 stay non-blocking for `/codeo:triage`: they were not asked for here.

**Checked here.** `bash tests/pins.test.sh`, `image-verify.test.sh`, `template-manifest.test.sh`: `all cases passed`. `bash tools/pins.sh check`: no output, exit 0. `shellcheck` on `tools/pins.sh` and `tests/pins.test.sh`: clean. Build (`true`): exit 0. The whole `bash tests/run.sh` is `/codeo:qc`'s.

**Documentation.** No page changes: the Dockerfiles, `docs/installing.md` and the `pins.sh` header are as before; the header names no continuation rule, so nothing in it was untrue.

**Deviations from the plan.** As in rounds 2-5, the fix was made directly in this session, not through task dispatch: one loop and fixtures. Task 8 (host Docker builds, and that `claude install` leaves a byte-identical binary) is still the engineer's.

## Log

- 2026-12-14 — implemented: Tasks 1-7 (Task 8 left for the engineer's host), 8 commits 5b313b8..802c4af · cost: codeo 1.1.1 · 52m · sonnet-5-5 834k in + 19.4M cached / 124k out · time: model 50m38s · tools 1m47s · network 0m00s · engineer 0m00s · idle 0m00s · wall 52m25s · on linux-x86_64
- 2026-12-15 — round 2 (send-back from qc.md round 1): F1, F2 fixed, F3-F7 done, 2 commits 995012c..6aed7df · cost: codeo 1.1.1 · 15m · sonnet-5-5 216k in + 4.9M cached / 20k out · time: model 4m10s · tools 10m53s · network 0m00s · engineer 0m00s · idle 0m00s · wall 15m03s · on linux-x86_64
- 2026-12-15 — round 3 (send-back from qc.md round 2): F9 fixed, F10-F13 done, commit 7a1ba79 · cost: codeo 1.1.1 · 7m · sonnet-5-5 39k in + 3.1M cached / 19k out · time: model 2m07s · tools 4m59s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m06s · on linux-x86_64
- 2026-12-15 — round 4 (send-back from qc.md round 3): F14, F15 fixed, F16, F17 done, commit 8eff560 · cost: codeo 1.1.1 · 5m · sonnet-5-5 192k in + 2.6M cached / 17k out · time: model 1m54s · tools 3m19s · network 0m00s · engineer 0m00s · idle 0m00s · wall 5m13s · on linux-x86_64
- 2026-12-15 — round 5 (send-back from qc.md round 4): F18 fixed, F19-F22 done · cost: codeo 1.1.1 · 4m · sonnet-5-5 37k in + 2.3M cached / 15k out · time: model 1m44s · tools 2m35s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m19s · on linux-x86_64
- 2026-12-15 — round 6 (send-back from qc.md round 5): F24 fixed, F25 done, commit cc3a6b2 · cost: codeo 1.1.1 · 3m · sonnet-5-5 151k in + 862k cached / 5k out · time: model 0m35s · tools 2m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m45s · on linux-x86_64
