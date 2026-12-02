# Issue #259 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/259 |
| Branch | `fix/259-doctor-s-containers-check-cannot` |
| Updated | 2026-12-02 |

## Where this stands

Round 1 is written and the verdict is back to `/codeo:plan`. The build and the full suite pass, five of the six acceptance criteria are met, and the sixth is not: a rendered copy in this repository that carries a higher stamp than its template passes `containers.sh --check`, so CI and the own-files test let it through (F1). The independent review also found a GNU-only `sed` pattern that would bring the downgrade back on a macOS host (F2). Both trace to the plan's design and code listing, and the plan's footprint also lacks `.devcontainer/README.md` (F7). A second plan round settles them, then `/codeo:implement` fixes them.

## Questions

### Q1 — #261 overlaps this branch on eleven documentation paths: proceed, sequence after #261, or re-scope?

**Why it matters:** `overlap.sh 259` printed, for #261 (`docs/261-make-readme-short-landing-page`, assignee kbajpai, step `plan (working)`, waiting on `/codeo:implement`, no files changed yet):
`.devcontainer/README.md`, `CONTRIBUTING.md`, `README.md`, `docs/container-templates.md`, `docs/skills.md`, `docs/updating.md`, `glob:CONTRIBUTING.md`, `glob:README.md`, `glob:docs/container-templates.md`, `glob:docs/skills.md`, `glob:docs/updating.md`.
This branch changes all six pages (small edits: the `containers.` troubleshooting entry, a classification section, one paragraph each). #261 rewrites them as part of a README split. Its footprint already says `sequenced: after #259 — both edit the README's containers entry (Q5); after #259 — its footprint also covers docs/updating.md, docs/container-templates.md, docs/skills.md and CONTRIBUTING.md (Q6)`, so #261 waits for this branch to merge and rebases its rewrite onto these edits.
**Options:** proceed and coordinate: this branch merges first, as #261 already planned, and nothing here changes (my recommendation) · sequence after #261: this branch waits for the README rewrite and re-applies its doc edits onto the new pages, which inverts the order #261 chose · re-scope: drop this branch's doc edits and leave them to #261, which would ship a behaviour change with stale docs.

**Answer:**
Proceed and coordinate: this branch merges first, as #261 already planned. (Engineer, 2026-12-02: "Go with your picks", the recommended option; recorded by the skill.)

### Q2 — #265 overlaps this branch on `CONTRIBUTING.md`: proceed, sequence after #265, or re-scope?

**Why it matters:** `overlap.sh 259` printed, for #265 (`feat/265-add-release-script-that-bumps`, assignee kbajpai, step `plan (working)`, waiting on `/codeo:implement`, changed so far only its own plan file):
`CONTRIBUTING.md`, `glob:CONTRIBUTING.md`.
This branch adds an "Editing a container template" section to `CONTRIBUTING.md`; #265 adds a release-script note there. Its footprint says `sequenced: beside #259 — CONTRIBUTING.md, and the stamp format through containers.sh --stamp (Q5, Q6)`, so #265 already proceeds alongside this branch and expects to merge around it. The two edits are separate sections, and the second branch to merge resolves at most a trivial text conflict.
**Options:** proceed and coordinate: whichever merges second takes the other's `CONTRIBUTING.md` section (my recommendation, and #265's own answer) · sequence after #265 · re-scope: drop the `CONTRIBUTING.md` section, leaving no instructions for running `--stamp` after editing a template.

**Answer:**
Proceed and coordinate: whichever merges second takes the other's `CONTRIBUTING.md` section. (Engineer, 2026-12-02: "Go with your picks", the recommended option; recorded by the skill.)

## Notes

- Q1 and Q2 were raised at step 2 and answered by the engineer the same day; the pass resumed from the file.
- The reviewer's description line named the issue only; it was given the acceptance criteria and the diff with `.codeo/` and `docs/plans/` excluded, and never `implement.md` or the plan.
- `.codeo/259/plan.md` has no `### Round 2`, so the footprint finding (F7) is non-blocking this round. Once a second plan round exists it is blocking, and the new footprint must list `.devcontainer/README.md`.
- Loose end for `/codeo:triage`, carried from `plan.md`: `/codeo:doctor` should check that `python3` is installed in the dev container (the rebuilt image lacked it although the Dockerfile lists it). No issue number yet.

## Outcome

### Round 1 — 2026-12-02

(first round; no earlier round)

Graded base: 91240f96ec673f35331f3c3a67d016e929b3f1b7

**Sync and overlap.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0, so no `Behind:` line). `overlap.sh 259` printed only the overlaps Q1 and Q2 settled; after they were answered it printed nothing (exit 0). `inflight.sh --except 259` shows #261 (`plan`, sequenced after #259) and #265 (`plan`, beside #259).

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true`, "suite shell needed for unclassified paths" (`.codeo/259/*`, `.github/workflows/ci.yml`, `CONTRIBUTING.md`, `README.md`, `changelog.d/259.md`, `templates/containers.manifest`, `templates/containers/...`). `git diff origin/main...HEAD --stat`: 41 files changed, 1041 insertions(+), 63 deletions(-). No environment is configured, so there is no `#### Environment` block and nothing about a lease.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh` (80 test files, run whole because the diff changes the code every acceptance criterion rests on): exit 0, last line `all cases passed`.

**Criteria, exercised against a scratch project** (`containers.sh` rendered into a fresh git repo with a plugin pin, then each state made by hand; real output):

```
clean:      14 containers: ok lines, exit 0
newer (stamp 9 on codeo-track.sh):
  containers: newer .devcontainer/codeo-track.sh          (--check exit 0)
  ok containers: newer than this plugin's templates: .devcontainer/codeo-track.sh; the plugin is behind the project, so set plugin.ref in .codeo/config.json to a release that carries them and update the plugin
  occurrences of --force in doctor's output: 0
--force with that newer file and an older one (stamp line deleted):
  containers: newer .devcontainer/codeo-track.sh
  containers: refusing to overwrite files newer than this plugin's templates; set plugin.ref in .codeo/config.json to a release that carries them, or pass --allow-downgrade to replace them
  exit 1; sha256 of every file before and after: identical
newer + older, doctor:
  fail containers: older than the plugin's templates or missing: .devcontainer/codeo-container.sh; newer than this plugin's templates: .devcontainer/codeo-track.sh; the plugin is behind ...   (--force in output: 0)
--force --allow-downgrade: wrote .devcontainer/codeo-container.sh, wrote .devcontainer/codeo-track.sh; exit 0; --check afterwards exit 0
older only (stamp line deleted), doctor:
  fail containers: older than the plugin's templates or missing: .devcontainer/codeo-track.sh; refresh with: bash /workspaces/codeo-259/scripts/containers.sh --force (it overwrites a locally edited file, so review its diff first)
edited (a line appended, stamp equal):
  containers: edited .devcontainer/codeo-track.sh
  fail containers: locally edited: .devcontainer/codeo-track.sh; refresh with: bash .../scripts/containers.sh --force (it overwrites ...)
--allow-downgrade alone, and with --check: usage line, exit 2 each
```

And in this repository, a copy with stamp 2 and an appended `echo injected` line, in a scratch clone of this head: `containers: newer .devcontainer/codeo-track.sh`, `--check` exit 0 (the output behind F1).

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | With files stamped newer than the plugin's templates, doctor's containers check does not print a --force command and names plugin.ref as the fix. | `doctor_containers_newer_only_is_ok_and_names_no_force`, `doctor_containers_newer_and_older_names_no_force` in `tests/doctor.test.sh`; the scratch run above (0 occurrences of `--force`, `plugin.ref` named on the `ok containers` line) | met on GNU userland; F2 would break it on a host whose `sed` lacks `\|` |
| 2 | With files older, it prints the --force refresh command. | `doctor_containers_older_names_the_refresh`; the scratch run (older only) | met |
| 3 | A byte difference under an equal stamp is reported as locally edited. | `doctor_containers_edited_is_named`, `check_classifies_older_newer_edited_missing`, `check_reports_a_drifted_script`; the scratch run (edited) | met |
| 4 | `containers.sh --force` exits non-zero and writes nothing over a newer-stamped file; with `--allow-downgrade` it writes. | `force_refuses_to_downgrade` (whole-tree hash before and after), `allow_downgrade_writes`, `allow_downgrade_alone_is_a_usage_error`; the scratch run (exit 1, tree identical; then `wrote` lines, exit 0) | met |
| 5 | CI fails when a rendered copy in this repo differs from the HEAD template. | `.github/workflows/ci.yml:22-23` and `codeos_own_files_match_their_templates` (`tests/containers.test.sh:41-43`), both of which pass on `--check`'s exit status; the scratch clone with stamp 2 plus `echo injected` exits 0 | not met: a differing copy with a higher stamp passes both (F1) |
| 6 | Tests cover the three classifications and the refusal. | `check_classifies_older_newer_edited_missing`, `force_refuses_to_downgrade`, `tests/container-stamp.test.sh`, `stamp_bumps_only_what_changed`, the doctor cases above | met |

**Documentation.** `docs/container-templates.md` (stamp, manifest, `--stamp`, `--allow-downgrade`, output lines, exit rule, the classification flowchart, doctor's per-class wording), the `containers.` entry and its example line in `README.md`, `docs/skills.md`, `docs/updating.md`, `CONTRIBUTING.md` and `.devcontainer/README.md` match the code line by line against `scripts/containers.sh` and the `containers` block of `scripts/doctor.sh`; no page narrates the issue (the matches for "now", "issue" and "#" are `issue.priority` and the stamp discussion). The plan named every page it needed except `.devcontainer/README.md`, which carried the old `containers: differs` line and is fixed (F7 covers the footprint). `grep` finds no other reader of `containers: differs`. The Mermaid block was read, not rendered: no render tool runs here and the project's overlay sets no render rule; its quotes and brackets balance and its edges follow the classifier.

**Invariants and overlay rules.** None configured: `.invariants` is unset and `overlay.sh qc invariants-extra` exits 3.

**Independent review** (opus, `QC review:`, given the criteria and the diff only): no Critical findings; two Important (F1, F2) and four Minor (F3-F6); verdict in its words, "With fixes". It set aside, with reasons, a partial write on an interrupted `--force`, symlinked managed files, CRLF files under an equal stamp, seeds, the newer-and-edited design choice and the macOS bash 3.2 question (the new code is on no bash 3.2 path).

**Findings.**

- **F1 — blocking — `/codeo:plan`'s.** A rendered copy in this repository that carries a higher stamp than its template, and differs in bytes, passes `containers.sh --check` (exit 0) and so passes both the CI step and `codeos_own_files_match_their_templates`. Before this change that test failed on any byte difference, so the change weakens it. Cause: `--check` exits 0 for `newer` by design (a project can be legitimately ahead of its pinned plugin), but in this repository the templates at HEAD are the newest there are, so a `newer` copy here is always drift. The plan chose the exit rule and named this test and the CI step as the proof of the fifth criterion, so the code does what the plan says and the plan's design has the hole. A way out for the plan to weigh: treat `newer` as a failure when the project being checked is the plugin's own checkout (`CODEO_PROJECT_ROOT` equal to `CODEO_PLUGIN_ROOT`), or give the CI step and the own-files test a stricter check; either needs a test that fails on this exact case. Evidence: `.github/workflows/ci.yml:22-23`, `scripts/containers.sh:98`, `tests/containers.test.sh:41-43`, and the scratch clone above.
- **F2 — blocking — plan's for `lib/container-stamp.sh`, implement's for `scripts/doctor.sh`; one fix covers both.** Two `sed` expressions use GNU-only basic-regex alternation: `lib/container-stamp.sh:8` (`\(# \|\.\\" \)`, written in the plan's own Task 1 listing and transcribed verbatim) and `scripts/doctor.sh:395` (`\(older\|missing\)`, from a controller ruling at Task 3). They are the only two such uses in `scripts/`, `lib/`, `hooks/` and `.devcontainer/scripts/`; eight other places use `sed -E`. On a macOS host, whose BSD `sed` reads `|` in a basic regex as a plain character (per `re_format(7)`; I could not run BSD `sed` here), the stamp reader never matches, so every differing file classes as `edited`, doctor prints the `--force` command for files that are really newer, and `--force` never refuses: the downgrade #259 exists to stop, back on a supported host. Doctor would also print `fail containers: containers: ok …` for a project whose only fault is a missing file. The fix is `sed -E` with `(# |\.\\" )` and `(older|missing)`, plus a test that pins the pattern to something both sed flavours read.
- **F3 — non-blocking — implement's.** `changelog.d/259.md` says `Safe to bump mid-workflow: yes`, but every existing project's managed files have no stamp, so after the bump they class `older` and doctor fails until `containers.sh --force` runs. v1.0.14's entry words the same kind of bump `yes, with steps: … run containers.sh --force …`. Evidence: `changelog.d/259.md:3`, `CHANGELOG.md:7`.
- **F4 — non-blocking — plan's.** With one file newer and another missing, doctor's line names only `plugin.ref` and no way to restore the missing file; a plain `containers.sh` (no flag) writes absent files without touching the newer one. The plugin update fixes both, so the impact is small. Evidence: `scripts/doctor.sh:404-410`.
- **F5 — non-blocking — implement's.** A project file stamped with ten or more digits reads as unstamped, so it classes `older` and `--force` overwrites it without a refusal. That follows from "malformed means no stamp", but `docs/container-templates.md` does not say it. Evidence: `lib/container-stamp.sh:49-50`.
- **F6 — non-blocking — implement's, already deferred in `implement.md`.** `codeo_template_stamp_set` (maintainer path) inserts a second stamp line instead of replacing a template stamp of ten or more digits; `tests/template-manifest.test.sh` catches the result. Evidence: `lib/container-stamp.sh:92-97`.
- **F7 — non-blocking this round — plan's.** `overlap.sh --outside 259` prints `.devcontainer/README.md`: the branch changed it (its `--check` paragraph quoted the removed `containers: differs` line) and `plan.md`'s footprint does not list it. A first-round plan makes this non-blocking, but #261's plan already lists the page and was sequenced after #259 on it, so the new footprint should carry it.

Deferred minors from `implement.md` (the Task 1-4 test-coverage gaps, the manifest-rewritten-empty case, the CR drop in `stamp_set`) stay non-blocking and unchanged.

Where it goes: `/codeo:plan`. F1 and the footprint (F7) are the plan's to settle, and F2's library line comes from the plan's own listing, so a second plan round should (a) decide how this repository's own check treats a `newer` copy, (b) correct Task 1's `sed` pattern and say that doctor's must match, (c) add `.devcontainer/README.md` to the footprint, replacing the first round's `### Footprint` block, and (d) carry the F3 changelog wording. Then `/codeo:implement` builds the new tasks, and `/codeo:qc` runs the whole pass again from step 0.

**Verdict: back to `/codeo:plan`.**

## Log

- 2026-12-02 — Q1-Q2 raised (overlaps with #261 and #265 at step 2) · cost: codeo 1.0.14 · 0m · opus-5-5 281k in + 632k cached / 1k out
- 2026-12-02 — Q1-Q2 answered; round 1: build and suite pass, five of six criteria met, F1 and F2 blocking, back to `/codeo:plan` · cost: codeo 1.0.14 · 29m · opus-5-5 387k in + 2.4M cached / 20k out · sonnet-5-5 52k in + 4.5M cached / 15k out
