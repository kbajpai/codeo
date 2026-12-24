# Issue #580 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/580 |
| Branch | `fix/580-harden-gnu-free-test-sh` |
| Owner | kbajpai |
| Updated | 2026-12-23 |

## Where this stands

Initialized on `fix/580-harden-gnu-free-test-sh`, cut from `main` at `70ff944f5344e5a7e5b267beaca835860dca473d`. Nothing is open; next is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-23 — started unattended overnight per engineer's `/goal` instruction to finish all Ready issues.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/580 — Harden gnu-free.test.sh macOS coverage and classify missing flock as infrastructure in gate-mac.sh (#572 follow-ups) |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/580-harden-gnu-free-test-sh` off `main` at `70ff944f5344e5a7e5b267beaca835860dca473d` |
| Board | Ready → In progress |

**Problem.** `tests/gnu-free.test.sh` misses `script -q -c`, `script --command`, `stat --format`, and `stat --printf`, skips all `bsd_re` checks on any line containing `stat -f`, and hard-codes the seven `codeo-command` suites instead of tracking `^codeo-command` dynamically. In addition, `scripts/gate-mac.sh` does not check `flock`, so a gate Mac lacking `flock` exits 1 inside `tests/mac-check.sh` and blames the pull request instead of exiting 3 (infrastructure).

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `tests/gnu-free.test.sh` catches `script -q -c`, `script --command`, `stat --format`, and `stat --printf` (verified by self-tests in `tests/gnu-free.test.sh`), and a line containing `stat -f` alongside `find -printf` or `script -c` is still flagged.
- [ ] Adding a new `tests/codeo-command-*.test.sh` file is automatically scanned by `tests/gnu-free.test.sh` (or fails a coverage case in `tests/gnu-free.test.sh` / `tests/ci-workflow.test.sh`), so no `codeo-command` suite can run in `mac-check.sh` without being scanned.
- [ ] Running `scripts/gate-mac.sh` on a host without `flock` exits 3 (infrastructure) with a clear message naming `brew install flock`, so `codeo gate` exits 4 without failing or unqueueing the PR; standalone `bash tests/mac-check.sh` still reports missing `flock` cleanly; covered by tests in `tests/gate*.test.sh`.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

**Out of scope.** Replacing `flock` in `.devcontainer/codeo` or making `flock` optional on macOS; updating `CONTRIBUTING.md` timings or minor doc/comment polish from #572; fixing BSD `script` EOF timing in `go_pty_setup` (#571).

**Open at intake.** Dynamic discovery vs guarded list in `tests/gnu-free.test.sh`; unconditional vs conditional `flock` check in `scripts/gate-mac.sh`.

## Log

- 2026-12-23 — initialized: branch fix/580-harden-gnu-free-test-sh off main at 70ff944f5344e5a7e5b267beaca835860dca473d · cost: unavailable · time: unavailable
