# Issue #297 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/297 |
| Branch | `fix/297-tests-sandbox-test-sh-fails` |
| Updated | 2026-12-06 |

## Where this stands

All four tasks of `docs/plans/2026-12-06-sandbox-test-hides-host-tools-297.md` are done and pushed. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-06 — later work, no issue yet: `tests/init.test.sh` fails in this container with or without a real `sbx` (at base `2d78fd4` too): doctor's `plugin-pin`, `plugin-allow`, ruleset and `image` lines fail here. It is not part of #297; to file with `/codeo:issue` or collect with `/codeo:triage`.

## Outcome

**Built.** `tests/sandbox.test.sh` builds one mirror of `/usr/bin` and `/bin` per run (`sb_mirror`, `sandbox_hidden`, `mirror`) without `sbx sbx.exe git.exe code docker xcode-select ssh.exe cmd.exe`, and all ten PATH lines now use it (commits `6c4dac1`, `84f6af7`). Two new cases: `sb_mirror_leaves_out_the_hidden_names` and `no_path_is_built_from_the_system_directories` (it failed first with 10 lines). `open_on_macos_without_code_is_one_line` lost its hand-made link directory and kept every assertion. `CONTRIBUTING.md` gained one paragraph and `changelog.d/297.md` the entry (`62d6238`). `.sbx/codeo-sandbox.sh` is unchanged.

**Documentation pages changed.** `CONTRIBUTING.md` (Tests section).

**Build.** The `shell` suite's build is `true`: exit 0.

**Task 4 evidence (this container, run by the controller).** With a placeholder `/usr/bin/sbx`, then `/usr/bin/sbx.exe`, then neither: `bash tests/sandbox.test.sh` ended `all cases passed` each time. `bash tests/run.sh` in a fresh clone of `62d6238` with the `sbx` placeholder: `sandbox.test.sh` passed and only `init.test.sh` failed, which fails the same way with no placeholder, in the working tree and at the base. Both placeholders were removed afterwards (`ls` finds neither).

**Review.** Tasks 1 and 2 passed their task reviews with Minor findings only; Task 3 was read by the controller (docs only); the whole-branch review found nothing to fix. Minor and not acted on: the guard case matches only the literal `/usr/bin:/bin` (the plan's wording); the hidden-name loop does not break on a match; the header comment wraps unevenly.

**Deviations from the plan.** None.

## Log

- 2026-12-06 — implemented: Tasks 1-4, build passed, subagents on sonnet · cost: codeo 1.1.0 · 14m · sonnet-5-5 297k in + 5.2M cached / 30k out
