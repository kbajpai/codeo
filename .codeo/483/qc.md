# Issue #483 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/483 |
| Branch | `feat/483-release-v1-4-0-enable` |
| Updated | 2026-12-18 |

## Where this stands

Round 2 is written: clear, forward to `/codeo:close`. (Round 1 went back to `/codeo:plan`.) Two blocking findings and four non-blocking ones, every one the plan's: the code does what the plan says and the plan's text was wrong or incomplete. Nothing is open as a question.

## Questions

None.

## Notes

- 2026-12-18 — agy was not asked for; the review is Claude's alone (`models.reviewer` unset → opus).
- 2026-12-18 — **For the re-plan to weigh, not a question:** the plan's reasoning for `gate.macMode` `advisory` was that CI's `macos` job "is still there as the blocking check". It is not: `ci.yml`'s `tests` job needs only `containers`, `shard` and `shellcheck`, and `main-checks` requires `tests` and `qc-verdict` alone. With `advisory` nothing blocks a merge on a Mac failure, in the gate or in CI. The engineer's answer to Q2 stands; the corrected text (F2) must say so plainly.

## Outcome

### Round 1 — 2026-12-18

sync-main: the branch already contains origin/main
Graded base: dd60da47801d57d0aa945a14652f79032968d9e9

**Scope.** `overlap.sh 483` printed nothing (exit 0); `overlap.sh --outside 483` printed nothing. `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/483/*.md`, `.codeo/config.json`, `CONTRIBUTING.md`, `changelog.d/451.md`, `452.md`, `473.md`); no `deploy=` line (no environment configured). Diff: 17 files, +515/−13 (the dossier and plan files included).

**Build.** Suite `shell`, build `true`: exit 0.

**Tests.** `bash tests/run.sh`: `1 case(s) failed`, `failed: review.test.sh`, `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `suite exit=1`. This is the known sandbox failure (`rm` in this container is a harness wrapper); it fails identically on `origin/main` and on the rehearsed release commit, and no other case failed. Also: `bash tools/pins.sh check` exit 0; `bash scripts/qc-verdict.sh origin/main HEAD` exit 1 with `live dossier .codeo/483: close has not archived it`, which `/codeo:close` clears by archiving; `git diff --quiet dd60da4 HEAD -- .github/workflows` exit 0; `bash scripts/gate.sh settings` prints `mode=local macHost=studio.lan macMode=advisory prReview=off label=ready-to-merge`.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Version confirmed against the fragments | `plan.md` Notes (six fragments, new behaviour, no breaking change); `changelog.d/` holds #403, #421, #433, #451, #452, #473 | met |
| 2 | `gate` config with the Mac worker; `doctor` and `codeo gate status` pass on the gatekeeper | `.codeo/config.json` `gate` block and `gate.sh settings` above; `bash scripts/doctor.sh` exits 0 here with an `ok gate` row | not yet checkable — the config is met; `doctor` and `status` on the gatekeeper are the engineer's (plan Task 18) |
| 3 | `tools/pins.sh check` passes | `bash tools/pins.sh check` exit 0 | met on the branch; Part 2 re-checks after `refresh` |
| 4 | `release/v1.4.0` PR merged, with its contents | rehearsal on this branch's tip: `prepare v1.4.0` exit 0, `sha256sum -c SHA256SUMS` all `OK`, `.gate.mode` kept, `.plugin.sha` cleared | not yet checkable — Part 2 (Tasks 12-13); the rehearsal assembles `Config schema: unchanged`, see F1 |
| 5 | `README.md` and `docs/` match v1.4.0 and reflect the local Mac setup | diff of the nine pages; each sentence checked against its script | not met — F2 (a false statement) and F3 (an incomplete one) |
| 6 | `publish v1.4.0` completes; tag and Release | engineer's `publish` | not yet checkable — Part 2 (Tasks 14-15) |
| 7 | Installed `codeo` and plugin report 1.4.0 | engineer's rebuild | not yet checkable — Part 2 (Task 16) |
| 8 | Live validation: `--dry-run` and `--no-merge` exit 0, `mac-check` passing | engineer's runs on the gatekeeper | not yet checkable — Part 2 (Tasks 17-18) |
| 9 | `ci.yml` and `qc-verdict.yml` intact | `git diff --quiet dd60da4 HEAD -- .github/workflows` exit 0 | met |

**Documentation check.** The plan names nine pages and the diff touches all nine. Every sentence added to `docs/setting-up.md`, `docs/container-templates.md`, `docs/home-checkout.md`, `.devcontainer/README.md`, `docs/skills.md`, `docs/review-engine.md` and `docs/clock.md` was checked against the script it describes and is true. `docs/gate.md` and `CONTRIBUTING.md` carry F2-F5. No page names an issue number or says "now". The plan's claim that no wiki page moves holds (no `wiki` module).

#### Review

The independent reviewer (opus) found no Critical issue and confirmed the `gate` block is valid for every checkout (`advisory` keeps `doctor`'s `gate` row from failing where the Mac host is unreachable) and that `tools/release.sh prepare` and the tests are unaffected. Its Important and Minor findings, each checked by the controller against the code:

**F1 — blocking, `/codeo:plan`'s.** `changelog.d/421.md:1`, `451.md:1`, `452.md:1` and `473.md:1` say `Config schema: unchanged`, which `assemble` writes literally into the `v1.4.0` section (the rehearsal printed `Config schema: unchanged`). `tools/changelog.sh:124-131` then reads the newest section's value with `^([0-9]+)( \(unchanged\))?$`: `unchanged` alone does not match, so the next release's `assemble`, when no fragment names a schema, stops with `changelog: cannot read Config schema from CHANGELOG.md; say it in a fragment`. Every earlier section is `1 (…)`. Deleting the lines does not help (v1.3.0's `1 (adds …` does not match either); the fix is `Config schema: 1 (unchanged)` in all four, which must agree (`assemble` refuses fragments that disagree). Plan Task 1 changed only the `Shared state:` lines.

**F2 — blocking, `/codeo:plan`'s.** `CONTRIBUTING.md` ("The local merge queue here"): "`.github/workflows/ci.yml` (its `macos` job included) and `qc-verdict.yml` still run and still decide a merge." False for `macos`: `ci.yml:78` `tests` needs `[containers, shard, shellcheck]`, `main-checks.json` requires `tests` and `qc-verdict`, and the same file says two paragraphs earlier that the `macos` job "is not required". Plan Task 10's text said it, so the code follows the plan and the plan is wrong. The text should say the `macos` job runs but is not required, so with `advisory` no Mac result blocks a merge.

**F3 — non-blocking, `/codeo:plan`'s.** `docs/gate.md` "First run": "Three things have not been run: a pull request that merges through the gate, `codeo gate watch`, and the Mac host read from `gate.macHost`." `--no-merge` and its proof comment have not been run on real hardware either (#481's record is `--dry-run` only); the plan's own Notes say so. Four things.

**F4 — non-blocking, `/codeo:plan`'s.** `docs/gate.md` "Setting up the Mac" omits enabling Remote Login (System Settings → General → Sharing), which a stock Mac needs before an `authorized_keys` entry is used.

**F5 — non-blocking, `/codeo:plan`'s.** Same list: "`tests/mac-check.sh` runs `jq --version`" is the weaker reason (`mac-check.sh` uses `set -u`, not `-e`); the suites it runs use `jq`.

**F6 — non-blocking, `/codeo:plan`'s.** `CONTRIBUTING.md` says only that `doctor` skips the rulesets under `local`. In every checkout this shared config also makes `doctor` probe `ssh studio.lan` (up to 5 s) and fail on a host without `flock`/`setsid` or with a shellcheck other than 0.11.0, a macOS host checkout included; and `tools/rulesets.sh check` does not cover `ruleset-claims`. One sentence.

Out of scope, said once: `scripts/clock.sh:5` still says `ISO-8601 UTC` and `lib/epoch.jq` accepts `±HHMM` (both recorded as promises in `implement.md`).

**Routing.** F1 and F2 block the merge; F3-F6 ride the same round. Every finding is the plan's, not the implementer's: the code matches what the plan said. The re-plan changes Task 1 (the schema line), Task 10's text (F2-F6), and Task 12's expected section.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-18

sync-main: the branch already contains origin/main
Graded base: dd60da47801d57d0aa945a14652f79032968d9e9

**Scope.** Head `3d3032a`. `overlap.sh 483` printed nothing (exit 0); `overlap.sh --outside 483` printed nothing (exit 0), so the round-2 footprint (which adds `changelog.d/421.md` and the round-2 plan file) covers the branch. `scope.sh origin/main HEAD`: `suite.shell=true`; no `deploy=` line (no environment configured). `inflight.sh --except 483`: no other workflow in flight. No overlay rules (`invariants-extra`, `wiki-rules`: exit 3). Diff: 20 files, +711/-17 (dossiers and both plan files included).

**Build.** Suite `shell`, build `true`: exit 0.

**Tests.** `bash tests/run.sh`: `1 case(s) failed`, `failed: review.test.sh`, `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `suite exit=1`: the known sandbox failure (`rm` here is a harness wrapper), identical on `origin/main`; no other case failed. Also: `bash tools/pins.sh check` exit 0; `git diff --quiet dd60da4 HEAD -- .github/workflows` exit 0; `bash scripts/doctor.sh` exit 0 (`ok ruleset… not checked, gate.mode is local` x7; `ok gate: studio.lan does not answer ssh (macMode advisory)`); `bash scripts/gate.sh settings` prints `mode=local`, `macHost=studio.lan`, `macMode=advisory`, `prReview=off`, `label=ready-to-merge`.

**Release rehearsal** (scratch clone on `release/v1.4.0` from the branch tip): `tools/release.sh prepare v1.4.0` exit 0; `sha256sum -c SHA256SUMS` no line other than `OK`; `.gate.mode` `local`, `.plugin.ref` `v1.4.0`, `.plugin.sha` absent; `changelog.d/` empty; `plugin.json` version `1.4.0`; `CODEO_VERSION=1.4.0` in `.devcontainer/codeo` and `templates/containers/.devcontainer/codeo`; `codeo.1` `.TH CODEO 1 "2026-12-18" "codeo 1.4.0"`; `CHANGELOG.md` opens `## v1.4.0 — 2026-12-18`, `Config schema: 1 (unchanged)`, `Shared state: none`. Then a header-less fragment and `assemble v1.5.0 2027-01-01`: exit 0, its section opens `Config schema: 1 (unchanged)`: the next release can read the schema line (F1 of round 1 is fixed).

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Version confirmed against the fragments | `changelog.d/` holds #403, #421, #433, #451, #452, #473 (new behaviour, no breaking change); `plan.md` Notes | met |
| 2 | `gate` config with the Mac worker; `doctor` and `codeo gate status` pass on the gatekeeper | `.codeo/config.json` `gate` block and `gate.sh settings`; `doctor.sh` exit 0 above | not yet checkable — the config is met; `doctor` and `status` on the gatekeeper are the engineer's (round 1 plan Task 18) |
| 3 | `tools/pins.sh check` passes | exit 0 above | met on the branch; Part 2 re-checks after `refresh` |
| 4 | `release/v1.4.0` PR merged, with its contents | the rehearsal above, every listed file | not yet checkable — merge is Part 2 (Tasks 12-13); the rehearsed commit has every content the criterion lists |
| 5 | `README.md` and `docs/` match v1.4.0 and reflect the local Mac setup | diff of the pages, each sentence read against its script (reviewer and controller); `readme`, `links` and `changelog` tests `all cases passed` | met |
| 6 | `publish v1.4.0` completes | engineer's `publish` | not yet checkable — Part 2 (Tasks 14-15) |
| 7 | Installed `codeo` and plugin report 1.4.0 | engineer's rebuild | not yet checkable — Part 2 (Task 16) |
| 8 | Live `--dry-run` and `--no-merge` exit 0 with `mac-check` passing | engineer's runs on the gatekeeper | not yet checkable — Part 2 (Tasks 17-18) |
| 9 | `ci.yml` and `qc-verdict.yml` intact | `git diff --quiet dd60da4 HEAD -- .github/workflows` exit 0 | met |

**Documentation check.** All pages the two plan rounds name are touched. Round 1's F2-F6 are fixed: `CONTRIBUTING.md` says the workflows run, `tests` and `qc-verdict` decide a merge and the `macos` job is not required (`ci.yml:78` `tests` needs `[containers, shard, shellcheck]`; `main-checks.json` requires `tests` and `qc-verdict`); `docs/gate.md` says four things have not been run, has the Remote Login bullet and the `jq` reason. No page names an issue number, says "now" or names `studio.lan`. No wiki module.

#### Review

The independent reviewer (opus) found no Critical and no Important issue and confirmed every added claim against `doctor.sh:213,662,892-935`, `gate.sh:612-618`, `gate-mac.sh:14`, `mac-check.sh:12`, `ci.yml:78` and `main-checks.json`. Its three Minor points, checked by the controller (`doctor.sh:902-910` confirms the missing-command list and that a missing `flock` or `setsid` fails the row):

F1 (blocking in round 1) — fixed by `36f2e47`. F2 (blocking in round 1) — fixed by `2339784`. F3-F5 (non-blocking in round 1) — fixed by `f3e11cd`. F6 (non-blocking in round 1) — fixed by `2339784`.

**F7 — non-blocking, `/codeo:plan`'s.** `CONTRIBUTING.md` says `doctor` fails "on a machine without `flock` or `setsid`" but not that this means every macOS host checkout of this repository (stock macOS has neither; `doctor.sh:902-910` then reports `fail gate`), and the list of missing commands is partial (`git`, `gh`, `jq`, and `tar` with the Mac gate on, also fail it). The code does what round 2's plan said; the sentence is true but easy to miss. Promised later work, no issue filed.

**F8 — non-blocking, `/codeo:plan`'s.** `docs/gate.md` "Four things have not been run" is true on this branch and goes stale once round 1's Part 2 runs `--no-merge` and a merge through the gate; the plan has no task that revisits the page then. Promised later work, no issue filed.

Out of scope, said once: `docs/release-checklist.md` step 5 still names `doctor` for the rulesets (promise recorded in `implement.md`); `scripts/clock.sh:5` and `±HHMM` (also recorded).

**Routing.** No blocking finding. F7 and F8 are non-blocking and do not send the change back.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-18 — round 1: back to /codeo:plan · cost: codeo 1.3.0 · 10m · opus-5-5 372k in + 5.5M cached / 24k out · sonnet-5-5 41k in + 2M cached / 8k out · time: model 9m11s · tools 0m48s · network 0m04s · engineer 0m00s · idle 0m00s · wall 10m03s · on linux-x86_64
- 2026-12-18 — qc round 2: clear, forward to close · cost: codeo 1.3.0 · 12m · opus-5-5 296k in + 4.7M cached / 18k out · sonnet-5-5 195k in + 233k cached / 4k out · time: model 3m07s · tools 9m19s · network 0m02s · engineer 0m00s · idle 0m00s · wall 12m28s · on linux-x86_64
