# Issue #579 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/579 |
| Branch | _none — intake only_ |
| Owner | kbajpai |
| Updated | 2026-12-23 |

## Where this stands

Filed as #579 (`https://github.com/kbajpai/codeo/issues/579`) with labels `bug`, `priority: medium`, and placed in `Backlog` on `#3 Codeo`.

**Restated problem.** Three follow-up defects remain from `#566` (`codeo/gate` commit status and `codeo-gate` ruleset): (1) a signal arriving while `merge_pr()` lands a merge causes `gate_cleanup()` to overwrite `codeo/gate` with `error` (`"run stopped before the merge; not merged"`) on an already-merged commit; (2) `tools/rulesets.sh check`'s `covers()` helper ignores extra live keys/elements, so a hand-edited `codeo-gate` ruleset pinning a non-null `integration_id` or requiring another context still passes `check`; and (3) a token lacking commit-status write permission only warns on the initial `pending` write, wasting a full 10–15 minute Linux + Mac test cycle before failing closed with exit 4 at `success`.

**Verified:**
- `scripts/gate.sh:333-336` (`gate_cleanup`) posts `error` whenever `gate_status_last == success && rc != 0` without checking whether the PR is already `MERGED`; `gate_status_sha` is only cleared after `merge_pr` returns (`scripts/gate.sh:1218-1230`).
- `tools/rulesets.sh:98-107` (`covers` / `rules_ok`) checks subset coverage only, so extra keys (`integration_id`) or extra elements in `required_status_checks` pass `do_check()`.
- `scripts/gate.sh:1171-1172` calls `gate_status_warn pending "validating"`, while `scripts/gate.sh:1218-1221` fails closed only at `gate_status success`.
- Searched open issues (`codeo/gate`, `rulesets.sh`): no duplicate (`#578` covers live progress and phase descriptions, not these three defects).

## Questions

None — scope settled by `#566` QC findings F1–F3 and triage run 3 (`Q1`, `Q2`, `Q5`). Design choices on HTTP error-class filtering and `main-checks` scope are recorded under `### Open Questions` for `/codeo:plan`.

## Notes

- Engine cue: none typed; `CODEO_REVIEW_DEFAULT` unset → no agy review.
- Board: `board.sh: #579 (not on the board) → Backlog on #3 Codeo`.

## Outcome

Filed as #579 (`https://github.com/kbajpai/codeo/issues/579`) with labels `bug` and `priority: medium`; approved as drafted on 2026-12-23.

## Log

- 2026-12-23 — drafted from triage run 3 (Q1, Q2, Q5), at the review gate
- 2026-12-23 — approved and filed as #579; board: Backlog on #3 Codeo
