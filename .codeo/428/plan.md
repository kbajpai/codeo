# Issue #428 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/428 |
| Branch | `fix/428-isolate-home-codeo-host-root` |
| Updated | 2026-12-19 |

## Where this stands

Exploration found that the change this issue asks for is already on `main`: PR #460 (`f9532ee`, merged 2026-12-16, opened outside any dossier to unblock `publish v1.2.0`) made `t_install_macos_writes_a_credential_free_docker_config` install under an empty scratch `HOME` and `CODEO_HOST_ROOT`, with the asserted bytes unchanged. No plan is drafted until Q1 and Q2 say what, if anything, is left to build.

## Questions

### Q1 — #460 already isolated the case; what should this workflow still deliver?

**Why it matters:** it decides whether there is a plan at all. Today `tests/serve.test.sh:625-636` runs `HOME="$scratch/nohome" CODEO_HOST_ROOT="$scratch/noroot" inst install` and still asserts `{"auths":{"codeo.invalid":{}}}` exactly, so both Key Requirements are met. Checked in this container on 2026-12-19: `bash tests/serve.test.sh` run with the caller's `HOME` holding `.docker/cli-plugins` and the caller's `CODEO_HOST_ROOT` holding the Docker.app and Homebrew plugin directories prints `all cases passed`. What is not in the tree is the test the first acceptance criterion names in its parenthesis: nothing committed creates the directory in a fake `HOME` and shows the case ignores it, so a later edit that drops the two variables from that line would again pass in CI and fail only on a Mac with Docker Desktop.
**Options:**
- **a. Add the guard (recommended).** One new case in `tests/serve.test.sh` that re-runs the existing case in a subshell whose own `HOME` holds `.docker/cli-plugins` and whose `CODEO_HOST_ROOT` holds the two system directories, and fails if the case reports a failure. Test-only, one file, no script or documentation change; the plan is one or two tasks.
- **b. Nothing to build.** Record the evidence above in this dossier, write no plan, and close #428 as done by #460 (through `/codeo:close`, or by hand with the branch dropped; say which).
- **c. Something else**: say what.

**Answer:**
Add the guard (a): one new case in `tests/serve.test.sh` that runs `t_install_macos_writes_a_credential_free_docker_config` under a polluted fake `HOME` and `CODEO_HOST_ROOT` holding the Docker CLI plugin directories, confirming the case stays isolated.

### Q2 — How should "the case still fails if `serve install` writes a credential" be shown?

**Why it matters:** only asked if Q1 is *a*. The exact-bytes assertion already gives this property, and #460 did not touch it. A committed proof costs a second new case and a mutated copy of the 1,000-line service script inside the test run; a one-off proof costs nothing in the suite.
**Options:**
- **a. One-off evidence (recommended).** During `/codeo:implement`, temporarily make `codeo-serve.sh` write a credential into the config, run the suite, record the `FAIL t_install_macos_writes_a_credential_free_docker_config` line in `implement.md`, and revert. Nothing is committed for it.
- **b. Committed case.** A new case that copies `codeo-serve.sh` to the scratch directory, patches the copy with `sed` to add a credential, runs the existing case against the copy and requires it to fail. Stays in the suite; breaks if the line it patches is reworded.
- **c. Nothing further**: the existing assertion is the proof.

**Answer:**
One-off evidence (a): shown during `/codeo:implement`, recorded in `implement.md`, nothing extra committed.

## Notes

- 2026-12-19 — `superpowers:brainstorming` ran before the questions; its design conversation is Q1-Q2 here, by this skill's rule that questions go in the dossier.
- No invariants document, shared environment or `wiki` module is configured; the one suite is `shell` (`bash tests/run.sh`, no single-test filter). The `skill` exclusive resource is not touched by `tests/serve.test.sh`.

### Footprint

```
files:      tests/serve.test.sh, docs/plans/2026-12-19-isolate-home-docker-config-test-428.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-19 — Q1-Q2 raised · cost: codeo 1.4.0 · 2m · fable-5-2 73k in + 775k cached / 6k out · time: model 1m04s · tools 1m24s · network 0m01s · engineer 0m00s · idle 0m00s · wall 2m29s · on linux-x86_64
