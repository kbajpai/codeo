# Issue #271 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/271 |
| Branch | `feat/271-detect-when-dev-container-s` |
| Updated | 2026-12-03 |

## Where this stands

Round 1 is done: Tasks 1-7 of `docs/plans/2026-12-03-image-dockerfile-drift-271.md` are built, each reviewed, and the whole suite passes. Task 8 runs on the engineer's host and is not run here. Next: `/codeo:qc`.

## Questions

None.

## Notes

- No shared environment is configured: no lease was taken and nothing was deployed.
- Deferred minors from the task reviews, none blocking (the final review said none must be fixed before merge): no test for a failed final `docker build` (tmpdir cleanup and exit code); no trap removes the export tmpdir on Ctrl-C; `git ls-remote` can prompt for credentials on a private remote (`GIT_TERMINAL_PROMPT=0` would avoid it, and would need both launcher copies edited and `--stamp` re-run); the "the image check failed" TODO text is written twice in `devcontainer-start.sh`; two tests assert a little less than they could (`start_says_nothing_outside_cmd_mode`, the doctor mismatch and match cases); the `cannot verify, ` prefix repeats the wording of two `image-check.sh` texts in doctor's rows, as the plan's table prescribes.

## Outcome

**Built** (Tasks 1-7; commits `9d26cbd`..`7575981` and the fix commits, then `0bb641d`):
1. `.devcontainer/scripts/image-check.sh` and `tests/image-check.test.sh`: one line `<state>: <text>`, states `match`, `mismatch`, `unverifiable`, `other-route`, `no-dockerfile`. Fix round 1: the test no longer reads the real sandbox marker.
2. `codeo-container.sh` (both copies, stamp 4): hashes the Dockerfile with CRs removed, labels the image `codeo.dockerfile.sha256` and `codeo.ref`, prints `built from <commit>, Dockerfile <hash>`, fetches a remote context with Docker first and builds from the fetched copy, reads the labels back and passes them as `CODEO_IMAGE_DOCKERFILE_SHA256` and `CODEO_IMAGE_REF` at `docker run`.
3. `devcontainer-start.sh` (stamp 2): step 3a'' turns `mismatch` and `unverifiable` into TODOs and a failing check into one TODO.
4. `scripts/doctor.sh`: the `image` check, printed only inside a container and outside a sandbox.
5. `templates/containers.manifest` restamped (15 files).
6. Documentation: `.devcontainer/README.md` (`### What the image records`, with the sequence diagram), `docs/container-templates.md`, `docs/troubleshooting.md` (the `image` entry, 16 checks), `changelog.d/271.md`. Fix round 1: the sandbox gets no doctor row, and history wording was removed.
7. Whole suite: `bash tests/run.sh` exits 0.

**Build result:** the shell suite's `build` command is `true`; it exits 0.

**Not run here:** Task 8 (`Runs on: the engineer's host`): `codeo home --rebuild`, then `docker image inspect codeo-dev:codeo-home`, then `/codeo:doctor` before and after a Dockerfile edit. The stub `docker` in the tests cannot show that BuildKit's `-o type=local` export of a remote context works; that is the one open proof.

**Deviations from the plan:**
- `tests/containers.test.sh` (line 598: the manifest has 15 files, not 14) and `tests/readme.test.sh` (the doctor check list gains `image`; fifteen becomes sixteen) were edited. Both are forced by the new managed script and the new troubleshooting entry, and neither is in the plan's footprint. The engineer approved the second edit in the conversation (the permission system had denied the docs implementer the edit). #201 also edits `tests/containers.test.sh`, at other lines.
- Task 5 was run by the controller, not a subagent: it is one stamping command.
- The README's environment-variable table lists host inputs, so the two new variables are in a small table of their own inside the new subsection.

**Plan gap for /codeo:qc:** the footprint in `plan.md` lacks `tests/containers.test.sh` and `tests/readme.test.sh`.

## Log

- 2026-12-03 — built Tasks 1-7 of docs/plans/2026-12-03-image-dockerfile-drift-271.md (one fix round each on Tasks 1 and 6); final whole-branch review: ready to merge · cost: codeo 1.0.14 · 35m · sonnet-5-5 730k in + 18.9M cached / 132k out
