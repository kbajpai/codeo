# Issue #635 — init

| | |
|---|---|
| Issue | [#635](https://github.com/kbajpai/codeo/issues/635) — `codeo gate status` shows `PR #-` for a `gate next` or `watch` run |
| Step | init |
| Branch | `fix/635-codeo-gate-status-shows-pr` |
| Owner | `kbajpai` |
| Base | `main` at `d3ae541f47f47d43abcd70adfcf5de4c2513a3f4` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/635-codeo-gate-status-shows-pr` off `main` at `d3ae541f47f47d43abcd70adfcf5de4c2513a3f4`.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** `codeo gate status` shows `PR #-` for a run started by `codeo gate next` (or `watch`), in place of the PR number being validated:  ``` codeo gate: lock: busy: PR #-, phase: tests (164/165) + mac (27/27), pid 2036754, since 2026-12-25T22:04:55Z
- **Acceptance Criteria:**
  - [ ] While `gate next` validates PR N, `gate status` shows `PR #N` in every phase.
  - [ ] A second gate command refused during that run reports `busy: PR #N`.
  - [ ] A test covers the status of a `next` run after at least one phase update.
- **Out of Scope:** - The hung `tests/script-progress.test.sh` run in which this was noticed.
- **Unresolved Questions:** None.
- **Branch:** `fix/635-codeo-gate-status-shows-pr` off `origin/main` (`d3ae541f47f47d43abcd70adfcf5de4c2513a3f4`).
- **Adopted Intake Dossier:** `.codeo/635/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch fix/635-codeo-gate-status-shows-pr off main at d3ae541f47f47d43abcd70adfcf5de4c2513a3f4 · cost: unavailable · time: unavailable
