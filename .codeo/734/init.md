# Issue #734 — init

| | |
|---|---|
| Issue | [#734](https://github.com/kbajpai/codeo/issues/734) |
| Branch | `fix/734-fix-doctor-plugin-allow-lookup` |
| Owner | `kbajpai` |
| Base | `main` at `8443b60dcc5d6e584153c216af8453a624e1eb38` |
| Updated | 2026-12-30 |

## Where this stands

Branch `fix/734-fix-doctor-plugin-allow-lookup` cut off `main` at `8443b60dcc5d6e584153c216af8453a624e1eb38`. Next: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-12-30 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/734 — fix(doctor): the plugin-allow lookup ignores core.sshCommand |
| State | open · labels `bug`, `priority: low` |
| Branch | `fix/734-fix-doctor-plugin-allow-lookup` off `main` at `8443b60dcc5d6e584153c216af8453a624e1eb38` |
| Board | Ready → In progress |

**Problem.** For the `plugin-allow` check, `/codeo:doctor` asks `origin` for its default branch when `origin/HEAD` is unset.
With neither `GIT_SSH` nor `GIT_SSH_COMMAND` set, it sets `GIT_SSH_COMMAND` to a plain `ssh` with batch mode and a connect timeout.
That overrides `git config core.sshCommand` (another key, a wrapper), so `plugin-allow` can show ⚠️ although `git fetch` works.
The lookup should use the configured command and stay bounded and non-interactive, as #725 made it.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With `core.sshCommand` set and neither variable set, `doctor.sh` runs the configured command for the lookup. A test covers this and fails on today's script.
- [ ] With an SSH command that reads from the terminal, `doctor.sh` still finishes within its limit and reports the lookup as not verified.
- [ ] The existing test suites pass.

**Out of scope.** The other timeout handling added by #725.

**Open at intake.** None.

## Log

- 2026-12-30 — initialized: branch fix/734-fix-doctor-plugin-allow-lookup off main at 8443b60dcc5d6e584153c216af8453a624e1eb38 · cost: codeo 1.14.0 · 1m · sonnet-5-6 86k in + 937k cached / 7k out · time: model 0m47s · tools 0m00s · network 0m06s · engineer 0m00s · idle 0m00s · wall 0m53s · on unrecorded
