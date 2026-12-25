# QC — Issue #597

## Outcome

### Round 1 — 2026-12-25

Graded base: 91286de518218242638c98cca1e89517b62b4e32
Graded head: 4cf21740cb9c279789c60b2b28cf8c4949f2eef5

Independent adversarial review found 5 blocking issues:
1. `codeo-container.sh` `cap_step_tag` ran in command substitution subshells, leaving `cap_step_cur` at 1 on every step.
2. `codeo-container.sh` `cap_step_tot` missed existing-container clone steps.
3. `codeo` lacked a default top-level `EXIT`/`INT`/`TERM` spinner cleanup trap and `pool_holder`/`cmd_update` could leave the cursor hidden or spinner alive.
4. `codeo` `serve_run_with_progress` referenced `local` vars in its `EXIT` trap (unbound variable + leaked temp files on `SIGPIPE`).
5. `tests/ui.test.sh` backgrounded `SIGINT` with `SIG_IGN` inherited and lacked real `codeo-container.sh` and `scripts/gate.sh` behavioral tests.

**Verdict: blocking — route back to `/codeo:implement`.**

### Round 2 — 2026-12-25

Graded base: 91286de518218242638c98cca1e89517b62b4e32
Graded head: 85cb20ed15cc36b51abb6130799533e547fbb61e

All 5 blocking findings and non-blocking improvements verified resolved (`cap_step_start` in-process counter, `prog_trap_default` + `pool_holder`/`cmd_update` trap safety, script-global `serve_outf`/`serve_errf` cleanup, in-process tick caching, `run_step` spinner pause/resume, `cmd_update` summary, and full behavioral tests for `SIGINT`/`SIGTERM`, `codeo-container.sh`, `codeo serve`, `install.sh`, and `scripts/gate.sh`).
No blocking findings remain. Three minor non-blocking notes recorded.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25: Round 1 adversarial review by independent `research` subagent returned `VERDICT: BLOCKING`.
- 2026-12-25: Fixed all findings in commit `85cb20ed`; re-verified `tests/ui.test.sh`, `tests/cmd-mode.test.sh`, `tests/host-launch.test.sh`, `tests/codeo-command-go-done-serve.test.sh`, `tests/codeo-command-update*.test.sh`, `tests/containers.test.sh`, `tests/gnu-free.test.sh`, `tests/shellcheck.test.sh`.
- 2026-12-25: Round 2 independent adversarial review returned `VERDICT: CLEAR`.
