# Make `tests/init.test.sh` independent of the container it runs in — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The case "doctor's fail lines are not just the ruleset rows, plugin-pin and plugin-allow" in `tests/init.test.sh` gives the same result in a codeo dev container, on a host, and in a sandbox, because the test sets up the machine markers doctor reads instead of inheriting the host's (#307).

**Architecture:** Doctor's `image` row is printed only when `/.dockerenv` (or `/run/.containerenv`) exists and the sandbox mark does not (`scripts/doctor.sh:727-728`); `image-check.sh` then compares the container's recorded Dockerfile hash with the Dockerfile in the clone doctor runs in. In this test that clone is the scratch project `shop`, whose rendered Dockerfile can never match the container's image, so inside any codeo container, rebuilt or not, doctor prints a ninth fail line. The test points `CODEO_DOCKERENV`, `CODEO_CONTAINERENV` and `CODEO_SANDBOX_MARK` at files that do not exist, once near the top, as `tests/doctor.test.sh:101-102` does, so no `image` row is printed anywhere in the file. The case keeps its exact count of 8 and gains one assertion that no `image` row is printed, so the masking is itself tested. The `image` row keeps its coverage in `tests/doctor.test.sh` (seven cases) and `tests/image-check.test.sh`.

**Tech Stack:** bash, the repository's `tests/*.test.sh` pattern.

**Spec:** none; the issue (`.codeo/307/issue.md`) and the answers to Q1-Q3 in `.codeo/307/plan.md` are the design.

## Global Constraints

- Only `tests/init.test.sh` changes among code files; `scripts/doctor.sh` and `image-check.sh` are untouched (the issue's out of scope: what doctor's `image` row checks). `changelog.d/307.md` is the one other file.
- The case's count stays exactly 8 and its three `grep` conditions stay, so a fail line outside the intended set still fails it (criterion 3). The new assertion adds a check; it removes none.
- The masking is a file-level `export`, not a per-call prefix (Q1), so every case in the file that runs doctor is host-independent.
- Overlap (Q3, proceed and coordinate): #293 also edits `tests/init.test.sh`, in hunks near lines 292, 330 and 452; this plan touches lines near 29 and 79. Whichever merges second rebases and re-counts the case's fail lines, since #293's `plugin.sha` work runs in the same doctor call.
- Tests run under `set -euo pipefail`: no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`).
- `tests/manpage.test.sh` fails at base (`mandoc` warning at `.devcontainer/codeo.1:191`, an empty `.PP`). It is out of this plan (Q2): it is filed as its own issue and listed in #307 (Task 3), which is what criterion 4 allows. `bash tests/run.sh` therefore ends `failed: manpage.test.sh` until that issue lands, and the proof for criterion 4 says so.
- Documentation: no page under `docs/` moves; no documented behaviour changes. The one documentation task is the changelog fragment (Task 2). No wiki module is configured.
- No shared environment is configured, so no task carries a lease marker, and no task runs on the engineer's host.
- Footprint `exclusive:` is `none`: `tests/init.test.sh` matches no `skill` glob.

## Review Focus

- The failing-first run: in a codeo container, the new assertion fails on the unmodified file with the `image` row in the output, before the masking is added (Task 1 step 2).
- The masking comes after `export HOME=...`, so the `CODEO_SANDBOX_MARK` default (`$HOME/.codeo-sandbox`) is not what is relied on.
- No other case in the file changes result: Task 1's last step runs the whole file.

---

### Task 1: Mask the container markers and assert no `image` row

**Files:**
- Modify: `tests/init.test.sh` (a new `export` after the `export PATH="$work/bin:$PATH"` line, about line 29; one assertion in `an_unattended_run_adopts_another_project`, after the line that counts the `fail ` lines, about line 79)

- [ ] **Step 1: Write the failing assertion.** In `an_unattended_run_adopts_another_project`, directly after the `[[ $(grep -c '^fail ' "$work/out") == 8 ]] && … || fail "doctor's fail lines …"` line, add `! grep -Eq '^[a-z]+ image:' "$work/out" || fail "doctor printed an image row, so the case reads the host's container state: $(grep -E '^[a-z]+ image:' "$work/out")"`. The count line is unchanged.
- [ ] **Step 2: Run to see it fail.** Run: `bash tests/init.test.sh`. Expected, in a codeo dev container: exit 1 and `FAIL: doctor's fail lines are not just the ruleset rows, plugin-pin and plugin-allow: …` with the `fail image: the image was built from a different Dockerfile …` line in it (the count is 9, so the older line fails first). Outside a container the file passes and this step shows no failure; say so in `implement.md` rather than judging the step done.
- [ ] **Step 3: Mask the markers.** After `export PATH="$work/bin:$PATH"`, add a comment and `export CODEO_DOCKERENV="$work/no-dockerenv" CODEO_CONTAINERENV="$work/no-containerenv" CODEO_SANDBOX_MARK="$work/no-sandbox-mark"`. The comment says why: doctor prints its `image` row only inside a container, and compares the container's image with the scratch project's own Dockerfile, which never matches; the row is covered by `tests/doctor.test.sh` and `tests/image-check.test.sh`.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/init.test.sh`. Expected: last line `all cases passed`, exit 0, in the dev container with no `codeo home --rebuild` (criterion 1).
- [ ] **Step 5: Prove a stray fail line still fails (criterion 3).** Temporarily change `== 8` to `== 7` in the working tree, run `bash tests/init.test.sh`, and expect exit 1 with `FAIL: doctor's fail lines …`; restore the `8`. `git diff tests/init.test.sh` must then show only the Task 1 hunks.
- [ ] **Step 6: Prove the other suites that cover the row are untouched.** Run: `bash tests/run.sh doctor` then `bash tests/run.sh image-check`. Expected: each ends `all cases passed`.
- [ ] **Step 7: Commit** `tests/init.test.sh` with `fix: tests/init.test.sh no longer reads the host container's image state (#307)`.

**Proof of done:** `bash tests/init.test.sh` ends `all cases passed`, run in a codeo dev container and again with `env -u CODEO_CMD_MODE -u CODEO_IMAGE_DOCKERFILE_SHA256 -u CODEO_IMAGE_REF bash tests/init.test.sh` (the same result on a host with no recorded image; criterion 2).

### Task 2: Changelog fragment

**Files:**
- Create: `changelog.d/307.md`

- [ ] **Step 1: Write `changelog.d/307.md`**: header line `Safe to bump mid-workflow: yes`, a blank line, then one bullet: `- tests/init.test.sh passes in a codeo container whatever image it was built from, so the full suite no longer fails on the doctor image row there (#307).`
- [ ] **Step 2: Prove it assembles.** Run: `bash tools/changelog.sh cat`. Expected: exit 0, output contains `(#307)`.
- [ ] **Step 3: Commit** with `docs: changelog entry for #307`.

**Proof of done:** `bash tools/changelog.sh cat | grep -F '(#307)'` prints the bullet.

### Task 3: List the remaining failure in #307

**Files:** none (GitHub only)

- [ ] **Step 1: File the manpage failure** as its own issue through `/codeo:issue` (done at the hand-off of this plan, Q2); the number is `<M>`.
- [ ] **Step 2: Run the suite.** Run: `bash tests/run.sh`. Expected: last line `failed: manpage.test.sh` and no other file named (about nine minutes in this container); `init.test.sh` is not listed. If another file fails, it is listed in the issue as well.
- [ ] **Step 3: Say it in #307.** After the engineer's yes (it posts to a public issue), run: `gh issue comment 307 --body "bash tests/run.sh after this change: only manpage.test.sh fails (mandoc: .devcontainer/codeo.1:191:2: WARNING: skipping paragraph macro: PP empty); filed as #<M>."` with `<M>` filled in.

**Proof of done:** `gh issue view 307 --json comments --jq '.comments[].body' | grep -F 'manpage.test.sh'` prints the comment (criterion 4's "listed in the issue").
