# Issue #299 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/299 |
| Branch | `fix/299-codeo-serve-authorize-refuses-pool` |
| Updated | 2026-12-07 |

## Where this stands

Round 2 graded at `dece33e`: F1 is fixed, every acceptance criterion is met, no blocking finding. Verdict: clear, forward to `/codeo:close`. Nothing is open in this file.

## Questions

### Q1 — #292 also lists `tests/codeo-help.test.sh`, which this branch changed outside its footprint: proceed beside it, or wait?

**Why it matters:** `overlap.sh` printed `292	tests/codeo-help.test.sh`: #292 (branch `fix/292-fix-open-findings-local-build`, assignee kbajpai, step `plan`) lists that file and this branch adds the case `case_serve_login_sentence_is_the_same_everywhere` to it (the file is not in this plan's footprint). Two branches adding cases to one test file merge with a text conflict at the case list, which the second to merge resolves by keeping both.

**Options:** *proceed and coordinate* (recommended) · *sequence after #292* · *re-scope* (drop the test, which pins that help, man page and README carry one sentence).

**Answer:**
Proceed & coordinate (the engineer's choice in the session, recorded here by the skill).

## Notes

- Promised later work, no issue number: `docs/uninstalling.md:56` says to run `codeo serve uninstall` on a pool host "when it ran `codeo serve install`", but `authorize` now leaves a `serve.conf` with `owner=` on every enrolled host and `serve remove` does not delete it, so a later `add` from another GitHub login is refused (the refusal names the way out).
- Promised later work, no issue number: `docs/troubleshooting.md:30` sends a reader to `codeo serve check` and `codeo serve install` "when it reports something missing", which on a pool-only host drops the pool key line (`.devcontainer/README.md:489`); that was true before this change, which makes such hosts the normal case.
- Promised later work, no issue number: the mismatch refusal in `.devcontainer/codeo-serve.sh` (`cmd_authorize`) tells a reader to "run codeo serve install here as <sent>", but `install` needs the home image on that host (`choose_image`, `codeo-serve.sh:590`) and the README (lines 489-490) says a pool host should not also run `install`; `codeo serve uninstall` removes the recorded login, key line and volume without a warning. The wording is the plan's (Q2); the way out for a pool host should name `uninstall` and what it removes. The message appears in the same words in the README, `docs/setting-up.md:104` and `tests/serve.test.sh`.
- Promised later work, no issue number: `docs/troubleshooting.md:32-36` and `:59` call the recorded login the one `codeo serve install` recorded and tell a reader to run `install` again; on a pool host `authorize` records it.
- Promised later work, no issue number: comments at `.devcontainer/codeo-serve.sh:163` and `:636` ("Only install writes owner=") and `codeo-container.sh:781` still say only `install` writes the login.

## Outcome

### Round 1 — 2026-12-07

Graded base: c075be94475a608b57f70955b7466087f71b656f

Graded head: `92ddb4d`. `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`.

**Overlap.** `overlap.sh 299` printed `292	tests/codeo-help.test.sh` (Q1, answered: proceed and coordinate). The overlaps with #289, #292 and #293 on the `codeo` template, the man page, the manifest, the README and `docs/setting-up.md` were answered in `plan.md` (Q3-Q5, proceed and coordinate); the second pull request to merge re-runs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`. `overlap.sh --outside 299` printed `tests/codeo-help.test.sh` (F6).

**Scope.** `scope.sh origin/main HEAD` printed `scope: suite shell needed for unclassified paths:` (the `.codeo/299/*.md` files, `changelog.d/299.md`, `templates/containers.manifest` and four template files) and `suite.shell=true`. No environment is configured, so there is no `deploy=` line and no environment evidence.

**Build.** Suite `shell`: build `true`, exit 0.

**Tests.** Suite `shell`: `bash tests/run.sh`, exit 1; one file failed, `init.test.sh`, on doctor rows that depend on this machine:

```
=== FAIL: init.test.sh
FAIL: doctor's fail lines are not just the ruleset rows, plugin-pin and plugin-allow: fail plugin-pin: this plugin is 1.1.0 but plugin.ref pins 9.9.9 …
fail plugin-allow: cannot read origin/main:.codeo/config.json
fail ruleset / ruleset-base / ruleset-review / ruleset-bypass / ruleset-branches / ruleset-tags …
fail image: the image was built from a different Dockerfile than this clone's …
failed: init.test.sh
suite exit=1
```

The same file fails with the same `fail` lines on a clean checkout of `origin/main` (run in this pass's earlier check: `diff` of the two `fail` line sets was empty), so it is not caused by this diff and is not a finding. Every other test file passed.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | A reader following `.devcontainer/README.md` to enrol a pool host reaches a working host, or the README states the login prerequisite before the step that needs it | `.devcontainer/README.md:424` (what `add` needs; `install` is not needed; the shared sentence), `tests/serve.test.sh` `t_authorize_records_the_sent_login`, `tests/codeo-pool.test.sh` `t_add_runs_authorize_with_the_engineers_login` | met — with F2 (non-blocking): the page does not say `gh` must be signed in on the host for starts |
| 2 | The behaviour of `authorize` on a host with no recorded login is covered by a test that matches the documented behaviour | `tests/serve.test.sh` `t_authorize_keeps_the_recorded_login` (none recorded, none sent: exit 1 and the new message), `t_authorize_records_the_sent_login`, `t_authorize_accepts_the_login_it_records`, `t_authorize_refuses_a_different_login` | met |
| 3 | The README, the man page and the `authorize` help say the same thing | `tests/codeo-help.test.sh` `case_serve_login_sentence_is_the_same_everywhere` pins the shared sentence in the help, man page and README; `.devcontainer/README.md:366` says the opposite | not met — F1 |

**Documentation.** The plan names the README (*What `add` needs*, *Other things to know*), `docs/setting-up.md` (line 104), `docs/quickstart.md` (line 168), the man page and the help; each says what the code does, in the present tense with no issue numbers. One page statement was missed: F1.

**Review.** Independent review (opus, handed the acceptance criteria and the diff, not the implementer's account) found no Critical finding and two Important ones; both were checked against the code here (F1 held; F2 held as a documentation gap, classified non-blocking below). It ran `tests/codeo-pool.test.sh`, `tests/codeo-help.test.sh` and `tests/serve.test.sh`: all pass.

**Findings.**

- F1 — blocking, `/codeo:implement`'s. `.devcontainer/README.md:366` (the single-host section, step 4) says "`codeo serve authorize` (which `codeo serve add` runs over `ssh`) keeps the recorded login and refuses when there is none; only `install` writes it." Since this change `authorize` records the login `add` sends (`.devcontainer/codeo-serve.sh` `cmd_authorize`), so the sentence is untrue and contradicts line 424 in the same file. The code does what the plan says; the plan's Task 4 named the README's pool paragraphs and this sentence sits in the same file, so a page made untrue by the change is the implementer's to correct. Fix: say that `authorize` keeps the recorded login, records the login `add` sends when there is none, and refuses when they differ or there is neither.
- F2 — non-blocking, `/codeo:implement`'s. A host enrolled with only `codeo`, `codeo update`, `sshd` and an engine still cannot start containers unless `gh` is signed in there and readable under `sshd`: a `start` runs the tracker's `confirm` step (`.devcontainer/codeo-container.sh` `track_confirm`, exit 1 with no `gh`), and `codeo shell` and `rm` run on the holder ask `gh` for the login (`owner_raw`). `.devcontainer/README.md:405` says this for the single host; `What add needs` and `docs/setting-up.md:104` do not. This was needed before the change, but `install` used to force a signed-in `gh` on the host. A sentence in `What add needs` and in `docs/setting-up.md:104` naming the requirement and pointing at line 405 closes it; worth doing in the same round as F1.
- F3 — non-blocking, `/codeo:implement`'s. `docs/uninstalling.md:56` (see Notes): `serve remove` leaves the `serve.conf` that `authorize` wrote.
- F4 — non-blocking, pre-existing. `docs/troubleshooting.md:30` (see Notes).
- F5 — non-blocking, `/codeo:implement`'s. `request_login`'s message `no login recorded: run codeo serve install` (`.devcontainer/codeo-serve.sh:170`) and the comments at `codeo-serve.sh:163` and `codeo-container.sh:781` still name only `install` as writing the login.
- F6 — non-blocking, `/codeo:plan`'s. `tests/codeo-help.test.sh` was changed but is not in the plan's footprint (`overlap.sh --outside` printed it). First-round plan, so not blocking by rule; a new plan round would add it.
- Declined by the reviewer, noted: the login pattern accepts `_` and a trailing `-`, which GitHub logins do not; harmless, it is validated again at every layer.

**Environment.** None configured; nothing to check.

**Issues filed.** None.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-07

Graded base: c075be94475a608b57f70955b7466087f71b656f

Graded head: `dece33e`. `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`. `overlap.sh 299` printed nothing; `overlap.sh --outside 299` printed `tests/codeo-help.test.sh` (round 1's F6, a first-round plan, unchanged and not blocking; Q1 is answered).

**Scope.** `scope.sh origin/main HEAD` printed `scope: suite shell needed for unclassified paths:` (the `.codeo/299/*.md` files, `changelog.d/299.md`, `templates/containers.manifest` and four template files) and `suite.shell=true`. `git diff origin/main...HEAD --stat`: 23 files changed, 726 insertions, 61 deletions. No environment is configured: there is no `deploy=` line and no environment evidence.

**Build.** Suite `shell`: build `true`, exit 0.

**Tests.** Suite `shell`: `bash tests/run.sh`, exit 1; one file failed, `init.test.sh`, with the same environment-dependent doctor rows as round 1 (`plugin-pin`, `plugin-allow`, `ruleset*`, `image`), which also fail on a clean `origin/main` (round 1's check). Every other file passed; the reviewer separately ran `serve`, `codeo-pool`, `codeo-help` and `codeo-command` (all cases passed) and `bash scripts/containers.sh --check` (exit 0).

```
=== FAIL: init.test.sh
failed: init.test.sh
suite exit=1
```

**Round 1's finding.** F1 (blocking in round 1) — fixed by `ac12ad0`: `.devcontainer/README.md:366` now says `authorize` keeps the recorded login, records the one `add` sends when there is none, and refuses, writing nothing, when the two differ or when there is neither; a backtick-stripped, line-joined search of the README for "only install writes it" finds 0 matches. F2 — fixed by the same commit: a bullet under *What `add` needs* (README line 425) and a sentence in `docs/setting-up.md:104` say the host's `gh` is signed in as the same login and readable under `sshd`.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | A reader following `.devcontainer/README.md` to enrol a pool host reaches a working host, or the README states the login prerequisite before the step that needs it | README lines 424-425 (what `add` needs: `codeo` updated, `install` not needed, the shared sentence, and `gh` signed in on the host); `tests/serve.test.sh` `t_authorize_records_the_sent_login`; `tests/codeo-pool.test.sh` `t_add_runs_authorize_with_the_engineers_login` | met |
| 2 | The behaviour of `authorize` on a host with no recorded login is covered by a test that matches the documented behaviour | `tests/serve.test.sh` `t_authorize_records_the_sent_login` (none recorded, login sent: recorded), `t_authorize_keeps_the_recorded_login` (none recorded, none sent: exit 1, the documented message, nothing written) | met |
| 3 | The README, the man page and the `authorize` help say the same thing | `tests/codeo-help.test.sh` `case_serve_login_sentence_is_the_same_everywhere`; the README line 366 no longer contradicts line 424 | met |

**Documentation.** The pages the plan names (README, `docs/setting-up.md`, `docs/quickstart.md`, the man page, the help) say what the code does, in the present tense; the only "no longer" in the added README text is on a line that was already on `origin/main`. Pages the plan did not name that are partly untrue: F3 (`docs/troubleshooting.md`) and F4 (`docs/uninstalling.md`).

**Review.** Independent review (opus, handed the acceptance criteria and the diff, not the implementer's account): no Critical finding; the login cannot break the `bash -lc` quoting or become an option, since the pattern admits only letters, digits, `.`, `_` and `-`, starting with a letter or digit, and is checked in `add`, the dispatcher and `cmd_authorize`. One Important finding, checked here: the refusal for a different recorded login advises `codeo serve install` on that host, which needs the home image (`choose_image`, `codeo-serve.sh:590`) that a pool host does not have, and the README says a pool host should not run `install`; the other way out, `uninstall`, removes the recorded login, key line and volume without saying so.

**Findings.**

- F1 (blocking in round 1) — fixed by `ac12ad0`.
- F2 (round 1) — fixed by `ac12ad0`.
- F3 — non-blocking, pre-existing and made partly untrue by this change. `docs/troubleshooting.md:32-36` and `:59` (see Notes); a page the plan does not name.
- F4 — non-blocking, `/codeo:plan`'s. `docs/uninstalling.md:56` (round 1's F3, see Notes): `serve remove` leaves the `serve.conf` that `authorize` wrote; a page the plan does not name.
- F5 — non-blocking, `/codeo:plan`'s (the reviewer's Important). The mismatch refusal's way out, `codeo serve install` there, does not work on a pool host without the home image and the README advises against it. The code does what the plan says (Q2 fixed the wording), so the plan was wrong; the case is a host already recording another login, outside the acceptance criteria, and the refusal also names `uninstall`, so a reader is not stranded. See Notes.
- F6 — non-blocking. Comments at `codeo-serve.sh:163` and `:636` and `codeo-container.sh:781`, and `request_login`'s message, still say only `install` writes the login (round 1's F5; the plan keeps `request_login` as it is).
- F7 — non-blocking, `/codeo:plan`'s. `tests/codeo-help.test.sh` is outside the plan's footprint (round 1's F6; first-round plan).
- Minor, declined: `authorize` does not check the host's own `gh` login against the one it records (the README states the requirement); the login comparison is case-sensitive, both sides coming from `gh`'s canonical case.

**Environment.** None configured; nothing to check.

**Issues filed.** None; the later work is recorded under `## Notes` for `/codeo:triage`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-07 — qc round 1: build ok, suite shell failed only in init.test.sh (same on origin/main), 1 blocking finding (F1), back to /codeo:implement; Q1 answered in the session · cost: codeo 1.1.0 · 10m · opus-5-5 385k in + 3.4M cached / 12k out · sonnet-5-5 304k in + 3M cached / 6k out
- 2026-12-07 — qc round 2: build ok, suite shell failed only in init.test.sh (same on origin/main), no blocking finding, clear → /codeo:close · cost: codeo 1.1.0 · 10m · opus-5-5 225k in + 1.8M cached / 10k out · sonnet-5-5 143k in + 842k cached / 4k out
