# Issue #366 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/366 |
| Branch | `feat/366-run-shellcheck-ci-add-macos` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Done. Q1-Q8 are answered, the plan is written at `docs/plans/2026-12-13-shellcheck-ci-macos-366.md` (unstaged), and the outcome is written. The next step is `/codeo:implement`.

## Questions

### Q1 — Does the shellcheck gate cover `tests/` in this issue?

**Why it matters:** the issue lists `tests/` only "if already clean or tracked explicitly", and it
is not clean. At `--severity=warning` the shipped scripts (`scripts/`, `lib/`, `hooks/`, `tools/`,
`install.sh`, `.devcontainer/`, `.sbx/`, `templates/containers/`; 73 files) have 154 findings, 108
of them one code (Q2). `tests/` (152 files) has 178 more. Including `tests/` roughly doubles the
fix work and touches most test files; leaving it out means the plan files a follow-up issue through
`/codeo:issue` so it is tracked.
**Options:** shipped scripts only, and file a follow-up issue for `tests/` (recommended) · shipped
scripts and `tests/` in this issue · no preference, you pick.

**Answer:**
Shipped scripts only in this issue; file a follow-up issue for tests/ via /codeo:issue.

### Q2 — SC1007 (108 of the 154 findings): turn it off project-wide, or rewrite every site?

**Why it matters:** SC1007 fires on two idioms the scripts use on purpose: `local iface= src= dev=`
(declare several empty locals) and `CDPATH= cd -- "$dir"` (an empty variable for one command). Both
are correct bash. Turning the code off in a `.shellcheckrc` with a one-line reason is a one-file
change; rewriting means editing 108 sites across about 15 shipped scripts (`lock.sh`, `meta.sh`,
`codeo-host.sh` and its template, `tools/changelog.sh`, ...) to `iface='' src=''` and
`CDPATH='' cd`, and re-rendering the container files. The other 46 findings (SC2034, SC2088,
SC2178, SC2155, SC2100, ...) are fixed or given an inline disable with a reason either way.
**Options:** disable SC1007 in `.shellcheckrc` with the reason (recommended) · rewrite all 108
sites · no preference, you pick.

**Answer:**
Disable SC1007 in .shellcheckrc with a one-line reason (local a= b= and CDPATH= cd idioms); do a quick one-time scan of the 108 hits first to ensure none is an accidental typo.

### Q3 — Which severity fails the gate?

**Why it matters:** the acceptance criterion says "fails on warnings". `--severity=warning` gives
the 154 findings above. shellcheck's default also reports `info` and `style` (unquoted variables,
`read` without `-r`, and the like): 344 findings in the shipped scripts instead of 154, so the fix
tasks more than double.
**Options:** `--severity=warning`, errors and warnings fail (recommended, the criterion as written)
· the default, `info` and `style` fail too · no preference, you pick.

**Answer:**
--severity=warning (errors and warnings fail).

### Q4 — Is the gate a new required check, or part of the existing `tests` check?

**Why it matters:** `.github/rulesets/main-checks.json` requires `tests` and `qc-verdict`, and
`ci.requiredChecks` defaults to the same two. A `shellcheck` job that the `tests` aggregator
`needs:` (beside `containers` and `shard`) blocks merges with no new check name: the ruleset,
`ci.requiredChecks` and the doctor docs stay as they are, and `tests/ci-workflow.test.sh` gains
cases for the new job. A separately required `shellcheck` check instead means a ruleset change
applied with `tools/rulesets.sh apply`, a `ci.requiredChecks` entry, and edits to
`docs/setting-up.md`, `docs/configuration.md` and `docs/troubleshooting.md`.
**Options:** a `shellcheck` job inside the `tests` aggregator (recommended) · a new required check
named `shellcheck` · no preference, you pick.

**Answer:**
A shellcheck job inside the tests aggregator (needs: [containers, shard, shellcheck]), no new required check name.

### Q5 — Should `bash tests/run.sh` run shellcheck too, and at which version?

**Why it matters:** two linked choices. (a) If the scope and flags live in one script (say
`tools/shellcheck.sh`) and a `tests/shellcheck.test.sh` calls it, a finding fails locally and in
`/codeo:qc` before a push, not only in CI; the test must then skip with a note where `shellcheck`
is not installed (the macOS job, a bare host). Without the test, only CI catches it. (b) The dev
container has shellcheck 0.11.0; GitHub's `ubuntu-latest` image ships an older one, and versions
disagree on some codes. CI can install the pinned 0.11.0 release (a download checked against a
recorded sha256, as the image downloads are) so both agree, or use whatever the runner has, which
is simpler but can pass locally and fail in CI or the reverse.
**Options:** one script, a test that calls it, CI pinned to 0.11.0 (recommended) · one script, a
test that calls it, the runner's own shellcheck · CI only, no test in `tests/run.sh` · no
preference, you pick.

**Answer:**
One script (tools/shellcheck.sh), a tests/shellcheck.test.sh that calls it (skipping with a note when shellcheck is absent, and skipped in CI shard jobs if needed to avoid runner version mismatch), and CI shellcheck job pinned to 0.11.0 with SHA-256 verification.

### Q6 — Is the macOS job required for merging?

**Why it matters:** the issue asks that it "does not destabilize required Linux checks". Kept out
of the `tests` aggregator, a red macOS job shows on the pull request but does not block the merge,
and no ruleset or config changes. Inside the aggregator it blocks every merge, and a macOS runner
outage or a Homebrew change stops all work. The acceptance criterion ("passes on `main`") holds
either way.
**Options:** its own job `macos`, visible but not required, with no `continue-on-error`
(recommended) · required through the `tests` aggregator · no preference, you pick.

**Answer:**
Its own top-level macos job, visible on PRs/main, not required (outside the tests aggregator), with no continue-on-error.

### Q7 — Which suites does the macOS job run, and what happens to one that fails there?

**Why it matters:** nothing here can run macOS, so the first real result is the job's run on this
branch's pull request, and the plan has to say what a failure there means. The candidates are the
set `tests/mac-check.sh` already names (`gnu-free`, `inflight`, `intake`, `qc-verdict`,
`dossier-check`, `release`, `portable-time`) under Homebrew bash, plus the host-portability suites
(`serve-portable`, `cmd-mode`, `host`, `install`), with a step that runs the host scripts' syntax
check under `/bin/bash` 3.2. Running all of `tests/run.sh` on macOS is the other choice; it has
never been tried and #367 (`gtimeout` fallback, at `init`, no plan yet) covers a known gap it would
hit. For a listed suite that fails on macOS for a reason outside this issue, the plan can either
fix it here (scope grows by an unknown amount) or take it off the list and file it through
`/codeo:issue`.
**Options:** the curated list above; a suite that fails for an outside reason leaves the list and
gets its own issue (recommended) · the curated list; fix every failure in this issue · all of
`tests/run.sh` on macOS · no preference, you pick.

**Answer:**
Curated list (tests/mac-check.sh suites under Homebrew bash >= 4.3, plus serve-portable, cmd-mode, host, install, and a /bin/bash 3.2 syntax check on host scripts); any suite that fails on macOS for an outside reason leaves the list and gets its own /codeo:issue.

### Q8 — #367 (`feat/367-use-gtimeout-fallback-across-all`, kbajpai, at `plan`) changes the same files: proceed beside it, wait for it, or re-scope?

The overlap check printed six lines against #367, and this one question covers all six: `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo-serve.sh`, `glob:scripts/doctor.sh`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo-serve.sh`.

**Why it matters:** both plans edit the `codeo` and `codeo-serve.sh` templates, their rendered copies, `scripts/doctor.sh` and `templates/containers.manifest`. The line edits are far apart (this plan: `codeo` lines 103, 910, 1002, 1279, 1899, 2990; `codeo-serve.sh` 260 and 447; `doctor.sh` 575-753), so a text merge should be clean. Both bump the template stamps, so whichever merges second hits a conflict in the manifest and the stamp lines, fixed by re-running `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`. Waiting for #367 removes that, but holds Task 3 (and with it Task 4, 5's green `tests`) until #367 is built, graded and merged. Re-scoping would drop the template and `doctor.sh` fixes from this issue, which leaves the gate failing on them.
**Options:** proceed and coordinate: this plan implements as written and the second to merge re-runs the three commands above (recommended) · sequence after #367: implement Task 3 once #367 has merged · re-scope: drop the `codeo`, `codeo-serve.sh` and `doctor.sh` fixes and give them to #367.

**Answer:**
Proceed and coordinate

## Notes

- Baseline, shellcheck 0.11.0 with `-x --severity=warning`: `scripts/` 65, `.devcontainer/` 35,
  `templates/containers/` 35, `tools/` 14, `lib/` 3, `hooks/` 1, `install.sh` 1, `.sbx/` 0,
  `examples/` 0; `tests/` 178. Shell files without a `.sh` name: `.devcontainer/codeo`,
  `templates/containers/.devcontainer/codeo`, `tests/fixtures/codeo-1.0.12`.
- Other workflow in flight: #367 `feat/367-use-gtimeout-fallback-across-all`, at `init`, no
  footprint and no changed files yet, so nothing can be compared with it until it has a plan.
- 2026-12-13 — the SC1007 scan Q2 asked for: all 108 hits in the shipped scripts are empty multi-variable declarations (`a= b= c=`) or `CDPATH= cd`; none is a typo.
- Later work, no issue yet: add shellcheck over `tests/` (178 warnings at 0.11.0 with the plan's flags) as its own gate. `/codeo:issue` is refused in this checkout (role `issue:366`); file it with `/codeo:issue` in the home checkout.
- Other workflow in flight, #367 (`feat/367-use-gtimeout-fallback-across-all`): at `init`, no footprint, no changed files, so no overlap can be shown yet; `overlap.sh` is run on the written footprint at the hand-off.
- No invariants document, no shared environment and no `wiki` module are configured; the overlay
  has no `plan-shape`, `proof-of-done` or `wiki-rules` section, so the generic forms apply.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-shellcheck-ci-macos-366.md` (unstaged, awaiting the engineer's commit) |
| Shape | an executable plan under `plansDir`, 8 tasks; no separate reference doc (decisions are recorded in `CONTRIBUTING.md`, Task 7) |

**Decisions** (Q1-Q8, answered by the engineer). Scope is the shipped scripts only (`scripts/`, `lib/`, `hooks/`, `tools/`, `install.sh`, `.devcontainer/`, `.sbx/`, `templates/containers/`); `tests/` is a follow-up issue. SC1007 is disabled once in `.shellcheckrc` after a scan found no typo; the other 32 warnings are fixed. The gate is `--severity=warning`, run by `tools/shellcheck.sh`, which `tests/shellcheck.test.sh` calls (skipping off the 0.11.0 pin). CI gets a `shellcheck` job (0.11.0, SHA-256 checked) inside the `tests` aggregator, so no new required check. A `macos` job runs `tests/mac-check.sh` under Homebrew bash, outside the aggregator, no `continue-on-error`; a suite that fails there for an outside reason leaves the list and is filed. With #367, which touches six of the same paths, the answer is proceed and coordinate: whichever merges second re-runs `man-embed.sh`, `containers.sh --stamp` and `--force`.

**Rejected:** a new required `shellcheck` check (ruleset and docs change); rewriting 108 SC1007 sites; `info`/`style` severity; shellcheck over `tests/` here; making the macOS job required or running all of `tests/run.sh` there; waiting for or re-scoping around #367.

**Documentation moved:** `CONTRIBUTING.md` (new section) and `changelog.d/366.md`. No wiki pages.

**Intake questions resolved here:** none. **Issues filed:** none; the `tests/` follow-up is a note in `## Notes` (this checkout's role refuses `/codeo:issue`). **Optional skills unavailable:** `engineering:system-design` and `engineering:architecture` were not installed, so the plan's Architecture and Global Constraints carry the structure directly.

### Footprint

```
files:      .shellcheckrc, tools/shellcheck.sh, tools/changelog.sh, tools/release.sh, tests/shellcheck.test.sh, tests/ci-workflow.test.sh, tests/mac-check.sh, .github/workflows/ci.yml, scripts/doctor.sh, scripts/dossier-check.sh, scripts/inflight.sh, scripts/intake.sh, scripts/scope.sh, lib/container-stamp.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-host.sh, templates/containers/.devcontainer/codeo-pool.sh, templates/containers/.devcontainer/codeo-serve.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo-host.sh, .devcontainer/codeo-pool.sh, .devcontainer/codeo-serve.sh, .devcontainer/codeo-track.sh, CONTRIBUTING.md, changelog.d/366.md, docs/plans/2026-12-13-shellcheck-ci-macos-366.md
wiki:       none
exclusive:  none
sequenced:  beside #367 — both edit the codeo and codeo-serve.sh templates, their rendered copies, scripts/doctor.sh and templates/containers.manifest (Q8)
```


## Log

- 2026-12-13 — Q1-Q7 raised · cost: codeo 1.1.1 · 5m · fable-5-2 78k in + 872k cached / 6k out · time: model 1m12s · tools 3m28s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m40s · on linux-x86_64
- 2026-12-13 — Q1-Q7 answered; draft written, awaiting approval · cost: codeo 1.1.1 · 21m · fable-5-2 88k in + 1.2M cached / 12k out · sonnet-5-5 140k in + 1.8M cached / 35k out · time: model 5m42s · tools 6m53s · network 0m00s · engineer 8m38s · idle 0m00s · wall 21m13s · on linux-x86_64
- 2026-12-13 — plan approved and written; Q8 raised (overlap with #367) · cost: codeo 1.1.1 · 25m · fable-5-2 88k in + 1.2M cached / 12k out · sonnet-5-5 146k in + 2.6M cached / 40k out · time: model 6m13s · tools 7m13s · network 0m00s · engineer 11m53s · idle 0m00s · wall 25m19s · on linux-x86_64
- 2026-12-13 — planned: docs/plans/2026-12-13-shellcheck-ci-macos-366.md · engineering skills unavailable · cost: codeo 1.1.1 · 27m · fable-5-2 88k in + 1.2M cached / 12k out · sonnet-5-5 150k in + 3.1M cached / 44k out · time: model 6m55s · tools 7m09s · network 0m00s · engineer 12m28s · idle 0m00s · wall 26m32s · on linux-x86_64
