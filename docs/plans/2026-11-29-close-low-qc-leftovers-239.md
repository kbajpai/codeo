# Close the low-priority QC leftovers (#239) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix, or record as accepted with a reason, every finding #239 consolidates from #185, #219 and #232, so that no README, doc, comment or test says something the code does not do.

**Architecture:** Mostly wording and test guards. Six small code changes, each behind a failing test written first: `scripts/cleanup.sh` (placeholder pattern), `scripts/inflight.sh` (the `waits:` line), `scripts/lock.sh` (the stale-ref message), `.devcontainer/scripts/session-title.sh` (`seq_file`), `scripts/meta.sh` (advice text) and `.sbx/codeo-sandbox.sh` (a no-git hint on macOS). Every correction to text that already shipped goes in one `changelog.d/239.md` fragment, never into a released section.

**Tech Stack:** bash 3.2-portable shell; one `tests/<name>.test.sh` per script; Markdown docs.

**Spec:** `.codeo/239/init.md` (Acceptance criteria) and the issue's Key Requirements; the decisions are dossier Q1-Q8. No reference doc: nothing here is a standing decision.

## Global Constraints

- **Fix or record.** Each finding is fixed, found already fixed, or dismissed with a reason. The pull request description carries the full ledger below (acceptance criteria of #185, #219, #232).
- **Released text never moves (Q1).** `CHANGELOG.md` is edited only by `tools/changelog.sh assemble` (`CONTRIBUTING.md:31`). Corrections to the v1.0.10, v1.0.11, v1.0.12 and v1.0.13 entries are bullets and header lines in `changelog.d/239.md` (Task 11). `Shared state:` names #195's owner read (the last `- <date> — resumed: by <login> after …` line, else the `| Owner |` row) and #204's close-phase read (`close.md`'s `— pull request opened` round with its `#<N> <url>` line). `Safe to bump mid-workflow:` does not begin with `yes` and states #195's caveats.
- **No new behaviour beyond the findings.** The #185 F13 and F16 items are optional and are dismissed or folded into the fragment (ledger).
- **Out of scope** stays out: #194's designed work, the #177/#179 findings, `readlink -f` in `codeo update`, #181's F1, #188, CI flakes, container naming (#199), #226, #220, new `/codeo:meta` facts.
- **Overlap with #240 (Q7, Q8).** Proceed and coordinate on the shared paragraphs (the second branch to merge rebases text edits). This plan edits nothing under `skills/**` and no `tests/*-skill.test.sh`, so it holds no `exclusive` resource: the two `skills/close/SKILL.md` wording edits (`:759`, `:815`, "the assignee" where rule close-16 means the recorded owner) are left to #240 and named in the pull request.
- **Byte parity.** `.sbx/codeo-sandbox.sh` equals `templates/containers/.sbx/codeo-sandbox.sh` after the codename substitution; edit both and run `bash scripts/containers.sh --check` (only `containers: ok` lines). `session-title.sh`, `meta.sh`, `cleanup.sh`, `inflight.sh` and `lock.sh` have no template copy.
- **Test idiom.** A `tests/pipefail-safe.test.sh` scan rejects any test statement ending a pipeline in `grep -q`, `--quiet` or `--silent`; use `[[ … ]]`, `grep -c` or here-strings. Case registration: `case_desc` blocks in `cleanup`, `inflight`, `intake`, `lock*`, `live*`, `doctor`; a function plus a `cases=( … )` line in `meta`, `host-launch`, `sandbox`, `devcontainer`, `codeo-command`, `session-start-hook` (flat `check` lines).
- **Documentation this change moves** is its own task for each page (Tasks 2, 4, 7, 8, 10). `readme.test.sh` pins: the `doctor-skips` sentences (every backticked skipped-check name in the one sentence containing "config is unusable", no `. ` inside it, in the "Setting a project up" section and the `config.` entry), Start-here step 6 on one line naming `/codeo:close`, `again`, `send-back` and `background watch`, the `assignee-add` and `when it has any` strings, and `brew install flock` on `docs/home-checkout.md`. Edits keep all of them.
- **Invariants:** none configured. **Shared environment:** none, so no task carries `Needs lease:`. **Proof of done:** the `shell` suite has no `filter`, so a task's proof is its own test file run directly (it prints `all cases passed`), and Task 12 runs `bash tests/run.sh`. Documentation-only tasks are proved by `bash tests/readme.test.sh` (and the page's own test where one is named). No task runs on the engineer's host.
- **Commits:** one per task, staged by name; the plan document itself stays unstaged until the engineer asks.

## Review Focus

- **`{1..3}` and `{a..c}` become refused** by the tightened placeholder pattern (Task 1): a test pins that.
- **`waits:` for an archive whose `close.md` is absent or unparseable** reads `/codeo:close`, not review (Task 3): the safe reading is "no PR proved".
- **A stale `refs/codeo/verify/feat` and a branch `feat/x`** (and the reverse) produce a message naming the ref, and a real unreachable origin still says "cannot reach origin" (Task 4).
- **`seq_file` from a linked worktree and from a repo whose git dir is `../../.git` relative** stays in the common dir (Task 5).
- **`open_on_macos_without_code_is_one_line` on a host with a real `/usr/bin/code`** now runs and passes (Task 10).

## File Structure

| File | Task |
|---|---|
| `scripts/cleanup.sh`, `tests/cleanup.test.sh` | 1 |
| `scripts/intake.sh` (comment only), `docs/dossier.md`, `docs/skills.md`, `tests/cleanup.test.sh`, `tests/intake.test.sh` | 2 |
| `scripts/inflight.sh`, `tests/inflight.test.sh` | 3 |
| `scripts/lock.sh`, `docs/handoff.md`, `tests/lock-verify.test.sh`, `tests/lock.test.sh`, `tests/live-signal.test.sh` | 4 |
| `.devcontainer/scripts/session-title.sh`, `tests/devcontainer.test.sh`, `.devcontainer/README.md` | 5 |
| `tests/fixtures/pipefail-safe/hits.awk`, `tests/pipefail-safe.test.sh`, `tests/readme.test.sh` (comments only) | 6 |
| `README.md`, `tests/doctor.test.sh` | 7 |
| `.devcontainer/README.md`, `docs/container-templates.md`, `.sbx/README.md`, `tests/codeo-command.test.sh` | 8 |
| `scripts/meta.sh`, `tests/meta.test.sh`, `tests/host-launch.test.sh` | 9 |
| `.sbx/codeo-sandbox.sh` and its template, `tests/sandbox.test.sh`, `docs/dev-environment-sbx-evaluation.md`, `docs/home-checkout.md`, `docs/release-checklist.md`, `.claude/hooks/session-start.sh`, `tests/session-start-hook.test.sh` | 10 |
| `changelog.d/239.md` (create the directory) | 11 |

## Tasks

### Task 1: `cleanup.sh` refuses `{issue-number}` and `{a.b}` (#206 G2, #206 record tests)

**Files:** Modify `scripts/cleanup.sh:157-168` and its header (`:46`); test `tests/cleanup.test.sh`.

**Interfaces:** Produces: the `unknown` pattern `\{[A-Za-z0-9_][A-Za-z0-9_.-]*\}`; the die message still ends with the bare token (`${BASH_REMATCH[0]}`).

- [ ] **Step 1: failing tests** in `tests/cleanup.test.sh`, `case_desc` style, modelled on the case at `:259`:
  - `a hyphenated or dotted placeholder is refused`: overlay `command: codeo rm {issue-number}` → `…keeps a placeholder the script does not expand: {issue-number}`, rc=1; the same for `{a.b}`.
  - `a comma list and a Go template are still accepted`: `{a,b}` and `x {{.Names}}` → rc=0 (the case at `:271` already holds `{{.Names}}`; add `{a,b}` beside it).
  - `a bash sequence is refused`: `rm codeo-{1..3}` → refused as `{1..3}`; this pins the trade-off.
  - `record refuses an empty argument and 0`: the loop at `:483` runs `record $args` unquoted, so `""` there is no argument. Add a direct `record ""` and `record 0`, each asserting rc=1, a `cleanup: not an issue number` line and no file under `removed/`.
- [ ] **Step 2: run** `bash tests/cleanup.test.sh`. Expected: the first and third new cases FAIL.
- [ ] **Step 3: implement** the new `unknown` pattern; update the header sentence at `:46` to say a token with a letter, digit or `_` first followed by letters, digits, `_`, `.` or `-` is a placeholder. Check `README.md:512` and `docs/extension-points.md:593` describe the allowed characters (edit them if they do).
- [ ] **Step 4: proof.** `bash tests/cleanup.test.sh` ends `all cases passed`.
- [ ] **Step 5: commit** `fix(cleanup): refuse hyphenated and dotted placeholders (#239)`.

### Task 2: the rebuilt-push reason and the removal-record delete (#206 G1, G6)

**Files:** Modify `scripts/intake.sh:117-118`, `docs/dossier.md:140-141` (and the `commit` bullet at `:125-137`), `docs/skills.md:264`; tests `tests/intake.test.sh`, `tests/cleanup.test.sh`.

- [ ] **Step 1: write the procedure down first, by running it.** In a scratch clone from `tests/cleanup.test.sh`'s fixtures: `rm .codeo/intake/cleanup/removed/<N>.md`, then `bash scripts/intake.sh commit cleanup "<msg>" --drop cleanup/removed/<N>.md`; confirm the file is gone from origin and that a clone still holding the file re-adds it at its next `commit cleanup`.
- [ ] **Step 2: failing test** `a removal record deleted on the branch stays deleted once every clone drops it` in `tests/cleanup.test.sh` (two clones; clone A deletes and drops, clone B deleted its copy first; origin has no record afterwards; `record <N>` in either clone then says the issue is not recorded and can record again). Run it; if it already passes the procedure is proved, and the test pins it.
- [ ] **Step 3: reword** both sentences to: a rejected push is rebuilt on origin's new tip and retried, which is safe because `commit` only adds and updates files and deletes only what `--drop` names, so a retry cannot delete a file another writer added. Add the same clause to the `docs/dossier.md` `commit` bullet. In `docs/skills.md:264` replace "deleting … from the intake branch and from every clone" with the two-step procedure from Step 1 and the instruction that every other engineer deletes their local copy first.
- [ ] **Step 4: proof.** `bash tests/cleanup.test.sh`, `bash tests/intake.test.sh`, `bash tests/readme.test.sh` each end `all cases passed`.
- [ ] **Step 5: commit** `docs(intake): the real reason a rebuilt push is safe, and how a removal record is deleted (#239)`.

### Task 3: `inflight.sh` names the archive-to-`pr create` window (#204)

**Files:** Modify `scripts/inflight.sh` (header `:17-18`, `waits_of` at `:238-258`); tests `tests/inflight.test.sh` (cases at `:156,170,181,347,624-632`).

**Interfaces:** Consumes: `done/<N>/close.md` read from the workflow's branch. Produces: `waits:` is `/codeo:close` while that file has no `### Round <n> — pull request opened` round carrying a `#<number> <url>` line, and `review — dossier archived` once it has. The `(PR open)` label and the `pr-open` `--tsv` token are unchanged (Q3).

- [ ] **Step 1: failing tests.** `waits_on_close_before_the_pr_is_recorded`: an archive whose `close.md` is the pending form (the fixture at `:156` already has one) → `  waits:     /codeo:close`. `waits_on_review_once_the_pr_is_recorded`: `raw_dossier … close` with a `— pull request opened` round and `#42 https://example.com/pull/42` → `  waits:     review — dossier archived`. `waits_on_close_when_close_md_is_missing`: no `close.md` → `/codeo:close`. Update the existing `waits_on_review` case (`:624`) so its fixture carries the PR record. Keep the phrases `the archive is not on the base branch yet` and `whose archive is not on the base branch yet` that `waits_comments_say_what_they_do` pins.
- [ ] **Step 2: run** `bash tests/inflight.test.sh`. Expected: the two `/codeo:close` cases FAIL.
- [ ] **Step 3: implement** the `close.md` read in `waits_of` with the awk `cleanup.sh:109-110` already uses; no network. Header: replace "a pull request is usually open, but this line does not look for one" with the window (close's archive push to `pr create`, in which `waits:` says `/codeo:close`) and that the `(PR open)` label means only that the archive is not on the base branch yet.
- [ ] **Step 4: proof.** `bash tests/inflight.test.sh` ends `all cases passed`.
- [ ] **Step 5: commit** `fix(inflight): a workflow between archive and pr create waits for /codeo:close (#239)`.

### Task 4: the lock's verify read (#195)

**Files:** Modify `scripts/lock.sh:104-119` (comment on `ls-remote`), `:106-108` (the fetch); `docs/handoff.md:107-132` (flowchart); tests `tests/lock-verify.test.sh:313-334`, `tests/lock.test.sh`, `tests/live-signal.test.sh`.

**Interfaces:** Produces: when the private-ref fetch fails with git's message on stderr, the refusal is `codeo: could not check who owns #<N>: could not update refs/codeo/verify/<branch>: <first line of git's stderr>`; an origin that is really unreachable still gives `…: cannot reach origin`. The prefix `codeo: could not check who owns` is unchanged.

- [ ] **Step 1: failing tests** in `tests/lock-verify.test.sh`:
  - `a stale ref that is a parent of the new one reports the conflict`: `git update-ref refs/codeo/verify/feat HEAD`, branch `feat/x` on origin, **no** `GIT_STUB_FAIL`; assert exit 1, `could not update refs/codeo/verify/feat/x`, and not `cannot reach origin`. A second case for the reverse (`…/feat/x` present, branch `feat`).
  - Tighten `:334`: `assert_contains "note" "branch not on origin: read the local dossier" "$out"` in place of `assert_contains "local" "local" "$out"`.
- [ ] **Step 2: failing tests** `take on a web checkout with an unverified login` in `tests/lock.test.sh` (`harness_clone`, `GH_STUB_USER=FAIL CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=carol`, `run_lock "$repo" "$marker" web sess_2`; assert the exact outcome the code at `lock.sh ~358-368` gives, read it first), and `live signal with web, a login variable and a failing /user` in `tests/live-signal.test.sh` (`unset` is at `:45`; set `CODEO_GITHUB_LOGIN=carol` and `GH_STUB_USER=FAIL`, assert the published signal's `user: carol`).
- [ ] **Step 3: run** each file. Expected: the two stale-ref cases FAIL; the others show whatever the current behaviour is, which the assertion then pins (if one fails against the code, that is a finding: report it, do not bend the assertion).
- [ ] **Step 4: implement** the fetch's stderr capture (`err=$(… 2>&1 >/dev/null)`, first line only). Add the comment at `:104`: `ls-remote` matches a pattern tail-wise, so a ref `refs/x/refs/heads/<branch>` could answer; the only effect is that the next fetch fails and the read refuses (fails closed, never a wrong pass).
- [ ] **Step 5: flowchart.** Add `G -- "no owner recorded" --> H` and `H -- "assignees unreadable" --> X3` to `docs/handoff.md`. Check `tests/skills-doc.test.sh` still passes.
- [ ] **Step 6: proof.** `bash tests/lock-verify.test.sh`, `bash tests/lock.test.sh`, `bash tests/live-signal.test.sh`, `bash tests/skills-doc.test.sh` each end `all cases passed`.
- [ ] **Step 7: commit** `fix(lock): a stale verify ref says so, and the #195 test gaps are covered (#239)`.

### Task 5: the session title's ledger path and prose (#181)

**Files:** Modify `.devcontainer/scripts/session-title.sh` (`seq_file` `:30-40`; header `:22-23`; comment `:74`), `.devcontainer/README.md:90`; tests `tests/devcontainer.test.sh` (the `cases=( … )` array from `:2908`).

**Interfaces:** `seq_file` prints the ledger's absolute path with no use of `--path-format` (git 2.31) and no join to the work-tree root: `p=$(git -C "$here" rev-parse --git-path codeo/session-seq)`, and a relative `p` is anchored on `$(cd "$here" && pwd)` (git prints it relative to `-C`).

- [ ] **Step 1: failing tests** in `tests/devcontainer.test.sh`, function plus array line, `st_setup`/`st_json` helpers:
  - `session_title_ledger_path_needs_no_path_format`: a stub `git` that rejects `--path-format` (exit 129) → the title still takes number `00` and the ledger is written under the repo's `.git/codeo/session-seq`.
  - `session_title_clear_with_an_inherited_numbered_title`: `st_json UserPromptSubmit $st_sid_b 'codeo [home] · 00-a21b9973'` (id differs, no `resume`) → `codeo [home] · 01-b3c4d5e6`; and with `SessionStart … clear`.
  - Re-run the existing wrap case and assert after a wrap the next fresh title follows the last number given out (`session_title_wraps_after_ff` at `:2650`).
- [ ] **Step 2: run** `bash tests/devcontainer.test.sh`. Expected: the stub-git case FAILS.
- [ ] **Step 3: implement** `seq_file`; header and `:74`: "follows the last number given out (after a wrap, not the highest)".
- [ ] **Step 4: prose.** `.devcontainer/README.md:90`: a session that has no number of its own, an inherited one from another session not counting, gets the old shape when the counter cannot be used, and one that already carries its own keeps it; define `<id8>` as the first eight characters of the session id.
- [ ] **Step 5: proof.** `bash tests/devcontainer.test.sh` and `bash tests/readme.test.sh` end `all cases passed`.
- [ ] **Step 6: commit** `fix(session-title): a git-2.31-free ledger path, and the title prose matches (#239)`.

### Task 6: `hits.awk` states what it cannot detect (#193 F3)

**Files:** Modify the header of `tests/fixtures/pipefail-safe/hits.awk:8-11`, the matching comments at `tests/pipefail-safe.test.sh:17-21` and `tests/readme.test.sh:470-473`.

- [ ] **Step 1: write one `Limits:` sentence**, identical in all three, saying: `|&`, `| command grep -q`, `| sudo grep -q` and `xargs`/`egrep`/`fgrep` consumers are missed; `grep -e -q x` is flagged although `-q` is the pattern; lines inside a multi-line quoted string or a heredoc body are read as code, so they can be flagged; an unmatched quote hides a later consumer.
- [ ] **Step 2: proof.** `bash tests/pipefail-safe.test.sh` and `bash tests/readme.test.sh` end `all cases passed`, and `grep -c 'sudo grep -q' tests/fixtures/pipefail-safe/hits.awk tests/pipefail-safe.test.sh tests/readme.test.sh` prints `1` three times.
- [ ] **Step 3: commit** `docs(tests): hits.awk states what it cannot detect (#239)`.

### Task 7: `README.md` read against the code (#193, #213, #224, #227)

**Files:** Modify `README.md` at `:27`, `:177`, `:298`, `:391`, `:506-512`, `:550-554`, `:572`; test `tests/doctor.test.sh` (registered in its final `for c in …` list).

- [ ] **Step 1: failing tests** in `tests/doctor.test.sh`: `doctor_without_a_base_branch_key_says_config_is_unusable` (`jq 'del(.baseBranch)'` → `fail ruleset: skipped: config is unusable`, not `baseBranch is not set`) and `doctor_with_a_todo_config_reports_schema_ok_and_no_priority_labels` (`TODO-set-me` repo name → `ok schema`, and no `priority-labels` line). Run `bash tests/doctor.test.sh`; both should PASS (they pin facts the README then states) — if either fails, the README sentence below follows the code, not this plan.
- [ ] **Step 2: the doctor sentences (F1, F2; `:177` and `:572`).** Say: the six checks `codename`, `gh-scopes`, `board`, `suites`, `containers` (with container scripts) and `ruleset` print `skipped: config is unusable`; `ruleset` prints `skipped: baseBranch is not set` only when `baseBranch` is still `TODO-set-me`, and a missing `baseBranch` key prints `config is unusable`; `priority-labels` prints nothing; `schema` can still say `ok`; `gh-auth`, `deps`, `overlays` and `superpowers` do not read the config. Keep all backticked names in the one "config is unusable" sentence with no `. ` inside it.
- [ ] **Step 3: step 6 (F4).** `README.md:27` on one line: "`/codeo:close`'s background watch" and "(not offered when the lock's `host` is `web`; run `/codeo:close` again instead)". Append a pin to `tests/readme.test.sh`'s `start-here` check for `web`.
- [ ] **Step 4: `jq` (F7; `:550-554`).** Name `codeo-root: no installed codeo@codeo … install it or set CODEO_ROOT` as what a host without `jq` meets first when `CODEO_ROOT` is unset, for `codeo go` and `codeo done`, after `is not a codeo home checkout` on a `<codename>-home` clone whose codename could not be read, and `jq is not installed` only later.
- [ ] **Step 5: the over-general sentences and placement (#213 F3).** `:391`: a stash or an abandon removes the recorded owner from the assignees (the caller only when no owner is recorded and `verify` passed without an override). `:510`: the `mismatch` example holds for plan, implement, qc and close; the home skills read `a home checkout`. `:508`: the refused git writes are the list in `docs/home-checkout.md:45-52`, and the `.codeo/` exemption is for Edit and Write and for `add`/`rm`/`mv`/`restore` on `.codeo` paths only. Move the edit-guard paragraph after the entry's Symptom/Cause/Fix bullets and move the `/codeo:cleanup` placeholder sentence out of the role-guard Fix bullet into the cleanup skill's entry.
- [ ] **Step 6: WSL (F2 of #227; `:298`).** The address caveat holds in NAT mode; under `networkingMode=mirrored` the address is the Windows machine's (not checked here); the memory caveat holds in both. Keep the string `WSL2` (pinned by `meta-skill.test.sh:64`).
- [ ] **Step 7: proof.** `bash tests/readme.test.sh`, `bash tests/doctor.test.sh` and `bash tests/meta-skill.test.sh` end `all cases passed`.
- [ ] **Step 8: commit** `docs(readme): the README says what the code prints (#239)`.

### Task 8: the container, sandbox and template pages read against the code (#224, #227, #176)

**Files:** Modify `.devcontainer/README.md` (`:112`, `:229`, `:330`, `:357`), `docs/container-templates.md:168`, `.sbx/README.md` (On macOS `:48-59`, `:149-153`, `:159`); test `tests/codeo-command.test.sh`.

- [ ] **Step 1: failing test** `t_open_container_refused` (`:527`) also asserts the text `is a container; open works on sandboxes only`; add `t_home_checkout_collision_stops_go_and_sandbox_done`: with `~/codeo/.git` present and `CODEO_HOME` unset, `go`, `shell 5`, `update` and a sandbox's `open`, `rm` and `done` each stop with `~/codeo is a git checkout` (read `home_dir` at `.devcontainer/codeo:76-87` and the callers listed there; assert only what the code does; register in `cases=( … )` at `:3014`). Run `bash tests/codeo-command.test.sh`.
- [ ] **Step 2: `.devcontainer/README.md:112`** lists `home`, `issue`, `shell`, `list`, `default`, `update`, `go` and the sandbox forms of `open`, `rm` and `done`, as `:330` does, in place of "every command". `:330` and `docs/container-templates.md:168`: a container's `open` always fails with "is a container; open works on sandboxes only".
- [ ] **Step 3: `.devcontainer/README.md:357` (#173).** Replace "It prints no stop-failure line, because the container is removed" with: `--force` prints no stop-failure line; the container is removed, and when `docker rm -f` fails that failure is the removal's own error.
- [ ] **Step 4: `.devcontainer/README.md:229` and `.sbx/README.md:159`** carry the same NAT-mode sentence as Task 7 step 6.
- [ ] **Step 5: `.sbx/README.md`.** Delete the last On-macOS bullet (`:59`'s repeat of the `code` bullet and its trial history). Say which On-macOS bullets hold on every host (`sbx secret set`, `sbx setup ssh`, the git identity, and the non-keychain part of `sbx login`) by moving them under a heading above `## On macOS`; the four strings and the exact `## On macOS` heading `tests/sandbox.test.sh` pins stay. Move the `codeo-host.sh` curl line (`:150`, and its other-project form at `:153`) under `## The host record`.
- [ ] **Step 6: proof.** `bash tests/codeo-command.test.sh`, `bash tests/readme.test.sh` and `bash tests/sandbox.test.sh` end `all cases passed`.
- [ ] **Step 7: commit** `docs(devcontainer): the container and sandbox pages match the code (#239)`.

### Task 9: `/codeo:meta` (#227)

**Files:** Modify `scripts/meta.sh` (`:31`, the footer at `:88-90`); tests `tests/meta.test.sh` (`:142-164`, `:122-126`), `tests/host-launch.test.sh` (`t_engine_line_names_sbx` `:324-357`).

- [ ] **Step 1: failing tests.** In `tests/meta.test.sh`: the four `has` lines for the no-record container advice become the new text, and `no_record_advice_says_where_devcontainer_start_runs` asserts the advice contains `from the clone's root`; `unreadable_record_says_so` under uid 0 prints `note: running as root, skipping unreadable_record_says_so` (the `tests/overlay.test.sh:123` idiom) and returns — the gap is recorded as accepted in the pull request. In `tests/host-launch.test.sh` add to `t_engine_line_names_sbx`: `sbx version v0.54.1 *` yields `engine=sbx v0.54.1`, and `sbx version *` yields `engine=sbx *`, run from a directory holding files so a glob would show.
- [ ] **Step 2: run** `bash tests/meta.test.sh` (new advice cases FAIL) and `bash tests/host-launch.test.sh`.
- [ ] **Step 3: implement.** `meta.sh:31`: "…run bash .devcontainer/scripts/devcontainer-start.sh from the clone's root in it." Factor the footer's shared suffix (`:88`, `:90`) into one variable; output unchanged.
- [ ] **Step 4: proof.** `bash tests/meta.test.sh`, `bash tests/host-launch.test.sh` and `bash tests/meta-skill.test.sh` end `all cases passed`.
- [ ] **Step 5: commit** `fix(meta): say where devcontainer-start.sh runs, and cover the remaining #227 gaps (#239)`.

### Task 10: the sandbox, the hook and the release docs (#173, #176, #170)

**Files:** Modify `.sbx/codeo-sandbox.sh` and `templates/containers/.sbx/codeo-sandbox.sh` (`cmd_issue` at `:378-396`), `tests/sandbox.test.sh` (`:200-206`, `:1144-1154`, `cases=( … )`), `docs/dev-environment-sbx-evaluation.md` (T14), `docs/home-checkout.md:22`, `docs/release-checklist.md:74-87`, `.claude/hooks/session-start.sh:2-5,16`, `tests/session-start-hook.test.sh`.

- [ ] **Step 1: failing tests.** `tests/sandbox.test.sh`: `a_failing_uname_is_not_macos` asserts `((sb_rc == 1))`; `open_on_macos_without_code_is_one_line` loses its early return and runs `sb_run` with a PATH that keeps only `$sb_dir/bin` and what `env` needs (give `sb_run` an optional PATH override); new `issue_on_macos_without_command_line_tools_says_so_before_the_clone` (`sb_macos`, stub `xcode-select` exiting 1, `sb_run issue 113 fix/x`; expect exit 1, one stderr line naming `xcode-select --install`, and no `git clone` in `sb_calls`). `tests/session-start-hook.test.sh`: `first_superpowers_disabled_second_enabled_skips` (`list "$cx" "$(entry superpowers@a user false)" "$sp"` → `check … no`).
- [ ] **Step 2: run** `bash tests/sandbox.test.sh` (the Command Line Tools case FAILS) and `bash tests/session-start-hook.test.sh`.
- [ ] **Step 3: implement** in both copies: before `ensure_host_clone`, only when the clone directory is missing and the host is macOS, `git_is_usable || die "git is not usable: run xcode-select --install (macOS Command Line Tools), then run this again"` (covers an absent git too). The missing-`sbx` `<N>` message is left as it is (dismissed, F13).
- [ ] **Step 4: hook comments.** `.claude/hooks/session-start.sh`: line 16 says `ready` (one variable, not "both counts"), and the header says the hook skips when **any** user-scope `superpowers@*` entry is enabled, while `install.sh`'s `installed_entry` judges the first match only, so with two entries the first disabled the hook skips and `install` enables the first.
- [ ] **Step 5: docs.** T14: add that a second `codeo issue 176 --sandbox --yes` recreated the sandbox and that the later `codeo rm 176 --sandbox` is inferred from the `removed` row, not pasted; leave F18's "Not shown" as it is. `docs/home-checkout.md:22`: "`install.sh` and the `codeo` command need bash 4.3 or later, and the `codeo` command also needs `flock` (`brew install flock`)". `docs/release-checklist.md` step 6 "do not move": drop `v1.0.10` (no longer in `tests/install.test.sh`); list the stubs by role — ordering tags (`v1.0.9`, `v1.0.8`, `v2.0.0-rc1`, and the highest tag of `t_latest_is_highest_release`), asked for and not found (`v9.9.9`), asked for as an old tag that also orders (`v1.0.5`), refused (`v1.0.9;x`, `v1.0`, `v1.0.9.1`, empty) — each unless equal to the release being cut, in which case it takes the next higher version; and `docs/updating.md`'s examples named in the move groups (already there).
- [ ] **Step 6: proof.** `bash tests/sandbox.test.sh`, `bash tests/session-start-hook.test.sh`, `bash tests/install.test.sh`, `bash tests/readme.test.sh` each end `all cases passed`; `bash scripts/containers.sh --check` prints only `containers: ok` lines.
- [ ] **Step 7: commit** `fix(sbx): say so before cloning without git on macOS, and close the #173 and #176 gaps (#239)`.

### Task 11: the changelog fragment

**Files:** Create `changelog.d/239.md`.

- [ ] **Step 1: write the fragment** (header lines before the first blank line, then bullets): `Config schema: 1 (unchanged)`; `Shared state:` names #195's owner read and #204's close-phase read as in Global Constraints; `Safe to bump mid-workflow:` begins `no — ` and states that a Bot or unresolved login is refused after the bump and an offline or unauthenticated container or web session gets no lock (#195). Bullets: #239's own fixes (placeholder pattern, the `waits:` line, the stale-ref message, `seq_file`, the macOS Command Line Tools hint, the meta advice) and corrections to shipped notes: #176's bullet (the git identity is read from `git config --global` only once `xcode-select -p` succeeds), #181's (the old shape applies only to a session with no number of its own; `<id8>` is the first eight characters of the session id), #193's (it also added `doctor-skips` and pins in `start-here`, `updating` and `home-checkout`), #224's (the error was listing `open` unqualified; a container's `open` always fails with "is a container; open works on sandboxes only").
- [ ] **Step 2: proof.** `bash tools/changelog.sh cat` prints the new bullets and exits 0, and `bash tests/changelog.test.sh` ends `all cases passed`.
- [ ] **Step 3: commit** `docs(changelog): the #239 fragment (#239)`.

### Task 12: the whole suite

- [ ] **Step 1:** `bash tests/run.sh`. Expected: ends `all cases passed`.
- [ ] **Step 2:** `bash scripts/containers.sh --check` prints only `containers: ok` lines.
- [ ] **Step 3:** write the pull request description's ledger (below) from the commits.

## The findings ledger (for the pull request)

| Finding | Disposition | Where |
|---|---|---|
| #173 hook vs `installed_entry`, "both counts" | comment fixed, behaviour pinned | Task 10 |
| #173 `docker rm -f` stop-failure sentence | fixed | Task 8 |
| #173 release-checklist step 6 | fixed | Task 10 |
| #173 `docs/updating.md` named in step 6, F4 stop-failure line for a refusal | already fixed | — |
| #173 R2-F5 hosted "new session" | dismissed: unverifiable here; `CONTRIBUTING.md:15` already hedges | — |
| #176 F9, F10, F11, F12 | fixed | Tasks 8, 10 |
| #176 F14, F15, F17 | fixed | Task 10 |
| #176 F16 | fixed in the fragment | Task 11 |
| #176 F13 literal `<N>` | dismissed: a placeholder like the usage lines | — |
| #176 F18 | dismissed: needs the engineer's Mac; T14 says "Not shown" | — |
| #170 `flock` | fixed | Task 10 |
| #204 `inflight.sh` window | fixed | Task 3 |
| #206 G1, G2, G6, `record` tests | fixed | Tasks 1, 2 |
| #206 failed `restore` | already fixed: `record` no longer restores | — |
| #195 stale verify ref | fixed | Task 4 |
| #195 tests, flowchart, `ls-remote` tail | fixed or judged (comment) | Task 4 |
| #195 `assignee-add` read by a later step | judged: `verify` reads the assignees, the stronger check; the gap is recorded under `## Notes` | — |
| #195 `close` says "the assignee" | left to #240 (lock on `skill:close`) | — |
| #181 F2, F3, F4, tests, `<id8>` | fixed; state-path-is-a-directory test already exists | Task 5 |
| #213 `TODO-set-me` sentences | already fixed (#193) | — |
| #213 `Shared state:`, `Safe to bump`, over-general sentences | fixed | Tasks 7, 11 |
| #193 F1, F2, F4 | fixed | Task 7 |
| #193 F3 | documented as a limit | Task 6 |
| #193 F5 | fixed in the fragment | Task 11 |
| #224 F6, F7, F8, F9 | fixed | Tasks 7, 8, 11 |
| #227 F2 | reworded (NAT mode) | Tasks 7, 8 |
| #227 F3, F4, F5, footer suffix | fixed or accepted (uid 0) | Task 9 |
| #227 `hostname -I` and macOS tunnel caveat | accepted (docs say Linux with `ip`) | — |
| #227 `.sbx/README.md` curl line | fixed | Task 8 |
| #227 `meta-skill.test.sh:109` | noted, nothing to change | — |

```mermaid
flowchart TD
    A[inflight waits_of] --> B{close.md has a pull request opened round with #N url?}
    B -- yes --> C["waits: review — dossier archived"]
    B -- "no, or no close.md" --> D["waits: /codeo:close"]
```

## Self-review

- **Coverage:** every acceptance criterion maps to a task above or a ledger row; the two `close` wording edits and F13, F18, R2-F5 are named as left or dismissed, not dropped.
- **Consistency:** the placeholder pattern, the `waits:` forms, the stale-ref message and the `seq_file` form are defined once and referenced by name.
- **Proportion:** twelve tasks for about forty small findings; most tasks are wording with a proof test file.
