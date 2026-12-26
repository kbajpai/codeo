# Issue #627 — init

| | |
|---|---|
| Issue | [#627](https://github.com/kbajpai/codeo/issues/627) — Three tests fail when suite runs overlap or the machine is loaded |
| Step | init |
| Branch | `fix/627-three-tests-fail-when-suite` |
| Owner | `kbajpai` |
| Base | `main` at `d3ae541f47f47d43abcd70adfcf5de4c2513a3f4` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/627-three-tests-fail-when-suite` off `main` at `d3ae541f47f47d43abcd70adfcf5de4c2513a3f4`.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** - `tests/gate.test.sh` `t_term_kills_the_gates_grandchildren` matches `pgrep -f 'sleep 61.457'`, which also matches the same process from another run. - `tests/agy-boundary-real.test.sh` failed when two full suite runs overlapped on one machine. The suspected cause, one run's `reap` removing the other's test user, has not been traced. - `tests/cmd-mode.test.sh` `build_adds_the_devcontainer_metadata_label` failed twice in full runs and passed alone. Cause unknown.
- **Acceptance Criteria:**
  - [ ] Each test passes 20 consecutive runs with a second full suite run looping beside it.
  - [ ] No test matches a process belonging to another run.
- **Out of Scope:** - The concurrent-DB cleanup in `lib/agy-boundary.sh` covered by #617.
- **Unresolved Questions:** None.
- **Branch:** `fix/627-three-tests-fail-when-suite` off `origin/main` (`d3ae541f47f47d43abcd70adfcf5de4c2513a3f4`).
- **Adopted Intake Dossier:** `.codeo/627/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch fix/627-three-tests-fail-when-suite off main at d3ae541f47f47d43abcd70adfcf5de4c2513a3f4 · cost: unavailable · time: unavailable
