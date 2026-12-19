# Issue #428 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/428 |
| Branch | `fix/428-isolate-home-codeo-host-root` |
| Owner | kbajpai |
| Updated | 2026-12-19 |

## Where this stands

Branch `fix/428-isolate-home-codeo-host-root` cut off `main` at `545109a2f5f17a669183470104032e1a54bbec7a`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-19 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/428 — Isolate HOME and CODEO_HOST_ROOT in t_install_macos_writes_a_credential_free_docker_config |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/428-isolate-home-codeo-host-root` off `main` at `545109a` |
| Board | Ready → In progress |

**Problem.** `t_install_macos_writes_a_credential_free_docker_config` (`tests/serve.test.sh`, around line 623) runs `serve install` with the real `HOME` and `CODEO_HOST_ROOT` and asserts the exact bytes of the Docker `config.json` (`{"auths":{"codeo.invalid":{}}}`). Since #381, `codeo-serve.sh` adds Docker CLI plugin directories to that file, so on a machine with `~/.docker/cli-plugins`, `/Applications/Docker.app/...` or `/opt/homebrew/lib/docker/cli-plugins` the case fails for a reason unrelated to the code under test. CI and the dev container have none of those directories, so the suite passes there; a Mac with Docker Desktop, the machine #381 is about, fails it locally. The newer cases in the same file already isolate `HOME` and `CODEO_HOST_ROOT` under the scratch directory, and this one is to do the same without changing the asserted bytes.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] The case passes on a machine that has `~/.docker/cli-plugins` (a test creates the directory in a fake `HOME` and shows the case is unaffected by the real one).
- [ ] The case still fails if `serve install` writes a credential into the Docker config.

**Out of scope.** The `check` heuristics and `docker info` wording left by #381.

**Open at intake.** The issue leaves nothing open. It was surfaced by `/codeo:triage` run 2026-12-14 (Q2), from #381's `qc.md` round 4, F2; #381 added the plugin directories.

## Log

- 2026-12-19 — initialized: branch fix/428-isolate-home-codeo-host-root off main at 545109a2f5f17a669183470104032e1a54bbec7a · cost: codeo 1.4.0 · 0m · sonnet-5-5 22k in + 662k cached / 2k out · time: model 0m13s · tools 0m01s · network 0m10s · engineer 0m00s · idle 0m00s · wall 0m24s · on linux-x86_64
