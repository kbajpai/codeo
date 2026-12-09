# Issue #294 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/294 |
| Branch | `feat/294-run-live-checks-post-merge` |
| Updated | 2026-12-09 |

## Where this stands

Round 1. Exploration is done and brainstorming has run; nothing is drafted until the questions below are answered. What exploration found: the plan will be a verification-only plan (no product code; the shape of `docs/plans/2026-12-08-apply-checked-in-rulesets-310.md` and `2026-11-19-verify-live-signal-hosted-session-112.md`): host tasks marked `Runs on: the engineer's host`, a record task, and doc tasks whose wording depends on what the runs show.

- **Rulesets (#194/#201):** #310 (merged as #319) already ran `tools/rulesets.sh apply`, `check` and `doctor` live on 2026-12-08, and `.codeo/done/310/qc.md` records `check` exit 0 and every `ruleset*` row ok. Nothing in the repo re-runs them since #293 merged.
- **Linux (#267):** `tests/serve-live.sh` exists (609 lines, not in `tests/run.sh`). `docs/setting-up.md:103` and `docs/quickstart.md:168` say it "has run on a Linux host alone", but no dossier records a run (`.codeo/done/267/qc.md:11` says "no round has run").
- **Mac / WSL2 (#268):** the statements to update are `.devcontainer/README.md:385-386` ("not verified"; `tests/host-launch.test.sh:541` pins the literal `not verified`), the two sentences above, and `CHANGELOG.md:79` (released history, not edited). `.devcontainer/README.md:345` also says the macOS keychain check is "not verified on a real Mac".
- **Image drift (#271):** the BuildKit `-o type=local` export runs only when the build reads the remote context (`codeo-container.sh:497`), i.e. when the checkout is not on the base branch or `CODEO_REPO_URL` is set. Doctor's strings are `match:` / `mismatch:`, not the plan's "matches".
- **Footprint:** the misses are tests that hand-keep a count or list (`tests/readme.test.sh`, `tests/containers.test.sh`), per-script help/man tests, doc pages that state counts, and release tooling. `qc-verdict` already fails a round-2+ plan whose footprint omits `overlap.sh --outside` paths, and `/codeo:qc` reports them as non-blocking findings on round 1.
- No overlap with other workflows: #322 is only at init with no changed paths.

## Questions

### Q1 — Re-run the ruleset check, or treat it as done by #310?

**Why it matters:** decides whether the plan has a host task for it. #310 applied the rulesets and proved `check` and `doctor` on 2026-12-08, so the checkbox may already be satisfied; but live state can drift and #293 merged after.
**Options:** record by reference to #310 and tick it, no new run · re-run `bash tools/rulesets.sh check` and `/codeo:doctor` once and record that output (recommended: two read-only commands) · re-run `apply` too.

**Answer:**
Re-run `bash tools/rulesets.sh check` and `/codeo:doctor` once and record that output (the recommended option; "go with your picks", 2026-12-09). No `apply`.

### Q2 — Which real hosts do you have, and where does each run happen?

**Why it matters:** the plan can only schedule a task on a host you can reach. `tests/serve-live.sh` runs on the host itself, or from Linux with `--pool <name>=<user>@<address>` for the Mac and WSL2 pool check. Pick what you have: a Linux host with Docker and `sshd`, a Mac, a WSL2 distribution, and whether the Mac and WSL2 are reachable over SSH from the Linux host.
**Options:** all three, each run locally on its own host · Linux host with the Mac and WSL2 over SSH via `--pool` · only some of them (name which; the others stay "not verified" and their docs lines are left alone).

**Answer:**
My pick, since the engineer named none: one task per host, each run locally on its own host (Linux, Mac, WSL2), and a platform whose task is not run keeps its "not verified" line. The `--pool` rotation run from Linux is a separate optional task. (The engineer said "go with your picks"; correct this if the hosts differ.)

### Q3 — Which spare issues and branches for the real `/codeo:init` and the pool rotation check?

**Why it matters:** the real start in `serve-live.sh` needs an issue number and a branch already on origin that holds `.codeo/<issue>/init.md`, and the pool rotation check needs two such issues (`--issue/--branch` and `--issue2/--branch2`; a second start of one issue is refused, per `.codeo/done/268/implement.md:19`). The plan cannot invent them, and each leaves a container running until `codeo rm <issue>`.
**Options:** name two throwaway issue numbers and their branches · have the plan add a task that files and initialises two scratch issues first (more work, and it creates issues) · skip the real start and run only the stubbed-host checks.

**Answer:**
My pick, since no issue was named: the plan does not file or initialise anything. The Linux task and the pool task take `<issue A>`/`<branch A>` and `<issue B>`/`<branch B>` that the engineer supplies at run time (two throwaway issues whose branches are on origin and hold `.codeo/<issue>/init.md`); the engineer removes each container with `codeo rm <issue>` afterwards.

### Q4 — The docs say `serve-live.sh` "has run on a Linux host alone", but no dossier shows a run. Has it?

**Why it matters:** if it has not, `docs/setting-up.md:103` and `docs/quickstart.md:168` are wrong today and the Linux run is what makes them true; if it has, the plan only needs a recorded re-run. Either way the plan rewrites those two sentences to match what is observed (acceptance criterion 2).
**Options:** it has run on Linux (say when and where) · it has not; treat Linux as unverified until this run (recommended unless you remember otherwise).

**Answer:**
It has not; Linux counts as unverified until this run (the recommended option). Both sentences are rewritten to match what is observed.

### Q5 — Where are the results recorded?

**Why it matters:** the acceptance criteria want each result on #294. The repo has `bash scripts/github.sh pr comment <N> <file>` (works on any issue number via the issues API) but nothing that ticks checkboxes in an issue body; that is a hand-run `gh api -X PATCH repos/kbajpai/codeo/issues/294 -F body=@file`. Posting to and editing the issue is outward-facing, so it is your call.
**Options:** one comment per check with the command output, plus a task that ticks the body's checkboxes and posts the footprint decision (recommended; mirrors #112's Task 6) · comments only, you tick the boxes by hand · results only in `.codeo/294/implement.md`, nothing posted to the issue.

**Answer:**
One comment per check with the command output, plus a task that ticks the body's checkboxes and posts the footprint decision (the recommended option). Both are posted only at the engineer's go-ahead in `/codeo:implement`, as they publish to the issue.

### Q6 — Run `codeo home --rebuild` from this feature branch's checkout?

**Why it matters:** the BuildKit remote-context export is only exercised when the checkout is off the base branch. A `--rebuild` from `main` builds locally and would "pass" without testing what #271 left open. From a feature-branch checkout it builds from the remote and the export runs. The Dockerfile comment edit that proves drift is undone afterwards with `git checkout .devcontainer/Dockerfile`.
**Options:** run from the #294 branch checkout on the Linux host (recommended) · run from `main` and accept that the export is not exercised · run both and record both.

**Answer:**
Run from the #294 branch checkout on the Linux host (the recommended option), so the remote-context export is exercised.

### Q7 — Footprint decision: accept the misses, or add a check to `/codeo:plan`?

**Why it matters:** this is the one decision the issue asks for. Evidence: across #199, #267, #268, #271 and #272 the misses were all consequences of work the plan called for (a hand-kept count or list in a test, a doc page stating a count, release tooling), the code was right to touch them, and the only blocking one (#271's `docs/skills.md`) was a page made untrue. `qc-verdict` already fails a round-2+ footprint that omits `--outside` paths and `/codeo:qc` reports them as non-blocking findings on round 1. A new check in `/codeo:plan` would be a change to `skills/plan/SKILL.md` and its tests (`skill:plan` lease), which is out of scope for a verification issue and would be its own issue.
**Options:** accept as is, recorded with this evidence (recommended) · accept, and file a `/codeo:issue` for a plan-step check so the work is tracked, not done here · add the check in this issue (widens scope; I would not).

**Answer:**
Accept the misses, recorded with the evidence under Q7 (the recommended option). No `/codeo:plan` change; the plan does not file a follow-up issue.

### Q8 — Plan shape: one verification plan that also edits the docs, or checks only?

**Why it matters:** the doc edits (`.devcontainer/README.md:385-386` and `:345`, `docs/setting-up.md:103`, `docs/quickstart.md:168`, and `tests/host-launch.test.sh:541` if its `not verified` needle must change) depend on what the runs show, so those tasks would sit after the host tasks and read their recorded results. A defect found is filed with `/codeo:issue` and not fixed here (out of scope).
**Options:** one plan under `docs/plans/` with host tasks first, a record task, then conditional doc tasks (recommended) · host tasks and recording only; the doc updates become a follow-up once results exist.

**Answer:**
One plan under `docs/plans/` with host tasks first, a record task, then conditional doc tasks (the recommended option). Defects found are filed with `/codeo:issue`, never fixed here.

## Notes

- 2026-12-09 — exploration used an Explore subagent (sonnet) over the archived dossiers, `tools/rulesets.sh`, `tests/serve-live.sh`, `.devcontainer/codeo-container.sh` and the footprint tooling. `engineering:system-design` and `engineering:architecture` were not invoked: no new components or technology choice.
- No `Shell:` question raised: every host command is `bash <script>` or a plain `codeo`/`docker` invocation, and the lock's host is `container`, not Windows.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-09-live-checks-post-merge-294.md` (unstaged, awaiting the engineer's commit) |
| Shape | an executable plan under `docs/plans/`; no reference doc, no ADR (no technology choice) |

**Decisions (Q1-Q8, "go with your picks" 2026-12-09, draft approved).** Rulesets re-checked read-only, not re-applied, since #310 applied them live. One task per host (Linux, Mac, WSL2), each run locally; an unrun host keeps its "not verified" line. The engineer supplies two spare issues and branches at run time; the plan files nothing. Linux counts as unverified until its run. Results go to #294 as one comment per check plus ticked boxes, posted only at the engineer's go-ahead. `codeo home --rebuild` runs from the feature-branch checkout so the BuildKit remote export is exercised. Footprint decision: accepted as is, no `/codeo:plan` change. One plan covers the checks, the recording and the conditional doc edits.

**Rejected.** Re-running `apply` (nothing drifted that #310 did not fix); running the rebuild from `main` (never exercises the export); a plan-step check for tests and docs (its own issue, out of scope); filing scratch issues for the runs.

**Documentation pages the plan changes:** `.devcontainer/README.md` (345, 385, 386), `docs/setting-up.md:103`, `docs/quickstart.md:168`; `tests/host-launch.test.sh:541` only if no platform still says "not verified".

**Intake questions resolved:** the footprint decision is Q7; which checks need real hosts is Q2/Q3. Nothing was filed with `/codeo:issue`. `engineering:system-design` and `engineering:architecture` were not used (no new components or technology choice).

### Footprint

```
files:      .devcontainer/README.md, docs/setting-up.md, docs/quickstart.md, tests/host-launch.test.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-09 — Q1-Q8 raised · cost: codeo 1.1.0 · 3m · fable-5-2 56k in + 404k cached / 5k out · sonnet-5-5 140k in + 2.5M cached / 18k out
- 2026-12-09 — planned: docs/plans/2026-12-09-live-checks-post-merge-294.md · cost: codeo 1.1.0 · 3m · sonnet-5-5 18k in + 999k cached / 12k out
