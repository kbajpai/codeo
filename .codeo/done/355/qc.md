# Issue #355 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/355 |
| Branch | `fix/355-fix-review-sh-status-reporting` |
| Updated | 2026-12-12 |

## Where this stands

Round 1 is clear: forward to `/codeo:close`. No shared environment is configured, so there is no lease to release.

## Questions

None.

## Notes

- 2026-12-12 — later work, not filed: `/codeo:doctor` can hang on a machine with neither `timeout` nor `gtimeout` (stock macOS) if `agy usage` stalls, because both doctor's call to `review.sh status` and the probe inside it run unbounded. A pure-bash fallback bound (background the probe, kill it after N seconds) would remove it. Out of scope for #355, whose Key Requirements ask for an unbounded `status`; file it with `/codeo:issue`.

## Outcome

### Round 1 — 2026-12-12

Graded base: 193c57a9b96ec44790e202cda76213f83556b5cb

Reviewed by Claude only (no agy cue). The pass was restarted once after the session ended mid-run. The suite and the review were run again on the same HEAD, `4cff42f`.

**Commands and output.**
- `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0).
- `overlap.sh 355` → nothing (exit 0). `overlap.sh --outside 355` → nothing (exit 0).
- `scope.sh origin/main HEAD` → `suite.shell=true` (the dossiers and `changelog.d/355.md` are unclassified paths, which need the suite).
- Build: the `shell` suite's `build` is `true` → exit 0.
- Suite: `bash tests/run.sh` (112 test files) → `all cases passed`, exit 0, `real 9m17.679s`.
- `shellcheck` on each touched file, counted against the base revision as notes (`In …` blocks), base→head: `lib/env.sh` 0→0, `scripts/review.sh` 1→1, `scripts/doctor.sh` 14→14, `tests/env.test.sh` 2→3, `tests/review.test.sh` 4→4, `tests/doctor.test.sh` 11→11, `tests/review-docs.test.sh` 13→13, `tests/fixtures/stub-timeout.sh` new→0. The one added note is an SC1091 (info) on the new `source` line in `tests/env.test.sh`, the same note `tests/review.test.sh:21` already carries for the same line and directive.
- Overlays: `qc invariants-extra` and `qc wiki-rules` exit 3 (none). No invariants file is configured, no wiki module, no shared environment.

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| No `timeout`/`gtimeout`, stub exits 0 → `sign-in=yes` | met | `status_without_a_timeout_binary_reads_the_probe` (tests/review.test.sh), passing in the full run |
| No timeout binary, stub exits 1 → `sign-in=no` | met | same case, `AGY_STUB_MODE=not-signed-in` |
| Only `gtimeout`: `status`, `run` and doctor's `agy` check use it; doctor reports `sign-in yes` | met | `status_uses_gtimeout_when_timeout_is_absent`, `run_uses_gtimeout_when_timeout_is_absent` (tests/review.test.sh), `doctor_agy_uses_gtimeout_when_timeout_is_absent` (tests/doctor.test.sh): each asserts the logged `gtimeout` argv |
| `timeout` on `PATH`: unchanged, `sign-in=unknown` on 124 | met | `status_prefers_timeout_and_keeps_unknown_on_124`; the existing `run_*` and `status_*` cases pass unchanged |
| `bash tests/run.sh` passes with new cases; `shellcheck` clean | met | `all cases passed` above. No shellcheck warning or error is added; the one added info note matches the project's existing convention (finding F3) |

**Documentation.** `docs/review-engine.md` (the flow paragraph, Settings and the Limits bullet "A signed-out agy waits") and the `agy` row in `docs/troubleshooting.md` describe the order `timeout`, then `gtimeout`, then no bound, which matches `lib/env.sh` `codeo_timeout_bin` and its three callers. They are written in the present tense, with no issue numbers and no "now". `tests/review-docs.test.sh` pins the new wording and refuses the old phrase. `changelog.d/355.md` follows `changelog.d/357.md`'s form.

**Review.** The independent reviewer (opus) found no Critical or Important issue and answered "Ready to merge? Yes". Its minor notes are F1-F3.

**Findings.**
- F1 — non-blocking, `/codeo:plan`'s (the plan follows the issue's requirement for an unbounded `status`). With neither binary, `/codeo:doctor`'s call to `review.sh status` and the `agy usage` probe inside it both run unbounded (`scripts/doctor.sh:790-793`, `scripts/review.sh:150-152`). A stalled probe would now hang doctor on stock macOS, where it used to fail at once with 127. It is recorded under Notes as later work for `/codeo:issue`.
- F2 — non-blocking, `/codeo:implement`'s. `docs/review-engine.md:207` reads "for 20 seconds and unbounded when neither is on the `PATH`". It is accurate but awkward, and it leaves out the 5-second kill grace.
- F3 — non-blocking, `/codeo:implement`'s. The new SC1091 info note on `tests/env.test.sh:35` appears when shellcheck runs from the repository root. `tests/review.test.sh` has the same note for the same line.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-12 — round 1: clear · cost: codeo 1.1.1 · 20m · opus-5-5 359k in + 5.6M cached / 18k out ·  · time: model 10m22s · tools 1m17s · network 0m00s · engineer 8m03s · idle 0m00s · wall 19m42s · on linux-x86_64
