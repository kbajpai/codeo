# Issue #457 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/457 |
| Branch | `feat/457-add-codeo-gate-local-serialized` |
| Owner | kbajpai |
| Updated | 2026-12-16 |

## Where this stands

Branch `feat/457-add-codeo-gate-local-serialized` cut off `main` at `f9532ee2e10b34de6b7c319687da61f07f1d9b47`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-16 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/457 — Add codeo gate local serialized merge-queue orchestrator (Linux primary, Mac Studio worker for mac-check) |
| State | open · labels `enhancement`, `priority: high` |
| Branch | `feat/457-add-codeo-gate-local-serialized` off `main` at `f9532ee` |
| Board | Ready → In progress |

**Problem.** On a private repository, `ci.yml` bills about 137 minutes per push (six Ubuntu shards plus a 10×-billed macOS runner), which uses up GitHub Free's 2,000 minutes in about 14 pushes, and rulesets on private personal repos need GitHub Pro. The issue adds `codeo gate` (`scripts/gate.sh`): a serialized local merge queue on Linux LAN hardware. It trial-merges a PR's head onto a fresh `origin/main`, runs the trusted gates from the `origin/main` copy (`qc-verdict.sh`, `containers.sh --check`, `tools/shellcheck.sh`, `tests/run.sh`), dispatches `tests/mac-check.sh` over SSH to a stateless macOS worker, optionally runs a one-shot `agy` PR review, then merges with `gh pr merge --squash --delete-branch --match-head-commit <sha>`. It also adds `gate.mode` (`github` default | `local`) to the config and teaches `scripts/doctor.sh` to accept it. Subcommands: `run <PR#>` (`--dry-run` / `--no-merge`), `next`, `watch`, `status`. Config: `gate.macHost`, `gate.macMode` (`required` | `advisory` | `off`), `gate.prReview` (`off` | `advisory` | `required`), queue label default `ready-to-merge`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `codeo gate run <PR#> --dry-run` builds a clean trial merge in a disposable worktree, runs `qc-verdict.sh` from `origin/main`, `containers.sh --check`, `shellcheck.sh`, `tests/run.sh`, and (when configured) SSH `mac-check.sh`, reports results, and cleans up without merging.
- [ ] `codeo gate run <PR#>` merges on green using `--match-head-commit <sha>`, posts a proof comment, and refuses to merge if the PR head changed during validation.
- [ ] On any gate failure or merge conflict, `codeo gate` removes the queue label, posts the failure summary, leaves `main` untouched, cleans up temp worktrees (Linux + Mac), and exits non-zero.
- [ ] Concurrent invocations serialize cleanly via lock without corrupting worktrees.
- [ ] Mac worker dispatch runs only `tests/mac-check.sh` over SSH, cleans up its temporary worktree, and respects `required` / `advisory` / `off` modes.
- [ ] `gate.mode: "local"` is documented and supported by `scripts/doctor.sh`.
- [ ] Tests cover trial-merge conflict, `qc-verdict` failure, suite failure, head-SHA race refusal, lock contention, stubbed SSH Mac worker (`required` and `advisory`), and `doctor.sh` `gate.mode: "local"`; `bash tests/run.sh` and `tools/shellcheck.sh` pass.

**Out of scope.** A web UI or multi-tenant CI server (CLI plus an optional systemd unit/timer is enough); removing `.github/workflows/ci.yml` or `qc-verdict.yml` now (the engineer can disable or remove them once `codeo gate` is proven on private repos); Windows/WSL2 automated gating (a later optional worker target).

**Open at intake.** None stated in the issue. It says it pairs with #455 (`review.sh run pr`, Phase 1) and #456 (private-repo authenticated fetches/clones, Phase 2); `/codeo:plan` should check whether the optional `agy` PR review and private-repo fetches depend on them being merged first.

## Log

- 2026-12-16 — initialized: branch feat/457-add-codeo-gate-local-serialized off main at f9532ee · cost: codeo 1.2.0 · 0m · sonnet-5-5 67k in + 477k cached / 2k out  · time: model 0m20s · tools 0m00s · network 0m07s · engineer 0m00s · idle 0m00s · wall 0m27s · on linux-x86_64
