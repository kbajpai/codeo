# Issue #249 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/249 |
| Branch | `feat/249-add-python-this-repo-s` |
| Updated | 2026-11-30 |

## Where this stands

Round 1 finished: Tasks 1-4 are done, committed and pushed; the build and `bash tests/run.sh` pass. Task 5 (the throwaway image) is the engineer's, run on their host from the pushed branch. Ready for `/codeo:qc`.

## Questions

None.

## Notes

## Outcome

**Plan:** `docs/plans/2026-11-29-python-devcontainer-249.md`. `sync-main.sh` found the branch already contained `origin/main`, and `overlap.sh 249` printed nothing. No shared environment is configured, so there is no lease and no deploy.

**Built** (each task by its own implementer subagent on `sonnet`, each followed by a spec and quality review).
- Task 1 (`17ff831`, `98a3212`): `python3` added to the toolchain section of `.devcontainer/Dockerfile` (comment reworded), and the case `codeos_toolchain_installs_python3_and_the_template_names_no_python` in `tests/containers.test.sh`. It failed first with `codeo's toolchain section does not install python3`. The review found the check could pass on the Dockerfile comment alone; the fix round filters comment lines and adds existence checks for the template paths, and was shown to fail with `python3` removed from the install list.
- Task 2 (`7623946`): one paragraph in `docs/container-templates.md`, *Adding your toolchain*, suggesting `python3` as an example. `bash tests/run.sh readme` ended `all cases passed`.
- Task 3 (`d820710`, `f1fc784`): the section `## Committed code stays plain bash` in `CONTRIBUTING.md`; the fix round reworded its last clause to "a session may use it, but no committed file may require it". `bash tests/run.sh changelog` ended `all cases passed`.
- Task 4 (`cc3f31a`): `changelog.d/249.md`; `bash tools/changelog.sh cat` contains `(#249)`. The whole suite, `bash tests/run.sh`, ended `all cases passed` (run by the implementer and again by the controller).

**Documentation pages changed.** `docs/container-templates.md` and `CONTRIBUTING.md`, as the plan names them; no others.

**Build result.** The `shell` suite's build command is `true`: exit 0. `bash tests/run.sh` ended `all cases passed`. `git diff 987479a..HEAD --stat -- templates .sbx` is empty.

**Deviations from the plan.**
- Task 2's proof said `grep -c 'python3' docs/container-templates.md` should print 2 or more; `-c` counts lines and the paragraph is one line, so it prints 1 (two occurrences). The intent is met.
- Task 5 is not run here: it needs Docker, which this container lacks. The engineer runs the three commands in the plan's Task 5 after this push; its expected output is a line starting `Python 3.`.

**Review findings left as they are** (whole-branch review: no Critical or Important).
- `tests/containers.test.sh`: `grep -qw python3` also matches `python3-minimal`, which the plan rejected; the install line would have to be changed for that to matter.
- `.devcontainer/README.md` line 308 ("The Dockerfile has no language runtime") is addressed to adopters of the template and the plan leaves it; for this repository's own Dockerfile it is no longer literally true.

**Left for later.** Acceptance criterion 1 is proved by Task 5 on the engineer's host.

## Log

- 2026-11-30 — implemented: Tasks 1-4 of docs/plans/2026-11-29-python-devcontainer-249.md (Task 5 is the engineer's) · cost: 10m · sonnet-5-5 289k in + 6.6M cached / 31k out
