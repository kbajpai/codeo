# Issue #473 — issue

| | |
|---|---|
| Draft | `new-gate-real-hardware-defects.kbajpai` |
| Updated | 2026-12-18 |

## Where this stands

The engineer supplied a complete draft: four `codeo gate` defects from the first live Linux + Mac Studio dry-run (PR #472), with reproduction steps and acceptance criteria. No duplicate exists: the searches for gate timezone, SIGINT, `ANTIGRAVITY_CSRF_TOKEN`, `CODEO_SBX` and the shellcheck pin found only #457, which this follows up, and closed release issues. Phase 1 of systematic-debugging on `origin/main` (289d3e41) confirmed defects 2, 3 and 4 in the code. Defect 1 is located correctly but not reproduced, because this host is UTC. The draft is at the review gate.

## Questions

None. The engineer's draft settles the scope and the criteria. What nobody can answer yet is in the draft's open questions.

## Notes

### Phase 1 evidence (2026-12-18, `origin/main` 289d3e41, bash 5.3.9, UTC host)

- **Defect 1.** `gate_when()` at `scripts/gate.sh:1115-1118` is `local TZ=UTC; printf '%(%Y-%m-%dT%H:%M:%SZ)T' "$1"`, as reported. Every case tried printed `1970-01-01T00:00:01Z`: `TZ` unset; `TZ=America/New_York` unexported; exported; and exported then `export -n`. `/etc/localtime` here is `Etc/UTC`, and `unshare` to bind-mount a New York zone was refused, so the reporter's case (no `TZ`, non-UTC `/etc/localtime`) could not be tried. Recorded in the draft as an open question.
- **Defect 2.** `scripts/gate.sh:459` is `(cd "$dir" && exec setsid --wait "$@") > "$log" 2>&1 9>&- &`. A background job of a non-interactive `bash` shows `SigIgn: 0000000000000006` (SIGINT and SIGQUIT), through `setsid --wait` too. `bash -c 'trap "exit 130" INT; kill -INT $$; sleep; exit 0'` exits 0 when started from that background job and 130 in the foreground. Reproduced.
- **Defect 3.** `tests/run.sh:20` unsets only `CODEO_GOLDEN_DIR`. `cm_run()` at `tests/fixtures/codeo-command-lib.sh:194` uses `env -i` but forwards `${CODEO_SBX:+CODEO_SBX=…}` from the caller. `scripts/doctor.sh` reads `CODEO_GATE_MAC_HOST`, and the `doctor.test.sh` gate cases that do not set it inherit the host's. `agy_env_strip` in `scripts/review.sh:129-137` removes `OLDPWD`, `GH_TOKEN`, `GITHUB_TOKEN`, `GH_ENTERPRISE_TOKEN`, `GITHUB_ENTERPRISE_TOKEN` and `CODEO_*`/`CLAUDE_*`/`ANTHROPIC_*` only. `pr_strips_the_environment` asserts no line containing `TOKEN` in agy's environment, so any other host `*TOKEN*` fails it. Confirmed by reading.
- **Defect 4.** `tools/shellcheck.sh:23` pins `0.11.0`. `gate.sh:645` checks only `command -v shellcheck`. `doctor.sh:887` checks only that `shellcheck` is found. Confirmed by reading.

## Draft

**Title:** Fix real-hardware defects in `codeo gate` (and test/review env isolation) found on the first live Linux + Mac Studio dry-run

**Issue Type:** none (the repository has no Issue Types)

**Labels:** `bug`, `agy`

**Priority:** `priority: high`, by the rubric's `high` line: the defects affect normal use of `codeo gate` with no acceptable workaround. Under the gate, every PR fails the four SIGINT suites whatever the host's environment.

**Body:** as presented at the gate: `/tmp/claude-1000/s/635329261056/scratchpad/i-gate/body-with-section.md`. Description (four defects, observed and expected, causes), Motivation / Context, Key Requirements, the engineer's six Acceptance Criteria verbatim, Out of Scope (CI environment; the gate installing `shellcheck`), Open questions (defect 1 not reproduced; `ANTIGRAVITY_*` needs of a headless agy; where isolation belongs), Reference, and the start section.

## Outcome

Filed as #473: https://github.com/kbajpai/codeo/issues/473 (bug, agy, priority: high).

## Log

- 2026-12-18 — drafted from the engineer's write-up; Phase 1 evidence recorded; at the review gate.
- 2026-12-18 — approved by the engineer and filed as #473.
