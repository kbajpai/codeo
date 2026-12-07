# Issue #298 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/298 |
| Branch | `docs/298-correct-stale-doc-statements-left` |
| Updated | 2026-12-07 |

## Where this stands

Plan approved and written to `docs/plans/2026-12-07-correct-stale-doc-statements-298.md`. Nothing is open; the next step is `/codeo:implement`.

## Questions

### Q1 — #301 changes the same man page and template files: proceed beside it, or wait for it?

**Why it matters:** #301 (branch `docs/301-document-every-codeo-variable-code`, assignee kbajpai,
step `qc`, sent back to `/codeo:plan` in round 1) has changed these paths, which this plan also has
to change:

- `templates/containers/.devcontainer/codeo.1`
- `templates/containers/.devcontainer/codeo`
- `templates/containers.manifest`
- `.devcontainer/codeo.1`
- `.devcontainer/codeo`
- `docs/setting-up.md`
- `.devcontainer/README.md`

The sentences differ: #301's branch leaves the man page's `CODEO_OWNER` entry, README line 140 and
`docs/setting-up.md` step 3 as they are on `main`. But both branches give the man page template
its next revision stamp (18 to 19, and 42 to 43 for `codeo`) and rewrite the same manifest lines,
so the second one to merge conflicts in the stamps, the manifest and the two rendered files
whatever the text says. The fix for the second one is mechanical: rebase, run
`bash scripts/containers.sh --stamp`, `bash tools/man-embed.sh` and the render again.

**Options:** *proceed and coordinate* (recommended: the man page task goes last in this plan, and
whichever pull request merges second rebases and re-stamps) · *sequence after #301* (this plan
waits for #301 to merge; #301 has just gone back to planning, so that may be a while) · *re-scope*
(drop the man page item from #298 and hand it to #301, which is already editing the page).

**Answer:**
Proceed and coordinate (engineer, 2026-12-07: "go with your recommendations on all four"). The man page task goes last; whichever pull request merges second rebases and re-stamps.

### Q2 — Has `tests/serve-live.sh` run on a real Mac or in a real WSL2 distribution since #268?

**Why it matters:** `docs/setting-up.md:102`, `docs/quickstart.md:168` and the pool section of
`.devcontainer/README.md` say macOS and WSL2 hosts are "not verified on real machines yet". The
#286 QC flagged the word "yet" as history wording, not the fact. Whether the fact still holds only
you know: #268's Task 12 (the live run on each machine) was yours. `tests/host-launch.test.sh:514`
pins the words `not verified` in the README, so that test changes with the sentence.

**Options:** *neither has run* (recommended wording, on all three pages: "macOS and WSL2 hosts are
tested with stubs only; `tests/serve-live.sh` has run on a Linux host alone", and the pinned words
move to `tested with stubs only`) · *one has run* (say which; that platform's clause goes) · *both
have run* (the sentence is removed from all three pages and from the test).

**Answer:**
Neither has run (recommended option, same words). Setting-up and quick start say macOS and WSL2 hosts are tested with stubs only and `tests/serve-live.sh` has run on a Linux host alone.

### Q3 — Correct the same wrong command list everywhere it appears, or only in the man page?

**Why it matters:** the issue names the man page, which lists `list`, `rm`, `shell`, `issue`,
`serve` and `pool` as printing `cannot tell who you are`. The code: `codeo-container.sh` (`list`,
`rm`, `shell`, `home`, `issue`), `codeo-serve.sh` (`serve`) and `codeo-pool.sh`, which is reached
only through `codeo serve add`, `remove` and `hosts` because there is no `codeo pool` command. So
the page wrongly names `pool` and omits `home`. `docs/troubleshooting.md:52` already says it
correctly. Two other places carry the same error and the issue does not name them:

- `.devcontainer/README.md:621` (the ownership gate paragraph) says "`codeo serve` and `codeo pool`".
  This is not the pool-host paragraph that #299 owns.
- `docs/quickstart.md:62` lists `home`, `issue`, `shell`, `rm` and `list` and omits `serve`.

**Options:** *all three places* (recommended: one fact, one wording, and a test that pins the man
page list) · *man page only, as the issue is written* (the other two go to `/codeo:issue`).

**Answer:**
All three places (recommended option, same words), with a test that pins the man page list.

### Q4 — The v1.1.0 changelog says `SHA256SUMS` covers "the six files `codeo update` downloads and `install.sh`": correct a released entry, or leave it?

**Why it matters:** `tools/release.sh` covers nine files: the eight `codeo update` downloads
(`codeo`, its six scripts, `codeo.1`) and `install.sh`. `docs/release-checklist.md` no longer gives
a count, so the disagreement the issue describes is now between `CHANGELOG.md:68` and the code.
That line is in the v1.1.0 section, which is also the published GitHub Release's text. The other
changelog item is moot: the `CODEO_OWNER` sentence of the #199 fragment reached `CHANGELOG.md:18`
already corrected ("`CODEO_OWNER` no longer selects it").

**Options:** *leave the released entry, report the item as moot* (recommended: a release's notes
record what was published, and nothing reads the count) · *correct `CHANGELOG.md:68` to "the eight
files … and `install.sh`"* (the GitHub Release body then differs from the file unless you edit it
too).

**Answer:**
Leave the released entry and report the item as moot (recommended option, same words).

### Q5 — Overlap with #301: confirm Q1's answer for the paths `overlap.sh` printed

**Why it matters:** the footprint check printed these overlaps with #301 (branch
`docs/301-document-every-codeo-variable-code`, assignee kbajpai, step `qc`, sent back to
`/codeo:plan`), and Q1 named the files but not the printed tokens, plus one it missed:
`glob:.devcontainer/README.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`,
`glob:docs/setting-up.md`, `glob:templates/containers.manifest`,
`glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`,
`glob:tests/manpage.test.sh` and `tests/manpage.test.sh`. The last two are new since Q1: #301 edits
`tests/manpage.test.sh`, and Task 7 of this plan adds a case to it. Two branches adding cases to one
`cases=( … )` array conflict on the closing lines, which the second to merge resolves by keeping
both. Nothing else changes from Q1: same rebase, `bash tools/man-embed.sh`,
`bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`.
**Options:** *proceed and coordinate* (recommended: Q1's answer, extended to `tests/manpage.test.sh`) · *sequence after #301* · *re-scope* (drop Task 7 and hand the man page list to #301).

**Answer:**
Proceed and coordinate (recommended option; engineer, 2026-12-07: "go with your recommendation on Q5"). Q1's answer extends to `tests/manpage.test.sh`.

## Notes

Re-check of the issue's list against `main` at `472c62d`:

| # | Item | Finding | Plan |
|---|---|---|---|
| 1 | Sandbox name-check refusals undocumented in `docs/troubleshooting.md` | Still true. `check_name` (`.sbx/codeo-sandbox.sh:427-440`) has four refusals; only `.sbx/README.md:103-104` describes them | New troubleshooting entry |
| 2a | Placeholder table lacks `codeo-serve.sh` and `codeo-pool.sh` | Still true. Both carry `@CODENAME@` and `@REPO_SLUG@`; the table names them only in the "Intentionally codeo's" file-name row | Add them to the `@CODENAME@` and `@REPO_SLUG@` rows |
| 2b | `docs/installing.md` does not mention the completions | Still true | One sentence, linking to the quick start |
| 3 | `cleanup.md` overlay and seed say the slug comes from `CODEO_OWNER` | Still true in `.codeo/overlays/cleanup.md:12` and `templates/containers/.codeo/overlays/cleanup.md`. Pinned by `tests/close-removal.test.sh:157` | Correct both and the test |
| 4 | `.devcontainer/README.md:140` shows `building codeo-dev:codeo-home` | Still true; the code builds `codeo-dev:codeo-<owner>-home` | Correct the sample |
| 5 | `docs/setting-up.md` step 3 lists part of `codeo serve check` | Still true. It omits the platform line, the recorded-login comparison and the home container's mount, and the exit status | Correct step 3 |
| 6 | Man page lists `pool`, in the `CODEO_OWNER` entry | Still true, and it omits `home` | Q1, Q3 |
| 7 | Claim-refusal Fix line says to resume with `/codeo:init #<N>` | Still true (`docs/troubleshooting.md:98`) | Reword: resume where the named branch is checked out |
| 8 | "not verified on real machines yet" | Still there, on three pages, one pinned by a test | Q2 |
| 9a | Release checklist and #265 fragment disagree on the count | Half moot: the checklist gives no count now; `CHANGELOG.md:68` says six where the code covers eight plus `install.sh` | Q4 |
| 9b | `CODEO_OWNER` wording of the #199 fragment | Moot: `CHANGELOG.md:18` is correct | Report as already correct |

Conventions the plan will follow: a template edit takes `bash scripts/containers.sh --stamp`,
`bash tools/man-embed.sh` and a re-render of `.devcontainer/`; the change gets a `changelog.d/298.md`
fragment; the proof of every task is `bash tests/run.sh` (the `shell` suite has no single-test
filter).


## Outcome

Plan: `docs/plans/2026-12-07-correct-stale-doc-statements-298.md` (unstaged, approved by the engineer 2026-12-07).

**Shape.** An executable plan under `docs/plans/`, seven tasks, no reference doc: this is a set of corrections, not a standing decision. Each task's proof is its named check plus `bash tests/run.sh` (the `shell` suite has no single-test filter).

**Decisions (Q1-Q5).** Proceed beside #301, man page task last, second merger re-stamps (Q1, Q5; rejected: wait for #301, hand the man page to it). "Not verified on real machines yet" becomes "tested with stubs only; `tests/serve-live.sh` has run on a Linux host alone" (Q2; rejected: delete the sentence). The `cannot tell who you are` list is corrected in the man page, the README ownership-gate paragraph and the quick start, with a test pinning the man page (Q3; rejected: man page only). The released v1.1.0 changelog line is left as written (Q4).

**Re-check of the issue's list.** Still wrong, corrected by a task: sandbox name-check refusals, serve/pool placeholder rows, installing completions, `CODEO_OWNER` in the overlay and seed, README `codeo-dev:codeo-home` sample, `serve check` coverage, the man page list, the claim-refusal Fix line, "not verified" wording. Already correct, reported: the #199 `CODEO_OWNER` wording (`CHANGELOG.md:18`), the README's own macOS/WSL2 sentences. Left as released: `CHANGELOG.md:68` "six files". The issue's `templates/overlays` path does not exist; the seed is `templates/containers/.codeo/overlays/cleanup.md`.

**Documentation pages the plan changes.** `docs/troubleshooting.md`, `docs/container-templates.md`, `docs/installing.md`, `docs/setting-up.md`, `docs/quickstart.md`, `.devcontainer/README.md`, the man page; no diagram moves.

**Intake questions resolved.** None; `init.md` left none open.

### Footprint

```
files:      .codeo/overlays/cleanup.md, templates/containers/.codeo/overlays/cleanup.md, tests/close-removal.test.sh, docs/troubleshooting.md, docs/container-templates.md, docs/installing.md, .devcontainer/README.md, docs/setting-up.md, docs/quickstart.md, tests/manpage.test.sh, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/codeo, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, changelog.d/298.md, docs/plans/2026-12-07-correct-stale-doc-statements-298.md
wiki:       none
exclusive:  none
sequenced:  beside #301 — both stamp templates/containers/.devcontainer/codeo.1 and codeo and rewrite templates/containers.manifest; both edit docs/setting-up.md, .devcontainer/README.md (Q1); beside #301 — both add cases to tests/manpage.test.sh's cases array (Q5)
```


## Log

- 2026-12-07 — Q1-Q4 raised · cost: codeo 1.1.0 · 3m · fable-5-2 100k in + 1.4M cached / 14k out
- 2026-12-07 — Q1-Q4 answered, plan drafted, footprint written, Q5 raised · cost: codeo 1.1.0 · 5m · fable-5-2 104k in + 1.5M cached / 15k out · sonnet-5-5 141k in + 1.9M cached / 19k out
- 2026-12-07 — planned: docs/plans/2026-12-07-correct-stale-doc-statements-298.md · cost: codeo 1.1.0 · 9m · fable-5-2 104k in + 1.5M cached / 15k out · sonnet-5-5 143k in + 2.3M cached / 22k out
