# Issue #307 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/307 |
| Branch | `fix/307-make-tests-init-test-sh` |
| Owner | kbajpai |
| Updated | 2026-12-07 |

## Where this stands

Initialized: branch `fix/307-make-tests-init-test-sh` off `main` at `ecbe9ce`, claimed by kbajpai. Next: `/codeo:plan`, run in the issue's container. #293 holds the `skill:doctor` lease; this issue changes a test only, so it should not need it.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/307 — Make `tests/init.test.sh` pass regardless of host state: the doctor `image` row |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/307-make-tests-init-test-sh` off `main` at `ecbe9ce` |
| Board | Ready → In progress |

**Problem.** The case "doctor's fail lines are not just the ruleset rows, plugin-pin and plugin-allow" in `tests/init.test.sh` (line 79) requires exactly 8 `fail` lines, all `plugin-pin`, `plugin-allow` or a `ruleset*` row. On a host whose image was built from a different Dockerfile than the clone's, doctor also prints a failing `image` row, so the case fails; it fails at the base commit too, with or without a real `sbx`. The test's result depends on how the machine's image was built, which it does not set up, so QC passes could not show the suite green. The fix is the test's expectation, not doctor's checks.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `bash tests/init.test.sh` passes in the dev container on `main` with no `codeo home --rebuild`.
- [ ] `bash tests/init.test.sh` passes on a host whose image was built from the current Dockerfile.
- [ ] A fail line outside the intended set still fails the case.
- [ ] `bash tests/run.sh` ends `all cases passed` in the dev container, or any remaining failure is listed in the issue.

**Out of scope.**
- Changing what doctor's `image` row checks or reports (#293 covers doctor and ruleset findings).
- Rebuilding anyone's image.

**Open at intake.** None recorded in the issue.

## Log

- 2026-12-07 — initialized: branch fix/307-make-tests-init-test-sh off main at ecbe9ce · cost: codeo 1.1.0 · 2m · sonnet-5-5 19k in + 1.1M cached / 4k out
