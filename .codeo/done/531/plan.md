# Issue #531 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/531 |
| Branch | `feat/531-release-v1-5-1-main` |
| Updated | 2026-12-21 |

## Where this stands

Planned and approved: `docs/plans/2026-12-21-release-v1-5-1-531.md` (unstaged). Q1-Q3 are answered and nothing is open. Next is `/codeo:implement`, which runs Part 1 (Tasks 1-4) on this branch.

## Questions

### Q1 — How is the work split into pull requests, and in what order?

**Why it matters:** the `release/v1.5.1` pull request carries no dossier and only what `tools/release.sh prepare` writes, and `prepare` refuses a tree that is not clean, so a documentation fix cannot ride in it. The tag is cut from the release commit, so a fix that merges after the tag ships in the next release. A read-only audit of the four commits since `v1.5.0` (Notes, below) found two pages the code now contradicts. Whether they are fixed before the tag decides whether this plan has a Part 1.
**Options:**
- **Two pull requests, docs first, as #467, #483 and #516 did (recommended).** Part 1 is this branch: the documentation fixes of Q2 and the #529 fragment (Q3), then the dossier; `/codeo:close` opens it with `Refs #531`, so the issue stays open. You merge it. Part 2 starts from the merged `main`: pins, `release/v1.5.1` from `origin/main`, `prepare`, your merge, your `publish`, your update and rebuild, then the proofs on #531 and it closes.
- **Release only.** One pull request from `release/v1.5.1`; this branch carries only its dossier, which merges with the issue's own close. The two wrong statements stay wrong in the `v1.5.1` tag, which criterion 5 (`README.md` and `docs/` match what `v1.5.1` does) forbids.
- **Docs in the release pull request:** not possible, for the reasons above.

**Answer:**
Two pull requests, docs first — land Part 1 (doc fixes + changelog.d/529.md) from this branch, then cut release/v1.5.1 from the merged main for pins + tools/release.sh prepare. _(The engineer's words, given in the conversation on 2026-12-21 and copied here.)_


### Q2 — How much of the documentation drift is fixed in this issue?

**Why it matters:** criterion 5 says `README.md` and `docs/` match what `v1.5.1` does. Each fixed page is a task with its own proof, so the answer sets the size of Part 1. I read every finding of the audit against the code myself.
**Options:**
- **A: the wrong statements and the one page that repeats them (recommended).**
  1. `CONTRIBUTING.md:77` says this repository's Mac worker is `gate.macMode` `"advisory"`, that "a Mac failure is noted on stderr without stopping a merge", and that "no Mac result blocks a merge, in the gate or in CI". #529 set `.codeo/config.json:62` to `"required"`, so a Mac failure now blocks the gate's merge (exit 1, label removed) and an unreachable Mac stops the run with exit 4. The "in CI" half stays true, because the `macos` job is still not a required check.
  2. `.devcontainer/README.md:719` (the private-repository paragraph) says the container's clone "gets the token for that one command through `docker exec -e GH_TOKEN`", that `codeo rm`'s proof checks "forward the token by name", and that "the `codeo-init.sh` and `lib/codename.sh` helpers are not authenticated". Since #475 the container's own credentials are tried first and the host token is only the fallback (`.devcontainer/codeo-container.sh` `ensure_clone`; `.devcontainer/codeo` `proof_fetch`, which also refuses to forward when the clone's local config redirects git), and the standalone `scripts/codeo-init.sh` now clones under a scoped credential helper (`lib/codename.sh` is still unauthenticated). The same sentence also lacks the git 2.31 floor that `docs/setting-up.md:118` states.
  3. `docs/container-templates.md:228` repeats the "gets the token for that one command" claim in one sentence; it is fixed with the same wording.
- **B: A, and the lagging summaries.** Adds: the `origin/main` wording in `docs/gate.md` (lines 7, 45, 51, 143, 168, 180) and `.devcontainer/README.md:340`, which #476 generalised to the configured base branch in code, help and man page; `docs/configuration.md:102` and `docs/troubleshooting.md:442` saying only "any value other than github or local" where an explicit empty `gate.mode` is now a failing doctor row; and the git 2.31 floor in nine `--help` pages and the man page. The last edits managed templates, so it also needs `tools/man-embed.sh`, `scripts/containers.sh --stamp` and `--force`, and a rebuilt rendered copy. All of these are true for the default branch `main` or are correct in a detailed page already.
- **C: only `CONTRIBUTING.md:77`.** The smallest. `v1.5.1` then ships a private-repository paragraph that contradicts the fix it announces.

**Answer:**
Option A — fix the confirmed wrong statements only (CONTRIBUTING.md:77, .devcontainer/README.md:719, and docs/container-templates.md:228); leave lagging summaries / codeo.1 / help edits out of this release. _(The engineer's words, given in the conversation on 2026-12-21 and copied here.)_


### Q3 — Where does the #529 changelog fragment land?

**Why it matters:** `changelog.d/529.md` must exist before `prepare` runs, because `prepare` assembles and deletes the fragments and the section must cover #529 (criterion 2). The issue says "the release pull request adds one"; the fragment is deleted again by `prepare`, so the release pull request's net diff has no fragment either way. Where it is committed changes which branch carries the task and what `/codeo:qc` grades. With Q1 *release only*, the second option is the only one.
**Options:**
- **In Part 1 on this branch (recommended with Q1 two pull requests).** One task, graded by `/codeo:qc`, merged before the release branch is cut; the release branch is then only the pins commit and `prepare`'s commit. The text: one bullet for #529 in the form of the other fragments, saying the repository's own `gate.macMode` is now `required` (a Mac failure blocks the merge, an unreachable Mac stops the run), a failed queue-label removal falls back to the REST API when `gh pr edit` reports a Projects (classic) deprecation, and the `docs/gate.md` First run section now records the real runs. No header lines, so the section keeps the other fragments' `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes` (rehearsed, Notes).
- **As its own commit on `release/v1.5.1`, before `prepare`,** as the issue words it, beside the pins commit.

**Answer:**
In Part 1 on this branch (feat/531-release-v1-5-1-main) so /codeo:qc grades changelog.d/529.md before release/v1.5.1 is cut. Notes look good. _(The engineer's words, given in the conversation on 2026-12-21 and copied here.)_


## Notes

- 2026-12-21 — **Version confirmed (criterion 1).** `git ls-remote --tags origin v1.5.1` is empty. `origin/main` is `e4779b4`, four commits past `v1.5.0`: #476 (c309694), #519 (566f2a6), #529 (fc94e01), #475 (e4779b4). `changelog.d/` holds exactly three fragments, #475, #476 and #519, none with a header line, all fixes and hardening, no new command, flag or config key and no breaking change, so the patch bump `v1.5.1` is right (the three fragments' claims were each read against the code by the audit and found accurate). #529 has none and gets one (Q3).
- 2026-12-21 — **`prepare v1.5.1` rehearsed** in a scratch clone of `origin/main` (`e4779b4`) on `release/v1.5.1` with a stand-in `changelog.d/529.md` committed first: `tools/pins.sh check` exit 0; `prepare` exit 0; `containers.sh --check` green; every `SHA256SUMS` line `OK`; the four fragments deleted; the section assembles as `## v1.5.1 — 2026-12-21`, `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`; `plugin.json` `1.5.1`, `plugin.ref` `v1.5.1`, `plugin.sha` cleared. My reading of the three header lines: `Config schema` is right (no config key was added or changed in the schema; #529 changes this repository's own value of an existing key), `Shared state: none` is right (no dossier or lock-file form changed), `yes` is right (nothing reads a form a running workflow wrote). **The whole suite on the rehearsed release commit** (`bash tests/run.sh` after `prepare`, fragments deleted) ended `all cases passed`, exit 0, no `FAIL` line: #519's fix is in, so the known sandbox failure of #483 and #516 no longer appears, and no test needs a fragment on a release commit. Nothing is added to Part 1 for the suite.
- 2026-12-21 — **The date.** `prepare` stamps today's UTC date (2026-12-21 at planning). Part 2's task passes `--date` as the UTC date the release pull request opens, and checks it against `gh pr view --json createdAt`.
- 2026-12-21 — **Pins.** `tools/pins.sh check` passes now. Part 2's first task still runs `refresh` first, reads each `pins:` line as the checklist says, and commits the three Dockerfiles only when `git diff` is not empty; a key change needs `--accept-key` and your say.
- 2026-12-21 — **Documentation audit** (read-only, by a subagent; every finding in Q2 re-read by me against the file and the code). Correct and checked: #476's `docs/gate.md` exit table and paragraphs, `docs/configuration.md` macMode and queueLabel rows, `docs/troubleshooting.md` gate row, the man page's exit text; #519 (test-only); #529's `docs/gate.md` First run section; #475's `docs/installing.md`, `docs/setting-up.md`, `docs/updating.md`, `docs/skills.md` plugin-pin remedy, `.devcontainer/README.md:125`, `codeo.1:280-285`, and the token environment blocks of the help pages. `README.md` holds. No page carries a "latest release" or version claim outside the pages that deliberately do not follow releases, so nothing else needs a version edit.
- 2026-12-21 — **Page guards that constrain the edits:** neither `CONTRIBUTING.md:77`, `.devcontainer/README.md:719` nor `docs/container-templates.md:228` has a managed copy (`templates/containers.manifest` lists no README) and no test quotes the sentences to change. `tests/links.test.sh` reads all live Markdown; `tests/changelog.test.sh` reads `CONTRIBUTING.md`'s headings; `tests/readme.test.sh` is the guard for `README.md`, which Q2 does not touch.
- 2026-12-21 — **How the two pull requests relate (answers init's note).** `init.md` records that the issue says the release runs on `release/v1.5.1` with no dossier while this branch carries the dossier. They are two different branches: this one (`feat/531-release-v1-5-1-main`) is what `/codeo:implement`, `/codeo:qc` and `/codeo:close` work on and carries Part 1 and the dossier; the release branch is cut by Part 2 from the merged `main` in a worktree and never contains a `.codeo/531/` file.
- 2026-12-21 — **Not questions.** `inflight.sh --except 531`: `no other workflow in flight`, and no pull request is open, so the footprint has no overlap. No invariants document, no shared environment (no `Needs lease:` task) and no `wiki` module are configured; the plan overlay has no `plan-shape`, `proof-of-done` or `wiki-rules` section (exit 3 each), so the generic shape and the proof default apply: the one suite is `shell` (`bash tests/run.sh`; no `filter`, `build` is `true`). The `skill` exclusive resource covers `skills/**` and `tests/*-skill.test.sh`; no option touches either, so `exclusive:` is `none`. The lock's `host` is `container`, so `publish`, the merges and the update and rebuild are marked `Runs on: the engineer's host`, each a single neutral command, so no shell question is needed. Out of scope by the issue and not planned: changing `docs/release-checklist.md` or `tools/release.sh`, and post-release housekeeping (step 9).

### agy review — 2026-12-21

Advisory, `agy` cue; two files sent (the draft, 20886 bytes, and the issue's acceptance criteria, 1173 bytes), `repoContext` false. Six non-blocking findings, none blocking; all taken into the draft.
- **Taken:** the version re-confirmation (Task 5 Step 2) now reads the new fragments with `tools/changelog.sh cat` instead of listing filenames; the section check (Task 5 Step 5) and the Release body check (Task 8) count all four fragments' lead bullets instead of trusting a truncated head; the heading-date recovery (Task 5 Step 6) now says how to redo `prepare` (`git reset --hard HEAD~1`, re-run with `--date`, `--force-with-lease`) without hand-editing `CHANGELOG.md`; Task 9 says where `claude plugin list` runs (the shell where Claude Code runs) and `codeo --version` on the host; Task 3's assembly proof is its own Step 5 after the commit; Task 10's criterion 5 comment records that the root `README.md` was audited and needs no change, and names the Q2 option A carve-out as left out on purpose.
- **Not taken:** none.


## Outcome

Plan saved to `docs/plans/2026-12-21-release-v1-5-1-531.md` (unstaged, approved by the engineer). Shape: a plan under `docs/plans/` with checkbox tasks, in two parts (Q1: two pull requests, docs first): Part 1 on this branch (Tasks 1-4), Part 2 after it merges (Tasks 5-10). No reference doc.

**Decisions:**
- Version `v1.5.1` (patch), confirmed against the fragments for #475, #476 and #519 on `main` at `e4779b4`; `prepare v1.5.1` rehearsed in a scratch clone with a stand-in #529 fragment: exit 0, sums all `OK`, section reads `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`; the whole suite on that release commit passed.
- Q1: two pull requests, docs first, so the fixes ship in the tag. Q2 option A: three wrong statements fixed (`CONTRIBUTING.md:77` the Mac check is now `required`; `.devcontainer/README.md:719` and `docs/container-templates.md:228` the #475 token wording). Q3: `changelog.d/529.md` is written in Part 1 so `/codeo:qc` grades it before the release branch is cut.
- The agy review (advisory) added a contents read of new fragments, counts of all four fragments in the section and the Release body, a recovery path for a one-day date difference, the shell for `claude plugin list`, and the README and carve-out record in the final comment.

**Options rejected:** release only with the docs after; docs inside the release PR (not possible); Q2 options B (the lagging summaries, the man page and the help pages) and C (`CONTRIBUTING.md` only); the fragment as a commit on the release branch.

**Documentation pages the plan changes:** `CONTRIBUTING.md`, `.devcontainer/README.md`, `docs/container-templates.md`. No wiki module. Promises for `/codeo:triage`, not filed now: the `origin/main` wording in `docs/gate.md` and `.devcontainer/README.md:340`, the empty-`gate.mode` wording in `docs/configuration.md` and `docs/troubleshooting.md`, and the git 2.31 floor in the `--help` pages and the man page.

**Intake questions resolved:** the version (criterion 1). No `/codeo:issue` filed; the `engineering` skills were not needed (no new components or technology choice).

### Footprint

```
files:      CONTRIBUTING.md, .devcontainer/README.md, docs/container-templates.md, changelog.d/529.md, docs/plans/2026-12-21-release-v1-5-1-531.md
wiki:       none
exclusive:  none
sequenced:  none
```


## Log

- 2026-12-21 — Q1-Q3 raised · cost: codeo 1.5.0 · 12m · fable-5-2 102k in + 926k cached / 7k out · sonnet-5-5 287k in + 6.5M cached / 32k out · time: model 4m59s · tools 6m55s · network 0m05s · engineer 0m00s · idle 0m00s · wall 11m59s · on linux-x86_64
- 2026-12-21 — planned: docs/plans/2026-12-21-release-v1-5-1-531.md · cost: codeo 1.5.0 · 42m · fable-5-2 102k in + 926k cached / 7k out · sonnet-5-5 331k in + 9.6M cached / 62k out · agy 19k in + 12k cached / 35k out (33k thinking, 3m49s, 1 run) · time: model 12m11s · tools 9m01s · network 0m15s · engineer 20m59s · idle 0m00s · wall 42m26s · on linux-x86_64
