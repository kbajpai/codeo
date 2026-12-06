# Issue #297 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/297 |
| Branch | `fix/297-tests-sandbox-test-sh-fails` |
| Updated | 2026-12-06 |

## Where this stands

Round 1 graded `d01d104`: the verdict is clear; nothing is open.

## Questions

None.

## Notes

- 2026-12-06 — later work, no issue number: eight other test files (`tests/host-launch.test.sh`, `host.test.sh`, `codeo-command.test.sh`, `meta.test.sh`, `home-launch.test.sh`, `completion.test.sh`, `codeo-help.test.sh`, `serve.test.sh`) still build a PATH from `/usr/bin:/bin`; the independent reviewer found no result they can change today, but the issue asked for a follow-up if any were found. To file with `/codeo:issue` or collect with `/codeo:triage`.
- 2026-12-06 — later work, no issue number: `tests/init.test.sh` fails in this container (doctor's `plugin-pin`, `plugin-allow`, ruleset and `image` lines), at base `2d78fd4` too and with no `sbx` anywhere. Same line as in `implement.md`.

## Outcome

### Round 1 — 2026-12-06

Graded base: 2d78fd45a8f9cd19fa1f55e7197c63a1d33977d6
(`sync-main.sh --abort-on-conflict`: `the branch already contains origin/main`, so no `Behind:` line.)

**Scope.** `git diff origin/main...HEAD --stat`: 8 files, 377 insertions, 20 deletions — `tests/sandbox.test.sh` (+93/-20), `CONTRIBUTING.md`, `changelog.d/297.md`, the plan, and the four dossiers. `overlap.sh 297`: no output, exit 0. `overlap.sh --outside 297`: no output, exit 0. `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossiers, `CONTRIBUTING.md`, `changelog.d/297.md`). No environment is configured and no invariants file is set; the project's overlay has no further rules (`invariants-extra` and `wiki-rules` exit 3).

**Build.** `shell` suite: `true`, exit 0.

**Suite.** `bash tests/run.sh` (the `shell` suite's test, whole): `failed: init.test.sh`, exit 1; every other file, `sandbox.test.sh` included, passed. `init.test.sh` fails on doctor's `plugin-pin`, `plugin-allow`, `ruleset*` and `image` lines. Root cause (systematic-debugging Phase 1, by evidence): this container's plugin pin, missing `origin/main:.codeo/config.json`, no GitHub rulesets and an image built from another Dockerfile (`2741d63`); `bash tests/init.test.sh` in a clone at base `2d78fd4` also exits 1 in this pass, so the change did not cause it (F1).

| Criterion | Verdict | Settled by |
|---|---|---|
| `bash tests/sandbox.test.sh` passes on a host with an executable `sbx` in `/usr/bin` | met | placeholder `/usr/bin/sbx` installed with `sudo`: `all cases passed`; removed after. The reviewer also ran HEAD against a fake system directory holding the hidden tools (all passed) and base against it (22 failures) |
| `bash tests/sandbox.test.sh` passes on a host with an executable `sbx.exe` in `/usr/bin` | met | placeholder `/usr/bin/sbx.exe`: `all cases passed`; removed after |
| `bash tests/sandbox.test.sh` still passes in the dev container, where no `sbx` is installed | met | no placeholder: `all cases passed`, and again inside `bash tests/run.sh` |
| The release clean-clone suite (`release.sh publish`) no longer fails because a real `sbx` is installed | met | `tools/release.sh` runs `bash tests/run.sh` in the clean clone (`CODEO_RELEASE_TEST_CMD` default); with the `sbx` placeholder in this pass's criterion 1 run `sandbox.test.sh` passes, and the only failing file, `init.test.sh`, fails identically at base with no `sbx` (F1), so `sbx` is not what fails it |

**Documentation.** `CONTRIBUTING.md`'s Tests section is the one page the plan names; its paragraph lists exactly the eight names in `sandbox_hidden` and describes the mirror as the code builds it; it carries no issue number and no history. `changelog.d/297.md` is a fragment, and `CHANGELOG.md` is untouched. No other page describes the test.

**Independent review** (opus, `QC review:`, given the criteria and the diff only). Plain-text verdict: ready to merge, no Critical or Important findings. It checked that a separate `/bin` is handled, that no hidden tool is reached outside PATH, that no case changed meaning (cases without a docker stub no longer reach the host's real `docker ps`), and that the docs are true.

**Findings.**
- F1 — non-blocking; not this change's, for `/codeo:triage`: `tests/init.test.sh` fails in this container at base too, so the full `shell` suite does not end `all cases passed` here. In CI or a project environment where doctor's checks pass it is expected to pass; this pass could not show that.
- F2 — non-blocking; `/codeo:implement`'s: `tests/sandbox.test.sh:44-45` calls `sandbox_hidden` "the names a case may stub or delete", but cases also stub `git`, `gh`, `ssh`, `uname` and `date`; the rule is "names a case deletes or needs absent". The header comment (lines 5-6) says the mirror leaves out "the programs the script looks for", yet `git` is looked for and kept.
- F3 — non-blocking; `/codeo:implement`'s: `no_path_is_built_from_the_system_directories` (`tests/sandbox.test.sh:1677-1681`) catches only the literal `/usr/bin:/bin`, while `CONTRIBUTING.md` says no case writes the system directories into a PATH itself; `PATH="$sb_dir/bin:/usr/bin"` would pass it. The plan specified the literal pattern.
- F4 — non-blocking; out of scope, a Notes line above: eight other test files still build `/usr/bin:/bin`.

Round 1 environment: none configured.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-06 — round 1: clear; F1-F4 non-blocking · cost: codeo 1.1.0 · 7m · opus-5-5 239k in + 1.7M cached / 15k out · sonnet-5-5 29k in + 566k cached / 1k out
