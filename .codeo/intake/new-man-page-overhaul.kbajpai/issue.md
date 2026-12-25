# Issue #new — issue

| | |
|---|---|
| Issue | not filed yet |
| Branch | none |
| Updated | 2026-12-25 |

## Where this stands

The request for a `codeo(1)` man page overhaul was checked against `087a6b95` (v1.9.0). No open issue covers it;
#415 and #526 are closed. The problem is real. Q1 and Q2 are open; the draft follows once they are answered.

## Questions

### Q1 — How clean must `mandoc -T lint` be?

**Why it matters:** the request asks for zero warnings/errors. The page already has none: `mandoc -T lint -W warning`
prints nothing and exits 0. Plain `-T lint` prints 152 lines, all `STYLE: input text line longer than 80 bytes`, and
exits 1. Clearing those means rewrapping the source of nearly every entry, and tests that look for a phrase on one
source line would need care.
**Options:** (a) zero output from plain `-T lint`, STYLE included; the prose is being rewritten anyway
(recommended) · (b) zero at warning level and above, which already holds, so the criterion only guards it.

**Answer:**

### Q2 — May this issue correct the `codeo help` texts too?

**Why it matters:** the help texts have the same gaps as the page. `--worktree`, `--runtime`, `--host` and `--caps`
are in no command's help `OPTIONS`, and `serve --help` also describes `pool.conf` as four fields.
`tests/manpage.test.sh` checks the page against the help `OPTIONS`, which is why it passes today. The request wants
help and page to agree, but puts changes to stdout contracts out of scope, and help is printed on stdout.
**Options:** (a) yes, wording and missing entries in help texts are in scope; behaviour, flags and exit codes are not
(recommended) · (b) no, only `codeo.1` changes, and the help gaps become a follow-up issue.

**Answer:**

## Notes

Corrections to the request, to carry into the draft unless the engineer objects:

- `containers.sh --stamp --force --check` is a usage error: `--stamp` takes no other option. The order is
  `tools/man-embed.sh`, `containers.sh --stamp`, `containers.sh --force`, then `--check`.
- The `codeo serve hosts` columns in the page already match the code. Only the `pool.conf` line is stale: the code
  accepts an optional fifth field, `caps=<c1,c2>`.
- `EXAMPLES` already has `codeo list --verbose`; the other missing examples are missing as described.
- The unescaped hyphens are real, but `mandoc` renders them as ASCII. The typographic hyphen is a `groff` matter, and
  `groff` is not installed in this container, so that rendering was not reproduced.

The two open questions in the request (one page or several; new test guards) were addressed to `/codeo:plan` and go
into the draft as they are.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-25 — Q1-Q2 raised · cost: codeo 1.9.0 · 1m · opus-5-6 103k in + 420k cached / 7k out
