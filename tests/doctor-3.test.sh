#!/usr/bin/env bash
# Exercises scripts/doctor.sh against a stubbed gh, part 3 of 3 (issue #421): the rest of plugin-allow, markdown, the
# git identity, the config keys, the host service, the tools row and the gate row. Shares
# tests/fixtures/doctor-lib.sh with doctor.test.sh and doctor-2.test.sh. Makes no network call.
#
#   doctor-3.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

source "$(dirname "${BASH_SOURCE[0]}")/fixtures/doctor-lib.sh"

# An origin whose HEAD is not recorded locally, so plugin-allow asks it with ls-remote.
plugin_allow_origin_setup() {
    rm -rf "$work/origin.git" "$work/origin-seed"
    git init -q -b main "$work/origin-seed"
    git -C "$work/origin-seed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m seed
    git clone -q --bare "$work/origin-seed" "$work/origin.git"
    git remote add origin "$work/origin.git"
}

doctor_plugin_allow_uses_gtimeout_when_timeout_is_absent() {
    local saved=$PATH tlog="$work/pa-gtimeout.log"
    plugin_allow_origin_setup
    rm -rf "$work/gt"; mkdir -p "$work/gt"; : > "$tlog"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$work/gt/gtimeout"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    PATH="$work/gt:$(path_without "$work/no-timeouts-pg" timeout gtimeout)"
    TIMEOUT_STUB_LOG=$tlog origin_head_unset=1 base_json='{"plugin":{"repo":"o/codeo"}}' run
    PATH=$saved
    origin_head_unset=""; base_json=""
    git remote remove origin
    grep -qx 'ok plugin-allow: o/codeo@v1.0.0, cannot verify plugin.sha (the tag could not be looked up)' <<<"$out" || fail "origin not asked with only gtimeout: $(plugin_allow_row)"
    grep -qxF 'gtimeout -k 5 20 git ls-remote --symref origin HEAD' "$tlog" || fail "plugin-allow did not use gtimeout: $(cat "$tlog")"
    ! grep -q '^timeout ' "$tlog" || fail "timeout was called: $(cat "$tlog")"
}

doctor_wiki_uses_gtimeout_when_timeout_is_absent() {
    local saved=$PATH tlog="$work/wiki-gtimeout.log" wbare="$work/wiki-gt-bare.git"
    rm -rf "$work/gt" "$wbare"; mkdir -p "$work/gt"; : > "$tlog"
    git init -q --bare "$wbare"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$work/gt/gtimeout"
    jq '.wiki = {publish: true}' <<<"$healthy" > .codeo/config.json
    PATH="$work/gt:$(path_without "$work/no-timeouts-wg" timeout gtimeout)"
    GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.$wbare.insteadOf" GIT_CONFIG_VALUE_0="https://github.com/acme/widgets.wiki.git" TIMEOUT_STUB_LOG=$tlog run
    PATH=$saved
    grep -q '^gtimeout 40 bash .*/scripts/wiki\.sh status$' "$tlog" || fail "wiki check did not use gtimeout: $(cat "$tlog")"
    ! grep -q '^timeout ' "$tlog" || fail "timeout was called: $(cat "$tlog")"
    grep -qxF 'ok wiki: reachable' <<<"$out" || fail "no reachable wiki row: $out"
}

doctor_wiki_runs_without_a_timeout_binary() {
    local saved=$PATH wbare="$work/wiki-neither-bare.git" p
    rm -rf "$wbare"; git init -q --bare "$wbare"
    jq '.wiki = {publish: true}' <<<"$healthy" > .codeo/config.json
    p=$(path_without "$work/no-timeouts-wn" timeout gtimeout)
    ! PATH=$p command -v timeout >/dev/null 2>&1 || fail "timeout still on PATH"
    ! PATH=$p command -v gtimeout >/dev/null 2>&1 || fail "gtimeout still on PATH"
    PATH=$p
    GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.$wbare.insteadOf" GIT_CONFIG_VALUE_0="https://github.com/acme/widgets.wiki.git" run
    PATH=$saved
    grep -qxF 'ok wiki: reachable' <<<"$out" || fail "no reachable wiki row without a timeout binary: $out"
}

doctor_bounds_prefer_timeout() {
    local saved=$PATH tlog="$work/prefer.log" wbare="$work/wiki-prefer-bare.git"
    rm -rf "$wbare"; git init -q --bare "$wbare"
    plugin_allow_origin_setup
    rm -rf "$work/gt"; mkdir -p "$work/gt"; : > "$tlog"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$work/gt/gtimeout"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$work/gt/timeout"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"} | .wiki = {publish: true}' <<<"$healthy" > .codeo/config.json
    PATH="$work/gt:$(path_without "$work/no-timeouts-pf" timeout gtimeout)"
    GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.$wbare.insteadOf" GIT_CONFIG_VALUE_0="https://github.com/acme/widgets.wiki.git" TIMEOUT_STUB_LOG=$tlog origin_head_unset=1 base_json='{"plugin":{"repo":"o/codeo"}}' run
    PATH=$saved
    origin_head_unset=""; base_json=""
    git remote remove origin
    grep -qxF 'ok wiki: reachable' <<<"$out" || fail "no reachable wiki row: $out"
    grep -q '^timeout -k 5 20 git ls-remote' "$tlog" || fail "plugin-allow did not use timeout: $(cat "$tlog")"
    grep -q '^timeout 40 bash' "$tlog" || fail "wiki did not use timeout: $(cat "$tlog")"
    ! grep -q '^gtimeout ' "$tlog" || fail "gtimeout was called: $(cat "$tlog")"
}

doctor_plugin_allow_fails_when_origin_cannot_say() {
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    git remote add origin "$work/no-such-origin.git"
    origin_head_unset=1 base_json='{"plugin":{"repo":"o/codeo"}}' run
    origin_head_unset=""; base_json=""
    git remote remove origin
    grep -qx 'fail plugin-allow: cannot read origin/HEAD:.codeo/config.json' <<<"$out" || fail "origin silent: $(plugin_allow_row)"
}

doctor_plugin_allow_unverified_when_ssh_prompts_or_hangs() {
    local pty_run="" t0 elapsed nobin saved=$PATH
    # shellcheck source=portable-helpers.sh
    source "$plugin_root/tests/portable-helpers.sh"
    if command -v script >/dev/null 2>&1; then
        pty_run="$work/pty-run-pa.sh"
        make_pty_run "$pty_run" "$(command -v bash)"
    fi
    cat >"$work/tty-hang-ssh.sh" <<'SSH'
#!/usr/bin/env bash
read -r _ </dev/tty || true
sleep 30
SSH
    cat >"$work/tty-fail-ssh.sh" <<'SSH'
#!/usr/bin/env bash
read -r _ </dev/tty || exit 255
exit 255
SSH
    chmod +x "$work/tty-hang-ssh.sh" "$work/tty-fail-ssh.sh"
    jq --arg r "v$plugin_version" '.plugin = {repo: "o/codeo", ref: $r, sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    git remote add origin git@example.invalid:acme/widgets.git

    # 1. Hanging SSH that also tries to read /dev/tty under a PTY: must time out cleanly and report unverified.
    origin_head_unset=1 base_json='{"plugin":{"repo":"o/codeo"}}' sync_origin
    t0=$(date +%s)
    if [[ -n $pty_run ]]; then
        rc=0
        "$pty_run" "$work/pty-hang.out" "env -u GIT_SSH_COMMAND GIT_SSH='$work/tty-hang-ssh.sh' CODEO_DOCTOR_LSREMOTE_TIMEOUT=2 CODEO_PROGRESS=0 bash '$script' --markdown" >/dev/null 2>&1 || rc=$?
        out=$(tr -d '\r' <"$work/pty-hang.out")
    else
        rc=0
        out=$(env -u GIT_SSH_COMMAND GIT_SSH="$work/tty-hang-ssh.sh" CODEO_DOCTOR_LSREMOTE_TIMEOUT=2 bash "$script" --markdown 2>&1) || rc=$?
    fi
    elapsed=$(( $(date +%s) - t0 ))
    (( elapsed < 15 )) || fail "hanging SSH took ${elapsed}s (expected timeout near 2s): $out"
    [[ $rc -eq 0 ]] || fail "timed-out plugin-allow should not fail doctor (rc=$rc): $out"
    grep -qF '| plugin-allow | ⚠️ | cannot verify, default branch lookup on origin timed out |' <<<"$out" || fail "expected timed-out unverified row: $out"

    # 2. Immediate SSH /dev/tty read failure under a PTY: must not hang in SIGTTIN and must report unverified.
    t0=$(date +%s)
    if [[ -n $pty_run ]]; then
        rc=0
        "$pty_run" "$work/pty-fail.out" "env -u GIT_SSH_COMMAND GIT_SSH='$work/tty-fail-ssh.sh' CODEO_DOCTOR_LSREMOTE_TIMEOUT=5 CODEO_PROGRESS=0 bash '$script' --markdown" >/dev/null 2>&1 || rc=$?
        out=$(tr -d '\r' <"$work/pty-fail.out")
    else
        rc=0
        out=$(env -u GIT_SSH_COMMAND GIT_SSH="$work/tty-fail-ssh.sh" CODEO_DOCTOR_LSREMOTE_TIMEOUT=5 bash "$script" --markdown 2>&1) || rc=$?
    fi
    elapsed=$(( $(date +%s) - t0 ))
    (( elapsed < 4 )) || fail "failing /dev/tty SSH took ${elapsed}s (expected fast failure): $out"
    [[ $rc -eq 0 ]] || fail "unanswered remote plugin-allow should not fail doctor (rc=$rc): $out"
    grep -qF '| plugin-allow | ⚠️ | cannot verify, origin did not answer default branch lookup |' <<<"$out" || fail "expected unanswered unverified row: $out"

    # 3. Without timeout/gtimeout on PATH (stock macOS fallback): codeo_run_bounded still bounds ls-remote.
    nobin=$(path_without "$work/no-timeouts-pa-hang" timeout gtimeout)
    t0=$(date +%s)
    rc=0
    out=$(PATH="$nobin" env -u GIT_SSH_COMMAND GIT_SSH="$work/tty-hang-ssh.sh" CODEO_DOCTOR_LSREMOTE_TIMEOUT=2 bash "$script" --markdown 2>&1) || rc=$?
    elapsed=$(( $(date +%s) - t0 ))
    PATH=$saved
    origin_head_unset=""; base_json=""
    git remote remove origin
    (( elapsed < 15 )) || fail "hanging SSH without timeout binary took ${elapsed}s: $out"
    [[ $rc -eq 0 ]] || fail "timed-out plugin-allow without timeout binary should not fail doctor (rc=$rc): $out"
    grep -qF '| plugin-allow | ⚠️ | cannot verify, default branch lookup on origin timed out |' <<<"$out" || fail "expected timed-out unverified row without timeout binary: $out"
}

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

doctor_docs_say_the_lookup_uses_the_configured_ssh_command() {
    local para
    para=$(grep -F '**plugin-allow.**' "$plugin_root/docs/troubleshooting.md") || fail "no plugin-allow paragraph in docs/troubleshooting.md"
    grep -qF 'core.sshCommand' <<<"$para" || fail "the plugin-allow paragraph does not name core.sshCommand"
    grep -qF 'GIT_SSH_COMMAND' <<<"$para" || fail "the plugin-allow paragraph does not name GIT_SSH_COMMAND"
}

doctor_plugin_allow_fails_a_malformed_plugin_sha() {
    local s
    for s in short AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa; do
        jq --arg s "$s" '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: $s}' <<<"$healthy" > .codeo/config.json
        run
        grep -qx 'fail plugin-allow: plugin.sha is not 40 hex characters' <<<"$out" || fail "sha '$s': $(plugin_allow_row)"
    done
}

# One table (tests/plugin-allow.tsv) pins this rule and plugins.sh's: tests/devcontainer.test.sh runs the same rows.
doctor_plugin_allow_gives_the_verdicts_in_the_shared_table() {
    local repo ref base verdict n=0
    while IFS=$'\t' read -r repo ref base verdict rsha; do
        [[ -n $repo && $repo != '#'* ]] || continue
        n=$((n + 1))
        jq -n --argjson h "$healthy" --arg r "$repo" --arg f "$ref" --arg s "${rsha:-}" '$h + {plugin: ({repo: $r, ref: $f} + (if $s == "" then {} elif $s == "\"\"" then {sha: ""} else {sha: $s} end))}' > .codeo/config.json
        base_json=$base run
        base_json=""
        if [[ $verdict == ok ]]; then
            grep -q '^ok plugin-allow: ' <<<"$out" || fail "row '$repo $ref $base' should pass: $(plugin_allow_row)"
        else
            grep -q '^fail plugin-allow: ' <<<"$out" || fail "row '$repo $ref $base' should fail: $(plugin_allow_row)"
        fi
    done < "$plugin_root/tests/plugin-allow.tsv"
    [[ $n -ge 20 ]] || fail "the table has only $n rows"
}

doctor_markdown_has_a_plugin_pin_row() {
    jq --arg r "v$plugin_version" '.plugin = {repo: "o/codeo", ref: $r, sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    # Installed in active engine -> ✅
    jq -n --arg v "$plugin_version" '{plugins: {"codeo@codeo": [{scope: "user", version: $v}]}}' > "$work/plugins-md.json"
    CODEO_PLUGINS_FILE="$work/plugins-md.json" run --markdown
    grep -q '^| plugin-pin | ✅ | ' <<<"$out" || fail "no plugin-pin row: $out"
    # Not installed in active engine (running from tree) -> ⚠️, exit 0
    CODEO_PLUGINS_FILE="$work/absent-plugins-md.json" run --markdown
    [[ $rc -eq 0 ]] || fail "uninstalled tree match should exit 0: $out"
    grep -q '^| plugin-pin | ⚠️ | codeo is not installed in claude (running from tree ' <<<"$out" || fail "no uninstalled warning row: $out"
    # Not installed in agy mode -> ⚠️ naming agy and --engine agy, exit 0
    mkdir -p "$work/agy-plugins-no-codeo/superpowers/skills"
    CODEO_HOST_MODE=agy CODEO_AGY_PLUGINS_DIR="$work/agy-plugins-no-codeo" run --markdown
    [[ $rc -eq 0 ]] || fail "uninstalled agy tree match should exit 0: $out"
    grep -q '^| plugin-pin | ⚠️ | codeo is not installed in agy (running from tree ' <<<"$out" || fail "no uninstalled agy warning row: $out"
    grep -qF -- '--engine agy' <<<"$out" || fail "agy install hint missing --engine agy: $out"
    jq '.plugin = {repo: "o/codeo", ref: "v0.0.1"}' <<<"$healthy" > .codeo/config.json
    run --markdown
    grep -q '^| plugin-pin | ❌ | ' <<<"$out" || fail "no failing plugin-pin row: $out"
}

doctor_markdown_prints_one_row_per_check() {
    echo "$healthy" > .codeo/config.json
    run --markdown
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc"
    [[ $(sed -n 1p <<<"$out") == '| Check | Status | Detail |' ]] || fail "no header: $out"
    [[ $(sed -n 2p <<<"$out") == '|---|---|---|' ]] || fail "no separator: $out"
    [[ $(grep -c '^| .* | \(✅\|⚠️\) |' <<<"$out") -eq 23 ]] || fail "expected twenty-three ok rows: $out"
    [[ $(grep -c '^ok ' <<<"$out") -eq 0 ]] || fail "plain lines leaked: $out"
    local order; order=$(sed -n '3,$p' <<<"$out" | cut -d'|' -f2 | tr -d ' ' | paste -sd, -)
    [[ $order == config,schema,plugin-pin,plugin-allow,codename,config-keys,gh-auth,gh-scopes,board,ruleset,ruleset-base,ruleset-review,ruleset-bypass,ruleset-branches,ruleset-tags,ruleset-claims,commit-signing,secret-scanning,suites,deps,git-identity,overlays,superpowers ]] || fail "wrong order: $order"
}

doctor_markdown_marks_an_unverified_row() {
    echo "$healthy" > .codeo/config.json
    CODEO_PLUGINS_FILE="$work/absent-plugins.json" run
    local base_rc=$rc
    grep -qxF 'ok superpowers: cannot verify' <<<"$out" || fail "plain run does not print ok for an unverified row: $out"
    CODEO_PLUGINS_FILE="$work/absent-plugins.json" run --markdown
    grep -qxF '| superpowers | ⚠️ | cannot verify |' <<<"$out" || fail "no warning row: $out"
    [[ $rc -eq $base_rc ]] || fail "markdown exit $rc differs from plain exit $base_rc"
    echo '{"version":2,"plugins":{"superpowers@superpowers-marketplace":[{}]}}' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    [[ $rc -eq $base_rc ]] || fail "an unverified row changed the exit status: $rc vs $base_rc"
}

doctor_markdown_keeps_an_informational_row_verified() {
    echo "$healthy" > .codeo/config.json
    run --markdown
    grep -qxF '| codename | ✅ | not set |' <<<"$out" || fail "codename row not verified: $out"
    grep -qxF '| plugin-pin | ✅ | not pinned |' <<<"$out" || fail "plugin-pin row not verified: $out"
}

doctor_markdown_marks_a_failing_check() {
    echo "$healthy" > .codeo/config.json
    GH_CHECKS="tests" run --markdown
    local md_rc=$rc md_out=$out
    [[ $md_rc -ne 0 ]] || fail "expected non-zero"
    out=$md_out
    grep -qxF '| ruleset | ❌ | main does not require: qc-verdict |' <<<"$md_out" || fail "no failing row"
    [[ $(grep -c '^| .* | ❌ |' <<<"$md_out") -eq 1 ]] || fail "expected exactly one failing row"
    [[ $(grep -c '^| .* | \(✅\|⚠️\) |' <<<"$md_out") -eq 22 ]] || fail "other rows not ok"
    GH_CHECKS="tests" run
    [[ $rc -eq $md_rc ]] || fail "plain exit $rc differs from markdown exit $md_rc"
}

doctor_markdown_keeps_a_pipe_in_one_cell() {
    codename_line '"a|b"'
    run --markdown
    local row header
    row=$(grep '^| codename | ' <<<"$out") || fail "no codename row"
    grep -qF '| codename | ❌ | "a\|b" is not valid: ' <<<"$row" || fail "pipe not escaped: $row"
    header=$(sed -n 1p <<<"$out")
    [[ $(sed 's/\\|//g' <<<"$row" | tr -cd '|' | wc -c) -eq $(tr -cd '|' <<<"$header" | wc -c) ]] || fail "cell count differs: $row"
}

doctor_without_the_flag_is_unchanged() {
    echo "$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc"
    ! grep -q '^|' <<<"$out" || fail "a table line in plain output"
    [[ $(grep -c '^ok ' <<<"$out") -eq 23 ]] || fail "expected twenty-three ok lines"
}

doctor_git_identity_names_missing_git() {
    echo "$healthy" > .codeo/config.json
    local saved=$PATH
    PATH=$(path_without_names git)
    out=$(bash "$script" 2>&1) && rc=0 || rc=$?
    PATH=$saved
    grep -qxF 'fail git-identity: git is not installed' <<<"$out" || fail "missing git not named: $out"
}

doctor_actions_policy_checks_qc_verdict_workflow() {
    echo "$healthy" > .codeo/config.json
    # Without .github/workflows/qc-verdict.yml, no actions-policy row is printed.
    rm -rf .github
    run
    ! grep -q ' actions-policy:' <<<"$out" || fail "actions-policy row printed without workflow: $out"
    # With workflow not using pull_request_target, still not printed.
    mkdir -p .github/workflows
    printf 'name: qc-verdict\non:\n  pull_request:\n' > .github/workflows/qc-verdict.yml
    run
    ! grep -q ' actions-policy:' <<<"$out" || fail "actions-policy row printed without pull_request_target: $out"
    # With pull_request_target and an active matching policy -> ok.
    printf 'name: qc-verdict\non:\n  pull_request_target:\n' > .github/workflows/qc-verdict.yml
    run
    grep -qxF 'ok actions-policy: active policy "Allow pull_request_target for qc-verdict" allows pull_request_target for .github/workflows/qc-verdict.yml' <<<"$out" || fail "active policy did not pass: $out"
    # Deleted (empty list) -> fail naming the policy and fix.
    GH_AP_LIST='{"total_count":0,"policies":[]}' run
    [[ $rc -ne 0 ]] || fail "deleted policy exited 0"
    grep -q '^fail actions-policy: no active Actions policy allows pull_request_target for \.github/workflows/qc-verdict\.yml; create it from \.github/actions-policies/qc-verdict\.json' <<<"$out" || fail "deleted policy message wrong: $out"
    # Disabled policy (enforcement != active) -> fail.
    GH_AP_LIST='{"total_count":1,"policies":[{"id":99,"name":"Allow pull_request_target for qc-verdict","enforcement":"disabled"}]}' run
    [[ $rc -ne 0 ]] || fail "disabled policy exited 0"
    grep -q '^fail actions-policy: ' <<<"$out" || fail "disabled policy did not fail: $out"
    # Active policy missing the pull_request_target rule -> fail.
    GH_AP_DETAIL='{"id":99,"name":"Other","enforcement":"active","conditions":{"workflow_path":{"include":[".github/workflows/qc-verdict.yml"],"exclude":[]}},"rules":[{"type":"restrict_action_events","parameters":{"allowed_events":["push"]}}]}' run
    [[ $rc -ne 0 ]] || fail "wrong-rule policy exited 0"
    grep -q '^fail actions-policy: ' <<<"$out" || fail "wrong-rule policy did not fail: $out"
    # API lookup/permission error -> unverified (⚠️), not a false pass ✅.
    GH_AP_LIST_ERR='gh: Forbidden (HTTP 403)' run --markdown
    grep -qF '| actions-policy | ⚠️ | cannot verify Actions policies for acme/widgets:' <<<"$out" || fail "API error did not report warning: $out"
    rm -rf .github
}

doctor_git_identity_ok_when_both_are_set() {
    echo "$healthy" > .codeo/config.json
    run
    grep -qxF 'ok git-identity: tester <tester@example.com>' <<<"$out" || fail "no git-identity ok line: $out"
}

doctor_git_identity_names_only_what_is_missing() {
    echo "$healthy" > .codeo/config.json
    git config --global --unset user.email
    run
    grep -qxF 'fail git-identity: user.email is not set; run: git config --global user.email "you@example.com"' <<<"$out" || fail "no email failure: $out"
    ! grep -q "git-identity.*user.name" <<<"$out" || fail "user.name named although set: $out"
    git config --global user.email tester@example.com
    git config --global --unset user.name
    run
    grep -qxF 'fail git-identity: user.name is not set; run: git config --global user.name "Your Name"' <<<"$out" || fail "no name failure: $out"
    ! grep -q "git-identity.*user.email" <<<"$out" || fail "user.email named although set: $out"
    git config --global --unset user.email
    run
    grep -qxF 'fail git-identity: user.name is not set; run: git config --global user.name "Your Name"; user.email is not set; run: git config --global user.email "you@example.com"' <<<"$out" || fail "no combined failure: $out"
    [[ $(grep -c '^fail git-identity' <<<"$out") -eq 1 ]] || fail "not one line: $out"
    run --markdown
    grep -q '^| git-identity | ❌ |' <<<"$out" || fail "no failing markdown row: $out"
    git config --global user.name tester
    git config --global user.email tester@example.com
}

doctor_rejects_an_unknown_argument() {
    echo "$healthy" > .codeo/config.json
    local so se
    so=$(bash "$script" --markdwon 2>"$work/stderr") && rc=0 || rc=$?
    se=$(cat "$work/stderr"); out="$so $se"
    [[ $rc -eq 2 ]] || fail "expected exit 2, got $rc"
    [[ -z $so ]] || fail "stdout not empty"
    [[ $se == "usage: doctor.sh"* ]] || fail "no usage on stderr"
}

doctor_help_prints_usage_and_exits_zero() {
    echo "$healthy" > .codeo/config.json
    local a so
    for a in --help -h "--markdown --help"; do
        # shellcheck disable=SC2086
        so=$(bash "$script" $a 2>"$work/stderr") && rc=0 || rc=$?
        [[ $rc -eq 0 ]] || fail "$a: expected exit 0, got $rc"
        [[ $so == *"usage: doctor.sh [--markdown]"* ]] || fail "$a: no usage on stdout"
        [[ $so == *"--team"* ]] || fail "$a: --team missing from help"
        [[ ! -s $work/stderr ]] || fail "$a: stderr not empty"
    done
    out=$so
}

doctor_config_keys_ok_for_a_healthy_config() {
    echo "$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "wrong line: $out"
}

doctor_config_keys_accepts_tools() {
    jq '.tools = ["jq"]' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "wrong line: $out"
}

doctor_config_keys_accepts_review_agy() {
    jq '.review = {agy: {command: "agy", model: "m", effort: "high", timeout: 600, repoContext: false}}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "wrong line: $out"
}

doctor_config_keys_accepts_wiki_publish() {
    jq '.wiki = {publish: true}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "wrong line: $out"
}

doctor_config_keys_accepts_prune_keep() {
    jq '.prune = {keep: 25}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "wrong line: $out"
}

doctor_config_keys_names_a_misspelt_wiki_publish() {
    jq '.wiki = {publsh: true}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    [[ $(keys_line) == 'fail config-keys: unknown key wiki.publsh (misspelt, or written for a newer codeo); did you mean wiki.publish?' ]] || fail "wiki.publsh: $out"
}

doctor_config_keys_names_a_misspelt_key_with_its_nearest_known_key() {
    local line
    jq '.enviroment = {}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key enviroment (misspelt, or written for a newer codeo); did you mean environment?' ]] || fail "top level: $line"
    jq '.board.gateProjct = 3' <<<"$healthy" > .codeo/config.json
    run
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key board.gateProjct (misspelt, or written for a newer codeo); did you mean board.gateProject?' ]] || fail "board: $line"
    jq '.environment = {hooks: {preflght: "true"}}' <<<"$healthy" > .codeo/config.json
    run
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key environment.hooks.preflght (misspelt, or written for a newer codeo); did you mean environment.hooks.preflight?' ]] || fail "hooks: $line"
    [[ $(wc -l <<<"$out") -eq 23 ]] || fail "other checks did not print: $out"
}

doctor_config_keys_reaches_into_arrays_of_objects() {
    jq '.suites[0].tests = "x"' <<<"$healthy" > .codeo/config.json
    run
    [[ $(keys_line) == 'fail config-keys: unknown key suites.[].tests (misspelt, or written for a newer codeo); did you mean suites.[].test?' ]] || fail "suite key: $out"
}

doctor_config_keys_gives_no_hint_when_nothing_is_one_edit_away() {
    jq '.futureThing = {deep: 1}' <<<"$healthy" > .codeo/config.json
    run
    [[ $(keys_line) == 'fail config-keys: unknown key futureThing (misspelt, or written for a newer codeo)' ]] || fail "future key: $out"
}

doctor_config_keys_lets_the_free_maps_name_anything() {
    jq '.board.statuses = {ready: "Todo", "Any Thing": "x", deep: {a: 1}} | .labelTypes = {enhancement: "feat", "my label": "chore"}' <<<"$healthy" > .codeo/config.json
    GH_STATUS_OPTS="Backlog,Todo,In progress,In review,Done" run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "free map: $out"
}

doctor_config_keys_names_every_unknown_key_on_one_line() {
    local line
    jq '.enviroment = {} | .board.gateProjct = 3 | .environment = {hooks: {preflght: "x"}}' <<<"$healthy" > .codeo/config.json
    run
    [[ $(grep -c '^fail config-keys: ' <<<"$out") -eq 1 ]] || fail "not one line: $out"
    line=$(keys_line)
    for k in enviroment board.gateProjct environment.hooks.preflght; do
        [[ $line == *"unknown key"*"$k"* ]] || fail "$k not named: $line"
    done
    [[ $line == *', '* ]] || fail "keys not joined with a comma: $line"
}

doctor_config_keys_is_skipped_when_the_config_is_unusable() {
    echo '{ not json' > .codeo/config.json
    run
    grep -qxF 'fail config-keys: skipped: config is unusable' <<<"$out" || fail "unusable config: $out"
}

doctor_config_keys_passes_every_config_the_project_ships() {
    local f d
    for f in "$plugin_root/.codeo/config.json" "$plugin_root"/examples/*/.codeo/config.json; do
        [[ -f $f ]] || continue
        cp "$f" .codeo/config.json
        run
        grep -qxF 'ok config-keys: every key is known' <<<"$out" || fail "$f: $(grep 'config-keys' <<<"$out")"
    done
    d="$work/setup-repo"
    git init -q "$d"; git -C "$d" remote add origin https://github.com/acme/widgets.git; git -C "$d" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
    (cd "$d" && bash "$plugin_root/scripts/setup.sh" >/dev/null 2>&1) || fail "setup.sh failed"
    cp "$d/.codeo/config.json" .codeo/config.json
    run
    grep -qxF 'ok config-keys: every key is known' <<<"$out" || fail "setup.sh config: $(grep 'config-keys' <<<"$out")"
    (cd "$d" && rm -rf .codeo docs && bash "$plugin_root/scripts/setup.sh" --stack dotnet >/dev/null 2>&1) || fail "setup.sh --stack failed"
    cp "$d/.codeo/config.json" .codeo/config.json
    run
    grep -qxF 'ok config-keys: every key is known' <<<"$out" || fail "setup.sh --stack config: $(grep 'config-keys' <<<"$out")"
}

config_keys_table_lists_plugin_allow_and_sha() {
    local k header
    header=$(awk 'NR>1 && !/^#/{exit} {print}' "$plugin_root/lib/env.sh")
    for k in plugin.allow plugin.allow.[] plugin.sha; do
        grep -qxF "$k" "$plugin_root/lib/config-keys.tsv" || fail "$k is not in lib/config-keys.tsv"
    done
    grep -q 'plugin{repo,ref,sha,allow\[\]}' <<<"$header" || fail 'lib/env.sh header does not list plugin sha and allow'
    echo '{"plugin":{"repo":"a/b","ref":"v1.0.0","sha":"x","allow":["a/b"]}}' | jq --argjson h "$healthy" '. as $p | $h + $p' > .codeo/config.json
    run
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "doctor does not know the keys: $out"
}

doctor_markdown_has_a_config_keys_row() {
    echo "$healthy" > .codeo/config.json
    run --markdown
    grep -qxF '| config-keys | ✅ | every key is known |' <<<"$out" || fail "no ok row: $out"
    jq '.enviroment = {}' <<<"$healthy" > .codeo/config.json
    run --markdown
    grep -q '^| config-keys | ❌ | unknown key enviroment ' <<<"$out" || fail "no failing row: $out"
}

doctor_skill_runs_the_script_with_the_flag() {
    local f="$plugin_root/skills/doctor/SKILL.md"
    grep -qF 'bash "${CLAUDE_PLUGIN_ROOT}/scripts/doctor.sh" --markdown' "$f" || fail "skill does not pass --markdown"
    grep -qF 'Report its output verbatim' "$f" || fail "skill lost the verbatim sentence"
}

doctor_skill_is_cheap_and_names_no_row_counts() {
    local f="$plugin_root/skills/doctor/SKILL.md"
    grep -qx 'model: haiku' "$f" || fail "doctor skill is not on haiku"
    local bad
    for bad in 'twenty' 'six that print' 'always print'; do
        ! grep -qF "$bad" "$f" || fail "doctor skill still says: $bad"
    done
}

doctor_docs_describe_the_new_rows() {
    local sect
    sect=$(awk '/^## doctor$/{f=1;next} /^## meta$/{f=0} f' "$plugin_root/docs/skills.md")
    local want
    for want in 'git-identity' 'host-service' '⚠️' 'CLAUDE_CONFIG_DIR'; do
        grep -qF -- "$want" <<<"$sect" || fail "docs/skills.md doctor section does not mention $want"
    done
}

# host-service: a stub home-launch.sh in the scratch project; hs_stub <exit> <stdout> <stderr> writes it and logs each call.
hs_stub() {
    mkdir -p .devcontainer/scripts "$work/hs-serve"; : > "$work/in-container"; : > "$work/hs.log"; : > "$work/hs-env.log"
    printf '#!/usr/bin/env bash\necho "$*" >> "%s"\necho "CODEO_POOL_TIMEOUT=${CODEO_POOL_TIMEOUT:-}" >> "%s"\n[[ -z %q ]] || printf "%%s\\n" %q\n[[ -z %q ]] || printf "%%s\\n" %q >&2\nexit %s\n' \
        "$work/hs.log" "$work/hs-env.log" "$2" "$2" "$3" "$3" "$1" > .devcontainer/scripts/home-launch.sh
}
hs_run() { CODEO_DOCKERENV="$work/in-container" CODEO_SERVE_DIR="$work/hs-serve" run --run-probes "$@"; }
hs_run_default() { CODEO_DOCKERENV="$work/in-container" CODEO_SERVE_DIR="$work/hs-serve" run "$@"; }
hs_cleanup() { rm -rf .devcontainer "$work/hs-serve"; }

doctor_host_service_answered_is_ok() {
    echo "$healthy" > .codeo/config.json
    hs_stub 0 'mac: serve: ready' ''
    # Default read-only mode does NOT execute an uncommitted/modified working-tree home-launch.sh.
    hs_run_default --markdown
    [[ ! -s "$work/hs.log" ]] || fail "modified working-tree home-launch.sh executed without --run-probes: $(cat "$work/hs.log")"
    grep -qF '| host-service | ⚠️ | not checked: working-tree .devcontainer/scripts/home-launch.sh differs from origin/main; pass --run-probes to run |' <<<"$out" ||
        fail "default read-only host-service row wrong: $out"
    hs_run
    grep -qxF 'ok host-service: mac: serve: ready' <<<"$out" || fail "no ok row: $out"
    grep -qx 'ping' "$work/hs.log" || fail "ping not called: $(cat "$work/hs.log")"
    hs_cleanup
}

doctor_host_service_pool_names_hosts_that_did_not_answer() {
    echo "$healthy" > .codeo/config.json
    hs_stub 0 'a: serve: ready' 'b: did not answer'
    hs_run
    grep -qxF 'ok host-service: a: serve: ready; b: did not answer' <<<"$out" || fail "detail wrong: $out"
    hs_cleanup
}

doctor_host_service_silent_is_unverified_not_a_failure() {
    echo "$healthy" > .codeo/config.json
    run; local base=$rc
    hs_stub 3 '' ''
    hs_run
    grep -qxF 'ok host-service: no host answered; /codeo:init falls back to the manual start' <<<"$out" || fail "silent row wrong: $out"
    [[ $rc -eq $base ]] || fail "rc $rc differs from baseline $base"
    hs_run --markdown
    grep -qF '| host-service | ⚠️ |' <<<"$out" || fail "no warning mark: $out"
    hs_cleanup
}

doctor_host_service_refused_fails() {
    echo "$healthy" > .codeo/config.json
    hs_stub 1 '' 'home-launch: bad pool.conf'
    hs_run
    grep -qxF 'fail host-service: home-launch: bad pool.conf' <<<"$out" || fail "no fail row: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    hs_cleanup
}

doctor_host_service_pool_refused_by_every_host_fails() {
    echo "$healthy" > .codeo/config.json
    hs_stub 0 $'a: serve: refused: key not accepted\nb: serve: refused' ''
    hs_run
    grep -qxF 'fail host-service: a: serve: refused: key not accepted' <<<"$out" || fail "no fail row: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    hs_stub 0 'a: serve: refused' 'b: did not answer'
    hs_run
    grep -qxF 'fail host-service: a: serve: refused' <<<"$out" || fail "refusal beside a silent host did not fail: $out"
    hs_stub 0 $'a: serve: refused\nb: serve: ready' ''
    hs_run
    grep -qxF 'ok host-service: a: serve: refused; b: serve: ready' <<<"$out" || fail "a usable host did not keep the row ok: $out"
    hs_cleanup
}

doctor_host_service_silent_names_a_broken_setup() {
    local msg
    echo "$healthy" > .codeo/config.json
    for msg in 'home-launch: no host service configured' 'home-launch: ssh is not installed'; do
        hs_stub 3 '' "$msg"
        hs_run
        grep -qxF "ok host-service: ${msg#home-launch: }; /codeo:init falls back to the manual start" <<<"$out" || fail "reason lost for $msg: $out"
    done
    hs_stub 3 '' 'a: did not answer'
    hs_run
    grep -qxF 'ok host-service: no host answered; /codeo:init falls back to the manual start' <<<"$out" || fail "plain silence changed: $out"
    hs_cleanup
}

doctor_host_service_prints_nothing_outside_a_container_or_without_the_serve_directory() {
    echo "$healthy" > .codeo/config.json
    hs_stub 0 'mac: serve: ready' ''
    CODEO_DOCKERENV="$work/absent" CODEO_SERVE_DIR="$work/hs-serve" run
    ! grep -q ' host-service:' <<<"$out" || fail "row outside a container: $out"
    CODEO_DOCKERENV="$work/in-container" CODEO_SERVE_DIR="$work/hs-absent" run
    ! grep -q ' host-service:' <<<"$out" || fail "row without the serve dir: $out"
    [[ ! -s $work/hs.log ]] || fail "script ran: $(cat "$work/hs.log")"
    rm .devcontainer/scripts/home-launch.sh
    hs_run
    ! grep -q ' host-service:' <<<"$out" || fail "row without the script: $out"
    hs_cleanup
}

doctor_host_service_without_timeout_runs_nothing() {
    echo "$healthy" > .codeo/config.json
    hs_stub 0 'mac: serve: ready' ''
    local saved=$PATH; PATH=$(path_without "$work/no-timeouts-hs" timeout gtimeout)
    hs_run
    local plain=$out
    hs_run --markdown
    local md=$out
    PATH=$saved
    grep -qxF 'ok host-service: not checked: no timeout or gtimeout on PATH' <<<"$plain" || fail "row wrong: $plain"
    [[ ! -s $work/hs.log ]] || fail "script ran without a bound: $(cat "$work/hs.log")"
    grep -qF '| host-service | ⚠️ |' <<<"$md" || fail "no warning mark: $md"
    hs_cleanup
}

doctor_host_service_hung_pool_is_unverified_and_timeout_paths_work() {
    local code
    echo "$healthy" > .codeo/config.json
    # A pool whose every host hung ("serve: docker did not answer") must be ⚠️, not ✅, and passes CODEO_POOL_TIMEOUT=10.
    hs_stub 0 $'a: serve: docker did not answer\nb: serve: docker did not answer' ''
    hs_run --markdown
    grep -qF '| host-service | ⚠️ |' <<<"$out" || fail "hung pool was not marked warning: $out"
    grep -qxF 'CODEO_POOL_TIMEOUT=10' "$work/hs-env.log" || fail "CODEO_POOL_TIMEOUT=10 did not reach home-launch.sh: $(cat "$work/hs-env.log")"
    # A pool with one hung host and one healthy host stays ✅.
    hs_stub 0 $'a: serve: docker did not answer\nb: serve: ready' ''
    hs_run --markdown
    grep -qF '| host-service | ✅ |' <<<"$out" || fail "pool with a healthy host was not ok: $out"
    # Timeout exit codes 124 and 137 both report ⚠️ "no answer within 40 s".
    for code in 124 137; do
        hs_stub "$code" '' ''
        hs_run --markdown
        grep -qF '| host-service | ⚠️ | no answer within 40 s |' <<<"$out" || fail "exit $code did not report 40s warning: $out"
    done
    hs_cleanup
}

# Runs doctor as if in a dev container (a file stands in for /.dockerenv), outside a sandbox.
tools_run() {
    : > "$work/fake-dockerenv"
    CODEO_DOCKERENV="$work/fake-dockerenv" CODEO_CONTAINERENV="$work/absent-containerenv" CODEO_SANDBOX_MARK="$work/absent-mark" run "$@"
}
tools_config() { jq --argjson t "$1" '.tools = $t' <<<"$healthy" > .codeo/config.json; }

doctor_tools_fails_naming_every_missing_tool() {
    tools_config '["nosuchtool-a","jq","nosuchtool-b"]'
    tools_run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    [[ $(grep -c '^fail tools: ' <<<"$out") -eq 1 ]] || fail "expected one tools failure: $out"
    grep -qxF 'fail tools: not installed in this container: nosuchtool-a, nosuchtool-b; add each to the Project toolchain section of .devcontainer/Dockerfile and rebuild the container, or remove it from tools in .codeo/config.json' <<<"$out" || fail "wrong text: $out"
}

doctor_tools_is_ok_when_all_resolve() {
    tools_config '["jq","git"]'
    tools_run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -qxF 'ok tools: 2 declared, all resolve' <<<"$out" || fail "no ok row: $out"
}

doctor_tools_prints_no_row_without_a_list() {
    echo "$healthy" > .codeo/config.json
    tools_run
    ! grep -q '^[a-z]* tools:' <<<"$out" || fail "row for absent key: $out"
    tools_config '[]'
    tools_run
    ! grep -q '^[a-z]* tools:' <<<"$out" || fail "row for empty list: $out"
}

doctor_tools_checks_host_checkout_with_advisory_and_host_suite_severity() {
    # All declared tools resolve on host -> ✅
    tools_config '["jq","git"]'
    CODEO_DOCKERENV="$work/absent-a" CODEO_CONTAINERENV="$work/absent-b" CODEO_SANDBOX_MARK="$work/absent-mark" run --markdown
    [[ $rc -eq 0 ]] || fail "all tools resolved on host should exit 0: $out"
    grep -qxF '| tools | ✅ | 2 declared, all resolve |' <<<"$out" || fail "host all-resolve row wrong: $out"

    # Missing tool NOT referenced by a host-runner suite -> ⚠️ (exit 0)
    tools_config '["nosuchtool-a"]'
    CODEO_DOCKERENV="$work/absent-a" CODEO_CONTAINERENV="$work/absent-b" CODEO_SANDBOX_MARK="$work/absent-mark" run --markdown
    [[ $rc -eq 0 ]] || fail "advisory missing tool on host should exit 0: $out"
    grep -qxF '| tools | ⚠️ | not installed on this host: nosuchtool-a (advisory; install locally if needed on this host) |' <<<"$out" || fail "host advisory row wrong: $out"

    # Missing tool referenced ONLY by a container-runner suite -> still ⚠️ (exit 0)
    jq '.tools = ["nosuchtool-a"] | .suites = [{"name":"s","paths":["a"],"runner":"container","build":"nosuchtool-a --check","test":"jq --version"}]' <<<"$healthy" > .codeo/config.json
    CODEO_DOCKERENV="$work/absent-a" CODEO_CONTAINERENV="$work/absent-b" CODEO_SANDBOX_MARK="$work/absent-mark" run --markdown
    [[ $rc -eq 0 ]] || fail "container-suite tool missing on host should exit 0: $out"
    grep -qxF '| tools | ⚠️ | not installed on this host: nosuchtool-a (advisory; install locally if needed on this host) |' <<<"$out" || fail "container-suite host row wrong: $out"

    # Missing tool referenced by a host-runner suite's preflight -> ❌ (exit 1)
    jq '.tools = ["nosuchtool-a"] | .suites = [{"name":"s","paths":["a"],"runner":"host","build":"git status","test":"jq --version","preflight":"nosuchtool-a --version"}]' <<<"$healthy" > .codeo/config.json
    CODEO_DOCKERENV="$work/absent-a" CODEO_CONTAINERENV="$work/absent-b" CODEO_SANDBOX_MARK="$work/absent-mark" run --markdown
    [[ $rc -ne 0 ]] || fail "host-suite missing tool should fail: $out"
    grep -qxF '| tools | ❌ | not installed on this host (required by a host-runner suite): nosuchtool-a; install them locally or switch the suite runner to container |' <<<"$out" || fail "host-suite fail row wrong: $out"
}

doctor_tools_checks_sandbox_like_host() {
    tools_config '["nosuchtool-a"]'
    : > "$work/fake-dockerenv"; : > "$work/mark"
    CODEO_DOCKERENV="$work/fake-dockerenv" CODEO_CONTAINERENV="$work/absent-b" CODEO_SANDBOX_MARK="$work/mark" run --markdown
    [[ $rc -eq 0 ]] || fail "advisory missing tool in sandbox should exit 0: $out"
    grep -qxF '| tools | ⚠️ | not installed on this host: nosuchtool-a (advisory; install locally if needed on this host) |' <<<"$out" || fail "sandbox advisory row wrong: $out"
}

doctor_codeo_cli_checks_host_freshness_and_skips_containers() {
    local cli_dir="$work/cli-bin"
    mkdir -p "$cli_dir" .devcontainer
    : > .devcontainer/codeo

    # 1. Host checkout with container files and no codeo on PATH -> ⚠️ (exit 0)
    jq --arg r "v$plugin_version" '.plugin = {repo: "acme/codeo", ref: $r, sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    run --markdown
    [[ $rc -eq 0 ]] || fail "missing codeo CLI should exit 0: $out"
    grep -qF '| codeo-cli | ⚠️ | codeo host command is not on PATH; install with: curl -fsSL https://raw.githubusercontent.com/acme/codeo/main/install.sh \| bash -s -- --cli-only |' <<<"$out" || fail "missing codeo-cli row wrong: $out"

    # 2. Matching codeo on PATH -> ✅
    printf '#!/usr/bin/env bash\necho "codeo %s"\n' "$plugin_version" > "$cli_dir/codeo"
    chmod +x "$cli_dir/codeo"
    PATH="$cli_dir:$PATH" run --markdown
    [[ $rc -eq 0 ]] || fail "matching codeo CLI failed: $out"
    grep -qxF "| codeo-cli | ✅ | codeo $plugin_version on PATH, matches plugin.ref (v$plugin_version) |" <<<"$out" || fail "matching codeo-cli row wrong: $out"

    # 3. Skewed codeo on PATH -> ⚠️ (exit 0)
    printf '#!/usr/bin/env bash\necho "codeo 0.1.0"\n' > "$cli_dir/codeo"
    PATH="$cli_dir:$PATH" run --markdown
    [[ $rc -eq 0 ]] || fail "skewed codeo CLI should exit 0: $out"
    grep -qxF "| codeo-cli | ⚠️ | codeo 0.1.0 on PATH does not match plugin.ref (v$plugin_version); run codeo update --version v$plugin_version |" <<<"$out" || fail "skewed codeo-cli row wrong: $out"

    # 4. Unpinned project with codeo on PATH -> ✅
    echo "$healthy" > .codeo/config.json
    PATH="$cli_dir:$PATH" run --markdown
    [[ $rc -eq 0 ]] || fail "unpinned codeo CLI failed: $out"
    grep -qxF '| codeo-cli | ✅ | codeo 0.1.0 on PATH |' <<<"$out" || fail "unpinned codeo-cli row wrong: $out"

    # 5. Skipped inside dev container and sandbox
    : > "$work/cli-dockerenv"; : > "$work/cli-sbx"
    CODEO_DOCKERENV="$work/cli-dockerenv" PATH="$cli_dir:$PATH" run --markdown
    ! grep -q '| codeo-cli |' <<<"$out" || fail "codeo-cli printed inside dev container: $out"
    CODEO_SANDBOX_MARK="$work/cli-sbx" PATH="$cli_dir:$PATH" run --markdown
    ! grep -q '| codeo-cli |' <<<"$out" || fail "codeo-cli printed inside sandbox: $out"

    rm -rf .devcontainer "$cli_dir"
}

doctor_tools_ignores_suite_argument_tokens_and_lists_advisory_with_required() {
    # Argument tokens, quoted separators, and redirection targets must not mark a missing tool as required.
    jq '.tools = ["nosuchtool-a"] | .suites = [{"name":"s","paths":["a"],"runner":"host","build":"git status > nosuchtool-a","test":"bash tests/run.sh nosuchtool-a","preflight":"grep -E '\''a|nosuchtool-a'\'' /dev/null || echo \"x; nosuchtool-a\""}]' <<<"$healthy" > .codeo/config.json
    CODEO_DOCKERENV="$work/absent-a" CODEO_CONTAINERENV="$work/absent-b" CODEO_SANDBOX_MARK="$work/absent-mark" run --markdown
    [[ $rc -eq 0 ]] || fail "argument-only missing tool should exit 0: $out"
    grep -qxF '| tools | ⚠️ | not installed on this host: nosuchtool-a (advisory; install locally if needed on this host) |' <<<"$out" || fail "argument-only missing tool row wrong: $out"

    # Mixed required (command position in compound/env command) and advisory-only missing tools: list both.
    jq '.tools = ["nosuchtool-a","nosuchtool-b"] | .suites = [{"name":"s","paths":["a"],"runner":"host","build":"FOO=1 git status && env -i BAR=2 nosuchtool-a --flag nosuchtool-b","test":"jq --version"}]' <<<"$healthy" > .codeo/config.json
    CODEO_DOCKERENV="$work/absent-a" CODEO_CONTAINERENV="$work/absent-b" CODEO_SANDBOX_MARK="$work/absent-mark" run --markdown
    [[ $rc -ne 0 ]] || fail "mixed required+advisory missing tools should fail: $out"
    grep -qxF '| tools | ❌ | not installed on this host (required by a host-runner suite): nosuchtool-a; also missing (advisory): nosuchtool-b; install them locally or switch the suite runner to container |' <<<"$out" || fail "mixed tools fail row wrong: $out"
}

doctor_codeo_cli_preserves_prerelease_and_rejects_failing_version() {
    local cli_dir="$work/cli-edge-bin"
    mkdir -p "$cli_dir" .devcontainer
    : > .devcontainer/codeo

    # 1. Prerelease version against matching base pin -> shown verbatim as prerelease and flagged ⚠️ (not ✅)
    jq --arg r "v$plugin_version" '.plugin = {repo: "acme/codeo", ref: $r, sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    printf '#!/usr/bin/env bash\necho "codeo %s-dev"\n' "$plugin_version" > "$cli_dir/codeo"
    chmod +x "$cli_dir/codeo"
    PATH="$cli_dir:$PATH" run --markdown
    [[ $rc -eq 0 ]] || fail "prerelease codeo CLI should exit 0: $out"
    grep -qxF "| codeo-cli | ⚠️ | codeo ${plugin_version}-dev on PATH does not match plugin.ref (v$plugin_version); run codeo update --version v$plugin_version |" <<<"$out" || fail "prerelease pinned row wrong: $out"

    # 2. Prerelease version on unpinned project -> ✅ showing full prerelease string
    echo "$healthy" > .codeo/config.json
    PATH="$cli_dir:$PATH" run --markdown
    [[ $rc -eq 0 ]] || fail "unpinned prerelease codeo CLI failed: $out"
    grep -qxF "| codeo-cli | ✅ | codeo ${plugin_version}-dev on PATH |" <<<"$out" || fail "prerelease unpinned row wrong: $out"

    # 3. Failing `codeo --version` (even when printing a matching version) -> ⚠️ (not ✅)
    jq --arg r "v$plugin_version" '.plugin = {repo: "acme/codeo", ref: $r, sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    printf '#!/usr/bin/env bash\necho "codeo %s"\nexit 1\n' "$plugin_version" > "$cli_dir/codeo"
    PATH="$cli_dir:$PATH" run --markdown
    [[ $rc -eq 0 ]] || fail "failing codeo --version should exit 0 (advisory): $out"
    grep -qxF "| codeo-cli | ⚠️ | codeo --version exited 1 (codeo $plugin_version); run codeo update |" <<<"$out" || fail "failing codeo --version row wrong: $out"

    # 4. Failing `codeo --version` with no output -> ⚠️ (not ✅)
    printf '#!/usr/bin/env bash\nexit 126\n' > "$cli_dir/codeo"
    PATH="$cli_dir:$PATH" run --markdown
    [[ $rc -eq 0 ]] || fail "silent failing codeo --version should exit 0 (advisory): $out"
    grep -qxF '| codeo-cli | ⚠️ | codeo --version exited 126; run codeo update |' <<<"$out" || fail "silent failing codeo --version row wrong: $out"

    rm -rf .devcontainer "$cli_dir"
}

doctor_tools_fails_a_value_that_is_not_a_list() {
    tools_config '"jq"'
    tools_run
    grep -qxF 'fail tools: tools must be a list of command names, found string' <<<"$out" || fail "wrong text: $out"
}

doctor_tools_fails_an_entry_that_is_not_a_command_name() {
    local t want
    for t in '[""]' '["a b"]' '["a/b"]' '["jq",5]'; do
        tools_config "$t"
        tools_run
        [[ $rc -ne 0 ]] || fail "expected non-zero for $t"
        case $t in
            '[""]') want='fail tools: tools must be a list of command names; not a command name: ""' ;;
            '["a b"]') want='fail tools: tools must be a list of command names; not a command name: "a b"' ;;
            '["a/b"]') want='fail tools: tools must be a list of command names; not a command name: "a/b"' ;;
            *) want='fail tools: tools must be a list of command names; not a command name: 5' ;;
        esac
        grep -qxF "$want" <<<"$out" || fail "wrong text for $t: $out"
    done
}

doctor_tools_names_an_empty_entry() {
    tools_config '["jq",""]'
    tools_run
    grep -qxF 'fail tools: tools must be a list of command names; not a command name: ""' <<<"$out" || fail "wrong text: $out"
}

doctor_tools_quotes_an_entry_with_whitespace() {
    tools_config '[" jq"]'
    tools_run
    grep -qxF 'fail tools: tools must be a list of command names; not a command name: " jq"' <<<"$out" || fail "wrong text: $out"
}

doctor_tools_prints_no_row_when_the_config_is_unusable() {
    echo '{ not json' > .codeo/config.json
    tools_run
    ! grep -q '^[a-z]* tools:' <<<"$out" || fail "row for broken config: $out"
    tools_config '["nosuchtool-a"]'
    jq '.schema = 9' .codeo/config.json > .codeo/c.tmp && mv .codeo/c.tmp .codeo/config.json
    tools_run
    ! grep -q '^[a-z]* tools:' <<<"$out" || fail "row for schema 9: $out"
}

doctor_tools_row_appears_in_the_markdown_table() {
    tools_config '["jq"]'
    tools_run --markdown
    grep -q '^| tools | ✅ | 1 declared, all resolve |' <<<"$out" || fail "no ok row: $out"
    tools_config '["nosuchtool-a"]'
    tools_run --markdown
    grep -q '^| tools | ❌ | not installed in this container: nosuchtool-a' <<<"$out" || fail "no failing row: $out"
}

# gate.mode local: the ruleset reads are not made and the seven ruleset rows say so; a conditional gate row follows.
# gate_cfg <json> sets .gate in the scratch config; ssh is a stub answering GATE_SSH_RC (default 0) and logging.
mkdir -p "$work/sshbin"
cat > "$work/sshbin/ssh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "${SSH_LOG:-/dev/null}"
exit "${GATE_SSH_RC:-0}"
STUB
chmod +x "$work/sshbin/ssh"
gate_run() { PATH="$work/sshbin:$PATH" run "$@"; } # the stub ssh first; the PATH mirror was built before it existed
# gate_cfg also removes the user file, so no case sees another's; gate_user <json> writes it for the fixture's repository.
# gate_cfg_mac adds a macos suite alongside the gate config so tar/ssh Mac probes exercise the active Mac runner path.
gate_cfg() { rm -rf "$work/xdg"; jq -c --argjson g "$1" '.gate = $g' <<<"$healthy" > .codeo/config.json; }
gate_cfg_mac() { rm -rf "$work/xdg"; jq -c --argjson g "$1" '.gate = $g | .suites += [{"name":"mac","paths":["**"],"build":"true","test":"true","runner":"macos"}]' <<<"$healthy" > .codeo/config.json; }
gate_user() { mkdir -p "$work/xdg/codeo"; jq -n --argjson v "$1" '{"acme/widgets": $v}' > "$work/xdg/codeo/gate.json"; }

doctor_gate_local_verifies_all_rulesets_and_codeo_gate_check() {
    gate_cfg '{"mode":"local"}'
    : > "$work/gh.log"
    GH_LOG="$work/gh.log" GH_CHECKS="codeo/gate" GH_INTEGRATION="none" run
    grep -q 'rules/branches' "$work/gh.log" || fail "the base branch rules were not read: $(cat "$work/gh.log")"
    grep -q 'rulesets' "$work/gh.log" || fail "the rulesets were not read: $(cat "$work/gh.log")"
    ! grep -q 'not checked, gate.mode is local' <<<"$out" || fail "a ruleset row was skipped in local mode: $out"
    grep -q '^ok ruleset: main requires: codeo/gate; warning: no integration_id pinned' <<<"$out" || fail "missing unpinned codeo/gate warning: $out"
    grep -q '^ok ruleset-base: main has pull_request, non_fast_forward and deletion' <<<"$out" || fail "missing ruleset-base ok: $out"
    grep -q '^ok ruleset-review: main requires 1 approving review(s), code-owner review on' <<<"$out" || fail "missing ruleset-review ok: $out"
    grep -q '^ok ruleset-bypass: no actor bypasses main always or exempt' <<<"$out" || fail "missing ruleset-bypass ok: $out"
    grep -q '^ok ruleset-branches: ' <<<"$out" || fail "missing ruleset-branches ok: $out"
    grep -qxF 'ok ruleset-claims: no active branch ruleset blocks codeo-claim/** or codeo-live/**' <<<"$out" || fail "no ok claims row: $out"
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"

    # Missing codeo/gate check fails ruleset row in local mode
    GH_CHECKS="tests" run
    grep -qxF 'fail ruleset: main does not require: codeo/gate' <<<"$out" || fail "missing codeo/gate not failed: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 when codeo/gate missing: $out"

    # Weakened review count fails ruleset-review in local mode
    GH_CHECKS="codeo/gate" GH_APPROVALS=0 run
    grep -q '^fail ruleset-review: ' <<<"$out" || fail "0 approvals not failed in local mode: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 for 0 approvals in local mode: $out"

    # gate.appId verifies integration_id pinning on codeo/gate
    gate_cfg '{"mode":"local","appId":77777}'
    GH_CHECKS="codeo/gate" GH_INTEGRATION=77777 run
    grep -qxF 'ok ruleset: main requires: codeo/gate from integration id 77777' <<<"$out" || fail "matching appId not ok: $out"
    [[ $rc -eq 0 ]] || fail "expected exit 0 for matching appId: $out"

    GH_CHECKS="codeo/gate" GH_INTEGRATION="none" run
    grep -qxF 'fail ruleset: codeo/gate has integration id none, not 77777 (gate.appId)' <<<"$out" || fail "unpinned appId not failed: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 for unpinned appId: $out"
}

doctor_ruleset_review_solo_local() {
    local solo='[{"login":"a","permissions":{"push":true}},{"login":"r","permissions":{"push":false}}]'
    local none='requires 0 approving review(s); none needed: one collaborator has push access (gate.mode local)'
    local page='[{"login":"a","permissions":{"push":true}}]'
    gate_cfg '{"mode":"local"}'
    GH_CHECKS=codeo/gate GH_APPROVALS=0 GH_CODE_OWNER=false GH_COLLABORATORS=$solo run
    grep -qxF "ok ruleset-review: main $none" <<<"$out" || fail "solo not exempt: $out"
    [[ $rc -eq 0 ]] || fail "expected exit 0 for solo, got $rc: $out"
    GH_CHECKS=codeo/gate GH_APPROVALS=0 GH_COLLABORATORS=$solo run
    grep -qxF "ok ruleset-review: main $none; warning: code-owner review is on and still blocks a merge of owned files" <<<"$out" || fail "no code-owner warning: $out"
    [[ $rc -eq 0 ]] || fail "expected exit 0 with code-owner on, got $rc: $out"
    GH_CHECKS=codeo/gate GH_APPROVALS=0 run
    grep -q '^fail ruleset-review: ' <<<"$out" || fail "two writers exempted: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 for two writers, got $rc: $out"
    GH_CHECKS=codeo/gate GH_APPROVALS=0 GH_COLLABORATORS_ERR='HTTP 403' run
    grep -qxF 'fail ruleset-review: main requires 0 approving review(s), code-owner review on; could not count collaborators: HTTP 403' <<<"$out" || fail "403 not named: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 for 403, got $rc: $out"
    GH_CHECKS=codeo/gate GH_APPROVALS=0 GH_COLLABORATORS='{"message":"x"}' run
    grep -q '^fail ruleset-review: .*could not count collaborators: ' <<<"$out" || fail "unparseable read not failed: $out"
    GH_CHECKS=codeo/gate GH_APPROVALS=0 GH_COLLABORATORS='[]' run
    grep -qxF 'fail ruleset-review: main requires 0 approving review(s), code-owner review on' <<<"$out" || fail "no writers exempted: $out"
    GH_CHECKS=codeo/gate GH_APPROVALS=0 GH_COLLABORATORS="$page"$'\n'"$page" run
    grep -q '^fail ruleset-review: ' <<<"$out" || fail "a writer on a second page was not counted: $out"
    GH_CHECKS=codeo/gate GH_APPROVALS=0 GH_COLLABORATORS=$solo run --markdown
    grep -q '^| ruleset-review | ⚠️ |' <<<"$out" || fail "code-owner warning is not a warning row: $out"

    # The exemption follows the gate's effective requireApproval (scripts/gate.sh).
    local need='fail ruleset-review: main requires 0 approving review(s), code-owner review off'
    local gated="$need; the gate requires an approval (gate.requireApproval)"
    local ok="ok ruleset-review: main $none"
    local tpl=.github/rulesets/default-branch.json
    solo_run() { GH_CHECKS=codeo/gate GH_APPROVALS=0 GH_CODE_OWNER=false GH_COLLABORATORS=$solo run; }
    mkdir -p .github/rulesets
    cp "$plugin_root/templates/rulesets/default-branch.json" "$tpl"
    : > "$work/gh.log"
    GH_LOG="$work/gh.log" solo_run
    grep -qxF "$gated" <<<"$out" || fail "unset key with the template exempted: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 with the template, got $rc: $out"
    ! grep -q collaborators "$work/gh.log" || fail "counted collaborators although the gate requires an approval: $(cat "$work/gh.log")"
    gate_cfg '{"mode":"local","requireApproval":null}'
    solo_run
    grep -qxF "$gated" <<<"$out" || fail "null key with the template exempted: $out"
    gate_cfg '{"mode":"local","requireApproval":false}'
    solo_run
    grep -qxF "$ok" <<<"$out" || fail "false with the template not exempt: $out"
    [[ $rc -eq 0 ]] || fail "expected exit 0 for false, got $rc: $out"
    gate_cfg '{"mode":"local"}'
    jq '.bypass_actors = [{"actor_id":5,"actor_type":"RepositoryRole","bypass_mode":"always"}]' \
        "$plugin_root/templates/rulesets/default-branch.json" > "$tpl"
    solo_run
    grep -qxF "$ok" <<<"$out" || fail "bypass actor not exempt: $out"
    jq -n '{rules: [{type: "pull_request", parameters: {required_approving_review_count: 0}}]}' > "$tpl"
    solo_run
    grep -qxF "$ok" <<<"$out" || fail "a ruleset requiring 0 approvals not exempt: $out"
    jq -n '{rules: [(0, 1) | {type: "pull_request", parameters: {required_approving_review_count: .}}]}' > "$tpl"
    solo_run
    grep -qxF "$gated" <<<"$out" || fail "the highest approval count was not used: $out"
    jq 'del(.bypass_actors)' "$plugin_root/templates/rulesets/default-branch.json" > "$tpl"
    solo_run
    grep -qxF "$gated" <<<"$out" || fail "a ruleset without bypass_actors exempted: $out"
    rm -f "$tpl"
    cp "$plugin_root/templates/rulesets/default-branch.json" "$work/outside-ruleset.json"
    ln -s "$work/outside-ruleset.json" "$tpl"
    solo_run
    grep -qxF "$ok" <<<"$out" || fail "symlinked ruleset file not treated as absent: $out"
    rm -f "$tpl"
    gate_cfg '{"mode":"local","requireApproval":"true"}'
    solo_run
    grep -q '^fail ruleset-review: ' <<<"$out" || fail "a string requireApproval exempted: $out"

    gate_cfg '{"mode":"local","requireApproval":true}'
    solo_run
    grep -qxF "$gated" <<<"$out" || fail "requireApproval exempted: $out"
    gate_cfg '{"mode":"github"}'
    : > "$work/gh.log"
    GH_LOG="$work/gh.log" GH_CHECKS="tests qc-verdict" GH_APPROVALS=0 GH_COLLABORATORS=$solo run
    grep -q '^fail ruleset-review: ' <<<"$out" || fail "github mode exempted: $out"
    ! grep -q collaborators "$work/gh.log" || fail "github mode counted collaborators: $(cat "$work/gh.log")"
}

doctor_gate_local_fails_ruleset_claims_when_a_ruleset_blocks_them() {
    gate_cfg '{"mode":"local"}'
    GH_CHECKS="codeo/gate" GH_PREFIXES="refs/heads/**" run
    grep -qxF 'fail ruleset-claims: issue branches blocks codeo-claim/** and codeo-live/**: it covers them with creation, update, deletion, non_fast_forward or required_signatures' <<<"$out" || fail "no blocking fail: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc: $out"
    GH_CHECKS="codeo/gate" GH_PREFIXES="~ALL" GH_ISSUE_RULES="required_signatures" run
    grep -q '^fail ruleset-claims: issue branches blocks' <<<"$out" || fail "required_signatures not failed: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 (signatures), got $rc: $out"
    GH_CHECKS="codeo/gate" GH_PREFIXES="~ALL" GH_ISSUE_RULES="pull_request deletion non_fast_forward" run
    grep -qxF 'fail ruleset-claims: issue branches blocks codeo-claim/** and codeo-live/**: it covers them with creation, update, deletion, non_fast_forward or required_signatures' <<<"$out" || fail "blocking fail missing: $out"
    GH_CHECKS="codeo/gate" GH_EXCLUDE="refs/heads/codeo-claim/** refs/heads/codeo-live/**" run
    grep -qxF 'ok ruleset-claims: no active branch ruleset blocks codeo-claim/** or codeo-live/**' <<<"$out" || fail "excluded claims not ok: $out"
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
}

doctor_gate_local_claims_fails_when_the_rulesets_cannot_be_read() {
    local msg
    gate_cfg '{"mode":"local"}'
    GH_CHECKS="codeo/gate" GH_RULESET_LIST_FAIL=1 run
    grep -q '^fail ruleset-claims: could not read' <<<"$out" || fail "list unreadable: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 (list), got $rc: $out"
    GH_CHECKS="codeo/gate" GH_RULESET_FAIL=1 run
    grep -q '^fail ruleset-claims: could not read' <<<"$out" || fail "ruleset unreadable: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 (ruleset), got $rc: $out"
    for msg in "gh: API rate limit exceeded (HTTP 403)" "gh: Resource not accessible by integration (HTTP 403)"; do
        GH_CHECKS="codeo/gate" GH_RULESET_LIST_ERR="$msg" run
        grep -qxF "fail ruleset-claims: could not read rulesets of acme/widgets: $msg" <<<"$out" || fail "no fail for $msg: $out"
        [[ $rc -eq 1 ]] || fail "expected exit 1 ($msg), got $rc: $out"
    done
}

doctor_gate_local_claims_is_ok_when_rulesets_are_unavailable_on_the_plan() {
    local up="Upgrade to GitHub Pro or make this repository public to enable this feature"
    gate_cfg '{"mode":"local"}'
    GH_RULES_ERR="gh: $up. (HTTP 403)" GH_RULESET_LIST_ERR="gh: $up. (HTTP 403)" run
    grep -qxF 'ok ruleset-claims: rulesets are not available for acme/widgets, so none blocks codeo-claim/** or codeo-live/**' <<<"$out" || fail "no unavailable ok row: $out"
    grep -qxF 'ok ruleset: rulesets are not available on this repository'\''s GitHub plan (HTTP 403)' <<<"$out" || fail "no plan-unavail ruleset row: $out"
    grep -qxF 'ok ruleset-base: rulesets are not available on this repository'\''s GitHub plan (HTTP 403)' <<<"$out" || fail "no plan-unavail ruleset-base row: $out"
    grep -qxF 'ok ruleset-review: rulesets are not available on this repository'\''s GitHub plan (HTTP 403)' <<<"$out" || fail "no plan-unavail ruleset-review row: $out"
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    GH_RULESET_LIST_ERR="gh: $up." run
    grep -q '^fail ruleset-claims: could not read' <<<"$out" || fail "text without HTTP 403 not failed: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 (no 403), got $rc: $out"
    GH_RULESET_LIST_ERR="gh: Something else entirely (HTTP 403)" run
    grep -q '^fail ruleset-claims: could not read' <<<"$out" || fail "403 with other text not failed: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 (other text), got $rc: $out"
}

doctor_gate_github_keeps_failing_when_rulesets_are_unavailable_on_the_plan() {
    gate_cfg '{"mode":"github"}'
    GH_RULESET_LIST_ERR="gh: Upgrade to GitHub Pro or make this repository public to enable this feature. (HTTP 403)" run
    grep -q '^fail ruleset-claims: could not read rulesets of acme/widgets' <<<"$out" || fail "github mode not failed: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc: $out"
}

doctor_gate_local_claims_fails_without_gh() {
    gate_cfg '{"mode":"local"}'
    PATH="$(path_without_names gh)" run
    grep -qxF 'fail ruleset-claims: gh is not installed' <<<"$out" || fail "no gh fail: $out"
    grep -qxF 'fail ruleset: gh is not installed' <<<"$out" || fail "no ruleset gh fail: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc: $out"
}

doctor_gate_local_user_github_still_judges_claims() {
    gate_cfg '{"mode":"local"}'
    gate_user '{"mode":"github"}'
    GH_CHECKS="codeo/gate" GH_PREFIXES="refs/heads/**" run
    grep -q '^fail ruleset-claims: issue branches blocks' <<<"$out" || fail "claims not judged: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc: $out"
}

doctor_gate_row_ok() {
    gate_cfg '{"mode":"local"}'
    GH_CHECKS="codeo/gate" run
    grep -qx 'ok gate: local; flock, setsid, git, gh, jq found.*' <<<"$out" || fail "no ok gate row: $out"
    grep -q '^ok gate: .*no Mac' <<<"$out" || fail "the row does not say there is no Mac: $out"
    gate_cfg_mac '{"mode":"local","macHost":"build-mac","macMode":"required"}'
    : > "$work/ssh.log"
    GH_CHECKS="codeo/gate" SSH_LOG="$work/ssh.log" gate_run
    grep -q '^ok gate: local; flock, setsid, git, gh, jq, tar found; build-mac answers ssh (macMode required)' <<<"$out" || fail "no ok gate row with a Mac: $out"
    grep -qxF -- '-o BatchMode=yes -o ConnectTimeout=5 -o ForwardAgent=no -o ClearAllForwardings=yes -- build-mac true' "$work/ssh.log" || fail "wrong probe: $(cat "$work/ssh.log")"
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    # With no macos suite configured, tar/ssh are skipped even when macHost is set
    gate_cfg '{"mode":"local","macHost":"build-mac","macMode":"required"}'
    : > "$work/ssh.log"
    GH_CHECKS="codeo/gate" SSH_LOG="$work/ssh.log" gate_run
    grep -q '^ok gate: local; flock, setsid, git, gh, jq found; no macos suite configured' <<<"$out" || fail "expected mac skipped with no macos suite: $out"
    [[ ! -s "$work/ssh.log" ]] || fail "ssh should not run with no macos suite"
}

# A project whose host suite declares a preflight (such as tools/shellcheck.sh --check-host) fails the gate row on mismatch.
doctor_gate_fails_on_a_shellcheck_that_differs_from_the_pin() {
    mkdir -p "$work/scbin" tools
    printf '#!/usr/bin/env bash\necho "ShellCheck - shell script analysis tool"\necho "version: 0.10.0"\n' > "$work/scbin/shellcheck"
    chmod +x "$work/scbin/shellcheck"
    printf '#!/usr/bin/env bash\ntouch "%s/preflight-ran"\n[[ ${1:-} == --check-host ]] && { echo "shellcheck 0.10.0 is installed but tools/shellcheck.sh pins 0.11.0" >&2; exit 1; }\n' "$work" > tools/shellcheck.sh
    rm -rf "$work/xdg" "$work/preflight-ran"
    jq -c '.gate = {"mode":"local"} | .suites = [{"name":"sc","paths":["**"],"preflight":"bash tools/shellcheck.sh --check-host","build":"true","test":"true","runner":"host"}]' <<<"$healthy" > .codeo/config.json
    # Default read-only mode MUST NOT execute working-tree suites[].preflight.
    PATH="$work/scbin:$PATH" gate_run
    [[ ! -e "$work/preflight-ran" ]] || fail "working-tree preflight executed without --run-probes!"
    grep -q 'suite preflight skipped (read-only; pass --run-probes to run)' <<<"$out" || fail "no preflight-skipped note: $out"
    # Explicit --run-probes executes the preflight and fails the gate row on pin mismatch.
    PATH="$work/scbin:$PATH" gate_run --run-probes
    rm -rf tools "$work/preflight-ran"
    grep -qxF 'fail gate: shellcheck 0.10.0 is installed but tools/shellcheck.sh pins 0.11.0' <<<"$out" || fail "no fail gate row for the pin: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc: $out"
}

doctor_gate_ignores_a_pin_that_is_not_a_version() {
    mkdir -p "$work/scbin" tools
    printf '#!/usr/bin/env bash\necho "ShellCheck - shell script analysis tool"\necho "version: 0.10.0"\n' > "$work/scbin/shellcheck"
    chmod +x "$work/scbin/shellcheck"
    printf '#!/usr/bin/env bash\necho "ok: 12 files"\n' > tools/shellcheck.sh
    gate_cfg '{"mode":"local"}'
    PATH="$work/scbin:$PATH" gate_run
    rm -rf tools
    grep -q '^ok gate: local; ' <<<"$out" || fail "no ok gate row: $out"
    ! grep -q 'pins' <<<"$out" || fail "a pin message appeared: $out"
}

doctor_gate_ignores_the_pin_when_there_is_none() {
    gate_cfg '{"mode":"local"}'
    [[ ! -e tools/shellcheck.sh ]] || fail "the scratch project has a tools/shellcheck.sh"
    GH_CHECKS="codeo/gate" run
    grep -q '^ok gate: local; ' <<<"$out" || fail "no ok gate row: $out"
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
}

doctor_gate_row_takes_the_host_from_the_environment() {
    gate_cfg_mac '{"mode":"local"}'
    : > "$work/ssh.log"
    CODEO_GATE_MAC_HOST=env-mac SSH_LOG="$work/ssh.log" gate_run
    grep -q '^ok gate: .*env-mac answers ssh (macMode required)' <<<"$out" || fail "env host not used: $out"
}

doctor_gate_row_fails_without_flock() {
    local nolock
    gate_cfg '{"mode":"local"}'
    nolock=$(path_without_names flock)
    PATH="$nolock" run
    grep -qxF 'fail gate: not on PATH: flock' <<<"$out" || fail "no fail gate row for flock: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero"
}

doctor_gate_row_fails_without_a_required_tool() {
    gate_cfg '{"mode":"local"}'
    GH_CHECKS="codeo/gate" PATH="$(path_without_names setsid)" run
    grep -qxF 'fail gate: not on PATH: setsid' <<<"$out" || fail "no fail gate row for setsid: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero without setsid"
    # Non-shell project without a shellcheck preflight succeeds without shellcheck on PATH
    GH_CHECKS="codeo/gate" PATH="$(path_without_names shellcheck)" run
    grep -q '^ok gate: local; flock, setsid, git, gh, jq found' <<<"$out" || fail "non-shell repo failed without shellcheck: $out"
    [[ $rc -eq 0 ]] || fail "non-shell repo exited $rc without shellcheck: $out"
}

# tar is the Mac gate's: required only when gate.macMode is not off (as gate.sh requires it)
doctor_gate_row_needs_tar_only_for_a_mac() {
    gate_cfg '{"mode":"local"}'
    GH_CHECKS="codeo/gate" PATH="$(path_without_names tar)" run
    grep -q '^ok gate: local; flock, setsid, git, gh, jq found' <<<"$out" || fail "a missing tar failed a gate without a Mac: $out"
    [[ $rc -eq 0 ]] || fail "a missing tar failed doctor without a Mac: $rc: $out"
    gate_cfg_mac '{"mode":"local","macHost":"build-mac","macMode":"advisory"}'
    GH_CHECKS="codeo/gate" PATH="$work/sshbin:$(path_without_names tar)" run
    grep -qxF 'fail gate: not on PATH: tar' <<<"$out" || fail "no fail gate row for tar with a Mac: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero without tar and with a Mac"
}

# gate.sh refuses a setsid without --wait; the doctor row probes the same way
doctor_gate_row_fails_without_setsid_wait() {
    mkdir -p "$work/nowait"
    cat > "$work/nowait/setsid" <<'STUB'
#!/usr/bin/env bash
[[ ${1:-} != --wait ]] || { echo "setsid: unrecognized option '--wait'" >&2; exit 1; }
exit 0
STUB
    chmod +x "$work/nowait/setsid"
    gate_cfg '{"mode":"local"}'
    PATH="$work/nowait:$PATH" run
    grep -qxF 'fail gate: setsid --wait is required (util-linux 2.24 or later)' <<<"$out" || fail "no fail gate row for setsid --wait: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero without setsid --wait"
}

doctor_gate_row_warns_without_timeout() {
    local saved=$PATH
    gate_cfg '{"mode":"local"}'
    PATH="$(path_without "$work/no-timeouts-gate" timeout gtimeout)"
    GH_CHECKS="codeo/gate" run
    PATH=$saved
    grep -q '^ok gate: .*warning: no timeout or gtimeout' <<<"$out" || fail "no timeout warning: $out"
    [[ $rc -eq 0 ]] || fail "a missing timeout failed doctor: $rc"
}

doctor_gate_row_required_mac_unreachable_fails() {
    gate_cfg_mac '{"mode":"local","macHost":"build-mac","macMode":"required"}'
    GH_CHECKS="codeo/gate" GATE_SSH_RC=255 gate_run
    grep -qxF 'fail gate: build-mac does not answer ssh (macMode required)' <<<"$out" || fail "no fail gate row: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    GH_CHECKS="codeo/gate" PATH="$(path_without_names ssh)" run
    grep -qxF 'fail gate: ssh is not installed (macMode required)' <<<"$out" || fail "no fail gate row without ssh: $out"
}

doctor_gate_row_advisory_mac_unreachable_is_unverified() {
    gate_cfg_mac '{"mode":"local","macHost":"build-mac","macMode":"advisory"}'
    GH_CHECKS="codeo/gate" GATE_SSH_RC=255 gate_run
    grep -qxF 'ok gate: build-mac does not answer ssh (macMode advisory)' <<<"$out" || fail "no unverified gate row: $out"
    [[ $rc -eq 0 ]] || fail "an advisory Mac failed doctor: $rc"
    GH_CHECKS="codeo/gate" GATE_SSH_RC=255 gate_run --markdown
    grep -q '^| gate | ⚠️ |' <<<"$out" || fail "the row is not marked unverified: $out"
}

# Inside a container or a sandbox the gate row checks the settings and skips every host probe.
# gate_marked <docker|container|sandbox> [args]: gate_run with that one marker present.
gate_marked() {
    local kind=$1; shift
    : > "$work/marker"
    case $kind in
        docker) GH_CHECKS="codeo/gate" CODEO_DOCKERENV="$work/marker" gate_run "$@" ;;
        container) GH_CHECKS="codeo/gate" CODEO_CONTAINERENV="$work/marker" gate_run "$@" ;;
        sandbox) GH_CHECKS="codeo/gate" CODEO_SANDBOX_MARK="$work/marker" gate_run "$@" ;;
    esac
}
gate_skipped_row='ok gate: local; settings valid; host-only checks skipped inside a container (codeo gate runs on the host; run /codeo:doctor there)'

doctor_gate_in_a_container_skips_the_host_probes() {
    local kind
    for kind in docker container sandbox; do
        gate_cfg '{"mode":"local","macHost":"build-mac","macMode":"required"}'
        rm -f "$work/ssh.log"
        GATE_SSH_RC=255 SSH_LOG="$work/ssh.log" gate_marked "$kind"
        grep -qxF "$gate_skipped_row" <<<"$out" || fail "$kind: no skipped gate row: $out"
        [[ $rc -eq 0 ]] || fail "$kind: an unreachable Mac failed doctor in a container: $rc: $out"
        [[ ! -s $work/ssh.log ]] || fail "$kind: ssh was run: $(cat "$work/ssh.log")"
        GATE_SSH_RC=255 gate_marked "$kind" --markdown
        grep -q '^| gate | ⚠️ | local; settings valid; host-only checks skipped' <<<"$out" || fail "$kind: the row is not marked unverified: $out"
    done
}

# The tool, setsid --wait and shellcheck-pin probes are host probes too.
doctor_gate_in_a_container_skips_the_tool_probes() {
    gate_cfg '{"mode":"local"}'
    : > "$work/marker"
    GH_CHECKS="codeo/gate" PATH="$work/sshbin:$(path_without_names flock)" CODEO_DOCKERENV="$work/marker" run
    grep -qxF "$gate_skipped_row" <<<"$out" || fail "a missing flock failed the gate row in a container: $out"
    [[ $rc -eq 0 ]] || fail "a missing flock failed doctor in a container: $rc"
}

doctor_gate_in_a_container_still_validates_the_settings() {
    local bad
    for bad in '{"mode":"bogus"}' '{"mode":"local","macMode":"bogus"}' '{"mode":"local","prReview":"bogus"}' \
        '{"mode":"local","macMode":"required"}'; do
        gate_cfg "$bad"
        gate_marked docker
        grep -q '^fail gate: ' <<<"$out" || fail "no fail gate row in a container for $bad: $out"
        [[ $rc -ne 0 ]] || fail "expected non-zero in a container for $bad"
    done
    gate_cfg '{"mode":"local"}'
    mkdir -p "$work/xdg/codeo"; printf '{not json' > "$work/xdg/codeo/gate.json"
    gate_marked sandbox
    grep -q '^fail gate: user settings .*gate.json: invalid JSON' <<<"$out" || fail "no fail gate row for an unusable user file in a container: $out"
}

# On the host (no marker) the same config still probes ssh and fails the row.
doctor_gate_on_the_host_still_probes_ssh() {
    gate_cfg_mac '{"mode":"local","macHost":"build-mac","macMode":"required"}'
    rm -f "$work/ssh.log"
    GATE_SSH_RC=255 SSH_LOG="$work/ssh.log" gate_run
    grep -qxF 'fail gate: build-mac does not answer ssh (macMode required)' <<<"$out" || fail "no fail gate row on the host: $out"
    grep -q 'build-mac true' "$work/ssh.log" || fail "ssh was not probed on the host: $(cat "$work/ssh.log" 2>/dev/null)"
}

doctor_gate_row_required_mode_without_host_fails() {
    gate_cfg '{"mode":"local","macMode":"required"}'
    run
    grep -qxF 'fail gate: gate.macMode is "required" but gate.macHost (or CODEO_GATE_MAC_HOST) is not set' <<<"$out" || fail "no fail gate row: $out"
}

doctor_gate_row_invalid_mode_fails() {
    gate_cfg '{"mode":"remote"}'
    run
    grep -qxF 'fail gate: gate.mode must be "github" or "local", not "remote"' <<<"$out" || fail "no fail gate row: $out"
    grep -q '^ok ruleset-base: ' <<<"$out" || fail "an invalid mode changed the ruleset rows: $out"
}

doctor_gate_row_empty_mode_fails() {
    gate_cfg '{"mode":""}'
    run
    grep -qxF 'fail gate: gate.mode must be "github" or "local", not ""' <<<"$out" || fail "no fail gate row for empty mode: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc: $out"
    grep -q '^ok ruleset-base: ' <<<"$out" || fail "an empty mode changed the ruleset rows: $out"
}

doctor_gate_invalid_committed_mode_with_user_local_reads_the_rulesets() {
    gate_cfg '{"mode":"remote"}'
    gate_user '{"mode":"local"}'
    : > "$work/gh.log"
    GH_LOG="$work/gh.log" run
    grep -q 'rules/branches' "$work/gh.log" || fail "the branch rules were not read: $(cat "$work/gh.log")"
    ! grep -q 'not checked, gate.mode is local' <<<"$out" || fail "a ruleset row was skipped: $out"
    grep -q '^ok gate: local;' <<<"$out" || fail "no ok gate row for user local: $out"
}

doctor_gate_github_mode_changes_nothing() {
    local want
    echo "$healthy" > .codeo/config.json
    run; want=$out
    gate_cfg '{"mode":"github"}'
    run
    ! grep -q '^[a-z]* gate:' <<<"$out" || fail "a gate row printed in github mode: $out"
    [[ $out == "$want" ]] || fail "github mode changed the rows: $out"
}

# The six ruleset rows skipped by the committed gate.mode local; ruleset-claims is judged there.
gate_rows="ruleset ruleset-base ruleset-review ruleset-bypass ruleset-branches ruleset-tags"
gate_all_skipped() { # <label>: every ruleset row is exactly the not-checked line
    local row
    for row in $gate_rows; do
        grep -qxF "ok $row: not checked, gate.mode is local" <<<"$out" || fail "no not-checked line for $row ($1): $out"
    done
    grep -q '^ok ruleset-claims: no active branch ruleset blocks' <<<"$out" || fail "no judged claims row ($1): $out"
    ! grep -q '^[a-z]* ruleset-claims: not checked' <<<"$out" || fail "claims says not checked ($1): $out"
}

doctor_gate_user_local_over_a_github_repository() {
    gate_cfg '{"mode":"github"}'
    gate_user '{"mode":"local"}'
    : > "$work/gh.log"
    GH_LOG="$work/gh.log" run
    grep -q 'rules/branches' "$work/gh.log" || fail "the branch rules were not read: $(cat "$work/gh.log")"
    grep -q 'rulesets' "$work/gh.log" || fail "the rulesets were not read: $(cat "$work/gh.log")"
    ! grep -q 'not checked, gate.mode is local' <<<"$out" || fail "a ruleset row was skipped: $out"
    grep -q '^ok ruleset: ' <<<"$out" || fail "no ruleset row: $out"
    grep -q '^ok ruleset-base: ' <<<"$out" || fail "no ruleset-base row: $out"
    grep -q '^ok gate: local;' <<<"$out" || fail "no gate row: $out"
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
}

doctor_gate_user_local_over_a_github_repository_reports_a_weak_ruleset() {
    gate_cfg '{"mode":"github"}'
    gate_user '{"mode":"local"}'
    GH_CHECKS=tests run
    grep -q '^fail ruleset: .*qc-verdict' <<<"$out" || fail "a missing required check was not failed: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 (checks), got $rc: $out"
    GH_RULES_OMIT=non_fast_forward run
    grep -q '^fail ruleset-base: ' <<<"$out" || fail "a weakened base branch was not failed: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 (omit), got $rc: $out"
    GH_RULES_NONE=1 run
    grep -q '^fail ruleset: ' <<<"$out" || fail "no rulesets was not failed: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1 (none), got $rc: $out"
}

doctor_gate_user_github_over_a_local_repository() {
    gate_cfg '{"mode":"local"}'
    gate_user '{"mode":"github"}'
    : > "$work/gh.log"
    GH_LOG="$work/gh.log" GH_CHECKS="codeo/gate" run
    grep -q 'rules/branches' "$work/gh.log" || fail "base branch rules were not read: $(cat "$work/gh.log")"
    grep -q '^ok ruleset: main requires: codeo/gate' <<<"$out" || fail "ruleset row did not follow committed local mode: $out"
    ! grep -q 'your user setting' <<<"$out" || fail "a user-setting suffix printed: $out"
    ! grep -q '^[a-z]* gate:' <<<"$out" || fail "a gate row printed: $out"
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
}

doctor_gate_user_local_over_a_local_repository_has_no_user_suffix() {
    gate_cfg '{"mode":"local"}'
    gate_user '{"mode":"local"}'
    GH_CHECKS="codeo/gate" run
    grep -q '^ok ruleset: main requires: codeo/gate' <<<"$out" || fail "ruleset row missing codeo/gate: $out"
    ! grep -q 'your user setting' <<<"$out" || fail "a user-setting suffix printed: $out"
    grep -q '^ok gate: local;' <<<"$out" || fail "no gate row: $out"
}

doctor_gate_absent_committed_mode_with_user_local_reads_the_rulesets() {
    echo "$healthy" > .codeo/config.json
    gate_user '{"mode":"local"}'
    : > "$work/gh.log"
    GH_LOG="$work/gh.log" run
    grep -q 'rules/branches' "$work/gh.log" || fail "the branch rules were not read: $(cat "$work/gh.log")"
    ! grep -q 'not checked, gate.mode is local' <<<"$out" || fail "a ruleset row was skipped: $out"
}

doctor_gate_row_takes_macmode_and_host_from_the_user_layer() {
    gate_cfg_mac '{"mode":"local","macHost":"build-mac","macMode":"required"}'
    gate_user '{"macMode":"off"}'
    : > "$work/ssh.log"
    SSH_LOG="$work/ssh.log" gate_run
    grep -q '^ok gate: .*no Mac' <<<"$out" || fail "the row does not say there is no Mac: $out"
    [[ ! -s $work/ssh.log ]] || fail "ssh was called: $(cat "$work/ssh.log")"
    gate_user '{"macHost":"user-mac","macMode":"required"}'
    : > "$work/ssh.log"
    SSH_LOG="$work/ssh.log" gate_run
    grep -q 'user-mac' "$work/ssh.log" || fail "ssh did not use user macHost: $(cat "$work/ssh.log")"
    grep -q '^ok gate: ' <<<"$out" || fail "user macHost did not pass: $out"
}

doctor_gate_user_file_invalid_is_a_gate_fail() {
    local m
    for m in local github; do
        gate_cfg "{\"mode\":\"$m\"}"
        mkdir -p "$work/xdg/codeo"
        echo '{not json' > "$work/xdg/codeo/gate.json"
        if [[ $m == local ]]; then GH_CHECKS="codeo/gate" run; else run; fi
        [[ $(grep -c '^[a-z]* gate:' <<<"$out") -eq 1 ]] || fail "not exactly one gate row ($m): $out"
        grep -q "^fail gate: .*$work/xdg/codeo/gate.json" <<<"$out" || fail "no fail gate row naming the path ($m): $out"
        [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc ($m): $out"
        grep -q '^ok ruleset-base: ' <<<"$out" || fail "ruleset rows ($m): $out"
        ! grep -q 'your user setting' <<<"$out" || fail "a user-setting suffix printed ($m): $out"
    done
}

doctor_gate_user_bad_value_names_the_user_file() {
    gate_cfg '{"mode":"github"}'
    gate_user '{"mode":"bogus"}'
    run
    [[ $(grep -c '^[a-z]* gate:' <<<"$out") -eq 1 ]] || fail "not exactly one gate row: $out"
    grep -q "^fail gate: .*$work/xdg/codeo/gate.json" <<<"$out" || fail "no fail gate row naming the user file: $out"
    grep -q 'gate.mode must be "github" or "local", not "bogus"' <<<"$out" || fail "the reason is missing: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc: $out"
}

doctor_gate_without_a_user_file_changes_nothing() {
    rm -rf "$work/xdg"
    doctor_gate_github_mode_changes_nothing
}

doctor_config_keys_accepts_the_gate_keys() {
    gate_cfg '{"mode":"local","macHost":"m","macMode":"off","prReview":"off","queueLabel":"q","appId":12345,"requireApproval":true,"allowHostRunner":true}'
    GH_CHECKS="codeo/gate" GH_INTEGRATION=12345 run
    grep -q '^ok config-keys: ' <<<"$out" || fail "the gate keys were refused: $out"

    # Multi-dev requireApproval with runner: "host" fails gate row unless allowHostRunner: true
    gate_cfg '{"mode":"local","requireApproval":true}'
    GH_CHECKS="codeo/gate" run
    grep -q '^fail gate: multi-developer repo (gate.requireApproval active) has runner "host"' <<<"$out" || fail "multidev host runner not flagged by doctor: $out"
}

doctor_gate_docs_name_the_row() {
    grep -q 'and `gate`, printed only when the effective gate mode is `local` (your own setting, else `gate.mode`)' <(awk '/^## doctor$/{f=1;next} /^## meta$/{f=0} f' "$plugin_root/docs/skills.md") || fail "docs/skills.md doctor section has no gate row"
    grep -q '\*\*gate\.\*\*' "$plugin_root/docs/troubleshooting.md" || fail "docs/troubleshooting.md has no gate entry"
    grep -q 'Switching modes, per user' "$plugin_root/docs/gate.md" || fail "docs/gate.md has no per-user section"
    ! grep -q 'disable them yourself' "$plugin_root/docs/gate.md" || fail "docs/gate.md still says disable them yourself"
}

doctor_gate_docs_say_the_committed_mode_decides() {
    local page phrase
    local -a retired=(
        'nothing server-side protects the base branch'
        'does not read the rulesets'
        '(your user setting)'
        'the doctor reads no rulesets'
        'With the effective gate mode'
        'the base branch has no server-side protection'
        'keeps no server-side protection'
        '(your own setting, else `gate.mode`) the seven'
        'which nothing runs under `local`'
        'does not do `doctor`'"'"'s `ruleset-claims` check'
        'reads no ruleset, whatever'
    )
    for page in gate configuration troubleshooting setting-up skills release-checklist; do
        grep -qF 'the committed `gate.mode`' "$plugin_root/docs/$page.md" || fail "docs/$page.md does not say the committed gate.mode decides the ruleset rows"
        for phrase in "${retired[@]}"; do
            ! grep -qF -- "$phrase" "$plugin_root/docs/$page.md" || fail "docs/$page.md still says: $phrase"
        done
    done
}

helpers=(
    plugin_allow_origin_setup
    hs_stub
    hs_run
    hs_run_default
    hs_cleanup
    tools_run
    tools_config
    gate_run
    gate_cfg
    gate_cfg_mac
    gate_user
    gate_marked
    gate_all_skipped
)

doctor_gate_docs_describe_the_container_skip() {
    local page
    for page in docs/gate.md docs/troubleshooting.md docs/setting-up.md docs/configuration.md; do
        grep -q 'host-only checks skipped inside a container' "$plugin_root/$page" || fail "$page does not describe the gate row inside a container"
    done
    grep -q 'host-only checks skipped inside a container' <(awk '/^## doctor$/{f=1;next} /^## meta$/{f=0} f' "$plugin_root/docs/skills.md") || fail "docs/skills.md doctor section does not describe the gate row inside a container"
    grep -q 'host-only checks skipped inside a container' <(sed -n 1,70p "$plugin_root/scripts/doctor.sh") || fail "doctor.sh header does not describe the gate row inside a container"
}

doctor_agy_status_bounded_without_timeout_and_no_leaked_sleep() {
    local saved=$PATH sbin="$work/agy-sleepbin" ledger="$work/agy-sleep.ledger" stallbin="$work/stallbin" stall="$work/stallbin/stall-agy" bare
    # shellcheck source=fixtures/sleep-ledger.sh
    source "$plugin_root/tests/fixtures/sleep-ledger.sh"
    mkdir -p "$stallbin"
    cat > "$stall" <<'EOF'
#!/usr/bin/env bash
sleep 30
EOF
    chmod +x "$stall"
    jq --arg cmd "stall-agy" '.review = {agy: {command: $cmd}}' <<<"$healthy" > .codeo/config.json
    bare=$(path_without "$work/no-timeouts-agy" timeout gtimeout)
    sleep_ledger_install "$sbin" "$ledger"
    PATH="$stallbin:$sbin:$bare" CODEO_CROSS_ENGINE=1 CODEO_STATUS_TIMEOUT=1 CODEO_DOCTOR_STATUS_TIMEOUT=3 run
    PATH=$saved
    grep -qF 'ok agy: installed; sign-in not verified' <<<"$out" || fail "expected bounded agy row: $out"
    [[ "$(sleep_ledger_left "$ledger")" -eq 0 ]] || fail "sleep process leaked: $(sleep_ledger_left "$ledger")"
}

doctor_agy_warns_when_container_file_sets_review_default_and_config_keys_checks_points() {
    printf '%s\n' "$healthy" > .codeo/config.json
    mkdir -p .devcontainer
    printf '{"containerEnv":{"CODEO_REVIEW_DEFAULT":"agy"}}\n' > .devcontainer/devcontainer.json
    run
    rm -rf .devcontainer
    grep -q '^ok agy: .*warning: CODEO_REVIEW_DEFAULT is set in .devcontainer/devcontainer.json' <<<"$out" ||
        fail "expected CODEO_REVIEW_DEFAULT warning: $out"

    # config-keys accepts review.agy.points.qc.model and rejects review.agy.points.bogus.
    jq '.review = {"agy": {"points": {"qc": {"model": "gemini-qc", "effort": "high"}}}}' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^ok config-keys: ' <<<"$out" || fail "valid per-point key refused: $out"

    jq '.review = {"agy": {"points": {"bogus": {"model": "x"}}}}' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^fail config-keys: .*review\.agy\.points\.bogus' <<<"$out" || fail "unknown point key not rejected: $out"
    printf '%s\n' "$healthy" > .codeo/config.json
}

doctor_gate_warns_for_appid_with_local_host_suite_and_not_without() {
    # 1. gate.appId + local runner: "host" suite -> warns (and marks markdown row ⚠️)
    jq --argjson g '{"mode":"local","appId":77777}' \
        '.gate = $g | .suites = [{"name":"unit","paths":["**"],"build":"true","test":"echo ok","runner":"host","parallel":false}]' \
        <<<"$healthy" > .codeo/config.json
    GH_CHECKS="codeo/gate" GH_INTEGRATION=77777 gate_run
    [[ $rc -eq 0 ]] || fail "expected exit 0 with appId + host suite warning: $out"
    grep -q '^ok gate: .*warning: gate\.appId is combined with local runner "host" suite(s)' <<<"$out" ||
        fail "missing gate.appId + host suite warning on host: $out"
    GH_CHECKS="codeo/gate" GH_INTEGRATION=77777 gate_run --markdown
    grep -q '^| gate | ⚠️ | .*warning: gate\.appId is combined with local runner "host" suite(s)' <<<"$out" ||
        fail "gate.appId + host suite warning not marked ⚠️ in markdown: $out"

    # 2. Same inside a container -> still warns
    : > "$work/marker"
    GH_CHECKS="codeo/gate" GH_INTEGRATION=77777 CODEO_DOCKERENV="$work/marker" gate_run
    grep -q '^ok gate: .*warning: gate\.appId is combined with local runner "host" suite(s)' <<<"$out" ||
        fail "missing gate.appId + host suite warning inside container: $out"

    # 3. gate.appId + runner: "host" + linuxMode: "required" -> NO warning
    jq --argjson g '{"mode":"local","appId":77777,"linuxHost":"eng@fast.lan","linuxMode":"required"}' \
        '.gate = $g | .suites = [{"name":"unit","paths":["**"],"build":"true","test":"echo ok","runner":"host","parallel":false}]' \
        <<<"$healthy" > .codeo/config.json
    GH_CHECKS="codeo/gate" GH_INTEGRATION=77777 gate_run --markdown
    [[ $rc -eq 0 ]] || fail "expected exit 0 with linuxMode required: $out"
    ! grep -q 'local runner "host"' <<<"$out" || fail "unexpected host-suite warning under linuxMode required: $out"
    grep -q '^| gate | ✅ |' <<<"$out" || fail "gate row not ✅ under linuxMode required: $out"

    # 4. gate.appId + only container/macos suites (no host suite) -> NO warning
    jq --argjson g '{"mode":"local","appId":77777}' \
        '.gate = $g | .suites = [{"name":"mac","paths":["**"],"build":"true","test":"echo ok","runner":"macos","parallel":false}]' \
        <<<"$healthy" > .codeo/config.json
    GH_CHECKS="codeo/gate" GH_INTEGRATION=77777 gate_run --markdown
    [[ $rc -eq 0 ]] || fail "expected exit 0 with macos-only suite: $out"
    ! grep -q 'local runner "host"' <<<"$out" || fail "unexpected host-suite warning with macos-only suite: $out"
    grep -q '^| gate | ✅ |' <<<"$out" || fail "gate row not ✅ with macos-only suite: $out"

    # 5. gate.appId unset + runner: "host" -> NO warning
    jq --argjson g '{"mode":"local"}' \
        '.gate = $g | .suites = [{"name":"unit","paths":["**"],"build":"true","test":"echo ok","runner":"host","parallel":false}]' \
        <<<"$healthy" > .codeo/config.json
    GH_CHECKS="codeo/gate" gate_run
    ! grep -q 'local runner "host"' <<<"$out" || fail "unexpected host-suite warning when gate.appId unset: $out"
}

cases=(
    doctor_tools_fails_naming_every_missing_tool
    doctor_tools_is_ok_when_all_resolve
    doctor_tools_prints_no_row_without_a_list
    doctor_tools_checks_host_checkout_with_advisory_and_host_suite_severity
    doctor_tools_checks_sandbox_like_host
    doctor_codeo_cli_checks_host_freshness_and_skips_containers
    doctor_tools_fails_a_value_that_is_not_a_list
    doctor_tools_fails_an_entry_that_is_not_a_command_name
    doctor_tools_names_an_empty_entry
    doctor_tools_quotes_an_entry_with_whitespace
    doctor_tools_prints_no_row_when_the_config_is_unusable
    doctor_tools_row_appears_in_the_markdown_table
    doctor_config_keys_ok_for_a_healthy_config
    doctor_config_keys_accepts_tools
    doctor_config_keys_accepts_review_agy
    doctor_config_keys_accepts_wiki_publish
    doctor_config_keys_accepts_prune_keep
    doctor_config_keys_names_a_misspelt_wiki_publish
    doctor_config_keys_names_a_misspelt_key_with_its_nearest_known_key
    doctor_config_keys_reaches_into_arrays_of_objects
    doctor_config_keys_gives_no_hint_when_nothing_is_one_edit_away
    doctor_config_keys_lets_the_free_maps_name_anything
    doctor_config_keys_names_every_unknown_key_on_one_line
    config_keys_table_lists_plugin_allow_and_sha
    doctor_config_keys_is_skipped_when_the_config_is_unusable
    doctor_config_keys_passes_every_config_the_project_ships
    doctor_markdown_has_a_config_keys_row
    doctor_markdown_has_a_plugin_pin_row
    doctor_plugin_allow_uses_gtimeout_when_timeout_is_absent
    doctor_wiki_uses_gtimeout_when_timeout_is_absent
    doctor_wiki_runs_without_a_timeout_binary
    doctor_bounds_prefer_timeout
    doctor_plugin_allow_fails_when_origin_cannot_say
    doctor_plugin_allow_unverified_when_ssh_prompts_or_hangs
    doctor_plugin_allow_lookup_runs_core_sshcommand
    doctor_docs_say_the_lookup_uses_the_configured_ssh_command
    doctor_plugin_allow_fails_a_malformed_plugin_sha
    doctor_plugin_allow_gives_the_verdicts_in_the_shared_table
    doctor_markdown_prints_one_row_per_check
    doctor_markdown_marks_a_failing_check
    doctor_markdown_keeps_a_pipe_in_one_cell
    doctor_without_the_flag_is_unchanged
    doctor_rejects_an_unknown_argument
    doctor_help_prints_usage_and_exits_zero
    doctor_skill_runs_the_script_with_the_flag
    doctor_git_identity_ok_when_both_are_set
    doctor_git_identity_names_only_what_is_missing
    doctor_git_identity_names_missing_git
    doctor_actions_policy_checks_qc_verdict_workflow
    doctor_markdown_marks_an_unverified_row
    doctor_markdown_keeps_an_informational_row_verified
    doctor_host_service_answered_is_ok
    doctor_host_service_pool_names_hosts_that_did_not_answer
    doctor_host_service_silent_is_unverified_not_a_failure
    doctor_host_service_refused_fails
    doctor_host_service_prints_nothing_outside_a_container_or_without_the_serve_directory
    doctor_host_service_without_timeout_runs_nothing
    doctor_host_service_hung_pool_is_unverified_and_timeout_paths_work
    doctor_host_service_pool_refused_by_every_host_fails
    doctor_host_service_silent_names_a_broken_setup
    doctor_skill_is_cheap_and_names_no_row_counts
    doctor_docs_describe_the_new_rows
    doctor_gate_local_verifies_all_rulesets_and_codeo_gate_check
    doctor_ruleset_review_solo_local
    doctor_gate_local_fails_ruleset_claims_when_a_ruleset_blocks_them
    doctor_gate_local_claims_fails_when_the_rulesets_cannot_be_read
    doctor_gate_local_claims_is_ok_when_rulesets_are_unavailable_on_the_plan
    doctor_gate_github_keeps_failing_when_rulesets_are_unavailable_on_the_plan
    doctor_gate_local_claims_fails_without_gh
    doctor_gate_local_user_github_still_judges_claims
    doctor_gate_row_ok
    doctor_gate_row_takes_the_host_from_the_environment
    doctor_gate_fails_on_a_shellcheck_that_differs_from_the_pin
    doctor_gate_ignores_a_pin_that_is_not_a_version
    doctor_gate_ignores_the_pin_when_there_is_none
    doctor_gate_row_fails_without_flock
    doctor_gate_row_fails_without_a_required_tool
    doctor_gate_row_needs_tar_only_for_a_mac
    doctor_gate_row_fails_without_setsid_wait
    doctor_gate_row_warns_without_timeout
    doctor_gate_row_required_mac_unreachable_fails
    doctor_gate_row_advisory_mac_unreachable_is_unverified
    doctor_gate_in_a_container_skips_the_host_probes
    doctor_gate_in_a_container_skips_the_tool_probes
    doctor_gate_in_a_container_still_validates_the_settings
    doctor_gate_on_the_host_still_probes_ssh
    doctor_gate_row_required_mode_without_host_fails
    doctor_gate_row_invalid_mode_fails
    doctor_gate_row_empty_mode_fails
    doctor_gate_github_mode_changes_nothing
    doctor_gate_user_local_over_a_github_repository
    doctor_gate_user_local_over_a_github_repository_reports_a_weak_ruleset
    doctor_gate_user_local_over_a_local_repository_has_no_user_suffix
    doctor_gate_absent_committed_mode_with_user_local_reads_the_rulesets
    doctor_gate_invalid_committed_mode_with_user_local_reads_the_rulesets
    doctor_gate_user_github_over_a_local_repository
    doctor_gate_row_takes_macmode_and_host_from_the_user_layer
    doctor_gate_user_file_invalid_is_a_gate_fail
    doctor_gate_user_bad_value_names_the_user_file
    doctor_gate_without_a_user_file_changes_nothing
    doctor_config_keys_accepts_the_gate_keys
    doctor_gate_docs_name_the_row
    doctor_gate_docs_say_the_committed_mode_decides
    doctor_gate_docs_describe_the_container_skip
    doctor_gate_warns_for_appid_with_local_host_suite_and_not_without
    doctor_agy_status_bounded_without_timeout_and_no_leaked_sleep
    doctor_agy_warns_when_container_file_sets_review_default_and_config_keys_checks_points
    doctor_tools_ignores_suite_argument_tokens_and_lists_advisory_with_required
    doctor_codeo_cli_preserves_prerelease_and_rejects_failing_version
)

for c in "${cases[@]}"; do "$c"; done
echo "all cases passed"
