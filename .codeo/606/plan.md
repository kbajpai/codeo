# Issue #606 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/606 |
| Branch | `docs/606-review-overhaul-codeo-1-man` |
| Updated | 2026-12-25 |

## Where this stands

Planned. The approved plan is at `docs/plans/2026-12-25-man-page-overhaul-606.md`, left unstaged for the engineer to
review and commit. Next: `/codeo:implement`. No open questions.

## Questions

### Q1 — One page, or separate pages for `gate` and `serve`?

**Why it matters:** this is the first question intake left open. One page keeps `tools/man-embed.sh`, the single
embedded heredoc, `codeo update`'s eight-file download and `SHA256SUMS` as they are; the plan is then a rewrite of
one file plus tests. Separate pages (`codeo-gate(1)`, `codeo-serve(1)`) mean a second and third embed block, more
files for `codeo update` and `install.sh` to fetch, verify and install, and new `containers.sh` template entries.
That changes what `codeo update` downloads, which the issue puts out of scope.
**Options:** (a) one page, `COMMANDS` grouped with `.SS` subsections (recommended) · (b) split `gate` and `serve`
into their own pages, and widen the issue's scope to cover the installer and updater.

**Answer:**
Given in chat, 2026-12-25: One page (`codeo.1`) organized with `.SS` subsections.

### Q2 — Which new guards go into `tests/manpage.test.sh`?

**Why it matters:** the second question intake left open. Today the test compares the page's `OPTIONS` with the
help `OPTIONS`, so a flag missing from both passes. Each guard below is one more test case written before the
page is changed; leaving one out means that property is checked once by hand and can drift again.
**Options:** any subset of
(a) every `--flag` in a `COMMANDS` synopsis line has an `OPTIONS` entry, and no flag has two;
(b) every `--flag` in each help `SYNOPSIS` is in that help's `OPTIONS` (this is what makes completions offer it);
(c) no unescaped `-` in a flag or in a filename set in bold, and no non-ASCII byte in the page;
(d) `mandoc -T lint` prints nothing for both pages, skipped with a notice where `mandoc` is absent;
(e) `COMMANDS` has `.SS` subsections and every command sits under one.
I recommend all five.

**Answer:**
Given in chat, 2026-12-25: All five guards (a, b, c, d, e) in `tests/manpage.test.sh`.

### Q3 — May the long entries lose detail, or only be reorganised?

**Why it matters:** `update` (about 70 source lines), `go`, `list`, `serve` and the `CODEO_OWNER` and `GH_TOKEN`
entries are what make the page hard to scan. Reorganising keeps every sentence's fact and splits it into tagged
paragraphs and `.SS` blocks; the page stays about as long. Condensing would cut edge-case detail (the 401/403
token retry, the interrupt-during-move rules, the keychain cases) down to a line each and point to the Markdown
docs, giving a much shorter page, but an adopter's project does not have codeo's `docs/`, and several existing
test cases pin those phrases.
**Options:** (a) reorganise and tighten wording, drop no fact (recommended) · (b) condense, and name which
entries may lose detail.

**Answer:**
Given in chat, 2026-12-25: (a) — reorganise and tighten wording, drop no fact.

### Q4 — Do internal flags get documented?

**Why it matters:** the first acceptance criterion says every flag. The code accepts two that no text mentions:
`--print-path` on `codeo open` and `codeo shell` (the pool uses it to resolve a remote worktree path) and
`--pool-rows` on `codeo list` (a controller runs it on each worker). The page already lists the internal `serve`
verbs with "None of them is run by hand".
**Options:** (a) name both in the page the same way, one sentence each marked internal, and keep them out of the
help `OPTIONS` so Tab does not offer them (recommended) · (b) leave them undocumented and read the criterion as
"every flag a person types" · (c) document them in help `OPTIONS` too.

**Answer:**
Given in chat, 2026-12-25: (a) — document `--print-path` and `--pool-rows` in one sentence each marked internal in `codeo.1`, and keep them out of help `OPTIONS` so Tab completion does not offer them.

### Q5 — How is "renders cleanly on Linux" proved without `groff`?

**Why it matters:** the dev container has `mandoc` only; a stock Linux host renders with `groff` through
`man-db`, and the unescaped-hyphen problem only shows there. Adding `groff` to `.devcontainer/Dockerfile` makes
the test able to render with both, but grows the dev image and needs a rebuild of every container. Without it,
the plan proves the 80-column render with `mandoc -T ascii -O width=80` here, relies on guard (c) of Q2 to rule
the hyphen problem out by construction, and leaves the `groff` render as one manual check you run on a Linux host.
**Options:** (a) no `groff` in the image; `mandoc` here, the `mac` suite on macOS, one manual `man -l` check on a
Linux host (recommended) · (b) add `groff` to the dev image and render with both in the test.

**Answer:**
Given in chat, 2026-12-25: (a) — no `groff` in the dev image; prove with `mandoc` in the container, `mac-check` on macOS, and a manual `man -l` check on Linux.

## Notes

- 2026-12-25 — the engineer also wrote: "The `.SS` grouping, `OPTIONS` ordering, and extra accuracy fixes in Notes all look good."

Calls I am making unless an answer above or a note from you says otherwise:

- One pull request. The page, the embedded copy, the help texts and the tests only pass their checks together.
- Output is a plan under `docs/plans/`, no separate reference doc: nothing here is a standing design decision.
- `.SS` groups for `COMMANDS`: Workspaces (`home`, `issue`, `go`, `shell`, `open`, `list`, `rm`, `done`) ·
  Settings (`default`, `engine`, `project`) · Host service and pool (`serve`) · Merge queue (`gate`) ·
  Maintenance (`update`, `completion`, `help`).
- `OPTIONS` sorted: global options first, then alphabetical, each naming the commands it applies to. The `gate`
  subcommand rows move from `OPTIONS` to the `gate` entry.
- The top-level `.SH` list stays as `case_sections_in_order` pins it.

Found while reading, to be fixed by the plan as part of the accuracy pass:

- `--worktree` and `--runtime` are accepted by `issue`, `shell`, `open`, `rm`, `go` and `done`; `--host` and
  `--caps` by `issue` and `go`; `serve add` takes `--caps`. None is in any help `SYNOPSIS` or `OPTIONS`.
- `codeo update` now fetches `codeo-worktree.sh` as well; the page says "its six scripts" and "the eight files",
  and `FILES` and `SEE ALSO` do not name it. The plan's first task counts what the code downloads.
- `FILES` lacks `projects.json`, `gate.json`, `pool.conf` as its own entry and the worktree root.
- Unescaped hyphens are in `${XDG_DATA_HOME:-...}`, `codeo-container.sh` and the other script names, `apt-style`,
  `read-only`, `single-host`, `per-owner` and `gh auth token --hostname`.
- The help `NAME` line and overview say "dev container or an sbx sandbox"; `open`'s help still says
  `/workspaces/codeo-N` where the page uses the codename placeholder.

Corrections found while drafting:

- An earlier note here is wrong: `codeo update` does not fetch `codeo-worktree.sh`. It downloads six scripts, so
  "six scripts" and "eight files" are right. The page still needs the script in `FILES` and `SEE ALSO`.
- English compounds in prose (`read-only`, `per-owner`) are not roff hygiene problems and keep a plain `-`.
- `case_every_flag_is_described` in `tests/manpage.test.sh` extracts no flags (its `sed` order), so it has been
  passing without checking anything. The draft fixes it in Task 2.
- Found, out of scope, to file later (`/codeo:issue` is refused in this checkout): `codeo update` never refreshes an
  installed `codeo-worktree.sh`, which is downloaded only when missing, so a host keeps the first copy it got.

## Outcome

Plan: `docs/plans/2026-12-25-man-page-overhaul-606.md` (a scoped implementation plan, approved as drafted on
2026-12-25; no separate reference doc).

Decisions:

- One page with `.SS` subsections; separate `gate` and `serve` pages rejected (Q1).
- All five guards in `tests/manpage.test.sh` (Q2).
- Reorganise and tighten, drop no fact; condensing rejected (Q3).
- `--print-path` and `--pool-rows` get one internal sentence each in the page and stay out of help and completion (Q4).
- No `groff` in the dev image; `mandoc` in the container, `mac-check`, and a manual render check by the engineer on
  Linux and macOS (Q5).
- Order: help texts and completions, then page structure, content, roff hygiene, changelog and checks, manual look.

Documentation pages changed under `docs/`: none.

Intake questions resolved here: one page or several (Q1); which new test guards (Q2).

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, .devcontainer/codeo, .devcontainer/codeo.1, templates/containers.manifest, tests/manpage.test.sh, tests/completion.test.sh, tests/codeo-help.test.sh, tests/codeo-command*.test.sh, changelog.d/606.md, docs/plans/2026-12-25-man-page-overhaul-606.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — Q1-Q5 raised · cost: codeo 1.9.0 · 1m · fable-5-2 127k in + 1.1M cached / 6k out · time: model 1m12s · tools 0m03s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m15s · on linux-aarch64
- 2026-12-25 — Q1-Q5 answered, draft at the review gate (engineering skills not used: no new component or open technology choice) · cost: codeo 1.9.0 · 7m · fable-5-2 134k in + 1.6M cached / 11k out · sonnet-5-6 213k in + 1.4M cached / 21k out · time: model 4m12s · tools 0m08s · network 0m02s · engineer 2m31s · idle 0m00s · wall 6m53s · on linux-aarch64
- 2026-12-25 — planned: docs/plans/2026-12-25-man-page-overhaul-606.md (engineering skills not used: no new component or open technology choice; /codeo:issue refused in this checkout, one finding left under Notes) · cost: codeo 1.9.0 · 9m · fable-5-2 134k in + 1.6M cached / 11k out · sonnet-5-6 223k in + 2.8M cached / 26k out · time: model 4m38s · tools 0m10s · network 0m07s · engineer 3m37s · idle 0m00s · wall 8m32s · on linux-aarch64
