# Issue #365 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/365 |
| Branch | `fix/365-replace-gnu-only-date-u` |
| Updated | 2026-12-12 |

## Where this stands

Round 1 is graded and sent back to `/codeo:implement`: a release regression (F1) and an invalid-time gap against criterion 1 (F2). Nothing is open.

## Questions

None.

## Notes

- Out of scope, not yet filed (the engineer asked for triage to collect them): `tools/pins.sh` has no `shasum` fallback at lines 162 and 235; the same unpadded `wc` pattern exists in `tests/init.test.sh:158`, `tests/containers.test.sh:638`, `tests/skills.test.sh:101`, `tests/manpage.test.sh:161-170` and `scripts/spec-tests.sh:130,164`.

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

## Log

- 2026-12-12 — round 1: back to implement (F1 launcher mode lost by temp-file-and-mv, F2 impossible ISO times accepted) · cost: codeo 1.1.1 · 12m · opus-5-5 218k in + 2M cached / 17k out · sonnet-5-5 144k in + 1.3M cached / 8k out · time: model 2m44s · tools 9m39s · network 0m00s · engineer 0m00s · idle 0m00s · wall 12m23s · on linux-x86_64
