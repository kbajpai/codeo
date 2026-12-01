# Issue #259 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/259 |
| Branch | `fix/259-doctor-s-containers-check-cannot` |
| Updated | 2026-12-01 |

## Where this stands

Round 1. The code is read (`scripts/containers.sh`, the `containers` block of `scripts/doctor.sh`, the templates, `tests/containers.test.sh`, `tests/doctor.test.sh`, `.github/workflows/ci.yml`, `docs/container-templates.md`). Q1-Q3 are answered (all the recommended options). The plan is drafted in `.codeo/259/plan-draft.md` and awaits the engineer's approval.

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

### Footprint

```
files:      scripts/containers.sh, scripts/doctor.sh, lib/container-stamp.sh, templates/containers.manifest, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo-host.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers/.devcontainer/codeo.1, templates/containers/.sbx/codeo-sandbox.sh, .devcontainer/codeo, .devcontainer/codeo-container.sh, .devcontainer/codeo-host.sh, .devcontainer/codeo-track.sh, .devcontainer/codeo.1, .devcontainer/scripts/*.sh, .sbx/codeo-sandbox.sh, tests/container-stamp.test.sh, tests/template-manifest.test.sh, tests/containers.test.sh, tests/doctor.test.sh, .github/workflows/ci.yml, docs/container-templates.md, docs/skills.md, docs/updating.md, README.md, CONTRIBUTING.md, changelog.d/259.md, docs/plans/2026-12-01-container-template-stamps-259.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-01 — Q1-Q3 raised · cost: codeo 1.0.14 · 2m · fable-5-2 69k in + 450k cached / 8k out
- 2026-12-01 — planned: docs/plans/2026-12-01-container-template-stamps-259.md · cost: codeo 1.0.14 · 23m · fable-5-2 88k in + 763k cached / 13k out · sonnet-5-5 116k in + 1.2M cached / 25k out
