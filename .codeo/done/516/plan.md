# Issue #516 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/516 |
| Branch | `feat/516-release-v1-5-0-main` |
| Updated | 2026-12-20 |

## Where this stands

Planned and approved: `docs/plans/2026-12-20-release-v1-5-0-516.md` (unstaged). Q1-Q2 are answered and nothing is open. Next is `/codeo:implement`, which runs Part 1 (Tasks 1-5) on this branch.

## Questions

### Q1 — How is the work split into pull requests, and in what order?

**Why it matters:** the release pull request on `release/v1.5.0` carries no dossier and only what `tools/release.sh prepare` writes, so any documentation fix (criterion 4) cannot ride in it. The tag is cut from the release commit, so a documentation fix that merges after the tag ships in the next release, not in `v1.5.0`.
**Options:**
- **Two pull requests, docs first, as #467 and #483 did (recommended).** Part 1 is this branch: the documentation fixes (Q2) and the dossier; `/codeo:close` opens it with `Refs #516`, so the issue stays open. You merge it. Part 2 starts from the merged `main`: pins, `release/v1.5.0` from `origin/main`, your merge, your `publish`, your update and rebuild, then the proofs on #516 and it closes.
- **Release only, documentation after.** One pull request now (the dossier merges with the issue's own close); the drift in Q2 is fixed in a later issue and ships in `v1.5.1` or later. `v1.5.0` is tagged with pages the code contradicts, which criterion 4 forbids.
- **Docs in the release pull request:** not possible; that branch carries no dossier, and `prepare` refuses a tree that is not clean.

**Answer:**
Two pull requests, docs first (the recommended option).

### Q2 — How much of the documentation drift the audit found is fixed in this issue?

**Why it matters:** criterion 4 says `README.md` and `docs/` "match what `v1.5.0` does". A read-only audit of every commit since `v1.4.0` against the code at `31a7a72` (each finding re-checked by me against the code) found no page that gets a fragment's behaviour wrong except the three in A, plus lagging summaries in B. Each fixed page is a task with its own proof, so the answer sets the size of Part 1. Note on the man page: `codeo.1` is a covered file of `SHA256SUMS` and has a template, a rendered copy and an embedded copy inside the template `codeo`, so an edit there is followed by `bash tools/man-embed.sh` and `bash scripts/containers.sh --force` on this branch, and `prepare` redoes both.
**Options:**
- **A: the wrong statements (recommended).** (1) `docs/handoff.md:706` says the `meta` hand-off's next goal is always "nothing further"; since #496 it is the rebuild or recovery command when `Image freshness` shows `❌` or `No host record:` named one (`skills/meta/SKILL.md:25-27`). (2) `CONTRIBUTING.md:77` says "every macOS host checkout of this repository gets `fail gate`" a few lines after saying a user's own `codeo gate config set mode github` stops it (#489); the second sentence needs "unless that checkout's user sets their own mode". (3) `README.md:74`, the `/codeo:meta` row, describes only the stored host record, not the live table first, the checkout and image facts, and `--verbose`; `docs/skills.md:7` and `:21` say the same in fewer words. (4) The `XDG_CONFIG_HOME` text in `codeo.1:336-337` and `.devcontainer/README.md:276` omits that a relative value is ignored (#493, `lib/gate-user.sh:24-26`); `docs/gate.md:80` already says it.
- **B: A, and the other lagging summaries.** `codeo.1` and `.devcontainer/README.md:276` omit `codeo gate config get`, which the gate script itself calls plumbing outside `codeo gate`'s help (`scripts/gate.sh:10-13`), and that `watch` re-reads its settings every cycle (#493); `docs/troubleshooting.md:442` omits the "stored value that is not allowed" case of the `gate` row; `codeo.1:71-80` omits kind `volume` and a stopped container's `(label)` branch (#499); `codeo.1:93-102` omits #500's recovered-denial note. All are correct in a detailed page already; B adds length to the man page and four more tasks.
- **C: only the README row (3).** The smallest; `v1.5.0` then ships a hand-off table and a contributor page the code contradicts.

**Answer:**
Option A: the wrong statements (the recommended option).

## Notes

- 2026-12-20 — **Version confirmed (criterion 1).** `changelog.d/` on `main` at `31a7a72` holds thirteen fragments: #342, #362, #392, #412, #441, #487, #489, #491, #493, #495, #496, #499, #500. New user-facing behaviour (#489's per-user `codeo gate config`, #496's `codeo meta --verbose`, #499's `codeo ls` and richer `codeo list`, #342's `--boundary`) and no breaking change, so the minor bump `v1.5.0` is right. `git ls-remote --tags origin v1.5.0` is empty; `git tag` ends at `v1.4.0`. The issue's list names ten fragments; #412, #441 and #491 landed after it was filed and ship too, by the issue's own rule (everything merged when the release starts).
- 2026-12-20 — **`prepare v1.5.0` rehearsed** in a scratch clone of `origin/main` (`31a7a72`) on `release/v1.5.0`: `tools/pins.sh check` exit 0 before the bump; `prepare` exit 0, `containers.sh --check` green, `sha256sum -c SHA256SUMS` all `OK`; the thirteen fragments deleted; the section assembles as `## v1.5.0 — 2026-12-20`, `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`. No fragment carries a caution, so the section needs no step; my reading of the header lines the issue asks about: `Config schema` is right (nothing changes `.codeo/config.json`'s schema; #489's `gate.json` is a per-person file, not config), `Shared state: none` is right (no dossier or lock-file form was added), and `yes` is right (#489 and #342 are opt-in and read nothing a running workflow wrote). The suite on the rehearsed release commit was started and its result is read on resume; a failure there becomes a task in Part 1.
- 2026-12-20 — **The date.** `prepare` stamps today's UTC date (2026-12-20 at planning). Part 2's task passes `--date` as the UTC date the pull request opens, and checks it against `gh pr view --json createdAt`.
- 2026-12-20 — **Pins.** `tools/pins.sh check` passes now; Part 2's first task still runs `refresh` first, reads each `pins:` line as the checklist says, and commits the three Dockerfiles only when `git diff` is not empty. A key change needs `--accept-key` and your say.
- 2026-12-20 — **Documentation audit** (read-only, by a subagent; every claim in `## Questions` re-checked by me against the code). Checked and correct, one line per commit: #487, #489 (in `docs/gate.md`, `docs/configuration.md`, `docs/skills.md`, `docs/setting-up.md`), #496 (`docs/skills.md:393-420`, `.devcontainer/README.md:636`, `docs/setting-up.md:189`), #428 (test only), #392, #495, #500, #362, #499 (`.devcontainer/README.md`, `docs/quickstart.md`), #493 (`docs/gate.md`), #342 (`docs/review-engine.md`, `docs/troubleshooting.md`), #412, #491, #441 (lint only; no page states its rules). `README.md` otherwise holds: its links, anchors and the twelve skills it names resolve, the install claims match `install.sh`, 81 lines against the 200 limit. Not documentation findings: the first-run text in `docs/gate.md:243` and the spike's `agy 1.6.1` and `claude 2.1.353` claims cannot be verified from code.
- 2026-12-20 — **Page guards that constrain the edits** (read from the tests): `tests/readme.test.sh` keeps the README's five `##` headings and under 200 lines, resolves every backticked path, link and anchor, and pins the troubleshooting doctor entries and several exact sentences; `tests/links.test.sh` reads all live Markdown; `tests/skills-doc.test.sh` keeps `docs/skills.md`'s per-skill subheadings; `tests/manpage.test.sh`, `man-embed.test.sh`, `codeo-help.test.sh` and `completion.test.sh` keep the man page's section order and its coverage of every command, flag and variable `--help` names (plumbing such as `gate config get` is not in `--help`, so leaving it out passes); `tests/meta-skill.test.sh` and `tests/meta.test.sh` cover the skill and its output. A number in prose is the real count, computed by the command in its task.
- 2026-12-20 — **The suite on the rehearsed release commit, read (answers the note above).** `bash tests/run.sh` on the scratch clone after `prepare v1.5.0` fails two files. (a) `review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (want exit 15, got 127): the known sandbox failure from #483 (`rm` in this session's container is a harness wrapper); it is recorded, not fixed, and a failure of it in `publish`'s clean clone on the engineer's host is reported before anything is changed. (b) **A real defect, new here:** `tests/agy-spike-fixtures.test.sh:1454-1458` reads `changelog.d/362.md` unconditionally, so two cases (`changelog fragment has the three header lines`, `changelog fragment has a bullet ending (#362)`) fail once `prepare` deletes the fragment. `publish` runs the whole suite in a clean clone of the release commit and refuses on any failure, so without a fix `publish` would refuse. The repository's own pattern for this (`tests/clock-skills.test.sh:250-254`, `tests/host-launch.test.sh:847-850`) reads the fragment when it exists and falls back to `CHANGELOG.md`. Not a question: it is a task in Part 1 (Task 1), in scope because criterion 5 cannot pass otherwise and `tests/` is not out of scope. Every other file passed.
- 2026-12-20 — **Approved by the engineer** (the plan file is `docs/plans/2026-12-20-release-v1-5-0-516.md`, unstaged). The approval was given before the agy findings were shown; the added checks below were folded in afterwards and are said so in the closing message.

### agy review — 2026-12-20

Advisory, `agy` cue; two files sent (the draft, 19850 bytes, and the issue's acceptance criteria, 1089 bytes), `repoContext` false. One blocking, five non-blocking.
- **Blocking, taken:** Part 2 never brought the checkout to `main` before the rebuild, so Task 10 could prove nothing about `1.5.0`. Task 10 gains Step 1 (fetch, switch to `main`, fast-forward, `HEAD` equals Task 7's merge commit).
- **Taken:** Task 6 gains Step 2b (re-read `changelog.d/` on `origin/main` before `prepare`, criterion 1); Step 6 gains the `CODEO_VERSION` and `.TH` checks and a `D`-only check of the fragments; Task 10's heading says criterion 8 and its proof names both commands.
- **Taken in part:** the finding that a pin refresh puts three Dockerfiles in the release PR is right, and Step 6's expected file list now allows them. Its second half (the manifest going out of sync) is not: the Dockerfiles are seed files, so no managed file or manifest line changes, as the checklist says.
- **Not taken, said plainly:** the five lagging summaries left out by Q2 option A are omissions in detailed-page-correct text, with one exception worth knowing: `codeo.1`'s `codeo list` KIND list names three kinds and omits `volume`, so it is a closed list that is incomplete rather than a missing sentence. The engineer chose option A; it is a promise for `/codeo:triage`, not fixed here.

- 2026-12-20 — **Not questions.** `inflight.sh --except 516`: `no other workflow in flight`, and no pull request is open. No invariants document, no shared environment (no `Needs lease:` task) and no `wiki` module are configured; the plan overlay has no `plan-shape`, `proof-of-done` or `wiki-rules` section (exit 3 each), so the generic shape and the existing pages' conventions apply. The lock's `host` is `container`, so `publish`, the update and rebuild are marked `Runs on: the engineer's host`, each a single neutral command, so no shell question is needed. The `skill` exclusive resource covers `skills/**` and `tests/*-skill.test.sh`; no option in Q2 touches either, so the footprint's `exclusive:` is `none`. Out of scope by the issue and not planned: changing `docs/release-checklist.md` or `tools/release.sh`, and post-release housekeeping (step 9).

## Outcome

Plan saved to `docs/plans/2026-12-20-release-v1-5-0-516.md` (unstaged, approved by the engineer). Shape: a plan under `docs/plans/` with checkbox tasks, in two parts (Q1: two pull requests, docs first): Part 1 on this branch (Tasks 1-5), Part 2 after it merges (Tasks 6-11). No reference doc.

**Decisions:**
- Version `v1.5.0`, confirmed against the thirteen fragments on `main` at `31a7a72`; the assembled section reads `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`. Rehearsed `prepare v1.5.0` in a scratch clone: exit 0, sums all `OK`.
- Q1: two pull requests, docs first, so the fixes ship in the tag. Q2 option A: four wrong statements fixed (`docs/handoff.md` `meta` row; `README.md` and `docs/skills.md` `meta` wording; `CONTRIBUTING.md` macOS `doctor` sentence; `XDG_CONFIG_HOME` in `codeo.1` and `.devcontainer/README.md`).
- Found by the rehearsal, not asked: `tests/agy-spike-fixtures.test.sh` reads `changelog.d/362.md` and fails once `prepare` deletes it, which would make `publish` refuse; Task 1 fixes it with the repository's own fall-back-to-`CHANGELOG.md` pattern. The known sandbox failure in `review.test.sh` is recorded, not fixed.
- The agy review (advisory) added a checkout-to-`main` step before the rebuild, a re-check of the fragments when Part 2 starts, and the `CODEO_VERSION` and `.TH` checks.

**Options rejected:** release only with the docs after; docs inside the release PR (not possible); Q2 options B (the other lagging summaries) and C (README row only).

**Documentation pages the plan changes:** `docs/handoff.md`, `README.md`, `docs/skills.md`, `CONTRIBUTING.md`, `templates/containers/.devcontainer/codeo.1` (with its regenerated copies) and `.devcontainer/README.md`. No wiki module. Promises for `/codeo:triage`, not filed now: the five lagging summaries of Q2 option B, among them `codeo.1`'s `codeo list` KIND list omitting `volume`.

**Intake questions resolved:** the version (criterion 1). No `/codeo:issue` filed; the `engineering` skills were not needed (no new components or technology choice).

### Footprint

```
files:      tests/agy-spike-fixtures.test.sh, docs/handoff.md, README.md, docs/skills.md, CONTRIBUTING.md, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/codeo, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, docs/plans/2026-12-20-release-v1-5-0-516.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-20 — Q1-Q2 raised · cost: codeo 1.4.0 · 6m · fable-5-2 119k in + 1M cached / 6k out · sonnet-5-5 375k in + 12.8M cached / 42k out · time: model 6m15s · tools 0m05s · network 0m04s · engineer 0m00s · idle 0m00s · wall 6m24s · on linux-x86_64
- 2026-12-20 — planned: docs/plans/2026-12-20-release-v1-5-0-516.md · cost: codeo 1.4.0 · 22m · fable-5-2 119k in + 1M cached / 6k out · sonnet-5-5 425k in + 17.5M cached / 75k out · agy 19k in + 12k cached / 33k out (31k thinking, 3m32s, 1 run) · time: model 15m58s · tools 3m39s · network 0m07s · engineer 2m43s · idle 0m00s · wall 22m27s · on linux-x86_64
