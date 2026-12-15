# Issue #391 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/391 |
| Branch | `feat/391-close-pin-check-image-verification` |
| Updated | 2026-12-15 |

## Where this stands

Round 2 done: F1 and F2 from `qc.md` round 1 are fixed, with F3-F7 beside them. Task 8 (the engineer's Docker builds on their host) is still not run. The next step is `/codeo:qc`, round 2, with a clean whole-suite run.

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

## Log

- 2026-12-14 — implemented: Tasks 1-7 (Task 8 left for the engineer's host), 8 commits 5b313b8..802c4af · cost: codeo 1.1.1 · 52m · sonnet-5-5 834k in + 19.4M cached / 124k out · time: model 50m38s · tools 1m47s · network 0m00s · engineer 0m00s · idle 0m00s · wall 52m25s · on linux-x86_64
- 2026-12-15 — round 2 (send-back from qc.md round 1): F1, F2 fixed, F3-F7 done, 2 commits 995012c..6aed7df · cost: codeo 1.1.1 · 15m · sonnet-5-5 216k in + 4.9M cached / 20k out · time: model 4m10s · tools 10m53s · network 0m00s · engineer 0m00s · idle 0m00s · wall 15m03s · on linux-x86_64
