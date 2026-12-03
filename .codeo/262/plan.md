# Issue #262 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/262 |
| Branch | `feat/262-add-codeo-update-dry-run` |
| Updated | 2026-12-03 |

## Where this stands

Round 3, a send-back from `qc.md` round 2 (F10), answered by Q9 A and written as Task 7 of the plan file. All questions (Q1-Q9) are answered. Next is `/codeo:implement`.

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

### Q5 — #257 plans edits to two pages this plan also edits (`glob:.devcontainer/README.md`, `glob:docs/container-templates.md`). How do you want to handle it?

**Why it matters:** #257 (branch `docs/257-correct-wording-leftovers-239-243`, assignee kbajpai, step `plan`, waiting on `/codeo:implement`) corrects wording in the same two pages; its changed files so far are only its plan. Both edits are small, localised sentences (mine: the `codeo update` paragraph and the `CODEO_RAW_URL` sentences), so a clean merge is likely, but whichever merges second may need a textual rebase.
**Overlaps:** `glob:.devcontainer/README.md`, `glob:docs/container-templates.md` with #257.
**Options:** proceed and coordinate (my recommendation: the edits touch different paragraphs) · sequence after #257 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Q5 - Proceed & Coordinate"; recorded by the skill.)

### Q6 — #263 (shell completions) plans edits to the same command, man page, manifest, tests and docs as this plan. How do you want to handle it?

**Why it matters:** #263 (branch `feat/263-ship-bash-zsh-completions-codeo`, assignee kbajpai, step `init`, waiting on `/codeo:plan`) plans edits to 11 of the files this plan edits: `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:templates/containers.manifest`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:.devcontainer/README.md`, `glob:tests/codeo-command.test.sh`, `glob:tests/manpage.test.sh`, `glob:docs/updating.md`, `glob:docs/setting-up.md`, `glob:docs/container-templates.md`. Mine rewrites `cmd_update` and its help; completions will most likely add a `completion` command and complete `update`'s new flags, so the two meet at the `update` help text and flag list, and both bump the manifest's revisions (a certain conflict on `templates/containers.manifest`, resolved by re-running `containers.sh --stamp`). #263 has no changed files yet. Completing `update`'s flags depends on this plan's flags, which favours this plan going first.
**Overlaps:** the eleven globs above, with #263.
**Options:** sequence after #263 · proceed and coordinate (my recommendation: this plan merges first; #263 completes `--check`, `--dry-run`, `--version`, `-q`, `--color` once they exist, and both re-run `containers.sh --stamp` on rebase) · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Q6 - Proceed & Coordinate"; recorded by the skill.)

### Q7 — #264 (man page on the first update) now has a plan footprint that overlaps this one. How do you want to handle it?

**Why it matters:** #264 (branch `fix/264-one-codeo-update-should-install`, assignee kbajpai, step `init`, waiting on its own plan.md Q4-Q6) plans to edit `glob:.devcontainer/README.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:docs/updating.md`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1` and `glob:tests/codeo-command.test.sh`, and adds `tools/man-embed.sh` and edits `tools/release.sh`, so the man page is carried in the script itself. That is the same `cmd_update` this plan rewrites, and the man-page download, checksum and install steps in Tasks 2-3 are exactly what its embedding changes. Its footprint already records `beside #262`. Whichever merges second rebases `cmd_update`'s man-page handling by hand; `templates/containers.manifest` conflicts are resolved by re-running `containers.sh --stamp`. The README sentence "run `codeo update` a second time" stays for #264 to remove, as this plan's Global Constraints say.
**Overlaps:** the eight globs above, with #264.
**Options:** proceed and coordinate (my recommendation, and what #264 already recorded: this plan merges first, since #264's embedding has to sit on the verified, staged man-page path it creates) · sequence after #264 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Proceed & Coordinate"; recorded by the skill.)

### Q8 — The corrected footprint now lists `tests/codeo-help.test.sh`, which #263 also changes (`glob:tests/codeo-help.test.sh`). How do you want to handle it?

**Why it matters:** round 2 adds `tests/codeo-help.test.sh` to `files:` (the branch changes one line of it), and `overlap.sh` then prints `glob:tests/codeo-help.test.sh` against #263 (branch `feat/263-ship-bash-zsh-completions-codeo`, assignee kbajpai, step `qc`). This is the same pair `implement.md` Q2 already put to the engineer by path; it is repeated here only so the footprint's token is on record in this dossier.
**Overlaps:** `glob:tests/codeo-help.test.sh` with #263.
**Options:** proceed and coordinate · sequence after #263 · re-scope.

**Answer:**
Proceed and coordinate, as already answered for this same path and workflow in `implement.md` Q2 (Engineer, 2026-12-03: "Go with your picks", the recommended option there; recorded by the skill, not asked again).

### Q9 — What should `codeo update` follow in a project that adopted codeo: its base branch as before, its own release tags, or something else?

**Why it matters:** `qc.md` round 2 sent the change back on F10. The command is a template rendered per project (`scripts/containers.sh` fills `@REPO_SLUG@` with the adopting project's `owner/repo`), and Task 1 made `codeo update` read the highest `vX.Y.Z` tag of `@REPO_SLUG@`. In codeo's own repository that is the codeo release, as intended. In an adopted project it is that project's repository: one with no `vX.Y.Z` tag now fails with `cannot read the releases: no release tag found`, where before this branch it downloaded its rendered files from its base branch; one that tags its own application `vX.Y.Z` installs whatever `.devcontainer/codeo` that tag holds, and "v3.2.0" of the application is printed as the codeo version line's source. The plan never decided this. An adopted project's files must come from its own repository either way: codeo's own copies carry codeo's codename and repository, so "always codeo's tags" is not an option.
**Options:**
- **A (recommended) — base branch for adopted projects, release tags for codeo itself.** The render decides: in codeo's own repository the command follows release tags (everything built so far); anywhere else it downloads from `@BASE_BRANCH@` as it did before this branch, with `--check`, the staged all-or-nothing install, the apt-style output and `-q`/`--color` all working the same. `--version <tag>` is a usage error there ("this project does not publish codeo releases"). An adopted project has no `SHA256SUMS` unless it commits one, so the "no SHA256SUMS" note is not printed in base-branch mode (it would print on every update); a `SHA256SUMS` that is present is still enforced. Cost: one more render-time switch in the template, two more test cases, and the docs say which mode a project is in. No adopter breaks.
- **B — tags when the project has any, base branch when it has none.** Looks automatic, but a project that tags its application `vX.Y.Z` silently gets that tag's (usually stale) command, which is the worse half of F10. Not recommended.
- **C — adopted projects must publish `vX.Y.Z` tags.** Keeps one code path, but every existing adopter's `codeo update` fails until it tags, and codeo's version numbers and the project's own collide in one tag namespace. Not recommended.

**Answer:**
Option A, as recommended (Engineer, 2026-12-03: "Go with (a) & then /codeo:implement"): base branch for adopted projects, release tags for codeo itself.

## Notes


- 2026-12-03 — #260 is open with no branch and no pull request (checked with `gh issue view 260`); see Q1.
- 2026-12-03 — the other workflows in flight (#257, #263, #264) are all at `init` with no changed files, so none has a footprint to compare yet. #264 ("one `codeo update` should install the man page") and #263 (completions) are likely to touch `.devcontainer/codeo` too; the overlap check runs once this plan has a footprint.
- 2026-12-03 — later work, no issue yet: `ensure_home` and the other `raw_base` callers still download a missing script from `main`, while `codeo update` now follows release tags; the same skew family as #259. File with `/codeo:issue` once this plan ships.
- 2026-12-03 — #260 was closed as done with a comment that it is folded into #262 (Q1); close of #262 should reference both.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-03-update-release-tags-and-check-262.md` (unstaged; commit it before `/codeo:implement`) |
| Shape | an executable plan under `docs/plans/`, six checkbox tasks, each with its own proof (`bash tests/run.sh <pattern>` ends `all cases passed`); no separate reference doc |

**Decisions.**
- Q1: #260 is folded into this issue and was closed as done with a comment saying so. The plan builds both: release-tag downloads, `--version`, `SHA256SUMS` verification, all-or-nothing install with rollback, apt-style output, `-q`, colour, and `--check`/`--dry-run`.
- Q2: exit 100 means an update is available; a failed check is 1.
- Q3: "behind" means any file would change, whatever the versions say; a host with no `cmp` is an error.
- Q4: `--dry-run` and `--check` are exact synonyms; listing is `Would get`/`Hit` lines, a `Would fetch` summary, `codeo vA → vB`, then `N files would change; run codeo update`.
- Q5-Q7: proceed and coordinate with #257, #263 and #264. This plan merges first; #263 completes the new flags afterwards and #264 embeds the man page on the verified path; each rebase re-runs `containers.sh --stamp`.

**Rejected.** Building on today's `main`-based `update` and leaving #260 apart (Q1 A); waiting for #260 (Q1 B); exit 1 for "behind" (Q2 B); version-only "behind" (Q3 B). Eight calls of the plan's own are listed under its Global Constraints for the engineer to check, among them `--version` with `CODEO_RAW_URL` being a usage error, `-q` silencing notes, and a host ahead of the latest release being moved back to it.

**Documentation the plan changes.** `.devcontainer/README.md`, `docs/updating.md`, `docs/setting-up.md`, `docs/container-templates.md`, the man page template, the command's own help, and a `changelog.d/262.md` fragment. The root `README.md` is not changed (its row stays accurate). The "run `codeo update` a second time" sentence stays for #264 to remove.

**Intake questions resolved.** `init.md` left open whether #260 had landed: it had not, and Q1 folded it in.

**Later work.** `ensure_home` and the other `raw_base` callers still download from `main`; recorded under `## Notes` for `/codeo:triage`, to be filed with `/codeo:issue`.

### Round 2

2026-12-03
(send-back from implement.md round 1)

A footprint-only round: `implement.md` Q4 found that the branch changes `tests/codeo-help.test.sh` (one line: the `update` entry's expected ENVIRONMENT list gains `CODEO_REPO_URL`), which round 1's footprint did not list. `files:` now carries it, and `overlap.sh --outside 262` prints nothing. The plan file, `docs/plans/2026-12-03-update-release-tags-and-check-262.md`, is unchanged: no task, decision or documentation page moved. The one overlap the added path produces, `glob:tests/codeo-help.test.sh` with #263, was already answered (`implement.md` Q2) and is on record here as Q8. Overlaps with #201 and #273 are answered in `implement.md` Q1 and Q3. No exclusive resource, no lease.


### Round 3

2026-12-03
(send-back from qc.md round 2)

`qc.md` round 2 found F10: `upd_resolve` reads the highest `vX.Y.Z` tag of `@REPO_SLUG@`, and the template is rendered per project, so an adopted project's `codeo update` looked for release tags in its own repository. This round adds Task 7 to the plan file (nothing in Tasks 1-6 changed) and decides what an adopted project follows.

- Q9 A: codeo's own repository follows release tags; an adopted project downloads from its base branch as before this plan, with `--check`, the staged install, the apt-style output, `-q` and `--color` the same, `--version` refused (exit 2), and no "no SHA256SUMS" note (a `SHA256SUMS` that is served is still enforced). Rejected: B (tags when the project has any, which installs a stale command for a project that tags its own app) and C (every adopter must tag).
- Task 7 also carries the three small findings QC routed to `/codeo:implement`: F11 (completions are written on a current host when missing or different, and only then), F12 (the README command table row regains `codeo completion bash|zsh`), F13 (the documented output and `changelog.d/262.md` say what a real update prints for completions).
- My calls, listed under the plan's Global Constraints for the engineer to check: the mode is read from the rendered `@CODENAME@` (the template may not carry a literal owner or repository name); no SHA256SUMS note in branch mode; a current host prints nothing about completions that are already identical.
- F14-F16 stay non-blocking later work for `/codeo:triage`.

**Documentation the round changes:** `.devcontainer/README.md`, `docs/updating.md`, `docs/container-templates.md`, the man page template, the help text and `changelog.d/262.md`, all already in the footprint.

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, tests/codeo-command.test.sh, tests/manpage.test.sh, tests/codeo-help.test.sh, docs/updating.md, docs/setting-up.md, docs/container-templates.md, changelog.d/262.md, docs/plans/2026-12-03-update-release-tags-and-check-262.md
wiki:       none
exclusive:  none
sequenced:  beside #257 — both edit .devcontainer/README.md and docs/container-templates.md, in different paragraphs (Q5); beside #263 — both edit the codeo template, its man page, the manifest, the tests and the docs; this plan merges first and #263 completes the new update flags and re-runs containers.sh --stamp on rebase (Q6); beside #264 — both rewrite the man-page handling in cmd_update and edit the template, man page, manifest, tests and docs; this plan merges first and #264 embeds the man page on top of the verified, staged path (Q7); beside #263 — tests/codeo-help.test.sh, one line each side (Q8)
```

## Log

- 2026-12-03 — Q1-Q4 raised · cost: codeo 1.0.14 · 1m · fable-5-2 71k in + 527k cached / 6k out
- 2026-12-03 — Q5-Q6 raised (overlap with #257, #263); plan approved · cost: codeo 1.0.14 · 14m · fable-5-2 74k in + 622k cached / 6k out · sonnet-5-5 135k in + 2.1M cached / 31k out
- 2026-12-03 — Q5-Q6 answered; Q7 raised (overlap with #264) · cost: codeo 1.0.14 · 16m · fable-5-2 74k in + 622k cached / 6k out · sonnet-5-5 141k in + 3M cached / 36k out
- 2026-12-03 — planned: docs/plans/2026-12-03-update-release-tags-and-check-262.md · cost: codeo 1.0.14 · 17m · fable-5-2 74k in + 622k cached / 6k out · sonnet-5-5 144k in + 3.5M cached / 37k out
- 2026-12-03 — planned: docs/plans/2026-12-03-update-release-tags-and-check-262.md (round 2, footprint only; brainstorming and writing-plans not run: no design or task changed) · cost: codeo 1.0.14 · 1m · fable-5-2 327k in + 1.4M cached / 5k out
- 2026-12-03 — round 3 (send-back from qc.md round 2): Q9 raised (what an adopted project's update follows) · cost: codeo 1.0.14 · 1m · fable-5-2 151k in + 530k cached / 3k out
- 2026-12-03 — Q9 answered A; planned: docs/plans/2026-12-03-update-release-tags-and-check-262.md (round 3: Task 7 added; brainstorming's questions were Q9) · cost: codeo 1.0.14 · 7m · fable-5-2 153k in + 704k cached / 4k out · sonnet-5-5 168k in + 1.5M cached / 9k out
