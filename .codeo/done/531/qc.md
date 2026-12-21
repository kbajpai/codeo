# Issue #531 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/531 |
| Branch | `feat/531-release-v1-5-1-main` |
| Updated | 2026-12-21 |

## Where this stands

Round 1 is clear: nothing blocks this branch's pull request. Criteria 1, 2 and 5 are met here; criteria 3 and 4 are met on the branch and repeated in Part 2; criteria 6-9 belong to Part 2 (the release pull request, `publish`, the tag and Release, the installed version) and are not yet checkable. Next is `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-21 — The reviewer was agy alone (`agy` cue); no Claude reviewer was dispatched. Three files went to Google: `criteria.md` (1172 bytes, the issue body's acceptance-criteria section, identical to `init.md`'s), `diff.patch` (40860 bytes, `git diff` against the merge base with `.codeo` excluded) and `description.txt` (180 bytes); `repoContext` was false, so nothing else left the checkout.
- 2026-12-21 — No `/codeo:issue` filed. The lagging summaries the plan left out by Q2 option A, and `docs/gate.md:167`'s exit-4 row, are promises in `implement.md` Notes for `/codeo:triage`.

## Outcome

### Round 1 — 2026-12-21

sync-main: the branch already contains origin/main
Graded base: e4779b4a8832e4581b0fbc998665d625a62e89c4

**Scope.** Head `bb72722`. `overlap.sh 531` printed nothing (exit 0); `overlap.sh --outside 531` printed nothing (exit 0), so the footprint covers the branch. `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/531/*.md`, `CONTRIBUTING.md`, `changelog.d/529.md`). `git diff origin/main...HEAD --stat`: nine files, 414 insertions, 3 deletions; the substantive change is `CONTRIBUTING.md`, `.devcontainer/README.md`, `docs/container-templates.md` (one line each) and the new `changelog.d/529.md` (four lines), plus the dossier and the plan.

**Build.** Suite `shell`, build `true`: exit 0.

**Tests.** `bash tests/run.sh`: `all cases passed`, `suite exit=0`, no `FAIL` line. `bash tests/links.test.sh` alone: `all cases passed`.

**Release rehearsal** (scratch clone on `release/v1.5.1` from this branch's tip, removed afterwards): `bash tools/pins.sh check` exit 0; `bash tools/release.sh prepare v1.5.1 --date 2026-12-21` exit 0; `sha256sum -c SHA256SUMS` printed no line other than `OK`; `plugin.json` version `1.5.1`; `.plugin.ref` `v1.5.1`; `.plugin.sha` absent (`cleared`); `CODEO_VERSION=1.5.1` in the template `codeo`; one `.TH` line with `codeo 1.5.1`; no fragment left in `changelog.d/`; the section reads `## v1.5.1 — 2026-12-21`, `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`, and four lines cite #475, #476, #519 and #529.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Version `v1.5.1` confirmed against the merged fragments | `plan.md` Notes: three fragments on `main` (#475, #476, #519), all fixes, no new command, flag or config key; `git ls-remote --tags origin v1.5.1` empty; Part 2 Task 5 Step 2 re-reads `changelog.d/` | met |
| 2 | A `changelog.d/529.md` fragment exists, and the `v1.5.1` section covers #475, #476, #519 and #529 | `changelog.d/529.md` in the diff; the rehearsal's section cites all four | met |
| 3 | `bash tools/pins.sh check` passes (after `refresh` if any pin moved) | `pins.sh check` exit 0 above; Part 2 Task 5 Step 3 runs `refresh` first | met on the branch; Part 2 repeats it after `refresh` |
| 4 | The `release/v1.5.1` PR is merged with the listed contents | the rehearsal above produces every listed change; the PR does not exist yet | not yet checkable — Part 2 (Tasks 5-6) |
| 5 | `README.md` and `docs/` match what `v1.5.1` does | the diff of the three pages; each new sentence checked against the code it describes (documentation check below) | met |
| 6 | `publish v1.5.1` completes: clean-clone suite and sums pass | the engineer's `publish`; the rehearsal's suite on the release commit passed in implementation's Task 4 | not yet checkable — Part 2 (Task 7) |
| 7 | `git ls-remote --tags origin` lists `v1.5.1` at the release commit | the engineer's `publish` | not yet checkable — Part 2 (Task 8) |
| 8 | `gh release view v1.5.1` shows the Release from the changelog section, `SHA256SUMS` attached | the engineer's `publish` | not yet checkable — Part 2 (Task 8) |
| 9 | After updating, the installed `codeo` and plugin report `1.5.1` | the engineer's update and rebuild | not yet checkable — Part 2 (Task 9) |

**Documentation check.** The plan names three documentation targets and the diff touches all of them. Each new sentence was read against its source and is true: `CONTRIBUTING.md:77` against `.codeo/config.json:62` (`macMode` `required`), `scripts/gate.sh:131-139` and `:684-702` (`mac_verdict`: a failure calls `gate_fail mac` and returns 1, which removes the label; no verdict exits 4 and keeps it); `.devcontainer/README.md:719` against `.devcontainer/codeo-container.sh` `ensure_clone` and `.devcontainer/codeo` `proof_fetch` (container credentials first, host token only as a fallback, nothing forwarded when the clone's config holds a redirecting key) and `scripts/codeo-init.sh:48-100` (the standalone script clones under a scoped `GIT_CONFIG_*` helper; `CODEO_NO_GH_AUTH` other than empty or `0` skips every token source); `docs/container-templates.md:228` against the same. No added sentence carries an issue number, "now", "no longer" or "used to" (grep over the added lines). The old claims (`gets the token for that one command`, `helpers are not authenticated`, `macMode` `"advisory"` as this repository's value) no longer appear in `README.md`, `docs/` or `CONTRIBUTING.md` outside `docs/plans/`. The changelog fragment's claims were each read against `scripts/gate.sh:377-403`, `:1137` and `docs/gate.md:245`. The change moves no other page; the plan's Q2 option A carve-outs are deliberate and recorded. No wiki module.

#### Review

agy found no blocking issue: it called `changelog.d/529.md` consistent with `CONTRIBUTING.md`'s `required` Mac check and the two private-repository pages consistent with each other and with the code. Two findings, both about the plan file and both checked against it:

**F1 — non-blocking, `/codeo:plan`'s, `source: agy`.** `docs/plans/2026-12-21-release-v1-5-1-531.md:119` and `:136` put a `grep -c` command that contains backticks inside a single-backtick code span, so a Markdown renderer splits the span and drops the backticks. Cosmetic: the plan is read as a working document and the commands are also in the dossier's wording. Recorded, not routed.

**F2 — non-blocking, `/codeo:plan`'s, `source: agy`.** The plan's flowchart node `C[/codeo:qc, /codeo:close: PR merges/]` uses Mermaid's parallelogram delimiter, which takes the leading `/` of `/codeo:qc` for itself, so the label renders as `codeo:qc, …`. Cosmetic and identical to the previous release plan's diagram. Recorded, not routed.

**Routing.** No blocking finding. F1 and F2 are recorded, not routed. No environment is configured, so there is no lease to release. The change is forward to `/codeo:close`; Part 2 follows the merge.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-21 — round 1: clear · cost: codeo 1.5.0 · 12m · opus-5-5 273k in + 1.8M cached / 4k out · sonnet-5-5 32k in + 1.1M cached / 5k out · agy 25k in + 12k cached / 24k out (23k thinking, 2m22s, 1 run) · time: model 3m09s · tools 8m21s · network 0m05s · engineer 0m00s · idle 0m00s · wall 11m35s · on linux-x86_64
