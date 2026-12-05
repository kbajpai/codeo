# Verify and close the multi-engineer safety work (#194) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make acceptance criteria 2, 3 and 4 of tracker #194 true in the merged code, so the tracker can close with every criterion verified.

**Architecture:** Criterion 1 already holds (#195-#201 are closed). Three read-only audits of `main` found the remaining gaps: ownership holes that let a second engineer act with nothing recorded (criterion 2), guards that read a failed check as "all clear" (criterion 3), and settings the guards rely on that `doctor`, the docs or the release checklist do not cover, plus rulesets that were never applied to the live repository (criterion 4). Each gap becomes one small test-first change to an existing script. No new service, no new datastore; git and GitHub stay the source of truth.

**Tech Stack:** bash (the host scripts stay bash 3.2 clean), `jq`, `gh`, stub-based `tests/*.test.sh` run by `tests/run.sh`.

**Spec:** the answered questions in `.codeo/194/plan.md` (Q1-Q7), and the audit findings named G1-G11 and F1-F5 there.

## Decisions

| Question | Decision |
|---|---|
| Q1 ownership gaps | Fix G1, G7, G8, G9, G10 with tests. |
| Q2 container identity (with Q8) | The acting identity of every container command is the **GitHub login** (`gh api user`). `CODEO_OWNER` stops being a bypass; `--override "<words>"` lifts a refusal and is recorded in the issue's tracking comment. New containers, volumes and labels carry the login. Containers made before this change carry the OS user (`id -un`) and are still found, by their old names, and still accepted when the label is the caller's login or the caller's own OS user, with a `note:`; nothing is renamed. A host where `gh` cannot say who you are refuses with `sign in with gh auth login` and touches nothing. |
| Q3 web-session identity | An unverified `CODEO_GITHUB_LOGIN` identifies the actor but never satisfies `lock.sh verify`; a hosted session passes with `--override "<words>"` and a recorded line. |
| Q4 legacy fallbacks | Accepted and documented (G2, G4, G6, G11) with the release that may remove them; one follow-up issue removes them after v1.1.0. |
| Q5 fail-open | Fix F1, F2, F3; make F4 refuse; F5 becomes its own issue. |
| Q6 live rulesets | The plan ends with an engineer task that applies and verifies them. |
| Q9 overlap with #268 | Sequence after #268: Tasks 9, 10 and 11 start only once #268 has merged (rebase onto `main` first, then re-read the container scripts #268 changed); every other task goes ahead now. |
| Q7 doctor, docs, checklist | New or tightened `doctor` rows for the board `Status` options, `issue/**`, CODEOWNERS paths and the claim/live-ref assumption; token scope and these checks in the release checklist and `docs/troubleshooting.md`; the `qc-verdict` source and merge methods stay undocumented as not relied on. |

Options rejected: keeping the OS user as the acting identity (Q8: the engineer chose the GitHub login); closing the legacy fallbacks now (breaks any project mid-workflow on an older codeo); fixing F5 here (it touches the generated container scripts' default repository and needs its own review).

```mermaid
flowchart TD
    A[lock.sh verify] --> B{codeo_whoami}
    B -- fails --> R1[refuse: could not tell who you are]
    B -- User --> C{owner / assignee / lock user match?}
    B -- unverified web login --> U[refuse: login not verified, say --override]
    C -- no --> R2[refuse: belongs to X]
    C -- yes --> OK[verified]
    R2 --> O{--override words?}
    U --> O
    O -- yes --> W[append override line under ## Notes, verified by override]
    O -- no --> STOP[stop]
```

## Global Constraints

- **Order:** Tasks 1-8 and 12-16 do not touch #268's files and run first. Tasks 9-11 wait for #268 to merge; Task 15 still follows the merge of this pull request. If #268 has not merged when Tasks 1-8 and 12-16 are done, `/codeo:implement` stops and says so rather than starting Task 9.
- No invariants document is configured, so there is no invariant check. No shared environment is configured: no task carries `Needs lease:`, and every task is proved in this checkout. No `wiki` module: `wiki:` is `none`.
- Every task is proved by the one configured suite, `shell`. The suite has no single-test filter, so the proof is its whole `test` command, `bash tests/run.sh`, which must exit 0. While working, `bash tests/run.sh <pattern>` runs only the files whose name contains `<pattern>`.
- Edit the template under `templates/containers/`, never the rendered copy under `.devcontainer/` or `.sbx/`; `.devcontainer/scripts/*` are generic and edited in place. Revisions are stamped once, in Task 11, not per task. The launcher and host CLI stay bash 3.2 clean (`tests/cmd-mode.test.sh` fails on `${x,,}`, `mapfile`, `declare -A`).
- No `skills/**` file and no `tests/*-skill.test.sh` file changes, so the exclusive `skill` resource is not touched. The skills already say "print its one line and stop; `--override` only on the engineer's words", which covers the new refusals; the documentation says so.
- A refusal a script cannot lift on its own names the override that does, and the override writes one durable line (a dossier `## Notes` line, or the tracking comment). A refusal that cannot be checked still fails closed and is not lifted by any override.
- The tracker's own checkboxes and the `Closes #194` line are `/codeo:close`'s work; this plan does not edit the issue.
- Documentation moved: `docs/handoff.md` (identity flow and the legacy-fallback table), `docs/troubleshooting.md` (container refusal and the new `doctor` rows), `docs/release-checklist.md` (token scope, new rows), `.devcontainer/README.md` and `.devcontainer/codeo.1` (the override flag), `.sbx/README.md`. `docs/setting-up.md` and `docs/configuration.md` state no setting these changes alter.

## File Structure

| File | Change |
|---|---|
| `scripts/qc-verdict.sh`, `tests/qc-verdict.test.sh` | refuse when a git read fails (F4) |
| `scripts/inflight.sh`, `scripts/overlap.sh`, `tests/inflight.test.sh`, `tests/overlap.test.sh` | fetch every branch, not the clone's refspec (F1) |
| `scripts/intake.sh`, `tests/intake-lease.test.sh` | unparseable lease reads as unreadable (F2); `release-all` and `wait` need the issue's verified owner (G7) |
| `scripts/claim.sh`, `tests/claim.test.sh` | refuse an empty login (F3); `--release` needs the branch (G8) |
| `scripts/github.sh`, `tests/github.test.sh` | `ref put\|delete` only under the caller's own login (G9) |
| `scripts/cleanup.sh`, `tests/cleanup.test.sh` | print deletes only for the caller's own live branches (G10) |
| `scripts/lock.sh`, `tests/lock-verify.test.sh` | an unverified login needs `--override` (Q3) |
| `templates/containers/.devcontainer/codeo-track.sh`, `tests/track.test.sh` | new `override` verb recording a line in the tracking comment (G1) |
| `templates/containers/.devcontainer/codeo`, `codeo-container.sh`, `templates/containers/.sbx/codeo-sandbox.sh`, `codeo-serve.sh`, `tests/owner.test.sh`, `tests/cmd-mode.test.sh`, `tests/codeo-command.test.sh`, `tests/sandbox.test.sh`, `tests/serve.test.sh` | owner gate: identity is the GitHub login, `--override` (G1) |
| rendered `.devcontainer/*`, `.sbx/*`, `templates/containers.manifest`, `.devcontainer/codeo.1`, `.devcontainer/README.md`, `.sbx/README.md` | rendered, stamped, documented |
| `scripts/doctor.sh`, `tests/doctor.test.sh` | rows for `issue/**`, CODEOWNERS paths, claim/live refs and board `Status` options (Q7) |
| `docs/handoff.md`, `docs/troubleshooting.md`, `docs/release-checklist.md`, `changelog.d/194.md` | documentation and the changelog fragment |

### Footprint

```
files:      scripts/qc-verdict.sh, scripts/inflight.sh, scripts/overlap.sh, scripts/intake.sh, scripts/claim.sh, scripts/github.sh, scripts/cleanup.sh, scripts/lock.sh, scripts/doctor.sh, templates/containers/**, templates/containers.manifest, .devcontainer/**, .sbx/**, tests/**, docs/handoff.md, docs/troubleshooting.md, docs/release-checklist.md, changelog.d/194.md, docs/plans/2026-12-05-verify-multi-engineer-safety-194.md
wiki:       none
exclusive:  none
sequenced:  after #268 — tasks 9-11 (the container scripts) wait for it to merge; it changes the same scripts and restamps the same templates (Q9, Q10)
```

---

### Task 1: `qc-verdict.sh` refuses when a git read fails (F4)

**Files:** `scripts/qc-verdict.sh`, `tests/qc-verdict.test.sh`

- [ ] **Step 1: Failing test.** In `tests/qc-verdict.test.sh` add `a_failing_ls_tree_is_a_failure`: run the script with a `git` shim on `PATH` that exits 1 for `ls-tree` (and for `diff --name-only`) and delegates everything else. Assert exit 1 and a `qc-verdict: cannot read ...` line. Expected failure today: exit 0, "no archived dossier in this PR".
- [ ] **Step 2: Implement.** At `scripts/qc-verdict.sh:55` and `:60-62` replace `|| true` on the `git ls-tree` and `git diff` pipelines with a captured exit status: run the git command alone, call `fail "cannot read <what>: <git's line>"` and skip the dependent judgement when it fails; keep `grep`'s "no match" exit 1 as an empty list only after git itself succeeded.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0 (`bash tests/run.sh qc-verdict` runs the one file; it must print `all cases passed`).

### Task 2: `inflight.sh` and `overlap.sh` see every branch (F1)

**Files:** `scripts/inflight.sh`, `scripts/overlap.sh` (inherits it), `tests/inflight.test.sh`, `tests/overlap.test.sh`

- [ ] **Step 1: Failing test.** In `tests/inflight.test.sh` add `single_branch_clone_still_sees_other_workflows`: clone a fixture origin with `--single-branch` (refspec for `main` only), push a second workflow branch to the origin, run `inflight.sh --except <N>`. Assert the output names the second branch. Expected failure today: "no other workflow in flight", exit 0. Add the same case to `tests/overlap.test.sh` asserting an overlap line is printed.
- [ ] **Step 2: Implement.** At `scripts/inflight.sh:97` fetch with an explicit full refspec: `git fetch -q --prune origin '+refs/heads/*:refs/remotes/origin/*'`; keep the `inflight: cannot read origin — ...` failure path unchanged.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0 (`bash tests/run.sh inflight` and `bash tests/run.sh overlap` for the two files).

### Task 3: An unparseable lease reads as unreadable (F2)

**Files:** `scripts/intake.sh`, `tests/intake-lease.test.sh`

- [ ] **Step 1: Failing test.** Add `a_lease_without_an_issue_line_is_not_free`: publish a lease file on the fixture intake branch that has `by:` and `checkout:` but no `issue:` line; run `lease take <resource> 9 x`. Assert it refuses, the file on origin is unchanged, and no hook ran. Expected failure today: the take overwrites the lease. Add the same for `lease check` (exit 2, not 1) and `release`.
- [ ] **Step 2: Implement.** `holder()` (`scripts/intake.sh:743`) distinguishes "no such file" (empty, as now) from "file present, no readable `issue:`" (return a non-zero status). `take`, `release` and `check` treat that status as `intake: <resource>'s lease record is unreadable — nothing was changed`, exit 2. Callers already handle exit 2 as "could not check".
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0 (`bash tests/run.sh intake-lease`).

### Task 4: `claim.sh` refuses an empty login and an unbranched release (F3, G8)

**Files:** `scripts/claim.sh`, `tests/claim.test.sh`

- [ ] **Step 1: Failing tests.** Add `claim_without_a_login_refuses` (`claim.sh 12 <branch> <worktree>` with no fourth argument: exit 1, one `claim:` line naming the login; nothing pushed) and `release_without_a_branch_refuses` (`claim.sh --release 12 <repo>`: exit 2 with the usage line; the claim ref still exists). Expected failure today: the claim records `Claimant: unknown`, and the release deletes the ref.
- [ ] **Step 2: Implement.** `claim_commit` (`scripts/claim.sh:242-243`) dies when `who` is empty instead of using `unknown`, for `claim`, `--resume`. `--release` (`scripts/claim.sh:348`) makes `<branch>` mandatory (`usage: claim.sh --release <issue> <repo> <branch>`), so the read-and-compare always runs. Update the usage header comments (`:14`, `:105`) and every existing test call that omitted the login or the branch.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0 (`bash tests/run.sh claim`).

### Task 5: `release-all` and `wait` need the issue's verified owner (G7)

**Files:** `scripts/intake.sh`, `tests/intake-lease.test.sh`

- [ ] **Step 1: Failing tests.** Add `release_all_refused_for_another_engineers_issue` (a second login, no recorded override, runs `lease release-all <N>` for an issue it does not own: exit 1, the other issue's `waiting/*-N.md` still on origin) and `wait_refused_for_another_engineers_issue`. Add `release_all_by_the_owner_still_works`. Expected failure today: the wait file is deleted or rewritten.
- [ ] **Step 2: Implement.** In `lease()` for `release-all` and `wait`, before anything is written, require that `$CODEO_STATE_DIR/active` names `<N>` and `bash "$(dirname "${BASH_SOURCE[0]}")/lock.sh" verify --no-live` exits 0 (the same call the owner path of `steal` makes at `scripts/intake.sh:1136`); otherwise die with `intake: #<N> is not yours to change — <the verify line>`. No override here: the engineer's override is `lock.sh verify --override`, recorded by the skill, and the next call passes.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0 (`bash tests/run.sh intake-lease`). Also `grep -rn 'release-all\|lease wait' skills scripts` shows only callers that run in the issue's own checkout.

### Task 6: `github.sh ref` writes only under the caller's own login (G9)

**Files:** `scripts/github.sh`, `tests/github.test.sh`

- [ ] **Step 1: Failing test.** Add `ref_put_refuses_another_login`: with `gh` stubbed so `GET /user` answers `alice`, `github.sh ref put refs/codeo/live/12/bob/laptop <msg>` and `ref delete refs/codeo/live/12/bob/laptop` exit 1 with `ref <sub>: <ref> belongs to bob, you are alice` and make no `POST`/`PATCH`/`DELETE` call. Add `ref_put_own_login_still_works` and `ref_delete_legacy_two_segment_still_works`. Expected failure today: the calls go through.
- [ ] **Step 2: Implement.** At `scripts/github.sh:259-285`, parse the optional login segment (the regex already allows it). When present it must equal `user_login`'s answer, case-insensitively; the legacy two-segment form stays allowed for `delete` only (cleaning up) and `put` requires the three-segment form. A login that cannot be resolved refuses.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0 (`bash tests/run.sh github`; `bash tests/run.sh live` must still pass, since `live.sh` always writes under its own login).

### Task 7: `cleanup.sh` prints deletes only for the caller's own live branches (G10)

**Files:** `scripts/cleanup.sh`, `tests/cleanup.test.sh`

- [ ] **Step 1: Failing test.** In a fixture where origin holds `codeo-live/7/alice/laptop`, `codeo-live/7/bob/desk` and `codeo-claim/7` for a proven-finished issue and the caller is `alice`, assert the printed `leftover` command deletes `codeo-live/7/alice/laptop` and `codeo-claim/7` and does not name `bob`, and that one `<N>\tleftover\tleft for bob: ...` note line names the other login's branch. Expected failure today: the command deletes all three.
- [ ] **Step 2: Implement.** `leftover_proof` (`scripts/cleanup.sh:190-197`) resolves the caller's login once (`github.sh user login`; unresolvable: print no live branch and say so, never "none") and filters the per-login names. Legacy one-segment names stay listed as before (nobody's).
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0 (`bash tests/run.sh cleanup`).

### Task 8: An unverified web login never satisfies `lock.sh verify` (Q3)

**Files:** `scripts/lock.sh`, `tests/lock-verify.test.sh`, `tests/identity.test.sh`

- [ ] **Step 1: Failing tests.** In `tests/lock-verify.test.sh` add `unverified_login_is_refused_without_override` (web session, `GET /user` refused, `CODEO_GITHUB_LOGIN=alice`, alice is the recorded owner: exit 1, `codeo: alice is not verified (hosted web session) — ...`), `unverified_login_passes_with_override` (exit 0, one `- <date> — override: alice over unverified: "<words>"` line under `## Notes`), and `unverified_login_is_not_lifted_when_unreadable` (a could-not-check refusal still refuses with `--override`). Expected failure today: the first passes with a note.
- [ ] **Step 2: Implement.** In `verify()` (`scripts/lock.sh:289-304`), after `check_owner` returns 0 and the type is `unverified`, set `refusal` and `refused_owner=unverified` instead of passing, so the existing override branch records it. `check_owner`'s note stays. Skew and live-session handling are untouched.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0 (`bash tests/run.sh lock-verify`).

### Task 9: `codeo-track.sh override` records an override in the tracking comment (G1)

**Files:** `templates/containers/.devcontainer/codeo-track.sh`, `tests/track.test.sh`

- [ ] **Step 1: Failing test.** Add `override_verb_appends_a_line`: with `gh` stubbed, `codeo-track.sh override 12 "<owner>" "<words>"` leaves the table rows unchanged and appends `- <date> — override: <actor> over <owner>: "<words>"` below the table; a second call appends a second line; a comment it cannot read exits 3 and prints one `track:` line; usage errors exit 2. Expected failure today: `unknown command`.
- [ ] **Step 2: Implement.** A new `override <N> <owner> <words>` verb using the existing `find_comment`, `read_body`, `parse_body`, `save` and `verify_write` helpers; the line goes in the text outside the table, which the script keeps. The actor is the GitHub login from `gh api user`; when it cannot be read the verb exits 3 with one `track:` line and writes nothing. Document it in `usage` and the header.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0 (`bash tests/run.sh track`).

### Task 10: The container owner gate identifies the caller by GitHub login (G1, Q8)

**Files:** `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.sbx/codeo-sandbox.sh`, `tests/owner.test.sh`, `tests/cmd-mode.test.sh`, `tests/codeo-command.test.sh`, `tests/sandbox.test.sh`, `tests/serve.test.sh`

- [ ] **Step 1: Failing tests.** The test harness stubs `docker` on a restricted `PATH`; add a stub `gh` (answers `api user -q .login` from `STUB_LOGIN`, or fails when `STUB_LOGIN` is unset) and a stub `id` (`STUB_OSUSER`). In `tests/owner.test.sh` add:
  - `owner_is_the_github_login`: `STUB_LOGIN=Bob.Smith` names the new container `codeo-bob-smith-<N>` and labels it `codeo.owner=Bob.Smith`.
  - `owner_env_is_not_a_bypass`: a container labelled `alice`, caller `bob`, `CODEO_OWNER=alice`: refused with `belongs to alice; nothing was touched (pass --override "<words>" to act on it anyway)`, no mutating docker call, one `note: CODEO_OWNER is ignored` line.
  - `override_requires_words` (`--override ""` exits 2) and `override_acts_and_records` (`--override "alice is out"` proceeds and runs `codeo-track.sh override <N> alice "alice is out"` once, before the first mutating docker call; a failed record means nothing is touched and exit 1).
  - `no_login_refuses`: `STUB_LOGIN` unset exits 1 with `cannot tell who you are: sign in with gh auth login`, no docker call but `info`.
  - `container_made_before_this_change_is_found`: a container named for the OS user and labelled with it (`codeo-<osuser>-<N>`, label `<osuser>`) is found, gated as the caller's when the label equals the login or the caller's own OS user, and used with one `note:` line; a label equal to neither is refused.
  - `home_has_no_override` (`--override` on `home` exits 2: no issue to record it on).
  Update the existing cases that set `CODEO_OWNER` to name the owner so they set `STUB_LOGIN` instead. Add the same refusal, no-login and override cases to `tests/sandbox.test.sh` for `check_name`, and to `tests/serve.test.sh`: the service resolves the login at run time and refuses, touching nothing, when it cannot. Expected failure today: the first case names the container from `id -un`.
- [ ] **Step 2: Implement.** In the same four helpers of each script (a test fails if their bodies differ), `owner_raw` prints the login from `gh api user -q .login` and dies when it cannot; `CODEO_OWNER` is no longer read for identity. `resolve_name` looks for the container under the login's name, then under the OS user's name (labelled for the OS user), then under the bare pre-owner name, as it does today for the last. `owner_gate` and `volume_gate` accept a label equal to the login (case-insensitive) or to the OS user, and otherwise refuse with the text above. `--override "<words>"` is accepted by `rm`, `shell` and `issue` (also with `--rebuild`); `--force` still never lifts a refusal. `codeo serve install` requires `gh api user` to answer and records the login in `serve.conf` for display only. Keep every change bash 3.2 clean.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0 (`bash tests/run.sh owner`, `cmd-mode`, `codeo-command`, `sandbox`, `serve` for the five files).

### Task 11: Render, stamp and document the container scripts

**Files:** `.devcontainer/*` and `.sbx/*` (rendered), `templates/containers.manifest`, `templates/containers/.devcontainer/codeo.1`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/troubleshooting.md`

- [ ] **Step 1: Failing check.** `bash scripts/containers.sh --check` after Tasks 9-10 prints `containers: edited .devcontainer/codeo` (and the others) and exits 1.
- [ ] **Step 2: Implement.** Run `bash scripts/containers.sh --stamp`, then `bash tools/man-embed.sh`, then `bash scripts/containers.sh --force`. Edit the man page (`codeo rm`, `shell`, `issue`: `--override <words>`), `.devcontainer/README.md` (lines 16, 492, 524: the owner is the GitHub login, `gh` must be signed in on the host, `CODEO_OWNER` no longer makes the command act on another owner; containers made before this change are found by their OS-user name; the override and where it is recorded; `home` has none) and `.sbx/README.md`, and replace the `set CODEO_OWNER=<other>` fix in `docs/troubleshooting.md:40-42`. Add `--override` to the completion words if `tests/completion.test.sh` lists flags per command.
- [ ] **Step 3: Proof of done.** `bash scripts/containers.sh --check` exits 0, then `bash tests/run.sh` exits 0.

### Task 12: `doctor` checks the settings the guards assume (Q7)

**Files:** `scripts/doctor.sh`, `tests/doctor.test.sh`

- [ ] **Step 1: Failing tests.** In `tests/doctor.test.sh` (stubbed `gh`) add: `ruleset_branches_requires_issue_prefix` (a ruleset covering only `feat/**`, `fix/**`, `docs/**`, `chore/**` fails `ruleset-branches` naming `issue/**`); `ruleset_review_requires_codeowners_paths` (a CODEOWNERS file with no line for `/.github/` or `/.codeo/config.json` fails `ruleset-review` naming the missing path; one with both passes); `ruleset_claims_fails_when_a_rule_blocks_codeo_refs` (an active branch ruleset whose include is `~ALL` or `refs/heads/**` with a `creation`, `update`, `deletion` or `non_fast_forward` rule and no bypass for the caller fails a new `ruleset-claims` row naming `codeo-claim/**` or `codeo-live/**`; the shipped rulesets pass); and a read failure of any of the three fails.
- [ ] **Step 2: Implement.** `ruleset-branches` adds `issue/**` to its wanted prefixes. `ruleset-review` reads the CODEOWNERS body it already fetches and requires entries for `/.github/` and `/.codeo/config.json` (the minimum every project that uses the config pin has; `tools/rulesets.sh check` keeps the longer codeo-specific list). A new `ruleset-claims` row joins `ruleset_rows`. All three fail on an unreadable answer, never pass.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0 (`bash tests/run.sh doctor`).

### Task 13: `doctor` checks the board's `Status` options (Q7)

**Files:** `scripts/doctor.sh`, `tests/doctor.test.sh`

- [ ] **Step 1: Failing test.** Add `board_status_options_are_checked`: with `gh project field-list` stubbed to a `Status` field lacking `In review`, the `board` row fails with `Status lacks: In review`; a full set passes; an unreadable field list fails. Expected failure today: `ok board: every configured project is readable`. Check which names `scripts/board.sh` and the config (`docs/configuration.md:56-60`) make configurable and compare against those, not hard-coded ones.
- [ ] **Step 2: Implement.** After a project reads, `board` reads its `Status` field options (`gh project field-list <p> --owner <o> --format json`) and requires the five the board code uses (`scripts/board.sh:150-152, 274`), honouring configured renames.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0 (`bash tests/run.sh doctor`).

### Task 14: Documentation and the changelog fragment

**Files:** `docs/handoff.md`, `docs/troubleshooting.md`, `docs/release-checklist.md`, `changelog.d/194.md`

- [ ] **Step 1: Failing check.** `bash tests/run.sh links` and `bash tests/run.sh skills-doc` pass today; after this task's text lands they must still pass, and `grep -n 'legacy fallback' docs/handoff.md` prints a line (it prints nothing today).
- [ ] **Step 2: Write.**
  - `docs/handoff.md`: in the identity section (lines ~138-160) state that an unverified `CODEO_GITHUB_LOGIN` identifies but never satisfies `verify` and that a hosted session passes with `--override`; keep the flowchart in step with the diagram above. Add a section `Legacy fallbacks` as a table, one row each: no owner and no assignee passes `verify` (G4); an unlabelled container or volume counts as the caller's (G2); a lease whose `by:` is an email is matched on `git config user.email` (G6); a draft with no dot in its name counts as the caller's (G11). Each row says what keeps it and "may be removed after v1.1.0".
  - `docs/troubleshooting.md`: the new refusals (an unverified login; `ref put` of another login's signal; `claim --release` without a branch; `release-all` for another engineer's issue) and the rows `ruleset-claims`, the tightened `ruleset-branches` and `ruleset-review`, and the `board` `Status` check, each as symptom, cause, fix as the page's other rows are.
  - `docs/release-checklist.md`: the `project` token scope (`gh auth refresh -s project`, checked by `doctor`'s `gh-scopes`), and in step 5 that `doctor` now includes the three new ruleset checks and the `Status` options.
  - `changelog.d/194.md`: `Shared state:` names the override line the tracking comment gains and that `claim --release` needs a branch; `Safe to bump mid-workflow:` says whether a workflow begun on 1.0.14 keeps working (it does, through the legacy fallbacks); bullets for each fix, naming #194.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0, which includes the link and skills-documentation tests, and `bash tools/changelog.sh assemble --dry-run` (if the script has no dry run, `bash tests/run.sh changelog`) accepts the fragment.

### Task 15: Apply and verify the live rulesets

Runs on: the engineer's host

**Files:** none (the repository's settings)

The audit found the live default-branch ruleset at 0 approvals with an `always` admin bypass, and no issue-branches ruleset. This changes the repository's settings, so it is the engineer's action, run after the pull request merges (CODEOWNERS must be on `main` first).

- [ ] **Step 1: Apply.**

```
bash tools/rulesets.sh apply
```

- [ ] **Step 2: Verify.**

```
bash tools/rulesets.sh check
```

```
bash scripts/doctor.sh
```

- [ ] **Step 3: Proof of done.** `bash tools/rulesets.sh check` exits 0 with no `rulesets:` line, and `bash scripts/doctor.sh` exits 0 with every `ruleset*` row `ok` (today it fails `ruleset-review`, `ruleset-bypass` and `ruleset-branches`). Merging your own pull request now needs the "bypass rules" tick, as the release checklist says.

### Task 16: File the follow-up issues

**Files:** none (GitHub issues, through `/codeo:issue`)

- [ ] **Step 1: File three issues**, each with `/codeo:issue`: (a) remove the legacy fallbacks (G2, G4, G6, G11) after v1.1.0; (b) F5 and #199's C11: the default repository in `codeo-track.sh`, `codeo-container.sh` and `codeo-sandbox.sh`; (c) the findings the child dossiers deferred and never filed: #196 F22, F25, F27, F28, F31, F33, F35, F37, F38; #198 F2-F6; #199 F4, F8-F13, C9, C10, C14; #197 F2 (the tracking comment has no compare-and-swap) and `board.sh set` without `--from`.
- [ ] **Step 2: Proof of done.** `gh issue list --state open --search "legacy fallbacks in:title" --json number -q length` prints `1` or more, and the same for `default repository in:title` and `deferred multi-engineer findings in:title`.
