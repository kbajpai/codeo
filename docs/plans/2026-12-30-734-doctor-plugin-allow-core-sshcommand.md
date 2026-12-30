# Make the `plugin-allow` lookup in `doctor.sh` honour `core.sshCommand` (#734)

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** When `origin/HEAD` is unset and `doctor.sh` asks `origin` for its default branch, the lookup runs the SSH command the engineer configured in `core.sshCommand`, and stays bounded and unable to hang doctor, as #725 made it.

**Architecture:** `scripts/doctor.sh` adds its own `GIT_SSH_COMMAND=ssh -o BatchMode=yes -o ConnectTimeout=10` to the lookup's environment only when nothing else names an SSH command. Today "nothing else" means `GIT_SSH` and `GIT_SSH_COMMAND` are unset; this plan adds a third condition, that `git config --get core.sshCommand` prints nothing. With a configured command, doctor sets no SSH variable, so git runs the configured command unchanged, exactly as it already does for an engineer who exports `GIT_SSH` or `GIT_SSH_COMMAND`. The bound is untouched: `setsid --wait` (when available) plus `timeout`/`gtimeout -k 5`, else `codeo_run_bounded`, with `GIT_TERMINAL_PROMPT=0` and `SSH_ASKPASS_REQUIRE=never`.

```mermaid
flowchart TD
    A[origin/HEAD unset and a plugin pin is set] --> B{GIT_SSH or GIT_SSH_COMMAND set?}
    B -- yes --> E[set no SSH variable: git uses the engineer's]
    B -- no --> C{core.sshCommand set? NEW}
    C -- yes --> E
    C -- no --> D[add GIT_SSH_COMMAND=ssh -o BatchMode=yes -o ConnectTimeout=10]
    D --> F[bounded git ls-remote --symref origin HEAD]
    E --> F
```

**Tech Stack:** Bash (`set -euo pipefail`), `git`, `jq`, the project's own test harness (`tests/fixtures/doctor-lib.sh`, `tests/portable-helpers.sh`).

**Spec:** GitHub issue #734 (restated in `.codeo/734/init.md`). No separate reference doc: this is a scoped fix, not a standing decision.

## Options considered

| Option | What it does | Why / why not |
|---|---|---|
| **A. Step aside (chosen)** | Treat `core.sshCommand` like the two environment variables: when it is set, doctor adds no `GIT_SSH_COMMAND`. | One added condition. Matches the existing rule for `GIT_SSH`/`GIT_SSH_COMMAND`. The timeout already bounds an SSH command that hangs or reads the terminal (the #725 tests prove that path with `GIT_SSH`). |
| B. Wrap the configured command | Set `GIT_SSH_COMMAND="<configured> -o BatchMode=yes -o ConnectTimeout=10"`. | Rejected. The configured command may be a wrapper or a non-OpenSSH client that does not accept `-o`; appending flags can break exactly the setups this issue is for. |
| C. Drop doctor's default entirely | Never set `GIT_SSH_COMMAND`. | Rejected. Loses the fast, prompt-free failure for the common case (plain `ssh`), which #725 added on purpose and the issue puts out of scope. |

**Consequence of A.** With a configured command, doctor no longer forces `BatchMode`. Where `setsid --wait` exists (Linux), the lookup has no terminal and `SSH_ASKPASS_REQUIRE=never`, so it cannot prompt. On a host without `setsid` (stock macOS), a configured command that prompts can hold the terminal until the limit (20 s by default), then the row reads ⚠️ `cannot verify, default branch lookup on origin timed out`. That is today's behaviour for `GIT_SSH`/`GIT_SSH_COMMAND` and it meets the issue's second acceptance criterion.

## Global Constraints

- Only the SSH-command choice changes. The timeout handling from #725 (`setsid --wait`, `timeout -k 5`, `codeo_run_bounded`, `CODEO_DOCTOR_LSREMOTE_TIMEOUT`, the two ⚠️ row texts) is out of scope and stays byte-for-byte.
- The existing cases in `tests/doctor-3.test.sh` keep passing unchanged, including `doctor_plugin_allow_unverified_when_ssh_prompts_or_hangs`, `doctor_plugin_allow_uses_gtimeout_when_timeout_is_absent` and `doctor_bounds_prefer_timeout` (which assert the exact `timeout -k 5 20 git ls-remote --symref origin HEAD` argument list).
- Tests make no network call and never run the real `ssh`: `tests/git-env.sh` exports `GIT_SSH_COMMAND=false`, so each new run uses `env -u GIT_SSH -u GIT_SSH_COMMAND` and puts a stub `ssh` first on `PATH`.
- No new environment variable is introduced, so `tests/env-allow.tsv` does not change.
- Keep the code portable (`tests/gnu-free.test.sh`, `tests/pipefail-safe.test.sh`, `tests/system-path.test.sh`) and shellcheck-clean.
- No invariants document and no shared environment are configured: nothing to check against, no `Needs lease:` task. Every task is proved in this checkout.
- Documentation moved by this change: `docs/troubleshooting.md`, the **plugin-allow** paragraph (Task 2). No wiki module, so no wiki page.

## Review Focus

Inputs the issue implies that are most likely to bite, each pinned by a test in Task 1 unless noted:

1. `core.sshCommand` set and `GIT_SSH_COMMAND` also exported: git's own precedence applies (the variable wins) and doctor adds nothing. Pinned by Task 1 step 1, part 2.
2. `core.sshCommand` that reads `/dev/tty` and then hangs, under a pty: doctor finishes near the limit with the timed-out ⚠️ row. Pinned by part 3.
3. The same without `timeout`/`gtimeout` on `PATH` (stock macOS): `codeo_run_bounded` still ends it. Pinned by part 4.
4. `core.sshCommand` set to the empty string: `git config --get` prints nothing, so doctor treats it as unset and adds its default. Not tested: the `-z` check decides it and there is nothing else to write.
5. `core.sshCommand` set in global or included config, not the repository's: `git config --get` reads every scope, the same ones git uses for the lookup. Not tested separately: tests isolate global config (`GIT_CONFIG_GLOBAL=/dev/null`), and the code makes no scope distinction.

## File Structure

- `scripts/doctor.sh` — the one condition in the `plugin-allow` fetch block (about line 407) and the comment beside it.
- `tests/doctor-3.test.sh` — two new cases, registered in the `cases` array.
- `docs/troubleshooting.md` — one sentence in the **plugin-allow** paragraph.
- `changelog.d/734.md` — new.

## Tasks

### Task 1: The lookup runs the configured SSH command

**Files:**
- Modify: `scripts/doctor.sh` (the `if [[ -z ${GIT_SSH:-} && -z ${GIT_SSH_COMMAND:-} ]]` block under `# plugin-allow: the default branch …`)
- Test: `tests/doctor-3.test.sh`

- [ ] **Step 1: Write the failing test.** Add `doctor_plugin_allow_lookup_runs_core_sshcommand` directly after `doctor_plugin_allow_unverified_when_ssh_prompts_or_hangs`, and add its name to the `cases` array directly after that case's name. It reuses that case's setup idiom (`make_pty_run`, `path_without`, `sync_origin`, the `.plugin` pin, `git remote add origin git@example.invalid:acme/widgets.git`).

```bash
doctor_plugin_allow_lookup_runs_core_sshcommand() {
    local pty_run="" t0 elapsed nobin saved=$PATH
    # shellcheck source=portable-helpers.sh
    source "$plugin_root/tests/portable-helpers.sh"
    if command -v script >/dev/null 2>&1; then
        pty_run="$work/pty-run-cs.sh"
        make_pty_run "$pty_run" "$(command -v bash)"
    fi
    rm -rf "$work/cs-bin"; mkdir -p "$work/cs-bin"
    rm -f "$work/cs-plain.log" "$work/cs-cfg.log" "$work/cs-env.log"
    # A plain `ssh` first on PATH: doctor's own default would run this one, never the real ssh.
    printf '#!/usr/bin/env bash\necho ran >>"%s"\nexit 255\n' "$work/cs-plain.log" >"$work/cs-bin/ssh"
    printf '#!/usr/bin/env bash\necho ran >>"%s"\nexit 255\n' "$work/cs-cfg.log" >"$work/cs-cfg-ssh.sh"
    printf '#!/usr/bin/env bash\necho ran >>"%s"\nexit 255\n' "$work/cs-env.log" >"$work/cs-env-ssh.sh"
    cat >"$work/cs-hang-ssh.sh" <<'SSH'
#!/usr/bin/env bash
read -r _ </dev/tty || true
sleep 30
SSH
    chmod +x "$work/cs-bin/ssh" "$work/cs-cfg-ssh.sh" "$work/cs-env-ssh.sh" "$work/cs-hang-ssh.sh"
    jq --arg r "v$plugin_version" '.plugin = {repo: "o/codeo", ref: $r, sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    git remote add origin git@example.invalid:acme/widgets.git
    origin_head_unset=1 base_json='{"plugin":{"repo":"o/codeo"}}' sync_origin

    # 1. core.sshCommand set, neither variable set: the configured command runs, plain ssh does not.
    git config core.sshCommand "'$work/cs-cfg-ssh.sh'"
    rc=0
    out=$(PATH="$work/cs-bin:$PATH" env -u GIT_SSH -u GIT_SSH_COMMAND bash "$script" --markdown 2>&1) || rc=$?
    [[ -s $work/cs-cfg.log ]] || fail "core.sshCommand was not run for the lookup: $out"
    [[ ! -e $work/cs-plain.log ]] || fail "plain ssh ran although core.sshCommand is set: $out"
    [[ $rc -eq 0 ]] || fail "unanswered lookup should not fail doctor (rc=$rc): $out"
    grep -qF '| plugin-allow | ⚠️ | cannot verify, origin did not answer default branch lookup |' <<<"$out" || fail "expected unanswered unverified row: $out"

    # 2. GIT_SSH_COMMAND exported as well: git's precedence stands, doctor adds nothing.
    rm -f "$work/cs-cfg.log"
    rc=0
    out=$(PATH="$work/cs-bin:$PATH" env -u GIT_SSH GIT_SSH_COMMAND="'$work/cs-env-ssh.sh'" bash "$script" --markdown 2>&1) || rc=$?
    [[ -s $work/cs-env.log ]] || fail "GIT_SSH_COMMAND was not run: $out"
    [[ ! -e $work/cs-cfg.log && ! -e $work/cs-plain.log ]] || fail "another ssh ran beside GIT_SSH_COMMAND: $out"

    # 3. A configured command that reads the terminal and hangs: ended at the limit, reported unverified.
    git config core.sshCommand "'$work/cs-hang-ssh.sh'"
    t0=$(date +%s)
    rc=0
    if [[ -n $pty_run ]]; then
        "$pty_run" "$work/cs-pty-hang.out" "env -u GIT_SSH -u GIT_SSH_COMMAND PATH='$work/cs-bin:$PATH' CODEO_DOCTOR_LSREMOTE_TIMEOUT=2 CODEO_PROGRESS=0 bash '$script' --markdown" >/dev/null 2>&1 || rc=$?
        out=$(tr -d '\r' <"$work/cs-pty-hang.out")
    else
        out=$(PATH="$work/cs-bin:$PATH" env -u GIT_SSH -u GIT_SSH_COMMAND CODEO_DOCTOR_LSREMOTE_TIMEOUT=2 bash "$script" --markdown 2>&1) || rc=$?
    fi
    elapsed=$(( $(date +%s) - t0 ))
    (( elapsed < 15 )) || fail "hanging core.sshCommand took ${elapsed}s (expected timeout near 2s): $out"
    [[ $rc -eq 0 ]] || fail "timed-out lookup should not fail doctor (rc=$rc): $out"
    grep -qF '| plugin-allow | ⚠️ | cannot verify, default branch lookup on origin timed out |' <<<"$out" || fail "expected timed-out unverified row: $out"

    # 4. The same without timeout/gtimeout on PATH: codeo_run_bounded still ends it.
    nobin=$(path_without "$work/no-timeouts-cs-hang" timeout gtimeout)
    t0=$(date +%s)
    rc=0
    out=$(PATH="$work/cs-bin:$nobin" env -u GIT_SSH -u GIT_SSH_COMMAND CODEO_DOCTOR_LSREMOTE_TIMEOUT=2 bash "$script" --markdown 2>&1) || rc=$?
    elapsed=$(( $(date +%s) - t0 ))
    PATH=$saved
    git config --unset core.sshCommand
    origin_head_unset=""; base_json=""
    git remote remove origin
    (( elapsed < 15 )) || fail "hanging core.sshCommand without a timeout binary took ${elapsed}s: $out"
    [[ $rc -eq 0 ]] || fail "timed-out lookup without a timeout binary should not fail doctor (rc=$rc): $out"
    grep -qF '| plugin-allow | ⚠️ | cannot verify, default branch lookup on origin timed out |' <<<"$out" || fail "expected timed-out unverified row without a timeout binary: $out"
    [[ ! -e $work/cs-plain.log ]] || fail "plain ssh ran in a hang case: $out"
}
```

- [ ] **Step 2: Run it and see it fail.**

Run: `bash tests/doctor-3.test.sh`
Expected: non-zero exit, naming `doctor_plugin_allow_lookup_runs_core_sshcommand` with `core.sshCommand was not run for the lookup` (today doctor's `GIT_SSH_COMMAND` overrides the configured command, so the stub `ssh` runs).

- [ ] **Step 3: Change the condition in `scripts/doctor.sh`.** In the `plugin-allow` fetch block, read the configured command once and add it to the test that decides whether doctor supplies its default:

```bash
        allow_ssh_cfg=$(git config --get core.sshCommand 2>/dev/null || true)
        if [[ -z ${GIT_SSH:-} && -z ${GIT_SSH_COMMAND:-} && -z $allow_ssh_cfg ]]; then
            allow_env+=("GIT_SSH_COMMAND=ssh -o BatchMode=yes -o ConnectTimeout=10")
        fi
```

Declare `allow_ssh_cfg=""` beside the other `allow_*` variables (the line that starts `allow_repo="" allow_ref=""`). Add one comment line above the `if`: doctor supplies a batch-mode `ssh` only when the engineer named no SSH command, by variable or by `core.sshCommand`, because `GIT_SSH_COMMAND` would override the configured one (#734). Change nothing else in the block.

- [ ] **Step 4: Run the file and see it pass.**

Run: `bash tests/doctor-3.test.sh`
Expected: exit 0, last line `all cases passed`.

- [ ] **Step 5: Commit.** `git add scripts/doctor.sh tests/doctor-3.test.sh` and commit with subject `fix(doctor): run core.sshCommand for the plugin-allow lookup (#734)`.

**Proof of done:** `bash tests/run.sh` exits 0 (the `tests` suite has no single-test filter, so its whole command is the proof), and `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` exits 0.

### Task 2: Say so in the troubleshooting page, and add the changelog entry

**Files:**
- Modify: `docs/troubleshooting.md` (the paragraph that starts `**plugin-allow.**`)
- Create: `changelog.d/734.md`
- Test: `tests/doctor-3.test.sh`

- [ ] **Step 1: Write the failing test.** Add `doctor_docs_say_the_lookup_uses_the_configured_ssh_command` directly after the Task 1 case, and register it after that case in `cases`:

```bash
doctor_docs_say_the_lookup_uses_the_configured_ssh_command() {
    local para
    para=$(grep -F '**plugin-allow.**' "$plugin_root/docs/troubleshooting.md") || fail "no plugin-allow paragraph in docs/troubleshooting.md"
    grep -qF 'core.sshCommand' <<<"$para" || fail "the plugin-allow paragraph does not name core.sshCommand"
    grep -qF 'GIT_SSH_COMMAND' <<<"$para" || fail "the plugin-allow paragraph does not name GIT_SSH_COMMAND"
}
```

- [ ] **Step 2: Run it and see it fail.**

Run: `bash tests/doctor-3.test.sh`
Expected: non-zero exit, naming `doctor_docs_say_the_lookup_uses_the_configured_ssh_command` with `does not name core.sshCommand`.

- [ ] **Step 3: Edit `docs/troubleshooting.md`.** In the **plugin-allow** paragraph, directly after the sentence part `else the one origin reports when asked (`git ls-remote --symref`);` insert, keeping the paragraph on its one line:

> Over SSH that lookup runs the SSH command git is configured with (`GIT_SSH_COMMAND`, `core.sshCommand` or `GIT_SSH`); only when none is set does `doctor` use `ssh -o BatchMode=yes -o ConnectTimeout=10`. It is ended after 20 seconds either way, and a lookup that timed out or got no answer shows ⚠️ with `cannot verify`.

Adjust the joining punctuation so the following clause (`doctor` never fetches …) still reads as a sentence.

- [ ] **Step 4: Create `changelog.d/734.md`** in the form the last release's entries used:

```markdown
Safe to bump mid-workflow: yes

- `scripts/doctor.sh`: the `plugin-allow` default-branch lookup runs the SSH command set in `core.sshCommand` instead of overriding it with a plain `ssh`; the lookup stays bounded, and `doctor`'s batch-mode `ssh` is used only when no SSH command is configured (#734).
```

- [ ] **Step 5: Run the file and see it pass.**

Run: `bash tests/doctor-3.test.sh`
Expected: exit 0, last line `all cases passed`.

- [ ] **Step 6: Commit.** `git add docs/troubleshooting.md changelog.d/734.md tests/doctor-3.test.sh` and commit with subject `docs(doctor): the plugin-allow lookup uses the configured SSH command (#734)`.

**Proof of done:** `bash tests/run.sh` exits 0 (it includes the links and env-docs checks), and `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` exits 0.
