# Issue #351 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/351 |
| Branch | `fix/351-fix-leftovers-clock-time-buckets` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

All six plan tasks are done and reviewed. The next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-11 — `compare`'s "read the issue" hint is appended to every `github.sh` failure, not only a missing config, and its stderr temp file has no trap; worth a small follow-up issue.
- 2026-12-11 — `tests/run.sh` runs files in parallel and `home-launch` and `home-guard` flaked under load (each passes alone); the full run passes with `CODEO_TEST_JOBS=2`.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-11-clock-leftovers-351.md` |
| Tasks | 1-6 complete: classifier, `compare` message, snapshot wording, docs, changelog fragment, full run |
| Commits | `0728a57`, `33a35df`, `213ff74`, `1579ea5`, `b1f9a4d` |
| Documentation changed | `docs/clock.md`, `docs/benchmark-issue.md`, the table step of `skills/{init,plan,implement,qc,close}/SKILL.md`, `changelog.d/351.md` |
| Build | the `shell` suite's build command is `true`: exit 0 |
| Proof | `CODEO_TEST_JOBS=2 bash tests/run.sh`: all cases passed, exit 0 |

**Built.** A Bash call with any network segment (`git`, `gh`, `curl`, `wget`, `github.sh`) counts whole as network, and `mcp__*` and `WebFetch` calls count as network, each with a fixture and an `expected.tsv` row. `compare` without `--file` outside a configured project says why it cannot read the issue and names `.codeo/config.json` and `--file`. The five skills and `docs/clock.md` state one snapshot rule, guarded by `tests/clock-skills.test.sh`. The docs no longer say `compare` works from anywhere. The same-tag moved-machines gap, hostless runs and the chained over-count are written down under Limits.

**Deviations.** Task 2 changed an existing test: the old github-failure case required the old one-line message. Task 3's wording rule is asserted as "the old clause is absent from all five skills" rather than a cross-file comparison. Neither changes scope.

**Review.** Every task passed its task review. The whole-branch review was clean; the parked minors are non-blocking and listed under Notes.

## Log

- 2026-12-11 — implemented: 6 tasks, build ok · cost: codeo 1.1.1 · 0m · sonnet-5-5 21k in + 535k cached / 3k out · time: model 0m18s · tools 0m02s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m20s · on linux-x86_64
