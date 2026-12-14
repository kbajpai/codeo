# Issue #367 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/367 |
| Branch | `feat/367-use-gtimeout-fallback-across-all` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Branch `feat/367-use-gtimeout-fallback-across-all` cut off `main` at `508162f19444ad90cccc09caeb9152d8c69843bd`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-13 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/367 — Use gtimeout fallback across all remaining timeout-guarded scripts |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/367-use-gtimeout-fallback-across-all` off `main` at `508162f` |
| Board | Ready → In progress |

**Problem.** #355 adds a `timeout` → `gtimeout` fallback for `scripts/review.sh` and `scripts/doctor.sh`'s agy check. Seven other call sites still check `command -v timeout` only, so on macOS with Homebrew coreutils they silently run network/git calls unbounded: `scripts/doctor.sh` (lines 111, 816), `scripts/wiki.sh` (476), `scripts/live.sh` (115), `hooks/live-signal.sh` (43), `.devcontainer/codeo-serve.sh` (288), `.devcontainer/codeo` (2127) and `install.sh` (162), the last three with templates under `templates/containers/`. The work adds a small shared `lib/` helper resolving `timeout`, else `gtimeout`, else empty for the scripts that source `lib/` (and `review.sh` if #355 has landed), applies the same fallback inline in the standalone host scripts while keeping bash 3.2/BSD portability for `codeo-serve.sh` and `install.sh`, keeps the unbounded fallback when neither exists, and updates `templates/containers/` and `templates/containers.manifest` so `scripts/containers.sh --check` passes.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With only `gtimeout` (and no `timeout`) on `PATH`, each of the seven call sites runs its bounded command under `gtimeout`.
- [ ] With neither `timeout` nor `gtimeout` on `PATH`, each call site still succeeds using its existing unbounded fallback.
- [ ] With `timeout` on `PATH`, behaviour is unchanged.
- [ ] `scripts/containers.sh --check`, `bash tests/serve-portable.test.sh`, and `bash tests/run.sh` pass with new test cases, and `shellcheck` is clean.

**Out of scope.** The `review.sh status` exit-127 bug on stock macOS (#355). Adding timeout bounds to commands that do not currently use `timeout`.

**Open at intake.** None; the issue leaves nothing unresolved, though it depends on #355's status: the helper is used in `scripts/review.sh` only if #355 has already landed.

## Log

- 2026-12-13 — initialized: branch feat/367-use-gtimeout-fallback-across-all off main at 508162f19444ad90cccc09caeb9152d8c69843bd · cost: codeo 1.1.1 · 0m · sonnet-5-5 22k in + 189k cached / 3k out · time:  · time: model 0m14s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m20s · on linux-x86_64
