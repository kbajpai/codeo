# Issue #452 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/452 |
| Branch | `fix/452-stop-install-sh-replacing-another` |
| Updated | 2026-12-17 |

## Where this stands

Round 1 is done: the plan is approved and written, no question is open, no lease is needed. Next: review and commit the plan file, then `/codeo:implement`.

## Questions

### Q1 — What does a run do when `~/.local/bin/codeo` is another project's command?

**Why it matters:** it decides where the guard sits in `install.sh` and what three pages say. Detection itself is settled (Notes): the installed file is codeo's own when it carries `upd_codename=codeo`, or has no `upd_codename=` line but names `kbajpai/codeo` as its source; anything else at that path (another project's rendered command, or a file that is not a codeo command at all) is not ours.
**Options:**
- *Refuse the whole run (recommended).* Checked before the release is looked up, so nothing is fetched or written, plugins included: exit 1 with one message that names the file, the codename and repository it carries when they can be read, and the ways on (`--plugin-only` for the plugins; the override of Q2). One rule for the plain and the `--cli-only` run, and "nothing changed" stays true.
- *Refuse `--cli-only`; in a plain run skip the host command with a note and install the plugins.* The plain command keeps working for an adopted project, which is what Copilot's "preserve" asks for, but a plain run then exits 0 without having installed the command, and the summary line needs a third form.
- No preference, you pick.

**Answer:**
Refuse the whole run (recommended). Also harden detection to anchor ^upd_codename=codeo$ and require raw.githubusercontent.com/kbajpai/codeo/ in both cases so a fork with codename codeo isn't treated as ours.

### Q2 — How does someone replace that command on purpose?

**Why it matters:** the refusal has to say how to proceed. A flag adds an option to parse, `--help`, the usage line and the pages; no flag means the message tells them to move the file away first.
**Options:**
- *A flag, `--replace-command` (recommended).* Works through `curl … | bash -s -- --replace-command`, shows in `--help`, a usage error with `--plugin-only`. With it the run goes on as it does today and prints one line naming what it replaced.
- *An environment variable, `CODEO_REPLACE_COMMAND=1`.* No change to the usage line; less visible.
- *Neither.* The message says to rename or remove `~/.local/bin/codeo` and run again.
- Another name for the flag: write it in the answer.

**Answer:**
A flag, --replace-command (recommended).

### Q3 — `--scope project` on a host without `claude` (H3): refuse, or say it was not used?

**Why it matters:** today it is accepted and ignored. A refusal adds an exit-1 path before anything is installed; a note only lengthens the skip line.
**Options:**
- *Refuse (recommended):* exit 1, nothing installed, `install: --scope project needs claude, which is not installed; install it, or leave out --scope to install the codeo command alone`. `--cli-only --scope` is already a usage error, and a plain run without `claude` is a `--cli-only` run in effect. An explicit `--scope user` stays accepted, since it is the default.
- *Note:* the run goes on and the skip line ends `; --scope project was not used`.

**Answer:**
Refuse (recommended).

### Q4 — A plain `--version` older than v1.0.12 (G5): explain the refusal, or install that release's plugins?

**Why it matters:** those releases lack a file the host command needs, so the run stops at a bare `HTTP 404`. Either answer changes the message; the second also changes what a plain run installs.
**Options:**
- *Explain and refuse (recommended):* same exit 1, nothing changed, and the message says the release does not ship the codeo command (v1.0.12 is the oldest that does) and names `install.sh --plugin-only --version <tag>` for its plugins. `docs/updating.md` gets the same limit beside "this is also how you go back to an older release".
- *Skip the host command with a note and install the plugins,* as a plain run did before #402. `--cli-only` still refuses.

**Answer:**
Explain and refuse (recommended).

### Q5 — Which transcripts move off `v1.0.14` (H5, J2)?

**Why it matters:** a real v1.0.14 has no `SHA256SUMS`, `codeo-serve.sh`, `codeo-pool.sh` or `completion`, so the host-command transcripts cannot be a real run of it. The answer sets how many pages, README blocks and test fixtures change.
**Options:**
- *Only the transcripts and sentences that show the host command (recommended):* the plain-run block and the re-run sentence in `docs/installing.md`, the plain-run paragraph in `docs/updating.md`, and their fixtures, move to `v1.3.0`, a release that publishes every file, and each page says which release its transcripts were taken from. The `--plugin-only` transcripts stay at `v1.0.13`/`v1.0.14`, which a real run of those releases does print.
- *Every transcript,* README included, moves to `v1.2.0`/`v1.3.0`: one release per page, at the cost of about 300 fixture lines in `tests/install.test.sh` and every README block.

**Answer:**
Only the transcripts and sentences that show the host command move to v1.3.0 (recommended).

### Q6 — #403 also lists `.devcontainer/README.md`; how do the two plans share it?

**Why it matters:** `overlap.sh` reports `glob:.devcontainer/README.md` against #403 (branch `feat/403-auto-fast-forward-home-checkout`, assignee kbajpai, at `init`, waiting on its Q8-Q9). My Task 9 adds one sentence to the "One `codeo` command per machine" paragraph (~line 686); #403 plans other edits to the same file. Two edits to different paragraphs usually merge; the answer sets `sequenced:` and, for *re-scope*, drops that sentence from Task 9.
**Options:** *proceed and coordinate* (recommended: the two edits are far apart; whichever merges second rebases) · *sequence after #403* · *re-scope* (leave `.devcontainer/README.md` out; `docs/setting-up.md` and `README.md` still carry the sentence).

**Answer:**
Proceed & Coordinate

## Notes

- 2026-12-17 — Q1-Q5 answered by the engineer in the conversation, in the words above; copied here verbatim by the planning session so the file is the record.

**Each item against `main` at `6d7dad7`.**

- Launcher guard: open. `install_cli` replaces whatever is at `~/.local/bin/codeo` (`install.sh:645-674`).
- F4: open in part. A second run at the same release already prints no hint (the files compare equal, nothing is written); the hint still reprints on every upgrade, because `cli_newdoc` is set on any write (`install.sh:673`).
- F5: open (`install.sh:411`).
- F6: open (`install.sh:663-674`; `cli_paths` puts `codeo` first).
- G4: open (`install.sh:201`, and the sentence in `docs/installing.md` under Options).
- G5: open; the failing file is `.devcontainer/codeo` before v1.0.8, `codeo-track.sh` before v1.0.9 and `codeo-host.sh` before v1.0.12.
- H2: fixed on `main` (`install.sh:50-53` says the completions are generated and that a release with no `SHA256SUMS` installs unchecked). The plan adds an assertion that pins the sentence, so the item is closed by a test, not only by reading.
- H3: open (`install.sh:175-178`, `971`).
- H4: the stderr half is fixed on `main` (`tests/install.test.sh:1913`). The README half is open: `t_readme_install_command_runs` still rewrites every command to `--plugin-only` (`tests/install.test.sh:1671-1672`).
- H5, J2: open; the fixture's `v1.0.14` is synthetic and has every file.
- J1: open (`install.sh:186`, `520-521`).
- J4: open (`docs/installing.md`, the chart's `G -- no, default mode --> I`).

**Calls the draft will make unless an answer says otherwise.**

- Detection reads the installed file (through a symbolic link, its target): a line `upd_codename=codeo` is codeo's own; no `upd_codename=` line (a release before v1.1.0) with `raw.githubusercontent.com/kbajpai/codeo/` in it is codeo's own; anything else is not. `upd_codename=` exists from v1.1.0, and a rendered command has carried its repository in that URL since before then.
- F4: the hint prints only when the man page or a completion did not exist before the run; the pages say "written for the first time".
- F6: `codeo` moves last, and a failed move puts back what was already moved, as `codeo update`'s `upd_swap` does, ending `nothing changed`.
- G4: the `--cli-only` advice is printed only when bash, git, curl, cmp and a hash tool are all present.
- J1: `sha256sum` or `shasum` is checked with the other tools, before the release is resolved.
- One plan, one pull request. Shape: a plan under `docs/plans/`, no reference doc.
- Nothing is planned for the issue's `Out of Scope`: every item is fixed or pinned by a test. If an answer drops one, the plan names it for `/codeo:close` to record on the issue.

**Other workflows in flight** (`inflight.sh`, 2026-12-17): #403, #421, #433 and #451 are all at `init` with no footprint and no changed files, so there is nothing to compare yet; the footprint check runs again at the hand-off.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-17-install-launcher-guard-452.md` (unstaged, for the engineer to review and commit) |
| Shape | an executable plan under `docs/plans/`, 10 tasks, one pull request; no reference doc |

**Decisions** (Q1-Q6, answered by the engineer). Q1: refuse the whole run, before the release lookup; a launcher is codeo's own only with an anchored `upd_codename=codeo` line or none, and `raw.githubusercontent.com/kbajpai/codeo/` in both cases, so a fork named `codeo` is refused. Q2: override with `--replace-command`. Q3: `--scope project` without `claude` is refused. Q4: a plain `--version` before v1.0.12 is refused with a message naming `--plugin-only`. Q5: only the host-command transcripts move to `v1.3.0`. Q6: proceed and coordinate with #403 on `.devcontainer/README.md`.

**Options rejected:** skip the host command in a plain run and still install plugins (Q1); an environment variable or no override (Q2); a note instead of a refusal for `--scope project` (Q3); skipping the host command for old releases (Q4); moving every transcript to v1.2.0/v1.3.0 (Q5); sequencing after or re-scoping out of #403 (Q6).

**My calls, shown at the gate:** J1 is closed by wording, not behaviour, because a release with no `SHA256SUMS` installs without a hash tool; H2, the stderr half of H4 and F4's second-run half already hold on `main` and get pinning tests. Rollback recreates a replaced symbolic link rather than copying content back.

**Documentation pages the plan changes:** `docs/installing.md`, `docs/updating.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `README.md`, each its own task; no wiki module. No intake question was resolved here, no `/codeo:issue` filed, and the `engineering` skills were not used (no new component or technology choice).

### Footprint

```
files:      install.sh, tests/install.test.sh, docs/installing.md, docs/updating.md, docs/setting-up.md, .devcontainer/README.md, README.md, changelog.d/452.md, docs/plans/2026-12-17-install-launcher-guard-452.md
wiki:       none
exclusive:  none
sequenced:  beside #403 — glob:.devcontainer/README.md (Q6)
```

## Log

- 2026-12-17 — Q1-Q5 raised · cost: codeo 1.3.0 · 3m · fable-5-2 144k in + 1.9M cached / 17k out · time: model 2m56s · tools 0m10s · network 0m01s · engineer 0m00s · idle 0m00s · wall 3m07s · on linux-x86_64
- 2026-12-17 — plan approved; Q6 raised (overlap with #403) · cost: codeo 1.3.0 · 20m · fable-5-2 149k in + 2M cached / 18k out · sonnet-5-5 195k in + 2.1M cached / 36k out · time: model 7m23s · tools 0m19s · network 0m11s · engineer 11m45s · idle 0m00s · wall 19m38s · on linux-x86_64
- 2026-12-17 — planned: docs/plans/2026-12-17-install-launcher-guard-452.md · cost: codeo 1.3.0 · 21m · fable-5-2 149k in + 2M cached / 18k out · sonnet-5-5 198k in + 2.8M cached / 39k out · time: model 7m42s · tools 0m19s · network 0m20s · engineer 12m31s · idle 0m00s · wall 20m52s · on linux-x86_64
