# Issue #193 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/193 |
| Branch | `docs/193-close-179-182-qc-leftovers` |
| Updated | 2026-11-28 |

## Where this stands

Planned. Q1 (fragment only) and Q2 (proceed and coordinate with #227) are answered; the plan is at `docs/plans/2026-11-28-close-179-182-qc-leftovers-193.md`, unstaged. Next: review and commit it, then `/codeo:implement`.

## Questions

### Q1 — F3: how is the incomplete #182 changelog bullet closed, now that it sits in the released v1.0.10 section?

**Why it matters:** the bullet is `CHANGELOG.md:48`, inside `## v1.0.10 — 2026-11-26`, and the v1.0.10
GitHub Release carries the same text. `CONTRIBUTING.md` says `CHANGELOG.md` is edited only by
`tools/changelog.sh assemble`, and that a plan's changelog task writes `changelog.d/<issue>.md`, never
`CHANGELOG.md`. So the fix the finding implies (complete the bullet) is a hand edit of a released
section, against that rule, and it leaves the published Release notes differing from the file unless
they are edited on GitHub too. The answer decides whether the plan has a task that edits
`CHANGELOG.md:48`, whether it asks you to edit the v1.0.10 Release on GitHub, or neither.

With *fragment only*, `changelog.d/193.md` (which this issue writes anyway) gains one clause: v1.0.10's
README corrections also covered the `/codeo:qc` round-start sentence and the `/codeo:doctor` summary
line, which its entry did not list. `CHANGELOG.md` and the Release stay as published, and the dossier
records F3 as closed that way. With *edit the released bullet*, a task adds the two items to
`CHANGELOG.md:48` by hand, as the one stated exception to the `assemble`-only rule, and the plan ends
with a step for you to make the same edit to the v1.0.10 Release notes (the plan never edits a Release
itself). With *record as not fixed*, nothing is written about it outside the dossier, which states the
reason: released notes are not rewritten, and the omission is incomplete, not untrue.

**Options:** fragment only (recommended: it puts the two omitted items on record without rewriting a
release or breaking the `assemble`-only rule) · edit the released bullet and the Release notes ·
record as not fixed.

**Answer:**
Fragment only. (The engineer's reply in the conversation, 2026-11-28: "go with your picks", taking the recommended option.)

### Q2 — #227 overlaps on `glob:README.md`: how to proceed?

**Why it matters:** #227 (branch `chore/227-close-223-qc-leftovers-untrue`, assignee kbajpai, at step plan, waiting for `/codeo:implement`) lists `README.md` in its footprint, and so does this plan; `overlap.sh` printed `glob:README.md`. The two touch different passages as far as the plans say: this plan edits the Start-here step 6 (`README.md:27`), the `/codeo:setup` paragraph (`:173`), the stuck-lock entry (`:524`), the `config.` entry (`:562`) and the *Updating* superpowers sentence (`:658`); #227's issue edits the README's list of unusable host-record values (reserved 240-254), in the host-record section. #227 also lists `docs/skills.md` and the tests under `tests/` for the host record, none of which this plan touches, and this plan's `tests/readme.test.sh` is not in #227's footprint (though a README edit of #227's may need a pin there). *Proceed and coordinate* drafts as is; the second to merge rebases over edits in different paragraphs of one file. *Sequence after #227* holds this plan's hand-off until #227 merges. *Re-scope* drops the README tasks (1-4) from this pull request.

**Options:** proceed and coordinate (recommended: the passages are far apart, and a rebase over separate paragraphs is cheap) · sequence after #227 · re-scope.

**Answer:**
Proceed and coordinate. (The engineer's reply in the conversation, 2026-11-28: "Go with your pick", taking the recommended option.)

## Notes

Calls the draft will make unless you say otherwise; none changes the scope, so none is a question.

- **Line numbers moved.** The issue's `README.md:437/466/549` are now `:524` (lock entry), `:562` (the
  `config.` entry) and `:658` (*Updating*); `docs/home-checkout.md:49` is `:99`; `scripts/lock.sh:121`
  is `:313` and `find_issue` is `:57-66`. The plan cites the current ones.
- **H1, I2 (lock entry, `README.md:524`).** "the branch and `origin/<branch>` have diverged" becomes
  "the branch HEAD is on and `origin/<branch>` have diverged", and "two issues' dossiers name the same
  branch" becomes "more than one `init.md` names the branch (live dossiers, or archived ones the base
  branch does not have yet)", which is what `find_issue` counts. `scripts/lock.sh` is not edited.
- **H2 (`README.md:27`).** Step 6 keeps `/codeo:close` and "again" (both pinned by `start-here`) and
  stops promising "the second run": it will say the workflow finishes on the run after the merge, that a
  review send-back means more runs first, and that with the background watch accepted the same session
  finishes without a second command.
- **H3, J3 (`lock-entry`).** The sentence split moves from `sed 's/\. /.\n/g'` to `awk`, which is the
  same on GNU and BSD. The check that could not fail is replaced by one on the "init fixes it" group: a
  sentence of the entry must name both `found 0` and `/codeo:init #<N>`.
- **G4 (`setup-steps`).** The check fails a prose line that starts with a space or a tab, and a
  non-blank line that directly follows a list item without being a list item itself (a lazy
  continuation).
- **I1.** `README.md:658` gains the restart sentence `docs/updating.md` has, and the `updating` check
  pins it in the README's *Updating* section too.
- **J1 (`pipefail-safe`).** Widened, not narrowed, since the criterion asks for the forms to be caught:
  continuation lines are joined, `-q` is accepted anywhere among the options, `--quiet`, `| head` and
  `| grep -m` count, `||` does not, and quoted strings and comments are skipped. The scan becomes a
  function that takes a file, proved against two small fixture files (forms it must flag, correct code
  it must not) before it reads `tests/readme.test.sh` itself. It still reads only this one file: #220
  owns the same pattern across the other tests.
- **J2.** `docs/home-checkout.md:99` reads "on any exit other than 0 and 1".
- **F1.** `README.md:173` and `:562` name every check that prints `skipped: config is unusable`.
  `scripts/doctor.sh` has six, not the five the issue lists: `codename`, `gh-scopes`, `board`,
  `ruleset`, `suites`, and `containers` (`:280`, only in a project with container scripts). A new check
  reads the names out of `scripts/doctor.sh` and fails when the `config.` entry lacks one.
- **F2.** `t_latest_installed_without_version` uses `v1.0.11` and `v1.0.12`, as its neighbour
  `t_given_tag_installed` does, so `docs/release-checklist.md`'s "stubs that stand for the latest
  release" step moves it at each release from now on.
- **Changelog.** This issue's entry is `changelog.d/193.md`.
- **Other workflows in flight.** `inflight.sh --except 193` lists #227 and #220, both at `init` with
  nothing changed at the time; #227 later pushed a footprint that lists `README.md` (Q2).
  By its issue text #220 will change tests that pipe into `grep -q` under `pipefail`, and may reach
  `tests/readme.test.sh`. `overlap.sh` is run on the committed footprint at the hand-off.
## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-11-28-close-179-182-qc-leftovers-193.md` (unstaged, awaiting commit) |
| Shape | an executable plan under `docs/plans/`, eight tasks; no reference doc, since nothing here is a standing decision |

**Decisions.** One task per finding or small group, each pinned first in `tests/readme.test.sh` so it fails before the page changes. The three weak guards (`setup-steps`, `pipefail-safe`, and the sentence split of `lock-entry`) become functions with self-checks, as `slugs` has. `scripts/lock.sh` and `scripts/doctor.sh` are not edited: the docs follow them. F1 names six checks, not the five the issue lists (`containers` also skips). J1's guard stays on `tests/readme.test.sh`; #220 owns the same pattern in the other tests.

**Rejected.** For F3 (Q1): editing the released v1.0.10 bullet and its GitHub Release, and recording F3 as not fixed. It is closed by a clause in `changelog.d/193.md` instead, since `CHANGELOG.md` is edited only by `tools/changelog.sh assemble`. For the #227 overlap (Q2): sequencing after #227, and dropping the README tasks. The two plans edit different README passages.

**Documentation the plan changes.** `README.md` (Start here step 6, the `/codeo:setup` paragraph, the stuck-lock entry, the `config.` entry, the *Updating* superpowers sentence) and `docs/home-checkout.md` (the exit sentence). No diagram changes.

**Intake questions resolved here.** None; `init.md` left nothing open.

**Skills.** `engineering:system-design` and `engineering:architecture` were not used: no new component and no technology choice.

### Footprint

```
files:      README.md, docs/home-checkout.md, tests/readme.test.sh, tests/install.test.sh, tests/fixtures/pipefail-safe/**, changelog.d/193.md, docs/plans/2026-11-28-close-179-182-qc-leftovers-193.md
wiki:       none
exclusive:  none
sequenced:  beside #227 — README.md, in different passages (Q2)
```

## Log

- 2026-11-28 — Q1 raised · cost: 2m · fable-5-2 112k in + 923k cached / 7k out
- 2026-11-28 — Q1 answered; draft written for review · cost: 9m · fable-5-2 124k in + 1.4M cached / 12k out · sonnet-5-5 146k in + 642k cached / 27k out
- 2026-11-28 — plan approved and written; footprint committed; Q2 raised (overlap with #227) · cost: 12m · fable-5-2 124k in + 1.4M cached / 12k out · sonnet-5-5 159k in + 1.4M cached / 29k out
- 2026-11-28 — planned: docs/plans/2026-11-28-close-179-182-qc-leftovers-193.md · cost: 13m · fable-5-2 124k in + 1.4M cached / 12k out · sonnet-5-5 164k in + 2.3M cached / 33k out
