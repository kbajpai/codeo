# Release v1.4.0 and Enable the Local Gate — Round 2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Correct what `/codeo:qc` round 1 found wrong in Part 1 of the v1.4.0 work (findings F1-F6), on this branch, before its pull request opens: the `Config schema:` line the release will assemble, one false statement and one omission in `CONTRIBUTING.md`, and three gaps in `docs/gate.md`.

**Architecture:** Round 1 (`docs/plans/2026-12-18-release-v1-4-0-local-gate-483.md`) built Part 1 on this branch; nothing is merged, no release PR exists and no tag is cut. This round adds four small commits to the same branch. Round 1's Part 2 (Tasks 12-19: pins, the release PR, `publish`, the rebuild, the throwaway PR, the gatekeeper runs) stands as written and still follows this branch's merge, with one amendment this round makes to that plan's text: wherever it expects the assembled section to open `Config schema: unchanged` (Task 12 Step 5, Task 15 Step 1), it expects `Config schema: 1 (unchanged)`. No code changes.

**Tech Stack:** Markdown, `bash tools/changelog.sh assemble`, `bash tests/changelog.test.sh`, `bash tests/readme.test.sh`, `bash tests/links.test.sh`, `bash tests/run.sh`, `bash tools/release.sh prepare` in a scratch clone.

**Spec:** `.codeo/483/qc.md` → Round 1 (findings F1-F6, which this plan answers) and its Notes; `.codeo/483/plan.md` Q2 and Q7; round 1's plan above.

```mermaid
flowchart LR
  T1[1 Config schema: 1 unchanged] --> T2[2 CONTRIBUTING: macos job, doctor]
  T2 --> T3[3 gate.md: four things, Remote Login, jq]
  T3 --> T4[4 suite + release rehearsal]
  T4 --> Q[/codeo:qc round 2/]
  Q --> P2[round 1 Part 2, Tasks 12-19]
```

## Global Constraints

- **Edit files on this branch (`feat/483-release-v1-4-0-enable`) in `/workspaces/codeo-483`; no worktree, no tag, no release PR in this round.** `.codeo/config.json` is not touched: the `gate` block stays as Q2-Q4 decided (`macMode` `advisory`).
- **What `advisory` means here, stated truthfully (qc Notes).** `.github/workflows/ci.yml`'s `macos` job runs on every pull request but is not required: its `tests` job needs only `containers`, `shard` and `shellcheck`, and `.github/rulesets/main-checks.json` requires `tests` and `qc-verdict` alone. With `gate.macMode` `advisory`, no Mac result blocks a merge, in the gate or in CI. The pages say so; they do not argue for or against it.
- **Each edit comes from the code, not from this plan.** Re-read the cited lines before writing; line numbers drift. Pages are present tense, with no issue numbers, no "now" and no host name of the engineer's (`studio.lan` appears in no page).
- **The changelog is edited only through fragments.** `tools/changelog.sh assemble` refuses fragments whose `Config schema:` values differ, so all four change together; `changelog.d/403.md` and `433.md` have no such line and stay as they are.
- **Page guards.** `tests/readme.test.sh` and `tests/links.test.sh` keep ending `all cases passed`: `docs/gate.md`'s contents table matches its headings, and every backticked path, link and anchor resolves.
- **Documentation moved, by page:** `CONTRIBUTING.md` (Task 2), `docs/gate.md` (Task 3). No wiki module. No flow changes, so no new Mermaid block in a page.
- **Exclusive resources:** none (no file under `skills/**` or `tests/*-skill.test.sh`). No shared environment (no `Needs lease:` task), no invariants document, no other workflow in flight. Every task is proved in this checkout; no task runs on the engineer's host in this round.
- **Known sandbox failure**, unchanged: `tests/review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (want 15, got 127). It is the only failure allowed in Task 4.
- **Promises already recorded** in `.codeo/483/implement.md` Notes stand; this round adds none.

---

### Task 1: The fragments say `Config schema: 1 (unchanged)` (F1)

**Files:**
- Modify: `changelog.d/421.md`, `451.md`, `452.md`, `473.md` (line 1, `Config schema: unchanged`, becomes `Config schema: 1 (unchanged)`).

**Why:** `assemble` writes a fragment's value literally, so the v1.4.0 section would open `Config schema: unchanged`. `tools/changelog.sh:124-131` reads the newest section back with `^([0-9]+)( \(unchanged\))?$`; `unchanged` alone does not match, and every earlier section starts with the number.

- [ ] **Step 1: Failing check.** Run: `d=$(mktemp -d) && cp -r CHANGELOG.md changelog.d tools "$d" && (cd "$d" && bash tools/changelog.sh assemble v1.4.0 2026-12-18 >/dev/null && sed -n 5p CHANGELOG.md)`. Expected: `Config schema: unchanged`.
- [ ] **Step 2: Make the edits.** Only a whole line equal to `Config schema: unchanged` changes, in exactly those four files.
- [ ] **Step 3: Proof.** Repeat Step 1. Expected: `Config schema: 1 (unchanged)`, and `sed -n 6p` of the same file prints `Shared state: none`. `grep -c '^Config schema: 1 (unchanged)$' changelog.d/*.md` prints `1` for the four files and `0` for `403.md` and `433.md`. `bash tests/changelog.test.sh` ends `all cases passed`.
- [ ] **Step 4: Commit** the four fragments.

### Task 2: `CONTRIBUTING.md` is true about the `macos` job and about `doctor` (F2, F6)

**Files:**
- Modify: `CONTRIBUTING.md` (the section "The local merge queue here").

**Text afterwards:**
- The sentence "`.github/workflows/ci.yml` (its `macos` job included) and `qc-verdict.yml` still run and still decide a merge" becomes: the workflows still run on every pull request, and the required checks `tests` and `qc-verdict` still decide a merge; the `macos` job runs too but is not required, so with the Mac worker in `advisory` mode no Mac result blocks a merge, in the gate or in CI. Check against `.github/workflows/ci.yml` (the `tests` job's `needs`) and `.github/rulesets/main-checks.json` first, and keep it consistent with the sentence about the `macos` job in "Shellcheck and the macOS job".
- After the sentence about the rulesets, one sentence: because the config is shared, `/codeo:doctor` prints its `gate` row in every checkout: it probes the Mac host over `ssh` (an unreachable host is noted, not failed, under `advisory`) and fails on a machine without `flock` or `setsid`, or whose `shellcheck` is not the pinned version; and `bash tools/rulesets.sh check` compares the rulesets in `.github/rulesets/` and does not do `doctor`'s `ruleset-claims` check. Check each clause against `scripts/doctor.sh` (the `gate` row, about `:890-935`) and `tools/rulesets.sh` first; drop a clause the code does not bear out and say so in the report.

- [ ] **Step 1: Failing check.** Run: `grep -c 'still decide a merge' CONTRIBUTING.md; grep -c 'not required' CONTRIBUTING.md`. Expected: `1`, and the second count noted (the existing "Shellcheck and the macOS job" section already says it once).
- [ ] **Step 2: Make the edits.**
- [ ] **Step 3: Proof.** `grep -c 'its `macos` job included) and `qc-verdict.yml` still run and still decide a merge' CONTRIBUTING.md` prints `0`; the second count from Step 1 is one higher; `grep -c 'ruleset-claims' CONTRIBUTING.md` prints at least `1`; `bash tests/links.test.sh` and `bash tests/readme.test.sh` each end `all cases passed`.
- [ ] **Step 4: Commit.**

### Task 3: `docs/gate.md` names all that has not run, Remote Login, and why `jq` (F3, F4, F5)

**Files:**
- Modify: `docs/gate.md` ("First run"; "Setting up the Mac" under "The Mac").

**Text afterwards:**
- "First run": four things have not been run, not three: a pull request that merges through the gate, `codeo gate run <PR#> --no-merge` and its proof comment, `codeo gate watch`, and the Mac host read from `gate.macHost` in `.codeo/config.json` instead of the environment. The rest of the paragraph is unchanged.
- "Setting up the Mac": a new first bullet, turn on Remote Login on the Mac (System Settings, General, Sharing), without which `ssh` is refused whatever `authorized_keys` holds. The `jq` reason reads: the suites `tests/mac-check.sh` runs use `jq` (check with `grep -l jq` over the files its `patterns` array selects, and name no file in the page).

- [ ] **Step 1: Failing check.** Run: `grep -c 'Three things have not been run' docs/gate.md; grep -c 'Remote Login' docs/gate.md`. Expected: `1` and `0`.
- [ ] **Step 2: Make the edits.**
- [ ] **Step 3: Proof.** The same commands print `0` and `1`; `grep -c 'Four things have not been run' docs/gate.md` prints `1`; `grep -c 'no-merge' docs/gate.md` is one higher than before the edit; `bash tests/readme.test.sh`, `bash tests/links.test.sh` and `bash tests/gate.test.sh` each end `all cases passed`.
- [ ] **Step 4: Commit.**

### Task 4: The whole suite, and the release commit rehearsed again

**Interfaces:** Consumes Tasks 1-3. Produces: evidence for `/codeo:qc` round 2 and for round 1's Task 12 Step 5.

- [ ] **Step 1: Run the suite on the branch.** Run: `bash tests/run.sh | tail -3`. Expected: the known sandbox failure only (Global Constraints).
- [ ] **Step 2: Rehearse the release commit.** In a scratch clone of this branch's tip: `git checkout -b release/v1.4.0`, `bash tools/release.sh prepare v1.4.0`. Expected: exit 0; `sed -n 5,6p CHANGELOG.md` prints `Config schema: 1 (unchanged)` then `Shared state: none`; `sha256sum -c SHA256SUMS` all `OK`; `jq -r .gate.mode .codeo/config.json` prints `local`. Then prove the next release can read it: in that clone, add a fragment with no header (`printf -- '- probe (#1).\n' > changelog.d/1.md`), run `bash tools/changelog.sh assemble v1.5.0 2027-01-01`, and expect exit 0 with a `## v1.5.0` section whose first header line is `Config schema: 1 (unchanged)`.
- [ ] **Step 3: Commit nothing.** Discard the scratch clone; record both results in `.codeo/483/implement.md`.

`/codeo:qc` follows. On a clear verdict `/codeo:close` opens this branch's PR with `Refs #483`, and round 1's Part 2 (Tasks 12-19) starts from the merged `main`.

---

**Findings map:** F1 — Task 1, Task 4 Step 2 · F2 — Task 2 · F3, F4, F5 — Task 3 · F6 — Task 2.
