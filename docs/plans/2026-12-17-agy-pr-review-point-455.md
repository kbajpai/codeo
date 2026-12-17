# Add the cross-cutting `pr` review point to `scripts/review.sh` Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `bash scripts/review.sh manifest pr` and `run pr` review the branch's whole pull-request diff (`<base>...HEAD`) with the committed tree beside it, so agy can find callers, hooks, docs and fixtures the plan never named, for no extra subscription and only when the engineer runs it.

**Architecture:** `pr` is one more point in `run()`. Unlike the other points it stages its own inputs: `diff.patch`, `files.txt` and, above the size cap, `diffstat.txt` are written into the scratch `input/` straight from `git diff`, then go through the same header guard and the same manifest as any input. It always gets the repository copy (the `map` rule), is answered in the existing findings schema, uses a new `lib/review/prompt-pr.txt`, and is recorded by the unchanged `codeo_agy_record`. No config key, no skill and no schema changes.

**Tech Stack:** bash (3.2-safe, as `scripts/review.sh` already is), `git`, `jq`, the stub agy in `tests/fixtures/agy/stub-agy.sh`, `bash tests/run.sh`, `tools/shellcheck.sh`.

**Spec:** the issue, https://github.com/kbajpai/codeo/issues/455, and `.codeo/455/plan.md` Q1-Q4 (the choices below are the answered ones). No reference doc.

## Flow

```mermaid
flowchart TD
    A["review.sh manifest|run pr [--base ref] [file...]"] --> B{"--base given?"}
    B -- no --> C["base = origin/baseBranch"]
    B -- yes --> D["base = ref"]
    C --> E["resolve base and merge-base with HEAD"]
    D --> E
    E -- fails --> X["codeo: cannot diff against base · exit 1"]
    E --> F["git diff --no-ext-diff base...HEAD -- . :(exclude).codeo :(exclude)plansDir"]
    F --> G["stage input/diff.patch, files.txt, diffstat.txt when cut"]
    G --> H["copy extra files · header guard on every input (exit 15)"]
    H --> I{"files.txt empty?"}
    I -- yes --> J["manifest: stdout note · run: stderr note + empty findings · exit 0 · no agy · no record"]
    I -- no --> K["export committed tree + repo-files.txt (always)"]
    K --> L{"manifest?"}
    L -- yes --> M["print files and bytes · exit 0"]
    L -- no --> N["agy --mode plan --disable-slash-commands · validate · codeo_agy_record pr"]
```

## Global Constraints

- **No invariants document, no shared environment, no wiki module** are configured, so there is no invariant to restate, no `Needs lease:` task and no wiki page. Every task is proved in this checkout with the `shell` suite: `bash tests/run.sh <pattern>`, a pattern being a substring of a test file's name. The `shell` suite has no `filter`, so a task's proof is its test file, and Task 6 runs the whole suite.
- **Exclusive resource:** the `skill` resource covers `skills/**` and `tests/*-skill.test.sh`. This plan touches neither, so `exclusive: none`.
- **Existing behaviour is kept.** `--mode plan`, `--disable-slash-commands`, the credential strip, the timeout and its grace, the brain-directory cleanup and the six failure causes are shared code: the `pr` point adds no branch to them, and Task 4's test proves it with the same assertions the other points have.
- **Order of the guards.** Every refusal (exit 15 on an input, exit 2 on a duplicate name or a bad flag, exit 1 on an unresolved base) happens before the empty-diff short-circuit, so an empty diff never hides a refused input (Q3).
- **Nothing is sent that `map` would not send.** `pr` always sends the committed tree at `HEAD`, without `.codeo/`, the plans directory, symlinks, dossier-named files and files with a dossier header, exactly through `export_copy`. The diff itself excludes `.codeo/` and the plans directory by pathspec. Uncommitted work is in neither.
- **Portability.** No `mapfile`, no `${var,,}`, no GNU-only `find`/`sed`/`head` flag: `head -c` and `wc -c | tr -d ' '` are the forms the script already uses. `git diff` writes to a file, never into a pipe that closes early (`CONTRIBUTING.md`'s pipefail rule).
- **Test isolation.** `tests/review-pr.test.sh` starts with the same hermetic preamble as `tests/review.test.sh` (`GIT_CONFIG_GLOBAL=/dev/null`, `HOME` and `TMPDIR` in a scratch directory, `PATH` without a real `agy`), and unsets `CODEO_REVIEW_PR_DIFF_MAX` and the other `CODEO_*` variables it does not set itself, so nothing inherited from the engineer's shell leaks in.
- **Documentation this change moves:** `docs/review-engine.md` (Task 5) and the `review.agy.repoContext` row of `docs/configuration.md` (Task 5). `docs/skills.md`, the troubleshooting page and the exit-code table do not move: no skill calls `pr`, and no exit code is new. The script's own header comment and usage line move in Task 2.
- **Scope:** no skill, hook or doctor check calls `pr` (Q4); #457 wires its own call. No Copilot settings, no private-repo authentication (#456), no automatic run on push.
- Commits end with the trailer lines the session gives; subjects use `feat:`, `test:` or `docs:`.

## File Structure

| File | Change |
|---|---|
| `scripts/review.sh` | Modify: header comment, `usage`, point list and error text, argument parsing, `plans_dir_at` helper, PR staging, the forced `repoContext`, the empty-diff exit |
| `lib/review/prompt-pr.txt` | Create: the cross-cutting prompt |
| `tests/review-pr.test.sh` | Create: every case for the `pr` point |
| `tests/review.test.sh` | Modify: the usage text (line 1178), the prompt count (`prompt-files 6` → `7`) and the prompt-list loop |
| `tests/review-wiki.test.sh` | Modify: the unknown-point text (line 221) |
| `tests/review-docs.test.sh` | Modify: a `pr` case in the docs checks |
| `docs/review-engine.md` | Modify: banner, Contents, the `pr` section, "What agy receives", "The manifest", "Privacy", "What is recorded of a run", Limits wording |
| `docs/configuration.md` | Modify: the `review.agy.repoContext` row |
| `changelog.d/455.md` | Create |

## The tasks

Each task is TDD: write the test, run it and see the stated failure, make it pass. Every command runs from the repository root.

### Task 1: The `pr` prompt

**Files:** create `lib/review/prompt-pr.txt`; modify `tests/review.test.sh` (`every_review_prompt_forbids_shell_commands`).

- [ ] **Step 1: the test.** In `every_review_prompt_forbids_shell_commands` change `assert_eq prompt-files 6 "$n"` to `7` and add `pr` to the `for f in qc plan issue triage map` list. Also create `tests/review-pr.test.sh` with the preamble from the global constraints, a `new_repo`-style helper, the `case`-runner loop and one case, `pr_prompt_states_the_four_lenses`, that greps `lib/review/prompt-pr.txt` for: `stale`, `macOS`, `portab`, `checksum`, `credential`, `CODEO_HOME`, `fixture`. (Copy `new_repo`, `assert_eq` and the loop shape from `tests/review.test.sh`; do not source it.)
- [ ] **Step 2: run, expect red.** `bash tests/run.sh review` fails: `prompt-files` wants 7 and gets 6, and `lib/review/prompt-pr.txt` is missing.
- [ ] **Step 3: write `lib/review/prompt-pr.txt`.** Same shape as `prompt-qc.txt`: one opening paragraph, then `Rules:`. It says, in this order: you are a second reviewer of a whole pull request; `input/diff.patch` is the full diff of the branch against its base (or its first part, when its last line says `[cut: N more bytes]`, in which case `input/diffstat.txt` lists every changed file and you read the changed files under `repo/` for what the cut removed), `input/files.txt` lists the changed paths with their status, any other file in `input/` is context the engineer added; the plan and the acceptance criteria are not here, so judge the change on its own; look **outside the changed files** using the repository copy (one line that names `repo-files.txt` and `repo/`, so that the only line containing `repo-files.txt` is that one) for the four lenses: (1) callers, hooks, doctor remedies, scripts and docs that invoke a modified command, flag, file or API with a now-stale assumption; (2) macOS/BSD portability (`sed -i`, padded `wc -l`, `\r`, `/var` against `/private/var`, `timeout` against `gtimeout`, bash 3.2 syntax); (3) security and verification invariants (a checksum or 404 bypass, an unverified download, a credential leaking into output or a log, a silent overwrite of a user or project file); (4) test fixture isolation (inherited `CODEO_HOME`, `HOME`, `CLAUDE_CONFIG_DIR` and the like escaping a scratch directory). Then the closing rules, kept verbatim from `prompt-qc.txt` where the tests grep them: `Read the files with your file-reading tool, and do not run shell commands.`, read only `input/`, `repo-files.txt` and `repo/`, write no file, answer in the given schema with `where` as `path:line` and `detail` holding the claim and a suggested fix, `blocking` only for a defect the change introduces, an empty `findings` array when there is nothing to report. Each of `with your file-reading tool`, `do not run shell commands` and `repo-files.txt` appears on exactly one line of the file (the tests count lines).
- [ ] **Step 4: run, expect green.** `bash tests/run.sh review` passes (this runs `tests/review.test.sh`, `review-docs`, `review-wiki` and `review-pr`; `review-docs` and the others are untouched so far).
- [ ] **Step 5: commit.** `git add lib/review/prompt-pr.txt tests/review.test.sh tests/review-pr.test.sh && git commit -m "feat: add the pr review prompt (#455)"` plus the trailers.

**Proof of done:** `bash tests/run.sh review` → `all cases passed` for every file it lists, exit 0.

### Task 2: Accept `pr`: arguments, usage and help text

**Files:** modify `scripts/review.sh`, `tests/review.test.sh`, `tests/review-wiki.test.sh`, `tests/review-pr.test.sh`.

- [ ] **Step 1: the tests.**
  - `tests/review.test.sh:1178`: the usage line becomes `usage: review.sh settings | status | manifest <point> <file>... | run <point> <file>... (point: qc, plan, issue, triage, wiki, map, tests or pr; pr takes [--base <ref>] and its files are optional)`.
  - `tests/review-wiki.test.sh:221`: the unknown-point line ends `(use qc, plan, issue, triage, wiki, map, tests or pr)`.
  - In `tests/review-pr.test.sh`, cases: `pr_needs_no_file` (`manifest pr` and `run pr` do not print the usage line, whatever their exit), `other_points_still_need_a_file` (`run qc` with no file exits 2 with the usage line), `pr_base_needs_a_value` (`manifest pr --base` exits 2 naming `--base`), `pr_refuses_a_base_that_looks_like_an_option` (`--base -x` exits 2), `pr_refuses_an_unknown_flag` (`manifest pr --nope` exits 2), `pr_reserves_its_staged_names` (an extra file named `diff.patch`, `files.txt` or `diffstat.txt` exits 2 with `two inputs are named <name>`, and the same file name is accepted at `qc`).
- [ ] **Step 2: run, expect red.** `bash tests/run.sh review` fails on the usage and unknown-point text and on every new case (`pr` is an unknown point).
- [ ] **Step 3: implement in `scripts/review.sh`.**
  - Header comment (lines 9-21): add `pr` to the point list and a paragraph: `manifest|run pr [--base <ref>] [<file>...]` stages `diff.patch`, `files.txt` and, above the cap, `diffstat.txt` from `git diff <base>...HEAD` (`<base>` defaulting to `origin/<baseBranch>`), always gets the repository copy like `map`, never reads `mapRepos`, and exits 0 with no call when nothing changed.
  - `usage` and the `bad_setting "unknown review point"` text, exactly as the tests have them.
  - In `run()`: take `point` first; for `pr` parse `--base <ref>` (once, before any file; a missing value, a value starting with `-`, a second `--base` or any other `-`-prefixed argument is `bad_setting`, exit 2) and require no file; for every other point keep `[[ $# -ge 2 ]] || usage`. Set `pr_base=` for `pr`.
  - Before the duplicate-name loop, for `pr` pre-seed `seen[diff.patch]=1 seen[files.txt]=1 seen[diffstat.txt]=1` so the existing `two inputs are named` refusal covers them.
  - `case "$point"` accepts `pr`; `point_parts` needs no change (its `*)` arm reads `prompt-pr.txt` and `findings.schema.json`).
- [ ] **Step 4: run, expect green.** `bash tests/run.sh review`.
- [ ] **Step 5: commit.** `feat: accept the pr review point and its arguments (#455)`.

**Proof of done:** `bash tests/run.sh review` → exit 0, `all cases passed` for each file.

### Task 3: Stage the diff, the status list and the size cap

**Files:** modify `scripts/review.sh`, `tests/review-pr.test.sh`.

- [ ] **Step 1: the tests** (all in `tests/review-pr.test.sh`, each on a scratch repo with `main`, a feature branch of commits and `git update-ref refs/remotes/origin/main <sha of main>`; the stub runs in `record` mode so the scratch listing is logged):
  - `manifest_pr_stages_the_diff_and_the_status_list`: bare `manifest pr` exits 0, stdout lists `diff.patch`, `files.txt` and the repository copy with byte counts and ends `review:   agy mode: plan`; the stub log is empty (agy never ran); the `diff.patch` byte count equals `git diff origin/main...HEAD` for the paths outside `.codeo`.
  - `pr_defaults_to_origin_baseBranch_and_honours_base`: with `baseBranch` set to `trunk` in the config and `refs/remotes/origin/trunk` present the bare call uses it; `--base <sha>` overrides it.
  - `pr_diff_leaves_out_dossiers_and_plans`: a branch that changes `.codeo/9/plan.md`, `docs/plans/x.md` and `src/a.txt` stages only `src/a.txt` (also with `plansDir` set to `notes/plans` in the committed config, where `docs/plans/x.md` is then included and `notes/plans/y.md` is not).
  - `pr_ignores_an_external_diff_driver`: `diff.external` set to a command that prints `HACKED` (a repository-local config) does not change `diff.patch`.
  - `pr_unresolved_base_is_exit_1`: `--base nope` exits 1 with `codeo: cannot diff against nope`; so does a base with no merge-base with `HEAD` (an unrelated root commit); nothing is staged and no scratch is left.
  - `pr_cuts_a_large_diff`: with `CODEO_REVIEW_PR_DIFF_MAX=200` and a 1000-byte diff, `diff.patch` is the first 200 bytes then `\n[cut: N more bytes]\n` (N = the true remainder), `diffstat.txt` is present and lists every changed file, the manifest line reads `diff.patch  <staged bytes> bytes (cut from <full bytes>)`, and `review: total` equals the sum of the staged files' sizes. A diff at exactly the cap is not cut and has no `diffstat.txt`. A cap of `0`, `-1` or `abc` exits 2 naming `CODEO_REVIEW_PR_DIFF_MAX`.
  - `pr_refuses_a_dossier_header_in_the_diff`: a committed file with a line `# Issue #5 — qc` left as unchanged context in the diff makes `manifest pr` and `run pr` exit 15 (`refused input — diff.patch:`), with the stub never called; an extra file with a header is refused the same way.
  - `pr_empty_diff_is_exit_0_and_calls_nothing`: a branch at `<base>`, and a branch whose only changes are under `.codeo/` and `docs/plans/`: `manifest pr` prints `review: nothing to send to agy (pr): no changes between <base> and HEAD` and exits 0; `run pr` prints that line on stderr, `{"summary": "No changes between <base> and HEAD; agy was not called.", "findings": []}` on stdout (valid against `findings.schema.json`), exits 0, never calls the stub, writes no `agy-runs.jsonl`, and leaves no scratch.
  - `pr_empty_diff_still_refuses_a_bad_input`: on the same empty branch an extra file with a header, or a path under `.codeo/`, still exits 15 and a missing file still exits 2.
- [ ] **Step 2: run, expect red.** `bash tests/run.sh review-pr` fails on every case above (the point is accepted but stages nothing).
- [ ] **Step 3: implement in `scripts/review.sh`.**
  - Factor the plans-directory lookup out of `export_copy` (lines 564-565) into `plans_dir_at <top>`, which prints the validated value (`docs/plans` for an absent, empty, absolute or `..` value); `export_copy` calls it; behaviour is byte-identical, which `tests/review.test.sh`'s existing `plansDir` cases prove.
  - A `stage_pr <input-dir> <base>` function: default `base` to `origin/$(codeo_base_branch)` (`lib/env.sh`); `git rev-parse --verify --quiet "$base^{commit}"` and `git merge-base "$base" HEAD` must both succeed, else `echo "codeo: cannot diff against $base" >&2; exit 1`; read the plans directory from `HEAD:.codeo/config.json` through `plans_dir_at`; write `diff.patch` with `git diff --no-ext-diff --no-textconv --no-color "$base...HEAD" -- . ':(exclude).codeo' ":(exclude)$plans"` and `files.txt` with the same command and `--name-status`, each straight into the scratch file (never through a pipe), and a failing `git` exits 1 with `codeo: cannot diff against <base>`; read the cap from `CODEO_REVIEW_PR_DIFF_MAX` (default 400000, validated like `CODEO_REVIEW_TIMEOUT_GRACE`: a positive integer, else exit 2); above it, write `diffstat.txt` (`git diff --stat` with the same pathspec), replace `diff.patch` with `head -c "$cap"` of itself (through a second file) and append `printf '\n[cut: %s more bytes]\n'` with the exact remainder.
  - In `run()`, after `mkdir "$scratch/input"`: for `pr`, call `stage_pr`, then run `guard_header` on each staged file and add them to `bases` and `lines` first (so `compose_prompt` lists them in the order `diff.patch`, `files.txt`, `diffstat.txt`, then the extra files), counting each staged file's real size into `total`, with the `(cut from N)` suffix on the cut `diff.patch` line. The existing extra-file loop follows unchanged.
  - After that loop and before the repository export: for `pr` with an empty `files.txt`, print the empty-diff note (stdout in `manifest`, stderr plus the findings document on stdout in `run`, built with `jq -n`) and `return 0`. Nothing is exported, called or recorded.
- [ ] **Step 4: run, expect green.** `bash tests/run.sh review`.
- [ ] **Step 5: commit.** `feat: stage the pr diff, status list and size cap in review.sh (#455)`.

**Proof of done:** `bash tests/run.sh review-pr` → `all cases passed`, exit 0.

### Task 4: `run pr`: the repository copy, the answer, the record

**Files:** modify `scripts/review.sh`, `tests/review-pr.test.sh`.

- [ ] **Step 1: the tests:**
  - `pr_always_sends_the_repository_copy`: with `repoContext` false in the config, `manifest pr` prints the `repository copy: N files, M bytes` line and `run pr` hands the stub `./repo/…` files and `./repo-files.txt`; the copy has no `.codeo`, no symlink and no dossier-named file; `plansDir` content is absent. The prompt names `repo-files.txt` once, and `input/diff.patch`, `input/files.txt` as its input paths in that order, then any extra file.
  - `pr_ignores_mapRepos`: a configured `mapRepos` adds no `repos/` directory.
  - `pr_run_returns_the_findings_and_records_the_run`: stub `ok`: exit 0, stdout is the findings document, stderr carries the same `review:` lines the manifest printed, `<git common dir>/codeo/agy-runs.jsonl` gains exactly one line whose `point` is `pr`.
  - `pr_keeps_the_agy_flags`: the stub log has `--mode plan` once, `--disable-slash-commands` once, and `--json-schema`; the stub's environment dump (`AGY_STUB_ENV_DUMP`) holds no `CODEO_*`, `CLAUDE_*`, `ANTHROPIC_*` or token variable, even when the test exports `CODEO_HOME`, `CLAUDE_CONFIG_DIR` and `GH_TOKEN`.
  - `pr_names_the_six_failures`: modes `not-signed-in`, `timeout`, `error`, `garbage` give exits 11, 12, 13, 14 and the `codeo: agy not run: <cause> — ` line; a missing command gives 10; a reply of `map-sample.json` is exit 14; and no scratch directory or brain directory is left behind after any of them.
  - `pr_scratch_is_removed`: `TMPDIR` holds nothing after `manifest pr`, `run pr` and a refused run.
- [ ] **Step 2: run, expect red.** `bash tests/run.sh review-pr`: the copy is absent at `repoContext: false`, and the record's `point` is not yet checked, so the first case fails on the missing repository copy line.
- [ ] **Step 3: implement.** Beside the two `repo_context` lines (741-744) add `[[ "$point" != pr ]] || repo_context=true`. `mapRepos` is already read only at `map`. Nothing else: the success path already calls `codeo_agy_record "$point"`, validates with `valid_findings` and strips the environment. Update the comment above those lines (`map` and `pr` always read the committed code).
- [ ] **Step 4: run, expect green.** `bash tests/run.sh review`.
- [ ] **Step 5: commit.** `feat: run the pr review point with the repository copy (#455)`.

**Proof of done:** `bash tests/run.sh review` → `all cases passed` for each file, exit 0.

### Task 5: Documentation

**Files:** modify `docs/review-engine.md`, `docs/configuration.md`, `tests/review-docs.test.sh`.

- [ ] **Step 1: the test.** In `tests/review-docs.test.sh` add a `pr` case after `roles`: `docs/review-engine.md` has a `## The PR review` section listed in Contents, names `review.sh manifest pr` and `review.sh run pr`, `--base`, `diffstat.txt`, `CODEO_REVIEW_PR_DIFF_MAX` (not as a config key), says no skill calls it and that running it is the engineer's consent, and `docs/configuration.md`'s `repoContext` row mentions `pr`. Add the case name to the header list at the top of the file.
- [ ] **Step 2: run, expect red.** `bash tests/run.sh review-docs`: the new case fails (the page has no such section).
- [ ] **Step 3: write the pages.**
  - `docs/review-engine.md`: the banner says agy reviews at four points, has two further roles and, on demand, runs a cross-cutting review of the whole branch (`pr`); a Contents row `[The PR review](#the-pr-review)` after "Roles beyond review"; the new section `## The PR review`, after "Roles beyond review", holding: what it is for (the lens `/codeo:qc` does not have: the whole `<base>...HEAD` diff against callers, hooks, docs and fixtures the plan never named), the two commands (`bash scripts/review.sh manifest pr`, then `run pr`, with `--base <ref>` and extra files), the inputs (`diff.patch`, `files.txt`, `diffstat.txt` above the 400000-byte cap, the cut trailer, the committed tree and `repo-files.txt`, which is always sent), what the diff leaves out (`.codeo/`, the plans directory, uncommitted work), the empty-diff answer (exit 0, empty findings, no call, no record), that there is no cue, no host skill and no config key, that it is on demand and never on push, that sending the whole tree to Google makes `manifest pr` the step before `run pr`, and that findings are advisory. A Mermaid flowchart of the flow in this plan's Flow section (without the Markdown-hostile quoting). In "What agy receives" add the `pr` row to the table and change the sentence about the repository copy to say `map` and `pr` always carry it. In "The manifest" one sentence: at `pr` the manifest lists `diff.patch`, `files.txt` and the repository copy, and a cut diff reads `(cut from N)`. In "Privacy" add `pr` beside `map` as a send of the whole committed tree. In "What is recorded of a run" add `pr` to the `point` examples. In "Settings" say `repoContext` is ignored at `map` and `pr`.
  - `docs/configuration.md`: the `review.agy.repoContext` row says the `map` and `pr` points send the copy whatever it says.
- [ ] **Step 4: run, expect green.** `bash tests/run.sh review-docs links readme`.
- [ ] **Step 5: commit.** `docs: document the pr review point (#455)`.

**Proof of done:** `bash tests/run.sh review-docs links readme` → exit 0.

### Task 6: Changelog and the whole suite

**Files:** create `changelog.d/455.md`.

- [ ] **Step 1: write the fragment.** `Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes`, a blank line, then one bullet: `scripts/review.sh` has a `pr` review point: `review.sh manifest pr` and `run pr` stage the branch's whole `<base>...HEAD` diff and its status list (cut at 400000 bytes, with a diffstat), always send the committed tree, and ask agy for a cross-cutting review of callers, docs, portability, security and test isolation outside the plan; it runs once, on demand, and no skill calls it yet (#455).
- [ ] **Step 2: run the project's checks.** `bash tools/changelog.sh cat` prints the bullet; `bash tests/run.sh` (the whole suite) and `bash tools/shellcheck.sh` both pass.
- [ ] **Step 3: commit.** `docs: changelog entry for the pr review point (#455)`.

**Proof of done:** `bash tools/changelog.sh cat` exits 0 and prints the `#455` bullet; `bash tests/run.sh` → exit 0; `bash tools/shellcheck.sh` → exit 0.

## Review Focus

Places where the change could be wrong and no single task looks at them; each has its test in the task named.

- An empty diff must not skip a guard (Task 3, `pr_empty_diff_still_refuses_a_bad_input`).
- The cut diff's `total` must be the staged bytes, not the full ones, or the manifest lies about what is sent (Task 3).
- A repository-local `diff.external` or `diff.<driver>.textconv` must not change what agy reads (Task 3).
- `export_copy`'s `plansDir` handling must be unchanged by the refactor (Task 3, the existing `plansDir` cases).
- `pr` must not turn on anything else: `mapRepos`, the config schema, a skill, the exit-code table (Tasks 4 and 5).

## Decisions and options rejected

| Decision | Chosen | Rejected |
|---|---|---|
| Inputs (Q1) | self-staged, optional `--base` and extra files | self-staged only; explicit files only |
| Size (Q2) | fixed 400000-byte cut with `diffstat.txt`, test-only override | a config key; refuse above the cap; send no diff above it |
| Empty diff (Q3) | exit 0, empty findings, no call, no record | exit 2; a new exit code |
| Callers (Q4) | none in this issue | an optional `/codeo:close` step (a separate issue) |
| Schema | the existing findings schema | a new schema with path, line, claim and fix fields |
