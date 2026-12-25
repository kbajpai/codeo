# QC — #601

## Outcome

### Round 2 — 2026-12-25

Graded base: 16e906e7f115b7cf5dc747718611995eeeca442c
Graded head: 3449245ff2df578dc28da3b3d72ce1dc753957cd

- Round 1 independent adversarial review (`0ec418d`) returned **BLOCKING** with two blocking findings (ephemeral probe container inheriting `codeo.owner` from `$home_image` and inflating `local`'s `CONTAINERS` count by +1; Bash 4.2 `${*: -1}` slice in `tests/serve-hosts.test.sh` docker stub crashing under macOS `/bin/bash` 3.2) and four non-blocking polish items.
- Round 2 (`3449245`) resolved both blocking findings (`do_info()` filters by both `label=codeo.owner` and `label=codeo.kind`, `cmd_hosts()` clears `codeo.owner` via `--label codeo.owner=`, and `tests/serve-hosts.test.sh` uses `${!#}`) and all four non-blocking items, re-stamped and re-rendered templates, and passed all verification checks (`scripts/containers.sh --check`, `tools/shellcheck.sh`, `/bin/bash -n`, `tests/serve-hosts.test.sh`, `tests/serve.test.sh`, `tests/codeo-pool.test.sh`, `tests/codeo-help.test.sh`, `tests/gnu-free.test.sh`, and affected suites).
- Independent adversarial reviewer verified `0ec418d..3449245` and returned `VERDICT: CLEAR`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

### Round 1 — 2026-12-25
- Graded head: `0ec418dcbef914805728d9136c469b09b6fdacd9`
- Blocking #1: `do_info()` filtered only `label=codeo.owner`, so the ephemeral probe container created from `$home_image` would self-count on `local`.
- Blocking #2: `tests/serve-hosts.test.sh` stub `docker` used `${*: -1}` under `#!/bin/bash` (fails on macOS Bash 3.2).
- Non-blocking #1–#4: `-r` readability check on serve volume key/known_hosts + empty `$probe_out` fallback, POSIX/BSD `sed` early-quit for `CODEO_VERSION`, `</dev/null` on background `probe_one`, and expanded test coverage (`probe_run_fail`, ASCII TTY fallback, `CODEO_PROGRESS=1` non-TTY).

### Round 2 — 2026-12-25
- Graded head: `3449245ff2df578dc28da3b3d72ce1dc753957cd`
- All blocking and non-blocking items fixed, templates re-stamped (`codeo-pool.sh: 43`, `codeo-serve.sh: 74`), rendered, linted, and tested.
- Independent reviewer confirmed `VERDICT: CLEAR`.
