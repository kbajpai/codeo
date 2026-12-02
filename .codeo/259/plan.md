# Issue #259 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/259 |
| Branch | `fix/259-doctor-s-containers-check-cannot` |
| Updated | 2026-12-02 |

## Where this stands

Round 2, after `qc.md` round 1 sent the change back. Q4-Q6 are answered and the round-2 plan (`docs/plans/2026-12-02-container-template-stamps-259-round-2.md`, approved) is written; the footprint covers the branch. Next is `/codeo:implement`, which builds its four tasks; commit the plan file first.

## Questions

### Q1 — What is the stamp: a per-file template revision number, or the plugin's version?

**Why it matters:** the issue calls it a "template-version stamp" that "extends the #200/#253 version stamp", which reads as the plugin version (`1.0.14`). That value cannot meet the first acceptance criterion in the very case the issue reports. In #196, `main` carried #258's template changes while `.claude-plugin/plugin.json` on `main` still said `1.0.14`, because the version only moves in the release PR. Files rendered from `main` would be stamped `1.0.14`, the cached plugin's templates are `1.0.14`, the stamps are equal, and doctor would call the files "locally edited" instead of "newer". The stamp has to change when a template changes, not when a release is cut.

**Options:**

- **A. A revision number per managed file, written in the template source (my recommendation).** Each managed template carries one line near its top, `# codeo-template: 7` (`.\" codeo-template: 7` in `codeo.1`), and so does each generic script under `.devcontainer/scripts/`, which is copied as it is. `containers.sh` adds nothing at render time: the line travels with the file. Comparison is integer against integer for the same path: lower is older, higher is newer, equal with different bytes is locally edited, no stamp line is older (a file rendered before this change). A manifest, `templates/containers.manifest` (`<path> <revision> <sha256>` per managed file), and a test hold the rule that a changed template has a bumped number: the test fails when a file's hash differs from the manifest's, and a new `containers.sh --stamp` bumps the changed files' numbers and rewrites the manifest. Two branches that change different templates do not collide; two that change the same template conflict in git on that template anyway. Cost: one extra command (`--stamp`) for whoever edits a template, enforced by the suite.
- **B. One revision number for the whole template set.** Same idea with a single `templates/containers/REVISION`. Simpler to read, but two parallel branches that each bump 7 to 8 merge cleanly into one "8" that stands for two different contents, and this repository runs issues in parallel as a rule.
- **C. The plugin version, and `main` moves to the next version right after every release.** No manifest and no `--stamp`, but it changes the release process (`plugin.json`, both `CODEO_VERSION` copies, the `.TH` lines and the version tests move twice per release), every template change between two releases still shares one stamp, and `plugin-pin` semantics for a checkout of `main` need a look.

**Answer:**
A. A revision number per managed file, written in the template source (`# codeo-template: N`), with `templates/containers.manifest` and a test that a changed template has a bumped number. (Engineer, 2026-12-01: "Go with your picks", the recommended option; recorded by the skill.)

### Q2 — The CI guard: is the existing test enough, or do you want a step of its own?

**Why it matters:** the fifth criterion, "CI fails when a rendered copy in this repo differs from the HEAD template", is already true today. `tests/containers.test.sh` has the case `codeos_own_files_match_their_templates`, which runs `containers.sh --check` from the repository root; `lib/env.sh` sets `CODEO_PLUGIN_ROOT` from the script's own location (an exported value is overwritten), so the check is against HEAD's templates, and the required `tests` job runs it. What the issue asks for exists; the choice is how visible it is.

**Options:**

- **A. Keep the existing case, and add a named step to the `tests` job (my recommendation):** `Check the rendered container files against the templates`, running `bash scripts/containers.sh --check` before the suite, so a red run names the cause on its first line. It stays inside the required check `tests`; no ruleset change.
- **B. Keep the existing case only**, and have the plan record that it already satisfies the criterion (plus the new manifest check from Q1, which the suite runs too).
- **C. A separate job.** It would not be a required check until the ruleset is edited by hand, so I do not recommend it.

**Answer:**
A. Keep the existing case and add a named step to the `tests` job. (Engineer, 2026-12-01: "Go with your picks", the recommended option; recorded by the skill.)

### Q3 — When `--force` meets a newer file among older ones, does it write nothing at all, or refresh the rest?

**Why it matters:** the criterion says `--force` "exits non-zero and writes nothing over a newer-stamped file". With every file newer the two readings agree. With a mix (one file newer, others older or edited) they differ, and the choice shapes the loop in `containers.sh`.

**Options:**

- **A. All or nothing (my recommendation):** a first pass classifies every managed file; if any is newer and `--allow-downgrade` was not given, `--force` prints one `containers: newer <path>` line per such file and one line naming `plugin.ref` and `--allow-downgrade`, writes no file, and exits 1. A half-refreshed set of scripts that call each other is the state I most want to avoid.
- **B. Per file:** refresh the older and edited ones, leave the newer ones, exit 1.

**Answer:**
A. All or nothing: any newer file without `--allow-downgrade` refuses the whole `--force`. (Engineer, 2026-12-01: "Go with your picks", the recommended option; recorded by the skill.)

### Q4 — How does this repository's own check treat a copy stamped newer than its template?

**Why it matters:** `qc.md` round 1, F1 (blocking). `containers.sh --check` exits 0 when the only differing files are `newer`, which is right for a project ahead of its pinned plugin. In this repository the templates at HEAD are the newest there are, so a `newer` copy here is always drift, and both the CI step and `codeos_own_files_match_their_templates` let it through (stamp 2 plus an injected line: exit 0). The fifth acceptance criterion is not met until one of these closes it.

**Options:**

- **A. `--check` fails on `newer` when the project it checks is the plugin's own checkout (my recommendation).** `containers.sh` compares `CODEO_PROJECT_ROOT` with `CODEO_PLUGIN_ROOT`; when they are the same directory, a `newer` file counts as a difference (exit 1) and one stderr line says why: the templates here are the source, so run `containers.sh --stamp` if the template changed, or `containers.sh --force --allow-downgrade` to restore the copy. The CI step and the own-files test stay as they are and start failing on the case; nothing can forget to pass a flag. `--force` in this checkout is unchanged (it already refuses a newer file). A new test builds a scratch plugin checkout (a copy of the scripts, `lib/` and templates in a git repository with a config), bumps one copy's stamp, and expects exit 1; the existing project-ahead-of-plugin test still expects exit 0.
- **B. A `--strict` flag on `--check`**, passed by the CI step and the own-files test. Explicit, but it is a second spelling to keep in step in two places, and a contributor running the plain `--check` locally still sees exit 0 on drift.
- **C. No change to `containers.sh`; the CI step and the test fail on any output line that is not `containers: ok`.** Smallest code change, but the rule lives in two shell snippets instead of the script, and `--check` itself keeps exiting 0 on drift in this repository.

**Answer:**
A. `--check` fails on `newer` when the project it checks is the plugin's own checkout. (Engineer, 2026-12-02: "Go with your picks", the recommended option; recorded by the skill.)

### Q5 — Which of round 1's non-blocking findings go into this round's plan?

**Why it matters:** the round exists for F1, F2 and the footprint (F7). F3-F6 do not block the merge; each one folded in is a small task now, and each one left out is a loose end for `/codeo:triage`.

**Options:**

- **A. Fold in F3, F4 and F5; leave F6 (my recommendation).** F3: `changelog.d/259.md` says `Safe to bump mid-workflow: yes, with steps: run containers.sh --force to refresh the managed container files` (existing projects' unstamped files class `older` after the bump). F4: when a file is newer and another is missing, doctor's line also says that a plain `containers.sh` (no flag) writes the missing files without touching the newer one. F5: one sentence in `docs/container-templates.md` that a stamp of ten or more digits counts as no stamp, so the file classes `older`. F6 (`--stamp` inserting a second stamp line over a hand-written 10-digit template stamp) is a maintainer-only path that `tests/template-manifest.test.sh` already catches; it stays a recorded loose end.
- **B. Fold in all four**, F6 included (bound `--stamp`'s replacement to the same nine digits as the reader, with a test).
- **C. Only F3**, which `qc.md` asked this round to carry; F4-F6 go to `/codeo:triage`.

**Answer:**
A. Fold in F3, F4 and F5; F6 stays a loose end. (Engineer, 2026-12-02: "Go with your picks", the recommended option; recorded by the skill.)

### Q6 — #261 overlaps this branch on `.devcontainer/README.md`: proceed, sequence after #261, or re-scope?

**Why it matters:** `overlap.sh 259` printed, for #261 (`docs/261-make-readme-short-landing-page`, assignee kbajpai, step `plan (working)`, waiting on `/codeo:implement`): `glob:.devcontainer/README.md`. The footprint added that page this round because round 1's branch changed it (its `--check` paragraph quoted the removed `containers: differs` line, a small edit already committed). #261's footprint lists the page too, and it is already `sequenced: after #259` for the README's containers entry and four other pages (Q5, Q6 there); this page is a seventh path in the same ordering. No new change to the page is planned this round.
**Options:** proceed and coordinate: this branch merges first, as #261 already planned, and it rebases its rewrite of the page onto the one-paragraph edit (my recommendation) · sequence after #261: this branch waits and re-applies its paragraph edit onto the rewritten page, which inverts the order #261 chose · re-scope: drop the paragraph edit, which would leave the page quoting a line `--check` no longer prints.

**Answer:**
Proceed and coordinate: this branch merges first, as #261 already planned, and #261 rebases its rewrite of the page onto the one-paragraph edit. (Engineer, 2026-12-02: "Proceed & Coordinate"; recorded by the skill.)

## Notes

Calls I am making unless you say otherwise (each follows from the issue or from what the code does today):

- Doctor, files newer: `ok containers:` with a note that names the files and says the plugin is behind them and `plugin.ref` is what to move once a release carries them; no `--force` command anywhere in the line. The issue says this is a note, not a failure.
- `containers.sh --check`, files newer and nothing else wrong: one `containers: newer <path>` line each and exit 0, so doctor and `codeo-init.sh` stay green; older, edited or missing files exit 1 as today, with `containers: older|edited|missing <path>` in place of today's single `differs`.
- Doctor, files older (or unstamped): `fail containers:` with the `--force` refresh command, as today.
- Doctor, files locally edited: `fail containers: locally edited: <files>`, naming `--force` as what restores them and saying it discards the edit.
- `--force` over a locally edited or older file writes, as today; only newer is refused.
- `--allow-downgrade` is valid only with `--force`.
- `codeo update` on the host (which compares `CODEO_VERSION` in `~/codeo`) is not touched.
- No skill file changes: `skills/doctor/SKILL.md` does not describe the `containers` line, so the footprint's `exclusive:` is `none`.
- Pages the change moves: `docs/container-templates.md` (managed files, the command, its output lines), `README.md` (the `containers` troubleshooting entry), `docs/skills.md` (doctor), `docs/updating.md`, `docs/release-checklist.md` (stamp before tagging, if Q1 is A or B), `CONTRIBUTING.md` (editing a template), `changelog.d/259.md`.
- In flight: #261 (`docs/261-make-readme-short-landing-page`, kbajpai) is at `init` with no footprint and no changed files yet. Its title says it rewrites `README.md`, which this plan also edits; there is nothing to compare until it plans, and step 10's `overlap.sh` run will raise it if it has by then.

- 2026-12-01 — to file with `/codeo:issue`: `/codeo:doctor` should check that `python3` is installed in the dev container (the engineer, on finding this container lacked it after #249 added it to the Dockerfile; the image had not been rebuilt). Collected by `/codeo:triage`.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-01-container-template-stamps-259.md` (committed) |
| Shape | an executable plan under `docs/plans/`; no separate reference doc, the design is in the plan's Decisions table |

**Decisions.** Q1: a per-file revision stamp (`# codeo-template: N`) in each of the 14 managed template sources, with `templates/containers.manifest` and a test that holds the bump, and `containers.sh --stamp` to make it. Q2: the existing `codeos_own_files_match_their_templates` case stays, and the `tests` job gains a named `containers.sh --check` step. Q3: `--force` is all or nothing, refusing the whole run when any file is newer, unless `--allow-downgrade`. Also: `--check` exits 0 when the only non-ok files are `newer`; the `differs` output line becomes `ok|older|newer|edited|missing`; doctor reports newer files as `ok` with a note naming `plugin.ref` and no `--force` command.

**Rejected.** One revision for the whole template set; the plugin version as the stamp (equal between releases, the case in #196); a separate CI job; per-file `--force`.

**Documentation moved.** `docs/container-templates.md`, `README.md` (the `containers` troubleshooting entry), `docs/skills.md`, `docs/updating.md`, `CONTRIBUTING.md`, `changelog.d/259.md`. No wiki module.

**Intake questions resolved.** None; the stamp's encoding, which init left to this step, is Q1.

**Overlap.** `overlap.sh 259` printed nothing. #261 (README rewrite) and #265 (release script) were at `init`/questions with no footprint when checked; the plan's README task is a minimal edit that rebases onto #261, and a release script that bumps `CODEO_VERSION` in the two `codeo` copies touches the same files as the stamp lines, which `/codeo:implement` should re-check at its start with `overlap.sh`.

**Filed for triage.** `/codeo:doctor` should check that `python3` is installed in the dev container (a loose end in `## Notes`, no issue number).

### Round 2 — 2026-12-02
(send-back from qc.md round 1)

| | |
|---|---|
| Plan | `docs/plans/2026-12-02-container-template-stamps-259-round-2.md` (approved; the file is left for the engineer to commit) |
| Shape | an executable plan under `docs/plans/` on top of round 1's built plan; four tasks, no reference doc |

**Decisions.** Q4: `containers.sh --check` exits 1 for a `newer` file when the project being checked is the plugin's own checkout (`CODEO_PROJECT_ROOT` and `CODEO_PLUGIN_ROOT` the same directory), so the CI step and `codeos_own_files_match_their_templates` fail on a hand-bumped stamp; a project ahead of its pinned plugin still exits 0 (F1). Q5: F3 (changelog says "yes, with steps"), F4 (doctor names the plain `containers.sh` run when a file is newer and another missing) and F5 (the ten-digit stamp rule in the docs) are folded in; F6 stays a loose end. F2: both GNU-only `sed` patterns (`lib/container-stamp.sh:8`, the `cont_old=` line in `scripts/doctor.sh`) move to `sed -En`, with a test that no shipped `sed` uses `\|` without `-E`. Q6: proceed and coordinate with #261 on `.devcontainer/README.md`; this branch merges first.

**Rejected.** A `--strict` flag on `--check`; failing the CI step and the test on any non-`ok` line; rewriting the readers in `awk`; folding in F6 or only F3.

**Documentation moved.** `docs/container-templates.md` (the exit rule, the ten-digit stamp, doctor's new clause, the flowchart) and `changelog.d/259.md`. No wiki module. The other pages round 1 moved are checked in Task 4 and change only if they state the old exit rule.

**Intake questions resolved.** None.

**Overlap.** `overlap.sh 259` printed `glob:.devcontainer/README.md` for #261, answered by Q6 (beside #261); it prints nothing now, and `overlap.sh --outside 259` prints nothing, so `qc-verdict` finds the footprint complete.

### Footprint

```
files:      scripts/containers.sh, scripts/doctor.sh, lib/container-stamp.sh, templates/containers.manifest, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo-host.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers/.devcontainer/codeo.1, templates/containers/.sbx/codeo-sandbox.sh, .devcontainer/codeo, .devcontainer/codeo-container.sh, .devcontainer/codeo-host.sh, .devcontainer/codeo-track.sh, .devcontainer/codeo.1, .devcontainer/scripts/*.sh, .devcontainer/README.md, .sbx/codeo-sandbox.sh, tests/container-stamp.test.sh, tests/template-manifest.test.sh, tests/containers.test.sh, tests/doctor.test.sh, .github/workflows/ci.yml, docs/container-templates.md, docs/skills.md, docs/updating.md, README.md, CONTRIBUTING.md, changelog.d/259.md, docs/plans/2026-12-01-container-template-stamps-259.md, docs/plans/2026-12-02-container-template-stamps-259-round-2.md
wiki:       none
exclusive:  none
sequenced:  beside #261 — .devcontainer/README.md (Q6)
```


## Log

- 2026-12-01 — Q1-Q3 raised · cost: codeo 1.0.14 · 2m · fable-5-2 69k in + 450k cached / 8k out
- 2026-12-01 — planned: docs/plans/2026-12-01-container-template-stamps-259.md · cost: codeo 1.0.14 · 23m · fable-5-2 88k in + 763k cached / 13k out · sonnet-5-5 116k in + 1.2M cached / 25k out
- 2026-12-02 — round 2 (send-back from qc.md round 1): Q4-Q5 raised · cost: codeo 1.0.14 · 1m · fable-5-2 100k in + 240k cached / 3k out
- 2026-12-02 — round 2 plan approved; footprint committed; Q6 raised (#261 on .devcontainer/README.md) · cost: codeo 1.0.14 · 20m · fable-5-2 104k in + 620k cached / 5k out · sonnet-5-5 127k in + 1.5M cached / 14k out
- 2026-12-02 — planned (round 2): docs/plans/2026-12-02-container-template-stamps-259-round-2.md · cost: codeo 1.0.14 · 21m · fable-5-2 104k in + 620k cached / 5k out · sonnet-5-5 131k in + 2.1M cached / 18k out
