# Issue #307 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/307 |
| Branch | `fix/307-make-tests-init-test-sh` |
| Updated | 2026-12-07 |

## Where this stands

Tasks 1 and 2 are built and committed. Task 3 (list the remaining failure in #307) is not done: the `manpage.test.sh` issue it names is not filed yet (`/codeo:issue` runs only in a home checkout), and the comment on #307 needs the engineer's yes. Ready for `/codeo:qc`.

## Questions

None.

## Notes

## Outcome

Plan: `docs/plans/2026-12-07-init-test-host-state-307.md` (committed `88b9be7`). Base already contained `origin/main`; `overlap.sh` printed nothing.

**Built.**
- Task 1 (`579b43e`): `tests/init.test.sh` exports `CODEO_DOCKERENV`, `CODEO_CONTAINERENV` and `CODEO_SANDBOX_MARK` pointing at files that do not exist, and the doctor case asserts no `image` row is printed; its count of 8 and three conditions are unchanged. Evidence: before the masking the file failed in this container (the `image` row was in the output); after it, `bash tests/init.test.sh` ended `all cases passed`, also with `CODEO_CMD_MODE`, `CODEO_IMAGE_DOCKERFILE_SHA256` and `CODEO_IMAGE_REF` unset; temporarily changing `== 8` to `== 7` made it fail, and the 8 is restored. `bash tests/run.sh image-check`, `run.sh doctor` and `tests/pipefail-safe.test.sh` each ended `all cases passed`.
- Task 2 (`8442021`): `changelog.d/307.md`; `bash tools/changelog.sh cat` prints the bullet.

**Documentation pages changed.** None beyond the changelog fragment, as planned.

**Build result.** The `shell` suite's build command is `true`: exit 0. The full suites are `/codeo:qc`'s.

**Deviations from the plan.**
- Task 3 not done (see above). Its steps need the number of the manpage issue and the engineer's yes before it posts to #307. The dossier `## Notes` of `plan.md` carries the unfiled finding. To finish it: file the issue from a home checkout, then post the comment the plan's Task 3 step 3 gives. `bash tests/run.sh` at base ends `failed: init.test.sh manpage.test.sh`; with this change only `manpage.test.sh` should remain, which `/codeo:qc` will read.
- Executed inline (`superpowers:executing-plans`), not with a subagent per task: two small tasks in one file.

## Log

- 2026-12-07 — implemented Tasks 1-2 of the plan; Task 3 deferred · cost: codeo 1.1.0 · 4m · sonnet-5-5 22k in + 1.4M cached / 4k out
