# Fix `/codeo:doctor` bugs and improve its speed and clarity — Implementation Plan (#417)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `scripts/doctor.sh` verifies `superpowers` under `$CLAUDE_CONFIG_DIR`, fails on a malformed `review.agy.*` setting, resolves a suite command written with `KEY=VAL` prefixes, answers `--help`, checks git identity and the host service, marks rows that proved nothing with ⚠️ instead of ✅, and reads its network sources in parallel; `/codeo:doctor` runs on `haiku` without reading `docs/handoff.md`.

**Architecture:** One script, `scripts/doctor.sh`, keeps its sequential check order and its one-line-per-check output. Two things change underneath. `report` gains a third status, `unverified`, printed as `ok` in plain text (so `ok <check>:` parsers and the exit status are untouched) and as ⚠️ in the `--markdown` table. A fetch phase starts every independent network read in the background into a scratch directory; the checks then read the results in today's order, so output and ordering do not change, only the waiting.

```mermaid
flowchart TD
    A["doctor.sh starts"] --> B["config probe (local)"]
    B --> F1["wave 1, in background:<br/>gh api -i user, labels, rules/branches, rulesets list,<br/>project view + field-list per project,<br/>review.sh status, wiki.sh status, ls-remote, tag sha, home-launch ping"]
    F1 --> C["checks run in today's order<br/>(fetch_get waits only for the read it needs)"]
    C --> W2["wave 2, started when its parent read arrives:<br/>one read per ruleset id, the CODEOWNERS paths"]
    W2 --> C
    C --> R["rows: ok | unverified | fail"]
    R -->|plain| P["ok / fail lines"]
    R -->|--markdown| M["✅ / ⚠️ / ❌ table"]
```

**Tech Stack:** Bash 4.3+, `jq`, the `shell` suite (`tests/doctor.test.sh` with its stubbed `gh`, `tests/closing-block.test.sh`, `tests/readme.test.sh`), ShellCheck 0.11.0 through `tools/shellcheck.sh`.

**Spec:** none — issue #417 is the specification and the reasoning is in this header and `.codeo/417/plan.md`. The standing pages that describe the behaviour afterwards are `docs/skills.md` (the `doctor` section) and `docs/troubleshooting.md` (*Checks from /codeo:doctor*).

**Decisions** (Q1-Q5 answered by the engineer, all option (a); the rest are the plan's calls, open at the gate).

| Choice | Decision | Rejected, and why |
|---|---|---|
| Marker (Q1) | `⚠️` for `unverified` rows only; informational rows with a real answer keep `✅` | ℹ️ as a fourth mark (a judgement per row for no gain); ⚠️ for informational rows (warnings nobody can act on) |
| Skill model (Q2) | `model: haiku`; the closing block's labels and rules written in the skill; `docs/handoff.md → Closing block` kept as a pointer, "do not read it" | `sonnet` (more per run for a relay job); `haiku` that still reads the 766-line file |
| Speed (Q3) | Parallel fetch phase, two waves, output order unchanged | `--offline` (the skill's run is the ordinary one, and about fifteen new row wordings) |
| Host service (Q4) | New conditional row `host-service`: answered ✅, silent or bound reached `unverified`, malformed or refused configuration ❌ | Failing on silence (a sleeping worker turns the table red); never failing (hides a broken `pool.conf`) |
| Bad `review.agy.*` (Q5) | The existing `agy` row fails with `review.sh settings`'s diagnostic; absent, signed-out or unanswering agy never fails | A new `agy-settings` row; failing `config` (`config.sh validate` does not judge agy, so every later row would read "config is unusable") |
| `superpowers` path | `${CODEO_PLUGINS_FILE:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json}`, the lookup `plugins.sh` and `codeo-root.sh` already use | Reading `claude plugin list` (slow, may prompt) |
| `git-identity` | Always-printed row after `deps`; fails naming whichever of `user.name` and `user.email` is empty | Warning only (every dossier commit needs both, so a missing one is a failure at the next step) |
| `KEY=VAL` prefix | Skip leading words matching `^[A-Za-z_][A-Za-z0-9_]*=`, resolve the next word | Running the command under `env` (executes it); a value holding a space is not supported and fails naming the stray word |
| Shellcheck criterion | Already met on this branch (#366 renamed the colliding variables); no rename task, the last task runs the gate | Re-renaming |

## Global Constraints

- No invariants document is configured for this project, so there is no invariants check; the constraints below are the project's own conventions.
- Plain-text output keeps `ok <check>: <detail>` / `fail <check>: <detail>`, one line per check, in today's order; exit status is non-zero only when a row is `fail`. An `unverified` row prints as `ok` and exits 0.
- `bash tools/shellcheck.sh` stays clean (ShellCheck 0.11.0, `.shellcheckrc`); no new array/scalar variable shares a name.
- Bash 4.3 is already the floor (`doctor.sh` fails `deps` below it), so associative arrays and `wait <pid>` are allowed; nothing new needs a tool the `deps` row does not name.
- Every network read stays bounded as today (`timeout`/`gtimeout` where it was; the new `home-launch.sh ping` call is bounded and, with neither on `PATH`, is not run).
- Tests make no network call; the stubbed `gh` is the only GitHub. The tests do not read the real `CLAUDE_CONFIG_DIR` or a real git identity (Task 1 and Task 6 make the harness hermetic).
- No new `CODEO_*` variable: the host-service row reuses `CODEO_SERVE_DIR`, documented by `home-launch.sh`.
- Skills under `skills/**` are the exclusive resource `skill:doctor` for this plan (`skills/doctor/SKILL.md`).
- **Documentation moved:** `docs/skills.md` (doctor section) and `docs/troubleshooting.md` (*Checks from /codeo:doctor*), Tasks 10 and 11. `docs/handoff.md` and the wiki do not change (no `wiki` module; the closing-block rules are unchanged).
- Proofs: each task is proved by its own test file run by `bash tests/<file>` (the way `tests/run.sh` runs it), expected output `all cases passed`; the suite has no `filter`, so Task 12 runs the whole `bash tests/run.sh`. Every task is checkable in this checkout; no task needs a host shell or a lease.

## Review Focus

Inputs the issue implies but no single task's happy path exercises, each pinned by a test in the task that owns it:

1. A background read that fails or prints nothing (gh missing, `rules` 403) must produce the same `fail` rows as the serial script did — Task 8.
2. `CLAUDE_CONFIG_DIR` set but the file unreadable or not JSON is `unverified`, never `fail` — Task 1.
3. A suite command that is only assignments (`CI=1`), or `KEY=VAL` repeated before the command — Task 3.
4. `host-service` with neither `timeout` nor `gtimeout` on `PATH` runs nothing and is `unverified` — Task 7.
5. Only one of `user.name` and `user.email` set: the row names only the missing one — Task 6.

## File Structure

- Modify `scripts/doctor.sh` — all behaviour changes (Tasks 1-8).
- Modify `tests/doctor.test.sh` — new cases added to the final `for c in …` list; harness additions (Tasks 1, 6, 8).
- Modify `skills/doctor/SKILL.md`, `tests/closing-block.test.sh` — Task 9.
- Modify `docs/skills.md`, `docs/troubleshooting.md`, `tests/readme.test.sh` — Tasks 10-11.
- Create `changelog.d/417.md` — Task 12.

Each case below is a function in `tests/doctor.test.sh` named in the final `for c in …` list; `fail "<msg>"` and `run`, `$out`, `$rc`, `$healthy`, `$pinned` are the file's existing helpers.

---

### Task 1: `superpowers` honours `CLAUDE_CONFIG_DIR`

**Files:** Modify `scripts/doctor.sh` (the `plugins_file=` line in the `superpowers` check), `tests/doctor.test.sh`.

**Interfaces:** Produces: harness line `unset CLAUDE_CONFIG_DIR` near the other `export`s at the top of `tests/doctor.test.sh`, so no case reads the real one.

- [ ] **Step 1: Write the failing tests** `doctor_superpowers_reads_claude_config_dir` and `doctor_superpowers_unreadable_file_under_claude_config_dir_cannot_verify`. The first writes `$work/cc/plugins/installed_plugins.json` as `{"plugins":{"superpowers@x":[]}}`, runs with `CLAUDE_CONFIG_DIR=$work/cc` (no `CODEO_PLUGINS_FILE`), and asserts `ok superpowers: installed`; then rewrites it as `{"plugins":{"other@x":[]}}` and asserts a line starting `fail superpowers: not installed`. The second points `CLAUDE_CONFIG_DIR` at a directory whose file holds `not json` and asserts `ok superpowers: cannot verify` and that `$rc` equals the baseline of a healthy run.
- [ ] **Step 2: Run** `bash tests/doctor.test.sh` — Expected: FAIL `…reads_claude_config_dir` (the line says `cannot verify`).
- [ ] **Step 3: Implement** in `scripts/doctor.sh`: `plugins_file=${CODEO_PLUGINS_FILE:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json}`; update the comment above it to name `CLAUDE_CONFIG_DIR`. Add `unset CLAUDE_CONFIG_DIR` to the harness.
- [ ] **Step 4: Proof** `bash tests/doctor.test.sh` — Expected: `all cases passed`.
- [ ] **Step 5: Commit** `git add scripts/doctor.sh tests/doctor.test.sh && git commit -m "fix: doctor reads installed plugins from CLAUDE_CONFIG_DIR (#417)"`.

### Task 2: `--help` and `-h`

**Files:** Modify `scripts/doctor.sh` (argument parsing at the top, comment header), `tests/doctor.test.sh`.

**Interfaces:** Produces: `help_text()` printing the usage on stdout (a `usage:` line for `doctor.sh [--markdown]`, one sentence per option, the exit statuses 0 all rows ok or unverified, 1 a check failed, 2 usage).

- [ ] **Step 1: Failing test** `doctor_help_prints_usage_and_exits_zero`: for each of `--help` and `-h`, run `bash "$script" "$a"` capturing stdout and stderr separately; assert exit 0, stdout contains `usage: doctor.sh [--markdown]`, stderr empty. Also `--markdown --help` exits 0 with the same stdout. Existing `doctor_rejects_an_unknown_argument` stays and must still pass (exit 2, usage on stderr).
- [ ] **Step 2: Run** `bash tests/doctor.test.sh` — Expected: FAIL (exit 2).
- [ ] **Step 3: Implement** the argument loop `for arg in "$@"`: `--markdown` sets `markdown=1`, `-h|--help` prints `help_text` and exits 0, anything else prints the existing usage line to stderr and exits 2.
- [ ] **Step 4: Proof** `bash tests/doctor.test.sh` — `all cases passed`.
- [ ] **Step 5: Commit** `fix: doctor.sh answers --help and -h (#417)`.

### Task 3: `suites` skips `KEY=VAL` prefixes

**Files:** Modify `scripts/doctor.sh` (the `suites` check), `tests/doctor.test.sh`.

**Interfaces:** Produces: `exec_word <command>` — prints the first word of a command after skipping leading words that match `^[A-Za-z_][A-Za-z0-9_]*=`; prints nothing when no word is left. Defined once, used for `build` and `test`.

- [ ] **Step 1: Failing tests** `doctor_suites_resolves_the_word_after_env_assignments`: config suites with `test` = `CI=1 jq --version` and `build` = `A=1 B=2 git status` → `ok suites: 1 suite(s), every build and test command resolves`; `test` = `CI=1 nosuchtool-x` → `fail suites: not installed or unset: s:nosuchtool-x`; `build` = `CI=1` (assignments only) → `fail suites: … s:(no command)`.
- [ ] **Step 2: Run** `bash tests/doctor.test.sh` — Expected: FAIL (`s:CI=1` is named).
- [ ] **Step 3: Implement** `exec_word` and use it in place of `${cmd%% *}`.
- [ ] **Step 4: Proof** `bash tests/doctor.test.sh` — `all cases passed`.
- [ ] **Step 5: Commit** `fix: doctor resolves the executable of a suite command with KEY=VAL prefixes (#417)`.

### Task 4: a malformed `review.agy.*` setting fails the `agy` row

**Files:** Modify `scripts/doctor.sh` (the `agy` block), `tests/doctor.test.sh`.

**Interfaces:** Consumes: `bash scripts/review.sh settings` — exit 2 and one `codeo: <diagnostic>` line on stderr for a bad value. Produces: row `fail agy: <diagnostic>` (the line without its `codeo: ` prefix).

- [ ] **Step 1: Rewrite the failing test.** Replace `doctor_agy_invalid_settings_never_fail_doctor` with `doctor_agy_invalid_settings_fail_naming_the_diagnostic`: with `review.agy` = `{command: $stub_agy, timeout: "90"}` assert `fail agy: review.agy.timeout must be a positive integer` and `$rc` = 1; with `{command: $stub_agy, timeout: 0, repoContext: "yes"}` assert a `fail agy:` line naming the first bad setting; with `review.agy` = `"x"` (not an object) assert `fail agy: cannot read review.agy settings from the config`; with a valid config and `AGY_STUB_MODE=ok` assert `ok agy: installed; …` still. `doctor_agy_never_fails_when_the_stub_er…` (signed-out and erroring agy) stays and must still pass.
- [ ] **Step 2: Run** `bash tests/doctor.test.sh` — Expected: FAIL (`ok agy:` for `"90"`).
- [ ] **Step 3: Implement** in the `agy` block, when `config_ok` is 1: run `review.sh settings` capturing stdout and stderr and its status; on non-zero status report `fail agy "<first stderr line without the codeo: prefix>"` and skip the rest of the block; otherwise carry on as today (the `command=` line is read from the captured stdout, not a second call).
- [ ] **Step 4: Proof** `bash tests/doctor.test.sh` — `all cases passed`.
- [ ] **Step 5: Commit** `fix: doctor fails the agy row for an invalid review.agy setting (#417)`.

### Task 5: unverified rows get ⚠️

**Files:** Modify `scripts/doctor.sh` (`report`, the markdown printer, the rows below), `tests/doctor.test.sh`.

**Interfaces:** Produces: `report <ok|unverified|fail> <check> <detail>`. `unverified` prints as `ok` in plain text, never sets `failed`, and is ⚠️ in the table (ok ✅, fail ❌). Rows reported `unverified`: `plugin-pin` (the three `cannot verify` forms), `plugin-allow` (`cannot verify plugin.sha`), `gh-scopes` (`cannot verify scopes for this token type`), `ruleset-bypass` (`cannot verify, bypass actors …`), `superpowers` (`cannot verify`), `agy` (`sign-in not verified`), `wiki` (`not verified`), `image` (`cannot verify, …`). Every other `ok` row, including `not pinned`, `not set`, `no board configured` and `not checked, plugin.repo …`, stays `ok`.

- [ ] **Step 1: Failing tests** `doctor_markdown_marks_an_unverified_row` (`CODEO_PLUGINS_FILE` absent: `| superpowers | ⚠️ | cannot verify |`; plain run prints `ok superpowers: cannot verify` and `$rc` equals the healthy baseline) and `doctor_markdown_keeps_an_informational_row_verified` (`| codename | ✅ | not set |`, `| plugin-pin | ✅ | not pinned |`). Update the two existing assertions that count `✅` rows (the `eq 20` and `eq 19` cases) to count the rows that are ✅ or ⚠️ so the total is unchanged.
- [ ] **Step 2: Run** `bash tests/doctor.test.sh` — Expected: FAIL (`✅` printed for `cannot verify`).
- [ ] **Step 3: Implement** `report` and the marker mapping, and change each listed call from `report ok` to `report unverified`.
- [ ] **Step 4: Proof** `bash tests/doctor.test.sh` — `all cases passed`.
- [ ] **Step 5: Commit** `feat: doctor marks rows that proved nothing with a warning sign in its table (#417)`.

### Task 6: `git-identity` row

**Files:** Modify `scripts/doctor.sh` (new check after `deps`), `tests/doctor.test.sh`.

**Interfaces:** Produces: always-printed row `git-identity`; `ok git-identity: <name> <<email>>` when both are set, otherwise `fail git-identity: user.name is not set; run: git config --global user.name "Your Name"` (and the same for `user.email`, both named when both are missing, joined by `; `). Values come from `git -C "$CODEO_PROJECT_ROOT" config user.name|user.email` (the current directory when there is no project root).

- [ ] **Step 1: Harness first.** Add `git config --global user.name tester; git config --global user.email tester@example.com` to `tests/doctor.test.sh` (it already sets `HOME=$work/home`), so every existing case has an identity. Update every case that counts lines (`eq 20` becomes `eq 21`, the `eq 21` case becomes `eq 22`), and rename `doctor_outside_a_repository_prints_twenty_lines_and_fails_cleanly` to `…_prints_twenty_one_lines_…`.
- [ ] **Step 2: Failing tests** `doctor_git_identity_ok_when_both_are_set` (`ok git-identity: tester <tester@example.com>`) and `doctor_git_identity_names_only_what_is_missing`: `git config --global --unset user.email` → `fail git-identity: user.email is not set; run: git config --global user.email "you@example.com"` and no mention of `user.name`; unset both → one line naming both; restore afterwards. Also a markdown case: `| git-identity | ❌ |`.
- [ ] **Step 3: Run** `bash tests/doctor.test.sh` — Expected: FAIL (no `git-identity` row; line counts).
- [ ] **Step 4: Implement** the check, placed straight after `deps`, independent of `config_ok`.
- [ ] **Step 5: Proof** `bash tests/doctor.test.sh` — `all cases passed`.
- [ ] **Step 6: Commit** `feat: doctor checks the git identity (#417)`.

### Task 7: `host-service` row

**Files:** Modify `scripts/doctor.sh` (new conditional check after `containers`, before `image`), `tests/doctor.test.sh`.

**Interfaces:** Consumes: `$CODEO_PROJECT_ROOT/.devcontainer/scripts/home-launch.sh ping` (exit 0 some host answered, printing `<name>: <serve line>` per host on stdout and `<name>: did not answer` on stderr for the others; exit 3 no service; exit 1 refused or a malformed `client.conf`/`pool.conf`). Produces: the row `host-service`, printed only inside a container (same test as `tools`) when `${CODEO_SERVE_DIR:-$HOME/.config/codeo-serve}` is a directory and the script exists. Status: exit 0 → `ok`, detail the stdout lines then the stderr lines joined by `; `; exit 3, or the bound reached (124, 137) → `unverified`, detail `no host answered; /codeo:init falls back to the manual start` (or `no answer within 40 s`); any other exit → `fail`, detail the first stderr line. The call runs under `timeout`/`gtimeout` 40 with `CODEO_POOL_TIMEOUT=10`; with neither on `PATH` nothing is run and the row is `unverified` with `not checked: no timeout or gtimeout on PATH`.

- [ ] **Step 1: Failing tests** with a stub `home-launch.sh` written into `$work/repo/.devcontainer/scripts/` and `CODEO_DOCKERENV` pointing at an existing file, `CODEO_SERVE_DIR` at a directory: `doctor_host_service_answered_is_ok` (stub prints `mac: serve: ready`, exit 0 → `ok host-service: mac: serve: ready`), `…_pool_names_hosts_that_did_not_answer` (stdout one host, stderr `b: did not answer` → ok, detail names both), `…_silent_is_unverified_not_a_failure` (exit 3 → `ok host-service: no host answered…`, markdown `⚠️`, `$rc` equal to baseline), `…_refused_fails` (exit 1, stderr `home-launch: bad pool.conf` → `fail host-service: home-launch: bad pool.conf`), `…_prints_nothing_outside_a_container_or_without_the_serve_directory`, `…_without_timeout_runs_nothing` (PATH without `timeout`/`gtimeout`, the stub logs its invocation: log empty, row `unverified`).
- [ ] **Step 2: Run** `bash tests/doctor.test.sh` — Expected: FAIL (no row).
- [ ] **Step 3: Implement** the check with `codeo_timeout_bin` for the bound, as the `agy` and `wiki` blocks do.
- [ ] **Step 4: Proof** `bash tests/doctor.test.sh` — `all cases passed`.
- [ ] **Step 5: Commit** `feat: doctor reports whether the host service answers from a home container (#417)`.

### Task 8: parallel fetch phase

**Files:** Modify `scripts/doctor.sh`, `tests/doctor.test.sh` (the stub `gh` gains `GH_DELAY`).

**Interfaces:** Produces, in `doctor.sh`: `fetch_dir` (`mktemp -d`, removed by an `EXIT` trap); `fetch_start [-q] <name> <command...>` — runs the command in the background with stdin from `/dev/null`, writing its output to `$fetch_dir/<name>.out` (stderr merged unless `-q`, which drops it, to match the calls that used `2>/dev/null`) and its status to `<name>.rc`, remembering the pid in `fetch_pid[<name>]`; `fetch_get <name>` — waits for that pid and sets `fetch_out` and `fetch_rc`. Each current inline call becomes a `fetch_start` in wave 1 followed by a `fetch_get` at the place the call was, with the same guard the check had: `user` (`gh api -i user`), `labels` (when `issue.priority` is true), `rules` (the effective rules, once the base branch is known), `rulesets` (the list), `view-<p>` and `fields-<p>` per board project, `agy-status`, `wiki-status`, `lsremote` (only when `origin/HEAD` is unset), `pinsha` (only when `plugin.sha` is set), `hostservice` (Task 7). Wave 2, started where its parent arrives: one `ruleset-<id>` per id of the list, and the CODEOWNERS paths (`.github/CODEOWNERS`, `CODEOWNERS`, `docs/CODEOWNERS`), all three started together and evaluated in the existing order.

- [ ] **Step 1: Failing tests.** In the stub `gh`, add `[[ -z ${GH_DELAY:-} ]] || sleep "$GH_DELAY"` after the first log line. `doctor_network_reads_run_in_parallel`: `GH_DELAY=1`, count `$GH_LOG` lines as `calls`, time the run (`SECONDS`); assert `2 * elapsed < calls * 1`. `doctor_output_is_the_same_with_parallel_reads`: run once with `GH_DELAY=0` and once with `GH_DELAY=1` (both plain and `--markdown`), assert the two outputs are byte-identical. `doctor_a_failed_background_read_gives_the_same_fail_rows`: with `GH_AUTH_FAIL=1`, `GH_RULESET_LIST_FAIL=1` and `GH_FIELDS_FAIL=1` in turn, assert the `fail gh-auth`, `fail ruleset-bypass: could not read rulesets` and `fail board: cannot read the fields` lines this file already pins elsewhere. `doctor_removes_its_scratch_directory`: run with `TMPDIR=$work/tmp` (created empty) and assert it is empty afterwards. Every existing case is the regression suite for unchanged output.
- [ ] **Step 2: Run** `bash tests/doctor.test.sh` — Expected: FAIL `doctor_network_reads_run_in_parallel`.
- [ ] **Step 3: Implement** the helpers and convert the reads. Each check keeps its parsing and its row text; only where the output comes from changes. A read whose guard is false is never started.
- [ ] **Step 4: Proof** `bash tests/doctor.test.sh` — `all cases passed`; and `bash tools/shellcheck.sh` — exit 0 with no output.
- [ ] **Step 5: Commit** `perf: doctor runs its independent network reads in parallel (#417)`.

### Task 9: `skills/doctor/SKILL.md` on `haiku`, without hardcoded counts

**Files:** Modify `skills/doctor/SKILL.md`, `tests/closing-block.test.sh`, `tests/doctor.test.sh`.

**Interfaces:** Produces: frontmatter `model: haiku` and a shorter `description` that names no row (it is loaded into every session's skill list); a body that runs `bash "${CLAUDE_PLUGIN_ROOT}/scripts/doctor.sh" --markdown`, says ✅ passes or is informational, ⚠️ could not be verified (read the detail), ❌ fails, reports the output verbatim, and carries the closing block itself: the three labels `**Done:**`, `**Next goal:**`, `**Steps:**` with the rules that apply here (Done one to three sentences; Next goal one sentence; Steps two to five, the first an exact command; all clear → `/codeo:issue` or `/codeo:init #<N>`; a non-zero exit → one step per failure the table named, ending with re-running `/codeo:doctor`). It still contains the text `docs/handoff.md → Closing block`, now with "it is written out below; do not read it". It names no count of checks and lists no conditional rows.

- [ ] **Step 1: Failing tests.** In `tests/closing-block.test.sh` change the loop `for name in doctor setup` to `setup` only, and add a block asserting `skills/doctor/SKILL.md` holds the three labels and does not contain `Read the template`. In `tests/doctor.test.sh` add `doctor_skill_is_cheap_and_names_no_row_counts`: `model: haiku` is the frontmatter model, and the file matches none of `twenty`, `six that print`, `always print`. `doctor_skill_runs_the_script_with_the_flag` stays.
- [ ] **Step 2: Run** `bash tests/closing-block.test.sh` — Expected: FAIL (labels missing from the skill).
- [ ] **Step 3: Rewrite** the skill as described, keeping the project-overlay sentence and the engine cue exactly.
- [ ] **Step 4: Proof** `bash tests/closing-block.test.sh` and `bash tests/skills.test.sh` and `bash tests/doctor.test.sh` — each prints `all cases passed` (or its own pass line) and exits 0.
- [ ] **Step 5: Commit** `fix: run /codeo:doctor on haiku with its closing block written out (#417)`.

### Task 10: `docs/skills.md` — the doctor section

**Files:** Modify `docs/skills.md` (section `## doctor`, the paragraph of checks at the line that starts "The script runs twenty checks", and the **Reads and writes** and **Hands-off** bullets).

**What it must say afterwards:** the always-printed checks are twenty-one (`git-identity` after `deps`) and the conditional ones seven (`host-service` added, with when it prints and what each outcome means); `--markdown` shows ✅ for a pass or an informational answer, ⚠️ for a row that could not be verified (the list of those rows) and ❌ for a failure, and both forms exit non-zero only for ❌; `agy` fails for an invalid `review.agy.*` setting (replace "informational and always `ok`" accordingly) while an absent or signed-out agy stays `ok`; `superpowers` reads `$CLAUDE_CONFIG_DIR/plugins/installed_plugins.json` (default `~/.claude`); `suites` ignores leading `KEY=VAL` words; `--help`/`-h`; the independent reads run in parallel, rows stay in order; the skill runs on `haiku` and does not read `docs/handoff.md`. No diagram change (the section has none).

- [ ] **Step 1: Failing check** `bash tests/meta-skill.test.sh` still passes before (it reads this section for `Check | Status | Detail` and `--markdown`); add to `tests/doctor.test.sh` `doctor_docs_describe_the_new_rows` asserting `docs/skills.md`'s doctor section (the text between `## doctor` and `## meta`) contains `git-identity`, `host-service`, `⚠️` and `CLAUDE_CONFIG_DIR`. Run `bash tests/doctor.test.sh` — Expected: FAIL.
- [ ] **Step 2: Edit** the section as above.
- [ ] **Step 3: Proof** `bash tests/doctor.test.sh` and `bash tests/meta-skill.test.sh` and `bash tests/skills-doc.test.sh` — each exits 0 with its pass line.
- [ ] **Step 4: Commit** `docs: describe doctor's new rows and the unverified mark (#417)`.

### Task 11: `docs/troubleshooting.md` — the doctor group

**Files:** Modify `docs/troubleshooting.md` (the intro line of *Checks from /codeo:doctor*, the `<summary>` count, the `superpowers.`, `agy.` and `suites.` entries, two new entries), `tests/readme.test.sh`.

**What it must say afterwards:** the intro explains ✅ ⚠️ ❌; the summary count is 28; **superpowers.** names `CLAUDE_CONFIG_DIR` and says `cannot verify` shows ⚠️; **agy.** says an invalid `review.agy.*` setting fails with the diagnostic and how to fix it (the key, the accepted values), the rest stays informational; **suites.** says a leading `KEY=VAL` is skipped and a value containing a space is not supported; new **git-identity.** (symptom `user.name is not set`, cause, the `git config --global` fix) and **host-service.** (what `ok`, ⚠️ `no host answered` and `fail` mean; fixes: start the host service, `codeo serve check` on the host, repair `pool.conf`) entries, placed in the order the script prints them. In `tests/readme.test.sh`, add `git-identity` and `host-service` to `doctor_checks`, and change "twenty-six" to "twenty-eight" in the header comment and the failure message.

- [ ] **Step 1: Failing test:** `bash tests/readme.test.sh` after adding the two names to `doctor_checks` — Expected: FAIL `the doctor group has no entry git-identity.`
- [ ] **Step 2: Edit** the page as above.
- [ ] **Step 3: Proof** `bash tests/readme.test.sh` — exits 0, prints its pass line; `grep -c '^\*\*' ` over the doctor group is not needed.
- [ ] **Step 4: Commit** `docs: troubleshooting entries for git-identity, host-service and the warning mark (#417)`.

### Task 12: changelog fragment and the whole gate

**Files:** Create `changelog.d/417.md`.

**Content:** the three header lines of the other fragments (`Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes`), a blank line, and one bullet: `/codeo:doctor` verifies `superpowers` under `CLAUDE_CONFIG_DIR`, fails on an invalid `review.agy.*` setting, resolves a suite command with `KEY=VAL` prefixes, accepts `--help`, checks the git identity and (in a home container) the host service, marks rows it could not verify with ⚠️, reads its network sources in parallel, and runs on `haiku` (#417).

- [ ] **Step 1: Write the file.**
- [ ] **Step 2: Proof — the whole suite and the gate:** `bash tests/run.sh` — Expected: exit 0 and its pass line; `bash tools/shellcheck.sh` — Expected: exit 0, no output; `shellcheck -S warning scripts/doctor.sh` — Expected: no output (the issue's own criterion); `bash scripts/doctor.sh --help` — Expected: usage on stdout, exit 0.
- [ ] **Step 3: Commit** `docs: changelog fragment for #417`.

---

## Self-review

- **Criteria:** 1 → Task 1; 2 → already true, gated in Task 12; 3 → Task 4; 4 → Task 2; 5 → Task 3; 6 → Tasks 6 and 7; 7 → Tasks 5 and 8 (informational rows keep exit 0 by construction in `report`); 8 → Tasks 9-12.
- **Names:** `report`'s status word is `unverified` everywhere; `fetch_start`/`fetch_get`/`fetch_dir`/`fetch_pid`/`fetch_out`/`fetch_rc` are defined once in Task 8; `exec_word` once in Task 3.
- **Order:** line-count edits happen in Task 6 (the only task that adds an always-printed row); `host-service` and `unverified` do not change the count.
- **Footprint:** see `.codeo/417/plan.md`.
