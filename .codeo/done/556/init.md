# Issue #556 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/556 |
| Branch | `feat/556-keep-codeo-progress-output-quiet` |
| Owner | kbajpai |
| Updated | 2026-12-22 |

## Where this stands

Initialized: branch `feat/556-keep-codeo-progress-output-quiet` cut off `main` at `7ec2cf5b876726cb0b16dd57329830cc6242fcef`. Nothing is open; next is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-22 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/556 — Keep codeo progress output quiet on success (hide noisy Docker/plumbing logs unless failed or --verbose) |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/556-keep-codeo-progress-output-quiet` off `main` at `7ec2cf5b876726cb0b16dd57329830cc6242fcef` |
| Board | Ready → In progress |

**Problem.** Step `[7/7] container` of `codeo go <N>` dumps 60+ lines of raw BuildKit logs, container IDs and expected fallback notes to stderr, burying the `TODO` lines that need action; `codeo issue` and `codeo home` do the same. Capture noisy non-interactive child output to a log by default, keeping progress live, showing `TODO`/warnings on success and the error output on failure, with `--verbose` / `CODEO_VERBOSE=1` streaming it as today.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A successful `codeo go <N>` prints only the compact `[1/7]`–`[7/7]` progress lines, any actionable `TODO` or warning lines, and the 3-line stdout response. stderr carries no raw Docker BuildKit layers, no container ID and no expected fallback plumbing lines.
- [ ] When `devcontainer-start.sh` or `lock.sh` prints `TODO` lines during a successful start, those lines appear on stderr without `--verbose`.
- [ ] When the container build, clone or start fails, the captured error output from Docker or the helpers appears on stderr (never swallowed), and the non-zero exit code is unchanged.
- [ ] `codeo go <N> --verbose`, `codeo issue <N> --verbose`, `codeo home --verbose` and `CODEO_VERBOSE=1` stream the raw build and start output live, as before.
- [ ] During a slow uncached build without `--verbose`, the progress line keeps showing live activity and elapsed time (no silent hang), and the TTY versus non-TTY, `NO_COLOR` and `SIGINT` cleanup rules from #523 still hold.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh` and `bash tests/run.sh` pass.

**Out of scope.** Changing `codeo` stdout contracts or exit codes; capturing or wrapping interactive commands (`codeo shell`, `codeo open`); changing `codeo update`'s apt-style output or `codeo list`'s columns.

**Open at intake.** Nothing; the issue left no question open.

## Log
- 2026-12-22 — initialized: branch feat/556-keep-codeo-progress-output-quiet off main at 7ec2cf5b876726cb0b16dd57329830cc6242fcef · cost: codeo 1.6.0 · 0m · sonnet-5-6 61k in + 339k cached / 4k out · time: model 0m20s · tools 0m00s · network 0m05s · engineer 0m00s · idle 0m00s · wall 0m25s · on macos-arm64
