# Issue #417 — init

| | |
|---|---|
| Issue | [#417](https://github.com/kbajpai/codeo/issues/417) |
| Branch | `fix/417-fix-codeo-doctor-bugs-claude` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Initialized. Branch `fix/417-fix-codeo-doctor-bugs-claude` off `main` at `421fced6884f05610757a413ff5620ee15bf8a5c`. Nothing is open. Next is `/codeo:plan`, in the issue's container; read this file first rather than re-fetching the issue.

## Questions

None.

## Notes

- 2026-12-14 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/417 — Fix /codeo:doctor bugs (CLAUDE_CONFIG_DIR, array collisions, review.agy errors, suite env prefix) and improve speed and UX |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/417-fix-codeo-doctor-bugs-claude` off `main` at `421fced6884f05610757a413ff5620ee15bf8a5c` |
| Board | Ready → In progress |

**Problem.** An audit of `/codeo:doctor` (`scripts/doctor.sh`, `skills/doctor/SKILL.md`) found five bugs: the `superpowers` check ignores `$CLAUDE_CONFIG_DIR` (so in dev containers it prints `cannot verify` and passes silently even when the plugin is missing); array and scalar variables share names (`bad`, `known`, `files`, SC2178/SC2128); invalid `review.agy.*` settings are swallowed by `2>/dev/null`; `--help` and `-h` are unsupported; and a suite command with a leading `KEY=VAL` (for example `CI=1 pytest`) fails `command -v`. It also lacks a git identity check and a bounded home-container host-service check, runs about ten network probes serially (about 13 s), shows informational rows with the same `✅` as verified passes, and the skill hardcodes its row counts and reads the full `docs/handoff.md` on `sonnet`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With `CLAUDE_CONFIG_DIR` pointing to a custom directory containing `plugins/installed_plugins.json` (as in dev containers), `doctor.sh` verifies `superpowers` (`installed` vs `not installed`) instead of printing `cannot verify`.
- [ ] `shellcheck -S warning scripts/doctor.sh` reports zero warnings (no `SC2178`/`SC2128` array/scalar collisions).
- [ ] A malformed `review.agy.*` setting (e.g. `"timeout": "90"`) causes `doctor.sh` to report a failure naming `review.sh settings`'s diagnostic instead of silently passing.
- [ ] `bash scripts/doctor.sh --help` and `-h` print help on stdout and exit 0.
- [ ] A suite command prefixed with one or more `KEY=VAL` assignments (e.g. `CI=1 bash tests/run.sh`) resolves the executable word (`bash`) rather than failing on `CI=1`.
- [ ] `doctor.sh` checks git identity (`user.name` and `user.email`), and inside a home container with `~/.config/codeo-serve` reports host-service/pool reachability under a bounded timeout.
- [ ] Independent network checks run faster (parallelized and/or `--offline` supported) without breaking deterministic output ordering, and informational/unverified rows are visually distinguished from verified `✅` passes while keeping exit 0 for informational rows.
- [ ] `skills/doctor/SKILL.md` no longer hardcodes exact row counts and trims unnecessary token overhead, and `docs/skills.md`, `docs/troubleshooting.md`, `tests/doctor.test.sh`, and `bash tests/run.sh` pass cleanly.

**Out of scope.** The `qc-verdict` Actions policy check row (#410); replacing `command -v timeout` with `codeo_timeout_bin` (#367) and a pure-bash timeout fallback (#386); CI-wide `shellcheck` setup (#366).

**Open at intake.** Both are for `/codeo:plan`: (1) whether the informational/unverified marker in `--markdown` uses `ℹ️` or `⚠️`, keeping plain-text `ok` unchanged for anything parsing `ok <check>:`; (2) whether `/codeo:doctor` switches to `model: haiku` or stays on `sonnet` with the closing block inlined, aligned with #416. The issue also leaves the speed-up approach (parallel probes versus `--offline`) to the plan.

## Log

- 2026-12-14 — initialized: branch fix/417-fix-codeo-doctor-bugs-claude off main at 421fced6884f05610757a413ff5620ee15bf8a5c · cost: codeo 1.1.1 · 0m · sonnet-5-5 334k in + 990k cached / 3k out · time: model 0m27s · tools 0m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m32s · on linux-x86_64
