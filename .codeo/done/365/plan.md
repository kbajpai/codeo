# Issue #365 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/365 |
| Branch | `fix/365-replace-gnu-only-date-u` |
| Updated | 2026-12-12 |

## Where this stands

Finished. Q1-Q3 answered, the plan is approved and written at `docs/plans/2026-12-12-gnu-free-core-scripts-365.md`, unstaged. The footprint check prints nothing and no exclusive resource is named. Next: commit the plan, then `/codeo:implement`. The earlier text of this section, from the question round, is superseded.

(Round 1 summary kept below.)

Round 1. The code is read and the approach is settled where the issue settles it (see Notes). Three things the issue leaves open would change the plan's tasks: Q1-Q3. No draft is written until they are answered. No other workflow in flight overlaps this one so far (`inflight.sh --except 365`: #355 has a footprint and shares no file; #334 and #368 have none yet and no changed files).

## Questions

### Q1 — Should this change make the five named test files run on macOS too, or only check them?

**Why it matters:** the issue's requirement says to "check the corresponding tests … so they can run on macOS too", but no acceptance criterion requires it. The tests hold about 35 GNU-only calls: `date -u -d '1 minute ago'` and the like (8, all in `tests/intake-lease.test.sh`, plus a `date` stub at line 1086 that itself calls `date -d`), `sed -i` (17, across `intake-lease`, `release` and `dossier-check`, one of them using GNU's `0,/re/` address and `1i` form), and `sha256sum` (6, in `tests/release.test.sh`). Converting them is roughly as much work as the script fixes themselves, and without it `bash tests/run.sh` still fails on a Mac after this merges.

**Options:**
- *Convert all of them in the five named files* (recommended): a small shared helper in the tests for "ISO time N seconds from now", "edit this file in place" and "sha256 of a file", and every call site moved to it. `tests/inflight.test.sh` and `tests/qc-verdict.test.sh` need nothing.
- *Convert only what the new cases need:* the script fixes and their new cases are portable, the existing GNU-only test lines stay, and I file the rest as its own issue through `/codeo:issue`.

**Answer:**
Convert all of them in the five named files (engineer, in the conversation, 2026-12-12: accepted the recommendation).

### Q2 — Three GNU-only spots are outside the issue's list. Which of them belong in this change?

**Why it matters:** each widens the footprint beyond what the issue names, and the first decides whether `inflight.sh` works on macOS at all after this change.

- (a) `scripts/inflight.sh:209` uses the same `sed -E '…//I'` as `qc-verdict.sh` and `dossier-check.sh`. The issue lists only the `date` lines of that file. On macOS it aborts the `verdict:` line of every workflow that has a `qc.md`.
- (b) `tools/pins.sh:162` and `:235` require `sha256sum` with no `shasum` fallback, the same fault the issue names in `tools/release.sh`. `pins.sh` is not named in the issue.
- (c) `scripts/intake.sh:324` builds a commit nonce from `date -u +%s%N`. BSD `date` prints a literal `N` there, so the nonce loses its nanoseconds but still holds the PID and `$RANDOM`. Nothing fails.

**Options:**
- *(a) in this change, (b) filed as its own issue, (c) left alone* (recommended): (a) is the same bug in a file the issue already covers; (b) is a different tool with its own tests (`tests/pins.test.sh`) and is better reviewed alone; (c) is harmless.
- *(a) and (b) in this change, (c) left alone.*
- *Only what the issue lists:* (a) and (b) are both filed separately.

**Answer:**
(a) in this change, (b) `tools/pins.sh` filed as its own issue, (c) left alone (engineer, in the conversation, 2026-12-12: accepted the recommendation).

### Q3 — Do you want a task that you run on your Mac before this closes, or is the proof inside the container enough?

**Why it matters:** a macOS CI runner is out of scope, so nothing in the container actually runs BSD `date`, `sed` or `shasum`. In the container I can prove the change two ways: a scan that fails when any covered script holds `date -d`, `sed -i`, a `sed` `I` flag or a bare `sha256sum` (the pattern of `tests/serve-portable.test.sh`), and cases that run the scripts with a stub `date` that refuses `-d`, a stub `sed` that refuses `-i` and the `I` flag, and `sha256sum` hidden from `PATH`. That proves the GNU flags are gone, not that the replacements behave the same on a real Mac (for example how the Mac's `jq` handles `fromdateiso8601`). A Mac run closes that gap but is a task only you can do, marked `Runs on: the engineer's host`.

One fact bears on it: these scripts already need bash 4 or later (`dossier-check.sh` uses `${text,,}`), so "stock macOS" here means the stock BSD tools with a newer bash and `jq` installed, not `/bin/bash` 3.2. I plan to keep that as it is and not lower the scripts to bash 3.2.

**Options:**
- *Container proof plus one Mac task* (recommended): the last task is one command you run on the Mac, `bash tests/run.sh` limited to the covered suites, and you paste the result. If you choose this, say which shell you type in there (zsh, bash, other) and whether `bash` 4+ and `jq` are installed, so the command is written for it.
- *Container proof only:* the scan and the stub cases are the whole proof, and the plan's Global Constraints say that no real BSD run was made.

**Answer:**
Container proof plus one Mac task, accepted (engineer, in the conversation, 2026-12-12). The Mac types in zsh, has bash 5 and `jq` installed.

## Notes

Decided from the issue and the code, not asked:

- **Time handling moves to `jq`**, as the issue requires and as `lib/clock.jq` does: `fromdateiso8601` to read, `todateiso8601` to print. A calendar date is checked by a round trip (parse, print, compare with the input), because `jq` normalises `2026-02-30` to 2 March where GNU `date -d` refuses it; without the round trip `valid_date` would start accepting dates it rejects today. `scripts/intake.sh` does not call `jq` today, so this makes `jq` a requirement of `intake.sh`; codeo already requires it everywhere else (`config.sh`).
- **One shared helper** for the conversions, sourced by `inflight.sh` and `intake.sh`, in place of the nine inline `date -d` calls.
- **Case-insensitive label strip** without the `I` flag: the label is matched with explicit classes (`[Vv][Ee][Rr]…`) or stripped after a case-insensitive `grep`, so the accepted and rejected spans stay exactly as they are; the three scripts share one pattern today and keep sharing one.
- **`tools/release.sh`**: `sed -E … > file.new && mv`, as the same function already does for `jq`; one `sha256` helper that picks `sha256sum` or `shasum -a 256`, as `lib/container-stamp.sh` and `scripts/wiki.sh` do, used for writing, checking and the publish-time tool check.
- **One pull request.** The four parts are small and share the regression scan.
- **Documentation:** no page under `docs/` describes the GNU dependence, so likely none moves; `changelog.d/365.md` is added, as for #357, #363 and #371. The draft will say so under Global Constraints.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-12-gnu-free-core-scripts-365.md` (unstaged, awaiting the engineer's commit) |
| Shape | an executable plan under `docs/plans/`, nine tasks; no reference doc, since no standing decision is made |

**Decisions.**
- Time handling moves to `jq` (`fromdateiso8601` / `todateiso8601`) in a new `lib/time.sh` sourced by `inflight.sh` and `intake.sh`; dates are validated by a round trip so `2026-02-30` stays refused. `intake.sh` now needs `jq`.
- The `sed ...//I` label strip becomes explicit `[Vv]` classes in `qc-verdict.sh`, `dossier-check.sh` and `inflight.sh:209` (Q2a).
- `tools/release.sh`: temp-file-and-`mv` edits; one `sha256` helper choosing `sha256sum` or `shasum -a 256`; `sha256sum -c` replaced by per-line hash comparison.
- Q1: all GNU-only calls in the five named test files are converted through `tests/portable-helpers.sh`. Q2: (a) in, `tools/pins.sh` to be filed as its own issue, `date +%s%N` left alone. Q3: container proof (scan plus stubbed-`PATH` run of the five test files, in `tests/gnu-free.test.sh`) and a final Mac task, `bash tests/mac-check.sh`.
- Bash stays 4.3+; one pull request.

**Options rejected.** Converting only the new cases' tests and filing the rest; fixing `tools/pins.sh` here; container proof only; lowering the scripts to bash 3.2; `sha256sum -c` through `shasum -c` (its `--quiet` is not known to exist on macOS).

**Documentation pages the plan changes.** None under `docs/`; the README already states bash 4.3 and `jq`. A changelog fragment `changelog.d/365.md` is the only record (Task 8). No wiki module.

**Intake questions resolved.** None were open.

**Follow-up not yet filed.** `tools/pins.sh` requires `sha256sum` with no `shasum` fallback (`tools/pins.sh:162`, `:235`); to be filed with `/codeo:issue`.

### Footprint

```
files:      lib/time.sh, scripts/inflight.sh, scripts/intake.sh, scripts/qc-verdict.sh, scripts/dossier-check.sh, tools/release.sh, tests/portable-helpers.sh, tests/portable-time.test.sh, tests/gnu-free.test.sh, tests/mac-check.sh, tests/inflight.test.sh, tests/intake-lease.test.sh, tests/qc-verdict.test.sh, tests/dossier-check.test.sh, tests/release.test.sh, changelog.d/365.md, docs/plans/2026-12-12-gnu-free-core-scripts-365.md
wiki:       none
exclusive:  none
sequenced:  none
```


## Log

- 2026-12-12 — Q1-Q3 raised · cost: codeo 1.1.1 · 1m · fable-5-2 91k in + 675k cached / 6k out · time: model 1m04s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m12s · on linux-x86_64
- 2026-12-12 — planned: docs/plans/2026-12-12-gnu-free-core-scripts-365.md · cost: codeo 1.1.1 · 15m · fable-5-2 94k in + 897k cached / 10k out · sonnet-5-5 118k in + 927k cached / 21k out · time: model 4m04s · tools 0m37s · network 0m00s · engineer 9m57s · idle 0m00s · wall 14m38s · on linux-x86_64
