# Close the low-priority QC leftovers (#239), round 3 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Answer QC round 2: correct `docs/handoff.md`'s `waits:` paragraph (G1, blocking) and fix the non-blocking findings G2, G3, G4, G6, G7 and G8.

**Architecture:** One behaviour change, in `scripts/lock.sh`'s `verify_conflict` (G2): it returns every conflicting ref, not the first, and `check_owner` words the refusal for one or several. Everything else is documentation wording.

**Tech Stack:** bash 3.2-portable shell; `tests/<name>.test.sh`; Markdown.

**Spec:** `.codeo/239/qc.md` round 2 (findings G1-G8) and `.codeo/239/plan.md`. Rounds 1 and 2 (`docs/plans/2026-11-29-close-low-qc-leftovers-239.md` and `…-round-2.md`) stand for everything this round does not change; their Global Constraints bind this round too.

## Global Constraints

- **Earlier constraints stand:** released `CHANGELOG.md` sections are never edited; nothing under `skills/**` and no `tests/*-skill.test.sh` is touched (so `skills/triage/SKILL.md:340` stays as it is: it describes only the archived state, which is still true); no test statement ends a pipeline in `grep -q`, `--quiet` or `--silent`; bash 3.2-portable.
- **G2's messages, exact.** `<ref>` is `refs/codeo/verify/<branch>`.
  - one conflicting ref (a prefix of `<ref>`, or the only ref below `<ref>/`): unchanged, `…the stale private ref <c> is in the way of <ref>: remove it with git update-ref -d <c>`
  - several refs below `<ref>/`: `codeo: could not check who owns #<N>: the stale private refs <c1>, <c2>[, …] are in the way of <ref>: remove them with git for-each-ref --format='delete %(refname)' <ref>/ | git update-ref --stdin`
  - Still returns 2, still not lifted by `--override`, and `lock.sh` deletes nothing. At most one ref can be a prefix of `<ref>` (git refuses a ref that is both a file and a directory), so only the below-`<ref>/` case can be plural.
- **G3's order, decided.** The removal-record delete runs on the branch first (`commit cleanup --drop`), then every clone deletes its own copy before its next `commit cleanup`. A clone that still holds the file when it runs `commit cleanup` adds it back; `/codeo:cleanup` step 0's `restore` no longer can, because the branch no longer has the file.
- **Recorded as accepted, no task:** G5 (`tests/live-signal.test.sh:333-334`'s stale `rc`, round 1's F4). The pull request description names it.
- **Documentation this round moves:** `docs/handoff.md` (Tasks 1 and 2), `docs/skills.md` (Task 3), `.sbx/README.md` (Task 4), `docs/dev-environment-sbx-evaluation.md` and `docs/release-checklist.md` (Task 5), `changelog.d/239.md` (Tasks 2 and 6).
- **Invariants:** none configured. **Shared environment:** none; no task carries `Needs lease:`. **Proof of done:** the `shell` suite has no `filter`; a code task's proof is its test file run directly, a documentation task's is the test file that pins the page (named per task) plus a `grep` the task names, and Task 6 runs `bash tests/run.sh`. No task runs on the engineer's host.
- **Commits:** one per task, staged by name.

## Review Focus

- **Several stale children** of one branch: both named, the one-liner clears them all (Task 2).
- **Exactly one stale child** keeps the singular message round 2 pinned (Task 2).
- **Pinned wording:** `tests/readme.test.sh`, `tests/skills-doc.test.sh` and `tests/install.test.sh` read the pages Tasks 1, 3, 4 and 5 edit; each task runs the one that applies.

## File Structure

| File | Task |
|---|---|
| `docs/handoff.md` | 1, 2 |
| `scripts/lock.sh`, `tests/lock-verify.test.sh`, `changelog.d/239.md` | 2 |
| `docs/skills.md` | 3 |
| `.sbx/README.md` | 4 |
| `docs/dev-environment-sbx-evaluation.md`, `docs/release-checklist.md` | 5 |
| `changelog.d/239.md` | 6 |

## Tasks

### Task 1: `waits:` describes the line the code prints (G1)

**Files:** Modify `docs/handoff.md:206-213`.

- [ ] **Step 1: rewrite the sentence** that runs from `then \`review — dossier archived\`` to `not for review)`. It must say: once `close` has archived the dossier (and the archive is not on the base branch yet) the line reads `/codeo:close` until `done/<N>/close.md` holds a `— pull request opened` round with its `#<number> <url>` line, and `review — dossier archived` after it; the read is of the pushed branch, with no GitHub lookup. Delete "the line does not look for a pull request" and the "none is open" window description. Check the order in the paragraph against `scripts/inflight.sh:261-268` before writing.
- [ ] **Step 2: proof.** `bash tests/skills-doc.test.sh` and `bash tests/inflight.test.sh` end `all cases passed`; `grep -c "does not look for a pull request" docs/handoff.md` prints `0`.
- [ ] **Step 3: commit** `docs(handoff): waits: reads the pull-request round of close.md (#239)`.

### Task 2: every stale child ref is named (G2)

**Files:** Modify `scripts/lock.sh` (`verify_conflict`, `check_owner`), `tests/lock-verify.test.sh`, `docs/handoff.md:103-105`, `changelog.d/239.md:5`.

- [ ] **Step 1: failing tests** in `tests/lock-verify.test.sh`, real git, in the style of `a stale child ref is named`: `several stale child refs are all named`: branch `feat2` on origin, `refs/codeo/verify/feat2/y` and `…/z` present → exit 1, the output contains `the stale private refs refs/codeo/verify/feat2/y, refs/codeo/verify/feat2/z are in the way of refs/codeo/verify/feat2: remove them with git for-each-ref --format='delete %(refname)' refs/codeo/verify/feat2/ | git update-ref --stdin`; and `the one-liner the message names clears the refusal`: run it in the repo, `run_verify` again → exit 0. The existing single-child case must keep passing unchanged.
- [ ] **Step 2: run** `bash tests/lock-verify.test.sh`. Expected: the two new cases FAIL (one ref named, singular wording).
- [ ] **Step 3: implement.** `verify_conflict` drops `--count=1` and prints every ref below `<ref>/`, one per line (the prefix walk still returns at its first hit); `check_owner` reads them into a list, uses the singular message for one and the plural one for several (join with `, `). Update the function's header comment.
- [ ] **Step 4: docs.** `docs/handoff.md:103-105`: after "a stale private ref in the way (the message names it and `git update-ref -d <ref>`)" add that several refs below the branch's are all named, with one command that removes them. `changelog.d/239.md:5`: the same, one clause.
- [ ] **Step 5: proof.** `bash tests/lock-verify.test.sh`, `bash tests/lock.test.sh`, `bash tests/skills-doc.test.sh` and `bash tests/changelog.test.sh` each end `all cases passed`.
- [ ] **Step 6: commit** `fix(lock): every stale child ref is named, with one command (#239)`.

### Task 3: the removal-record delete cannot be undone by `restore` (G3)

**Files:** Modify `docs/skills.md:264`.

- [ ] **Step 1: reorder the procedure.** First one engineer runs `intake.sh commit cleanup "<message>" --drop cleanup/removed/<N>.md`, which removes the file from the intake branch. Then every engineer, the one who ran it included, deletes their local `.codeo/intake/cleanup/removed/<N>.md` before their next `commit cleanup`: a clone that still holds the file adds it back at that commit, but `/codeo:cleanup`'s `restore` no longer writes it, since the branch lacks it. Keep "The issue is then not recorded, and `cleanup.sh record <N>` can record it again." Run the sequence once in a scratch clone from `tests/cleanup.test.sh`'s fixtures before writing it, as round 1's task did.
- [ ] **Step 2: proof.** `bash tests/skills-doc.test.sh` and `bash tests/cleanup.test.sh` end `all cases passed`; `grep -c "every other engineer deletes their local" docs/skills.md` prints `0`.
- [ ] **Step 3: commit** `docs(skills): drop the removal record on the branch first (#239)`.

### Task 4: the SSH sign-in warning is a macOS note (G4)

**Files:** Modify `.sbx/README.md:48-60`.

- [ ] **Step 1: split the first `## On every host` bullet.** Keep `sbx secret set github --command 'gh auth token'` there. Move the `sbx setup ssh` sentence, with its "could not pre-trust the host key" warning, under `## On macOS`, worded as what the macOS trial printed; say that on WSL2 the program is `sbx.exe` and that Linux was not tried. Leave the lead-in "These hold on Linux, macOS and WSL2 alike" and the git-identity bullet.
- [ ] **Step 2: proof.** `bash tests/readme.test.sh` and `bash tests/sandbox.test.sh` end `all cases passed`; `grep -n "pre-trust" .sbx/README.md` prints one line, under `## On macOS`.
- [ ] **Step 3: commit** `docs(sbx): the SSH sign-in warning is a macOS note (#239)`.

### Task 5: two sentences say what their evidence is (G6, G7)

**Files:** Modify `docs/dev-environment-sbx-evaluation.md:554`, `docs/release-checklist.md:84-89`.

- [ ] **Step 1: G6.** Read the T14 record at `:520-556` and replace "The later `codeo rm 176 --sandbox` is inferred from the `removed` row, not pasted." with a sentence that names which `rm` the one pasted `removed` row belongs to (the first, `:545-549`) and says the `rm` after the second `codeo issue` was not pasted and left no row in the record.
- [ ] **Step 2: G7.** In step 6's "do not move" group, widen the lead-in to "stubs that only order tags, are asked for (found or not), or are refused", and drop the parenthetical that holds `v1.0.5` there: list it with the asked-for release (`v9.9.9`) as "asked for with `--version` (`v1.0.5`, which also orders tags)" or similar, keeping the sentence true to `tests/install.test.sh`.
- [ ] **Step 3: proof.** `bash tests/install.test.sh` and `bash tests/readme.test.sh` end `all cases passed`; `grep -c "inferred from the \`removed\` row" docs/dev-environment-sbx-evaluation.md` prints `0`.
- [ ] **Step 4: commit** `docs(sbx,release): say what the T14 row and the do-not-move group show (#239)`.

### Task 6: the fragment names the right disagreement; whole suite (G8)

**Files:** Modify `changelog.d/239.md:11`.

- [ ] **Step 1: reword** "where they disagreed with what the scripts print" to cover both kinds: the pages disagreed with what the scripts print, and `docs/release-checklist.md` with `tests/install.test.sh`. Keep the header lines.
- [ ] **Step 2: proof.** `bash tests/changelog.test.sh` ends `all cases passed`; then `bash tests/run.sh` ends `all cases passed`, exit 0; `bash scripts/containers.sh --check` prints only `containers: ok` lines.
- [ ] **Step 3: commit** `docs(changelog): the #239 fragment names both disagreements (#239)`.

## Documentation check

Task 1 corrects the page the `waits:` change moved and round 1's plan missed; Tasks 2-5 correct pages the earlier rounds wrote. No page beyond these describes the changed behaviour.
