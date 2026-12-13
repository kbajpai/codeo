# Tell agy the staged file paths and forbid shell commands — Implementation Plan (#372)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every `review.sh run` tells agy the exact relative path of each file it staged, and every review prompt tells agy to read with its file-reading tool and run no shell command, so agy no longer opens with a denied `ls` and ends with an empty answer (exit 14).

**Architecture:** Today `run` passes the static text of `lib/review/prompt-<point>.txt` (or `lib/wiki/prompt.txt`) as the single argument `--print=<prompt>` (`scripts/review.sh:620`). The prompt says `input/` but names no file, and agy has a file reader that rejects directories and no listing tool. After this change `run` composes the prompt: the static text, then the `input/<name>` path of every input, one per line. The repository copy can hold thousands of files, and one argument is limited (131072 bytes on Linux, whatever `ARG_MAX` is), so its paths never go into the prompt: `run` writes them to one file, `repo-files.txt`, at the root of the scratch directory, and the prompt names that one file. The six review prompts gain the rule the wiki prompt already has.

```mermaid
flowchart TD
    A["inputs copied to scratch/input/"] --> P
    S["static prompt<br/>lib/review/prompt-&lt;point&gt;.txt"] --> P["compose_prompt"]
    R{"repo/ or repos/ exported?"} -->|no| P
    R -->|yes| L["write_listing<br/>scratch/repo-files.txt<br/>repo/… and repos/&lt;name&gt;/…, one path per line"]
    L -->|"one sentence naming repo-files.txt"| P
    P --> G["agy --mode plan --print=&lt;static text + input/ paths&gt;"]
    G -->|read_file| L
    G -->|read_file| A
```

**Tech Stack:** Bash (`find -print0`, `LC_ALL=C sort`), the repository's `shell` suite (`tests/review.test.sh`, `tests/review-docs.test.sh`, `tests/agy-fixtures.test.sh`, the stub `tests/fixtures/agy/stub-agy.sh`), `shellcheck`, and a real signed-in `agy` for Task 4 only.

**Spec:** none — the issue (#372) is the specification; the reasoning is in this header and in `.codeo/372/plan.md`. The standing reference, `docs/review-engine.md`, is updated by Task 5.

**Decisions.**

| Choice | Decision | Rejected, and why |
|---|---|---|
| Where the `input/` paths go | In the prompt, one per line, in argument order | A listing file for them too: one more read before agy can start, and the issue verified the in-prompt form |
| Where the repository copy's paths go | One file, `repo-files.txt`, at the scratch root, named by one sentence in the prompt | In the prompt: breaks on a large repository (one argument is at most 131072 bytes on Linux). Under `input/`: an input may carry any base name, so it could collide |
| Who writes the path block | `review.sh`, appended to every point's static prompt, the wiki point included | Per-prompt placeholders: seven files to keep in step with the code |
| The manifest | Unchanged, line for line and byte for byte. `repo-files.txt` holds only the paths of files the manifest already counts; like the prompt, it is made by the helper and not listed | A manifest line and a larger total: the issue says the manifest output must remain intact, and existing totals are pinned by tests |
| A path that cannot sit on one line (a control character in its name) | Left out of `repo-files.txt`; the file stays in the copy | Refusing the run: one odd file name would block every review of that repository |
| Proof against a real agy | A recorded procedure, `tests/fixtures/agy/paths.sh`, and its result file, as `shapes.sh` does; throwaway repositories with invented content only | Sending this repository's tree: not needed to show the three runs succeed |

## Global Constraints

- **Invariants:** none configured for this project (`.invariants` is absent), so there is no document to check against.
- **No absolute path reaches agy from this change.** The prompt and `repo-files.txt` hold only paths that start `input/`, `repo/` or `repos/<name>/`, plus the name `repo-files.txt`.
- **`run` keeps its contract:** same exit codes, same stdout, same manifest lines and totals, the same guards (exit 15 before agy is touched), the same scratch isolation and cleanup, the same dossier stripping. `manifest` still never calls agy.
- **`repo-files.txt` exists only when a repository copy does** (`repoContext` true at a review point, or the `map` point). Without one the scratch directory still holds only `input/`, so `run_agy_cwd_is_outside_the_repo_and_holds_only_input` stays green unchanged.
- **Out of scope** (from the issue): agy's failure classification and logging of unusable answers (#373); changing `--mode plan`, adding `--dangerously-skip-permissions`, or allowing shell commands. Also not changed: `lib/wiki/prompt.txt` (it already carries the rule), the skills' text, and the number of inputs a call may take (a call with thousands of inputs could still exceed one argument's limit; no skill passes more than a few tens).
- **Suite stays green on every commit:** a failing test is committed together with the code that makes it pass.
- **Environment.** No shared environment is configured, so no task needs a lease and every task is proved in this checkout. No task runs on the engineer's host: agy is installed and signed in in this container (`review.sh status` printed `installed=yes`, `sign-in=yes` on 2026-12-13). There is no wiki module: no wiki page changes.
- **What Task 4 sends to Google:** three short invented inputs and two throwaway repositories of invented files. Nothing from this repository.
- **Documentation moved by the change** (Task 5): `docs/review-engine.md` (What agy receives, The scratch directory and repoContext, The manifest), `docs/troubleshooting.md` (the unusable-output entry), `tests/fixtures/agy/README.md` (Task 4) and the changelog fragment `changelog.d/372.md`.
- **Proof of done** for every task is a command of the `shell` suite. The suite has no `filter`; its `test` command is `bash tests/run.sh`, whose optional pattern argument runs only the test files whose name contains it (`bash tests/run.sh review` runs `review.test.sh`, `review-docs.test.sh` and `review-wiki.test.sh`). The full `bash tests/run.sh` and `shellcheck` close Task 5.

## Review Focus

Inputs the criteria imply but do not spell out; each has its assertion in the task named.

- A repository file whose name has **a space** (`docs/a b.md`): it is one whole line of `repo-files.txt` (Task 3).
- A repository file whose name has **a line break**: no line of `repo-files.txt` is a fragment of it, and the run still succeeds (Task 3).
- A **large repository**: more than 131072 bytes of paths leaves the `--print` argument under 4096 bytes and the run at exit 0 (Task 3).
- The **wiki and tests points**, which never get a repository copy even with `repoContext` true: the prompt names their inputs and never mentions `repo-files.txt`, and no such file is written (Task 2 and Task 3).
- A **refused input beside a good one**: exit 15, and agy is never started, so no path of either file is sent (Task 2).

## File Structure

| Path | Change |
|---|---|
| `lib/review/prompt-qc.txt`, `prompt-plan.txt`, `prompt-issue.txt`, `prompt-triage.txt`, `prompt-map.txt`, `prompt-tests.txt` | the file-reading-tool and no-shell rule; `repo-files.txt` allowed where a copy can exist |
| `scripts/review.sh` | `compose_prompt` and `write_listing`; `run` calls both; header comment |
| `tests/fixtures/agy/stub-agy.sh` | `AGY_STUB_LIST`: a print run copies `./repo-files.txt` out |
| `tests/review.test.sh` | seven new cases on the `for c in …` line; one existing listing assertion gains `./repo-files.txt` |
| `tests/fixtures/agy/paths.sh`, `paths-result.txt` | the recorded real-agy procedure and its result (new) |
| `tests/fixtures/agy/README.md` | two table rows |
| `tests/agy-fixtures.test.sh` | pins the result file |
| `tests/review-docs.test.sh` | pins the new wording |
| `docs/review-engine.md`, `docs/troubleshooting.md` | what agy is told now |
| `changelog.d/372.md` | the changelog fragment (new) |

---

### Task 1: Every review prompt forbids shell commands

Runs in this checkout. Files: `tests/review.test.sh`, the six `lib/review/prompt-*.txt`.

**Interfaces.** Produces the fixed sentence `Read the files with your file-reading tool, and do not run shell commands.` in the four findings prompts and the map prompt, and `Read them with your file-reading tool, and do not run shell commands.` in the tests prompt. Later tasks rely on nothing else from it.

- [ ] **Step 1: Write the failing case** in `tests/review.test.sh`, after `run_disables_slash_commands_at_every_point`, and add its name to the `for c in …` list at the bottom:

```bash
every_review_prompt_forbids_shell_commands() {
    local f n=0
    for f in "$plugin_root"/lib/review/prompt-*.txt; do
        n=$((n + 1))
        assert_eq "tool ${f##*/}" 1 "$(grep -c 'with your file-reading tool' "$f")"
        assert_eq "no-shell ${f##*/}" 1 "$(grep -c 'do not run shell commands' "$f")"
    done
    assert_eq prompt-files 6 "$n"
    assert_eq wiki 1 "$(grep -c 'do not run shell commands' "$plugin_root/lib/wiki/prompt.txt")"
    # Where a repository copy can exist, the rule that limits reading allows its path list.
    for f in qc plan issue triage map; do
        assert_eq "list $f" 1 "$(grep -c 'repo-files\.txt' "$plugin_root/lib/review/prompt-$f.txt")"
    done
    assert_eq list-tests 0 "$(grep -c 'repo-files\.txt' "$plugin_root/lib/review/prompt-tests.txt" || true)"
}
```

- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh review` — expected: `FAIL: … tool prompt-issue.txt: want [1] got [0]` and the like.

- [ ] **Step 3: Edit the prompts.** Each replacement is exact text; nothing else in a file changes.
  - `prompt-qc.txt`, `prompt-plan.txt`, `prompt-issue.txt`, `prompt-triage.txt`: replace
    `Rules: this is a review only. Read only files under input/ (and under repo/ when that directory exists); read nothing else.`
    with
    `Rules: this is a review only. Read the files with your file-reading tool, and do not run shell commands. Read only the files under input/ (and, when the file repo-files.txt exists, that file and the files under repo/); read nothing else.`
  - `prompt-map.txt`: replace
    `Read only files under input/, repo/ and repos/; read nothing else.`
    with
    `Read the files with your file-reading tool, and do not run shell commands. Read only the file repo-files.txt and the files under input/, repo/ and repos/; read nothing else.`
  - `prompt-tests.txt`: replace
    `so read nothing but input/.`
    with
    `so read nothing but the files under input/. Read them with your file-reading tool, and do not run shell commands.`

- [ ] **Step 4: Run it and see it pass.** `bash tests/run.sh review` prints `all cases passed`.

- [ ] **Step 5: Commit** the seven files: `fix: tell agy in every review prompt to read with its file tool and run no shell command (#372)`.

**Proof of done:** `bash tests/run.sh review` prints `all cases passed` and exits 0, and `grep -c 'every_review_prompt_forbids_shell_commands' tests/review.test.sh` prints `2`.

### Task 2: The prompt names every input file

Runs in this checkout. Files: `tests/review.test.sh`, `scripts/review.sh`.

**Interfaces.**
- Produces in `scripts/review.sh`: `compose_prompt <prompt-file> <listing: yes|no> <base>...` — prints the prompt on stdout: the file's text, a blank line, the line `The input files, as paths relative to your working directory:`, then one line `input/<base>` per base name in the order given; with `yes`, one more line, exactly `The file repo-files.txt lists every file of the repository copy, one path per line, relative to your working directory. Read it first, then read the files you need by those paths.` Task 3 passes `yes`; this task always passes `no`.
- Produces in `tests/review.test.sh`: `prompt_of <log>` — prints the `--print=` argument the stub logged (it may span lines): the lines from the one starting `--print=` up to, not including, the line that is exactly `.` (the first line of the stub's `find` listing).

- [ ] **Step 1: Write the failing cases** after the Task 1 case, and add both names to the `for c in …` list:

```bash
# prompt_of <log>: the --print= argument the stub logged, which may span lines.
prompt_of() { awk '/^--print=/{p=1} /^\.$/{p=0} p' "$1"; }

run_names_the_input_files_in_the_prompt() {
    local repo work log out err point prompt
    for point in qc plan issue triage wiki map tests; do
        agy_repo '"repoContext":true'
        commit_file "$repo" README.md
        echo d > "$work/diff.patch"
        case "$point" in
            wiki) AGY_STUB_MODE=pages AGY_STUB_LOG=$log run_split "$repo" "$point" "$work/diff.patch" "$work/criteria.md" ;;
            map) AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" "$point" "$work/diff.patch" "$work/criteria.md" ;;
            tests) AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/tests-sample.json AGY_STUB_LOG=$log run_split "$repo" "$point" "$work/diff.patch" "$work/criteria.md" ;;
            *) AGY_STUB_MODE=record AGY_STUB_LOG=$log run_split "$repo" "$point" "$work/diff.patch" "$work/criteria.md" ;;
        esac
        assert_eq "exit $point" 0 "$rc"
        prompt=$(prompt_of "$log")
        # Argument order, not sorted: diff.patch was passed first.
        assert_eq "paths $point" $'The input files, as paths relative to your working directory:\ninput/diff.patch\ninput/criteria.md' \
            "$(grep -x -A2 'The input files, as paths relative to your working directory:' <<< "$prompt")"
        assert_eq "no-absolute $point" 0 "$(grep -c -e "$work" -e "$repo" -e "$(head -n1 "$log")" <<< "$prompt" || true)"
        # The path block follows the static text; it does not replace it.
        assert_eq "no-shell $point" 1 "$(grep -c 'do not run shell commands' <<< "$prompt")"
    done
}

run_sends_no_path_when_an_input_is_refused() {
    local repo work log
    repo_with_stub false
    echo fine > "$work/ok.txt"
    printf 'intro\n# Issue #312 — implement\nbody\n' > "$work/copy.txt"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/ok.txt" "$work/copy.txt"
    assert_eq exit 15 "$rc"
    assert_eq log "" "$(cat "$log")"
}
```

- [ ] **Step 2: Run them and see the first fail.** `bash tests/run.sh review` — expected: `FAIL: … paths qc: want [The input files, …] got []`. `run_sends_no_path_when_an_input_is_refused` passes already (the guard exists); it pins that this change does not move it.

- [ ] **Step 3: Implement `compose_prompt`** in `scripts/review.sh`, above `run`, with a comment in the file's style saying what it prints and that it names no path outside the scratch directory. In `run`, collect the inputs' base names in argument order while they are copied, and replace `"$flag_print=$(cat "$prompt_file")"` with `"$flag_print=$(compose_prompt "$prompt_file" no "${bases[@]}")"`. Add to the header comment's `run` paragraph: `the prompt ends with the path of every input (input/<name>)`.

- [ ] **Step 4: Run them and see them pass.** `bash tests/run.sh review` prints `all cases passed`. The existing prompt cases (`--print=You are a second reviewer of a change.` as a prefix) stay green because the static text still comes first.

- [ ] **Step 5: Commit** both files: `fix: name every input file's path in agy's prompt (#372)`.

**Proof of done:** `bash tests/run.sh review` prints `all cases passed` and exits 0, and `grep -c 'run_names_the_input_files_in_the_prompt' tests/review.test.sh` prints `2`.

### Task 3: The repository copy's paths in `repo-files.txt`

Runs in this checkout. Files: `tests/fixtures/agy/stub-agy.sh`, `tests/review.test.sh`, `scripts/review.sh`.

**Interfaces.**
- Consumes `compose_prompt … yes …` and `prompt_of` from Task 2.
- Produces in `scripts/review.sh`: `write_listing <scratch>` — writes `<scratch>/repo-files.txt`: the path of every regular file under `<scratch>/repo` and `<scratch>/repos` (whichever exist), relative to `<scratch>`, one per line, sorted with `LC_ALL=C sort`; a path that holds a control character (`[[:cntrl:]]`, a line break included) is left out. It lists with `find … -type f -print0`, so a name with a space or a line break is read whole. A `find` or `sort` that fails prints `codeo: cannot list the repository copy` on stderr and exits 1 (fail closed: agy is not started on a partial list).
- Produces in the stub: `AGY_STUB_LIST` — a file path; a print run copies `./repo-files.txt` there when it exists and removes that path when it does not.

- [ ] **Step 1: The stub hands the list out.** In `tests/fixtures/agy/stub-agy.sh`, directly below the `usage` branch, add the copy-or-remove described above, and one header comment line: `AGY_STUB_LIST  a file path; a print run copies ./repo-files.txt there when it exists and removes that path when it does not`.

- [ ] **Step 2: Write the failing cases** after the Task 2 cases, and add the four names to the `for c in …` list. `sibling_repo` (sets `sib`, a second repository with one committed `lib.txt`) and the `mapRepos` configuration are used as `map_manifest_lists_each_extra_repository` uses them.

```bash
run_repo_context_lists_the_copy_in_repo_files() {
    local repo work log out err list prompt
    agy_repo '"repoContext":true'
    list="$work/list"
    mkdir -p "$repo/src" "$repo/docs" "$repo/pkg/.codeo"
    echo a > "$repo/src/a.txt"
    echo b > "$repo/docs/a b.md"
    echo n > "$repo/src/new"$'\n'"line.txt"
    echo p > "$repo/src/plan.md"
    printf 'x\n# Issue #5 — qc\n' > "$repo/src/copy.txt"
    echo s > "$repo/pkg/.codeo/x.md"
    ln -s /etc/passwd "$repo/link"
    git -C "$repo" add -f .
    git -C "$repo" commit -q -m init
    AGY_STUB_MODE=record AGY_STUB_LOG=$log AGY_STUB_LIST=$list run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    # Sorted in the C locale; the space-named file is one line; the stripped files and the line-break name are absent.
    assert_eq list $'repo/docs/a b.md\nrepo/src/a.txt' "$(cat "$list")"
    prompt=$(prompt_of "$log")
    assert_eq names-the-list 1 "$(grep -c '^The file repo-files\.txt lists every file of the repository copy' <<< "$prompt")"
    assert_eq no-repo-path-in-prompt 0 "$(grep -c 'repo/src/a\.txt' <<< "$prompt" || true)"
    assert_eq no-absolute 0 "$(grep -c -e "$repo" -e "$work" -e "$(head -n1 "$log")" "$list" || true)"
}

map_lists_the_repository_and_each_extra_one() {
    local repo work log out err list sib name
    agy_repo
    sibling_repo
    name=$(basename "$sib")
    echo "# plan" > "$sib/plan.md"
    git -C "$sib" add plan.md
    git -C "$sib" commit -q -m dossier-named
    jq -n --arg b "$sib" '{agy: {command: "'"$stub"'", mapRepos: [$b]}}' > "$work/agy.json"
    repo=$(new_repo "$(cat "$work/agy.json")")
    commit_file "$repo" README.md
    list="$work/list"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log AGY_STUB_LIST=$list run_split "$repo" map "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq list "$(printf 'repo/README.md\nrepos/%s/lib.txt' "$name")" "$(cat "$list")"
    assert_eq no-absolute 0 "$(grep -c -e "$sib" -e "$repo" "$list" || true)"
}

run_without_a_copy_writes_no_list() {
    local repo work log out err list point
    for point in wiki tests; do
        agy_repo '"repoContext":true'
        commit_file "$repo" README.md
        list="$work/list"
        echo stale > "$list"
        case "$point" in
            wiki) AGY_STUB_MODE=pages AGY_STUB_LOG=$log AGY_STUB_LIST=$list run_split "$repo" wiki "$work/criteria.md" ;;
            tests) AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/tests-sample.json AGY_STUB_LOG=$log AGY_STUB_LIST=$list run_split "$repo" tests "$work/criteria.md" ;;
        esac
        assert_eq "exit $point" 0 "$rc"
        assert_eq "no-list $point" no "$([[ -e "$list" ]] && echo yes || echo no)"
        assert_eq "not-named $point" 0 "$(grep -c 'repo-files\.txt' <(prompt_of "$log") || true)"
    done
}

run_lists_a_large_repository_outside_the_prompt() {
    local repo work log out err list dir i
    agy_repo '"repoContext":true'
    list="$work/list"
    # 800 paths of about 200 bytes: more than one argument may hold (131072 bytes on Linux).
    dir=$repo/$(printf 'd%.0s' $(seq 100))
    mkdir "$dir"
    for i in $(seq 800); do
        echo x > "$dir/$(printf 'f%.0s' $(seq 85))-$i.txt"
    done
    git -C "$repo" add .
    git -C "$repo" commit -q -m many
    AGY_STUB_MODE=record AGY_STUB_LOG=$log AGY_STUB_LIST=$list run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq lines 800 "$(wc -l < "$list" | tr -d ' ')"
    [[ "$(wc -c < "$list")" -gt 131072 ]] || assert_eq list-bytes "more than 131072" "$(wc -c < "$list")"
    [[ "$(prompt_of "$log" | wc -c)" -lt 4096 ]] || assert_eq prompt-bytes "under 4096" "$(prompt_of "$log" | wc -c)"
}
```

- [ ] **Step 3: Run them and see them fail.** `bash tests/run.sh review` — expected: `FAIL: … run_repo_context_lists_the_copy_in_repo_files — list: want [repo/docs/a b.md…] got []` (the stub finds no `repo-files.txt`), and the same shape for the map and the large repository. `run_without_a_copy_writes_no_list` passes already and pins the rule.

- [ ] **Step 4: Implement `write_listing`** in `scripts/review.sh`, above `run`. In `run`, after the last `export_copy` and before the `manifest` branch, call `write_listing "$scratch"` when `repo_context` is true or `map_entries` is not empty, and pass `yes` to `compose_prompt` in that case. The manifest lines and the total are not touched. Extend the header comment's `run` paragraph: `and, when a repository copy is sent, the scratch directory holds repo-files.txt, the list of the copy's paths, which the prompt names`.

- [ ] **Step 5: Update the one existing assertion the new file moves.** In `run_repo_context_drops_symlinks_nested_codeo_and_dossiers` the expected listing becomes `$'./input\n./input/criteria.md\n./repo\n./repo-files.txt\n./repo/src\n./repo/src/keep.txt'` (the stub's `find . | sort` order; run it once and copy the order `sort` gives on this machine if it differs, since that test does not fix the locale). No other expectation may change; a manifest assertion that fails means Step 4 touched the manifest and is wrong.

- [ ] **Step 6: Run them and see them pass.** `bash tests/run.sh review` prints `all cases passed`; `shellcheck scripts/review.sh tests/review.test.sh tests/fixtures/agy/stub-agy.sh` prints nothing.

- [ ] **Step 7: Commit** the three files: `fix: list the repository copy's paths for agy in repo-files.txt (#372)`.

**Proof of done:** `bash tests/run.sh review` prints `all cases passed` and exits 0, and `grep -c 'run_lists_a_large_repository_outside_the_prompt' tests/review.test.sh` prints `2`.

### Task 4: A real agy run, recorded

Runs in this checkout, against the real `agy` in this container. Files: `tests/fixtures/agy/paths.sh` (new), `tests/fixtures/agy/paths-result.txt` (new, written by the procedure), `tests/fixtures/agy/README.md`, `tests/agy-fixtures.test.sh`.

**Interfaces.** Consumes the finished `scripts/review.sh` of Tasks 1–3. Produces `paths-result.txt`, one `key: value` line per fact, with these keys in this order: `agy-version`, `date`, then for each run `plan`, `repocontext`, `map` the three keys `<run>-exit`, `<run>-structured-output` (`yes` or `no`), `<run>-denied-actions` (a count), and last `map-cites-extra-repository` (`yes` or `no`).

- [ ] **Step 1: Write the pins first** in `tests/agy-fixtures.test.sh`, beside the `shapes` checks and in their form: `paths.sh` exists and passes `bash -n`; `README.md` has a row for `paths.sh` ending `synthetic` and one for `paths-result.txt` ending `real`; `paths-result.txt` has, as whole lines, `plan-exit: 0`, `plan-structured-output: yes`, `plan-denied-actions: 0`, the same three for `repocontext-` and `map-`, and `map-cites-extra-repository: yes`; it holds no `/home/`, `/Users/`, `/var/folders/` or `/tmp/` path.

- [ ] **Step 2: Run them and see them fail.** `bash tests/run.sh agy-fixtures` — expected: `FAIL … paths.sh` (the file does not exist).

- [ ] **Step 3: Write `tests/fixtures/agy/paths.sh`,** in the form of `shapes.sh` (same header comment style, the same `timeout`/`jq`/`agy` and `agy usage` preconditions with their messages, a `mktemp -d` work directory removed on exit, the result written through `sed -e "s#$HOME#<home>#g"`). Its header says: not run by the suite; needs a signed-in agy; sends three reviews of invented content to Google, nothing from this repository. What it does:
  - Makes `$work/main`, a git repository with committed `scripts/hello.sh`, `tests/run.sh` and `docs/a b.md` (invented one-line files) and an uncommitted `.codeo/config.json` holding `schema`, `repo`, `baseBranch` as `tests/review.test.sh`'s `new_repo` writes them plus `review.agy.command`; and `$work/extra`, a second git repository with a committed `lib/util.sh`.
  - `review.agy.command` is `$work/agy-tee.sh`, a two-line wrapper: `agy "$@" | tee "$(dirname "$0")/raw.json"` under `set -o pipefail`, so agy's whole JSON answer can be read after `review.sh` has printed only `structured_output`.
  - Writes invented inputs to `$work/in`: `criteria.md` (one criterion: `scripts/hello.sh` prints hello), `draft.md` (a three-step plan for it), `diff.patch` (a four-line diff adding the script), `task.md` (`Map this project for someone adding a second script.`).
  - Runs, each from `$work/main` with `CODEO_PROJECT_ROOT`, `CODEO_STATE_DIR` and `CLAUDE_PROJECT_DIR` unset: `plan` — `review.sh run plan draft.md criteria.md` with `repoContext` absent; `repocontext` — `review.sh run qc criteria.md diff.patch` with `review.agy.repoContext` true; `map` — `review.sh run map task.md` with `review.agy.mapRepos` `["$work/extra"]`. After each it records the exit code, whether stdout is a JSON object with a `summary` string, and `jq '(.denied_actions // []) | length'` of `raw.json` (the count is `unknown` when `raw.json` is not JSON).
  - `map-cites-extra-repository` is `yes` when the map string contains `repos/extra/`.

- [ ] **Step 4: Run the procedure.** `bash tests/fixtures/agy/paths.sh` (up to about ten minutes for each of the three runs; run it in the background and wait for it to end). It writes `paths-result.txt`. The result file is only ever written by the procedure: never by hand, and never edited. If `agy usage` fails, stop and ask the engineer to sign in (`agy` once in a terminal of this container), then run it again. If a run records a non-zero exit, `no`, or a denied action, stop and report the whole result file to the engineer: that is a finding about Tasks 1–3, not something to retry until it passes.

- [ ] **Step 5: Add the two README rows** to the table in `tests/fixtures/agy/README.md`, after the `shapes-result.txt` row: `paths.sh` — `the procedure that checks a real agy, told the staged paths, reviews at plan, with repoContext and at map without a denied shell command` — `synthetic`; `paths-result.txt` — `its recorded result: the agy version and, per run, the exit code, whether a structured answer came back and the number of denied actions` — `real`.

- [ ] **Step 6: Run the pins and see them pass.** `bash tests/run.sh agy-fixtures` prints `all cases passed`.

- [ ] **Step 7: Commit** the four files: `test: record a real agy reviewing with the staged paths named (#372)`.

**Proof of done:** `bash tests/run.sh agy-fixtures` prints `all cases passed` and exits 0, and `grep -c -x -e 'plan-exit: 0' -e 'repocontext-exit: 0' -e 'map-exit: 0' tests/fixtures/agy/paths-result.txt` prints `3`.

### Task 5: The reference pages say what agy is told

Runs in this checkout. Files: `tests/review-docs.test.sh`, `docs/review-engine.md`, `docs/troubleshooting.md`, `changelog.d/372.md` (new).

- [ ] **Step 1: Write the failing pins** in `tests/review-docs.test.sh`, as a new function `paths` called where the others are, with a line for it in the header comment (`paths  review-engine.md says the prompt names the input paths and repo-files.txt lists the copy; troubleshooting.md names the denied shell command`):
  - the `## What agy receives` section of `docs/review-engine.md` contains `do not run shell commands` and `input/<name>`;
  - the `## The scratch directory and repoContext` section contains `repo-files.txt`;
  - the `## The manifest` section contains `repo-files.txt`;
  - the unusable-output entry of `docs/troubleshooting.md` (from its `**agy did not run: unusable output.**` line to the next blank-line-separated `**` entry) contains `shell command`.

- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh review-docs` — expected: `FAIL paths: …`.

- [ ] **Step 3: Edit `docs/review-engine.md`.** Describe what the system does; the why stays in this plan.
  - **What agy receives**, in the paragraph that begins `Except for the two roles above`: add that every prompt tells agy to read files with its file-reading tool and `do not run shell commands`, because agy's headless plan mode denies a command and ends the turn with no answer; and that the helper ends the prompt with the path of every input, `input/<name>`, one per line, since agy can read a file by path but cannot list a directory.
  - **The scratch directory and repoContext**, in the paragraph that begins `With review.agy.repoContext set to true`: add that the directory then also holds `repo-files.txt`, the path of every file in the copy (`repo/…`, and `repos/<name>/…` at the map point), one per line, sorted; that the prompt names that file and not the paths, so a large repository does not make the prompt too long; that a path with a control character is left out of the list; and that no path in the prompt or the list is absolute.
  - **The manifest**, after the sentence about the `map` manifest: add that `repo-files.txt` is not a manifest line and adds nothing to the total, because it holds only the paths of files the manifest already counts.
  - In the first sequence diagram (`participant R as scripts/review.sh`), change the message from `R` to agy that starts the run so its label says the prompt carries the input paths (keep the diagram's existing wording style; no new participant).

- [ ] **Step 4: Edit `docs/troubleshooting.md`,** the unusable-output entry. Append to **Cause**: `; or agy ended its turn with no answer because it tried a shell command, which its plan mode denies when no one can be asked`. Append to **Fix**, before `See`: `The prompts tell agy to run no shell command and name every file to read; an empty answer after that is agy's own, and a retry is the remedy.`

- [ ] **Step 5: Write `changelog.d/372.md`:**

```text
Config schema: unchanged
Shared state: unchanged
Safe to bump mid-workflow: yes

- A review through agy no longer fails with "unusable output" because agy began by listing its directory with a shell command, which its plan mode denies: every review prompt now tells agy to read with its file tool and run no shell command, the prompt names every input file's path, and a repository copy's paths are listed in `repo-files.txt` beside it (#372).
```

- [ ] **Step 6: Run everything.** `bash tests/run.sh` prints `all cases passed`; `shellcheck scripts/review.sh tests/review.test.sh tests/review-docs.test.sh tests/agy-fixtures.test.sh tests/fixtures/agy/stub-agy.sh tests/fixtures/agy/paths.sh` prints nothing and exits 0.

- [ ] **Step 7: Commit** the four files: `docs: say what agy is told about the staged files (#372)`.

**Proof of done:** `bash tests/run.sh` prints `all cases passed` and exits 0, and the `shellcheck` command of Step 6 prints nothing and exits 0.

## Acceptance criteria → tasks

| Criterion | Task | Proved by |
|---|---|---|
| Every prompt under `lib/review/prompt-*.txt` tells agy to use its file-reading tool and not run shell commands | 1 | `every_review_prompt_forbids_shell_commands` |
| `run` supplies the exact relative paths of all staged files in `input/`, and under `repo/` and `repos/<name>/` when exported, without an absolute path | 2, 3 | `run_names_the_input_files_in_the_prompt`, `run_repo_context_lists_the_copy_in_repo_files`, `map_lists_the_repository_and_each_extra_one` |
| Stub tests verify the listing for `input/`, `repoContext` and `map` with `mapRepos`, and that stripped and refused files are absent | 2, 3 | the three cases above, `run_sends_no_path_when_an_input_is_refused`, `run_without_a_copy_writes_no_list` |
| A real signed-in run at `plan` and at least one `repoContext`/`map` run exits 0 with valid `structured_output` and no `denied_actions` | 4 | `paths-result.txt`, pinned by `tests/agy-fixtures.test.sh` |
| The repository listing scales without hitting `ARG_MAX` (requirement) | 3 | `run_lists_a_large_repository_outside_the_prompt` |
| Guards, scratch isolation, manifest output and dossier stripping stay intact (requirement) | 2, 3 | the existing cases of `tests/review.test.sh`, unchanged but for one listing line |
