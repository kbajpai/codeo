# Issue #711 — init

| | |
|---|---|
| Issue | [#711](https://github.com/kbajpai/codeo/issues/711) — fix: tests fail on the Ubuntu 24.04 arm64 pool worker (clock token table, interrupted lease, file order) |
| Branch | `fix/711-fix-tests-fail-ubuntu-24` |
| Owner | kbajpai |
| Updated | 2026-12-29 |

## Where this stands

Branch `fix/711-fix-tests-fail-ubuntu-24` cut from `origin/main` at `263259a6`. `/codeo:plan` is next.

## Questions

None.

## Notes

- 2026-12-29 — approved in advance by the user's `/goal` request to pick up every open issue (except #339) in dependency order.
- Adopted intake dossier `.codeo/intake/711/issue.md` into `.codeo/711/issue.md`.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/711 — fix: tests fail on the Ubuntu 24.04 arm64 pool worker (clock token table, interrupted lease, file order) |
| State | open · labels `bug`, `priority: high` |
| Branch | `fix/711-fix-tests-fail-ubuntu-24` off `main` at `263259a6` |
| Board | Ready → In progress |

**Problem.** `tests/run.sh` fails on `spark` (Ubuntu 24.04.5 aarch64, bash 5.2.21, jq 1.7, GNU coreutils 9.4, `en_US.utf8`): `clock` exits 5 with a jq 1.7 `array and string cannot be added` error, `intake-lease` (and `gnu-free-intake-lease`) leaves `.codeo/intake/leases/dev.md` after INT/TERM during `activate`, `wiki` and `agy-boundary` fail on locale-dependent `ls` sort order, and `gate-suites.test.sh` hung during a full gate run.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] On Ubuntu 24.04 aarch64, `clock.sh table` with `stepTokens` on exits 0 and prints the token table.
- [ ] There, interrupting an intake lease take with INT or TERM leaves no lease file.
- [ ] There, `clock`, `intake-lease`, `gnu-free-intake-lease`, `wiki` and `agy-boundary` pass.
- [ ] A gate run whose Linux suites run on `spark` passes `tests`, with every test file finishing.
- [ ] `tests/run.sh` still passes in the home container.

**Out of scope.** The container runner's failures (#708); changing which worker the pool picks; GNU tools with `LC_ALL=C` em-dash failures.

**Open at intake.** Which difference causes each failure, and why `gate-suites.test.sh` hung in the full run.

## Log

- 2026-12-29 — initialized: branch fix/711-fix-tests-fail-ubuntu-24 off main at 263259a6 · cost: unavailable · time: unavailable
