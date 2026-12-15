# Issue #439 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/439 |
| Branch | `fix/439-fix-image-verify-test-sh` |
| Owner | kbajpai |
| Updated | 2026-12-15 |

## Where this stands

Branch `fix/439-fix-image-verify-test-sh` cut off `main` at `e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-15 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/439 — Fix the image-verify.test.sh tac | awk SIGPIPE race that turns main red |
| State | open · labels `bug`, `priority: high` |
| Branch | `fix/439-fix-image-verify-test-sh` off `main` at `e10ce4b` |
| Board | Ready → In progress |

**Problem.** `tests/image-verify.test.sh` fails at random on `main`. `agy_comment` (line 82) is `head -n $((n - 1)) "$1" | tac | awk '/^#/ { print; next } { exit }'` under `set -euo pipefail`: `awk` exits at the first non-comment line while `tac` is still writing, `tac` gets SIGPIPE, and with `pipefail` the function and the case fail. CI run 49529090645 on `main` at `e10ce4b` failed `shard 4/6` and `tests` with `tac: failed to write to stdout: Broken pipe`; the same suite passed on the PR head and on the previous `main` commit, so it is a race, not a content failure.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `tests/image-verify.test.sh` passes 200 runs in a row under parallel load.
- [ ] `agy_comment` returns the same comment lines as before for the three Dockerfiles.
- [ ] A test or a scan fails if a `producer | awk … exit` pipe is added to a test file that runs under `pipefail`, or the issue records why that is not worth guarding.
- [ ] The CI run on `main` after the fix is green.

**Out of scope.** The `wiki-fingerprint` timing flake (#420). Changing what `image-verify.test.sh` checks.

**Open at intake.** None stated by the issue. Key requirements it names: `agy_comment` must not depend on a writer being closed early under `pipefail`, and the other `| awk … { exit }`, `| head -n1` and `| grep -q` pipes in `tests/` are to be checked for the same race and fixed or listed.

## Log

- 2026-12-15 — initialized: branch fix/439-fix-image-verify-test-sh off main at e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad · cost: codeo 1.1.1 · 1m · sonnet-5-5 25k in + 623k cached / 3k out · time:  · time: model 0m18s · tools 0m15s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m33s · on linux-x86_64
