# Issue #366 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/366 |
| Branch | `feat/366-run-shellcheck-ci-add-macos` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Branch `feat/366-run-shellcheck-ci-add-macos` cut off `main` at `508162f19444ad90cccc09caeb9152d8c69843bd`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-13 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/366 — Run shellcheck in CI and add macOS portability coverage to .github/workflows/ci.yml |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/366-run-shellcheck-ci-add-macos` off `main` at `508162f` |
| Board | Ready → In progress |

**Problem.** Issues' acceptance criteria routinely require `shellcheck is clean` and `.codeo/config.json` lists `shellcheck` under `tools`, but `.github/workflows/ci.yml` only runs `scripts/containers.sh --check` and `tests/run.sh`, and no test invokes `shellcheck`, so regressions go uncaught on pull requests and `main`. CI also runs only on `ubuntu-latest`, so BSD/macOS regressions (GNU-only `date -u -d`, `sed ...//I`, `sed -i`, missing `timeout`) reach `main` undetected. The work adds a shellcheck gate over all shipped shell scripts (fixing or justifying existing warnings) and a `macos-latest` portability job (Homebrew bash >= 4.3 for bash-4 scripts, stock bash 3.2 for the host-portability suites), kept from destabilizing required Linux checks, with `ci.requiredChecks` and `docs/` aligned to any new check name.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `.github/workflows/ci.yml` runs `shellcheck` on every pull request and push to `main`, and fails on warnings.
- [ ] Every script in the configured `shellcheck` scope passes cleanly.
- [ ] `.github/workflows/ci.yml` runs a `macos-latest` portability job that passes on `main`.
- [ ] `bash tests/run.sh` passes and `bash scripts/containers.sh --check` is green.

**Out of scope.** Fixing the standalone `.github/workflows/qc-verdict.yml` `pull_request_target` workflow (separate issue). Fixing GNU-only flags in `inflight.sh`, `intake.sh`, `qc-verdict.sh`, `dossier-check.sh` and `tools/release.sh` (separate issue; the macOS job should run after that lands or cover the already-portable suites first and expand).

**Open at intake.** None; the issue leaves nothing unresolved, though it says the shellcheck scope may include `tests/` "if already clean or tracked explicitly" and that the macOS job must be scoped so it does not destabilize required Linux checks.

## Log

- 2026-12-13 — initialized: branch feat/366-run-shellcheck-ci-add-macos off main at 508162f19444ad90cccc09caeb9152d8c69843bd · cost: codeo 1.1.1 · 0m · sonnet-5-5 56k in + 324k cached / 3k out · time:  · time: model 0m20s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m26s · on linux-x86_64
