# Issue #334 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/334 |
| Branch | `fix/334-tests-serve-live-sh-readme` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Branch `fix/334-tests-serve-live-sh-readme` cut off `main` at `193c57a9b96ec44790e202cda76213f83556b5cb`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-12 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/334 — tests/serve-live.sh and the README expect the pre-pool ping and second-start output |
| State | open · labels `bug`, `priority: low` |
| Branch | `fix/334-tests-serve-live-sh-readme` off `main` at `193c57a` |
| Board | Ready → In progress |

**Problem.** `bash tests/serve-live.sh` fails two checks on every host that has run it, though the behaviour is correct. Since the host pool (#268) every `ping` answer is prefixed with the host's name (`local: serve: ok`), and a second start of one issue is refused with `home-launch: refused: #<N> is already on <host> (<container> <state>)`. The script (line 363) and `.devcontainer/README.md` (line 404) still expect the earlier wording; README line 475 has the documented output.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `bash tests/serve-live.sh --issue <N> --branch <branch>` on a host with a pool reports no FAIL for these two checks.
- [ ] The README states one answer for a second start of an issue that already has a container.

**Out of scope.** Changing what the service answers.

**Open at intake.** None.

## Log

- 2026-12-12 — initialized: branch fix/334-tests-serve-live-sh-readme off main at 193c57a9b96ec44790e202cda76213f83556b5cb · codeo 1.1.1 · 0m · sonnet-5-5 59k in + 387k cached / 3k out ·  · time: model 0m21s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m27s · on linux-x86_64
