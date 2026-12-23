# Issue #572 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/572 |
| Branch | `feat/572-mac-check-runs-no-codeo` |
| Owner | kbajpai |
| Updated | 2026-12-23 |

## Where this stands

Branch `feat/572-mac-check-runs-no-codeo` cut off `main` at `0bf4a838560d291c63e1e223b77d25bbaa42e555`. Nothing is open; next is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-23 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/572 — mac-check runs no codeo-command test suites |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/572-mac-check-runs-no-codeo` off `main` at `0bf4a838560d291c63e1e223b77d25bbaa42e555` |
| Board | Ready → In progress |

**Problem.** `tests/mac-check.sh` runs none of the host `codeo` command's test suites
(`tests/codeo-command*.test.sh`), so a change to `.devcontainer/codeo` gets no coverage from the
Mac gate, where BSD tool differences show. `.devcontainer/codeo` needs bash 4.3 or later, so the
suites belong under the Homebrew bash that `mac-check.sh` already runs `tests/run.sh` with. A case
that cannot run on a Mac is skipped with its reason written down, never dropped silently.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `bash tests/mac-check.sh` on a Mac runs every `tests/codeo-command*.test.sh` suite and passes.
- [ ] `.devcontainer/codeo` is not added to the `/bin/bash -n` loop.

**Out of scope.** A `/bin/bash -n` (3.2) check of `.devcontainer/codeo`.

**Open at intake.** Nothing: the engineer's triage answers (2026-12-23) settle the scope.

## Log

- 2026-12-23 — initialized: branch feat/572-mac-check-runs-no-codeo off main at 0bf4a838560d291c63e1e223b77d25bbaa42e555 · cost: codeo 1.7.0 · 1m · sonnet-5-6 56k in + 339k cached / 4k out · time: model 0m23s · tools 0m00s · network 0m11s · engineer 0m00s · idle 0m00s · wall 0m34s · on linux-x86_64
