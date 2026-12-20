# Issue #491 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/491 |
| Branch | `fix/491-check-ruleset-claims-under-gate` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Round 1 is graded: not clear. The change does what the plan says and meets criteria 1-5, but the full suite has one new failure the change causes (`env-docs.test.sh`, criterion 6), and fixing it needs a file outside the plan's footprint. Routed back to `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-20 — The review engine was agy alone (`agy` in the invocation); no Claude reviewer was dispatched. agy was sent 120,893 bytes (`criteria.md` 831, `diff.patch` 119,912 with `.codeo` excluded, `description.txt` 150); `repoContext` is false, so no repository tree was sent.

## Outcome

### Round 1 — 2026-12-20

Graded base: 408712eb242449959c6a344776155dff91b38a4f

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0, no merge, no `Behind:` line). `overlap.sh 491` printed nothing (exit 0). `overlap.sh --outside 491` printed nothing (exit 0): no path outside the footprint. No `invariants-extra` or `wiki-rules` overlay (exit 3 each); no `$INVARIANTS` file, no `wiki` module, no `$ENV_RESOURCE`, so step 9 does not apply and this round says nothing about an environment.

#### Scope

`git diff origin/main...HEAD --stat`: 18 files changed, 766 insertions, 83 deletions. `scope.sh origin/main HEAD`:

```
scope: suite shell needed for unclassified paths:
  .codeo/491/implement.md
  .codeo/491/init.md
  .codeo/491/plan.md
  CONTRIBUTING.md
  changelog.d/491.md
suite.shell=true
```

#### Build and suites

- Build: the `shell` suite's `build` is `true`; exit 0.
- Tests: `bash tests/run.sh` (the suite's `test`, whole, because the diff changes `scripts/doctor.sh`, `lib/version.sh` and their tests that criteria 1-4 and 6 depend on) exited 1:

```
=== FAIL: env-docs.test.sh
FAIL case_allowlist_has_no_stale_row: CODEO_PLUGINS_FILE is on tests/env-allow.tsv but is now documented; remove the row
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: env-docs.test.sh review.test.sh
```

- Also run: `CLAUDE_CONFIG_DIR=<dir holding an installed-plugins file naming codeo 0.0.1> bash tests/run.sh doctor-2 doctor-3 version` printed `all cases passed` (exit 0), so the doctor tests do not read a host's installed-plugins file.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Under `local` with a blocking `codeo-claim/**` ruleset, `fail ruleset-claims` and non-zero exit | met | `doctor_gate_local_fails_ruleset_claims_when_a_ruleset_blocks_them` in `tests/doctor-3.test.sh` (passes in the full run); also `doctor_gate_local_claims_fails_when_the_rulesets_cannot_be_read` and `…_fails_without_gh` |
| 2 | Under `local` with no such ruleset, `ok ruleset-claims`, detail not `not checked` | met | live run on this repository (committed `gate.mode` `local`, real `gh`): `ok ruleset-claims: no active branch ruleset blocks codeo-claim/** or codeo-live/**`; `doctor_gate_local_reads_only_the_rulesets_for_claims` |
| 3 | Under `local`, the other six rows stay `ok … not checked, gate.mode is local` | met | the same live run printed `ok ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, each `not checked, gate.mode is local`; `doctor_gate_local_user_github_still_judges_claims` and the `gate_rows` check in `tests/doctor-3.test.sh` |
| 4 | A direct run with an older installed plugin than `plugin.ref` prints the same `plugin-pin` result as `/codeo:doctor` | met | reproduced here: a fake installed-plugins file naming codeo 1.3.0 beside this 1.4.0 checkout printed `fail plugin-pin: this plugin is 1.3.0 but plugin.ref pins 1.4.0; install the pinned release with: …` (doctor exit 1), the line `scripts/doctor.sh:334` prints for both entry points; `doctor_plugin_pin_judges_the_installed_plugin_when_older` and `doctor_plugin_pin_falls_back_to_the_running_tree` |
| 5 | `docs/gate.md`, `docs/release-checklist.md` step 5, `CONTRIBUTING.md` match the new behaviour | met | read in the diff: `docs/gate.md:76`, `docs/release-checklist.md` step 5 and `CONTRIBUTING.md` all say `ruleset-claims` is judged under `local` and the six other rows are not checked; the retired phrases are pinned by `doctor_gate_docs_say_the_committed_mode_decides` (passes). One wording nit, F3 |
| 6 | `bash tests/run.sh` shows no new failure | not met | `env-docs.test.sh` fails, and this change causes it (F1) |

#### Documentation

Every changed behaviour has its page: `docs/gate.md`, `docs/configuration.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/setting-up.md`, plus `changelog.d/491.md`. No added documentation line carries issue-talk (`now`, `no longer`, an issue number). `CODEO_PLUGINS_FILE` is now documented in `docs/troubleshooting.md`, which is what breaks the allow-list (F1). No wiki, no diagrams.

#### Review — agy

`source: agy`, exit 0. Summary: criteria 1-5 met; one blocking finding, two non-blocking.

- A1 (`source: agy`, blocking in agy's words) — "the doctor fixture does not unset `CLAUDE_CONFIG_DIR`". **Rejected, with evidence:** `tests/fixtures/doctor-lib.sh:130` reads `unset CLAUDE_CONFIG_DIR`, and the same line is at 129 on `origin/main`, so the plan's step was already satisfied and needed no diff. The test run above with a hostile `CLAUDE_CONFIG_DIR` passed. Not a finding.
- A2 (`source: agy`, non-blocking) — `docs/gate.md:76` says doctor "does not read the base branch's rulesets", but `read_rulesets` does fetch the rulesets list and each ruleset under `local`; only the base branch's effective-rules read is skipped. Recorded as F3.
- A3 (`source: agy`, non-blocking) — `lib/version.sh:52` matches a user entry with `select(has("projectPath") | not)`, so an entry with an explicit `"projectPath": null` is skipped. Recorded as F4.

#### Findings

- **F1 — blocking, `/codeo:plan`'s.** `tests/env-docs.test.sh` `case_allowlist_has_no_stale_row` fails: `CODEO_PLUGINS_FILE is on tests/env-allow.tsv but is now documented; remove the row`. Root cause (Phase 1): `tests/env-allow.tsv:12` lists `CODEO_PLUGINS_FILE` as an undocumented test seam, and this change documents it in `docs/troubleshooting.md` (the plan's Task 7 does so on purpose), so the row has become stale and the test rejects it. The code does what the plan says; the plan's footprint and tasks omit `tests/env-allow.tsv`, and `overlap.sh --outside` confirms the branch did not touch it. Only a plan round can add the file to the footprint.
- **F2 — non-blocking, not this change's.** `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` gets exit 127, not 15. Root cause (Phase 1): the test puts its own `rm` shim first on `PATH` and the shim `exec`s `command -v rm`; in this shell `command -v rm` is Claude's rm guard (`/workspaces/.claude/rm-guard/…/rm`), which runs "the next `rm` on `PATH`", and that is now the test's own shim, so the call never reaches the real `rm`. The diff touches no `review`/`agy` file. I did not run the file on `origin/main`, so "not new" rests on that cause and the untouched code, not a baseline run. No issue filed (`/codeo:issue` not called); it belongs to the test's authors.
- **F3 — non-blocking, `/codeo:implement`'s (A2).** `docs/gate.md:76` should say doctor "does not read the base branch's rules" as the other pages do. Also left from implement: `docs/skills.md` omits the plan-unavailable `ok` and has one awkward parenthetical; `docs/release-checklist.md` slightly oversells what exit 0 proves; `tests/doctor-2.test.sh` assumes a plain `X.Y.Z` tree version; one comment line in `scripts/doctor.sh` is 131 columns.
- **F4 — non-blocking, `/codeo:implement`'s (A3).** `select(.projectPath == null)` would also accept a user entry that carries `"projectPath": null`. Nothing in the repository writes that form today, so this is hardening only.

**Verdict: back to `/codeo:plan`.**

## Log

- 2026-12-20 — qc round 1: not clear, back to /codeo:plan · cost: codeo 1.4.0 · 34m · opus-5-5 341k in + 1.8M cached / 4k out · sonnet-5-5 502k in + 3.1M cached / 12k out · agy 49k in + 80k cached / 27k out (26k thinking, 2m55s, 1 run) · time: model 29m29s · tools 4m06s · network 0m01s · engineer 0m00s · idle 0m00s · wall 33m36s · on linux-x86_64
