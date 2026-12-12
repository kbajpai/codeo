# Strip host credentials from agy's environment and disable slash commands — Implementation Plan (#357)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The `agy` process that `review.sh run` and `review.sh status` start sees no `CODEO_*`, `CLAUDE_*` or `ANTHROPIC_*` variable and none of the four GitHub token variables, still sees everything else, and every `run` passes `--disable-slash-commands`.

**Architecture:** Today `run` builds its `env -u …` list inline (`scripts/review.sh:633-640`, `CODEO_*` and `OLDPWD` only) and `status` calls `"$command" usage` with the caller's whole environment (`scripts/review.sh:129`). One function, `agy_env_strip`, becomes the only place that decides what agy is not handed; both call sites start agy through `env "${agy_strip[@]}"`. The flag is one more fixed element of `run`'s argument list, next to `--mode plan`. It is a named strip, not an allow-list (intake Q1): what is not named still reaches agy.

```mermaid
flowchart LR
    S[session environment] --> F[agy_env_strip]
    F -->|"-u CODEO_* CLAUDE_* ANTHROPIC_*<br/>-u GH_TOKEN GITHUB_TOKEN<br/>-u GH_ENTERPRISE_TOKEN GITHUB_ENTERPRISE_TOKEN<br/>-u OLDPWD"| E["env ${agy_strip[@]}"]
    E --> R["run: agy --mode plan --disable-slash-commands --print=…"]
    E --> U["status: timeout 20 agy usage"]
    S -. "HOME, PATH, every other variable" .-> E
```

**Tech Stack:** Bash (`compgen -e`, `env -u`), the repository's `shell` suite (`tests/review.test.sh`, `tests/review-docs.test.sh`, the stub `tests/fixtures/agy/stub-agy.sh`), `shellcheck`.

**Spec:** none — a small hardening change; the reasoning is in this header and in `.codeo/357/plan.md`. The standing reference, `docs/review-engine.md`, is updated by Task 3.

**Decisions.** Named strip, three prefixes plus four exact names (intake Q1, the issue's first criterion). `OLDPWD` stays in the strip for both call sites. One helper, so `run` and `status` cannot drift. Rejected: a strict allow-list (out of scope in the issue; it risks dropping a variable agy's sign-in or networking needs, and #342 may make it moot); stripping in `status` by a second inline loop (two lists to keep equal); a config key for extra names (nobody asked; YAGNI).

## Global Constraints

- **Invariants:** none configured for this project (`.invariants` is absent), so there is no document to check against.
- **The strip set, exactly.** Every exported variable whose name starts with `CODEO_`, `CLAUDE_` or `ANTHROPIC_`; the exact names `GH_TOKEN`, `GITHUB_TOKEN`, `GH_ENTERPRISE_TOKEN`, `GITHUB_ENTERPRISE_TOKEN`; and `OLDPWD`. Nothing else: `HOME`, `PATH`, `CLAUDECODE` (no underscore), `GH_TOKEN_EXTRA` and any unrelated variable still reach agy.
- **Only agy's environment changes.** `review.sh` itself still reads `CODEO_*` (`CODEO_REVIEW_TIMEOUT_GRACE`, `CODEO_PLUGIN_ROOT` through `lib/env.sh`); nothing is `unset` in the script's own shell.
- **`status` keeps its contract:** always exit 0, the same four lines, the probe still `usage` under `timeout 20`; a missing `timeout` still reads `sign-in=unknown` (`env` exits 127 for a command it cannot find, as bash does). The `status` timeout bug is #355 and is not touched.
- **`run` keeps its contract:** same exit codes, same manifest lines, same stdout. `--disable-slash-commands` is passed exactly once on every `run` at every point (qc, plan, issue, triage, wiki, map, tests) and never by `manifest` (which calls no agy).
- **Out of scope** (from the issue): an allow-list, kernel-enforced confinement (#342), the `brain/` cleanup race and `conversations/*.db`, #355. Also not changed: `status` still runs agy in the caller's working directory.
- **Suite stays green on every commit:** a failing test is committed together with the code that makes it pass.
- **Environment.** No shared environment is configured, so no task needs a lease and every task is proved in this checkout. No task runs on the engineer's host. There is no wiki module: no wiki page changes.
- **Documentation moved by the change** (Task 3): `docs/review-engine.md` (the flow diagram, the scratch directory section, Privacy, and two Limits bullets including line 215) and the changelog fragment `changelog.d/357.md`. `tests/review-docs.test.sh` pins the old wording (`inherits the session`) and changes with it.
- **Proof of done** for every task is a command of the `shell` suite. The suite has no `filter`; its `test` command is `bash tests/run.sh`, whose optional pattern argument runs only the test files whose name contains it (`bash tests/run.sh review` runs `review.test.sh`, `review-docs.test.sh` and `review-wiki.test.sh`). The full `bash tests/run.sh` and `shellcheck` close Task 3.

## Review Focus

Inputs the criteria imply but do not spell out; each has its assertion in the task named.

- A stripped variable that is exported **empty** (`GH_TOKEN=`): its name is still absent from agy's environment (Task 1).
- A **lookalike name** that must survive: `CLAUDECODE=1` and `GH_TOKEN_EXTRA=keep` are still visible, so the prefixes need their underscore and the token names are exact (Task 1).
- The **value**, not only the name: no line of agy's environment holds one of the secret values or the repository's path under another name the helper set (Task 1 asserts the values are absent from the whole dump).
- A caller with **none** of the variables set: `env -u` of an unset name is not an error, and `run` and `status` behave as today (the existing cases cover it; they must stay green in Task 1).
- `manifest` never starts agy, so it has nothing to strip and passes no flag (existing `manifest_never_calls_agy_and_prints_what_run_prints` stays green in Task 2).

## File Structure

| Path | Change |
|---|---|
| `scripts/review.sh` | `agy_env_strip` and the global `agy_strip`; `status` and `run` start agy through it; `flag_disable_slash`; header comment |
| `tests/fixtures/agy/stub-agy.sh` | `AGY_STUB_ENV_DUMP` is written on every call, the `usage` probe included |
| `tests/review.test.sh` | three new cases, added to the list on the `for c in …` line |
| `tests/review-docs.test.sh` | pins the new Limits wording instead of `inherits the session` |
| `docs/review-engine.md` | flow diagram, scratch directory, Privacy, Limits |
| `changelog.d/357.md` | the changelog fragment |

---

### Task 1: One strip helper for `run` and `status`

Runs in this checkout. Files: `tests/fixtures/agy/stub-agy.sh`, `tests/review.test.sh`, `scripts/review.sh`.

**Interfaces.** Produces `agy_env_strip` (no arguments, no output; fills the global array `agy_strip` with `env`'s `-u NAME` arguments) in `scripts/review.sh`. Task 2 and Task 3 rely only on its behaviour.

- [ ] **Step 1: The stub dumps on every call.** In `tests/fixtures/agy/stub-agy.sh` move the line `[[ -z "${AGY_STUB_ENV_DUMP:-}" ]] || env > "$AGY_STUB_ENV_DUMP"` from below the `usage` branch to directly above the `AGY_STUB_EXIT_ALL` line, and change its header comment to `AGY_STUB_ENV_DUMP  a file path; every call (the usage probe included) writes its whole environment there, one NAME=value per line`.

- [ ] **Step 2: Write the failing cases** in `tests/review.test.sh`, after `status_never_exits_non_zero`, and add both names to the `for c in …` list at the bottom. A shared helper keeps the two cases equal:

```bash
# with_host_credentials <command>...: run the command with every variable agy must not see, and three it must.
with_host_credentials() {
    CLAUDE_PROJECT_DIR=/secret/project CLAUDE_PLUGIN_ROOT=/secret/plugin ANTHROPIC_API_KEY=sk-secret-anthropic \
        GH_TOKEN=secret-gh GITHUB_TOKEN=secret-github GH_ENTERPRISE_TOKEN=secret-ghe GITHUB_ENTERPRISE_TOKEN=secret-ghes \
        CODEO_PROJECT_ROOT=/secret/root CLAUDE_EMPTY='' \
        CLAUDECODE=1 GH_TOKEN_EXTRA=keep KEEP_ME=kept "$@"
}

# assert_agy_env <dump>: the dump holds none of the stripped names or their values, and still holds the rest.
assert_agy_env() {
    local dump=$1
    assert_eq dumped yes "$([[ -s "$dump" ]] && echo yes || echo no)"
    assert_eq no-stripped-name "" "$(grep -E '^(CODEO_|CLAUDE_|ANTHROPIC_)|^(GH_TOKEN|GITHUB_TOKEN|GH_ENTERPRISE_TOKEN|GITHUB_ENTERPRISE_TOKEN)=' "$dump" || true)"
    assert_eq no-secret-value "" "$(grep -e secret -e /secret/ "$dump" || true)"
    assert_eq home "HOME=$HOME" "$(grep '^HOME=' "$dump")"
    assert_eq path "PATH=$PATH" "$(grep '^PATH=' "$dump")"
    assert_eq unrelated "KEEP_ME=kept" "$(grep '^KEEP_ME=' "$dump")"
    assert_eq lookalikes $'CLAUDECODE=1\nGH_TOKEN_EXTRA=keep' "$(grep -E '^(CLAUDECODE|GH_TOKEN_EXTRA)=' "$dump" | sort)"
}

run_strips_host_credentials_from_agys_environment() {
    local repo work log out err
    agy_repo
    AGY_STUB_MODE=ok AGY_STUB_ENV_DUMP="$work/env" with_host_credentials run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_agy_env "$work/env"
}

status_strips_host_credentials_from_agys_environment() {
    local repo work log out
    agy_repo
    AGY_STUB_MODE=ok AGY_STUB_ENV_DUMP="$work/env" with_host_credentials run_status "$repo"
    assert_eq exit 0 "$rc"
    assert_eq signed-in 1 "$(grep -cx 'sign-in=yes' <<< "$out")"
    assert_agy_env "$work/env"
}
```

  A `VAR=value` prefix on a function call is exported to the commands the function runs (the file's existing `AGY_STUB_MODE=… run_split` calls rely on it), and that holds through `with_host_credentials`' own `"$@"`.

- [ ] **Step 3: Run, expect failure.** `bash tests/review.test.sh` — expected: `FAIL: run_strips_host_credentials_from_agys_environment — no-stripped-name` (the dump lists `CLAUDE_PROJECT_DIR=…`, `ANTHROPIC_API_KEY=…` and the token variables) and `FAIL: status_strips_host_credentials_from_agys_environment — no-stripped-name` (there the dump also lists `CODEO_PROJECT_ROOT`).

- [ ] **Step 4: The helper.** In `scripts/review.sh`, above `status()`:

```bash
# agy_env_strip: fill agy_strip with env's -u arguments for everything agy is not handed. agy is not confined, so this
# is the one list of what its environment never names: codeo's own variables (CODEO_PROJECT_ROOT and CODEO_STATE_DIR hold
# the repository's absolute path), the session's (CLAUDE_PROJECT_DIR does too), Anthropic's and GitHub's credentials, and
# OLDPWD (the directory a call started in, which run's cd sets). A named strip, not an allow-list: nothing else is removed.
agy_strip=()
agy_env_strip() {
    agy_strip=(-u OLDPWD -u GH_TOKEN -u GITHUB_TOKEN -u GH_ENTERPRISE_TOKEN -u GITHUB_ENTERPRISE_TOKEN)
    local var
    while IFS= read -r var; do
        case "$var" in
            CODEO_* | CLAUDE_* | ANTHROPIC_*) agy_strip+=(-u "$var") ;;
        esac
    done < <(compgen -e)
}
```

- [ ] **Step 5: Both call sites.** In `status`, call `agy_env_strip` and make the probe `env "${agy_strip[@]}" timeout 20 "$command" usage > /dev/null 2>&1 < /dev/null || rc=$?`. In `run`, replace the comment, the `local -a strip`, the `local var` and the `while` loop at lines 633-639 with one `agy_env_strip` call, and use `"${agy_strip[@]}"` where the launch line has `"${strip[@]}"`. Update the `status` comment above the function to say the probe runs with the same stripped environment as a review.

- [ ] **Step 6: Run, expect pass.** `bash tests/run.sh review` — expected: `all cases passed` (the existing `agy_environment_holds_no_codeo_variable_and_no_repo_path` in `review-wiki.test.sh` and `run_works_without_timeout_and_never_calls_it_not_installed` included). Then `shellcheck scripts/review.sh tests/review.test.sh tests/fixtures/agy/stub-agy.sh` — expected: no output.

- [ ] **Step 7: Commit** `feat: strip host credentials from agy's environment in review.sh run and status (#357)` — the three files, staged by name.

**Proof of done:** `bash tests/run.sh review` prints `all cases passed` and exits 0, with the two new case names present on the `for c in` line of `tests/review.test.sh` (`grep -c 'strips_host_credentials_from_agys_environment' tests/review.test.sh` prints at least `4`).

### Task 2: `--disable-slash-commands` on every `run`

Runs in this checkout. Files: `tests/review.test.sh`, `scripts/review.sh`.

**Interfaces.** Consumes nothing from Task 1. Produces `flag_disable_slash=--disable-slash-commands` beside the other `flag_*` names.

- [ ] **Step 1: Write the failing case** in `tests/review.test.sh`, after `run_passes_agy_the_plan_mode`, and add its name to the `for c in …` list:

```bash
run_disables_slash_commands_at_every_point() {
    local repo work log out err point
    for point in qc plan issue triage wiki map tests; do
        agy_repo
        commit_file "$repo" README.md
        case "$point" in
            wiki) AGY_STUB_MODE=pages AGY_STUB_LOG=$log run_split "$repo" "$point" "$work/criteria.md" ;;
            map) AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" "$point" "$work/criteria.md" ;;
            tests) AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/tests-sample.json AGY_STUB_LOG=$log run_split "$repo" "$point" "$work/criteria.md" ;;
            *) AGY_STUB_MODE=record AGY_STUB_LOG=$log run_split "$repo" "$point" "$work/criteria.md" ;;
        esac
        assert_eq "exit $point" 0 "$rc"
        assert_eq "flag once $point" 1 "$(grep -cx -e '--disable-slash-commands' "$log")"
    done
}
```

  (`commit_file`, `agy_repo`, `run_split` and `fixtures` already exist in the file; `map` needs one commit to export.)

- [ ] **Step 2: Run, expect failure.** `bash tests/review.test.sh` — expected: seven `FAIL: run_disables_slash_commands_at_every_point — flag once <point>: want [1] got [0]` lines and no other failure.

- [ ] **Step 3: The flag.** In `scripts/review.sh` add `flag_disable_slash=--disable-slash-commands` after `flag_mode=--mode`, extend the comment above the flag names to say `help.txt` lists it ("Disable slash command and skill expansion in print mode"), and build the list as `argv=("$flag_output_format" json "$flag_json_schema" "$(jq -c . "$schema_file")" "$flag_mode" plan "$flag_disable_slash")`. In the header comment's `review.sh run` entry, after "agy runs in its plan mode (--mode plan)", add "with slash commands disabled (--disable-slash-commands)".

- [ ] **Step 4: Run, expect pass.** `bash tests/run.sh review` — expected: `all cases passed`. `shellcheck scripts/review.sh tests/review.test.sh` — expected: no output.

- [ ] **Step 5: Commit** `feat: pass --disable-slash-commands on every agy review run (#357)`.

**Proof of done:** `bash tests/run.sh review` prints `all cases passed` and exits 0, and `grep -c 'run_disables_slash_commands_at_every_point' tests/review.test.sh` prints `2`.

### Task 3: The reference doc says what agy is handed now

Runs in this checkout. Files: `tests/review-docs.test.sh`, `docs/review-engine.md`, `changelog.d/357.md`. Documentation task; the *why* stays in this plan.

- [ ] **Step 1: Pin the new wording first.** In `tests/review-docs.test.sh`, in `privacy()`, replace the line that requires `inherits the session` with:

```bash
    if grep -qF 'inherits the session' "$page"; then fail limits "$page still says agy inherits the session's environment variables"; fi
    local limits_env
    limits_env=$(awk '/^## Limits/{f=1;next}/^## /{f=0}f' "$page")
    for want in '`CODEO_*`, `CLAUDE_*` and `ANTHROPIC_*`' '`GH_TOKEN`, `GITHUB_TOKEN`, `GH_ENTERPRISE_TOKEN` and `GITHUB_ENTERPRISE_TOKEN`' 'not an allow-list' '`review.sh status`' '`--disable-slash-commands`'; do
        grep -qF -- "$want" <<< "$limits_env" || fail limits "the Limits section does not say [$want]"
    done
    grep -qF -- '--disable-slash-commands' <(awk '/^## The flow/{f=1;next}/^## /{f=0}f' "$page") || fail limits "the flow diagram does not show --disable-slash-commands"
```

  (declare `want` with the function's other locals if it is not already one.)

- [ ] **Step 2: Run, expect failure.** `bash tests/review-docs.test.sh` — expected: `FAIL limits: docs/review-engine.md still says agy inherits the session's environment variables` and the six `does not say` / `does not show` lines.

- [ ] **Step 3: `docs/review-engine.md`.** Four edits, in the page's own voice (one-line bullets, no em-dash asides):
  - **The flow** (the sequence diagram, line 42): the message reads `agy --mode plan --disable-slash-commands --print=… (cwd = scratch directory, environment stripped)`.
  - **The scratch directory and repoContext**, end of the first paragraph: one sentence saying agy is started without the `CODEO_*`, `CLAUDE_*` and `ANTHROPIC_*` variables, the four GitHub token variables and `OLDPWD`, with a link to Limits.
  - **Privacy**, second paragraph: one sentence saying the named variables are removed from agy's environment at `run` and `status`, and that this does not change what agy can read as the same user.
  - **Limits.** In the first bullet (plan mode), add: `review.sh run` also always passes `--disable-slash-commands`, so slash-like text in a diff or a draft is not expanded as a command or a skill in print mode; like the mode, it is the CLI's own switch and codeo cannot verify it. Replace the bullet at line 215 with:

    > - **agy's environment is the session's, minus named variables.** `review.sh run` and `review.sh status` start agy without every `CODEO_*`, `CLAUDE_*` and `ANTHROPIC_*` variable, without `GH_TOKEN`, `GITHUB_TOKEN`, `GH_ENTERPRISE_TOKEN` and `GITHUB_ENTERPRISE_TOKEN`, and without `OLDPWD`, so agy is not handed those credentials, or the repository's path, that way. It is a named strip, not an allow-list: every other variable the session exports reaches agy, a credential under another name included. agy runs as the same user, so it can still read the files such tokens are kept in (`~/.config/gh`, for one); see the bullet above.

- [ ] **Step 4: The changelog fragment** `changelog.d/357.md`, in the form of `changelog.d/351.md`:

```markdown
Safe to bump mid-workflow: yes

- `review.sh run` and `review.sh status` start agy without the `CODEO_*`, `CLAUDE_*` and `ANTHROPIC_*` variables and the GitHub token variables (`GH_TOKEN`, `GITHUB_TOKEN`, `GH_ENTERPRISE_TOKEN`, `GITHUB_ENTERPRISE_TOKEN`) (#357).
- Every agy review run passes `--disable-slash-commands` (#357).
```

- [ ] **Step 5: Run everything.** `bash tests/run.sh` — expected: `all cases passed`. `shellcheck scripts/review.sh tests/review.test.sh tests/review-docs.test.sh tests/fixtures/agy/stub-agy.sh` — expected: no output. A failure in a file this plan does not touch (a docs or changelog guard, say) is fixed here only if this change caused it; otherwise it is reported, not patched.

- [ ] **Step 6: Commit** `docs: agy's stripped environment and --disable-slash-commands in the review engine reference (#357)`.

**Proof of done:** `bash tests/run.sh` prints `all cases passed` and exits 0, and the `shellcheck` command of Step 5 prints nothing and exits 0.

## Acceptance criteria → tasks

| Criterion | Where |
|---|---|
| None of the eight variables visible in `run` or `status` | Task 1, both new cases |
| `HOME`, `PATH` and an unrelated variable still visible | Task 1, `assert_agy_env` |
| `--disable-slash-commands` on every `run` | Task 2 |
| `docs/review-engine.md` including Limits line 215 | Task 3 |
| Existing review tests pass and the tests pin both changes | Tasks 1-2 |
| `bash tests/run.sh` passes and `shellcheck` is clean | Task 3, Step 5 |
