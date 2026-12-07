# agy as an opt-in second reviewer — Implementation Plan (#312)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let the engineer ask, by saying so, for agy (the Antigravity CLI) as the reviewer, or as a second reviewer beside Claude, at four review points: `/codeo:qc`'s code review, and the drafts of `/codeo:plan`, `/codeo:issue` and `/codeo:triage`.

**Architecture:** One script, `scripts/review.sh`, owns every agy call. A skill hands it the review input as files; it refuses dossier files, copies the input into a scratch directory outside the repository (plus, when the project opts in, an export of the committed tree without `.codeo/`), tells the engineer which files and how many bytes are about to be sent, runs agy from that directory under a timeout, removes the directory on every exit, and returns findings JSON or one named failure. The skills decide who reviews from the engineer's words and what to do with the findings; they never build an agy command. Container provisioning works the way Claude's does: the image installs agy, the start script lists a sign-in TODO, and sign-in stays optional.

```mermaid
sequenceDiagram
    participant E as Engineer
    participant S as Skill (qc, plan, issue, triage)
    participant R as scripts/review.sh
    participant A as agy (scratch directory)
    E->>S: "/codeo:qc agy & claude"
    S->>R: run qc criteria.md diff.patch description.txt
    R->>R: refuse dossier files, build scratch input
    R-->>E: review: sending criteria.md 2314 bytes, diff.patch 18802 bytes
    R->>A: agy --print=… (cwd = scratch, nothing else visible)
    A-->>R: JSON
    R->>R: validate, remove scratch
    R-->>S: findings JSON, or "agy not run: <cause>"
    S->>E: findings (qc: classified at step 8) or the warning and the question
```

**Tech Stack:** bash and jq, git (`git archive`), coreutils `timeout`; the repository's own test harness (`tests/run.sh`) with a stub `agy`. No Python in committed code.

**Spec:** `docs/review-engine.md`, the standing reference this plan creates in Task 10.

## Options considered

| Option | Verdict |
|---|---|
| **A. One helper script every review point calls** | **Chosen.** The input guard, the scratch directory, the manifest and the failure causes exist once and are tested once. |
| B. Each skill writes its own agy command line | Rejected: the privacy guard would be copied into four skills and drift. |
| C. Wrap agy as a Claude subagent | Rejected: the subagent hook would have to allow a model that is not Claude's, a Claude layer would read agy's input first, and the point is an independent opinion. |
| D. Separate agy-run copies of the skills | Rejected in the issue: they drift, double the upkeep and drop the second opinion. Whole skills on agy are out of scope. |

## Global Constraints

- **Cue.** Only the engineer's words turn agy on (`agy`, `agy & claude`, `agy and claude`, `both`). No configuration key does. No cue, or `claude`, runs exactly what ran before.
- **What agy sees.** Only files handed to `review.sh run`, never a file under `.codeo/`, a file named like a dossier (`init.md issue.md plan.md implement.md qc.md close.md triage.md cleanup.md`), or one holding a dossier header line (`# Issue #<N> — <step>`). qc's diff is made with `':(exclude).codeo'`. With `review.agy.repoContext` on, agy also gets `git archive HEAD` without `.codeo/` (committed files only).
- **Where agy runs.** In a `mktemp -d` directory outside the repository, removed on success, failure, timeout and signal. agy is not read-only and codeo's hooks do not enforce under it, which is why it only ever reviews, from there.
- **The engineer is told before every call** which files and how many bytes go, and the total.
- **Failure is named, never hidden.** Exit codes of `review.sh run`: 0 findings, 2 usage, 10 not installed, 11 not signed in, 12 timed out, 13 agy error, 14 unusable output, 15 refused input. stderr carries `codeo: agy not run: <cause> — <detail>`. A missing sign-in (or any other cause) is a warning that asks, per Q1's answer: *sign in now and retry* (the engineer types `! agy`), or the choice the skill offers (below). Nothing falls back silently. `qc` with agy alone never offers to skip: a round whose only requested reviewer did not run has had no independent review and does not pass.
- **Tests never call a real `agy`.** Every case sets `review.agy.command` to the stub, and every case that depends on `PATH` builds it with `tests/fixtures/path-without.sh`, which hides `agy` from the host's real directories without writing system paths into the test.
- **Config.** `review.agy.{command,model,effort,timeout,repoContext}` join `lib/config-keys.tsv`, the key list in `lib/env.sh`'s header, `docs/configuration.md`'s table and `tests/readme.test.sh`'s `known_keys` together (Task 2). No `CODEO_*` variable is added.
- **Skill lint.** The precedence sentence stays the first body line of every `SKILL.md`. Scripts are called as `bash "${CLAUDE_PLUGIN_ROOT}/scripts/review.sh"`. New rules are `qc-17`–`qc-19`, `plan-12`, `issue-10`, `triage-11`, appended to their sections of `docs/skills-inventory.md`, and `bash tests/inventory.test.sh --update` refreshes `tests/fixtures/skills-inventory.rules.sha256`. `qc`'s step 7 names `implement.md` only as "never `implement.md`", and `models.reviewer` stays followed within three lines by `QC review:` (both pinned by `tests/qc-skill.test.sh`).
- **Shell.** New code passes `shellcheck`. No statement in a test ends in `| grep -q` (`tests/pipefail-safe.test.sh`).
- **Changelog:** `changelog.d/312.md`, never `CHANGELOG.md`.
- **Documentation moves** (Task 10, and Task 11 for doctor): updated pages are `docs/review-engine.md` (new), `README.md`, `docs/skills.md`, `docs/handoff.md`, `docs/dossier.md`, `docs/extension-points.md`, `docs/configuration.md` (Task 2), `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`, `docs/quickstart.md`, `docs/first-workflow.md`, `docs/skills-inventory.md` (Tasks 6-7), `CONTRIBUTING.md`. Reviewed and unchanged: `docs/installing.md`, `docs/updating.md`, `docs/uninstalling.md`, `docs/home-checkout.md`, `docs/release-checklist.md`, `docs/dev-environment-sbx-evaluation.md` (a dated evaluation), `docs/plans/**`, `.devcontainer/codeo.1` and the `codeo --help` text (they say nothing about review), `hooks/hooks.json` (its "QC reviewer" is the Claude subagent exception). No wiki module is configured. New text describes the system as it is: no "now", no issue number.
- **Order and leases.** No invariants document and no shared environment are configured: no task carries `Needs lease:` and every task runs in this checkout. No task is marked `Runs on:`. Tasks 10 and 11 touch pages and files #293 is also editing (`scripts/doctor.sh`, `tests/doctor.test.sh`, `tests/readme.test.sh`, `docs/configuration.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, `docs/skills.md`, `skills/doctor/SKILL.md`), so they come last and start from this branch rebased on `main` after #293 has merged. Task 9 restamps `templates/containers.manifest` from a fresh rebase after #289 and #293 have merged, never by merging the manifest by hand.
- **The image build cannot run here.** There is no container engine in this session, so Task 9 is proved by static tests and `scripts/containers.sh --check`; the first rebuild is where the `agy --version` line in the Dockerfile fails the build if the installer is wrong.
- **Out of scope:** agy running whole skills; a per-skill default engine in configuration; reconciling or ranking disagreements between reviewers; a Claude reviewer on `plan`, `issue` and `triage`; any change to `hooks/subagent-model.sh`.

## Review Focus

- A diff that touches `.codeo/` (every branch does): the qc diff leaves it out, and a copy of a dossier handed over under another name is still refused (Task 4).
- Two input files with the same basename, or a name with a space: refused with exit 2 rather than overwritten (Task 4).
- agy exits 0 with JSON of the wrong shape (`findings` a string, a finding missing `severity`): `unusable output`, never a crash and never an empty "no findings" (Task 5).
- The helper is killed (SIGTERM, Ctrl-C) while agy runs: the scratch directory is still removed (Task 4).
- `repoContext` on with uncommitted or untracked changes: agy sees `HEAD` only, and the manifest says how many files that is (Task 4).

---

### Task 1: Capture what agy really prints

The helper's failure causes hang on text this session has never seen: what a signed-out agy prints and exits with, and the flag names. This task records them as fixtures every later test replays.

**Files:**
- Create: `tests/fixtures/agy/capture.sh`, `tests/fixtures/agy/README.md`, `tests/fixtures/agy/{version.txt,help.txt,signed-out.txt,signed-out.code,bad-model.json,bad-model.code,ok-sample.json}`
- Create: `tests/agy-fixtures.test.sh`

**Interfaces:**
- Produces: the fixture files above; `README.md` states, per file, `real` or `synthetic`, and lists the flag names for model, effort, print timeout, JSON schema and sandbox as `help.txt` shows them, the signed-out phrase that `bad-model.json` lacks, whether a cheap sign-in probe exists (a subcommand or a file) and where agy keeps its credentials.

- [ ] **Step 1: Write the failing test** `tests/agy-fixtures.test.sh`: every file above exists and is non-empty; `ok-sample.json` and `bad-model.json` parse with `jq` and have `status`, `response`, `structured_output`; `bad-model.json`'s `status` is `ERROR`; `signed-out.code` is an integer; `README.md` has a line per file ending `real` or `synthetic`, and a `Signed-out phrase:` line and a `Sign-in probe:` line.
- [ ] **Step 2: Run it.** `bash tests/run.sh agy-fixtures`. Expected: FAIL, files missing.
- [ ] **Step 3: Install agy in this session** with the documented installer, `curl -fsSL https://antigravity.google/cli/install.sh | bash`, then `agy --version` must print a version. Task 9 puts this same line in the Dockerfile.
- [ ] **Step 4: Ask the engineer to sign in** with `! agy` and wait. This is the one step of the plan that needs them.
- [ ] **Step 5: Write `tests/fixtures/agy/capture.sh`** (not run by the suite) to record: `agy --version`; `agy --help`; a signed-out run (`HOME` set to a new empty directory, under `timeout 30`, `--output-format json --print='hi'`) with its exit code; a run with a nonexistent `--model`; a run that returns structured output for a one-field schema. Run it and fill `README.md`.
- [ ] **Step 6: If the engineer declines to sign in:** `ok-sample.json` and `bad-model.*` are written from the spike notes in `.codeo/312/issue.md` and marked `synthetic`; `signed-out.*` must still be `real` (it needs no sign-in).
- [ ] **Step 7: Run the test again.** Expected: `all cases passed`.
- [ ] **Step 8: Commit.** `git add tests/fixtures/agy tests/agy-fixtures.test.sh && git commit -m "test: record what agy prints, for the stub the review tests replay (Refs #312)"`

**Proof of done:** `bash tests/run.sh agy-fixtures` ends `all cases passed`.

### Task 2: The `review.agy.*` keys and `review.sh settings`

**Files:**
- Create: `scripts/review.sh` (executable), `tests/review.test.sh`, `tests/fixtures/path-without.sh`
- Modify: `lib/config-keys.tsv` (rows `review`, `review.agy`, `review.agy.command`, `.model`, `.effort`, `.timeout`, `.repoContext`), `lib/env.sh` (header line `review{agy{command,model,effort,timeout,repoContext}}` with what each does, beside `models{subagent,reviewer}`), `docs/configuration.md` (five rows in the "Models and checks" group), `tests/readme.test.sh` (`known_keys`), `tests/doctor.test.sh` (one case)

**Interfaces:**
- Produces: `review.sh settings` prints exactly five lines `command=<v>`, `model=<v>`, `effort=<v>`, `timeout=<v>`, `repoContext=<true|false>`; defaults `agy`, empty, empty, `600`, `false`. `timeout` that is not a positive integer, or `repoContext` that is not a boolean, exits 2 with `codeo: review.agy.timeout must be a positive integer` (and the `repoContext` form).
- Produces: `path_without <dest-dir> <name>...` in `tests/fixtures/path-without.sh`: fills `<dest-dir>` with symlinks to every executable in the directories of the caller's current `PATH` except the named ones, and prints `<dest-dir>`. It uses `${PATH//:/ }` at call time and writes no directory name of its own.
- Produces: `usage: review.sh settings | status | run <point> <file>...` on a usage error (exit 2).

- [ ] **Step 1: Write the failing tests** in `tests/review.test.sh` (layout of `tests/qc-verdict.test.sh`: `assert_eq`, a `case_desc`, final `all cases passed`), each in a scratch git repo with its own `.codeo/config.json`: `settings_defaults`; `settings_reads_the_keys`; `settings_rejects_a_zero_timeout`; `settings_rejects_a_string_repoContext`; `path_without_hides_a_stub_named_agy` (a stub `agy` in a scratch directory on `PATH`, `command -v agy` finds it, and after `PATH="$bin:$(path_without "$mirror" agy)"` with no stub in `$bin` it does not); `no_agy_on_the_test_path` (under the file's own `PATH`, `command -v agy` is empty). In `tests/doctor.test.sh` add `doctor_config_keys_accepts_review_agy` beside `doctor_config_keys_accepts_tools`: a config with all five keys gives an `ok config-keys` line.
- [ ] **Step 2: Run them.** `bash tests/run.sh review` and `bash tests/run.sh doctor`. Expected: FAIL (`scripts/review.sh` missing, then `config-keys` naming `review`).
- [ ] **Step 3: Implement `scripts/review.sh settings`** with the conventions of `scripts/config.sh` (`#!/usr/bin/env bash`, a header comment with usage and exit codes, `set -euo pipefail`, `source` of `lib/env.sh`, `codeo_die`-style one-line failures, `.. get` reads with `//` defaults). The file mentions `repoContext` by that spelling, which `tests/readme.test.sh` requires of every key's last segment.
- [ ] **Step 4: Register the keys** in the four places named under Files. In `docs/configuration.md` each row follows `| key | no | default | what it does |`.
- [ ] **Step 5: Run the tests** `bash tests/run.sh review`, `bash tests/run.sh readme`, `bash tests/run.sh doctor`, `bash tests/run.sh skills`. Expected: each ends `all cases passed`.
- [ ] **Step 6: Commit.** `git add scripts/review.sh tests/review.test.sh tests/fixtures/path-without.sh lib/config-keys.tsv lib/env.sh docs/configuration.md tests/readme.test.sh tests/doctor.test.sh && git commit -m "feat: review.agy settings and review.sh settings (Refs #312)"`

**Proof of done:** `bash tests/run.sh review` and `bash tests/run.sh readme` each end `all cases passed`; `shellcheck scripts/review.sh` exits 0.

### Task 3: `review.sh status`

**Files:**
- Modify: `scripts/review.sh`, `tests/review.test.sh`; Create: `tests/fixtures/agy/stub-agy.sh`

**Interfaces:**
- Produces: `review.sh status` prints `installed=<yes|no>`, `sign-in=<yes|no|unknown>`, `model=<name|default>`, `claude-model=<yes|no>`, always exits 0. `installed` is whether `review.agy.command` resolves (absolute path, or `command -v`). `sign-in` uses the probe `tests/fixtures/agy/README.md` names, and is `unknown` when it names none or agy is absent. `claude-model` is `yes` when the model matches `(^|[^a-z])(claude|opus|sonnet|haiku)` case-insensitively.
- Produces: `stub-agy.sh`, driven by `AGY_STUB_MODE` = `ok | not-signed-in | timeout | error | garbage | wrong-shape | record`, appends its `pwd -P`, its argv (one per line) and a `find . | sort` listing to `$AGY_STUB_LOG`, and replays the Task 1 fixtures for the non-`ok` modes.

- [ ] **Step 1: Write the failing tests:** `status_reports_not_installed` (command points at a missing path: `installed=no`, `sign-in=unknown`, exit 0); `status_installed_with_the_stub`; `status_flags_a_claude_model` (`claude-opus-5-5` gives `claude-model=yes`; `gemini-4-neon` and an empty model give `no`); `status_never_exits_non_zero` (a stub that exits 1 for everything).
- [ ] **Step 2: Run them.** `bash tests/run.sh review`. Expected: FAIL, `status` not a subcommand.
- [ ] **Step 3: Implement `status`** and `stub-agy.sh`.
- [ ] **Step 4: Run them again.** Expected: `all cases passed`.
- [ ] **Step 5: Commit.** `git add scripts/review.sh tests/review.test.sh tests/fixtures/agy/stub-agy.sh && git commit -m "feat: review.sh status (Refs #312)"`

**Proof of done:** `bash tests/run.sh review` ends `all cases passed`.

### Task 4: `review.sh run` — the guard, the scratch directory, the manifest

**Files:**
- Modify: `scripts/review.sh`, `tests/review.test.sh`

**Interfaces:**
- Produces: `review.sh run <point> <file>...` with `<point>` one of `qc plan issue triage` (anything else exits 2). Layout agy sees: the working directory is the scratch directory, holding `input/<basename>` for each file and, only with `repoContext`, `repo/`. stderr, before the first byte leaves: `review: sending to agy (<point>):`, one `review:   <name>  <bytes> bytes` line per input, `review:   repository copy: <n> files, <bytes> bytes` when on, `review:   total <bytes> bytes`. Exit 15 and `codeo: agy not run: refused input — <path>: <why>` for a refused file; exit 2 for duplicate basenames or no files. Until Task 5, a successful stub run prints the stub's `structured_output` and any failure exits 13.

- [ ] **Step 1: Write the failing tests** (stub in `record` mode, log in `$work/log`): `run_refuses_dossier_files` (for `.codeo/312/implement.md`, a file named `plan.md`, and `/tmp`-style copy `copy.txt` whose line is `# Issue #312 — implement`: exit 15, and the log is empty, so the stub was never called); `run_announces_files_and_bytes_before_calling_agy` (stderr and stub log written to one file; the manifest lines precede the stub's first line; each byte count equals `wc -c`); `run_agy_cwd_is_outside_the_repo_and_holds_only_input` (cwd is not under the repository; the listing is `./input/criteria.md` and `./input/diff.patch`); `run_scratch_removed_after_success_failure_and_sigterm` (the recorded cwd is gone after each; for SIGTERM, a stub that sleeps, the helper killed mid-run); `run_repo_context_exports_the_committed_tree_only` (tracked `src/a.txt`, tracked `.codeo/312/implement.md`, untracked `u.txt`, a tracked file modified after commit: the listing has `./repo/src/a.txt`, no `.codeo`, no `u.txt`, the modified file has its `HEAD` content, the manifest says `repository copy: <n> files`); `run_repo_context_off_sends_no_repo`; `run_refuses_duplicate_basenames`.
- [ ] **Step 2: Run them.** `bash tests/run.sh review`. Expected: FAIL, `run` is not a subcommand.
- [ ] **Step 3: Implement the guard** (path with a `.codeo` component after `realpath`, basename in the dossier list, or a line matching `^# Issue #[0-9]+ — [a-z]+$`) and the scratch directory with `trap … EXIT INT TERM`. The repository copy is `git archive --format=tar HEAD -- . ':(exclude).codeo' | tar -x -C "$scratch/repo"`. agy is started with `cd "$scratch"` in a subshell.
- [ ] **Step 4: Run the tests and `shellcheck scripts/review.sh`.** Expected: `all cases passed`, shellcheck exits 0.
- [ ] **Step 5: Commit.** `git add scripts/review.sh tests/review.test.sh && git commit -m "feat: review.sh run builds an isolated, announced review input (Refs #312)"`

**Proof of done:** `bash tests/run.sh review` ends `all cases passed`; `shellcheck scripts/review.sh` exits 0.

### Task 5: `review.sh run` — the call, the findings and the five causes

**Files:**
- Create: `lib/review/findings.schema.json`, `lib/review/prompt-qc.txt`, `lib/review/prompt-plan.txt`, `lib/review/prompt-issue.txt`, `lib/review/prompt-triage.txt`
- Modify: `scripts/review.sh`, `tests/review.test.sh`

**Interfaces:**
- Produces: the findings document on stdout, `{"summary": <string>, "findings": [{"title", "severity": "blocking"|"non-blocking", "where", "detail"}]}` (the schema file). Every prompt tells agy to review only, to read only `input/` (and `repo/` when present), to write no file, and to answer in that schema; the `qc` prompt says to judge what was asked for against the criteria, the other three to judge the draft.
- Produces: `agy_failure_cause <exit-code> <stdout-file> <stderr-file>` printing one of `not installed`, `not signed in`, `timed out`, `agy error`, `unusable output`. Flag names (model, effort, print timeout, JSON schema) are constants at the top of the script, with the spellings `tests/fixtures/agy/README.md` records; the prompt is passed as the single argument `--print=<prompt>`; the whole call is under `timeout <review.agy.timeout + 30>`. The signed-out test is the `Signed-out phrase:` the README names. An unrecognised failure is `agy error`, with the first 300 characters of agy's output after `—`.

- [ ] **Step 1: Write the failing tests:** `run_success_prints_findings` (stub `ok`: exit 0, stdout validates against the schema with `jq`); `run_not_installed` (exit 10, message contains `not installed`); `run_not_signed_in` (stub replaying the signed-out fixtures: exit 11); `run_timed_out_by_agy` (stub exits 3 with `print_timeout`: exit 12) and `run_timed_out_by_the_helper` (`review.agy.timeout=1`, a stub that sleeps: exit 12); `run_agy_error` (bad-model fixtures: exit 13, message quotes agy's text); `run_unusable_output` (stub `garbage`, and `wrong-shape` with `findings` a string: exit 14); `run_failure_messages_are_distinct` (the six messages differ); `run_passes_the_configured_flags` (model, effort and print-timeout appear in the recorded argv and `--print=` starts the prompt).
- [ ] **Step 2: Run them.** Expected: FAIL (Task 4's generic exit 13 for every failure, no validation).
- [ ] **Step 3: Implement** the argv builder, `agy_failure_cause`, the output validation (`jq -e '.findings | type == "array"'` and every finding has the four fields with a valid `severity`) and the four prompts.
- [ ] **Step 4: Run the tests and `shellcheck scripts/review.sh`.** Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit.** `git add lib/review scripts/review.sh tests/review.test.sh && git commit -m "feat: review.sh run calls agy and names each failure (Refs #312)"`

**Proof of done:** `bash tests/run.sh review` ends `all cases passed`.

### Task 6: `/codeo:qc`

**Files:**
- Modify: `skills/qc/SKILL.md`, `docs/skills-inventory.md` (`qc-17`, `qc-18`, `qc-19` at the end of the `## qc` section), `tests/qc-skill.test.sh`, `tests/fixtures/skills-inventory.rules.sha256`
- Create: `tests/agy-cue.test.sh`, `tests/fixtures/dossiers/good-qc-two-reviewers`, `tests/fixtures/dossiers/good-qc-no-independent-review`
- Modify: `tests/qc-verdict.test.sh`

**Interfaces:**
- Consumes: `review.sh run qc <criteria.md> <diff.patch> <description.txt>`, its exit codes and findings document.

- [ ] **Step 1: Write the failing tests.** `tests/agy-cue.test.sh` (new) asserts `skills/qc/SKILL.md` contains `**Engine cue.**` and `scripts/review.sh" run qc`. `tests/qc-skill.test.sh` asserts the step 7 text contains: `exactly as before` (no cue or `claude`); `no Claude reviewer is dispatched` (cue `agy`); `agy & claude` with `both` and `in the same turn`; `':(exclude).codeo'`; `source: agy`; `#### Review — Claude` and `#### Review — agy`; `No independent review`; `not clear — no independent review`; and that step 7's mentions of `implement.md` are still only `never \`implement.md\``. Fixtures: `good-qc-two-reviewers` is a copy of `good-first-round-clear` whose round carries both labelled blocks, `source:` on each finding, and one classified agy finding; `good-qc-no-independent-review` is a round with the blocking finding `No independent review: agy was the only requested reviewer and did not run (not signed in)` and the decision span ``**Verdict: not clear — no independent review; re-run `/codeo:qc`.**``. `tests/qc-verdict.test.sh` gains `case_no_independent_review_is_not_clear`: that span fails with `is not clear`.
- [ ] **Step 2: Run them.** `bash tests/run.sh agy-cue`, `qc-skill`, `dossier-check`, `qc-verdict`. Expected: FAIL on the new assertions; the two fixtures must pass `dossier-check` once they exist (adjust the wording of the no-independent-review round, not the checker, until `dossier-check.sh` accepts it and `qc-verdict` rejects it).
- [ ] **Step 3: Edit `skills/qc/SKILL.md`.** After the precedence line add an **Engine cue** paragraph: the engineer's words in the invocation choose the reviewer; `qc` reads them and nothing in configuration does. Step 7 gains: *Who reviews* (no cue or `claude`: this step exactly as before; `agy`: no Claude reviewer is dispatched and the helper runs; `agy & claude`, `agy and claude`, `both`: the Claude reviewer is dispatched and the helper runs in the same turn, same input, neither sees the other's output, nothing merged or de-duplicated); *The agy input* (`criteria.md` with the acceptance criteria verbatim, the `$INVARIANTS` text and the overlay rules; `diff.patch` from `git diff "$(git merge-base origin/<base> HEAD)" HEAD -- . ':(exclude).codeo'`; `description.txt`, one line naming the issue; all three written to a `mktemp -d` outside the repository, never a dossier file); *When agy did not run* (name the cause from the helper's stderr line as a warning and ask: *sign in now and retry* (`! agy`) or *retry* for the other causes, then for `agy` alone *switch to Claude* or *stop*, for `agy & claude` *go on with Claude's review alone*). Step 8 gains: an agy finding is classified like any other and carries `source: agy`. Step 11 gains the two labelled blocks, `not run: <cause>`, and the `No independent review` rule with its decision span. The Hand-off section says the agy review is not a subagent dispatch and `hooks/subagent-model.sh` does not see it. Mark the three rules `qc-17` (cue and dispatch), `qc-18` (input only through the helper, never a dossier), `qc-19` (failure asks, never silent, no independent review does not pass); set the frontmatter description to mention Claude, agy or both.
- [ ] **Step 4: Update the inventory and its pin:** the three bullets in `docs/skills-inventory.md`, then `bash tests/inventory.test.sh --update`.
- [ ] **Step 5: Run the tests.** `bash tests/run.sh skills`, `skills-lint`, `inventory`, `qc-skill`, `agy-cue`, `dossier-check`, `qc-verdict`. Expected: each ends `all cases passed`.
- [ ] **Step 6: Commit.** `git add skills/qc/SKILL.md docs/skills-inventory.md tests/qc-skill.test.sh tests/agy-cue.test.sh tests/qc-verdict.test.sh tests/fixtures && git commit -m "feat: /codeo:qc can review with agy, or with agy and Claude (Refs #312)"`

**Proof of done:** the seven commands in Step 5 each end `all cases passed`.

### Task 7: `/codeo:plan`, `/codeo:issue`, `/codeo:triage`

**Files:**
- Modify: `skills/plan/SKILL.md` (step 9), `skills/issue/SKILL.md` (step 6), `skills/triage/SKILL.md` (steps 3-4), `docs/skills-inventory.md` (`plan-12`, `issue-10`, `triage-11`), `tests/plan-skill.test.sh`, `tests/issue-skill.test.sh`, `tests/triage-skill.test.sh`, `tests/agy-cue.test.sh`, `tests/fixtures/skills-inventory.rules.sha256`

**Interfaces:**
- Consumes: `review.sh run plan <draft.md> <criteria.md>`; `review.sh run issue <draft.md> <request.md>`; `review.sh run triage <items.md>`.

- [ ] **Step 1: Write the failing tests.** `tests/agy-cue.test.sh` asserts each of the three skills has `**Engine cue.**` and its `scripts/review.sh" run <point>` call. Each `*-skill.test.sh` asserts: `Claude drafts as before` (the draft is unchanged unless the engineer asks), `advisory`, and where the findings go (plan: shown beside the draft at the gate and recorded under `## Notes` as `### agy review — <date>`; issue: the same in the intake dossier; triage: a line `agy: …` under each affected question, written with the run's dossier).
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Edit the three skills.** Each gets an **Engine cue** paragraph after the precedence line: with `agy`, `agy & claude`, `agy and claude` or `both`, Claude drafts as today and agy reviews the draft; with no cue or `claude`, nothing changes. The review input is written to a `mktemp -d` outside the repository: plan's `draft.md` (a copy of `plan-draft.md`) and `criteria.md` (the issue's acceptance criteria); issue's `draft.md` and `request.md` (the engineer's own words); triage's `items.md` (each collected item with its quoted evidence, and the titles of the open issues). The review is advisory: a failed agy is stated with its cause and the work goes on after the engineer chooses *sign in now and retry*, *retry* or *go on without agy*, and the dossier records `agy not run: <cause>`. agy never edits a draft, files an issue or approves anything. Mark `plan-12`, `issue-10`, `triage-11`.
- [ ] **Step 4: Update the inventory and its pin** (`bash tests/inventory.test.sh --update`).
- [ ] **Step 5: Run the tests.** `bash tests/run.sh plan-skill`, `issue-skill`, `triage-skill`, `agy-cue`, `skills`, `inventory`. Expected: each ends `all cases passed`.
- [ ] **Step 6: Commit.** `git add skills/plan skills/issue skills/triage docs/skills-inventory.md tests && git commit -m "feat: plan, issue and triage can have agy review their draft (Refs #312)"`

**Proof of done:** the six commands in Step 5 each end `all cases passed`.

### Task 8: "agy" said to a skill with no review point

**Files:**
- Modify: `skills/init/SKILL.md`, `skills/implement/SKILL.md`, `skills/close/SKILL.md`, `skills/cleanup/SKILL.md`, `skills/setup/SKILL.md`, `skills/meta/SKILL.md`, `tests/agy-cue.test.sh`

**Interfaces:**
- Produces: the same paragraph in each, after the precedence line: `**Engine cue.** This skill has no review point, so it never runs on agy. If the engineer's words ask for agy, print \`codeo: /codeo:<name> has no review point; say "claude" or leave the cue out\` and stop, before anything else is done.` (`<name>` is the skill's own.) `skills/doctor/SKILL.md` gets it in Task 11.

- [ ] **Step 1: Write the failing test:** `tests/agy-cue.test.sh` asserts each of the six files holds that paragraph with its own name, and that the precedence sentence is still the first body line.
- [ ] **Step 2: Run it.** `bash tests/run.sh agy-cue`. Expected: FAIL.
- [ ] **Step 3: Add the paragraph** to the six skills.
- [ ] **Step 4: Run** `bash tests/run.sh agy-cue`, `skills`, `skills-lint`, `init-skill`, `implement-skill`, `close-skill`, `cleanup-skill`, `meta-skill`. Expected: each ends `all cases passed`.
- [ ] **Step 5: Commit.** `git add skills tests/agy-cue.test.sh && git commit -m "feat: skills with no review point refuse the agy cue in one line (Refs #312)"`

**Proof of done:** the commands in Step 4 each end `all cases passed`.

### Task 9: Provision agy in the container, as Claude is

**Files:**
- Modify: `templates/containers/.devcontainer/Dockerfile`, `.devcontainer/scripts/devcontainer-start.sh`, `tests/devcontainer.test.sh`; regenerate: `.devcontainer/Dockerfile`, `templates/containers.manifest`
- Create: `tests/agy-image.test.sh`

**Interfaces:**
- Consumes: `review.sh status` (Task 3).
- Produces: in the Dockerfile, after the Claude install, its own `RUN curl -fsSL https://antigravity.google/cli/install.sh | bash && agy --version` with a comment that agy is optional; in the start script, after the Claude settings step, one TODO — `agy (optional second reviewer) is installed but not signed in: run \`agy\` and sign in, or ignore this to review with Claude only` — added when `review.sh status` reports `installed=yes` and `sign-in` other than `yes`, using the plugin root the script's plugin step already resolves; a missing or failing `review.sh` adds nothing and never a stray error.

- [ ] **Step 1: Write the failing tests.** `tests/agy-image.test.sh`: the template Dockerfile has the installer line, `agy --version` in the same `RUN`, and both after the Claude install; the rendered `.devcontainer/Dockerfile` equals the template's. In `tests/devcontainer.test.sh` add `start_lists_the_agy_todo_when_installed_and_not_signed_in` beside the case that asserts a missing declared tool becomes one TODO (stub `agy`, `sign-in` not `yes`: one TODO naming agy), and `start_lists_no_agy_todo_without_agy`.
- [ ] **Step 2: Run them.** `bash tests/run.sh agy-image`, `bash tests/run.sh devcontainer`. Expected: FAIL.
- [ ] **Step 3: Edit the template Dockerfile and the start script.** Then restamp and render from a fresh rebase on `main` once #289 and #293 have merged: `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`.
- [ ] **Step 4: Run the tests, then** `bash scripts/containers.sh --check`, `bash tests/run.sh containers`, `bash tests/run.sh template-manifest`, `bash tests/run.sh image-check`. Expected: each ends `all cases passed` or exits 0.
- [ ] **Step 5: Commit.** `git add templates .devcontainer tests && git commit -m "feat: the container image installs agy and the start script lists its sign-in (Refs #312)"`

**Proof of done:** `bash scripts/containers.sh --check` exits 0 and `bash tests/run.sh agy-image` ends `all cases passed`.

### Task 10: Documentation

Starts from the branch rebased on `main` after #293 has merged.

**Files:**
- Create: `docs/review-engine.md`, `tests/review-docs.test.sh`
- Modify: `README.md`, `docs/skills.md`, `docs/handoff.md`, `docs/dossier.md`, `docs/extension-points.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`, `docs/quickstart.md`, `docs/first-workflow.md`, `CONTRIBUTING.md`

**What each page must say afterwards:**
- `docs/review-engine.md` (a status banner and a `## Contents`): the cue and what it means per skill; what agy receives at each point and what it never does; the scratch directory and `repoContext`; the manifest before every call; the failure causes with their exit codes and the question asked for each; the privacy note (the input and, when on, the committed tree go to Google); the settings, linking `docs/configuration.md`; the limits (agy is not read-only, codeo's hooks do not enforce under it, the credentials location and whether they survive a rebuild, as Task 1's README found); the deferred whole-skill work and what it needs (a hook adapter, then a launch command, then a rule for who writes). The sequence diagram of this plan, as Mermaid.
- `README.md`: the `/codeo:qc` row says the independent review is Claude's, agy's or both on request; a link to `docs/review-engine.md`.
- `docs/skills.md`: the `qc`, `plan`, `issue` and `triage` sections ("Purpose and triggers", "Reads and writes", "Hand-offs and non-goals") name the cue; the other skills' sections name the refusal. No sentence calls the review Claude-only.
- `docs/handoff.md` (*Spinning out subagents*): the agy review is not a subagent dispatch and the hook does not see it; its input is guarded by `scripts/review.sh`.
- `docs/dossier.md`: the labelled review blocks and `not run: <cause>` in a `qc.md` round, the `No independent review` finding and its decision span, and the `agy review` notes in `plan.md`, the intake dossier and a triage run.
- `docs/extension-points.md` (`qc/invariants-extra`): the same text goes to every reviewer at step 7 (the tsv default is unchanged).
- `docs/setting-up.md`, `docs/container-templates.md`: the image installs agy, the start script lists its sign-in as optional, and signing in later is `! agy` in a session.
- `docs/troubleshooting.md`: one entry per failure cause, and what to do.
- `docs/quickstart.md`, `docs/first-workflow.md`: one sentence each where `qc` runs, naming the cue and linking the page.
- `CONTRIBUTING.md` (Tests): a case that must not see a host `agy` (or another program) builds its `PATH` with `tests/fixtures/path-without.sh`.

- [ ] **Step 1: Write the failing test** `tests/review-docs.test.sh`: `docs/review-engine.md` has each of the headings above; `README.md`, `docs/skills.md` and `docs/quickstart.md` contain `agy` and link `review-engine.md`; `docs/troubleshooting.md` has an entry for each of the five causes; `docs/handoff.md` contains `not a subagent`.
- [ ] **Step 2: Run it.** `bash tests/run.sh review-docs`. Expected: FAIL.
- [ ] **Step 3: Write the page and make the edits.**
- [ ] **Step 4: Run** `bash tests/run.sh review-docs`, `links`, `readme`, `skills-doc`, `env-docs`. Expected: each ends `all cases passed`. Then run `grep -rn -i "reviewer" README.md docs --include=*.md` (excluding `docs/plans`) and read each hit: none may still say the review is Claude-only.
- [ ] **Step 5: Commit.** `git add docs README.md CONTRIBUTING.md tests/review-docs.test.sh && git commit -m "docs: the agy second reviewer, its cue, failures, privacy and limits (Refs #312)"`

**Proof of done:** the four test commands in Step 4 each end `all cases passed`.

### Task 11: `doctor`

Needs the `skill:doctor` lease, taken only once #293 releases it (Q4).

**Files:**
- Modify: `scripts/doctor.sh`, `skills/doctor/SKILL.md`, `tests/doctor.test.sh`, `tests/readme.test.sh` (`doctor_checks`), `tests/agy-cue.test.sh`, `docs/skills.md` (doctor section: "plus four" becomes five), `docs/setting-up.md` ("Four more checks" becomes five), `docs/troubleshooting.md` (an `**agy.**` entry; the summary count)

**Interfaces:**
- Consumes: `review.sh status`.
- Produces: a check `agy`, printed after `superpowers` and before `containers`, only when `command -v` finds the configured command or any `review.agy.*` key is set; always `ok`, never `fail`: `agy: installed|not found; sign-in yes|no|not verified (checked on first use); model <name|default>` and, when `claude-model=yes`, `; warning: the model is a Claude model, which defeats an independent review`. The baseline of twenty always-printed checks is unchanged.

- [ ] **Step 1: Write the failing tests** (the doctor cases hide a host `agy` with `path_without`): `doctor_agy_absent_prints_nothing` (the order string and the twenty `ok` lines are as before); `doctor_agy_installed_reports_ok`; `doctor_agy_configured_but_missing_is_ok_not_fail`; `doctor_agy_claude_model_warns_and_stays_ok`; `doctor_agy_never_fails_when_the_stub_errors`. In `tests/readme.test.sh` add `agy` to `doctor_checks`. In `tests/agy-cue.test.sh` assert `skills/doctor/SKILL.md` has the Task 8 paragraph.
- [ ] **Step 2: Run them.** `bash tests/run.sh doctor`, `readme`, `agy-cue`. Expected: FAIL.
- [ ] **Step 3: Implement the check** in the style of the `tools` check; add the paragraph and `agy` to `skills/doctor/SKILL.md`; edit the three pages.
- [ ] **Step 4: Run** `bash tests/run.sh doctor`, `readme`, `agy-cue`, `skills`, `links`. Expected: each ends `all cases passed`.
- [ ] **Step 5: Commit.** `git add scripts/doctor.sh skills/doctor tests docs && git commit -m "feat: doctor reports agy, informational only (Refs #312)"`

**Proof of done:** the five commands in Step 4 each end `all cases passed`.

### Task 12: Changelog and the whole suite

**Files:**
- Create: `changelog.d/312.md`

- [ ] **Step 1: Write the fragment** with the header lines `changelog.d/301.md` uses (`Safe to bump mid-workflow: yes`), a blank line, then bullets: the cue and the four review points; `scripts/review.sh`; the five `review.agy.*` keys; the image installing agy; the `agy` doctor line; the refusal line in the other skills.
- [ ] **Step 2: Run the whole suite and shellcheck.** `bash tests/run.sh`; `shellcheck scripts/review.sh scripts/doctor.sh`; `bash scripts/containers.sh --check`. Expected: the suite ends `all cases passed` and exits 0, shellcheck exits 0, `--check` exits 0.
- [ ] **Step 3: Commit.** `git add changelog.d/312.md && git commit -m "docs: changelog fragment for the agy second reviewer (Refs #312)"`

**Proof of done:** `bash tests/run.sh` exits 0.

### Footprint

```
files:      scripts/review.sh, scripts/doctor.sh, lib/review/**, lib/config-keys.tsv, lib/env.sh, skills/qc/SKILL.md, skills/plan/SKILL.md, skills/issue/SKILL.md, skills/triage/SKILL.md, skills/init/SKILL.md, skills/implement/SKILL.md, skills/close/SKILL.md, skills/cleanup/SKILL.md, skills/setup/SKILL.md, skills/meta/SKILL.md, skills/doctor/SKILL.md, templates/containers/.devcontainer/Dockerfile, templates/containers.manifest, .devcontainer/Dockerfile, .devcontainer/scripts/devcontainer-start.sh, tests/review.test.sh, tests/agy-cue.test.sh, tests/agy-image.test.sh, tests/agy-fixtures.test.sh, tests/review-docs.test.sh, tests/fixtures/agy/**, tests/fixtures/path-without.sh, tests/fixtures/dossiers/**, tests/fixtures/skills-inventory.rules.sha256, tests/doctor.test.sh, tests/readme.test.sh, tests/devcontainer.test.sh, tests/qc-verdict.test.sh, tests/qc-skill.test.sh, tests/plan-skill.test.sh, tests/issue-skill.test.sh, tests/triage-skill.test.sh, docs/review-engine.md, docs/configuration.md, docs/skills.md, docs/skills-inventory.md, docs/handoff.md, docs/dossier.md, docs/extension-points.md, docs/setting-up.md, docs/container-templates.md, docs/troubleshooting.md, docs/quickstart.md, docs/first-workflow.md, README.md, CONTRIBUTING.md, changelog.d/312.md, docs/plans/2026-12-07-agy-second-reviewer-312.md
wiki:       none
exclusive:  skill:qc, skill:plan, skill:issue, skill:triage, skill:init, skill:implement, skill:close, skill:cleanup, skill:setup, skill:meta, skill:doctor
sequenced:  locked — skill:doctor behind #293 (Q4); beside #289 — templates/containers.manifest (Q8); after #293 — scripts/doctor.sh, skills/doctor/SKILL.md, tests/doctor.test.sh, tests/readme.test.sh, docs/configuration.md, docs/setting-up.md, docs/troubleshooting.md (Q9); beside #293 — templates/containers.manifest, .devcontainer/scripts/devcontainer-start.sh, docs/container-templates.md, tests/devcontainer.test.sh (Q7, Q9)
```
