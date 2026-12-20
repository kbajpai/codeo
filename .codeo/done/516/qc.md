# Issue #516 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/516 |
| Branch | `feat/516-release-v1-5-0-main` |
| Updated | 2026-12-20 |

## Where this stands

Round 1 is clear: nothing blocks this branch's pull request. Criteria 1, 2 and 4 are met here; criteria 3 and 5-8 belong to Part 2 (the release pull request, `publish`, the tag and Release, the installed version) and are not yet checkable. Next is `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-20 — The reviewer was agy alone (`agy` cue); no Claude reviewer was dispatched. Three files went to Google: `criteria.md` (1089 bytes, the issue body's acceptance-criteria section), `diff.patch` (46829 bytes, `git diff` against the merge base with every `.codeo` path excluded) and `description.txt` (201 bytes); `repoContext` was false, so no tree was sent.
- 2026-12-20 — No `/codeo:issue` filed. The lagging summaries the plan left out by Q2 option A are promises in `implement.md` Notes for `/codeo:triage`.

## Outcome

### Round 1 — 2026-12-20

sync-main: the branch already contains origin/main
Graded base: 31a7a72c9543f8c7d657e31d50d5d2df9b648d06

**Scope.** Head `3fb238d`. `overlap.sh 516` printed nothing (exit 0); `overlap.sh --outside 516` printed nothing (exit 0), so the footprint covers the branch. `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/516/*.md`, `CONTRIBUTING.md`, `README.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`); no `deploy=` line (no environment configured). The diff is 16 files, 414 insertions, 21 deletions: the four dossier files and the plan, the six documentation and template files, the regenerated `.devcontainer/codeo`, `.devcontainer/codeo.1` and `templates/containers.manifest`, and `tests/agy-spike-fixtures.test.sh`.

**Build.** Suite `shell`, build `true`: exit 0.

**Tests.** `bash tests/run.sh`: `1 case(s) failed`, `failed: review.test.sh`, `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `suite-exit=1`. This is the known sandbox failure (`rm` in this container is a harness wrapper); it failed identically in planning's rehearsal on `origin/main` before any change here, and it is the only failing case. `bash tools/pins.sh check`: exit 0.

**Release rehearsal** (scratch clone on `release/v1.5.0` from this branch's tip): `tools/release.sh prepare v1.5.0 --date 2026-12-20` exit 0; `sha256sum -c SHA256SUMS` printed no line other than `OK`; `plugin.json` version `1.5.0`; `.plugin.ref` `v1.5.0`; `.plugin.sha` absent (`cleared`); `CODEO_VERSION=1.5.0` in the template `codeo`; one `.TH` line with `"codeo 1.5.0"`; `changelog.d/` empty; the section opens `## v1.5.0 — 2026-12-20`, `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`. `bash tests/agy-spike-fixtures.test.sh` on that prepared commit ends `all cases passed`, which is the defect Task 1 fixes (it failed there before the fix, in planning's rehearsal).

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Version `v1.5.0` confirmed against the merged fragments | `plan.md` Notes: thirteen fragments on `main`, new behaviour and no breaking change; `git tag` ends at `v1.4.0`; Part 2 Step 2b re-reads `changelog.d/` | met |
| 2 | `bash tools/pins.sh check` passes | `bash tools/pins.sh check` exit 0 above; Part 2 Task 6 Step 3 runs `refresh` first | met on the branch; Part 2 repeats it after `refresh` |
| 3 | The `release/v1.5.0` PR is merged, with the listed contents | the rehearsal above produces every listed change; the PR does not exist yet | not yet checkable — Part 2 (Tasks 6-7) |
| 4 | `README.md` and `docs/` match what `v1.5.0` does | the diff of the six pages; each new sentence checked against the code it describes (documentation check below) | met |
| 5 | `publish v1.5.0` completes: clean-clone suite and sums pass | the engineer's `publish`; the rehearsal's suite on the release commit has only the known sandbox failure | not yet checkable — Part 2 (Task 8) |
| 6 | `git ls-remote --tags origin` lists `v1.5.0` at the release commit | the engineer's `publish` | not yet checkable — Part 2 (Task 9) |
| 7 | `gh release view v1.5.0` shows the Release from the changelog section, `SHA256SUMS` attached | the engineer's `publish` | not yet checkable — Part 2 (Task 9) |
| 8 | After updating, the installed `codeo` and plugin report `1.5.0` | the engineer's update and rebuild | not yet checkable — Part 2 (Task 10) |

**Documentation check.** The plan names six documentation targets and the diff touches all of them. Each new sentence was read against its source and is true: the `docs/handoff.md` `meta` row against `skills/meta/SKILL.md` (the next goal is a rebuild or recovery command when `Image freshness` shows a mismatch or a recovery command was named); the README `/codeo:meta` row and the two `docs/skills.md` sentences against `scripts/meta.sh` (live table first; image freshness only in a container or sandbox, as `scripts/meta.sh:674` says of the checkout table; `--verbose` adds developer rows); the `CONTRIBUTING.md` sentence against `scripts/doctor.sh:205-215` and `:936` (the row is judged on the effective mode, so only the user's own `github` stops `fail gate`); the `XDG_CONFIG_HOME` text in `codeo.1` and `.devcontainer/README.md` against `lib/gate-user.sh:24-26` and `docs/gate.md:80`. The regenerated man-page copies carry the same one-line change as `codeo.1`, the stamps moved one revision each and `containers.sh --check` exits 0 (Task 4's review). No new text uses "now", "no longer" or an issue number. The plan says no wiki module, no flow change and so no diagram; confirmed (`modules` is unset).

#### Review

agy found no Critical or Important issue and called the documentation updates, the regenerated template outputs and the `tests/agy-spike-fixtures.test.sh` fallback correct. One finding, checked against the diff:

**F1 — non-blocking, `/codeo:plan`'s, `source: agy`.** `docs/plans/2026-12-20-release-v1-5-0-516.md` Task 3's Step 3 proof greps for `unless its user has set their own mode as above`, while `CONTRIBUTING.md:77` reads `... their own mode to \`github\` as above`. The committed wording is the more accurate one (a user's own `local` still fails the row); the controller changed it after Task 3's review and recorded the deviation in `implement.md` Notes. Only the plan's recorded proof text is out of date; the plan is not edited here, and the finding on its own sends nothing back.

**Routing.** No blocking finding. F1 is recorded, not routed. The change is forward to `/codeo:close`; Part 2 follows the merge.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-20 — round 1: clear · cost: codeo 1.4.0 · 22m · opus-5-5 265k in + 587k cached / 910 out · sonnet-5-5 40k in + 5.3M cached / 13k out · agy 30k in + 37k cached / 18k out (17k thinking, 1m54s, 1 run) · time: model 9m36s · tools 3m57s · network 2m57s · engineer 5m55s · idle 0m00s · wall 22m25s · on linux-x86_64
