# Issue #365 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/365 |
| Branch | `fix/365-replace-gnu-only-date-u` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Branch `fix/365-replace-gnu-only-date-u` cut off `main` at `193c57a9b96ec44790e202cda76213f83556b5cb`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-12 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/365 — Replace GNU-only date -u -d, sed ...//I, and sed -i/sha256sum in core scripts and tools/release.sh for macOS portability |
| State | open · labels `bug`, `priority: high` |
| Branch | `fix/365-replace-gnu-only-date-u` off `main` at `193c57a` |
| Board | Ready → In progress |

**Problem.** Core scripts and release tooling use GNU-only flags that fail or misbehave on stock macOS: `date -u -d` in `scripts/inflight.sh` (so every `touched:` line is silently omitted) and `scripts/intake.sh` (lease expiry, cooldown, stale-lease takeover); `sed -E '...//I'` in `scripts/qc-verdict.sh` and `scripts/dossier-check.sh` (abort under `set -euo pipefail`); `sed -i -E` and `sha256sum` with no `shasum -a 256` fallback in `tools/release.sh`. The fix uses portable `jq` time handling as in `lib/clock.jq`, portable case-insensitive matching, temp-file-and-move edits, and a `shasum` fallback; the covered tests are checked for the same GNU-only dependencies.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `scripts/inflight.sh` and `scripts/intake.sh` contain no `date -d` / `date -u -d` calls, and valid/invalid date handling, `days_since`, lease expiry, and stale-lease takeover behave identically without GNU `date`.
- [ ] `scripts/qc-verdict.sh` and `scripts/dossier-check.sh` contain no `sed ...//I` flags and pass all existing case-sensitivity verdict cases.
- [ ] `tools/release.sh` contains no `sed -i` calls and works when only `shasum` (not `sha256sum`) is on `PATH`.
- [ ] `bash tests/run.sh` passes and `shellcheck` is clean.

**Out of scope.** Replacing `timeout` with `gtimeout` (#355 and the separate repo-wide `gtimeout` issue); adding a macOS CI runner; replacing `sed -i` in `tests/fixtures/agy/capture.sh` or unrelated test files unless needed for the covered suites.

**Open at intake.** None.

## Log

- 2026-12-12 — initialized: branch fix/365-replace-gnu-only-date-u off main at 193c57a9b96ec44790e202cda76213f83556b5cb · codeo 1.1.1 · 0m · sonnet-5-5 23k in + 245k cached / 2k out ·  · time: model 0m12s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m20s · on linux-x86_64
