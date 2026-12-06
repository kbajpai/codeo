# Issue #297 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/297 |
| Branch | `fix/297-tests-sandbox-test-sh-fails` |
| Owner | kbajpai |
| Updated | 2026-12-06 |

## Where this stands

Branch `fix/297-tests-sandbox-test-sh-fails` cut off `main` at `2d78fd45a8f9cd19fa1f55e7197c63a1d33977d6`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/297 — tests/sandbox.test.sh fails on any host with a real sbx on /usr/bin or /bin |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/297-tests-sandbox-test-sh-fails` off `main` at `2d78fd4` |
| Board | Ready → In progress |

**Problem.** `tests/sandbox.test.sh` runs `.sbx/codeo-sandbox.sh` with `PATH=<stub dir>:/usr/bin:/bin`. Cases that delete the stub `sbx` / `sbx.exe` to test the fallback or the "not installed" message find a real `sbx` in `/usr/bin` or `/bin` first (`pick_sbx`, `.sbx/codeo-sandbox.sh:189-196`), so nine cases fail on a host that has one. The suite must give the same result with or without a real `sbx`, and every case that builds a PATH from `/usr/bin:/bin` is covered, not just the nine. Only the tests change.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `bash tests/sandbox.test.sh` passes on a host with an executable `sbx` in `/usr/bin`.
- [ ] `bash tests/sandbox.test.sh` passes on a host with an executable `sbx.exe` in `/usr/bin`.
- [ ] `bash tests/sandbox.test.sh` still passes in the dev container, where no `sbx` is installed.
- [ ] The release clean-clone suite (`release.sh publish`) no longer fails because a real `sbx` is installed.

**Out of scope.** Changing how `pick_sbx` chooses its program at runtime (`CODEO_SBX`, then `sbx`, then `sbx.exe`). Checking other test files for the same host leak (a follow-up issue if any are found).

**Open at intake.** Nothing.

**Adopted.** `.codeo/297/issue.md`, from `codeo/intake`.

## Log

- 2026-12-06 — initialized: branch fix/297-tests-sandbox-test-sh-fails off main at 2d78fd4 · cost: codeo 1.1.0 · 1m · sonnet-5-5 27k in + 694k cached / 4k out
