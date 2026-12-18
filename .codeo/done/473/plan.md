# Issue #473 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/473 |
| Branch | `fix/473-fix-real-hardware-defects-codeo` |
| Updated | 2026-12-18 |

## Where this stands

Round 1, Q1-Q7 answered, the plan approved and saved to `docs/plans/2026-12-18-gate-real-hardware-defects-473.md` (unstaged). Q8-Q13 are answered too; nothing is open. Earlier: the code for all four defects is read and two of the three intake questions are settled by evidence (see Notes). Nothing is drafted yet: Q1-Q3 decide what the plan's tasks are, Q4 is needed to write the hardware task's command, and Q5-Q7 are overlaps with #421, #433 and #403. The draft follows once Q1-Q7 are answered.

## Questions

### Q1 — Where does the environment isolation for the test run go: in the gate, in the tests, or both?

**Why it matters:** it decides which files the plan changes. The criterion names both sides (`codeo gate` isolates the run, and `tests/doctor.test.sh` / `tests/fixtures/codeo-command-lib.sh` do not fail when the variables are set on the host), and intake left the choice open.
**Options:**
- **Both (recommended).** (a) `gate.sh` starts `tests/run.sh` without any `CODEO_*` variable of the host's, except the runner's own two knobs `CODEO_TEST_JOBS` and `CODEO_TEST_TIMES`. (b) `tests/run.sh` does the same for itself, extending its present `unset CODEO_GOLDEN_DIR`, so CI, a developer and the gate get one behaviour and the gate does not depend on the pull request's copy of `run.sh`. (c) The two fixtures stop reading the ambient values when a test file is run by itself: `cm_run()` forwards `CODEO_SBX` and its siblings only when the test set them, and the `doctor.test.sh` gate cases run without the host's `CODEO_GATE_MAC_HOST`.
- **Gate and `run.sh` only** (a + b): smaller, but `bash tests/doctor.test.sh` run directly on a host with `CODEO_GATE_MAC_HOST` set still fails.
- **Tests only** (b + c): the gate itself keeps passing the host's variables to whatever the pull request's `run.sh` does with them.

**Answer:**
Both: `gate.sh` and `tests/run.sh` drop the host's `CODEO_*` variables, and the two fixtures stop reading ambient values.

### Q2 — How wide is the new strip in `scripts/review.sh`?

**Why it matters:** `agy_env_strip` is documented as "a named strip, not an allow-list" (`docs/review-engine.md`, Limits). The criterion asks for `ANTIGRAVITY_*` / `*TOKEN*`; anything wider changes that documented contract further and overlaps #433's credential work in the same file.
**Options:**
- **As the criterion says (recommended):** every variable whose name starts `ANTIGRAVITY_`, and every variable whose name contains `TOKEN`, are removed, besides today's list. Headless agy does not need them (Notes, intake question 2).
- **Wider by name:** also names containing `SECRET`, `PASSWORD` or `API_KEY`.
- **Allow-list:** agy gets only `HOME`, `PATH`, `TMPDIR`, the locale and terminal variables. Safest, but a real change of contract and the likeliest to break a sign-in or a proxy setting; I would file it as its own issue rather than do it here.

**Answer:**
As the criterion says: strip `ANTIGRAVITY_*` and any variable whose name contains `TOKEN`.

### Q3 — How is a host `shellcheck` that differs from the pin reported?

**Why it matters:** decides the gate's exit code, the doctor row's level, and what "differs" means.
**Options:**
- **Recommended.** Gate: before the `shellcheck` gate runs, compare `shellcheck --version` with the trial tree's `tools/shellcheck.sh --pin`; any difference (older or newer) is infrastructure, exit 4, label kept, nothing posted on the pull request, with one line naming both versions. A tree with no `tools/shellcheck.sh` or no `--pin` is not checked. Doctor: under `gate.mode` `local`, the `gate` row fails with the same wording when this checkout has a pin and the host differs.
- **Older only:** a host newer than the pin runs the gate as today (a newer shellcheck can report findings the pin does not, and those would again be blamed on the pull request).
- **Warn, do not stop:** the gate prints the mismatch and runs anyway; doctor shows a warning row. Cheapest, but the pull request still takes the blame when the versions disagree on a finding.

**Answer:**
As recommended: any mismatch against `tools/shellcheck.sh --pin` is infrastructure (exit 4, nothing posted on the pull request), and a failing `gate` row in `doctor`.

### Q4 — Which shell do you type in on the gatekeeper host, and what is that host running?

**Why it matters:** the last criterion (the dry-run on real Linux + Mac hardware) cannot run in this container, so the plan gives it to you as a task marked `Runs on: the engineer's host`. Its command sets three variables in front of `bash scripts/gate.sh run …`, which bash, PowerShell and cmd write differently, so the plan has to label it with your shell. Please answer all four:
1. the shell you type in there (bash, zsh, fish, …);
2. the Mac host to use (`studio.lan`?);
3. the pull request to dry-run against (#472 is open today; if it merges first, any open one);
4. the first line of `bash --version` on that host, and whether `TZ` is set in its environment (`echo "${TZ-unset}"`). This settles defect 1's cause: here, on bash 5.3.9, `local TZ=UTC` prints UTC even with `TZ=America/New_York` exported, so the failure you saw needs either an older bash or an unset `TZ` with a non-UTC `/etc/localtime`. The fix I intend does not depend on the answer; the wording of the plan's cause does.

**Answer:**
- Shell: `/bin/bash`; `bash --version`: `GNU bash, version 5.3.9(1)-release (x86_64-pc-linux-gnu)`.
- `TZ` is unset and `/etc/localtime` points to `/usr/share/zoneinfo/America/New_York`.
- Mac host: `studio.lan`.
- Pull request: any open one at verification time (`#472` if still open, or this issue's own pull request once opened).
- Defect 1's cause, verified by the engineer: with `TZ=America/New_York` exported, `local TZ=UTC` inherits the export attribute and prints UTC. With `TZ` unset over a non-UTC `/etc/localtime`, `local TZ=UTC` is not exported, so `printf '%(...)T'` prints `1969-12-31T19:00:01Z` for epoch 1, whereas `TZ=UTC printf '%(%Y-%m-%dT%H:%M:%SZ)T' 1` prints `1970-01-01T00:00:01Z`. So the hardware run must have `TZ` unset, not `TZ=America/New_York`.
- Also confirmed: `trap - INT QUIT` inside `( ... ) &` fixes the exit-130 repro on bash 5.3.9.

### Q5 — Overlap with #421 on `tests/doctor.test.sh`

**Why it matters:** #421 (`feat/421-speed-up-split-tests-doctor`, kbajpai, at implement, waiting for `/codeo:qc`) splits `tests/doctor.test.sh`; on its branch the `doctor_gate_*` cases, the ones this plan changes and adds to, live in `tests/doctor-3.test.sh`. Whichever merges second has to move its edits.
**Options:**
- **Proceed and coordinate (recommended):** this plan writes its doctor cases against `tests/doctor.test.sh` as on `main`, and names `tests/doctor-3.test.sh` as where they go if #421 has merged when `/codeo:implement` starts; the cases are new functions plus one changed helper, so the move is mechanical.
- **Sequence after #421:** wait for it to merge, then plan against the split files.
- **Re-scope:** leave the doctor tests alone here (drops part of criterion 3).

**Answer:**
Proceed and coordinate.

### Q6 — Overlap with #433 on `scripts/review.sh`, `docs/review-engine.md` and `docs/troubleshooting.md`

**Why it matters:** #433 (`fix/433-redact-generic-credential-forms-api`, kbajpai, at qc, sent back to `/codeo:plan`) changes `scripts/review.sh` (the redaction of agy's output), `docs/review-engine.md` and `docs/troubleshooting.md`. This plan changes `agy_env_strip` in `scripts/review.sh`, the Limits bullet on agy's environment in `docs/review-engine.md`, and the `gate` row's entry in `docs/troubleshooting.md`. Different functions and different paragraphs, as far as its branch shows today, but #433 is back in planning and may move. `tests/review-docs.test.sh`, which #433 also changes, pins that Limits bullet's wording (its lines 106-109), so this plan adds the new names to it and that file overlaps too.
**Options:** **proceed and coordinate (recommended; disjoint functions and paragraphs, the second to merge resolves)** · sequence after #433 · re-scope.

**Answer:**
Proceed and coordinate.

### Q7 — Overlap with #403 on `tests/fixtures/codeo-command-lib.sh` and `docs/troubleshooting.md`

**Why it matters:** #403 (`feat/403-auto-fast-forward-home-checkout`, kbajpai, at close, PR #472 open) has changed `tests/fixtures/codeo-command-lib.sh` and `docs/troubleshooting.md`. This plan changes `cm_run()` in the first (if Q1 includes the fixtures) and the `gate` row's entry in the second. #403 is also the pull request the hardware dry-run was run against.
**Options:** **proceed and coordinate (recommended; #403 is about to merge, and this branch takes `main` in before `/codeo:implement` edits either file)** · sequence after #403 · re-scope.

**Answer:**
Proceed and coordinate.

### Q8 — Overlap with #403 on `glob:docs/troubleshooting.md`

**Why it matters:** `overlap.sh` found #403 (`feat/403-auto-fast-forward-home-checkout`, kbajpai, at close (PR #472 open)) changing `glob:docs/troubleshooting.md`, which this plan's footprint also lists. Q7 already settled the same overlap in prose as *proceed and coordinate*; this restates it for the one path so the footprint's `sequenced:` line can record it.
**Options:** proceed and coordinate (recommended, as Q7) · sequence after #403 · re-scope.

**Answer:**
Proceed and coordinate.

### Q9 — Overlap with #421 on `glob:tests/doctor.test.sh`

**Why it matters:** `overlap.sh` found #421 (`feat/421-speed-up-split-tests-doctor`, kbajpai, at implement) changing `glob:tests/doctor.test.sh`, which this plan's footprint also lists. Q5 already settled the same overlap in prose as *proceed and coordinate*; this restates it for the one path so the footprint's `sequenced:` line can record it.
**Options:** proceed and coordinate (recommended, as Q5) · sequence after #421 · re-scope.

**Answer:**
Proceed and coordinate.

### Q10 — Overlap with #433 on `glob:docs/review-engine.md`

**Why it matters:** `overlap.sh` found #433 (`fix/433-redact-generic-credential-forms-api`, kbajpai, at qc, sent back to plan) changing `glob:docs/review-engine.md`, which this plan's footprint also lists. Q6 already settled the same overlap in prose as *proceed and coordinate*; this restates it for the one path so the footprint's `sequenced:` line can record it.
**Options:** proceed and coordinate (recommended, as Q6) · sequence after #433 · re-scope.

**Answer:**
Proceed and coordinate.

### Q11 — Overlap with #433 on `glob:docs/troubleshooting.md`

**Why it matters:** `overlap.sh` found #433 (`fix/433-redact-generic-credential-forms-api`, kbajpai, at qc, sent back to plan) changing `glob:docs/troubleshooting.md`, which this plan's footprint also lists. Q6 already settled the same overlap in prose as *proceed and coordinate*; this restates it for the one path so the footprint's `sequenced:` line can record it.
**Options:** proceed and coordinate (recommended, as Q6) · sequence after #433 · re-scope.

**Answer:**
Proceed and coordinate.

### Q12 — Overlap with #433 on `glob:scripts/review.sh`

**Why it matters:** `overlap.sh` found #433 (`fix/433-redact-generic-credential-forms-api`, kbajpai, at qc, sent back to plan) changing `glob:scripts/review.sh`, which this plan's footprint also lists. Q6 already settled the same overlap in prose as *proceed and coordinate*; this restates it for the one path so the footprint's `sequenced:` line can record it.
**Options:** proceed and coordinate (recommended, as Q6) · sequence after #433 · re-scope.

**Answer:**
Proceed and coordinate.

### Q13 — Overlap with #433 on `glob:tests/review-docs.test.sh`

**Why it matters:** `overlap.sh` found #433 (`fix/433-redact-generic-credential-forms-api`, kbajpai, at qc, sent back to plan) changing `glob:tests/review-docs.test.sh`, which this plan's footprint also lists. Q6 already settled the same overlap in prose as *proceed and coordinate*; this restates it for the one path so the footprint's `sequenced:` line can record it.
**Options:** proceed and coordinate (recommended, as Q6) · sequence after #433 · re-scope.

**Answer:**
Proceed and coordinate.

## Notes

- 2026-12-18 — **Intake question 1 (defect 1 not reproduced):** still not reproducible in this container (`/etc/localtime` is `Etc/UTC`, no root, bash 5.3.9). With `TZ=America/New_York` exported, `local TZ=UTC` prints `1970-01-01T00:00:01Z` here, so the criterion's own case already passes on this bash; the reported failure needs an unexported or unset `TZ` over a non-UTC zone file (a `local` copies the export attribute of the variable it shadows, and bash re-reads the zone only for an exported `TZ`). The plan will set the zone in a way that does not depend on that: `gate_when` exports `TZ=UTC` inside its own subshell. Its test asserts the criterion's case and the same with `TZ` removed from the environment; on a UTC machine neither can fail before the fix, so the real proof is the hardware run (Q4).
- 2026-12-18 — **Intake question 2 (does headless agy need `ANTIGRAVITY_*`?): no.** In this container `review.sh status` reports `sign-in=yes` with no `ANTIGRAVITY_*` variable in the environment; agy signs in from `~/.gemini/antigravity-cli/` (`docs/review-engine.md`, Limits). Stripping them is safe.
- 2026-12-18 — **Defect 2, reproduced and a fix tried here:** a background job as `gate_exec` starts it exits 0 on its own `kill -INT`; with `trap - INT QUIT` in the subshell before `exec setsid --wait` it exits 130. That is the intended change (`env --default-signal` also works but needs GNU coreutils 8.32). It goes in `gate_exec`, so every gate and the agy review get default signals. The Mac's launch is left alone: `intake-lease.test.sh` passed there on the live run.
- 2026-12-18 — `engineering:system-design` and `engineering:architecture` are not needed: no new component, boundary or technology choice.


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-18-gate-real-hardware-defects-473.md` (unstaged, approved 2026-12-18) |
| Shape | an executable plan under `docs/plans/`: ten checkbox tasks, each with a failing test first and its own proof command; no reference doc, no ADR |

**Decisions.** (1) `gate_when` uses `local -x TZ=UTC`; the cause was verified by the engineer on the gatekeeper host (bash 5.3.9, `TZ` unset over a New York `/etc/localtime`). (2) `gate_exec` runs `trap - INT QUIT` before `exec setsid --wait`; the Mac pipeline's launch is left alone. (3) Isolation on both sides (Q1): the tests gate runs `env -u` every host `CODEO_*` except `CODEO_TEST_JOBS` and `CODEO_TEST_TIMES`, `tests/run.sh` does the same for itself, and `cm_run()`'s inputs and `doctor.test.sh` stop reading host values. (4) `agy_env_strip` adds `ANTIGRAVITY_*` and `*TOKEN*` (Q2); headless agy signs in without them. (5) Any `shellcheck` version other than the trial tree's `--pin` is infrastructure, exit 4, no comment, plus a failing `doctor` `gate` row (Q3). (6) The last task is the engineer's dry-run on their own Linux host and `studio.lan` (`Runs on: the engineer's host`, `Shell: bash`), with `TZ` unset.

**Rejected.** Gate-only or tests-only isolation; a wider or allow-list agy strip (an allow-list would be its own issue); warn-only or older-only shellcheck handling; sequencing after, or re-scoping around, #403, #421 and #433 (all six overlap questions, Q5-Q13, answered *proceed and coordinate*).

**Documentation the plan changes.** `docs/gate.md` (requirements, exit code 4, what runs from where, first run), `docs/troubleshooting.md` (the `gate` row), `docs/review-engine.md` (the agy-environment bullet), `changelog.d/473.md`. No wiki.

**Intake questions resolved here.** Does headless agy need `ANTIGRAVITY_*`: no (signed in without them). Gate, tests or both: both. Defect 1 stays unreproducible in the UTC container; the hardware task is its proof. `engineering:system-design` and `engineering:architecture` were not needed.

### Footprint

```
files:      scripts/gate.sh, scripts/review.sh, scripts/doctor.sh, tests/run.sh, tests/run.test.sh, tests/gate.test.sh, tests/fixtures/gate-lib.sh, tests/fixtures/codeo-command-lib.sh, tests/doctor.test.sh, tests/review-pr.test.sh, tests/review-docs.test.sh, docs/gate.md, docs/review-engine.md, docs/troubleshooting.md, docs/plans/2026-12-18-gate-real-hardware-defects-473.md, changelog.d/473.md
wiki:       none
exclusive:  none
sequenced:  beside #421 — tests/doctor.test.sh, its gate cases move to tests/doctor-3.test.sh if it merges first (Q5, Q9); beside #433 — scripts/review.sh, docs/review-engine.md, docs/troubleshooting.md, tests/review-docs.test.sh, disjoint functions and paragraphs (Q6, Q10-Q13); beside #403 — tests/fixtures/codeo-command-lib.sh, docs/troubleshooting.md, main merged in first (Q7, Q8)
```

## Log

- 2026-12-18 — Q1-Q7 raised · cost: codeo 1.3.0 · 4m · fable-5-2 109k in + 1.5M cached / 20k out · time: model 3m26s · tools 0m18s · network 0m01s · engineer 0m00s · idle 0m00s · wall 3m45s · on linux-x86_64
- 2026-12-18 — plan approved, saved; Q8-Q13 raised (overlap check) · cost: codeo 1.3.0 · 15m · fable-5-2 116k in + 1.8M cached / 21k out · sonnet-5-5 144k in + 1.3M cached / 26k out · time: model 6m58s · tools 0m22s · network 0m13s · engineer 7m50s · idle 0m00s · wall 15m23s · on linux-x86_64
- 2026-12-18 — planned: docs/plans/2026-12-18-gate-real-hardware-defects-473.md · cost: codeo 1.3.0 · 19m · fable-5-2 116k in + 1.8M cached / 21k out · sonnet-5-5 149k in + 2M cached / 31k out · time: model 7m20s · tools 0m22s · network 0m30s · engineer 10m34s · idle 0m00s · wall 18m46s · on linux-x86_64
