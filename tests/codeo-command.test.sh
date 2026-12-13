#!/usr/bin/env bash
# Guards .devcontainer/codeo, the host command that wraps codeo-container.sh and codeo-sandbox.sh.
# Each case is a function named in the final cases=( ... ) array; add a case by writing a function
# and listing it. The command runs under env -i with PATH holding only stub docker, sbx, git and
# curl plus sys/ links to plain system tools (never docker, sbx, git or curl) against a scratch
# directory whose calls file logs every stub call
# and every call of the stub scripts in a stub $CODEO_HOME. It checks the argument checks (usage on
# stderr, exit 2, no call made), the help text, and that the file is committed executable with a
# bash shebang and covered by the config suite.
#
#   bash tests/codeo-command.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail

# shellcheck source=fixtures/system-mirror.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tests/fixtures/system-mirror.sh"

repo_root() { cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd; }
repo=$(repo_root)
script="$repo/.devcontainer/codeo"
bash_abs=$(command -v bash)

failures=0
current=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mirror="$scratch/system"
system_mirror "$mirror"

# cm_sys: $cm_dir/sys holds links to the plain system tools codeo and the stubs use, and never docker,
# sbx, git or curl, so a program a case removes from bin/ is missing whatever the host has installed.
cm_sys() {
    local t p
    mkdir -p "$cm_dir/sys"
    for t in bash env cat grep sed sort cut head tail tr wc mkdir mv cp rm chmod mktemp readlink \
        dirname basename ls sleep date find id flock cmp jq sha256sum awk; do
        # A fixed list of plain tools, never a host-only sbx, docker or code, so the mirror's copy is the same one.
        p=$(PATH="$mirror" command -v "$t" 2>/dev/null) || continue
        ln -sf "$p" "$cm_dir/sys/$t"
    done
}

# cm_setup <name>: a scratch directory cm_dir with stubs in bin/ that log "<stub> <args>" to calls,
# and a $CODEO_HOME (cm_home) holding stub codeo-container.sh and codeo-sandbox.sh that log
# "<script> <args> pwd=<cwd>" to calls.
cm_setup() {
    cm_dir="$scratch/$1"
    cm_home="$cm_dir/home"
    cm_script=""
    cm_cwd=""
    cm_tmp=""
    cm_repo=""
    unset CODEO_ROOT
    mkdir -p "$cm_dir/bin" "$cm_home" "$cm_dir/h"
    : >"$cm_dir/calls"
    cm_sys
    local n
    for n in docker sbx git curl; do
        cat >"$cm_dir/bin/$n" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
echo "ctx=${CODEO_CONTEXT-} img=${CODEO_SBX_IMAGE-} checkout=${CODEO_CHECKOUT-} sbx=${CODEO_SBX-}" >"$d/env"
cat "$d/${0##*/}_out" 2>/dev/null || true
exit 0
STUB
        chmod +x "$cm_dir/bin/$n"
    done
    # git stub: for-each-ref prints the lines of $d/branches; rev-parse <branch>:... succeeds when
    # <branch> is a line of $d/has.
    cat >"$cm_dir/bin/git" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
echo "ctx=${CODEO_CONTEXT-} img=${CODEO_SBX_IMAGE-} checkout=${CODEO_CHECKOUT-} sbx=${CODEO_SBX-}" >"$d/env"
for a in "$@"; do
    case "$a" in
        clone) [[ ! -e "$d/clone_fail" ]] || { echo "fatal: unable to access '${CODEO_REPO_URL-}'" >&2; exit 1; }; [[ ! -e "$d/slow" ]] || sleep 0.3; mkdir -p "${@: -1}"; exit 0 ;;
        --show-toplevel) cat "$d/toplevel" 2>/dev/null || exit 1; exit 0 ;;
        set-url) [[ ! -e "$d/seturl_fail" ]] || { echo "fatal: unable to access '${CODEO_REPO_URL-}'" >&2; exit 1; }; exit 0 ;;
        fetch) [[ ! -e "$d/fetch_fail" ]] || { echo "fatal: unable to access '${CODEO_REPO_URL-}'" >&2; exit 1; }; exit 0 ;;
        get-url) cat "$d/origin" 2>/dev/null || exit 1; exit 0 ;;
        for-each-ref) [[ ! -e "$d/foreach_fail" ]] || exit 1; cat "$d/branches" 2>/dev/null || true; exit 0 ;;
        *:.codeo/*/init.md) b=${a%%:*}; b=${b#refs/heads/}; grep -qxF "$b" "$d/has" 2>/dev/null && exit 0 || exit 1 ;;
    esac
done
exit 0
STUB
    # curl stub: writes a stub script to the -o target.
    cat >"$cm_dir/bin/curl" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
echo "ctx=${CODEO_CONTEXT-} img=${CODEO_SBX_IMAGE-} checkout=${CODEO_CHECKOUT-} sbx=${CODEO_SBX-}" >"$d/env"
[[ ! -e "$d/curl_fail" ]] || exit 22
for a in "$@"; do
    if grep -qxF -- "${a##*/}" "$d/missing" 2>/dev/null; then exit 22; fi
done
while [[ $# -gt 0 ]]; do
    if [[ "$1" == -o ]]; then
        if [[ -e "$d/curl_body" ]]; then cp "$d/curl_body" "$2"; else printf '#!/bin/bash\n[[ "${1-}" != holder ]] || echo local\nexit 0\n' >"$2"; fi
        [[ ! -e "$d/slow" ]] || sleep 0.3
    fi
    shift
done
exit 0
STUB
    chmod +x "$cm_dir/bin/git" "$cm_dir/bin/curl"
    # gh answers `api user -q .login` from STUB_LOGIN (the caller's GitHub login); id -un answers STUB_OSUSER.
    printf '#!/bin/bash\n[[ -n "${STUB_LOGIN:-}" ]] || exit 1\necho "$STUB_LOGIN"\n' >"$cm_dir/bin/gh"
    printf '#!/bin/bash\necho "${STUB_OSUSER:-alice}"\n' >"$cm_dir/bin/id"
    chmod +x "$cm_dir/bin/gh" "$cm_dir/bin/id"
    # uname prints the contents of $d/uname_out (Linux when absent); security exits $d/security_status;
    # jq and claude only log. uname is not logged.
    cat >"$cm_dir/bin/uname" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
cat "$d/uname_out" 2>/dev/null || echo Linux
STUB
    for n in security jq claude; do
        cat >"$cm_dir/bin/$n" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
[[ "${0##*/}" != security ]] || exit "$(cat "$d/security_status" 2>/dev/null || echo 0)"
exit 0
STUB
    done
    chmod +x "$cm_dir/bin/uname" "$cm_dir/bin/security" "$cm_dir/bin/jq" "$cm_dir/bin/claude"
    for n in codeo-container.sh codeo-sandbox.sh codeo-serve.sh; do
        cat >"$cm_home/$n" <<'STUB'
#!/bin/bash
d=${0%/home/*}
echo "${0##*/} $* pwd=$(pwd)" >>"$d/calls"
echo "ctx=${CODEO_CONTEXT-} img=${CODEO_SBX_IMAGE-} checkout=${CODEO_CHECKOUT-} sbx=${CODEO_SBX-}" >"$d/env"
[[ ! -e "$d/stdout_text" ]] || cat "$d/stdout_text"
[[ ! -e "$d/stderr_text" ]] || cat "$d/stderr_text" >&2
[[ ! -e "$d/sigint_parent" ]] || kill -INT "$PPID"
exit "$(cat "$d/status" 2>/dev/null || echo 0)"
STUB
        chmod +x "$cm_home/$n"
    done
    # stub tracker: logs its argv (one line) to $cm_dir/track, never to calls.
    cat >"$cm_home/codeo-track.sh" <<'STUB'
#!/bin/bash
d=${0%/home/*}
echo "$*" >>"$d/track"
exit "$(cat "$d/track_status" 2>/dev/null || echo 0)"
STUB
    chmod +x "$cm_home/codeo-track.sh"
}

# cm_run <args...>: run codeo with a clean environment; set cm_status, cm_out and cm_err.
cm_run() {
    cm_status=0
    local repo_url=${CODEO_REPO_URL:-$cm_repo}
    local -a home_arg=(CODEO_HOME="$cm_home")
    [[ -z "${cm_nohome:-}" ]] || home_arg=()
    (cd "${cm_cwd:-.}" && env -i HOME="$cm_dir/h" STUB_LOGIN="${STUB_LOGIN-alice}" ${STUB_OSUSER:+STUB_OSUSER="$STUB_OSUSER"} "${home_arg[@]}" PATH="$cm_dir/bin:$cm_dir/sys" \
        ${repo_url:+CODEO_REPO_URL="$repo_url"} ${CODEO_RAW_URL:+CODEO_RAW_URL="$CODEO_RAW_URL"} ${CODEO_SBX:+CODEO_SBX="$CODEO_SBX"} \
        ${CODEO_CHECKOUT:+CODEO_CHECKOUT="$CODEO_CHECKOUT"} ${CODEO_CONTEXT:+CODEO_CONTEXT="$CODEO_CONTEXT"} ${CODEO_SBX_IMAGE:+CODEO_SBX_IMAGE="$CODEO_SBX_IMAGE"} \
        ${CODEO_HOME_CLONE:+CODEO_HOME_CLONE="$CODEO_HOME_CLONE"} ${CODEO_SERVE_HOME:+CODEO_SERVE_HOME="$CODEO_SERVE_HOME"} \
        ${CODEO_ROOT:+CODEO_ROOT="$CODEO_ROOT"} ${cm_tmp:+TMPDIR="$cm_tmp"} ${CM_CDPATH:+CDPATH="$CM_CDPATH"} \
        "$bash_abs" "${cm_script:-$script}" "$@") >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    cm_out=$(cat "$cm_dir/out")
    cm_err=$(cat "$cm_dir/err")
}

# expect_usage <args...>: codeo exits 2 with a usage: line on stderr and makes no call.
expect_usage() {
    cm_setup "$current"
    cm_run "$@"
    [[ "$cm_status" -eq 2 ]] || fail "'$*': exit $cm_status, want 2"
    grep -q '^usage:' "$cm_dir/err" || fail "'$*': no usage: line on stderr"
    [[ ! -s "$cm_dir/calls" ]] || fail "'$*': made calls: $(cat "$cm_dir/calls")"
}

t_no_args_usage() { expect_usage; }
t_unknown_command_usage() { expect_usage frobnicate; }

t_bad_number_usage() {
    local a
    for a in "issue abc" "issue 0" "issue 07" "shell x" "rm 1x" "shell 0"; do
        # shellcheck disable=SC2086
        expect_usage $a
    done
}

t_bad_branch_usage() {
    expect_usage issue 5 -x
    expect_usage issue 5 a..b
    expect_usage issue 5 'a b'
}

t_missing_arg_usage() {
    local a
    for a in issue shell rm open; do expect_usage "$a"; done
}

# expect_call <line>: the calls file holds exactly that line (a stub script call, with pwd).
expect_call() {
    grep -qxF "$1" "$cm_dir/calls" || fail "calls lack '$1'; have: $(tr '\n' '|' <"$cm_dir/calls")"
}

# expect_no_script: neither stub script was called.
expect_no_script() {
    ! grep -q '^codeo-.*\.sh ' "$cm_dir/calls" || fail "a script was called: $(cat "$cm_dir/calls")"
}

t_home_runs_script() {
    cm_setup "$current"
    cd "$cm_dir/h"
    cm_run home --rebuild
    cd "$repo"
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status"
    expect_call "codeo-container.sh home --rebuild pwd=$cm_home"
}

t_serve_runs_script() {
    local sub
    for sub in install uninstall check; do
        cm_setup "$current-$sub"
        cd "$cm_dir/h"
        cm_run serve "$sub"
        cd "$repo"
        [[ "$cm_status" -eq 0 ]] || fail "$sub: exit $cm_status"
        expect_call "codeo-serve.sh $sub pwd=$cm_home"
    done
}

# cm_pool_stub: a logging codeo-pool.sh in the home directory, like the other script stubs.
cm_pool_stub() {
    cp "$cm_home/codeo-serve.sh" "$cm_home/codeo-pool.sh"
}

t_serve_pool_verbs_run_scripts() {
    local line which
    for line in "pool:add a me@h:2222" "pool:add a me@h" "pool:remove a" "pool:hosts" \
        "serve:authorize ssh-ed25519 AAAAC3Nz+/= a" "serve:authorize ssh-ed25519 AAAAC3Nz+/= a alice" "serve:deauthorize ssh-ed25519 AAAAC3Nz+/=" "serve:holds 5"; do
        which=${line%%:*}
        cm_setup "$current-${line//[^a-z0-9]/_}"
        cm_pool_stub
        cd "$cm_dir/h"
        # shellcheck disable=SC2086
        cm_run serve ${line#*:}
        cd "$repo"
        [[ "$cm_status" -eq 0 ]] || fail "$line: exit $cm_status, err: $cm_err"
        expect_call "codeo-$which.sh ${line#*:} pwd=$cm_home"
    done
}

t_serve_pool_bad_arguments_are_usage_errors() {
    local a
    for a in "add" "add a" "add a me@h x" "add A me@h" "add a me" "add a @h" "add a me@" "add a me@h:0" "add a me@h:123456" "add a me@-h" "add a -u@h" \
        "add 1a me@h" "add aaaaaaaaaaaaaaaaaaaaaaaaa me@h" "remove" "remove a b" "remove A" "hosts x" \
        "authorize" "authorize ssh-ed25519 AAAA" "authorize ssh-ed25519 AA!A a" "authorize ssh-ed25519 AAAA A" "authorize ssh-ed25519 AAAA a b c" "authorize ssh-ed25519 AAAA a -b" "authorize ssh-ed25519 AAAA a a;b" \
        "deauthorize ssh-ed25519" "deauthorize ssh-ed25519 AA!A" "holds" "holds 0" "holds 05" "holds x" "holds 5 6" "sync" "holder 5" "run a shell 5"; do
        cm_setup "$current"
        # shellcheck disable=SC2086
        cm_run serve $a
        [[ "$cm_status" -eq 2 ]] || fail "serve $a: exit $cm_status, want 2"
        [[ "$cm_err" == "usage: "* ]] || fail "serve $a: stderr: $cm_err"
        expect_no_script
    done
}

t_serve_downloads_missing_pool_script() {
    cm_setup "$current"
    rm -f "$cm_home/codeo-pool.sh"
    cm_run serve hosts
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q "^curl --connect-timeout 10 --max-time 60 -fsSL -o $cm_home/.* https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-pool.sh\$" "$cm_dir/calls" || fail "no download"
    [[ -x "$cm_home/codeo-pool.sh" ]] || fail "not installed executable"
}

t_serve_bad_arguments_are_usage_errors() {
    local a
    for a in "" "install extra" "start 5 x" "request" "check --bogus" "Install"; do
        cm_setup "$current"
        # shellcheck disable=SC2086
        cm_run serve $a
        [[ "$cm_status" -eq 2 ]] || fail "serve $a: exit $cm_status, want 2"
        [[ "$cm_err" == "usage: "* ]] || fail "serve $a: stderr: $cm_err"
        expect_no_script
    done
}

t_serve_downloads_missing_script() {
    cm_setup "$current"
    rm -f "$cm_home/codeo-serve.sh"
    cm_run serve check
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q "^curl --connect-timeout 10 --max-time 60 -fsSL -o $cm_home/.* https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-serve.sh\$" "$cm_dir/calls" || fail "no download"
    [[ -x "$cm_home/codeo-serve.sh" ]] || fail "not installed executable"
}

t_codeo_issue_does_not_need_codeo_serve_sh() {
    cm_setup "$current"
    rm -f "$cm_home/codeo-serve.sh" "$cm_home/codeo-pool.sh"
    printf 'codeo-serve.sh\ncodeo-pool.sh\n' >"$cm_dir/missing"
    cm_run issue 5 fix/x
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
    ! grep -q 'codeo-serve.sh\|codeo-pool.sh' "$cm_dir/calls" || fail "fetched a serve script: $(cat "$cm_dir/calls")"
}

t_codeo_serve_needs_it() {
    cm_setup "$current"
    rm -f "$cm_home/codeo-serve.sh"
    printf 'codeo-serve.sh\n' >"$cm_dir/missing"
    cm_run serve check
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"could not download "*"/codeo-serve.sh" ]] || fail "stderr: $cm_err"
}

t_serve_pool_verbs_fetch_only_the_pool_script() {
    cm_setup "$current"
    rm -f "$cm_home/codeo-serve.sh" "$cm_home/codeo-pool.sh"
    printf 'codeo-serve.sh\n' >"$cm_dir/missing"
    cm_run serve hosts
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -x "$cm_home/codeo-pool.sh" ]] || fail "pool script not fetched"
}

t_runs_from_any_directory() {
    cm_setup "$current"
    cd "$cm_dir/h"
    cm_run issue 5 fix/x
    cd "$repo"
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
}

t_issue_with_branch() {
    cm_setup "$current"
    cm_run issue 5 fix/x
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status"
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
    ! grep -qE '^git .*(clone|for-each-ref|fetch)' "$cm_dir/calls" || fail "branch lookup run with a branch given"
}

t_issue_accepts_valid_branch() {
    cm_setup "$current"
    cm_run issue 7 a/b.c-d
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh issue 7 a/b.c-d pwd=$cm_home"
}

t_issue_rebuild_flag() {
    cm_setup "$current"
    cm_run issue 5 fix/x --rebuild --container
    expect_call "codeo-container.sh issue 5 fix/x --rebuild pwd=$cm_home"
    cm_setup "$current-2"
    printf 'fix/x\n' >"$cm_dir/branches"
    printf 'fix/x\n' >"$cm_dir/has"
    cm_run issue 5 --rebuild
    expect_call "codeo-container.sh issue 5 fix/x --rebuild pwd=$cm_home"
}

t_the_image_check_fix_text_is_accepted_with_a_sandbox_default() {
    cm_setup "$current"
    cm_run default sandbox
    printf 'fix/x\n' >"$cm_dir/branches"
    printf 'fix/x\n' >"$cm_dir/has"
    cm_run issue 5 --container --rebuild
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh issue 5 fix/x --rebuild pwd=$cm_home"
}

t_home_bad_flag_usage() { expect_usage home --bogus; }

t_issue_branch_lookup_one() {
    cm_setup "$current"
    printf 'feat/a\nfeat/b\n' >"$cm_dir/branches"
    printf 'feat/b\n' >"$cm_dir/has"
    cm_run issue 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh issue 5 feat/b pwd=$cm_home"
    grep -q '^git .*clone --bare -q --filter=blob:none https://github.com/kbajpai/codeo.git ' "$cm_dir/calls" || fail "no blob-less bare clone"
    grep -q 'fetch -q --prune origin' "$cm_dir/calls" || fail "no fetch"
}

t_issue_lookup_none() {
    cm_setup "$current"
    printf 'feat/a\n' >"$cm_dir/branches"
    cm_run issue 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "stderr not one line: $cm_err"
    [[ "$cm_err" == "codeo: "* ]] || fail "stderr lacks 'codeo: ' prefix: $cm_err"
    grep -q '5' <<<"$cm_err" || fail "stderr does not name the issue: $cm_err"
    expect_no_script
}

t_issue_lookup_several() {
    cm_setup "$current"
    printf 'feat/a\nfeat/b\n' >"$cm_dir/branches"
    printf 'feat/a\nfeat/b\n' >"$cm_dir/has"
    cm_run issue 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "stderr not one line: $cm_err"
    [[ "$cm_err" == "codeo: "* ]] || fail "stderr lacks 'codeo: ' prefix: $cm_err"
    { grep -q 'feat/a' <<<"$cm_err" && grep -q 'feat/b' <<<"$cm_err"; } || fail "stderr does not name both: $cm_err"
    expect_no_script
}

t_shell_container() {
    cm_setup "$current"
    printf 'codeo-alice-5\n' >"$cm_dir/docker_out"
    cm_run shell 5
    expect_call "codeo-container.sh shell 5 pwd=$cm_home"
    cm_setup "$current-2"
    cm_run shell home
    expect_call "codeo-container.sh shell home pwd=$cm_home"
    ! grep -q '^\(git\|docker\|sbx\) ' "$cm_dir/calls" || fail "lookup called for shell home"
}

t_first_use_downloads() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local f
    for f in .devcontainer/codeo-container.sh .sbx/codeo-sandbox.sh; do
        grep -q "^curl --connect-timeout 10 --max-time 60 -fsSL -o $cm_home/.* https://raw.githubusercontent.com/kbajpai/codeo/main/$f\$" "$cm_dir/calls" || fail "no download of $f"
    done
    ! grep -q 'codeo-serve.sh\|codeo-pool.sh' "$cm_dir/calls" || fail "home fetched a serve script"
    [[ -f "$cm_home/codeo-container.sh" && -f "$cm_home/codeo-sandbox.sh" ]] || fail "scripts not installed"
}

t_creates_home() {
    cm_setup "$current"
    rm -rf "$cm_home"
    cm_run home
    [[ -f "$cm_home/codeo-container.sh" ]] || fail "home not created and populated"
}

# expect_short_usage <err> [<synopsis>]: the usage error is two lines: "usage: " and the called command's one synopsis line (the generic line
# when none is given), then the Try line.
expect_short_usage() {
    local want=${2:-codeo <command> [args]}
    local try=codeo w2
    w2=$(cut -d" " -f2 <<<"$want")
    [[ "$w2" == "<command>" ]] || try="codeo $w2"
    [[ "$1" == "usage: $want"$'\n'"Try '$try --help' for more information." ]] || fail "usage is not the short form of $want: $1"
}

t_help_lists_commands() {
    cm_setup "$current"
    cm_run help
    [[ "$cm_status" -eq 0 ]] || fail "help exit $cm_status, want 0"
    local c
    for c in home issue shell open list rm default update completion help; do
        grep -qw "$c" <<<"$cm_out" || fail "help does not name $c"
    done
    grep -q 'export PATH="$HOME/.local/bin:$PATH"' <<<"$cm_out" || fail "help lacks the PATH line"
    cm_run list --help
    grep -qF stderr <<<"$cm_out" && grep -q '^  1 ' <<<"$cm_out" || fail "list --help does not say a failed listing warns on stderr and exits 1: $cm_out"
    [[ ! -s "$cm_dir/calls" ]] || fail "help made calls"
}

t_executable_bash() {
    local mode
    mode=$(git -C "$repo" ls-files -s .devcontainer/codeo | cut -d' ' -f1)
    [[ "$mode" == 100755 ]] || fail "mode is '$mode', want 100755"
    [[ "$(head -n1 "$script")" == '#!/usr/bin/env bash' ]] || fail "first line is not '#!/usr/bin/env bash'"
}

t_suite_covers() {
    jq -e '.suites[] | select(.name == "shell") | .paths | any(. == ".devcontainer/**" or . == ".devcontainer/codeo")' \
        "$repo/.codeo/config.json" >/dev/null || fail "shell suite does not cover .devcontainer/codeo"
}

t_exit_status_passthrough() {
    cm_setup "$current"
    echo 7 >"$cm_dir/status"
    cm_run home
    [[ "$cm_status" -eq 7 ]] || fail "exit $cm_status, want 7"
}

t_download_failure() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    touch "$cm_dir/curl_fail"
    cm_run home
    [[ "$cm_status" -ne 0 ]] || fail "exit 0 after a failed download"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "stderr not one codeo: line: $cm_err"
    ! compgen -G "$cm_home/*.part" >/dev/null || fail ".part left behind"
    expect_no_script
}

t_download_not_script() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    printf '<html>404</html>\n' >"$cm_dir/curl_body"
    cm_run home
    [[ "$cm_status" -ne 0 ]] || fail "exit 0 for a non-script download"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "stderr not one codeo: line: $cm_err"
    ! compgen -G "$cm_home/*.part" >/dev/null || fail ".part left behind"
    [[ ! -e "$cm_home/codeo-container.sh" ]] || fail "bad file installed"
    expect_no_script
}

t_lookup_clone_atomic() {
    cm_setup "$current"
    mkdir -p "$cm_home/.lookup.git.part"
    touch "$cm_home/.lookup.git.part/stale"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    cm_run issue 5
    local target
    target=$(grep -o "clone --bare .* $cm_home/\.lookup\.[^ ]*\$" "$cm_dir/calls" | sed 's/.* //') || true
    [[ -n "$target" && "$target" != "$cm_home/.lookup.git" && "$target" != "$cm_home/.lookup.git.part" ]] ||
        fail "clone not into a temporary .lookup.* directory: $(tr '\n' '|' <"$cm_dir/calls")"
    [[ ! -e "$target" ]] || fail "temporary clone directory left behind"
    [[ -d "$cm_home/.lookup.git" ]] || fail "no .lookup.git"
    [[ ! -e "$cm_home/.lookup.git/stale" ]] || fail "stale part read as the clone"
}

t_lookup_checks_file_without_blob() {
    cm_setup "$current"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    cm_run issue 5
    grep -qF -- "rev-parse -q --verify refs/heads/feat/a:.codeo/5/init.md" "$cm_dir/calls" || fail "no rev-parse --verify: $(tr '\n' '|' <"$cm_dir/calls")"
    ! grep -q "cat-file" "$cm_dir/calls" || fail "cat-file fetches a blob"
}

t_concurrent_first_use() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    touch "$cm_dir/slow"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    local pid1 pid2 s1=0 s2=0 f
    env -i HOME="$cm_dir/h" CODEO_HOME="$cm_home" PATH="$cm_dir/bin:$cm_dir/sys" \
        "$bash_abs" "$script" issue 5 >"$cm_dir/out1" 2>"$cm_dir/err1" &
    pid1=$!
    env -i HOME="$cm_dir/h" CODEO_HOME="$cm_home" PATH="$cm_dir/bin:$cm_dir/sys" \
        "$bash_abs" "$script" issue 5 >"$cm_dir/out2" 2>"$cm_dir/err2" &
    pid2=$!
    wait "$pid1" || s1=$?
    wait "$pid2" || s2=$?
    [[ "$s1" -eq 0 && "$s2" -eq 0 ]] || fail "exit $s1 and $s2: $(cat "$cm_dir/err1" "$cm_dir/err2")"
    for f in codeo-container.sh codeo-sandbox.sh; do
        [[ -s "$cm_home/$f" && "$(head -c2 "$cm_home/$f")" == "#!" ]] || fail "$f missing or not a script"
    done
    [[ -d "$cm_home/.lookup.git" ]] || fail "no .lookup.git"
    [[ -z "$(find "$cm_home" -maxdepth 1 -name ".lookup.*" ! -name .lookup.git ! -name .lookup.lock)" ]] || fail "temporary .lookup.* left behind"
    ! compgen -G "$cm_home/.lookup.git?*" >/dev/null || fail ".lookup.git.* left behind"
    ! compgen -G "$cm_home/*.part" >/dev/null || fail ".part left behind"
    ! compgen -G "$cm_home/.codeo-*" >/dev/null || fail ".codeo-* left behind"
    [[ "$(grep -c '^git clone' "$cm_dir/calls")" -eq 1 ]] || fail "clones: $(grep -c '^git clone' "$cm_dir/calls")"
}

t_lookup_repoints_clone_at_url() {
    cm_setup "$current"
    mkdir -p "$cm_home/.lookup.git"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    CODEO_REPO_URL=https://example.test/new.git cm_run issue 5
    local set fetch
    set=$(grep -n "remote set-url origin https://example.test/new.git$" "$cm_dir/calls" | head -1 | cut -d: -f1) || true
    fetch=$(grep -n "fetch -q --prune origin" "$cm_dir/calls" | head -1 | cut -d: -f1) || true
    [[ -n "$set" && -n "$fetch" && "$set" -lt "$fetch" ]] || fail "set-url not before fetch: $(tr '\n' '|' <"$cm_dir/calls")"
}

t_lookup_uses_lstrip() {
    cm_setup "$current"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    cm_run issue 5
    grep -q 'for-each-ref --format=%(refname:lstrip=2) refs/heads' "$cm_dir/calls" || fail "no lstrip=2"
}

t_issue_sandbox_flag() {
    cm_setup "$current"
    cm_run issue 5 fix/x --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh issue 5 fix/x pwd=$cm_home"
}

t_issue_default_sandbox() {
    cm_setup "$current"
    cm_run default sandbox
    cm_run issue 5 fix/x
    expect_call "codeo-sandbox.sh issue 5 fix/x pwd=$cm_home"
    cm_setup "$current-2"
    echo sandbox >"$cm_home/default"
    cm_run issue 5 fix/x --container
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
    cm_setup "$current-3"
    echo bogus >"$cm_home/default"
    cm_run issue 5 fix/x
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
}

t_issue_rebuild_sandbox_usage() {
    expect_usage issue 5 fix/x --rebuild --sandbox
    expect_usage issue 5 --container --sandbox
}

t_default_show_and_save() {
    cm_setup "$current"
    cm_run default
    [[ "$cm_out" == container ]] || fail "no file: printed '$cm_out'"
    cm_run default sandbox
    [[ "$(cat "$cm_home/default")" == sandbox ]] || fail "default not saved"
    cm_run default
    [[ "$cm_out" == sandbox ]] || fail "printed '$cm_out', want sandbox"
    expect_usage default bogus
    expect_usage default sandbox extra
}

t_shell_sandbox() {
    cm_setup "$current"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\ncodeo-55 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
}

t_shell_neither() {
    cm_setup "$current"
    printf 'NAME AGENT STATUS\ncodeo-55 claude running\n' >"$cm_dir/sbx_out"
    printf 'codeo-6\n' >"$cm_dir/docker_out"
    cm_run shell 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "not one line: $cm_err"
    grep -q 'codeo issue 5' <<<"$cm_err" || fail "does not name codeo issue 5: $cm_err"
    expect_no_script
}

t_shell_both() {
    cm_setup "$current"
    printf 'codeo-alice-5\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "not one line: $cm_err"
    { grep -q -- '--container' <<<"$cm_err" && grep -q -- '--sandbox' <<<"$cm_err"; } || fail "no flags named: $cm_err"
    expect_no_script
    cm_run shell 5 --sandbox
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
    cm_run shell --container 5
    expect_call "codeo-container.sh shell 5 pwd=$cm_home"
}

t_shell_container_found() {
    cm_setup "$current"
    printf 'codeo-alice-5\n' >"$cm_dir/docker_out"
    cm_run shell 5
    expect_call "codeo-container.sh shell 5 pwd=$cm_home"
}

t_open_sandbox() {
    cm_setup "$current"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run open 5
    expect_call "codeo-sandbox.sh open 5 pwd=$cm_home"
}

t_open_container_refused() {
    cm_setup "$current"
    printf 'codeo-alice-5\n' >"$cm_dir/docker_out"
    cm_run open 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "not one line: $cm_err"
    [[ "$cm_err" == *"is a container; open works on sandboxes only"* ]] || fail "wrong text: $cm_err"
    expect_no_script
    cm_run open 5 --container
    [[ "$cm_status" -eq 1 ]] || fail "--container: exit $cm_status, want 1"
    [[ "$cm_err" == *"is a container; open works on sandboxes only"* ]] || fail "--container: wrong text: $cm_err"
    expect_no_script
}

t_run_path_has_no_host_programs() {
    cm_setup "$current"
    # A real docker, sbx, git or curl on the host's PATH must not be visible to a run.
    local fake="$scratch/hostbin" n out
    mkdir -p "$fake"
    for n in docker sbx git curl; do printf '#!/bin/bash\necho host-%s\n' "$n" >"$fake/$n"; chmod +x "$fake/$n"; done
    rm -f "$cm_dir/bin/docker" "$cm_dir/bin/sbx" "$cm_dir/bin/git" "$cm_dir/bin/curl"
    out=$(PATH="$fake:$PATH" env -i PATH="$cm_dir/bin:$cm_dir/sys" "$bash_abs" -c 'command -v docker sbx git curl' 2>&1) || true
    [[ -z "$out" ]] || fail "a run's PATH finds host programs: $out"
    PATH="$fake:$PATH" cm_run list
    [[ "$cm_status" -eq 1 && "$cm_err" == "codeo: neither docker nor sbx is installed"* ]] || fail "list: $cm_status $cm_err"
}

t_no_docker_program() {
    cm_setup "$current"
    rm -f "$cm_dir/bin/docker"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
}

t_sandbox_uses_home_clone() {
    cm_setup "$current"
    mkdir -p "$cm_dir/h/codeo-5"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cd "$cm_dir/h"
    cm_run shell 5
    cd "$repo"
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
}

# list_stubs: replace the docker and git stubs with ones that answer list: docker ps prints
# $d/docker_out, docker exec codeo-<N> ... prints $d/dbranch_codeo-<N>, docker inspect <name> prints the owner label $d/downer_<name>, and git -C <dir> branch
# --show-current prints $d/gbranch_<basename dir>; a docker_fail file makes docker exit 1.
list_stubs() {
    cat >"$cm_dir/bin/docker" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
echo "ctx=${CODEO_CONTEXT-} img=${CODEO_SBX_IMAGE-} checkout=${CODEO_CHECKOUT-} sbx=${CODEO_SBX-}" >"$d/env"
if [[ -e "$d/docker_fail" ]]; then cat "$d/docker_err" >&2 2>/dev/null; exit 1; fi
case "$1" in
    ps) cat "$d/docker_out" 2>/dev/null || true ;;
    exec) cat "$d/dbranch_$2" 2>/dev/null || true ;;
    inspect) cat "$d/downer_${!#}" 2>/dev/null || true ;;
esac
exit 0
STUB
    cat >"$cm_dir/bin/git" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
[[ "$1" == -C ]] && cat "$d/gbranch_${2##*/}" 2>/dev/null
exit 0
STUB
    chmod +x "$cm_dir/bin/docker" "$cm_dir/bin/git"
}

t_list_rows() {
    cm_setup "$current"
    list_stubs
    rm -f "$cm_home"/*.sh
    printf 'codeo-alice-140 exited\ncodeo-home running\ncodeo-alice-131 running\ncodeo-alice-9 paused\ncodeo-alice-10 restarting\nother running\n' >"$cm_dir/docker_out"
    printf 'fix/a\n' >"$cm_dir/dbranch_codeo-alice-131"
    printf 'NAME AGENT STATUS\ncodeo-133 claude running\ncodeo-12 claude stopped\ncodeo-5 claude running (detached)\nnotcodeo-7 claude running\n' >"$cm_dir/sbx_out"
    printf 'feat/s\n' >"$cm_dir/gbranch_codeo-133"
    mkdir -p "$cm_home/codeo-133"
    cm_run list
    local want
    want=$'#9  container  paused  -\n#10  container  restarting  -\n#131  container  running  fix/a\n#140  container  stopped  -\n#5  sandbox  detached  -\n#12  sandbox  stopped  -\n#133  sandbox  running  feat/s'
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == "$want" ]] || fail "output: $cm_out"
    ! grep -qE '^(docker (start|exec codeo-alice-(140|9) )|sbx exec|curl)' "$cm_dir/calls" || fail "started something: $(cat "$cm_dir/calls")"
    [[ ! -e "$cm_home/codeo-container.sh" ]] || fail "downloaded a script"
    grep -q "^git -C $cm_home/codeo-133 branch --show-current" "$cm_dir/calls" || fail "no sandbox branch read"
    grep -q '^docker exec codeo-alice-131 git -C /workspaces/codeo-131 branch --show-current' "$cm_dir/calls" || fail "no container branch read"
}

t_list_empty() {
    cm_setup "$current"
    list_stubs
    printf 'codeo-home running\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status"
    [[ "$cm_out" == "no issue containers or sandboxes" ]] || fail "output: $cm_out"
}

t_list_no_programs() {
    cm_setup "$current"
    rm -f "$cm_dir/bin/docker" "$cm_dir/bin/sbx"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "stderr not one codeo: line: $cm_err"
}

# sbx_down_stub: an sbx that logs, prints $d/sbx_err on stderr and exits 1.
sbx_down_stub() {
    cat >"$cm_dir/bin/sbx" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
cat "$d/sbx_err" >&2 2>/dev/null || true
exit 1
STUB
    chmod +x "$cm_dir/bin/sbx"
}

t_list_docker_down() {
    cm_setup "$current"
    list_stubs
    touch "$cm_dir/docker_fail"
    printf 'Cannot connect to the Docker daemon\nsecond line\n' >"$cm_dir/docker_err"
    printf 'NAME AGENT STATUS\ncodeo-133 claude running\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_out" == "#133  sandbox  running  -" ]] || fail "output: $cm_out"
    [[ "$cm_err" == $'codeo: could not list docker containers\n  Cannot connect to the Docker daemon' ]] || fail "stderr: $cm_err"
    cm_setup "$current-2"
    rm -f "$cm_dir/bin/sbx"
    printf 'codeo-alice-4 running\n' >"$cm_dir/docker_out"
    list_stubs
    cm_run list
    [[ "$cm_out" == "#4  container  running  -" && "$cm_status" -eq 0 && -z "$cm_err" ]] || fail "sbx missing: $cm_status $cm_out $cm_err"
}

t_list_sbx_down() {
    cm_setup "$current"
    list_stubs
    sbx_down_stub
    printf 'daemon not running\n' >"$cm_dir/sbx_err"
    printf 'codeo-alice-4 running\n' >"$cm_dir/docker_out"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_out" == "#4  container  running  -" ]] || fail "output: $cm_out"
    [[ "$cm_err" == $'codeo: could not list sbx sandboxes\n  daemon not running' ]] || fail "stderr: $cm_err"
}

t_list_one_down_nothing_shown() {
    cm_setup "$current"
    list_stubs
    touch "$cm_dir/docker_fail"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ -z "$cm_out" ]] || fail "printed on stdout: $cm_out"
    [[ "$cm_err" == "codeo: could not list docker containers" ]] || fail "stderr: $cm_err"
    cm_setup "$current-2"
    list_stubs
    touch "$cm_dir/docker_fail"
    rm -f "$cm_dir/bin/sbx"
    cm_run list
    [[ "$cm_status" -eq 1 && -z "$cm_out" ]] || fail "docker only, failing: $cm_status $cm_out"
    grep -q 'could not list docker containers' <<<"$cm_err" || fail "no warning: $cm_err"
}

# detect_down_setup <name>: docker fails, sbx lists no codeo-5.
detect_down_setup() {
    cm_setup "$1"
    list_stubs
    touch "$cm_dir/docker_fail"
    printf 'NAME AGENT STATUS\ncodeo-55 claude running\n' >"$cm_dir/sbx_out"
}

expect_could_not_ask() {
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qF 'codeo: could not ask docker or sbx whether codeo-alice-5 exists; fix that, or pick one with --container or --sandbox' <<<"$cm_err" || fail "stderr: $cm_err"
    ! grep -q 'codeo issue 5' <<<"$cm_err" || fail "tells the engineer to start one: $cm_err"
    grep -q 'could not list docker containers' <<<"$cm_err" || fail "no listing warning: $cm_err"
}

t_shell_listing_down_nothing_found() {
    detect_down_setup "$current"
    cm_run shell 5
    expect_could_not_ask
    expect_no_script
}

t_rm_listing_down_nothing_found() {
    detect_down_setup "$current"
    cm_run rm 5
    expect_could_not_ask
    expect_no_script
    expect_nothing_removed
    cm_setup "$current-2"
    list_stubs
    sbx_down_stub
    printf 'codeo-4\n' >"$cm_dir/docker_out"
    cm_run open 5
    [[ "$cm_status" -eq 1 ]] || fail "open: exit $cm_status"
    grep -q 'could not ask docker or sbx' <<<"$cm_err" || fail "open: stderr: $cm_err"
    expect_no_script
}

t_shell_docker_down_sandbox_found() {
    cm_setup "$current"
    list_stubs
    touch "$cm_dir/docker_fail"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -q 'could not list docker containers' <<<"$cm_err" || fail "no warning: $cm_err"
    grep -q 'as the other kind; pick one with --container or --sandbox' <<<"$cm_err" || fail "no die: $cm_err"
    expect_no_script
}

t_shell_docker_down_sandbox_flag() {
    cm_setup "$current"
    list_stubs
    touch "$cm_dir/docker_fail"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
}

t_home_rebuild_twice_usage() { expect_usage home --rebuild --rebuild; }

t_lookup_quiet_git() {
    cm_setup "$current"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    cm_run issue 5
    grep -q '^git clone --bare -q ' "$cm_dir/calls" || fail "clone not quiet: $(cat "$cm_dir/calls")"
    grep -q 'fetch -q --prune origin' "$cm_dir/calls" || fail "fetch not quiet"
}

t_lookup_branch_list_failure() {
    cm_setup "$current"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    touch "$cm_dir/foreach_fail"
    cm_run issue 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -q 'could not list branches of' <<<"$cm_err" || fail "stderr: $cm_err"
    expect_no_script
}

t_credentials_in_the_repo_url_never_reach_a_message() {
    local url f
    for url in 'https://alice:s3cr3t@github.com/o/n.git' 'https://s3cr3t@github.com/o/n.git' 'https://alice:s3@cr3t@github.com/o/n.git'; do
        for f in clone_fail seturl_fail fetch_fail foreach_fail; do
            rm -rf "${scratch:?}/$current"
            cm_setup "$current"
            printf 'feat/a\n' >"$cm_dir/branches"
            printf 'feat/a\n' >"$cm_dir/has"
            if [[ "$f" == seturl_fail || "$f" == fetch_fail || "$f" == foreach_fail ]]; then mkdir -p "$cm_home/.lookup.git"; fi
            touch "$cm_dir/$f"
            CODEO_REPO_URL=$url cm_run issue 5
            [[ "$cm_status" -ne 0 ]] || fail "$f: exit 0"
            grep -q 'could not' <<<"$cm_err" || fail "$f: no message: $cm_err"
            [[ "$f" == foreach_fail ]] || grep -q 'unable to access' <<<"$cm_err" || fail "$f: git's own error was not relayed: $cm_err"
            if grep -q 's3cr3t\|cr3t@' "$cm_dir/out" "$cm_dir/err"; then fail "$f/$url: a credential reached the output: $cm_err"; fi
        done
    done
}

t_help_names_kind_flags() {
    cm_setup "$current"
    local c w
    for w in shell open rm; do
        cm_run "$w" --help
        case "$w" in
            shell) c='shell home|<N> [--container|--sandbox]' ;;
            open) c='open <N> [--container|--sandbox]' ;;
            rm) c='rm <N> [--force] [--container|--sandbox]' ;;
        esac
        grep -qF -- "$c" <<<"$cm_out" || fail "help $w lacks '$c'"
    done
    cm_run frob
    expect_short_usage "$cm_err"
    cm_run rm
    expect_short_usage "$cm_err" "codeo rm <N> [--force] [--container|--sandbox] [--override <words>]"
}

t_rm_refusal_stops_started_container() {
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5
    expect_refused abc1234
    grep -q '^docker stop codeo-alice-5' "$cm_dir/calls" || fail "no docker stop: $(tr '\n' '|' <"$cm_dir/calls")"
    cm_setup "$current-2"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/fetch_fail"
    cm_run rm 5
    grep -q '^docker stop codeo-alice-5' "$cm_dir/calls" || fail "cannot-check: no docker stop"
    cm_setup "$current-3"
    rm_stubs
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5
    ! grep -q '^docker stop' "$cm_dir/calls" || fail "stopped a container that was running"
}

t_rm_container_not_found() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/gone" "$cm_dir/start_fail"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 1 && "$cm_err" == "codeo: no container codeo-alice-5 found"* ]] || fail "$cm_status $cm_err"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "not one line: $cm_err"
    ! grep -q "^docker rm" "$cm_dir/calls" || fail "removed something"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/start_fail"
    echo exited >"$cm_dir/dstate"
    cm_run rm 5 --container
    grep -q "unsaved work" <<<"$cm_err" || fail "existing container that will not start: $cm_err"
}

t_shell_ignores_another_owners_legacy_named_container() {
    cm_setup "$current"
    list_stubs
    printf 'codeo-12\n' >"$cm_dir/docker_out"
    printf 'bob\n' >"$cm_dir/downer_codeo-12"
    cm_run shell 12
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "not one line: $cm_err"
    grep -q 'codeo issue 12' <<<"$cm_err" || fail "does not name codeo issue 12: $cm_err"
    ! grep -q '^docker exec' "$cm_dir/calls" || fail "ran docker exec: $(tr '\n' '|' <"$cm_dir/calls")"
    expect_no_script
}

t_rm_ignores_another_owners_legacy_named_container() {
    cm_setup "$current"
    rm_stubs
    printf 'codeo-12\n' >"$cm_dir/psnames"
    echo bob >"$cm_dir/owner"
    cm_run rm 12 --container
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    ! grep -q 'belongs to' <<<"$cm_err" || fail "refused on the legacy container's owner: $cm_err"
    grep -q 'no container codeo-alice-12 found' <<<"$cm_err" || fail "stderr: $cm_err"
    ! grep -qE '^docker (rm|rmi) .*codeo-12( |$)' "$cm_dir/calls" || fail "removed codeo-12: $(tr '\n' '|' <"$cm_dir/calls")"
    ! grep -q '^docker start codeo-12\|^docker stop\|^docker exec' "$cm_dir/calls" || fail "touched codeo-12: $(tr '\n' '|' <"$cm_dir/calls")"
}

t_resolve_reads_no_label_when_the_listing_fails() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/ps_fail" "$cm_dir/fetch_fail"
    cm_run rm 12 --container
    ! grep -q 'codeo.owner.* codeo-12$' "$cm_dir/calls" || fail "read the legacy label: $(tr '\n' '|' <"$cm_dir/calls")"
}

t_rm_unlisted_state_not_stopped_by_us() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/ps_fail" "$cm_dir/fetch_fail"
    cm_run rm 5 --container
    grep -q "^docker start codeo-alice-5" "$cm_dir/calls" || fail "did not try to start"
    ! grep -q "^docker stop" "$cm_dir/calls" || fail "stopped a container that may have been running: $(tr '\n' '|' <"$cm_dir/calls")"
}

# t_rm_one_listing_fails_needs_a_kind: with one listing down the other cannot prove the number free, so rm asks for a kind.
t_rm_one_listing_fails_needs_a_kind() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/ps_fail"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "docker down: exit $cm_status, err: $cm_err"
    grep -qE -- '--container|--sandbox' <<<"$cm_err" || fail "docker down: no kind named: $cm_err"
    expect_no_script
    ! grep -q '^docker rm' "$cm_dir/calls" || fail "docker down: removed something"
    cm_setup "$current-2"
    rm_stubs
    sbx_down_stub
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "sbx down: exit $cm_status, err: $cm_err"
    grep -qE -- '--container|--sandbox' <<<"$cm_err" || fail "sbx down: no kind named: $cm_err"
    expect_no_script
    ! grep -q '^docker rm' "$cm_dir/calls" || fail "sbx down: removed something"
}

# t_comments_within_120_columns: a comment line of .devcontainer/codeo is at most 120 columns (code lines may be longer).
t_comments_within_120_columns() {
    local long
    long=$(awk '/^[[:space:]]*#/ && length($0) > 120 { printf "%d(%d) ", NR, length($0) }' "$repo/.devcontainer/codeo") || true
    [[ -z "$long" ]] || fail "comment lines over 120 columns: $long"
}

t_list_extra_args_usage() { expect_usage list now; }

t_host_kinds_exact_name() {
    cm_setup "$current"
    printf 'codeo-50\ncodeo-home\n' >"$cm_dir/docker_out"
    cm_run shell 5
    [[ "$cm_status" -eq 1 ]] || fail "codeo-50 matched codeo-5: exit $cm_status"
    expect_no_script
    cm_setup "$current-2"
    printf 'NAME AGENT STATUS\ncodeo-9 codeo-5 running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    [[ "$cm_status" -eq 1 ]] || fail "codeo-5 in column 2 matched: exit $cm_status"
    expect_no_script
}

# rm_stubs: replace the docker stub with one that answers rm. docker ps with {{.State}} prints
# "codeo-alice-5 $(dstate)" (running when absent), other docker ps prints "codeo-alice-5"; docker exec ... git -C
# <dir> <sub> prints $d/g_<sub> (g_branch defaults to main) and fails for fetch when fetch_fail
# exists, or for the git subcommand named in exec_fail; docker ps lists nothing once docker rm ran when gone_after_rm exists; docker start fails too when gone exists; docker start, rm, volume rm and rmi fail when start_fail, rm_fail, vol_fail, rmi_fail exist;
# docker inspect prints $d/mounts (default "volume codeo-alice-5") and fails when inspect_fail exists (label reads fail when label_fail exists); docker volume inspect
# and rm fail when vol_gone exists (volume inspect prints the codeo.owner and codeo.repo labels from $d/vol_owner and $d/vol_repo, and fails for them when vol_label_fail exists; volume ls lists codeo-alice-5 unless vol_gone exists); docker restart fails when restart_fail exists; docker stop fails when stop_fail exists; once docker restart is in the calls file, $d/g2_<sub> (when it
# exists) replaces $d/g_<sub> as the output of docker exec ... git -C <dir> <sub>.
rm_stubs() {
    cat >"$cm_dir/bin/docker" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
case "$1" in
    ps)
        [[ ! -e "$d/ps_fail" ]] || exit 1
        if [[ -e "$d/gone" ]]; then :
        elif [[ -e "$d/gone_after_rm" ]] && grep -q "^docker rm" "$d/calls"; then :
        elif [[ "$*" == *State* ]]; then while read -r pn; do echo "$pn $(cat "$d/dstate" 2>/dev/null || echo running)"; done < <(cat "$d/psnames" 2>/dev/null || echo codeo-alice-5); else cat "$d/psnames" 2>/dev/null || echo codeo-alice-5; fi ;;
    start) [[ ! -e "$d/start_fail" && ! -e "$d/gone" ]] || exit 1
        [[ ! -e "$d/psnames" ]] || grep -qxF "$2" "$d/psnames" || exit 1 ;;
    restart) [[ ! -e "$d/restart_fail" ]] || exit 1 ;;
    stop) [[ ! -e "$d/stop_fail" ]] || exit 1 ;;
    rm) [[ ! -e "$d/rm_fail" ]] || exit 1 ;;
    volume)
        [[ "$2" != inspect && "$2" != rm || ! -e "$d/vol_gone" ]] || exit 1
        [[ "$2" != rm || ! -e "$d/vol_fail" ]] || exit 1
        if [[ "$2" == inspect && "$*" == *Labels* ]]; then
            [[ ! -e "$d/vol_label_fail" ]] || exit 1
            case "$*" in
                *codeo.owner*) cat "$d/vol_owner" 2>/dev/null || true ;;
                *codeo.repo*) cat "$d/vol_repo" 2>/dev/null || true ;;
            esac
        fi
        if [[ "$2" == ls ]]; then [[ -e "$d/vol_gone" ]] || echo codeo-alice-5; fi ;;
    inspect)
        case "$*" in
            *codeo.owner*) [[ ! -e "$d/label_fail" ]] || exit 1; cat "$d/owner" 2>/dev/null || true ;;
            *codeo.repo*) [[ ! -e "$d/label_fail" ]] || exit 1; cat "$d/repo_label" 2>/dev/null || true ;;
            *) [[ ! -e "$d/inspect_fail" ]] || exit 1; cat "$d/mounts" 2>/dev/null || echo "volume codeo-alice-5" ;;
        esac ;;
    rmi) [[ ! -e "$d/rmi_fail" ]] || exit 1 ;;
    exec)
        sub=$6
        [[ "$sub" != fetch || ! -e "$d/fetch_fail" ]] || exit 1
        [[ "$*" != *refs/pull/* || ! -e "$d/prfetch_fail" ]] || exit 1
        # once the pull-request head fetch ran: rev-list prints nothing when rev_pr_covered exists, and
        # branch -r --contains prints g_branch_r_pr when that exists
        prf=0
        ! grep -q 'refs/pull/' "$d/calls" || prf=1
        if [[ "$prf" -eq 1 && "$sub" == rev-list && -e "$d/rev_pr_covered" ]]; then exit 0; fi
        if [[ "$prf" -eq 1 && "$sub" == branch && "$*" == *" -r "* && -e "$d/g_branch_r_pr" ]]; then cat "$d/g_branch_r_pr"; exit 0; fi
        [[ "$sub" != "$(cat "$d/exec_fail" 2>/dev/null)" ]] || exit 1
        g=g
        ! grep -q '^docker restart' "$d/calls" || [[ ! -e "$d/g2_$sub" ]] || g=g2
        if [[ "$sub" == branch && "$*" == *" -r "* ]]; then cat "$d/g_branch_r" 2>/dev/null || true
        elif [[ "$sub" == branch && ! -e "$d/g_branch" && "$g" == g ]]; then echo main; else cat "$d/${g}_$sub" 2>/dev/null || true; fi ;;
esac
exit 0
STUB
    chmod +x "$cm_dir/bin/docker"
    # the container is its owner's and this repository's unless a case changes these
    echo alice >"$cm_dir/owner"
    echo alice >"$cm_dir/vol_owner"
    echo kbajpai/codeo >"$cm_dir/repo_label"
}

# expect_nothing_removed: no docker rm, volume rm or rmi call was made.
expect_nothing_removed() {
    ! grep -qE '^docker (rm|volume|rmi)' "$cm_dir/calls" || fail "removed something: $(tr '\n' '|' <"$cm_dir/calls")"
}

# expect_refused <text>: exit 1, stderr names <text>, nothing removed.
expect_refused() {
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qF -- "$1" <<<"$cm_err" || fail "stderr lacks '$1': $cm_err"
    expect_nothing_removed
}

t_rm_sandbox() {
    cm_setup "$current"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh end 5 pwd=$cm_home"
    cm_setup "$current-2"
    echo 3 >"$cm_dir/status"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 3 ]] || fail "exit $cm_status, want 3"
    expect_call "codeo-sandbox.sh end 5 pwd=$cm_home"
    grep -qxF "codeo: codeo rm 5 --force removes it anyway; its unpushed commits are kept in $cm_home/codeo-5, its uncommitted work is not" <<<"$cm_err" || fail "no --force hint: $cm_err"
    ! grep -qF 'sbx rm --force' <<<"$cm_err" || fail "names sbx rm --force without --force: $cm_err"
    cm_setup "$current-3"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status"
    ! grep -q 'to remove it anyway' <<<"$cm_err" || fail "hint on success: $cm_err"
    ! grep -q 'removes it anyway' <<<"$cm_err" || fail "hint on success: $cm_err"
}

t_rm_sandbox_hints() {
    local last want n
    cm_setup "$current"
    echo 1 >"$cm_dir/status"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run rm 5 --sandbox --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    last=$(tail -n 1 "$cm_dir/err")
    want='codeo: to remove it anyway, discarding whatever it holds: sbx rm --force codeo-5'
    [[ "$last" == "$want" ]] || fail "last stderr line '$last', want '$want'"
    cm_setup "$current-2"
    echo 1 >"$cm_dir/status"
    printf 'could not read it\nto remove it anyway run: sbx rm --force codeo-5\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    n=$(grep -c 'sbx rm --force codeo-5' "$cm_dir/err" || true)
    [[ "$n" -eq 1 ]] || fail "sbx rm --force line count $n, want 1: $cm_err"
    grep -qxF 'to remove it anyway run: sbx rm --force codeo-5' <<<"$cm_err" || fail "script's own line lost: $cm_err"
    grep -qxF 'could not read it' <<<"$cm_err" || fail "script's stderr not replayed: $cm_err"
    cm_setup "$current-4"
    echo 1 >"$cm_dir/status"
    printf 'NAME AGENT STATUS\ncodeo-1 claude running\n' >"$cm_dir/sbx_out"
    printf 'to remove it anyway run: sbx rm --force codeo-15\n' >"$cm_dir/stderr_text"
    cm_run rm 1 --sandbox --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    last=$(tail -n 1 "$cm_dir/err")
    want='codeo: to remove it anyway, discarding whatever it holds: sbx rm --force codeo-1'
    [[ "$last" == "$want" ]] || fail "codeo-15 in stderr suppressed the hint for 1: '$last'"
    [[ -z "$(ls -A "$cm_dir/h" "$cm_home" | grep '^\.rm-err' || true)" ]] || fail "temp file left behind"
    cm_setup "$current-3"
    echo 1 >"$cm_dir/status"
    printf 'could not read it\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qxF 'could not read it' <<<"$cm_err" || fail "script's stderr not replayed: $cm_err"
    grep -qxF "codeo: codeo rm 5 --force removes it anyway; its unpushed commits are kept in $cm_home/codeo-5, its uncommitted work is not" <<<"$cm_err" || fail "hint wrong: $cm_err"
    cm_setup "$current-5"
    echo 1 >"$cm_dir/status"
    printf 'codeo-sandbox: could not start it; nothing removed, with or without --force\nto remove it anyway run: sbx rm --force codeo-5\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    ! grep -qF -- '--force removes it anyway' <<<"$cm_err" || fail "false codeo hint printed: $cm_err"
    n=$(grep -c 'sbx rm --force codeo-5' <<<"$cm_err" || true)
    [[ "$n" -eq 1 ]] || fail "sbx rm --force line count $n, want 1: $cm_err"
    grep -qxF 'to remove it anyway run: sbx rm --force codeo-5' <<<"$cm_err" || fail "script's own line lost: $cm_err"
}

# After a failed end --force, a sandbox that sbx ls no longer lists has nothing left to remove: no hint.
t_rm_sandbox_force_gone() {
    local text want
    want='codeo: to remove it anyway, discarding whatever it holds: sbx rm --force codeo-5'
    for text in \
        'codeo-sandbox: no sandbox codeo-5' \
        'codeo-sandbox: removed codeo-5, but could not set aside its refs under refs/sandboxes/codeo-5/ in ./codeo-5' \
        'codeo-sandbox: removed codeo-5, but could not delete its refs under refs/sandboxes/codeo-5/ in ./codeo-5'; do
        cm_setup "$current"
        echo 1 >"$cm_dir/status"
        printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
        printf '%s\n' "$text" >"$cm_dir/stderr_text"
        cm_run rm 5 --sandbox --force
        [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
        grep -qxF "$text" <<<"$cm_err" || fail "script's line lost: $cm_err"
        ! grep -q '^codeo: to remove it anyway' <<<"$cm_err" || fail "hint for a gone sandbox: $cm_err"
    done
    cm_setup "$current-2"
    echo 1 >"$cm_dir/status"
    printf 'NAME AGENT STATUS\nx codeo-5 running\n' >"$cm_dir/sbx_out"
    printf 'codeo-sandbox: no sandbox codeo-5\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    ! grep -q '^codeo: to remove it anyway' <<<"$cm_err" || fail "second column counted: $cm_err"
    cm_setup "$current-3"
    echo 1 >"$cm_dir/status"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    printf 'could not read it\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox --force
    grep -qxF "$want" <<<"$cm_err" || fail "no hint for a listed sandbox: $cm_err"
    cm_setup "$current-4"
    echo 1 >"$cm_dir/status"
    printf 'could not read it\n' >"$cm_dir/stderr_text"
    sbx_down_stub
    cm_run rm 5 --sandbox --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qxF "$want" <<<"$cm_err" || fail "no hint when sbx ls fails: $cm_err"
}

# A script refusal that wrote a codeo-sandbox: line is not a refusal over work: no codeo hint.
t_rm_sandbox_no_hint_on_die() {
    cm_setup "$current"
    echo 1 >"$cm_dir/status"
    printf 'codeo-sandbox: no clone codeo-5 here: nothing to check\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    ! grep -q '^codeo: ' <<<"$cm_err" || fail "codeo hint after a die: $cm_err"
    grep -qxF 'codeo-sandbox: no clone codeo-5 here: nothing to check' <<<"$cm_err" || fail "script line lost: $cm_err"
}

# The script's no-branches refusal words its remedy as "end <N> --force", which a codeo user cannot type: codeo
# rewords that one line, only for the number it was run for.
t_rm_sandbox_no_branches_hint() {
    local want='codeo: codeo rm 5 --force removes it anyway' last
    local line5='codeo-sandbox: no branches of codeo-5 were found under refs/sandboxes/codeo-5/ after the fetch, so nothing can be proved and nothing is removed: end 5 --force removes it anyway'
    cm_setup "$current"
    echo 1 >"$cm_dir/status"
    printf '%s\n' "$line5" >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qxF "$line5" <<<"$cm_err" || fail "script line lost: $cm_err"
    last=$(tail -n 1 <<<"$cm_err")
    [[ "$last" == "$want" ]] || fail "last stderr line '$last', want '$want'"

    cm_setup "$current-2"
    echo 1 >"$cm_dir/status"
    printf '%s\n' "$line5" >"$cm_dir/stderr_text"
    sbx_down_stub
    cm_run rm 5 --sandbox --force
    ! grep -qxF "$want" <<<"$cm_err" || fail "reworded line printed with --force: $cm_err"

    cm_setup "$current-3"
    echo 1 >"$cm_dir/status"
    printf '%s\n' "${line5//5/15}" >"$cm_dir/stderr_text"
    cm_run rm 1 --sandbox
    ! grep -qxF 'codeo: codeo rm 1 --force removes it anyway' <<<"$cm_err" || fail "codeo-15 line matched for 1: $cm_err"
}

# A work refusal prints on stdout; stderr may hold unprefixed git progress: the hint appears.
t_rm_sandbox_work_refusal_hint() {
    cm_setup "$current"
    echo 1 >"$cm_dir/status"
    printf 'codeo-5 has unpushed commits\n' >"$cm_dir/stdout_text"
    printf 'From origin\n * branch main -> FETCH_HEAD\n' >"$cm_dir/stderr_text"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qxF "codeo: codeo rm 5 --force removes it anyway; its unpushed commits are kept in $cm_home/codeo-5, its uncommitted work is not" <<<"$cm_err" || fail "no hint: $cm_err"
}

# Ctrl-C while the script runs still shows what it wrote to stderr.
t_rm_sandbox_interrupt_replays_stderr() {
    cm_setup "$current"
    echo 1 >"$cm_dir/status"
    printf 'script said this\n' >"$cm_dir/stderr_text"
    touch "$cm_dir/sigint_parent"
    cm_run rm 5 --sandbox
    [[ "$cm_status" -eq 130 ]] || fail "exit $cm_status, want 130"
    grep -qxF 'script said this' <<<"$cm_err" || fail "stderr lost on interrupt: $cm_err"
    [[ -z "$(ls -A "$cm_home" | grep '^\.rm-err' || true)" ]] || fail "temp file left behind"
}

t_rm_sandbox_force() {
    cm_setup "$current"
    cm_run rm --force 5 --sandbox
    expect_call "codeo-sandbox.sh end 5 --force pwd=$cm_home"
}

t_rm_usage() {
    expect_usage rm 5 --container --sandbox
    expect_usage rm 5 --bogus
    expect_usage rm abc --force
    expect_usage rm 5 6
    expect_usage rm --force
}

t_rm_container_clean() {
    cm_setup "$current"
    rm_stubs
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local want
    want=$'docker ps -a --format {{.Names}}\nsbx ls\ndocker ps -a --format {{.Names}}\ndocker inspect --format {{index .Config.Labels "codeo.owner"}} codeo-alice-5\ndocker inspect --format {{index .Config.Labels "codeo.repo"}} codeo-alice-5\ndocker inspect -f {{range .Mounts}}{{if eq .Destination "/workspaces"}}{{.Type}} {{.Name}}{{end}}{{end}} codeo-alice-5\ndocker ps -a --format {{.Names}} {{.State}}\ndocker exec codeo-alice-5 git -C /workspaces/codeo-5 fetch --prune origin\ndocker exec codeo-alice-5 git -C /workspaces/codeo-5 fetch origin +refs/pull/*/head:refs/remotes/origin/pr/*\ndocker exec codeo-alice-5 git -C /workspaces/codeo-5 status --porcelain --untracked-files=normal\ndocker exec codeo-alice-5 git -C /workspaces/codeo-5 stash list\ndocker exec codeo-alice-5 git -C /workspaces/codeo-5 branch --show-current\ndocker exec codeo-alice-5 git -C /workspaces/codeo-5 rev-list --branches --not --remotes=origin\ndocker restart codeo-alice-5\ndocker exec codeo-alice-5 git -C /workspaces/codeo-5 status --porcelain --untracked-files=normal\ndocker exec codeo-alice-5 git -C /workspaces/codeo-5 stash list\ndocker exec codeo-alice-5 git -C /workspaces/codeo-5 branch --show-current\ndocker exec codeo-alice-5 git -C /workspaces/codeo-5 rev-list --branches --not --remotes=origin\ndocker volume inspect --format {{index .Labels "codeo.owner"}} codeo-alice-5\ndocker volume inspect --format {{index .Labels "codeo.repo"}} codeo-alice-5\ndocker rm -f codeo-alice-5\ndocker volume rm codeo-alice-5\ndocker rmi codeo-dev:codeo-alice-5'
    [[ "$(cat "$cm_dir/calls")" == "$want" ]] || fail "calls: $(tr '\n' '|' <"$cm_dir/calls")"
    [[ "$cm_out" == "removed codeo-alice-5"* ]] || fail "stdout: $cm_out"
    grep -qi 'login' <<<"$cm_out" || fail "no login note: $cm_out"
    expect_no_script
}

t_rm_restarts_running_container_and_reads_again() {
    cm_setup "$current"
    rm_stubs
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local calls first_rev restart rmf k
    calls=$(tr '\n' '|' <"$cm_dir/calls")
    first_rev=$(grep -n ' rev-list ' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    restart=$(grep -n '^docker restart codeo-alice-5' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    rmf=$(grep -n '^docker rm -f' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    [[ -n "$first_rev" && -n "$restart" && -n "$rmf" && "$first_rev" -lt "$restart" && "$restart" -lt "$rmf" ]] ||
        fail "restart not between first rev-list and rm: $calls"
    for k in ' status ' ' stash list' ' branch --show-current' ' rev-list '; do
        [[ "$(grep -cF -- "$k" "$cm_dir/calls" || true)" -eq 2 ]] || fail "'$k' not read twice: $calls"
    done
    [[ "$(grep -c ' fetch ' "$cm_dir/calls" || true)" -eq 2 ]] || fail "fetch not exactly twice: $calls"
    [[ "$(grep -c -- '--prune' "$cm_dir/calls" || true)" -eq 1 ]] || fail "want one --prune: $calls"
    [[ "$(grep -c 'refs/pull/' "$cm_dir/calls" || true)" -eq 1 ]] || fail "want one pull-request fetch: $calls"
}

t_rm_write_after_check_refused() {
    cm_setup "$current"
    rm_stubs
    printf '?? new\n' >"$cm_dir/g2_status"
    cm_run rm 5
    expect_refused '?? new'
    grep -q '^docker restart codeo-alice-5' "$cm_dir/calls" || fail "no restart: $(tr '\n' '|' <"$cm_dir/calls")"
    ! grep -q '^docker stop' "$cm_dir/calls" || fail "stopped a running container"
}

t_rm_restart_fails() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/restart_fail"
    cm_run rm 5
    expect_refused 'could not check'
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/restart_fail"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 0 ]] || fail "--force: exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-5' "$cm_dir/calls" || fail "--force: not removed"
}

t_rm_started_container_not_restarted() {
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q '^docker restart' "$cm_dir/calls" || fail "restarted a container we started"
}

t_rm_check_prunes_and_sees_untracked() {
    cm_setup "$current"
    rm_stubs
    cm_run rm 5 --container
    local pr_line prune_line
    prune_line=$(grep -nF 'docker exec codeo-alice-5 git -C /workspaces/codeo-5 fetch --prune origin' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    [[ -n "$prune_line" ]] || fail "no fetch --prune"
    pr_line=$(grep -nF 'refs/pull/*/head' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    [[ -n "$pr_line" && "$prune_line" -lt "$pr_line" ]] || fail "prune not before pull-request fetch"
    grep -qF 'status --porcelain --untracked-files=normal' "$cm_dir/calls" || fail "no untracked-files=normal"
}

t_rm_container_untracked() {
    cm_setup "$current"
    rm_stubs
    printf '?? f\n' >"$cm_dir/g_status"
    cm_run rm 5 --container
    expect_refused '?? f'
}

t_rm_container_unpushed() {
    cm_setup "$current"
    rm_stubs
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5 --container
    expect_refused abc1234
}

t_rm_container_stash() {
    cm_setup "$current"
    rm_stubs
    printf 'stash@{0}: WIP on x\n' >"$cm_dir/g_stash"
    cm_run rm 5 --container
    expect_refused 'stash@{0}'
}

t_rm_container_detached() {
    cm_setup "$current"
    rm_stubs
    : >"$cm_dir/g_branch"
    cm_run rm 5 --container
    expect_refused "detached HEAD"
    grep -qi 'detached' <<<"$cm_err" || fail "no detached heading: $cm_err"
}

t_rm_container_detached_pushed() {
    cm_setup "$current"
    rm_stubs
    : >"$cm_dir/g_branch"
    printf '  origin/main\n' >"$cm_dir/g_branch_r"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -qi 'detached' <<<"$cm_err$cm_out" || fail "reported a pushed detached HEAD: $cm_err"
    grep -q '^docker rm' "$cm_dir/calls" || fail "not removed"
}

t_rm_container_cuts_at_ten() {
    local k
    for k in status stash rev-list; do
        cm_setup "$current-$k"
        rm_stubs
        seq 1 25 | sed 's/^/line/' >"$cm_dir/g_$k"
        cm_run rm 5 --container
        [[ "$(grep -c '^  line' <<<"$cm_err")" -eq 10 ]] || fail "$k: not cut at 10: $cm_err"
        expect_nothing_removed
    done
}

t_rm_exec_failure_is_not_clean() {
    local k
    for k in status stash branch rev-list; do
        cm_setup "$current-$k"
        rm_stubs
        echo "$k" >"$cm_dir/exec_fail"
        cm_run rm 5 --container
        expect_refused 'docker rm -f codeo-alice-5; docker volume rm codeo-alice-5'
        cm_setup "$current-$k-force"
        rm_stubs
        echo "$k" >"$cm_dir/exec_fail"
        cm_run rm 5 --container --force
        [[ "$cm_status" -eq 0 ]] || fail "$k --force: exit $cm_status, err: $cm_err"
        grep -q '^docker rm -f codeo-alice-5' "$cm_dir/calls" || fail "$k --force: not removed"
        grep -qi 'could not' <<<"$cm_out" || fail "$k --force: no could-not-check note: $cm_out"
    done
}

t_rm_container_force() {
    cm_setup "$current"
    rm_stubs
    printf '?? f\n' >"$cm_dir/g_status"
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-5' "$cm_dir/calls" || fail "not removed"
    grep -q '^docker volume rm codeo-alice-5' "$cm_dir/calls" || fail "volume kept"
    grep -qF '?? f' <<<"$cm_out" || fail "does not say what was not kept: $cm_out"
    grep -qF abc1234 <<<"$cm_out" || fail "does not list unpushed: $cm_out"
    [[ "$cm_out" == *"removed codeo-alice-5"* ]] || fail "no removed line: $cm_out"
}

t_rm_container_cannot_check() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/fetch_fail"
    cm_run rm 5 --container
    expect_refused 'docker rm -f codeo-alice-5; docker volume rm codeo-alice-5'
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "not one line: $cm_err"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/fetch_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "--force: exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-5' "$cm_dir/calls" || fail "--force: not removed"
    grep -qi 'could not' <<<"$cm_out$cm_err" || fail "--force: no could-not-check note: $cm_out $cm_err"
}

t_rm_image_failure_warns() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/rmi_fail"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status"
    grep -qi 'warning' <<<"$cm_err" || fail "no warning: $cm_err"
    [[ "$cm_out" == "removed codeo-alice-5"* ]] || fail "stdout: $cm_out"
}

t_rm_removal_failure_dies() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/rm_fail"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 1 && "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "rm -f: $cm_status $cm_err"
    ! grep -q removed <<<"$cm_out" || fail "rm -f: stdout says removed: $cm_out"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/vol_fail"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 1 && "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "volume rm: $cm_status $cm_err"
    ! grep -q removed <<<"$cm_out" || fail "volume rm: stdout says removed: $cm_out"
}

t_rm_force_container_gone() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/rm_fail" "$cm_dir/gone_after_rm"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker volume rm codeo-alice-5' "$cm_dir/calls" || fail "volume kept: $(tr '\n' '|' <"$cm_dir/calls")"
    grep -q '^docker rmi codeo-dev:codeo-alice-5' "$cm_dir/calls" || fail "image kept"
    [[ "$cm_out" == *"removed volume codeo-alice-5"* ]] || fail "no removed line: $cm_out"
    ! grep -q 'removed container' <<<"$cm_out" || fail "says removed container: $cm_out"
}

# docker rm -f of a missing container exits 0: it is not reported as removed.
t_rm_force_missing_container_rm_succeeds() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/gone"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qF 'removed volume codeo-alice-5' <<<"$cm_out" || fail "no removed volume: $cm_out"
    ! grep -q 'removed container' <<<"$cm_out" || fail "says removed container: $cm_out"
    ! grep -qF 'removed codeo-alice-5 (' <<<"$cm_out" || fail "says removed codeo-alice-5: $cm_out"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/gone" "$cm_dir/vol_gone" "$cm_dir/rmi_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == "codeo: nothing named codeo-alice-5 to remove" ]] || fail "stderr: $cm_err"
}

# When the check could not run, a container that was listed, or whose listing failed, counts as removed.
t_rm_force_unchecked_container_counts_as_removed() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/fetch_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == *"removed codeo-alice-5 ("* ]] || fail "listed container not reported removed: $cm_out"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/ps_fail" "$cm_dir/start_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == *"removed codeo-alice-5 ("* ]] || fail "unknown existence not treated as removed: $cm_out"
}

# The report joins its items with ", " and no trailing separator.
t_rm_report_joins_items() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/gone" "$cm_dir/rmi_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(tail -n 1 "$cm_dir/out")" == "removed volume codeo-alice-5" ]] || fail "one item: $cm_out"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/vol_gone"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(tail -n 1 "$cm_dir/out")" == "removed container codeo-alice-5, image codeo-dev:codeo-alice-5" ]] || fail "two items: $cm_out"
}

# A bind-mount container with no volume of its name has nothing to report about a volume.
t_rm_bind_mount_without_volume_says_nothing() {
    cm_setup "$current"
    rm_stubs
    printf 'bind \n' >"$cm_dir/mounts"
    touch "$cm_dir/vol_gone"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q 'volume' <<<"$cm_out" || fail "mentions a volume: $cm_out"
    grep -qF 'removed container codeo-alice-5' <<<"$cm_out" || fail "container not removed: $cm_out"
}

t_rm_force_failing_rm_still_listed_dies() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/rm_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 && "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "$cm_status $cm_err"
    ! grep -q removed <<<"$cm_out" || fail "stdout says removed: $cm_out"
    ! grep -qE '^docker (volume rm|rmi)' "$cm_dir/calls" || fail "went on to remove: $(tr '\n' '|' <"$cm_dir/calls")"
}

t_rm_stopped_container_started_first() {
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local start fetch
    start=$(grep -n '^docker start codeo-alice-5' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    fetch=$(grep -n 'fetch .*origin' "$cm_dir/calls" | head -1 | cut -d: -f1 || true)
    [[ -n "$start" && -n "$fetch" && "$start" -lt "$fetch" ]] || fail "start not before fetch: $(tr '\n' '|' <"$cm_dir/calls")"
    cm_setup "$current-2"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/start_fail"
    cm_run rm 5
    expect_refused 'docker rm -f codeo-alice-5; docker volume rm codeo-alice-5'
}

t_rm_container_detected() {
    cm_setup "$current"
    rm_stubs
    cm_run rm 5
    grep -q '^docker rm -f codeo-alice-5' "$cm_dir/calls" || fail "container not detected: $cm_err"
    cm_setup "$current-2"
    rm_stubs
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "both kinds: exit $cm_status, want 1"
    expect_nothing_removed
    expect_no_script
}

# update_repo: print a bare repository (built once) with the tags v1.0.9 (lowest, though it sorts last as
# text), v1.0.12, v1.0.13, v1.0.14, v1.0.14-rc1 and v2, the releases codeo update chooses from.
update_repo() {
    local r="$scratch/releases.git" w="$scratch/releases.work" t
    if [[ ! -d "$r" ]]; then
        git init -q "$w" && git init -q --bare "$r"
        git -C "$w" -c user.name=t -c user.email=t@example.test commit -q --allow-empty -m release
        for t in v1.0.9 v1.0.12 v1.0.13 v1.0.14 v1.0.14-rc1 v2; do git -C "$w" tag "$t"; done
        git -C "$w" push -q "$r" --tags
    fi
    printf '%s\n' "$r"
}

# update_codeo_body [version]: a served codeo that answers completion bash and completion zsh with a stub.
update_codeo_body() {
    printf '#!/bin/bash\n'
    [[ -z "${1:-}" ]] || printf 'CODEO_VERSION=%s\n' "$1"
    printf '# new codeo\n%s\n' 'case "$1" in completion) printf "%s\n" "${CODEO_NO_MAN_PAGE:-unset}" >>"$HOME/nomanenv" ;; esac'
    printf '%s\n' 'case "$*" in "completion bash") echo "# bash completion stub" ;; "completion zsh") echo "#compdef codeo" ;; esac'
}

# update_setup <name>: cm_setup plus an installed copy of codeo in $cm_dir/inst (cm_script), installed
# scripts with known "old" bodies, a curl stub that serves $cm_dir/body_<file> (a #! script by
# default) and fails for a file named in $cm_dir/fail, and an mv stub that logs to calls.
update_setup() {
    cm_setup "$1"
    mkdir -p "$cm_dir/inst"
    cp "$script" "$cm_dir/inst/codeo"
    cm_script="$cm_dir/inst/codeo"
    cm_cwd="$cm_dir/h"
    cm_repo=$(update_repo)
    printf '#!/bin/bash\necho "git $*" >>"%s/calls"\nexec %s "$@"\n' "$cm_dir" "$(command -v git)" >"$cm_dir/bin/git"
    chmod +x "$cm_dir/bin/git"
    update_codeo_body >"$cm_dir/default_codeo"
    printf '#!/bin/bash\n# old container\n' >"$cm_home/codeo-container.sh"
    printf '#!/bin/bash\n# old sandbox\n' >"$cm_home/codeo-sandbox.sh"
    cat >"$cm_dir/bin/curl" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "curl $*" >>"$d/calls"
out=""
url=""
mt=300
w=""
while [[ $# -gt 0 ]]; do
    [[ "$1" == -o ]] && { out=$2; shift; }
    [[ "$1" == --max-time ]] && { mt=$2; shift; }
    [[ "$1" == -w ]] && { w=$2; shift; }
    url=$1
    shift
done
f=${url##*/}
if [[ -e "$d/hang_$f" ]]; then sleep "$mt"; exit 28; fi
if [[ -e "$d/exit_$f" ]]; then exit "$(cat "$d/exit_$f")"; fi
if grep -qxF "$f" "$d/fail" 2>/dev/null; then exit 22; fi
st=200
[[ -e "$d/status_$f" ]] && st=$(cat "$d/status_$f")
if [[ "$st" != 200 ]]; then [[ -z "$w" ]] || printf %s "$st"; exit 0; fi
if [[ "$f" == SHA256SUMS && ! -e "$d/body_SHA256SUMS" ]]; then bash "$d/mksums.sh" >"$out"; [[ -z "$w" ]] || printf 200; exit 0; fi
if [[ -e "$d/body_$f" ]]; then cp "$d/body_$f" "$out"; elif [[ "$f" == codeo.1 ]]; then printf '.TH TEST 1\n' >"$out"; elif [[ "$f" == codeo ]]; then cp "$d/default_codeo" "$out"; else printf '#!/bin/bash\n# new %s\n' "$f" >"$out"; fi
[[ -z "$w" ]] || printf 200
STUB
    cat >"$cm_dir/bin/mv" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "mv $*" >>"$d/calls"
n=$(grep -c "^mv " "$d/calls")
for k in $(cat "$d/mv_fail_at" 2>/dev/null); do [[ "$n" == "$k" ]] && exit 1; done
# mv_int_at "<n> [signal]": on call n, signal the codeo process (this script's parent) and die as a killed mv does, without moving.
if read -r ik ig <"$d/mv_int_at" 2>/dev/null && [[ "$n" == "$ik" ]]; then
    kill -"${ig:-INT}" "$PPID"
    [[ "${ig:-INT}" == TERM ]] && exit 143
    exit 130
fi
/bin/mv "$@" || exit $?
# mv_sig_at "<n> <signal>": after the real move of call n, signal the codeo process (this script's parent).
if read -r sk sg <"$d/mv_sig_at" 2>/dev/null && [[ "$n" == "$sk" ]]; then kill -"$sg" "$PPID"; fi
STUB
    # mksums.sh: print the SHA256SUMS of the eight bodies the curl stub would serve (a body_<file> or the default).
    cat >"$cm_dir/mksums.sh" <<'STUB'
#!/bin/bash
d=${0%/*}
body() {
    if [[ -e "$d/body_$1" ]]; then cat "$d/body_$1"
    elif [[ "$1" == codeo.1 ]]; then printf '.TH TEST 1\n'
    elif [[ "$1" == codeo ]]; then cat "$d/default_codeo"
    else printf '#!/bin/bash\n# new %s\n' "$1"; fi
}
for key in .devcontainer/codeo .devcontainer/codeo-container.sh .devcontainer/codeo-host.sh \
    .devcontainer/codeo-track.sh .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo.1 .sbx/codeo-sandbox.sh; do
    h=$(body "${key##*/}" | sha256sum)
    echo "${h%% *}  $key"
done
STUB
    chmod +x "$cm_dir/bin/curl" "$cm_dir/bin/mv"
}

# update_snapshot: print every file under the home directory, the installed codeo and the man directory,
# each with its checksum, so a file added, removed or changed shows.
update_snapshot() {
    find "$cm_home" "$cm_dir/inst" "$cm_dir/h" -type f | sort | while IFS= read -r f; do cksum "$f"; done
}

# expect_update_untouched <before-snapshot> <file-named-in-error>: update failed with one codeo: line
# naming the file, nothing installed changed and no temporary file or directory is left.
expect_update_untouched() {
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "stderr is not one line: $cm_err"
    [[ "$cm_err" == codeo:*"$2"* ]] || fail "stderr does not name $2: $cm_err"
    [[ "$(update_snapshot)" == "$1" ]] || fail "installed files changed"
    local left
    left=$(find "$cm_home" -mindepth 1 \( -name '.update.*' -o -name '*.part' \) | head -n 3)
    [[ -z "$left" ]] || fail "leftovers: $left"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo: $(ls -A "$cm_dir/inst")"
    [[ -z "$(find "$cm_dir/h" -name codeo.1)" ]] || fail "a man page was installed"
}

t_update_replaces_three() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q "^Fetched 8 files" <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q 'new codeo-container.sh' "$cm_home/codeo-container.sh" || fail "container script not replaced"
    grep -q 'new codeo-sandbox.sh' "$cm_home/codeo-sandbox.sh" || fail "sandbox script not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    [[ -x "$cm_home/codeo-track.sh" ]] || fail "tracker not executable"
    [[ -x "$cm_home/codeo-container.sh" && -x "$cm_home/codeo-sandbox.sh" && -x "$cm_dir/inst/codeo" ]] ||
        fail "an installed file is not executable"
    [[ "$(stat -c %a "$cm_home/codeo-container.sh" "$cm_home/codeo-sandbox.sh" "$cm_dir/inst/codeo" | sort -u)" == 755 ]] || fail "installed files are not all mode 755"
    [[ "$(grep -c "^curl " "$cm_dir/calls")" -eq 9 ]] || fail "want nine curl calls (SHA256SUMS and eight files): $(cat "$cm_dir/calls")"
    local mvs
    mvs=$(grep '^mv ' "$cm_dir/calls")
    [[ "$(grep -v "completion" <<<"$mvs" | tail -n 1)" == "mv "*" $cm_dir/inst/codeo" ]] || fail "last script mv is not onto codeo: $mvs"
    [[ "$(grep -c " $cm_dir/inst/codeo\$" <<<"$mvs")" -eq 1 ]] || fail "codeo moved more than once: $mvs"
    [[ "$mvs" == *" $cm_home/codeo-container.sh"* && "$mvs" == *" $cm_home/codeo-sandbox.sh"* ]] ||
        fail "scripts not moved into home: $mvs"
    [[ -z "$(find "$cm_home" -name '.update.*')" ]] || fail "temp directory left"
}

# update_old_version: the version the installed copy of codeo carries.
update_old_version() {
    sed -n 's/^CODEO_VERSION=//p' "$script" | head -n 1
}

# update_same_everything: the same version, every downloaded script equal to its installed one, a man page installed and served alike.
update_same_everything() {
    local f
    update_setup "$current"
    printf '#!/bin/bash\n# old host\n' >"$cm_home/codeo-host.sh"
    printf '#!/bin/bash\n# old track\n' >"$cm_home/codeo-track.sh"
    printf '#!/bin/bash\n# old serve\n' >"$cm_home/codeo-serve.sh"
    printf '#!/bin/bash\n# old pool\n' >"$cm_home/codeo-pool.sh"
    for f in codeo-container.sh codeo-sandbox.sh codeo-host.sh codeo-track.sh codeo-serve.sh codeo-pool.sh; do
        cp "$cm_home/$f" "$cm_dir/body_$f"
    done
    chmod +x "$cm_home"/codeo-*.sh
    cp "$cm_dir/inst/codeo" "$cm_dir/body_codeo"
    mkdir -p "$cm_dir/h/.local/share/man/man1"
    printf '.TH CODEO 1\n.SH NAME\ncodeo\n' >"$(update_man)"
    cp "$(update_man)" "$cm_dir/body_codeo.1"
    mkdir -p "$(dirname "$(update_comp_bash)")" "$(dirname "$(update_comp_zsh)")"
    CODEO_NO_MAN_PAGE=1 HOME="$cm_dir/h" "$cm_dir/inst/codeo" completion bash >"$(update_comp_bash)"
    CODEO_NO_MAN_PAGE=1 HOME="$cm_dir/h" "$cm_dir/inst/codeo" completion zsh >"$(update_comp_zsh)"
    chmod 644 "$(update_comp_bash)" "$(update_comp_zsh)"
}

# upd_bytes <text>: the size in bytes of a printf format.
upd_bytes() {
    # shellcheck disable=SC2059
    printf "$1" | wc -c | tr -d ' '
}

t_update_prints_get_and_hit_lines() {
    update_same_everything
    local old new=9.9.9 f out want n=0 size total=0
    old=$(update_old_version)
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    rm -f "$cm_dir/body_codeo-container.sh" "$cm_dir/body_codeo-sandbox.sh" "$cm_dir/body_codeo.1"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    for f in codeo-container.sh codeo-sandbox.sh codeo-host.sh codeo-track.sh codeo-serve.sh codeo-pool.sh codeo codeo.1; do
        n=$((n + 1))
        case "$f" in
            codeo-host.sh | codeo-track.sh | codeo-serve.sh | codeo-pool.sh) want+="Hit:$n $f"$'\n' ;;
            *)
                case "$f" in
                    codeo) size=$(wc -c <"$cm_dir/body_codeo" | tr -d ' ') ;;
                    codeo.1) size=$(upd_bytes '.TH TEST 1\n') ;;
                    *) size=$(upd_bytes "#!/bin/bash\n# new $f\n") ;;
                esac
                total=$((total + size))
                want+="Get:$n $f [$size B]"$'\n'
                ;;
        esac
    done
    out=$(sed -E 's/^(Fetched 4 files \('"$total"' B\) in )[0-9]+s$/\1Ns/' < <(grep -v " completion\$" <<<"$cm_out"))
    want+="Fetched 4 files ($total B) in Ns"$'\n'"codeo v$old → v$new"
    [[ "$out" == "$want" ]] || fail "stdout: $cm_out"$'\n'"want: $want"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
}

t_update_already_newest() {
    update_same_everything
    local old f before after
    old=$(update_old_version)
    cm_run update
    [[ -s "$(update_comp_bash)" && -s "$(update_comp_zsh)" ]] || fail "completions not written"
    : >"$cm_dir/calls"
    snap() { for f in "$cm_home"/*.sh "$cm_dir/inst/codeo" "$(update_man)"; do stat -c '%n %Y %i' "$f"; done; }
    before=$(snap)
    sleep 1.1
    cm_run update
    after=$(snap)
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_out" == "codeo is already the newest version (v$old)." ]] || fail "stdout: $cm_out"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
    [[ "$before" == "$after" ]] || fail "a file was written: $before / $after"
    ! grep -q '^mv ' "$cm_dir/calls" || fail "mv ran"
}

# expect_no_temp_copy: the install directory holds only codeo and nothing hidden is left in the home directory.
expect_no_temp_copy() {
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo: $(ls -A "$cm_dir/inst")"
    [[ -z "$(find "$cm_home" -mindepth 1 \( -name '.codeo.*' -o -name '.update.*' \))" ]] || fail "temp file left in home"
}

t_update_same_version_files_differ() {
    update_same_everything
    local old
    old=$(update_old_version)
    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(grep -v " completion\$" <<<"$cm_out" | tail -n 1)" == "codeo v$old (files refreshed)" ]] || fail "stdout: $cm_out"
    grep -qE '^Fetched 1 files \(' <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q '^Hit:2 codeo-sandbox.sh$' <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q 'changed container' "$cm_home/codeo-container.sh" || fail "container not replaced"
    expect_no_temp_copy
    update_same_everything
    printf '.TH CODEO 1\n.SH NAME\nchanged\n' >"$cm_dir/body_codeo.1"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "man only: exit $cm_status: $cm_err"
    expect_no_temp_copy
}

t_update_without_cmp_refused() {
    update_setup "$current"
    local before
    before=$(update_snapshot)
    rm -f "$cm_dir/sys/cmp" "$cm_dir/bin/cmp"
    cm_run update
    expect_update_untouched "$before" "cmp is needed"
    [[ "$cm_err" == "codeo: cmp is needed to compare the downloads with the installed files; nothing changed" ]] || fail "stderr: $cm_err"
}

t_update_quiet() {
    local a
    for a in -q --quiet; do
        update_setup "$current-$a"
        printf '#!/bin/bash\n' >"$cm_dir/body_codeo.1"
        cm_run update "$a"
        [[ "$cm_status" -eq 0 ]] || fail "$a: exit $cm_status: $cm_err"
        [[ -z "$cm_out" && -z "$cm_err" ]] || fail "$a: output: $cm_out / $cm_err"
        grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "$a: codeo not replaced"
        update_setup "$current-nosums-$a"
        echo 404 >"$cm_dir/status_SHA256SUMS"
        cm_run update "$a"
        [[ "$cm_status" -eq 0 && -z "$cm_out" && -z "$cm_err" ]] || fail "$a no sums: $cm_status $cm_out / $cm_err"
    done
    update_setup "$current-bad"
    printf '%s  .devcontainer/codeo\n' 0000000000000000000000000000000000000000000000000000000000000000 >"$cm_dir/body_SHA256SUMS"
    cm_run update -q
    [[ "$cm_status" -eq 1 && -z "$cm_out" ]] || fail "checksum under -q: $cm_status $cm_out"
    [[ "$cm_err" == codeo:* ]] || fail "no codeo: line on stderr: $cm_err"
}

t_update_colour() {
    local g=$'\033[32mGet:' h=$'\033[34mHit:' b=$'\033[1mcodeo v'
    update_same_everything
    printf '#!/bin/bash\n# changed\n' >"$cm_dir/body_codeo-container.sh"
    cm_run update
    ! grep -q $'\033' "$cm_dir/out" || fail "escape bytes in piped output"
    update_same_everything
    printf '#!/bin/bash\n# changed\n' >"$cm_dir/body_codeo-container.sh"
    cm_run update --color=always
    grep -qF "$g" "$cm_dir/out" || fail "no green Get: $(cat -v "$cm_dir/out")"
    grep -qF "$h" "$cm_dir/out" || fail "no blue Hit: $(cat -v "$cm_dir/out")"
    grep -qF "$b" "$cm_dir/out" || fail "no bold summary: $(cat -v "$cm_dir/out")"
    grep -qF $'\033[0m' "$cm_dir/out" || fail "no reset"
    update_same_everything
    printf '#!/bin/bash\n# changed\n' >"$cm_dir/body_codeo-container.sh"
    NO_COLOR=1 cm_nocolor_run update --color=always
    grep -qF "$g" "$cm_dir/out" || fail "NO_COLOR beat --color=always"
    update_same_everything
    printf '#!/bin/bash\n# changed\n' >"$cm_dir/body_codeo-container.sh"
    cm_run update --color=never
    ! grep -q $'\033' "$cm_dir/out" || fail "escape bytes with --color=never"
    # A pseudo-terminal: --color=auto colours, unless NO_COLOR is set.
    if ! command -v script >/dev/null 2>&1; then
        echo "skip $current: tty sub-case (no script(1) on this host)"
        return 0
    fi
    update_same_everything
    printf '#!/bin/bash\n# changed\n' >"$cm_dir/body_codeo-container.sh"
    cm_tty update --color=auto
    grep -qF "$g" "$cm_dir/tty" || fail "no colour on a tty: $(cat -v "$cm_dir/tty")"
    update_same_everything
    printf '#!/bin/bash\n# changed\n' >"$cm_dir/body_codeo-container.sh"
    NO_COLOR=1 cm_tty update --color=auto
    grep -q 'Get:1' "$cm_dir/tty" || fail "tty run printed no Get line: $(cat -v "$cm_dir/tty")"
    ! grep -q $'\033' "$cm_dir/tty" || fail "NO_COLOR ignored on a tty: $(cat -v "$cm_dir/tty")"
}

# cm_nocolor_run <args...>: cm_run with NO_COLOR=1 in codeo's environment.
cm_nocolor_run() {
    local s=${cm_script:-$script}
    printf '#!/bin/bash\nexport NO_COLOR=1\nexec "%s" "%s" "$@"\n' "$bash_abs" "$s" >"$cm_dir/nocolor"
    chmod +x "$cm_dir/nocolor"
    cm_script="$cm_dir/nocolor" cm_run "$@"
}

# cm_tty <args...>: codeo run under script(1), so stdout is a terminal; the transcript is $cm_dir/tty.
cm_tty() {
    local s=${cm_script:-$script} nc=""
    [[ -z "${NO_COLOR:-}" ]] || nc="NO_COLOR=${NO_COLOR}"
    printf '#!/bin/bash\n%s\nexec "%s" "%s" "$@"\n' "${nc:+export $nc}" "$bash_abs" "$s" >"$cm_dir/ttyrun"
    chmod +x "$cm_dir/ttyrun"
    (cd "${cm_cwd:-.}" && env -i HOME="$cm_dir/h" CODEO_HOME="$cm_home" PATH="$cm_dir/bin:$cm_dir/sys:$mirror" \
        CODEO_REPO_URL="$cm_repo" script -qc "$cm_dir/ttyrun $*" "$cm_dir/tty" >/dev/null 2>&1) || true
}

# skew_project <plugin-version> <ref>: a scratch project in $cm_dir/proj whose codeo-root.sh (never run: it only
# touches $cm_dir/ran) marks it a codeo project, a plugin root $cm_dir/plug of that version (CODEO_ROOT names it), and
# a config with that plugin.ref; update then runs from it.
skew_project() {
    mkdir -p "$cm_dir/proj/.devcontainer/scripts" "$cm_dir/proj/.codeo" "$cm_dir/plug/.claude-plugin" "$cm_dir/plug/scripts"
    printf '#!/bin/bash\ntouch "%s/ran"\n' "$cm_dir" >"$cm_dir/proj/.devcontainer/scripts/codeo-root.sh"
    echo '#!/bin/bash' >"$cm_dir/plug/scripts/lock.sh"
    printf '{"version":"%s"}\n' "$1" >"$cm_dir/plug/.claude-plugin/plugin.json"
    printf '{"plugin":{"ref":"%s"}}\n' "$2" >"$cm_dir/proj/.codeo/config.json"
    rm -f "$cm_dir/bin/jq"
    cm_cwd="$cm_dir/proj"
    CODEO_ROOT="$cm_dir/plug"
}

t_update_never_runs_the_projects_root_script() {
    local new=9.9.9
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "update: exit $cm_status: $cm_err"
    [[ ! -e "$cm_dir/ran" ]] || fail "update ran the project's codeo-root.sh (CODEO_ROOT)"
    [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md" ]] || fail "update skew line: $cm_out"
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    cm_run update --check
    [[ ! -e "$cm_dir/ran" ]] || fail "update --check ran the project's codeo-root.sh (CODEO_ROOT)"
    [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md" ]] || fail "check skew line: $cm_out"
    # The registry route: no CODEO_ROOT, the plugin found in $HOME/.claude.
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    unset CODEO_ROOT
    mkdir -p "$cm_dir/h/.claude/plugins"
    printf '{"plugins":{"codeo@codeo":[{"installPath":"%s"}]}}\n' "$cm_dir/plug" >"$cm_dir/h/.claude/plugins/installed_plugins.json"
    cm_run update --check
    [[ ! -e "$cm_dir/ran" ]] || fail "update --check ran the project's codeo-root.sh (registry)"
    [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md" ]] || fail "registry check skew line: $cm_out"
    cm_run update
    [[ ! -e "$cm_dir/ran" ]] || fail "update ran the project's codeo-root.sh (registry)"
    [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md" ]] || fail "registry skew line: $cm_out"
}

# The plugin root the update line reads must be the one .devcontainer/scripts/codeo-root.sh prints, in all of
# these registry and CODEO_ROOT states.
t_plugin_root_matches_codeo_root_sh() {
    local new=9.9.9 scen entries want v
    local reg
    for scen in a b c d e f g h; do
        update_setup "$current"
        update_codeo_body "$new" >"$cm_dir/body_codeo"
        rm -f "$cm_dir/bin/jq"
        reg="$cm_dir/h/.claude/plugins/installed_plugins.json"
        mkdir -p "$cm_dir/h/.claude/plugins" "$cm_dir/proj/.devcontainer/scripts" "$cm_dir/proj/.codeo" "$cm_dir/elsewhere"
        for v in 1.0.1 1.0.2 1.0.3 1.0.4; do
            mkdir -p "$cm_dir/pl/$v/scripts" "$cm_dir/pl/$v/.claude-plugin"
            echo '#!/bin/bash' >"$cm_dir/pl/$v/scripts/lock.sh"
            printf '{"version":"%s"}\n' "$v" >"$cm_dir/pl/$v/.claude-plugin/plugin.json"
        done
        mkdir -p "$cm_dir/bad"
        cp "$repo/.devcontainer/scripts/codeo-root.sh" "$cm_dir/proj/.devcontainer/scripts/"
        git -C "$cm_dir/proj" init -q 2>/dev/null || fail "git init"
        cm_cwd="$cm_dir/proj"
        local mine="{\"projectPath\":\"$cm_dir/proj\",\"installPath\":\"$cm_dir/pl/1.0.1\"}"
        local noproj="{\"installPath\":\"$cm_dir/pl/1.0.2\"}"
        local foreign="{\"projectPath\":\"$cm_dir/elsewhere\",\"installPath\":\"$cm_dir/pl/1.0.3\"}"
        local env_root=""
        case "$scen" in
            a) entries="$foreign,$mine,$noproj" ;;
            b) entries="{\"projectPath\":\"$cm_dir/proj/\",\"installPath\":\"$cm_dir/pl/1.0.1\"}" ;;
            c) entries="$foreign" ;;
            d) entries="$foreign,$noproj" ;;
            e) entries="$noproj,$mine" ;;
            f) entries="{\"projectPath\":\"$cm_dir/proj\"},$noproj" ;;
            g) entries="$mine"; env_root="$cm_dir/pl/1.0.4" ;;
            h) entries="$mine"; env_root="$cm_dir/bad" ;;
        esac
        printf '{"plugins":{"codeo@codeo":[%s]}}\n' "$entries" >"$reg"
        want=$(cd "$cm_dir/proj" && env -i HOME="$cm_dir/h" PATH="$mirror" ${env_root:+CODEO_ROOT="$env_root"} bash .devcontainer/scripts/codeo-root.sh 2>/dev/null) || want=""
        CODEO_ROOT="$env_root"
        cm_run update
        unset CODEO_ROOT
        [[ "$cm_status" -eq 0 ]] || fail "($scen) exit $cm_status: $cm_err"
        if [[ -n "$want" ]]; then
            v=$(jq -r .version "$want/.claude-plugin/plugin.json")
            [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new and the installed plugin is v$v; see docs/updating.md" ]] || fail "($scen) script printed $want (v$v); update said: $cm_out"
        else
            [[ "$cm_out" != *"installed plugin"* ]] || fail "($scen) script failed; update said: $cm_out"
        fi
    done
}

t_check_skew_line_is_last() {
    local new=9.9.9
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md" ]] || fail "skew line not last: $cm_out"
    [[ "$(tail -n 2 <<<"$cm_out" | head -n 1)" == *" files would change; run codeo update" ]] || fail "would-change line not before it: $cm_out"
}

t_update_skew_line() {
    local new=9.9.9 want
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    want="codeo: this host command is v$new, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md"
    [[ "$(tail -n 1 <<<"$cm_out")" == "$want" ]] || fail "stdout: $cm_out"
    # Only one source: only its clause.
    rm "$cm_dir/proj/.codeo/config.json"
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    rm "$cm_dir/proj/.codeo/config.json"
    cm_run update
    [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new and the installed plugin is v1.0.13; see docs/updating.md" ]] || fail "one source: $cm_out"
    # Everything equal to the new version: no line.
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project "$new" "v$new"
    cm_run update
    ! grep -q '^codeo: ' <<<"$cm_out" || fail "line though equal: $cm_out"
    # No project: no line.
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    cm_run update
    ! grep -q '^codeo: ' <<<"$cm_out" || fail "line without a project: $cm_out"
    # jq hidden: no line, no error.
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    rm -f "$cm_dir/sys/jq" "$cm_dir/bin/jq"
    cm_run update
    [[ "$cm_status" -eq 0 && -z "$cm_err" ]] || fail "jq hidden: $cm_status $cm_err"
    ! grep -q '^codeo: ' <<<"$cm_out" || fail "line without jq: $cm_out"
    # -q silences it.
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    cm_run update -q
    [[ -z "$cm_out" && -z "$cm_err" ]] || fail "-q: $cm_out / $cm_err"
}

t_update_size_format() {
    # shellcheck disable=SC1090
    eval "$(sed -n '/^upd_size() {/,/^}/p' "$script")"
    [[ "$(upd_size 0)" == "0 B" && "$(upd_size 999)" == "999 B" ]] || fail "bytes: $(upd_size 999)"
    [[ "$(upd_size 1000)" == "1.0 kB" && "$(upd_size 1234)" == "1.2 kB" && "$(upd_size 999949)" == "999.9 kB" ]] || fail "kB: $(upd_size 1234)"
    [[ "$(upd_size 2500000)" == "2.5 MB" && "$(upd_size 1000000)" == "1.0 MB" ]] || fail "MB: $(upd_size 2500000)"
}

# --- codeo update --check / --dry-run ---

# check_setup: update_same_everything plus a TMPDIR of its own (cm_tmp) to hold the staging directory.
check_setup() {
    update_same_everything
    cm_tmp="$cm_dir/tmp"
    mkdir -p "$cm_tmp"
}

# check_listing: every file and directory under the home dir, the install dir and the man dir with its
# mtime, inode and checksum.
check_listing() {
    find "$cm_home" "$cm_dir/inst" "$cm_dir/h" -printf '%p %y %T@ %i\n' | sort
    update_snapshot
}

# expect_check_clean: the staging directory is gone and no curl call wrote outside it.
expect_check_clean() {
    [[ -z "$(ls -A "$cm_tmp")" ]] || fail "staging left in TMPDIR: $(ls -A "$cm_tmp")"
    local o
    while IFS= read -r o; do
        [[ "$o" == "$cm_tmp/codeo-check."*/* ]] || fail "curl wrote outside the staging directory: $o"
    done < <(grep '^curl ' "$cm_dir/calls" | sed -n 's/.* -o \([^ ]*\) .*/\1/p')
}

t_check_exits_0_when_current() {
    local a old
    for a in --check --dry-run; do
        check_setup
        old=$(update_old_version)
        cm_run update "$a"
        [[ "$cm_status" -eq 0 ]] || fail "$a: exit $cm_status: $cm_err"
        [[ "$cm_out" == "codeo is already the newest version (v$old)." ]] || fail "$a: stdout: $cm_out"
        [[ -z "$cm_err" ]] || fail "$a: stderr: $cm_err"
        expect_check_clean
    done
}

t_check_lists_files_and_exits_100_when_behind() {
    local a old new=9.9.9 want size_c size_s size_t size_x
    for a in --check --dry-run; do
        check_setup
        old=$(update_old_version)
        printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
        printf '#!/bin/bash\n# changed sandbox\n' >"$cm_dir/body_codeo-sandbox.sh"
        printf '#!/bin/bash\n# changed track\n' >"$cm_dir/body_codeo-track.sh"
        update_codeo_body "$new" >"$cm_dir/body_codeo"
        echo codeo.1 >"$cm_dir/fail"
        size_c=$(upd_bytes '#!/bin/bash\n# changed container\n')
        size_s=$(upd_bytes '#!/bin/bash\n# changed sandbox\n')
        size_t=$(upd_bytes '#!/bin/bash\n# changed track\n')
        size_x=$(wc -c <"$cm_dir/body_codeo" | tr -d ' ')
        want="Would get:1 codeo-container.sh [$size_c B]"$'\n'"Would get:2 codeo-sandbox.sh [$size_s B]"$'\n'"Hit:3 codeo-host.sh"$'\n'
        want+="Would get:4 codeo-track.sh [$size_t B]"$'\n'"Hit:5 codeo-serve.sh"$'\n'"Hit:6 codeo-pool.sh"$'\n'"Would get:7 codeo [$size_x B]"$'\n'
        want+="Would fetch 4 files ($((size_c + size_s + size_t + size_x)) B)"$'\n'"codeo v$old → v$new"$'\n'"4 files would change; run codeo update"
        cm_run update "$a"
        [[ "$cm_status" -eq 100 ]] || fail "$a: exit $cm_status: $cm_err"
        [[ "$cm_out" == "$want" ]] || fail "$a: stdout: $cm_out"$'\n'"want: $want"
        [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: note: could not download "* ]] || fail "$a: stderr: $cm_err"
        expect_check_clean
    done
}

t_check_changes_nothing() {
    local a variant before after
    for a in --check --dry-run; do
        for variant in newer same_script man_only missing_script; do
            check_setup
            case "$variant" in
                newer)
                    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
                    update_codeo_body 9.9.9 >"$cm_dir/body_codeo"
                    ;;
                same_script) printf '#!/bin/bash\n# changed track\n' >"$cm_dir/body_codeo-track.sh" ;;
                man_only) printf '.TH CODEO 1\n.SH NAME\nchanged\n' >"$cm_dir/body_codeo.1" ;;
                missing_script) rm -f "$cm_home/codeo-host.sh" ;;
            esac
            before=$(check_listing)
            : >"$cm_dir/calls"
            cm_run update "$a"
            after=$(check_listing)
            [[ "$cm_status" -eq 100 ]] || fail "$a $variant: exit $cm_status: $cm_err"
            [[ "$before" == "$after" ]] || fail "$a $variant: installed state changed"$'\n'"$(diff <(echo "$before") <(echo "$after"))"
            ! grep -q '^mv ' "$cm_dir/calls" || fail "$a $variant: mv ran: $(grep '^mv ' "$cm_dir/calls")"
            expect_check_clean
            [[ -n "$(grep -c '^curl ' "$cm_dir/calls")" ]] || fail "$a $variant: no download"
        done
    done
}

t_check_same_version_differing_files_is_behind() {
    local old
    check_setup
    old=$(update_old_version)
    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "exit $cm_status: $cm_err"
    grep -qE '^Would get:1 codeo-container.sh \[' <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q '^Hit:2 codeo-sandbox.sh$' <<<"$cm_out" || fail "stdout: $cm_out"
    [[ "$(tail -n 2 <<<"$cm_out")" == "codeo v$old (files refreshed)"$'\n'"1 file would change; run codeo update" ]] || fail "stdout: $cm_out"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
}

t_check_without_codeo_home() {
    local a n
    for a in --check --dry-run; do
        update_setup "$current-$a"
        cm_tmp="$cm_dir/tmp"
        mkdir -p "$cm_tmp"
        rm -rf "$cm_home"
        cm_run update "$a"
        [[ "$cm_status" -eq 100 ]] || fail "$a: exit $cm_status: $cm_err"
        n=$(grep -c '^Would get:' <<<"$cm_out" || true)
        [[ "$n" -eq 8 ]] || fail "$a: $n Would get lines: $cm_out"
        grep -q '^Would fetch 8 files' <<<"$cm_out" || fail "$a: stdout: $cm_out"
        [[ ! -e "$cm_home" ]] || fail "$a: CODEO_HOME was created"
        expect_check_clean
    done
}

t_check_failures_are_1_not_100() {
    local c
    for c in download checksum version nocmp nosha; do
        check_setup
        case "$c" in
            download) echo codeo-track.sh >"$cm_dir/fail" ;;
            checksum) printf '%s  .devcontainer/codeo\n' 0000000000000000000000000000000000000000000000000000000000000000 >"$cm_dir/body_SHA256SUMS" ;;
            version) ;;
            nocmp) rm -f "$cm_dir/sys/cmp" "$cm_dir/bin/cmp" ;;
            nosha) rm -f "$cm_dir/sys/sha256sum" "$cm_dir/bin/sha256sum" ;;
        esac
        printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
        if [[ "$c" == version ]]; then cm_run update --check --version v9.9.9; else cm_run update --check; fi
        [[ "$cm_status" -eq 1 ]] || fail "$c: exit $cm_status, want 1: $cm_out / $cm_err"
        [[ "$cm_err" == codeo:* ]] || fail "$c: no codeo: line: $cm_err"
        ! grep -qiE 'would|Get:|Hit:' <<<"$cm_out" || fail "$c: an update was listed: $cm_out"
        expect_check_clean
    done
}

t_check_man_page_problem_is_a_note() {
    check_setup
    echo codeo.1 >"$cm_dir/fail"
    cm_run update --check
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: note: could not download "*"codeo.1; the man page would not be updated" ]] || fail "stderr: $cm_err"
    [[ "$cm_out" == "codeo is already the newest version ("* ]] || fail "stdout: $cm_out"
    ! grep -q 'codeo.1' <<<"$cm_out" || fail "man page listed: $cm_out"
    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "differing: exit $cm_status: $cm_err"
    ! grep -q 'codeo.1' <<<"$cm_out" || fail "man page listed: $cm_out"
    grep -q '^1 file would change' <<<"$cm_out" || fail "stdout: $cm_out"
    expect_check_clean
}

t_check_quiet_is_exit_code_only() {
    local a
    for a in -q --quiet; do
        check_setup
        cm_run update --check "$a"
        [[ "$cm_status" -eq 0 && -z "$cm_out" && -z "$cm_err" ]] || fail "$a current: $cm_status $cm_out / $cm_err"
        printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
        echo codeo.1 >"$cm_dir/fail"
        cm_run update --dry-run "$a"
        [[ "$cm_status" -eq 100 && -z "$cm_out" && -z "$cm_err" ]] || fail "$a behind: $cm_status $cm_out / $cm_err"
        expect_check_clean
    done
}

# check_expect_completions <old> <n> <shell>...: --check and --dry-run on the current fixture list exactly the
# stale completions, then the refreshed line and the count; nothing else is written.
check_expect_completions() {
    local old=$1 n=$2 a want before after sh
    shift 2
    want=""
    for sh in "$@"; do want+="Would install $sh completion"$'\n'; done
    want+="codeo v$old (files refreshed)"$'\n'
    if [[ "$n" -eq 1 ]]; then want+="1 file would change; run codeo update"; else want+="$n files would change; run codeo update"; fi
    for a in --check --dry-run; do
        before=$(check_listing)
        cm_run update "$a"
        after=$(check_listing)
        [[ "$cm_status" -eq 100 ]] || fail "$a: exit $cm_status: $cm_err"
        [[ "$cm_out" == "$want" ]] || fail "$a: stdout: $cm_out"$'\n'"want: $want"
        [[ -z "$cm_err" ]] || fail "$a: stderr: $cm_err"
        [[ "$before" == "$after" ]] || fail "$a: installed state changed"$'\n'"$(diff <(echo "$before") <(echo "$after"))"
        expect_check_clean
    done
}

t_check_missing_completion_is_a_change() {
    local old
    check_setup
    old=$(update_old_version)
    rm -f "$(update_comp_bash)"
    check_expect_completions "$old" 1 bash
}

t_check_stale_completion_is_a_change() {
    local old
    check_setup
    old=$(update_old_version)
    printf '# stale\n' >"$(update_comp_zsh)"
    check_expect_completions "$old" 1 zsh
    printf '# stale\n' >"$(update_comp_bash)"
    check_expect_completions "$old" 2 bash zsh
    check_setup
    printf '# stale\n' >"$(update_comp_bash)"
    check_expect_completions "$old" 1 bash
}

t_check_completion_not_listed_when_a_file_differs() {
    check_setup
    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
    rm -f "$(update_comp_bash)"
    : >"$cm_dir/calls"
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "exit $cm_status: $cm_err"
    grep -q '^1 file would change' <<<"$cm_out" || fail "stdout: $cm_out"
    ! grep -q completion <<<"$cm_out" || fail "completion listed: $cm_out"
    ! grep -Eq ' completion (bash|zsh)' "$cm_dir/calls" || fail "completion call: $(cat "$cm_dir/calls")"
    expect_check_clean
}

t_check_quiet_completion_exit_code() {
    check_setup
    rm -f "$(update_comp_bash)"
    cm_run update --check -q
    [[ "$cm_status" -eq 100 && -z "$cm_out" && -z "$cm_err" ]] || fail "$cm_status $cm_out / $cm_err"
    expect_check_clean
}

t_update_old_download_says_unknown() {
    update_setup "$current"
    local old
    old=$(update_old_version)
    update_codeo_body >"$cm_dir/body_codeo"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qxF "codeo v$old → vunknown" <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q "^Fetched 8 files" <<<"$cm_out" || fail "stdout: $cm_out"
}

t_update_failed_download_changes_nothing() {
    update_setup "$current"
    echo codeo-sandbox.sh >"$cm_dir/fail"
    local before
    before=$(update_snapshot)
    cm_run update
    expect_update_untouched "$before" codeo-sandbox.sh
    ! grep -q '^mv ' "$cm_dir/calls" || fail "mv ran: $(grep '^mv ' "$cm_dir/calls")"
    ! grep -q '^installed ' "$cm_dir/out" || fail "stdout has an installed line: $cm_out"
}

t_update_empty_file_refused() {
    update_setup "$current"
    : >"$cm_dir/body_codeo-sandbox.sh"
    local before
    before=$(update_snapshot)
    cm_run update
    expect_update_untouched "$before" codeo-sandbox.sh
    ! grep -q '^installed ' "$cm_dir/out" || fail "stdout has an installed line: $cm_out"
}

t_update_not_a_script_refused() {
    update_setup "$current"
    printf '<html><body>404: Not Found</body></html>\n' >"$cm_dir/body_codeo"
    local before
    before=$(update_snapshot)
    cm_run update
    expect_update_untouched "$before" codeo
    ! grep -q '^installed ' "$cm_dir/out" || fail "stdout has an installed line: $cm_out"
}

t_update_without_scripts() {
    update_setup "$current"
    rm -rf "$cm_home"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -s "$cm_home/codeo-container.sh" && -s "$cm_home/codeo-sandbox.sh" ]] || fail "scripts not installed"
}

# update_man: the installed man page.
update_man() { printf '%s\n' "$cm_dir/h/.local/share/man/man1/codeo.1"; }

# expect_man_note <what>: update went on without the man page, with one note line and no codeo.1 line.
expect_man_note() {
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" == "codeo: note: $1; the man page was not updated" ]] || fail "stderr: $cm_err"
    [[ "$(grep -v " completion\$" <<<"$cm_out" | tail -n 1)" == "codeo v"* ]] || fail "stdout: $cm_out"
    ! grep -q 'codeo\.1' <<<"$cm_out" || fail "stdout names codeo.1: $cm_out"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    [[ ! -e "$(update_man)" ]] || fail "a man page was installed"
    [[ -z "$(find "$cm_home" -name '.update.*')" ]] || fail "temp directory left"
}

# bootstrap_page: where codeo writes its own man page when it is missing (#264).
bootstrap_page() { printf '%s\n' "$cm_dir/h/.local/share/man/man1/codeo.1"; }

# repo_page_body: the repository's codeo.1 without its codeo-template stamp line, the text codeo embeds.
repo_page_body() {
    if [[ "$(head -n 1 "$repo/.devcontainer/codeo.1")" == '.\" codeo-template:'* ]]; then
        tail -n +2 "$repo/.devcontainer/codeo.1"
    else
        cat "$repo/.devcontainer/codeo.1"
    fi
}

t_bootstrap_installs_a_missing_man_page() {
    cm_setup "$current"
    cm_run help
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
    repo_page_body >"$cm_dir/expected"
    cmp -s "$cm_dir/expected" "$(bootstrap_page)" || fail "page missing or different"
    [[ "$(stat -c %a "$(bootstrap_page)")" == 644 ]] || fail "mode is not 644"
    [[ -z "$(find "$cm_dir/h/.local/share/man/man1" -name '.codeo*')" ]] || fail "temporary file left"
}

t_bootstrap_leaves_an_existing_page() {
    cm_setup "$current"
    mkdir -p "$cm_dir/h/.local/share/man/man1"
    printf 'mine\n' >"$(bootstrap_page)"
    cm_run list
    [[ "$(cat "$(bootstrap_page)")" == mine ]] || fail "page changed"
}

t_bootstrap_without_home_is_silent() {
    cm_setup "$current"
    cm_run help
    local status=$cm_status out=$cm_out err=$cm_err
    rm -rf "$cm_dir/h/.local"
    printf '#!/bin/bash\nHOME=\nexport HOME\nexec "%s" "%s" "$@"\n' "$bash_abs" "$script" >"$cm_dir/wrap"
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    cm_run help
    [[ "$cm_status" == "$status" && "$cm_out" == "$out" && "$cm_err" == "$err" ]] || fail "differs from the run with HOME set: $cm_err"
    [[ ! -e "$(bootstrap_page)" ]] || fail "wrote a page"
}

t_bootstrap_unwritable_is_silent() {
    cm_setup "$current"
    : >"$cm_dir/h/.local"
    cm_run help
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
    [[ -z "$(find "$cm_dir/h" -name '.codeo*')" ]] || fail "temporary file left"
}

t_bootstrap_is_skipped_by_update() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(cat "$(bootstrap_page)")" == '.TH TEST 1' ]] || fail "page is not the downloaded one"
}

t_bootstrap_is_skipped_for_the_update_completion_run() {
    cm_setup "$current"
    env -i HOME="$cm_dir/h" CODEO_NO_MAN_PAGE=1 PATH="$cm_dir/bin:$cm_dir/sys" "$bash_abs" "$script" completion bash >"$cm_dir/out" 2>"$cm_dir/err" ||
        fail "exit $?: $(cat "$cm_dir/err")"
    [[ ! -e "$(bootstrap_page)" ]] || fail "wrote the page with CODEO_NO_MAN_PAGE set"
    env -i HOME="$cm_dir/h" PATH="$cm_dir/bin:$cm_dir/sys" "$bash_abs" "$script" completion bash >"$cm_dir/out" 2>"$cm_dir/err" ||
        fail "exit $?: $(cat "$cm_dir/err")"
    [[ -e "$(bootstrap_page)" ]] || fail "the run without CODEO_NO_MAN_PAGE did not write the page"
}

t_update_completion_run_is_told_not_to_write_the_man_page() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(cat "$cm_dir/h/nomanenv")" == $'1\n1' ]] || fail "env seen by the completion runs: $(cat "$cm_dir/h/nomanenv" 2>&1)"
}

t_one_update_from_a_codeo_without_the_man_page_installs_it() {
    update_setup "$current"
    [[ $(grep -c 'codeo\.1' "$repo/tests/fixtures/codeo-1.0.12") == 0 ]] || fail "the fixture mentions codeo.1"
    cp "$repo/tests/fixtures/codeo-1.0.12" "$cm_dir/inst/codeo"
    cp "$script" "$cm_dir/body_codeo"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "update: exit $cm_status: $cm_err"
    [[ ! -e "$(bootstrap_page)" ]] || fail "the old command installed a page"
    cmp -s "$script" "$cm_dir/inst/codeo" || fail "codeo was not replaced by the current one"
    cm_run help
    [[ "$cm_status" -eq 0 ]] || fail "help: exit $cm_status: $cm_err"
    repo_page_body >"$cm_dir/expected"
    cmp -s "$cm_dir/expected" "$(bootstrap_page)" || fail "page missing or different after the next command"
    cksum <"$(bootstrap_page)" >"$cm_dir/sum"
    cm_run help
    [[ "$cm_status" -eq 0 ]] || fail "second help: exit $cm_status: $cm_err"
    [[ "$(cksum <"$(bootstrap_page)")" == "$(cat "$cm_dir/sum")" ]] || fail "page changed on the second command"
}

t_update_installs_the_man_page() {
    update_setup "$current"
    printf '.TH CODEO 1\n.SH NAME\ncodeo\n' >"$cm_dir/body_codeo.1"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    cmp -s "$cm_dir/body_codeo.1" "$(update_man)" || fail "page missing or different"
    [[ "$(stat -c %a "$(update_man)")" == 644 ]] || fail "mode is not 644"
    [[ "$(grep '^mv ' "$cm_dir/calls" | grep -v completion | tail -n 1)" == "mv "*" $cm_dir/inst/codeo" ]] || fail "last mv is not onto codeo"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
}

t_update_man_page_download_failure_is_a_note() {
    update_setup "$current"
    echo codeo.1 >"$cm_dir/fail"
    cm_run update
    expect_man_note "could not download https://raw.githubusercontent.com/kbajpai/codeo/v1.0.14/.devcontainer/codeo.1"
    ! grep -q 'codeo\.1' <<<"$cm_out" || fail "stdout names codeo.1: $cm_out"
}

t_update_man_page_not_roff_is_a_note() {
    update_setup "$current"
    printf '#!/bin/bash\n' >"$cm_dir/body_codeo.1"
    cm_run update
    expect_man_note "https://raw.githubusercontent.com/kbajpai/codeo/v1.0.14/.devcontainer/codeo.1 is not a man page"
    ! grep -q 'codeo\.1' <<<"$cm_out" || fail "stdout names codeo.1: $cm_out"
    update_setup "$current-2"
    : >"$cm_dir/body_codeo.1"
    cm_run update
    expect_man_note "https://raw.githubusercontent.com/kbajpai/codeo/v1.0.14/.devcontainer/codeo.1 is not a man page"
}

t_update_man_dir_unwritable_is_a_note() {
    update_setup "$current"
    mkdir -p "$cm_dir/h/.local/share/man"
    : >"$cm_dir/h/.local/share/man/man1"
    cm_run update
    expect_man_note "could not install the man page into $cm_dir/h/.local/share/man/man1"
    ! grep -q 'codeo\.1' <<<"$cm_out" || fail "stdout names codeo.1 though it was not installed: $cm_out"
}

t_update_man_page_mv_failure_is_a_note() {
    update_setup "$current"
    echo 7 >"$cm_dir/mv_fail_at"
    cm_run update
    expect_man_note "could not install the man page into $cm_dir/h/.local/share/man/man1"
}

# expect_update_without_man_note: update went on to the end with the scripts and codeo installed.
expect_update_without_man_note() {
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(grep -v " completion\$" <<<"$cm_out" | tail -n 1)" == "codeo v"* ]] || fail "stdout: $cm_out"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
}

t_update_man_note_with_stderr_closed() {
    update_setup "$current"
    echo codeo.1 >"$cm_dir/fail"
    printf '#!/bin/bash\nexec "%s" "%s/inst/codeo" "$@" 2>&-\n' "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    cm_run update
    expect_update_without_man_note
}

t_update_man_page_without_home_is_a_note() {
    local mode
    for mode in unset empty; do
        update_setup "$current-$mode"
        if [[ "$mode" == unset ]]; then
            printf '#!/bin/bash\nunset HOME\nexec "%s" "%s/inst/codeo" "$@"\n' "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
        else
            printf '#!/bin/bash\nHOME=\nexport HOME\nexec "%s" "%s/inst/codeo" "$@"\n' "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
        fi
        chmod +x "$cm_dir/wrap"
        cm_script="$cm_dir/wrap"
        cm_run update
        [[ "$cm_err" == "codeo: note: HOME is not set; the man page was not updated"$'\n'"codeo: note: HOME is not set; the bash and zsh completions were not updated" ]] || fail "$mode: stderr: $cm_err"
        expect_update_without_man_note
    done
}

t_update_script_failure_leaves_the_man_page() {
    update_setup "$current"
    echo codeo-track.sh >"$cm_dir/fail"
    local before
    before=$(update_snapshot)
    cm_run update
    expect_update_untouched "$before" codeo-track.sh
    [[ ! -e "$(update_man)" ]] || fail "a man page was installed"
}

t_update_installs_codeo_host() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q "^Get:3 codeo-host.sh" <<<"$cm_out" || fail "no Get line for codeo-host.sh: $cm_out"
    grep -q 'new codeo-host.sh' "$cm_home/codeo-host.sh" || fail "codeo-host.sh not replaced"
    [[ -x "$cm_home/codeo-host.sh" ]] || fail "codeo-host.sh not executable"
}

# update_comp_bash, update_comp_zsh: where update installs the completions.
update_comp_bash() { printf '%s\n' "$cm_dir/h/.local/share/bash-completion/completions/codeo"; }
update_comp_zsh() { printf '%s\n' "$cm_dir/h/.local/share/zsh/site-functions/_codeo"; }

# update_serve_codeo <body>: serve a codeo whose body is the given shell text.
update_serve_codeo() {
    printf '#!/bin/bash\n# new codeo\n%s\n' "$1" >"$cm_dir/body_codeo"
}

# expect_update_whole: the scripts and codeo are installed, the update ended on the full success line.
expect_update_whole() {
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q "^codeo v" <<<"$cm_out" || fail "stdout lacks the version line: $cm_out"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    [[ -z "$(find "$cm_home" -name '.update.*')" ]] || fail "temp directory left"
}

t_update_installs_completions() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(cat "$(update_comp_bash)")" == "# bash completion stub" ]] || fail "bash file: $(cat "$(update_comp_bash)" 2>&1)"
    [[ "$(cat "$(update_comp_zsh)")" == "#compdef codeo" ]] || fail "zsh file: $(cat "$(update_comp_zsh)" 2>&1)"
    [[ "$(stat -c %a "$(update_comp_bash)" "$(update_comp_zsh)" | sort -u)" == 644 ]] || fail "modes are not 644"
    [[ "$(grep -A4 "^codeo v" <<<"$cm_out" | tail -n +2)" == $'installing bash completion\ninstalled bash completion\ninstalling zsh completion\ninstalled zsh completion' ]] ||
        fail "stdout: $cm_out"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
}

t_update_check_writes_no_completion() {
    local a
    for a in --check --dry-run; do
        update_setup "$current-$a"
        cm_run update "$a"
        [[ "$cm_status" -eq 100 ]] || fail "$a: exit $cm_status: $cm_err"
        [[ ! -e "$(update_comp_bash)" && ! -e "$(update_comp_zsh)" ]] || fail "$a: a completion was written"
        ! grep -q completion <<<"$cm_out" || fail "$a: stdout names a completion: $cm_out"
        ! grep -q completion "$cm_dir/calls" || fail "$a: completion call: $(cat "$cm_dir/calls")"
    done
}

t_update_quiet_silences_completion_lines() {
    update_setup "$current"
    cm_run update -q
    [[ "$cm_status" -eq 0 && -z "$cm_out" && -z "$cm_err" ]] || fail "-q: $cm_status $cm_out / $cm_err"
    [[ -s "$(update_comp_bash)" && -s "$(update_comp_zsh)" ]] || fail "-q: completions not written"
}

t_update_completion_failure_keeps_the_update_successful() {
    update_setup "$current"
    update_serve_codeo 'case "$1" in completion) exit 1 ;; esac'
    mkdir -p "$(dirname "$(update_comp_bash)")" "$(dirname "$(update_comp_zsh)")"
    printf '# old bash\n' >"$(update_comp_bash)"
    printf '#compdef old\n' >"$(update_comp_zsh)"
    cm_run update
    expect_update_whole
    [[ "$(grep -c '^codeo: note: ' "$cm_dir/err")" -eq 2 && "$(wc -l <"$cm_dir/err")" -eq 2 ]] || fail "stderr: $cm_err"
    grep -qx 'codeo: note: .*; the bash completion was not updated' "$cm_dir/err" || fail "no bash note: $cm_err"
    grep -qx 'codeo: note: .*; the zsh completion was not updated' "$cm_dir/err" || fail "no zsh note: $cm_err"
    [[ "$(cat "$(update_comp_bash)")" == "# old bash" ]] || fail "bash file changed"
    [[ "$(cat "$(update_comp_zsh)")" == "#compdef old" ]] || fail "zsh file changed"
}

t_update_completion_empty_output_is_refused() {
    update_setup "$current"
    update_serve_codeo 'case "$*" in "completion bash") echo "# bash completion stub" ;; esac'
    cm_run update
    expect_update_whole
    [[ "$(cat "$(update_comp_bash)")" == "# bash completion stub" ]] || fail "bash file missing"
    [[ ! -e "$(update_comp_zsh)" ]] || fail "zsh file written"
    [[ "$cm_err" == "codeo: note: "*"; the zsh completion was not updated" && "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "stderr: $cm_err"
}

t_update_completion_not_a_comment_is_refused() {
    update_setup "$current"
    update_serve_codeo 'case "$1" in completion) echo "oops" ;; esac'
    cm_run update
    expect_update_whole
    [[ ! -e "$(update_comp_bash)" && ! -e "$(update_comp_zsh)" ]] || fail "a completion was written"
    [[ "$(grep -c '^codeo: note: ' "$cm_dir/err")" -eq 2 ]] || fail "stderr: $cm_err"
}

t_update_completion_unwritable_directory() {
    update_setup "$current"
    mkdir -p "$cm_dir/h/.local/share"
    : >"$cm_dir/h/.local/share/bash-completion"
    cm_run update
    expect_update_whole
    [[ "$(cat "$(update_comp_zsh)")" == "#compdef codeo" ]] || fail "zsh file missing"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: note: "*"$cm_dir/h/.local/share/bash-completion/completions"*"; the bash completion was not updated" ]] ||
        fail "stderr: $cm_err"
}

t_update_completion_home_unset() {
    update_setup "$current"
    printf '#!/bin/bash\nunset HOME\nexec "%s" "%s/inst/codeo" "$@"\n' "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(grep -c "the bash and zsh completions were not updated" "$cm_dir/err")" -eq 1 && "$(grep -c "^codeo: note: " "$cm_dir/err")" -eq 2 ]] || fail "stderr: $cm_err"
    grep -q "^codeo: note: HOME is not set; the man page was not updated\$" "$cm_dir/err" || fail "no man note: $cm_err"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
}

t_update_quiet_silences_completion_notes() {
    update_setup "$current"
    update_serve_codeo 'case "$1" in completion) exit 1 ;; esac'
    cm_run update -q
    [[ "$cm_status" -eq 0 && -z "$cm_out" && -z "$cm_err" ]] || fail "-q, completion fails: $cm_status $cm_out / $cm_err"
    update_setup "$current-nohome"
    printf '#!/bin/bash\nunset HOME\nexec "%s" "%s/inst/codeo" "$@"\n' "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    cm_run update -q
    [[ "$cm_status" -eq 0 && -z "$cm_out" && -z "$cm_err" ]] || fail "-q, HOME unset: $cm_status $cm_out / $cm_err"
}

t_check_home_unset_notes_and_lists_nothing() {
    check_setup
    printf '#!/bin/bash\nunset HOME\nexec "%s" "%s/inst/codeo" "$@"\n' "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    cm_run update --check
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" == "codeo: note: HOME is not set; the bash and zsh completions would not be updated" ]] || fail "stderr: $cm_err"
    ! grep -qiE 'would|Get:' <<<"$cm_out" || fail "something listed: $cm_out"
}

t_update_non_executable_identical_script_is_installed() {
    check_setup
    chmod 644 "$cm_home/codeo-host.sh"
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "--check: exit $cm_status: $cm_err"
    grep -q '^Would get:3 codeo-host.sh ' <<<"$cm_out" || fail "--check: stdout: $cm_out"
    grep -q '^Hit:5 codeo-serve.sh$' <<<"$cm_out" || fail "--check: serve not a hit: $cm_out"
    grep -q '^Hit:8 codeo.1$' <<<"$cm_out" || fail "--check: man page not a hit: $cm_out"
    [[ ! -x "$cm_home/codeo-host.sh" ]] || fail "--check changed the mode"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q '^Get:3 codeo-host.sh ' <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q '^Hit:8 codeo.1$' <<<"$cm_out" || fail "man page not a hit: $cm_out"
    [[ -x "$cm_home/codeo-host.sh" ]] || fail "codeo-host.sh not executable after update"
    [[ "$(stat -c %a "$cm_home/codeo-host.sh")" == 755 ]] || fail "mode is not 755"
}

t_first_use_downloads_codeo_host() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    cm_run home
    grep -q "^curl --connect-timeout 10 --max-time 60 -fsSL -o $cm_home/.* https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-host.sh\$" "$cm_dir/calls" || fail "no download of codeo-host.sh"
    [[ -x "$cm_home/codeo-host.sh" ]] || fail "codeo-host.sh not installed executable"
}

t_update_usage_extra_args() { expect_usage update now; }

# expect_curl_urls <fragment>: every curl call names a URL holding <fragment> and none names /main/.
expect_curl_urls() {
    local calls
    calls=$(grep '^curl ' "$cm_dir/calls" || true)
    [[ -n "$calls" ]] || fail "no curl call"
    [[ "$(grep -vc "$1" <<<"$calls")" -eq 0 ]] || fail "a curl URL lacks $1: $calls"
    ! grep -q '/main/' <<<"$calls" || fail "a curl URL names main: $calls"
}

t_update_downloads_the_highest_release_tag() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    expect_curl_urls "/v1.0.14/"
}

t_update_version_flag_picks_a_release() {
    local v
    for v in v1.0.13 1.0.13; do
        update_setup "$current-$v"
        cm_run update --version "$v"
        [[ "$cm_status" -eq 0 ]] || fail "$v: exit $cm_status: $cm_err"
        expect_curl_urls "/v1.0.13/"
    done
}

t_update_version_older_than_the_pool_keeps_the_installed_script() {
    update_setup "$current"
    printf '#!/bin/bash\n# old serve\n' >"$cm_home/codeo-serve.sh"
    printf '#!/bin/bash\n# old pool\n' >"$cm_home/codeo-pool.sh"
    echo 404 >"$cm_dir/status_codeo-serve.sh"
    echo 404 >"$cm_dir/status_codeo-pool.sh"
    cm_run update --version v1.0.14
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" == *"codeo: codeo-serve.sh is not in v1.0.14; the installed one is kept"* ]] || fail "no serve note: $cm_err"
    [[ "$cm_err" == *"codeo: codeo-pool.sh is not in v1.0.14; the installed one is kept"* ]] || fail "no pool note: $cm_err"
    grep -q 'old serve' "$cm_home/codeo-serve.sh" || fail "serve script replaced"
    grep -q 'old pool' "$cm_home/codeo-pool.sh" || fail "pool script replaced"
    grep -q 'new codeo-container.sh' "$cm_home/codeo-container.sh" || fail "container script not replaced"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    grep -q 'codeo v.* → v' <<<"$cm_out" || fail "no version line: $cm_out"
}

t_update_version_still_dies_for_another_missing_file() {
    update_setup "$current"
    echo 404 >"$cm_dir/status_codeo-track.sh"
    local before
    before=$(update_snapshot)
    cm_run update --version v1.0.14
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"nothing changed" ]] || fail "stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "installed files changed"
}

t_update_unknown_release_refused() {
    update_setup "$current"
    local before
    before=$(update_snapshot)
    cm_run update --version v9.9.9
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == codeo:*v9.9.9* ]] || fail "stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "installed files changed"
    ! grep -q '^curl ' "$cm_dir/calls" || fail "something was fetched"
}

t_update_unreadable_releases_refused() {
    update_setup "$current"
    local before
    before=$(update_snapshot)
    CODEO_REPO_URL="$cm_dir/missing.git" cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == codeo:*"cannot read the releases"* ]] || fail "stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "installed files changed"
    update_setup "$current-nogit"
    rm -f "$cm_dir/bin/git"
    before=$(update_snapshot)
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "no git: exit $cm_status, want 1"
    [[ "$cm_err" == codeo:*git*needed* ]] || fail "no git: stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "no git: installed files changed"
}

t_update_raw_url_is_the_whole_base() {
    update_setup "$current"
    CODEO_RAW_URL=https://example.test/x/ cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q ' https://example.test/x/.devcontainer/codeo$' "$cm_dir/calls" || fail "calls: $(cat "$cm_dir/calls")"
    ! grep -q '^curl .*example.test/x//' "$cm_dir/calls" || fail "double slash in a URL"
    ! grep -q '^git ' "$cm_dir/calls" || fail "git was run"
    update_setup "$current-version"
    CODEO_RAW_URL=https://example.test/x/ cm_run update --version v1.0.13
    [[ "$cm_status" -eq 2 ]] || fail "--version with CODEO_RAW_URL: exit $cm_status, want 2"
    [[ ! -s "$cm_dir/calls" ]] || fail "calls: $(cat "$cm_dir/calls")"
}

# adopt_command: turn the installed copy of codeo (cm_dir/inst/codeo) into the command an adopting project
# renders: another codename and repository slug, the base branch unchanged (main).
adopt_command() {
    sed -e 's|kbajpai/codeo|acme/widgets|g' -e 's|^upd_codename=codeo$|upd_codename=acme|' "$cm_dir/inst/codeo" >"$cm_dir/inst/codeo.adopted"
    mv "$cm_dir/inst/codeo.adopted" "$cm_dir/inst/codeo"
    chmod 755 "$cm_dir/inst/codeo"
    grep -q '^upd_codename=acme$' "$cm_dir/inst/codeo" || fail "the adopted command is not rendered for another project"
}

# adopted_setup <name>: update_setup with an adopted command and a repository with no tag at all.
adopted_setup() {
    update_setup "$1"
    adopt_command
    git init -q --bare "$cm_dir/notags.git"
    cm_repo="$cm_dir/notags.git"
}

# expect_branch_urls: every curl call names a URL under the adopted project's base branch.
expect_branch_urls() {
    local calls
    calls=$(grep '^curl ' "$cm_dir/calls" || true)
    [[ -n "$calls" ]] || fail "no curl call"
    [[ "$(grep -vc ' https://raw.githubusercontent.com/acme/widgets/main/' <<<"$calls")" -eq 0 ]] ||
        fail "a curl URL is not under acme/widgets/main: $calls"
    ! grep -q '^git ls-remote' "$cm_dir/calls" || fail "git ls-remote ran: $(grep '^git ' "$cm_dir/calls")"
}

t_update_adopted_project_follows_its_base_branch() {
    adopted_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    expect_branch_urls
    grep -q '^Fetched 8 files' <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q 'new codeo-container.sh' "$cm_home/codeo-container.sh" || fail "container script not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    [[ -e "$(update_man)" ]] || fail "man page not installed"
}

t_update_adopted_project_ignores_its_own_tags() {
    adopted_setup "$current"
    cm_repo="$cm_dir/tagged.git"
    git init -q "$cm_dir/tagged.work" && git init -q --bare "$cm_repo"
    git -C "$cm_dir/tagged.work" -c user.name=t -c user.email=t@example.test commit -q --allow-empty -m release
    git -C "$cm_dir/tagged.work" tag v3.2.0
    git -C "$cm_dir/tagged.work" tag v3.3.0
    git -C "$cm_dir/tagged.work" push -q "$cm_repo" --tags
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    expect_branch_urls
    ! grep -q '^curl .*/v3\.' "$cm_dir/calls" || fail "a curl URL names a tag: $(cat "$cm_dir/calls")"
}

t_update_adopted_project_version_flag_refused() {
    adopted_setup "$current"
    local before
    before=$(update_snapshot)
    cm_run update --version v1.0.13
    [[ "$cm_status" -eq 2 ]] || fail "exit $cm_status, want 2"
    grep -qx "codeo: this project does not publish codeo releases; --version is for codeo's own command" "$cm_dir/err" ||
        fail "stderr: $cm_err"
    [[ ! -s "$cm_dir/calls" ]] || fail "calls: $(cat "$cm_dir/calls")"
    [[ "$(update_snapshot)" == "$before" ]] || fail "installed files changed"
}

t_update_adopted_project_without_sums_is_silent() {
    local before
    adopted_setup "$current"
    echo 404 >"$cm_dir/status_SHA256SUMS"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    adopted_setup "$current-wrong"
    update_sums
    sed -i "/  .devcontainer\/codeo-track.sh\$/ s/^[0-9a-f]\{64\}/$(printf 'e%.0s' {1..64})/" "$cm_dir/body_SHA256SUMS"
    before=$(update_snapshot)
    cm_run update
    expect_update_untouched "$before" .devcontainer/codeo-track.sh
    [[ "$cm_err" == *"does not match SHA256SUMS; nothing changed" ]] || fail "stderr: $cm_err"
}

t_check_adopted_project() {
    local before after
    check_setup
    adopt_command
    cp "$cm_dir/inst/codeo" "$cm_dir/body_codeo"
    cm_repo="$cm_dir/notags.git"
    git init -q --bare "$cm_repo"
    cm_run update --check
    [[ "$cm_status" -eq 0 ]] || fail "identical: exit $cm_status: $cm_err"
    expect_check_clean
    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
    before=$(check_listing)
    : >"$cm_dir/calls"
    cm_run update --check
    after=$(check_listing)
    [[ "$cm_status" -eq 100 ]] || fail "differs: exit $cm_status: $cm_err"
    [[ "$before" == "$after" ]] || fail "installed state changed"
    expect_check_clean
    expect_branch_urls
    ! grep -q '^mv ' "$cm_dir/calls" || fail "mv ran"
}

t_update_current_host_installs_missing_completions() {
    local old
    update_same_everything
    old=$(update_old_version)
    rm -f "$(update_comp_bash)" "$(update_comp_zsh)"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_out" == "codeo is already the newest version (v$old)."$'\ninstalling bash completion\ninstalled bash completion\ninstalling zsh completion\ninstalled zsh completion' ]] ||
        fail "stdout: $cm_out"
    rm -f "$(update_comp_bash)"
    cm_run update
    [[ "$cm_out" == "codeo is already the newest version (v$old)."$'\ninstalling bash completion\ninstalled bash completion' ]] ||
        fail "bash missing: stdout: $cm_out"
    [[ -s "$(update_comp_bash)" ]] || fail "bash completion not restored"
    cm_run update
    [[ "$cm_out" == "codeo is already the newest version (v$old)." && -z "$cm_err" ]] || fail "identical: $cm_out / $cm_err"
    rm -f "$(update_comp_bash)"
    cm_run update --check
    [[ "$cm_status" -eq 100 && "$cm_out" == "Would install bash completion"* ]] || fail "--check: $cm_status $cm_out"
    [[ ! -e "$(update_comp_bash)" ]] || fail "--check wrote a completion"
}

t_update_rewrites_a_stale_completion() {
    local good
    update_same_everything
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "first update: exit $cm_status: $cm_err"
    good=$(cat "$(update_comp_bash)")
    printf '# stale bash completion\n' >"$(update_comp_bash)"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_out" == *"codeo is already the newest version"*$'\ninstalling bash completion\ninstalled bash completion' ]] || fail "stdout: $cm_out"
    ! grep -q zsh <<<"$cm_out" || fail "an identical zsh completion was named: $cm_out"
    [[ "$(cat "$(update_comp_bash)")" == "$good" ]] || fail "bash completion not replaced"
}

t_update_usage_errors() {
    local a before
    for a in "now" "--color=pink" "--version" "--version vx" "--version 1.0" "-x"; do
        update_setup "$current"
        before=$(update_snapshot)
        # shellcheck disable=SC2086
        cm_run update $a
        [[ "$cm_status" -eq 2 ]] || fail "'$a': exit $cm_status, want 2"
        grep -q '^usage: codeo update ' "$cm_dir/err" || fail "'$a': no usage line: $cm_err"
        [[ ! -s "$cm_dir/calls" ]] || fail "'$a': made calls: $(cat "$cm_dir/calls")"
        [[ "$(update_snapshot)" == "$before" ]] || fail "'$a': installed files changed"
    done
    update_setup "$current-ok"
    cm_run update --dry-run --check -q --color=never
    [[ "$cm_status" -eq 100 ]] || fail "accepted options: exit $cm_status: $cm_err"
}

# update_keys: the eight repo paths codeo update fetches.
update_keys() {
    printf '%s\n' .devcontainer/codeo .devcontainer/codeo-container.sh .devcontainer/codeo-host.sh \
        .devcontainer/codeo-track.sh .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo.1 .sbx/codeo-sandbox.sh
}

# update_sums: serve a SHA256SUMS listing the right hash of each of the eight bodies (hashed on the host).
update_sums() {
    bash "$cm_dir/mksums.sh" >"$cm_dir/body_SHA256SUMS"
}

# expect_update_ok: update exited 0 with nothing on stderr.
expect_update_ok() {
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
}

t_update_verifies_every_download() {
    update_setup "$current"
    update_sums
    cm_run update
    expect_update_ok
    [[ "$(grep -m1 '^curl ' "$cm_dir/calls")" == *"/v1.0.14/SHA256SUMS" ]] || fail "SHA256SUMS not fetched first: $(cat "$cm_dir/calls")"
    [[ "$(grep -c '^curl ' "$cm_dir/calls")" -eq 9 ]] || fail "want nine curl calls"
}

t_update_checksum_mismatch_changes_nothing() {
    local key before
    while IFS= read -r key; do
        update_setup "$current-${key//\//_}"
        update_sums
        sed -i "/  ${key//\//\\/}\$/ s/^[0-9a-f]\{64\}/$(printf 'e%.0s' {1..64})/" "$cm_dir/body_SHA256SUMS"
        before=$(update_snapshot)
        cm_run update
        expect_update_untouched "$before" "$key"
        [[ "$cm_err" == *"does not match SHA256SUMS; nothing changed" ]] || fail "$key: stderr: $cm_err"
    done < <(update_keys)
}

t_update_sums_missing_a_file_refused() {
    local key before
    for key in .devcontainer/codeo.1 .devcontainer/codeo-track.sh; do
        update_setup "$current-${key//\//_}"
        update_sums
        grep -v "  $key\$" "$cm_dir/body_SHA256SUMS" >"$cm_dir/s" && mv "$cm_dir/s" "$cm_dir/body_SHA256SUMS"
        before=$(update_snapshot)
        cm_run update
        expect_update_untouched "$before" "$key"
        [[ "$cm_err" == *"is not listed in SHA256SUMS; nothing changed" ]] || fail "$key: stderr: $cm_err"
    done
}

t_update_no_sums_is_one_note() {
    update_setup "$current"
    echo 404 >"$cm_dir/status_SHA256SUMS"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" == "codeo: note: this release publishes no SHA256SUMS; the downloads were not verified" ]] || fail "stderr: $cm_err"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    [[ -e "$(update_man)" ]] || fail "man page not installed"
}

t_update_sums_fetch_failure_refuses() {
    local want a before i
    local -a modes=(status timeout exit6) wants=("HTTP 500" "timed out" "curl exit 6")
    for i in 0 1 2; do
        for a in update "update --check"; do
            update_setup "$current-$i-${a// /}"
            case "${modes[i]}" in
                status) echo 500 >"$cm_dir/status_SHA256SUMS" ;;
                timeout) echo 28 >"$cm_dir/exit_SHA256SUMS" ;;
                exit6) echo 6 >"$cm_dir/exit_SHA256SUMS" ;;
            esac
            before=$(update_snapshot)
            # shellcheck disable=SC2086
            cm_run $a
            want="codeo: could not fetch SHA256SUMS: ${wants[i]}; nothing changed"
            [[ "$cm_status" -eq 1 ]] || fail "$a ${modes[i]}: exit $cm_status, want 1: $cm_err"
            [[ "$cm_err" == "$want" ]] || fail "$a ${modes[i]}: stderr: $cm_err"
            [[ "$(update_snapshot)" == "$before" ]] || fail "$a ${modes[i]}: installed files changed"
            [[ -z "$(find "$cm_home" "${cm_tmp:-$cm_home}" -name '.update.*' -o -name 'codeo-check.*' 2>/dev/null)" ]] ||
                fail "$a ${modes[i]}: a temporary directory is left"
            [[ "$(grep -c '^curl ' "$cm_dir/calls")" -eq 1 ]] || fail "$a ${modes[i]}: more than the sums fetched: $(cat "$cm_dir/calls")"
        done
    done
}

t_update_raw_url_skips_the_sums() {
    local a
    update_setup "$current"
    printf '%s  .devcontainer/codeo\n' 0000000000000000000000000000000000000000000000000000000000000000 >"$cm_dir/body_SHA256SUMS"
    CODEO_RAW_URL=https://example.test/x/ cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    ! grep -q 'SHA256SUMS' "$cm_dir/calls" || fail "the sums were fetched: $(cat "$cm_dir/calls")"
    [[ "$cm_err" == "codeo: note: CODEO_RAW_URL is set; the downloads were not verified" ]] || fail "stderr: $cm_err"
    for a in -q --quiet; do
        update_setup "$current-$a"
        CODEO_RAW_URL=https://example.test/x/ cm_run update "$a"
        [[ "$cm_status" -eq 0 && -z "$cm_err" ]] || fail "$a: $cm_status: $cm_err"
    done
}

t_update_sums_formats() {
    update_setup "$current-binary"
    update_sums
    sed -i 's/  / */' "$cm_dir/body_SHA256SUMS"
    grep -q ' \*\.' "$cm_dir/body_SHA256SUMS" || fail "fixture has no binary markers"
    cm_run update
    expect_update_ok
    update_setup "$current-crlf"
    update_sums
    sed -i 's/$/\r/' "$cm_dir/body_SHA256SUMS"
    cm_run update
    expect_update_ok
}

t_update_shasum_fallback() {
    local before
    update_setup "$current-shasum"
    update_sums
    rm -f "$cm_dir/sys/sha256sum"
    printf '#!/bin/bash\necho "shasum $*" >>"%s/calls"\nshift 2\nexec "%s" "$@"\n' "$cm_dir" "$(command -v sha256sum)" >"$cm_dir/bin/shasum"
    chmod +x "$cm_dir/bin/shasum"
    cm_run update
    expect_update_ok
    grep -q '^shasum -a 256 ' "$cm_dir/calls" || fail "shasum was not used"
    update_setup "$current-neither"
    update_sums
    rm -f "$cm_dir/sys/sha256sum"
    before=$(update_snapshot)
    cm_run update
    expect_update_untouched "$before" "neither sha256sum nor shasum"
    update_setup "$current-neither-nosums"
    echo 404 >"$cm_dir/status_SHA256SUMS"
    rm -f "$cm_dir/sys/sha256sum"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "no sums, no hash tool: exit $cm_status: $cm_err"
    [[ "$cm_err" == "codeo: note: this release publishes no SHA256SUMS; the downloads were not verified" ]] || fail "stderr: $cm_err"
}

t_update_failure_at_any_mv_changes_nothing() {
    local n before
    for n in 1 2 3 4 5 6 8; do
        update_setup "$current-$n"
        echo "$n" >"$cm_dir/mv_fail_at"
        before=$(update_snapshot)
        cm_run update
        expect_update_untouched "$before" "could not be installed; nothing was changed"
        [[ "$cm_err" == "codeo: update failed: "* ]] || fail "mv $n: stderr: $cm_err"
    done
}

# An INT (or TERM) arriving right after the Nth move must roll the install back, exit 130 (143) with one
# "interrupted" line, and leave every installed file as it was.
t_update_signal_during_swap_changes_nothing() {
    local n before
    for n in 1 2 3 4 5 6 7 8; do
        update_setup "$current-$n"
        echo "$n INT" >"$cm_dir/mv_sig_at"
        before=$(update_snapshot)
        cm_run update
        [[ "$cm_status" -eq 130 ]] || fail "INT after mv $n: exit $cm_status, want 130: $cm_err"
        [[ "$cm_err" == "codeo: interrupted; nothing was changed" ]] || fail "INT after mv $n: stderr: $cm_err"
        [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "INT after mv $n: stderr is not one line"
        [[ "$(update_snapshot)" == "$before" ]] || fail "INT after mv $n: installed files changed"
        [[ -z "$(find "$cm_home" -mindepth 1 \( -name '.update.*' -o -name '*.part' \))" ]] || fail "INT after mv $n: leftovers"
        [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "INT after mv $n: inst holds more than codeo"
    done
    update_setup "$current-term"
    echo "3 TERM" >"$cm_dir/mv_sig_at"
    before=$(update_snapshot)
    cm_run update
    [[ "$cm_status" -eq 143 ]] || fail "TERM: exit $cm_status, want 143: $cm_err"
    [[ "$cm_err" == "codeo: interrupted; nothing was changed" ]] || fail "TERM: stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "TERM: installed files changed"
}

# A Ctrl-C that kills the mv itself (status 130, 143 for TERM) is an interrupt too: roll back, exit with the signal.
t_update_interrupt_inside_mv_changes_nothing() {
    local n before
    for n in 1 2 3 4 5 6 7 8; do
        update_setup "$current-$n"
        echo "$n" >"$cm_dir/mv_int_at"
        before=$(update_snapshot)
        cm_run update
        [[ "$cm_status" -eq 130 ]] || fail "INT in mv $n: exit $cm_status, want 130: $cm_err"
        [[ "$cm_err" == "codeo: interrupted; nothing was changed" ]] || fail "INT in mv $n: stderr: $cm_err"
        [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "INT in mv $n: stderr is not one line"
        [[ "$(update_snapshot)" == "$before" ]] || fail "INT in mv $n: installed files changed"
        [[ -z "$(find "$cm_home" -mindepth 1 \( -name '.update.*' -o -name '*.part' \))" ]] || fail "INT in mv $n: leftovers"
        [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "INT in mv $n: inst holds more than codeo"
    done
    update_setup "$current-term"
    echo "3 TERM" >"$cm_dir/mv_int_at"
    before=$(update_snapshot)
    cm_run update
    [[ "$cm_status" -eq 143 ]] || fail "TERM in mv: exit $cm_status, want 143: $cm_err"
    [[ "$cm_err" == "codeo: interrupted; nothing was changed" ]] || fail "TERM in mv: stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "TERM in mv: installed files changed"
}

t_update_rollback_failure_names_files() {
    update_setup "$current"
    echo "3 4" >"$cm_dir/mv_fail_at"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == "codeo: update failed part-way: codeo-sandbox.sh is new, codeo-container.sh, codeo-host.sh, codeo-track.sh, codeo-serve.sh, codeo-pool.sh, codeo.1, codeo are still old; run codeo update again to finish" ]] ||
        fail "stderr: $cm_err"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "stderr is not one line"
    [[ -z "$(find "$cm_home" -name '.update.*')" ]] || fail "temp directory left"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo"
}

# One file moved and one left: the lists say "is" on both sides.
t_update_rollback_failure_one_each() {
    update_same_everything
    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
    update_codeo_body 9.9.9 >"$cm_dir/body_codeo"
    echo "2 3" >"$cm_dir/mv_fail_at"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    [[ "$cm_err" == "codeo: update failed part-way: codeo-container.sh is new, codeo is still old; run codeo update again to finish" ]] ||
        fail "stderr: $cm_err"
}

t_relative_overrides_made_absolute() {
    cm_setup "$current"
    mkdir -p "$cm_dir/w"
    cd "$cm_dir/w"
    CODEO_CONTEXT=./ctx CODEO_SBX_IMAGE=pin cm_run home
    cd "$repo"
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local e
    e=$(cat "$cm_dir/env" 2>/dev/null || true)
    case $e in
        "ctx=$cm_dir/w/./ctx img=$cm_dir/w/pin "* | "ctx=$cm_dir/w/ctx img=$cm_dir/w/pin "*) ;;
        *) fail "env is '$e'" ;;
    esac
    cm_setup "$current-2"
    CODEO_SBX=mysbx cm_run home
    e=$(cat "$cm_dir/env" 2>/dev/null || true)
    [[ "$e" == *" sbx=mysbx" ]] || fail "bare CODEO_SBX changed: '$e'"
    mkdir -p "$cm_dir/w"
    cd "$cm_dir/w"
    CODEO_SBX=./mysbx cm_run home
    cd "$repo"
    e=$(cat "$cm_dir/env" 2>/dev/null || true)
    case $e in
        *" sbx=$cm_dir/w/./mysbx" | *" sbx=$cm_dir/w/mysbx") ;;
        *) fail "relative CODEO_SBX not made absolute: '$e'" ;;
    esac
}

# home_untouched: nothing but .git is in the ~/codeo checkout of the collision case.
home_untouched() {
    local extra
    extra=$(ls -A "$cm_dir/h/codeo" | grep -vxF .git || true)
    [[ -z "$extra" ]] || fail "$1 wrote into ~/codeo: $extra"
}

t_home_checkout_collision() {
    cm_setup "$current"
    mkdir -p "$cm_dir/h/codeo/.git"
    cm_nohome=1 cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "list: exit $cm_status, want 1"
    [[ "$cm_err" == "codeo: ~/codeo is a git checkout; set CODEO_HOME to the directory codeo should keep its files in" ]] ||
        fail "list: stderr is '$cm_err'"
    home_untouched list
    [[ ! -s "$cm_dir/calls" ]] || fail "list made calls: $(cat "$cm_dir/calls")"
    cm_nohome=1 cm_run issue 5
    [[ "$cm_status" -eq 1 ]] || fail "issue: exit $cm_status, want 1"
    [[ "$cm_err" == "codeo: ~/codeo is a git checkout; set CODEO_HOME to the directory codeo should keep its files in" ]] ||
        fail "issue: stderr is '$cm_err'"
    home_untouched issue
    expect_no_script
    cm_nohome=1 cm_run issue 5 --container
    [[ "$cm_status" -eq 1 ]] || fail "issue --container: exit $cm_status, want 1"
    [[ "$cm_err" == "codeo: ~/codeo is a git checkout; set CODEO_HOME to the directory codeo should keep its files in" ]] ||
        fail "issue --container: stderr is '$cm_err'"
    expect_no_script
    cm_nohome=1 cm_run issue 5 --sandbox --rebuild
    [[ "$cm_status" -eq 2 ]] || fail "issue --sandbox --rebuild: exit $cm_status, want 2"
    grep -q '^usage:' "$cm_dir/err" || fail "issue --sandbox --rebuild: no usage"
    [[ "$(tail -n 1 "$cm_dir/err")" == "codeo: --rebuild applies only to a container, and the kind here is a sandbox" ]] ||
        fail "issue --sandbox --rebuild: last line is '$(tail -n 1 "$cm_dir/err")'"
    cm_nohome=1 cm_run issue 5 --rebuild
    [[ "$cm_status" -eq 1 ]] || fail "issue --rebuild: exit $cm_status, want 1"
    [[ "$cm_err" == "codeo: ~/codeo is a git checkout; set CODEO_HOME to the directory codeo should keep its files in" ]] ||
        fail "issue --rebuild: stderr is '$cm_err'"
    expect_no_script
    cm_nohome=1 cm_run default sandbox
    [[ "$cm_status" -eq 1 ]] || fail "default: exit $cm_status, want 1"
    home_untouched default
    cm_nohome=1 cm_run default bogus
    [[ "$cm_status" -eq 2 ]] || fail "default bogus: exit $cm_status, want 2"
    grep -q "^usage:" "$cm_dir/err" || fail "default bogus: no usage"
    home_untouched "default bogus"
    cm_nohome=1 cm_run help
    [[ "$cm_status" -eq 0 ]] || fail "help: exit $cm_status, want 0"
    cm_nohome=1 cm_run rm 5 --bogus
    [[ "$cm_status" -eq 2 ]] || fail "rm --bogus: exit $cm_status, want 2"
    grep -q '^usage:' "$cm_dir/err" || fail "rm --bogus: no usage"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "with CODEO_HOME: exit $cm_status, err: $cm_err"
}

t_home_checkout_collision_stops_go_and_sandbox_done() {
    local want="~/codeo is a git checkout; set CODEO_HOME to the directory codeo should keep its files in" c acted
    local -a cmds=("go 5" "shell 5 --sandbox" "update" "open 5 --sandbox" "rm 5 --sandbox" "done 5 --sandbox")
    for c in "${cmds[@]}"; do
        done_setup "$current"
        mkdir -p "$cm_dir/h/codeo/.git"
        # shellcheck disable=SC2086
        cm_nohome=1 done_run $c
        [[ "$cm_status" -eq 1 ]] || fail "$c: exit $cm_status, want 1, err: $cm_err"
        [[ "$cm_err" == *"$want" ]] || fail "$c: stderr is '$cm_err'"
        home_untouched "$c"
        expect_no_script
        acted=$(grep -cE '^(docker (rm|run|start|stop)|sbx (rm|run))' "$cm_dir/calls" || true)
        [[ "$acted" -eq 0 ]] || fail "$c: acted: $(cat "$cm_dir/calls")"
    done
}

t_home_checkout_collision_git_file() {
    cm_setup "$current"
    mkdir -p "$cm_dir/h/codeo"
    echo "gitdir: elsewhere" >"$cm_dir/h/codeo/.git"
    cm_nohome=1 cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "list: exit $cm_status, want 1"
    [[ "$cm_err" == "codeo: ~/codeo is a git checkout; set CODEO_HOME to the directory codeo should keep its files in" ]] ||
        fail "list: stderr is '$cm_err'"
    home_untouched list
    cm_nohome=1 cm_run default sandbox
    [[ "$cm_status" -eq 1 ]] || fail "default: exit $cm_status, want 1"
    home_untouched default
    cm_nohome=1 cm_run default bogus
    [[ "$cm_status" -eq 2 ]] || fail "default bogus: exit $cm_status, want 2"
    grep -q '^usage:' "$cm_dir/err" || fail "default bogus: no usage"
    home_untouched "default bogus"
}

t_default_mkdir_failure_is_one_line() {
    cm_setup "$current"
    : >"$cm_dir/file"
    cm_home="$cm_dir/file/sub"
    cm_run default sandbox
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == "codeo: could not create $cm_home" ]] || fail "stderr is '$cm_err'"
}

t_relative_codeo_home() {
    cm_setup "$current"
    cd "$cm_dir"
    cm_status=0
    env -i HOME="$cm_dir/h" CODEO_HOME=home PATH="$cm_dir/bin:$cm_dir/sys" \
        "$bash_abs" "$script" home >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    cd "$repo"
    cm_err=$(cat "$cm_dir/err")
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh home pwd=$cm_home"
}

t_relative_codeo_home_rm() {
    cm_setup "$current"
    cd "$cm_dir"
    cm_status=0
    env -i HOME="$cm_dir/h" CODEO_HOME=home PATH="$cm_dir/bin:$cm_dir/sys" \
        "$bash_abs" "$script" rm 5 --sandbox >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    cd "$repo"
    cm_err=$(cat "$cm_dir/err")
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh end 5 pwd=$cm_home"
    [[ "$cm_err" != *mktemp* ]] || fail "stderr names mktemp: $cm_err"
    [[ "$cm_err" != *home/home* ]] || fail "stderr names home/home: $cm_err"
}

t_home_unset() {
    cm_setup "$current"
    cm_status=0
    env -i PATH="$cm_dir/bin:$cm_dir/sys" "$bash_abs" "$script" help >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    [[ "$cm_status" -eq 0 ]] || fail "help with HOME unset: exit $cm_status, err: $(cat "$cm_dir/err")"
    grep -q 'export PATH=' "$cm_dir/out" || fail "help lacks the PATH line"
    cm_status=0
    env -i PATH="$cm_dir/bin:$cm_dir/sys" "$bash_abs" "$script" home >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    cm_err=$(cat "$cm_dir/err")
    [[ "$cm_status" -eq 1 && "$cm_err" == "codeo: set CODEO_HOME or HOME" ]] || fail "home: $cm_status $cm_err"
    [[ ! -s "$cm_dir/calls" ]] || fail "made calls: $(cat "$cm_dir/calls")"
}

t_home_dir_uncreatable() {
    cm_setup "$current"
    : >"$cm_dir/afile"
    cm_home="$cm_dir/afile/sub"
    cm_run home
    [[ "$cm_status" -eq 1 && "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: could not create $cm_home" ]] ||
        fail "$cm_status $cm_err"
    [[ ! -s "$cm_dir/calls" ]] || fail "made calls: $(cat "$cm_dir/calls")"
}

t_rebuild_saved_sandbox_usage() {
    cm_setup "$current"
    echo sandbox >"$cm_home/default"
    cm_run issue 5 fix/x --rebuild
    [[ "$cm_status" -eq 2 ]] || fail "exit $cm_status, want 2"
    grep -q '^usage:' "$cm_dir/err" || fail "no usage: line"
    grep -q '^codeo: --rebuild applies only to a container' "$cm_dir/err" || fail "no reason: $cm_err"
    [[ ! -s "$cm_dir/calls" ]] || fail "made calls: $(cat "$cm_dir/calls")"
}

t_shell_home_sandbox_usage() { expect_usage shell home --sandbox; }

t_update_through_symlink() {
    update_setup "$current"
    ln -s "$cm_dir/inst/codeo" "$cm_dir/link"
    cm_script="$cm_dir/link"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -L "$cm_dir/link" ]] || fail "symlink replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "target not replaced"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo"
}

# bsd_readlink: a readlink that refuses -f, as on macOS before 12.3; anything else goes to the real one.
bsd_readlink() {
    cat >"$cm_dir/bin/readlink" <<EOF
#!/bin/bash
if [[ "\$1" == -f ]]; then
    echo "readlink: illegal option -- f" >&2
    exit 1
fi
exec "$cm_dir/sys/readlink" "\$@"
EOF
    chmod +x "$cm_dir/bin/readlink"
}

t_update_through_symlink_without_readlink_f() {
    update_setup "$current"
    bsd_readlink
    ln -s "$cm_dir/inst/codeo" "$cm_dir/link"
    cm_script="$cm_dir/link"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -L "$cm_dir/link" ]] || fail "symlink replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "target not replaced"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo"
}

t_update_through_relative_symlink_chain() {
    update_setup "$current"
    bsd_readlink
    mkdir "$cm_dir/a"
    ln -s ../inst/codeo "$cm_dir/a/link"
    ln -s a/link "$cm_dir/link2"
    cm_script="$cm_dir/link2"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -L "$cm_dir/link2" && -L "$cm_dir/a/link" ]] || fail "a symlink was replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "target not replaced"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo"
}

t_update_run_by_bare_name() {
    update_setup "$current"
    bsd_readlink
    cm_cwd="$cm_dir/inst"
    cm_script=codeo
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo"
}

# CDPATH must not leak into the path resolution: with CDPATH=.: a cd to a relative "inst" prints the directory.
t_update_with_cdpath_set() {
    update_setup "$current"
    bsd_readlink
    cm_cwd="$cm_dir"
    cm_script=inst/codeo
    CM_CDPATH=.:
    cm_run update
    CM_CDPATH=
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo"
}

t_codeo_has_no_readlink_f() {
    local f hit
    for f in "$script" "$(repo_root)/templates/containers/.devcontainer/codeo"; do
        hit=$(grep -vE '^[[:space:]]*#' "$f" | grep -nF 'readlink -f') || hit=''
        [[ -z "$hit" ]] || fail "$f uses readlink -f: $hit"
    done
}

t_rm_pr_head_delivered() {
    cm_setup "$current"
    rm_stubs
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    touch "$cm_dir/rev_pr_covered"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-5' "$cm_dir/calls" || fail "not removed"
    grep -qF 'fetch origin +refs/pull/*/head:refs/remotes/origin/pr/*' "$cm_dir/calls" || fail "no pull-request head fetch"
}

t_rm_pr_head_detached_delivered() {
    cm_setup "$current"
    rm_stubs
    : >"$cm_dir/g_branch"
    printf '  origin/pr/7\n' >"$cm_dir/g_branch_r_pr"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-5' "$cm_dir/calls" || fail "not removed"
}

t_rm_pr_fetch_fails() {
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/prfetch_fail"
    cm_run rm 5 --container
    expect_refused 'could not check'
    grep -q '^docker stop codeo-alice-5' "$cm_dir/calls" || fail "started container not stopped"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/prfetch_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "--force: exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-5' "$cm_dir/calls" || fail "--force: not removed"
}

t_rm_commits_under_no_ref_refuse() {
    cm_setup "$current"
    rm_stubs
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5 --container
    expect_refused abc1234
    grep -qF 'refs/pull/' "$cm_dir/calls" || fail "pull-request head fetch not made"
}

t_rm_volume_failure_says_container_removed() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/vol_fail"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    grep -qF 'removed container codeo-alice-5 but could not remove volume codeo-alice-5' <<<"$cm_err" || fail "stderr: $cm_err"
}

t_rm_container_not_found_force() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/gone" "$cm_dir/start_fail" "$cm_dir/rm_fail" "$cm_dir/vol_gone" "$cm_dir/rmi_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == "codeo: nothing named codeo-alice-5 to remove" ]] || fail "stderr: $cm_err"
    ! grep -q 'removed container' <<<"$cm_out$cm_err" || fail "says removed container: $cm_out $cm_err"
}

t_rm_force_listing_fails() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/ps_fail" "$cm_dir/start_fail" "$cm_dir/inspect_fail" "$cm_dir/rm_fail" "$cm_dir/vol_gone" "$cm_dir/rmi_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == "codeo: could not remove container codeo-alice-5" ]] || fail "stderr: $cm_err"
    ! grep -q 'nothing named' <<<"$cm_out$cm_err" || fail "says nothing named: $cm_out $cm_err"
    ! grep -q 'removed container' <<<"$cm_out$cm_err" || fail "says removed container: $cm_out $cm_err"
}

t_rm_force_volume_only() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/gone" "$cm_dir/start_fail" "$cm_dir/rm_fail" "$cm_dir/rmi_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker volume rm codeo-alice-5' "$cm_dir/calls" || fail "volume kept"
    grep -qF 'removed volume codeo-alice-5' <<<"$cm_out" || fail "stdout: $cm_out"
    ! grep -q 'removed container' <<<"$cm_out" || fail "says removed container: $cm_out"
}

t_rm_bind_mount_keeps_volume() {
    cm_setup "$current"
    rm_stubs
    printf 'bind \n' >"$cm_dir/mounts"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker rm -f codeo-alice-5' "$cm_dir/calls" || fail "container kept"
    grep -q '^docker rmi' "$cm_dir/calls" || fail "image kept"
    ! grep -q '^docker volume rm' "$cm_dir/calls" || fail "volume removed"
    grep -qF 'docker volume rm codeo-alice-5' <<<"$cm_out" || fail "stdout: $cm_out"
}

t_rm_bind_mount_force() {
    cm_setup "$current"
    rm_stubs
    printf 'bind \n' >"$cm_dir/mounts"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker volume rm codeo-alice-5' "$cm_dir/calls" || fail "volume kept"
    grep -qF 'not checked' <<<"$cm_out" || fail "no not-checked note: $cm_out"
}

t_rm_inspect_fails() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/inspect_fail"
    cm_run rm 5 --container
    expect_refused 'could not check'
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/inspect_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "--force: exit $cm_status, err: $cm_err"
    grep -q '^docker volume rm codeo-alice-5' "$cm_dir/calls" || fail "--force: volume kept"
}

t_rm_inspect_fails_no_restart() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/inspect_fail"
    cm_run rm 5
    expect_refused 'could not check what /workspaces of codeo-alice-5 mounts'
    ! grep -q '^docker restart' "$cm_dir/calls" || fail "restarted: $(tr '\n' '|' <"$cm_dir/calls")"
    ! grep -q '^docker stop' "$cm_dir/calls" || fail "stopped: $(tr '\n' '|' <"$cm_dir/calls")"
    cm_setup "$current-2"
    rm_stubs
    touch "$cm_dir/inspect_fail"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 0 ]] || fail "--force: exit $cm_status, err: $cm_err"
    grep -q '^docker restart codeo-alice-5' "$cm_dir/calls" || fail "--force: no restart"
    grep -q '^docker rm -f codeo-alice-5' "$cm_dir/calls" || fail "--force: not removed"
    grep -qF -- '--force: could not check what /workspaces of codeo-alice-5 mounts; removing the volume anyway' <<<"$cm_out" || fail "--force: stdout: $cm_out"
}

t_rm_inspect_fails_stops_started_container() {
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/inspect_fail"
    cm_run rm 5
    expect_refused 'could not check what /workspaces of codeo-alice-5 mounts'
    grep -q '^docker start codeo-alice-5' "$cm_dir/calls" || fail "not started: $(tr '\n' '|' <"$cm_dir/calls")"
    grep -q '^docker stop codeo-alice-5' "$cm_dir/calls" || fail "no docker stop: $(tr '\n' '|' <"$cm_dir/calls")"
    ! grep -q '^docker restart' "$cm_dir/calls" || fail "restarted: $(tr '\n' '|' <"$cm_dir/calls")"
    cm_setup "$current-2"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/inspect_fail"
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5
    expect_refused 'holds work that exists only there'
    grep -q '^docker stop codeo-alice-5' "$cm_dir/calls" || fail "dirty: no docker stop: $(tr '\n' '|' <"$cm_dir/calls")"
    cm_setup "$current-4"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/inspect_fail"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 0 ]] || fail "--force: exit $cm_status, err: $cm_err"
    ! grep -q '^docker stop' "$cm_dir/calls" || fail "--force: stopped: $(tr '\n' '|' <"$cm_dir/calls")"
}

t_rm_reports_a_failed_stop() {
    local line='codeo: could not stop codeo-alice-5 again; it is left running'
    # the check cannot run, the stop fails
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/prfetch_fail" "$cm_dir/stop_fail"
    cm_run rm 5 --container
    expect_refused 'could not check'
    grep -q '^docker stop codeo-alice-5' "$cm_dir/calls" || fail "cannot-check: no docker stop"
    [[ $(head -n 1 <<<"$cm_err") == "$line" ]] || fail "cannot-check: first stderr line: $cm_err"
    [[ -z "$cm_out" ]] || fail "cannot-check: stdout: $cm_out"
    # a dirty read, the stop fails
    cm_setup "$current-2"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/inspect_fail" "$cm_dir/stop_fail"
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5
    expect_refused 'holds work that exists only there'
    [[ $(head -n 1 <<<"$cm_err") == "$line" ]] || fail "dirty: first stderr line: $cm_err"
    # the stop succeeds: no line
    cm_setup "$current-3"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/prfetch_fail"
    cm_run rm 5 --container
    expect_refused 'could not check'
    ! grep -qF 'could not stop' <<<"$cm_err" || fail "stop ok: $cm_err"
    # a running container is never stopped, so nothing to report
    cm_setup "$current-4"
    rm_stubs
    touch "$cm_dir/prfetch_fail" "$cm_dir/stop_fail"
    cm_run rm 5 --container
    expect_refused 'could not check'
    ! grep -q '^docker stop' "$cm_dir/calls" || fail "running: stopped"
    ! grep -qF 'could not stop' <<<"$cm_err" || fail "running: $cm_err"
}

t_rm_force_does_not_report_a_failed_stop() {
    # the check cannot run, the stop fails, --force removes anyway
    cm_setup "$current"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/prfetch_fail" "$cm_dir/stop_fail"
    cm_run rm 5 --force --container
    [[ "$cm_status" -eq 0 ]] || fail "cannot-check: exit $cm_status, err: $cm_err"
    grep -q '^docker stop codeo-alice-5' "$cm_dir/calls" || fail "cannot-check: stop no longer called"
    grep -q '^docker rm -f codeo-alice-5' "$cm_dir/calls" || fail "cannot-check: not removed"
    ! grep -qF 'could not stop' <<<"$cm_err" || fail "cannot-check: $cm_err"
    grep -qF -- '--force: could not check codeo-alice-5 for unsaved work; removing anyway' <<<"$cm_out" || fail "cannot-check: stdout: $cm_out"
    # a dirty read, the stop fails, --force removes anyway
    cm_setup "$current-2"
    rm_stubs
    echo exited >"$cm_dir/dstate"
    touch "$cm_dir/stop_fail"
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 0 ]] || fail "dirty: exit $cm_status, err: $cm_err"
    grep -q '^docker stop codeo-alice-5' "$cm_dir/calls" || fail "dirty: stop no longer called"
    grep -q '^docker rm -f codeo-alice-5' "$cm_dir/calls" || fail "dirty: not removed"
    ! grep -qF 'could not stop' <<<"$cm_err" || fail "dirty: $cm_err"
}

t_codeo_sbx_honoured() {
    cm_setup "$current"
    mkdir -p "$cm_dir/alt"
    rm -f "$cm_dir/bin/sbx"
    cat >"$cm_dir/alt/mysbx" <<'STUB'
#!/bin/bash
d=${0%/alt/*}
echo "mysbx $*" >>"$d/calls"
printf 'NAME AGENT STATUS\ncodeo-5 claude running\n'
STUB
    chmod +x "$cm_dir/alt/mysbx"
    CODEO_SBX="$cm_dir/alt/mysbx" cm_run shell 5
    [[ "$cm_status" -eq 0 ]] || fail "shell: exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
    grep -qx 'mysbx ls' "$cm_dir/calls" || fail "CODEO_SBX not used by host_kinds"
    : >"$cm_dir/calls"
    CODEO_SBX="$cm_dir/alt/mysbx" cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "list: exit $cm_status, err: $cm_err"
    grep -q '^#5  sandbox' <<<"$cm_out" || fail "list lacks the sandbox: $cm_out"
    grep -qx 'mysbx ls' "$cm_dir/calls" || fail "CODEO_SBX not used by list"
}

t_issue_lookup_invalid_branch() {
    cm_setup "$current"
    printf 'feat/a b\n' >"$cm_dir/branches"
    printf 'feat/a b\n' >"$cm_dir/has"
    cm_run issue 5
    [[ "$cm_status" -eq 1 && "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "$cm_status $cm_err"
    grep -qF 'is not a name codeo accepts; pass a branch: codeo issue 5 <branch>' <<<"$cm_err" || fail "stderr: $cm_err"
    expect_no_script
}

t_issue_yes_passthrough() {
    cm_setup "$current"
    cm_run issue 152 b --yes
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh issue 152 b --yes pwd=$cm_home"
    cm_setup "$current-2"
    cm_run issue 152 b --rebuild --yes --container
    expect_call "codeo-container.sh issue 152 b --rebuild --yes pwd=$cm_home"
    cm_setup "$current-3"
    cm_run issue 152 --sandbox b --yes
    expect_call "codeo-sandbox.sh issue 152 b --yes pwd=$cm_home"
}

t_yes_refused_elsewhere() {
    expect_usage home --yes
    expect_usage shell 5 --yes
    expect_usage open 5 --yes
    expect_usage list --yes
    expect_usage rm 5 --yes
    expect_usage default --yes
    expect_usage update --yes
}

t_usage_and_help_list_yes() {
    cm_setup "$current"
    cm_run issue --help
    grep -qF 'issue <N> [<branch>] [--rebuild] [--container|--sandbox] [--yes]' <<<"$cm_out" || fail "help lacks --yes: $cm_out"
    cm_run issue
    expect_short_usage "$cm_err" "codeo issue <N> [<branch>] [--rebuild] [--container|--sandbox] [--yes] [--override <words>]"
}

t_version_flags_print_the_constant() {
    cm_setup "$current"
    local f want
    want=$(jq -r .version "$repo/.claude-plugin/plugin.json")
    for f in --version -v; do
        cm_run "$f"
        [[ "$cm_status" -eq 0 ]] || fail "$f: exit $cm_status, want 0"
        [[ "$cm_out" == "codeo $want" ]] || fail "$f: stdout '$cm_out', want 'codeo $want'"
        [[ -z "$cm_err" ]] || fail "$f: stderr '$cm_err', want empty"
        [[ ! -s "$cm_dir/calls" ]] || fail "$f: made calls: $(cat "$cm_dir/calls")"
    done
}

t_version_equals_plugin_json() {
    local want got f
    want=$(jq -r .version "$repo/.claude-plugin/plugin.json")
    for f in .devcontainer/codeo templates/containers/.devcontainer/codeo; do
        got=$(sed -n 's/^CODEO_VERSION=//p' "$repo/$f")
        [[ "$got" == "$want" ]] || fail "$f: CODEO_VERSION is '$got', plugin.json says '$want'"
    done
}

t_version_extra_args_usage() {
    expect_usage --version x
    expect_usage -v x
}

t_help_and_usage_list_version() {
    cm_setup "$current"
    cm_run help
    grep -qF -- '--version, -v' <<<"$cm_out" || fail "help lacks --version: $cm_out"
    cm_run
    expect_short_usage "$cm_err"
}

# cm_keychain: the login keychain file in the scratch HOME.
cm_keychain() {
    mkdir -p "$cm_dir/h/Library/Keychains"
    : >"$cm_dir/h/Library/Keychains/login.keychain-db"
}

# cm_clone <dir> <role>: a clone whose role.sh prints <role>.
cm_clone() {
    mkdir -p "$1/.devcontainer/scripts"
    printf '#!/bin/bash\necho %s\n' "$2" >"$1/.devcontainer/scripts/role.sh"
}

t_keychain_locked_stops_before_any_call() {
    cm_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    echo 36 >"$cm_dir/security_status"
    cm_run done 5
    [[ $cm_status -eq 1 ]] || fail "status $cm_status"
    local want="codeo: the login keychain is locked, and claude and docker read it; unlock it, then run this again: security -v unlock-keychain ~/Library/Keychains/login.keychain-db"
    [[ "$cm_err" == "$want" ]] || fail "stderr: $cm_err"
    [[ "$(cat "$cm_dir/calls")" == "security show-keychain-info $cm_dir/h/Library/Keychains/login.keychain-db" ]] ||
        fail "calls: $(cat "$cm_dir/calls")"
}

t_home_go_and_done_refuse_on_a_worker() {
    cm_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    printf 'name=w1\n' >"$cm_home/serve.conf"
    local c
    for c in "home" "home --rebuild" "go 5" "done 5"; do
        # shellcheck disable=SC2086
        cm_run $c
        [[ $cm_status -eq 1 ]] || fail "$c: status $cm_status"
        local want="codeo: ${c%% *}: this host is a worker (w1); run codeo ${c%% *} on the controller"
        [[ "$cm_err" == "$want" ]] || fail "$c: stderr: $cm_err"
        [[ -z "$cm_out" ]] || fail "$c: stdout: $cm_out"
    done
    expect_no_script
    [[ ! -s "$cm_dir/calls" ]] || fail "calls: $(cat "$cm_dir/calls")"
    printf 'role=worker\n' >"$cm_home/serve.conf"
    cm_run done 5
    [[ "$cm_err" == "codeo: done: this host is a worker (unnamed); run codeo done on the controller" ]] || fail "unnamed: $cm_err"
}

t_home_go_and_done_go_on_on_a_controller_and_an_unconfigured_host() {
    cm_setup "$current"
    printf 'kind=installed\nname=local\n' >"$cm_home/serve.conf"
    cm_run home
    [[ $cm_status -eq 0 ]] || fail "controller home: $cm_status: $cm_err"
    expect_call "codeo-container.sh home pwd=$cm_home"
    cm_run go 5
    if grep -q 'this host is a worker' <<<"$cm_err"; then fail "controller go refused: $cm_err"; fi
    cm_run done 5
    if grep -q 'this host is a worker' <<<"$cm_err"; then fail "controller done refused: $cm_err"; fi
    cm_setup "$current-u"
    cm_run home
    [[ $cm_status -eq 0 ]] || fail "unconfigured home: $cm_status: $cm_err"
    cm_run done 5
    if grep -q 'this host is a worker' <<<"$cm_err"; then fail "unconfigured done refused: $cm_err"; fi
}

t_a_worker_still_runs_issue_shell_and_rm() {
    cm_setup "$current"
    printf 'name=w1\n' >"$cm_home/serve.conf"
    local c
    for c in "issue 5" "shell 5" "rm 5"; do
        # shellcheck disable=SC2086
        cm_run $c
        if grep -q 'this host is a worker' <<<"$cm_err"; then fail "$c refused: $cm_err"; fi
    done
}

t_serve_home_beats_codeo_home_for_the_role() {
    cm_setup "$current"
    mkdir -p "$cm_dir/sh"
    printf 'name=w1\n' >"$cm_dir/sh/serve.conf"
    CODEO_SERVE_HOME="$cm_dir/sh" cm_run home
    [[ $cm_status -eq 1 ]] || fail "status $cm_status"
    [[ "$cm_err" == "codeo: home: this host is a worker (w1); run codeo home on the controller" ]] || fail "stderr: $cm_err"
    expect_no_script
}

t_keychain_unlocked_goes_on() {
    cm_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    cm_clone "$cm_dir/clone" stray
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run done 5
    if grep -q "keychain is locked" <<<"$cm_err"; then fail "keychain line present: $cm_err"; fi
    grep -qF "is not a codeo home checkout" <<<"$cm_err" || fail "no home_clone message: $cm_err"
    grep -qxF "security show-keychain-info $cm_dir/h/Library/Keychains/login.keychain-db" "$cm_dir/calls" || fail "security not called: $(cat "$cm_dir/calls")"
}

t_keychain_skipped_off_macos() {
    cm_setup "$current"
    echo Linux >"$cm_dir/uname_out"
    cm_clone "$cm_dir/clone" stray
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run go 5
    if grep -q '^security' "$cm_dir/calls"; then fail "security called"; fi
    grep -qF "is not a codeo home checkout" <<<"$cm_err" || fail "did not carry on to the home check: $cm_err"
}

t_home_clone_refuses_a_non_home_checkout() {
    cm_setup "$current"
    cm_clone "$cm_dir/clone" stray
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run go 5
    [[ $cm_status -eq 1 ]] || fail "status $cm_status"
    [[ "$cm_err" == "codeo: go: home: $cm_dir/clone is not a codeo home checkout (its role is stray); run this in your codeo-home clone or set CODEO_HOME_CLONE" ]] ||
        fail "stderr: $cm_err"
}

t_home_clone_env_wins_over_cwd() {
    cm_setup "$current"
    cm_clone "$cm_dir/clone" home
    cm_clone "$cm_dir/cwd" stray
    pushd "$cm_dir/cwd" >/dev/null
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run go 5
    popd >/dev/null
    if grep -q "not a codeo home checkout" <<<"$cm_err"; then fail "env clone refused: $cm_err"; fi
    pushd "$cm_dir/cwd" >/dev/null
    cm_run go 5
    popd >/dev/null
    grep -qF "$cm_dir/cwd is not a codeo home checkout (its role is stray)" <<<"$cm_err" || fail "cwd not used: $cm_err"
}

t_bad_arguments_are_usage_before_the_keychain() {
    cm_setup "$current"
    echo Darwin >"$cm_dir/uname_out"
    local a
    for a in "go x" "done" "go 5 --force" "done 5 --yes"; do
        # shellcheck disable=SC2086
        cm_run $a
        [[ $cm_status -eq 2 ]] || fail "$a: status $cm_status"
    done
    [[ ! -s "$cm_dir/calls" ]] || fail "calls: $(cat "$cm_dir/calls")"
}

t_usage_and_help_list_go_and_done() {
    cm_setup "$current"
    cm_run go --help
    grep -q 'codeo go <N>' <<<"$cm_out" || fail "help go: $cm_out"
    cm_run done --help
    grep -q 'codeo done <N>' <<<"$cm_out" || fail "help done: $cm_out"
    cm_run help
    { grep -qF "start the issue and open its container" <<<"$cm_out" && grep -qF "prove the issue finished and remove its container or sandbox" <<<"$cm_out"; } || fail "help text: $cm_out"
    cm_run
    expect_short_usage "$cm_err"
}

# rm_stubs_152: rm_stubs for issue 152 (the stub names codeo-alice-5).
rm_stubs_152() {
    rm_stubs
    sed -i 's/codeo-alice-5/codeo-alice-152/g' "$cm_dir/bin/docker"
    echo "volume codeo-alice-152" >"$cm_dir/mounts"
}

t_rm_container_marks() {
    cm_setup "$current"
    rm_stubs_152
    cm_run rm 152
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local want=$'mark 152 container codeo-alice-152 removed\nmark 152 volume codeo-alice-152 removed\nmark 152 image codeo-dev:codeo-alice-152 removed'
    [[ "$(cat "$cm_dir/track" 2>/dev/null)" == "$want" ]] || fail "track: $(tr '\n' '|' <"$cm_dir/track")"
    [[ "$cm_out" == "removed codeo-alice-152 "* ]] || fail "stdout: $cm_out"
}

t_rm_refused_marks_nothing() {
    cm_setup "$current"
    rm_stubs_152
    printf ' M f\n' >"$cm_dir/g_status"
    cm_run rm 152
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ ! -s "$cm_dir/track" ]] || fail "marked: $(cat "$cm_dir/track")"
}

t_rm_kept_volume_marks_container_and_image() {
    cm_setup "$current"
    rm_stubs_152
    printf 'bind \n' >"$cm_dir/mounts"
    cm_run rm 152 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local want=$'mark 152 container codeo-alice-152 removed\nmark 152 image codeo-dev:codeo-alice-152 removed'
    [[ "$(cat "$cm_dir/track" 2>/dev/null)" == "$want" ]] || fail "track: $(tr '\n' '|' <"$cm_dir/track")"
}

t_rm_sandbox_marks_nothing_in_codeo() {
    cm_setup "$current"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ ! -s "$cm_dir/track" ]] || fail "marked: $(cat "$cm_dir/track")"
}

t_rm_tracker_failure_is_ignored() {
    cm_setup "$current"
    rm_stubs
    echo 3 >"$cm_dir/track_status"
    cm_run rm 5
    [[ "$cm_status" -eq 0 && "$cm_out" == "removed codeo-alice-5 "* ]] || fail "$cm_status out=$cm_out err=$cm_err"
    [[ "$cm_err" == *"note: the tracking comment was not updated (track mark exited 3); see the track: line above"* ]] || fail "no note: $cm_err"
    cm_setup "$current-2"
    rm_stubs
    rm -f "$cm_home/codeo-track.sh"
    touch "$cm_dir/curl_fail" # the missing tracker cannot be fetched either
    cm_run rm 5
    [[ "$cm_status" -eq 0 && "$cm_out" == "removed codeo-alice-5 "* ]] || fail "absent: $cm_status out=$cm_out"
    [[ "$cm_err" == "codeo: note: codeo-track.sh is not in $cm_home, so the removal was not recorded on the issue (codeo update fetches it)" ]] || fail "note: $cm_err"
}

# expect_no_docker_change: no docker start, restart, stop, exec, rm, volume rm or rmi call was made, and the
# mounts were not read.
expect_no_docker_change() {
    ! grep -qE '^docker (start|restart|stop|exec|rm|rmi|volume rm|inspect -f)' "$cm_dir/calls" ||
        fail "touched the container: $(tr '\n' '|' <"$cm_dir/calls")"
}

t_rm_refuses_another_owners_container() {
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/owner"
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"codeo-alice-5 belongs to bob; nothing was touched (pass --override \"<words>\" to act on it anyway)"* ]] || fail "stderr: $cm_err"
    expect_no_docker_change
}

t_rm_override_requires_words() {
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/owner"
    cm_run rm 5 --override ""
    [[ "$cm_status" -eq 2 ]] || fail "empty words: exit $cm_status, want 2"
    cm_run rm 5 --override
    [[ "$cm_status" -eq 2 ]] || fail "no words: exit $cm_status, want 2"
    expect_no_docker_change
}

t_rm_override_records_then_removes() {
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/owner"
    cm_run rm 5 --override "bob is out"
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep -c '^override ' "$cm_dir/track")" -eq 1 ]] || fail "not one record: $(cat "$cm_dir/track")"
    grep -qx 'override 5 bob bob is out' "$cm_dir/track" || fail "record: $(cat "$cm_dir/track")"
    expect_call "docker rm -f codeo-alice-5"
    # a failed record touches nothing and exits 1, with or without --force
    local force
    for force in "" --force; do
        cm_setup "$current-failed$force"
        rm_stubs
        echo bob >"$cm_dir/owner"
        echo 3 >"$cm_dir/track_status"
        cm_run rm 5 ${force:+"$force"} --override "bob is out"
        [[ "$cm_status" -eq 1 ]] || fail "failed record $force: exit $cm_status, want 1"
        expect_no_docker_change
    done
}

t_override_with_old_tracker_names_update() {
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/owner"
    echo 2 >"$cm_dir/track_status"
    cm_run rm 5 --override "bob is out"
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"codeo-track.sh refused the override command"*"run codeo update"* ]] || fail "stderr: $cm_err"
    expect_no_docker_change
}

t_rm_without_a_login_refuses() {
    cm_setup "$current"
    rm_stubs
    STUB_LOGIN= cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"cannot tell who you are: gh could not answer. Sign in with gh auth login; on a macOS host reached over ssh the token must not sit in the locked login keychain (gh auth login --insecure-storage)"* ]] || fail "stderr: $cm_err"
    expect_no_docker_change
}

t_rm_with_a_failing_gh_names_the_keychain_fix() {
    cm_setup "$current"
    rm_stubs
    STUB_LOGIN='' cm_run rm 7 --container
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"cannot tell who you are"* && "$cm_err" == *"--insecure-storage"* ]] || fail "stderr: $cm_err"
    expect_no_docker_change
}

t_rm_refuses_a_container_labelled_with_the_os_user() {
    local name
    # one named for the OS user is not found; a legacy-named one labelled with it is not the caller's
    for name in codeo-carol-5 codeo-5; do
        cm_setup "$current-$name"
        rm_stubs
        echo "$name" >"$cm_dir/psnames"
        echo "volume $name" >"$cm_dir/mounts"
        echo carol >"$cm_dir/owner"
        STUB_OSUSER=carol cm_run rm 5
        [[ "$cm_status" -eq 1 ]] || fail "$name: exit $cm_status, want 1"
        [[ "$cm_err" == *"no container codeo-alice-5 or sandbox codeo-5 found"* ]] || fail "$name: stderr: $cm_err"
        expect_no_docker_change
    done
}

t_rm_refuses_even_with_force() {
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/owner"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"belongs to bob"* && "$cm_err" == *"--override"* ]] || fail "stderr: $cm_err"
    expect_no_docker_change
    cm_setup "$current-repo"
    rm_stubs
    echo alice >"$cm_dir/owner"
    echo someone/else >"$cm_dir/repo_label"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 1 ]] || fail "repo: exit $cm_status, want 1"
    [[ "$cm_err" == *"codeo-alice-5 belongs to repo someone/else, not kbajpai/codeo; nothing was touched"* ]] || fail "repo stderr: $cm_err"
    expect_no_docker_change
}

t_rm_refuses_when_the_owner_cannot_be_read() {
    local force
    for force in "" --force; do
        cm_setup "$current$force"
        rm_stubs
        touch "$cm_dir/label_fail"
        cm_run rm 5 $force
        [[ "$cm_status" -eq 1 ]] || fail "$force: exit $cm_status, want 1"
        [[ "$cm_err" == *"could not read the owner of codeo-alice-5; nothing was touched"* ]] || fail "$force: stderr: $cm_err"
        expect_no_docker_change
    done
    # the listing fails too: nothing proves the container is not there
    cm_setup "$current-nolist"
    rm_stubs
    touch "$cm_dir/label_fail" "$cm_dir/ps_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "no listing: exit $cm_status, want 1"
    [[ "$cm_err" == *"could not read the owner of codeo-alice-5; nothing was touched"* ]] || fail "no listing: stderr: $cm_err"
    expect_no_docker_change
    # a legacy container whose owner cannot be read is not adopted
    cm_setup "$current-legacy"
    rm_stubs
    echo codeo-5 >"$cm_dir/psnames"
    touch "$cm_dir/label_fail"
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "legacy: exit $cm_status, want 1"
    [[ "$cm_err" == *"could not read the owner of codeo-5; nothing was touched"* ]] || fail "legacy: stderr: $cm_err"
    expect_no_docker_change
}

t_rm_finds_own_container() {
    cm_setup "$current"
    rm_stubs
    echo alice >"$cm_dir/owner"
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-alice-5"
    expect_call "docker volume rm codeo-alice-5"
    expect_call "docker rmi codeo-dev:codeo-alice-5"
    [[ "$cm_out" == "removed codeo-alice-5 "* ]] || fail "stdout: $cm_out"
}

# The repository a container must belong to follows CODEO_REPO_URL, as the launcher's does.
t_rm_repo_follows_codeo_repo_url() {
    cm_setup "$current"
    rm_stubs
    echo someone/fork >"$cm_dir/repo_label"
    CODEO_REPO_URL=https://github.com/Someone/Fork.git cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "fork: exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-alice-5"
    # without it the container of a fork is another repository's
    cm_setup "$current"
    rm_stubs
    echo someone/fork >"$cm_dir/repo_label"
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "no url: exit $cm_status, want 1"
    expect_nothing_removed
    grep -qF 'belongs to repo someone/fork' <<<"$cm_err" || fail "stderr: $cm_err"
}

t_rm_finds_legacy_container() {
    cm_setup "$current"
    rm_stubs
    echo codeo-5 >"$cm_dir/psnames"
    echo "volume codeo-5" >"$cm_dir/mounts"
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-5"
    expect_call "docker volume rm codeo-5"
    expect_call "docker rmi codeo-dev:codeo-5"
    [[ "$cm_err" != *"note: using codeo-5"* ]] || fail "a note was printed: $cm_err"
    # a legacy container labelled for another owner is left alone
    cm_setup "$current-bob"
    rm_stubs
    echo codeo-5 >"$cm_dir/psnames"
    echo bob >"$cm_dir/owner"
    cm_run rm 5
    [[ "$cm_status" -eq 1 ]] || fail "bob's legacy: exit $cm_status, want 1"
    ! grep -qE '^docker (start|restart|stop|exec|rm|rmi|volume rm) .*codeo-5( |$)' "$cm_dir/calls" || fail "bob's legacy container was touched: $(tr '\n' "|" <"$cm_dir/calls")"
    # a legacy container with no label is refused, with or without --force or --override
    local extra
    for extra in "" "--force" '--override words'; do
        cm_setup "$current-unlabelled"
        rm_stubs
        echo codeo-5 >"$cm_dir/psnames"
        : >"$cm_dir/owner"
        # shellcheck disable=SC2086
        cm_run rm 5 $extra
        [[ "$cm_status" -eq 1 ]] || fail "unlabelled $extra: exit $cm_status, want 1"
        [[ "$cm_err" == *"codeo-5 has no owner label (made before containers had an owner, or opened by VS Code); nothing was touched. If it is yours, inspect it with docker inspect codeo-5 and remove it with docker rm codeo-5"* ]] || fail "unlabelled $extra: stderr: $cm_err"
        expect_no_docker_change
    done
}

# The clone folder is named for the issue (codeo-5), not for the container (codeo-alice-5).
t_rm_reads_the_clone_folder_named_for_the_issue() {
    cm_setup "$current"
    rm_stubs
    cm_run rm 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker exec codeo-alice-5 git -C /workspaces/codeo-5 fetch --prune origin"
    ! grep -q 'git -C /workspaces/codeo-alice-' "$cm_dir/calls" || fail "read the owner-named folder: $(tr '\n' '|' <"$cm_dir/calls")"
}

t_rm_home_container_reads_the_home_folder() {
    cm_setup "$current"
    rm_stubs
    echo codeo-alice-home >"$cm_dir/psnames"
    local rc=0
    ( # shellcheck disable=SC1090
        cd "$cm_dir" && PATH="$cm_dir/bin:$PATH" bash -c '
            source <(sed -n "/^container_read()/,/^}/p" "$1" | sed "s|@CODENAME@|codeo|g")
            container_read codeo-alice-home' _ "$script" >/dev/null 2>&1
    ) || rc=$?
    grep -qF 'git -C /workspaces/codeo-home status' "$cm_dir/calls" || fail "home folder not read: $(tr '\n' '|' <"$cm_dir/calls")"
}

t_list_reads_the_branch_of_a_running_owner_container() {
    cm_setup "$current"
    list_stubs
    rm -f "$cm_home"/*.sh
    printf 'codeo-alice-5 running\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    echo feat/5-x >"$cm_dir/dbranch_codeo-alice-5"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == '#5  container  running  feat/5-x' ]] || fail "output: $cm_out"
    expect_call "docker exec codeo-alice-5 git -C /workspaces/codeo-5 branch --show-current"
    ! grep -q 'git -C /workspaces/codeo-alice-' "$cm_dir/calls" || fail "owner-named folder: $(cat "$cm_dir/calls")"
}

# With no container listed, --force still reads the volume: another owner's or repository's is never removed.
t_rm_force_without_container_refuses_a_foreign_volume() {
    local what
    for what in owner repo; do
        cm_setup "$current"
        rm_stubs
        touch "$cm_dir/gone"
        if [[ "$what" == owner ]]; then echo bob >"$cm_dir/vol_owner"; else echo alice >"$cm_dir/vol_owner"; echo other/repo >"$cm_dir/vol_repo"; fi
        cm_run rm 5 --container --force
        [[ "$cm_status" -eq 1 ]] || fail "$what: exit $cm_status, want 1"
        ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "removed something: $(tr '\n' '|' <"$cm_dir/calls")"
        if [[ "$what" == owner ]]; then
            grep -qF 'volume codeo-alice-5 belongs to bob; nothing was touched' <<<"$cm_err" || fail "$what: stderr: $cm_err"
        else
            grep -qF 'volume codeo-alice-5 belongs to repo other/repo' <<<"$cm_err" || fail "$what: stderr: $cm_err"
        fi
    done
}

t_rm_force_without_container_removes_an_own_or_unlabeled_volume() {
    local what
    for what in own unlabeled; do
        cm_setup "$current"
        rm_stubs
        touch "$cm_dir/gone"
        if [[ "$what" == own ]]; then echo alice >"$cm_dir/vol_owner"; echo kbajpai/codeo >"$cm_dir/vol_repo"; fi
        cm_run rm 5 --container --force
        [[ "$cm_status" -eq 0 ]] || fail "$what: exit $cm_status, err: $cm_err"
        expect_call "docker volume rm codeo-alice-5"
    done
}

t_rm_force_without_container_refuses_an_unreadable_volume() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/gone" "$cm_dir/vol_label_fail"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "removed something: $(tr '\n' '|' <"$cm_dir/calls")"
    grep -qF 'could not read the owner of volume codeo-alice-5; nothing was touched' <<<"$cm_err" || fail "stderr: $cm_err"
}

# With a container listed, --force still reads the volume of the name before the container, the volume or the image
# of it goes, however /workspaces is mounted.
t_rm_force_gates_a_volume_the_container_does_not_mount() {
    cm_setup "$current"
    rm_stubs
    echo "volume some-other-volume" >"$cm_dir/mounts"
    echo bob >"$cm_dir/vol_owner"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "removed something: $(tr '\n' '|' <"$cm_dir/calls")"
    grep -qF 'volume codeo-alice-5 belongs to bob; nothing was touched' <<<"$cm_err" || fail "stderr: $cm_err"
}

t_rm_force_gates_when_the_mount_cannot_be_read() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/inspect_fail"
    echo bob >"$cm_dir/vol_owner"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "removed something: $(tr '\n' '|' <"$cm_dir/calls")"
    grep -qF 'volume codeo-alice-5 belongs to bob; nothing was touched' <<<"$cm_err" || fail "stderr: $cm_err"
}

t_rm_force_still_removes_its_own_volume_and_image() {
    cm_setup "$current"
    rm_stubs
    echo "volume some-other-volume" >"$cm_dir/mounts"
    echo alice >"$cm_dir/vol_owner"
    echo kbajpai/codeo >"$cm_dir/vol_repo"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker volume rm codeo-alice-5"
    expect_call "docker rmi codeo-dev:codeo-alice-5"
}

# A volume of another owner is refused before the container goes, with or without --force, and whatever /workspaces mounts.
t_rm_refuses_a_foreign_volume_before_removing_the_container() {
    local mount
    for mount in "volume codeo-alice-5"; do
        cm_setup "$current"
        rm_stubs
        echo "$mount" >"$cm_dir/mounts"
        echo bob >"$cm_dir/vol_owner"
        cm_run rm 5 --container
        [[ "$cm_status" -eq 1 ]] || fail "$mount: exit $cm_status, want 1: $cm_err"
        ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "$mount: removed something: $(tr '\n' '|' <"$cm_dir/calls")"
        grep -qF 'volume codeo-alice-5 belongs to bob; nothing was touched' <<<"$cm_err" || fail "$mount: stderr: $cm_err"
    done
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/vol_owner"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 ]] || fail "force: exit $cm_status, want 1: $cm_err"
    ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "force: removed something: $(tr '\n' '|' <"$cm_dir/calls")"
}

# A container whose /workspaces is not mounted from the volume of its name keeps that volume, so a volume of that name
# with no label does not stop the removal of the container.
t_rm_of_a_bind_mounted_container_ignores_an_unlabelled_volume_of_its_name() {
    cm_setup "$current"
    rm_stubs
    printf 'bind \n' >"$cm_dir/mounts"
    : >"$cm_dir/vol_owner"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-alice-5"
    ! grep -qx 'docker volume rm codeo-alice-5' "$cm_dir/calls" || fail "removed the volume: $(tr '\n' '|' <"$cm_dir/calls")"
    grep -qF 'kept volume codeo-alice-5' <<<"$cm_out" || fail "stdout: $cm_out"
    # another owner's volume of that name is kept the same way
    cm_setup "$current-foreign"
    rm_stubs
    printf 'volume some-other-volume\n' >"$cm_dir/mounts"
    echo bob >"$cm_dir/vol_owner"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "foreign: exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-alice-5"
}

t_rm_records_a_second_override_owner_found_at_the_volume() {
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/owner"
    echo carol >"$cm_dir/vol_owner"
    cm_run rm 5 --override "both are out"
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qx 'override 5 bob both are out' "$cm_dir/track" || fail "no record for bob: $(cat "$cm_dir/track")"
    grep -qx 'override 5 carol both are out' "$cm_dir/track" || fail "no record for carol: $(cat "$cm_dir/track")"
    [[ "$(grep -c '^override ' "$cm_dir/track")" -eq 2 ]] || fail "records: $(cat "$cm_dir/track")"
}

t_list_shows_only_own_and_legacy() {
    cm_setup "$current"
    list_stubs
    rm -f "$cm_home"/*.sh
    printf 'codeo-alice-5 running\ncodeo-bob-6 running\ncodeo-7 exited\ncodeo-alice-8 exited\n' >"$cm_dir/docker_out"
    echo alice >"$cm_dir/downer_codeo-7"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'#5  container  running  -\n#7  container  stopped  -\n#8  container  stopped  -' ]] || fail "output: $cm_out"
}

t_list_shows_an_unlabelled_container_as_unowned() {
    cm_setup "$current"
    list_stubs
    rm -f "$cm_home"/*.sh
    printf 'codeo-7 exited\ncodeo-8 running\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'#7  unowned  stopped  -\n#8  unowned  running  -' ]] || fail "output: $cm_out"
    ! grep -q '^docker exec' "$cm_dir/calls" || fail "ran something in it: $(cat "$cm_dir/calls")"
}

t_list_skips_another_owners_legacy_named_container_without_exec() {
    cm_setup "$current"
    list_stubs
    rm -f "$cm_home"/*.sh
    printf 'codeo-6 running\n' >"$cm_dir/docker_out"
    echo bob >"$cm_dir/downer_codeo-6"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == "no issue containers or sandboxes" ]] || fail "output: $cm_out"
    ! grep -q '^docker exec' "$cm_dir/calls" || fail "ran something in it: $(cat "$cm_dir/calls")"
}

t_list_prints_one_row_for_an_issue_the_caller_owns() {
    cm_setup "$current"
    list_stubs
    rm -f "$cm_home"/*.sh
    printf 'codeo-alice-5 running\ncodeo-5 running\ncodeo-9 running\n' >"$cm_dir/docker_out"
    echo Alice >"$cm_dir/downer_codeo-5"
    echo alice >"$cm_dir/downer_codeo-9"
    echo feat/5-x >"$cm_dir/dbranch_codeo-alice-5"
    echo feat/9-y >"$cm_dir/dbranch_codeo-9"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'#5  container  running  feat/5-x\n#9  container  running  feat/9-y' ]] || fail "output: $cm_out"
}

t_go_prints_the_resolved_name() {
    go_setup "$current"
    cm_keychain
    echo Backlog >"$cm_dir/board_status"
    STUB_OSUSER=nobody STUB_LOGIN=Carol.Smith done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'container: codeo-carol-smith-5\nbranch: feat/5-x' ]] || fail "stdout: $cm_out"
}

t_go_refuses_an_unowned_container() {
    go_setup "$current"
    cm_keychain
    echo Backlog >"$cm_dir/board_status"
    echo codeo-carol-smith-5 >"$cm_dir/psnames"
    : >"$cm_dir/owner"
    STUB_LOGIN=Carol.Smith done_run go 5
    [[ "$cm_status" -ne 0 ]] || fail "go succeeded: $cm_out"
    [[ "$cm_err" == *"codeo-carol-smith-5 has no owner label"* ]] || fail "stderr: $cm_err"
    [[ "$cm_out" != *"container: "* ]] || fail "stdout: $cm_out"
}

t_first_use_downloads_tracker() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    cm_run home
    grep -q "^curl --connect-timeout 10 --max-time 60 -fsSL -o $cm_home/.* https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-track.sh\$" "$cm_dir/calls" || fail "no download of the tracker"
    [[ -x "$cm_home/codeo-track.sh" ]] || fail "tracker not installed executable"
}

# rm_tracker_body: the curl stub serves a tracker that logs like the stub tracker.
rm_tracker_body() {
    cat >"$cm_dir/curl_body" <<'STUB'
#!/bin/bash
d=${0%/home/*}
echo "$*" >>"$d/track"
exit 0
STUB
}

# rm_repo_tracker: a tracker in the home directory that logs the CODEO_REPO_URL it runs with to $cm_dir/repo.
rm_repo_tracker() {
    printf '%s\n' '#!/bin/bash' 'd=${0%/home/*}' 'echo "${CODEO_REPO_URL-unset}" >>"$d/repo"' 'exit 0' >"$cm_home/codeo-track.sh"
    chmod +x "$cm_home/codeo-track.sh"
}

# rm_in_fork_checkout: run `codeo rm 152` from a git checkout whose origin is a fork.
rm_in_fork_checkout() {
    mkdir -p "$cm_dir/fork"
    git init -q "$cm_dir/fork" && git -C "$cm_dir/fork" remote add origin https://example.com/fork.git
    pushd "$cm_dir/fork" >/dev/null || fail "no fork dir"
    cm_run rm 152
    popd >/dev/null || true
}

t_rm_marks_against_the_default_repository_from_a_fork_checkout() {
    cm_setup "$current"
    rm_stubs_152
    rm_repo_tracker
    local saved=${CODEO_REPO_URL-}
    unset CODEO_REPO_URL
    rm_in_fork_checkout
    [[ -z "$saved" ]] || CODEO_REPO_URL=$saved
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep -c . "$cm_dir/repo")" -eq 3 ]] || fail "calls: $(cat "$cm_dir/repo")"
    [[ "$(sort -u "$cm_dir/repo")" == 'https://github.com/kbajpai/codeo.git' ]] || fail "repo: $(tr '\n' '|' <"$cm_dir/repo")"
}

t_rm_passes_a_set_repository_to_the_tracker_unchanged() {
    cm_setup "$current"
    rm_stubs_152
    rm_repo_tracker
    echo example.com/other >"$cm_dir/repo_label" # what the launcher labels a container made against that URL
    local saved=${CODEO_REPO_URL-} was_set=${CODEO_REPO_URL+1}
    CODEO_REPO_URL=https://example.com/other.git
    rm_in_fork_checkout
    if [[ -n "$was_set" ]]; then CODEO_REPO_URL=$saved; else unset CODEO_REPO_URL; fi
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(sort -u "$cm_dir/repo")" == 'https://example.com/other.git' ]] || fail "repo: $(tr '\n' '|' <"$cm_dir/repo")"
}

t_rm_container_fetches_missing_tracker() {
    cm_setup "$current"
    rm_stubs_152
    rm -f "$cm_home/codeo-track.sh"
    rm_tracker_body
    cm_run rm 152
    [[ "$cm_status" -eq 0 && -z "$cm_err" ]] || fail "exit $cm_status, err: $cm_err"
    [[ -x "$cm_home/codeo-track.sh" ]] || fail "tracker not installed"
    [[ "$(grep -c '^curl ' "$cm_dir/calls")" -eq 1 ]] || fail "want one curl: $(cat "$cm_dir/calls")"
    grep -q 'codeo-track.sh$' <(grep '^curl ' "$cm_dir/calls") || fail "wrong file fetched"
    local want=$'mark 152 container codeo-alice-152 removed\nmark 152 volume codeo-alice-152 removed\nmark 152 image codeo-dev:codeo-alice-152 removed'
    [[ "$(cat "$cm_dir/track" 2>/dev/null)" == "$want" ]] || fail "track: $(tr '\n' '|' <"$cm_dir/track")"
}

t_rm_container_tracker_download_fails_but_removes() {
    cm_setup "$current"
    rm_stubs_152
    rm -f "$cm_home/codeo-track.sh"
    touch "$cm_dir/curl_fail"
    cm_run rm 152
    [[ "$cm_status" -eq 0 && "$cm_out" == "removed codeo-alice-152 "* ]] || fail "exit $cm_status out=$cm_out err=$cm_err"
    [[ "$cm_err" == "codeo: note: codeo-track.sh is not in $cm_home, so the removal was not recorded on the issue (codeo update fetches it)" ]] || fail "note: $cm_err"
    [[ ! -e "$cm_home/codeo-track.sh" ]] || fail "tracker appeared"
}

t_rm_container_with_git_checkout_home_goes_ahead() {
    cm_setup "$current"
    rm_stubs_152
    mkdir -p "$cm_dir/h/codeo/.git"
    cm_nohome=1
    cm_run rm 152
    cm_nohome=""
    [[ "$cm_status" -eq 0 && "$cm_out" == "removed codeo-alice-152 "* ]] || fail "exit $cm_status out=$cm_out err=$cm_err"
    [[ "$(grep -c 'codeo: note:' <<<"$cm_err")" -eq 1 ]] || fail "want one note: $cm_err"
    ! grep -q '^curl ' "$cm_dir/calls" || fail "downloaded: $(cat "$cm_dir/calls")"
    [[ "$(ls -A "$cm_dir/h/codeo")" == ".git" ]] || fail "wrote into ~/codeo: $(ls -A "$cm_dir/h/codeo")"
}

# done_setup: a home clone with the real codeo-root.sh and a stub plugin root (CODEO_ROOT) whose
# lock.sh exists, whose cleanup.sh logs "cleanup.sh <args> pwd=<cwd>" and prints "5<TAB>proven" or the
# contents of $d/prove_out, and fails on record when record_fail exists; intake.sh logs the same way. docker answers rm.
done_setup() {
    cm_setup "$1"
    rm_stubs
    cm_clone "$cm_dir/clone" home
    cp "$repo/.devcontainer/scripts/codeo-root.sh" "$cm_dir/clone/.devcontainer/scripts/"
    mkdir -p "$cm_dir/plug/scripts"
    echo '#!/bin/bash' >"$cm_dir/plug/scripts/lock.sh"
    cat >"$cm_dir/plug/scripts/cleanup.sh" <<'STUB'
#!/bin/bash
d=${0%/plug/*}
echo "cleanup.sh $* pwd=$(pwd)" >>"$d/calls"
case "$1" in
    prove) if [[ -e "$d/prove_out" ]]; then cat "$d/prove_out"; else printf '%s\tproven\n' "$2"; fi ;;
    record) [[ ! -e "$d/record_fail" ]] || { echo "cleanup: no origin
second line" >&2; exit 1; } ;;
esac
exit 0
STUB
    cat >"$cm_dir/plug/scripts/intake.sh" <<'STUB'
#!/bin/bash
d=${0%/plug/*}
echo "intake.sh $* pwd=$(pwd)" >>"$d/calls"
exit 0
STUB
    CODEO_HOME_CLONE="$cm_dir/clone"
    CODEO_ROOT="$cm_dir/plug"
}

# done_run <args...>: cm_run with the clone and plugin root, then forget them.
done_run() {
    cm_run "$@"
    unset CODEO_HOME_CLONE CODEO_ROOT
}

t_done_removes_when_every_proof_passes() {
    done_setup "$current"
    done_run done 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-alice-5"
    expect_call "docker volume rm codeo-alice-5"
    [[ "$cm_out" == "removed codeo-alice-5"* ]] || fail "stdout: $cm_out"
    expect_call "cleanup.sh prove 5 pwd=$cm_dir/clone"
    expect_call "git -C $cm_dir/clone fetch -q origin"
    local got
    got=$(grep -E '^(cleanup|intake)\.sh (record|commit)' "$cm_dir/calls")
    [[ "$got" == "cleanup.sh record 5 pwd=$cm_dir/clone"$'\n'"intake.sh commit cleanup docs(codeo): cleanup removal recorded for #5 pwd=$cm_dir/clone" ]] || fail "record calls: $got"
    ! grep -qE '^(claude|gh) ' "$cm_dir/calls" || fail "claude or gh called"
}

t_done_names_the_failed_proof_and_removes_nothing() {
    local p
    for p in issue pull-request branch dossier lease; do
        done_setup "$current-$p"
        printf '5\tfailed\t%s\n' "$p" >"$cm_dir/prove_out"
        done_run done 5 --container
        [[ "$cm_status" -eq 1 ]] || fail "$p: exit $cm_status"
        [[ "$cm_err" == "codeo: done: #5 is not finished: $p failed; nothing removed" ]] || fail "$p: stderr: $cm_err"
        ! grep -q '^docker' "$cm_dir/calls" || fail "$p: docker called"
        ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "$p: recorded"
    done
}

# pool_stub: a stub codeo-pool.sh in the home that logs "codeo-pool.sh <args> pwd=<cwd>" to calls; holder prints
# $d/holder_out (local by default) and exits holder_rc with holder_err on stderr; run exits run_rc.
pool_stub() {
    cat >"$cm_home/codeo-pool.sh" <<'STUB'
#!/bin/bash
d=${0%/home/*}
echo "${0##*/} $* pwd=$(pwd)" >>"$d/calls"
case "$1" in
    holder)
        [[ ! -e "$d/holder_err" ]] || cat "$d/holder_err" >&2
        cat "$d/holder_out" 2>/dev/null || echo local
        exit "$(cat "$d/holder_rc" 2>/dev/null || echo 0)" ;;
    run) exit "$(cat "$d/run_rc" 2>/dev/null || echo 0)" ;;
esac
STUB
    chmod +x "$cm_home/codeo-pool.sh"
}

t_shell_uses_a_tty_and_runs_on_the_holder() {
    cm_setup "$current"
    cp "$repo/.devcontainer/codeo-pool.sh" "$cm_home/codeo-pool.sh"
    printf 'b eng 10.0.0.2 22\n' >"$cm_home/pool.conf"
    printf 'serve: holds codeo-alice-5\n' >"$cm_dir/ssh_out"
    cat >"$cm_dir/bin/ssh" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "ssh $*" >>"$d/calls"
case "$*" in *'serve env'*) exit 0 ;; esac # the host records no docker setting
cat "$d/ssh_out"
STUB
    chmod +x "$cm_dir/bin/ssh"
    cm_run shell 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "ssh -t -o BatchMode=yes -o ConnectTimeout=10 -- eng@10.0.0.2 bash -lc 'codeo shell 5 --container'"
    expect_no_script
}

t_a_pool_conf_without_the_pool_script_says_so_and_goes_local() {
    cm_setup "$current"
    rm -f "$cm_home/codeo-pool.sh"
    printf 'b eng 10.0.0.2 22\n' >"$cm_home/pool.conf"
    cm_run shell 5
    [[ "$cm_err" == *"codeo: pool.conf exists but codeo-pool.sh is not installed; run codeo serve hosts to fetch it"* ]] || fail "no note: $cm_err"
    ! grep -q 'codeo-pool.sh' "$cm_dir/calls" || fail "the pool script was called"
}

t_shell_runs_on_the_holder_from_the_home() {
    cm_setup "$current"
    pool_stub
    echo b >"$cm_dir/holder_out"
    echo 7 >"$cm_dir/run_rc"
    cm_run shell 5
    [[ "$cm_status" -eq 7 ]] || fail "exit $cm_status, want 7"
    expect_call "codeo-pool.sh holder 5 pwd=$cm_home"
    expect_call "codeo-pool.sh run b shell 5 pwd=$cm_home"
    expect_no_script_but_pool
}

# expect_no_script_but_pool: no container or sandbox script and no docker call was made.
expect_no_script_but_pool() {
    ! grep -qE '^(codeo-container|codeo-sandbox)\.sh |^docker ' "$cm_dir/calls" || fail "ran locally: $(cat "$cm_dir/calls")"
}

# A TERM while the holder lookup runs leaves no .holder-err file in the home directory (and exits 143).
t_pool_holder_removes_its_temp_file_on_interrupt() {
    cm_setup "$current"
    cat >"$cm_home/codeo-pool.sh" <<'STUB'
#!/bin/bash
d=${0%/home/*}
: >"$d/holder_started"
sleep 2
echo local
STUB
    chmod +x "$cm_home/codeo-pool.sh"
    local pid st=0 i
    (exec env -i HOME="$cm_dir/h" STUB_LOGIN=alice CODEO_HOME="$cm_home" PATH="$cm_dir/bin:$cm_dir/sys" CODEO_REPO_URL="$cm_repo" \
        "$bash_abs" "$script" shell 5 >"$cm_dir/out" 2>"$cm_dir/err") &
    pid=$!
    for i in $(seq 1 50); do
        [[ -e "$cm_dir/holder_started" ]] && break
        sleep 0.1
    done
    [[ -e "$cm_dir/holder_started" ]] || fail "the holder lookup never started: $(cat "$cm_dir/err")"
    [[ -n "$(ls -A "$cm_home" | grep '^\.holder-err' || true)" ]] || fail "no temp file while the lookup ran"
    kill -TERM "$pid" 2>/dev/null || true
    wait "$pid" || st=$?
    [[ "$st" -eq 143 ]] || fail "exit $st, want 143"
    [[ -z "$(ls -A "$cm_home" | grep '^\.holder-err' || true)" ]] || fail "temp file left behind: $(ls -A "$cm_home")"
}

t_shell_local_holder_is_today() {
    cm_setup "$current"
    pool_stub
    printf 'codeo-alice-5\n' >"$cm_dir/docker_out"
    cm_run shell 5
    expect_call "codeo-container.sh shell 5 pwd=$cm_home"
    ! grep -q '^codeo-pool.sh run' "$cm_dir/calls" || fail "ran on a host"
}

t_rm_passes_force_and_runs_on_the_holder() {
    cm_setup "$current"
    pool_stub
    echo b >"$cm_dir/holder_out"
    cm_run rm 5 --force
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-pool.sh run b rm 5 --force pwd=$cm_home"
    expect_no_script_but_pool
    cm_setup "$current-2"
    pool_stub
    echo b >"$cm_dir/holder_out"
    echo 3 >"$cm_dir/run_rc"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 3 ]] || fail "remote status not returned: $cm_status"
    expect_call "codeo-pool.sh run b rm 5 pwd=$cm_home"
}

t_rm_stops_when_no_host_holds_it() {
    cm_setup "$current"
    rm_stubs
    pool_stub
    echo 'pool: no pool host holds #5' >"$cm_dir/holder_err"
    echo 3 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    cm_run rm 5
    [[ "$cm_status" -eq 1 && "$cm_err" == *'no pool host holds #5'* ]] || fail "exit $cm_status err=$cm_err"
    ! grep -q '^docker rm' "$cm_dir/calls" || fail "removed something"
}

# A host that did not answer may hold it: the lookup exits 5 and nothing is removed here, whatever the flags.
t_rm_stops_when_a_host_did_not_answer_even_with_force() {
    local flags
    for flags in "--force" "--container --force"; do
        cm_setup "$current"
        rm_stubs
        pool_stub
        touch "$cm_dir/gone"
        echo alice >"$cm_dir/vol_owner"
        printf 'codeo: skipped c: did not answer\npool: no pool host holds #5 (it may be on a host that did not answer: c)\n' >"$cm_dir/holder_err"
        echo 5 >"$cm_dir/holder_rc"
        : >"$cm_dir/holder_out"
        # shellcheck disable=SC2086
        cm_run rm 5 $flags
        [[ "$cm_status" -eq 1 && "$cm_err" == *'skipped c: did not answer'* && "$cm_err" == *'did not answer: c)'* ]] || fail "$flags: exit $cm_status err=$cm_err"
        ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "$flags: removed something: $(cat "$cm_dir/calls")"
    done
}

t_rm_stops_when_two_hosts_hold_it_even_with_force() {
    cm_setup "$current"
    rm_stubs
    pool_stub
    echo 'pool: more than one pool host holds #5: b c; remove it from all but one' >"$cm_dir/holder_err"
    echo 1 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    cm_run rm 5 --container --force
    [[ "$cm_status" -eq 1 && "$cm_err" == *'more than one pool host holds #5'* ]] || fail "exit $cm_status err=$cm_err"
    ! grep -q '^docker ' "$cm_dir/calls" || fail "went local: $(cat "$cm_dir/calls")"
}

# No host holds it and the container is gone: --force removes the leftover volume here, as without a pool.
t_rm_force_cleans_a_leftover_when_no_host_holds_it() {
    local flags
    # Without a kind flag the local path needs a container or sandbox to name the kind, as without a pool.
    cm_setup "$current-plain"
    rm_stubs
    pool_stub
    touch "$cm_dir/gone"
    echo 'pool: no pool host holds #5' >"$cm_dir/holder_err"
    echo 3 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    cm_run rm 5 --force
    [[ "$cm_err" == *"codeo: no container codeo-alice-5 or sandbox codeo-5 found"* ]] || fail "plain --force: not the local message: $cm_err"
    for flags in "--container --force"; do
        cm_setup "$current"
        rm_stubs
        pool_stub
        touch "$cm_dir/gone"
        echo alice >"$cm_dir/vol_owner"
        echo 'pool: no pool host holds #5' >"$cm_dir/holder_err"
        echo 3 >"$cm_dir/holder_rc"
        : >"$cm_dir/holder_out"
        # shellcheck disable=SC2086
        cm_run rm 5 $flags
        [[ "$cm_status" -eq 0 ]] || fail "$flags: exit $cm_status, err: $cm_err"
        [[ "$cm_out" == *'--force: no container codeo-alice-5 found; removing its volume and image anyway'* ]] || fail "$flags: out: $cm_out"
        expect_call "docker volume rm codeo-alice-5"
        [[ "$cm_err" == *'no pool host holds #5'* ]] || fail "$flags: lookup message not shown: $cm_err"
    done
}

# --container without --force: the local path says its own message.
t_rm_container_without_a_holder_reports_the_local_message() {
    cm_setup "$current"
    rm_stubs
    pool_stub
    touch "$cm_dir/gone"
    echo 'pool: no pool host holds #5' >"$cm_dir/holder_err"
    echo 3 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    cm_run rm 5 --container
    [[ "$cm_status" -eq 1 && "$cm_err" == *"codeo: no container codeo-alice-5 found; nothing removed" ]] || fail "exit $cm_status err=$cm_err"
}

t_shell_names_docker_when_this_docker_did_not_answer() {
    cm_setup "$current"
    pool_stub
    echo "pool: this machine's docker did not answer" >"$cm_dir/holder_err"
    echo 4 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    cm_run shell 5
    [[ "$cm_status" -eq 1 && "$cm_err" == *"this machine's docker did not answer"* ]] || fail "exit $cm_status err=$cm_err"
    ! grep -q '^codeo-container.sh' "$cm_dir/calls" || fail "went local"
    cm_setup "$current-2"
    pool_stub
    echo "pool: this machine's docker did not answer" >"$cm_dir/holder_err"
    echo 4 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    cm_run shell 5 --container
    expect_call "codeo-container.sh shell 5 pwd=$cm_home"
}

t_sandbox_flag_stays_local() {
    cm_setup "$current"
    pool_stub
    echo b >"$cm_dir/holder_out"
    cm_run shell 5 --sandbox
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
    ! grep -q '^codeo-pool.sh' "$cm_dir/calls" || fail "asked the pool: $(cat "$cm_dir/calls")"
    cm_setup "$current-rm"
    pool_stub
    echo b >"$cm_dir/holder_out"
    cm_run rm 5 --sandbox
    expect_call "codeo-sandbox.sh end 5 pwd=$cm_home"
    ! grep -q '^codeo-pool.sh' "$cm_dir/calls" || fail "rm asked the pool"
}

t_remote_holder_does_not_win_over_a_local_sandbox() {
    local verb
    for verb in "shell 5" "rm 5 --force"; do
        cm_setup "$current-${verb%% *}"
        pool_stub
        echo b >"$cm_dir/holder_out"
        printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
        # shellcheck disable=SC2086
        cm_run $verb
        [[ "$cm_status" -eq 1 ]] || fail "$verb: exit $cm_status, want 1"
        [[ "$cm_err" == *"both a container (on b) and a sandbox (codeo-5) exist; add --container or --sandbox to pick one"* ]] || fail "$verb: text: $cm_err"
        ! grep -q '^codeo-pool.sh run' "$cm_dir/calls" || fail "$verb: ran on the host: $(cat "$cm_dir/calls")"
        expect_no_script_but_pool
    done
    done_setup "$current-done"
    pool_stub
    echo b >"$cm_dir/holder_out"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    done_run done 5
    [[ "$cm_status" -eq 1 ]] || fail "done: exit $cm_status, want 1"
    [[ "$cm_err" == *"both a container (on b) and a sandbox (codeo-5) exist"* ]] || fail "done: text: $cm_err"
    ! grep -q '^codeo-pool.sh run' "$cm_dir/calls" || fail "done: ran on the host"
    ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "done: recorded"
}

# A host that did not answer (5) or several holders (1) stop the command even when a local sandbox of the issue
# exists: the container may be alive on a pool host. Only "no host holds it" (3, 4) goes on to the sandbox.
t_failed_lookup_with_a_local_sandbox_stops_for_an_unanswered_or_ambiguous_holder() {
    local rc verb msg
    for rc in 5 1; do
        if [[ "$rc" -eq 5 ]]; then msg='skipped c: did not answer'; else msg='more than one pool host holds #5'; fi
        for verb in "rm 5" "rm 5 --force" "shell 5"; do
            cm_setup "$current-$rc-${verb// /_}"
            pool_stub
            echo "$msg" >"$cm_dir/holder_err"
            echo "$rc" >"$cm_dir/holder_rc"
            : >"$cm_dir/holder_out"
            printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
            # shellcheck disable=SC2086
            cm_run $verb
            [[ "$cm_status" -eq 1 && "$cm_err" == *"$msg"* ]] || fail "rc $rc $verb: exit $cm_status err=$cm_err"
            ! grep -qE '^codeo-(sandbox|container)\.sh ' "$cm_dir/calls" || fail "rc $rc $verb: ran: $(cat "$cm_dir/calls")"
        done
        done_setup "$current-$rc-done"
        pool_stub
        echo "$msg" >"$cm_dir/holder_err"
        echo "$rc" >"$cm_dir/holder_rc"
        : >"$cm_dir/holder_out"
        printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
        done_run done 5
        [[ "$cm_status" -eq 1 && "$cm_err" == *"$msg"* ]] || fail "rc $rc done: exit $cm_status err=$cm_err"
        ! grep -qE '^codeo-(sandbox|container)\.sh |cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "rc $rc done: ran: $(cat "$cm_dir/calls")"
    done
    cm_setup "$current-3"
    pool_stub
    echo 'pool: no pool host holds #5' >"$cm_dir/holder_err"
    echo 3 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
}

t_remote_holder_with_container_flag_or_no_sandbox_runs_remotely() {
    cm_setup "$current-flag"
    pool_stub
    echo b >"$cm_dir/holder_out"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5 --container
    expect_call "codeo-pool.sh run b shell 5 pwd=$cm_home"
    cm_setup "$current-rmflag"
    pool_stub
    echo b >"$cm_dir/holder_out"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run rm 5 --container --force
    expect_call "codeo-pool.sh run b rm 5 --force pwd=$cm_home"
    cm_setup "$current-none"
    pool_stub
    echo b >"$cm_dir/holder_out"
    printf 'NAME AGENT STATUS\ncodeo-6 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    expect_call "codeo-pool.sh run b shell 5 pwd=$cm_home"
    cm_setup "$current-down"
    pool_stub
    echo b >"$cm_dir/holder_out"
    sbx_down_stub
    printf 'daemon not running\n' >"$cm_dir/sbx_err"
    cm_run shell 5
    expect_call "codeo-pool.sh run b shell 5 pwd=$cm_home"
}

t_done_proves_locally_removes_remotely_and_records_locally() {
    done_setup "$current"
    pool_stub
    echo b >"$cm_dir/holder_out"
    done_run done 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local got
    got=$(grep -E '^(cleanup|intake|codeo-pool)\.sh' "$cm_dir/calls")
    [[ "$got" == "cleanup.sh prove 5 pwd=$cm_dir/clone"$'\n'"codeo-pool.sh holder 5 pwd=$cm_home"$'\n'"codeo-pool.sh run b rm 5 pwd=$cm_home"$'\n'"cleanup.sh record 5 pwd=$cm_dir/clone"$'\n'"intake.sh commit cleanup docs(codeo): cleanup removal recorded for #5 pwd=$cm_dir/clone" ]] ||
        fail "order: $got"
    expect_no_script_but_pool
}

t_done_remote_failure_records_nothing() {
    done_setup "$current"
    pool_stub
    echo b >"$cm_dir/holder_out"
    echo 4 >"$cm_dir/run_rc"
    done_run done 5
    [[ "$cm_status" -eq 4 ]] || fail "exit $cm_status"
    ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "recorded"
}

t_done_removes_nothing_when_the_proof_fails() {
    done_setup "$current"
    pool_stub
    echo b >"$cm_dir/holder_out"
    printf '5\tfailed\tbranch\n' >"$cm_dir/prove_out"
    done_run done 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    ! grep -q '^codeo-pool.sh' "$cm_dir/calls" || fail "asked the pool before the proof: $(cat "$cm_dir/calls")"
    ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "recorded"
}

t_done_local_holder_removes_here() {
    done_setup "$current"
    pool_stub
    done_run done 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "docker rm -f codeo-alice-5"
    [[ "$(grep -c '^codeo-pool.sh holder' "$cm_dir/calls")" -eq 1 ]] || fail "holder asked twice: $(cat "$cm_dir/calls")"
}

t_done_unsaved_work_still_refuses() {
    done_setup "$current"
    printf 'abc1234\n' >"$cm_dir/g_rev-list"
    done_run done 5 --container
    expect_refused abc1234
    grep -qF 'holds work that exists only there' <<<"$cm_err" || fail "not rm's line: $cm_err"
    ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "recorded"
}

t_done_container_not_found_records_nothing() {
    done_setup "$current"
    touch "$cm_dir/gone" "$cm_dir/start_fail"
    done_run done 5 --container
    [[ "$cm_status" -eq 1 && "$cm_err" == "codeo: no container codeo-alice-5 found; nothing removed" ]] || fail "$cm_status $cm_err"
    ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "recorded"
}

t_done_record_failure_warns_and_exits_zero() {
    done_setup "$current"
    touch "$cm_dir/record_fail"
    done_run done 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status"
    [[ "$cm_err" == "codeo: warning: #5 was removed but the removal was not recorded: cleanup: no origin" ]] || fail "stderr: $cm_err"
    ! grep -q 'intake.sh' "$cm_dir/calls" || fail "committed after a failed record"
}

t_done_passes_the_kind_flag_to_rm() {
    done_setup "$current"
    done_run done 5 --sandbox
    expect_call "codeo-sandbox.sh end 5 pwd=$cm_home"
    ! grep -q -- '--force' "$cm_dir/calls" || fail "force passed"
    local got
    got=$(grep -E '^(cleanup|intake)\.sh (record|commit)' "$cm_dir/calls")
    [[ "$got" == "cleanup.sh record 5 pwd=$cm_dir/clone"$'\n'"intake.sh commit cleanup docs(codeo): cleanup removal recorded for #5 pwd=$cm_dir/clone" ]] || fail "sandbox record calls: $got"
}

t_done_sandbox_end_failure_records_nothing() {
    done_setup "$current"
    echo 7 >"$cm_dir/status"
    done_run done 5 --sandbox
    [[ "$cm_status" -eq 7 ]] || fail "exit $cm_status, want 7"
    ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "recorded"
}

t_done_never_passes_force() {
    done_setup "$current"
    done_run done 5 --force
    [[ "$cm_status" -eq 2 && "$cm_err" == usage:* ]] || fail "$cm_status $cm_err"
    [[ ! -s "$cm_dir/calls" ]] || fail "calls: $(cat "$cm_dir/calls")"
}

t_done_dies_with_codeo_roots_line() {
    done_setup "$current"
    rm -f "$cm_dir/plug/scripts/lock.sh"
    done_run done 5 --container
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == "codeo: codeo-root: CODEO_ROOT=$cm_dir/plug has no scripts/lock.sh" ]] || fail "stderr: $cm_err"
    ! grep -q '^docker' "$cm_dir/calls" || fail "docker called"
}

# go_setup: done_setup's home clone and stub plugin root, plus real jq, a claude stub (prints $d/claude_out,
# exits $d/claude_rc, and when it runs moves the lookup state to has_after/branches_after, as a pushed branch
# would) and board.sh/config.sh stubs (board.sh prints $d/board_status, exits $d/board_rc).
go_setup() {
    done_setup "$1"
    rm -f "$cm_dir/bin/jq"
    cat >"$cm_dir/bin/claude" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "claude $* pwd=$(pwd)" >>"$d/calls"
if [[ -e "$d/has_after" ]]; then cp "$d/has_after" "$d/has"; cp "$d/branches_after" "$d/branches"; fi
[[ ! -e "$d/claude_err" ]] || cat "$d/claude_err" >&2
cat "$d/claude_out"
exit "$(cat "$d/claude_rc")"
STUB
    chmod +x "$cm_dir/bin/claude"
    printf '{"subtype":"success","is_error":false,"result":"all done","permission_denials":[]}\n' >"$cm_dir/claude_out"
    echo 0 >"$cm_dir/claude_rc"
    printf 'feat/5-x\n' >"$cm_dir/has_after"
    printf 'feat/5-x\n' >"$cm_dir/branches_after"
    echo Ready >"$cm_dir/board_status"
    cat >"$cm_dir/plug/scripts/board.sh" <<'STUB'
#!/bin/bash
d=${0%/plug/*}
echo "board.sh $* pwd=$(pwd)" >>"$d/calls"
[[ ! -e "$d/board_warn" ]] || cat "$d/board_warn" >&2
[[ "$1" != status ]] || cat "$d/board_status"
if [[ "$1" == set && -e "$d/board_set_rc" ]]; then echo "board refused the move" >&2; exit "$(cat "$d/board_set_rc")"; fi
exit "$(cat "$d/board_rc" 2>/dev/null || echo 0)"
STUB
    cat >"$cm_dir/plug/scripts/config.sh" <<'STUB'
#!/bin/bash
d=${0%/plug/*}
echo "config.sh $*" >>"$d/calls"
case "$2" in
    *ready*) cat "$d/ready_name" 2>/dev/null || echo Ready ;;
    *) cat "$d/backlog_name" 2>/dev/null || echo Backlog ;;
esac
STUB
}

go_calls() { grep -E '^(security|board\.sh|claude|codeo-container\.sh)' "$cm_dir/calls"; }

t_go_runs_the_steps_in_order() {
    go_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    echo Backlog >"$cm_dir/board_status"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local want="security show-keychain-info $cm_dir/h/Library/Keychains/login.keychain-db
board.sh status 5 pwd=$cm_dir/clone
board.sh set 5 ready --from backlog pwd=$cm_dir/clone
claude -p /codeo:init #5 --approved --output-format json --permission-prompts none --allowedTools Skill Read Glob Grep Write Edit Bash pwd=$cm_dir/clone
codeo-container.sh issue 5 feat/5-x pwd=$cm_home"
    [[ "$(go_calls)" == "$want" ]] || fail "calls: $(go_calls)"
    [[ "$cm_out" == $'container: codeo-alice-5\nbranch: feat/5-x' ]] || fail "stdout: $cm_out"
}

t_go_ready_card_is_not_moved() {
    go_setup "$current"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q '^board.sh set' "$cm_dir/calls" || fail "card moved"
    grep -q '^claude ' "$cm_dir/calls" || fail "no claude call"
}

t_go_missing_jq_stops_before_the_board() {
    go_setup "$current"
    rm -f "$cm_dir/bin/jq" "$cm_dir/sys/jq"
    echo Backlog >"$cm_dir/board_status"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == "codeo: go: home: jq is not installed" ]] || fail "stderr: $cm_err"
    ! grep -qE '^(board.sh|claude|codeo-container)' "$cm_dir/calls" || fail "later step ran: $(cat "$cm_dir/calls")"
}

t_go_missing_claude_stops_before_the_board() {
    go_setup "$current"
    rm -f "$cm_dir/bin/claude"
    echo Backlog >"$cm_dir/board_status"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == "codeo: go: home: claude is not installed" ]] || fail "stderr: $cm_err"
    ! grep -qE '^(board.sh|codeo-container)' "$cm_dir/calls" || fail "later step ran: $(cat "$cm_dir/calls")"
}

t_go_board_set_failure_stops_before_claude() {
    go_setup "$current"
    echo Backlog >"$cm_dir/board_status"
    echo 1 >"$cm_dir/board_set_rc"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == "codeo: go: board: could not move #5 to Ready: board refused the move" ]] || fail "stderr: $cm_err"
    grep -q '^board.sh set 5 ready --from backlog' "$cm_dir/calls" || fail "no set call"
    ! grep -qE '^(claude|codeo-container)' "$cm_dir/calls" || fail "later step ran: $(cat "$cm_dir/calls")"
}

t_go_none_and_unset_cards_are_set_to_ready() {
    local s
    for s in none unset; do
        go_setup "$current-$s"
        echo "$s" >"$cm_dir/board_status"
        done_run go 5
        [[ "$cm_status" -eq 0 ]] || fail "$s: exit $cm_status, err: $cm_err"
        expect_call "board.sh set 5 ready --from backlog pwd=$cm_dir/clone"
    done
}

t_go_refuses_a_card_past_ready() {
    local s
    for s in "In progress" "In review" Done; do
        go_setup "$current-${s// /-}"
        echo "$s" >"$cm_dir/board_status"
        done_run go 5
        [[ "$cm_status" -eq 1 ]] || fail "$s: exit $cm_status"
        [[ "$cm_err" == "codeo: go: board: "*"$s"* ]] || fail "$s: stderr: $cm_err"
        [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "$s: not one line: $cm_err"
        ! grep -qE '^(claude|docker|codeo-container)' "$cm_dir/calls" || fail "$s: later step ran: $(cat "$cm_dir/calls")"
        ! grep -q '^board.sh set' "$cm_dir/calls" || fail "$s: card moved"
    done
}

t_go_without_a_board_skips_the_move() {
    go_setup "$current"
    echo 3 >"$cm_dir/board_rc"
    echo "board: not configured" >"$cm_dir/board_status"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_err" == "codeo: note: go: board: not configured, skipped" ]] || fail "stderr: $cm_err"
    ! grep -q '^board.sh set' "$cm_dir/calls" || fail "card moved"
    grep -q '^claude ' "$cm_dir/calls" || fail "no claude call"
}

t_go_existing_branch_stops_before_the_board() {
    go_setup "$current"
    printf 'feat/5-old\n' >"$cm_dir/branches"
    printf 'feat/5-old\n' >"$cm_dir/has"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == "codeo: go: branch: "*"feat/5-old"*"codeo issue 5 feat/5-old"*"/codeo:init #5"* ]] || fail "stderr: $cm_err"
    ! grep -qE '^(board.sh|claude|codeo-container)' "$cm_dir/calls" || fail "later step ran: $(cat "$cm_dir/calls")"
}

t_go_stops_on_each_init_failure() {
    local c
    for c in exit nonjson subtype denied nobranch two; do
        go_setup "$current-$c"
        case $c in
            exit) echo 1 >"$cm_dir/claude_rc" ;;
            nonjson) echo 'not json at all' >"$cm_dir/claude_out" ;;
            subtype) echo '{"subtype":"error_max_turns","is_error":false,"result":"ran out"}' >"$cm_dir/claude_out" ;;
            denied) echo '{"subtype":"success","is_error":false,"result":"blocked","permission_denials":[{"tool_name":"Bash"},{"tool_name":"Write"}]}' >"$cm_dir/claude_out" ;;
            nobranch) rm -f "$cm_dir/has_after" "$cm_dir/branches_after"
                echo '{"subtype":"success","is_error":false,"result":"Which scope do you want?"}' >"$cm_dir/claude_out" ;;
            two) printf 'feat/5-x\nfeat/5-y\n' >"$cm_dir/has_after"; cp "$cm_dir/has_after" "$cm_dir/branches_after" ;;
        esac
        done_run go 5
        [[ "$cm_status" -eq 1 ]] || fail "$c: exit $cm_status"
        [[ "$(head -n 1 "$cm_dir/err")" == "codeo: go: init: "* || "$(head -n 1 "$cm_dir/err")" == "codeo: go: verify: "* ]] || fail "$c: stderr: $cm_err"
        [[ "$(grep -c '^codeo: ' "$cm_dir/err")" -eq 1 ]] || fail "$c: not one codeo line: $cm_err"
        ! grep -q '^codeo-container.sh' "$cm_dir/calls" || fail "$c: container step ran"
        case $c in
            exit) [[ "$(head -n 1 "$cm_dir/err")" == "codeo: go: init: claude exited 1" ]] || fail "$c: $cm_err" ;;
            nonjson) grep -q 'not JSON' <<<"$cm_err" || fail "$c: $cm_err" ;;
            subtype) grep -q 'error_max_turns' <<<"$cm_err" && grep -q '^    ran out$' "$cm_dir/err" || fail "$c: $cm_err" ;;
            denied) grep -q 'Bash, Write' <<<"$cm_err" || fail "$c: $cm_err" ;;
            nobranch) grep -q '^codeo: go: verify: ' "$cm_dir/err" && grep -q '^    Which scope do you want?$' "$cm_dir/err" || fail "$c: $cm_err" ;;
            two) grep -q '^codeo: go: verify: .*feat/5-x feat/5-y' "$cm_dir/err" || fail "$c: $cm_err" ;;
        esac
    done
}

t_go_moves_the_card_only_from_backlog() {
    go_setup "$current"
    echo Backlog >"$cm_dir/board_status"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "board.sh set 5 ready --from backlog pwd=$cm_dir/clone"
    go_setup "$current-moved"
    echo Backlog >"$cm_dir/board_status"
    echo 4 >"$cm_dir/board_set_rc"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit 4 of board.sh stopped go: $cm_status, err: $cm_err"
    grep -q '^codeo: note: .*#5' <<<"$cm_err" || fail "no note: $cm_err"
    expect_call "board.sh set 5 ready --from backlog pwd=$cm_dir/clone"
    grep -q '^claude ' "$cm_dir/calls" || fail "go did not go on"
    expect_call "codeo-container.sh issue 5 feat/5-x pwd=$cm_home"
}

t_go_names_the_retry_when_the_label_read_fails_after_the_start() {
    go_setup "$current"
    echo codeo-5 >"$cm_dir/psnames"
    touch "$cm_dir/label_fail"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^codeo: go: container: .*the branch is pushed.*codeo go 5 again' <<<"$cm_err" || fail "stderr: $cm_err"
}

t_go_names_the_refusal_when_the_started_container_is_not_the_callers() {
    go_setup "$current"
    echo codeo-alice-5 >"$cm_dir/psnames"
    echo bob >"$cm_dir/owner"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q 'belongs to bob' <<<"$cm_err" || fail "no refusal naming the owner: $cm_err"
    grep -q '^codeo: go: container: the container started; see the line above.*codeo go 5 again' <<<"$cm_err" || fail "stderr: $cm_err"
    [[ "$cm_err" != *"owner could not be read"* ]] || fail "misleading line: $cm_err"
}

t_go_container_failure_says_how_to_retry() {
    go_setup "$current"
    echo 1 >"$cm_dir/status"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_err" == *"codeo: go: container: codeo issue 5 feat/5-x failed; the branch is pushed: retry with codeo issue 5 feat/5-x" ]] || fail "stderr: $cm_err"
}

t_go_passes_kind_and_yes_to_issue() {
    go_setup "$current"
    done_run go 5 --sandbox --yes
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh issue 5 feat/5-x --yes pwd=$cm_home"
}

t_go_keychain_locked_makes_no_other_call() {
    go_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    echo 36 >"$cm_dir/security_status"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "status $cm_status"
    [[ "$cm_err" == "codeo: the login keychain is locked, "* ]] || fail "stderr: $cm_err"
    [[ "$(wc -l <"$cm_dir/calls")" -eq 1 ]] || fail "calls: $(cat "$cm_dir/calls")"
}

t_go_never_passes_bare() {
    go_setup "$current"
    done_run go 5
    ! grep -qE -- "--bare|--dangerously-skip-permissions" <(grep "^claude " "$cm_dir/calls") || fail "claude called with a banned flag"
}


t_go_odd_claude_output_is_one_init_line() {
    local c
    for c in array string number denials_string subtype_number; do
        go_setup "$current-$c"
        case $c in
            array) echo '[{"type":"result","subtype":"success"}]' >"$cm_dir/claude_out" ;;
            string) echo '"hello"' >"$cm_dir/claude_out" ;;
            number) echo '42' >"$cm_dir/claude_out" ;;
            denials_string) echo '{"subtype":"success","is_error":false,"result":"x","permission_denials":"Bash"}' >"$cm_dir/claude_out" ;;
            subtype_number) echo '{"subtype":7,"is_error":false,"result":"x"}' >"$cm_dir/claude_out" ;;
        esac
        done_run go 5
        [[ "$cm_status" -eq 1 ]] || fail "$c: exit $cm_status"
        [[ "$(grep -c '^codeo: go: init: ' "$cm_dir/err")" -eq 1 ]] || fail "$c: stderr: $cm_err"
        ! grep -qi 'jq:' "$cm_dir/err" || fail "$c: raw jq error: $cm_err"
        ! grep -q '^codeo-container.sh' "$cm_dir/calls" || fail "$c: container step ran"
    done
}

t_go_stderr_warning_on_success_is_not_the_path() {
    go_setup "$current"
    printf '#!/bin/bash\necho "warning: noise" >&2\necho home\n' >"$cm_dir/clone/.devcontainer/scripts/role.sh"
    printf '\necho "warning: root noise" >&2\n' >>"$cm_dir/clone/.devcontainer/scripts/codeo-root.sh"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'container: codeo-alice-5\nbranch: feat/5-x' ]] || fail "stdout: $cm_out"
    expect_call "board.sh status 5 pwd=$cm_dir/clone"
}

t_go_creates_a_missing_home() {
    go_setup "$current"
    cm_home="$cm_dir/fresh/codeo"
    done_run go 5
    [[ -d "$cm_home" ]] || fail "home not created: $cm_err"
    ! grep -q '^codeo: go: branch:' "$cm_dir/err" || fail "branch step failed: $cm_err"
    expect_call "board.sh status 5 pwd=$cm_dir/clone"
}

t_go_home_that_cannot_be_created_is_one_home_line() {
    go_setup "$current"
    : >"$cm_dir/afile"
    cm_home="$cm_dir/afile/codeo"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == "codeo: go: home: could not create $cm_home" ]] || fail "stderr: $cm_err"
    ! grep -qE '^(board.sh|claude)' "$cm_dir/calls" || fail "later step ran"
}

t_go_honours_a_custom_ready_name() {
    go_setup "$current"
    echo Go >"$cm_dir/ready_name"
    echo Go >"$cm_dir/board_status"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q '^board.sh set' "$cm_dir/calls" || fail "card moved"
    grep -q '^claude ' "$cm_dir/calls" || fail "no claude call"
}

t_go_custom_backlog_name_is_still_moved() {
    go_setup "$current"
    echo Icebox >"$cm_dir/backlog_name"
    echo Icebox >"$cm_dir/board_status"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "board.sh set 5 ready --from backlog pwd=$cm_dir/clone"
}

t_go_refusal_names_the_configured_names() {
    go_setup "$current"
    echo Go >"$cm_dir/ready_name"
    echo Icebox >"$cm_dir/backlog_name"
    echo Done >"$cm_dir/board_status"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == "codeo: go: board: the card of #5 is Done, not Go or Icebox; nothing started" ]] || fail "stderr: $cm_err"
}

t_go_shows_the_last_claude_stderr_line() {
    go_setup "$current"
    echo 1 >"$cm_dir/claude_rc"
    printf 'first\nnot logged in\n\n' >"$cm_dir/claude_err"
    echo '{"result":"partial"}' >"$cm_dir/claude_out"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$(head -n 1 "$cm_dir/err")" == "codeo: go: init: claude exited 1: not logged in" ]] || fail "stderr: $cm_err"
    [[ "$(grep -c '^codeo: ' "$cm_dir/err")" -eq 1 ]] || fail "not one codeo line: $cm_err"
    grep -q '^    partial$' "$cm_dir/err" || fail "result text missing: $cm_err"
}

t_go_board_stderr_is_not_the_status() {
    go_setup "$current"
    echo "warning: gh is out of date" >"$cm_dir/board_warn"
    done_run go 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q '^board.sh set' "$cm_dir/calls" || fail "card moved"
    grep -q '^claude ' "$cm_dir/calls" || fail "no claude call"
}

t_go_names_a_sandbox_by_kind() {
    go_setup "$current"
    done_run go 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == $'sandbox: codeo-5\nbranch: feat/5-x' ]] || fail "flag: $cm_out"
    go_setup "$current-saved"
    echo sandbox >"$cm_home/default"
    done_run go 5
    [[ "$cm_out" == $'sandbox: codeo-5\nbranch: feat/5-x' ]] || fail "saved default: $cm_out"
    go_setup "$current-override"
    echo sandbox >"$cm_home/default"
    done_run go 5 --container
    [[ "$cm_out" == $'container: codeo-alice-5\nbranch: feat/5-x' ]] || fail "--container: $cm_out"
}

t_update_finishes_with_stdout_closed() {
    update_setup "$current"
    cat >"$cm_dir/wrap" <<STUB
#!/bin/bash
exec "$bash_abs" "$cm_dir/inst/codeo" "\$@" >&-
STUB
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q 'new codeo-container.sh' "$cm_home/codeo-container.sh" || fail "container script not replaced"
    grep -q 'new codeo-sandbox.sh' "$cm_home/codeo-sandbox.sh" || fail "sandbox script not replaced"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
}

t_keychain_missing_file_goes_on() {
    cm_setup "$current"
    echo Darwin >"$cm_dir/uname_out"
    echo 36 >"$cm_dir/security_status"
    cm_clone "$cm_dir/clone" stray
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run done 5
    if grep -q "keychain is locked" <<<"$cm_err"; then fail "locked message without a keychain file: $cm_err"; fi
    grep -qF "is not a codeo home checkout" <<<"$cm_err" || fail "did not go on: $cm_err"
}

# The stream the init check reads: noise, a hook event, then the init event.
init_stream() {
    printf 'warning: not json\n{"type":"system","subtype":"hook"}\n'
    printf '{"type":"system","subtype":"init","slash_commands":%s}\n' "$1"
}

t_init_check_finds_codeo_init_past_noise() {
    local msg
    msg=$(check_init_command "$(init_stream '["codeo:init","x"]')") || fail "refused a stream holding codeo:init: $msg"
}

t_init_check_names_slash_commands_seen() {
    local msg
    if msg=$(check_init_command "$(init_stream '["x","y"]')"); then
        fail "accepted a stream without codeo:init"
    else
        [[ "$msg" == *'["x","y"]'* ]] || fail "message does not name the slash_commands seen: $msg"
    fi
    if msg=$(check_init_command 'warning: only noise'); then
        fail "accepted a stream with no init event"
    else
        [[ "$msg" == *"no system init event"* ]] || fail "no-init message: $msg"
    fi
}

# check_init_command <stream>: succeeds when the first system init event in the stream, read line by
# line and skipping any line that is not JSON, lists codeo:init; otherwise prints why and fails.
check_init_command() {
    local init
    init=$(printf '%s\n' "$1" |
        jq -R -c 'fromjson? | select(type == "object" and .type == "system" and .subtype == "init")' |
        head -n 1) || true
    if [[ -z "$init" ]]; then
        printf 'no system init event found in claude output: %s\n' "${1:0:300}"
        return 1
    fi
    if ! printf '%s' "$init" | jq -e '.slash_commands | index("codeo:init")' >/dev/null 2>&1; then
        printf 'slash_commands lacks codeo:init, got: %s\n' "$(printf '%s' "$init" | jq -c '.slash_commands')"
        return 1
    fi
}

# Live check, skipped unless CODEO_LIVE_CLAUDE=1: the real claude on the real PATH, run from a scratch
# directory, lists the plugin's codeo:init slash command in its init event. No issue is touched.
t_live_claude_lists_the_init_command() {
    if [[ "${CODEO_LIVE_CLAUDE:-}" != 1 ]]; then
        echo "skip $current (set CODEO_LIVE_CLAUDE=1 to run)"
        return 0
    fi
    command -v claude >/dev/null 2>&1 || { fail "claude is not on PATH"; return 0; }
    command -v jq >/dev/null 2>&1 || { fail "jq is not on PATH"; return 0; }
    local dir out msg
    dir="$scratch/live"
    mkdir -p "$dir"
    out=$(cd "$dir" && claude -p "hello" --output-format stream-json --verbose --max-turns 1 \
        2>"$dir/stderr") || true
    msg=$(check_init_command "$out") || fail "$msg (stderr: $(head -c 300 "$dir/stderr"))"
}

# cm_fakeclone <origin> [nodockerfile]: a fake clone in $cm_dir/clone that the git stub reports as the work tree
# root, with the given origin and, unless the second argument is given, a .devcontainer/Dockerfile.
cm_fakeclone() {
    mkdir -p "$cm_dir/clone/.devcontainer"
    [[ -n "${2:-}" ]] || : >"$cm_dir/clone/.devcontainer/Dockerfile"
    printf '%s\n' "$cm_dir/clone" >"$cm_dir/toplevel"
    printf '%s\n' "$1" >"$cm_dir/origin"
}

# cm_checkout: the checkout= field the last script stub recorded.
cm_checkout() {
    local e
    e=$(cat "$cm_dir/env" 2>/dev/null || true)
    e=${e#* checkout=}
    printf '%s\n' "${e% sbx=*}"
}

t_home_passes_the_clone_it_was_started_in() {
    cm_setup "$current"
    cm_fakeclone git@github.com:kbajpai/codeo.git
    cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(cm_checkout)" == "$cm_dir/clone" ]] || fail "checkout is '$(cm_checkout)'"
}

t_home_passes_the_clone_whatever_the_case_of_its_origin() {
    cm_setup "$current"
    cm_fakeclone git@github.com:KBajpai/Codeo.git
    cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(cm_checkout)" == "$cm_dir/clone" ]] || fail "checkout is '$(cm_checkout)'"
}

t_home_passes_nothing_from_another_repository() {
    cm_setup "$current"
    cm_fakeclone git@github.com:someone/other.git
    cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -z "$(cm_checkout)" ]] || fail "checkout is '$(cm_checkout)'"
}

t_home_passes_nothing_without_a_dockerfile() {
    cm_setup "$current"
    cm_fakeclone https://github.com/kbajpai/codeo/ nodockerfile
    cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -z "$(cm_checkout)" ]] || fail "checkout is '$(cm_checkout)'"
}

t_home_passes_nothing_when_repo_url_is_set() {
    cm_setup "$current"
    cm_fakeclone https://github.com/kbajpai/codeo.git
    CODEO_REPO_URL=https://github.com/kbajpai/codeo.git cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -z "$(cm_checkout)" ]] || fail "checkout is '$(cm_checkout)'"
}

t_issue_passes_the_clone_for_a_container_not_a_sandbox() {
    cm_setup "$current"
    cm_fakeclone https://github.com/kbajpai/codeo.git
    cm_run issue 5 fix/x --container
    [[ "$cm_status" -eq 0 ]] || fail "container: exit $cm_status, err: $cm_err"
    [[ "$(cm_checkout)" == "$cm_dir/clone" ]] || fail "container: checkout is '$(cm_checkout)'"
    cm_run issue 5 fix/x --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "sandbox: exit $cm_status, err: $cm_err"
    [[ -z "$(cm_checkout)" ]] || fail "sandbox: checkout is '$(cm_checkout)'"
}

t_an_inherited_codeo_checkout_is_dropped() {
    cm_setup "$current"
    CODEO_CHECKOUT=/some/where cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -z "$(cm_checkout)" ]] || fail "checkout is '$(cm_checkout)'"
}

t_every_fetch_has_timeouts() {
    update_setup "$current"
    rm -f "$cm_home"/*.sh
    cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "home: exit $cm_status, err: $cm_err"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "update: exit $cm_status, err: $cm_err"
    local n=0 line
    while IFS= read -r line; do
        n=$((n + 1))
        [[ "$line" == *"--connect-timeout 10"* && "$line" == *"--max-time 60"* ]] || fail "no timeouts: $line"
    done < <(grep '^curl ' "$cm_dir/calls")
    [[ "$n" -ge 10 ]] || fail "want the downloads of update and home, saw $n curl calls"
}

t_update_hung_fetch_ends_within_the_timeout() {
    update_setup "$current"
    local timeout_abs before
    timeout_abs=$(command -v timeout)
    sed -e 's/^fetch_connect_timeout=.*/fetch_connect_timeout=1/' -e 's/^fetch_max_time=.*/fetch_max_time=2/' "$cm_dir/inst/codeo" >"$cm_dir/inst/codeo.short"
    mv "$cm_dir/inst/codeo.short" "$cm_dir/inst/codeo"
    printf '#!/bin/bash\nexec "%s" 30 "%s" "%s/inst/codeo" "$@"\n' "$timeout_abs" "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    touch "$cm_dir/hang_codeo-pool.sh"
    before=$(update_snapshot)
    SECONDS=0
    cm_run update
    [[ "$SECONDS" -lt 15 ]] || fail "took $SECONDS seconds"
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1; err: $cm_err"
    [[ "$cm_err" == "codeo: could not download "*"codeo-pool.sh; nothing changed" ]] || fail "stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "installed files changed"
}

t_update_help_scopes_releases_to_codeos_own_repository() {
    cm_setup "$current"
    cm_run update --help
    [[ "$cm_status" -eq 0 ]] || fail "update --help: exit $cm_status; err: $cm_err"
    local desc=${cm_out#*DESCRIPTION} before
    before=${desc%%--version*}
    [[ "$before" == *"in codeo's own repository"* ]] || fail "no 'in codeo's own repository' before --version"
    [[ "$cm_out" == *CODEO_RAW_URL* ]] || fail "no CODEO_RAW_URL"
    [[ "$cm_out" == *"SHA256SUMS is not checked"* ]] || fail "no 'SHA256SUMS is not checked'"
    [[ "$cm_out" == *"missing or differing completion"* || "$cm_out" == *"Would install"* ]] || fail "no missing-or-differing completion in the help"
}

t_update_raw_url_with_an_adopted_command_skips_the_sums() {
    adopted_setup "$current"
    CODEO_RAW_URL=https://example.test/x/ cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    local calls bad
    calls=$(grep '^curl ' "$cm_dir/calls" || true)
    [[ -n "$calls" ]] || fail "no curl call"
    bad=$(grep -v ' https://example.test/x/' <<<"$calls" || true)
    [[ -z "$bad" ]] || fail "a curl URL is not under CODEO_RAW_URL: $bad"
    ! grep -q 'raw.githubusercontent.com' "$cm_dir/calls" || fail "raw.githubusercontent.com used: $(cat "$cm_dir/calls")"
    ! grep -q '^git ls-remote' "$cm_dir/calls" || fail "git ls-remote ran"
    ! grep -q 'SHA256SUMS' "$cm_dir/calls" || fail "the sums were fetched: $(cat "$cm_dir/calls")"
    [[ "$cm_err" == "codeo: note: CODEO_RAW_URL is set; the downloads were not verified" ]] || fail "stderr: $cm_err"
}

t_update_adopted_project_sums_500_refuses() {
    adopted_setup "$current"
    echo 500 >"$cm_dir/status_SHA256SUMS"
    local before
    before=$(update_snapshot)
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    [[ "$cm_err" == "codeo: could not fetch SHA256SUMS: HTTP 500; nothing changed" ]] || fail "stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "installed files changed"
}

t_updating_docs_have_no_known_wording_defects() {
    local f
    ! grep -qF 'the files it downloaded' "$repo/docs/updating.md" || fail "docs/updating.md says 'the files it downloaded'"
    for f in docs/updating.md CHANGELOG.md .devcontainer/README.md changelog.d/289.md; do
        ! grep -qE '(^|[ `])codeo --check' "$repo/$f" || fail "$f names 'codeo --check' (the verb is 'codeo update --check')"
    done
}

cases=(
    t_shell_ignores_another_owners_legacy_named_container
    t_rm_ignores_another_owners_legacy_named_container
    t_resolve_reads_no_label_when_the_listing_fails
    t_update_help_scopes_releases_to_codeos_own_repository
    t_home_passes_the_clone_it_was_started_in
    t_every_fetch_has_timeouts
    t_update_hung_fetch_ends_within_the_timeout
    t_home_passes_the_clone_whatever_the_case_of_its_origin
    t_home_passes_nothing_from_another_repository
    t_home_passes_nothing_without_a_dockerfile
    t_home_passes_nothing_when_repo_url_is_set
    t_issue_passes_the_clone_for_a_container_not_a_sandbox
    t_an_inherited_codeo_checkout_is_dropped
    t_no_args_usage
    t_unknown_command_usage
    t_bad_number_usage
    t_bad_branch_usage
    t_missing_arg_usage
    t_home_runs_script
    t_serve_runs_script
    t_serve_bad_arguments_are_usage_errors
    t_serve_pool_verbs_run_scripts
    t_serve_pool_bad_arguments_are_usage_errors
    t_serve_downloads_missing_pool_script
    t_serve_downloads_missing_script
    t_codeo_issue_does_not_need_codeo_serve_sh
    t_codeo_serve_needs_it
    t_serve_pool_verbs_fetch_only_the_pool_script
    t_runs_from_any_directory
    t_issue_with_branch
    t_issue_accepts_valid_branch
    t_issue_rebuild_flag
    t_the_image_check_fix_text_is_accepted_with_a_sandbox_default
    t_home_bad_flag_usage
    t_issue_branch_lookup_one
    t_issue_lookup_none
    t_issue_lookup_several
    t_shell_container
    t_first_use_downloads
    t_creates_home
    t_help_lists_commands
    t_executable_bash
    t_suite_covers
    t_exit_status_passthrough
    t_download_failure
    t_download_not_script
    t_lookup_clone_atomic
    t_lookup_checks_file_without_blob
    t_concurrent_first_use
    t_lookup_repoints_clone_at_url
    t_lookup_uses_lstrip
    t_issue_sandbox_flag
    t_issue_default_sandbox
    t_issue_rebuild_sandbox_usage
    t_default_show_and_save
    t_shell_sandbox
    t_shell_neither
    t_shell_both
    t_shell_container_found
    t_open_sandbox
    t_open_container_refused
    t_run_path_has_no_host_programs
    t_no_docker_program
    t_sandbox_uses_home_clone
    t_list_rows
    t_list_empty
    t_list_no_programs
    t_list_docker_down
    t_list_sbx_down
    t_list_one_down_nothing_shown
    t_shell_listing_down_nothing_found
    t_rm_listing_down_nothing_found
    t_shell_docker_down_sandbox_found
    t_shell_docker_down_sandbox_flag
    t_home_rebuild_twice_usage
    t_lookup_quiet_git
    t_lookup_branch_list_failure
    t_credentials_in_the_repo_url_never_reach_a_message
    t_help_names_kind_flags
    t_rm_refusal_stops_started_container
    t_rm_container_not_found
    t_rm_unlisted_state_not_stopped_by_us
    t_rm_one_listing_fails_needs_a_kind
    t_comments_within_120_columns
    t_list_extra_args_usage
    t_host_kinds_exact_name
    t_rm_sandbox
    t_rm_sandbox_hints
    t_rm_sandbox_force_gone
    t_rm_sandbox_no_hint_on_die
    t_rm_sandbox_no_branches_hint
    t_rm_sandbox_work_refusal_hint
    t_rm_sandbox_interrupt_replays_stderr
    t_rm_sandbox_force
    t_rm_usage
    t_rm_container_clean
    t_rm_restarts_running_container_and_reads_again
    t_rm_write_after_check_refused
    t_rm_restart_fails
    t_rm_started_container_not_restarted
    t_rm_container_untracked
    t_rm_check_prunes_and_sees_untracked
    t_rm_container_unpushed
    t_rm_container_stash
    t_rm_container_detached
    t_rm_container_detached_pushed
    t_rm_container_cuts_at_ten
    t_rm_exec_failure_is_not_clean
    t_rm_container_force
    t_rm_container_cannot_check
    t_rm_image_failure_warns
    t_rm_removal_failure_dies
    t_rm_stopped_container_started_first
    t_rm_container_detected
    t_update_replaces_three
    t_update_prints_get_and_hit_lines
    t_update_already_newest
    t_update_same_version_files_differ
    t_update_without_cmp_refused
    t_update_quiet
    t_update_colour
    t_update_skew_line
    t_update_size_format
    t_check_exits_0_when_current
    t_check_lists_files_and_exits_100_when_behind
    t_check_changes_nothing
    t_check_same_version_differing_files_is_behind
    t_check_skew_line_is_last
    t_check_without_codeo_home
    t_check_failures_are_1_not_100
    t_check_man_page_problem_is_a_note
    t_check_quiet_is_exit_code_only
    t_check_missing_completion_is_a_change
    t_check_stale_completion_is_a_change
    t_check_completion_not_listed_when_a_file_differs
    t_check_quiet_completion_exit_code
    t_update_old_download_says_unknown
    t_update_failed_download_changes_nothing
    t_update_empty_file_refused
    t_update_not_a_script_refused
    t_update_without_scripts
    t_update_usage_extra_args
    t_update_installs_codeo_host
    t_update_installs_completions
    t_update_check_writes_no_completion
    t_update_quiet_silences_completion_lines
    t_update_completion_failure_keeps_the_update_successful
    t_update_completion_empty_output_is_refused
    t_update_completion_not_a_comment_is_refused
    t_update_completion_unwritable_directory
    t_update_completion_home_unset
    t_update_quiet_silences_completion_notes
    t_check_home_unset_notes_and_lists_nothing
    t_update_non_executable_identical_script_is_installed
    t_update_installs_the_man_page
    t_bootstrap_installs_a_missing_man_page
    t_bootstrap_leaves_an_existing_page
    t_bootstrap_without_home_is_silent
    t_bootstrap_unwritable_is_silent
    t_bootstrap_is_skipped_by_update
    t_bootstrap_is_skipped_for_the_update_completion_run
    t_update_completion_run_is_told_not_to_write_the_man_page
    t_one_update_from_a_codeo_without_the_man_page_installs_it
    t_update_man_page_download_failure_is_a_note
    t_update_man_page_not_roff_is_a_note
    t_update_man_dir_unwritable_is_a_note
    t_update_man_page_mv_failure_is_a_note
    t_update_script_failure_leaves_the_man_page
    t_update_man_note_with_stderr_closed
    t_update_man_page_without_home_is_a_note
    t_first_use_downloads_codeo_host
    t_update_through_symlink
    t_update_through_symlink_without_readlink_f
    t_update_through_relative_symlink_chain
    t_update_run_by_bare_name
    t_update_with_cdpath_set
    t_codeo_has_no_readlink_f
    t_relative_codeo_home
    t_relative_codeo_home_rm
    t_relative_overrides_made_absolute
    t_home_checkout_collision
    t_home_checkout_collision_git_file
    t_home_checkout_collision_stops_go_and_sandbox_done
    t_default_mkdir_failure_is_one_line
    t_home_unset
    t_home_dir_uncreatable
    t_rebuild_saved_sandbox_usage
    t_shell_home_sandbox_usage
    t_rm_force_container_gone
    t_rm_force_missing_container_rm_succeeds
    t_rm_force_unchecked_container_counts_as_removed
    t_rm_report_joins_items
    t_rm_bind_mount_without_volume_says_nothing
    t_rm_force_failing_rm_still_listed_dies
    t_rm_pr_head_delivered
    t_rm_pr_head_detached_delivered
    t_rm_pr_fetch_fails
    t_rm_commits_under_no_ref_refuse
    t_rm_volume_failure_says_container_removed
    t_rm_container_not_found_force
    t_rm_force_volume_only
    t_rm_force_listing_fails
    t_rm_bind_mount_keeps_volume
    t_rm_bind_mount_force
    t_rm_inspect_fails
    t_rm_inspect_fails_no_restart
    t_rm_inspect_fails_stops_started_container
    t_rm_reports_a_failed_stop
    t_rm_force_does_not_report_a_failed_stop
    t_codeo_sbx_honoured
    t_issue_lookup_invalid_branch
    t_issue_yes_passthrough
    t_yes_refused_elsewhere
    t_usage_and_help_list_yes
    t_version_flags_print_the_constant
    t_version_equals_plugin_json
    t_version_extra_args_usage
    t_help_and_usage_list_version
    t_keychain_locked_stops_before_any_call
    t_home_go_and_done_refuse_on_a_worker
    t_home_go_and_done_go_on_on_a_controller_and_an_unconfigured_host
    t_a_worker_still_runs_issue_shell_and_rm
    t_serve_home_beats_codeo_home_for_the_role
    t_keychain_unlocked_goes_on
    t_keychain_skipped_off_macos
    t_home_clone_refuses_a_non_home_checkout
    t_home_clone_env_wins_over_cwd
    t_bad_arguments_are_usage_before_the_keychain
    t_usage_and_help_list_go_and_done
    t_rm_container_marks
    t_rm_refused_marks_nothing
    t_rm_kept_volume_marks_container_and_image
    t_rm_sandbox_marks_nothing_in_codeo
    t_rm_tracker_failure_is_ignored
    t_rm_refuses_another_owners_container
    t_rm_refuses_even_with_force
    t_rm_override_requires_words
    t_rm_override_records_then_removes
    t_override_with_old_tracker_names_update
    t_rm_without_a_login_refuses
    t_rm_with_a_failing_gh_names_the_keychain_fix
    t_rm_refuses_a_container_labelled_with_the_os_user
    t_rm_refuses_when_the_owner_cannot_be_read
    t_rm_finds_own_container
    t_rm_finds_legacy_container
    t_list_shows_only_own_and_legacy
    t_list_shows_an_unlabelled_container_as_unowned
    t_list_skips_another_owners_legacy_named_container_without_exec
    t_list_prints_one_row_for_an_issue_the_caller_owns
    t_go_refuses_an_unowned_container
    t_rm_reads_the_clone_folder_named_for_the_issue
    t_rm_repo_follows_codeo_repo_url
    t_rm_home_container_reads_the_home_folder
    t_list_reads_the_branch_of_a_running_owner_container
    t_rm_force_without_container_refuses_a_foreign_volume
    t_rm_force_without_container_removes_an_own_or_unlabeled_volume
    t_rm_force_without_container_refuses_an_unreadable_volume
    t_rm_force_gates_a_volume_the_container_does_not_mount
    t_rm_force_gates_when_the_mount_cannot_be_read
    t_rm_force_still_removes_its_own_volume_and_image
    t_rm_refuses_a_foreign_volume_before_removing_the_container
    t_rm_of_a_bind_mounted_container_ignores_an_unlabelled_volume_of_its_name
    t_rm_records_a_second_override_owner_found_at_the_volume
    t_go_prints_the_resolved_name
    t_rm_marks_against_the_default_repository_from_a_fork_checkout
    t_rm_passes_a_set_repository_to_the_tracker_unchanged
    t_first_use_downloads_tracker
    t_rm_container_fetches_missing_tracker
    t_rm_container_tracker_download_fails_but_removes
    t_rm_container_with_git_checkout_home_goes_ahead
    t_done_removes_when_every_proof_passes
    t_done_names_the_failed_proof_and_removes_nothing
    t_done_unsaved_work_still_refuses
    t_shell_uses_a_tty_and_runs_on_the_holder
    t_shell_runs_on_the_holder_from_the_home
    t_a_pool_conf_without_the_pool_script_says_so_and_goes_local
    t_pool_holder_removes_its_temp_file_on_interrupt
    t_shell_local_holder_is_today
    t_remote_holder_does_not_win_over_a_local_sandbox
    t_failed_lookup_with_a_local_sandbox_stops_for_an_unanswered_or_ambiguous_holder
    t_remote_holder_with_container_flag_or_no_sandbox_runs_remotely
    t_rm_passes_force_and_runs_on_the_holder
    t_rm_stops_when_no_host_holds_it
    t_rm_stops_when_two_hosts_hold_it_even_with_force
    t_rm_stops_when_a_host_did_not_answer_even_with_force
    t_rm_force_cleans_a_leftover_when_no_host_holds_it
    t_rm_container_without_a_holder_reports_the_local_message
    t_shell_names_docker_when_this_docker_did_not_answer
    t_sandbox_flag_stays_local
    t_done_proves_locally_removes_remotely_and_records_locally
    t_done_remote_failure_records_nothing
    t_done_removes_nothing_when_the_proof_fails
    t_done_local_holder_removes_here
    t_done_container_not_found_records_nothing
    t_done_record_failure_warns_and_exits_zero
    t_done_passes_the_kind_flag_to_rm
    t_done_sandbox_end_failure_records_nothing
    t_done_never_passes_force
    t_done_dies_with_codeo_roots_line
    t_go_runs_the_steps_in_order
    t_go_ready_card_is_not_moved
    t_go_missing_jq_stops_before_the_board
    t_go_missing_claude_stops_before_the_board
    t_go_board_set_failure_stops_before_claude
    t_go_none_and_unset_cards_are_set_to_ready
    t_go_refuses_a_card_past_ready
    t_go_without_a_board_skips_the_move
    t_go_existing_branch_stops_before_the_board
    t_go_stops_on_each_init_failure
    t_go_container_failure_says_how_to_retry
    t_go_moves_the_card_only_from_backlog
    t_go_names_the_retry_when_the_label_read_fails_after_the_start
    t_go_names_the_refusal_when_the_started_container_is_not_the_callers
    t_go_passes_kind_and_yes_to_issue
    t_go_keychain_locked_makes_no_other_call
    t_go_never_passes_bare
    t_go_odd_claude_output_is_one_init_line
    t_go_stderr_warning_on_success_is_not_the_path
    t_go_creates_a_missing_home
    t_go_home_that_cannot_be_created_is_one_home_line
    t_go_honours_a_custom_ready_name
    t_go_custom_backlog_name_is_still_moved
    t_go_refusal_names_the_configured_names
    t_go_shows_the_last_claude_stderr_line
    t_go_board_stderr_is_not_the_status
    t_go_names_a_sandbox_by_kind
    t_update_finishes_with_stdout_closed
    t_update_downloads_the_highest_release_tag
    t_update_version_flag_picks_a_release
    t_update_unknown_release_refused
    t_update_version_older_than_the_pool_keeps_the_installed_script
    t_update_version_still_dies_for_another_missing_file
    t_update_unreadable_releases_refused
    t_update_raw_url_is_the_whole_base
    t_update_adopted_project_follows_its_base_branch
    t_update_adopted_project_ignores_its_own_tags
    t_update_adopted_project_version_flag_refused
    t_update_adopted_project_without_sums_is_silent
    t_check_adopted_project
    t_update_current_host_installs_missing_completions
    t_update_rewrites_a_stale_completion
    t_update_usage_errors
    t_update_verifies_every_download
    t_update_checksum_mismatch_changes_nothing
    t_update_sums_missing_a_file_refused
    t_update_no_sums_is_one_note
    t_update_sums_fetch_failure_refuses
    t_update_raw_url_with_an_adopted_command_skips_the_sums
    t_update_adopted_project_sums_500_refuses
    t_updating_docs_have_no_known_wording_defects
    t_update_raw_url_skips_the_sums
    t_update_sums_formats
    t_update_never_runs_the_projects_root_script
    t_plugin_root_matches_codeo_root_sh
    t_update_shasum_fallback
    t_update_failure_at_any_mv_changes_nothing
    t_update_signal_during_swap_changes_nothing
    t_update_interrupt_inside_mv_changes_nothing
    t_update_rollback_failure_names_files
    t_update_rollback_failure_one_each
    t_keychain_missing_file_goes_on
    t_init_check_finds_codeo_init_past_noise
    t_init_check_names_slash_commands_seen
    t_live_claude_lists_the_init_command
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
