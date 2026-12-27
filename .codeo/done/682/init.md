# Issue #682 — init

| | |
|---|---|
| Issue | [#682](https://github.com/kbajpai/codeo/issues/682) — gate: close the gaps in the solo admin-bypass check |
| Step | init |
| Branch | `fix/682-gate-close-gaps-solo-admin` |
| Owner | `kbajpai` |
| Base | `main` at `31af8bd5fc85af233ca1cdbfbb842913b707f4d1` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/682-gate-close-gaps-solo-admin` off `main` at `31af8bd5fc85af233ca1cdbfbb842913b707f4d1`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** QC of #677 found cases where the bypass check added in #679 lets a merge through unvalidated, or refuses a pull request it should accept. The first was reproduced with a stubbed `gh`, as were the next two. None has been seen on a live merge.  - The base and head are re-read before the bypass check, not after. A commit that lands on the base while the check runs is merged over unvalidated. A head that moves in that window gives exit 2 and `error`, where other moved heads give exit 3 and `pending`. - Every run of a required check's name must be `success`, so an older `cancelled` or `failure` run beside a newer `success`, or a lone `skipped`, refuses.
- **Acceptance Criteria:**
  - [ ] A commit landing on the base during the bypass check is not merged over, and a moved head gives exit 3.
  - [ ] A superseded failed run beside a newer success does not refuse; `skipped` and `neutral` behave as `docs/gate.md` states.
  - [ ] Classic protection with administrators included and a required review is refused before any suite.
  - [ ] An unreadable GitHub answer exits 4 and leaves the queue label.
  - [ ] Tests cover these cases.
- **Out of Scope:** - The temporary directory, release status and test-coverage leftovers, dismissed in triage.
- **Unresolved Questions:** None.
- **Branch:** `fix/682-gate-close-gaps-solo-admin` off `origin/main` (`31af8bd5fc85af233ca1cdbfbb842913b707f4d1`).
- **Adopted Intake Dossier:** `.codeo/682/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch fix/682-gate-close-gaps-solo-admin off main at 31af8bd5fc85af233ca1cdbfbb842913b707f4d1 · cost: unavailable · time: unavailable
