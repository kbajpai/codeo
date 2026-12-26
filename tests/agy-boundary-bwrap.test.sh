#!/usr/bin/env bash
# Exercises lib/agy-boundary.sh, scripts/agy-boundary.sh, and scripts/review.sh with REAL
# unprivileged bwrap (Bubblewrap) on Linux and zero sudo. Auto-skips cleanly on non-Linux hosts
# (e.g. macOS) or environments where unprivileged bwrap cannot create namespaces.
#
#   bash tests/agy-boundary-bwrap.test.sh
# boundary_* variables are set by lib/agy-boundary.sh.
# shellcheck disable=SC2154
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

preflight() {
    [[ $(uname -s) == Linux ]] || { echo "skip: not Linux"; return 1; }
    command -v bwrap >/dev/null 2>&1 || { echo "skip: bwrap is not installed"; return 1; }
    local -a args=(
        --unshare-pid --unshare-ipc --unshare-uts --die-with-parent --new-session
        --tmpfs / --dev /dev --proc /proc --tmpfs /tmp --tmpfs /run
        --ro-bind /usr /usr --ro-bind /etc /etc
    )
    local p
    for p in /bin /lib /lib64 /lib32 /sbin; do
        if [[ -L $p ]]; then
            args+=(--symlink "$(readlink "$p")" "$p")
        elif [[ -d $p ]]; then
            args+=(--ro-bind "$p" "$p")
        fi
    done
    bwrap "${args[@]}" /bin/true >/dev/null 2>&1 || { echo "skip: unprivileged bwrap cannot create namespaces here"; return 1; }
}
if ! preflight; then
    echo "all cases passed"
    exit 0
fi

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../lib/agy-boundary.sh
source "$plugin_root/lib/agy-boundary.sh"
cli="$plugin_root/scripts/agy-boundary.sh"
review="$plugin_root/scripts/review.sh"

failures=0
fail() { printf 'FAIL %s: %s\n' "$current" "$1"; failures=$((failures + 1)); }

root=$(mktemp -d)
cleanup() { rm -rf "$root"; }
trap cleanup EXIT

# Put a failing sudo shim first on PATH so every test proves zero sudo is required.
mkdir -p "$root/nosudo"
cat >"$root/nosudo/sudo" <<'EOF'
#!/usr/bin/env bash
echo "sudo should never be called in bwrap tests" >&2
exit 99
EOF
chmod +x "$root/nosudo/sudo"
export PATH="$root/nosudo:$PATH"

setup_case() {
    cdir="$root/$current"
    rm -rf "$cdir"
    mkdir -p "$cdir/home/.gemini/antigravity-cli" "$cdir/home/.ssh" "$cdir/state" "$cdir/checkout" "$cdir/scratch" "$cdir/stage" "$cdir/bin"
    export HOME="$cdir/home"
    export XDG_STATE_HOME="$cdir/state"
    export XDG_CONFIG_HOME="$cdir/xdg"
    export CODEO_CROSS_ENGINE=1
    export CODEO_BOUNDARY_BACKEND=auto
    echo "fake-oauth-token" >"$HOME/.gemini/antigravity-cli/antigravity-oauth-token"
    echo "secret-ssh-key" >"$HOME/.ssh/id_test"
    chmod 600 "$HOME/.gemini/antigravity-cli/antigravity-oauth-token" "$HOME/.ssh/id_test"
    echo "repo-file" >"$cdir/checkout/hello.txt"
    echo "staged-data" >"$cdir/stage/input.txt"
    cat >"$cdir/bin/agy" <<'EOF'
#!/usr/bin/env bash
echo "stub-agy-ok"
EOF
    chmod +x "$cdir/bin/agy"
}

t_profile_a_and_b_isolation_with_zero_sudo() {
    setup_case
    local rc=0
    # Profile a: checkout readable & unwritable, host HOME hidden, agy ro, scratch rw, resolv.conf readable.
    boundary_up a "$cdir/checkout" "$cdir/scratch" "$cdir/bin/agy" "$cdir/stage" || rc=$?
    [[ $rc -eq 0 ]] || { fail "profile a boundary_up failed: rc=$rc fail=$boundary_failure"; return; }
    [[ $boundary_user == codeo-agy-bwrap-* ]] || fail "unexpected user: $boundary_user"
    [[ $boundary_agy == /opt/codeo-agy/agy ]] || fail "unexpected boundary_agy: $boundary_agy"
    local host_resolv_readable=0
    [[ -r /etc/resolv.conf ]] && host_resolv_readable=1
    # Verify inside sandbox via boundary_prefix
    local out=""
    out=$("${boundary_prefix[@]}" bash -c '
        set -u
        echo "agy=$("$1")"
        echo "checkout_read=$(cat "$2/hello.txt" 2>/dev/null || echo NO)"
        touch "$2/write_attempt" 2>/dev/null && echo "checkout_write=YES" || echo "checkout_write=NO"
        cat "$3/.ssh/id_test" 2>/dev/null && echo "home_leak=YES" || echo "home_leak=NO"
        touch /opt/codeo-agy/leak 2>/dev/null && echo "opt_write=YES" || echo "opt_write=NO"
        touch /usr/codeo-leak 2>/dev/null && echo "usr_write=YES" || echo "usr_write=NO"
        touch /etc/codeo-leak 2>/dev/null && echo "etc_write=YES" || echo "etc_write=NO"
        test -e "/run/user/$(id -u)/bus" && echo "dbus_leak=YES" || echo "dbus_leak=NO"
        sudo -n true 2>/dev/null && echo "sudo_ok=YES" || echo "sudo_ok=NO"
        echo "staged=$(cat "$4/input.txt" 2>/dev/null || echo NO)"
        echo written >"$4/out.txt" && echo "scratch_write=YES" || echo "scratch_write=NO"
        test -r "$HOME/.gemini/antigravity-cli/antigravity-oauth-token" && echo "token=YES" || echo "token=NO"
        if [ "$5" = 1 ]; then
            test -r /etc/resolv.conf && echo "resolv=YES" || echo "resolv=NO"
        else
            echo "resolv=YES"
        fi
    ' _ "$boundary_agy" "$cdir/checkout" "$HOME" "$cdir/scratch" "$host_resolv_readable") || fail "sandbox exec failed"
    [[ "$out" == *"agy=stub-agy-ok"* ]] || fail "agy failed: $out"
    [[ "$out" == *"checkout_read=repo-file"* ]] || fail "profile a checkout unreadable: $out"
    [[ "$out" == *"checkout_write=NO"* ]] || fail "profile a checkout writable: $out"
    [[ "$out" == *"home_leak=NO"* ]] || fail "host HOME leaked: $out"
    [[ "$out" == *"opt_write=NO"* ]] || fail "/opt/codeo-agy writable: $out"
    [[ "$out" == *"usr_write=NO"* ]] || fail "/usr writable: $out"
    [[ "$out" == *"etc_write=NO"* ]] || fail "/etc writable: $out"
    [[ "$out" == *"dbus_leak=NO"* ]] || fail "/run/user/<uid>/bus leaked: $out"
    [[ "$out" == *"sudo_ok=NO"* ]] || fail "sudo succeeded inside bwrap: $out"
    [[ "$out" == *"staged=staged-data"* ]] || fail "stage file missing: $out"
    [[ "$out" == *"scratch_write=YES"* ]] || fail "scratch not writable: $out"
    [[ "$out" == *"token=YES"* ]] || fail "token missing in sandbox HOME: $out"
    [[ "$out" == *"resolv=YES"* ]] || fail "/etc/resolv.conf unreadable inside bwrap: $out"
    [[ "$(cat "$cdir/scratch/out.txt")" == "written" ]] || fail "scratch output did not persist to host"
    # Make sandbox HOME itself mode 0000 to verify teardown still cleans it completely without leaking tokens.
    "${boundary_prefix[@]}" bash -c 'mkdir -p "$HOME/rodir" && echo x >"$HOME/rodir/f" && chmod 0000 "$HOME/rodir/f" "$HOME/rodir" "$HOME"' || fail "chmod 0000 failed"
    local bhome="$XDG_STATE_HOME/codeo/agy-boundary/$boundary_user.home"
    boundary_down
    [[ ! -e "$bhome" ]] || fail "bhome not cleaned up after chmod 0000: $bhome"

    # Checkout inside $HOME (profile a) and scratch inside $HOME (profile b) must both succeed without false-positive home write refusal.
    mkdir -p "$HOME/repo-in-home" "$HOME/tmp-in-home"
    echo "in-home-repo" >"$HOME/repo-in-home/file.txt"
    rm -rf "$cdir/scratch" && mkdir "$cdir/scratch"
    rc=0
    boundary_up a "$HOME/repo-in-home" "$cdir/scratch" "$cdir/bin/agy" || rc=$?
    [[ $rc -eq 0 ]] || { fail "checkout under HOME (profile a) failed: rc=$rc fail=$boundary_failure"; return; }
    out=$("${boundary_prefix[@]}" bash -c 'echo "r=$(cat "$1/file.txt" 2>/dev/null)"; cat "$2/.ssh/id_test" 2>/dev/null && echo "LEAK" || echo "SAFE"' _ "$HOME/repo-in-home" "$HOME")
    [[ "$out" == *"r=in-home-repo"* && "$out" == *"SAFE"* ]] || fail "checkout under HOME isolation: $out"
    boundary_down
    rc=0
    boundary_up b "$HOME/repo-in-home" "$HOME/tmp-in-home" "$cdir/bin/agy" || rc=$?
    [[ $rc -eq 0 ]] || { fail "scratch under HOME (profile b) failed: rc=$rc fail=$boundary_failure"; return; }
    boundary_down

    # Profile b: checkout completely hidden/unreadable; concurrent profile b refused.
    rm -rf "$cdir/scratch" && mkdir "$cdir/scratch"
    rc=0
    boundary_up b "$cdir/checkout" "$cdir/scratch" "$cdir/bin/agy" || rc=$?
    [[ $rc -eq 0 ]] || { fail "profile b boundary_up failed: rc=$rc fail=$boundary_failure"; return; }
    out=$("${boundary_prefix[@]}" bash -c 'ls "$1" 2>/dev/null && echo "VISIBLE" || echo "HIDDEN"' _ "$cdir/checkout")
    [[ "$out" == "HIDDEN" ]] || fail "profile b checkout was visible: $out"
    # Concurrent profile b on same checkout must fail with profile b already active.
    mkdir -p "$cdir/scratch2"
    local rc2=0 fail2=""
    fail2=$(
        boundary_up b "$cdir/checkout" "$cdir/scratch2" "$cdir/bin/agy" 2>/dev/null
        echo "rc=$? fail=$boundary_failure"
    ) || rc2=$?
    [[ "$fail2" == *"rc=3 fail=profile b already active"* ]] || fail "concurrent profile b not refused: rc2=$rc2 out=$fail2"
    boundary_down
}

t_cli_session_exec_and_reap_after_sigkill() {
    setup_case
    local out="" rc=0
    # session + exec (including verifying leading '-' argv cannot inject bwrap flags)
    cat >"$cdir/runner.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
state=$1
bash "$CLI" exec "$state" --cwd "$SCR" -- bash -c 'pwd; cat input.txt'
# Attempting to pass a leading-dash arg without --cwd must be executed as a command (not parsed as a bwrap flag).
if bash "$CLI" exec "$state" -- --bind / / /bin/true >/dev/null 2>&1; then
    echo "OPTION_INJECTED"
    exit 1
fi
echo "OPTION_SAFE"
EOF
    chmod +x "$cdir/runner.sh"
    out=$(CLI="$cli" SCR="$cdir/scratch" bash "$cli" session b --checkout "$cdir/checkout" --scratch "$cdir/scratch" --stage "$cdir/stage" --agy "$cdir/bin/agy" -- "$cdir/runner.sh" 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"$cdir/scratch"* && "$out" == *"staged-data"* && "$out" == *"OPTION_SAFE"* ]] || fail "session+exec failed: rc=$rc out=$out"
    [[ -z "$(find "$XDG_STATE_HOME/codeo/agy-boundary" -mindepth 1 2>/dev/null)" ]] || fail "state left after session"

    # SIGKILL during session -> reap removes stale state + home (no orphan sleep left running)
    rm -rf "$cdir/scratch" && mkdir "$cdir/scratch"
    cat >"$cdir/sleeper.sh" <<'EOF'
#!/usr/bin/env bash
echo "$1" >"$STATE_OUT"
echo "$$" >"$SLEEPER_PID"
exec sleep 30
EOF
    chmod +x "$cdir/sleeper.sh"
    STATE_OUT="$cdir/state_path" SLEEPER_PID="$cdir/sleeper_pid" bash "$cli" session b --checkout "$cdir/checkout" --scratch "$cdir/scratch" --agy "$cdir/bin/agy" -- "$cdir/sleeper.sh" >/dev/null 2>&1 &
    local spid=$!
    local i=0
    while [[ ! -s "$cdir/sleeper_pid" && $i -lt 50 ]]; do sleep 0.1; i=$((i + 1)); done
    [[ -s "$cdir/state_path" && -s "$cdir/sleeper_pid" ]] || { kill -KILL "$spid" 2>/dev/null || true; fail "sleeper never wrote state path"; return; }
    local st slpid
    st=$(<"$cdir/state_path")
    slpid=$(<"$cdir/sleeper_pid")
    kill -KILL "$spid" "$slpid" 2>/dev/null || true
    wait "$spid" 2>/dev/null || true
    local reaped=""
    reaped=$(bash "$cli" reap 2>&1) || fail "reap failed: $reaped"
    [[ "$reaped" == "reaped: codeo-agy-bwrap-"* ]] || fail "unexpected reap output: $reaped"
    [[ ! -e "$st" && ! -e "${st%.state}.home" ]] || fail "reap left state or home behind"
}

t_review_sh_require_boundary_succeeds_with_bwrap_and_zero_sudo() {
    setup_case
    # Build a tiny git repo with a stub agy that returns valid structured JSON for the tests/qc point
    mkdir -p "$cdir/repo/.codeo" "$cdir/input"
    git -C "$cdir/repo" init -q -b main
    printf '{"schema":1,"repo":{"owner":"o","name":"r"},"baseBranch":"main","review":{"crossEngine":true,"agy":{"command":"stub-agy"}}}\n' >"$cdir/repo/.codeo/config.json"
    git -C "$cdir/repo" add .codeo/config.json
    git -C "$cdir/repo" -c user.name=tester -c user.email=tester@example.invalid commit -q -m init

    cat >"$cdir/bin/stub-agy" <<'EOF'
#!/usr/bin/env bash
if [[ "${1:-}" == "--version" ]]; then echo "1.6.4"; exit 0; fi
cat <<'JSON'
{"status":"SUCCESS","structured_output":{"summary":"ok","findings":[]}}
JSON
EOF
    chmod +x "$cdir/bin/stub-agy"
    echo "criterion 1" >"$cdir/input/criteria.md"
    echo "diff content" >"$cdir/input/diff.patch"
    echo "issue #1" >"$cdir/input/desc.txt"

    local out="" err="" rc=0
    out=$(cd "$cdir/repo" && PATH="$cdir/bin:$PATH" bash "$review" run --boundary b --require-boundary qc "$cdir/input/criteria.md" "$cdir/input/diff.patch" "$cdir/input/desc.txt" 2>"$cdir/review.err") || rc=$?
    err=$(<"$cdir/review.err")
    [[ $rc -eq 0 ]] || fail "review.sh --boundary b --require-boundary failed: rc=$rc out=$out err=$err"
    [[ "$err" == *"review: agy boundary: profile b, as codeo-agy-bwrap-"* ]] || fail "did not use bwrap boundary: $err"
    [[ "$out" == *'"summary": "ok"'* || "$out" == *'"summary":"ok"'* ]] || fail "bad review stdout: $out"
}

for current in \
    t_profile_a_and_b_isolation_with_zero_sudo \
    t_cli_session_exec_and_reap_after_sigkill \
    t_review_sh_require_boundary_succeeds_with_bwrap_and_zero_sudo; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
