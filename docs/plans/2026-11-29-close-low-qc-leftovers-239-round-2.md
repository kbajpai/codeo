# Close the low-priority QC leftovers (#239), round 2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Answer QC round 1: make the stale verify-ref refusal name the ref in the way and how to clear it (F1, blocking), and fix the non-blocking findings F2, F5, F7, F8 and F9.

**Architecture:** One behaviour change, in `scripts/lock.sh`'s `check_owner`: after a failed fetch into the private ref it looks for a conflicting ref and refuses with that ref's name and the command that removes it; any other fetch failure carries git's own text under a wording that blames the fetch, not a ref. The other tasks are a reordering of one guard, one test, and wording.

**Tech Stack:** bash 3.2-portable shell; `tests/<name>.test.sh`; Markdown.

**Spec:** `.codeo/239/qc.md` round 1 (findings F1-F9) and `.codeo/239/plan.md` Q10-Q12. Round 1's plan, `docs/plans/2026-11-29-close-low-qc-leftovers-239.md`, stands for everything this round does not change; its Global Constraints bind this round too.

## Global Constraints

- **Round 1's constraints stand:** released `CHANGELOG.md` sections are never edited; nothing under `skills/**` and no `tests/*-skill.test.sh` is touched; `.sbx/codeo-sandbox.sh` and `templates/containers/.sbx/codeo-sandbox.sh` stay in parity (the template says `@CODENAME@` where the script says `codeo`; `bash scripts/containers.sh --check` prints only `containers: ok` lines, and `bash tests/containers.test.sh` passes); no test statement ends a pipeline in `grep -q`, `--quiet` or `--silent`; bash 3.2-portable.
- **F1's messages, exact (Q10).** `<N>` is the issue, `<branch>` the lock's branch, `<ref>` is `refs/codeo/verify/<branch>`:
  - a conflicting ref exists: `codeo: could not check who owns #<N>: the stale private ref <conflict> is in the way of <ref>: remove it with git update-ref -d <conflict>`
  - any other fetch failure that printed something: `codeo: could not check who owns #<N>: the fetch of origin's <branch> failed: <git's stderr, its lines joined with a space>`
  - a fetch failure that printed nothing, and an origin `ls-remote` cannot reach: `codeo: could not check who owns #<N>: cannot reach origin` (unchanged)
  - Every form returns 2 as before, keeps the `codeo: could not check who owns` prefix, and is not lifted by `--override`. `lock.sh` deletes nothing itself.
- **A conflicting ref** is, under `refs/codeo/verify/`: a ref that is a proper path-prefix of `<ref>` (for branch `feat/x`: `refs/codeo/verify/feat`), or any ref below `<ref>/` (for branch `feat`: `refs/codeo/verify/feat/x`). The first one found is named.
- **Recorded as accepted, no task (Q11, Q12):** F3 (`fact_lan` records `(WSL2 VM, <distro>)` in either networking mode; the READMEs carry the NAT-mode caveat), F4 (`tests/live-signal.test.sh`'s `exit` assertion reads a stale `rc`, the file's existing pattern), F6 (the `(PR open)` label is kept on purpose; `skills/init` and the `--tsv` token read it). The pull request description names all three.
- **Documentation this round moves:** `docs/handoff.md` (the could-not-check list, Task 1), `.sbx/README.md` (Task 4), `changelog.d/239.md` (Task 5). No other page describes the changed behaviour.
- **Invariants:** none configured. **Shared environment:** none; no task carries `Needs lease:`. **Proof of done:** the `shell` suite has no `filter`, so each task's proof is its test file run directly (ending `all cases passed`), and Task 6 runs `bash tests/run.sh`. No task runs on the engineer's host.
- **Commits:** one per task, staged by name.

## Review Focus

- **Branch names with several slashes** (`feat/a/b`): both `refs/codeo/verify/feat` and `refs/codeo/verify/feat/a` are prefixes to test (Task 1).
- **A fetch that fails for another reason while an unrelated stale ref exists** must not blame that ref: only prefixes of `<ref>` and refs under `<ref>/` count (Task 1).
- **Git's multi-line stderr** stays on one `codeo:` line (Task 1).
- **The guard before the tracker prompt on a non-macOS host or with an existing clone** changes nothing (Task 2).

## File Structure

| File | Task |
|---|---|
| `scripts/lock.sh`, `tests/lock-verify.test.sh`, `docs/handoff.md` | 1 |
| `.sbx/codeo-sandbox.sh`, `templates/containers/.sbx/codeo-sandbox.sh`, `tests/sandbox.test.sh` | 2 |
| `tests/install.test.sh` | 3 |
| `.sbx/README.md` | 4 |
| `changelog.d/239.md` | 5 |

```mermaid
flowchart TD
    A[fetch into refs/codeo/verify/BRANCH fails] --> B{a ref that is a prefix of it,<br/>or one below it, exists?}
    B -- yes --> C["refuse: the stale private ref X is in the way of REF:<br/>remove it with git update-ref -d X"]
    B -- no --> D{git printed anything?}
    D -- yes --> E["refuse: the fetch of origin's BRANCH failed: git's text"]
    D -- no --> F["refuse: cannot reach origin"]
```

## Tasks

### Task 1: the stale verify-ref refusal names the ref (F1, F9)

**Files:** Modify `scripts/lock.sh` (`check_owner`, the fetch at `:109-118`); `tests/lock-verify.test.sh` (the two stale-ref cases round 1 added, and `fetch fails while a stale private ref exists`); `docs/handoff.md:103-105`.

**Interfaces:** Produces: a helper `verify_conflict <ref>` in `scripts/lock.sh` that prints the first conflicting ref (as defined in Global Constraints) and returns 0, or prints nothing and returns 1; and the three refusal forms above.

- [ ] **Step 1: failing tests** in `tests/lock-verify.test.sh`, `case_desc` style, real git (no `GIT_STUB_FAIL`) for the conflict cases:
  - `a stale parent ref is named with the command that removes it`: `git update-ref refs/codeo/verify/feat HEAD`, branch `feat/x` on origin → exit 1, and the output contains exactly `codeo: could not check who owns #38: the stale private ref refs/codeo/verify/feat is in the way of refs/codeo/verify/feat/x: remove it with git update-ref -d refs/codeo/verify/feat` (use the issue number the file's `setup` uses), and does not contain `cannot reach origin` or `try running`.
  - `a stale child ref is named`: the reverse (`refs/codeo/verify/feat/x` present, branch `feat`).
  - `the removal the message names clears the refusal`: after the first case, run `git update-ref -d refs/codeo/verify/feat` and `run_verify` again → exit 0.
  - `a deeper branch names its nearest stale prefix`: branch `feat/a/b` with `refs/codeo/verify/feat/a` present → that ref is named.
  - `another fetch error does not blame a ref`: an unrelated `refs/codeo/verify/other` exists and the fetch fails with text on stderr (extend the file's stub git so a `GIT_STUB_FAIL` match can print `$GIT_STUB_STDERR` to stderr when it is set) → the output contains `the fetch of origin's feat/x failed: ` followed by that text, and not `stale private ref`.
  - Keep `fetch fails while a stale private ref exists` (stub prints nothing) and assert it still says `cannot reach origin` only when no conflicting ref exists; if that case's fixture has a conflicting ref, the new conflict message is the right expectation: change the assertion, not the code.
- [ ] **Step 2: run** `bash tests/lock-verify.test.sh`. Expected: the first four new cases FAIL against round 1's `could not update …` wording.
- [ ] **Step 3: implement** `verify_conflict` (walk the path-prefixes of `<ref>` longer than `refs/codeo/verify` with `git show-ref --verify --quiet`, then `git for-each-ref --count=1 --format='%(refname)' "<ref>/"`) and the three refusal forms; join git's stderr lines with single spaces (`tr '\n' ' '`, trimmed). Update the `ls-remote` comment: a tail-matched ref now reads `the fetch of origin's <branch> failed: …`.
- [ ] **Step 4: docs.** `docs/handoff.md:103-105`: the could-not-check refusals are origin unreachable, a failed fetch of the pushed branch, a stale private ref in the way (the message names it and `git update-ref -d`), no dossier on origin's branch, and assignees unreadable; none is lifted by an override.
- [ ] **Step 5: proof.** `bash tests/lock-verify.test.sh`, `bash tests/lock.test.sh` and `bash tests/skills-doc.test.sh` each end `all cases passed`.
- [ ] **Step 6: commit** `fix(lock): a stale verify ref is named, with the command that removes it (#239)`.

### Task 2: the Command Line Tools guard runs before the tracker prompt (F7)

**Files:** Modify `.sbx/codeo-sandbox.sh` and `templates/containers/.sbx/codeo-sandbox.sh` (`cmd_issue`, `:386-394`); `tests/sandbox.test.sh`.

- [ ] **Step 1: failing test.** Extend `issue_on_macos_without_command_line_tools_says_so_before_the_clone` (or add `…_before_the_tracker_is_asked`): with the sandbox missing, `[[ "$(sb_calls)" != *"track "* ]] || fail …` (the idiom at `tests/sandbox.test.sh:1402`), besides exit 1, the one stderr line and no `git clone`.
- [ ] **Step 2: run** `bash tests/sandbox.test.sh`. Expected: FAIL (the tracker is called first).
- [ ] **Step 3: implement.** Move the `if [[ ! -e "<codename>-$1" ]] && host_is_macos; then git_is_usable || die …; fi` block above `if [[ "$state" == missing ]]; then track_confirm …`, in both copies (`@CODENAME@-$1` in the template).
- [ ] **Step 4: proof.** `bash tests/sandbox.test.sh` and `bash tests/containers.test.sh` end `all cases passed`; `bash scripts/containers.sh --check` prints only `containers: ok` lines.
- [ ] **Step 5: commit** `fix(sbx): check for usable git before asking the tracker (#239)`.

### Task 3: `install.sh`'s first-match rule is pinned (F8)

**Files:** Modify `tests/install.test.sh` (a function plus a line in `cases=( … )`).

- [ ] **Step 1: test** `t_two_superpowers_entries_first_disabled_enables_the_first`: the stub `claude plugin list --json` returns two user-scope `superpowers@*` entries, the first disabled (`superpowers@a`, `enabled: false`) and the second enabled (read `seed_superpowers` at `:467` and the stub at `:185` first; extend the seed helper to take a second entry if it cannot). Run the installer and assert the stub's log shows `plugin enable superpowers@a` and no `plugin install superpowers@`. This pins what `installed_entry` (`install.sh:256-271`, `.[0]`) and `ensure_superpowers` (`:302-315`) do today, so it should pass at once; confirm it fails when `installed_entry`'s `.[0]` is changed to pick an enabled entry (a mutation you revert), and say so in the report.
- [ ] **Step 2: proof.** `bash tests/install.test.sh` ends `all cases passed`.
- [ ] **Step 3: commit** `test(install): pin the first-match rule for two superpowers entries (#239)`.

### Task 4: `.sbx/README.md` — only what holds on every host sits under that heading (F5)

**Files:** Modify `.sbx/README.md` (`## On every host`, `## On macOS`).

- [ ] **Step 1:** move the `sbx login` over SSH bullet (the one-time code, the URL, and the `schedule credential exchange failed` warning) back under `## On macOS` as one bullet with the Keychain sentence, as it read before round 1, without the trial history. `## On every host` keeps `sbx secret set`/`sbx setup ssh` and the git identity bullet. The exact heading `## On macOS` and the strings `brew install docker/tap/sbx`, `Apple silicon`, `macOS 14`, `brew install bash` stay.
- [ ] **Step 2: proof.** `bash tests/sandbox.test.sh` and `bash tests/readme.test.sh` end `all cases passed`.
- [ ] **Step 3: commit** `docs(sbx): the SSH sign-in bullet is a macOS note (#239)`.

### Task 5: the changelog fragment's header says what this change does (F2)

**Files:** Modify `changelog.d/239.md`.

- [ ] **Step 1: header lines.** `Shared state: \`scripts/inflight.sh\` reads \`done/<N>/close.md\` for a \`### Round <n> — pull request opened\` round with its \`#<number> <url>\` line`. `Safe to bump mid-workflow: yes`. (`tools/changelog.sh:82-97`: a value that is exactly `yes` adds no note, and nothing in this change is unsafe to bump.)
- [ ] **Step 2: bullets.** Add: `Corrects v1.0.11's header: its \`Shared state:\` also covers #195's owner read (the login on the last \`- <date> — resumed: by <login> after …\` line of the pushed \`init.md\`, else its \`| Owner |\` row) and #204's close-phase read of \`close.md\`'s \`— pull request opened\` round; its \`Safe to bump mid-workflow: yes\` holds with #195's caveats: a Bot or unresolved login is refused after the bump, an offline or unauthenticated container or web session gets no lock, and in the web hook a network timeout means no lock (#213).` Rewrite the `lock.sh verify` bullet to the three forms in Global Constraints (a stale private ref is named with `git update-ref -d`; another fetch failure reads `the fetch of origin's <branch> failed: …`; `cannot reach origin` stays for an unreachable origin and a silent failure). Add to the sandbox bullet that the check runs before the tracker is asked.
- [ ] **Step 3: proof.** `bash tools/changelog.sh cat` exits 0 and prints the entry; `bash tests/changelog.test.sh` ends `all cases passed`.
- [ ] **Step 4: commit** `docs(changelog): the #239 fragment's header covers this change only (#239)`.

### Task 6: the whole suite

- [ ] **Step 1:** `bash tests/run.sh`. Expected: ends `all cases passed`.
- [ ] **Step 2:** `bash scripts/containers.sh --check` prints only `containers: ok` lines.

## Findings answered

| QC finding | Disposition | Where |
|---|---|---|
| F1 (blocking) stale-ref refusal cut off, names no ref | fixed | Task 1 |
| F2 changelog header | fixed | Task 5 |
| F3 `fact_lan` WSL2 label | accepted (Q12) | pull request |
| F4 stale `rc` in `tests/live-signal.test.sh` | accepted (Q11) | pull request |
| F5 "On every host" over-claims | fixed | Task 4 |
| F6 `(PR open)` label in the window | accepted, kept on purpose | pull request |
| F7 guard after the tracker prompt | fixed | Task 2 |
| F8 `install` half of the comment unpinned | fixed | Task 3 |
| F9 `docs/handoff.md` could-not-check list | fixed | Task 1 |

## Self-review

- **Coverage:** each of F1-F9 has a task or an accepted row.
- **Consistency:** the three refusal forms are stated once (Global Constraints) and Tasks 1 and 5 reference them.
- **Proportion:** six tasks, one of them the suite.
