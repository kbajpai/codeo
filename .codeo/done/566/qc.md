# Issue #566 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/566 |
| Branch | `feat/566-enforce-local-codeo-gate-results` |
| Updated | 2026-12-23 |

## Where this stands

Round 1 is graded: clear. Next is `/codeo:close`.

## Questions

### Q1 — Overlap with #568 (`feat/568-wire-single-engine-host-modes`, kbajpai, step `plan`): how do the two proceed?

**Why it matters:** #568's footprint claims `docs/**` and `tests/**`, which cover files this branch has changed. `overlap.sh` prints, for #568: `docs/configuration.md`, `docs/gate.md`, `docs/handoff.md`, `docs/release-checklist.md`, `docs/troubleshooting.md`, `tests/fixtures/gate-lib.sh`, `tests/gate.test.sh`. Its pushed branch has changed none of them; a trial merge of it into this branch has no conflict. The plan's Q7 answered *proceed and coordinate* for the same two globs.
**Options:** proceed and coordinate (recommended) · sequence after #568 · re-scope.

**Answer:**
Proceed and coordinate _(The engineer's words, "proceed and coordinate", given in the conversation on 2026-12-23 for Q1 and Q2 and copied here.)_

### Q2 — Overlap with #572 (`feat/572-mac-check-runs-no-codeo`, kbajpai, step `close`): how do the two proceed?

**Why it matters:** #572 is graded clear and at `/codeo:close`, so it may merge first. `overlap.sh` prints, for #572: `CONTRIBUTING.md`, `changelog.d/566.md`, `docs/gate.md`, `glob:CONTRIBUTING.md`, `glob:changelog.d/**`, `glob:docs/gate.md`. Both branches change `CONTRIBUTING.md` and `docs/gate.md`; each has its own changelog fragment. A trial merge of its pushed branch into this one has no conflict. #572's own footprint already reads `beside #566 — glob:docs/gate.md, glob:CONTRIBUTING.md (Q4)`.
**Options:** proceed and coordinate (recommended) · sequence after #572 (grade once it has merged, so this round's base already contains it) · re-scope.

**Answer:**
Proceed and coordinate _(The engineer's words, "proceed and coordinate", given in the conversation on 2026-12-23 for Q1 and Q2 and copied here.)_

## Notes

- Later work, not filed: the four non-blocking findings F1-F4 of round 1.

- `sync-main.sh` exit 0: `sync-main: merged origin/main (1 commit(s))`, `sync-main: also changed on main: docs/troubleshooting.md`. The merge base after it is e51765d7847d23296fa8f4710a00510e33da8195.
- `overlap.sh --outside 566`: exit 0, nothing printed.
- `scope.sh origin/main HEAD`: `suite.shell=true`.

## Outcome

### Round 1 — 2026-12-23

Graded base: e51765d7847d23296fa8f4710a00510e33da8195
Behind: merged 1 commit(s) from origin/main before grading

Graded head: `42a487c`. `also changed on main: docs/troubleshooting.md`: re-checked in the branch diff; the `codeo/gate` entry and the `ruleset-*` and `gate` entries read correctly on the merged page. Both overlaps are settled by Q1 and Q2.

#### Commands

- `scope.sh origin/main HEAD`: `suite.shell=true`.
- Build (`shell` suite, `true`): exit 0.
- `bash tests/run.sh`: `all cases passed`, `run-exit=0`.
- `bash scripts/containers.sh --check`: every line `containers: ok …`, exit 0.
- `bash tools/shellcheck.sh`: no output, exit 0.
- `bash tests/mac-check.sh`: `all cases passed`, `mac-check: suites ok (280s)`, exit 0.
- `bash tools/rulesets.sh check` (read-only): `rulesets: codeo-gate: not found live`, exit 1, as expected before the ruleset is turned on. No `apply` was run.
- `overlap.sh --outside 566`: nothing printed, exit 0.

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| An unpassed head cannot be merged while the ruleset is active; labels do not help | met — by reading; not exercised live, activation is out of scope | `.github/rulesets/codeo-gate.json` requires `codeo/gate` on `~DEFAULT_BRANCH` with `bypass_actors: []`; a status belongs to one SHA, and no label is part of the rule |
| `pending` at start, `failure` on a failed gate, `success` only after the re-check, just before merging | met | `tests/gate.test.sh`: `t_green_run_posts_pending_then_success_before_the_merge`, `t_no_merge_never_posts_success`, `t_success_write_failure_exit_4_nothing_merged`, `t_merge_head_moved_overwrites_success`, `t_main_moving_during_a_merge_retry_stops_the_merge`; `next` and `watch` share `run_pr` and its exit trap |
| `--dry-run` writes no status | met | `t_dry_run_posts_no_status`; `gate_status` returns early when the run owns no head |
| `rulesets.sh check` / `apply` supports and validates the ruleset | met | `tests/rulesets.test.sh`; the live `check` above names the missing ruleset (see F2) |
| The docs say how to switch between `local` and `github` | met | `docs/gate.md`, *Switching the repository between local and github* |
| The four check commands pass | met | the commands above |

#### Documentation

`docs/gate.md`, `docs/troubleshooting.md`, `docs/configuration.md`, `docs/handoff.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, the release skill and `changelog.d/566.md` describe what the code does, apart from F1 and F4. The project has no wiki rules or invariants file.

#### Review

Independent reviewer (opus), given the acceptance criteria and the diff only: ready to merge, no critical or important issues, four minor ones. It reproduced F1 in a scratch copy and confirmed F2 against the script's own `jq`; this pass did not re-run either.

#### Findings

- **F1, non-blocking, `/codeo:implement`.** A signal during a `gh pr merge` that succeeds posts `error` "run stopped before the merge; not merged" on a merged head (`scripts/gate.sh`, `gate_cleanup`), which also contradicts `docs/gate.md`. No test covers a merge that lands. Nothing unsafe is merged.
- **F2, non-blocking, `/codeo:plan`.** `tools/rulesets.sh check` accepts extra live keys and elements, so a `codeo-gate` edited by hand to pin an app id or require another context still passes. `apply` repairs it.
- **F3, non-blocking, `/codeo:plan`.** A token that cannot write statuses is only a warning at `pending`; the run does all the gates, then exits 4 at `success`, and is retried.
- **F4, non-blocking, `/codeo:plan`.** `success` stays on a merged head, so the same SHA would be mergeable by hand again after a revert; `docs/gate.md`, *Known limit*, does not say so.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-23 — round 1: Q1-Q2 raised · cost: codeo 1.7.0 · 1m · opus-5-6 183k in + 601k cached / 4k out · time: model 0m31s · tools 0m20s · network 0m01s · engineer 0m00s · idle 0m00s · wall 0m52s · on linux-x86_64
- 2026-12-23 — round 1: graded clear, F1-F4 non-blocking · cost: codeo 1.7.0 · 24m · opus-5-6 317k in + 1.5M cached / 18k out · sonnet-5-6 238k in + 2.4M cached / 9k out · time: model 20m53s · tools 2m24s · network 0m18s · engineer 0m44s · idle 0m00s · wall 24m19s · on linux-x86_64
