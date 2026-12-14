# Issue #379 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/379 |
| Branch | `feat/379-make-codeo-open-attach-vs` |
| Updated | 2026-12-13 |

## Where this stands

Round 1 done: Tasks 1-7 built and reviewed; Task 8 (the VS Code check on the engineer's host) waits for the engineer. Nothing is open. Next: `/codeo:qc`.

## Questions

### Q1 — #381 (`fix/381-preserve-docker-desktop-cli-plugins`, kbajpai, at `init`, waiting on its own plan questions) also changes `glob:.devcontainer/README.md` and `glob:templates/containers.manifest`. How do we proceed?

**Why it matters:** this plan edits `.devcontainer/README.md` in Task 5 (the command table, the cmd-mode paragraph, the environment table and a new section) and re-stamps `templates/containers.manifest` in Task 6. #381 changes `codeo-serve.sh` and documents it in the same README, so the README hunks differ; the manifest lines it re-stamps are `codeo-serve.sh`'s, not the ones this plan re-stamps (`codeo`, `codeo-container.sh`, `codeo.1`).
**Options:** *proceed and coordinate* (recommended: different hunks, and the stamp lines are resolved mechanically with `bash scripts/containers.sh --stamp` and `--force`) · *sequence after #381* · *re-scope*.

**Answer:**
Proceed and coordinate with #381 (matching #381's Q10): different sections of `.devcontainer/README.md` and different rows in `templates/containers.manifest`.

### Q2 — #387 (`fix/387-close-remaining-gaps-codeo-track`, kbajpai, at `init`, waiting on its own plan questions) also changes `glob:.devcontainer/README.md` and `glob:templates/containers.manifest`. How do we proceed?

**Why it matters:** the same two files as Q1, from #387's `codeo-track.sh` work. Its README hunk and its manifest line (`codeo-track.sh`) differ from this plan's.
**Options:** *proceed and coordinate* (recommended) · *sequence after #387* · *re-scope*.

**Answer:**
Proceed and coordinate with #387 (matching #387's Q7): different sections of `.devcontainer/README.md` and different rows in `templates/containers.manifest`.

## Notes

## Outcome

Round 1. Plan: `docs/plans/2026-12-13-codeo-open-attach-vscode-379.md`. Tasks 1-7 done through subagents (sonnet), each with a task review; Task 8 is the engineer's hand-run check and is not done.

**Built.**
- Task 1 (`89ac781`): `Google.google-antigravity` in both `devcontainer.json` files; guard cases for the extensions and for no `workspace.trust` key.
- Task 2 (`ea0522b`): `devcontainer_metadata` and `add_metadata` in `codeo-container.sh`; every image it builds gets a `devcontainer.metadata` label.
- Task 3 (`98e63a4`): `ready_container` (shared with `shell`), `hex_of`, `attach_uri`, `find_code`, `cmd_open` and the `open` verb of `codeo-container.sh`.
- Task 4 (`3142d6b`, `4ed2429`, `b3de7bb`): `codeo open home|<N>` routes containers to that verb, pool hosts get one line, the sandbox path is as before; help text, and two fix rounds.
- Task 5 (`b8b245f`): `.devcontainer/README.md` (command table row, cmd-mode paragraph, `CODEO_SSH_HOST` row, new section *Opening a container in VS Code* with a sequence diagram), `codeo.1`, `lib/issue-start.md`, `changelog.d/379.md`.
- Task 6 (`b4d9c2d`): man page embedded, stamps bumped (`codeo` 95, `codeo.1` 41, `codeo-container.sh` 34), copies refreshed.

**Documentation pages changed:** `.devcontainer/README.md`, `codeo.1` (and its copies), `lib/issue-start.md`, `changelog.d/379.md`. No wiki module.

**Build.** The shell suite's `build` is `true`: nothing to build. `bash scripts/containers.sh --check` exits 0.

**Task 7 (the plan's whole-suite proof).** `bash tests/run.sh` failed one case, `wiki-fingerprint.test.sh: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`, a timing check under the load of the full parallel run; `bash tests/run.sh wiki-fingerprint` passes alone, and this branch changes none of the wiki files. Everything else passed. `/codeo:qc` grades the suites independently.

**Deviations from the plan.**
- `add_metadata` runs just before `cleanup_export`, not after, so a remote build (whose `devcontainer.json` is in the export directory) also gets the label.
- Task 4's `need_login` call before `detect_kind` is redundant (`detect_kind` already needs the login, as it did before this change); a test pins that a flagless sandbox open asks for the login as before. A reviewer finding to the contrary was refuted against the pre-change code.
- The `codeo-help` tests failed on Task 4's help text (found by Task 5, fixed in `b3de7bb`): the `open` example, the read-set the help test expects for `open` (`CODEO_OWNER`, `CODEO_REPO_URL`, `CODEO_SSH_HOST` added) and the wrapped exit-status phrase.
- The final whole-branch review of the sub-skill was not run here: `/codeo:qc` is the independent review.

**Deferred minors for QC.** No positive test that a remote-export build gets the label; jq's stderr is dropped from the note; `remoteUser` is `null` in the label when absent from `devcontainer.json`; one un-narrowed `build -t` grep in `crlf_dockerfile_hashes_like_lf`; `codeo-container.sh open` with no argument is an unbound-variable error rather than a usage error (unreachable through `codeo`); a bad `CODEO_SSH_HOST` is refused after `ready_container` has started a stopped container; no test for the other-repo refusal of `open`; no test for `open N --override` on a detected sandbox; the man page omits that `CODEO_SSH_HOST` must be a plain host name; `case_per_command_help_says_whose_containers_it_means` does not loop over `open`.

**Still to do.** Task 8 (plan): on the engineer's host, `bash .devcontainer/codeo issue 379 feat/379-make-codeo-open-attach-vs --rebuild --yes`, then `bash .devcontainer/codeo open 379`, then the Remote-SSH steps, and record each result here. It settles whether an attach reads the `devcontainer.metadata` label and the exact Remote-SSH URI form.

## Log

- 2026-12-13 — Q1-Q2 raised · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 879k cached / 3k out · time: model 0m06s · tools 0m25s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m31s · on linux-x86_64
- 2026-12-14 — implemented Tasks 1-7 (Task 8 is the engineer's hand-run check) · cost: codeo 1.1.1 · 69m · sonnet-5-5 607k in + 18.4M cached / 91k out · time: model 50m45s · tools 14m44s · network 0m00s · engineer 3m46s · idle 0m00s · wall 69m15s · on linux-x86_64
