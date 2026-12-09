# Close the authorization and audit gaps (#290) — round 2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Correct the two rules the first plan got wrong (the CODEOWNERS check for `.github/`, and another engineer's legacy-named container), and close the five small mismatches QC round 1 found between code and its comments or pages.

**Architecture:** No new component. `codeowners_covers` keeps its last-match-wins walk and tests `/.github/` through three sample files, all of which must be owned. `resolve_name` (launcher and `codeo` command) reads the legacy container's owner label before choosing it, and leaves one labelled for another login alone. The rest are local edits.

**Tech Stack:** bash (3.2-safe in the launcher, serve, pool and sandbox scripts; 4.3 in `codeo`), the `shell` suite (`bash tests/run.sh <file>`), the container templates and their stamp.

**Spec:** `.codeo/290/qc.md`, Round 1, findings F1-F8; `docs/plans/2026-12-08-close-authorization-audit-gaps-290.md` is the first round's plan, and this plan replaces its Task 7 Interfaces rule and the `resolve_name` clause of its Task 23. Everything else in it stands as built.

## Decisions

| Finding | Decision | Rejected |
|---|---|---|
| F1 `/.github/` read as owned through one file | `/.github/` is owned only when all three sample files are: `.github/CODEOWNERS`, `.github/codeo-probe` (a direct child) and `.github/workflows/codeo-probe.yml` (a nested file) | one deeper file only (misses `.github/* @a` plus a `CODEOWNERS` line); going back to the literal-pattern list (loses precedence) |
| F2 a foreign legacy `codeo-N` blocks its issue for everyone else | `resolve_name` leaves a legacy-named container labelled for another login alone, as the base did; the caller's own container is made beside it. An unlabelled one is still chosen and refused; an unreadable label still stops | keeping the refusal (no way past it for `codeo home`, which has no `--override`); choosing it only with `--override` (the base never did, and the override then acts on a container the caller did not name) |
| F3 six paths outside the footprint | added to the footprint; no code | reverting them (each was needed) |
| F4 `took` comment | the comment says what the code does; the take does not fail closed | failing closed (the lease is already published, so a refusal would leave a held lease with a failed take) |
| F5 missing-`jq` notice in every project | the hook stays silent in a project with no `role.sh`, as the page says | changing the page (a notice in projects that have no guard is noise) |
| F6 `codeo list` wording | the man page and help say what is listed; no code | filtering on `codeo.repo` (a behaviour change no finding asks for) |
| F7 a kept volume gates `rm` | no volume gate when the volume is kept; a second override owner is recorded | — |
| F8 old-lease and own-volume wording | the messages name who holds or owns it | — |

## Global Constraints

- **bash 3.2** in `codeo-container.sh`, `codeo-serve.sh`, `codeo-pool.sh`, `codeo-sandbox.sh`: no associative arrays, no `${var,,}`, no `mapfile`, empty arrays expanded as `${a[@]+"${a[@]}"}`.
- **Templates.** Edit only `templates/containers/...`; then `bash tools/man-embed.sh` (only when `codeo.1` changed), `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`. `tests/owner.test.sh helper_parity` pins shared helper bodies byte-for-byte.
- **Proofs.** The `shell` suite has no single-test filter: each proof is `bash tests/run.sh <file>`, failing test first. New test functions are added to the file's `cases=(` list where it has one.
- **Known host failures.** `bash tests/run.sh` on this host fails five `sleep process(es) left behind` cases in `codeo-pool` and `home-launch`; they fail the same on `origin/main` and are not this change's.
- **Pages** are present tense: no issue numbers, none of "now", "no longer", "yet", "still" used as history.
- **Commits** end with a blank line and the `Co-Authored-By:` line the session gives.
- **No host tasks, no environment, no invariants document, no wiki module.** Pages that move: `docs/troubleshooting.md` (`ruleset-review`), `docs/handoff.md` (Legacy fallbacks), `changelog.d/290.md`, the `codeo` man page and help. `docs/home-checkout.md` already says what Task 4 makes true and does not move.

## Review Focus

1. A CODEOWNERS with CRLF line endings, or a trailing comment after the owners: each sample file is judged the same way as before (Task 1 keeps the existing stripping).
2. `/.github/ @a` followed by a later `*.yml` line with no owner: `/.github/` lacks an owner (the nested sample is a `.yml`). Test in Task 1.
3. A legacy `codeo-N` labelled `Bob` when the caller is `bob`: it is the caller's (case-insensitive) and is chosen. Test in Task 2.
4. `docker ps` failing while `codeo shell N` resolves the name: the command behaves as before the change (no label is read, nothing is treated as foreign). Test in Task 2.
5. `jq` missing and `CLAUDE_PROJECT_DIR` unset: the hook judges the directory it runs in. Test in Task 4.

## File Structure

| File | Change |
|---|---|
| `scripts/doctor.sh` | `codeowners_covers` |
| `templates/containers/.devcontainer/codeo-container.sh` | `resolve_name`, `check_volume` message |
| `templates/containers/.devcontainer/codeo` | `resolve_name`, `cmd_rm`, `rm_volume_gate`/`commit_override`, `list` help |
| `templates/containers/.devcontainer/codeo.1` | `codeo list` |
| `.devcontainer/codeo`, `.devcontainer/codeo.1`, `.devcontainer/codeo-container.sh`, `templates/containers.manifest` | refreshed by the stamp |
| `scripts/intake.sh` | header comment, `not_holder_line` |
| `hooks/home-guard.sh` | the missing-`jq` branch of `main` |
| `docs/troubleshooting.md`, `docs/handoff.md`, `changelog.d/290.md` | wording |
| `tests/doctor.test.sh`, `tests/owner.test.sh`, `tests/codeo-command.test.sh`, `tests/cmd-mode.test.sh`, `tests/home-guard.test.sh`, `tests/codeo-help.test.sh`, `tests/manpage.test.sh`, `tests/intake-lease.test.sh` | tests |

---

### Task 1: `/.github/` is owned only when the whole directory is (F1)

**Files:** Modify `scripts/doctor.sh` (`codeowners_covers` and its comment, about lines 189-216), `docs/troubleshooting.md` (the `ruleset-review` entry); Test `tests/doctor.test.sh`.

**Interfaces:** Produces: `codeowners_covers <path> <text>` (call sites unchanged). For `/.codeo/config.json` the one sample file is `.codeo/config.json`. For `/.github/` the sample files are `.github/CODEOWNERS`, `.github/codeo-probe` and `.github/workflows/codeo-probe.yml`. For each sample file the last non-comment line whose pattern matches it decides, and it must name an owner (a field containing `@`); the function succeeds only when every sample file is owned. Pattern-to-regex (`codeowners_pattern_regex`), CR stripping and `set -f` stay as they are.

- [ ] **Step 1: Write the failing test** `doctor_codeowners_github_needs_the_whole_directory`, in the style of `doctor_codeowners_last_match_wins`, and list it in `cases=(`. Each text below, with a line owning `/.codeo/config.json`, must give `ruleset-review` the result named:
  - `/.github/CODEOWNERS @a` → lacks `/.github/`
  - `CODEOWNERS @a` → lacks `/.github/`
  - `/.github/ @a` then `/.github/workflows/` (no owner) → lacks `/.github/`
  - `/.github/ @a` then `*.yml` (no owner) → lacks `/.github/`
  - `/.github/CODEOWNERS @a` then `/.github/workflows/ @b` → lacks `/.github/` (the direct child is unowned)
  - `/.github/ @a` → covered; `* @a` → covered; `.github/** @a` → covered; `/.github/ @a` then `/.github/workflows/ @b` → covered
- [ ] **Step 2: Change the existing test** `doctor_codeowners_matches_patterns_not_literals`: `.github/* @a` lacks `/.github/` (it owns direct children only); `/.git* @a` stays covered.
- [ ] **Step 3: Run** `bash tests/run.sh doctor`. Expected: FAIL on the new test and the changed assertion.
- [ ] **Step 4: Implement** as in Interfaces; rewrite the function's comment to name the three sample files and the "every sample file" rule.
- [ ] **Step 5: Edit `docs/troubleshooting.md`**, `ruleset-review`: replace "the last line whose pattern matches `.github/CODEOWNERS` (or `.codeo/config.json`) decides" with text saying that `/.github/` counts as owned only when three files are: `.github/CODEOWNERS`, a file directly in `.github/` and a file under `.github/workflows/`; that for each the last matching line decides; and that a line owning one file or one subdirectory of `.github/` does not own the directory. Keep the rest of the entry.
- [ ] **Step 6: Run** `bash tests/run.sh doctor` and `bash tests/run.sh links`. Expected: `all cases passed` for both.
- [ ] **Step 7: Commit** `fix: doctor counts .github/ as owned only when the whole directory is (#290)`.

### Task 2: A legacy-named container labelled for another login is left alone (F2)

**Files:** Modify `templates/containers/.devcontainer/codeo-container.sh` (`resolve_name` and its comment, about lines 327-342), `templates/containers/.devcontainer/codeo` (`resolve_name` and its comment, about lines 1121-1141), `docs/handoff.md` (Legacy fallbacks table), `changelog.d/290.md`; Test `tests/owner.test.sh`, `tests/codeo-command.test.sh`, `tests/cmd-mode.test.sh`.

**Interfaces:** Produces, in both scripts: `resolve_name <suffix>` chooses the login-named container when it exists. When it is missing and the legacy `@CODENAME@-<suffix>` exists, it reads that container's `codeo.owner` label:
- the read fails → the launcher dies `could not read the owner of <legacy>; nothing was touched`; `codeo` dies with its own prefix and the same words;
- the label is empty → the legacy container is chosen (`owner_gate` then refuses it, as built);
- the label is the caller's (`owner_is_mine`, case-insensitive) → chosen;
- the label is another login's → not chosen: the launcher's `resolved_name`/`resolved_state` stay the login-named container and `missing`; `codeo`'s `resolved_missing` is 1.

In `codeo`, when `docker ps` itself fails (`listed=0`), no label is read and the function returns as it does today. `owner_gate`, `host_kinds`, `local_has` and serve's `legacy_is_mine` do not change.

- [ ] **Step 1: Write the failing tests.** In `tests/owner.test.sh`: rename `labelled_legacy_of_another_owner_is_refused` to `labelled_legacy_of_another_owner_is_not_picked_up` (state `missing` for `codeo-alice-12`, `running` for `codeo-12` labelled `bob`; `alice issue 12 feat/x` exits 0, creates `codeo-alice-12`, and no call names `codeo-12` other than the state and label reads); add `another_owners_legacy_home_does_not_block_home` (the same for `home` and `codeo-home`), `legacy_labelled_for_the_caller_in_another_case_is_chosen` (label `Bob`, caller `bob`: `shell 12` execs into `codeo-12`); keep `failed_legacy_owner_read_is_refused`, `unlabeled_container_is_refused` and `container_made_before_owners_is_refused_with_the_inspect_hint` green; update `cases=(`. In `tests/codeo-command.test.sh`: `shell_ignores_another_owners_legacy_named_container` (only `codeo-12` labelled `bob` exists: `codeo shell 12` fails with the same message as for an issue with no container, and no `docker exec`), `rm_ignores_another_owners_legacy_named_container` (nothing removed), `resolve_reads_no_label_when_the_listing_fails`.
- [ ] **Step 2: Run** `bash tests/run.sh owner` and `bash tests/run.sh codeo-command`. Expected: FAIL on the new and renamed cases.
- [ ] **Step 3: Implement** as in Interfaces; update both comments. Update `tests/cmd-mode.test.sh`'s expected call lists for the added label read.
- [ ] **Step 4: Edit the pages.** `docs/handoff.md`, Legacy fallbacks: the row for a container named `codeo-<N>` covers only one with no owner label (read as: `codeo issue <N>` finds it before making the caller's own and refuses, saying it has no owner label; fix: `docker rm <name>` once nothing in it is needed); add that one labelled for another login is left alone and the caller's own container is made beside it. `changelog.d/290.md`: the sentence "A foreign or unlabelled container with the legacy name `codeo-N` blocks …" becomes one saying an unlabelled legacy-named container is refused and one labelled for another engineer is left alone. Grep `.devcontainer/README.md`, `docs/troubleshooting.md` and `codeo.1` for the foreign-legacy refusal and correct any sentence that states it.
- [ ] **Step 5: Stamp and run:** `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, then `bash tests/run.sh owner`, `codeo-command`, `cmd-mode`, `host-launch`, `serve`, `codeo-pool`, `links`. Expected: `all cases passed` for each, except the known `codeo-pool` host case.
- [ ] **Step 6: Commit** `fix: a legacy-named container labelled for another login is left alone (#290)`.

### Task 3: The lease messages and the `took` comment say who holds what (F4, F8)

**Files:** Modify `scripts/intake.sh` (header, about lines 69-70; `not_holder_line`, about lines 808-816), `templates/containers/.devcontainer/codeo-container.sh` (`check_volume`'s two `die` lines, about lines 576-579); Test `tests/intake-lease.test.sh`, `tests/owner.test.sh`.

**Interfaces:** Produces:
- header: `took` is printed after a re-read of origin finds the lease still the caller's; when origin cannot be re-read, a warning says so and `took` is printed from the last read.
- `not_holder_line`, lease with no `checkout:`: when `by` contains `@` (an email), today's line ("… the lease predates holder checkouts, so no login holds it; take it over with: intake.sh lease steal …"); when `by` is a login, `<resource> is held by <by> (#<M>) — only the holder releases it, or steals it once it is stale`.
- `check_volume`, the volume's owner is the caller and its repo label differs: `volume <name> belongs to <owner> (repo <v_repo>, branch <v_branch>); not reused: it is yours, for another repository, so docker volume rm <name> once nothing in it is needed`. Another owner's volume keeps the "ask <owner>" line; the caller's own for this repository keeps its line.

- [ ] **Step 1: Write the failing tests** `release_of_an_old_lease_held_by_a_login_names_the_holder` and (kept green) the email case, in `tests/intake-lease.test.sh`; `own_volume_of_another_repository_is_not_ask_yourself` in `tests/owner.test.sh` (in `cases=(`).
- [ ] **Step 2: Run** `bash tests/run.sh intake-lease` and `bash tests/run.sh owner`. Expected: FAIL on the two new cases.
- [ ] **Step 3: Implement**; then `bash scripts/containers.sh --stamp` and `--force`.
- [ ] **Step 4: Run** `bash tests/run.sh intake-lease`, `owner`, `script-help`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: an old lease and the caller's own volume are worded for who holds them (#290)`.

### Task 4: The home guard is silent without `jq` where there is no `role.sh` (F5)

**Files:** Modify `hooks/home-guard.sh` (`main`, about lines 255-260); Test `tests/home-guard.test.sh`.

**Interfaces:** Produces: with `jq` missing, the hook finds the project without it — `CLAUDE_PROJECT_DIR` when it is a directory, else the hook's working directory, taken to its git top level when it has one — and prints `codeo: home-guard: not checking — jq is missing, so no edit or git write is judged` only when that project has `.devcontainer/scripts/role.sh`; otherwise it prints nothing. Exit 0 either way.

- [ ] **Step 1: Write the failing tests** next to `home_guard_says_it_is_not_checking_without_jq`: `home_guard_is_silent_without_jq_in_a_project_with_no_role_sh` (no output), and `home_guard_without_jq_judges_the_working_directory` (`CLAUDE_PROJECT_DIR` unset, run from a project that has `role.sh`: the notice). The existing case keeps passing with `role.sh` present.
- [ ] **Step 2: Run** `bash tests/run.sh home-guard`. Expected: FAIL on the first new case.
- [ ] **Step 3: Implement** as in Interfaces.
- [ ] **Step 4: Run** `bash tests/run.sh home-guard`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: the home guard says nothing without jq in a project it does not guard (#290)`.

### Task 5: `codeo list` says what it lists (F6)

**Files:** Modify `templates/containers/.devcontainer/codeo.1` (line 63), `templates/containers/.devcontainer/codeo` (the summary help near line 457; the embedded man text is refreshed by `man-embed`); Test `tests/codeo-help.test.sh`, `tests/manpage.test.sh`.

**Interfaces:** Produces, in the man page and `codeo list --help`: the kind column is `container`, `sandbox` or `unowned`; `codeo list` lists the containers whose owner label is your GitHub login, each container named `codeo-<N>` that has no owner label as `unowned`, and your sandboxes; a container labelled for another login is not listed; the repository label is not read.

- [ ] **Step 1: Change the test** `list_says_whose_rows_it_shows` to require `unowned` and "owner label" in both `codeo list --help` and the man page, and to refuse "and this repository".
- [ ] **Step 2: Run** `bash tests/run.sh codeo-help`. Expected: FAIL.
- [ ] **Step 3: Edit** the man page and the summary help; run `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`.
- [ ] **Step 4: Run** `bash tests/run.sh codeo-help`, `manpage`, `script-help`, then `bash tools/man-embed.sh --check`. Expected: `all cases passed`, and the check exits 0.
- [ ] **Step 5: Commit** `docs: codeo list says it shows unowned containers and reads no repository label (#290)`.

### Task 6: `codeo rm` does not gate on a volume it keeps (F7)

**Files:** Modify `templates/containers/.devcontainer/codeo` (`cmd_rm`, about lines 1985-2030; `commit_override`, about lines 1180-1198); Test `tests/codeo-command.test.sh`.

**Interfaces:** Produces: when `/workspaces` of the container is not mounted from the volume of its name and `--force` is not given (`keep_volume=1`), `cmd_rm` does not run the volume gate, so a volume of that name with no label or another owner's label does not stop the removal of the caller's container; the volume is kept and the `kept volume` line is printed as before. Every path that removes the volume still passes the gate first. `commit_override <N>` records each distinct override owner once per run: a second owner found at the volume gate, after the container's owner was recorded, is recorded too.

- [ ] **Step 1: Write the failing tests** `rm_of_a_bind_mounted_container_ignores_an_unlabelled_volume_of_its_name` (container removed, volume not removed, exit 0), `rm_records_a_second_override_owner_found_at_the_volume` (container labelled `bob`, volume labelled `carol`, `--override "words"`: the tracker is called for both owners), and keep `rm` of a volume-mounted container with a foreign volume refused.
- [ ] **Step 2: Run** `bash tests/run.sh codeo-command`. Expected: FAIL on the two new cases.
- [ ] **Step 3: Implement**; `bash scripts/containers.sh --stamp` and `--force`.
- [ ] **Step 4: Run** `bash tests/run.sh codeo-command`, `cmd-mode`, `close-removal`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** `fix: codeo rm does not gate on a volume it keeps, and records every override owner (#290)`.

### Task 7: The whole suite and the stamp checks

**Files:** none new.

- [ ] **Step 1: Run** `bash tests/run.sh`. Expected: every file `all cases passed` except the five known `sleep process(es) left behind` cases in `codeo-pool` and `home-launch`.
- [ ] **Step 2: Run** `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check`. Expected: both exit 0.
- [ ] **Step 3: Run** `shellcheck` on the changed scripts as `tests/` does it (`bash tests/run.sh shellcheck` when that file exists). Expected: no new finding on a changed line.
- [ ] **Step 4:** Nothing to commit unless a step above needed a fix; a fix is committed as `fix: <what> (#290)`.
