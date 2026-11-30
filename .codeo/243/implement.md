# Issue #243 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/243 |
| Branch | `feat/243-show-codeo-meta-s-host` |
| Updated | 2026-11-30 |

## Where this stands

Round 2 done (send-back from qc round 1). The plan's six tasks were built in round 1; round 2 fixed the stale `/codeo:doctor` output sentences in `README.md` and `docs/home-checkout.md`. The build (`true`) passes. Nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

- 2026-11-29 — the plan file was uncommitted when this step began; committed as `9c6e051` on the engineer's approval ("Approved then /codeo:implement") before any task ran.

## Outcome

**Built.** All six tasks, one commit each (seven commits, `434eb50`..`a72e36f`, with the plan itself at `9c6e051`):

| Task | Commit | What |
|---|---|---|
| 1 | `434eb50` | `lib/mdcell.sh` (`codeo_md_cell`) and `tests/mdcell.test.sh` |
| 2 | `c4b1174` | `scripts/meta.sh` prints the `Fact \| Value \| Likely stale` table; `tests/meta.test.sh` rewritten for rows |
| 3 | `05c1582` | `scripts/doctor.sh --markdown` (rows held in parallel arrays, table printed at the end; unknown argument exits 2); five new cases |
| 4 | `12cc2df` | `skills/doctor/SKILL.md` runs `doctor.sh --markdown`; a test pins it |
| 5 | `d46491a` | `docs/skills.md`, `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `changelog.d/243.md`, pins in `tests/meta-skill.test.sh` |
| 6 | — | whole suite: `bash tests/run.sh` exits 0 |
| fix | `f04c1a1` | `tests/devcontainer.test.sh`: two cases read meta.sh's old `Label: value` lines |
| fix | `a72e36f` | final-review fix wave: pins the late-record layout in `tests/meta.test.sh`; quotes the marks in `doctor.sh` |

**Documentation changed:** `docs/skills.md` (`## doctor`, `## meta`), `README.md` (host-record paragraph, the doctor line), `.devcontainer/README.md`, `.sbx/README.md`, `changelog.d/243.md`.

**Build:** `true` (the `shell` suite's `build`) exits 0. The whole `shell` suite also passes (`bash tests/run.sh`, exit 0), run after the last commit; grading it is `/codeo:qc`'s.

**Reviews.** Every task passed its own spec-and-quality review with no Critical or Important finding; a whole-branch review found none either, and its two minors were fixed in `a72e36f`. Minors left as they were: `lib/mdcell.sh` is not tested for leaving shell options unchanged when sourced; the `## meta` Purpose paragraph in `docs/skills.md` lists the facts but not the table.

**Deviations from the plan**
1. **Two files outside the plan's footprint were changed:** `tests/devcontainer.test.sh` (two cases still expected `Created by: …` and `Container: …` lines from `meta.sh`; the plan never searched the tests for readers of meta's output) and `.sbx/README.md` (line 171 said `Recorded by:`, a `Label:` form). Both changes are needed. `overlap.sh --outside 243` prints exactly these two paths, so `plan.md`'s footprint `files:` line lacks them and `qc-verdict` will fail the pull request until a `/codeo:plan` round adds them. This step never edits `plan.md`.
2. **The plan's late-record count was off by one:** it said 15 `| ` lines (header, separator, 13 rows); the separator starts `|-`, so the table has 14 such lines. The test pins 14.
3. **The scoped re-review of the fix wave was done by me** reading the two-hunk diff and counting lines against a hand-written late record, not by a fresh reviewer: the fix is a test assertion and two quoting changes.
4. **The final reviewer ran on sonnet**, not the most capable model the sub-skill suggests: this step passes `models.subagent` on every dispatch and never escalates.

### Round 2

2026-11-30
(send-back from qc.md round 1)

**Findings answered.** `/codeo:qc` round 1 sent back F1-F3, all checked against the files and found true; F4 and F5 were non-blocking and are not work here.

- **F1** — `README.md` "3. Run /codeo:doctor": the block of plain `ok config: …` lines is now the same eleven checks as a `Check | Status | Detail` table (same order, same details), outside a code fence, with one sentence saying `bash scripts/doctor.sh` prints the plain `ok`/`fail` lines; the failing-ruleset sentence names the row that shows ❌.
- **F2** — `README.md` "reports `fail ruleset`" (and its next sentence, which called `fail ruleset` the one failure) now speak of the `ruleset` row; `docs/home-checkout.md` line 9 now speaks of the `config` row and the `deps` row, with `deps: missing: jq` kept as `tests/readme.test.sh` pins it.
- **F3** — `README.md` host-record paragraph now lists the host OS, the engine, the LAN IP and the Wi-Fi name as the marked facts.

Commit `5409c02`, reviewed once (spec and quality) with no Critical or Important finding. The setup wizard's transcript and the `Checks from /codeo:doctor` examples are `doctor.sh` output and stay plain lines.

**Documentation pages changed:** `README.md`, `docs/home-checkout.md`.

**Build:** `true` exits 0. The `shell` suite ran green in the fix commit's own proof (`bash tests/run.sh`, exit 0); grading it is `/codeo:qc`'s.

**Deviations from the plan**
1. **`docs/home-checkout.md` is a page the plan does not name** (nor does the footprint), and the plan's README tasks named only two README lines. Both gaps are the ones `/codeo:qc` found; the edit is one sentence. The footprint now lacks three paths in all: `.sbx/README.md`, `tests/devcontainer.test.sh`, `docs/home-checkout.md`. Not blocking while `plan.md` has no `### Round 2` (`qc.md` F4).
2. **A neighbouring sentence was reworded too** (`README.md` ~line 314, "`fail ruleset` is the one failure" → "the `ruleset` row is the one failure"), because it referred to the text just changed.

**Left alone.** Review minor: in `README.md` the sentence "That is what a project sees when its base branch has the ruleset" now follows the new plain-lines sentence, so "that" is slightly ambiguous. `qc.md` F5 (late-record heading and warning merge in a renderer, a state that predates this change).

## Log

- 2026-11-29 — implemented: 6 tasks, 7 commits, build ok, suite ok · cost: 22m · sonnet-5-5 534k in + 14.1M cached / 71k out
- 2026-11-30 — implemented round 2 (send-back from qc round 1): README and home-checkout doctor-output sentences · cost: 4m · sonnet-5-5 90k in + 1.9M cached / 10k out
