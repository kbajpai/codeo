# Issue #243 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/243 |
| Branch | `feat/243-show-codeo-meta-s-host` |
| Updated | 2026-11-29 |

## Where this stands

Round 1. The code, tests and docs the change touches are read; nothing is drafted yet. Three
questions decide what the tables look like (Q1-Q3). The smaller calls are listed under `## Notes`
as proposals, to be corrected at the review gate. No other workflow is in flight, so there is no
overlap question yet.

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

### Q2 — What marks a row as likely stale?

**Why it matters:** it is the cell text `meta.sh` prints for Host OS, Engine, LAN IP and Wi-Fi,
and what `tests/meta.test.sh` pins. The other nine rows get an empty cell either way.
**Options:** `⚠️`, as in the issue's example (my recommendation: it matches the ✅/❌ you chose for
doctor) · the word `yes` · something else you name.

**Answer:**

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

_Pending — written at the hand-off._

## Log

- 2026-11-29 — Q1-Q3 raised · cost: 1m · fable-5-2 84k in + 651k cached / 6k out
