# Doctor's ruleset rows follow the committed gate mode Implementation Plan (#495)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `/codeo:doctor` decides whether to read and judge the base-branch rulesets from the repository's committed `gate.mode`, not from a person's own setting, so a person who is `local` over a `github` repository still hears about a missing or weakened ruleset, and the docs stop saying otherwise.

**Architecture:** `scripts/doctor.sh` keeps the effective mode (user layer, else committed) for the `gate` row, and keeps the committed mode in a second variable, `gate_repo_mode`, that alone drives the ruleset fetch guard and the seven-row skip. The `(your user setting)` suffix goes, because a user setting can no longer cause the skip. Six documentation pages and the script's header comment are corrected to say the same thing.

**Tech Stack:** bash 4.3+, `jq`, the project's `tests/*.test.sh` harness (`bash tests/run.sh <pattern>`), the stubbed `gh` in `tests/fixtures/doctor-lib.sh`.

**Spec:** the decisions in `.codeo/495/plan.md` (Q1-Q5, answered by the engineer); no separate reference doc.

## Global Constraints

No invariants document is configured for this project, so there is no invariant check; the constraints below are the project's own.

- The rule (Q1): the seven `ruleset*` rows are skipped (`ok … not checked, gate.mode is local`, no ruleset read) only when the **committed** `gate.mode` is exactly `local`. Any other committed value, including an absent one, reads and judges them, whatever the person's own setting is. A committed `local` is skipped even when the person's own setting is `github`.
- The `gate` row, and `gate.sh`'s own behaviour, still follow the effective mode (user layer, else committed). Nothing in `scripts/gate.sh` or `lib/gate-user.sh` changes.
- An unusable user file keeps producing its one `fail gate` row, and the ruleset rows follow the committed mode (issue criterion 3; already the case, pinned more strongly here).
- Out of scope, from the issue: `ruleset-claims` under `local` and the `plugin-pin` gap (#491, which starts from #495's merge, Q2); moving this repository's committed `gate.mode`; how the gate merges; #493 and #494. Sentences #494 owns are left alone: the `CONTRIBUTING.md` macOS paragraph, and the `invalid JSON` and `expected an object` wording in the `**gate.**` entry of `docs/troubleshooting.md`. This plan edits only the sentence about the ruleset rows in that entry.
- Documentation moved by this change (Q3): `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/release-checklist.md`, the header comment of `scripts/doctor.sh`, and `changelog.d/495.md`. Tasks 3-8 own the pages. No page is left for "nothing to document". The `wiki` module is not enabled. Historical records under `docs/plans/`, `.codeo/done/` and earlier `changelog.d/` fragments are not edited.
- Overlap with other workflows (Q4, Q5): #342 edits `docs/troubleshooting.md` at lines 12, 260 and 286; this plan edits only line 436. #392 edits `docs/release-checklist.md` around lines 103-105; this plan edits lines 70-84. Neither pair of hunks touches. No resource in the config's `resources[]` is touched.
- Order: every task is proved by the `shell` suite in the issue's own checkout. There is no shared environment, so no `Needs lease:` task, and the lock's host is `container`, so no task runs on the engineer's own host.

## Review Focus

Inputs the issue implies that no acceptance criterion names, most likely to bite first, each pinned by a test in the owning task:

1. A committed config with no `gate` block at all, and a user layer of `local`: the committed mode is absent, which counts as `github`, so the rows are read (Task 1, `doctor_gate_absent_committed_mode_with_user_local_reads_the_rulesets`).
2. A person who is `local` over a `github` repository that has no rulesets, or a weakened one: the rows must `fail` and `doctor` must exit 1, not print a quiet `ok` (Task 1, `doctor_gate_user_local_over_a_github_repository_reports_a_weak_ruleset`).
3. A person who is `github` over a committed `local`: the rows stay skipped and no ruleset call is made, with no `(your user setting)` suffix anywhere (Task 1, `doctor_gate_user_github_over_a_local_repository`).
4. A user file that cannot be used, over either committed mode: one `fail gate` row, and every ruleset row follows the committed mode, all seven, not only `ruleset` (Task 1, `doctor_gate_user_file_invalid_is_a_gate_fail`, strengthened).

```mermaid
flowchart TD
    A[doctor starts] --> B{committed gate.mode<br/>== local?}
    B -- yes --> S[seven ruleset rows:<br/>ok, not checked, gate.mode is local<br/>no ruleset read]
    B -- "no (github, absent, any other value)" --> R[rulesets read and judged<br/>for everyone]
    A --> E{effective mode<br/>user layer, else committed<br/>== local?}
    E -- yes --> G[gate row printed]
    E -- no --> N[no gate row]
```

---

## File Structure

| File | Responsibility |
|---|---|
| `scripts/doctor.sh` | `gate_repo_mode` (the committed mode) drives the ruleset fetch guard and the skip; the suffix and `gate_mode_src` go; the header comment is corrected. |
| `tests/doctor-3.test.sh` | Doctor cases for each combination of committed and own mode; one pin for the six pages' wording. |
| `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/release-checklist.md` | One sentence or paragraph each. |
| `changelog.d/495.md` (new) | The user-facing note. |

---

### Task 1: Doctor follows the committed mode for the ruleset rows

**Files:**
- Modify: `scripts/doctor.sh`, `tests/doctor-3.test.sh`

**Interfaces:**
- Consumes: the existing `gate_cfg '<json>'` (writes `.gate` into the scratch config and removes the user file) and `gate_user '<json>'` (writes the user file under the fixture repository's key) helpers, and the stub's knobs `GH_LOG`, `GH_CHECKS` (space-separated required-check names it reports), `GH_RULES_OMIT` (a rule type it leaves out), `GH_RULES_NONE`.
- Produces: in `scripts/doctor.sh`, `gate_repo_mode`, set in the config-usable block right after `gate_mode=$(cfg '.gate.mode // empty')` and before the user layer overwrites `gate_mode`; empty when the config has no `gate.mode`. The fetch guard (the `[[ $gate_mode != local ]]` around `fetch_start rules` and `rulesets`) and the skip (`elif [[ $gate_mode == local ]]`) both test `gate_repo_mode`. `gate_mode_src` and the `(your user setting)` suffix are removed. `gate_mode` keeps its meaning and still drives the `gate` row.

- [ ] **Step 1: Write the failing tests** in `tests/doctor-3.test.sh`, beside the other `doctor_gate_*` cases; add each new name to `cases=(…)` (`tests/doctor-cases.test.sh` fails a function in neither array).
  - Rewrite `doctor_gate_user_local_over_a_github_repository`: committed `github`, user `local`, `GH_LOG` set. Assert the log **has** both a `rules/branches` and a `rulesets` call; no output line contains `not checked, gate.mode is local`; `^ok ruleset: ` and `^ok ruleset-base: ` are present (the two rows the existing github-mode cases already pin on the healthy stub); `^ok gate: local;` is present; exit 0.
  - New `doctor_gate_user_local_over_a_github_repository_reports_a_weak_ruleset`, same setup, three runs: `GH_CHECKS=tests` gives `^fail ruleset: .*qc-verdict` and exit 1; `GH_RULES_OMIT=non_fast_forward` gives `^fail ruleset-base: ` and exit 1; `GH_RULES_NONE=1` gives `^fail ruleset: ` and exit 1.
  - Rewrite `doctor_gate_user_github_over_a_local_repository`: committed `local`, user `github`, `GH_LOG` set. Assert the log has no `rules/branches` or `rulesets` call; each of the seven rows (`ruleset ruleset-base ruleset-review ruleset-bypass ruleset-branches ruleset-tags ruleset-claims`) is exactly `ok <row>: not checked, gate.mode is local`; no `gate` row; exit 0.
  - New `doctor_gate_user_local_over_a_local_repository_has_no_user_suffix`: committed `local`, user `local`: the seven rows are exactly `ok <row>: not checked, gate.mode is local`, `! grep -q 'your user setting'`, and `^ok gate: local;` is present.
  - New `doctor_gate_absent_committed_mode_with_user_local_reads_the_rulesets`: `echo "$healthy" > .codeo/config.json` (no `gate` block), then `gate_user '{"mode":"local"}'`, `GH_LOG` set: the log has the `rules/branches` call and no output line contains `not checked, gate.mode is local`.
  - Strengthen `doctor_gate_user_file_invalid_is_a_gate_fail`: in the `local` branch assert all seven rows are exactly `ok <row>: not checked, gate.mode is local`; in the `github` branch assert `^ok ruleset-base: ` (as today); both branches `! grep -q 'your user setting'`.
- [ ] **Step 2: Run to verify it fails** — `bash tests/doctor-3.test.sh`. Expected: FAIL in `doctor_gate_user_local_over_a_github_repository` (no `rules/branches` call in the log).
- [ ] **Step 3: Implement** in `scripts/doctor.sh` as the Interfaces block says. Initialise `gate_repo_mode=""` with the other variables; set `gate_repo_mode=$gate_mode` straight after the `.gate.mode` read; switch the two tests; delete `gate_mode_src` and the suffix line; the skip text stays `not checked, gate.mode is local`. Reword the comments on the fetch guard ("the committed gate.mode local keeps no ruleset on the base branch, so the rulesets are not read") and the header's `gate` entry: the ruleset rows follow the committed `gate.mode`, not the effective one (the last sentence of that entry now reads "The ruleset rows are printed ok, not checked, and no ruleset is read only when the committed gate.mode is local").
- [ ] **Step 4: Run to verify it passes** — `bash tests/doctor-3.test.sh` prints `all cases passed`; `bash tests/run.sh doctor` exits 0; `bash tools/shellcheck.sh scripts/doctor.sh tests/doctor-3.test.sh` exits 0.
- [ ] **Step 5: Commit** — `fix(doctor): the ruleset rows follow the committed gate.mode, not a person's own (#495)`.

**Proof of done:** `bash tests/doctor-3.test.sh` prints `all cases passed`, and `bash tests/run.sh doctor` exits 0.

---

### Task 2: Pin the six pages' wording

**Files:**
- Modify: `tests/doctor-3.test.sh`

**Interfaces:**
- Produces: `doctor_gate_docs_say_the_committed_mode_decides`, added to `cases=(…)`, which fails naming the page. It asserts for each of `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/release-checklist.md` (read from `$plugin_root`, as `doctor_gate_docs_name_the_row` does) that the page contains the string ``the committed `gate.mode` `` and contains none of the retired phrases: ``nothing server-side protects the base branch``, ``does not read the rulesets``, ``(your user setting)``, ``the doctor reads no rulesets``, ``With the effective gate mode``, ``the base branch has no server-side protection``, ``keeps no server-side protection``, ``(your own setting, else `gate.mode`) the seven``. `doctor_gate_docs_name_the_row` stays as it is: the `gate` row is still the effective mode.

- [ ] **Step 1: Write the failing test** as described.
- [ ] **Step 2: Run to verify it fails** — `bash tests/doctor-3.test.sh`. Expected: `FAIL: docs/gate.md …` (the first page checked).
- [ ] **Step 3: Commit after Task 8**, with the pages it checks; this task's test goes in the same commit as Task 8's last page so no commit leaves the suite red.

**Proof of done:** after Task 8, `bash tests/doctor-3.test.sh` prints `all cases passed`.

---

### Task 3: `docs/gate.md`

**Files:**
- Modify: `docs/gate.md` (line 51, the last sentence of "The queue is not a merge lock on GitHub." paragraph)

After this change the paragraph keeps "A person merging by hand bypasses the queue." and then says: whether `/codeo:doctor` reads and judges the base branch's rulesets follows the repository's committed `gate.mode`, not a person's own setting. Under a committed `local` it reads none, and nothing server-side is expected to protect the base branch. Under a committed `github` it judges them for everyone, including a person who has switched themselves to `local`. The retired clause is "with the effective gate mode `local` the doctor reads no rulesets, so nothing server-side protects the base branch".

- [ ] **Step 1: Edit** the sentence as described.
- [ ] **Step 2: Verify** — `! grep -q 'nothing server-side protects the base branch' docs/gate.md && grep -q 'the committed `gate.mode`' docs/gate.md` exits 0.
- [ ] **Step 3: Commit** with Task 8's commit (see Task 2).

**Proof of done:** the command in Step 2 exits 0.

---

### Task 4: `docs/configuration.md`

**Files:**
- Modify: `docs/configuration.md` (the `gate.mode` table row, line 102)

The row keeps everything up to "…(and a `fail` row for any value other than `github` or `local`)", then says: the seven `ruleset` rows follow this repository default, not your own setting. With the committed `gate.mode` `local` they say `not checked, gate.mode is local` and no ruleset is read, because a repository that merges locally is not expected to protect its base branch with rulesets. With `github`, or no `gate.mode`, they are read and judged for everyone, a person whose own setting is `local` included. The gatekeeper-tools sentence after it is unchanged. The retired clause runs from "and under an effective `local` does not read the rulesets" to "…keeps no server-side protection of its base branch".

- [ ] **Step 1: Edit** the row as described.
- [ ] **Step 2: Verify** — `! grep -q 'does not read the rulesets\|your user setting\|keeps no server-side protection' docs/configuration.md && grep -q 'the committed `gate.mode`' docs/configuration.md` exits 0.
- [ ] **Step 3: Commit** with Task 8's commit.

**Proof of done:** the command in Step 2 exits 0.

---

### Task 5: `docs/troubleshooting.md`

**Files:**
- Modify: `docs/troubleshooting.md` (the `**gate.**` entry, line 436: only the sentence from "Under `local` the seven `ruleset` rows read…" to "…no server-side protection.")

Replacement meaning: the seven `ruleset` rows do not follow this mode; they follow the repository's committed `gate.mode`. With the committed `gate.mode` `local` they read `not checked, gate.mode is local` and no ruleset is read, because such a repository is not expected to have base-branch rulesets (`bash tools/rulesets.sh check` is the check there). With `github`, or no committed mode, they are read and judged for everyone, including a person whose own setting is `local`; a repository that has no rulesets then fails them, and the fix is the committed `gate.mode`, not your own setting. Every other sentence in the entry, including the `invalid JSON` and `expected an object` wording that #494 owns, is left as it is. #342's hunks in this file are at lines 12, 260 and 286.

- [ ] **Step 1: Edit** the sentence as described.
- [ ] **Step 2: Verify** — `! grep -q 'your user setting\|the base branch has no server-side protection' docs/troubleshooting.md && grep -q 'the committed `gate.mode`' docs/troubleshooting.md` exits 0; `git diff --stat docs/troubleshooting.md` shows one hunk.
- [ ] **Step 3: Commit** with Task 8's commit.

**Proof of done:** the command in Step 2 exits 0.

---

### Task 6: `docs/setting-up.md`

**Files:**
- Modify: `docs/setting-up.md` (line 81, the sentence beginning "With the effective gate mode `local` (your own setting, else `gate.mode`) the seven `ruleset` rows…")

After: with the committed `gate.mode` `local` the seven `ruleset` rows read `not checked, gate.mode is local`, because nothing reads the rulesets; your own gate setting does not change that in either direction (see [The local merge queue](gate.md)).

- [ ] **Step 1: Edit** the sentence as described.
- [ ] **Step 2: Verify** — `! grep -q '(your own setting, else `gate.mode`) the seven' docs/setting-up.md && grep -q 'the committed `gate.mode`' docs/setting-up.md` exits 0.
- [ ] **Step 3: Commit** with Task 8's commit.

**Proof of done:** the command in Step 2 exits 0.

---

### Task 7: `docs/skills.md`

**Files:**
- Modify: `docs/skills.md` (line 377, the `doctor` paragraph, the clause "and under an effective `local` the seven `ruleset` rows say `not checked, gate.mode is local` and no ruleset is read")

After: the seven `ruleset` rows say `not checked, gate.mode is local` and no ruleset is read only when the committed `gate.mode` is `local`, whatever your own setting says. The literal "and `gate`, printed only when the effective gate mode is `local` (your own setting, else `gate.mode`)" earlier in the same paragraph stays exactly as it is: `doctor_gate_docs_name_the_row` pins it.

- [ ] **Step 1: Edit** the clause as described.
- [ ] **Step 2: Verify** — `! grep -q 'under an effective `local` the seven' docs/skills.md && grep -q 'the committed `gate.mode`' docs/skills.md` exits 0, and `bash tests/doctor-3.test.sh` shows no failure for `doctor_gate_docs_name_the_row`.
- [ ] **Step 3: Commit** with Task 8's commit.

**Proof of done:** the command in Step 2 exits 0.

---

### Task 8: `docs/release-checklist.md`

**Files:**
- Modify: `docs/release-checklist.md` (step 5, lines 70 and 78: the two "With the effective gate mode …" sentences)

After: "With the committed `gate.mode` `github` (the default), `doctor` includes the ruleset checks" (add that a person's own `local` setting does not skip them), and "With the committed `gate.mode` `local`, which this repository sets, `doctor` reads no ruleset, whatever a person's own setting is" followed by the rest of that sentence as it stands (the seven rows print `ok` with `not checked, gate.mode is local`; `bash tools/rulesets.sh check` is the only ruleset check; the `ruleset-claims` remark stays, #491 owns it). The `macOS` remark about the `gate` row stays: it concerns the effective mode. #392's hunk in this file is around lines 103-105.

- [ ] **Step 1: Edit** the two sentences as described.
- [ ] **Step 2: Verify** — `! grep -q 'With the effective gate mode' docs/release-checklist.md && grep -q 'the committed `gate.mode`' docs/release-checklist.md` exits 0.
- [ ] **Step 3: Run the pin and commit** — `bash tests/doctor-3.test.sh` prints `all cases passed`; commit Tasks 2-8 together: `docs: the ruleset rows follow the committed gate.mode, and a pin for the six pages (#495)`.

**Proof of done:** `bash tests/doctor-3.test.sh` prints `all cases passed`.

---

### Task 9: Changelog, the note on #491, and the full suite

**Files:**
- Create: `changelog.d/495.md`

**Interfaces:** the fragment follows `changelog.d/489.md`: its header lines (`Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`), then one bullet: `/codeo:doctor` reads and judges the base branch's rulesets whenever the repository's committed `gate.mode` is not `local`, even when your own setting is `local`, and skips them whenever it is `local`, even when your own setting is `github`; the `(your user setting)` suffix is gone (#495).

- [ ] **Step 1: Write the fragment.**
- [ ] **Step 2: Leave the note on #491** — `gh issue comment 491 --body "#495 changes the branch of scripts/doctor.sh that skips the ruleset rows: the skip now follows the committed gate.mode (variable gate_repo_mode). This issue starts from #495's merge, so it edits a branch that already reads the right mode."` Check: `gh issue view 491 --json comments -q '.comments[].body' | grep -c '#495'` prints `1` or more. This is the one outward-facing step; the engineer asked for it at Q2.
- [ ] **Step 3: Run the suite** — `bash tests/run.sh`. Expected: no failure except the known container-only `review.test.sh` case.
- [ ] **Step 4: Commit** — `docs: changelog fragment for #495`.

**Proof of done:** `bash tests/run.sh` shows no failure beyond the known `review.test.sh` case, and the `gh issue view` check in Step 2 prints a number of 1 or more.
