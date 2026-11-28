# Deterministic shell tests Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `bash tests/run.sh` stops failing for reasons the change under test did not cause: no `producer | grep -q` assertion under `pipefail`, a `live.test.sh` simultaneous-beats case that cannot fail on its own helper, and a sandbox test that ignores the machine's global git config.

**Architecture:** Three independent fixes in `tests/` only. (1) Every `| grep -q` pipeline in the suite (41 lines, 9 files) becomes `grep -q … <(producer)` or a here-string, and a new `tests/pipefail-safe.test.sh` fails when one comes back; it starts with an allowlist of the unfixed files so every commit stays green, and each fix task removes its file from the list. (2) `tests/live.test.sh` allocates each backgrounded beat's commit date in the parent shell instead of both beats racing on one counter file, and the assertion prints what it needs when it does fail. (3) `tests/sandbox.test.sh` isolates itself from the machine's global, system and XDG git config once at the top.

**Tech Stack:** bash, git, the `shell` suite (`bash tests/run.sh`), Markdown.

**Spec:** issue #220 and `.codeo/220/init.md` → Outcome (acceptance criteria verbatim); the answers to `.codeo/220/plan.md` Q1-Q6. No separate reference doc: nothing here outlives the plan except the rule, which `CONTRIBUTING.md` carries (Task 7).

## Why the pipe fails

```mermaid
sequenceDiagram
    participant P as producer (awk / grep -A3 / printf)
    participant G as grep -q
    P->>G: write 1 (first 4 KB)
    G-->>G: match found, exit 0
    P->>G: write 2 (the rest)
    Note over P: SIGPIPE, status 141
    Note over P,G: pipefail makes the pipeline 141 although the line was found
```

`<(producer)` takes the producer out of the pipeline's status, which is the whole fix: `grep -q` still exits at its first match, and nobody counts the producer's death.

## Global Constraints

- Nothing under `scripts/`, `lib/`, `hooks/`, `skills/`, `templates/` or `.github/` changes (issue's Out of Scope: the scripts under test and the CI configuration).
- Every commit leaves `bash tests/run.sh` green: the guard's `pending` list is what makes the per-file tasks independent.
- The rewrite is behaviour-preserving except in one way, on purpose: a producer's own failure no longer fails the assertion. Where an assertion relied on that (none is expected), keep it with an explicit `|| fail`.
- `printf '%s\n' "$v" | grep -q X` becomes `grep -q X <<<"$v"` (same bytes: here-strings add one newline); other producers become `<(producer)`; `producer | grep A | grep -q B` becomes `grep -q B <(producer | grep A)`.
- **Order and leases.** No shared environment is configured and no task needs a lease, so every task is proved in this checkout and none carries `Needs lease:` or `Runs on:`. The exclusive resource `skill` is taken for `skill:close` and `skill:init` (Task 4 edits `tests/close-skill.test.sh` and `tests/init-skill.test.sh`, which match `tests/*-skill.test.sh`).
- **Overlaps (answered, Q5/Q6).** #227 also edits `tests/devcontainer.test.sh` and runs `tests/cmd-mode.test.sh`; #193 edits `tests/install.test.sh:518-524` and `tests/readme.test.sh`. This plan changes other lines of the first three and nothing in the last; whichever merges second rebases. Footprint `sequenced:` records both as `beside`.
- **Documentation.** One page moves: `CONTRIBUTING.md`, `## Tests` (Task 7). No page under `docs/` or the README names these tests' conventions (`grep -rn 'pipefail\|SIGPIPE' docs/*.md README.md CONTRIBUTING.md` prints nothing before the change), and no wiki module is configured.
- No invariants document is configured.
- Early-exit consumers other than `grep -q` (`head`, `grep -m`), per Q1: audited in Task 5, converted only where the producer can write more than one 4 KB chunk and the pipeline's status is tested.

## Review Focus

- A converted line whose producer is a shell function that runs a stub (`cm_calls`, `cm_all`): `<(cm_calls)` runs it in a subshell, so it must not depend on variables the function sets and the parent reads afterwards (none does; check).
- A `grep -q` inside a generated stub script (`tests/devcontainer.test.sh:1979`, in an unquoted heredoc): the `\$` and `\\0` escaping must survive.
- The guard's regex flagging `||` as a pipe, or a `# comment`, or a pattern inside a quoted message: self-checked in Task 1.
- The sandbox isolation hiding a config the existing cases need (`GIT_CONFIG_GLOBAL=/dev/null bash tests/run.sh` already passes in a clean clone, `.codeo/done/213/qc.md`, so none is expected).
- `live.test.sh` cases other than the simultaneous-beats one that background `live` (`concurrent_forced_beats_do_not_share_a_message_file` and the two-checkout loop): same helper, same fix.

## File Structure

| File | Change |
|---|---|
| `tests/pipefail-safe.test.sh` | new: the guard, with `pipefail_hits`, a self-check and a `pending` allowlist that ends empty |
| `tests/cmd-mode.test.sh` (13), `tests/devcontainer.test.sh` (15), `tests/close-skill.test.sh` (6), `tests/role-guard.test.sh` (1), `tests/init-skill.test.sh` (1), `tests/codeo-command.test.sh` (2), `tests/example.test.sh` (1), `tests/install.test.sh` (1), `tests/sync-main.test.sh` (1) | the 41 `| grep -q` lines |
| `tests/live.test.sh` | `next_n`, `live_as`, the simultaneous-beats case, its diagnostics |
| `tests/sandbox.test.sh` | `isolate_git_config`, one new case |
| `CONTRIBUTING.md` | `## Tests`: the rule and the isolation |
| `changelog.d/220.md` | the fragment |

---

### Task 1: The guard, with every unfixed file on its allowlist

**Files:**
- Create: `tests/pipefail-safe.test.sh`

**Interfaces:**
- Produces: `pipefail_hits <file>` prints `<line>:<text>` for each non-comment statement of `<file>` whose pipeline ends in `grep` with a quiet flag (`-q`, any flag cluster containing `q`, `--quiet`, `--silent`), on one line or across a line that ends in `|` or `| \`; always exits 0. `pending=(…)` is an array of test basenames not yet fixed; Tasks 2-5 each delete their entries and Task 5 deletes the array.

- [ ] **Step 1: Write the test.** Header comment in the style of `tests/role-guard.test.sh` (what it pins, usage `bash tests/pipefail-safe.test.sh`, prints `FAIL …` lines and exits 1, else `all cases passed`), `set -euo pipefail`. `pending` lists `cmd-mode devcontainer close-skill role-guard init-skill codeo-command example install sync-main` as `<name>.test.sh`. The scan covers `tests/*.test.sh` except itself and the pending files; each hit prints `FAIL pipefail-safe <file>:<line>: <text> — use grep -q … <(producer) or a here-string`. A self-check runs `pipefail_hits` on an inline sample and requires exactly these lines flagged: `p | grep -q x`, `p | grep -F -q x`, `p | grep -qF -- x`, `p | grep --quiet x`, `p |` followed by `    grep -q x`; and none of: `grep -q x <(p)`, `grep -q x <<<"$v"`, `# p | grep -q x`, `a || grep -q x f`, `p | grep x`.
- [ ] **Step 2: Run it before `pipefail_hits` exists.** `bash tests/pipefail-safe.test.sh` → fails, `pipefail_hits: command not found`.
- [ ] **Step 3: Implement `pipefail_hits`.** One `awk` over the file: join a line ending in `|` (or `|\`) with the next, report at the first physical line, skip lines whose first non-blank character is `#`, match `(^|[^|])[|][[:space:]]*grep[[:space:]]+(-[^[:space:]]+[[:space:]]+)*(-[A-Za-z]*q[A-Za-z]*|--quiet|--silent)`. The limit (a quoted `| grep -q` inside a string is flagged) goes in the function's comment. The test also takes the argument `--all`, which ignores `pending` (Task 5 deletes both).
- [ ] **Step 4: Proof, then commit.** `bash tests/pipefail-safe.test.sh` → `all cases passed`; `bash tests/pipefail-safe.test.sh --all | grep -c '^FAIL pipefail-safe'` → `41`. `git add tests/pipefail-safe.test.sh` · `test: a guard against producer | grep -q under pipefail (#220)`.

**Proof of done:** the two commands in Step 4 print `all cases passed` and `41`.

### Task 2: `tests/cmd-mode.test.sh`

**Files:** Modify `tests/cmd-mode.test.sh` (lines 197, 207, 241, 345, 354, 372, 381, 419, 425, 541, 608, 631, 699), `tests/pipefail-safe.test.sh` (delete `cmd-mode.test.sh` from `pending`).

**Interfaces:** Consumes `pending` from Task 1. Produces nothing.

- [ ] **Step 1: Remove `cmd-mode.test.sh` from `pending`.** `bash tests/pipefail-safe.test.sh` → exit 1, 13 `FAIL pipefail-safe cmd-mode.test.sh:` lines.
- [ ] **Step 2: Rewrite the 13 lines** by the Global Constraints forms: `if cm_calls | grep -q X; then` → `if grep -q X <(cm_calls); then`; line 241 `cm_calls | grep '^run ' | grep -q GIT_AUTHOR` → `grep -q GIT_AUTHOR <(cm_calls | grep '^run ')`; line 197 and 699 are `printf '%s\n' "$v" | grep -q…` → `grep -q… <<<"$v"`; line 631 `cm_calls | grep -q '^run ' || fail …` → `grep -q '^run ' <(cm_calls) || fail …`.
- [ ] **Step 3: Proof.** `bash tests/pipefail-safe.test.sh` → `all cases passed`; `bash tests/cmd-mode.test.sh` → `all cases passed`.
- [ ] **Step 4: Commit** `git add tests/cmd-mode.test.sh tests/pipefail-safe.test.sh` · `test: cmd-mode's assertions no longer pipe a producer into grep -q (#220)`.

### Task 3: `tests/devcontainer.test.sh`

**Files:** Modify `tests/devcontainer.test.sh` (lines 1009, 1032, 1053, 1077, 1078, 1903, 1905, 1918, 1943, 1979, 2015, 2016, 2040, 2072, 2890), `tests/pipefail-safe.test.sh` (delete `devcontainer.test.sh` from `pending`).

- [ ] **Step 1: Remove it from `pending`.** `bash tests/pipefail-safe.test.sh` → exit 1, 15 `FAIL` lines for `devcontainer.test.sh`.
- [ ] **Step 2: Rewrite the 15 lines.** `grep A <<<"$v" | grep -q B` → `grep -q B <(grep A <<<"$v")`; line 1009 (`git config … | grep -qxF -- "$1"`) → `grep -qxF -- "$1" <(git config --file "$ds_dir/gitconfig" --get-all safe.directory)`; line 1979 sits in an unquoted heredoc that writes a stub `git`: `tr '\\0' ' ' < "/proc/\$pp/cmdline" | grep -q devcontainer-start.sh` → `grep -q devcontainer-start.sh <(tr '\\0' ' ' < "/proc/\$pp/cmdline")`, escaping unchanged.
- [ ] **Step 3: Proof.** `bash tests/pipefail-safe.test.sh` → `all cases passed`; `bash tests/devcontainer.test.sh` → `all cases passed`.
- [ ] **Step 4: Commit** `git add tests/devcontainer.test.sh tests/pipefail-safe.test.sh` · `test: devcontainer's assertions no longer pipe a producer into grep -q (#220)`.

### Task 4: The skill tests — `close-skill`, `role-guard`, `init-skill`

**Files:** Modify `tests/close-skill.test.sh` (lines 163, 174, 175, 299, 521, 522), `tests/role-guard.test.sh` (line 26, inside `check_guarded`), `tests/init-skill.test.sh` (line 68), `tests/pipefail-safe.test.sh` (delete the three from `pending`).

- [ ] **Step 1: Remove the three from `pending`.** `bash tests/pipefail-safe.test.sh` → exit 1, 8 `FAIL` lines (6, 1, 1). These are the two CI failures: `close-skill.test.sh:522` and `role-guard.test.sh:26`.
- [ ] **Step 2: Rewrite.** Line 522 → `grep -qF 'a hosted web session deletes none' <(awk '/^## close$/{f=1} /^## triage$/{f=0} f' "$plugin_root/docs/skills.md") || fail "docs/skills.md close section has no web-session exception"`; role-guard line 26 → `! grep -q 'The engineer.s words do not lift it' <(grep -A3 -E '<!-- rule: '"$skill"'-[0-9]+ -->' "$file")` inside the existing `if … ||` condition; `step N | grep -qF X` (close-skill 174, 175, 299) → `grep -qF X <(step N)`; line 163 → `grep -qF '<!-- rule: close-17 -->' <(grep -B1 -F '4. **Archive' "$skill" | head -n1) || fail …`; init-skill line 68 `! sed … | grep -qF` → `! grep -qF -- '| Owner |' <(sed -n '/^```markdown/,/^```/p' "$skill")`.
- [ ] **Step 3: Proof.** `bash tests/pipefail-safe.test.sh` → `all cases passed`; `bash tests/close-skill.test.sh`, `bash tests/role-guard.test.sh`, `bash tests/init-skill.test.sh` → each `all cases passed`.
- [ ] **Step 4: Commit** `git add tests/close-skill.test.sh tests/role-guard.test.sh tests/init-skill.test.sh tests/pipefail-safe.test.sh` · `test: the skill tests no longer pipe a producer into grep -q (#220)`.

### Task 5: The rest, then the guard stands alone; audit of the other early-exit consumers

**Files:** Modify `tests/codeo-command.test.sh` (2365, 2689), `tests/example.test.sh` (161), `tests/install.test.sh` (1686, three lines ending `| grep -qxF "$norm" \`), `tests/sync-main.test.sh` (136), `tests/pipefail-safe.test.sh` (delete the `pending` array and its use).

- [ ] **Step 1: Remove the four from `pending`.** `bash tests/pipefail-safe.test.sh` → exit 1, 5 `FAIL` lines.
- [ ] **Step 2: Rewrite** the five (`install.test.sh`: `grep -qxF "$norm" <(grep -hE … "${docs[@]}" | sed -E …) || fail …`; `sync-main.test.sh`: `if grep -qix 'en_US\.utf-\?8' <(locale -a 2> /dev/null); then`). Delete the `pending` array, the `--all` argument and the code that reads them.
- [ ] **Step 3: Audit `head` and `grep -m` (Q1).** Run `grep -nE '\|\s*(head|grep\s+(-[a-zA-Z]+\s+)*-[a-zA-Z]*m ?[0-9]+)' tests/*.sh` (about 50 lines). For each, the producer is either (a) a `grep -n <pattern> <file>`, `sed -n 's///p'`, `find`, `printf` of a stub's call log: under 4 KB, one write, nothing to kill, or (b) a producer that prints a whole file or section. Convert (b) lines whose status is tested (inside `if`, `||`, `&&`, `!`, or a bare statement) to `<(producer)`; leave the rest. Expected result: no (b) line other than the intentional `yes … | head -c 1000000` in `tests/skills-lint.test.sh:97`, whose failure is already ignored (a command substitution inside an argument). Record in the commit message how many lines were audited and which, if any, were converted.
- [ ] **Step 4: Proof.** `bash tests/pipefail-safe.test.sh` → `all cases passed` with no `pending`; `grep -c pending tests/pipefail-safe.test.sh` → `0`; `bash tests/run.sh codeo-command` , `bash tests/run.sh example`, `bash tests/run.sh install`, `bash tests/run.sh sync-main` → each `all cases passed`.
- [ ] **Step 5: Commit** `git add tests/codeo-command.test.sh tests/example.test.sh tests/install.test.sh tests/sync-main.test.sh tests/pipefail-safe.test.sh` · `test: no test pipes a producer into grep -q any more (#220)`.

### Task 6: `tests/sandbox.test.sh` isolates itself from the machine's git config

**Files:** Modify `tests/sandbox.test.sh` (near the top, after `scratch=$(mktemp -d)`; the `cases=( … )` array at the bottom).

**Interfaces:** Produces `isolate_git_config`: exports `GIT_CONFIG_GLOBAL="$scratch/gitconfig-global"` (an empty file), `GIT_CONFIG_NOSYSTEM=1` and `XDG_CONFIG_HOME="$scratch/xdg"` (an empty directory); called once at the top and idempotent.

- [ ] **Step 1: Write the failing case** `pin_setup_ignores_a_global_excludes_file_listing_sbx`: build a hostile config under `$scratch/hostile` (`gitconfig` with `core.excludesFile` pointing at `ignore`, which holds `.sbx`; `xdg/git/ignore` with `.sbx`), `export GIT_CONFIG_GLOBAL=…/gitconfig XDG_CONFIG_HOME=…/xdg`, call `isolate_git_config`, then `pin_setup hostile a b`, and assert with `$real_git -C "$sb_dir/origin.git" cat-file -e fix/x:.sbx/claude-image` that the pin was committed (else `fail …`). Add it to `cases=( … )`. Do not define `isolate_git_config` yet.
- [ ] **Step 2: Run it.** `bash tests/sandbox.test.sh` → fails, `isolate_git_config: command not found`.
- [ ] **Step 3: Implement `isolate_git_config`** as above and call it once before the first case. Prove the case is not vacuous: temporarily comment the call inside the case and run `bash tests/sandbox.test.sh` → the case dies at `git add .sbx` (`paths are ignored by one of your .gitignore files`); restore it.
- [ ] **Step 4: Proof.** `bash tests/sandbox.test.sh` → `all cases passed`. Then with a machine-style global excludes file in the environment: `d=$(mktemp -d); printf '.sbx\n' > "$d/ignore"; printf '[core]\n\texcludesFile = %s/ignore\n' "$d" > "$d/gitconfig"; GIT_CONFIG_GLOBAL="$d/gitconfig" bash tests/sandbox.test.sh` → `all cases passed`.
- [ ] **Step 5: Commit** `git add tests/sandbox.test.sh` · `test: the sandbox test ignores the machine's global gitignore (#220)`.

### Task 7: `tests/live.test.sh` — the date counter and the diagnostics

**Files:** Modify `tests/live.test.sh` (the `live()` helper near line 134; the cases `concurrent_forced_beats_do_not_share_a_message_file` and `two_simultaneous_beats_from_one_checkout_leave_a_fresh_signal`, lines ~480-530).

**Interfaces:**
- Produces: `next_n` — prints the next counter value and persists it in `$scratch_root/seq`; called only in the parent shell. `live_as <n> <where> <args…>` — what `live` does today with commit dates `1700000000 + <n>`, and appends `<n>` to `$scratch_root/dates.log`. `live <where> <args…>` = `live_as "$(next_n)" <where> <args…>`.

**Cause recorded.** `live` read-modify-writes `$scratch_root/seq` from each backgrounded beat. With two beats started together, both read the same value (about 93% of rounds) and, when one reads the file between the other's truncate (`echo "$n" > seq`) and its write, it reads an empty file and gets 1. Two beats with the same date write a byte-identical commit; and a round whose winning commit is byte-identical to the previous round's (same date, same second's `beat:`) leaves the ref unchanged — `round 9 published: want [1] got [0]`. That chain needs the reset twice in a row, so it is rare on an idle machine and likelier on a loaded runner. I did not reproduce the CI failure (4,300 rounds under load here, on git 2.53.0; CI runs 2.56.1), so this is the most probable cause, not a proven one.

- [ ] **Step 1: Write the failing test.** In the simultaneous-beats case, allocate before backgrounding — `n1=$(next_n); n2=$(next_n)` — start the beats as `live_as "$n1" "$clone" beat --force … &` and `live_as "$n2" …`, and add `assert_eq "round $round: distinct dates" 2 "$(tail -n 2 "$scratch_root/dates.log" | sort -u | grep -c .)"` after the waits. Do the same for the two backgrounded `live` calls in `concurrent_forced_beats_do_not_share_a_message_file`.
- [ ] **Step 2: Run it.** `bash tests/live.test.sh` → fails, `next_n: command not found`.
- [ ] **Step 3: Implement `next_n` and `live_as`**, and make `live` call them (every other case keeps working unchanged).
- [ ] **Step 4: Make the assertion self-diagnosing.** When `round $round published` is not `1`, print one line `FAIL <case_desc> — round R diagnostics: n1=… n2=… before=… after=… err1=[…] err2=[…] commit=<git -C "$origin" log -1 --format='%ct %B' of the ref>`. State the bound in a comment above the case: at most one of two simultaneous beats may be refused (`scripts/live.sh`, "Limits worth knowing"), and a round passes when the ref changed.
- [ ] **Step 5: Proof.** `bash tests/live.test.sh` → `all cases passed`. Then 30 times under load: `for i in $(seq 1 30); do out=$(taskset -c 0-3 bash tests/live.test.sh 2>&1 | tail -n 1); [[ $out == 'all cases passed' ]] || { echo "run $i: $out"; break; }; done; echo finished` → `finished` with no `run` line.
- [ ] **Step 6: Commit** `git add tests/live.test.sh` · `test: the simultaneous-beats test gives each beat its own date and says why it failed (#220)`.

### Task 8: Documentation and the changelog fragment

**Files:** Modify `CONTRIBUTING.md` (`## Tests`, after the code block); create `changelog.d/220.md`.

- [ ] **Step 1: `CONTRIBUTING.md`.** Add two short paragraphs under `## Tests`: tests run under `set -euo pipefail`, so a producer piped into `grep -q` dies of SIGPIPE when the match comes early and the pipeline fails on a loaded machine; write `grep -q X <(producer)` or `grep -q X <<<"$v"`, and `tests/pipefail-safe.test.sh` fails any test that does not. And: `tests/sandbox.test.sh` sets its own `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_NOSYSTEM` and `XDG_CONFIG_HOME`, so the machine's config cannot change a result; a new test that runs real `git` against a scratch repository does the same. Describe what the system does; the why stays in this plan.
- [ ] **Step 2: `changelog.d/220.md`**: one bullet, no header lines, naming the guard, the `live.test.sh` fix and the sandbox isolation, ending `Nothing the plugin does changes (#220).` Look at `bash tools/changelog.sh cat` for the form.
- [ ] **Step 3: Proof.** `bash tools/changelog.sh cat` prints the new bullet; `bash tests/run.sh changelog` → `all cases passed`; `grep -c 'pipefail-safe' CONTRIBUTING.md` prints `1` or more.
- [ ] **Step 4: Commit** `git add CONTRIBUTING.md changelog.d/220.md` · `docs: the pipefail rule and the test isolation, and the changelog fragment (#220)`.

### Task 9: The acceptance run

**Files:** none.

- [ ] **Step 1: Twenty runs, pinned to 4 CPUs with 8 workers (Q4).** `for i in $(seq 1 20); do out=$(taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh 2>&1 | tail -n 1); [[ $out == 'all cases passed' ]] || { echo "run $i: $out"; break; }; echo "run $i ok"; done` → twenty `run N ok` lines and no other. One run took 73 s on 18 CPUs; expect an hour or more here. Run it in the background and read the result from its output file.
- [ ] **Step 2: Record** the result and the count in `implement.md`. The second half of criterion 1 ("`tests` no longer needs a rerun") can only be seen on `main` after the merge; `/codeo:qc` says so rather than claiming it.

**Proof of done:** the loop in Step 1 prints `run 20 ok`.

---

## Self-review

- **Criteria.** 1 → Tasks 2-7 and the run in Task 9; 2 → Tasks 1-5, held by the guard; 3 → Task 6; 4 → Task 7 (cause recorded as most probable, not reproduced; fix; bound; self-diagnosing failure).
- **Names.** `pipefail_hits`, `pending`, `isolate_git_config`, `next_n`, `live_as`, `dates.log` are each defined in the task that produces them and used under the same name.
- **Known limits.** The guard flags a quoted `| grep -q` in a string and cannot see a pipeline built from variables; the `live.test.sh` failure may have a second cause, which the diagnostics are there to show.
