# Issue #243 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/243 |
| Branch | `feat/243-show-codeo-meta-s-host` |
| Updated | 2026-11-29 |

## Where this stands

Round 1. Q1-Q3 are answered (the engineer took the recommended option for each). The draft is at
`.codeo/243/plan-draft.md`, waiting at the review gate. No other workflow is in flight, so no
overlap question was raised. The plan is approved and written to `docs/plans/2026-11-29-meta-doctor-tables-243.md`.

## Questions

### Q1 — Is `Captured` a row of the meta table, or a line above it?

The issue disagrees with itself. The acceptance criteria say the table has "all 13 facts, in
today's order", and `Captured` is the first of the 13. The issue's example output shows `Captured:
2026-11-29T20:49:51Z` as a plain line above a 12-row table.

**Why it matters:** as a row, `meta.sh` prints heading, (late warning), a 13-row table, the note,
and the test counts 13 rows. As a line, the table has 12 rows, the `Captured:` line keeps today's
`Label: value` form, and the first acceptance criterion has to be read as "12 rows plus the
capture line".
**Options:** a row, first in the table (my recommendation: it is what the criteria say, and the
example is marked illustrative) · a line above the table, as the example shows.

**Answer:**
A row, first in the table (engineer, in chat: "go with your picks" — the recommended option).

### Q2 — What marks a row as likely stale?

**Why it matters:** it is the cell text `meta.sh` prints for Host OS, Engine, LAN IP and Wi-Fi,
and what `tests/meta.test.sh` pins. The other nine rows get an empty cell either way.
**Options:** `⚠️`, as in the issue's example (my recommendation: it matches the ✅/❌ you chose for
doctor) · the word `yes` · something else you name.

**Answer:**
`⚠️` (engineer, in chat: "go with your picks" — the recommended option).

### Q3 — How far should a value be protected from Markdown?

The issue requires only that a `|` in a meta value or a doctor detail stays inside its cell, which
`\|` does. Other characters also mean something in Markdown: a pair of `*` or `_` turns the text
between them italic, a pair of backticks makes code, `<word>` can vanish as an HTML tag. The
values are free text: a host name, a Wi-Fi name, an error message from a tool. Today's real values
rarely contain these, but doctor's details do carry text like `'gh auth refresh -s project'` and
file paths.

**Why it matters:** it decides the escaping function both scripts share, and how the raw output
reads in a terminal.
**Options:**
- **A.** escape `|` only (and `\`, so an existing backslash is not read as an escape). Smallest
  change, raw output stays readable; a value with paired `*`, backticks or `<…>` renders with
  that formatting instead of verbatim. My recommendation.
- **B.** backslash-escape every Markdown-active character. Always renders verbatim; raw output
  gets noisy (`192\.168…` is not needed, but `\*`, `\_`, `\<`, `` \` `` appear).
- **C.** wrap every value and detail in a code span. Renders verbatim in monospace; the whole
  column looks like code.

**Answer:**
A — escape `|` and `\` only (engineer, in chat: "go with your picks" — the recommended option).

## Notes

Calls I am making unless you say otherwise at the review gate. None needs an answer now.

- **Flag name:** `doctor.sh --markdown`, the name the issue's Q5 used. Any other argument is a
  usage error (exit 2, message on stderr); today arguments are silently ignored, and
  `codeo-init.sh` passes none.
- **Doctor in table mode** prints the table only: no heading and no summary line. The skill still
  says so when the script exits non-zero.
- **Meta's layout:** heading (today's wording, a plain line), a blank line, the late warning when
  there is one (today's wording, moved from between the facts to above the table), the table, a
  blank line, the note.
- **The note:** today's first sentence with the stale list cut — `This is a snapshot taken when
  the container was created, not a live reading.` and, for a late record, `This is a snapshot
  taken when the record was written, after the container was created, not a live reading.`
- **Column widths:** none. Rows are `| a | b | c |` with a `|---|---|---|` separator and no
  padding; the chat renders the widths.
- **One pull request.** The change is small and both halves share the escaping helper.
- **Documentation the change moves:** `docs/skills.md` (`## doctor`, `## meta`), `README.md` (the
  host-record paragraph and the first line of *Checks from /codeo:doctor*), the header comments of
  both scripts, and a `changelog.d/243.md` fragment.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-11-29-meta-doctor-tables-243.md` (approved by the engineer; unstaged until they commit it) |
| Shape | A plan under `docs/plans/`; no reference doc, since nothing here is a standing decision |
| Tasks | 6: `lib/mdcell.sh` helper · `meta.sh` table · `doctor.sh --markdown` · skill passes the flag · docs and changelog · whole-suite run |

**Decisions.** `doctor.sh --markdown` is opt-in, so the plain `ok|fail` lines and `codeo-init.sh` stay as they are. The escaping helper is a new `lib/mdcell.sh`, sourced by both scripts. Q1: `Captured` is the first of 13 meta rows. Q2: the stale marker is `⚠️`. Q3: only `|` and `\` are escaped, and newlines become spaces. An unknown `doctor.sh` argument exits 2. The snapshot note keeps a short key for the marker.

**Rejected.** Table by default for doctor (breaks its other readers); `--plain` for the wizard; inline escaping in each script; sourcing `lib/env.sh` in `meta.sh`; escaping every Markdown character; code-span cells.

**Documentation moved.** `docs/skills.md` (`## doctor`, `## meta`), `README.md` (host-record paragraph, first line of *Checks from /codeo:doctor*), `.devcontainer/README.md` line 256, and `changelog.d/243.md`. No wiki module.

**Intake questions resolved here.** The one open item from `init.md`: wording, marker and widths are settled (Q2, Notes: no padding).

### Footprint

```
files:      scripts/meta.sh, scripts/doctor.sh, lib/mdcell.sh, skills/doctor/SKILL.md, tests/mdcell.test.sh, tests/meta.test.sh, tests/doctor.test.sh, tests/meta-skill.test.sh, docs/skills.md, README.md, .devcontainer/README.md, changelog.d/243.md, docs/plans/2026-11-29-meta-doctor-tables-243.md
wiki:       none
exclusive:  skill:doctor, skill:meta
sequenced:  none
```

## Log

- 2026-11-29 — Q1-Q3 raised · cost: 1m · fable-5-2 84k in + 651k cached / 6k out
- 2026-11-29 — planned: docs/plans/2026-11-29-meta-doctor-tables-243.md · cost: 47m · fable-5-2 93k in + 984k cached / 9k out · sonnet-5-5 126k in + 1.1M cached / 20k out · the optional `engineering` skills were not used (no technology choice or new component to structure)
