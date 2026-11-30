# Issue (draft) — Correct the wording leftovers from #239, #243 and #249: doctor and meta docs, the no-language-runtime line, the plain-bash scope, two comments

## Questions

### Q1 — Approve the draft below (title, body, labels, priority)?
**Options:** approve · change (say what) · reject

**Answer:**

## Draft

**Title:** Correct the wording leftovers from #239, #243 and #249: doctor and meta docs, the no-language-runtime line, the plain-bash scope, two comments

**Labels:** `documentation`. **Priority:** `priority: low` — polish and a follow-up nobody is waiting on. **Issue Type:** none.

### Description

Non-blocking `/codeo:qc` findings on #239, #243 and #249 were accepted for those pull requests and never filed. Each is a sentence in a doc or comment that no longer says what the code does. Correct them together, wording only.

### Motivation / Context

Each is still present on `main`:

- **`/codeo:doctor` wording (#243 F6, F8).** `README.md:508` says *Checks from /codeo:doctor* "covers the lines `/codeo:doctor` prints"; the skill shows rows. `docs/container-templates.md:47` says `/codeo:doctor` "runs the same check in its `containers` line", and `.devcontainer/README.md:256` says the meta output "names" the LAN IP, Wi-Fi, OS version and engine, which is now the ⚠️ column.
- **No language runtime (#249 F3).** `.devcontainer/README.md:308`, "The Dockerfile has no language runtime", is no longer literally true of this repository's own image, which installs `python3`. The sentence is addressed to adopters of the template, whose Dockerfile still has none.
- **Plain-bash rule scope (#249 F6).** `CONTRIBUTING.md:7`, "Every script this repository commits, its tests included, is plain bash", also reads as covering the C# + Angular example's own sources under `examples/`.
- **Intake commit comment (#239 J1).** `scripts/intake.sh:122-124` and the "Several engineers push here at once" bullet in `docs/dossier.md` say a commit "puts this clone's copy of every file in the directory on the branch". That holds for `commit <N>`; `commit triage` and `commit cleanup` add only the caller's own run files, and `ledger.md` is merged by fingerprint.
- **Close wait window (#239 J2).** `scripts/inflight.sh:19-21` and `docs/handoff.md:374-376` describe the `/codeo:close` wait as the window from the archive push to `pr create`. The line stays `/codeo:close` until `close` writes the `#<number> <url>` record, after `pr create`; a close interrupted between the two shows `/codeo:close` with the pull request already open.

### Key Requirements

- Each sentence above says what the code does, in the present tense, without an issue number.
- Wording only: no script behavior, test or output changes. Any pinned phrase in a test (for example in `tests/inflight.test.sh`) stays matched, or the test is updated with it.

### Acceptance Criteria

- [ ] `README.md`, `docs/container-templates.md` and `.devcontainer/README.md` describe `/codeo:doctor` as rows or checks, not lines, and say the meta output marks the engine, LAN IP, Wi-Fi name and OS version through its ⚠️ column.
- [ ] `.devcontainer/README.md:308` says the shipped template's Dockerfile has no language runtime, and that this repository's own image adds `python3` as a tool.
- [ ] `CONTRIBUTING.md`'s plain-bash rule says what it covers (codeo's scripts, hooks and tests) and that the example projects are out of it.
- [ ] `scripts/intake.sh` and `docs/dossier.md` name which commands add every file in a directory and which add only the caller's run files.
- [ ] `scripts/inflight.sh` and `docs/handoff.md` say the `/codeo:close` wait ends when `close` writes the pull request record.
- [ ] `bash tests/run.sh` ends `all cases passed`.

### Out of Scope

- Code, output and test-assertion changes (issue #256 holds the code and test leftovers).
- Wording already released in `CHANGELOG.md`.

### Reference

- `.codeo/done/243/qc.md` (F6, F8), `.codeo/done/249/qc.md` (F3, F6), `.codeo/done/239/qc.md` (J1, J2); triage run `.codeo/intake/triage/2026-11-30.kbajpai.2.md` Q3-Q5. Related: #256.
