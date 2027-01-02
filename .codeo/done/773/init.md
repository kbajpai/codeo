# Issue #773 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/773 |
| Branch | `fix/773-fix-tests-update-live-restore` |
| Owner | kbajpai |
| Updated | 2027-01-02 |

## Where this stands

Initialized branch `fix/773-fix-tests-update-live-restore` off `origin/main` at `095a926e388c7bdd87d1551c7aaf403c152b6b83`, claimed `#773`, and handed off to `/codeo:plan`.

## Questions

None.

## Notes

- 2027-01-02 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/773 — fix(tests): the update-live restore updates a busy worker, and other leftovers from #759 |
| State | open · labels `bug`, `priority: low` |
| Branch | `fix/773-fix-tests-update-live-restore` off `main` at `095a926e388c7bdd87d1551c7aaf403c152b6b83` |
| Board | Ready → In progress |

**Problem.** `tests/update-live.sh` (the live pool update script) has leftovers from #759 QC: most importantly, a worker still busy or unprobeable after `settle` is still sent `codeo update` during restore (F16), plus F13 (failed host plugin update on restore still reported `restored`), F15 (`restore_command` omits `XDG_DATA_HOME` and `CODEO_HOME` when `CODEO_SERVE_HOME`/`--pool` is set), F17 (`restored` phase label printed before FAIL), F18 (`run` re-enables `set -e` inside restore), F19 (interrupt after plain update skips `not restored` for unsettled worker), F20 (`drain_limit` 300 s check only after full pass + SIGTERM header note), F21 (first-signal tests only signal script pid + probe test fails without `pgrep`), F22 (`--out` starting with `-` parsed by `tee` as option), F23 (stale `pool_live` comment in `tests/update-live.test.sh`), and F24 (unreachable step back treated as possibly running).

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With one worker still busy after the wait, that worker gets no `codeo update`, the other workers are restored, and the log names it with a restore command.
- [ ] A failed host plugin update on a worker is not reported as `restored` (F13).
- [ ] F15 and F17 to F24 are each fixed, or documented in the script's header with the reason.
- [ ] The cases above that change behaviour have tests in `tests/update-live.test.sh`.

**Out of scope.** The wording of #759's plan (F12); new live runs on the pool; changes to `codeo update` itself.

**Open at intake.** None.

## Log

- 2027-01-02 — initialized: branch fix/773-fix-tests-update-live-restore off main at 095a926e388c7bdd87d1551c7aaf403c152b6b83 · cost: codeo 1.15.0 · 121m · gemini-4-neon-high 1.3M in + 21.9M cached / 57k out · gemini-helium-tiered-xhigh 83k in + 753k cached / 18k out · time: model 10m43s · tools 4m18s · network 3m24s · engineer 65m14s · idle 37m32s · wall 121m11s · on unrecorded
