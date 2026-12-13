# Issue #372 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/372 |
| Branch | `fix/372-review-sh-tell-agy-staged` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Branch `fix/372-review-sh-tell-agy-staged` cut off `main` at `56e65be26ae9b3493419c6466d3bc9bc7bec2b9b`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-13 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/372 — review.sh: tell agy the staged file paths and forbid shell commands, so review points stop failing with exit 14 |
| State | open · labels `bug`, `priority: high`, `agy` |
| Branch | `fix/372-review-sh-tell-agy-staged` off `main` at `56e65be` |
| Board | Ready → In progress |

**Problem.** `scripts/review.sh run` fails with exit 14 (unusable output) across review points. agy's model has `read_file` (no directories) and `run_command` but no listing tool; review.sh passes a static prompt that mentions `input/` without naming the files in it, so agy's first call is `ls` via `run_command`. Headless `--mode plan` auto-denies that permission and the turn ends with an empty response. Naming the exact relative paths and forbidding shell commands succeeds cleanly (verified locally); the wiki prompt already carries the rule, the six review prompts do not.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Every prompt under `lib/review/prompt-*.txt` instructs `agy` to use its file-reading tool and not run shell commands.
- [ ] `scripts/review.sh run` supplies `agy` with the exact relative paths of all staged files in `input/` (and the file paths under `repo/` and `repos/<name>/` when exported) without leaking host or repository absolute paths.
- [ ] Unit tests in `tests/review.test.sh` (using the stub) verify that `agy` receives the staged relative file listing for `input/`, `repoContext`, and `map` (including `mapRepos`), and that stripped/refused files do not appear in the listing.
- [ ] A real signed-in `agy` run through `scripts/review.sh run plan` (and at least one `repoContext`/`map` run) succeeds with exit `0`, valid `structured_output`, and no `denied_actions`.

**Out of scope.**
- Changing `agy`'s failure classification or logging unusable answers on exit 14 (tracked in #373).
- Changing `--mode plan`, adding `--dangerously-skip-permissions`, or allowing shell commands in `agy` reviews.

**Open at intake.** None. Requirements also say: the exported repository listing must scale to large repositories without hitting `ARG_MAX`, and existing input guards, scratch isolation, manifest output and dossier stripping must stay intact.

## Log

- 2026-12-13 — initialized: branch fix/372-review-sh-tell-agy-staged off main at 56e65be26ae9b3493419c6466d3bc9bc7bec2b9b · cost: codeo 1.1.1 · 0m · sonnet-5-5 23k in + 209k cached / 2k out · time: model 0m13s · tools 0m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m18s · on linux-x86_64
