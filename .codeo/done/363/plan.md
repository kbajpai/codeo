# Issue #363 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/363 |
| Branch | `fix/363-make-no-jq-cases-tests` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Done: the plan is approved and written to `docs/plans/2026-12-12-no-jq-sigpipe-363.md` (unstaged). Q1-Q3 are answered; nothing is open. Next: `/codeo:implement`.

## Questions

### Q1 — How do the no-jq cases hand the hook its input?

**Why it matters:** this is the fix itself. Today four statements (`tests/home-guard.test.sh:428`, `:434`, `:441`, `:449`) run `file_json … | ( … "$BASH" "$hook")`. Without `jq` the hook exits without reading stdin, so `jq` in `file_json` writes to a closed pipe, dies of SIGPIPE, and `pipefail` reports 141. Line 434 has no `|| rc=$?`, so there `set -e` ends the file silently with 141: that is the "six exits of 141 with an empty log" #338's QC could not pin down.
**Options:**
- **(a) Build the JSON first, then give it to the hook as a here-string: `j=$(file_json …)`, then `out=$( ( … "$BASH" "$hook") <<<"$j" 2>/dev/null) || rc=$?` (recommended).** No producer process is left to race the hook, so there is nothing to kill. Line 434 also gets `|| rc=$?` and a status assertion, so a wrong status there is named instead of ending the file silently. It is the form `CONTRIBUTING.md` already prescribes for `grep -q`.
- **(b) Keep the pipe and shield the producer (`{ file_json … || true; } | …`).** Smaller diff, but it hides any real `file_json` failure and leaves `jq`'s "broken pipe" noise to chance.
- **(c) Make the hook read its stdin before exiting.** The issue puts changing `hooks/home-guard.sh` out of scope. The fix does not show the hook needs it: the only caller harmed is this test, so I would leave the hook alone and file nothing for it unless you say otherwise.

**Answer:**
Go with your picks (the engineer, in the conversation, 2026-12-12, "Approved"): (a), build the JSON first and give it to the hook as a here-string; the hook is not changed.

### Q2 — The same shape exists once more in this file, outside the no-jq cases. Does it go in?

**Why it matters:** the hook also exits without reading stdin when `CODEO_HOME_EDITS=allow`, and `tests/home-guard.test.sh:129` (`out=$(hook "$j" CODEO_HOME_EDITS=allow)`) feeds it through the `hook()` helper's `printf '%s' "$json" | ( … )` (line 54). The producer there is a shell builtin that writes at once, so the race is far narrower and nobody has seen it fail, but it is the same defect and would end the file the same silent way. Your answer at intake was "no-jq cases only", and the issue says to list others as follow-ups. No other test file has the shape (`tests/live-signal.test.sh` pipes into a hook that always reads).
**Options:**
- **Change the `hook()` helper to the here-string form too, in this plan (recommended).** One line in the same file, same fix, and it closes the class for every case in the file. Widens the issue's scope by that one line.
- **Leave it and file it as its own issue with `/codeo:issue`.** Keeps the issue's literal scope; costs a whole workflow for one line.
- **Leave it and only note it** in the plan as a known, unseen follow-up.

**Answer:**
Go with your picks (the engineer, in the conversation, 2026-12-12, "Approved"): change the `hook()` helper to the here-string form too, in this plan.

### Q3 — How is the fix proved, given the flake does not show up on an idle machine?

**Why it matters:** the first criterion's 100-run repeat passes on the unfixed file too when the machine is quiet (it passed here), so on its own it cannot show the fix did anything. I found a deterministic reproduction: with a `jq` on `PATH` that sleeps 0.1 s before running the real one, the unmodified file fails every time (`no jq status: want [0] got [141]`, then exit 141; about 2 minutes). The plan's shape depends on what becomes permanent.
**Options:**
- **Use the slow `jq` as the plan's red/green proof only, and run the criterion's 100-run repeat (8 at a time, `taskset -c 0,1`) in this container as the final check (recommended).** Nothing new stays in the suite; the reproduction is written into the plan and the changelog fragment is the only other file.
- **Also keep it as a permanent test** (a fixture `tests/fixtures/slow-jq/jq` and a new `tests/home-guard-slow-jq.test.sh` that reruns the file under it). Guards against the pattern coming back, at about 2 minutes more per suite run.
- **Add a static guard instead:** extend `tests/pipefail-safe.test.sh` to fail a statement that pipes into `"$hook"`. Cheap at run time, but it is new scanner behaviour beyond this issue.

**Answer:**
Go with your picks (the engineer, in the conversation, 2026-12-12, "Approved"): the slow `jq` is the plan's red/green proof only; the 100-run repeat is the final check; nothing new stays in the suite.

## Notes

- 2026-12-12 — Reproduction (read-only, shim kept outside the repository): `PATH=<dir with a jq that sleeps 0.1 s then execs /usr/bin/jq>:$PATH bash tests/home-guard.test.sh` on the unmodified tree → `FAIL: home_guard_says_it_is_not_checking_without_jq — no jq status: want [0] got [141]`, exit 141 after 2m04s. A plain run exits 0.
- 2026-12-12 — Other workflow in flight: #357 (`feat/357-strip-host-credentials-agy-s`, kbajpai, at `init`, nothing changed yet), so it has no footprint to compare; nothing overlaps so far.
- 2026-12-12 — No invariants document, no shared environment, no `wiki` module; the `plan/plan-shape`, `plan/proof-of-done` and `plan/wiki-rules` overlay points do not exist (exit 3). Output shape: a plan under `docs/plans/`, no reference doc.

## Outcome


Plan: `docs/plans/2026-12-12-no-jq-sigpipe-363.md` (unstaged, for the engineer to commit). Shape: an executable plan under `docs/plans/`, no reference doc.

**Decisions.** Q1: the four no-jq statements build the JSON first and pass it to the hook as a here-string; `hooks/home-guard.sh` is not changed. Q2: the `hook()` helper takes the same fix (one line, same file). Q3: a `jq` that sleeps 0.1 s is the red/green proof, kept outside the repository; the 100-run repeat (8 at a time, 2 CPUs) is the final check. Rejected: shielding the producer with `|| true`; making the hook read stdin; a permanent slow-jq test; a static scanner rule.

**Cause.** Without `jq` (and under `CODEO_HOME_EDITS=allow`) the hook exits without reading stdin, so the producer dies of SIGPIPE and `pipefail` reports 141; line 434 had no `|| rc=$?`, which ended the file silently.

**Documentation.** `CONTRIBUTING.md` (Tests), one sentence; `changelog.d/363.md`. No `docs/` page and no wiki page moves.

### Footprint

```
files:       tests/home-guard.test.sh, CONTRIBUTING.md, changelog.d/363.md, docs/plans/2026-12-12-no-jq-sigpipe-363.md
wiki:        none
exclusive:   none
sequenced:   none
```

## Log

- 2026-12-12 — Q1-Q3 raised · cost: codeo 1.1.1 · 4m · fable-5-2 81k in + 592k cached / 10k out · time: model 1m37s · tools 2m26s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m03s · on linux-x86_64
- 2026-12-12 — planned: docs/plans/2026-12-12-no-jq-sigpipe-363.md · cost: codeo 1.1.1 · 13m · fable-5-2 86k in + 694k cached / 11k out · sonnet-5-5 94k in + 680k cached / 9k out · time: model 2m58s · tools 2m44s · network 0m00s · engineer 7m32s · idle 0m00s · wall 13m14s · on linux-x86_64
