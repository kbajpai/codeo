# Reduce token consumption from accumulated dossiers, plans and issue listings — Implementation Plan (#377)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

> **Round 2 (after `/codeo:qc` round 2):** Tasks 1-9 are built, reviewed and merged on the branch. A round 2 run executes **only Tasks 10-14**, under `## Round 2` at the end of this file, and never re-runs Tasks 1-9.

**Goal:** Stop finished workflow history (`.codeo/done/`, `docs/plans/`) and full-body issue listings from growing the context every triage, planning, review and search run reads, and give the repository a documented way to prune what is no longer needed.

**Architecture:** Five independent leaks, five small changes, one new script each where logic is needed. (1) `/codeo:triage` records each done dossier it has read as a `scan:<N>` row in its existing ledger and reads only dossiers without one, through a new `scripts/triage-scan.sh`. (2) `github.sh issue list-all` becomes `issue list [open|closed|all]` and prints `{number,title,state}` only. (3) A root `.rgignore` hides the two directories from ripgrep. (4) `review.sh`'s `export_copy` leaves the exported repository's own `plansDir` out. (5) A new `scripts/prune.sh` lists, and with `--apply` removes from the working tree, the archived dossiers (and the plan each names) past a `prune.keep` count (default 25), only those already triaged, cleanup-recorded and not linked from a page.

**Tech Stack:** bash, `git`, `jq`, ripgrep only as an optional check in one test; shell suite `bash tests/run.sh`, `shellcheck`.

**Spec:** decisions are in `.codeo/done/377/plan.md` once archived (`.codeo/377/plan.md` while the work is open) (Q1-Q5) and become `docs/dossier.md`'s new "Pruning" section in Task 8. No separate reference doc.

## Global Constraints

- **Invariants:** the project configures no invariants document, so there is no check to make.
- **Dossier format untouched** (out of scope in the issue): no change to what `.codeo/<N>/` files hold. The only new shared state is `scan:<N>` rows in `.codeo/intake/triage/ledger.md`, which `intake.sh`'s existing row-by-row merge already carries; `intake.sh` itself does not change.
- **No history rewriting.** `prune.sh --apply` only stages deletions in the working tree. It never commits, pushes or touches a tag, and refuses on the base branch.
- **Never lose an unfinished issue.** An archived issue is pruned only when it is outside the newest `prune.keep` **and** has a `scan:<N>` ledger row **and** has a removal record on `codeo/intake` **and** neither its dossier directory nor its plan file is linked from a tracked page. `/codeo:cleanup` finds issues by listing `done/<N>/` on the base branch, so a pruned issue can never be listed again; that is why the record is required first.
- **`qc-verdict.sh` needs no change.** A diff that only deletes under `done/` reports "no archived dossier in this PR" and exits 0 (its `touched` set is `--diff-filter=AMR`); Task 7 proves this with a test rather than assuming it.
- **Portable shell.** Nothing GNU-only (`date -d`, `sed -i`, `sort -V`, `find -printf`, `stat -c`); `tests/gnu-free.test.sh` and `tests/pipefail-safe.test.sh` scan every script and must stay green. `shellcheck` clean.
- **Pinned skill rules.** `docs/skills-inventory.md` pins the `<!-- rule: triage-NN -->` rules by hash. Task 5 edits only text outside those rules; if a pinned rule's wording must change, re-pin with `bash tests/inventory.test.sh --update` and say so in the task's report.
- **Documentation moved:** `docs/dossier.md`, `docs/release-checklist.md`, `docs/skills.md` (triage and cleanup), `docs/configuration.md`, `docs/review-engine.md`, `docs/clock.md`, `docs/troubleshooting.md` — Task 8. The wiki module is not configured, so no wiki pages.
- **Order.** Every task is proved in this checkout by the `shell` suite; the project configures no shared environment, so there are no lease markers and no host tasks.
- **Proof form.** The `shell` suite has no single-test filter, but `tests/run.sh <pattern>` runs only the test files whose name contains the pattern. Each task's proof is that command with the task's own file; it prints `all cases passed` on success. Task 9 runs the whole suite.
- **Other workflows in flight** (`inflight.sh`, all at `init`, none with a footprint yet): #364 (`qc-verdict` workflow), #372 (`review.sh`), #382. #372 is the likely overlap on `scripts/review.sh` and its test; re-checked by `overlap.sh` once this plan's footprint is committed.

```mermaid
flowchart LR
    subgraph triage [/codeo:triage]
        A[triage-scan.sh list] -->|only done/N with no scan:N row| B[read those dossiers]
        B --> C[ask, decide]
        C --> D[triage-scan.sh rows N… → ledger]
    end
    subgraph prune [prune.sh]
        E[done/N on origin/main] --> F{newest prune.keep?}
        F -- yes --> K[keep]
        F -- no --> G{scan row + removal record + not linked?}
        G -- no --> K2[keep, print reason and fix command]
        G -- yes --> H[prune: git rm dossier + plan]
    end
    D -. scan:N rows .-> G
```

## File Structure

| File | Change |
|---|---|
| `scripts/github.sh` | `issue list [open\|closed\|all]` replaces `list-all`; no body in the output |
| `tests/github.test.sh` | list cases replace the list-all cases |
| `.rgignore` | new: `.codeo/done/`, `docs/plans/` |
| `tests/rgignore.test.sh` | new |
| `scripts/review.sh` | `export_copy` also excludes the repository's `plansDir` |
| `tests/review.test.sh` | repository-copy cases for the plans exclusion |
| `scripts/triage-scan.sh` | new: `list`, `scanned`, `rows` |
| `tests/triage-scan.test.sh` | new |
| `skills/triage/SKILL.md` | step 1.1 reads only unscanned dossiers; step 6 records `scan:` rows; issue lookup uses `issue list` and `issue view` |
| `tests/triage-skill.test.sh` | wording cases |
| `lib/env.sh`, `lib/config-keys.tsv` | key `prune.keep` |
| `scripts/prune.sh` | new |
| `tests/prune.test.sh` | new |
| `docs/dossier.md`, `docs/release-checklist.md`, `docs/skills.md`, `docs/configuration.md`, `docs/review-engine.md`, `docs/clock.md`, `docs/troubleshooting.md` | documentation |
| `changelog.d/377.md` | new fragment |

## Footprint

The footprint is recorded in `.codeo/377/plan.md` (`### Footprint`); in short, the files above, no wiki pages, and the `skill:triage` lease.

---

### Task 1: `github.sh issue list` replaces `issue list-all`

**Files:** Modify `scripts/github.sh` (lines 14, 144-149, 351), `tests/github.test.sh` (lines 223-241).

- [ ] **Step 1: Write the failing tests.** Replace the two `issue list-all` cases with four: `issue list` (default `all`) keeps issues and drops a pull request, prints one `{number,title,state}` object per line and **no `body` key**, and sends `state=all`; `issue list open` sends `state=open`; `issue list closed` sends `state=closed`; `issue list bogus` exits 1 with `usage`; the 404 case keeps its `issue list failed` stderr. Use the existing `write_fixture`, `reset_case` and `calls_log` helpers; the `state` goes in as a `FIELD=state=…` line in `$calls_log`, as the search case asserts `FIELD=q=…`.
- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh github.test` → FAIL (`list` is an unknown verb).
- [ ] **Step 3: Implement.** In the `issue` case, replace `list-all)` with:

```bash
            list)
                state=${1:-all}
                [[ $state == open || $state == closed || $state == all ]] || die "usage: github.sh issue list [open|closed|all]"
                out=$(gh api -X GET "repos/$repo/issues" -f "state=$state" --paginate \
                    -q '.[] | select(.pull_request == null) | {number,title,state}') \
                    || die "issue list failed"
                [[ -z $out ]] || printf '%s\n' "$out"
                ;;
```

Rename `list-all` to `list` in the header comment (line 14) and the usage string (line 351), and add one sentence to the header: `issue list prints {number,title,state} only; read one issue's body with issue view <N>`. The `issue search` fallback keeps matching bodies locally but already prints no body.
- [ ] **Step 4: Run it and see it pass.** `bash tests/run.sh github.test` → `all cases passed`.
- [ ] **Step 5: Proof of done.** `bash tests/run.sh github.test` prints `all cases passed`, and `grep -rn "list-all" scripts skills tests docs/*.md` prints only Task 5's not-yet-edited `skills/triage/SKILL.md` lines.

### Task 2: `.rgignore`

**Files:** Create `.rgignore`, `tests/rgignore.test.sh`.

- [ ] **Step 1: Write the failing test.** `tests/rgignore.test.sh`, in the style of the other tests (`failures`, `case_desc`, `assert_eq`, scratch directory, "all cases passed"): (a) the repository's `.rgignore` is tracked (`git ls-files --error-unmatch .rgignore`) and holds the two lines `.codeo/done/` and `docs/plans/` exactly; (b) `git ls-files .codeo/done docs/plans` still lists files, so tracking is unchanged; (c) **only when `rg` is installed** (`command -v rg`): in a scratch directory holding a copy of `.rgignore` plus `.codeo/done/1/qc.md`, `docs/plans/p.md` and `src/a.md`, each containing `needle`, `rg -l needle` lists only `src/a.md`, and `rg -l needle .codeo/done/1/qc.md` (a file named on the command line) still lists it. When `rg` is absent the test prints `skip: rg not installed` for (c) and still passes.
- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh rgignore.test` → FAIL (`.rgignore` missing).
- [ ] **Step 3: Implement.** Create `.rgignore`:

```
# Finished workflow history: read it by path, do not search it (#377).
# ripgrep only; find and grep do not read this file.
.codeo/done/
docs/plans/
```
- [ ] **Step 4: Proof of done.** `bash tests/run.sh rgignore.test` prints `all cases passed`.

### Task 3: `review.sh` leaves `plansDir` out of the repository copy

**Files:** Modify `scripts/review.sh` (`export_copy`, lines 432-450 only; Q7), `tests/review.test.sh` (the new cases as one block; Q7).

- [ ] **Step 1: Write the failing tests** (add to the `for c in …` list at the bottom, near `run_repo_context_exports_the_committed_tree_only`; use the same `agy_repo` / `commit_file` helpers). Cases:
  - `run_repo_context_leaves_the_plans_directory_out`: a repo with `repoContext` true and a committed `docs/plans/p.md` and `src/a.md`; the manifest's `repository copy: N files` count excludes `p.md`, and the stub agy's recorded listing of the copy lacks `docs/plans/`.
  - `run_repo_context_honours_a_configured_plansDir`: config `"plansDir":"plans"` excludes `plans/` and keeps `docs/plans/`.
  - `run_repo_context_ignores_an_unsafe_plansDir`: `plansDir` of `.`, `..`, `/abs` or `a/../b` excludes nothing and does not fail.
  - `run_still_sends_a_plan_file_passed_as_input`: `review.sh run plan <path>/draft.md` still lists `draft.md` in the manifest while `docs/plans/` is absent from the copy.
  - `map_repository_copies_leave_their_own_plansDir_out`: a `mapRepos` sibling with its own `.codeo/config.json` `plansDir` has that directory excluded (its config, not the host's).
- [ ] **Step 2: Run and see them fail.** `bash tests/run.sh review.test` → the new cases FAIL (the plans are still exported).
- [ ] **Step 3: Implement.** In `export_copy`'s subshell, after `top` is known, read the directory from the exported repository's committed config and add a pathspec:

```bash
        plans=$(git -C "$top" show HEAD:.codeo/config.json 2>/dev/null | jq -r '.plansDir // "docs/plans"' 2>/dev/null || true)
        case $plans in "" | . | .. | /* | ../* | */.. | */../* ) plans=docs/plans ;; esac
        cd "$top" && git archive --format=tar --output="$dest.tar" HEAD -- . ':(exclude).codeo' ":(exclude)$plans" 2>&1 \
```

(An unsafe value falls back to the default rather than excluding nothing or everything; the "unsafe" test above asserts the fallback.) Update the function's header comment: "without .codeo and the repository's plans directory".
- [ ] **Step 4: Run and see them pass.** `bash tests/run.sh review.test` → `all cases passed`.
- [ ] **Step 5: Proof of done.** `bash tests/run.sh review.test` prints `all cases passed`; `shellcheck scripts/review.sh` prints nothing.

### Task 4: `scripts/triage-scan.sh`

**Files:** Create `scripts/triage-scan.sh`, `tests/triage-scan.test.sh`.

Contract (header comment of the script, same style as `cleanup.sh`):

```
triage-scan.sh list      one issue number per line, ascending: the done/<N> directories on origin/<base>
                         with no `scan:<N>` row in the triage ledger
triage-scan.sh scanned   one issue number per line, ascending: every `scan:<N>` row in the ledger
triage-scan.sh rows <N>… the ledger rows to append, one per number:
                         | `scan:<N>` | dossier read, nothing left to ask | scanned | <YYYY-MM-DD> |
```

The ledger read is the union of `git show origin/codeo/intake:.codeo/intake/triage/ledger.md` and the local `.codeo/intake/triage/ledger.md` when present (the intake tip is authoritative, but a run in progress may already hold rows the tip lacks). `origin` is fetched first (`git fetch -q origin`; a failure is `triage-scan: fetch failed` exit 1, never an empty list). The date is `$CODEO_TODAY` when set, else `date -u +%F`. Any other argument, or a non-numeric `<N>`, is `triage-scan: usage: …` exit 1. A missing intake branch and no local ledger means "nothing scanned": `list` prints every done number.

- [ ] **Step 1: Write the failing tests** (scratch bare origin + clone, as `tests/cleanup.test.sh` builds them; commit `.codeo/done/3`, `5`, `9` to `main`, create `codeo/intake` with a ledger holding `scan:3` and an unrelated `qc:3:N1` row): `list` prints `5` and `9`; `scanned` prints `3`; a local ledger holding `scan:5` too makes `list` print only `9`; no intake branch prints `3 5 9`; `rows 5 9` prints two rows with `CODEO_TODAY=2026-01-02`; a non-number exits 1 with a `triage-scan:` line; an unreachable origin exits 1 and prints nothing on stdout; a dossier directory with a non-numeric name (`done/notes`) is ignored.
- [ ] **Step 2: Run and see it fail.** `bash tests/run.sh triage-scan.test` → FAIL (no script).
- [ ] **Step 3: Implement** with `source lib/env.sh`, `base=$(codeo_base_branch)`, `state_rel=${CODEO_STATE_DIR#"$CODEO_PROJECT_ROOT"/}`, the done list from `git ls-tree --name-only "origin/$base" -- "$state_rel/done/"` filtered to `^[0-9]+$` basenames, scanned numbers from `sed -n 's/^| `scan:\([0-9][0-9]*\)`.*/\1/p'`, and `comm -23` on the two sorted lists for `list` (both sorted with `sort -n`; no GNU-only flags).
- [ ] **Step 4: Proof of done.** `bash tests/run.sh triage-scan.test` prints `all cases passed`; `shellcheck scripts/triage-scan.sh` prints nothing.

### Task 5: `/codeo:triage` reads only what is new

**Files:** Modify `skills/triage/SKILL.md`, `tests/triage-skill.test.sh`.

- [ ] **Step 1: Write the failing wording tests** with `must_contain` / `must_lack` (the file's own helpers): step 1.1 names `scripts/triage-scan.sh" list` and says the dossiers it prints are the only ones read; it says a run with nothing new reads none and says so in `## Notes`; step 6 appends the rows `triage-scan.sh rows` prints for every dossier read, merged into the ledger like any other row; the fingerprint list gains `scan:<N>`; the open-issue lookup is `github.sh" issue list` (filtered locally to `open`), fetched once at step 1 and reused at step 3; the duplicate check reads titles, then `issue search` / `issue view <N>` for each candidate and says so; `must_lack` `issue list-all`.
- [ ] **Step 2: Run and see it fail.** `bash tests/run.sh triage-skill.test` → FAIL.
- [ ] **Step 3: Edit the skill.** Outside every `<!-- rule: … -->` paragraph:
  1. Step 1.1: replace "under `.codeo/done/*/` on `origin/<base branch>`" with: "the done dossiers not yet scanned — `bash "${CLAUDE_PLUGIN_ROOT}/scripts/triage-scan.sh" list` prints their numbers (those under `.codeo/done/` on `origin/<base branch>` with no `scan:<N>` ledger row); read only those, with `git show origin/<base branch>:.codeo/done/<N>/<file>`. When it prints nothing, no dossier is read and `## Notes` says so." Keep the three bullets.
  2. Step 1.2's "Open issues with no branch or PR" bullet: replace the `list-all` call with `github.sh" issue list` (compact `{number,title,state}`), "filtered to `state == "open"`"; add "fetch it once; step 3 reuses it".
  3. Step 3: replace "Fetch them once — `… issue list-all` — and match on meaning" with "Match each item on meaning against the titles from the one `issue list` call; for a candidate, `github.sh" issue search "<key words>"` and, to read what an issue covers, `github.sh" issue view <N>` — only the candidates inspected are read in full".
  4. Fingerprint list in "Where it keeps its record": add `` `scan:<N>` `` (dossier `<N>` read; recorded at step 6, with decision `scanned`).
  5. Step 6: after "Append every decision to the ledger", add: "and, for every dossier step 1.1 read, the row `bash "${CLAUDE_PLUGIN_ROOT}/scripts/triage-scan.sh" rows <N>…` prints, so the next run skips it."
  6. The "Reads and writes" bullets in `docs/skills.md` are Task 8's.
- [ ] **Step 4: Run and see it pass; re-check the pins.** `bash tests/run.sh triage-skill.test` → `all cases passed`; `bash tests/run.sh inventory` → `all cases passed` (a pinned rule untouched). If it fails on a pinned rule, re-pin as the Global Constraints say.
- [ ] **Step 5: Proof of done.** `bash tests/run.sh triage` prints `all cases passed` (matches `triage-scan`, `triage-skill`), and `grep -rn "list-all" scripts skills tests docs/*.md` prints nothing.

### Task 6: the `prune.keep` config key

**Files:** Modify `lib/env.sh` (header list near line 64), `lib/config-keys.tsv`; test in `tests/doctor.test.sh`.

- [ ] **Step 1: Write the failing test.** Wherever `tests/doctor.test.sh` proves the `config-keys` check accepts `triage.parkedDays`, add the same case for `prune.keep`: a config holding `{"prune":{"keep":25}}` passes the check. Doctor checks key names only, so the number itself is validated by `prune.sh` (Task 7).
- [ ] **Step 2: Run and see it fail.** `bash tests/run.sh doctor.test` → FAIL (`prune.keep` unknown).
- [ ] **Step 3: Implement.** Add `prune.keep` on its own line after `triage.parkedDays` in `lib/config-keys.tsv`, and a header line in `lib/env.sh` beside `triage{parkedDays}`, in the same style: `#   prune{keep}             optional; how many of the newest archived dossiers scripts/prune.sh keeps (default 25)`.
- [ ] **Step 4: Proof of done.** `bash tests/run.sh doctor.test` prints `all cases passed`.

### Task 7: `scripts/prune.sh`

**Files:** Create `scripts/prune.sh`, `tests/prune.test.sh`.

Contract:

```
prune.sh            prints, for every archived issue past the newest prune.keep, one line:
                       <N> TAB prune TAB <plan path, or -> 
                       <N> TAB keep  TAB <reason>
                    reasons: `no scan row (run /codeo:triage)`,
                             `no removal record (bash scripts/cleanup.sh record <N>)`,
                             `linked from <path>`
                    and one stderr line: `prune: <k> newest kept, <p> to prune, <q> held back`
prune.sh --apply    refuses on the base branch (`prune: on <base>; switch to a chore branch first`), then
                    git rm's every `prune` line's dossier directory and plan file from the working tree
                    (all paths must be tracked here or nothing is removed), prints `removed #<N>` per
                    issue, never commits.
```

Rules, in order: archived issues are the numeric `done/<N>` directories on `origin/<base>` (fetched first; failure is exit 1); `prune.keep` is `config.sh get '.prune.keep // 25'` and must match `^[0-9]+$` (else `prune: prune.keep must be a whole number`, exit 1); recency is the commit time of `done/<N>/close.md` on `origin/<base>` (`git log -1 --format=%ct`), newest first, ties by higher `<N>` first, a dossier without a `close.md` using its newest file; the first `keep` are kept silently. The rest are tested for, in this order, a `scan:<N>` row (`triage-scan.sh scanned`), a removal record (`git ls-tree --name-only refs/remotes/origin/codeo/intake -- .codeo/intake/cleanup/removed/` as `cleanup.sh` reads it), and a link: one `git grep -ohE` pass over tracked `*.md` at `origin/<base>` outside the plans directory, `.codeo/` and `tests/fixtures/` collects every `done/<N>/` and `<plansDir>/<file>.md` mentioned, and the issue is held back when its directory or its plan is in that set (the printed path is the first page naming it, from `git grep -l`). An issue's plan is the first `<plansDir>/…​.md` path in `done/<N>/plan.md`'s `## Outcome` that exists on `origin/<base>`, else the single `<plansDir>/*-<N>.md`, else `-`. `plansDir` comes from `codeo_plans_dir`.

- [ ] **Step 1: Write the failing tests** (scratch bare origin + clone; `GIT_COMMITTER_DATE` fixes each `close.md`'s age; ledger and removal records committed on a `codeo/intake` branch in the scratch origin): with `prune.keep` 2 and issues 1-6 archived (4 and 5 newest by date, not by number), all with plans, a scan row and a record: the output prunes the other four, with the expectation written from the date order and not the numbers (issue 1 deliberately has the newest date, so it is kept while a higher number is pruned); an issue with no scan row is `keep … no scan row`; one with no record is `keep … no removal record (bash scripts/cleanup.sh record <N>)`; one whose dossier a tracked `docs/x.md` links is `keep … linked from docs/x.md`, and so is one whose plan is linked; an issue with no plan prints `-`; a non-numeric `done/notes` is ignored; `prune.keep` `abc` exits 1; `prune.keep` 0 prunes every eligible issue; `--apply` on `main` exits 1 and removes nothing; `--apply` on a branch stages exactly the listed directories and plans (`git status --porcelain` shows only `D`), leaves held-back ones, and creates no commit; `--apply` when a listed path is missing locally exits 1 and removes nothing; **a prune-only change passes the check**: with the staged deletions committed on the branch, `bash scripts/qc-verdict.sh origin/main HEAD` exits 0 and prints `no archived dossier in this PR`.
- [ ] **Step 2: Run and see it fail.** `bash tests/run.sh prune.test` → FAIL (no script).
- [ ] **Step 3: Implement** `scripts/prune.sh` as above: `set -euo pipefail`, `source lib/env.sh`, the same `git fetch -q --prune origin` and refspec guard `cleanup.sh` uses, `die() { echo "prune: $*" >&2; exit 1; }`, no GNU-only tools; sort with `sort -k1,1nr -k2,2nr` on `<epoch> <N>` lines.
- [ ] **Step 4: Run and see it pass.** `bash tests/run.sh prune.test` → `all cases passed`.
- [ ] **Step 5: Proof of done.** `bash tests/run.sh prune.test` prints `all cases passed`; `shellcheck scripts/prune.sh` prints nothing; `bash tests/run.sh gnu-free` and `bash tests/run.sh pipefail-safe` print `all cases passed` (they scan the new script).

### Task 8: Documentation

**Files:** the pages below. Proof for the task: `bash tests/run.sh links.test` and `bash tests/run.sh readme.test` print `all cases passed`.

- [ ] **`docs/dossier.md`.** In `## Where` replace the closing sentence "Nothing is ever deleted — a closed issue's dossier is the best record of why it closed the way it did." with: "A finished dossier is kept until it ages out: the newest `prune.keep` archives stay, older ones may be pruned once they are triaged and cleanup-recorded (see *Pruning* below), and git history keeps every one." Add a `## Pruning` section after `## Durability`, with the Mermaid flowchart's `prune` half, the four conditions, the commands (`bash scripts/prune.sh`, `bash scripts/prune.sh --apply`, then commit and open a pull request from a `chore/prune-<date>` branch; a prune-only pull request needs no `qc.md` and passes `qc-verdict`), and what a pruned issue loses: `/codeo:cleanup` can no longer list it, `clock.sh run <N>` finds no dossier, and a plan it names leaves `docs/plans/` with it.
- [ ] **`docs/release-checklist.md`.** Add one numbered step at the **end** of the engineer's list (Q6: nothing already there is renumbered, so #364's edits to the page merge cleanly): "Housekeeping, any time after a release: `bash scripts/prune.sh`; run `/codeo:triage` and `bash scripts/cleanup.sh record <N>` for any issue it holds back that you want pruned; then `bash scripts/prune.sh --apply`, commit on a `chore/prune-<date>` branch and merge it".
- [ ] **`docs/skills.md`, `triage` section.** Reads: "only the archived dossiers without a `scan:<N>` ledger row (`scripts/triage-scan.sh list`), and the issue titles and states from `github.sh issue list`; an issue's body only when the item names it as a candidate". Writes: the ledger also gains a `scan:<N>` row per dossier read. `cleanup` section: one sentence that an issue pruned from `main` is no longer listed.
- [ ] **`docs/configuration.md`.** A row `| prune.keep | no | 25 | How many of the newest archived dossiers scripts/prune.sh keeps; older ones are pruned only when triaged, cleanup-recorded and not linked from a page. |`.
- [ ] **`docs/review-engine.md`** (the `repoContext` paragraph near line 141): the copy leaves out `.codeo` and the project's `plansDir`; files passed to `review.sh` are unaffected.
- [ ] **`docs/clock.md`** (line 119): add "a dossier pruned from `main` has no `.codeo/done/<N>/` to read; `clock.sh run <N>` then reports that, so keep the numbers you want by running it before the prune".
- [ ] **`docs/troubleshooting.md`** (Q8: one block appended at the end of the page, so the other branches' entries do not collide): one entry for `prune:` lines (symptom: `prune: on main…` / `prune.keep must be a whole number` / `prune: … not in this checkout`; fix) in the existing Symptom / Cause / Fix form.
- [ ] **`changelog.d/377.md`** in the fragment format of `changelog.d/365.md` (`Config schema: additive (prune.keep)`, `Shared state: unchanged` — the ledger gains rows, not a new file, `Safe to bump mid-workflow: yes`), and a bullet naming `issue list` replacing `issue list-all`, `.rgignore`, `scripts/prune.sh` and `scripts/triage-scan.sh` (#377).

### Task 9: The whole suite

- [ ] **Step 1:** `bash tests/run.sh` → `all cases passed`.
- [ ] **Step 2:** `shellcheck scripts/*.sh lib/*.sh tests/*.sh` → prints nothing (the project's own shellcheck scope; if the repository runs it with a different file list, use that one, found in `.github/workflows/ci.yml`).
- [ ] **Step 3: Spot-check the real repository, read-only.** `bash scripts/triage-scan.sh list | wc -l` prints the count of archives without a scan row (all of them until the first `/codeo:triage` run after this lands); `bash scripts/prune.sh 2>&1 | tail -3` runs without error and its stderr summary shows 0 to prune (nothing is scanned yet), proving the held-back rule against real data. Do not run `--apply`.
- [ ] **Proof of done.** `bash tests/run.sh` prints `all cases passed`, and `shellcheck` prints nothing.

## Self-review against the issue

| Acceptance criterion | Task |
|---|---|
| Repeat triage with nothing new reads no done dossier; one new merge reads only it | 4, 5 |
| Triage no longer loads all closed issue bodies; titles and states plus inspected candidates | 1, 5 |
| `rg` skips `.codeo/done/` and `docs/plans/`; direct reads and scripts work as before | 2 (and the `find`/`grep` limit is documented in 8) |
| `review.sh` `map`/`repoContext` copies leave `plansDir` out; an input plan is still sent | 3 |
| Documented, tested pruning, no `qc-verdict` failure, no loss of an untriaged or unrecorded issue | 6, 7, 8 |
| `tests/run.sh` passes, `shellcheck` clean | 9 |

**Not covered, by the engineer's answers:** Glob/`find`/`grep` in Claude Code sessions on Linux and macOS read no ignore file, so `.rgignore` does not reach them; only pruning shrinks what they walk. Adding `.rgignore` to adopting projects through `/codeo:setup` is the follow-up the issue already names.

## Round 2 — a dossier is scanned only when it is settled

**Why:** QC round 2 found that `triage-scan.sh rows` wrote a `scan:<N>` row for every dossier read, at step 6 only. A finding the engineer deferred never came back (its dossier is not read again, and `prune.sh` counted the row as triaged), and a run that found nothing new wrote no rows, so the next run read the same dossiers again.

**Decision (Q9-Q11):** a `scan:<N>` row means *every item from that dossier has a firm decision*. A dossier with a `deferred` or `fix named` item gets no row and is read again, which is how its items come back. Every run writes the rows, a nothing-new run included, from the list of dossiers it recorded as read. `prune.sh` also holds back an issue with an undecided item and reads scan rows from the pushed ledger only. Two small fixes ride along: the removal-record hint, and the plan lookup that guessed from a file name.

```mermaid
flowchart TD
    A[triage-scan.sh list] --> B[read those dossiers; note the numbers under Notes]
    B --> C[collect items, ask, record answers]
    C --> D[triage-scan.sh settle N…]
    D -->|every item of N has a firm decision| E[append scan:N row]
    D -->|N has a deferred or fix-named item| F[no row: N is read again next run]
    E --> G[prune.sh: scan row from the pushed ledger]
    G --> H{triage-scan.sh open lists N?}
    H -->|yes| I[keep: undecided triage item]
    H -->|no| J[removal record and link checks as before]
```

**Ledger vocabulary used below.** A row is `| <fingerprint> | <what> | <decision> | <date> |`. An item of a done dossier has the fingerprint `qc:<N>:<id>` or `implement:<N>:<slug>`. A decision is *weak* when it is `deferred` or `fix named`, otherwise *firm*. A fingerprint is *open* when it has a weak row and no firm row (`intake.sh`'s merge never lets a weak row replace a firm one, so a firm row wins). An issue is *open* when any of its fingerprints is open.

**Footprint change:** the round 2 footprint is round 1's plus `tests/doctor.test.sh` and `tests/readme.test.sh` (QC F7, the two deviations already recorded in `implement.md`). Every other file of Tasks 10-14 is already in it.

**Documentation moved by round 2:** `docs/dossier.md` (Pruning), `docs/skills.md` (triage), `docs/release-checklist.md` (step 9), `docs/troubleshooting.md` (the `prune:` block), `changelog.d/377.md`. No other page changes.

**Order:** Task 10, then 11 and 12 (independent of each other), then 13, then 14.

### Task 10: `triage-scan.sh settle` and `open`; `scanned` reads the pushed ledger only

**Files:** Modify `scripts/triage-scan.sh`, `tests/triage-scan.test.sh`.

Interface (replaces `rows`):

```
triage-scan.sh list        unchanged: done dossiers on origin/<base> with no scan row (tip + local ledger)
triage-scan.sh scanned     CHANGED: scan rows of origin/codeo/intake's ledger only, ascending (no local copy)
triage-scan.sh open        issue numbers, ascending, with an open fingerprint (`qc:<N>:…`, `implement:<N>:…`),
                           read from origin/codeo/intake's ledger only
triage-scan.sh settle <N>… for each number with no open fingerprint in the tip + local ledger, the row
                           | `scan:<N>` | every item decided | scanned | <YYYY-MM-DD> |
                           for each one that has an open fingerprint, no row and, on stderr,
                           `triage-scan: #<N> has an undecided item; not marked scanned`; exit 0
```

`rows` is removed (an unknown verb gives the usage line). `settle` reads the union because the run may already hold rows the tip lacks; `scanned` and `open` read the tip alone because `prune.sh` must act only on what is pushed.

- [ ] **Step 1: Write the failing tests** in `tests/triage-scan.test.sh` (its scratch origin and clone; ledger rows committed on `codeo/intake`): `settle` prints a row for a number with no weak row; withholds, with the stderr line, a number whose only row is `| \`qc:3:N1\` | x | deferred | … |`; withholds for `fix named` and for `implement:<N>:<slug>`; prints the row when a later firm row for the same fingerprint exists (tip weak, local firm, and the reverse); mixed numbers print only the settled ones in the order given; `open` prints the open numbers ascending across a digit boundary (9, 10, 100) and ignores a local-only weak row; `scanned` no longer lists a local-only scan row while `list` still hides that dossier; `rows` is a usage error. Update the existing `rows` cases (lines 87-92) to `settle` with the new row text.
- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh triage-scan.test` → FAIL (`settle` unknown).
- [ ] **Step 3: Implement.** Keep `LC_ALL=C sort -u` into `comm` as now. Parse a row with `awk -F'|'` (trim each field); fingerprint is field 2 stripped of backticks, decision is field 4. Build `weak_fps` and `firm_fps` from the chosen ledger text, `open = weak − firm`, then the issue numbers from `qc:`/`implement:` prefixes. Refactor `scanned_numbers` to take `tip` or `union`. Update the header comment and usage string.
- [ ] **Step 4: Proof of done.** `bash tests/run.sh triage-scan.test` prints `all cases passed`; `shellcheck -x scripts/triage-scan.sh tests/triage-scan.test.sh` prints no warning.

### Task 11: `/codeo:triage` marks a dossier scanned only when settled, and every run writes its rows

**Files:** Modify `skills/triage/SKILL.md`, `tests/triage-skill.test.sh`. Do not touch any `<!-- rule: -->` paragraph's text; only the sentences below.

- [ ] **Step 1: Write the failing wording tests** (`must_contain` / `must_lack`): step 6 names `scripts/triage-scan.sh" settle <N>` and no longer `rows <N>`; the fingerprint paragraph says the `scan:<N>` row is written only when every item from the dossier has a firm decision; step 1.1 says the numbers `list` printed are noted under the run's `## Notes` as `Dossiers read:` and that step 6 uses that line; step 4 says a run that finds nothing new asks nothing and still goes to step 6, and no longer says it "writes only its `## Log` line"; step 6 says a dossier with a deferred or fix-named item gets no row and is read again, and that an item left unrecorded at step 5 keeps its dossier out of the `settle` call.
- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh triage-skill.test` → FAIL.
- [ ] **Step 3: Edit the skill.**
  1. Fingerprint paragraph (the `scan:<N>` one, outside the pinned `triage-02` rule): "A done dossier that step 1.1 read has one more fingerprint, `scan:<N>`, recorded at step 6 with the decision `scanned` once every item from it has a firm decision; a dossier with a deferred or fix-named item has none and is read again next run, which is how the item comes back."
  2. Step 1.1: after "read only those, with `git show …`", add: "Note the numbers under the run's `## Notes` as `Dossiers read: <numbers>`; step 6 works from that line, never from a second `list`."
  3. Step 4 last sentence becomes: "A run that finds nothing new says so, asks nothing, and goes straight to step 6 to record the dossiers it read."
  4. Step 6: replace the `triage-scan.sh rows <N>…` clause with: "and, for the dossiers named on the `Dossiers read:` line, the rows `bash "${CLAUDE_PLUGIN_ROOT}/scripts/triage-scan.sh" settle <N>…` prints (merged into the ledger like any other row). It prints no row for a dossier that still has a deferred or fix-named item, and a dossier with an item left unrecorded at step 5 (a board failure, an exit 4) is left out of the call; both are read again next run, and the report names them."
- [ ] **Step 4: Proof of done.** `bash tests/run.sh triage-skill.test` prints `all cases passed`; `bash tests/run.sh skills-lint` and `bash tests/run.sh triage` print `all cases passed`.

### Task 12: `prune.sh` holds back undecided issues; the removal-record hint; no plan guessed from a file name

**Files:** Modify `scripts/prune.sh`, `tests/prune.test.sh`.

- [ ] **Step 1: Write the failing tests** in `tests/prune.test.sh` (its scratch repo and ledger helper): an issue with a scan row and an open `qc:<N>:…` row is `keep` with reason `undecided triage item (run /codeo:triage)`, reported after `no scan row` and before `no removal record`; one whose weak row has a later firm row is not held back; a scan row present only in the local ledger gives `no scan row (run /codeo:triage)`; a failing `triage-scan.sh open` stops the run with nothing listed and `prune: could not read the triage ledger`; the missing-record reason reads `no removal record (run /codeo:cleanup, or cleanup.sh record <N> then intake.sh commit cleanup)`; a dossier whose `plan.md` `## Outcome` names no existing plan is listed `prune` with plan `-`, and a file named `…-<N>.md` in the plans directory is left in place and absent from `prune_files`. Update every existing case that asserted the old reason text or relied on the file-name fallback.
- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh prune.test` → FAIL.
- [ ] **Step 3: Implement.** After reading `scanned`, read `undecided=$(bash "$CODEO_PLUGIN_ROOT/scripts/triage-scan.sh" open) || die "could not read the triage ledger"`; in the loop add the check between the scan-row and removal-record checks; change the removal-record message; in `plan_of` delete the `found=…` fallback so it prints `-` when no path from the Outcome exists. Update the header comment (reasons, order, the plan rule).
- [ ] **Step 4: Proof of done.** `bash tests/run.sh prune.test` prints `all cases passed`; `shellcheck -x scripts/prune.sh tests/prune.test.sh` prints no warning.

### Task 13: Documentation

**Files:** Modify `docs/dossier.md`, `docs/skills.md`, `docs/release-checklist.md`, `docs/troubleshooting.md`, `changelog.d/377.md`. Present tense, no issue numbers, no "now" or history; draw nothing new except the Pruning flowchart change.

- [ ] **`docs/dossier.md`, Pruning.** Condition 2 reads: "`/codeo:triage` has settled it: the pushed triage ledger holds a `scan:<N>` row, which triage writes only when every item from the dossier has a firm decision, and no item of it is deferred or fix-named." The flowchart gains a node between the scan check and the removal-record check, `keep: undecided triage item (run /codeo:triage)`, and the removal-record node's text becomes `keep: no removal record (run /codeo:cleanup)`. Say a prune reads the ledger on `origin/codeo/intake` only, and that a dossier whose `## Outcome` names no existing plan is pruned without a plan, the plans directory untouched. Check the diagram parses as before.
- [ ] **`docs/skills.md`, triage section.** The `scan:<N>` row is written per dossier whose items are all decided, in every run including one that asks nothing; a dossier with a deferred or fix-named item is read again until it is decided; the run file's `Dossiers read:` line.
- [ ] **`docs/release-checklist.md`, step 9.** The missing-record instruction names `/codeo:cleanup` (which proves a container is gone first) and, for a record written by hand, `cleanup.sh record <N>` followed by `intake.sh commit cleanup`; a held-back issue with an undecided triage item is resolved by running `/codeo:triage`.
- [ ] **`docs/troubleshooting.md`, the `prune:` block (the existing block, one place).** Add the `undecided triage item (run /codeo:triage)` message with what it means and the fix, and the new removal-record text, quoting what `prune.sh` prints.
- [ ] **`changelog.d/377.md`.** One sentence added to the bullet: triage marks a dossier scanned only when every item from it is decided, so a deferred item is still read again. The three header lines stay as they are (`Config schema: unchanged` must agree with the other fragments).
- [ ] **Proof of done.** `bash tests/run.sh links`, `readme`, `changelog` and `review-docs` each print `all cases passed`.

### Task 14: The whole suite

- [ ] **Step 1:** `bash tests/run.sh` → `all cases passed` (run in the background and wait for it; `tests/gnu-free.test.sh` takes over ten minutes).
- [ ] **Step 2:** `shellcheck -x scripts/triage-scan.sh scripts/prune.sh tests/triage-scan.test.sh tests/prune.test.sh tests/triage-skill.test.sh` → no warning (info-level SC1091 and SC2016 appear on untouched files too).
- [ ] **Step 3: Spot-check the real repository, read-only.** `bash scripts/triage-scan.sh open | wc -l` runs without error; `bash scripts/prune.sh 2>&1 | tail -3` runs without error and still shows 0 to prune (nothing is outside the newest 25 that is also scanned, recorded and unlinked).
- [ ] **Proof of done.** `bash tests/run.sh` prints `all cases passed`.

### Round 2 self-review against QC round 2

| QC finding | Task |
|---|---|
| F1: a deferred finding never comes back, and prune can delete its dossier | 10 (`settle`, `open`), 11, 12 |
| F2: a run that finds nothing new records no rows; the read list is not recorded | 11 |
| F3: the removal-record hint omits the push | 12, 13 |
| F5: a plan guessed from a file name | 12 |
| F6: the local ledger feeds prune | 10 (`scanned` reads the tip only), 12 |
| F7: two files outside the footprint | footprint, written at the hand-off |
| F4: `Config schema: unchanged` | left as is (Q11) |
