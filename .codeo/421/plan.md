# Issue #421 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/421 |
| Branch | `feat/421-speed-up-split-tests-doctor` |
| Updated | 2026-12-17 |

## Where this stands

Planned: `docs/plans/2026-12-17-split-slow-doctor-intake-lease-tests-421.md`, approved and unstaged. Nothing is open; the next step is `/codeo:implement`.

## Questions

### Q1 — What per-file wall-clock target should the parts meet?

**Why it matters:** the target sets how many parts each file is cut into (and so how many new
files, wrappers and guard entries). The measured standalone times (idle machine, one file at a
time) are `doctor` 213s and `intake-lease` 127s; `tests/weights.tsv` says 209s and 180s because
it is measured 8 files at once. #409 used "no file above 90s solo".

**Options:**

- **(a) No file above 90s solo, both files** (recommended): `doctor` in three parts of about 70s,
  `intake-lease` in two parts of about 65s. The shard floor drops from 209s to about 70s.
- **(b) No file above 60s solo:** `doctor` in four parts, `intake-lease` in three. More files for
  a floor that other files already set (`release` 139s, `devcontainer` 131s).
- **(c) At least 2x faster per original file, however it is reached:** the same as (a) for
  `intake-lease`, one fewer part for `doctor`.

**Answer:**
1(a): no file above 90s solo, both files. (The engineer's words, "Q1: (a)"; recorded here by the skill.)

### Q2 — How should `tests/gnu-free-intake-lease.test.sh` follow a split `intake-lease`?

**Why it matters:** `tests/gnu-free.test.sh` requires one `tests/gnu-free-<suite>.test.sh` per
suite in its `covered` list, and the wrapper re-runs a whole file under BSD-style tools, so today
it costs the same as the file (124s). The acceptance criteria forbid a coverage regression and
ask that the wrapper meet the target too.

**Options:**

- **(a) One wrapper per part, every part in `covered`** (recommended): each part is GNU-form
  scanned and run under BSD stubs, in parallel on different shards. Coverage is exactly today's;
  the wrapper cost is split the same way as the file.
- **(b) Wrap only the part that holds the BSD cases** (`no_gnu_date_*`, the last section): the
  other parts lose the GNU-form scan and the BSD run. Cheapest, and a coverage regression.

**Answer:**
2(a): one wrapper per part, every part in `covered`. The engineer adds: also scan `tests/fixtures/intake-lease-lib.sh` in `scan_for_gnu_forms` in `tests/gnu-free.test.sh`, so extracting lines 11-282 and the date/lease helpers into the library does not drop GNU-form scanning on them. (Recorded by the skill.)

### Q3 — How is "no case dropped" enforced for each file?

**Why it matters:** the two files have different shapes, so the guard cannot be #409's. `doctor`
runs 205 `doctor_*` functions from one long `for c in …` line, and a function missing from it
passes silently. `intake-lease` is straight-line: each `case_desc=` block runs as the file is
read, so a case cannot be left unlisted, only duplicated or lost in a cut.

**Options:**

- **(a) A guard per shape** (recommended). `doctor`: rewrite the loop in each part as a
  `cases=( … )` array, one name per line, and a guard (`tests/doctor-cases.test.sh`) fails a
  function defined but unlisted, listed but undefined, or listed in two parts. `intake-lease`:
  parts are cut at section banners with the case text unchanged, and a guard
  (`tests/intake-lease-cases.test.sh`) fails a `case_desc=` name that appears in two parts, a
  part that redefines a library helper, and a part that does not source the library. Task-time
  proof that nothing was lost is a one-off comparison against `main` (case names and a text diff of
  every case body), recorded in the implement dossier.
- **(b) Also pin the exact case list in a committed file** that the guard compares to: catches a
  case deleted later, but every new case then needs the list edited too.
- **(c) Convert `intake-lease`'s blocks to functions** so one guard serves both: rewrites 167
  case bodies (indentation, `local` scope, shared variables), the opposite of "no dropped
  assertions" being easy to prove.

**Answer:**
3(a): a guard per shape. (The engineer's words, "Q3: (a)"; recorded here by the skill.)

### Q4 — `#410` is open and touches `scripts/doctor.sh`. Does it also edit `tests/doctor.test.sh`?

**Why it matters:** `#410` ("Guard the qc-verdict Actions policy in doctor …") is open and will
add rows and cases to `tests/doctor.test.sh`. A three-way split of that file moves every case, so
whichever of the two merges second gets a conflict that git cannot resolve line by line (the
cases would have to be re-homed by hand). `inflight.sh` shows no other workflow with a footprint
yet, so this is the only overlap I can see, and it is not in any dossier.

**Options:**

- **(a) Proceed and coordinate** (recommended if `#410` is not close to merging): this change
  lands first and `#410`'s author re-homes its new cases into whichever part fits (the guard
  from Q3 tells them if one is unlisted).
- **(b) Sequence after `#410`:** wait for it to merge, then split. Nothing to rebase, but the
  slow file stays until then.
- **(c) Re-scope:** speed `tests/doctor.test.sh` up without splitting it (see Q5), keeping it one
  file; do the split of `intake-lease` only. `doctor` cannot get below about 150s without a
  split on the measured profile, so the 90s target for it would be missed.

**Answer:**
4(a): proceed and coordinate. The engineer: #410 is still in Backlog with no assignee, branch or PR, so proceed. (Recorded by the skill.)

### Q5 — Is a pure speed-up of `doctor` (no split) worth a task of its own?

**Why it matters:** if yes, it adds a task before the split (and an extra risk: it changes how
all 205 cases are set up). The profile shows no hot case: `doctor` is about 350 runs of
`scripts/doctor.sh` at roughly 0.6s each. My candidates: skip `sync_origin`'s eight git
plumbing calls when the origin state has not changed since the last run, and build each
`path_without` symlink farm once (it is called 17 times) instead of per call. I would estimate
10-20% together, which does not change the number of parts under Q1(a) but gives margin under
the target.

**Options:**

- **(a) Split only; measure; speed up only a part that is still above the target** (recommended).
- **(b) Do both up front.**
- **(c) Speed-up only, no split** (the same as Q4(c)).

**Answer:**
5(a): split only; measure; speed up only a part still above the target. (The engineer's words, "Q5: (a)"; recorded here by the skill.)

## Notes

**Profile, 2026-12-17** (each file run alone on 8 CPUs, `EPOCHREALTIME` around each case in
copies kept outside the repository; nothing in the tree was changed):

- `doctor.test.sh`: 213s, 206 timing marks (205 cases), 532 assertions. The slowest case is 13s
  (`doctor_plugin_allow_gives_the_verdicts_in_the_shared_table`); the next is 7.6s and then
  everything is 6s or less. Cost is about 350 runs of `scripts/doctor.sh`, each starting up to 16
  background reads (a `gh` stub plus `jq` each). One repository and one `HOME` are shared by all
  cases; a case isolates itself by overwriting `.codeo/config.json`. A template repository would
  save almost nothing here.
- `intake-lease.test.sh`: 127s solo, 158 timing marks, 634 assertions. The slowest cases are
  `abort_take_revokes_even_when_its_removal_cannot_be_built` 10.7s and
  `take_refusal_of_an_old_lease_names_no_empty_checkout` 8.4s, then 4s and below. Cost is a fresh
  origin and clone per case (`origin_with` plus `clone_of`, roughly 130-180 of them), about 450
  `intake.sh` runs, and 25-35s of real `sleep`s (queue grace and the two race loops), which stay:
  they are what the cases test.
- `gnu-free-intake-lease.test.sh` re-runs the whole `intake-lease` file under BSD-style tools
  (124s weighted). `tests/gnu-free.test.sh` requires one wrapper per name in its `covered` list.

**Facts the plan relies on** (read from the files):

- `tests/run.sh` globs `tests/*.test.sh` and weights files from `tests/weights.tsv`; a missing row
  falls back to size/1000 and nothing asserts a row exists. `tests/pipefail-safe.test.sh` scans
  `tests/*.test.sh` and `tests/fixtures/*-lib.sh`; `tests/system-path.test.sh` scans every
  `tests/*.sh` and `tests/fixtures/*.sh` (a library must build `PATH` through `path_without` or
  `system_mirror`). `tests/sleep-ledger.test.sh` imposes nothing on new files.
- No file or doc names `tests/doctor.test.sh` or `tests/intake-lease.test.sh` except
  `tests/weights.tsv`, `tests/gnu-free.test.sh`, `tests/gnu-free-intake-lease.test.sh` and four
  comments (`init.test.sh`, `rulesets.test.sh`, `plugin-allow.tsv`, `devcontainer.test.sh`).
- `doctor.test.sh` shares top-level state a split must carry into a `tests/fixtures/doctor-lib.sh`:
  the `gh` stub, `healthy`/`pinned`, `sync_origin`, `run`, `fail`, `reg`, `plugin_version` and
  the `ssh` stub. `intake-lease.test.sh`'s lines 11-282 and the mid-file helpers used across
  sections (`fresh_env`, `wait_since`, `steal_world`, `age_lease`, `steal`, `lease_on`, `old`,
  `real_date`, `real_git`) go into `tests/fixtures/intake-lease-lib.sh`.
- My calls, no question: cuts are at the existing section seams (the `# ---` banners in
  `intake-lease`; the name prefixes in `doctor`); every case body is kept byte for byte and
  proved against `main`; `tests/weights.tsv` is re-measured at the end; `CONTRIBUTING.md` gets one
  paragraph per split and `changelog.d/421.md` is written.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-17-split-slow-doctor-intake-lease-tests-421.md` (unstaged, approved by the engineer) |
| Shape | an executable plan under `docs/plans`; no reference doc, nothing here outlives the change |

**Decisions.** Target: no file or BSD-stub wrapper above 90s alone (Q1a). The profile shows no hot case, so both files are cut at existing seams and share a library, as #409 did: `doctor` (213s) into `doctor`, `doctor-2`, `doctor-3` sharing `tests/fixtures/doctor-lib.sh`; `intake-lease` (127s) into `intake-lease` and `intake-lease-steal` sharing `tests/fixtures/intake-lease-lib.sh`. Every `intake-lease` part is a `covered` suite with its own `gnu-free-<part>` wrapper, and the library is scanned for GNU forms through a new `libs` list in `tests/gnu-free.test.sh` (Q2a, with the engineer's addition). A guard per file shape: `tests/doctor-cases.test.sh` (`cases`/`helpers` arrays) and `tests/intake-lease-cases.test.sh` (no `case_desc=` in two parts), plus a one-off diff against `main` per split (Q3a). #410 is Backlog with no branch: proceed and coordinate (Q4a). Split only, measure, speed up a part only if it is still above target (Q5a).

**Rejected.** 60s target and 2x-only target (Q1b, c); wrapping only one part (Q2b); a pinned case-list file and converting `intake-lease` to functions (Q3b, c); sequencing after #410 or re-scoping (Q4b, c); speed-up work up front (Q5b, c); a template repository for `doctor` (it saves almost nothing: the cost is about 350 runs of `scripts/doctor.sh`).

**Documentation the plan changes.** `CONTRIBUTING.md` (tests section), three comments naming `tests/doctor.test.sh` (`init`, `rulesets`, `devcontainer` tests), `changelog.d/421.md`. No page under `docs/` and no wiki page moves.

**Intake questions resolved.** The per-file target (left to `/codeo:plan` at intake): Q1a. No `/codeo:issue` filed.

### Footprint

```
files:      tests/fixtures/doctor-lib.sh, tests/doctor.test.sh, tests/doctor-2.test.sh, tests/doctor-3.test.sh, tests/doctor-cases.test.sh, tests/fixtures/intake-lease-lib.sh, tests/intake-lease.test.sh, tests/intake-lease-steal.test.sh, tests/intake-lease-cases.test.sh, tests/gnu-free.test.sh, tests/gnu-free-intake-lease-steal.test.sh, tests/weights.tsv, tests/init.test.sh, tests/rulesets.test.sh, tests/devcontainer.test.sh, CONTRIBUTING.md, changelog.d/421.md
wiki:       none
exclusive:  none
sequenced:  beside #410 — it will add cases to tests/doctor.test.sh; it re-homes them into the part their name fits (Q4)
```

## Log

- 2026-12-17 — Q1-Q5 raised · cost: codeo 1.3.0 · 8m · fable-5-2 91k in + 873k cached / 6k out · sonnet-5-5 277k in + 3.6M cached / 36k out · time: model 7m21s · tools 0m11s · network 0m02s · engineer 0m00s · idle 0m00s · wall 7m34s · on linux-x86_64
- 2026-12-17 — Q1-Q5 answered; draft awaiting approval · cost: codeo 1.3.0 · 22m · fable-5-2 91k in + 873k cached / 6k out · sonnet-5-5 313k in + 5.2M cached / 59k out · time: model 9m50s · tools 0m19s · network 0m05s · engineer 12m13s · idle 0m00s · wall 22m27s · on linux-x86_64
- 2026-12-17 — planned: docs/plans/2026-12-17-split-slow-doctor-intake-lease-tests-421.md · cost: codeo 1.3.0 · 25m · fable-5-2 91k in + 873k cached / 6k out · sonnet-5-5 317k in + 5.9M cached / 64k out · time: model 10m26s · tools 0m13s · network 0m14s · engineer 14m00s · idle 0m00s · wall 24m53s · on linux-x86_64
