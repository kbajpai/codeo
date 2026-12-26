#!/usr/bin/env bash
# Guards the shared GitHub-authentication block (# gh-auth:begin ... # gh-auth:end) of install.sh: token lookup and
# validation, the `curl -K -` config, the scoped git credential helper environment. The block is extracted and
# sourced in a scratch environment, so no real gh, git or network is touched. Each case is a function named in the
# final cases=( ... ) array.
#
#   bash tests/gh-auth.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>" line per
# problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
bash_abs=$(command -v bash)

failures=0
current=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$scratch"' EXIT

# The system programs a case may use are a mirror under the scratch directory, never a system directory on a PATH;
# gh is hidden from it, so only a case's own stub answers.
# shellcheck source=tests/fixtures/system-mirror.sh
source "$repo/tests/fixtures/system-mirror.sh"
system_hidden+=(gh)
sys_mirror="$scratch/sys"
system_mirror "$sys_mirror"

# extract_block <file>: the lines of <file> from # gh-auth:begin to # gh-auth:end, markers included.
extract_block() { sed -n '/^# gh-auth:begin$/,/^# gh-auth:end$/p' "$1"; }

block="$scratch/block.sh"
extract_block "$repo/install.sh" >"$block"

# setup <name>: a scratch dir sc with bin/ holding a stub gh (prints $STUB_GH_TOKEN for `auth token`).
setup() {
    sc="$scratch/$1"
    rm -rf "$sc"
    mkdir -p "$sc/bin"
    cat >"$sc/bin/gh" <<'STUB'
#!/usr/bin/env bash
# With STUB_GH_COUNT_FILE set, each call is counted and the answer is "<token>-<call number>", so a token read
# from a cache is told apart from one gh was asked for again.
if [[ ${1:-} == auth && ${2:-} == token ]]; then
    if [[ -n ${STUB_GH_COUNT_FILE:-} ]]; then
        n=$(($(cat "$STUB_GH_COUNT_FILE" 2>/dev/null || echo 0) + 1))
        echo "$n" >"$STUB_GH_COUNT_FILE"
        printf '%s-%s' "${STUB_GH_TOKEN:-}" "$n"
    else
        printf '%s' "${STUB_GH_TOKEN:-}"
    fi
fi
exit 0
STUB
    chmod +x "$sc/bin/gh"
}

# run_block <script>: run <script> in bash with the block sourced, a clean environment (plus the VAR=value words in
# run_env) and the scratch bin/ ahead of the system PATH. Sets rb_out, rb_err, rb_rc.
run_env=()
run_block() {
    rb_rc=0
    env -i PATH="$sc/bin:${gh_path:-$sys_mirror}" HOME="$sc" ${run_env[@]+"${run_env[@]}"} "$bash_abs" -c "source '$block'; $1" \
        >"$sc/out" 2>"$sc/err" || rb_rc=$?
    rb_out=$(cat "$sc/out")
    [[ $rb_rc -le 1 ]] || fail "block run exited $rb_rc: $(cat "$sc/err")"
    rb_err=$(cat "$sc/err")
}

t_block_present() {
    [[ -s $block ]] || { fail "install.sh has no gh-auth block"; return; }
    [[ $(head -n1 "$block") == '# gh-auth:begin' && $(tail -n1 "$block") == '# gh-auth:end' ]] || fail "markers misplaced"
    grep -q '^gh_msg_prefix=' "$block" || fail "block has no gh_msg_prefix"
}

t_token_precedence() {
    setup precedence
    run_env=(GH_TOKEN=aaa GITHUB_TOKEN=bbb STUB_GH_TOKEN=ccc)
    run_block 'gh_token_load; echo "rc=$? tok=$gh_tok"'
    [[ $rb_out == 'rc=0 tok=aaa' ]] || fail "GH_TOKEN should win: $rb_out"
    run_env=(GITHUB_TOKEN=bbb STUB_GH_TOKEN=ccc)
    run_block 'gh_token_load; echo "rc=$? tok=$gh_tok"'
    [[ $rb_out == 'rc=0 tok=bbb' ]] || fail "GITHUB_TOKEN should beat gh: $rb_out"
    run_env=(STUB_GH_TOKEN=ccc)
    run_block 'gh_token_load; echo "rc=$? tok=$gh_tok"'
    [[ $rb_out == 'rc=0 tok=ccc' ]] || fail "gh auth token should be the last source: $rb_out"
    run_env=()
    run_block 'gh_token_load && echo yes || echo "rc=$? tok=[$gh_tok]"'
    [[ $rb_out == 'rc=1 tok=[]' ]] || fail "no token should return 1 and leave gh_tok empty: $rb_out"
    gh_path=$sys_mirror
    run_env=(STUB_GH_TOKEN=ccc "STUB_GH_COUNT_FILE=$sc/count")
    run_block 'gh_token_load; gh_token_load; echo "tok=$gh_tok"'
    [[ $rb_out == 'tok=ccc-1' ]] || fail "a second load should keep the first answer, not ask gh again: $rb_out"
    [[ "$(<"$sc/count")" == 1 ]] || fail "gh was run $(<"$sc/count") times, want 1"
}

t_token_trimmed_and_validated() {
    setup trim
    run_env=(GH_TOKEN="  abc123
")
    run_block 'gh_token_load; echo "tok=[$gh_tok]"'
    [[ $rb_out == 'tok=[abc123]' ]] || fail "surrounding whitespace and newline should be trimmed: $rb_out"
    local bad
    for bad in $'ab\ncd' 'ab"cd' 'ab cd' $'ab\rcd'; do
        run_env=("GH_TOKEN=$bad" GITHUB_TOKEN=next)
        run_block 'gh_token_load; echo "tok=[$gh_tok]"'
        [[ $rb_out == 'tok=[next]' ]] || fail "a bad GH_TOKEN should be skipped for the next source: $rb_out"
        [[ $rb_err == *GH_TOKEN* ]] || fail "the note should name GH_TOKEN: $rb_err"
        [[ $rb_err != *"$bad"* && $rb_err != *ab* ]] || fail "the note should not contain the value: $rb_err"
        [[ $(printf '%s\n' "$rb_err" | wc -l) -eq 1 ]] || fail "want one stderr line: $rb_err"
    done
    run_env=(GH_TOKEN='x"y')
    run_block 'gh_token_load && echo yes || echo "none [$gh_tok]"'
    [[ $rb_out == 'none []' ]] || fail "a lone bad token should leave no token: $rb_out"
}

t_curl_config_shape() {
    setup curlcfg
    run_env=(GH_TOKEN=tok_1.2-3)
    run_block 'gh_token_load; gh_curl_config'
    local want='header = "Authorization: Bearer tok_1.2-3"
header = "Accept: application/vnd.github.raw"
header = "X-GitHub-Api-Version: 2022-11-28"'
    [[ $rb_out == "$want" ]] || fail "config shape: $rb_out"
    [[ $(grep -o 'tok_1.2-3' "$sc/out" | wc -l) -eq 1 ]] || fail "the token should appear once"
}

t_git_env_shape() {
    setup gitenv
    local kind out
    for kind in gh token; do
        run_env=(GH_TOKEN=sekret)
        run_block "gh_token_load; gh_git_env $kind"
        out=$rb_out
        [[ $out != *sekret* ]] || fail "$kind: the env lines leak the token"
        [[ $out == *$'GIT_CONFIG_COUNT=2'* ]] || fail "$kind: COUNT 2 missing: $out"
        [[ $out == *$'GIT_CONFIG_KEY_0=credential.https://github.com.helper'* ]] || fail "$kind: KEY_0: $out"
        [[ $out == *$'\nGIT_CONFIG_VALUE_0=\n'* || $out == GIT_CONFIG_VALUE_0=$'\n'* ]] || fail "$kind: VALUE_0 should be empty: $out"
        [[ $out == *$'GIT_CONFIG_KEY_1=credential.https://github.com.helper'* ]] || fail "$kind: KEY_1: $out"
    done
    run_env=(GH_TOKEN=sekret)
    run_block 'gh_git_env gh | grep VALUE_1'
    [[ $rb_out == 'GIT_CONFIG_VALUE_1=!gh auth git-credential' ]] || fail "gh helper: $rb_out"
    run_block 'gh_git_env token | grep VALUE_1'
    [[ $rb_out == 'GIT_CONFIG_VALUE_1=!f() { echo username=x-access-token; echo "password=$GH_TOKEN"; }; f' ]] || fail "token helper: $rb_out"
}

t_git_env_continues_count() {
    setup gitcount
    run_env=(GH_TOKEN=sekret GIT_CONFIG_COUNT=1)
    run_block 'gh_git_env gh'
    [[ $rb_out == *GIT_CONFIG_KEY_1=* && $rb_out == *GIT_CONFIG_KEY_2=* && $rb_out == *GIT_CONFIG_COUNT=3* ]] || fail "indices 1,2 and COUNT 3 wanted: $rb_out"
    [[ $rb_out != *KEY_0=* ]] || fail "KEY_0 belongs to the caller: $rb_out"
    run_block 'gh_git_env gh 5'
    [[ $rb_out == *GIT_CONFIG_KEY_5=* && $rb_out == *GIT_CONFIG_COUNT=7* ]] || fail "explicit first index: $rb_out"
}

t_git_run_scopes_the_token() {
    setup gitrun
    run_env=(GH_TOKEN=sekret)
    run_block 'gh_token_load; gh_git_run bash -c '"'"'printf "%s|%s|%s" "$GH_TOKEN" "$GIT_CONFIG_COUNT" "$GIT_CONFIG_VALUE_1"'"'"'; echo; echo "after=[${GH_TOKEN-unset}] count=[${GIT_CONFIG_COUNT-unset}]"'
    [[ $rb_out == *'sekret|2|!gh auth git-credential'* ]] || fail "inside: $rb_out"
    [[ $rb_out == *'after=[sekret] count=[unset]'* ]] || fail "the caller's GIT_CONFIG_COUNT must stay unset: $rb_out"
    # GH_TOKEN is in this run's environment, so check the subshell scoping with a token from GITHUB_TOKEN instead.
    run_env=(GITHUB_TOKEN=viaenv)
    run_block 'gh_token_load; gh_git_run bash -c '"'"'printf "%s" "$GH_TOKEN"'"'"'; echo; echo "after=[${GH_TOKEN-unset}]"'
    [[ $rb_out == *$'viaenv\nafter=[unset]'* ]] || fail "GH_TOKEN should exist only inside: $rb_out"
    # without gh on PATH the shell helper is used
    gh_path=/nonexistent
    rm -f "$sc/bin/gh"
    run_env=(GITHUB_TOKEN=viaenv)
    run_block "gh_token_load; gh_git_run '$bash_abs' -c 'printf %s \"\$GIT_CONFIG_VALUE_1\"'"
    [[ $rb_out == *'password=$GH_TOKEN'* ]] || fail "no gh: shell helper wanted: $rb_out"
    gh_path=$sys_mirror
    # with no token the command runs bare
    setup gitbare
    run_env=()
    run_block 'gh_token_load || true; gh_git_run bash -c '"'"'echo "[${GH_TOKEN-unset}][${GIT_CONFIG_COUNT-unset}]"'"'"
    [[ $rb_out == '[unset][unset]' ]] || fail "no token: command should run bare: $rb_out"
}

t_block_is_bash32_clean() {
    local bad
    # No bash 3.2 binary is available here, so the block is checked for what bash 4+ added.
    bad=$(grep -nE 'declare -A|typeset -A|mapfile|readarray|\$\{[A-Za-z_0-9]+(,,|\^\^|,|\^)[^}]*\}|local -n|declare -n|\[\[ -v |;;&|;&|\|&|&>>|\$\{[A-Za-z_0-9]+: +-[0-9]|coproc' "$block" || true)
    [[ -z $bad ]] || fail "bash 4+ construct in the block: $bad"
    bad=$(grep -nE '(^|[^A-Za-z_])env +[A-Za-z_]+=' "$block" || true)
    [[ -z $bad ]] || fail "env VAR=value in the block: $bad"
}

t_block_matches_install_sh() {
    local f other="$scratch/other.sh"
    for f in templates/containers/.devcontainer/codeo templates/containers/.devcontainer/codeo-container.sh; do
        extract_block "$repo/$f" >"$other"
        [[ -s $other ]] || { fail "$f has no gh-auth block"; break; }
        # the message prefix is the one line that is per script
        if ! diff <(grep -v '^gh_msg_prefix=' "$block") <(grep -v '^gh_msg_prefix=' "$other") >"$scratch/diff"; then
            fail "$f's block differs from install.sh's: $(head -n 5 "$scratch/diff")"
        fi
        [[ $(grep -c '^gh_msg_prefix=' "$other") -eq 1 ]] || fail "$f's block should set gh_msg_prefix once"
    done
}

# setup_host <name> <mode>: a scratch dir sc whose bin/ is the whole PATH (no system directory). The stub gh
# (bash by absolute path) answers `auth token` per <mode>: github (a token only for exactly
# `auth token --hostname github.com`, exit 1 otherwise) or ghe (an enterprise token when no hostname is given,
# exit 1 for --hostname github.com). Every call is logged to sc/gh-calls.
setup_host() {
    sc="$scratch/$1"
    rm -rf "$sc"
    mkdir -p "$sc/bin"
    cat >"$sc/bin/gh" <<STUB
#!$bash_abs
echo "\$*" >>"$sc/gh-calls"
case "$2:\$*" in
    "github:auth token --hostname github.com") printf 'ghtok_com' ;;
    "ghe:auth token") printf 'ghtok_enterprise' ;;
    *) exit 1 ;;
esac
STUB
    chmod +x "$sc/bin/gh"
}

# The two cases below run the lookup once without and once with a timeout on the PATH (its two forms).
t_gh_token_is_for_github_com() {
    local form
    for form in plain timeout; do
        setup_host "host-$form" github
        if [[ $form == timeout ]]; then
            command -v timeout >/dev/null 2>&1 || command -v gtimeout >/dev/null 2>&1 || continue
            ln -s "$(command -v timeout || command -v gtimeout)" "$sc/bin/timeout"
        fi
        run_env=()
        gh_path=/nonexistent
        run_block 'gh_token_load; echo "rc=$? tok=[$gh_tok]"'
        gh_path=$sys_mirror
        [[ $rb_out == 'rc=0 tok=[ghtok_com]' ]] || fail "$form: the github.com login's token was not used: $rb_out"
        [[ $(cat "$sc/gh-calls") == 'auth token --hostname github.com' ]] || fail "$form: gh was called as: $(cat "$sc/gh-calls")"
    done
}

t_enterprise_only_login_gives_no_token() {
    local form
    for form in plain timeout; do
        setup_host "ghe-$form" ghe
        if [[ $form == timeout ]]; then
            command -v timeout >/dev/null 2>&1 || command -v gtimeout >/dev/null 2>&1 || continue
            ln -s "$(command -v timeout || command -v gtimeout)" "$sc/bin/timeout"
        fi
        run_env=()
        gh_path=/nonexistent
        run_block 'gh_token_load && echo "held [$gh_tok]" || echo "none [$gh_tok]"'
        gh_path=$sys_mirror
        [[ $rb_out == 'none []' ]] || fail "$form: a GitHub Enterprise token must not be used: $rb_out"
        [[ $(cat "$sc/gh-calls") == 'auth token --hostname github.com' ]] || fail "$form: gh was called as: $(cat "$sc/gh-calls")"
    done
}

t_no_gh_auth_opt_out() {
    local v
    for v in 1 yes; do
        setup_host "optout-$v" github
        run_env=(CODEO_NO_GH_AUTH=$v GH_TOKEN=aaa GITHUB_TOKEN=bbb STUB_GH_TOKEN=ccc)
        run_block 'gh_token_load && echo "held [$gh_tok]" || echo "none rc=$? [$gh_tok] loaded=$gh_tok_loaded"'
        [[ $rb_out == "none rc=1 [] loaded=1" ]] || fail "CODEO_NO_GH_AUTH=$v: $rb_out"
        [[ -z $rb_err ]] || fail "CODEO_NO_GH_AUTH=$v: stderr: $rb_err"
        [[ ! -s $sc/gh-calls ]] || fail "CODEO_NO_GH_AUTH=$v: gh was called: $(cat "$sc/gh-calls")"
    done
    # 0 and empty leave the opt-out off.
    for v in 0 ""; do
        setup_host "optout-off-$v" github
        run_env=(CODEO_NO_GH_AUTH=$v GH_TOKEN=aaa)
        run_block 'gh_token_load; echo "rc=$? tok=$gh_tok"'
        [[ $rb_out == 'rc=0 tok=aaa' ]] || fail "CODEO_NO_GH_AUTH='$v' must not opt out: $rb_out"
    done
}

cases=(
    t_no_gh_auth_opt_out
    t_block_present
    t_token_precedence
    t_token_trimmed_and_validated
    t_curl_config_shape
    t_git_env_shape
    t_git_env_continues_count
    t_git_run_scopes_the_token
    t_block_is_bash32_clean
    t_block_matches_install_sh
    t_gh_token_is_for_github_com
    t_enterprise_only_login_gives_no_token
)

for c in "${cases[@]}"; do
    current=$c
    "$c"
done

if [[ $failures -eq 0 ]]; then
    echo "all cases passed"
else
    exit 1
fi
