# Issue #571 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/571 |
| Branch | `fix/571-timing-sensitive-codeo-go-tests` |
| Owner | kbajpai |
| Updated | 2026-12-23 |

## Where this stands

Branch `fix/571-timing-sensitive-codeo-go-tests` cut from `main` at `0bf4a838560d291c63e1e223b77d25bbaa42e555`. Next: `/codeo:plan`, in the issue's container.

## Questions

None.

## Notes

- 2026-12-23 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/571 — Timing-sensitive codeo go tests fail on a loaded machine |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/571-timing-sensitive-codeo-go-tests` off `main` at `0bf4a838560d291c63e1e223b77d25bbaa42e555` |
| Board | Ready → In progress |

**Problem.** Several `codeo go` tests in `tests/codeo-command-go-done-serve.test.sh` failed on a
loaded machine and passed on rerun. Two more are timing-dependent by construction, found in review
and not seen to fail. The local gate runs this suite, so a flake blocks a merge or teaches people to
rerun until green. The named tests are `t_go_and_done_emit_plain_progress_without_ansi_on_pipe`,
`t_go_term_stops_spinner_and_removes_label_file`, `t_go_creates_a_missing_home`,
`t_go_tty_quiet_spinner_shows_live_activity` and `t_go_quiet_prompt_is_not_held_back`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Each of the five tests passes 20 consecutive runs while the machine is under load (for example a second `bash tests/run.sh`).
- [ ] No assertion depends on an event landing inside a fixed short window.

**Out of scope.** The issue names no exclusions. Its requirements say the tests keep testing the same
behaviour, and none is deleted or skipped.

**Open at intake.** None.

## Log

- 2026-12-23 — initialized: branch fix/571-timing-sensitive-codeo-go-tests off main at 0bf4a838560d291c63e1e223b77d25bbaa42e555 · cost: codeo 1.7.0 · 0m · sonnet-5-6 58k in + 413k cached / 3k out · time: model 0m19s · tools 0m02s · network 0m10s · engineer 0m00s · idle 0m00s · wall 0m31s · on linux-x86_64
