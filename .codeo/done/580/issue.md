# Issue #580 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/580 |
| Branch | _none — intake only_ |
| Owner | kbajpai |
| Updated | 2026-12-23 |

## Where this stands

Filed as #580 (`https://github.com/kbajpai/codeo/issues/580`) with labels `bug`, `priority: medium`, and placed in `Backlog` on `#3 Codeo`.

**Restated problem.** Two follow-up gaps remain from `#572` (`tests/mac-check.sh` running the `codeo-command` test suites): (1) `tests/gnu-free.test.sh` misses `script -q -c`, `script --command`, `stat --format`, and `stat --printf` (and skips the entire `bsd_re` check on any line holding `stat -f`), and hard-codes the seven `codeo-command*` suites while `tests/mac-check.sh` matches `^codeo-command` dynamically; and (2) `tests/mac-check.sh` exits 1 when `flock` is absent while `scripts/gate-mac.sh` only checks `bash 4.3+` and `git` for exit 3 (infrastructure), so a gate Mac missing `flock` fails and unqueues the PR instead of exiting 4 (`EX_INFRA`).

**Verified:**
- `tests/gnu-free.test.sh:34-37,89`: `macos_tests` hard-codes the 7 `codeo-command*` names; `bsd_re` omits `script -q -c`, `script --command`, `stat --format`, `stat --printf`; line 89 gates all of `bsd_re` on `$line != *'stat -f'*`.
- `tests/mac-check.sh:15-18,34`: exits 1 when `flock` is missing; selects `^codeo-command`.
- `scripts/gate-mac.sh:29-37,91`: checks `bash 4.3+` and `git` (exit 3 = infrastructure), and maps exit 3 from `tests/mac-check.sh` to 1.
- Searched issues (`gnu-free`, `flock`): no open duplicate.

## Questions

None — scope settled by `#572` QC findings F2, F8, F9 and triage run 3 (`Q3`, `Q4`). Implementation choices (dynamic discovery vs coverage guard, unconditional vs conditional `flock` check in `gate-mac.sh`) are recorded under `### Open Questions` for `/codeo:plan`.

## Notes

- Engine cue: none typed; `CODEO_REVIEW_DEFAULT` unset → no agy review.
- Board: `board.sh: #580 (not on the board) → Backlog on #3 Codeo`.

## Outcome

Filed as #580 (`https://github.com/kbajpai/codeo/issues/580`) with labels `bug` and `priority: medium`; approved as drafted on 2026-12-23.

## Log

- 2026-12-23 — drafted from triage run 3 (Q3, Q4), at the review gate
- 2026-12-23 — approved and filed as #580; board: Backlog on #3 Codeo
