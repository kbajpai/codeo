# Issue #308 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/308 |
| Branch | `feat/308-keep-host-tools-out-path` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Branch `feat/308-keep-host-tools-out-path` cut off `main` at `f95d3213ce1a2b31ca32afcd2438b5202e2e1b51`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-08 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/308 — Keep host tools out of the PATH of eight more test files, and tighten the PATH guard in tests/sandbox.test.sh |
| State | open · labels `enhancement`, `priority: low` |
| Branch | `feat/308-keep-host-tools-out-path` off `main` at `f95d321` |
| Board | Ready → In progress |

**Problem.** #297 stopped `tests/sandbox.test.sh` finding a real `sbx` in `/usr/bin` or `/bin`. Eight other test files still write `/usr/bin:/bin` into a PATH or a lookup, so a same-named host tool can change their result; nothing is broken today. Two weak spots in #297's guard and comments are fixed with it: the comments at `tests/sandbox.test.sh` lines 44-45 and 5-6 misdescribe the code, and the guard at line 1677 greps only the literal `/usr/bin:/bin` while `CONTRIBUTING.md` says no case writes the system directories into a PATH.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Each of the eight files passes on a host with a real `sbx`, `docker` or `code` in `/usr/bin`, or is listed with the reason it cannot be affected.
- [ ] A PATH written as `"$dir/bin:/usr/bin"` in a test fails the guard, not only `/usr/bin:/bin`.
- [ ] The comments at `tests/sandbox.test.sh:44-45` and `:5-6` match the code.
- [ ] `CONTRIBUTING.md`'s Tests section and the guard state the same rule.
- [ ] `bash tests/run.sh` passes apart from failures already tracked (#307).

**Out of scope.** Changing how the scripts under test choose their programs at runtime; `tests/init.test.sh` failing on host state (#307).

**Open at intake.** None.

## Log

- 2026-12-08 — initialized: branch feat/308-keep-host-tools-out-path off main at f95d3213ce1a2b31ca32afcd2438b5202e2e1b51 · cost: unavailable
