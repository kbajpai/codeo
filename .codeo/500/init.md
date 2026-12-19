# Issue #500 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/500 |
| Branch | `fix/500-codeo-go-aborts-before-starting` |
| Owner | kbajpai |
| Updated | 2026-12-19 |

## Where this stands

Branch `fix/500-codeo-go-aborts-before-starting` cut off `main` at `72ef8d5b8b02a0f9b96cff56ef6ce62b92171d41`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-19 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/500 — codeo go aborts before starting the container when init recovers from a hook permission denial |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/500-codeo-go-aborts-before-starting` off `main` at `72ef8d5` |
| Board | Ready → In progress |

**Problem.** In `.devcontainer/codeo` (`cmd_go`, lines 3522–3526), `codeo go <N>` treats any non-empty `permission_denials` array in the headless `claude -p` JSON as fatal, aborting before `go_branches <N> verify` and `go_start_container`. When a `PreToolUse` hook (such as `hooks/home-guard.sh`) denies one tool call and Claude recovers and completes `/codeo:init` (branch pushed with `.codeo/<N>/init.md`, owner assigned, card moved), `codeo go` still exits 1 and starts no container. A re-run then fails at `go_branches` because the branch is already pushed, and the failure prints a misleading "if claude is signed out" hint. Observed on `main` (`cdd3cd2`) running `codeo go 495`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] When `claude -p` exits 0 with `subtype: "success"`, `is_error: false`, non-empty `permission_denials`, and a single pushed branch holding `.codeo/<N>/init.md`, `codeo go <N>` prints a note about the recovered denial(s) on stderr and starts the container normally.
- [ ] When `permission_denials` is non-empty and no branch holding `.codeo/<N>/init.md` was pushed, `codeo go <N>` still fails closed with `codeo: go: init: the run was denied permission (<tools>)` and starts nothing.
- [ ] `tests/codeo-command-go-done-serve.test.sh`, `scripts/containers.sh --check`, `tools/shellcheck.sh`, `tests/mac-check.sh`, and `bash tests/run.sh` pass.

**Out of scope.** Changing `hooks/home-guard.sh` rules (allowing or disallowing `sed -i`); changing `codeo done` or `codeo issue`.

**Open at intake.** The issue leaves one item to settle at planning: whether to drop or narrow the "if claude is signed out, sign in with codeo shell home" hint on a verified permission or hook denial (requirement 3, marked optional polish). It also requires `templates/containers/.devcontainer/codeo` and `templates/containers.manifest` kept in sync (`scripts/containers.sh --stamp` / `--force` / `--check`).

## Log

- 2026-12-19 — initialized: branch fix/500-codeo-go-aborts-before-starting off main at 72ef8d5b8b02a0f9b96cff56ef6ce62b92171d41 · cost: codeo 1.4.0 · 1m · sonnet-5-5 32k in + 1.3M cached / 4k out · time: model 0m23s · tools 0m01s · network 0m09s · engineer 0m00s · idle 0m00s · wall 0m33s · on linux-x86_64
