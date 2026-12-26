# Issue #622 — init

| | |
|---|---|
| Issue | [#622](https://github.com/kbajpai/codeo/issues/622) — Add priority/load-aware pool scheduling with controller fallback and remote Linux worker offloading for codeo gate |
| Step | init |
| Branch | `feat/622-add-priority-load-aware-pool` |
| Owner | `kbajpai` |
| Base | `main` at `a18325386a26459e434262f2078c9e13f9cc9c8f` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/622-add-priority-load-aware-pool` off `main` at `a18325386a26459e434262f2078c9e13f9cc9c8f`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Make `codeo`'s host pool prefer faster, less-loaded worker hosts (such as Mac Studio, DGX Spark, and an enrolled i9-10900K desktop) over a slower controller host (`local`), spilling issue workspaces onto the controller only when matching workers are offline or heavily loaded, and allow `codeo gate` to offload Linux test suites from the controller to a fast Linux worker (mirroring `gate.macHost`). Also handle intermittent / dual-boot workers gracefully so an offline worker does not stall host selection or pool commands.
- **Acceptance Criteria:**
  - [ ] With one or more healthy fast workers in the pool and `local` configured as controller fallback, `codeo go` / `codeo issue` / `home-launch.sh` / `codeo-pool.sh pick` schedule new issue workspaces on the least-loaded matching worker rather than `local`.
  - [ ] When all matching primary workers are unreachable or at/above their configured container/load threshold, scheduling automatically spills over to `local` (with a clear notice of why `local` was chosen).
  - [ ] Passing `--host <name>` explicitly still targets the named host (including `local`) regardless of fallback tier.
  - [ ] An unreachable / dual-boot offline worker is skipped quickly without stalling or failing host selection when another matching worker is up, and displays cleanly in `codeo serve hosts`.
  - [ ] `codeo gate` can offload Linux test suites to a configured fast Linux worker (mirroring `gate.macHost`), running alongside `macHost` in parallel and reporting clear diagnostics if the worker is unavailable.
  - [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** - Using GPUs to accelerate `codeo`'s Bash/Git test suites (Bash/Git tests are CPU/fork/IO-bound; GPU support for external AI/ML projects is separate). - Live migration of already-running issue containers between pool hosts after creation. - Multi-controller active-active pools (single-controller architecture from `#382` stays unchanged).
- **Unresolved Questions:** None.
- **Branch:** `feat/622-add-priority-load-aware-pool` off `origin/main` (`a18325386a26459e434262f2078c9e13f9cc9c8f`).
- **Adopted Intake Dossier:** `.codeo/622/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch feat/622-add-priority-load-aware-pool off main at a18325386a26459e434262f2078c9e13f9cc9c8f · cost: unavailable · time: unavailable
