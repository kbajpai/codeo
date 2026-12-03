# Issue #264 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/264 |
| Branch | `fix/264-one-codeo-update-should-install` |
| Updated | 2026-12-03 |

## Where this stands

Plan approved and written to `docs/plans/2026-12-03-man-page-bootstrap-264.md` (unstaged); footprint committed. `overlap.sh` found overlaps with #257, #262 and #263, which have footprints now: Q4-Q6 are open. The outcome waits for them.

## Questions

### Q1 — The old `codeo` cannot be made to fetch the page during its own update. Which fix do you want?

**Why it matters:** a `codeo` from before #233 (v1.0.12 and older) runs its own `cmd_update` to the end. It downloads the five scripts with `curl`, moves them into place with `mv`, and exits. It never runs any file it downloaded: the new `codeo` replaces the old one by rename, so the running bash keeps reading the old file. Nothing we merge can add a sixth download to that run. So "one `update` installs it" can only mean: after one update, no second update is needed. The page then has to arrive the first time the *new* `codeo` runs.

**Options:**

- **A. The new `codeo` carries the man page inside itself and writes it when it is missing (my recommendation).** On any command, if `$HOME/.local/share/man/man1/codeo.1` does not exist, `codeo` writes its embedded copy there, silently, with no network call. After one update from an old `codeo`, the first `codeo` command of any kind (`codeo help`, `codeo list`) installs the page. Cost: `codeo` grows by about 6.6 KB (185 lines), and a test must keep the embedded copy identical to `.devcontainer/codeo.1`. A failure to write (no `HOME`, read-only directory) is silent and never fails the command.
- **B. The new `codeo` downloads the page when it is missing.** Same trigger, but a `curl` from the raw URL. No duplicated text. Cost: an ordinary command such as `codeo list` makes a network call, and offline it retries on every run unless a marker file stops it. After #260 it also has to pick the right release tag.
- **C. Leave the code alone and reword the docs.** Only installs from v1.0.12 and older are affected, and each needs the second update once. Close the first criterion as not achievable and keep one sentence about it.

Under A or B the first criterion would be tested as: run the update of a pre-#233 `codeo` once, then run one `codeo` command, and the page is there. Say so if that reading is not acceptable.

**Answer:**
A. The new `codeo` carries the man page and writes it when it is missing. Chosen by the engineer: "Go with your recommendations" (2026-12-03).

### Q2 — Under Q1 A or B: write the page only when it is missing, or whenever it differs from this `codeo`'s copy?

**Why it matters:** "only when missing" is the smallest change and fixes the issue. "Whenever it differs" (possible under A only, since it needs the copy at hand) also repairs a page whose download failed during an update, and keeps the page matching the installed `codeo`; but then a page someone edited by hand is overwritten on the next command, and `update`'s own man-page download becomes nearly redundant.

**Options:** only when missing (my recommendation) · whenever it differs · no preference, you pick.

**Answer:**
Only when missing. Chosen by the engineer: "Go with your recommendations".

### Q3 — #262 will change the same function. Proceed alongside it, or sequence?

**Why it matters:** #262 (`feat/262-add-codeo-update-dry-run`, assignee kbajpai, step `init`, waiting on its own plan.md Q1-Q4) adds `--dry-run`/`--check` to `cmd_update`. It has no footprint yet and its branch has changed nothing, so this is from its dossier, not from a script: it will change `.devcontainer/codeo`, `tests/codeo-command.test.sh`, `.devcontainer/codeo.1` and `docs/updating.md`, all of which this plan changes too. Under Q1 A this change sits in `main()` and a new function, not inside `cmd_update`, so the code conflict should be small; the doc paragraphs are the likelier collision. #260 (open, no branch) rewrites `cmd_update` and lists this fix as out of scope; nothing to sequence against until it starts.

**Options:** proceed and coordinate (my recommendation: this is the smaller change and can merge first) · sequence after #262 · re-scope.

**Answer:**
Proceed and coordinate. Chosen by the engineer: "Go with your recommendations".

### Q4 — #257 (`docs/257-correct-wording-leftovers-239-243`, kbajpai, step plan) shares `glob:.devcontainer/README.md` and `glob:CONTRIBUTING.md`. How do we proceed?

**Why it matters:** #257 corrects wording in docs. This plan edits `.devcontainer/README.md` at the `codeo update` paragraph (line ~116) and the `man codeo` paragraph (~184), and adds two sentences to `CONTRIBUTING.md`'s *Editing a container template*. Both are small text edits in places #257 may or may not touch; a conflict would be textual and resolved by hand. Nothing else overlaps.

**Options:** *proceed and coordinate* (my recommendation: whoever merges second rebases; no code is shared) · *sequence after #257* · *re-scope*.

**Answer:**

### Q5 — #262 (`feat/262-add-codeo-update-dry-run`, kbajpai, step init, waiting on its own Q5-Q6) shares eight paths. How do we proceed?

**Why it matters:** shared: `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:templates/containers.manifest`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:.devcontainer/README.md`, `glob:docs/updating.md`, `glob:tests/codeo-command.test.sh`. The rendered copies and the manifest are regenerated (`containers.sh --stamp`, `--force`), so those conflicts are mechanical. The real coupling is this plan's: from this change on, the template `codeo` holds a copy of `codeo.1`, so whichever branch edits `codeo.1` must run `bash tools/man-embed.sh` too. #262's branch does not have that tool until this merges; after it does, its rebase must run it (`tests/man-embed.test.sh` fails otherwise and says so). Nothing in this plan touches `cmd_update`.

**Options:** *proceed and coordinate* (my recommendation: this is the smaller change and can merge first; #262 then rebases, runs `bash tools/man-embed.sh`, `--stamp` and `--force`) · *sequence after #262* (then this plan is redone against its `codeo.1`) · *re-scope*.

**Answer:**

### Q6 — #263 (`feat/263-ship-bash-zsh-completions-codeo`, kbajpai, step init, waiting on `/codeo:plan`) shares ten paths. How do we proceed?

**Why it matters:** shared: `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:templates/containers.manifest`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:.devcontainer/README.md`, `glob:docs/quickstart.md`, `glob:docs/updating.md`, `glob:tests/codeo-command.test.sh`, `glob:tests/quickstart.test.sh`. Same coupling as Q5: completions will extend `codeo.1`, so that branch must run `bash tools/man-embed.sh` after this merges. It also edits `docs/quickstart.md` and `tests/quickstart.test.sh`, where this plan removes the "second time" sentence and adds one case; those hunks are separate.

**Options:** *proceed and coordinate* (my recommendation, as Q5) · *sequence after #263* · *re-scope*.

**Answer:**

## Notes

- 2026-12-03 — the "run it a second time" sentence is no longer in `README.md` (#261 moved it). It is in `docs/updating.md`, `docs/quickstart.md` and `.devcontainer/README.md`; the plan removes it from all three. The CHANGELOG entry for #233 that mentions running update twice is history and stays.
- 2026-12-03 — `.devcontainer/codeo` has a template copy and a checksum in `templates/containers.manifest` (#259); a change to it moves both.
- 2026-12-03 — #257 and #263 are at `init` with no footprint and no changed files. #263 (completions) may touch `install.sh` and `cmd_update`; nothing to compare yet.
- 2026-12-03 — `superpowers:brainstorming` ran before these questions; its questions are asked here, not in the conversation.
- 2026-12-03 — the draft adds three calls of mine for the engineer to check: the embedded page omits the stamp line; the end-to-end test uses a frozen v1.0.12 `codeo` fixture; `update` skips the bootstrap. Also new in the plan: `tools/man-embed.sh` and a `release.sh prepare` step, so the embedded copy cannot drift.

### Footprint

```
files:      tools/man-embed.sh, tools/release.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, tests/man-embed.test.sh, tests/codeo-command.test.sh, tests/release.test.sh, tests/quickstart.test.sh, tests/fixtures/codeo-1.0.12, docs/updating.md, docs/quickstart.md, docs/release-checklist.md, CONTRIBUTING.md, changelog.d/264.md, docs/plans/2026-12-03-man-page-bootstrap-264.md
wiki:       none
exclusive:  none
sequenced:  beside #262 — both edit codeo.1, tests/codeo-command.test.sh and docs/updating.md alongside cmd_update (Q3, Q5); beside #257 — both edit .devcontainer/README.md and CONTRIBUTING.md (Q4); beside #263 — both edit codeo.1, docs/quickstart.md and tests/quickstart.test.sh (Q6)
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-03 — Q1-Q3 raised · cost: codeo 1.0.14 · 2m · fable-5-2 65k in + 446k cached / 6k out
- 2026-12-03 — Q1-Q3 answered; plan drafted to .codeo/264/plan-draft.md, awaiting review · cost: codeo 1.0.14 · 8m · fable-5-2 83k in + 637k cached / 10k out · sonnet-5-5 126k in + 1.1M cached / 25k out
- 2026-12-03 — plan approved and written; footprint committed; overlaps with #257, #262, #263 raised as Q4-Q6 · cost: codeo 1.0.14 · 11m · fable-5-2 83k in + 637k cached / 10k out · sonnet-5-5 132k in + 1.7M cached / 29k out
