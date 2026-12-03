# Issue #262 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/262 |
| Branch | `feat/262-add-codeo-update-dry-run` |
| Updated | 2026-12-03 |

## Where this stands

Q1-Q4 are answered (Q1: #260 folded in and closed; Q2-Q4: the recommendations). The plan is drafted in `.codeo/262/plan-draft.md` and waits for the engineer's approval; nothing is written under `docs/plans/` yet.

## Questions

### Q1 — #260 has not landed and nobody has started it. Build the flag on today's `codeo update`, or wait for #260?

**Why it matters:** the issue says "Depends on #260". #260 is open, has no branch and no pull request. It rewrites `cmd_update` almost entirely: downloads come from the highest release tag instead of `main`, the output becomes `Get:N`/`Hit:N` lines with a `codeo vA → vB` summary, `--version`, `-q` and `--color` arrive, and files are staged and swapped once. Today's `cmd_update` takes no argument at all, downloads from `main`, and already compares each download with its installed copy (`cmp`) when the version is the same. So the flag can be built now, but what "behind" means and what the listing looks like both differ between the two bases.

**Options:**

- **A. Build on today's `cmd_update` now (my recommendation, given this workflow is already started).** The check becomes a small function of its own: download into the temporary directory as now, compare each file with its installed copy, print the listing, remove the temporary directory, exit. It sits before the install half and shares none of it, so #260 can keep it and change only where the downloads come from and how the lines are spelled. Cost: #260 has to carry the flag through its rewrite, and the listing's wording changes once more when #260 lands. "Behind" means behind `main`, as `update` itself does today.
- **B. Sequence after #260.** Stash this workflow (`/codeo:close` parks it, back to Ready), do #260 first, and plan this on the result. The flag is then written once, in `Get`/`Hit` terms, against release tags. Cost: #262 waits for a medium-sized change nobody has begun.
- **C. Fold this into #260.** Abandon this workflow and add the three criteria to #260. One change to `cmd_update` instead of two; #260 gets bigger, and its issue lists `--dry-run`/`--check` as out of scope, so its text would need editing.

**Answer:**
C. Fold #260 into this issue. #260's requirements and acceptance criteria are planned and built here, together with `--dry-run`/`--check`, and #260 was closed as done with a comment saying so. (Engineer, 2026-12-03: "Fold #260 into this mark #260 done with the comment"; recorded by the skill.)

### Q2 — Which exit code means "an update is available"?

**Why it matters:** the issue says "exits non-zero when an update is available". `codeo` already uses 1 for an error and 2 for a usage error (130 and 143 for signals), and the man page documents them. If "behind" is 1, a script cannot tell "an update is available" from "the check could not run" (no network, a download that is not a script), which is the one thing a caller of `--check` in a script or a prompt needs to tell apart.

**Options:**

- **A. 100 (my recommendation).** It is what `dnf check-update` returns for the same answer, and it is clear of 1, 2, 130 and 143. A failed check stays 1.
- **B. 1.** Simplest to state; a failed check and "behind" are then the same to a caller, and only stderr tells them apart.
- **C. Another number you prefer** (say 10).

**Answer:**
A. Exit 100 means an update is available; a failed check stays 1. (Engineer, 2026-12-03: "Go with your recommendations"; recorded by the skill.)

### Q3 — What counts as "behind": a different version only, or any file that differs?

**Why it matters:** today `update` can find the same `CODEO_VERSION` with different files (it prints `same version; the files differ from the installed ones`), because `main` moves between releases. The man page is the awkward file: it may fail to download (a note today, never a failure), or may not be installed at all.

**Options:**

- **A. Any file that would change (my recommendation).** `--check` lists each of the five scripts and the man page whose download differs from the installed copy, or that is not installed, and exits non-zero when the list is not empty, whatever the two versions say. Exit 0 means a real `update` would change nothing. A man page that cannot be downloaded stays one stderr note, is not listed, and does not by itself make the exit non-zero. Without `cmp` on the host the check cannot compare, so it stops with an error (exit 1) and does not guess.
- **B. Version only.** Non-zero only when `CODEO_VERSION` differs; same version with differing files exits 0 and says so in a line. Matches "the version change" in the issue most literally, but exit 0 would then not mean "nothing would change".

**Answer:**
A. Any file that would change, whatever the versions say; no `cmp` on the host is an error (exit 1). (Engineer, 2026-12-03: "Go with your recommendations"; recorded by the skill.)

### Q4 — Is this the output you want, and are the two flags exact synonyms?

**Why it matters:** the issue names two spellings and says the listing is "like `apt list --upgradable`". I propose the two are the same flag (either one, both together harmless, any other argument still a usage error, exit 2), and that the listing goes to stdout so it can be piped. The sketch is on today's base (Q1 A); under Q1 B the lines would be #260's `Get`/`Hit` lines.

Behind:

```
$ codeo update --check
version: 1.0.13 -> 1.0.14
would update codeo-container.sh
would update codeo-host.sh
would update codeo
would install codeo.1
3 of 5 scripts and the man page would change; run codeo update
$ echo $?
100
```

Current:

```
$ codeo update --check
version: 1.0.14 (same version; the files are identical to the installed ones)
codeo is up to date
$ echo $?
0
```

**Options:** as sketched · as sketched with changes you name · list every file, with `unchanged` for the ones that would not change.

**Answer:**
As sketched; `--dry-run` and `--check` are exact synonyms. With #260 folded in, the listing uses #260's `Get`/`Hit` lines and summary, and `--check` says `Would get` in place of `Get` (the plan spells it out). (Engineer, 2026-12-03: "Go with your recommendations"; recorded by the skill.)

## Notes

- 2026-12-03 — #260 is open with no branch and no pull request (checked with `gh issue view 260`); see Q1.
- 2026-12-03 — the other workflows in flight (#257, #263, #264) are all at `init` with no changed files, so none has a footprint to compare yet. #264 ("one `codeo update` should install the man page") and #263 (completions) are likely to touch `.devcontainer/codeo` too; the overlap check runs once this plan has a footprint.
- 2026-12-03 — later work, no issue yet: `ensure_home` and the other `raw_base` callers still download a missing script from `main`, while `codeo update` now follows release tags; the same skew family as #259. File with `/codeo:issue` once this plan ships.
- 2026-12-03 — #260 was closed as done with a comment that it is folded into #262 (Q1); close of #262 should reference both.


### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, tests/codeo-command.test.sh, tests/manpage.test.sh, docs/updating.md, docs/setting-up.md, docs/container-templates.md, changelog.d/262.md, docs/plans/2026-12-03-update-release-tags-and-check-262.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-03 — Q1-Q4 raised · cost: codeo 1.0.14 · 1m · fable-5-2 71k in + 527k cached / 6k out
