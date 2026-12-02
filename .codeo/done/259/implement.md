# Issue #259 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/259 |
| Branch | `fix/259-doctor-s-containers-check-cannot` |
| Owner | kbajpai |
| Updated | 2026-12-02 |

## Where this stands

Round 2. The four tasks of `docs/plans/2026-12-02-container-template-stamps-259-round-2.md` (the answer to `qc.md` round 1: the own-checkout `--check` rule, `sed -E`, doctor's missing-beside-newer clause, the docs) are built, reviewed and committed; the build (`true`) passes. Round 1's plan gap (`.devcontainer/README.md` outside the footprint) is closed by `plan.md` round 2. Next is `/codeo:qc`, from step 0.

## Questions

None.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-01-container-template-stamps-259.md` |
| Build | `true` (the `shell` suite's `build`): exit 0 |
| Environment | none configured: no lease, no deploy |
| Base | `sync-main.sh`: the branch already contained `origin/main`; `overlap.sh 259` printed nothing |

**Built.** Tasks 1-6, each with a task review; commits in order:

- Task 1 `f394aad`, fix `367cd16`: `lib/container-stamp.sh` (the stamp reader, the stamp-less body and its hash, and the classifier `ok|older|newer|edited|missing`) and `tests/container-stamp.test.sh`.
- Task 2 `62e157d`: `containers.sh --stamp`, `templates/containers.manifest`, a `# codeo-template: 1` stamp line in the 14 managed sources (line 2; line 1 of `codeo.1`), this repository's six rendered copies refreshed, `tests/template-manifest.test.sh`, and the managed-file enumeration moved into the library.
- Task 3 `342f19e`: `--check` prints `containers: <class> <path>` and exits 1 for older, edited or missing and 0 when only `newer` files differ; `--force` is all or nothing and refuses (exit 1, nothing written) over a newer file unless `--allow-downgrade`; the flag is a usage error without `--force`.
- Task 4 `fb69814`: `/codeo:doctor`'s `containers` line says older or missing (with the refresh command), locally edited (with the refresh command and a warning that it overwrites the edit), and newer (an `ok` line that names `plugin.ref` and prints no `--force` command anywhere).
- Task 5 `a1847cd`: a named `containers.sh --check` step in the `tests` job of `.github/workflows/ci.yml`.
- Task 6 `036a644`, final-review fix wave `cbb411b`: `docs/container-templates.md` (with the classification flowchart), `README.md` (the `containers.` entry), `docs/skills.md`, `docs/updating.md`, `CONTRIBUTING.md`, `changelog.d/259.md`, and `.devcontainer/README.md` (see the deviations).

**Documentation pages changed.** `docs/container-templates.md`, `README.md`, `docs/skills.md`, `docs/updating.md`, `CONTRIBUTING.md`, `changelog.d/259.md`, `.devcontainer/README.md`.

**Deviations from the plan, and why.**

1. **Stamp bounded to nine digits** (a fix round on Task 1): the plan only said a stamp that is not a whole number counts as no stamp; an unbounded one overflows `10#` arithmetic, and a wrapped comparison could make a newer file read as older, which is the downgrade this issue prevents. A 10-digit or longer stamp reads as no stamp, in the reader and in the hash alike.
2. **`doctor.sh` touched in Task 3** (controller ruling): `--check` no longer prints `differs`, so doctor was given the minimal matching change to stay green until Task 4 replaced its wording.
3. **`.devcontainer/README.md` changed, which the plan does not name** (plan gap): its `--check` paragraph quoted `containers: differs`, a line the code no longer prints, and the final review marked it Important. Only the stale lines changed. `overlap.sh --outside 259` therefore prints that path: the footprint in `plan.md` has no `.devcontainer/README.md` under `files:`, and `implement` does not edit that dossier. `/codeo:plan` must add the path before the pull request, or `qc-verdict` will fail it.
4. **Final-review fix wave** (`cbb411b`): doctor tests now assert `plugin.ref` and the absence of `--force` on the containers line itself, not on the whole doctor output; the edited-only test asserts the refresh command; README's "three causes" is "these causes"; one paragraph in `docs/container-templates.md` says a file that is both newer-stamped and hand-edited reads as `newer` only.

**Deferred minors (not fixed, for `/codeo:qc` to weigh).** `--stamp`'s awk replacement regex is not bounded to nine digits like the reader, so a hand-edited 10-digit stamp would get a second stamp line; the manifest is rewritten empty if `templates/containers` is missing, and an unwritable file aborts with a bare bash error and leaks its temporary file; `stamp_bumps_only_what_changed` has no brand-new-file or stamp-only-edit case; the doctor tests do not cover missing-only, newer-plus-edited, older-plus-edited, or a pin gap together with a newer file; the Task 1 tests lack a changed-first-line case and a stamp-shaped-line-on-line-4 case. The CI step exits 0 on a newer-stamped repository copy; `codeos_own_files_match_their_templates` in the suite catches that.

**Not run here.** The configured suite's tests are `/codeo:qc`'s. The implementers and reviewers ran `bash tests/run.sh` and reported it passing at each task and after the fix wave.


### Round 2 — 2026-12-02
(after plan.md round 2)

| | |
|---|---|
| Plan | `docs/plans/2026-12-02-container-template-stamps-259-round-2.md` |
| Build | `true` (the `shell` suite's `build`): exit 0 |
| Environment | none configured: no lease, no deploy |
| Base | `sync-main.sh`: the branch already contained `origin/main`; `overlap.sh 259` printed nothing; `overlap.sh --outside 259` printed nothing |

**Built.** Tasks 1-4, each with a task review that came back clean, and a whole-round review (Ready, no Critical or Important findings). Commits in order:

- Task 1 `f471b9a`: `lib/container-stamp.sh:8` and the `cont_old=` line of `scripts/doctor.sh` read with `sed -En` and plain `(a|b)` alternation; `tests/container-stamp.test.sh` gains a case that names any shipped `sed` using `\|` without `-E` (F2).
- Task 2 `28d573d`: `containers.sh --check` exits 1 for a `newer` file when `CODEO_PROJECT_ROOT` and `CODEO_PLUGIN_ROOT` resolve (`pwd -P`) to the same directory, with one stderr line that names `--stamp` and `--force --allow-downgrade`; `tests/containers.test.sh` builds a scratch plugin checkout and covers the exit, the hint, the `--force` refusal and `--allow-downgrade` (F1).
- Task 3 `ff1f59f`: doctor's containers line adds the plain `containers.sh` run (no `--force`) when a file is newer and another is missing; one new doctor case (F4).
- Task 4 `e045f56`: `docs/container-templates.md` (the own-checkout exit rule and its hint, the ten-digit stamp rule, doctor's missing-beside-newer clause, the flowchart's `--check` outcome), `changelog.d/259.md` (`Safe to bump mid-workflow: yes, with steps: …`, one new bullet) and `.devcontainer/README.md` (one clause) (F3, F5).

**Documentation pages changed.** `docs/container-templates.md`, `changelog.d/259.md`, `.devcontainer/README.md`. Task 4's grep of `README.md`, `docs/skills.md`, `docs/updating.md` and `CONTRIBUTING.md` found no page that says `--check` always exits 0 for `newer`, so none changed.

**Deviations from the plan.** None. `.devcontainer/README.md` is in round 2's footprint, so the round-1 gap is closed.

**Deferred minors (not fixed, for `/codeo:qc` to weigh).** In the plugin's own checkout doctor reports a newer-only copy as `fail containers` with the generic "the plugin is behind the project, set plugin.ref" note, which does not fit there (only a maintainer sees it); `.devcontainer/README.md:308` lists only older, edited and missing as the causes of exit 1 while the own-checkout exception sits in the bullet at `:303`; the new own-checkout test's step 1 `! grep -qv` passes on empty output; the sed guard works per line, so a `\|` on a line that mentions `sed` for another reason is a false positive. F6 (`--stamp` over a ten-digit template stamp) stays the loose end Q5 left.

**Not run here.** The full suite is `/codeo:qc`'s. The implementers ran the focused suites at each task, and Task 4 ran `bash tests/run.sh` (exit 0) and `bash scripts/containers.sh --check` (exit 0).

## Log

- 2026-12-02 — implemented docs/plans/2026-12-01-container-template-stamps-259.md: Tasks 1-6, 8 commits (`f394aad`..`cbb411b`), build `true` exit 0; plan gap: `.devcontainer/README.md` outside the footprint · cost: codeo 1.0.14 · 66m · sonnet-5-5 866k in + 21.5M cached / 135k out
- 2026-12-02 — implemented round 2 of docs/plans/2026-12-02-container-template-stamps-259-round-2.md: Tasks 1-4, 4 commits (`f471b9a`..`e045f56`), build `true` exit 0; no plan deviations · cost: codeo 1.0.14 · 11m · sonnet-5-5 376k in + 10.1M cached / 45k out
