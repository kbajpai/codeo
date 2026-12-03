# Issue #272 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/272 |
| Branch | `feat/272-check-tools-project-declares-present` |
| Updated | 2026-12-03 |

## Where this stands

Round 1, complete. All six tasks of `docs/plans/2026-12-03-declared-tools-272.md` are built, each reviewed, and the whole suite passes. Nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

None.

## Outcome

**Built** (six commits after the plan's, `1997696`..`178668c`):

- Task 1 — `tools` and `tools.[]` in `lib/config-keys.tsv`, the key in `lib/env.sh`'s header; test `doctor_config_keys_accepts_tools`.
- Task 2 — `.devcontainer/scripts/devcontainer-start.sh`: one TODO per listed tool `command -v` cannot find, skipped in a sandbox; six cases in `tests/devcontainer.test.sh`.
- Task 3 — `scripts/doctor.sh`: the `tools` row (fail naming every missing tool, ok when all resolve, a fail for a value that is not a list of command names, no row on a host, in a sandbox, without a list or with an unusable config); nine cases in `tests/doctor.test.sh`.
- Task 4 — `.codeo/config.json` lists `shellcheck` and `python3`; `containers.sh --stamp` raised `devcontainer-start.sh` to revision 2 and rewrote its manifest line.
- Task 5 — documentation, below.
- Task 6 — the whole suite: `bash tests/run.sh` prints `all cases passed`.

**Documentation changed:** `docs/configuration.md` (the `tools` row and doctor's check list), `docs/troubleshooting.md` (the `tools` entry, 15 → 16 entries), `docs/container-templates.md` (the list is a second place to update), `.devcontainer/README.md` (the start script's TODO), `changelog.d/272.md`.

**Build result:** the `shell` suite's build command is `true`; it exits 0. Tests: the whole suite passes.

**Deviations from the plan:**

- `tests/readme.test.sh` was not in the plan's File Structure. It keeps hand-written lists of config keys and doctor checks and rejected the new key and entry; `tools` was added to both lists and "fifteen" became "sixteen" (commit `178668c`). Without it the plan's own Task 5 proof (`bash tests/run.sh readme`) cannot pass.
- No shared environment is configured, so nothing was leased or deployed.

**Observation (Task 4 step 3):** this container was built before `python3` was added to the Dockerfile, so `bash scripts/doctor.sh` here shows `fail tools: not installed in this container: python3; …` and `ok config-keys`, as the plan expected.

**Review.** Each task passed its own review; the whole-branch review found no Critical or Important issue and called the branch ready to merge. Parked Minor findings, left as they are (cosmetic): two whitespace nits in `tests/devcontainer.test.sh`; `doctor.sh` runs one `jq` filter twice; the `tools` entry in `docs/troubleshooting.md` sits after `containers`, not after `suites`; a doubled "and" in `docs/configuration.md`'s list of doctor checks.

**Rebase note:** #271, #201 and #262 touch the same files (answered *proceed and coordinate*). Whichever merges second rebases, re-runs `bash scripts/containers.sh --stamp`, and corrects the doctor entry count in `docs/troubleshooting.md`.

## Log

- 2026-12-03 — implemented: docs/plans/2026-12-03-declared-tools-272.md, six tasks, whole suite green · cost: codeo 1.0.14 · 24m · sonnet-5-5 467k in + 11.6M cached / 60k out
