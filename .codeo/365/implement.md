# Issue #365 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/365 |
| Branch | `fix/365-replace-gnu-only-date-u` |
| Updated | 2026-12-12 |

## Where this stands

Round 1 finished. Plan tasks 1-8 are built, reviewed and committed; Task 9 is the engineer's run on a Mac and cannot run here. The `shell` suite's build (`true`) passes and the whole `bash tests/run.sh` exits 0 on the final tree. Next: `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-12 — approved in advance by the command that started this run

## Outcome

**Plan:** `docs/plans/2026-12-12-gnu-free-core-scripts-365.md`, tasks 1-8 done, Task 9 pending the engineer. `/codeo:implement` started from `origin/main` with nothing to merge and no overlap raised.

**Built (17 commits on top of `193c57a`, last `304afff`).**
- `lib/time.sh` (new): `time_epoch_of_iso`, `time_epoch_of_date` (refuses `2026-02-30` by round trip), `time_iso_of_epoch`, `time_valid_date`, all through `jq`.
- `scripts/inflight.sh`: `valid_date` and `days_since` use it; the verdict-label `sed` has no `I` flag.
- `scripts/intake.sh`: the seven `date -d` call sites use it; `jq` is now a requirement of the script.
- `scripts/qc-verdict.sh`, `scripts/dossier-check.sh`: the `//I` flag is replaced by explicit `[Vv]` classes (byte-identical expression in all three scripts).
- `tools/release.sh`: version edits are temp-file-and-`mv`; one helper picks `sha256sum` or `shasum -a 256`; `SHA256SUMS` is written and checked by comparing hashes in bash (no `-c`); the publish tool check accepts either hasher.
- Tests: `tests/portable-helpers.sh` (new helpers and `make_bsd_stubs`), `tests/portable-time.test.sh`, `tests/gnu-free.test.sh` (a scan for the GNU forms plus the five covered test files run under a `date` and `sed` that refuse the GNU flags and with `sha256sum` hidden), `tests/mac-check.sh`; the GNU-only calls in `tests/intake-lease.test.sh`, `tests/release.test.sh` and `tests/dossier-check.test.sh` are converted; new failing-first cases in `inflight`, `intake-lease`, `qc-verdict`, `dossier-check` and `release`.
- `changelog.d/365.md`.

**Documentation pages changed:** none, as the plan states (the README already requires bash 4.3 and `jq`).

**Build result:** the `shell` suite's build command is `true`; it exits 0. `bash tests/run.sh` exits 0 (`all cases passed`) on the final tree.

**Deviations from the plan, and why.**
- The plan's epoch for 2026-12-12 (`1796947200`) was a typo; the tests use `1797033600`.
- Shellcheck: the five scripts already carry findings at base, so "clean" was applied as "no new findings versus base" (SC1091 on sourced libraries excepted). Counts are unchanged for every edited file. The issue's fourth criterion read strictly is not met, and `/codeo:qc` should know.
- The stub builder lives in `tests/portable-helpers.sh` (`make_bsd_stubs`, `bsd_path`, `_real_tool`) rather than inside `tests/gnu-free.test.sh`, so every task's cases share it. The guard exempts a line only when it carries the marker `gnu-free: ok`; the marker is on exactly four lines, all in `tools/release.sh`.
- The existing `pipefail-safe` and `system-path` tests flagged two lines in the new files; both were fixed in Task 7's fix round.
- `tests/mac-check.sh` is run as `bash tests/mac-check.sh`, so it is mode 644 like `tests/portable-helpers.sh`.

**Review rounds.** Task 1, 6 and 7 each took one fix round; the others were clean first time. The final whole-branch review found nothing Critical or Important.

**Not proved here.** No real BSD `date`, `sed` or `shasum` ran: the container proves the GNU flags are gone and the replacements work under stubs. Task 9 (`bash tests/mac-check.sh` on the engineer's Mac: zsh, bash 5, `jq`) is the only BSD evidence and is still to be run; `/codeo:qc` records that if it is not.

**Deferred minors.** `time_iso_of_epoch` refuses pre-1970 dates (GNU `date -d` accepted them; unreachable at every call site); `tools/release.sh` `check_sums` would say "does not match" instead of naming a missing hash tool if it ever gained a caller other than `cmd_publish`; the `date` stub and scan miss some exotic spellings; the 1-year test offset is 365 days; a few info-level shellcheck notes in the new test lines.

**Not filed yet.** `tools/pins.sh` requires `sha256sum` with no `shasum` fallback (`tools/pins.sh:162`, `:235`); to be filed through `/codeo:issue`. `.codeo/365/init.md`'s log line has no ` · cost: ` and trips `dossier-check.sh` (`[log-cost]`); it is `/codeo:init`'s file and was not touched.

## Log

- 2026-12-12 — implemented: plan tasks 1-8 (Task 9 pending the engineer's Mac run) · cost: codeo 1.1.1 · 136m · sonnet-5-5 1.2M in + 35.5M cached / 163k out · time: model 108m23s · tools 0m36s · network 0m00s · engineer 27m28s · idle 0m00s · wall 136m27s · on linux-x86_64
