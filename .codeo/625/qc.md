# Issue #625 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/625 |
| Branch | `fix/625-starting-pool-host-silently-drops` |
| Updated | 2026-12-26 |

## Where this stands

Round 1 graded `22dde97e` against `origin/main` (`7a7f8a313a20406a8fa173b250903e9e814deb49`): all checks and targeted suites pass, no blocking findings. Clear to `/codeo:close`.

## Questions

None.

## Notes

## Outcome

### Round 1 — 2026-12-26

Graded base: 7a7f8a313a20406a8fa173b250903e9e814deb49

HEAD `22dde97e` (merged with `origin/main` including #624, #628, and #631; man page re-embedded and container templates re-stamped and rendered cleanly).

#### Commands

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 (`ok` on all managed files) |
| `bash tools/man-embed.sh --check` | exit 0 |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash tests/git-env.test.sh` | exit 0, `all cases passed` |
| `bash tests/codeo-pool.test.sh` | exit 0, `all cases passed` |
| `bash tests/home-launch.test.sh` | exit 0, `all cases passed` |
| `bash tests/serve.test.sh` | exit 0, `all cases passed` |
| `bash tests/serve-hosts.test.sh` | exit 0, `all cases passed` |
| `bash tests/serve-multiproject.test.sh` | exit 0, `all cases passed` |
| `bash tests/serve-portable.test.sh` | exit 0, `all cases passed` |
| `bash tests/serve-sshd.test.sh` | exit 0, `all cases passed` |
| `bash tests/worktree-pool.test.sh` | exit 0, `worktree-pool: 10 cases passed` |
| `bash tests/codeo-command-go-done-serve.test.sh` | exit 0, `all cases passed` |
| `bash tests/containers.test.sh` | exit 0, `all cases passed` |
| `bash tests/codeo-help.test.sh` | exit 0, `all cases passed` |
| `bash tests/manpage.test.sh` | exit 0, `all cases passed` |

#### Criteria

| Acceptance criterion | Verdict | Settled by |
|---|---|---|
| `codeo issue <N> --engine agy` placed on a pool host starts an `agy` container there, or fails saying why. | met | `cmd_issue` passes `--engine "$engine"` to `codeo-pool.sh start`, which forwards `--engine agy` over SSH and translates remote exit 2 (older host) into a clear host-named error; `home-launch.sh` and `codeo-serve.sh` forward `--engine` through the host service and detect older hosts cleanly. Verified by `tests/codeo-pool.test.sh`, `tests/worktree-pool.test.sh`, `tests/home-launch.test.sh`, `tests/serve.test.sh`, `tests/serve-multiproject.test.sh`, and `tests/codeo-command-go-done-serve.test.sh`. |
| The same holds for `--rebuild`, `--allow-privileged` and `--verbose`. | met | Over SSH (`codeo issue` -> `codeo-pool.sh start`), `--rebuild`, `--allow-privileged`, and `--verbose` (including `CODEO_VERBOSE=1`) are validated and forwarded to the worker's `codeo issue` (with container-only guards for worktrees and clear exit-2 refusal on older hosts). Through the host service (`home-launch.sh` / `codeo-serve.sh` / `codeo go`), `--verbose` is forwarded (`CODEO_VERBOSE=1`) while `--allow-privileged` and `--rebuild` are refused with clear host-named messages (no loosening of privileged opt-in, #610); `codeo go --allow-privileged` still works on local fallback when no host service answers. |
| Tests cover each flag on the pool path. | met | Added tests covering all four flags on SSH (`tests/codeo-pool.test.sh`, `tests/worktree-pool.test.sh`), host-service engine/verbose/refusal/compatibility (`tests/home-launch.test.sh`, `tests/serve.test.sh`, `tests/serve-multiproject.test.sh`, `tests/codeo-command-go-done-serve.test.sh`), and older-host refusals on both SSH and host-service paths. |

#### Documentation

Help texts in `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `.devcontainer/README.md`, `docs/quickstart.md`, and `changelog.d/625.md` match the implementation accurately; verified by `tests/codeo-help.test.sh`, `tests/manpage.test.sh`, and `tools/man-embed.sh --check`.

#### Review

Inspected full `git diff origin/main..HEAD` across templates, rendered files, tests, and docs:

- Security boundary preserved: `codeo-serve.sh` continues to refuse `--allow-privileged`, `--rebuild`, duplicate/unknown options, and invalid engines with exit 2 and zero docker/git execution; inherited `CODEO_HOST_MODE` and `CODEO_VERBOSE` are cleared via `env -u` on every `do_start` and `do_start_worktree` call; all forwarded SSH flags in `codeo-pool.sh start` are validated fixed literals.
- Bash 3.2 and BSD/macOS portability preserved across `codeo-pool.sh`, `codeo-serve.sh`, and `home-launch.sh` (verified by `tests/serve-portable.test.sh` and `tools/shellcheck.sh`).
- Template stamps (`home-launch.sh` 19, `codeo-pool.sh` 44, `codeo-serve.sh` 76, `codeo` 266, `codeo.1` 125) and `templates/containers.manifest` verified by `scripts/containers.sh --check`.
- Blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — round 1: all checks and targeted suites pass on merged tree `22dde97e`, no blocking findings; clear · cost: unavailable · time: unavailable
