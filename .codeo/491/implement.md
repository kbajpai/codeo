# Issue #491 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/491 |
| Branch | `fix/491-check-ruleset-claims-under-gate` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Done. Round 2 builds plan Tasks 10 and 11 (documentation only), answering qc.md round 1; nothing is open. The next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-20 — **Ruling 1 (deviation from the plan):** the retired-phrase pin of Task 5 Step 1 moved into Task 6 as its first step, so that no commit leaves `doctor_gate_docs_say_the_committed_mode_decides` red between the two tasks (the plan itself said `doctor-3` would stay red after Task 5). The pin and the page edits that satisfy it landed in one commit. Cost if wrong: none.
- 2026-12-20 — **Ruling 2 (deviation from the plan):** plan Task 9 (the full `bash tests/run.sh`, the acceptance-criteria walk, the live `doctor.sh` check) is not run here: this skill leaves the full suites and the acceptance criteria to `/codeo:qc`. A full run that was started was stopped. The per-task proofs did run (`bash tests/run.sh doctor`, `version`, `changelog`, `doctor-3 readme quickstart`) and pass. Cost if wrong: `/codeo:qc` runs it.
- 2026-12-20 — **Ruling 3:** no separate whole-branch review was dispatched; `/codeo:qc` owns the independent code review. One fix wave took the worthwhile Minor findings from the task reviews (one commit, one scoped re-review, approved).
- 2026-12-20 — **Minor findings left, none blocking:** `tests/doctor-2.test.sh` builds `plugin.ref` from the tree's own version and so assumes a plain `X.Y.Z` plugin version (a `-dev` tree would fail cases 1 and 5; the plan states the same assumption); `docs/gate.md` links to `troubleshooting.md` without an anchor; `docs/skills.md` does not repeat the plan-unavailable `ok` that `troubleshooting.md` carries and has one awkward parenthetical; `docs/release-checklist.md` says exit 0 proves only that no ruleset blocks the claim branches, which slightly oversells the plan-unavailable `ok`; the second line of the `plugin-pin` comment in `scripts/doctor.sh` is 131 columns.
- 2026-12-20 — Overlap check against other workflows at the hand-off: nothing printed (`#412` shares three pages, answered in `plan.md` Q4-Q6 as proceed alongside; its sections differ).

## Outcome

**Built** (plan `docs/plans/2026-12-20-doctor-claims-under-local-installed-plugin-pin-491.md`, tasks 1-8 as written except where Notes says otherwise):
- `scripts/doctor.sh`: `read_rulesets` and `judge_claims` extracted; under a committed `gate.mode: local` the fetch guard reads only the rulesets list, the six rows other than `ruleset-claims` print `ok … not checked, gate.mode is local`, and `ruleset-claims` is judged (fail on `gh` missing, on an unreadable read, or on a blocking ruleset; `ok` for GitHub's plan-unavailable 403 only); `plugins_file` moved above `plugin-pin`, which judges the installed codeo plugin's version and falls back to the running tree's.
- `lib/version.sh`: `codeo_installed_version` (project entry before user entry, other projects' entries ignored, prints nothing and returns 1 when none).
- Tests: `tests/doctor-3.test.sh` (local-mode cases rewritten, six added, the retired-phrase pin extended), `tests/doctor-2.test.sh` (six `doctor_plugin_pin_*` cases), `tests/version.test.sh` (installed-version cases), `tests/fixtures/doctor-lib.sh` (the `GH_RULESET_LIST_ERR` stub switch; the fixture already unset `CLAUDE_CONFIG_DIR`). The seven other test files that run `doctor.sh` pass with a hostile installed-plugins file.

**Documentation changed:** `docs/gate.md`, `docs/configuration.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/setting-up.md`, the header comments of `scripts/doctor.sh`, and `changelog.d/491.md`. No wiki page, no unplanned page; no plan gap found.

**Build result:** the configured suite `shell` has `build` `true`; it exits 0. No environment is configured, so no lease and no deploy.

**Deviations from the plan:** Notes, Ruling 1 (pin moved into Task 6) and Ruling 2 (Task 9 left to `/codeo:qc`).

### Round 2

2026-12-20
(send-back from qc.md round 1)

`superpowers:receiving-code-review` applied before any edit: F1 reproduced on the merged tree (`bash tests/run.sh env-docs` fails with `CODEO_PLUGINS_FILE is on tests/env-allow.tsv but is now documented`) and F3's phrase confirmed at `docs/gate.md:76`; both held. F2 (`review.test.sh` exit 127, Claude's `rm` guard) and F4 are not this round's work (the plan's constraints say so). `sync-main.sh` merged `origin/main` (1 commit, #412) and printed `also changed on main: docs/configuration.md`, `docs/skills.md`, `docs/troubleshooting.md`; the two edits here touch none of #412's sections, and the merge had no conflict.

**Built** (plan `docs/plans/2026-12-20-doctor-claims-under-local-installed-plugin-pin-491-round-2.md`, Tasks 10 and 11 as written):
- Task 10, `61a14b3`: `docs/troubleshooting.md`'s `plugin-pin` entry lists the installed-plugins file as `$CLAUDE_CONFIG_DIR/plugins/installed_plugins.json`, else `~/.claude/plugins/installed_plugins.json`, without `CODEO_PLUGINS_FILE`; `tests/env-allow.tsv` is untouched, its row stays.
- Task 11, `20386aa`: `docs/gate.md:76` says `/codeo:doctor` does not read the base branch's *rules* (was *rulesets*); line 51 is unchanged, as the plan says.

**Documentation pages changed:** `docs/troubleshooting.md`, `docs/gate.md`. Each task's proof ran before its commit: `bash tests/run.sh env-docs doctor-3 readme quickstart` and `bash tests/run.sh doctor-3 readme`, both exit 0 ("all cases passed"). Each task passed a sonnet spec and quality review with no findings.

**Build result:** the configured suite `shell` has `build` `true`; it exits 0. No environment is configured.

**Deviations from the plan:** none. No whole-branch final review was dispatched (`/codeo:qc` grades the whole change). The full suite, the acceptance criteria and the independent review are left to `/codeo:qc`.

## Log

- 2026-12-20 — implemented: plan tasks 1-8, fix wave, build ok · cost: codeo 1.4.0 · 48m · sonnet-5-5 896k in + 23.2M cached / 113k out · time: model 47m19s · tools 0m09s · network 0m07s · engineer 0m00s · idle 0m00s · wall 47m35s · on linux-x86_64
- 2026-12-20 — implemented round 2: plan Tasks 10-11, build ok · cost: codeo 1.4.0 · 9m · sonnet-5-5 199k in + 5.7M cached / 17k out · time: model 4m58s · tools 0m11s · network 0m04s · engineer 4m12s · idle 0m00s · wall 9m25s · on linux-x86_64
