#!/usr/bin/env bash
# Exercises scripts/review.sh settings and status against scratch git repos, each with its own
# .codeo/config.json, and the path_without helper that keeps a real agy off the test PATH. Calls no
# real agy and makes no network call.
#
#   review.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
# The machine's git configuration (a signing key, a template directory) must not change a result.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
export HOME="$scratch/home"
# The exit-14 runs keep a diagnostic log in TMPDIR: keep them out of the machine's own.
export TMPDIR="$scratch/tmp"
mkdir -p "$HOME" "$TMPDIR"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
export CODEO_CROSS_ENGINE=1

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/review.sh"
# shellcheck source=fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"
# shellcheck source=fixtures/sleep-ledger.sh
source "$plugin_root/tests/fixtures/sleep-ledger.sh"

# A real agy may sit on this machine's PATH; no case may reach it.
mkdir -p "$scratch/testbin"
printf '#!/usr/bin/env bash\nexec "%s" "$@"\n' "$plugin_root/tests/fixtures/agy/stub-agy.sh" > "$scratch/testbin/stub-agy"
chmod +x "$scratch/testbin/stub-agy"
PATH="$scratch/testbin:$(path_without "$scratch/realpath" agy)"
export PATH

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}

# new_repo [<review-json>]: a scratch repo whose config holds the required keys plus the review key.
new_repo() {
    local dir
    dir=$(mktemp -d -p "$scratch")
    git -C "$dir" -c init.defaultBranch=main init -q
    mkdir "$dir/.codeo"
    jq -n --argjson review "${1:-null}" \
        '{schema: 1, repo: {owner: "o", name: "n"}, baseBranch: "main"} + (if $review == null then {} else {review: $review} end)' \
        > "$dir/.codeo/config.json"
    echo "$dir"
}

# run_settings <repo>: sets out (both streams) and rc.
run_settings() {
    rc=0
    out=$(cd "$1" && bash "$script" settings 2>&1) || rc=$?
}

settings_defaults() {
    local repo
    repo=$(new_repo)
    run_settings "$repo"
    assert_eq exit 0 "$rc"
    assert_eq lines $'command=agy\nmodel=\neffort=\ntimeout=600\nrepoContext=false\nmapRepos=[]' "$out"
}

settings_reads_the_keys() {
    local repo
    repo=$(new_repo '{"agy":{"command":"my-agy","model":"gemini-4-neon-high","effort":"high","timeout":90,"repoContext":true}}')
    run_settings "$repo"
    assert_eq exit 0 "$rc"
    assert_eq lines $'command=my-agy\nmodel=gemini-4-neon-high\neffort=high\ntimeout=90\nrepoContext=true\nmapRepos=[]' "$out"
}

settings_rejects_a_zero_timeout() {
    local repo
    repo=$(new_repo '{"agy":{"timeout":0}}')
    run_settings "$repo"
    assert_eq exit 2 "$rc"
    assert_eq message "codeo: review.agy.timeout must be a positive integer" "$out"
}

settings_rejects_a_string_repoContext() {
    local repo
    repo=$(new_repo '{"agy":{"repoContext":"yes"}}')
    run_settings "$repo"
    assert_eq exit 2 "$rc"
    assert_eq message "codeo: review.agy.repoContext must be true or false" "$out"
}

# run_status <repo>: sets out (stdout) and rc.
run_status() {
    rc=0
    out=$(cd "$1" && bash "$script" status 2>&1) || rc=$?
}

stub="stub-agy"
fixtures="$plugin_root/tests/fixtures/agy"

status_reports_not_installed() {
    local repo
    repo=$(new_repo '{"agy":{"command":"no-such-agy"}}')
    run_status "$repo"
    assert_eq exit 0 "$rc"
    assert_eq lines $'installed=no\nsign-in=unknown\nmodel=default\nclaude-model=no' "$out"
}

status_installed_with_the_stub() {
    local repo log="$scratch/status.log"
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\",\"model\":\"gemini-4-neon-high\"}}")
    : > "$log"
    AGY_STUB_MODE=ok AGY_STUB_LOG=$log run_status "$repo"
    assert_eq exit 0 "$rc"
    assert_eq lines $'installed=yes\nsign-in=yes\nmodel=gemini-4-neon-high\nclaude-model=no' "$out"
    assert_eq probe usage "$(grep -x usage "$log" | head -n1)"
    AGY_STUB_MODE=not-signed-in AGY_STUB_LOG=$log run_status "$repo"
    assert_eq exit 0 "$rc"
    assert_eq signed-out $'installed=yes\nsign-in=no\nmodel=gemini-4-neon-high\nclaude-model=no' "$out"
}

status_flags_a_claude_model() {
    local repo
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\",\"model\":\"claude-opus-5-5\"}}")
    AGY_STUB_MODE=ok AGY_STUB_LOG=/dev/null run_status "$repo"
    assert_eq claude "claude-model=yes" "$(grep '^claude-model=' <<< "$out")"
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\",\"model\":\"gemini-4-neon\"}}")
    AGY_STUB_MODE=ok AGY_STUB_LOG=/dev/null run_status "$repo"
    assert_eq gemini "claude-model=no" "$(grep '^claude-model=' <<< "$out")"
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\",\"model\":\"\"}}")
    AGY_STUB_MODE=ok AGY_STUB_LOG=/dev/null run_status "$repo"
    assert_eq empty "claude-model=no" "$(grep '^claude-model=' <<< "$out")"
    assert_eq empty-model "model=default" "$(grep '^model=' <<< "$out")"
}

status_never_exits_non_zero() {
    local repo
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\"}}")
    AGY_STUB_MODE=error AGY_STUB_EXIT_ALL=1 AGY_STUB_LOG=/dev/null run_status "$repo"
    assert_eq exit 0 "$rc"
    assert_eq lines $'installed=yes\nsign-in=no\nmodel=default\nclaude-model=no' "$out"
}

tstub="$plugin_root/tests/fixtures/stub-timeout.sh"

# timeout_paths: sets bare (a PATH with neither timeout nor gtimeout), gbin (a directory holding only a gtimeout stub),
# bothbin (timeout and gtimeout stubs) and tlog (the stubs' log, emptied).
timeout_paths() {
    local dir
    dir=$(mktemp -d -p "$scratch")
    bare=$(path_without "$dir/bare" agy timeout gtimeout)
    gbin=$dir/g bothbin=$dir/both tlog=$dir/log
    mkdir "$gbin" "$bothbin"
    ln -s "$tstub" "$gbin/gtimeout"
    ln -s "$tstub" "$bothbin/gtimeout"
    ln -s "$tstub" "$bothbin/timeout"
    : > "$tlog"
}

status_without_a_timeout_binary_reads_the_probe() {
    local repo bare gbin bothbin tlog
    timeout_paths
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\"}}")
    PATH=$bare AGY_STUB_MODE=ok run_status "$repo"
    assert_eq exit 0 "$rc"
    assert_eq signed-in $'installed=yes\nsign-in=yes\nmodel=default\nclaude-model=no' "$out"
    PATH=$bare AGY_STUB_MODE=not-signed-in run_status "$repo"
    assert_eq signed-out "sign-in=no" "$(grep '^sign-in=' <<< "$out")"
    PATH=$bare AGY_STUB_EXIT_ALL=127 run_status "$repo"
    assert_eq could-not-run "sign-in=unknown" "$(grep '^sign-in=' <<< "$out")"
    assert_eq exit-127 0 "$rc"
}

status_uses_gtimeout_when_timeout_is_absent() {
    local repo bare gbin bothbin tlog
    timeout_paths
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\"}}")
    PATH=$gbin:$bare TIMEOUT_STUB_LOG=$tlog AGY_STUB_MODE=ok run_status "$repo"
    assert_eq signed-in "sign-in=yes" "$(grep '^sign-in=' <<< "$out")"
    assert_eq probe "gtimeout -k 5 20 $stub usage" "$(cat "$tlog")"
    PATH=$gbin:$bare AGY_STUB_MODE=not-signed-in run_status "$repo"
    assert_eq signed-out "sign-in=no" "$(grep '^sign-in=' <<< "$out")"
    PATH=$gbin:$bare TIMEOUT_STUB_EXIT=137 run_status "$repo"
    assert_eq killed "sign-in=unknown" "$(grep '^sign-in=' <<< "$out")"
}

status_prefers_timeout_and_keeps_unknown_on_124() {
    local repo bare gbin bothbin tlog
    timeout_paths
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\"}}")
    PATH=$bothbin:$bare TIMEOUT_STUB_LOG=$tlog AGY_STUB_MODE=ok run_status "$repo"
    assert_eq signed-in "sign-in=yes" "$(grep '^sign-in=' <<< "$out")"
    assert_eq probe "timeout -k 5 20 $stub usage" "$(cat "$tlog")"
    PATH=$bothbin:$bare TIMEOUT_STUB_EXIT=124 run_status "$repo"
    assert_eq timed-out "sign-in=unknown" "$(grep '^sign-in=' <<< "$out")"
    assert_eq exit 0 "$rc"
}

run_uses_gtimeout_when_timeout_is_absent() {
    local repo work log out err bare gbin bothbin tlog first
    timeout_paths
    agy_repo
    PATH=$gbin:$bare TIMEOUT_STUB_LOG=$tlog AGY_STUB_MODE=ok run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    first=$(head -n 1 "$tlog")
    assert_eq bound "gtimeout -k 5 630 $stub --output-format" "${first%% json*}"
    : > "$tlog"
    PATH=$bothbin:$bare TIMEOUT_STUB_LOG=$tlog AGY_STUB_MODE=ok run_split "$repo" qc "$work/criteria.md"
    first=$(head -n 1 "$tlog")
    assert_eq prefers-timeout "timeout -k 5 630 $stub --output-format" "${first%% json*}"
}

# with_host_credentials <command>...: run the command with host secrets and unrelated variables that
# the strict env -i allowlist must strip.
with_host_credentials() {
    CLAUDE_PROJECT_DIR=/secret/project CLAUDE_PLUGIN_ROOT=/secret/plugin ANTHROPIC_API_KEY=sk-secret-anthropic \
        GH_TOKEN=secret-gh GITHUB_TOKEN=secret-github GH_ENTERPRISE_TOKEN=secret-ghe GITHUB_ENTERPRISE_TOKEN=secret-ghes \
        CODEO_PROJECT_ROOT=/secret/root CLAUDE_EMPTY='' \
        AWS_SECRET_ACCESS_KEY=aws-secret-value DATABASE_URL=postgres://u:secret@db/app \
        GOOGLE_APPLICATION_CREDENTIALS=/secret/gcp.json STRIPE_API_KEY=sk_live_secret12345678 \
        CLAUDECODE=1 GH_TOKEN_EXTRA=keep KEEP_ME=kept "$@"
}

# assert_agy_env <dump>: the dump holds only allowlisted OS/stub variables and none of the host secrets.
assert_agy_env() {
    local dump=$1
    assert_eq dumped yes "$([[ -s "$dump" ]] && echo yes || echo no)"
    assert_eq no-stripped-name "" "$(grep -E '^(CODEO_|CLAUDE_|ANTHROPIC_)|^(GH_TOKEN|GITHUB_TOKEN|GH_ENTERPRISE_TOKEN|GITHUB_ENTERPRISE_TOKEN|AWS_SECRET_ACCESS_KEY|DATABASE_URL|GOOGLE_APPLICATION_CREDENTIALS|STRIPE_API_KEY|CLAUDECODE|GH_TOKEN_EXTRA|KEEP_ME)=' "$dump" || true)"
    assert_eq no-secret-value "" "$(grep -e secret -e /secret/ "$dump" || true)"
    assert_eq home "HOME=$HOME" "$(grep '^HOME=' "$dump")"
    assert_eq path "PATH=$PATH" "$(grep '^PATH=' "$dump")"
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

settings_and_run_resolve_a_relative_command() {
    local repo work log bad
    work=$(mktemp -d -p "$scratch")
    log="$work/log"
    echo c > "$work/criteria.md"
    # Relative and absolute paths in review.agy.command are forbidden; only bare executable names on PATH are accepted.
    for bad in "./bin/agy" "bin/agy" "/opt/agy" "$scratch/agy"; do
        repo=$(new_repo "{\"agy\":{\"command\":\"$bad\"}}")
        run_settings "$repo"
        assert_eq "settings $bad exit" 2 "$rc"
        [[ "$out" == *"must be a bare executable name on PATH"* ]] || assert_eq "settings $bad msg" "must be a bare executable name on PATH" "$out"
        run_status "$repo"
        assert_eq "status $bad exit" 0 "$rc"
        assert_eq "status $bad installed" "installed=no" "$(grep '^installed=' <<< "$out")"
        run_run "$repo" qc "$work/criteria.md"
        assert_eq "run $bad exit" 2 "$rc"
    done
    # A bare executable name on PATH works.
    printf '#!/usr/bin/env bash\nexec "%s" "$@"\n' "$plugin_root/tests/fixtures/agy/stub-agy.sh" > "$scratch/testbin/bare-path-agy"
    chmod +x "$scratch/testbin/bare-path-agy"
    repo=$(new_repo '{"agy":{"command":"bare-path-agy"}}')
    run_settings "$repo"
    assert_eq exit 0 "$rc"
    assert_eq command "command=bare-path-agy" "$(grep '^command=' <<< "$out")"
    AGY_STUB_MODE=ok AGY_STUB_LOG=/dev/null run_status "$repo"
    assert_eq installed "installed=yes" "$(grep '^installed=' <<< "$out")"
    AGY_STUB_MODE=ok AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    [[ "$out" == *findings* || "$out" == *severity* ]] || assert_eq findings "findings in output" "$out"
    repo=$(new_repo '{"agy":{"command":"missing-path-agy"}}')
    run_status "$repo"
    assert_eq not-installed "installed=no" "$(grep '^installed=' <<< "$out")"
    AGY_STUB_MODE=ok AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
    assert_eq missing-exit 10 "$rc"
}

run_repo_export_failure_is_a_codeo_line_and_exit_1() {
    local repo work log
    repo_with_stub true
    echo c > "$work/criteria.md"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
    assert_eq exit 1 "$rc"
    assert_eq line 1 "$(grep -c '^codeo: cannot export the repository for repoContext: ' <<< "$out")"
    assert_eq no-fatal 0 "$(grep -c -e '^fatal:' -e '^tar:' <<< "$out" || true)"
    assert_eq log "" "$(cat "$log")"
}

# run_run <repo> <args>...: sets out (both streams) and rc.
run_run() {
    local repo=$1
    shift
    rc=0
    out=$(cd "$repo" && bash "$script" run "$@" 2>&1) || rc=$?
}

# repo_with_stub <repoContext>: a repo whose review.agy.command is the stub; sets repo and work (a
# directory of input files outside the repo).
repo_with_stub() {
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\",\"repoContext\":$1}}")
    work=$(mktemp -d -p "$scratch")
    log="$work/log"
    : > "$log"
}

run_refuses_dossier_files() {
    local repo work log f
    repo_with_stub false
    mkdir -p "$repo/.codeo/312"
    echo "# plan" > "$repo/.codeo/312/implement.md"
    echo "notes" > "$repo/.codeo/notes.txt"
    echo "# plan" > "$work/plan.md"
    printf 'intro\n# Issue #312 — implement\nbody\n' > "$work/copy.txt"
    echo "fine" > "$work/ok.txt"
    for f in "$repo/.codeo/312/implement.md" "$repo/.codeo/notes.txt" "$work/plan.md" "$work/copy.txt"; do
        AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/ok.txt" "$f"
        assert_eq "exit $f" 15 "$rc"
        [[ "$out" == "codeo: agy not run: refused input — $f: "* ]] || assert_eq "message $f" "codeo: agy not run: refused input — $f: ..." "$out"
        assert_eq "log $f" "" "$(cat "$log")"
    done
}

run_announces_files_and_bytes_before_calling_agy() {
    local repo work log all a b
    repo_with_stub false
    printf 'one\ntwo\n' > "$work/criteria.md"
    printf 'diff --git a b\n' > "$work/diff.patch"
    a=$(wc -c < "$work/criteria.md" | tr -d ' ')
    b=$(wc -c < "$work/diff.patch" | tr -d ' ')
    all="$work/all"
    (cd "$repo" && AGY_STUB_MODE=record AGY_STUB_LOG=$all bash "$script" run qc "$work/criteria.md" "$work/diff.patch" 2>> "$all") > /dev/null || assert_eq exit 0 "$?"
    assert_eq manifest "$(printf 'review: sending to agy (qc):\nreview:   criteria.md  %s bytes\nreview:   diff.patch  %s bytes\nreview:   total %s bytes' "$a" "$b" "$((a + b))")"$'\nreview:   agy mode: plan' "$(head -n5 "$all")"
    [[ "$(sed -n 6p "$all")" == /* ]] || assert_eq stub-after-manifest "an absolute pwd line" "$(sed -n 6p "$all")"
}

run_agy_cwd_is_outside_the_repo_and_holds_only_input() {
    local repo work log cwd
    repo_with_stub false
    echo c > "$work/criteria.md"
    echo d > "$work/diff.patch"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md" "$work/diff.patch"
    assert_eq exit 0 "$rc"
    cwd=$(head -n1 "$log")
    [[ "$cwd" != "$(cd "$repo" && pwd -P)"* ]] || assert_eq cwd "outside the repo" "$cwd"
    assert_eq listing $'./input\n./input/criteria.md\n./input/diff.patch' "$(grep '^\./' "$log")"
}

run_scratch_removed_after_success_failure_and_sigterm() {
    local repo work log cwd pid sleeper
    repo_with_stub false
    echo c > "$work/criteria.md"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
    cwd=$(head -n1 "$log")
    assert_eq success-exit 0 "$rc"
    [[ ! -e "$cwd" ]] || assert_eq success-removed gone "$cwd"
    : > "$log"
    AGY_STUB_MODE=error AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
    cwd=$(head -n1 "$log")
    assert_eq failure-exit 13 "$rc"
    [[ ! -e "$cwd" ]] || assert_eq failure-removed gone "$cwd"
    # A stub that records and then sleeps, the helper killed mid-run.
    sleeper="$scratch/testbin/sleeper.sh"
    # shellcheck disable=SC2016
    printf '#!/usr/bin/env bash\npwd -P >> "$AGY_STUB_LOG"\necho $$ >> "$AGY_STUB_LOG"\nsleep 30 & echo $! >> "$AGY_STUB_LOG.pids"\nwait\n' > "$sleeper"
    chmod +x "$sleeper"
    repo=$(new_repo '{"agy":{"command":"sleeper.sh"}}')
    : > "$log"
    (cd "$repo" && AGY_STUB_LOG=$log exec bash "$script" run qc "$work/criteria.md" > /dev/null 2>&1) &
    pid=$!
    for _ in $(seq 100); do
        [[ $(wc -l < "$log") -ge 2 ]] && break
        sleep 0.1
    done
    cwd=$(head -n1 "$log")
    [[ -d "$cwd" ]] || assert_eq sigterm-started dir "$cwd"
    kill -TERM "$pid"
    wait "$pid" 2> /dev/null || true
    sleep 0.3
    [[ ! -e "$cwd" ]] || assert_eq sigterm-removed gone "$cwd"
    if kill -0 "$(sed -n 2p "$log")" 2> /dev/null; then
        assert_eq sigterm-stub-dead dead alive
        kill -KILL "$(sed -n 2p "$log")" 2> /dev/null || true
    fi
    if command -v setsid > /dev/null 2>&1; then
        if kill -0 "$(head -n1 "$log.pids")" 2> /dev/null; then
            assert_eq sigterm-grandchild-dead dead alive
            kill -KILL "$(head -n1 "$log.pids")" 2> /dev/null || true
        fi
    fi
}

run_repo_context_exports_the_committed_tree_only() {
    local repo work log
    repo_with_stub true
    mkdir -p "$repo/src" "$repo/.codeo/312"
    echo committed > "$repo/src/a.txt"
    echo tracked > "$repo/src/b.txt"
    echo "# plan" > "$repo/.codeo/312/implement.md"
    git -C "$repo" add -f src .codeo
    git -C "$repo" -c user.name=t -c user.email=t@t commit -q -m init
    echo untracked > "$repo/u.txt"
    echo changed > "$repo/src/b.txt"
    echo c > "$work/criteria.md"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq has-a 1 "$(grep -c '^\./repo/src/a\.txt$' "$log")"
    assert_eq no-codeo 0 "$(grep -c '\.codeo' "$log")"
    assert_eq no-untracked 0 "$(grep -c 'u\.txt' "$log")"
    [[ "$out" == *"review:   repository copy: 2 files, "* ]] || assert_eq manifest "repository copy: 2 files" "$out"
}

run_repo_context_exports_head_content() {
    local repo work log probe
    repo_with_stub true
    echo tracked > "$repo/b.txt"
    git -C "$repo" add b.txt
    git -C "$repo" -c user.name=t -c user.email=t@t commit -q -m init
    echo changed > "$repo/b.txt"
    echo c > "$work/criteria.md"
    probe="$scratch/testbin/probe.sh"
    # shellcheck disable=SC2016
    printf '#!/usr/bin/env bash\ncat repo/b.txt >> "$AGY_STUB_LOG"\n' > "$probe"
    chmod +x "$probe"
    repo=$(jq --arg c "probe.sh" '.review.agy.command = $c' "$repo/.codeo/config.json" > "$work/cfg" && cp "$work/cfg" "$(git -C "$repo" rev-parse --show-toplevel)/.codeo/config.json" && echo "$repo")
    AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
    assert_eq head-content tracked "$(cat "$log")"
}

run_repo_context_drops_symlinks_nested_codeo_and_dossiers() {
    local n
    local repo work log
    repo_with_stub true
    mkdir -p "$repo/pkg/.codeo" "$repo/src/sub"
    echo keep > "$repo/src/keep.txt"
    ln -s /etc/passwd "$repo/abs-link"
    ln -s ../../.. "$repo/src/sub/rel-link"
    echo secret > "$repo/pkg/.codeo/x.md"
    echo p > "$repo/src/plan.md"
    printf 'x\n  # Issue #5 — QC  \n' > "$repo/src/copy.txt"
    git -C "$repo" add -f .
    git -C "$repo" -c user.name=t -c user.email=t@t commit -q -m init
    echo c > "$work/criteria.md"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq listing $'./input\n./input/criteria.md\n./repo\n./repo-files.txt\n./repo/src\n./repo/src/keep.txt' "$(grep '^\./' "$log" | grep -v '^\./repo/\(src/sub\|pkg\)$' | grep -v '^\./repo/\.')"
    for n in abs-link rel-link '\.codeo' 'x\.md' 'plan\.md' 'copy\.txt'; do
        assert_eq "absent $n" 0 "$(grep -c "$n" "$log")"
    done
    [[ "$out" == *"repository copy: 1 files, 5 bytes"* ]] || assert_eq manifest "repository copy: 1 files, 5 bytes" "$out"
}

run_refuses_header_variants_and_symlinked_names() {
    local repo work log f
    repo_with_stub false
    echo ok > "$work/ok.txt"
    printf '  # Issue #1 — qc\n' > "$work/lead.txt"
    printf '# Issue #1 — qc  \n' > "$work/trail.txt"
    printf '# Issue #1 — QC\n' > "$work/upper.txt"
    printf 'a\r\n# Issue #1 — qc\r\n' > "$work/crlf.txt"
    ln -s "$work/ok.txt" "$work/plan.md"
    mkdir -p "$repo/.codeo/1"
    echo n > "$repo/.codeo/1/notes.txt"
    ln -s "$repo/.codeo/1/notes.txt" "$work/innocent.txt"
    for f in lead trail upper crlf; do
        AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/$f.txt"
        assert_eq "exit $f" 15 "$rc"
    done
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/plan.md"
    assert_eq symlink-name 15 "$rc"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/innocent.txt"
    assert_eq symlink-to-codeo 15 "$rc"
    assert_eq log "" "$(cat "$log")"
}

run_does_not_refuse_a_lookalike_directory() {
    local repo work log
    repo_with_stub false
    mkdir "$work/x" "$work/x/.codeo.bak"
    echo f > "$work/x/.codeo.bak/f"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/x/.codeo.bak/f"
    assert_eq exit 0 "$rc"
}

run_refuses_a_cr_only_header() {
    local repo work log
    repo_with_stub false
    printf 'a\r# Issue #1 — qc\rb\r' > "$work/cr.txt"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/cr.txt"
    assert_eq exit 15 "$rc"
}

run_repo_context_fails_closed_when_a_header_file_cannot_be_removed() {
    local repo work log shim="$scratch/rmshim" real_rm
    # Look up rm on the default system PATH so a session rm-guard first on PATH is bypassed without
    # putting a system directory on PATH (tests/system-path.test.sh).
    real_rm=$(command -p -v rm)
    repo_with_stub true
    printf 'x\r# Issue #5 — qc\r' > "$repo/copy.txt"
    git -C "$repo" add -f copy.txt
    git -C "$repo" -c user.name=t -c user.email=t@t commit -q -m init
    echo c > "$work/criteria.md"
    mkdir -p "$shim"
    # shellcheck disable=SC2016
    printf '#!/usr/bin/env bash\nfor a in "$@"; do [[ "$a" == */repo/copy.txt ]] && exit 1; done\nexec %s "$@"\n' "$real_rm" > "$shim/rm"
    chmod +x "$shim/rm"
    PATH="$shim:$PATH" AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
    assert_eq exit 15 "$rc"
    assert_eq log "" "$(cat "$log")"
}

run_cleanup_is_bounded_when_agy_ignores_term() {
    local repo work log cwd pid start stubpid
    repo_with_stub false
    echo c > "$work/criteria.md"
    # shellcheck disable=SC2016
    printf '#!/usr/bin/env bash\ntrap "" TERM\npwd -P >> "$AGY_STUB_LOG"\necho $$ >> "$AGY_STUB_LOG"\nsleep 30\n' > "$scratch/testbin/stubborn.sh"
    chmod +x "$scratch/testbin/stubborn.sh"
    repo=$(new_repo '{"agy":{"command":"stubborn.sh"}}')
    (cd "$repo" && AGY_STUB_LOG=$log exec bash "$script" run qc "$work/criteria.md" > /dev/null 2>&1) &
    pid=$!
    for _ in $(seq 100); do
        [[ $(wc -l < "$log") -ge 2 ]] && break
        sleep 0.1
    done
    cwd=$(head -n1 "$log")
    stubpid=$(sed -n 2p "$log")
    start=$SECONDS
    kill -TERM "$pid"
    wait "$pid" 2> /dev/null || true
    [[ $((SECONDS - start)) -le 10 ]] || assert_eq prompt "within 10s" "$((SECONDS - start))s"
    [[ ! -e "$cwd" ]] || assert_eq removed gone "$cwd"
    if kill -0 "$stubpid" 2> /dev/null; then
        assert_eq stub-dead dead alive
        kill -KILL "$stubpid" 2> /dev/null || true
    fi
}

run_refuses_a_large_file_with_a_header_on_line_one() {
    local repo work log
    repo_with_stub false
    { echo '# Issue #5 — qc'; seq 20000 | sed 's/^/filler line to push the file past the pipe buffer /'; } > "$work/big.txt"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/big.txt"
    assert_eq exit 15 "$rc"
    assert_eq log "" "$(cat "$log")"
}

run_repo_context_strips_a_large_header_file() {
    local repo work log
    repo_with_stub true
    { echo '# Issue #5 — qc'; seq 20000 | sed 's/^/filler line to push the file past the pipe buffer /'; } > "$repo/big.txt"
    echo keep > "$repo/keep.txt"
    git -C "$repo" add -f big.txt keep.txt
    git -C "$repo" -c user.name=t -c user.email=t@t commit -q -m init
    echo c > "$work/criteria.md"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq big-absent 0 "$(grep -c 'big\.txt' "$log")"
    assert_eq keep-present 1 "$(grep -c 'keep\.txt' "$log")"
}

run_refuses_when_the_header_check_cannot_run() {
    local repo work log shim="$scratch/grepshim" real_grep
    real_grep=$(command -v grep)
    repo_with_stub false
    echo fine > "$work/ok.txt"
    mkdir -p "$shim"
    # shellcheck disable=SC2016
    printf '#!/usr/bin/env bash\nfor a in "$@"; do [[ "$a" == *"# Issue #"* ]] && exit 2; done\nexec %s "$@"\n' "$real_grep" > "$shim/grep"
    chmod +x "$shim/grep"
    PATH="$shim:$PATH" AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/ok.txt"
    assert_eq exit 15 "$rc"
    assert_eq log "" "$(cat "$log")"
}

run_repo_context_off_sends_no_repo() {
    local repo work log
    repo_with_stub false
    echo c > "$work/criteria.md"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq no-repo 0 "$(grep -c 'repo' <<< "$(grep '^\./' "$log")")"
    [[ "$out" != *"repository copy"* ]] || assert_eq manifest "no repository line" "$out"
}

run_refuses_duplicate_basenames() {
    local repo work log
    repo_with_stub false
    mkdir "$work/x" "$work/y" "$work/sp ace"
    echo 1 > "$work/x/a.md"
    echo 2 > "$work/y/a.md"
    echo 3 > "$work/sp ace/b.md"
    echo 4 > "$work/has space.md"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/x/a.md" "$work/y/a.md"
    assert_eq duplicate-exit 2 "$rc"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/has space.md"
    assert_eq space-exit 2 "$rc"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc
    assert_eq no-files-exit 2 "$rc"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" bogus "$work/x/a.md"
    assert_eq bad-point-exit 2 "$rc"
    assert_eq log "" "$(cat "$log")"
}

# agy_repo [<extra review.agy json>]: a repo whose command is the stub; sets repo and work.
agy_repo() {
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\"${1:+,$1}}}")
    work=$(mktemp -d -p "$scratch")
    log="$work/log"
    : > "$log"
    echo c > "$work/criteria.md"
}

# run_split: like run_run, but stdout and stderr apart (sets out, err, rc).
run_split() {
    local repo=$1
    shift
    rc=0
    out=$(cd "$repo" && bash "$script" run "$@" 2> "$work/err") || rc=$?
    err=$(grep -v '^review:' "$work/err" || true)
}

run_success_prints_findings() {
    local repo work log out err
    agy_repo
    AGY_STUB_MODE=ok run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq stderr "" "$err"
    assert_eq valid true "$(jq -r '(.summary|type=="string") and (.findings|type=="array") and (.findings|length==1)' <<< "$out")"
    assert_eq keys "findings,summary" "$(jq -r 'keys|join(",")' <<< "$out")"
}

run_not_installed() {
    local repo work log out err
    agy_repo
    repo=$(new_repo '{"agy":{"command":"no-such-agy"}}')
    run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 10 "$rc"
    assert_eq stdout "" "$out"
    [[ "$err" == "codeo: agy not run: not installed — "* ]] || assert_eq message "codeo: agy not run: not installed — ..." "$err"
}

run_not_signed_in() {
    local repo work log out err
    agy_repo
    AGY_STUB_MODE=not-signed-in run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 11 "$rc"
    assert_eq stdout "" "$out"
    [[ "$err" == "codeo: agy not run: not signed in — "* ]] || assert_eq message "codeo: agy not run: not signed in — ..." "$err"
    # A killed signed-out run: timeout's 124 with the phrase in the output is still not signed in.
    AGY_STUB_MODE=not-signed-in AGY_STUB_SIGNED_OUT_EXIT=124 run_split "$repo" qc "$work/criteria.md"
    assert_eq exit-124 11 "$rc"
}

run_timed_out_by_agy() {
    local repo work log out err
    agy_repo
    AGY_STUB_MODE=timeout run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 12 "$rc"
    [[ "$err" == "codeo: agy not run: timed out — "* ]] || assert_eq message "codeo: agy not run: timed out — ..." "$err"
}

run_timed_out_by_the_helper() {
    local repo work log out err start=$SECONDS
    agy_repo '"timeout":1'
    CODEO_REVIEW_TIMEOUT_GRACE=0 AGY_STUB_MODE=sleep run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 12 "$rc"
    [[ "$err" == "codeo: agy not run: timed out — "* ]] || assert_eq message "codeo: agy not run: timed out — ..." "$err"
    [[ $((SECONDS - start)) -le 5 ]] || assert_eq quick "within 5s" "$((SECONDS - start))s"
}

run_agy_error() {
    local repo work log out err prefix
    agy_repo
    AGY_STUB_MODE=error run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 13 "$rc"
    [[ "$err" == "codeo: agy not run: agy error — "*"invalid model selection"* ]] || assert_eq message "agy error quoting agy's text" "$err"
    [[ "$err" != *$'\n'* ]] || assert_eq one-line "one line" "$err"
    prefix="codeo: agy not run: agy error — "
    [[ ${#err} -le $((${#prefix} + 300)) ]] || assert_eq bounded "at most 300 chars of detail" "${#err}"
}

run_unusable_output() {
    local repo work log out err mode
    agy_repo
    for mode in garbage wrong-shape no-severity; do
        AGY_STUB_MODE=$mode run_split "$repo" qc "$work/criteria.md"
        assert_eq "exit $mode" 14 "$rc"
        assert_eq "stdout $mode" "" "$out"
        [[ "$err" == "codeo: agy not run: unusable output — "* ]] || assert_eq "message $mode" "codeo: agy not run: unusable output — ..." "$err"
    done
}

run_failure_messages_are_distinct() {
    local repo work log out err mode seen="" m
    agy_repo
    run_split "$(new_repo '{"agy":{"command":"no-such-agy"}}')" qc "$work/criteria.md"
    seen+="$err"$'\n'
    for mode in not-signed-in timeout error garbage; do
        AGY_STUB_MODE=$mode run_split "$repo" qc "$work/criteria.md"
        seen+="$err"$'\n'
    done
    printf 'x\n# Issue #1 — qc\n' > "$work/hdr.txt"
    run_split "$repo" qc "$work/hdr.txt"
    seen+="$err"$'\n'
    assert_eq count 6 "$(sort -u <<< "${seen%$'\n'}" | wc -l | tr -d ' ')"
    for m in "not installed" "not signed in" "timed out" "agy error" "unusable output" "refused input"; do
        [[ "$seen" == *"$m"* ]] || assert_eq "has $m" present absent
    done
}

run_passes_the_configured_flags() {
    local repo work log out err prompt_line
    agy_repo '"model":"gemini-4-neon-high","effort":"high","timeout":90'
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq model $'--model\ngemini-4-neon-high' "$(grep -x -A1 -e '--model' "$log")"
    assert_eq effort $'--effort\nhigh' "$(grep -x -A1 -e '--effort' "$log")"
    assert_eq print-timeout $'--print-timeout\n90s' "$(grep -x -A1 -e '--print-timeout' "$log")"
    assert_eq format $'--output-format\njson' "$(grep -x -A1 -e '--output-format' "$log")"
    assert_eq schema-flag 1 "$(grep -cx -e '--json-schema' "$log")"
    prompt_line=$(grep -m1 -e '^--print=' "$log" || true)
    [[ "$prompt_line" == "--print=You are a second reviewer of a change."* ]] || assert_eq prompt "--print=You are a second reviewer of a change." "$prompt_line"
    # Without model and effort configured, neither flag is passed.
    agy_repo
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_split "$repo" plan "$work/criteria.md"
    assert_eq no-model 0 "$(grep -cx -e '--model' "$log")"
    assert_eq no-effort 0 "$(grep -cx -e '--effort' "$log")"
    assert_eq plan-prompt 1 "$(grep -c -e '^--print=You are a second reviewer of an implementation plan' "$log")"
}

run_status_error_is_a_failure() {
    local repo work log out err
    agy_repo
    AGY_STUB_MODE=status-error run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 13 "$rc"
    assert_eq stdout "" "$out"
    assert_eq message "codeo: agy not run: agy error — model overloaded" "$err"
}

run_error_detail_has_no_control_characters() {
    local repo work log out err
    agy_repo
    AGY_STUB_MODE=ansi-error run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 13 "$rc"
    assert_eq controls 0 "$(printf '%s' "${err#*— }" | LC_ALL=C tr -d '[:print:]' | wc -c | tr -d ' ')"
    [[ "$err" == *"red"* ]] || assert_eq quotes "the error text" "$err"
}

run_timed_out_when_agy_ignores_term() {
    local repo work log out err start=$SECONDS cwd
    agy_repo '"timeout":1'
    # shellcheck disable=SC2016
    printf '#!/usr/bin/env bash\ntrap "" TERM\npwd -P >> "$AGY_STUB_LOG"\nwhile :; do sleep 1; done\n' > "$scratch/testbin/deaf.sh"
    chmod +x "$scratch/testbin/deaf.sh"
    repo=$(new_repo '{"agy":{"command":"deaf.sh","timeout":1}}')
    CODEO_REVIEW_TIMEOUT_GRACE=0 AGY_STUB_LOG=$log run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 12 "$rc"
    [[ $((SECONDS - start)) -le 10 ]] || assert_eq quick "within 10s" "$((SECONDS - start))s"
    cwd=$(head -n1 "$log")
    [[ ! -e "$cwd" ]] || assert_eq removed gone "$cwd"
}

run_rejects_a_bad_timeout_grace() {
    local repo work log out err
    agy_repo
    CODEO_REVIEW_TIMEOUT_GRACE=abc AGY_STUB_MODE=ok run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 2 "$rc"
    assert_eq message "codeo: CODEO_REVIEW_TIMEOUT_GRACE must be a non-negative integer" "$err"
}

run_kills_a_descendant_agy_left_behind() {
    local repo work log out err pid
    command -v setsid > /dev/null 2>&1 || return 0
    agy_repo '"timeout":1'
    AGY_STUB_BG=1 AGY_STUB_MODE=ok AGY_STUB_LOG=$log run_split "$repo" qc "$work/criteria.md"
    assert_eq exit-ok 0 "$rc"
    pid=$(head -n1 "$log.pids")
    ! kill -0 "$pid" 2> /dev/null || { assert_eq descendant-dead-after-success dead alive; kill -KILL "$pid" 2> /dev/null || true; }
    rm -f "$log.pids"
    CODEO_REVIEW_TIMEOUT_GRACE=0 AGY_STUB_BG=1 AGY_STUB_MODE=sleep AGY_STUB_LOG=$log run_split "$repo" qc "$work/criteria.md"
    assert_eq exit-timeout 12 "$rc"
    pid=$(head -n1 "$log.pids")
    ! kill -0 "$pid" 2> /dev/null || { assert_eq descendant-dead-after-timeout dead alive; kill -KILL "$pid" 2> /dev/null || true; }
}

run_print_timeout_is_a_timeout_however_it_is_printed() {
    local repo work log out err
    agy_repo
    AGY_STUB_MODE=timeout-pretty run_split "$repo" qc "$work/criteria.md"
    assert_eq pretty-exit 12 "$rc"
    AGY_STUB_MODE=timeout run_split "$repo" qc "$work/criteria.md"
    assert_eq compact-exit 12 "$rc"
    printf '#!/usr/bin/env bash\necho '"'"'{"status":"SUCCESS","finished_reason":"print_timeout","structured_output":{"summary":"s","findings":[]}}'"'"'\n' > "$scratch/testbin/pt.sh"
    chmod +x "$scratch/testbin/pt.sh"
    repo=$(new_repo '{"agy":{"command":"pt.sh"}}')
    run_split "$repo" qc "$work/criteria.md"
    assert_eq success-with-print-timeout 12 "$rc"
    assert_eq stdout "" "$out"
}

run_passes_agy_the_plan_mode() {
    local repo work log point
    repo_with_stub false
    echo c > "$work/criteria.md"
    for point in qc plan issue triage; do
        : > "$log"
        AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" "$point" "$work/criteria.md"
        assert_eq "exit $point" 0 "$rc"
        assert_eq "mode $point" $'--mode\nplan' "$(grep -x -A1 -e '--mode' "$log")"
        assert_eq "once $point" 1 "$(grep -cx -e '--mode' "$log")"
    done
}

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

every_review_prompt_forbids_shell_commands() {
    local f n=0
    for f in "$plugin_root"/lib/review/prompt-*.txt; do
        n=$((n + 1))
        assert_eq "tool ${f##*/}" 1 "$(grep -c 'with your file-reading tool' "$f")"
        assert_eq "no-shell ${f##*/}" 1 "$(grep -c 'do not run shell commands' "$f")"
    done
    assert_eq prompt-files 7 "$n"
    assert_eq wiki 1 "$(grep -c 'do not run shell commands' "$plugin_root/lib/wiki/prompt.txt")"
    # Where a repository copy can exist, the rule that limits reading allows its path list.
    for f in qc plan issue triage map pr; do
        assert_eq "list $f" 1 "$(grep -c 'repo-files\.txt' "$plugin_root/lib/review/prompt-$f.txt")"
    done
    assert_eq list-tests 0 "$(grep -c 'repo-files\.txt' "$plugin_root/lib/review/prompt-tests.txt" || true)"
}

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

run_listing_leaves_no_temp_file_in_tmpdir() {
    local repo work log out err tmp bin
    agy_repo '"repoContext":true'
    commit_file "$repo" README.md
    tmp="$work/tmp"
    bin="$work/bin"
    mkdir -p "$tmp" "$bin"
    # A finished run leaves nothing in TMPDIR.
    rc=0
    out=$(cd "$repo" && TMPDIR="$tmp" AGY_STUB_MODE=ok AGY_STUB_LOG=$log bash "$script" run qc "$work/criteria.md" 2> /dev/null) || rc=$?
    assert_eq exit 0 "$rc"
    assert_eq left-after-run 0 "$(find "$tmp" -mindepth 1 | wc -l | tr -d ' ')"
    # A SIGTERM while sort writes the listing: the temp files must go with the scratch directory.
    printf '#!/bin/bash\nkill -TERM "$PPID"\nexit 0\n' > "$bin/sort"
    chmod +x "$bin/sort"
    rc=0
    out=$(cd "$repo" && PATH="$bin:$PATH" TMPDIR="$tmp" AGY_STUB_MODE=ok AGY_STUB_LOG=$log bash "$script" run qc "$work/criteria.md" 2> /dev/null) || rc=$?
    assert_eq sigterm-exit 143 "$rc"
    assert_eq left-after-sigterm 0 "$(find "$tmp" -mindepth 1 | wc -l | tr -d ' ')"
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

manifest_and_run_name_the_mode() {
    local repo work log mout rerr
    repo_with_stub false
    echo c > "$work/criteria.md"
    mout=$(cd "$repo" && bash "$script" manifest qc "$work/criteria.md" 2> /dev/null)
    assert_eq manifest-last 'review:   agy mode: plan' "$(tail -n1 <<< "$mout")"
    rerr=$(cd "$repo" && AGY_STUB_MODE=record AGY_STUB_LOG=$log bash "$script" run qc "$work/criteria.md" 2>&1 > /dev/null)
    assert_eq run-last 'review:   agy mode: plan' "$(grep '^review:' <<< "$rerr" | tail -n1)"
}

manifest_never_calls_agy_and_prints_what_run_prints() {
    local repo work log all a b mout mrc=0 rrc=0 rerr
    repo_with_stub true
    printf 'one\ntwo\n' > "$work/criteria.md"
    printf 'diff --git a b\n' > "$work/diff.patch"
    echo tracked > "$repo/tracked.txt"
    git -C "$repo" add tracked.txt
    git -C "$repo" -c user.email=t@t -c user.name=t commit -qm one
    : > "$log"
    mout=$(cd "$repo" && AGY_STUB_MODE=record AGY_STUB_LOG=$log bash "$script" manifest qc "$work/criteria.md" "$work/diff.patch" 2> "$scratch/m.err") || mrc=$?
    assert_eq manifest-exit 0 "$mrc"
    assert_eq manifest-stderr "" "$(cat "$scratch/m.err")"
    assert_eq manifest-stub-log "" "$(cat "$log")"
    a=$(wc -c < "$work/criteria.md" | tr -d ' ')
    b=$(wc -c < "$work/diff.patch" | tr -d ' ')
    [[ "$mout" == "review: sending to agy (qc):"$'\n'"review:   criteria.md  $a bytes"$'\n'"review:   diff.patch  $b bytes"$'\n'"review:   repository copy: "* ]] || assert_eq manifest-lines "criteria, diff, repository copy" "$mout"
    # run prints the same lines on stderr.
    all="$work/all"
    (cd "$repo" && AGY_STUB_MODE=record AGY_STUB_LOG=$log bash "$script" run qc "$work/criteria.md" "$work/diff.patch" 2> "$all") > /dev/null || rrc=$?
    assert_eq run-exit 0 "$rrc"
    rerr=$(grep '^review:' "$all")
    assert_eq same-lines "$mout" "$rerr"
}

manifest_refuses_dossier_files_like_run() {
    local repo work log f
    repo_with_stub false
    mkdir -p "$repo/.codeo/312"
    echo "# plan" > "$repo/.codeo/312/implement.md"
    echo "# plan" > "$work/plan.md"
    printf 'intro\n# Issue #312 — implement\nbody\n' > "$work/copy.txt"
    echo "fine" > "$work/ok.txt"
    for f in "$repo/.codeo/312/implement.md" "$work/plan.md" "$work/copy.txt"; do
        rc=0
        out=$(cd "$repo" && AGY_STUB_MODE=record AGY_STUB_LOG=$log bash "$script" manifest qc "$work/ok.txt" "$f" 2>&1) || rc=$?
        assert_eq "exit $f" 15 "$rc"
        [[ "$out" == "codeo: agy not run: refused input — $f: "* ]] || assert_eq "message $f" "refused input" "$out"
        assert_eq "log $f" "" "$(cat "$log")"
    done
    rc=0
    out=$(cd "$repo" && bash "$script" manifest 2>&1) || rc=$?
    assert_eq usage-exit 2 "$rc"
}

run_works_without_timeout_and_never_calls_it_not_installed() {
    local repo work log mirror="$scratch/notimeout" got
    repo_with_stub false
    echo c > "$work/criteria.md"
    path_without "$mirror" agy timeout gtimeout > /dev/null
    assert_eq no-timeout "" "$(PATH="$mirror" command -v timeout || true)"
    assert_eq no-gtimeout "" "$(PATH="$mirror" command -v gtimeout || true)"
    rc=0
    out=$(cd "$repo" && PATH="$mirror" AGY_STUB_MODE=record AGY_STUB_LOG=$log bash "$script" run qc "$work/criteria.md" 2> "$scratch/nt.err") || rc=$?
    assert_eq exit 0 "$rc"
    assert_eq stderr-has-no-failure 0 "$(grep -c 'agy not run' "$scratch/nt.err" || true)"
    got=$(grep -x -A1 -e '--print-timeout' "$log" | tr '\n' ' ')
    assert_eq print-timeout "--print-timeout 600s " "$got"
}

run_and_manifest_refuse_a_bad_setting_with_exit_2() {
    local repo work log mode extra
    for extra in '"timeout":0' '"timeout":false' '"timeout":""' '"model":false' '"effort":""' '"repoContext":"yes"'; do
        repo=$(new_repo "{\"agy\":{\"command\":\"$stub\",$extra}}")
        work=$(mktemp -d -p "$scratch")
        log="$work/log"
        : > "$log"
        echo c > "$work/criteria.md"
        for mode in run manifest; do
            rc=0
            out=$(cd "$repo" && AGY_STUB_MODE=record AGY_STUB_LOG=$log bash "$script" "$mode" qc "$work/criteria.md" 2>&1) || rc=$?
            assert_eq "$mode $extra exit" 2 "$rc"
            [[ "$out" == "codeo: review.agy."* ]] || assert_eq "$mode $extra message" "a codeo: review.agy. line" "$out"
            [[ "$out" != *"unbound variable"* ]] || assert_eq "$mode $extra no bash internals" "none" "$out"
            assert_eq "$mode $extra log" "" "$(cat "$log")"
        done
    done
}

settings_rejects_a_false_or_empty_timeout() {
    local repo extra
    for extra in '"timeout":false' '"timeout":""' '"timeout":"90"' '"timeout":null'; do
        repo=$(new_repo "{\"agy\":{$extra}}")
        run_settings "$repo"
        if [[ "$extra" == '"timeout":null' ]]; then
            assert_eq "exit $extra" 0 "$rc"
        else
            assert_eq "exit $extra" 2 "$rc"
            assert_eq "message $extra" "codeo: review.agy.timeout must be a positive integer" "$out"
        fi
    done
}

run_repo_context_counts_without_gnu_find_or_unpadded_wc() {
    local repo work log shims real_find real_wc mout mrc=0
    repo_with_stub true
    shims="$scratch/shims-$RANDOM"
    mkdir -p "$shims"
    real_find=$(command -v find)
    real_wc=$(command -v wc)
    # A find that rejects -printf the way BSD find does, and a wc that pads its numbers the way BSD wc does.
    printf '#!/bin/sh\nfor a in "$@"; do\n  if [ "$a" = -printf ]; then echo "find: -printf: unknown primary or operator" >&2; exit 1; fi\ndone\nexec %s "$@"\n' "$real_find" > "$shims/find"
    printf '#!/bin/sh\n%s "$@" | sed '"'"'s/^\\([0-9][0-9]*\\)/        \\1/'"'"'\n' "$real_wc" > "$shims/wc"
    chmod +x "$shims/find" "$shims/wc"
    printf 'abcde' > "$repo/a.txt"
    printf 'fgh' > "$repo/b.txt"
    git -C "$repo" add a.txt b.txt
    git -C "$repo" commit -q -m init
    echo c > "$work/criteria.md"
    mout=$(cd "$repo" && PATH="$shims:$PATH" bash "$script" manifest qc "$work/criteria.md" 2>&1) || mrc=$?
    assert_eq exit 0 "$mrc"
    [[ "$mout" == *"repository copy: 2 files, 8 bytes"* ]] || assert_eq counts "repository copy: 2 files, 8 bytes" "$mout"
    [[ "$mout" == *"criteria.md  2 bytes"* ]] || assert_eq input-bytes "criteria.md  2 bytes" "$mout"
    [[ "$mout" == *"total 10 bytes"* ]] || assert_eq total "total 10 bytes" "$mout"
}

run_refuses_a_tmpdir_inside_the_repository() {
    local repo work log rc2=0 out2
    repo_with_stub false
    mkdir -p "$repo/tmp"
    echo c > "$work/criteria.md"
    out2=$(cd "$repo" && TMPDIR="$repo/tmp" AGY_STUB_MODE=record AGY_STUB_LOG=$log bash "$script" run qc "$work/criteria.md" 2>&1) || rc2=$?
    assert_eq exit 2 "$rc2"
    assert_eq message "codeo: TMPDIR is inside the repository; set it outside" "$out2"
    assert_eq log "" "$(cat "$log")"
    assert_eq left-behind 0 "$(find "$repo/tmp" -mindepth 1 | wc -l | tr -d ' ')"
    rc2=0
    out2=$(cd "$repo" && TMPDIR="$repo/tmp" bash "$script" manifest qc "$work/criteria.md" 2>&1) || rc2=$?
    assert_eq manifest-exit 2 "$rc2"
}

settings_report_an_unreadable_config_not_a_bad_repoContext() {
    local repo
    repo=$(new_repo)
    rm "$repo/.codeo/config.json"
    run_settings "$repo"
    assert_eq missing-exit 2 "$rc"
    assert_eq missing-message "codeo: cannot read review.agy settings from the config" "$out"
    repo=$(new_repo)
    printf '{not json' > "$repo/.codeo/config.json"
    run_settings "$repo"
    assert_eq malformed-exit 2 "$rc"
    assert_eq malformed-message "codeo: cannot read review.agy settings from the config" "$out"
    repo=$(new_repo '{"agy":"on"}')
    run_settings "$repo"
    assert_eq non-object-exit 2 "$rc"
    assert_eq non-object-message "codeo: cannot read review.agy settings from the config" "$out"
    run_status "$repo"
    assert_eq status-exit 0 "$rc"
}

run_and_manifest_refuse_when_find_fails_or_leaves_a_link() {
    local repo work log shims mode point
    repo_with_stub true
    echo c > "$repo/a.txt"
    git -C "$repo" add a.txt
    git -C "$repo" commit -q -m init
    echo c > "$work/criteria.md"
    shims="$scratch/findshims-$RANDOM"
    mkdir -p "$shims"
    real_find=$(command -v find)
    for mode in fail link; do
        if [[ "$mode" == fail ]]; then
            printf '#!/bin/sh\nfor a in "$@"; do [ "$a" = -print0 ] && exit 1; done\nexec %s "$@"\n' "$real_find" > "$shims/find"
        else
            printf '#!/bin/sh\nfor a in "$@"; do last=$a; [ "$a" = -o ] && has=1; done\nif [ "$has" = 1 ] && [ "$last" = -print ]; then echo "$1/stray"; exit 0; fi\nexec %s "$@"\n' "$real_find" > "$shims/find"
        fi
        chmod +x "$shims/find"
        AGY_STUB_MODE=record AGY_STUB_LOG=$log PATH="$shims:$PATH" run_run "$repo" qc "$work/criteria.md"
        assert_eq "run-$mode-exit" 15 "$rc"
        assert_eq "run-$mode-log" "" "$(cat "$log")"
        rc=0
        out=$(cd "$repo" && PATH="$shims:$PATH" bash "$script" manifest qc "$work/criteria.md" 2>&1) || rc=$?
        assert_eq "manifest-$mode-exit" 15 "$rc"
        [[ "$out" != *"total "* ]] || assert_eq "manifest-$mode-nothing" "no manifest" "$out"
    done
}

run_refuses_a_link_inside_a_codeo_directory_as_passed() {
    local repo work log
    repo_with_stub false
    mkdir -p "$repo/.codeo/x" "$work/outside"
    echo secret > "$work/outside/note.txt"
    ln -s "$work/outside/note.txt" "$repo/.codeo/x/link.txt"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$repo/.codeo/x/link.txt"
    assert_eq exit 15 "$rc"
    assert_eq log "" "$(cat "$log")"
    [[ "$out" == *"inside a .codeo directory"* ]] || assert_eq message "inside a .codeo directory" "$out"
}

usage_error_exits_2() {
    local repo
    repo=$(new_repo)
    rc=0
    out=$(cd "$repo" && bash "$script" bogus 2>&1) || rc=$?
    assert_eq exit 2 "$rc"
    assert_eq usage "usage: review.sh settings [--backend <agy|claude>] [<point>] | default | status [--backend <agy|claude>] | manifest [--backend <agy|claude>] [--boundary <a|b>] [--require-boundary] <point> <file>... | run [--backend <agy|claude>] [--boundary <a|b>] [--require-boundary] <point> <file>... (point: qc, plan, issue, triage, wiki, map, tests or pr; pr takes [--base <ref>] and its files are optional)" "$out"
}

path_without_hides_a_stub_named_agy() {
    local bin="$scratch/stubbin" found hidden
    mkdir -p "$bin"
    printf '#!/bin/sh\nexit 0\n' > "$bin/agy"
    chmod +x "$bin/agy"
    found=$(PATH="$bin:$PATH" command -v agy || true)
    assert_eq stub "$bin/agy" "$found"
    mkdir -p "$scratch/emptybin"
    hidden=$(PATH="$scratch/emptybin:$(PATH="$bin:$PATH" path_without "$scratch/mirror" agy)" command -v agy || true)
    assert_eq hidden "" "$hidden"
}

no_agy_on_the_test_path() {
    assert_eq agy "" "$(command -v agy || true)"
}

brain_dir() { echo "$HOME/.gemini/antigravity-cli/brain"; }

# brain_setup [<agy-json>]: sets repo, work and the three ids; leaves one old brain directory.
brain_setup() {
    agy_repo "${1:-}"
    rm -rf "$HOME/.gemini"
    mine=11111111-1111-4111-8111-111111111111
    other=22222222-2222-4222-8222-222222222222
    old=33333333-3333-4333-8333-333333333333
    mkdir -p "$(brain_dir)/$old/plan" "$HOME/.gemini/antigravity-cli/conversations"
}

brain_exists() { [[ -d "$(brain_dir)/$1" ]] && echo yes || echo no; }

run_removes_its_brain_directory_after_success() {
    local repo work log out err mine other old
    brain_setup
    AGY_STUB_MODE=ok AGY_STUB_BRAIN=$mine run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq mine no "$(brain_exists "$mine")"
    assert_eq old yes "$(brain_exists "$old")"
}

run_removes_its_brain_directory_after_failure() {
    local repo work log out err mine other old
    brain_setup
    AGY_STUB_MODE=error AGY_STUB_BRAIN=$mine run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 13 "$rc"
    assert_eq mine no "$(brain_exists "$mine")"
    assert_eq old yes "$(brain_exists "$old")"
}

run_removes_its_brain_directory_after_a_helper_timeout() {
    local repo work log out err mine other old
    brain_setup '"timeout":1'
    CODEO_REVIEW_TIMEOUT_GRACE=0 AGY_STUB_BRAIN_MARK="$work/made" AGY_STUB_MODE=sleep AGY_STUB_BRAIN=$mine run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 12 "$rc"
    assert_eq stub-made-it yes "$([[ -e "$work/made" ]] && echo yes || echo no)"
    assert_eq mine no "$(brain_exists "$mine")"
    assert_eq old yes "$(brain_exists "$old")"
}

run_removes_its_brain_directory_after_a_print_timeout() {
    local repo work log out err mine other old
    brain_setup
    AGY_STUB_MODE=timeout AGY_STUB_BRAIN=$mine run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 12 "$rc"
    assert_eq mine no "$(brain_exists "$mine")"
    assert_eq old yes "$(brain_exists "$old")"
}

run_keeps_another_sessions_directory_when_the_answer_names_its_own() {
    local repo work log out err mine other old
    brain_setup
    AGY_STUB_MODE=ok AGY_STUB_BRAIN=$mine AGY_STUB_BRAIN_OTHER=$other run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq mine no "$(brain_exists "$mine")"
    assert_eq other yes "$(brain_exists "$other")"
    assert_eq old yes "$(brain_exists "$old")"
}

run_removes_every_new_directory_when_there_is_no_answer() {
    # When multiple concurrent fresh brain directories exist and no conversation_id was answered,
    # remove_run_state must NOT wipe unrelated concurrent agy sessions (#617).
    local repo work log out err mine other old
    brain_setup '"timeout":1'
    CODEO_REVIEW_TIMEOUT_GRACE=0 AGY_STUB_BRAIN_MARK="$work/made" AGY_STUB_MODE=sleep AGY_STUB_BRAIN=$mine AGY_STUB_BRAIN_OTHER=$other run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 12 "$rc"
    assert_eq stub-made-it yes "$([[ -e "$work/made" ]] && echo yes || echo no)"
    assert_eq mine-preserved yes "$(brain_exists "$mine")"
    assert_eq other-preserved yes "$(brain_exists "$other")"
    assert_eq old yes "$(brain_exists "$old")"
}

run_never_removes_a_path_an_answer_names() {
    local repo work log out err mine other old
    brain_setup
    mkdir -p "$HOME/.gemini/victim"
    AGY_STUB_MODE=ok AGY_STUB_BRAIN=$mine AGY_STUB_CONV_ID=../../victim run_split "$repo" qc "$work/criteria.md"
    assert_eq victim yes "$([[ -d "$HOME/.gemini/victim" ]] && echo yes || echo no)"
    assert_eq old yes "$(brain_exists "$old")"
    assert_eq mine no "$(brain_exists "$mine")"
}

run_without_a_brain_directory_is_unchanged() {
    local repo work log out err mine other old before
    brain_setup
    rm -rf "$HOME/.gemini"
    AGY_STUB_MODE=ok run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq keys "findings,summary" "$(jq -r 'keys|join(",")' <<< "$out")"
    assert_eq nothing-made no "$([[ -e "$HOME/.gemini" ]] && echo yes || echo no)"
    before=$out
    rc=0
    out=$(cd "$repo" && env -u HOME AGY_STUB_MODE=ok bash "$script" run qc "$work/criteria.md" 2> "$work/err") || rc=$?
    assert_eq exit-no-home 0 "$rc"
    assert_eq same "$before" "$out"
}

run_removes_nothing_when_the_before_listing_fails() {
    local repo work log out err mine other old real shim
    brain_setup
    # A sort that fails the first time it runs (the before-listing), after reading its input, then behaves.
    # The answer names no directory of this run, so a listing that looked empty would remove every one.
    real=$(command -v sort)
    shim="$work/shim"
    mkdir "$shim"
    # shellcheck disable=SC2016
    printf '#!/usr/bin/env bash\n[[ ! -e "$SORT_MARK" ]] || exec %s "$@"\n: > "$SORT_MARK"\ncat > /dev/null\nexit 1\n' "$real" > "$shim/sort"
    chmod +x "$shim/sort"
    PATH="$shim:$PATH" SORT_MARK="$work/sort-mark" AGY_STUB_BRAIN_MARK="$work/made" AGY_STUB_MODE=ok AGY_STUB_BRAIN=$mine AGY_STUB_CONV_ID=stub run_split "$repo" qc "$work/criteria.md"
    assert_eq listing-failed yes "$([[ -e "$work/sort-mark" ]] && echo yes || echo no)"
    assert_eq stub-made-it yes "$([[ -e "$work/made" ]] && echo yes || echo no)"
    assert_eq old yes "$(brain_exists "$old")"
    assert_eq mine yes "$(brain_exists "$mine")"
}

run_removes_its_brain_directory_after_a_sigterm() {
    local repo work log out err mine other old pid
    brain_setup
    (cd "$repo" && AGY_STUB_MODE=sleep AGY_STUB_BRAIN=$mine exec bash "$script" run qc "$work/criteria.md" > /dev/null 2>&1) &
    pid=$!
    for _ in $(seq 100); do
        [[ -d "$(brain_dir)/$mine" ]] && break
        sleep 0.1
    done
    assert_eq started yes "$(brain_exists "$mine")"
    kill -TERM "$pid"
    wait "$pid" 2> /dev/null || true
    sleep 0.3
    assert_eq mine no "$(brain_exists "$mine")"
    assert_eq old yes "$(brain_exists "$old")"
}

run_removes_nothing_when_a_signal_arrives_before_the_listing_is_complete() {
    local repo work log out err mine other old pid real shim
    command -v setsid > /dev/null 2>&1 || return 0
    brain_setup
    # A sort that, the first time it runs in the helper, sends TERM to its whole process group (the helper's,
    # started under setsid) and dies with it before it writes a line: a Ctrl-C mid-listing. The helper
    # then runs its exit trap with an empty listing file.
    real=$(command -v sort)
    shim="$work/shim"
    mkdir "$shim"
    # shellcheck disable=SC2016
    printf '#!/usr/bin/env bash\npg=$(ps -o pgid= -p $$ | tr -d " ")\n[[ "$pg" != "$TEST_PGID" && ! -e "$SORT_MARK" ]] || exec %s "$@"\n: > "$SORT_MARK"\nkill -TERM -- "-$pg"\nsleep 5\n' "$real" > "$shim/sort"
    chmod +x "$shim/sort"
    (cd "$repo" && PATH="$shim:$PATH" SORT_MARK="$work/sort-mark" TEST_PGID=$(ps -o pgid= -p $$ | tr -d " ") AGY_STUB_MODE=ok exec setsid bash "$script" run qc "$work/criteria.md" > /dev/null 2>&1) &
    pid=$!
    wait "$pid" 2> /dev/null || true
    assert_eq listing-interrupted yes "$([[ -e "$work/sort-mark" ]] && echo yes || echo no)"
    assert_eq old yes "$(brain_exists "$old")"
}

# commit_file <repo> <name>: a committed file, so repoContext has a HEAD to export.
commit_file() {
    echo "tracked" > "$1/$2"
    git -C "$1" add "$2"
    git -C "$1" commit -q -m c
}

map_point_returns_the_map() {
    local repo work log out err
    agy_repo
    commit_file "$repo" README.md
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json run_split "$repo" map "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq map-type string "$(jq -r '.map | type' <<< "$out")"
    assert_eq keys "map,summary" "$(jq -r 'keys | join(",")' <<< "$out")"
}

tests_point_returns_files() {
    local repo work log out err
    agy_repo
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/tests-sample.json run_split "$repo" tests "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq path-type string "$(jq -r '.files[0].path | type' <<< "$out")"
}

map_oversize_is_unusable_output() {
    local repo work log out err
    agy_repo
    commit_file "$repo" README.md
    jq -c --arg m "$(head -c 30001 /dev/zero | tr '\0' x)" '.structured_output.map = $m' "$fixtures/map-sample.json" > "$work/big.json"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$work/big.json run_split "$repo" map "$work/criteria.md"
    assert_eq exit 14 "$rc"
    jq -c '.structured_output.map = ""' "$fixtures/map-sample.json" > "$work/empty.json"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$work/empty.json run_split "$repo" map "$work/criteria.md"
    assert_eq empty-exit 14 "$rc"
    jq -c '.structured_output.map = 5' "$fixtures/map-sample.json" > "$work/num.json"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$work/num.json run_split "$repo" map "$work/criteria.md"
    assert_eq map-number-exit 14 "$rc"
    jq -c 'del(.structured_output.map)' "$fixtures/map-sample.json" > "$work/nomap.json"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$work/nomap.json run_split "$repo" map "$work/criteria.md"
    assert_eq map-missing-exit 14 "$rc"
    jq -c '.structured_output.summary = 5' "$fixtures/map-sample.json" > "$work/numsum.json"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$work/numsum.json run_split "$repo" map "$work/criteria.md"
    assert_eq summary-number-exit 14 "$rc"
}

tests_oversize_is_unusable_output() {
    local repo work log out err
    agy_repo
    jq -c '.structured_output.files = [range(21) | {path: "t\(.).sh", content: "x"}]' "$fixtures/tests-sample.json" > "$work/many.json"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$work/many.json run_split "$repo" tests "$work/criteria.md"
    assert_eq many-exit 14 "$rc"
    jq -c --arg c "$(head -c 100001 /dev/zero | tr '\0' x)" '.structured_output.files[0].content = $c' "$fixtures/tests-sample.json" > "$work/big.json"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$work/big.json run_split "$repo" tests "$work/criteria.md"
    assert_eq big-exit 14 "$rc"
    jq -c '.structured_output.files = []' "$fixtures/tests-sample.json" > "$work/none.json"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$work/none.json run_split "$repo" tests "$work/criteria.md"
    assert_eq none-exit 14 "$rc"
    jq -c '.structured_output.files[0].content = ""' "$fixtures/tests-sample.json" > "$work/empty.json"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$work/empty.json run_split "$repo" tests "$work/criteria.md"
    assert_eq empty-content-exit 14 "$rc"
}

map_manifest_always_lists_a_repository_copy() {
    local repo work log out err
    agy_repo '"repoContext":false'
    commit_file "$repo" README.md
    rc=0
    out=$(cd "$repo" && bash "$script" manifest map "$work/criteria.md" 2> /dev/null) || rc=$?
    assert_eq exit 0 "$rc"
    [[ "$out" == *"repository copy:"* ]] || assert_eq manifest "a repository copy line" "$out"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" map "$work/criteria.md"
    assert_eq run-exit 0 "$rc"
    assert_eq repo-sent yes "$(grep -q '^\./repo/README.md$' "$log" && echo yes || echo no)"
}

tests_never_sends_a_repository_copy() {
    local repo work log out err
    agy_repo '"repoContext":true'
    commit_file "$repo" README.md
    rc=0
    out=$(cd "$repo" && bash "$script" manifest tests "$work/criteria.md" 2> /dev/null) || rc=$?
    assert_eq exit 0 "$rc"
    [[ "$out" != *"repository copy"* ]] || assert_eq manifest "no repository copy line" "$out"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/tests-sample.json AGY_STUB_LOG=$log run_split "$repo" tests "$work/criteria.md"
    assert_eq run-exit 0 "$rc"
    assert_eq no-repo 0 "$(grep -c 'repo/' "$log" || true)"
}

tests_refuses_an_input_inside_the_repository() {
    local repo work log out err
    agy_repo
    echo "criteria" > "$repo/criteria-in-repo.md"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/tests-sample.json AGY_STUB_LOG=$log run_split "$repo" tests "$work/criteria.md" "$repo/criteria-in-repo.md"
    assert_eq exit 15 "$rc"
    [[ "$err" == "codeo: agy not run: refused input — $repo/criteria-in-repo.md: a spec-test input must be a copy outside the repository" ]] || assert_eq message "a spec-test input must be a copy outside the repository" "$err"
    assert_eq log "" "$(cat "$log")"
    ln -s "$repo/criteria-in-repo.md" "$work/link.md"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/tests-sample.json AGY_STUB_LOG=$log run_split "$repo" tests "$work/link.md"
    assert_eq link-exit 15 "$rc"
    assert_eq link-log "" "$(cat "$log")"
}

tests_refuses_when_the_repository_cannot_be_determined() {
    local repo work log out err
    agy_repo
    GIT_DIR=$work/no-such-git-dir AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/tests-sample.json AGY_STUB_LOG=$log run_split "$repo" tests "$work/criteria.md"
    assert_eq exit 15 "$rc"
    [[ "$err" == "codeo: agy not run: refused input — $work/criteria.md: "* ]] || assert_eq message "refused input" "$err"
    assert_eq log "" "$(cat "$log")"
}

tests_refuses_an_input_inside_another_repository() {
    local repo work log out err other
    agy_repo
    other=$(mktemp -d -p "$scratch")
    git -C "$other" -c init.defaultBranch=main init -q
    echo "criteria" > "$other/c.md"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/tests-sample.json AGY_STUB_LOG=$log run_split "$repo" tests "$work/criteria.md" "$other/c.md"
    assert_eq exit 15 "$rc"
    [[ "$err" == "codeo: agy not run: refused input — $other/c.md: "* ]] || assert_eq message "refused input" "$err"
    assert_eq log "" "$(cat "$log")"
}

tests_refuses_an_input_git_cannot_place() {
    local repo work log out err other
    agy_repo
    other=$(mktemp -d -p "$scratch")
    git -C "$other" -c init.defaultBranch=main init -q
    mkdir "$other/.git/copies"
    echo "criteria" > "$other/.git/copies/c.md"
    # git says "this operation must be run in a work tree", not "not a git repository": unknown, so refused.
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/tests-sample.json AGY_STUB_LOG=$log run_split "$repo" tests "$work/criteria.md" "$other/.git/copies/c.md"
    assert_eq exit 15 "$rc"
    [[ "$err" == "codeo: agy not run: refused input — $other/.git/copies/c.md: a spec-test input cannot be checked: "* ]] || assert_eq message "cannot be checked" "$err"
    assert_eq log "" "$(cat "$log")"
}

map_names_a_subdirectory_and_a_file_entry() {
    local repo work log out err
    agy_repo
    commit_file "$repo" README.md
    mkdir "$repo/sub"
    jq --arg e "$repo/sub" '.review.agy.mapRepos = [$e]' "$repo/.codeo/config.json" > "$work/c.json"
    cp "$work/c.json" "$repo/.codeo/config.json"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" map "$work/criteria.md"
    assert_eq sub-exit 1 "$rc"
    assert_eq sub-message "codeo: review.agy.mapRepos: $repo/sub is inside this repository" "$err"
    jq --arg e "$repo/README.md" '.review.agy.mapRepos = [$e]' "$repo/.codeo/config.json" > "$work/c.json"
    cp "$work/c.json" "$repo/.codeo/config.json"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" map "$work/criteria.md"
    assert_eq file-exit 1 "$rc"
    assert_eq file-message "codeo: cannot export $repo/README.md for the map: is not a directory" "$err"
}

tests_accepts_an_input_given_as_a_relative_path_outside_the_repository() {
    local repo work log out err rel
    agy_repo
    rel=$(realpath --relative-to="$repo" "$work/criteria.md" 2> /dev/null || python3 -c 'import os,sys;print(os.path.relpath(sys.argv[1],sys.argv[2]))' "$work/criteria.md" "$repo")
    [[ "$rel" == ../* ]] || assert_eq relative "a path with .." "$rel"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/tests-sample.json AGY_STUB_LOG=$log run_split "$repo" tests "$rel"
    assert_eq exit 0 "$rc"
}

new_points_name_the_six_failures() {
    local repo work log out err point row mode code cause
    agy_repo
    commit_file "$repo" README.md
    for point in map tests; do
        for row in "not-signed-in 11 not signed in" "timeout 12 timed out" "error 13 agy error" "garbage 14 unusable output"; do
            read -r mode code cause <<< "$row"
            AGY_STUB_MODE=$mode run_split "$repo" "$point" "$work/criteria.md"
            assert_eq "$point $mode exit" "$code" "$rc"
            [[ "$err" == "codeo: agy not run: $cause — "* ]] || assert_eq "$point $mode line" "codeo: agy not run: $cause — ..." "$err"
        done
        run_split "$(new_repo '{"agy":{"command":"no-such-agy"}}')" "$point" "$work/criteria.md"
        assert_eq "$point missing exit" 10 "$rc"
        [[ "$err" == "codeo: agy not run: not installed — "* ]] || assert_eq "$point missing line" "not installed" "$err"
    done
}

new_points_leave_the_review_points_alone() {
    local repo work log out err point reply
    agy_repo
    for point in qc plan issue triage; do
        for reply in map-sample.json tests-sample.json pages-sample.json; do
            AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/$reply run_split "$repo" "$point" "$work/criteria.md"
            assert_eq "$point $reply" 14 "$rc"
        done
    done
}

# sibling_repo: a committed scratch repository (sets sib); files are plain text.
sibling_repo() {
    sib=$(mktemp -d -p "$scratch")
    git -C "$sib" -c init.defaultBranch=main init -q
    echo "sibling" > "$sib/lib.txt"
    git -C "$sib" add lib.txt
    git -C "$sib" commit -q -m c
}

settings_mapRepos_defaults_to_empty() {
    local repo
    repo=$(new_repo '{"agy":{}}')
    run_settings "$repo"
    assert_eq exit 0 "$rc"
    assert_eq line "mapRepos=[]" "$(grep '^mapRepos=' <<< "$out")"
    repo=$(new_repo '{"agy":{"mapRepos":["../a", "/b"]}}')
    run_settings "$repo"
    assert_eq set-exit 0 "$rc"
    assert_eq set-line 'mapRepos=["../a","/b"]' "$(grep '^mapRepos=' <<< "$out")"
}

settings_rejects_a_mapRepos_that_is_not_a_list_of_strings() {
    local repo bad
    for bad in '{"a":1}' '3' '"../a"' '[""]' '[1]' '["../a",{}]'; do
        repo=$(new_repo "{\"agy\":{\"mapRepos\":$bad}}")
        run_settings "$repo"
        assert_eq "$bad exit" 2 "$rc"
        [[ "$out" == "codeo: review.agy.mapRepos must be a list of non-empty strings" ]] || assert_eq "$bad message" "names review.agy.mapRepos" "$out"
    done
}

map_manifest_lists_each_extra_repository() {
    local repo work log out err sib1 sib2 name1 name2 rel base_bytes with_bytes
    agy_repo
    commit_file "$repo" README.md
    base_bytes=$(cd "$repo" && bash "$script" manifest map "$work/criteria.md" 2> /dev/null | sed -n 's/^review:   total \([0-9]*\) bytes$/\1/p')
    sibling_repo
    sib1=$sib
    sibling_repo
    sib2=$sib
    name1=$(basename "$sib1")
    name2=$(basename "$sib2")
    # Resolved against the repository root, not the directory the call starts in.
    rel=$(realpath --relative-to="$repo" "$sib1" 2> /dev/null || python3 -c 'import os,sys;print(os.path.relpath(sys.argv[1],sys.argv[2]))' "$sib1" "$repo")
    jq -n --arg a "$rel" --arg b "$sib2" '{agy: {command: "'"$stub"'", mapRepos: [$a, $b]}}' > "$work/agy.json"
    repo=$(new_repo "$(cat "$work/agy.json")")
    commit_file "$repo" README.md
    mkdir "$repo/sub"
    rc=0
    out=$(cd "$repo/sub" && bash "$script" manifest map "$work/criteria.md" 2> /dev/null) || rc=$?
    assert_eq exit 0 "$rc"
    [[ "$out" == *"review:   repository copy $name1: 1 files, 8 bytes"* ]] || assert_eq line1 "repository copy $name1: 1 files, 8 bytes" "$out"
    [[ "$out" == *"review:   repository copy $name2: 1 files, 8 bytes"* ]] || assert_eq line2 "repository copy $name2: 1 files, 8 bytes" "$out"
    with_bytes=$(sed -n 's/^review:   total \([0-9]*\) bytes$/\1/p' <<< "$out")
    assert_eq total-grew 16 "$((with_bytes - base_bytes))"
    assert_eq order "yes" "$([[ "$out" == *"repository copy $name2"*"total"* ]] && echo yes || echo no)"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" map "$work/criteria.md"
    assert_eq run-exit 0 "$rc"
    assert_eq sent1 yes "$(grep -q "^\./repos/$name1/lib.txt\$" "$log" && echo yes || echo no)"
    assert_eq sent2 yes "$(grep -q "^\./repos/$name2/lib.txt\$" "$log" && echo yes || echo no)"
}

map_extra_repository_has_no_dossiers_or_symlinks() {
    local repo work log out err name
    sibling_repo
    name=$(basename "$sib")
    printf '# Plan\n' > "$sib/other.md"
    mkdir "$sib/.codeo"
    echo '{}' > "$sib/.codeo/config.json"
    ln -s lib.txt "$sib/link.txt"
    git -C "$sib" add -f .codeo other.md link.txt
    git -C "$sib" commit -q -m more
    agy_repo "\"mapRepos\":[\"$sib\"]"
    commit_file "$repo" README.md
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" map "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq kept yes "$(grep -q "^\./repos/$name/lib.txt\$" "$log" && echo yes || echo no)"
    assert_eq no-codeo 0 "$(grep -c "^\./repos/$name/\.codeo" "$log" || true)"
    assert_eq no-link 0 "$(grep -c "^\./repos/$name/link.txt\$" "$log" || true)"
}

map_refuses_a_repository_that_is_not_one() {
    local repo work log out err plain empty
    plain=$(mktemp -d -p "$scratch")
    # The case means a directory in no work tree; if this machine's temp directory is in one, say so.
    ! git -C "$plain" rev-parse --show-toplevel > /dev/null 2>&1 || assert_eq precondition "a plain directory outside every work tree" "$plain"
    agy_repo "\"mapRepos\":[\"$plain\"]"
    commit_file "$repo" README.md
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" map "$work/criteria.md"
    assert_eq exit 1 "$rc"
    [[ "$err" == "codeo: cannot export $plain for the map: "* ]] || assert_eq message "cannot export $plain for the map" "$err"
    assert_eq log "" "$(cat "$log")"
    empty=$(mktemp -d -p "$scratch")
    git -C "$empty" -c init.defaultBranch=main init -q
    agy_repo "\"mapRepos\":[\"$empty\"]"
    commit_file "$repo" README.md
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" map "$work/criteria.md"
    assert_eq empty-exit 1 "$rc"
    [[ "$err" == "codeo: cannot export $empty for the map: "* ]] || assert_eq empty-message "cannot export $empty for the map" "$err"
}

map_refuses_two_entries_with_one_name() {
    local repo work log out err one two
    one=$(mktemp -d -p "$scratch")
    two=$(mktemp -d -p "$scratch")
    mkdir "$one/same" "$two/same"
    agy_repo "\"mapRepos\":[\"$one/same\",\"$two/same\"]"
    commit_file "$repo" README.md
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" map "$work/criteria.md"
    assert_eq exit 2 "$rc"
    [[ "$err" == *"review.agy.mapRepos"*"same"* ]] || assert_eq message "names review.agy.mapRepos and same" "$err"
}

qc_never_sends_mapRepos() {
    local repo work log out err point
    sibling_repo
    agy_repo "\"mapRepos\":[\"$sib\"],\"repoContext\":true"
    commit_file "$repo" README.md
    for point in qc plan issue triage wiki tests; do
        out=$(cd "$repo" && bash "$script" manifest "$point" "$work/criteria.md" 2> /dev/null) || true
        [[ "$out" != *"repository copy $(basename "$sib")"* ]] || assert_eq "$point manifest" "no extra repository line" "$out"
    done
    AGY_STUB_MODE=ok AGY_STUB_LOG=$log run_split "$repo" qc "$work/criteria.md"
    assert_eq run-exit 0 "$rc"
    assert_eq no-repos 0 "$(grep -c 'repos/' "$log" || true)"
}

map_refuses_an_entry_that_is_not_a_repository_root() {
    local repo work log out err inner plain
    sibling_repo
    mkdir "$sib/sub" "$sib/untracked"
    echo x > "$sib/sub/f.txt"
    git -C "$sib" add sub/f.txt
    git -C "$sib" commit -q -m sub
    for inner in "$sib/sub" "$sib/untracked"; do
        agy_repo "\"mapRepos\":[\"$inner\"]"
        commit_file "$repo" README.md
        AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" map "$work/criteria.md"
        assert_eq "$inner exit" 1 "$rc"
        assert_eq "$inner message" "codeo: cannot export $inner for the map: not the root of a git repository" "$err"
        assert_eq "$inner log" "" "$(cat "$log")"
    done
}

map_refuses_the_repository_itself_and_a_missing_directory() {
    local repo work log out err entry shown
    for entry in . REPO REPO/; do
        agy_repo
        commit_file "$repo" README.md
        shown=${entry/REPO/$repo}
        jq --arg e "$shown" '.review.agy.mapRepos = [$e]' "$repo/.codeo/config.json" > "$work/c.json"
        cp "$work/c.json" "$repo/.codeo/config.json"
        AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" map "$work/criteria.md"
        assert_eq "$shown exit" 1 "$rc"
        assert_eq "$shown message" "codeo: review.agy.mapRepos: $shown is the repository itself" "$err"
        assert_eq "$shown log" "" "$(cat "$log")"
    done
    # Another work tree of this repository (the main checkout, seen from a scratch worktree) is refused too.
    agy_repo
    commit_file "$repo" README.md
    local wt=$work/wt-of-repo
    git -C "$repo" worktree add -q -b other-wt "$wt"
    jq --arg e "$wt" '.review.agy.mapRepos = [$e]' "$repo/.codeo/config.json" > "$work/c.json"
    cp "$work/c.json" "$repo/.codeo/config.json"
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" map "$work/criteria.md"
    assert_eq worktree-exit 1 "$rc"
    assert_eq worktree-message "codeo: review.agy.mapRepos: $wt is another work tree of this repository" "$err"
    assert_eq worktree-log "" "$(cat "$log")"
    # ... and from the worktree, the main checkout.
    jq --arg e "$repo" '.review.agy.mapRepos = [$e]' "$repo/.codeo/config.json" > "$work/c.json"
    mkdir -p "$wt/.codeo"
    cp "$work/c.json" "$wt/.codeo/config.json"
    git -C "$wt" add -f .codeo/config.json
    git -C "$wt" commit -q -m cfg
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$wt" map "$work/criteria.md"
    assert_eq main-exit 1 "$rc"
    assert_eq main-message "codeo: review.agy.mapRepos: $repo is another work tree of this repository" "$err"
    agy_repo "\"mapRepos\":[\"$scratch/no-such-dir\"]"
    commit_file "$repo" README.md
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" map "$work/criteria.md"
    assert_eq missing-exit 1 "$rc"
    assert_eq missing-message "codeo: cannot export $scratch/no-such-dir for the map: no such directory" "$err"
}

# plans_repo [<plansDir>]: an agy_repo with repoContext on, a committed src/a.md and docs/plans/p.md, and the
# plansDir key (when given) in the committed config; sets repo, work, log.
plans_repo() {
    agy_repo '"repoContext":true'
    if [[ -n ${1:-} ]]; then
        jq --arg p "$1" '.plansDir = $p' "$repo/.codeo/config.json" > "$work/cfg"
        cp "$work/cfg" "$repo/.codeo/config.json"
    fi
    mkdir -p "$repo/src" "$repo/docs/plans" "$repo/plans"
    echo a > "$repo/src/a.md"
    echo p > "$repo/docs/plans/p.md"
    echo q > "$repo/plans/q.md"
    git -C "$repo" add -f src docs plans .codeo
    git -C "$repo" -c user.name=t -c user.email=t@t commit -q -m init
}

run_repo_context_leaves_the_plans_directory_out() {
    plans_repo
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq no-plan 0 "$(grep -c 'docs/plans' "$log")"
    assert_eq has-src 1 "$(grep -c '^\./repo/src/a\.md$' "$log")"
    [[ "$out" == *"review:   repository copy: 2 files, "* ]] || assert_eq manifest "repository copy: 2 files" "$out"
}

run_repo_context_honours_a_configured_plansDir() {
    plans_repo plans
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq no-plans 0 "$(grep -c '^\./repo/plans' "$log")"
    assert_eq keeps-docs-plans 1 "$(grep -c '^\./repo/docs/plans/p\.md$' "$log")"
}

run_repo_context_ignores_an_unsafe_plansDir() {
    local p
    for p in . .. /abs a/../b ./ '*' 'a?b' 'a[b]' x/./y ../x/.. ':(top)x' 'a\b'; do
        plans_repo "$p"
        AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
        assert_eq "exit $p" 0 "$rc"
        assert_eq "default $p" 0 "$(grep -c 'docs/plans' "$log")"
        assert_eq "src $p" 1 "$(grep -c '^\./repo/src/a\.md$' "$log")"
        assert_eq "plans kept $p" 1 "$(grep -c '^\./repo/plans/q\.md$' "$log")"
    done
}

run_repo_context_normalises_a_written_plansDir() {
    local p
    for p in plans/ ./plans plans// .//plans ././plans; do
        plans_repo "$p"
        AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" qc "$work/criteria.md"
        assert_eq "exit $p" 0 "$rc"
        assert_eq "no-plans $p" 0 "$(grep -c '^\./repo/plans' "$log")"
        assert_eq "keeps-docs-plans $p" 1 "$(grep -c '^\./repo/docs/plans/p\.md$' "$log")"
    done
}

run_the_plans_pathspecs_are_literal() {
    assert_eq literal 2 "$(grep -c ':(exclude,literal)\$plans' "$plugin_root/scripts/review.sh")"
}

run_still_sends_a_plan_file_passed_as_input() {
    plans_repo
    echo draft > "$work/draft.md"
    AGY_STUB_MODE=record AGY_STUB_LOG=$log run_run "$repo" plan "$work/draft.md"
    assert_eq exit 0 "$rc"
    [[ "$out" == *"draft.md"* ]] || assert_eq manifest "lists draft.md" "$out"
    assert_eq has-draft 1 "$(grep -c '^\./input/draft\.md$' "$log")"
    assert_eq no-plans 0 "$(grep -c 'docs/plans' "$log")"
}

map_repository_copies_leave_their_own_plansDir_out() {
    local sib_name
    sibling_repo
    mkdir -p "$sib/.codeo" "$sib/docs/plans" "$sib/mine"
    echo '{"plansDir":"mine"}' > "$sib/.codeo/config.json"
    echo p > "$sib/docs/plans/p.md"
    echo m > "$sib/mine/m.md"
    git -C "$sib" add -f .codeo docs mine
    git -C "$sib" commit -q -m cfg
    sib_name=$(basename "$sib")
    agy_repo "\"mapRepos\":[\"$sib\"]"
    commit_file "$repo" README.md
    AGY_STUB_MODE=reply AGY_STUB_REPLY=$fixtures/map-sample.json AGY_STUB_LOG=$log run_split "$repo" map "$work/criteria.md"
    assert_eq exit 0 "$rc"
    assert_eq no-mine 0 "$(grep -c "^\./repos/$sib_name/mine" "$log")"
    assert_eq keeps-docs-plans 1 "$(grep -c "^\./repos/$sib_name/docs/plans/p\.md\$" "$log")"
}

# unusable_case <reply-json> <stderr-text>: runs qc (TMPDIR in $work/tmp, the "; log: ..." ending cut from err) against the stub replaying that reply and stderr (sets out, err, rc).
unusable_case() {
    printf '%s\n' "$1" > "$work/reply.json"
    printf '%s\n' "$2" > "$work/stderr.txt"
    mkdir -p "$work/tmp"
    TMPDIR=$work/tmp AGY_STUB_MODE=reply AGY_STUB_REPLY=$work/reply.json AGY_STUB_STDERR=$work/stderr.txt run_split "$repo" qc "$work/criteria.md"
    # The text after the dash is what these cases judge; the log path that ends the line has its own cases.
    err=${err%; log: *}
}

run_unusable_output_names_the_denied_actions() {
    local repo work log out err prefix generic reply
    prefix="codeo: agy not run: unusable output — "
    generic="agy answered, but not with the expected document"
    agy_repo
    reply='{"status":"SUCCESS","response":"","denied_actions":[{"action":"command","display_name":"Bash"}]}'
    unusable_case "$reply" 'jetski: no output produced — a tool required the "command" permission that headless mode cannot prompt for, so it was auto-denied'
    assert_eq exit 14 "$rc"
    assert_eq stdout "" "$out"
    [[ "$err" != *$'\n'* ]] || assert_eq one-line "one line" "$err"
    [[ "$err" == "${prefix}agy denied: Bash (command); jetski: no output produced"* ]] || assert_eq message "${prefix}agy denied: Bash (command); jetski: no output produced" "$err"
    [[ "$err" != *"$generic"* ]] || assert_eq no-generic absent "$err"
    reply=$(jq -nc '{status:"SUCCESS",response:"",denied_actions:[range(6)|{action:"a\(.)",display_name:"T\(.)"}]}')
    unusable_case "$reply" ""
    assert_eq exit-6 14 "$rc"
    [[ "$err" == "${prefix}agy denied: T0 (a0), T1 (a1), T2 (a2), T3 (a3), T4 (a4), and 1 more" ]] || assert_eq six "five listed and 'and 1 more'" "$err"
}

run_unusable_output_quotes_the_stderr_diagnostic_when_the_response_is_empty() {
    local repo work log out err prefix generic detail
    prefix="codeo: agy not run: unusable output — "
    generic="agy answered, but not with the expected document"
    agy_repo
    unusable_case '{"status":"SUCCESS","response":"x"}' 'jetski: chatter about something'
    assert_eq exit-a 14 "$rc"
    [[ "$err" == *"$generic"* && "$err" != *chatter* ]] || assert_eq a "generic sentence, no stderr text" "$err"
    unusable_case '{"status":"SUCCESS","response":""}' ''
    assert_eq exit-b 14 "$rc"
    [[ "$err" == "$prefix$generic"* ]] || assert_eq b "generic sentence" "$err"
    unusable_case 'this is not json' 'jetski: no output produced'
    assert_eq exit-c 14 "$rc"
    [[ "$err" == "${prefix}jetski: no output produced" ]] || assert_eq c "the stderr text" "$err"
    [[ "$err" != *"jq:"* ]] || assert_eq c-no-jq absent "$err"
    unusable_case '{"status":"SUCCESS","response":""}' "$(printf 'y%.0s' $(seq 1 500))"
    detail=${err#"$prefix"}
    detail=${detail%%; log: *}
    [[ ${#detail} -le 300 && ${#detail} -gt 100 ]] || assert_eq d "at most 300 characters" "${#detail}"
}

run_unusable_output_redacts_every_credential_form() {
    local repo work log out err prefix hex40 line
    prefix="codeo: agy not run: unusable output — "
    hex40=0123456789abcdef0123456789abcdef01234567
    agy_repo
    # row <name> <stderr line> <secret>...: the line shows <redacted> and none of the secrets
    row() {
        local name=$1 line=$2 s
        shift 2
        unusable_case '{"status":"SUCCESS","response":""}' "$line"
        assert_eq "exit $name" 14 "$rc"
        [[ "$err" == *"<redacted>"* ]] || assert_eq "redacted $name" "<redacted> present" "$err"
        for s in "$@"; do
            [[ "$err" != *"$s"* ]] || assert_eq "leak $name" "no $s" "$err"
        done
    }
    row ghp 'gh: bad credentials ghp_abcDEF123456' ghp_abcDEF123456
    row pat 'github_pat_11ABCDEFG0abcdefghij_klmnop' github_pat_11ABCDEFG0abcdefghij_klmnop
    row bearer 'Authorization: Bearer abc123' abc123
    row auth-token "curl: Authorization: token $hex40 rejected" 0123456789abcdef
    row bare40 "gh: $hex40 is not valid" 0123456789abcdef
    row url-pw 'fatal: unable to access https://user:s3cretpw@github.com/x/y.git/' s3cretpw
    row ya29 'error ya29.a0AfH6SMBxyz-_123456789' a0AfH6SMBxyz
    row refresh 'refresh 1//0gAbCdEfGhIjKlMnOpQrStUv-wxyz' 0gAbCdEfGh
    row aiza 'key AIzaSyA1b2C3d4E5f6G7h8I9j0K1l2M3n4O5p6Q' SyA1b2C3d4
    row oauth-url 'visit https://accounts.google.com/o/oauth2/auth?client_id=abc&state=s3cret to sign in' s3cret client_id
    [[ "$err" == "${prefix}visit https://accounts.google.com/o/oauth2/auth?<redacted> to sign in" ]] || assert_eq oauth-kept "host and path kept, query gone" "$err"
    row auth-json 'gh: "Authorization":"Basic dXNlcjpwdw=="' dXNlcjpwdw
    row auth-space-colon 'gh: Authorization : Basic dXNlcjpwdw==' dXNlcjpwdw
    row token-quoted 'gh: token "abcdefghijklmnopqrstuvwxyz0123"' abcdefghij
    row url-slash 'gh: https://user:pa/ss@github.com/x' pa/ss 'user:'
    row api-key 'gh: api_key=sk-ant-api03-AbCdEf12' sk-ant-api03
    row x-api-key 'x-api-key: sk-ant-api03-AbCdEf12' sk-ant-api03
    row api-key-case 'OPENAI_API_KEY=sk-proj-AbCdEf12' sk-proj
    row password 'password=hunter2hunter2' hunter2
    row passwd 'passwd: hunter2hunter2' hunter2
    row cookie 'Cookie: SID=abcdef123456; theme=dark' abcdef123456 theme
    row set-cookie 'Set-Cookie: SID=abcdef123456; Path=/; HttpOnly' abcdef123456 HttpOnly
    row client-secret '{"client_secret":"GOCSPX-AbCdEf12"}' GOCSPX
    row secret-key 'STRIPE_SECRET_KEY=sk_live_AbCdEf12' sk_live
    row secret-access-key 'AWS_SECRET_ACCESS_KEY=wJalr/AbCdEf+12' wJalr
    row json-quoted '{"a":{"password":"hunter2xyz"},"b":1}' hunter2xyz
    [[ "$err" == "${prefix}"'{"a":{"password":"<redacted>"},"b":1}' ]] || assert_eq json-quoted-kept "name, quotes and braces kept" "$err"
    row json-unquoted '{"a":{"password":hunter2xyz},"b":1}' hunter2xyz
    row dq-tail '"password":"ab,cd;ef&gh"' cd\;ef ab,cd
    [[ "$err" == "${prefix}"'"password":"<redacted>"' ]] || assert_eq dq-tail-kept "value to the closing quote" "$err"
    row dq-spaces 'password: "my long pass" next' 'long pass'
    [[ "$err" == "${prefix}"'password: "<redacted>" next' ]] || assert_eq dq-spaces-kept "text after the closing quote kept" "$err"
    row sq-spaces "PASSWORD='a b c' x" 'a b c'
    [[ "$err" == "${prefix}PASSWORD='<redacted>' x" ]] || assert_eq sq-spaces-kept "text after the closing quote kept" "$err"
    row sq-unclosed "password='a b" 'a b'
    [[ "$err" == "${prefix}password='<redacted>" ]] || assert_eq sq-unclosed-kept "redacted to the end of the line" "$err"
    row dq-unclosed 'password: "unclosed value here' unclosed
    [[ "$err" == "${prefix}"'password: "<redacted>' ]] || assert_eq dq-unclosed-kept "redacted to the end of the line" "$err"
    row unquoted-tail 'password=p@ss;word' ';word' 'p@ss'
    [[ "$err" == "${prefix}password=<redacted>" ]] || assert_eq unquoted-tail-kept "whole value redacted" "$err"
    row escaped-secret '{"response":"{\"client_secret\":\"GOCSPX-ZZ\"}"}' GOCSPX
    [[ "$err" == "${prefix}"'{"response":"{\"client_secret\":\"<redacted>\"}"}' ]] || assert_eq escaped-secret-kept "escaped quotes kept" "$err"
    row escaped-two-fields '{"response":"{\"client_secret\":\"GOCSPX-ZZ\",\"other\":\"keep\",\"password\":\"hunter2\",\"x\":1}"}' GOCSPX hunter2
    [[ "$err" == "${prefix}"'{"response":"{\"client_secret\":\"<redacted>\",\"other\":\"keep\",\"password\":\"<redacted>\",\"x\":1}"}' ]] || assert_eq escaped-two-fields-kept "the other field survives" "$err"
    row mixed-dq-sq "\"password\": 'SECRETVAL'" SECRETVAL
    [[ "$err" == "${prefix}\"password\": '<redacted>'" ]] || assert_eq mixed-dq-sq-kept "single-quoted value redacted, name quotes kept" "$err"
    row mixed-sq-dq "'password': \"SECRETVAL\"" SECRETVAL
    [[ "$err" == "${prefix}'password': \"<redacted>\"" ]] || assert_eq mixed-sq-dq-kept "double-quoted value redacted, name quotes kept" "$err"
    row mixed-dict "{'api_key': \"SECRETVAL\"}" SECRETVAL
    [[ "$err" == "${prefix}{'api_key': \"<redacted>\"}" ]] || assert_eq mixed-dict-kept "dict braces kept" "$err"
    row mixed-two "\"password\":'abc1' and secret=\"def2\"" abc1 def2
    [[ "$err" == "${prefix}\"password\":'<redacted>' and secret=\"<redacted>\"" ]] || assert_eq mixed-two-kept "both values redacted, text between kept" "$err"
    row escaped-after-eq '{"cmd":"export PASSWORD=\"abc def\""}' 'abc def'
    [[ "$err" == "${prefix}"'{"cmd":"export PASSWORD=\"<redacted>\""}' ]] || assert_eq escaped-after-eq-kept "escaped quotes and the closing quote kept" "$err"
    row escaped-after-eq-tail 'password=\"abc\" next' abc
    [[ "$err" == "${prefix}"'password=\"<redacted>\" next' ]] || assert_eq escaped-after-eq-tail-kept "text after the escaped closing quote kept" "$err"
    row dq-inner-escape '"password":"a\"bcd" "x":1' bcd
    [[ "$err" == "${prefix}"'"password":"<redacted>" "x":1' ]] || assert_eq dq-inner-escape-kept "value to the real closing quote" "$err"
    row dq-escaped-backslash '"password":"abc\\" "u":"v"' abc
    [[ "$err" == "${prefix}"'"password":"<redacted>" "u":"v"' ]] || assert_eq dq-escaped-backslash-kept "an escaped backslash does not escape the quote" "$err"
    row escaped-unclosed '\"password\":\"unclosed' unclosed
    [[ "$err" == "${prefix}"'\"password\":\"<redacted>' ]] || assert_eq escaped-unclosed-kept "redacted to the end of the line" "$err"
    row escaped-cookie '{\"cookie\":\"SID=abc\",\"a\":1}' SID=abc
    [[ "$err" == "${prefix}"'{\"cookie\":\"<redacted>' ]] || assert_eq escaped-cookie-kept "cookie redacted to the end of the line" "$err"
    row escaped-inner-quote '{\"password\":\"a\\\"b LEAK56\"}' LEAK56
    [[ "$err" == "${prefix}"'{\"password\":\"<redacted>\"}' ]] || assert_eq escaped-inner-quote-kept "value to the real closing escaped quote" "$err"
    row escaped-inner-quote-json '{"response":"{\"password\":\"p\\\"q LEAK57 more\",\"x\":1}"}' LEAK57
    [[ "$err" == "${prefix}"'{"response":"{\"password\":\"<redacted>\",\"x\":1}"}' ]] || assert_eq escaped-inner-quote-json-kept "the other field survives" "$err"
    row escaped-inner-backslash '{\"password\":\"abc\\\\\",\"u\":\"v\"}' abc
    [[ "$err" == "${prefix}"'{\"password\":\"<redacted>\",\"u\":\"v\"}' ]] || assert_eq escaped-inner-backslash-kept "an escaped backslash does not escape the quote" "$err"
    row tab-separator "password:$(printf '\t')\"LEAK40 x\"" LEAK40
    [[ "$err" == "${prefix}password: \"<redacted>\"" ]] || assert_eq tab-separator-kept "the tab is flattened to a space by the log line, quotes kept" "$err"
    row arrow-separator '"password" => "LEAK43"' LEAK43
    [[ "$err" == "${prefix}"'"password" => "<redacted>"' ]] || assert_eq arrow-separator-kept "arrow and quotes kept" "$err"
    row gt-first-value 'password=>>LEAK58' LEAK58
    [[ "$err" == "${prefix}"'password=><redacted>' ]] || assert_eq gt-first-value-kept "one arrow kept" "$err"
    row double-equals "password=='LEAK35'" LEAK35
    [[ "$err" == "${prefix}password=='<redacted>'" ]] || assert_eq double-equals-kept "both equals signs and quotes kept" "$err"
    row colon-equals 'password: =LEAK36' LEAK36
    [[ "$err" == "${prefix}password: =<redacted>" ]] || assert_eq colon-equals-kept "the equals sign kept" "$err"
    row escaped-sq-first 'PASSWORD=\'"'"'abc def\'"'"'' def
    [[ "$err" == "${prefix}"'PASSWORD=\'"'"'<redacted>'"'" ]] || assert_eq escaped-sq-first-kept "escaped opening quote kept, closing quote kept" "$err"
    row url-fragment 'https://x/cb#access_token=AbCdEf&token_type=Bearer' AbCdEf
    [[ "$err" == "${prefix}"'https://x/cb#access_token=<redacted>&token_type=Bearer' ]] || assert_eq url-fragment-kept "fragment value redacted, rest kept" "$err"
    row oauth-url-with-key 'https://accounts.google.com/o/oauth2/auth?key=AAA&login_hint=alice@example.com&client_secret_hint=zz' alice AAA zz
    [[ "$err" == "${prefix}"'https://accounts.google.com/o/oauth2/auth?<redacted>' ]] || assert_eq oauth-url-with-key-kept "host and path kept, query gone" "$err"
    row url-code 'visit https://x.com/cb?code=4/0AfAbCdEf&state=1 now' 4/0AfAbCdEf
    [[ "$err" == "${prefix}visit https://x.com/cb?code=<redacted>&state=1 now" ]] || assert_eq url-code-kept "host, path and state kept" "$err"
    row url-access-token 'GET /cb?state=1&access_token=AbCdEf12&x=2' AbCdEf12
    row url-refresh-token 'GET /cb?refresh_token=AbCdEf12' AbCdEf12
    row url-id-token 'GET /cb?id_token=AbCdEf12#frag' AbCdEf12
    row url-key 'GET /maps?key=AbCdEf12' AbCdEf12
    row api-key-hyphen 'my-api-key: sk-ant-AbCdEf12' sk-ant
    row apikey 'apikey=sk-AbCdEf12xy' sk-AbCdEf12xy
    row secret-key-hyphen 'x-secret-key=AbCdEf12xy' AbCdEf12xy
    row secret-access-key-hyphen 'aws-secret-access-key: AbCdEf12xy' AbCdEf12xy
    row url-code-amp 'GET /cb?state=1&code=4/0AfAbCdEf' 4/0AfAbCdEf
    row two-secrets 'password=aaaa1111 api_key=bbbb2222' aaaa1111 bbbb2222
    for line in 'jetski: no output produced' 'authorization: required for this endpoint' '"code": 404' 'exit code: 1' 'open ENOENT code=ENOENT' 'enter your password' 'a secret garden' 'the bare key: value' 'password=""' "password=''"; do
        unusable_case '{"status":"SUCCESS","response":""}' "$line"
        assert_eq "unchanged $line" "$prefix$line" "$err"
    done
}

run_unusable_output_redacts_before_it_cuts() {
    local repo work log out err line
    agy_repo
    # A refresh token needs 20 or more token characters to match; the cut at 300 would leave 11 of its 25.
    line="$(printf 'x%.0s' $(seq 1 285)) 1//ABCDEFGHIJKLMNOPQRSTUVWXY"
    unusable_case '{"status":"SUCCESS","response":""}' "$line"
    assert_eq exit 14 "$rc"
    [[ "$err" != *"1//"* ]] || assert_eq no-prefix absent "$err"
    [[ "$err" != *ABCDEFGHIJ* ]] || assert_eq no-fragment absent "$err"
}

run_unusable_output_rewrites_only_the_home_directory() {
    local repo work log out err h prefix
    prefix="codeo: agy not run: unusable output — "
    agy_repo
    h="$work/home"
    mkdir -p "$h"
    HOME=$h unusable_case '{"status":"SUCCESS","response":""}' "cannot read $h/.gemini/x and ${h}2/y"
    assert_eq exit 14 "$rc"
    assert_eq home "${prefix}cannot read ~/.gemini/x and ${h}2/y" "$err"
    HOME=/ unusable_case '{"status":"SUCCESS","response":""}' 'see /tmp/x'
    assert_eq root-home "${prefix}see /tmp/x" "$err"
    HOME="" unusable_case '{"status":"SUCCESS","response":""}' 'see /tmp/x'
    assert_eq empty-home "${prefix}see /tmp/x" "$err"
}

run_unusable_output_survives_odd_denied_actions() {
    local repo work log out err prefix r
    prefix="codeo: agy not run: unusable output — "
    agy_repo
    for r in '"denied_actions":"oops"' '"denied_actions":[1,null,"x"]' '"denied_actions":[{"action":null,"display_name":null}]' '"denied_actions":[{"display_name":"Bash"}]'; do
        unusable_case "{\"status\":\"SUCCESS\",\"response\":\"\",$r}" ""
        assert_eq "exit $r" 14 "$rc"
        [[ "$err" != *$'\n'* && "$err" != *"jq:"* && "$err" == "$prefix"* ]] || assert_eq "line $r" "one clean line" "$err"
    done
    [[ "$err" == *"agy denied: Bash"* ]] || assert_eq bash "Bash named" "$err"
    unusable_case '{"status":"SUCCESS","response":"","denied_actions":[{"action":null,"display_name":null}]}' ""
    [[ "$err" == *"agy denied: ?"* ]] || assert_eq question "? shown" "$err"
}

# unusable_logs <tmpdir>: the diagnostic log files in <tmpdir>, one path per line.
unusable_logs() {
    find "$1" -name 'codeo-agy-unusable.*' | sort
}

run_unusable_output_keeps_a_redacted_log() {
    local repo work log out err h logs mode body
    agy_repo
    h="$work/home"
    mkdir -p "$h" "$work/tmp"
    printf '%s\n' '{"status":"SUCCESS","response":"","note":"token ya29.a0AfH6SMBxyz-_123456789 in '"$h"'/.gemini/x","denied_actions":[{"action":"command","display_name":"Bash"}]}' > "$work/reply.json"
    printf '%s\n' "gh: bad credentials ghp_abcDEF123456" "Authorization: Bearer abc123secret" "cannot read $h/.gemini/y" > "$work/stderr.txt"
    HOME=$h TMPDIR=$work/tmp AGY_STUB_MODE=reply AGY_STUB_REPLY=$work/reply.json AGY_STUB_STDERR=$work/stderr.txt run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 14 "$rc"
    logs=$(unusable_logs "$work/tmp")
    assert_eq one-log 1 "$(grep -c . <<< "$logs")"
    [[ "$err" == *"; log: $logs" ]] || assert_eq line-ends-with-path "...; log: $logs" "$err"
    # shellcheck disable=SC2012 # the mode string of one known file; find -perm has no portable equivalent of ls -l's text
    mode=$(ls -l "$logs" 2> /dev/null | cut -c1-10 || true)
    assert_eq mode "-rw-------" "$mode"
    body=$(cat "$logs" 2> /dev/null || true)
    # shellcheck disable=SC2088 # '~/' is the literal text the log must hold, not a path to expand
    for s in '== stdout ==' '== stderr ==' 'agy exit 0' 'point qc' 'denied_actions' '<redacted>' '~/'; do
        [[ "$body" == *"$s"* ]] || assert_eq "log has $s" present "$body"
    done
    for s in ghp_abcDEF123456 abc123secret a0AfH6SMBxyz "$h"; do
        [[ "$body" != *"$s"* ]] || assert_eq "log leaks $s" absent "$body"
    done
    assert_eq only-the-log 1 "$(find "$work/tmp" -mindepth 1 | grep -c .)"
}

run_unusable_output_bounds_the_log() {
    local repo work log out err logs prefix pad size
    agy_repo
    mkdir -p "$work/tmp"
    prefix='{"status":"SUCCESS","response":"","pad":"'
    pad=$(head -c $((65525 - ${#prefix})) /dev/zero | tr '\0' x)
    # A refresh token begins 10 bytes before byte 65536: cut first, 7 token characters would be left unmatched.
    printf '%s%s 1//ABCDEFGHIJKLMNOPQRSTUVWXY%s"}\n' "$prefix" "$pad" "$(head -c 35000 /dev/zero | tr '\0' y)" > "$work/reply.json"
    head -c 100000 /dev/zero | tr '\0' z > "$work/stderr.txt"
    TMPDIR=$work/tmp AGY_STUB_MODE=reply AGY_STUB_REPLY=$work/reply.json AGY_STUB_STDERR=$work/stderr.txt run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 14 "$rc"
    logs=$(unusable_logs "$work/tmp")
    assert_eq one-log 1 "$(grep -c . <<< "$logs")"
    size=$(wc -c < "$logs" | tr -d ' ')
    [[ $size -le 140000 ]] || assert_eq bounded "at most 140000 bytes" "$size"
    assert_eq cut-twice 2 "$(grep -c '^\[cut: ' "$logs")"
    [[ "$(cat "$logs")" != *"1//"* ]] || assert_eq no-straddling-secret absent present
    [[ "$(cat "$logs")" != *ABCDEFG* ]] || assert_eq no-fragment absent present
}

run_unusable_output_keeps_the_log_when_sigpipe_is_ignored() {
    local repo work log out err logs
    agy_repo
    mkdir -p "$work/tmp"
    # GitHub Actions starts steps with SIGPIPE ignored: a writer into a reader that closes early gets EPIPE, not a signal.
    head -c 400000 /dev/zero | tr '\0' x > "$work/stderr.txt"
    printf '{"status":"SUCCESS","response":"","pad":"%s"}\n' "$(head -c 400000 /dev/zero | tr '\0' y)" > "$work/reply.json"
    (
        trap '' PIPE
        TMPDIR=$work/tmp AGY_STUB_MODE=reply AGY_STUB_REPLY=$work/reply.json AGY_STUB_STDERR=$work/stderr.txt run_split "$repo" qc "$work/criteria.md"
        printf '%s\n' "$rc" > "$work/rc.out"
        printf '%s' "$err" > "$work/err.out"
    )
    rc=$(cat "$work/rc.out")
    err=$(cat "$work/err.out")
    assert_eq exit 14 "$rc"
    logs=$(unusable_logs "$work/tmp")
    assert_eq one-log 1 "$(grep -c . <<< "$logs")"
    [[ "$err" == *"; log: $logs" ]] || assert_eq line-ends-with-path "...; log: $logs" "$err"
    [[ "$err" != *"not kept"* ]] || assert_eq kept "no 'not kept'" "$err"
    assert_eq cut-twice 2 "$(grep -c '^\[cut: ' "$logs")"
}

run_unusable_output_without_a_writable_log_still_exits_14() {
    local repo work log out err real
    agy_repo
    mkdir -p "$work/tmp" "$work/bin"
    # A TMPDIR made read-only mid-run would also stop the run removing its own scratch directory, so the failure is
    # simulated at the one call that makes the log: a mktemp that refuses that template and runs the real one otherwise.
    real=$(command -v mktemp)
    # shellcheck disable=SC2016
    printf '%s\n' '#!/usr/bin/env bash' 'case "$*" in *codeo-agy-unusable*) echo "mktemp: cannot create file: Permission denied" >&2; exit 1 ;; esac' "exec $real \"\$@\"" > "$work/bin/mktemp"
    chmod +x "$work/bin/mktemp"
    PATH=$work/bin:$PATH TMPDIR=$work/tmp AGY_STUB_MODE=garbage run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 14 "$rc"
    [[ "$err" == *"; log: not kept (mktemp: cannot create file: Permission denied)" ]] || assert_eq not-kept "...; log: not kept (...)" "$err"
    [[ "$err" != *$'\n'* ]] || assert_eq one-line "one line" "$err"
    assert_eq no-log "" "$(unusable_logs "$work/tmp")"
}

run_unusable_output_without_a_complete_log_is_not_kept() {
    local repo work log out err real
    agy_repo
    mkdir -p "$work/tmp" "$work/bin"
    # A wc that fails only when it counts a log stream (wc -c reading a pipe); the real one otherwise.
    real=$(command -v wc)
    printf '%s\n' '#!/usr/bin/env bash' 'case "$*" in "-c") [[ -p /dev/stdin ]] && { echo "wc: write error: No space left on device" >&2; exit 1; } ;; esac' "exec $real \"\$@\"" > "$work/bin/wc"
    chmod +x "$work/bin/wc"
    PATH=$work/bin:$PATH TMPDIR=$work/tmp AGY_STUB_MODE=garbage run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 14 "$rc"
    [[ "$err" == *"; log: not kept (wc: write error: No space left on device)" ]] || assert_eq not-kept "...; log: not kept (wc: ...)" "$err"
    [[ "$err" != *$'\n'* ]] || assert_eq one-line "one line" "$err"
    assert_eq no-half-log "" "$(unusable_logs "$work/tmp")"
}

run_other_endings_leave_no_log() {
    local repo work log out err mode
    agy_repo
    mkdir -p "$work/tmp"
    for mode in ok:0 not-signed-in:11 timeout:12 error:13 status-error:13; do
        TMPDIR=$work/tmp AGY_STUB_MODE=${mode%:*} run_split "$repo" qc "$work/criteria.md"
        assert_eq "exit ${mode%:*}" "${mode#*:}" "$rc"
        assert_eq "left by ${mode%:*}" "" "$(find "$work/tmp" -mindepth 1)"
    done
    TMPDIR=$work/tmp run_split "$(new_repo '{"agy":{"command":"no-such-agy"}}')" qc "$work/criteria.md"
    assert_eq exit-10 10 "$rc"
    assert_eq left-by-missing "" "$(find "$work/tmp" -mindepth 1)"
    printf 'x\n# Issue #1 — qc\n' > "$work/hdr.txt"
    TMPDIR=$work/tmp run_split "$repo" qc "$work/hdr.txt"
    assert_eq exit-15 15 "$rc"
    assert_eq left-by-refusal "" "$(find "$work/tmp" -mindepth 1)"
}

# fn_body <file>: the redact_credentials function, from its opening line to the closing brace at column 0.
fn_body() {
    sed -n '/^redact_credentials() {$/,/^}$/p' "$1"
}

status_pure_bash_timeout_without_timeout_binaries_and_no_leaked_sleep() {
    local repo work bare sbin ledger stall
    work=$(mktemp -d -p "$scratch")
    bare=$(path_without "$work/notmo" timeout gtimeout)
    sbin="$work/sleepbin"
    ledger="$work/sleep.ledger"
    sleep_ledger_install "$sbin" "$ledger"
    # Fast probe without timeout/gtimeout returns its real result and leaves no sleep behind.
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\"}}")
    PATH="$sbin:$bare" AGY_STUB_MODE=ok run_status "$repo"
    assert_eq fast-rc 0 "$rc"
    assert_eq fast-signin "sign-in=yes" "$(grep '^sign-in=' <<< "$out")"
    assert_eq fast-no-sleep 0 "$(sleep_ledger_left "$ledger")"
    # Stalling agy usage probe without timeout/gtimeout returns bounded with sign-in=unknown and no leaked sleep.
    stall="$scratch/testbin/stall-agy"
    cat > "$stall" <<'EOF'
#!/usr/bin/env bash
sleep 30
EOF
    chmod +x "$stall"
    repo=$(new_repo '{"agy":{"command":"stall-agy"}}')
    : > "$ledger"
    PATH="$sbin:$bare" CODEO_STATUS_TIMEOUT=1 run_status "$repo"
    assert_eq stall-rc 0 "$rc"
    assert_eq stall-signin "sign-in=unknown" "$(grep '^sign-in=' <<< "$out")"
    assert_eq stall-no-sleep 0 "$(sleep_ledger_left "$ledger")"
}

run_refuses_control_characters_in_input_basenames() {
    local repo work log bad_nl bad_esc
    agy_repo ""
    bad_nl="$work/bad"$'\n'"name.md"
    bad_esc="$work/bad"$'\x1b'"name.md"
    echo ok > "$bad_nl"
    echo ok > "$bad_esc"
    AGY_STUB_LOG=$log run_split "$repo" qc "$bad_nl"
    assert_eq nl-exit 2 "$rc"
    assert_eq nl-err-prefix "codeo: a file name with a control character is not accepted:" "$(grep -o '^codeo: a file name with a control character is not accepted:' <<< "$err" | head -n1)"
    assert_eq nl-agy-uncalled 0 "$([[ -s $log ]] && echo 1 || echo 0)"
    AGY_STUB_LOG=$log run_split "$repo" qc "$bad_esc"
    assert_eq esc-exit 2 "$rc"
    assert_eq esc-err-prefix "codeo: a file name with a control character is not accepted:" "$(grep -o '^codeo: a file name with a control character is not accepted:' <<< "$err" | head -n1)"
    assert_eq esc-agy-uncalled 0 "$([[ -s $log ]] && echo 1 || echo 0)"
}

write_listing_handles_spaces_find_failure_and_kept_write_failure() {
    local repo work log list shimdir real_find real_mktemp
    agy_repo '"repoContext":true'
    list="$work/list"
    mkdir -p "$repo/src"
    echo a > "$repo/src/ lead.md"
    echo b > "$repo/src/trail .md"
    git -C "$repo" add -f .
    git -C "$repo" commit -q -m spaces
    AGY_STUB_MODE=record AGY_STUB_LOG=$log AGY_STUB_LIST=$list run_split "$repo" qc "$work/criteria.md"
    assert_eq spaces-exit 0 "$rc"
    assert_eq spaces-lead 1 "$(grep -cxF 'repo/src/ lead.md' "$list" || true)"
    assert_eq spaces-trail 1 "$(grep -cxF 'repo/src/trail .md' "$list" || true)"

    # Failing find inside write_listing exits 1 with a codeo: line and never calls agy.
    shimdir="$work/findshim"
    mkdir -p "$shimdir"
    real_find=$(command -v find)
    cat > "$shimdir/find" <<EOF
#!/usr/bin/env bash
if [[ "\${1:-}" == "repo" && "\$*" == *" -type f -print0"* ]]; then exit 1; fi
exec "$real_find" "\$@"
EOF
    chmod +x "$shimdir/find"
    : > "$log"
    PATH="$shimdir:$PATH" AGY_STUB_MODE=record AGY_STUB_LOG=$log run_split "$repo" qc "$work/criteria.md"
    assert_eq findfail-exit 1 "$rc"
    assert_eq findfail-err "codeo: cannot list the repository copy" "$(tail -n1 <<< "$err")"
    assert_eq findfail-agy-uncalled 0 "$([[ -s $log ]] && echo 1 || echo 0)"

    # Failed write to $kept exits 1 with a codeo: line and never calls agy.
    shimdir="$work/keptshim"
    mkdir -p "$shimdir"
    real_mktemp=$(command -v mktemp)
    cat > "$shimdir/mktemp" <<EOF
#!/usr/bin/env bash
out=\$("$real_mktemp" "\$@")
rc=\$?
if [[ \$rc -eq 0 && "\$*" == *".kept."* ]]; then chmod 0444 "\$out"; fi
printf '%s\n' "\$out"
exit \$rc
EOF
    chmod +x "$shimdir/mktemp"
    : > "$log"
    PATH="$shimdir:$PATH" AGY_STUB_MODE=record AGY_STUB_LOG=$log run_split "$repo" qc "$work/criteria.md"
    assert_eq keptfail-exit 1 "$rc"
    assert_eq keptfail-err "codeo: cannot list the repository copy" "$(tail -n1 <<< "$err")"
    assert_eq keptfail-agy-uncalled 0 "$([[ -s $log ]] && echo 1 || echo 0)"
}

run_removes_its_conversation_db_and_keeps_preexisting() {
    local repo work fake_home cdir mine old stub_conv out err rc=0
    work=$(mktemp -d -p "$scratch")
    fake_home="$work/home"
    cdir="$fake_home/.gemini/antigravity-cli/conversations"
    mkdir -p "$cdir"
    old=11111111-1111-4111-8111-111111111111
    mine=22222222-2222-4222-8222-222222222222
    printf 'old-db' > "$cdir/$old.db"
    stub_conv="$scratch/testbin/agy-conv"
    cat > "$stub_conv" <<EOF
#!/usr/bin/env bash
mkdir -p "$cdir"
printf 'new-db' > "$cdir/$mine.db"
printf 'wal' > "$cdir/$mine.db-wal"
printf 'shm' > "$cdir/$mine.db-shm"
printf '{"status":"SUCCESS","conversation_id":"%s","structured_output":{"summary":"ok","findings":[]}}\n' "$mine"
EOF
    chmod +x "$stub_conv"
    repo=$(new_repo '{"agy":{"command":"agy-conv"}}')
    printf 'criteria\n' > "$work/criteria.md"
    out=$(cd "$repo" && HOME="$fake_home" bash "$script" run qc "$work/criteria.md" 2>"$work/err") || rc=$?
    err=$(cat "$work/err")
    assert_eq exit 0 "$rc"
    assert_eq mine-removed no "$([[ -e "$cdir/$mine.db" ]] && echo yes || echo no)"
    assert_eq wal-removed no "$([[ -e "$cdir/$mine.db-wal" ]] && echo yes || echo no)"
    assert_eq shm-removed no "$([[ -e "$cdir/$mine.db-shm" ]] && echo yes || echo no)"
    assert_eq old-kept yes "$([[ -f "$cdir/$old.db" ]] && echo yes || echo no)"
}

qc_prompt_and_skills_wire_boundary_and_dual_summary() {
    local prompt
    prompt=$(cat "$plugin_root/lib/review/prompt-qc.txt")
    [[ "$prompt" == *"non-blocking"* && "$prompt" == *"runtime"* ]] || assert_eq prompt "mentions non-blocking runtime verification" "$prompt"
    grep -qF 'review.sh" manifest --boundary b --require-boundary tests' "$plugin_root/skills/implement/SKILL.md" || assert_eq impl-m "boundary b require-boundary manifest" "missing"
    grep -qF 'review.sh" run --boundary b --require-boundary tests' "$plugin_root/skills/implement/SKILL.md" || assert_eq impl-r "boundary b require-boundary run" "missing"
    grep -qF 'review.sh" manifest --boundary a qc' "$plugin_root/skills/qc/SKILL.md" || assert_eq qc-m "boundary a manifest" "missing"
    grep -qF 'review.sh" run --boundary a qc' "$plugin_root/skills/qc/SKILL.md" || assert_eq qc-r "boundary a run" "missing"
    grep -qF '#### Dual-review comparison' "$plugin_root/skills/qc/SKILL.md" || assert_eq qc-dual "Dual-review comparison heading" "missing"
    grep -qF 'review.sh" manifest --boundary a map' "$plugin_root/skills/init/SKILL.md" || assert_eq init-m "boundary a map manifest" "missing"
    grep -qF 'review.sh" run --boundary a map' "$plugin_root/skills/init/SKILL.md" || assert_eq init-r "boundary a map run" "missing"
}

per_point_model_and_effort_override_and_validate() {
    local repo work log out err rc=0
    agy_repo '"model":"gemini-base","effort":"low","points":{"qc":{"model":"gemini-qc","effort":"xhigh"},"triage":{"effort":"medium"}}'
    out=$(cd "$repo" && bash "$script" settings qc 2>"$work/err") || rc=$?
    assert_eq qc-settings-rc 0 "$rc"
    assert_eq qc-model "model=gemini-qc" "$(grep '^model=' <<<"$out")"
    assert_eq qc-effort "effort=xhigh" "$(grep '^effort=' <<<"$out")"
    out=$(cd "$repo" && bash "$script" settings triage 2>"$work/err") || rc=$?
    assert_eq triage-settings-rc 0 "$rc"
    assert_eq triage-model "model=gemini-base" "$(grep '^model=' <<<"$out")"
    assert_eq triage-effort "effort=medium" "$(grep '^effort=' <<<"$out")"
    out=$(cd "$repo" && bash "$script" settings plan 2>"$work/err") || rc=$?
    assert_eq plan-model "model=gemini-base" "$(grep '^model=' <<<"$out")"
    assert_eq plan-effort "effort=low" "$(grep '^effort=' <<<"$out")"

    # Verify per-point flags actually reach agy only for that point.
    AGY_STUB_MODE=ok AGY_STUB_LOG=$log run_split "$repo" qc "$work/criteria.md"
    assert_eq run-qc-rc 0 "$rc"
    assert_eq run-qc-model $'--model\ngemini-qc' "$(grep -x -A1 -e '--model' "$log")"
    assert_eq run-qc-effort $'--effort\nxhigh' "$(grep -x -A1 -e '--effort' "$log")"
    : > "$log"
    AGY_STUB_MODE=ok AGY_STUB_LOG=$log run_split "$repo" plan "$work/criteria.md"
    assert_eq run-plan-rc 0 "$rc"
    assert_eq run-plan-model $'--model\ngemini-base' "$(grep -x -A1 -e '--model' "$log")"
    assert_eq run-plan-effort $'--effort\nlow' "$(grep -x -A1 -e '--effort' "$log")"

    # Unknown point name and invalid effort exit 2.
    rc=0
    (cd "$repo" && bash "$script" settings bogus >"$work/out" 2>"$work/err") || rc=$?
    assert_eq unknown-arg-rc 2 "$rc"
    local bad_repo
    for extra in '"points":{"bogus":{"model":"x"}}' '"points":{"qc":{"effort":"turbo"}}' '"points":{"qc":{"unknown":"x"}}' '"effort":"turbo"'; do
        bad_repo=$(new_repo "{\"agy\":{$extra}}")
        rc=0
        (cd "$bad_repo" && bash "$script" settings >"$work/out" 2>"$work/err") || rc=$?
        assert_eq "bad-$extra" 2 "$rc"
    done

    # Per-point Claude model triggers claude-model=yes in status.
    local claude_repo
    claude_repo=$(new_repo "{\"agy\":{\"command\":\"$stub\",\"model\":\"gemini-base\",\"points\":{\"qc\":{\"model\":\"claude-opus-4\"}}}}")
    out=$(cd "$claude_repo" && AGY_STUB_MODE=ok bash "$script" status 2>/dev/null)
    assert_eq per-point-claude "claude-model=yes" "$(grep '^claude-model=' <<<"$out")"
}

default_engine_helper_and_skill_contracts() {
    local repo work out err rc=0
    work=$(mktemp -d -p "$scratch")
    repo=$(new_repo '{"agy":{"model":"gemini-base"}}')
    # Unset -> unset, exit 0.
    out=$(cd "$repo" && env -u CODEO_REVIEW_DEFAULT bash "$script" default 2>"$work/err") || rc=$?
    assert_eq unset-rc 0 "$rc"
    assert_eq unset-out "unset" "$out"
    # Valid values -> echoed, exit 0.
    local v
    for v in agy both claude; do
        rc=0
        out=$(cd "$repo" && CODEO_REVIEW_DEFAULT=$v bash "$script" default 2>"$work/err") || rc=$?
        assert_eq "val-$v-rc" 0 "$rc"
        assert_eq "val-$v-out" "$v" "$out"
    done
    # Invalid value -> unset on stdout, warning on stderr, exit 2.
    rc=0
    out=$(cd "$repo" && CODEO_REVIEW_DEFAULT=bogus bash "$script" default 2>"$work/err") || rc=$?
    err=$(cat "$work/err")
    assert_eq bad-rc 2 "$rc"
    assert_eq bad-out "unset" "$out"
    [[ "$err" == *"CODEO_REVIEW_DEFAULT must be agy, both or claude"* ]] || assert_eq bad-err "warning naming valid values" "$err"

    # Review skills read review.sh default; init and implement ignore CODEO_REVIEW_DEFAULT.
    local s
    for s in qc plan issue triage; do
        grep -qF 'review.sh" default' "$plugin_root/skills/$s/SKILL.md" || assert_eq "skill-$s" "reads review.sh default" "missing"
    done
    for s in init implement; do
        grep -qF 'CODEO_REVIEW_DEFAULT` is ignored' "$plugin_root/skills/$s/SKILL.md" || assert_eq "ignore-$s" "ignores CODEO_REVIEW_DEFAULT" "missing"
    done
}

review_redaction_keeps_the_codeo_track_rules() {
    local mine
    mine=$(fn_body "$plugin_root/scripts/review.sh")
    [[ -n "$mine" ]] || assert_eq present "redact_credentials in review.sh" "none"
    assert_eq devcontainer "$(fn_body "$plugin_root/.devcontainer/codeo-track.sh")" "$mine"
    assert_eq template "$(fn_body "$plugin_root/templates/containers/.devcontainer/codeo-track.sh")" "$mine"
}

for c in run_repo_context_leaves_the_plans_directory_out run_repo_context_honours_a_configured_plansDir run_repo_context_ignores_an_unsafe_plansDir run_repo_context_normalises_a_written_plansDir run_the_plans_pathspecs_are_literal run_still_sends_a_plan_file_passed_as_input map_repository_copies_leave_their_own_plansDir_out map_refuses_an_entry_that_is_not_a_repository_root map_refuses_the_repository_itself_and_a_missing_directory settings_mapRepos_defaults_to_empty settings_rejects_a_mapRepos_that_is_not_a_list_of_strings map_manifest_lists_each_extra_repository map_extra_repository_has_no_dossiers_or_symlinks map_refuses_a_repository_that_is_not_one map_refuses_two_entries_with_one_name qc_never_sends_mapRepos map_point_returns_the_map tests_point_returns_files map_oversize_is_unusable_output tests_oversize_is_unusable_output map_manifest_always_lists_a_repository_copy tests_never_sends_a_repository_copy tests_refuses_an_input_inside_the_repository tests_refuses_when_the_repository_cannot_be_determined tests_refuses_an_input_inside_another_repository tests_refuses_an_input_git_cannot_place map_names_a_subdirectory_and_a_file_entry tests_accepts_an_input_given_as_a_relative_path_outside_the_repository new_points_name_the_six_failures new_points_leave_the_review_points_alone run_removes_its_brain_directory_after_success run_removes_its_brain_directory_after_failure run_removes_its_brain_directory_after_a_helper_timeout run_removes_its_brain_directory_after_a_print_timeout run_removes_its_brain_directory_after_a_sigterm run_removes_nothing_when_a_signal_arrives_before_the_listing_is_complete run_removes_nothing_when_the_before_listing_fails run_keeps_another_sessions_directory_when_the_answer_names_its_own run_removes_every_new_directory_when_there_is_no_answer run_never_removes_a_path_an_answer_names run_without_a_brain_directory_is_unchanged run_passes_agy_the_plan_mode run_disables_slash_commands_at_every_point every_review_prompt_forbids_shell_commands run_names_the_input_files_in_the_prompt run_sends_no_path_when_an_input_is_refused run_repo_context_lists_the_copy_in_repo_files map_lists_the_repository_and_each_extra_one run_without_a_copy_writes_no_list run_lists_a_large_repository_outside_the_prompt run_listing_leaves_no_temp_file_in_tmpdir manifest_and_run_name_the_mode settings_defaults settings_reads_the_keys settings_rejects_a_zero_timeout settings_rejects_a_string_repoContext settings_and_run_resolve_a_relative_command run_repo_export_failure_is_a_codeo_line_and_exit_1 settings_rejects_a_false_or_empty_timeout run_repo_context_counts_without_gnu_find_or_unpadded_wc run_refuses_a_tmpdir_inside_the_repository settings_report_an_unreadable_config_not_a_bad_repoContext run_and_manifest_refuse_when_find_fails_or_leaves_a_link run_refuses_a_link_inside_a_codeo_directory_as_passed usage_error_exits_2 status_reports_not_installed status_installed_with_the_stub status_flags_a_claude_model status_never_exits_non_zero status_without_a_timeout_binary_reads_the_probe status_uses_gtimeout_when_timeout_is_absent status_prefers_timeout_and_keeps_unknown_on_124 run_uses_gtimeout_when_timeout_is_absent run_strips_host_credentials_from_agys_environment status_strips_host_credentials_from_agys_environment path_without_hides_a_stub_named_agy no_agy_on_the_test_path run_refuses_dossier_files run_announces_files_and_bytes_before_calling_agy run_agy_cwd_is_outside_the_repo_and_holds_only_input run_scratch_removed_after_success_failure_and_sigterm run_repo_context_exports_the_committed_tree_only run_repo_context_exports_head_content run_repo_context_drops_symlinks_nested_codeo_and_dossiers run_refuses_header_variants_and_symlinked_names run_does_not_refuse_a_lookalike_directory run_refuses_a_cr_only_header run_repo_context_fails_closed_when_a_header_file_cannot_be_removed run_cleanup_is_bounded_when_agy_ignores_term run_refuses_a_large_file_with_a_header_on_line_one run_repo_context_strips_a_large_header_file run_refuses_when_the_header_check_cannot_run run_repo_context_off_sends_no_repo run_refuses_duplicate_basenames run_success_prints_findings run_not_installed run_not_signed_in run_timed_out_by_agy run_timed_out_by_the_helper run_agy_error run_unusable_output run_failure_messages_are_distinct run_passes_the_configured_flags run_status_error_is_a_failure run_error_detail_has_no_control_characters run_timed_out_when_agy_ignores_term run_rejects_a_bad_timeout_grace run_kills_a_descendant_agy_left_behind run_print_timeout_is_a_timeout_however_it_is_printed manifest_never_calls_agy_and_prints_what_run_prints manifest_refuses_dossier_files_like_run run_works_without_timeout_and_never_calls_it_not_installed run_and_manifest_refuse_a_bad_setting_with_exit_2 run_unusable_output_names_the_denied_actions run_unusable_output_quotes_the_stderr_diagnostic_when_the_response_is_empty run_unusable_output_redacts_every_credential_form run_unusable_output_redacts_before_it_cuts run_unusable_output_rewrites_only_the_home_directory run_unusable_output_survives_odd_denied_actions run_unusable_output_keeps_a_redacted_log run_unusable_output_bounds_the_log run_unusable_output_keeps_the_log_when_sigpipe_is_ignored run_unusable_output_without_a_writable_log_still_exits_14 run_unusable_output_without_a_complete_log_is_not_kept run_other_endings_leave_no_log status_pure_bash_timeout_without_timeout_binaries_and_no_leaked_sleep run_refuses_control_characters_in_input_basenames write_listing_handles_spaces_find_failure_and_kept_write_failure run_removes_its_conversation_db_and_keeps_preexisting qc_prompt_and_skills_wire_boundary_and_dual_summary per_point_model_and_effort_override_and_validate default_engine_helper_and_skill_contracts review_redaction_keeps_the_codeo_track_rules; do
    case_desc=$c
    "$c"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
