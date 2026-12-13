# Issue #365 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/365 |
| Branch | `fix/365-replace-gnu-only-date-u` |
| Updated | 2026-12-12 |

## Where this stands

Round 2 is clear. Round 1's two findings are fixed and verified, Q1 and Q2 are answered, and nothing is open. Next: `/codeo:close`.

## Questions

### Q1 — Is "shellcheck is clean" met by "no new shellcheck findings against the base branch"?

**Why it matters:** the fourth acceptance criterion reads "`bash tests/run.sh` passes and `shellcheck` is clean". The suite passes, but the scripts the issue names already carried findings before this change (inflight 8, intake 10, dossier-check 61, release 5, at base), and `shellcheck` is not clean on them now. This change adds no finding to any script, no new finding kind, and one SC2016 note each in `tests/qc-verdict.test.sh` and `tests/dossier-check.test.sh` (the same note those files already carry 21 and 2 times). Read strictly the criterion is not met and the change goes back to `/codeo:implement` to clear every existing finding in five scripts, which the issue does not name as work. Read as "no new findings" it is met.

**Options:**
- *Accept "no new findings against base" as the reading* (recommended): the round is clear on this criterion, and the legacy findings are triaged separately.
- *Hold to the strict reading:* the round goes back to `/codeo:implement` to clear all findings in the five scripts and their tests (a large change the plan did not call for; it may need `/codeo:plan` first).

**Answer:**
Accept "no new findings against base" as the reading (engineer, in the conversation, 2026-12-13: "go with your picks" — the recommended option).

### Q2 — What happens to the stale sentence in `docs/release-checklist.md`?

**Why it matters:** lines 202-204 say the command `prepare` runs is `printf … | LC_ALL=C sort | xargs sha256sum > SHA256SUMS`. `prepare` now hashes each covered file through a helper that uses `sha256sum` or else `shasum -a 256`, so the sentence is untrue, and the manual recovery recipe it gives fails on a stock Mac (no `sha256sum`). The output format is unchanged, so lines 163-167 (`sha256sum -c SHA256SUMS` verifies it) are still true. The plan named no documentation page and its footprint does not list this one, so editing it here needs a new `/codeo:plan` round that adds it; no code is wrong.

**Options:**
- *Fix it in this change:* the round goes back through `/codeo:plan` (footprint gains `docs/release-checklist.md`) and `/codeo:implement`, then QC again.
- *File it as its own issue* (recommended): the sentence is a doc about a manual recovery path; the verdict stays clear and the issue is filed through `/codeo:issue` after the engineer's answer.
- *Leave it:* recorded as a non-blocking finding and nothing is filed.

**Answer:**
File it as its own issue (engineer, in the conversation, 2026-12-13: "go with your picks" — the recommended option).

## Notes

- Out of scope, not yet filed (the engineer asked for triage to collect them): `tools/pins.sh` has no `shasum` fallback at lines 162 and 235; the same unpadded `wc` pattern exists in `tests/init.test.sh:158`, `tests/containers.test.sh:638`, `tests/skills.test.sh:101`, `tests/manpage.test.sh:161-170` and `scripts/spec-tests.sh:130,164`.

- Round 2 evidence so far (pass 2026-12-13): sync `sync-main: the branch already contains origin/main`; Graded base `24e3014b194b8735984cc4f1b0526e898b21c095`; `overlap.sh 365` and `overlap.sh --outside 365` print nothing; `scope.sh` gives `suite.shell=true`; build exit 0; `bash tests/run.sh` prints `all cases passed`, exit 0; no `date -d`, no `//I` sed and no `sed -i` in the covered scripts; the independent opus review has no Critical finding and no Important finding other than F4 (Q2); the Minor items are a stale header comment in `tests/portable-helpers.sh:9` that says `mv` where the code uses `cat`, the two epoch seconds before 1970 that jq 1.8.1 refuses, jq 1.6 never run, and `keep_mode` being non-atomic.

- Out of scope, not yet filed, for `/codeo:triage` (Q2): `docs/release-checklist.md:202-204` says the command `prepare` runs is `… | xargs sha256sum > SHA256SUMS`, which `write_sums` no longer is, and its manual recovery recipe fails on a stock Mac (no `sha256sum`); file it with `/codeo:issue`.

## Outcome

### Round 1 — 2026-12-12

Sync: `sync-main: merged origin/main (3 commit(s))`; no conflict. `overlap.sh 365` and `overlap.sh --outside 365` printed nothing (exit 0).
Graded base: 24e3014b194b8735984cc4f1b0526e898b21c095
Behind: merged 3 commit(s) from origin/main before grading

**Scope** (`scope.sh origin/main HEAD`): `suite.shell=true` (needed for unclassified paths: the three dossier files, `changelog.d/365.md`, `tools/release.sh`). No environment is configured.

**Build** (suite `shell`, `true`): exit 0. **Tests** (`bash tests/run.sh`, whole suite, merged tree): `all cases passed`, exit 0.

**Greps for the criteria.** No `date -d`/`date -u -d` call in `scripts/inflight.sh` or `scripts/intake.sh` (two comment lines in intake.sh match "updates … --drop", prose only). No `sed …/I` in `scripts/qc-verdict.sh` or `scripts/dossier-check.sh`. No `sed -i` in `tools/release.sh`; `sha256sum` appears only behind `command -v` guards with a `shasum -a 256` branch.

**Shellcheck 0.11.0, `-x -P SCRIPTDIR`, SC1091 excluded, head against base.** The five scripts: same counts as base (inflight 8/8, intake 10/10, qc-verdict 0/0, dossier-check 61/61, release 5/5). New files: 0 findings. Two test files gained one SC2016 note each (`tests/qc-verdict.test.sh` 21 to 22, `tests/dossier-check.test.sh` 2 to 3), the same kind the base files already carry.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | inflight/intake have no `date -d`; date handling, `days_since`, lease expiry, takeover behave identically without GNU `date` | not met — `time_epoch_of_iso` accepts impossible timestamps GNU `date` rejected (F2) | `lib/time.sh:13-19`; run: `2026-02-30T00:00:00Z` gives 1772409600 |
| 2 | no `sed …/I` in qc-verdict/dossier-check; existing case cases pass | met | greps above; `tests/qc-verdict.test.sh` label cases under the BSD stub; full suite exit 0 |
| 3 | release.sh has no `sed -i`; works with only `shasum` | met | grep above; `tests/release.test.sh` BSD-stub cases; full suite exit 0 |
| 4 | `bash tests/run.sh` passes and `shellcheck` is clean | not met as written — the suite passes; shellcheck was not clean at base and is not now, with no new kinds (see F3) | suite exit 0; shellcheck comparison above |

**BSD evidence.** The engineer's two runs of `bash tests/mac-check.sh` on a Mac (Darwin arm64, bash 5.3.20, jq-1.7.1-apple): the first failed three patterns on `wc -l` padding, the second printed `ok` for all seven patterns. That evidence is the engineer's, not this pass's.

**Documentation.** The plan says no page moves. `docs/release-checklist.md:202-204` says the command `prepare` runs is `printf … | LC_ALL=C sort | xargs sha256sum > SHA256SUMS`; `write_sums` now loops over the sorted list with a hash helper, so that sentence is untrue (F4). The changelog fragment `changelog.d/365.md` has the three headers and a bullet ending `(#365)`.

#### Review

Independent review on opus (Claude). It found one Critical and one Important defect and three Minor ones; both were reproduced here before classifying.

**Findings**

- **F1 — blocking — implement's.** `tools/release.sh:151-156` (`move_versions`) writes `sed … > "$f.new" && mv`, which creates the file at the umask mode. `sed -i` kept the mode. `templates/containers/.devcontainer/codeo` is tracked as `100755`; here the same pattern turned a 755 file into 644. `tools/man-embed.sh:66` and `scripts/containers.sh:132` then copy the mode with `chmod --reference`, so on Linux the release commit loses the executable bit on the template launcher and the rendered one. macOS hides it because `chmod --reference` fails there and the fallback restores 755. The tests compare content, never mode. The plan asked for temp-file-and-`mv`; the code did that, and the plan did not say to keep the mode, but the change is the implementer's to make right and the plan's intent (same behaviour) is plain. Cause: the temp file is a new inode at umask mode. Same pattern at the `jq … > "$config.new" && mv` line (`tools/release.sh:147`) and `set_key` should be looked at for the same loss on files with a non-default mode.
- **F2 — blocking — implement's.** `lib/time.sh:13-19` (`time_epoch_of_iso`) does not round-trip its result as `time_epoch_of_date` does. `2026-02-30T00:00:00Z` returns 1772409600 and `…T23:59:60Z` returns a value; GNU `date -u -d` refused both. Effect in `scripts/intake.sh`: `sign_of_life` (line 471) treats an impossible `since:` as a sign of life instead of "no sign of life recorded", and `queue_rows` (line 876) ranks such a wait instead of failing. Criterion 1 asks for identical behaviour, and the library header says every function returns non-zero on bad input. Cause: jq's `strptime` normalises out-of-range fields.
- **F3 — non-blocking — the issue's.** Criterion 4's "shellcheck is clean" cannot be met as written: the scripts already carried findings at base. The change adds no finding kind and no new finding in the five scripts, and one SC2016 note in each of two test files. Whether to restate the criterion is the engineer's.
- **F4 — non-blocking — plan's.** `docs/release-checklist.md:202-204` describes the command `prepare` runs, and it no longer does. The plan's claim that no page describes these dependencies was wrong for this page. The page is outside the footprint, so fixing it in this issue needs a plan round that adds it; the alternative is a separate issue.
- **F5 — non-blocking — implement's.** Minor, from the review: `time_iso_of_epoch` rejects negative epochs, so every pre-1970 date is rejected where GNU `date` accepted it (`lib/time.sh:22-23`); `move_versions` leaves `$tpl_script.new`/`$tpl_man.new` behind when `sed` fails (covered by the EXIT trap's `git clean`); `die` inside `sha256_of_stdin` runs in a `$(…)` subshell, so a user may see two messages.

Declined by the reviewer, recorded: `date +%s%N` (`scripts/intake.sh:327`, out of scope by decision); jq 1.6 behaviour on macOS (not testable here; your Mac run used jq 1.7.1); `timeout`/`gtimeout`, a macOS CI runner and `tests/fixtures/agy/capture.sh` (out of scope by the issue).

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-13

Sync: `sync-main: the branch already contains origin/main`; no merge. `overlap.sh 365` and `overlap.sh --outside 365` printed nothing (exit 0).
Graded base: 24e3014b194b8735984cc4f1b0526e898b21c095

**Scope** (`scope.sh origin/main HEAD`): `suite.shell=true` (needed for the dossier files, `changelog.d/365.md`, `tools/release.sh`). No environment is configured.

**Build** (suite `shell`, `true`): exit 0. **Tests** (`bash tests/run.sh`, whole suite, HEAD `9d8bcd3`): `all cases passed`, exit 0.

**Greps for the criteria.** No `date -d`/`date -u -d` in `scripts/inflight.sh` or `scripts/intake.sh`; no `sed …/I` in `scripts/qc-verdict.sh` or `scripts/dossier-check.sh`; no `sed -i` and no `mv` call in `tools/release.sh` (one comment line mentions `mv`). Run against `lib/time.sh`: `2026-02-30T00:00:00Z` and `2026-12-12T23:59:60Z` are refused, `2024-02-29T12:00:00Z` gives 1709208000, `1969-12-31` gives -86400.

**Shellcheck 0.11.0, `-x -P SCRIPTDIR`, SC1091 excluded, head against base, by finding code.** The five scripts have the same codes and counts as base (inflight SC1007 6 / SC1010 1 / SC2016 1; intake SC1007 5 / SC2015 1 / SC2100 4; qc-verdict none; dossier-check SC1007 4 / SC1087 1 / SC2001 2 / SC2015 1 / SC2034 1 / SC2329 52; release SC1007 2 / SC2015 2 / SC2034 1). The new files have none. `tests/qc-verdict.test.sh` goes from 21 to 22 SC2016 and `tests/dossier-check.test.sh` from 2 to 3; the other test files are unchanged.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | inflight/intake have no `date -d`; date handling, `days_since`, lease expiry, takeover behave identically without GNU `date` | met | grep above; `lib/time.sh` round trip; `tests/portable-time.test.sh`, `tests/inflight.test.sh` and `tests/intake-lease.test.sh` under the BSD stubs, including `steal_reads_an_impossible_since_as_no_sign_of_life`; full suite exit 0 |
| 2 | no `sed …/I` in qc-verdict/dossier-check; existing case cases pass | met | grep above; `tests/qc-verdict.test.sh` label cases under the BSD `sed`; full suite exit 0 |
| 3 | release.sh has no `sed -i`; works with only `shasum` | met | grep above; `tests/release.test.sh` BSD-stub cases and `prepare_keeps_the_file_modes`; full suite exit 0 |
| 4 | `bash tests/run.sh` passes and `shellcheck` is clean | met, read as "no new findings against base" (Q1, engineer's answer) | suite exit 0; shellcheck comparison above |

**BSD evidence.** The engineer's `bash tests/mac-check.sh` on a Mac (Darwin arm64, GNU bash 5.3.20, jq-1.7.1-apple) printed `ok` for all seven patterns on the round 3 tree (`b8fdd3d`; later commits are dossier files only). That evidence is the engineer's, not this pass's. jq 1.6 has not been run anywhere.

**Documentation.** The plan says no page moves. `docs/release-checklist.md:202-204` still names `xargs sha256sum` as the command `prepare` runs, which is untrue, and its manual recovery recipe needs `sha256sum` (F4, Q2). Lines 163-167 stay true: the file format is unchanged. `changelog.d/365.md` has the three headers and a bullet ending `(#365)`.

#### Review

Independent review on opus (Claude): no Critical finding. Its one Important finding is F4; it confirmed both round 1 fixes (the file mode kept through `prepare`, impossible times refused) and found the `sed` patterns, the `SHA256SUMS` format and every `wc` use equivalent to base.

**Findings**

- F1 (blocking in round 1) — fixed by `bb7c007`: `keep_mode` keeps the file mode at every edit in `tools/release.sh`; `prepare_keeps_the_file_modes` checks it through git.
- F2 (blocking in round 1) — fixed by `bb7c007`: `time_epoch_of_iso` round-trips, so impossible times are refused.
- F3 — non-blocking — the issue's: criterion 4's wording; answered by Q1, the reading is "no new findings against base".
- F4 — non-blocking — plan's: the stale sentence and macOS-failing recipe in `docs/release-checklist.md:202-204`; Q2: filed separately, recorded under `## Notes` for `/codeo:triage`.
- F5 — non-blocking — implement's: `tests/portable-helpers.sh:9` header says `mv` where `edit_in_place` uses `cat`; the two epoch seconds before 1970 (`…23:59:58Z`, `…23:59:59Z`) stay refused because jq 1.8.1 cannot read them; jq 1.6 never run; `keep_mode` is not atomic (`restore_tree` recovers a partial write); `die` inside `sha256_of_stdin` runs in a `$(…)` subshell and can print two messages.

No issue was filed by this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-12 — round 1: back to implement (F1 launcher mode lost by temp-file-and-mv, F2 impossible ISO times accepted) · cost: codeo 1.1.1 · 12m · opus-5-5 218k in + 2M cached / 17k out · sonnet-5-5 144k in + 1.3M cached / 8k out · time: model 2m44s · tools 9m39s · network 0m00s · engineer 0m00s · idle 0m00s · wall 12m23s · on linux-x86_64
- 2026-12-13 — round 2 graded up to the verdict; Q1-Q2 raised (shellcheck reading; release-checklist sentence) · cost: codeo 1.1.1 · 12m · opus-5-5 367k in + 3.9M cached / 27k out · sonnet-5-5 35k in + 724k cached / 5k out · time: model 5m50s · tools 6m40s · network 0m00s · engineer 0m00s · idle 0m00s · wall 12m30s · on linux-x86_64
- 2026-12-13 — round 2: clear after Q1-Q2 answered (F1-F2 fixed in bb7c007; F3-F5 non-blocking) · cost: codeo 1.1.1 · 14m · opus-5-5 367k in + 3.9M cached / 27k out · sonnet-5-5 41k in + 1.5M cached / 11k out · time: model 6m30s · tools 6m44s · network 0m00s · engineer 1m06s · idle 0m00s · wall 14m20s · on linux-x86_64
