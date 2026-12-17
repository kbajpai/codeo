# Issue #467 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/467 |
| Branch | `feat/467-release-v1-3-0-main` |
| Owner | kbajpai |
| Updated | 2026-12-17 |

## Where this stands

Planned and approved. Q1-Q4 answered, no overlap with any other workflow, no exclusive resource. Next: review and commit `docs/plans/2026-12-17-release-v1-3-0-467.md`, then `/codeo:implement`.

## Questions

### Q1 — How does this branch relate to the `release/v1.3.0` pull request?

**Why it matters:** `release.sh publish` tags the tip of `origin/main`, and the release pull request carries no dossier (`docs/release-checklist.md` step 6). The fixes below (Q2-Q4 and the test in Notes) either merge first on this branch's own pull request, or ride in the release pull request beside `prepare`'s output. It sets the number of tasks before the release and what `/codeo:close` opens (`Refs #467`, so the merge does not close the issue before `publish`).
**Options:**
- (a) *fixes first*: this branch's PR carries the fragment, test and documentation fixes and the dossier, graded by `/codeo:qc`, and merges; then `release/v1.3.0` is cut from that `main` in a worktree. Same shape as #286, #340 and #450. Recommended.
- (b) *fixes in the release PR*: one PR, but larger, and the fixes are not graded.
- (c) *no fixes*: release from today's `main`. Not possible: the suite fails on the release commit without the test fix, so `publish` would refuse.

**Answer:**
(a) fixes first — merge the test, doc and changelog-fragment fixes on this branch's PR first (graded by `/codeo:qc`), then cut `release/v1.3.0` from `main` afterwards. (Engineer, 2026-12-17.)

### Q2 — Which documentation findings are fixed before the release?

**Why it matters:** the acceptance criterion is that `README.md` and `docs/` match what v1.3.0 does. An audit of `README.md`, `docs/*.md` and the man page against #455, #456, #457 and #463 found most pages current (every new command, flag, key and variable is documented; `bash tests/readme.test.sh`, `links.test.sh` and `manpage.test.sh` pass), and these items, the first three re-checked by me against the code:

*Group A, wrong:*
1. `docs/setting-up.md:83` says "Seven more checks print only in some places"; `scripts/doctor.sh` prints eight, the new one being `gate` (only when `gate.mode` is `local`, or `fail` for an invalid mode). Its trailing cross-reference list lacks **gate.** too. `docs/skills.md:377` already says eight.
2. `docs/troubleshooting.md:316` says "Checks from /codeo:doctor (28 entries)"; the block now holds 29 (the new **gate.** entry at `:420`).
3. `docs/review-engine.md:152` says "no configuration key turns it on" (the `pr` point), and `:121`/`:56` say the same in other words; since #457, `scripts/gate.sh:744` runs `review.sh run pr --base` whenever `gate.prReview` is `advisory` or `required`. No *skill* calls `pr`, which stays true. The page never mentions the gate.

*Group B, small gaps in docs only:*
4. `docs/gate.md` is linked only from `README.md:60`, not from `docs/configuration.md`'s `gate.*` rows, the `gate.` troubleshooting entry or `docs/skills.md`; and it has no `[README]` back-link line under its title like the other pages.
5. `docs/setting-up.md:81` says the `ruleset` row shows ❌ on a new repository, without saying that with `gate.mode: local` the seven ruleset rows read `not checked, gate.mode is local`.
6. `docs/gate.md` "Setting it up" says the `gate` row appears "only for `local` mode"; it also prints `fail` for any other invalid `gate.mode` value.

*Group C, not touched here (proposed: promised under `## Notes` of `implement.md` for `/codeo:triage`):*
7. `codeo.1` and `codeo gate --help` say `status` prints "the settings and who holds the lock"; `cmd_status` also prints the queue. Both are in the covered file set, so a fix moves `SHA256SUMS`, the man-page copy in the template and its stamp, and needs `containers.sh --force`: more machinery than a wording gap is worth in a release.
8. `docs/skills.md:377` does not name the private-repository remedy `plugin-pin` now prints (`troubleshooting.md:335` does).
9. `clock.sh log` and `clock.sh table` now stop with a usage line on an extra argument; no page in `docs/` says so (the fragment does).

**Options:** A + B (groups A and B fixed, C promised) · A only · A + B + 7 (the man page and `--help` too) · other.
**My recommendation:** A + B.

**Answer:**
A + B — fix Groups A and B before release, and promise Group C (items 7–9) under `## Notes` for `/codeo:triage`. (Engineer, 2026-12-17.)

### Q3 — What should the changelog's `Config schema:` line say?

**Why it matters:** `publish` refuses a section that does not open with `Config schema:`, and the checklist says to read it against the release's real schema. Rehearsal assembled `Config schema: unchanged`, which is wrong: #457 adds the optional keys `gate.mode`, `gate.macHost`, `gate.macMode`, `gate.prReview` and `gate.queueLabel`, and #463 adds `clock.chat`, `clock.comment` and `clock.stepTokens` (`lib/config-keys.tsv`). All four fragments say `unchanged`, and `tools/changelog.sh assemble` refuses fragments whose `Config schema:` lines differ, so one fragment cannot carry the correct text while the rest say `unchanged`. (#450 had the same problem with `prune.keep`.)
**Options:**
- (a) delete the `Config schema: unchanged` line from `455.md`, `456.md` and `463.md`, and give `457.md` the line `Config schema: 1 (adds the optional gate.* and clock.* keys; a config without them is unchanged)`. The section then opens with it. Recommended.
- (b) put the new text in all four fragments. Same result, noisier diff.
- (c) leave `unchanged`.

**Answer:**
(a) delete `Config schema: unchanged` from `455.md`, `456.md` and `463.md`, and put `Config schema: 1 (adds the optional gate.* and clock.* keys; a config without them is unchanged)` in `457.md`. (Engineer, 2026-12-17.)

### Q4 — What should the `Shared state:` and `Safe to bump mid-workflow:` lines say?

**Why it matters:** the checklist wants `Shared state:` to name every convention a script or skill reads back. As assembled it is `unchanged; unchanged; unchanged; the clock comment record gains a top-level models list…`, three `unchanged` in front of the one real entry. #457 also has real state: `scripts/gate.sh` keeps a `gate.lock` and its run state in a directory under the git common directory (`gate.sh:110,192`); nothing reads it before this release, and no older file is read differently, but a reader of the line should know it exists. `Safe to bump` assembles as two `yes` clauses (#456's step, #463's note), which reads fine; no change needed.
**Options:**
- (a) delete `Shared state: unchanged` from `455.md` and `456.md`; give `457.md` `Shared state: new gate state under the git common directory (a gate.lock and its run records), read only by codeo gate; nothing older reads it`; leave `463.md` as it is. Recommended.
- (b) only delete the `unchanged` lines; say nothing about the gate state.
- (c) leave as assembled.

**Answer:**
(a) delete `Shared state: unchanged` from `455.md` and `456.md`, add the `gate.lock` / run-records `Shared state:` line to `457.md`, and leave `463.md` and `Safe to bump mid-workflow:` as they are. (Engineer, 2026-12-17.)

## Notes

- 2026-12-17 — the version. `main` holds four enhancement fragments (#455, #456, #457, #463) and the #460 test fix; no breaking change and no config change that needs a bump, so v1.3.0 (a minor) is right, as the issue's Q1 answered. No question needed.
- 2026-12-17 — release-commit suite, rehearsed (`prepare v1.3.0` on `fd34853`, then `bash tests/run.sh`): two files failed.
  - `tests/clock-skills.test.sh:250` greps `changelog.d/463.md` for `extra argument`; `prepare` deletes every fragment, so `publish`'s clean-clone suite would refuse the release. It is the class #450's Task 7 fixed for `host-launch.test.sh`. Plan: where the fragment is gone, read the same words from `CHANGELOG.md`'s `v1.3.0` section. Not a question: without it nothing can be released.
  - `tests/review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails (want exit 15, got 127) on this branch too. This session's `rm` is a harness wrapper (`/workspaces/.claude/rm-guard/…/rm`) that the test's `rm` shim execs, so it is this sandbox's, not the code's: `ci` on `main` is `success` at `fd34853`. The plan will not touch it; the engineer's host run of `publish` is the real proof, and the plan names it as the thing to report if it fails there.
- 2026-12-17 — the release PR's CHANGELOG date is the UTC date the PR opens; Task for it passes `--date` and checks `gh pr view --json createdAt`.
- 2026-12-17 — the Group C items (Q2 7-9) are promises for `/codeo:triage`: the `codeo gate status` wording in `codeo.1` and `--help`; the private-repo remedy in `docs/skills.md`'s `plugin-pin` text; the `clock.sh log|table` extra-argument usage line in `docs/`.


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-17-release-v1-3-0-467.md` (unstaged, awaiting the engineer's commit) |
| Shape | scoped, executable plan under `docs/plans/`; no reference doc (no architectural choice) |

**Decisions.** Version v1.3.0 (four enhancement fragments, no breaking change). Two PRs (Q1 a): this branch's PR carries the fixes and the dossier, then `release/v1.3.0` is cut from the merged `main`. Documentation Groups A and B fixed, Group C promised for `/codeo:triage` (Q2). `Config schema:` in `457.md` only (Q3 a); `Shared state:` unchanged lines dropped and a gate-state line added (Q4 a). Also planned: `tests/clock-skills.test.sh` reads `CHANGELOG.md` once `changelog.d/463.md` is assembled away (found by rehearsal).
**Rejected.** Fixes inside the release PR; releasing with no fixes (the suite fails on the release commit); fixing the man page and `--help` wording now (moves covered files and `SHA256SUMS`); touching `review.test.sh` (a sandbox-only failure, CI on `main` is green).
**Documentation pages the plan changes:** `docs/setting-up.md`, `docs/troubleshooting.md`, `docs/review-engine.md`, `docs/gate.md`, `docs/configuration.md`, `docs/skills.md`. No wiki module. No intake question was resolved here.

### Footprint

```
files:      changelog.d/455.md, changelog.d/456.md, changelog.d/457.md, changelog.d/463.md, tests/clock-skills.test.sh, docs/setting-up.md, docs/troubleshooting.md, docs/review-engine.md, docs/gate.md, docs/configuration.md, docs/skills.md, docs/plans/2026-12-17-release-v1-3-0-467.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-17 — Q1-Q4 raised · cost: codeo 1.2.0 · 14m · fable-5-2 92k in + 867k cached / 6k out · sonnet-5-5 238k in + 3.3M cached / 24k out · time: model 3m55s · tools 8m20s · network 1m52s · engineer 0m00s · idle 0m00s · wall 14m07s · on linux-x86_64
- 2026-12-17 — planned: docs/plans/2026-12-17-release-v1-3-0-467.md · cost: codeo 1.2.0 · 46m · fable-5-2 92k in + 867k cached / 6k out · sonnet-5-5 268k in + 5.2M cached / 45k out · time: model 6m18s · tools 8m20s · network 1m50s · engineer 30m03s · idle 0m00s · wall 46m31s · on linux-x86_64
