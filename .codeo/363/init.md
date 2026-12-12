# Issue #363 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/363 |
| Branch | `fix/363-make-no-jq-cases-tests` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Branch `fix/363-make-no-jq-cases-tests` cut off `main` at `89255cffc2f576b1c8c3e74e27a744cb51c6a635`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-12 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/363 — Make the no-jq cases in tests/home-guard.test.sh deterministic: the hook exits without reading stdin and pipefail reports 141 |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/363-make-no-jq-cases-tests` off `main` at `89255cf` |
| Board | Ready → In progress |

**Problem.** The no-jq cases in `tests/home-guard.test.sh` (lines 418-448) fail intermittently under load. With no `jq`, `hooks/home-guard.sh` says it is not checking and exits 0 without reading stdin, while the test feeds it with `file_json … | ( … "$BASH" "$hook")` under `set -euo pipefail`. When the producer writes to the already-closed pipe it dies of SIGPIPE and `pipefail` reports 141 for a hook that behaved correctly. Seen in #338's QC (2 of 5 full runs; 7 of 96 traced runs, 8 at a time on 2 CPUs) and #336's QC (F7); it did not reproduce in the intake session. `bash tests/run.sh` is the gate `/codeo:qc` and `/codeo:close` rely on, so a flake here sends correct changes back.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `tests/home-guard.test.sh` passes in a repeat of at least 100 runs, 8 at a time and pinned to 2 CPUs, with no 141 and no `no jq status` failure.
- [ ] The no-jq cases still fail when the hook returns the wrong status, the wrong message or any output where silence is expected.
- [ ] `bash tests/run.sh` passes and `shellcheck` is clean.

**Out of scope.** Other tests that pipe into a hook that may exit early (none is known to fail; list any found as follow-ups). Changing `hooks/home-guard.sh`. The sleep-ledger and decoy-cleanup leftovers of #338.

**Open at intake.** Two questions the issue left for the engineer: (1) should the hook read its stdin before exiting without `jq`, so any caller that pipes into it is safe — a change to the hook's behaviour, so it needs the engineer's say; if the fix shows it should, raise it as an open question, do not change the hook here. (2) The flake did not reproduce at intake; the 100-run repeat in the first criterion is the check and needs a machine loaded as heavily as #338's QC. Reference: `tests/home-guard.test.sh` (`home_guard_says_it_is_not_checking_without_jq`, `home_guard_is_silent_without_jq_in_a_project_with_no_role_sh`, `home_guard_without_jq_judges_the_working_directory`), `hooks/home-guard.sh` (no-jq path, around lines 257-263), `.codeo/done/338/qc.md` F2, `.codeo/done/336/qc.md` F7, #338, #336, #220.

## Log

- 2026-12-12 — initialized: branch fix/363-make-no-jq-cases-tests off main at 89255cffc2f576b1c8c3e74e27a744cb51c6a635 · cost: codeo 1.1.1 · 0m · sonnet-5-5 29k in + 627k cached / 2k out · time: model 0m19s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m25s · on linux-x86_64
