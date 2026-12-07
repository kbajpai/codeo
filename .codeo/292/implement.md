# Issue #292 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/292 |
| Branch | `fix/292-fix-open-findings-local-build` |
| Updated | 2026-12-07 |

## Where this stands

Round 2 is done: Tasks 9 and 10 are built, committed and pushed (`4745052`, `2642e53`), and the build passes. Nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

- **The suite is not green inside a codeo dev container, and it was not green before this branch.** `tests/init.test.sh` (`an_unattended_run_adopts_another_project`) runs the real doctor `image` row on a scratch clone whose Dockerfile is the generated template, while the container's environment carries `CODEO_CMD_MODE` and `CODEO_IMAGE_DOCKERFILE_SHA256`, so the row fails (`image … clone 84049f81bdbb`). The final reviewer reproduced it: the same case passes with either variable unset, and the scratch clone's hash can never equal codeo's own Dockerfile hash, so a rebuilt container does not cure it. Suggested fix, not made here because no task names it: export neutral `CODEO_DOCKERENV`, `CODEO_CONTAINERENV` and `CODEO_SANDBOX_MARK` paths and unset `CODEO_CMD_MODE`, `CODEO_IMAGE_DOCKERFILE_SHA256` and `CODEO_IMAGE_REF` in `tests/init.test.sh`, as `tests/doctor.test.sh` does. Later work: file this as its own issue with `/codeo:issue` (a call, not made in this round).
- I ran `bash tests/run.sh` once at plan Task 8 (the plan asks for it); every file passed except `init.test.sh`. Grading stays `/codeo:qc`'s.
- The man page render case prints `skip: no man renderer` in this container (`mandoc` is only in the Dockerfile now), so the real `mandoc -W warning` run on `codeo.1` has not executed anywhere yet. The first run is in a container built from the merged Dockerfile; a warning there is a follow-up for the man page.
- This container's image predates the Dockerfile change, so `/codeo:doctor`'s `image` row will report a mismatch here until the container is rebuilt (`codeo home --rebuild` on the host).
- Coordination from plan Q4-Q6: #293, #289 and #299 touch the same files on other passages. Whichever merges second rebases, re-runs `bash tools/man-embed.sh` and `bash scripts/containers.sh --stamp` then `--force`.

## Outcome

### Round 1

2026-12-07

**Built (eight tasks, each a test first, each reviewed by a fresh reviewer on the subagent model):**
1. `431834e` — `choose_context` follows one rule for `home` and `issue`: the local checkout counts only when it holds a Dockerfile, git is usable and it is on the branch being built; otherwise the build is that branch from the remote and the reason names the checkout's branch (`(no branch)` on a detached HEAD or outside a work tree, or `git is not usable, so the local checkout's branch is unknown`). `CDPATH= cd --` fixes an exported `CDPATH`. Tests for each, including a path with a space.
2. `a721177` — one global `export_dir` removed by `cleanup_export` on EXIT, INT (130) and TERM (143); an export holding no Dockerfile (a `.dockerignore`) builds from the remote with a note; `remote_ref` uses `GIT_SSH_COMMAND`, else `core.sshCommand`, and leaves `GIT_SSH` alone; a test for a failed final build keeping docker's status.
3. `f6ac472` — `image-check.sh` names `codeo issue <N> --container --rebuild`, takes the folder from the main work tree so a worktree names the container's own command, and drops its doubled "cannot be checked" clause; the start script writes the failed-check TODO once and gives `unverifiable` a lead-in; the weaker assertions are stronger.
4. `5aefb86` — `examples/csharp-angular/scripts/host-run.sh` ignores `CODEO_CHECKOUT`.
5. `12f737e` — `mandoc` in `.devcontainer/Dockerfile` (not the template Dockerfile) and a render helper in `tests/manpage.test.sh`, tested with fake `mandoc` binaries for its three outcomes.
6. `541d11b` — `codeo`'s help and `codeo.1` state the branch condition; `codeo`'s embedded man page refreshed.
7. `a955987`, `2796df0` — `.devcontainer/README.md` (variable row, *Which Dockerfile a build uses* with the new flowchart, the state table, the build-source bullet), `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`, and `changelog.d/292.md`.
8. `d015085` — final-review fix wave: a test for a Dockerfile outside any work tree, and a trap-timing comment.

**Documentation pages changed:** `.devcontainer/README.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`, `changelog.d/292.md`, and `codeo`'s help text and `codeo.1`.

**Build result:** the configured suite `shell` has build `true`; it exited 0. `bash scripts/containers.sh --check` prints `ok` for every managed file.

**Deviations from the plan:**
- Task 6: only the help entries that carried a condition were edited (the all-commands, `home` and `issue` helps); the one-line `CODEO_CONTEXT` entries state none. The man page wording gained the literal "on the base branch for".
- Task 7: the README's `other-route` doctor row now quotes the text `doctor.sh` prints; a second stale README bullet (host checkout on another branch) was found by review and fixed in a fix round.
- Task 5: the test goes beyond the plan with a fake-`mandoc` case, because no real renderer exists here.
- Final review: it called a `bring_up` comment stale; reading `ensure_clone` showed it is accurate, so it was left alone.

**Review record:** per-task reviews approved after one fix round (Task 7); the whole-branch review returned "with fixes" (one missing test, one comment finding that did not hold); its single fix wave was re-reviewed and approved. Parked Minors, none blocking: the stub kill relies on the script being docker's direct parent; the doctor unrecorded-row pattern and a test glob are looser than the script's exact text; the combined `host-run` case lacks `CODEO_CHECKOUT`; the README `unverifiable` row writes `(<command>)` and line 197 is long.

**Rulings I made:** the pre-flight scan found no conflict between tasks; its two rulings were that Task 2 updates every expectation of the export build line the stub changed, and that the repeated `--stamp` and `--force` regenerate the manifest each time with `--check` last. Deployed revision: none (no shared environment is configured).

### Round 2

2026-12-07
(after plan.md round 2)

**Built (two tasks, each reviewed by a fresh reviewer on the subagent model; both approved with no Critical or Important finding):**
9. `4745052` — five one-line edits answering qc round 1's F1-F4: `docs/quickstart.md:168` says the image is built from the clone when it is on the base branch and from the base branch on the remote otherwise; `docs/updating.md:126` names `codeo issue <N> --container --rebuild`; the README's `unverifiable` row and `docs/troubleshooting.md`'s `image` entry name an export that held no Dockerfile as a cause; `changelog.d/292.md` drops the origin clause that described existing behaviour. Its proof (`links`, `readme`, `changelog`, `cmd-mode`, and two greps that print nothing) passed.
10. `2642e53` — F5 and F6: the doctor mismatch case picks its expected fix text with `[[ $folder =~ -([0-9]+)$ ]]` in the order `image-check.sh` uses; `an_interrupted_build_leaves_no_export_directory` probes whether SIGINT can be trapped and prints `skip: SIGINT is ignored here, the INT half cannot run` and runs TERM only when it cannot. The reviewer ran the probe's shape under `bash -c 'bash probe.sh & wait'` and saw the skip branch taken; `doctor`, `cmd-mode` (also run asynchronously) and `pipefail-safe` passed.

**Documentation pages changed:** `docs/quickstart.md`, `docs/updating.md`, `.devcontainer/README.md`, `docs/troubleshooting.md`, `changelog.d/292.md`.

**Build result:** the configured suite `shell` has build `true`; it exited 0. No template or managed script changed, so no stamp and no manifest change.

**Deviations from the plan:** none in the code or pages. Process: no separate whole-branch review was run for this round, because it is two small reviewed tasks and `/codeo:qc`'s independent review of the branch follows. QC F7 (`tests/init.test.sh` inside a codeo container) is not in this round, as the plan says.

**Rulings I made:** the pre-flight found no conflict between Tasks 9 and 10 (no shared file; Task 9 first); and the ruling above to skip the whole-branch review for this round, which costs one step's delay if a cross-task defect exists.

## Log

- 2026-12-07 — round 1: eight tasks built, build passes, three reviews approved, final review with fixes then approved; deviations and the `init.test.sh` finding recorded · cost: codeo 1.1.0 · 51m · sonnet-5-5 831k in + 24M cached / 118k out
- 2026-12-07 — round 2: tasks 9 and 10 built (the quickstart, updating, README, troubleshooting and changelog sentences; the doctor test pattern and the SIGINT probe), build passes, two reviews approved · cost: codeo 1.1.0 · 6m · sonnet-5-5 291k in + 3.9M cached / 18k out
