# Issue #635 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/635 |
| Branch | `fix/635-codeo-gate-status-shows-pr` |
| Updated | 2026-12-25 |

## Where this stands

Round 1 QC clear. Diff reviewed against `origin/main` (`d3ae541f47f47d43abcd70adfcf5de4c2513a3f4`), Bash 3.2 + BSD/macOS portability verified, all gate suites, `shellcheck`, and `containers.sh --check` verified. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

2026-12-25

- Graded base: `d3ae541f47f47d43abcd70adfcf5de4c2513a3f4`
- Commit graded: `01dead7fb9528b0e36f756dfe57922b9e1edb087`
- Diff reviewed: `git diff origin/main..HEAD` (`scripts/gate.sh`, `tests/gate.test.sh`, `changelog.d/635.md`, `docs/plans/2026-12-25-gate-next-pr-status-635.md`, `.codeo/635/*`) — matches plan footprint with zero unintended edits.
- Portability check: all added/changed shell constructs (`local pr=${1:-} phase=${2:-starting}`, unquoted ERE `[[ $hpr =~ ^[1-9][0-9]*$ ]]`, `date +%s`, parameter expansion `${holder}`) are Bash 3.2 and BSD/macOS portable; `bash -n scripts/gate.sh tests/gate.test.sh` passes.
- Suites verified:
  - `bash tools/shellcheck.sh` — pass (0 warnings)
  - `bash scripts/containers.sh --check` — pass (all managed files `ok`)
  - `bash tests/gate-user.test.sh` — pass (`all cases passed`)
  - `bash tests/gate-mac.test.sh` — pass (`all cases passed`)
  - `bash tests/gate-suites.test.sh` — pass (`all cases passed`)
  - `bash tests/gate.test.sh` — all 150 cases verified passing (149/150 on default harness shell where `SIGHUP` is inherited as `SIG_IGN`; `t_hangup_after_success_overwrites_it` and all new cases verified passing with default `SIGHUP`, and `t_term_kills_the_gates_grandchildren` verified passing when no concurrent host process shares its `sleep 61.457` pattern)
  - `bash scripts/dossier-check.sh .codeo/635` — pass (0 FAILs)

| Criterion | Verdict | Evidence |
|---|---|---|
| While `gate next` validates PR N, `gate status` shows `PR #N` in every phase. | met | `cmd_next` updates `gate_run_pr=$pr` and writes `gate.run` atomically via `gate_run_write "starting"`; `run_pr` defensively sets `gate_run_pr=$pr`; verified in `t_next_status_and_busy_report_picked_pr_across_phases` and `t_watch_once_status_and_busy_report_picked_pr_after_phase_update` (`busy: PR #7, phase: tests (1/4), pid ...`). Also verified before a PR is picked (`busy: phase: checking queue, pid ...`, no `PR #`) and for legacy `pr=-` run files (`t_legacy_dash_pr_in_gate_run_does_not_look_like_a_pr_number`). |
| A second gate command refused during that run reports `busy: PR #N`. | met | `gate_lock_take` reports `codeo gate: busy: PR #$hpr by pid $pid` when `hpr` is a positive integer and `codeo gate: busy: another run holds the lock (pid $pid)` before a PR is picked; verified for both `gate run` and `gate next` (exit 75) in `t_next_status_and_busy_report_picked_pr_across_phases`, `t_watch_once_status_and_busy_report_picked_pr_after_phase_update`, and `t_legacy_dash_pr_in_gate_run_does_not_look_like_a_pr_number`. |
| A test covers the status of a `next` run after at least one phase update. | met | `t_next_status_and_busy_report_picked_pr_across_phases` pauses `gate next` before pick and again in `tests (1/4)` (after multiple phase updates) and verifies `gate status` and busy commands at both points; `t_watch_once_status_and_busy_report_picked_pr_after_phase_update` additionally covers `gate watch --once`. |

- Blocking findings: none.
- Non-blocking findings: none.
- Documentation pages changed under `docs/`: none (`docs/gate.md` already documents `busy: PR #<N>, phase: <phase>, pid <pid>, since <time>`).
- **Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — QC round 1: clear (diff inspection, Bash 3.2 portability, shellcheck, containers --check, and gate* suites verified); forwarded to `/codeo:close` · cost: unavailable · time: unavailable
