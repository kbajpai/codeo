# Issue #591 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/591 |
| Branch | `feat/591-phase-1-make-codeo-host` |
| Updated | 2026-12-24 |

## Where this stands

Round 3 is clear on `931514c`. Next is `/codeo:close`.

## Questions

None.

## Notes

- Independent adversarial review ran 3 passes (`b931e55` -> `80a45de` -> `c5aa362`). All 7 Round 1 blocking findings (shared `serve sync` script dispatch, SSH RPC ambiguity bypass, worker `serve-projects.conf` fallback, pooled `ls --project`, `home_pick` isolation, `ensure_project_scripts` token validation/timeout/cleanup, secondary project volume sync & `serve_suffix_for`) and 1 Round 2 regression (`CODEO_SERVE_HOME` explicit directory dispatch) were fixed and verified clear.
- Full Linux (`tests/run.sh`) and macOS (`tests/mac-check.sh` on `studio.lan`) suites run in `codeo gate` before merge.

## Outcome

### Round 1 — 2026-12-24

Graded base: eedbab02c37cf7d09c690fe826a8b96b8dc68458

Graded commit: `c5aa362`.

#### Commands

- `bash tools/man-embed.sh --check`: exit 0.
- `bash scripts/containers.sh --check`: all 20 managed files `ok`, exit 0.
- `bash tools/shellcheck.sh`: exit 0.
- `bash tests/codeo-command-project.test.sh`: `all cases passed`, exit 0.
- `bash tests/serve-multiproject.test.sh`: `all cases passed`, exit 0.
- `bash tests/codeo-command.test.sh`: `all cases passed`, exit 0.
- `bash tests/codeo-command-go-done-serve.test.sh`: `all cases passed`, exit 0.
- `bash tests/serve.test.sh`: `all cases passed`, exit 0.
- `bash tests/codeo-pool.test.sh`: `all cases passed`, exit 0.
- `bash tests/containers.test.sh`: `all cases passed`, exit 0.
- `bash tests/gnu-free.test.sh`: `all cases passed`, exit 0.
- `bash tests/init.test.sh`: `all cases passed`, exit 0.
- `bash tests/install.test.sh`: `all cases passed`, exit 0.
- `bash tests/readme.test.sh`: `all cases passed`, exit 0.
- `bash tests/cmd-mode.test.sh`, `bash tests/close-removal.test.sh`, `bash tests/codeo-help.test.sh`, `bash tests/completion.test.sh`, `bash tests/manpage.test.sh`, `bash tests/man-embed.test.sh`: `all cases passed`, exit 0.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| Two or more distinct codeo repositories can be registered and operated (`home`, `issue`, `shell`, `ls`, `rm`, `go`, `done`, `gate`) from one `~/.local/bin/codeo` without clobbering binaries, man pages, completions, or state | met | `projects.json` registry, isolated per-project `$CODEO_HOME`, helper-only `codeo update`, pooled `ls --project`, `home_pick` guard (`tests/codeo-command-project.test.sh`) |
| Auto-detect from cwd `.codeo/config.json`; outside checkout use `--project <codename>`, else saved default, else sole registered project, else non-zero ambiguity error | met | `project_detect_cwd` & `project_resolve` in `.devcontainer/codeo` (`t_project_resolution_precedence`) |
| One `codeo serve install` on controller and one `codeo serve add` per worker can launch issue containers for any registered project without re-enrolling per repository | met | `serve-projects.conf`, `codeo serve sync`/`register`/`holds`, worker `serve-projects.conf` fallback, `codeo-pool.sh` auto-register & secondary volume sync, `home-launch.sh` project marker (`tests/serve-multiproject.test.sh`) |
| `codeo gate --project <codename>` (and `codeo gate` inside checkout) operates against that project's config, lock, and queue cleanly | met | `cmd_gate` path switching & validation (`t_project_gate_switches_to_recorded_checkout`) |
| `scripts/codeo-init.sh` removes stale private-repo failure warning and supports `--engine claude|agy|both` cleanly on `agy`-only and dual-engine hosts | met | `scripts/codeo-init.sh` (`tests/init.test.sh`) |
| Existing single-project `codeo` usage, `install.sh`, `codeo update`, and `/codeo:doctor` remain backward compatible and pass Linux & macOS suites | met | `tests/codeo-command*.test.sh`, `tests/serve.test.sh`, `tests/codeo-pool.test.sh`, `tests/install.test.sh`, `tests/gnu-free.test.sh`, plus full Linux + Mac suites in `codeo gate` |

#### Findings

None (all Round 1–2 review findings resolved on `c5aa362`).

**Verdict: clear — forward to `/codeo:close`.**

### Round 2 — 2026-12-24

Graded base: eedbab02c37cf7d09c690fe826a8b96b8dc68458

Graded commit: `2c8ea28`.

#### Commands

- `bash scripts/containers.sh --check`: all 20 managed files `ok`, exit 0.
- `bash tools/shellcheck.sh`: exit 0.
- `bash tests/release.test.sh`: `all cases passed`, exit 0.
- `bash tests/codeo-command-project.test.sh`: `all cases passed`, exit 0.
- `tests/serve-portable.test.sh` on `studio.lan`: `all cases passed`, exit 0.

#### Findings

None.

**Verdict: clear — forward to `/codeo:close`.**

### Round 3 — 2026-12-24

Graded base: eedbab02c37cf7d09c690fe826a8b96b8dc68458

Graded commit: `931514c`.

#### Commands

- `bash tests/owner.test.sh`: `all cases passed`, exit 0.
- `bash tests/env-docs.test.sh`, `tests/home-launch.test.sh`, `tests/host-launch.test.sh`, `tests/quickstart.test.sh`, `tests/script-help.test.sh`, `tests/gh-auth.test.sh`, `tests/ci-workflow.test.sh`, `tests/example.test.sh`: all passed, exit 0.
- `studio.lan` macOS suite (`tests/mac-check.sh`): 23/23 passed.

#### Findings

None.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-24 — round 1: clear on c5aa362 (after 3 independent review passes) · cost: unavailable · time: unavailable
- 2026-12-24 — round 2: clear on 2c8ea28 (gate fixes for release.test.sh and serve.test.sh HOME isolation) · cost: unavailable · time: unavailable
- 2026-12-24 — round 3: clear on 931514c (owner.test.sh helper_parity + 8 doc/launch suites + 23/23 Mac pass) · cost: unavailable · time: unavailable
