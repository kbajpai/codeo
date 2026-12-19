# Issue #428 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/428 |
| Branch | `fix/428-isolate-home-codeo-host-root` |
| Updated | 2026-12-19 |

## Where this stands

All three plan tasks are done and the tree builds. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-19 — out-of-scope finding, promised for later: `tests/review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails (`exit: want [15] got [127]`) in this container, and fails the same way on a clean `origin/main`; file it with `/codeo:issue`.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-19-isolate-home-docker-config-test-428.md` |
| Commits | `da46051` (Task 1); a merge of `origin/main` (`54dc045`) at the start of the round |
| Build | the `shell` suite's `build` is `true`: exit 0 |

**Task 1 — guard case (done).** Added `t_the_credential_free_config_case_ignores_the_machines_plugin_dirs` to `tests/serve.test.sh`, directly after the case it guards, and listed it in `cases=( … )`. It builds a fake `HOME` and `CODEO_HOST_ROOT` holding the three plugin directories, runs a control `serve install` there that must list `cliPluginsExtraDirs`, then calls the existing case in that environment. Shown failing first: with the case's own `HOME="$scratch/nohome" CODEO_HOST_ROOT="$scratch/noroot"` prefix removed, `bash tests/serve.test.sh` printed `FAIL t_the_credential_free_config_case_ignores_the_machines_plugin_dirs: config.json is: {"auths":…,"cliPluginsExtraDirs":[…]}` and `FAIL … the credential-free config case changes under the machine's plugin directories`, exit 1; restored, `bash tests/serve.test.sh` prints `all cases passed`, exit 0.

**Task 2 — second criterion, shown once (Q2 a).** With `write_docker_config` temporarily writing `{"auths":{"codeo.invalid":{"auth":"c2VjcmV0"}}}`, `bash tests/serve.test.sh` printed `FAIL t_install_macos_writes_a_credential_free_docker_config: config.json is: {"auths":{"codeo.invalid":{"auth":"c2VjcmV0"}}}`, exit 1. Reverted with `git checkout`; `git diff --stat -- .devcontainer` is empty.

**Task 3 — whole suite.** `bash tests/run.sh` ran every file; the only failure is `review.test.sh` (see Notes), which fails identically on a clean `origin/main`, so it is not caused by this change. `serve.test.sh` and `serve-portable.test.sh` pass. `/codeo:qc` runs the suites again.

**Deviations.** In Task 1's expected-failure run the standalone case did not print its own `FAIL`, only the guard's: this container has no real plugin directories, so the case passes standalone. The guard's failure is the proof the plan wanted. No documentation page changed, as planned.

## Log

- 2026-12-19 — implemented: 3 of 3 tasks, build green · cost: codeo 1.4.0 · 19m · sonnet-5-5 32k in + 1.7M cached / 8k out · time: model 0m56s · tools 18m05s · network 0m06s · engineer 0m00s · idle 0m00s · wall 19m07s · on linux-x86_64
