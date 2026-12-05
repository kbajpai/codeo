# Multi-engineer safety, round 2: the QC send-back (#194) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Clear the three blocking findings of `qc.md` round 1 (F1-F3) and the non-blocking ones the engineer chose (F4, F5, F7-F10 and the doc notes), so that criterion 4 is met and the round-1 changes do not break a hosted session or a macOS pool host.

**Architecture:** Each fix is a test-first change to a script that round 1 already changed. There is no new script, no new file format and no skill change. A hosted session's override, which `lock.sh verify` already records in `init.md`, carries to `lease release-all` and `lease wait` for the same login (Q11). `doctor` drops `issue/**` (Q12). `codeo serve`'s request path reads the login that `install` recorded (Q13).

**Tech Stack:** bash (scripts: 4.3+; container templates: 3.2), jq, gh, git; tests in `tests/*.test.sh`, run with `bash tests/run.sh [pattern]`.

**Spec:** issue #194's acceptance criteria (`.codeo/194/init.md`), `qc.md` round 1, and the answers to Q11-Q14 in `.codeo/194/plan.md`. Round 1's plan is `docs/plans/2026-12-05-verify-multi-engineer-safety-194.md`.

## Decisions

| Question | Decision |
|---|---|
| Q11 (F1) hosted `release-all`/`wait` | A new `lock.sh verify --recorded-override` passes an unverified login when the issue's local `init.md` `## Notes` already holds `override: <login> over unverified:` for the same login. `own_issue_or_die` uses it. It lifts only the unverified refusal and writes nothing. |
| Q12 (F2) `issue/**` | Dropped from `doctor`'s `ruleset-branches`. This repository's own `issue-branches.json` and `tools/rulesets.sh check` keep it. |
| Q13 (F3) serve login over SSH | The request path (`start`, `status`, `holds`) reads `serve.conf`'s `owner=`, which `install` writes from `gh api user`. `install` and `check` read `gh`, and `check` fails when the two differ. A verb of `codeo-pool.sh` that runs inside the forced command does the same; one that runs in the engineer's terminal keeps `gh`. |
| Q14 | Fix F4, F5, F7, F8, F9, F10 and the doc notes. F6 goes to the follow-up issue. |

Options rejected:
- An override flag on `release-all` and `wait` (Q11 B): it changes three skills.
- Checking ownership only when something is held (Q11 C): a held lease stays stuck.
- `gh` with a fallback (Q13 B): two identities to explain.
- Unlocking the keychain (Q13 C): a forced command cannot do it.

```mermaid
flowchart TD
    A[lease release-all / wait] --> B{lock names the issue?}
    B -- no --> X[refuse: not yours to change]
    B -- yes --> C["lock.sh verify --no-live --recorded-override"]
    C --> D{login verified?}
    D -- yes --> E{owner checks pass?}
    D -- "no (hosted)" --> F{"init.md Notes: override by the same login over unverified?"}
    F -- no --> X
    F -- yes --> E
    E -- no --> X
    E -- yes --> G[go on]
```

## Global Constraints

- Every guard fails closed. `--recorded-override` never lifts an owner, lock-user or version refusal, and an unreadable `init.md` refuses.
- The container templates run on macOS bash 3.2. Edit `templates/containers/**` only. Each task that changes a template ends with `bash scripts/containers.sh --stamp`, `bash tools/man-embed.sh` and `bash scripts/containers.sh --force`. `bash scripts/containers.sh --check` must then exit 0, because the tests run the rendered copies (round-1 ruling).
- Shared helper bodies stay byte-identical wherever `tests/owner.test.sh`'s `helper_parity` pins them. A new request-path helper is added alongside `owner_raw`, not in place of it.
- Pages describe the system: present tense, no issue numbers, no "now". Only `changelog.d/194.md` names #194.
- No skill file changes: the skills keep calling `release-all` and `wait` as they do.
- Order: Tasks 1-5 change code, and Task 6 documents them. No shared environment is configured, so no task needs a lease.

## File Structure

| File | Change |
|---|---|
| `scripts/lock.sh`, `scripts/intake.sh`, `tests/lock-verify.test.sh`, `tests/intake-lease.test.sh` | Task 1: `--recorded-override`; `own_issue_or_die` uses it |
| `scripts/doctor.sh`, `tests/doctor.test.sh` | Task 2: drop `issue/**`. Task 3: CODEOWNERS coverage forms |
| `templates/containers/.devcontainer/codeo-serve.sh`, `codeo-pool.sh`, `tests/serve.test.sh`, `tests/codeo-pool.test.sh`, `tests/owner.test.sh`, rendered `.devcontainer/*`, `templates/containers.manifest` | Task 4: the request path uses the recorded login |
| `scripts/cleanup.sh`, `tests/cleanup.test.sh`, `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo`, `tests/codeo-command.test.sh`, rendered copies | Task 5: F4, F7, the tracker hint |
| `docs/handoff.md`, `docs/troubleshooting.md`, `docs/skills.md`, `.devcontainer/README.md`, `changelog.d/194.md`, `docs/plans/2026-12-05-verify-multi-engineer-safety-194.md` | Task 6: docs (F2 lines, F8, the doc notes, Q11 and Q13 behaviour). The round-1 plan row (F9) is corrected by this plan round, not by a task. |
| `lib/identity.sh` | Changed in round 1 (a header comment). Listed for the footprint only (F10). |

### Task 1: A hosted session's recorded override carries to `lease release-all` and `lease wait` (F1, Q11)

**Files:** `scripts/lock.sh`, `scripts/intake.sh`, `tests/lock-verify.test.sh`, `tests/intake-lease.test.sh`

- [ ] **Step 1: Failing tests.** In `tests/lock-verify.test.sh`:
  - `recorded_override_carries_for_same_login`: an unverified login `alice`, whose `init.md` `## Notes` holds `- 2026-12-05 — override: alice over unverified: "x"`. `verify --no-live --recorded-override` exits 0, prints `lock: verified #<N> as alice (by recorded override)` and leaves `init.md` byte-identical.
  - `recorded_override_of_another_login_does_not_carry`: the line names `bob`; exit 1 with the unverified refusal.
  - `recorded_override_does_not_lift_owner_refusal`: a lock user `bob` with caller `alice` and the line for `alice`; exit 1 with the lock-user refusal.
  - `recorded_override_without_notes_refuses`: no such line; exit 1.
  - `recorded_override_on_unreadable_init_refuses`: exit 1.

  In `tests/intake-lease.test.sh`:
  - `hosted_release_all_after_override_passes`: stubbed hosted identity, with the line present; `lease release-all` exits 0.
  - `hosted_release_all_without_override_refuses`: exit 1 with `is not yours to change`.
  - The same pair for `lease wait`.

  Expected failure today: `unknown option --recorded-override`.
- [ ] **Step 2: Implement.**
  - `verify` accepts `--recorded-override`. When the only refusal is the unverified one (`refused_owner=unverified`), it reads the issue's local `init.md` (`local_init`). It passes when a line under `## Notes` matches `^- [0-9-]+ — override: <login> over unverified: "`, comparing logins with `same_login`. The version-skew check still runs. Nothing is written.
  - `own_issue_or_die` runs `lock.sh verify --no-live --recorded-override`.
  - Document the flag in `lock.sh`'s usage and header.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh lock-verify` and `bash tests/run.sh intake-lease` pass, then `bash tests/run.sh` exits 0.

### Task 2: `doctor` stops requiring `issue/**` (F2, Q12)

**Files:** `scripts/doctor.sh`, `tests/doctor.test.sh`

- [ ] **Step 1: Failing test.** `ruleset_branches_wants_only_cut_prefixes`: a ruleset covering `chore/**`, `feat/**`, `fix/**` and `docs/**` and nothing else gives `ok ruleset-branches`. Expected failure today: `fail ruleset-branches: … issue/**`.
- [ ] **Step 2: Implement.** Remove `"issue"` from `want_types` (`scripts/doctor.sh` around line 469). Restore the fixtures that round 1 widened for `issue/**` only where a fixture now needs to show the narrower rule.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh doctor` passes, then `bash tests/run.sh` exits 0.

### Task 3: `doctor` accepts CODEOWNERS lines that already cover the paths (F5)

**Files:** `scripts/doctor.sh`, `tests/doctor.test.sh`

- [ ] **Step 1: Failing tests.** `ruleset_review_accepts_covering_codeowners`: each of `* @team`, `/** @team`, `.github/ @a` plus `.codeo/ @a`, and `/.github/** @a` plus `/.codeo/** @a` gives `ok ruleset-review`. A file with only `/docs/ @a` still fails naming both paths. Expected failure today: `CODEOWNERS lacks an entry for /.github/`.
- [ ] **Step 2: Implement.** A path is covered by a line whose first field is:
  - `*`, `/*`, `**` or `/**`; or
  - for `/.github/`: `.github/`, `/.github/`, `.github/**` or `/.github/**`; or
  - for `/.codeo/config.json`: one of those forms for `.codeo/`, or `.codeo/config.json` with or without the leading `/`.

  The line must be followed by at least one owner (`@…` or an email). Comments and blank lines are ignored. The last-match-wins precedence is not modelled.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh doctor` passes, then `bash tests/run.sh` exits 0.

### Task 4: `codeo serve` answers a request with the login `install` recorded (F3, Q13)

**Files:** `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.devcontainer/codeo-pool.sh`, `tests/serve.test.sh`, `tests/codeo-pool.test.sh`, `tests/owner.test.sh`, rendered copies, `templates/containers.manifest`

- [ ] **Step 1: Failing tests.** In `tests/serve.test.sh`:
  - `request_uses_recorded_login`: `serve.conf` has `owner=alice`, `gh` is stubbed to fail, and a `request start <N>`/`status`/`holds` names the container `codeo-alice-<N>`.
  - `request_without_recorded_login_refuses`: no `owner=` line gives exit 1 with `serve: no login recorded: run codeo serve install`, and nothing is touched.
  - `check_fails_when_login_changed`: `owner=alice` with `gh` answering `bob` gives `check` naming both and exiting non-zero.
  - `install_still_needs_gh`: `install` with `gh` signed out refuses.

  In `tests/codeo-pool.test.sh`, give the same cases to any pool verb that runs inside the forced command. Expected failure today: the request reads `gh` and refuses.
- [ ] **Step 2: Implement.**
  - Add a helper `request_login` that reads `serve.conf`'s `owner=` with the existing line loop (`conf_value`, never sourced), validates it as `owner_raw` does, and dies when it is empty. Use it on the request path.
  - `owner_raw` (from `gh`) stays the helper for `install`, `check` and the terminal verbs.
  - `check` compares the two.
  - Keep `helper_parity` passing: add `request_login` to its list when both scripts carry it.
  - Render as Global Constraints says.
- [ ] **Step 3: Proof of done.** `bash scripts/containers.sh --check` exits 0, `bash tests/run.sh serve`, `codeo-pool` and `owner` pass, then `bash tests/run.sh` exits 0.

### Task 5: Small code fixes: bash 4.3 in `cleanup`, the container header, the tracker hint (F4, F7, doc note)

**Files:** `scripts/cleanup.sh`, `tests/cleanup.test.sh`, `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo`, `tests/codeo-command.test.sh`, rendered copies, `templates/containers.manifest`

- [ ] **Step 1: Failing tests.**
  - `tests/cleanup.test.sh` `no_other_login_on_bash_43_safe_loop`: assert that the loop over `others` uses the `${others[@]+"${others[@]}"}` form, the way the repository's other 4.3 guards are tested. If those guards are not tested, assert that a run with no other login's branch exits 0 under `set -u`.
  - `tests/codeo-command.test.sh` `override_with_old_tracker_names_update`: the tracker stub has no `override` verb (exits 2 with `unknown command`), and `codeo rm 12 --override "x"` exits 1 with a line naming `codeo update`.
- [ ] **Step 2: Implement.**
  - Guard the loop.
  - In `codeo`, when the tracker exits 2, say that `codeo-track.sh` has no `override` verb and to run `codeo update`. Every other non-zero exit keeps today's message. Nothing is touched in either case.
  - Change the header of `codeo-container.sh` to say it needs Docker and a signed-in `gh` on the host.
  - Render.
- [ ] **Step 3: Proof of done.** `bash scripts/containers.sh --check` exits 0, `bash tests/run.sh cleanup` and `codeo-command` pass, then `bash tests/run.sh` exits 0.

### Task 6: Documentation (F2 lines, F8, the doc notes, Q11 and Q13)

**Files:** `docs/handoff.md`, `docs/troubleshooting.md`, `docs/skills.md`, `.devcontainer/README.md`, `changelog.d/194.md`

- [ ] **Step 1: Failing check.** `bash tests/run.sh readme`, `links` and `changelog` pass today and must still pass. `grep -n 'issue/\*\*' docs/troubleshooting.md docs/skills.md` prints lines today and must print none afterwards.
- [ ] **Step 2: Write.**
  - `docs/handoff.md`:
    - In the identity section, a hosted session's override, once recorded in `init.md` by `verify --override`, also lets `lease release-all` and `lease wait` pass for the same login. It lifts nothing else. Keep the flowchart in step.
    - In `Legacy fallbacks`, add three rows, each saying "may be removed after v1.1.0": a container labelled with the caller's OS user counts as theirs; `github.sh ref delete` accepts the two-segment `refs/codeo/live/<N>/<machine>` form; `cleanup` deletes one-segment `codeo-live/<N>/<machine>` names.
  - `docs/troubleshooting.md`:
    - In the `ruleset-branches` entry, drop `issue/**` from the prefixes and from the sample line.
    - In the hosted `release-all`/`wait` entry, the fix is `verify --override` at the step that asked for it.
    - Add `codeo home` to the no-login symptom.
    - Add a `codeo serve` entry for `no login recorded` and for the `check` mismatch: re-run `codeo serve install`.
    - In the `ruleset-review` entry, name the accepted CODEOWNERS forms.
  - `docs/skills.md`: drop `issue/**` from `ruleset-branches`, and name the accepted CODEOWNERS forms.
  - `.devcontainer/README.md`: the serve request path uses the login `install` recorded; `check` compares it with `gh`; re-run `install` after changing the host's login.
  - `changelog.d/194.md`:
    - Add `codeo home` to the no-login list.
    - Have the legacy-fallback clause name OS-user-labelled containers and the `gh auth login` that rebuilding one needs.
    - Make `Safe to bump mid-workflow` true for hosted sessions now that the override carries.
    - Add bullets for `--recorded-override`, the serve login and the CODEOWNERS forms, each ending `(#194)`.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh` exits 0, and the `grep` above prints nothing.

### Not tasks

- F9: this plan round corrects the round-1 plan's File Structure row ("identity is the OS user" becomes "identity is the GitHub login").
- F10: the footprint below lists `lib/identity.sh` and `docs/skills.md`.
- F6 joins the follow-up issues under `implement.md`'s Notes: `ruleset-claims` misses glob forms, `exclude`, and `pull_request`/`required_signatures` rules.
