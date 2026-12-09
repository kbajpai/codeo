# Run the live checks and post-merge steps (#294) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every live check #194, #201, #267, #268 and #271 left to the engineer has been run on a real host and its output recorded on #294; the docs' macOS, WSL2 and Linux statements match what was observed; and the footprint decision is recorded.

**Architecture:** A verification plan: no product code changes. Tasks 1-6 run commands (Task 1 in this container, Tasks 2-6 on real hosts) and write their output to `.codeo/294/implement.md`. Task 7 posts that output to #294. Task 8 edits only the doc sentences whose truth the runs changed. Task 9 records the footprint decision. A defect a run finds is filed with `/codeo:issue` (Task 10) and not fixed here.

**Tech Stack:** bash; `tools/rulesets.sh`, `scripts/doctor.sh`, `tests/serve-live.sh`, `codeo home`, `docker`, `gh`, `scripts/github.sh`.

**Spec:** none; the issue (`.codeo/294/issue.md`) and the answers to Q1-Q8 in `.codeo/294/plan.md` are the design.

## Global Constraints

- Nothing is fixed here (issue, Out of Scope). A failing check is recorded verbatim and filed as its own issue (Task 10); its docs line is then left as it was.
- A host task not run leaves its "not verified" statement alone (Q2). Docs are changed only to say what was observed (acceptance criterion 2).
- Tasks 2-6 run on the engineer's host and Task 1 in this container; none runs against a shared environment (none is configured), so no task carries `Needs lease:`.
- Posting to or editing #294 (Tasks 7 and 9) publishes outward; `/codeo:implement` does it only at the engineer's go-ahead (Q5).
- Host commands are single, shell-neutral commands (`bash <script>` or a plain `codeo`/`docker` call). Task 2's `--issue`/`--branch` values and Task 5's `<name>=<user>@<address>` pool entries are the engineer's, supplied at run time (Q3): the plan files and initialises nothing, and the engineer runs `codeo rm <issue>` for each container the run leaves.
- Invariants: none configured (`.invariants` unset), so no invariant check applies.
- Documentation: Task 7 moves `.devcontainer/README.md` (lines 345, 385, 386), `docs/setting-up.md:103` and `docs/quickstart.md:168`. `CHANGELOG.md:79` is released history and is not edited. No wiki module is configured. No changelog fragment: nothing in the shipped plugin changes behaviour.
- Footprint decision (Q7): accepted as is. Evidence in Task 8. `/codeo:plan` is not changed.
- Footprint `exclusive:` is `none`: no file falls under the `skill` resource's globs (`skills/**`, `tests/*-skill.test.sh`).

## Where each result comes from

| Check | Source | Result goes to |
|---|---|---|
| Rulesets, doctor rows | #194 Task 15, #201 Task 9; applied live by #310 | Task 1 |
| `serve-live.sh`, real init, VS Code attach | #267 Task 10 | Task 2 |
| Mac pool check | #268 Task 12 | Task 3 |
| WSL2 pool check | #268 Task 12 | Task 4 |
| Pool rotation over SSH (optional) | #268 `implement.md:19` | Task 5 |
| Image drift, BuildKit export | #271 Task 8 | Task 6 |

```mermaid
flowchart LR
  T1[1 rulesets, this container] --> R[(implement.md)]
  T2[2 Linux] --> R
  T3[3 Mac] --> R
  T4[4 WSL2] --> R
  T5[5 pool rotation] --> R
  T6[6 image drift] --> R
  R --> T7[7 post to #294]
  R --> T8[8 docs match observed]
  T7 --> T9[9 footprint decision]
  R --> T10[10 file defects]
```

## Review Focus

- Task 1 reads live state and changes nothing; if `check` exits non-zero the drift is a defect (Task 10), not something this plan applies over.
- Task 2's real start leaves `codeo-<owner>-<issue>` running; leaving it up is a leak, so its proof ends with `codeo rm`.
- Task 6 must run from a checkout that is not on `main`, or the BuildKit export is never exercised (`codeo-container.sh:398-427`, `:497`).
- Task 8 must not delete the `not verified` literal while `tests/host-launch.test.sh:541` still requires it.

---

### Task 1: Rulesets and doctor, re-checked

**Files:** none changed. Result: `.codeo/294/implement.md`.

Runs here: this container's `gh` carries the admin token (`.codeo/done/310`). #310 applied the rulesets on 2026-12-08, so this task only reads (Q1).

- [ ] **Step 1: Read the live rulesets against the files**

Run: `bash tools/rulesets.sh check`
Expected: exit 0, no output.

- [ ] **Step 2: Read doctor's ruleset rows**

Run: `bash scripts/doctor.sh`
Expected: `ok` on `ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, `ruleset-claims` and `plugin-allow`; any other row's state is copied as printed.

- [ ] **Step 3: Record both outputs and exit codes under `## #194/#201` in `.codeo/294/implement.md`.**

**Proof of done:** `bash tools/rulesets.sh check; echo "exit=$?"` prints `exit=0`, and `bash scripts/doctor.sh | grep -c '^ok ruleset'` prints `7` (the seven `ruleset*` rows).

### Task 2: Linux — `serve-live.sh`, a real `/codeo:init`, a VS Code attach

**Files:** none changed. Result: `.codeo/294/implement.md`.
Runs on: the engineer's host

Prerequisites (`tests/serve-live.sh:9-12`): Docker answering `docker info`, `ssh-keygen`, a running `sshd` reachable at `host.docker.internal`, `codeo` on PATH, the home image (`codeo home` once), `gh` signed in. `<issue A>` and `<branch A>` are the engineer's (Q3): the branch is on origin and holds `.codeo/<issue A>/init.md`.

- [ ] **Step 1: Run the stubbed and live checks**

Run: `bash tests/serve-live.sh --issue <issue A> --branch <branch A>`
Expected: first line `platform: linux`, every later line `ok` or `skip <what>: <why>`, a last line `summary: N ok, 0 FAIL, N skip`, exit 0.

- [ ] **Step 2: A real `/codeo:init` from the home container**

In the home container run `/codeo:init #<a spare issue>`. Expected: it ends with `codeo-<N>` running and the lock taken.

- [ ] **Step 3: Attach VS Code** to that container by the README's steps (`.devcontainer/README.md`, "Attach"). Expected: the window opens in `/workspaces/...` with the repository checked out.

- [ ] **Step 4: Record** the `summary:` line, the `skip` lines, and for Steps 2-3 what was seen, in `implement.md`.

- [ ] **Step 5: Clean up:** `codeo rm <issue A>` and `codeo rm <the spare issue>`.

**Proof of done:** `bash tests/serve-live.sh --issue <issue A> --branch <branch A>; echo "exit=$?"` prints `exit=0` and a `summary:` line with `0 FAIL`.

### Task 3: macOS — the live pool check

**Files:** none changed. Result: `.codeo/294/implement.md`.
Runs on: the engineer's host

On the Mac, with Remote Login on and the home image built.

- [ ] **Step 1:** Run: `bash tests/serve-live.sh`
Expected: first line `platform: macos`, no `FAIL` line, `summary:` with `0 FAIL`, exit 0.

- [ ] **Step 2: The keychain check** (`.devcontainer/README.md:345`): run `codeo go` once from the Mac and note whether `security show-keychain-info` is read without a prompt. Record what was seen.

- [ ] **Step 3: Record** the output in `implement.md`.

**Proof of done:** `bash tests/serve-live.sh; echo "exit=$?"` prints `platform: macos`, then `exit=0`.

### Task 4: WSL2 — the live pool check

**Files:** none changed. Result: `.codeo/294/implement.md`.
Runs on: the engineer's host

In the WSL2 distribution that runs `sshd` and the container engine (Docker Desktop's WSL integration is not supported).

- [ ] **Step 1:** Run: `bash tests/serve-live.sh`
Expected: first line `platform: wsl2`, no `FAIL` line, `summary:` with `0 FAIL`, exit 0.

- [ ] **Step 2: Record** the output in `implement.md`.

**Proof of done:** `bash tests/serve-live.sh; echo "exit=$?"` prints `platform: wsl2`, then `exit=0`.

### Task 5: Pool rotation over SSH (optional)

**Files:** none changed. Result: `.codeo/294/implement.md`.
Runs on: the engineer's host

Only when the Mac and WSL2 are reachable over SSH from the Linux host. A second start of one issue is refused, so rotation needs two issues (`.codeo/done/268/implement.md:19`). All values below are the engineer's (Q3).

- [ ] **Step 1:** Run: `bash tests/serve-live.sh --pool mac=<user>@<mac address> --pool wsl=<user>@<wsl address>[:<port>] --issue <issue A> --branch <branch A> --issue2 <issue B> --branch2 <branch B>`
Expected: `ok` lines for the pool and rotation checks, no `FAIL`, exit 0.

- [ ] **Step 2: Record** the output; `codeo rm <issue A>` and `codeo rm <issue B>`.

**Proof of done:** the Step 1 command exits 0 with `0 FAIL` in its `summary:` line. Skipped, the task is recorded as "not run" and Tasks 3-4 stand alone.

### Task 6: Image drift and the BuildKit remote export

**Files:** none changed except a one-line comment in `.devcontainer/Dockerfile` that Step 5 undoes. Result: `.codeo/294/implement.md`.
Runs on: the engineer's host

From the #294 branch checkout, not `main` (Q6): `choose_context` then builds from the remote and runs the `-o type=local` export.

- [ ] **Step 1:** Run: `codeo home --rebuild`
Expected: `codeo-container: building … from … (…)`, then `codeo-container: built from <12 hex>, Dockerfile <12 hex>`, and no `note: could not fetch` line (`codeo-container.sh:510`).

- [ ] **Step 2:** Run: `docker image inspect codeo-dev:codeo-home`
Expected: `Config.Labels` holds `codeo.dockerfile.sha256` (64 hex) and `codeo.ref`.

- [ ] **Step 3:** In the new home container run `/codeo:doctor`. Expected: the `image` row `ok`, text `match: the Dockerfile matches …`.

- [ ] **Step 4:** Add one comment line to `.devcontainer/Dockerfile`, run `/codeo:doctor` again. Expected: the `image` row fails with `mismatch: … rebuild it with codeo home --rebuild`.

- [ ] **Step 5:** Run: `git checkout .devcontainer/Dockerfile`. Expected: `git status --short` prints nothing for that file.

- [ ] **Step 6: Record** all outputs in `implement.md`.

**Proof of done:** `docker image inspect codeo-dev:codeo-home --format "{{index .Config.Labels \"codeo.dockerfile.sha256\"}}"` prints 64 hex characters.

### Task 7: Post the results to #294

**Files:** none changed in the repository. Result: comments on, and the body of, issue #294.

Needs the engineer's go-ahead (Q5): it publishes to the issue.

- [ ] **Step 1:** For each of Tasks 1-6 write the command output (or the defect issue's number) to a scratch file outside the repository (`.codeo/294/` is not for scratch) and post it: `bash scripts/github.sh pr comment 294 <that file>`.

- [ ] **Step 2:** Tick each box in the issue body whose check passed or whose defect is filed: fetch the body, set the matching `- [ ]` to `- [x]` in a scratch copy, and `gh api -X PATCH repos/kbajpai/codeo/issues/294 -F body=@<scratch copy>`.

**Proof of done:** `bash scripts/github.sh pr comments 294` prints JSON containing each posted comment's first line, and `gh api repos/kbajpai/codeo/issues/294 --jq .body | grep -c '\[x\]'` prints the number of ticked boxes.

### Task 8: The docs match what was observed

**Files:**
- Modify: `.devcontainer/README.md` (lines 345, 385, 386)
- Modify: `docs/setting-up.md:103`, `docs/quickstart.md:168`
- Modify (only if needed): `tests/host-launch.test.sh:541`

For each platform a task ran and passed, replace "not verified" with what was observed, naming the date; a platform that was not run or failed keeps its sentence. The Linux sentence in `docs/setting-up.md:103` and `docs/quickstart.md:168` ("has run on a Linux host alone") is made true by Task 2 or is reworded to the real state (Q4). Keep the literal `not verified` in `.devcontainer/README.md` while any platform still carries it; when none does, change `tests/host-launch.test.sh:541` to drop that needle in the same step. The statements describe what the system does; the why stays in the plans.

- [ ] **Step 1:** Write the failing check first: change the wording in `.devcontainer/README.md:385-386` and run `bash tests/host-launch.test.sh`. Expected before the test needle is settled: a failure naming the `not verified` word when no platform still says it, otherwise a pass.

- [ ] **Step 2:** Edit the five sentences, then `tests/host-launch.test.sh:541` only if Step 1 failed.

- [ ] **Step 3:** Run: `bash tests/run.sh`. Expected: exit 0.

**Proof of done:** `bash tests/host-launch.test.sh; echo "exit=$?"` prints `exit=0`, and `bash tests/run.sh` exits 0 (the `shell` suite has no single-test filter).

### Task 9: Record the footprint decision

**Files:** none changed. Result: a comment on #294 and `.codeo/294/implement.md`.

Decision (Q7): accept as is; `/codeo:plan` gets no check. Evidence to post:
- The misses were consequences of work the plan called for: a hand-kept count or list in a test (`tests/readme.test.sh`, `tests/containers.test.sh`), per-script help and man tests, doc pages stating counts, and release tooling (#199, #267, #268, #271, #272).
- `qc-verdict` already fails a round-2+ plan whose footprint omits any `overlap.sh --outside` path, and `/codeo:qc` reports them non-blocking on round 1 (`skills/qc/SKILL.md:200-208`).
- The only blocking one (#271's `docs/skills.md`) was caught by `/codeo:qc` and fixed in a plan round.
- A plan-step check would change `skills/plan/SKILL.md` and its tests, which this issue's Out of Scope rules out.

- [ ] **Step 1:** Post the decision with that evidence: `bash scripts/github.sh pr comment 294 <scratch file>` (at the engineer's go-ahead, as Task 7).

**Proof of done:** `bash scripts/github.sh pr comments 294` prints JSON containing `footprint`.

### Task 10: File each defect found

**Files:** none changed.

- [ ] **Step 1:** For each check that failed, run `/codeo:issue` with the verbatim output; put the number it returns in `implement.md` and in Task 7's comment.

**Proof of done:** `gh issue view <number> --repo kbajpai/codeo --json number` prints each filed number; with no failed check the step records "no defects" and has nothing to run.
