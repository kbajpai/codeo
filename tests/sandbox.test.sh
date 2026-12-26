#!/usr/bin/env bash
# Guards .sbx/codeo-sandbox.sh, the host-side script that starts, opens and ends one Docker Sandboxes
# (sbx) sandbox per GitHub issue on a Linux, macOS or WSL2 host. Each case is a function named in the final
# cases=( ... ) array; add a case by writing a function and listing it. The script runs with PATH
# holding the stubs sb_setup writes (sbx, sbx.exe, git, git.exe, code, gh, ssh, ssh.exe, cmd.exe, uname) and
# any a case adds (docker, xcode-select, date, mycode), plus a mirror of /usr/bin and /bin without the names a
# case deletes or needs absent, against a scratch directory whose calls file logs every stub call and whose
# sandboxes file is what the stub `sbx ls` prints. It checks the usage errors, that a bad argument exits 2 before any call, the one-line
# error when no sbx is installed, the choice of program (sbx, sbx.exe, CODEO_SBX), the reading of
# `sbx ls` rows by sandbox_state, that the script is committed executable with a bash shebang, and
# that the config suite covers .sbx/.
#
#   bash tests/sandbox.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo_root() { cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd; }
repo=$(repo_root)
script="$repo/.sbx/codeo-sandbox.sh"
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

# isolate_git_config: git reads no config of the machine's (global, system or XDG), only empty ones in scratch.
# Idempotent.
isolate_git_config() {
    : >"$scratch/gitconfig-global"
    mkdir -p "$scratch/xdg"
    export GIT_CONFIG_GLOBAL="$scratch/gitconfig-global" GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
}
isolate_git_config

# The mirror leaves out the names a case deletes or needs absent (system_hidden), so a real tool of that name
# in a system directory is not found when a case deletes its stub.
# shellcheck source=fixtures/system-mirror.sh
source "$repo/tests/fixtures/system-mirror.sh"
mirror="$scratch/system"
system_mirror "$mirror"

export STUB_LOGIN=tester
s1=codeo-tester-9bba5c53-1
s12=codeo-tester-9bba5c53-12
s113=codeo-tester-9bba5c53-113
s152=codeo-tester-9bba5c53-152

# sb_meta <name> [owner] [repo]: write an out-of-tree metadata file for a pre-existing sandbox in sb_dir/work.
sb_meta() {
    local name=$1 owner=${2:-tester} rep=${3:-github.com/kbajpai/codeo}
    printf 'owner=%s\nrepo=%s\nissue=%s\nbranch=fix/x\n' "$owner" "$rep" "${name##*-}" >"$sb_dir/work/.meta-$name"
    chmod 600 "$sb_dir/work/.meta-$name"
}

# sb_setup <name>: a scratch directory sb_dir with stubs in bin/ that log "<name> <args>" to calls.
# The stub sbx and sbx.exe answer `ls` with the contents of the sandboxes file.
sb_setup() {
    sb_dir="$scratch/$1"
    mkdir -p "$sb_dir/bin"
    : >"$sb_dir/calls"
    : >"$sb_dir/sandboxes"
    mkdir -p "$sb_dir/work"
    echo 'fix/x' >"$sb_dir/branch"
    : >"$sb_dir/trusted"
    cp "$(dirname "$script")/claude-image" "$sb_dir/default_pin"
    cat >"$sb_dir/track.sh" <<'TRK'
d=${0%/track.sh}
echo "track $*" >>"$d/calls"
[[ "$1" != confirm ]] || exit "${STUB_CONFIRM_RC:-0}"
[[ "$1" != override ]] || exit "${STUB_OVERRIDE_RC:-0}"
exit 0
TRK
    # gh answers `api user -q .login` from STUB_LOGIN (the caller's GitHub login) and fails when it is unset.
    printf '#!/bin/bash\n[[ -n "${STUB_LOGIN:-}" ]] || exit 1\necho "$STUB_LOGIN"\n' >"$sb_dir/bin/gh"
    chmod +x "$sb_dir/bin/gh"
    local n
    for n in sbx sbx.exe git git.exe code ssh ssh.exe cmd.exe; do
        cat >"$sb_dir/bin/$n" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
case "${0##*/} $1" in
    "sbx ls" | "sbx.exe ls") cat "$d/sandboxes" ;;
    "sbx create" | "sbx.exe create")
        pwd >"$d/create_cwd"
        if [[ -e "$d/createfail" ]]; then echo "error: unable to access 'https://alice:SECRET@example.test/r.git'" >&2; exit 1; fi ;;
    "sbx run" | "sbx.exe run") [[ ! -e "$d/runfail" ]] || exit 1 ;;
    "sbx exec" | "sbx.exe exec")
        case "$*" in
            *container-name.sh*) [[ ! -e "$d/lockfail" ]] || exit 1; if [[ -f "$d/lockname" ]]; then cat "$d/lockname"; else echo "${2%%-*}-${2##*-}"; fi ;;
            *"git config --get remote.origin.url")
                [[ ! -e "$d/originfail" ]] || exit 1
                if [[ -f "$d/origin" ]]; then cat "$d/origin"; else echo "https://github.com/kbajpai/codeo.git"; fi ;;
            *devcontainer-start.sh*)
                echo "start-output"
                [[ ! -e "$d/startfail" ]] || exit 1 ;;
            *"git status --porcelain --branch")
                [[ ! -e "$d/statusfail" ]] || exit 1
                if [[ -f "$d/status" ]]; then cat "$d/status"; else echo "## fix/x"; fi ;;
            *"-113 true") [[ ! -e "$d/truefail" ]] || exit 1 ;;
            *"git stash list") [[ ! -f "$d/stashes" ]] || cat "$d/stashes" ;;
            *" pwd") if [[ -f "$d/sbxpwd" ]]; then cat "$d/sbxpwd"; else echo "/sandbox/clone"; fi ;;
        esac ;;
    "ssh "* | "ssh.exe "*) [[ ! -e "$d/sshfail" ]] || exit 1 ;;
    "cmd.exe "*) pwd >"$d/cmd_cwd" ;;
    "git config") [[ -z "${SB_REAL_GIT:-}" ]] || exec "$SB_REAL_GIT" "$@" ;;
    "git clone")
        if [[ -e "$d/clonefail" ]]; then echo "fatal: unable to access '${*: -2:1}'" >&2; exit 128; fi
        mkdir -p "${@: -1}/.git" ;;
    "git -C")
        case "$*" in
            *"show origin/HEAD:.sbx/claude-image"*) [[ ! -f "$d/default_pin" ]] || cat "$d/default_pin" ;;
            *"config --get remote.origin.url")
                [[ ! -e "$d/hostoriginfail" ]] || exit 1
                if [[ -f "$d/hostorigin" ]]; then cat "$d/hostorigin"; else echo "https://github.com/kbajpai/codeo.git"; fi ;;
        esac ;;
    "git.exe config")
        case "$*" in *--get-all*) cat "$d/trusted" ;; esac ;;
esac
if [[ "${0##*/}" == git && "$*" == *"branch --show-current"* ]]; then cat "$d/branch"; fi
exit 0
STUB
        chmod +x "$sb_dir/bin/$n"
    done
    echo Linux >"$sb_dir/os"
    cat >"$sb_dir/bin/uname" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
if [[ "$1" == -s ]]; then cat "$d/os"; else exec /usr/bin/uname "$@"; fi
STUB
    chmod +x "$sb_dir/bin/uname"
}

# sb_macos: make the stub uname print Darwin for the current sb_dir.
sb_macos() { echo Darwin >"$sb_dir/os"; }

# The Windows trust path carries the distro name; a case that needs it absent sets SB_NODISTRO.
export WSL_DISTRO_NAME=${WSL_DISTRO_NAME:-Ubuntu}

# sb_run <args...>: run the script with the stubs on PATH; sets sb_rc, sb_out, sb_err.
# SB_PATH, when set, replaces the PATH the script runs with.
sb_run() {
    sb_rc=0
    # shellcheck disable=SC2016
    env -u CODEO_SBX ${SB_NODISTRO:+-u WSL_DISTRO_NAME} PATH="${SB_PATH-$sb_dir/bin:$mirror}" CODEO_TRACK="${SB_TRACK-$sb_dir/track.sh}" ${SB_SBX:+CODEO_SBX="$SB_SBX"} \
        "$bash_abs" -c 'cd "$1" && shift && exec "$@"' _ "$sb_dir/work" "$bash_abs" "$script" "$@" >"$sb_dir/out" 2>"$sb_dir/err" || sb_rc=$?
    sb_out=$(<"$sb_dir/out")
    sb_err=$(<"$sb_dir/err")
}

usage_line='usage: codeo-sandbox.sh issue <N> <branch> [--yes] [--allow-branch-container] [--override <words>] | open <N> [--override <words>] | shell <N> [--override <words>] | end <N> [--force] [--override <words>]'

usage_without_arguments_exits_2() {
    sb_setup usage
    sb_run
    ((sb_rc == 2)) || fail "exited $sb_rc, not 2"
    [[ "$sb_err" == "$usage_line"$'\n'"Try 'codeo-sandbox.sh --help' for more information." ]] || fail "stderr was: $sb_err"
    [[ -z "$sb_out" ]] || fail "stdout was: $sb_out"
}

bad_numbers_and_branches_exit_2_before_any_call() {
    sb_setup bad
    local n b
    for n in 0 07 -1 1a ''; do
        sb_run open "$n"
        ((sb_rc == 2)) || fail "open '$n' exited $sb_rc"
        sb_run issue "$n" main
        ((sb_rc == 2)) || fail "issue '$n' exited $sb_rc"
    done
    # shellcheck disable=SC2016
    for b in -x a..b 'a b' 'a;b' '$(x)'; do
        sb_run issue 1 "$b"
        ((sb_rc == 2)) || fail "issue 1 '$b' exited $sb_rc"
    done
    sb_run end 1 --nope
    ((sb_rc == 2)) || fail "end 1 --nope exited $sb_rc"
    sb_run open 1 2
    ((sb_rc == 2)) || fail "open 1 2 exited $sb_rc"
    sb_run bogus
    ((sb_rc == 2)) || fail "bogus exited $sb_rc"
    [[ ! -s "$sb_dir/calls" ]] || fail "calls were logged: $(<"$sb_dir/calls")"
}

no_sbx_is_one_line() {
    sb_setup nosbx
    rm "$sb_dir/bin/sbx" "$sb_dir/bin/sbx.exe"
    sb_run open 1
    ((sb_rc == 1)) || fail "exited $sb_rc, not 1"
    [[ "$sb_err" == "codeo-sandbox: sbx is not installed"* ]] || fail "stderr was: $sb_err"
    [[ "$sb_err" != *$'\n'* ]] || fail "stderr is more than one line"
}

no_sbx_on_macos_names_the_brew_install() {
    sb_setup nosbxmac
    sb_macos
    rm "$sb_dir/bin/sbx" "$sb_dir/bin/sbx.exe"
    sb_run open 1
    ((sb_rc == 1)) || fail "exited $sb_rc, not 1"
    [[ "$sb_err" != *$'\n'* ]] || fail "stderr is more than one line"
    [[ "$sb_err" == "codeo-sandbox: sbx is not installed"* ]] || fail "stderr was: $sb_err"
    local want
    for want in 'brew install docker/tap/sbx' 'macOS 14' 'Apple silicon' 'codeo issue <N> --container'; do
        [[ "$sb_err" == *"$want"* ]] || fail "stderr lacks $want: $sb_err"
    done
    [[ "$sb_err" != *WSL2* && "$sb_err" != *sbx.exe* ]] || fail "stderr names WSL2 or sbx.exe: $sb_err"
}

no_sbx_off_macos_keeps_the_wsl2_message() {
    sb_setup nosbxlinux
    rm "$sb_dir/bin/sbx" "$sb_dir/bin/sbx.exe"
    sb_run open 1
    ((sb_rc == 1)) || fail "exited $sb_rc, not 1"
    [[ "$sb_err" == *"from WSL2 make sbx.exe reachable on PATH"* ]] || fail "stderr was: $sb_err"
}

codeo_sbx_on_macos_skips_the_message() {
    sb_setup sbxmacoverride
    sb_macos
    mv "$sb_dir/bin/sbx" "$sb_dir/mysbx"
    rm "$sb_dir/bin/sbx.exe"
    SB_SBX="$sb_dir/mysbx" sb_run open 1
    ((sb_rc == 1)) || fail "exited $sb_rc, not 1"
    [[ "$sb_err" == *"$s1 does not exist"* ]] || fail "stderr was: $sb_err"
    [[ "$sb_err" != *"sbx is not installed"* ]] || fail "named the install: $sb_err"
}

a_failing_uname_is_not_macos() {
    sb_setup unamefail
    printf '#!/bin/bash\nexit 1\n' >"$sb_dir/bin/uname"
    rm "$sb_dir/bin/sbx" "$sb_dir/bin/sbx.exe"
    sb_run open 1
    ((sb_rc == 1)) || fail "exited $sb_rc, not 1: $sb_err"
    [[ "$sb_err" == *"from WSL2 make sbx.exe"* ]] || fail "stderr was: $sb_err"
}

# sb_pick: source the script and print the program pick_sbx chose and the windows flag.
sb_pick() {
    # shellcheck disable=SC2016
    local probe='source "$1"; pick_sbx; echo "$sbx $windows"'
    env -u CODEO_SBX PATH="$sb_dir/bin:$mirror" ${SB_SBX:+CODEO_SBX="$SB_SBX"} "$bash_abs" -c "$probe" _ "$script"
}

sbx_is_preferred_over_sbx_exe() {
    sb_setup prefer
    [[ "$(sb_pick)" == "sbx 0" ]] || fail "with both, picked: $(sb_pick)"
    rm "$sb_dir/bin/sbx"
    [[ "$(sb_pick)" == "sbx.exe 1" ]] || fail "with only sbx.exe, picked: $(sb_pick)"
}

codeo_sbx_overrides_both() {
    sb_setup override
    [[ "$(SB_SBX=/x/mysbx sb_pick)" == "/x/mysbx 0" ]] || fail "override picked: $(SB_SBX=/x/mysbx sb_pick)"
    [[ "$(SB_SBX=/x/my.exe sb_pick)" == "/x/my.exe 1" ]] || fail "exe override picked: $(SB_SBX=/x/my.exe sb_pick)"
}

sandbox_state_ignores_a_row_with_fewer_than_three_columns() {
    sb_setup shortrow
    # shellcheck disable=SC2016
    local probe='source "$1"; sbx=sbx; sandbox_state codeo-113' out
    # A row with no status column reads as stopped, the same as an empty status: it is not treated as missing.
    echo 'codeo-113 claude' >"$sb_dir/sandboxes"
    out=$(PATH="$sb_dir/bin:$mirror" "$bash_abs" -c "$probe" _ "$script")
    [[ "$out" == stopped ]] || fail "a two-column row read as: $out"
}

sandbox_state_reads_the_ls_rows() {
    sb_setup state
    # shellcheck disable=SC2016
    local probe='source "$1"; sbx=sbx; for n in codeo-a codeo-b codeo-c codeo-x SANDBOX; do echo "$n=$(sandbox_state $n)"; done'
    local want=$'codeo-a=detached\ncodeo-b=stopped\ncodeo-c=running\ncodeo-x=missing\nSANDBOX=missing' out
    cat >"$sb_dir/sandboxes" <<'ROWS'
  SANDBOX     AGENT    STATUS                 PORTS                        WORKSPACE      CREATED
  codeo-a     claude   ● running (detached)   127.0.0.1:60030->9418/tcp4   D:\w\codeo-a   6m
  codeo-b     claude   ○ stopped                                           D:\w\codeo-b   1m
  codeo-c     claude   ● running              127.0.0.1:60031->9418/tcp4   D:\w\codeo-c   1m
ROWS
    out=$(PATH="$sb_dir/bin:$mirror" "$bash_abs" -c "$probe" _ "$script")
    [[ "$out" == "$want" ]] || fail "states with markers were: $out"
    out=$(LC_ALL=C PATH="$sb_dir/bin:$mirror" "$bash_abs" -c "$probe" _ "$script")
    [[ "$out" == "$want" ]] || fail "states with markers under LC_ALL=C were: $out"
    cat >"$sb_dir/sandboxes" <<'ROWS'
codeo-a claude running (detached)
codeo-b claude stopped
codeo-c claude running
ROWS
    out=$(PATH="$sb_dir/bin:$mirror" "$bash_abs" -c "$probe" _ "$script")
    [[ "$out" == "$want" ]] || fail "states without markers were: $out"
    out=$(LC_ALL=C PATH="$sb_dir/bin:$mirror" "$bash_abs" -c "$probe" _ "$script")
    [[ "$out" == "$want" ]] || fail "states without markers under LC_ALL=C were: $out"
}

a_failed_ls_stops_issue_with_one_line() {
    sb_setup lsfail
    cat >"$sb_dir/bin/sbx" <<'STUB'
#!/bin/bash
echo "sbx $*" >>"${0%/bin/*}/calls"
[[ "$1" != ls ]] || exit 1
exit 0
STUB
    chmod +x "$sb_dir/bin/sbx"
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_err" == "codeo-sandbox: could not list sandboxes with sbx" ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *"sbx create"* && "$(sb_calls)" != *"sbx exec"* ]] || fail "calls: $(sb_calls)"
}

the_script_is_committed_executable_with_a_bash_shebang() {
    local mode
    mode=$(git -C "$repo" ls-files -s -- .sbx/codeo-sandbox.sh | cut -d' ' -f1)
    if [[ -n "$mode" ]]; then
        [[ "$mode" == 100755 ]] || fail "index mode is $mode, not 100755"
    else
        [[ -x "$script" ]] || fail "the script is missing or not executable"
    fi
    [[ -r "$script" && "$(head -n 1 "$script")" == '#!/usr/bin/env bash' ]] || fail "first line is not #!/usr/bin/env bash"
}

config_suite_covers_the_sandbox_folder() {
    jq -e '.suites[0].paths | index(".sbx/**")' "$repo/.codeo/config.json" >/dev/null || fail ".sbx/** is not in suites[0].paths"
}

# sb_calls: the calls file as one string.
sb_calls() { cat "$sb_dir/calls"; }

issue_clones_the_branch_on_the_host() {
    sb_setup clone
    sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *$'git clone --branch fix/x https://github.com/kbajpai/codeo.git '"$s113"$'\n'* ]] || fail "calls: $(sb_calls)"
    sb_setup clone2
    CODEO_REPO_URL=https://example.test/r.git sb_run issue 113 fix/x
    [[ "$(sb_calls)" == *"git clone --branch fix/x https://example.test/r.git $s113"* ]] || fail "override calls: $(sb_calls)"
}

issue_clone_failure_shows_no_credentials() {
    sb_setup clonecreds
    : >"$sb_dir/clonefail"
    CODEO_REPO_URL=https://alice:SECRET@example.test/r.git sb_run issue 113 fix/x
    ((sb_rc != 0)) || fail "the clone did not fail"
    [[ "$sb_err" == *"unable to access"* ]] || fail "no clone error relayed: $sb_err"
    [[ "$sb_out$sb_err" != *SECRET* ]] || fail "a credential reached the output: $sb_out $sb_err"
}

# creds_git <pattern>: a git in front of the real one whose calls matching <pattern> fail naming a url with credentials.
creds_git() {
    cat >"$sb_dir/bin/git" <<STUB
#!/bin/bash
echo "git \$*" >>"$sb_dir/calls"
if [[ "\$*" == $1 ]]; then echo "fatal: unable to access 'https://alice:SECRET@example.test/r.git'" >&2; exit 128; fi
exec "$real_git" "\$@"
STUB
    chmod +x "$sb_dir/bin/git"
}

# creds_expect <what>: the run failed, the tool's own error is relayed and no credential is.
creds_expect() {
    ((sb_rc != 0)) || fail "$1: the run did not fail"
    [[ "$sb_err" == *"unable to access"* ]] || fail "$1: no tool error relayed: $sb_err"
    [[ "$sb_out$sb_err" != *SECRET* ]] || fail "$1: a credential reached the output: $sb_out $sb_err"
}

issue_fetch_failure_shows_no_credentials() {
    pin_setup fetchcreds a b
    advance_origin ahead
    creds_git '*"fetch -q origin"*'
    sb_run issue 113 fix/x
    creds_expect "issue fetch"
}

issue_create_failure_shows_no_credentials() {
    pin_setup createcreds a b
    : >"$sb_dir/createfail"
    sb_run issue 113 fix/x
    creds_expect "sbx create"
}

end_fetch_failures_show_no_credentials() {
    local pat n=0
    for pat in '*"fetch origin"*' '*refs/pull/*' '*"fetch sandbox-"*'; do
        end_setup "endcreds$((++n))"
        creds_git "$pat"
        sb_run end 113
        creds_expect "end $pat"
    done
}

issue_refuses_a_host_clone_on_another_branch() {
    sb_setup otherbranch
    mkdir -p "$sb_dir/work/$s113/.git"
    sb_meta "$s113"
    echo other >"$sb_dir/branch"
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_err" == *"'other'"*fix/x* && "$sb_err" != *$'\n'* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *create* ]] || fail "create was called"
}

issue_refuses_a_folder_that_is_not_a_clone() {
    sb_setup notclone
    mkdir -p "$sb_dir/work/$s113"
    sb_meta "$s113"
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_err" == *"$s113"* && "$sb_err" != *$'\n'* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *create* ]] || fail "create was called"
}

issue_adds_the_windows_trust_line_once() {
    sb_setup trust
    rm "$sb_dir/bin/sbx"
    local want got
    sb_run issue 113 fix/x
    got=$(grep -c '^git.exe config --global --add safe.directory ' "$sb_dir/calls" || true)
    ((got == 1)) || fail "add called $got times"
    want="git.exe config --global --add safe.directory %(prefix)///wsl.localhost/${WSL_DISTRO_NAME:-}$(cd "$sb_dir/work/$s113" && pwd -P)"
    [[ "$(sb_calls)" == *"$want"* ]] || fail "want '$want' in: $(sb_calls)"
    sb_setup trust2
    rm "$sb_dir/bin/sbx"
    mkdir -p "$sb_dir/work/$s113/.git"
    sb_meta "$s113"
    echo "%(prefix)///wsl.localhost/${WSL_DISTRO_NAME:-}$(cd "$sb_dir/work/$s113" && pwd -P)" >"$sb_dir/trusted"
    sb_run issue 113 fix/x
    [[ "$(sb_calls)" != *"--add"* ]] || fail "added though trusted: $(sb_calls)"
}

issue_skips_the_windows_trust_with_linux_sbx() {
    sb_setup notrust
    sb_run issue 113 fix/x
    [[ "$(sb_calls)" != *git.exe* ]] || fail "git.exe called: $(sb_calls)"
}

issue_without_git_exe_prints_the_trust_command() {
    sb_setup nogitexe
    rm "$sb_dir/bin/sbx" "$sb_dir/bin/git.exe"
    sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    local n
    n=$(grep -c '^todo:.*git.exe config --global --add safe.directory %(prefix)///wsl.localhost/' <<<"$sb_out" || true)
    ((n == 1)) || fail "todo lines: $n in: $sb_out"
    [[ "$(sb_calls)" == *"sbx.exe create"* ]] || fail "create not called"
}

issue_without_wsl_distro_name_prints_the_trust_todo() {
    sb_setup nodistro
    rm "$sb_dir/bin/sbx"
    SB_NODISTRO=1 sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    local n
    n=$(grep -c '^todo: WSL_DISTRO_NAME is not set.*safe.directory' <<<"$sb_out" || true)
    ((n == 1)) || fail "todo lines: $n in: $sb_out"
    [[ "$(sb_calls)" != *"git.exe config --global --add"* ]] || fail "git.exe add called: $(sb_calls)"
}

issue_creates_with_the_limits() {
    sb_setup create
    sb_run issue 113 fix/x
    [[ "$(sb_calls)" == *"sbx create --clone --name $s113 --cpus 2 --memory 4g docker.io/sbx/claude@sha256:"* ]] || fail "calls: $(sb_calls)"
    [[ "$(<"$sb_dir/create_cwd")" == "$(cd "$sb_dir/work/$s113" && pwd -P)" ]] || fail "create ran in: $(<"$sb_dir/create_cwd")"
}

issue_creates_at_the_pinned_image() {
    sb_setup pin
    local ref
    ref=$(<"$(dirname "$script")/claude-image")
    sb_run issue 113 fix/x
    [[ "$(sb_calls)" == *"sbx create --clone --name $s113 --cpus 2 --memory 4g $ref ."$'\n'* ]] || fail "calls: $(sb_calls)"
    sb_setup pin2
    printf '%s\n' 'docker.io/sbx/claude@sha256:0000000000000000000000000000000000000000000000000000000000000000' >"$sb_dir/image"
    CODEO_SBX_IMAGE="$sb_dir/image" sb_run issue 113 fix/x
    [[ "$(sb_calls)" == *' 4g docker.io/sbx/claude@sha256:0000'*' .'* ]] || fail "override calls: $(sb_calls)"
}

a_pin_that_is_not_a_digest_is_refused() {
    sb_setup badpin
    printf '%s\n' 'docker.io/sbx/claude:latest' >"$sb_dir/image"
    CODEO_SBX_IMAGE="$sb_dir/image" sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_err" == codeo-sandbox:*"$sb_dir/image"* && "$sb_err" != *$'\n'* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *create* ]] || fail "calls: $(sb_calls)"
    sb_setup nopin
    CODEO_SBX_IMAGE="$sb_dir/missing" sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "missing exited $sb_rc"
    [[ "$sb_err" == codeo-sandbox:*"$sb_dir/missing"* && "$sb_err" != *$'\n'* ]] || fail "missing stderr: $sb_err"
    [[ "$(sb_calls)" != *create* ]] || fail "calls: $(sb_calls)"
}

# pin_line <hex digit>: a pin line whose digest is 64 copies of that digit.
pin_line() { printf 'docker.io/sbx/claude@sha256:%s\n' "$(printf '%64s' '' | tr ' ' "$1")"; }

# pin_setup <name> <branch pin digit or -> <main pin digit or ->: a real origin whose fix/x branch and
# main hold .sbx/claude-image with the given digest (- for no file), and a real clone codeo-113 on fix/x.
pin_setup() {
    sb_setup "$1"
    local w=$sb_dir/work g="$real_git -c user.name=t -c user.email=t@example.com"
    $real_git init -q -b main --bare "$sb_dir/origin.git"
    $real_git init -q -b main "$sb_dir/seed"
    $g -C "$sb_dir/seed" commit -q --allow-empty -m base
    if [[ "$3" != - ]]; then
        mkdir -p "$sb_dir/seed/.sbx"
        pin_line "$3" >"$sb_dir/seed/.sbx/claude-image"
        $real_git -C "$sb_dir/seed" add .sbx
        $g -C "$sb_dir/seed" commit -q -m "main pin"
    fi
    $real_git -C "$sb_dir/seed" push -q "$sb_dir/origin.git" main
    $g -C "$sb_dir/seed" checkout -q -b fix/x
    if [[ "$2" != - ]]; then
        mkdir -p "$sb_dir/seed/.sbx"
        pin_line "$2" >"$sb_dir/seed/.sbx/claude-image"
        $real_git -C "$sb_dir/seed" add .sbx
        $g -C "$sb_dir/seed" commit -q -m "branch pin"
    elif [[ "$3" != - ]]; then
        $real_git -C "$sb_dir/seed" rm -q -r .sbx
        $g -C "$sb_dir/seed" commit -q -m "no pin on the branch"
    fi
    $real_git -C "$sb_dir/seed" push -q "$sb_dir/origin.git" fix/x
    $real_git clone -q --branch fix/x "$sb_dir/origin.git" "$w/$s113"
    sb_meta "$s113"
    rm -f "$sb_dir/default_pin"
    # The clone's origin reads as the project's repository; the fetches still go to the local bare one.
    $real_git -C "$w/$s113" config "url.$sb_dir/origin.git.insteadOf" https://github.com/kbajpai/codeo.git
    $real_git -C "$w/$s113" remote set-url origin https://github.com/kbajpai/codeo.git
    cat >"$sb_dir/bin/git" <<STUB
#!/bin/bash
echo "\${0##*/} \$*" >>"$sb_dir/calls"
exec "$real_git" "\$@"
STUB
}

issue_reads_the_pin_from_the_clone() {
    # Default: committed origin/main pin wins over unmerged branch edits to .sbx/claude-image.
    pin_setup pinclone a b
    sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "default exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *"sbx create "*" $(pin_line b) ."* ]] || fail "default did not use origin/main pin: $(sb_calls)"
    [[ "$sb_err" == *"ignoring modified $s113/.sbx/claude-image"* ]] || fail "missing base-pin notice: $sb_err"
    # With --allow-branch-container, the branch's .sbx/claude-image is used.
    pin_setup pinclone_allow a b
    sb_run issue 113 fix/x --allow-branch-container
    ((sb_rc == 0)) || fail "allow-branch exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *"sbx create "*" $(pin_line a) ."* ]] || fail "allow-branch calls: $(sb_calls)"
    # With CODEO_ALLOW_BRANCH_CONTAINER=1, the branch's .sbx/claude-image is used.
    pin_setup pinclone_env a b
    CODEO_ALLOW_BRANCH_CONTAINER=1 sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "env-allow exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *"sbx create "*" $(pin_line a) ."* ]] || fail "env-allow calls: $(sb_calls)"
}

issue_reads_the_pin_from_the_default_branch_when_the_branch_has_none() {
    pin_setup pindefault - b
    sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *"sbx create "*" $(pin_line b) ."* ]] || fail "calls: $(sb_calls)"
}

issue_without_any_pin_is_one_line() {
    pin_setup pinnone - -
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_err" == *CODEO_SBX_IMAGE*origin/HEAD:.sbx/claude-image*"$s113/.sbx/claude-image"* && "$sb_err" != *$'\n'* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *"sbx create"* ]] || fail "create was called"
    # Branch-only pin without committed base-branch pin is refused unless --allow-branch-container is given.
    pin_setup pinbranchonly a -
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "branch-only without opt-in exited $sb_rc"
    [[ "$sb_err" == *"--allow-branch-container"* && "$(sb_calls)" != *"sbx create"* ]] || fail "branch-only stderr/calls: $sb_err | $(sb_calls)"
}

issue_pin_override_wins_over_the_clone() {
    pin_setup pinwins a b
    pin_line c >"$sb_dir/image"
    CODEO_SBX_IMAGE="$sb_dir/image" sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *"sbx create "*" $(pin_line c) ."* ]] || fail "calls: $(sb_calls)"
}

# advance_origin <name>: push one more commit to origin's fix/x from the seed; echoes nothing.
advance_origin() {
    $real_git -C "$sb_dir/seed" -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m "$1"
    $real_git -C "$sb_dir/seed" push -q "$sb_dir/origin.git" fix/x
}

issue_fast_forwards_a_stale_clone_before_creating() {
    pin_setup stale a b
    advance_origin ahead
    sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$($real_git -C "$sb_dir/work/$s113" rev-parse HEAD)" == "$($real_git -C "$sb_dir/origin.git" rev-parse fix/x)" ]] ||
        fail "clone is not at origin/fix/x"
    [[ "$(sb_calls)" == *"sbx create "* ]] || fail "create did not run: $(sb_calls)"
}

issue_refuses_a_clone_that_cannot_fast_forward() {
    pin_setup diverged a b
    local c=$sb_dir/work/$s113 before
    $real_git -C "$c" -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m local
    advance_origin remote
    before=$($real_git -C "$c" rev-parse HEAD)
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_err" == "codeo-sandbox: $s113 cannot be brought up to origin/fix/x: settle it there, or remove $s113, then run this again" ]] ||
        fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *"sbx create"* ]] || fail "create was called"
    [[ "$($real_git -C "$c" rev-parse HEAD)" == "$before" ]] || fail "HEAD moved"
}

issue_refuses_when_origin_has_no_branch() {
    pin_setup nobranch a b
    $real_git -C "$sb_dir/origin.git" branch -q -D fix/x 2>/dev/null ||
        $real_git -C "$sb_dir/origin.git" update-ref -d refs/heads/fix/x
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_err" == *origin/fix/x* && "$sb_err" != *$'\n'* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *"sbx create"* ]] || fail "create was called"
}

issue_leaves_the_clone_alone_when_the_sandbox_exists() {
    pin_setup present a b
    advance_origin ahead
    printf 'NAME AGENT STATUS\n%s claude running (detached)\n' "$s113" >"$sb_dir/sandboxes"
    local before
    before=$($real_git -C "$sb_dir/work/$s113" rev-parse HEAD)
    sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$($real_git -C "$sb_dir/work/$s113" rev-parse HEAD)" == "$before" ]] || fail "HEAD moved"
    [[ "$(sb_calls)" != *fetch* ]] || fail "fetch ran: $(sb_calls)"
}

the_pin_file_is_a_digest() {
    local line
    line=$(<"$(dirname "$script")/claude-image")
    [[ "$line" =~ ^docker\.io/sbx/claude@sha256:[0-9a-f]{64}$ ]] || fail "pin was: $line"
}

issue_runs_the_start_script_with_the_identity() {
    sb_setup start
    unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL
    GIT_AUTHOR_NAME='Ann Dev' GIT_AUTHOR_EMAIL=a@x.test sb_run issue 113 fix/x
    [[ "$(sb_calls)" == *"sbx exec $s113 env CODEO_CMD_MODE=1 GIT_AUTHOR_NAME=Ann Dev GIT_AUTHOR_EMAIL=a@x.test bash .devcontainer/scripts/devcontainer-start.sh"* ]] || fail "calls: $(sb_calls)"
    [[ "$sb_out" == *start-output* ]] || fail "stdout was: $sb_out"
    sb_setup start2
    unset GIT_AUTHOR_EMAIL
    GIT_AUTHOR_NAME=Ann sb_run issue 113 fix/x
    [[ "$(sb_calls)" == *'env CODEO_CMD_MODE=1 GIT_AUTHOR_NAME=Ann bash .devcontainer'* ]] || fail "no-email calls: $(sb_calls)"
}

issue_rerun_on_an_existing_sandbox_creates_nothing() {
    local state runs
    for state in 'running (detached)' running stopped; do
        sb_setup "rerun-${state%% *}"
        mkdir -p "$sb_dir/work/$s113/.git"
        sb_meta "$s113"
        printf 'NAME AGENT STATUS\n%s claude %s\n' "$s113" "$state" >"$sb_dir/sandboxes"
        sb_run issue 113 fix/x
        ((sb_rc == 0)) || fail "$state: exited $sb_rc: $sb_err"
        [[ "$(sb_calls)" != *"sbx create"* ]] || fail "$state: create: $(sb_calls)"
        [[ "$(sb_calls)" == *devcontainer-start.sh* ]] || fail "$state: no start exec"
        runs=$(sb_calls | grep -c '^sbx run' || true)
        if [[ $state == 'running (detached)' ]]; then
            ((runs == 0)) || fail "$state: run called: $(sb_calls)"
        else
            { ((runs == 1)) && [[ "$(sb_calls)" == *"sbx run -d --name $s113"* ]]; } || fail "$state: runs=$runs: $(sb_calls)"
        fi
    done
}

issue_leaves_the_sandbox_running_detached() {
    sb_setup issuedetached
    sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    local calls before
    calls=$(sb_calls)
    [[ "$(printf '%s\n' "$calls" | tail -n 1)" == "sbx run -d --name $s113" ]] || fail "last call: $calls"
    before=${calls%%sbx run -d*}
    [[ "$before" == *devcontainer-start.sh* && "$before" == *container-name.sh* ]] || fail "order: $calls"
}

issue_writes_the_sandbox_marker() {
    # shellcheck disable=SC2016
    local state mark="sbx exec $s113 bash -c printf \"%s\n\" \"\$1\" > \"\$HOME/.codeo-sandbox\" _ $s113" calls
    for state in missing 'running (detached)'; do
        sb_setup "mark-${state%% *}"
        mkdir -p "$sb_dir/work/$s113/.git"
        sb_meta "$s113"
        [[ $state == missing ]] || printf 'NAME AGENT STATUS\n%s claude %s\n' "$s113" "$state" >"$sb_dir/sandboxes"
        sb_run issue 113 fix/x
        calls=$(sb_calls)
        [[ "$calls" == *"$mark"* ]] || fail "$state: no marker exec: $calls"
        [[ "${calls%%"$mark"*}" != *devcontainer-start.sh* ]] || fail "$state: marker after the start script"
        [[ "${calls#*"$mark"}" == *devcontainer-start.sh* ]] || fail "$state: no start script after the marker"
    done
}

issue_names_the_next_step_when_the_start_script_fails() {
    sb_setup startfail
    : >"$sb_dir/startfail"
    sb_run issue 113 fix/x
    local want="codeo-sandbox: the start script failed in $s113: fix what it printed above, then run codeo-sandbox.sh issue 113 fix/x again, or codeo-sandbox.sh shell 113 to look inside"
    ((sb_rc == 1)) || fail "exited $sb_rc, not 1"
    [[ "$sb_err" == "$want" ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *container-name.sh* && "$(sb_calls)" != *"sbx run"* ]] || fail "calls: $(sb_calls)"
}

issue_rerun_needs_no_pin() {
    sb_setup norepin
    mkdir -p "$sb_dir/work/$s113/.git"
    sb_meta "$s113"
    printf 'NAME AGENT STATUS\n%s claude running (detached)\n' "$s113" >"$sb_dir/sandboxes"
    CODEO_SBX_IMAGE="$sb_dir/no-such-pin" sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" != *"sbx create"* ]] || fail "create: $(sb_calls)"
}

issue_name_that_disagrees_with_the_lock_is_refused() {
    sb_setup lock
    echo codeo-98 >"$sb_dir/lockname"
    sb_run issue 113 fix/x
    local want="codeo-sandbox: the sandbox is $s113 but its lock is for codeo-98: end it and run issue 98 <branch>"
    ((sb_rc == 1)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_err" == "$want" ]] || fail "stderr was: $sb_err"
    [[ "$sb_out" != *todo:* ]] || fail "stdout was: $sb_out"
}

check_name_refuses_a_lock_for_another_issue() {
    sb_setup cnlock
    echo codeo-9 >"$sb_dir/lockname"
    sb_run issue 12 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_err" == *"$s12"* && "$sb_err" == *codeo-9* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *"sbx run -d"* ]] || fail "ensure_detached ran: $(sb_calls)"
}

check_name_refuses_no_lock() {
    sb_setup cnnolock
    echo codeo-home >"$sb_dir/lockname"
    sb_run issue 113 fix/x
    local want="codeo-sandbox: the sandbox is $s113 but its clone holds no workflow lock: run /codeo:init #113 on its branch, then issue 113 <branch> again"
    ((sb_rc == 1)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_err" == "$want" ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *"sbx run -d"* ]] || fail "ensure_detached ran: $(sb_calls)"
}

check_name_refuses_when_the_lock_cannot_be_read() {
    sb_setup cnunread
    : >"$sb_dir/lockfail"
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_err" == *"could not read the sandbox's lock"* && "$sb_err" == *"$s113"* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *"sbx run -d"* ]] || fail "ensure_detached ran: $(sb_calls)"
}

check_name_refuses_another_repo() {
    sb_setup cnrepo
    echo https://github.com/other/thing.git >"$sb_dir/origin"
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_err" == *other/thing* && "$sb_err" == *kbajpai/codeo* && "$sb_err" == *"$s113"* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *"sbx run -d"* ]] || fail "ensure_detached ran: $(sb_calls)"
}

check_name_refuses_an_unreadable_origin() {
    sb_setup cnorigin
    local how
    for how in fail empty; do
        rm -f "$sb_dir/originfail" "$sb_dir/origin"
        if [[ "$how" == fail ]]; then : >"$sb_dir/originfail"; else : >"$sb_dir/origin"; fi
        sb_run issue 113 fix/x
        ((sb_rc == 1)) || fail "$how: exited $sb_rc: $sb_err"
        [[ "$sb_err" == *"$s113"*"origin is unreadable"* ]] || fail "$how: stderr was: $sb_err"
        [[ "$(sb_calls)" != *"sbx run -d"* ]] || fail "$how: ensure_detached ran: $(sb_calls)"
    done
}

check_name_passes_a_matching_lock_and_repo() {
    sb_setup cnok
    local url
    for url in https://github.com/kbajpai/codeo.git git@github.com:KBajpai/Codeo.git https://github.com/kbajpai/codeo/ \
        https://user@github.com/kbajpai/codeo.git https://user:tok@github.com/kbajpai/codeo \
        ssh://git@github.com/kbajpai/codeo.git http://www.github.com/kbajpai/codeo/; do
        echo "$url" >"$sb_dir/origin"
        sb_run issue 113 fix/x
        ((sb_rc == 0)) || fail "$url: exited $sb_rc: $sb_err"
        [[ "$(sb_calls)" == *"sbx run -d"* ]] || fail "$url: start path did not run: $(sb_calls)"
    done
}

check_name_refuses_another_host() {
    sb_setup cnhost
    echo https://gitlab.com/kbajpai/codeo >"$sb_dir/origin"
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_err" == *gitlab.com/kbajpai/codeo* ]] || fail "stderr was: $sb_err"
}

check_name_never_prints_credentials_of_the_origin() {
    sb_setup cncred
    echo https://user:SECRET@github.com/other/thing.git >"$sb_dir/origin"
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_err" == *github.com/other/thing* ]] || fail "stderr was: $sb_err"
    [[ "$sb_err" != *SECRET* && "$sb_out" != *SECRET* ]] || fail "credentials leaked: $sb_err"
}

sandbox_path_prints_the_working_folder() {
    sb_setup path
    local out
    # shellcheck disable=SC2016
    out=$(PATH="$sb_dir/bin:$mirror" "$bash_abs" -c 'source "$1"; sbx=sbx; sandbox_path codeo-1' _ "$script")
    [[ "$out" == /sandbox/clone ]] || fail "path was: $out"
}

sb_err_lines() { wc -l <"$sb_dir/err" | tr -d ' '; }

# end_setup <name> [windows]: sb_setup, plus in work/ a real clone codeo-113 of a bare origin, a bare
# repository standing in for the sandbox's git remote (remote sandbox-codeo-113 mirrors its branches into
# refs/sandboxes/codeo-113/), and a git (or, with windows, git.exe) that logs, records its working
# directory, then runs the real git. Only sbx stays a stub.
real_git=$(command -v git)
end_setup() {
    sb_setup "$1"
    local w=$sb_dir/work g="$real_git -c user.name=t -c user.email=t@example.com" prog=git
    $real_git init -q -b main --bare "$sb_dir/origin.git"
    $real_git init -q "$sb_dir/seed"
    $g -C "$sb_dir/seed" commit -q --allow-empty -m base
    $g -C "$sb_dir/seed" branch -M main
    $real_git -C "$sb_dir/seed" push -q "$sb_dir/origin.git" main
    $real_git clone -q "$sb_dir/origin.git" "$w/$s113"
    sb_meta "$s113"
    $real_git clone -q --bare "$sb_dir/origin.git" "$sb_dir/sandbox.git"
    $real_git -C "$w/$s113" remote add "sandbox-$s113" "$sb_dir/sandbox.git"
    $real_git -C "$w/$s113" config "remote.sandbox-$s113.fetch" "+refs/heads/*:refs/sandboxes/$s113/*"
    local progs=(git)
    if [[ "${2:-}" == windows ]]; then progs+=(git.exe); fi
    for prog in "${progs[@]}"; do
        cat >"$sb_dir/bin/$prog" <<STUB
#!/bin/bash
echo "\${0##*/} \$*" >>"$sb_dir/calls"
pwd >"$sb_dir/${prog}_cwd"
exec "$real_git" "\$@"
STUB
        chmod +x "$sb_dir/bin/$prog"
    done
    echo "$s113 claude running" >"$sb_dir/sandboxes"
}

# end_commit <count>: add that many commits on branch work in the sandbox repo.
end_commit() {
    local i tmp=$sb_dir/wc
    [[ -d "$tmp" ]] || $real_git clone -q "$sb_dir/sandbox.git" "$tmp"
    for ((i = 1; i <= $1; i++)); do
        $real_git -c user.name=t -c user.email=t@example.com -C "$tmp" commit -q --allow-empty -m "unpushed $i"
    done
    $real_git -C "$tmp" push -q origin HEAD:refs/heads/work
}

end_with_nothing_to_lose_removes_the_sandbox() {
    end_setup endclean
    sb_run end 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_out" == "removed $s113" ]] || fail "stdout was: $sb_out"
    [[ "$(sb_calls)" == *$'\nsbx rm --force '"$s113"* ]] || fail "calls: $(sb_calls)"
}

end_with_an_unpushed_commit_removes_nothing() {
    end_setup endlose
    end_commit 1
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_out" == *"unpushed 1"* ]] || fail "stdout was: $sb_out"
    [[ "$sb_out" == *"end 113 --force"* ]] || fail "no --force hint: $sb_out"
    [[ "$(sb_calls)" != *" rm "* ]] || fail "rm ran: $(sb_calls)"
}

end_force_removes_and_says_where_the_commits_are() {
    end_setup endforce
    end_commit 1
    sb_run end 113 --force
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_out" =~ refs/codeo/ended/$s113/[0-9]{8}T[0-9]{6}Z/\ in\ \./$s113 ]] || fail "stdout was: $sb_out"
    [[ "$(sb_calls)" == *$'\nsbx rm --force '"$s113"* ]] || fail "calls: $(sb_calls)"
}

end_with_uncommitted_changes_removes_nothing() {
    end_setup enddirty
    printf '## fix/x\n M a.txt\n?? b.txt\n' >"$sb_dir/status"
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_out" == *"$s113 has uncommitted changes:"* && "$sb_out" == *" M a.txt"* && "$sb_out" == *"?? b.txt"* ]] || fail "stdout was: $sb_out"
    [[ "$(tail -n 1 <<<"$sb_out")" == "nothing removed: commit and push it from the sandbox, or run: codeo-sandbox.sh end 113 --force" ]] || fail "stdout was: $sb_out"
    [[ "$(sb_calls)" != *" rm "* ]] || fail "rm ran: $(sb_calls)"
}

end_with_a_stash_removes_nothing() {
    end_setup endstash
    echo 'stash@{0}: WIP on fix/x: abc work' >"$sb_dir/stashes"
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_out" == *"has 1 stash(es):"* ]] || fail "stdout was: $sb_out"
    [[ "$(sb_calls)" != *" rm "* ]] || fail "rm ran: $(sb_calls)"
}

end_on_a_detached_head_removes_nothing() {
    end_setup enddetached
    echo '## HEAD (no branch)' >"$sb_dir/status"
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_out" == *"is on a detached HEAD"* ]] || fail "stdout was: $sb_out"
    [[ "$(sb_calls)" != *" rm "* ]] || fail "rm ran: $(sb_calls)"
}

end_with_unpushed_and_uncommitted_lists_both() {
    end_setup endboth
    end_commit 1
    printf '## fix/x\n M a.txt\n' >"$sb_dir/status"
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_out" == *"has 1 commit(s)"* && "$sb_out" == *"has uncommitted changes:"* ]] || fail "stdout was: $sb_out"
    [[ "$(tail -n 1 <<<"$sb_out")" == "nothing removed: commit and push it from the sandbox, or run: codeo-sandbox.sh end 113 --force" ]] || fail "stdout was: $sb_out"
}

end_force_with_uncommitted_work_says_it_is_not_kept() {
    end_setup endforcedirty
    printf '## fix/x\n M a.txt\n' >"$sb_dir/status"
    sb_run end 113 --force
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *$'\nsbx rm --force '"$s113"* ]] || fail "calls: $(sb_calls)"
    [[ "$(tail -n 1 <<<"$sb_out")" == "its uncommitted work was not kept" ]] || fail "stdout was: $sb_out"
}

end_with_a_failed_status_check_removes_nothing() {
    end_setup endstatusfail
    : >"$sb_dir/statusfail"
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$(tail -n 1 <<<"$sb_err")" == "codeo-sandbox: could not check $s113 for uncommitted work, nothing removed" ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *" rm "* ]] || fail "rm ran: $(sb_calls)"
}

end_with_crlf_status_is_clean() {
    end_setup endcrlf
    printf '## fix/x\r\n' >"$sb_dir/status"
    sb_run end 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *$'\nsbx rm --force '"$s113"* ]] || fail "calls: $(sb_calls)"
}

end_on_a_crlf_detached_head_removes_nothing() {
    end_setup endcrlfhead
    printf '## HEAD (no branch)\r\n' >"$sb_dir/status"
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_out" == *"is on a detached HEAD"* ]] || fail "stdout was: $sb_out"
    [[ "$(sb_calls)" != *" rm "* ]] || fail "rm ran: $(sb_calls)"
}

end_with_crlf_status_and_stash_lines_prints_no_cr() {
    end_setup endcrlflines
    printf '## fix/x\r\n M a.txt\r\n' >"$sb_dir/status"
    printf 'stash@{0}: WIP on fix/x: abc work\r\n' >"$sb_dir/stashes"
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_out" == *" M a.txt"* && "$sb_out" == *"has 1 stash(es):"* ]] || fail "stdout was: $sb_out"
    [[ "$sb_out" != *$'\r'* ]] || fail "stdout has a CR: $(printf %q "$sb_out")"
    [[ "$(sb_calls)" != *" rm "* ]] || fail "rm ran: $(sb_calls)"
}

end_with_nothing_to_lose_deletes_the_sandbox_refs() {
    end_setup endclear
    end_commit 1
    $real_git -C "$sb_dir/sandbox.git" push -q "$sb_dir/origin.git" refs/heads/work:refs/heads/work
    sb_run end 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ -z "$($real_git -C "$sb_dir/work/$s113" for-each-ref "refs/sandboxes/$s113/")" ]] || fail "refs remain"
}

end_force_sets_the_refs_aside() {
    end_setup endaside
    end_commit 1
    sb_run end 113 --force
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    local c=$sb_dir/work/$s113 ref
    [[ -z "$($real_git -C "$c" for-each-ref "refs/sandboxes/$s113/")" ]] || fail "refs remain"
    ref=$($real_git -C "$c" for-each-ref --format='%(refname)' "refs/codeo/ended/$s113/" | grep '/work$' || true)
    [[ "$ref" =~ ^refs/codeo/ended/$s113/[0-9]{8}T[0-9]{6}Z/work$ ]] || fail "ref was: $ref"
    [[ "$($real_git -C "$c" rev-parse "$ref")" == "$($real_git -C "$sb_dir/sandbox.git" rev-parse work)" ]] || fail "wrong tip"
    [[ "$sb_out" == *"${ref%work}"* ]] || fail "stdout was: $sb_out"
}

end_force_does_not_overwrite_refs_set_aside_earlier() {
    end_setup endclash
    end_commit 1
    printf '#!/bin/bash\necho 20260101T000000Z\n' >"$sb_dir/bin/date"
    chmod +x "$sb_dir/bin/date"
    local c=$sb_dir/work/$s113 early
    early=$($real_git -C "$c" rev-parse HEAD)
    $real_git -C "$c" update-ref "refs/codeo/ended/$s113/20260101T000000Z/work" "$early"
    sb_run end 113 --force
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "${sb_err##*$'\n'}" == "codeo-sandbox: removed $s113, but could not set aside its refs under refs/sandboxes/$s113/ in ./$s113" ]] || fail "stderr was: $sb_err"
    [[ "$($real_git -C "$c" rev-parse "refs/codeo/ended/$s113/20260101T000000Z/work")" == "$early" ]] || fail "earlier ref changed"
    [[ -n "$($real_git -C "$c" for-each-ref "refs/sandboxes/$s113/work")" ]] || fail "refs moved"
}

a_second_sandbox_for_the_number_starts_clean() {
    end_setup endsecond
    end_commit 1
    sb_run end 113 --force
    ((sb_rc == 0)) || fail "first exited $sb_rc: $sb_err"
    $real_git -C "$sb_dir/sandbox.git" branch -q -D work
    $real_git -C "$sb_dir/sandbox.git" branch -q second main
    $real_git -C "$sb_dir/sandbox.git" push -q "$sb_dir/origin.git" second
    sb_meta "$s113"
    : >"$sb_dir/calls"
    sb_run end 113
    ((sb_rc == 0)) || fail "second exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *"sbx rm --force $s113"* ]] || fail "calls: $(sb_calls)"
    [[ "$sb_out" == "removed $s113" ]] || fail "stdout was: $sb_out"
}

# end_pull_head <k>: publish the sandbox's branch work as refs/pull/<k>/head on origin, as a pull request
# leaves it after a squash merge: no origin branch holds the commits.
end_pull_head() {
    $real_git -C "$sb_dir/sandbox.git" push -q "$sb_dir/origin.git" "refs/heads/work:refs/pull/$1/head"
}

end_after_a_squash_merge_removes_the_sandbox() {
    end_setup endsquash
    end_commit 2
    end_pull_head 7
    sb_run end 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_out" == "removed $s113" ]] || fail "stdout was: $sb_out"
    [[ "$(sb_calls)" == *$'\nsbx rm --force '"$s113"* ]] || fail "calls: $(sb_calls)"
}

end_lists_a_commit_made_after_the_pull_request_head() {
    end_setup endafterpr
    end_commit 1
    end_pull_head 7
    end_commit 1
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_out" == *"has 1 commit(s)"* && "$sb_out" == *"unpushed 1"* ]] || fail "stdout was: $sb_out"
    [[ "$(sb_calls)" != *" rm "* ]] || fail "rm ran: $(sb_calls)"
}

end_with_a_failed_pull_request_fetch_removes_nothing() {
    end_setup endprfetch
    end_commit 1
    end_pull_head 7
    cat >"$sb_dir/bin/git" <<STUB
#!/bin/bash
echo "git \$*" >>"$sb_dir/calls"
[[ "\$*" == *refs/pull/* ]] && exit 1
exec "$real_git" "\$@"
STUB
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$(tail -n 1 "$sb_dir/err")" == *"nothing removed"* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *" rm "* ]] || fail "rm ran: $(sb_calls)"
}

end_without_origin_removes_nothing() {
    end_setup endorigin
    $real_git -C "$sb_dir/work/$s113" remote set-url origin "$sb_dir/nowhere.git"
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_err" == *origin* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *" rm "* ]] || fail "rm ran: $(sb_calls)"
}

end_with_a_failed_sandbox_fetch_removes_nothing() {
    end_setup endfetch
    $real_git -C "$sb_dir/work/$s113" remote set-url "sandbox-$s113" "$sb_dir/nowhere.git"
    local form
    for form in "" --force; do
        sb_run end 113 $form
        ((sb_rc == 1)) || fail "[$form] exited $sb_rc"
        [[ "$(sb_calls)" != *" rm "* ]] || fail "[$form] rm ran: $(sb_calls)"
        [[ "$sb_err" == *"could not fetch sandbox-$s113 into $s113"* ]] || fail "[$form] stderr was: $sb_err"
        [[ "$sb_err" == *"nothing in it could be read, so nothing can be proved or kept; to remove it anyway run: sbx rm --force $s113"* ]] || fail "[$form] stderr was: $sb_err"
        if [[ -n "$form" ]]; then
            [[ "$sb_err" == *"(--force cannot keep commits it could not fetch), nothing removed"* ]] || fail "[$form] stderr was: $sb_err"
        else
            [[ "$sb_err" != *"--force cannot keep"* && "$sb_err" == *"nothing removed"* ]] || fail "[$form] stderr was: $sb_err"
        fi
    done
}

end_names_a_way_out_when_a_stopped_sandbox_cannot_start() {
    end_setup endnostart
    echo "$s113 claude stopped" >"$sb_dir/sandboxes"
    : >"$sb_dir/truefail"
    local form
    for form in "" --force; do
        sb_run end 113 $form
        ((sb_rc == 1)) || fail "[$form] exited $sb_rc"
        [[ "$(sb_calls)" != *" rm "* ]] || fail "[$form] rm ran: $(sb_calls)"
        [[ "$sb_err" == *"could not start $s113"* && "$sb_err" == *"to remove it anyway run: sbx rm --force $s113"* ]] || fail "[$form] stderr was: $sb_err"
        if [[ -n "$form" ]]; then
            [[ "$sb_err" == *"(--force cannot keep commits it could not fetch), nothing removed"* ]] || fail "[$form] stderr was: $sb_err"
        else
            [[ "$sb_err" == *"nothing removed"* && "$sb_err" != *"--force cannot keep"* ]] || fail "[$form] stderr was: $sb_err"
        fi
    done
}

end_starts_a_stopped_sandbox_first() {
    end_setup endstopped
    echo "$s113 claude stopped" >"$sb_dir/sandboxes"
    sb_run end 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    local want
    want=$'sbx ls\nsbx exec '"$s113"$' true\ngit -C '"$s113"$' fetch sandbox-'"$s113"
    [[ "$(sb_calls)" == "$want"* ]] || fail "calls: $(sb_calls)"
    [[ "$(sb_calls)" == *$'\nsbx rm --force '"$s113"* ]] || fail "no rm: $(sb_calls)"
}

end_on_a_missing_sandbox_is_one_line() {
    end_setup endmissing
    : >"$sb_dir/sandboxes"
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_err" == "codeo-sandbox: no sandbox $s113" ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" == "sbx ls" ]] || fail "calls: $(sb_calls)"
}

end_without_the_clone_is_one_line() {
    end_setup endnoclone
    rm -rf "$sb_dir/work/$s113"
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$(sb_err_lines)" == 1 ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *" rm "* ]] || fail "rm ran: $(sb_calls)"
}

end_with_no_sandbox_refs_removes_nothing() {
    end_setup endnorefs
    $real_git -C "$sb_dir/work/$s113" config "remote.sandbox-$s113.fetch" "+refs/heads/*:refs/remotes/sandbox-$s113/*"
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "${sb_err##*$'\n'}" == "codeo-sandbox: no branches of $s113 were found under refs/sandboxes/$s113/ after the fetch, so nothing can be proved and nothing is removed: end 113 --force removes it anyway" ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *" rm "* ]] || fail "rm ran: $(sb_calls)"
}

end_force_with_no_sandbox_refs_removes() {
    end_setup endnorefsforce
    $real_git -C "$sb_dir/work/$s113" config "remote.sandbox-$s113.fetch" "+refs/heads/*:refs/remotes/sandbox-$s113/*"
    sb_run end 113 --force
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *$'\nsbx rm --force '"$s113"* ]] || fail "calls: $(sb_calls)"
}

end_lists_at_most_ten_commits() {
    end_setup endten
    end_commit 12
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$(grep -c 'unpushed' <<<"$sb_out")" == 10 ]] || fail "stdout was: $sb_out"
    [[ "$sb_out" == *"and 2 more"* ]] || fail "no 'and 2 more': $sb_out"
}

end_with_sbx_exe_fetches_with_git_exe_from_the_clone() {
    end_setup endwin windows
    rm "$sb_dir/bin/sbx"
    sb_run end 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(<"$sb_dir/git.exe_cwd")" == "$sb_dir/work/$s113" ]] || fail "git.exe ran in: $(<"$sb_dir/git.exe_cwd")"
    [[ "$(sb_calls)" == *$'\ngit.exe fetch sandbox-'"$s113"$'\n'* ]] || fail "calls: $(sb_calls)"
    [[ "$(sb_calls)" == *$'\nsbx.exe rm --force '"$s113"* ]] || fail "calls: $(sb_calls)"
}

open_writes_the_title_and_opens_the_clone_folder() {
    sb_setup open
    sb_meta "$s113"
    echo "$s113 claude running (detached)" >"$sb_dir/sandboxes"
    sb_run open 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    local want
    want=$'sbx ls\nsbx exec '"$s113"$' bash .devcontainer/scripts/window-title.sh\nsbx exec '"$s113"$' pwd\nssh -o BatchMode=yes -o ConnectTimeout=10 '"$s113"$'.sbx -- true\ncode --folder-uri vscode-remote://ssh-remote+'"$s113"$'.sbx/sandbox/clone'
    [[ "$(sb_calls)" == "$want" ]] || fail "calls: $(sb_calls)"
    # CODEO_CODE replaces code
    printf '#!/bin/bash\necho "mycode $*" >>"%s/calls"\n' "$sb_dir" >"$sb_dir/bin/mycode"
    chmod +x "$sb_dir/bin/mycode"
    : >"$sb_dir/calls"
    CODEO_CODE=mycode sb_run open 113
    ((sb_rc == 0)) || fail "CODEO_CODE exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *$'\nmycode --folder-uri vscode-remote://ssh-remote+'"$s113"$'.sbx/sandbox/clone' ]] || fail "CODEO_CODE calls: $(sb_calls)"
    [[ "$(sb_calls)" != *$'\ncode '* ]] || fail "code also ran"
}

open_starts_a_stopped_sandbox_detached() {
    sb_setup openstopped
    sb_meta "$s113"
    echo "$s113 claude stopped" >"$sb_dir/sandboxes"
    sb_run open 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls | sed -n 2p)" == "sbx run -d --name $s113" ]] || fail "calls: $(sb_calls)"
    [[ "$(sb_calls | sed -n 3p)" == "sbx exec $s113 bash .devcontainer/scripts/window-title.sh" ]] || fail "calls: $(sb_calls)"
}

open_on_a_detached_sandbox_runs_nothing_more() {
    sb_setup opendetached
    sb_meta "$s113"
    echo "$s113 claude running (detached)" >"$sb_dir/sandboxes"
    sb_run open 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" != *"sbx run"* ]] || fail "calls: $(sb_calls)"
}

a_failed_run_d_is_one_line() {
    sb_setup runfail
    sb_meta "$s113"
    echo "$s113 claude stopped" >"$sb_dir/sandboxes"
    : >"$sb_dir/runfail"
    sb_run open 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_err" == *"run -d --name $s113"* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_err_lines)" == 1 ]] || fail "stderr not one line: $sb_err"
    [[ "$(sb_calls)" != *$'\ncode '* ]] || fail "code ran: $(sb_calls)"
}

issue_with_a_failed_run_d_is_one_line() {
    sb_setup issuerunfail
    mkdir -p "$sb_dir/work/$s113/.git"
    sb_meta "$s113"
    echo "$s113 claude stopped" >"$sb_dir/sandboxes"
    : >"$sb_dir/runfail"
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_err" == *"run -d --name $s113"* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_err_lines)" == 1 ]] || fail "stderr not one line: $sb_err"
}

open_on_a_missing_sandbox_names_the_command_that_creates_it() {
    sb_setup openmissing
    sb_run open 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_err" == *"codeo-sandbox.sh issue 113 <branch>"* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_err_lines)" == 1 ]] || fail "stderr not one line: $sb_err"
    [[ "$(sb_calls)" != *exec* ]] || fail "calls: $(sb_calls)"
    sb_run shell 113
    ((sb_rc == 1)) || fail "shell exited $sb_rc"
    [[ "$sb_err" == *"codeo-sandbox.sh issue 113 <branch>"* ]] || fail "shell stderr was: $sb_err"
}

open_without_ssh_setup_says_to_run_setup_ssh() {
    sb_setup opennossh
    sb_meta "$s113"
    echo "$s113 claude running" >"$sb_dir/sandboxes"
    : >"$sb_dir/sshfail"
    sb_run open 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$sb_err" == "codeo-sandbox: $s113.sbx does not resolve over SSH: run sbx setup ssh, then open again" ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *$'\ncode '* ]] || fail "code ran: $(sb_calls)"
    SB_SBX=sbx.exe sb_run open 113
    ((sb_rc == 1)) || fail "sbx.exe exited $sb_rc"
    [[ "$sb_err" == *"run sbx.exe setup ssh"* ]] || fail "sbx.exe stderr was: $sb_err"
    [[ "$(sb_calls)" == *"ssh.exe -o BatchMode=yes -o ConnectTimeout=10 $s113.sbx -- true"* && "$(sb_calls)" != *cmd.exe* ]] || fail "sbx.exe calls: $(sb_calls)"
}

open_with_sbx_exe_launches_through_cmd_exe() {
    sb_setup opencmd
    sb_meta "$s113"
    echo "$s113 claude running" >"$sb_dir/sandboxes"
    SB_SBX=sbx.exe sb_run open 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *$'\nssh.exe -o BatchMode=yes -o ConnectTimeout=10 '"$s113"$'.sbx -- true\ncmd.exe /c code --folder-uri vscode-remote://ssh-remote+'"$s113"$'.sbx/sandbox/clone' ]] || fail "calls: $(sb_calls)"
    [[ "$(sb_calls)" != *$'\ncode '* ]] || fail "code ran directly: $(sb_calls)"
    if [[ -d /mnt/c ]]; then
        [[ "$(<"$sb_dir/cmd_cwd")" == /mnt/c ]] || fail "cmd.exe ran in $(<"$sb_dir/cmd_cwd")"
    fi
}

open_checks_ssh_without_prompting() {
    sb_setup openbatch
    sb_meta "$s113"
    echo "$s113 claude running" >"$sb_dir/sandboxes"
    sb_run open 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *$'\nssh -o BatchMode=yes -o ConnectTimeout=10 '"$s113"$'.sbx'* ]] || fail "calls: $(sb_calls)"
}

open_percent_encodes_the_folder_path() {
    sb_setup openenc
    sb_meta "$s113"
    echo "$s113 claude running" >"$sb_dir/sandboxes"
    echo "/wsl.localhost/U/home/a b/$s113" >"$sb_dir/sbxpwd"
    sb_run open 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *$'\ncode --folder-uri vscode-remote://ssh-remote+'"$s113"$'.sbx/wsl.localhost/U/home/a%20b/'"$s113" ]] || fail "calls: $(sb_calls)"
}

issue_takes_the_identity_from_the_host_gitconfig() {
    sb_setup gitcfg
    mkdir -p "$sb_dir/home" "$sb_dir/work/$s113/.git"
    sb_meta "$s113"
    printf '[user]\n\tname = Cfg Dev\n\temail = cfg@x.test\n' >"$sb_dir/home/.gitconfig"
    unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL
    HOME="$sb_dir/home" GIT_CONFIG_GLOBAL="$sb_dir/home/.gitconfig" SB_REAL_GIT="$real_git" sb_run issue 113 fix/x
    [[ "$(sb_calls)" == *'env CODEO_CMD_MODE=1 GIT_AUTHOR_NAME=Cfg Dev GIT_AUTHOR_EMAIL=cfg@x.test bash .devcontainer'* ]] || fail "calls: $(sb_calls)"
}

# sb_gitcfg_macos <xcode-select exit code|none>: a macOS issue run with a gitconfig holding Cfg Dev and the
# environment holding Env Dev.
sb_gitcfg_macos() {
    mkdir -p "$sb_dir/home" "$sb_dir/work/$s113/.git"
    sb_meta "$s113"
    printf '[user]\n\tname = Cfg Dev\n\temail = cfg@x.test\n' >"$sb_dir/home/.gitconfig"
    sb_macos
    # "none" still installs a stub, exiting 127 as a missing command would, so a real /usr/bin/xcode-select is never reached
    local xs=$1
    [[ $xs == none ]] && xs=127
    printf '#!/bin/bash\nexit %s\n' "$xs" >"$sb_dir/bin/xcode-select"
    chmod +x "$sb_dir/bin/xcode-select"
    GIT_AUTHOR_NAME='Env Dev' GIT_AUTHOR_EMAIL=env@x.test HOME="$sb_dir/home" GIT_CONFIG_GLOBAL="$sb_dir/home/.gitconfig" SB_REAL_GIT="$real_git" sb_run issue 113 fix/x
}

issue_on_macos_without_command_line_tools_takes_the_identity_from_the_environment() {
    sb_setup macnoclt
    sb_gitcfg_macos 1
    [[ "$(sb_calls)" == *'GIT_AUTHOR_NAME=Env Dev GIT_AUTHOR_EMAIL=env@x.test bash .devcontainer'* && "$(sb_calls)" != *'Cfg Dev'* ]] || fail "calls: $(sb_calls)"
}

issue_on_macos_with_command_line_tools_takes_the_identity_from_gitconfig() {
    sb_setup macclt
    sb_gitcfg_macos 0
    [[ "$(sb_calls)" == *'GIT_AUTHOR_NAME=Cfg Dev GIT_AUTHOR_EMAIL=cfg@x.test bash .devcontainer'* ]] || fail "calls: $(sb_calls)"
}

a_missing_xcode_select_on_macos_counts_as_no_git() {
    sb_setup macnoxs
    sb_gitcfg_macos none
    [[ "$(sb_calls)" == *'GIT_AUTHOR_NAME=Env Dev GIT_AUTHOR_EMAIL=env@x.test bash .devcontainer'* && "$(sb_calls)" != *'Cfg Dev'* ]] || fail "calls: $(sb_calls)"
}

open_on_macos_without_code_is_one_line() {
    sb_setup macnocode
    sb_meta "$s113"
    echo "$s113 claude running (detached)" >"$sb_dir/sandboxes"
    sb_macos
    rm "$sb_dir/bin/code"
    sb_run open 113
    ((sb_rc == 1)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_err" == "codeo-sandbox: code is not on PATH"* && "$sb_err" != *$'\n'* ]] || fail "stderr was: $sb_err"
    [[ "$sb_err" == *"Install 'code' command in PATH"* && "$sb_err" == *CODEO_CODE* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *$'\ncode '* && "$(sb_calls)" != code* ]] || fail "calls: $(sb_calls)"
}

issue_on_macos_without_command_line_tools_says_so_before_the_clone() {
    sb_setup macnoclt-clone
    sb_macos
    printf '#!/bin/bash\nexit 1\n' >"$sb_dir/bin/xcode-select"
    chmod +x "$sb_dir/bin/xcode-select"
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_err" == *"xcode-select --install"* && "$sb_err" != *$'\n'* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *"git clone"* ]] || fail "calls: $(sb_calls)"
    [[ "$(sb_calls)" != *"track "* ]] || fail "tracker called: $(sb_calls)"
}

open_on_macos_with_codeo_code_skips_the_code_check() {
    sb_setup maccodeocode
    sb_meta "$s113"
    echo "$s113 claude running (detached)" >"$sb_dir/sandboxes"
    sb_macos
    rm "$sb_dir/bin/code"
    printf '#!/bin/bash\necho "mycode $*" >>"%s/calls"\n' "$sb_dir" >"$sb_dir/bin/mycode"
    chmod +x "$sb_dir/bin/mycode"
    CODEO_CODE=mycode sb_run open 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls | tail -n 1)" == "mycode --folder-uri vscode-remote://ssh-remote+$s113.sbx/sandbox/clone" ]] || fail "calls: $(sb_calls)"
    [[ "$sb_err" != *"code is not on PATH"* ]] || fail "stderr was: $sb_err"
}

open_on_macos_with_code_launches_it() {
    sb_setup maccode
    sb_meta "$s113"
    echo "$s113 claude running (detached)" >"$sb_dir/sandboxes"
    sb_macos
    sb_run open 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls | tail -n 1)" == "code --folder-uri vscode-remote://ssh-remote+$s113.sbx/sandbox/clone" ]] || fail "calls: $(sb_calls)"
}

shell_execs_bash_in_the_clone() {
    sb_setup shell
    sb_meta "$s113"
    echo "$s113 claude running" >"$sb_dir/sandboxes"
    sb_run shell 113 </dev/null
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls | tail -n 1)" == "sbx exec -i $s113 bash -l" ]] || fail "calls: $(sb_calls)"
    if command -v script >/dev/null 2>&1; then
        : >"$sb_dir/calls"
        echo "$s113 claude running" >"$sb_dir/sandboxes"
        (cd "$sb_dir/work" && script -qec "env -u CODEO_SBX STUB_LOGIN=tester PATH='$sb_dir/bin:$mirror' '$bash_abs' '$script' shell 113" /dev/null >/dev/null 2>&1) || true
        [[ "$(sb_calls | tail -n 1)" == "sbx exec -it $s113 bash -l" ]] || fail "tty calls: $(sb_calls)"
    fi
}

docs_readme_documents_each_sub_command() {
    local readme="$repo/.sbx/README.md" sub
    [[ -f "$readme" ]] || { fail "no .sbx/README.md"; return 0; }
    for sub in issue open shell end; do
        grep -Eq "^\|.*codeo-sandbox\.sh $sub\b" "$readme" || fail "no table row for $sub"
    done
}

docs_readme_says_issue_and_open_run_detached() {
    local sec
    sec=$(sed -n '/^## Stopped sandboxes/,/^## /p' "$repo/.sbx/README.md")
    [[ "$sec" == *'run -d'* && "$sec" == *'`issue`'* && "$sec" == *'`open`'* ]] || fail "section was: $sec"
}

docs_readme_gives_the_download_line() {
    grep -Fq 'curl -fsSL -o codeo-sandbox.sh https://raw.githubusercontent.com/kbajpai/codeo/main/.sbx/codeo-sandbox.sh' \
        "$repo/.sbx/README.md" 2>/dev/null || fail "the download line is missing"
}

docs_readme_gives_the_extension_route() {
    local readme="$repo/.sbx/README.md" s
    for s in 'sbx policy allow network "*.gallery.vsassets.io,*.gallerycdn.vsassets.io"' \
        '"remote.SSH.defaultExtensions": ["anthropic.claude-code", "timonwong.shellcheck", "bierner.markdown-mermaid"]' \
        'sbx policy rm network --resource' 'balanced'; do
        grep -Fq -- "$s" "$readme" 2>/dev/null || fail "the README does not hold: $s"
    done
    # Anchor: the bullets that name .sbx/codeo-sandbox.sh and the sbx policy allow network rule, found by content, not by line.
    local bullets
    bullets=$(grep -E '^- .*\.sbx/codeo-sandbox\.sh' "$repo/CHANGELOG.md" | grep -F 'sbx policy allow network')
    [[ -n "$bullets" ]] || fail "no CHANGELOG bullet names .sbx/codeo-sandbox.sh and the sbx policy allow network rule"
    [[ "$bullets" != *'with the extensions from the user setting `remote.SSH.defaultExtensions`;'* ]] ||
        fail "the CHANGELOG bullet still says the extensions come from remote.SSH.defaultExtensions alone"
    [[ "$bullets" == *'which needs a one-time `sbx policy allow network` rule'* ]] ||
        fail "the CHANGELOG bullet does not say the extension route needs a one-time sbx policy allow network rule"
}

docs_readme_says_end_replaces_the_docker_rm_line() {
    grep -Eq 'end <N>.*replaces the `docker rm' "$repo/.sbx/README.md" 2>/dev/null ||
        fail "the README does not say end replaces the docker rm line"
}

docs_readme_states_the_stops() {
    grep -Fxq '## Stopped sandboxes' "$repo/.sbx/README.md" 2>/dev/null || fail "no Stopped sandboxes section"
}

docs_readme_says_how_to_move_the_pin() {
    grep -Eq '\.sbx/claude-image.*CHANGELOG|CHANGELOG.*\.sbx/claude-image' "$repo/.sbx/README.md" 2>/dev/null ||
        fail "no README line has both .sbx/claude-image and CHANGELOG"
}

docs_readme_says_where_the_pin_is_read() {
    local readme="$repo/.sbx/README.md" s
    for s in 'CODEO_SBX_IMAGE' 'codeo-<N>/.sbx/claude-image' 'origin/HEAD'; do
        grep -Fq -- "$s" "$readme" 2>/dev/null || fail "the README does not name $s"
    done
}

docs_readme_says_where_forced_refs_go() {
    grep -Fq 'refs/codeo/ended/codeo-<N>/' "$repo/.sbx/README.md" 2>/dev/null || fail "the README does not name refs/codeo/ended/codeo-<N>/"
}

docs_readme_says_how_a_unreadable_sandbox_is_removed() {
    grep -Fq 'sbx rm --force codeo-<N>' "$repo/.sbx/README.md" 2>/dev/null ||
        fail "the README does not name sbx rm --force codeo-<N> for a sandbox end cannot read"
}

docs_readme_says_the_marker_names_the_sandbox() {
    grep -Fq 'sandbox: codeo-<N>' "$repo/.sbx/README.md" 2>/dev/null ||
        fail "the README does not say the lock takes sandbox: codeo-<N>"
}

docs_readme_names_codeo_code() {
    grep -Fq 'CODEO_CODE' "$repo/.sbx/README.md" 2>/dev/null || fail "the README does not name CODEO_CODE"
}

docs_the_hand_off_says_whichever_route() {
    local f="$repo/.codeo/overlays/init.md"
    grep -Fq 'Whichever route' "$f" || fail "init overlay lacks 'Whichever route'"
    ! grep -Fq 'Either way' "$f" || fail "init overlay still says 'Either way'"
}

docs_evaluation_page_names_the_script_as_it_is() {
    ! grep -Fq 'does not exist yet' "$repo/docs/dev-environment-sbx-evaluation.md" || fail "the evaluation page says the script does not exist yet"
}

docs_changelog_names_the_sandbox_route() {
    grep -Eq '^- .*\.sbx/codeo-sandbox\.sh.*\(#99' "$repo/CHANGELOG.md" || fail "no CHANGELOG bullet for the sandbox route"
}

docs_changelog_names_the_sandbox_lock() {
    local hits
    hits=$(grep -E '^- .*--sandbox.*\(#131' "$repo/CHANGELOG.md" || true)
    [[ -n "$hits" ]] || fail "no CHANGELOG bullet for the sandbox lock"
}

docs_the_hand_off_names_the_third_route() {
    grep -Fq 'bash codeo-sandbox.sh issue <N> <branch>' "$repo/.codeo/overlays/init.md" || fail "init overlay lacks the sandbox route"
    grep -Fq '.sbx/README.md' "$repo/.devcontainer/README.md" || fail "the dev container README does not point at .sbx/README.md"
}

docs_nothing_says_never_macos() {
    local hits
    hits=$(grep -rIn 'never macOS' "$repo/README.md" "$repo/.sbx" "$repo/.devcontainer" "$repo"/docs/*.md || true)
    [[ -z "$hits" ]] || fail "a page still says never macOS: $hits"
}

docs_nothing_says_a_sandbox_needs_linux_or_wsl2_only() {
    ! grep -Fq 'a sandbox needs Linux or WSL2' "$repo/.devcontainer/README.md" || fail "the dev container README still says a sandbox needs Linux or WSL2"
}

docs_sbx_readme_says_what_macos_needs() {
    local f="$repo/.sbx/README.md" s
    for s in 'brew install docker/tap/sbx' 'Apple silicon' 'macOS 14' 'brew install bash'; do
        grep -Fq -- "$s" "$f" || fail "the sbx README lacks '$s'"
    done
    grep -Fxq '## On macOS' "$f" || fail "the sbx README lacks the '## On macOS' heading"
}

docs_changelog_names_the_macos_sandbox() {
    grep -Eq '^- .*macOS.*sandbox.*\(#176' "$repo/CHANGELOG.md" || fail "no CHANGELOG bullet for the macOS sandbox"
}

docs_evaluation_page_records_the_macos_check() {
    local f="$repo/docs/dev-environment-sbx-evaluation.md" s
    grep -Fxq -- "**T14: sbx on macOS.**" "$f" || fail "the evaluation page lacks the T14 line"
    for s in "brew install docker/tap/sbx" "sw_vers" "Apple silicon" "macOS Keychain denied access"; do
        grep -Fq -- "$s" "$f" || fail "the evaluation page lacks '$s'"
    done
}

issue_confirms_then_creates_then_adds_the_sandbox_row() {
    sb_setup trk_create
    sb_run issue 152 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    local c
    c=$(grep "^track confirm 152\$\|^sbx create\|^track add 152 sandbox $s152\$" "$sb_dir/calls" | sed 's/ --clone.*//')
    [[ "$c" == "track confirm 152"$'\nsbx create'$'\ntrack add 152 sandbox '"$s152" ]] || fail "order: $c"
}

refusal_leaves_no_clone() {
    sb_setup noclone
    STUB_CONFIRM_RC=1 sb_run issue 152 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc, not 1"
    [[ "$(sb_calls)" != *"git clone"* ]] || fail "cloned: $(sb_calls)"
    [[ ! -e "$sb_dir/work/$s152" ]] || fail "$s152 exists"
    [[ "$(sb_calls)" != *"sbx create"* ]] || fail "created: $(sb_calls)"
}

issue_passes_yes_to_confirm() {
    sb_setup trk_yes
    sb_run issue 152 fix/x --yes
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *$'\ntrack confirm 152 --yes\n'* ]] || fail "calls: $(sb_calls)"
}

issue_warns_about_a_local_container_with_the_same_name() {
    sb_setup trk_local
    cat >"$sb_dir/bin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"${0%/bin/docker}/calls"
printf 'other\ncodeo-152\n'
STUB
    chmod +x "$sb_dir/bin/docker"
    sb_run issue 152 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *$'\ntrack confirm 152 --local a container codeo-152 exists on this host\n'* ]] || fail "calls: $(sb_calls)"
    sb_setup trk_local_none
    printf '#!/bin/bash\nexit 1\n' >"$sb_dir/bin/docker"
    chmod +x "$sb_dir/bin/docker"
    sb_run issue 152 fix/x
    ((sb_rc == 0)) || fail "failing docker: exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *$'\ntrack confirm 152\n'* ]] || fail "failing docker calls: $(sb_calls)"
}

issue_warns_about_a_local_container_named_for_the_owner() {
    sb_setup trk_owner
    cat >"$sb_dir/bin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"${0%/bin/docker}/calls"
printf 'other\ncodeo-alice-2bd806c9-152\n'
STUB
    chmod +x "$sb_dir/bin/docker"
    STUB_LOGIN=Alice sb_run issue 152 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *$'\ntrack confirm 152 --local a container codeo-alice-2bd806c9-152 exists on this host\n'* ]] || fail "owner form calls: $(sb_calls)"
    sb_setup trk_other_owner
    printf '#!/bin/bash\nprintf "other\\ncodeo-alice-2bd806c9-152\\n"\n' >"$sb_dir/bin/docker"
    chmod +x "$sb_dir/bin/docker"
    STUB_LOGIN=bob sb_run issue 152 fix/x
    [[ "$(sb_calls)" == *$'\ntrack confirm 152\n'* ]] || fail "another owner's container named: $(sb_calls)"
    sb_setup trk_both
    printf '#!/bin/bash\nprintf "codeo-152\\ncodeo-alice-2bd806c9-152\\n"\n' >"$sb_dir/bin/docker"
    chmod +x "$sb_dir/bin/docker"
    STUB_LOGIN=alice sb_run issue 152 fix/x
    [[ "$(sb_calls)" == *$'\ntrack confirm 152 --local containers codeo-alice-2bd806c9-152 and codeo-152 exist on this host\n'* ]] || fail "both calls: $(sb_calls)"
    # CODEO_OWNER names no one; with no GitHub login codeo-sandbox.sh refuses rather than reading CODEO_OWNER.
    sb_setup trk_nologin
    printf '#!/bin/bash\nprintf "other\\ncodeo-alice-2bd806c9-152\\n"\n' >"$sb_dir/bin/docker"
    chmod +x "$sb_dir/bin/docker"
    STUB_LOGIN='' CODEO_OWNER=alice sb_run issue 152 fix/x
    ((sb_rc == 1)) || fail "no login: exited $sb_rc, want 1: $sb_err"
    [[ "$sb_err" == *"cannot tell who you are"* ]] || fail "no login stderr: $sb_err"
}

check_name_follows_codeo_repo_url() {
    sb_setup cnurl
    echo git@example.com:Fork/Repo.git >"$sb_dir/origin"
    CODEO_REPO_URL=https://example.com/fork/repo.git sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "matching fork: exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *"sbx run -d"* ]] || fail "matching fork: start path did not run: $(sb_calls)"
    sb_setup cnurl_other
    echo https://example.com/fork/other.git >"$sb_dir/origin"
    CODEO_REPO_URL=https://example.com/fork/repo.git sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "other origin: exited $sb_rc: $sb_err"
    [[ "$sb_err" == *"does not hold example.com/fork/repo"*"example.com/fork/other"* ]] || fail "other origin stderr: $sb_err"
    sb_setup cnurl_github
    echo https://github.com/kbajpai/codeo.git >"$sb_dir/origin"
    CODEO_REPO_URL=https://example.com/fork/repo.git sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "github origin under an override: exited $sb_rc: $sb_err"
    sb_setup cnurl_unset
    echo https://example.com/fork/repo.git >"$sb_dir/origin"
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "unset: a non-github origin: exited $sb_rc: $sb_err"
    [[ "$sb_err" == *"does not hold github.com/kbajpai/codeo"* ]] || fail "unset stderr: $sb_err"
    sb_setup cnurl_cred
    echo https://example.com/fork/other.git >"$sb_dir/origin"
    CODEO_REPO_URL=https://user:SECRET@example.com/fork/repo.git sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "credentials: exited $sb_rc: $sb_err"
    [[ "$sb_err" == *example.com/fork/repo* && "$sb_err" != *SECRET* && "$sb_out" != *SECRET* ]] || fail "credentials leaked: $sb_err"
}

# host_clone_setup <name>: an existing clone work/<owner-scoped> on fix/x, no sandbox yet.
host_clone_setup() {
    sb_setup "$1"
    mkdir -p "$sb_dir/work/$s113/.git"
    sb_meta "$s113"
}

an_existing_clone_of_another_repository_is_refused_before_anything_starts() {
    host_clone_setup hostother
    echo https://user:SECRET@github.com/Other/Thing.git >"$sb_dir/hostorigin"
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_err" == *"$s113"*"github.com/kbajpai/codeo"*"github.com/other/thing"* ]] || fail "stderr was: $sb_err"
    [[ "$sb_err" != *SECRET* && "$sb_out" != *SECRET* ]] || fail "credentials leaked: $sb_err"
    [[ "$(sb_calls)" != *"sbx create"* ]] || fail "create was called: $(sb_calls)"
    [[ "$(sb_calls)" != *devcontainer-start* ]] || fail "the start script ran: $(sb_calls)"
}

an_unreadable_origin_is_refused_before_create() {
    host_clone_setup hostunreadable
    : >"$sb_dir/hostoriginfail"
    sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc: $sb_err"
    [[ "$sb_err" == *"$s113"*"origin is unreadable"* ]] || fail "stderr was: $sb_err"
    [[ "$(sb_calls)" != *"sbx create"* ]] || fail "create was called: $(sb_calls)"
    [[ "$(sb_calls)" != *devcontainer-start* ]] || fail "the start script ran: $(sb_calls)"
}

a_matching_origin_goes_on_to_create() {
    host_clone_setup hostmatch
    echo git@github.com:KBajpai/Codeo.git >"$sb_dir/hostorigin"
    sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *"sbx create"* ]] || fail "create did not run: $(sb_calls)"
}

the_origin_of_a_clone_made_from_CODEO_REPO_URL_matches() {
    host_clone_setup hostcreds
    sb_meta "$s113" tester example.com/fork/repo
    echo https://example.com/fork/repo.git >"$sb_dir/hostorigin"
    echo https://example.com/fork/repo.git >"$sb_dir/origin"
    CODEO_REPO_URL=https://user:SECRET@example.com/fork/repo.git sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "matching fork: exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *"sbx create"* ]] || fail "create did not run: $(sb_calls)"
    echo https://example.com/fork/other.git >"$sb_dir/hostorigin"
    CODEO_REPO_URL=https://user:SECRET@example.com/fork/repo.git sb_run issue 113 fix/x
    ((sb_rc == 1)) || fail "other: exited $sb_rc: $sb_err"
    [[ "$sb_err" == *example.com/fork/repo*example.com/fork/other* && "$sb_err" != *SECRET* && "$sb_out" != *SECRET* ]] || fail "stderr was: $sb_err"
}

a_confirm_stop_creates_nothing() {
    sb_setup trk_stop
    STUB_CONFIRM_RC=1 sb_run issue 152 fix/x
    ((sb_rc == 1)) || fail "exited $sb_rc, not 1"
    [[ "$(sb_calls)" != *"sbx create"* ]] || fail "create was called"
    [[ "$(sb_calls)" != *"track add"* ]] || fail "add was called"
}

issue_on_an_existing_sandbox_neither_confirms_nor_adds() {
    sb_setup trk_exists
    mkdir -p "$sb_dir/work/$s152/.git"
    sb_meta "$s152"
    echo "$s152 claude running" >"$sb_dir/sandboxes"
    echo 'codeo-152' >"$sb_dir/lockname"
    echo 'fix/x' >"$sb_dir/branch"
    sb_run issue 152 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" != *"track "* ]] || fail "tracker called: $(sb_calls)"
}

a_failing_tracker_does_not_fail_the_creation() {
    sb_setup trk_fail
    printf 'echo "track $*" >>"${0%%/track.sh}/calls"\n[[ "$1" == confirm ]] || exit 3\n' >"$sb_dir/track.sh"
    sb_run issue 152 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(sb_calls)" == *"track add 152 sandbox $s152"* ]] || fail "calls: $(sb_calls)"
    [[ "$sb_err" == *"note: the tracking comment was not updated (track add exited 3); see the track: line above"* ]] || fail "no note: $sb_err"
}

# sb_repo_tracker: a tracker that logs the CODEO_REPO_URL it runs with, one line per call, to $sb_dir/repo.
sb_repo_tracker() {
    printf '%s\n' 'echo "${CODEO_REPO_URL-unset}" >>"${0%/track.sh}/repo"' 'exit 0' >"$sb_dir/track.sh"
}

the_tracker_runs_with_the_default_repository_when_none_is_set() {
    sb_setup trk_repo_default
    sb_repo_tracker
    sb_run issue 152 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ -s "$sb_dir/repo" ]] || fail "tracker not called"
    [[ "$(sort -u "$sb_dir/repo")" == 'https://github.com/kbajpai/codeo.git' ]] || fail "repo: $(tr '\n' '|' <"$sb_dir/repo")"
}

the_tracker_runs_with_a_set_repository_unchanged() {
    sb_setup trk_repo_set
    sb_repo_tracker
    echo https://example.com/fork.git >"$sb_dir/origin"
    CODEO_REPO_URL=https://example.com/fork.git sb_run issue 152 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ -s "$sb_dir/repo" ]] || fail "tracker not called"
    [[ "$(sort -u "$sb_dir/repo")" == 'https://example.com/fork.git' ]] || fail "repo: $(tr '\n' '|' <"$sb_dir/repo")"
}

a_missing_tracker_is_one_note_once() {
    sb_setup trk_missing
    SB_TRACK=$sb_dir/nope.sh sb_run issue 152 fix/x
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    [[ "$(grep -c 'codeo-sandbox: note: codeo-track.sh is not beside' "$sb_dir/err")" == 1 ]] || fail "stderr: $sb_err"
}

the_tracker_beside_a_bare_script_name_is_found() {
    sb_setup trk_bare
    mkdir -p "$sb_dir/here"
    cp "$script" "$sb_dir/here/codeo-sandbox.sh"
    printf 'echo "track $*" >>"%s/calls"\n' "$sb_dir" >"$sb_dir/here/codeo-track.sh"
    sb_rc=0
    (cd "$sb_dir/here" && env -u CODEO_TRACK -u CODEO_SBX PATH="$sb_dir/bin:$mirror" "$bash_abs" codeo-sandbox.sh issue 152 fix/x >"$sb_dir/out" 2>"$sb_dir/err") || sb_rc=$?
    ((sb_rc == 0)) || fail "exited $sb_rc: $(<"$sb_dir/err")"
    [[ "$(<"$sb_dir/err")" != *"not beside this script"* ]] || fail "tracker not found: $(<"$sb_dir/err")"
    [[ "$(sb_calls)" == *$'track confirm 152\n'* ]] || fail "calls: $(sb_calls)"
}

end_marks_the_sandbox_removed_after_the_rm() {
    end_setup trk_end
    sb_run end 113
    ((sb_rc == 0)) || fail "exited $sb_rc: $sb_err"
    local c
    c=$(grep '^sbx rm\|^track mark' "$sb_dir/calls")
    [[ "$c" == "sbx rm --force $s113"$'\ntrack mark 113 sandbox '"$s113 removed" ]] || fail "calls: $c"
}

a_refused_end_marks_nothing() {
    end_setup trk_end_refused
    end_commit 1
    sb_run end 113
    ((sb_rc == 1)) || fail "exited $sb_rc"
    [[ "$(sb_calls)" != *"track "* ]] || fail "tracker called: $(sb_calls)"
}

# A machine whose global git config excludes .sbx must not stop pin_setup from committing the pin.
pin_setup_ignores_a_global_excludes_file_listing_sbx() {
    local h=$scratch/hostile
    [[ "${GIT_CONFIG_GLOBAL:-}" == "$scratch/gitconfig-global" ]] || fail "the file-top isolation is not in force: GIT_CONFIG_GLOBAL is ${GIT_CONFIG_GLOBAL:-unset}"
    [[ "${GIT_CONFIG_NOSYSTEM:-}" == 1 ]] || fail "the file-top isolation is not in force: GIT_CONFIG_NOSYSTEM is ${GIT_CONFIG_NOSYSTEM:-unset}"
    [[ "${XDG_CONFIG_HOME:-}" == "$scratch/xdg" ]] || fail "the file-top isolation is not in force: XDG_CONFIG_HOME is ${XDG_CONFIG_HOME:-unset}"
    mkdir -p "$h/xdg/git"
    printf '.sbx\n' >"$h/ignore"
    printf '.sbx\n' >"$h/xdg/git/ignore"
    printf '[core]\n\texcludesFile = %s/ignore\n' "$h" >"$h/gitconfig"
    export GIT_CONFIG_GLOBAL="$h/gitconfig" XDG_CONFIG_HOME="$h/xdg"
    # Backgrounded and waited on: errexit is off inside an `if` condition, so the subshell would not stop at git add.
    (pin_setup hostile-raw a b) >/dev/null 2>"$scratch/hostile-raw.err" &
    if wait $!; then
        fail "the hostile global excludes did not stop git add .sbx, so this case proves nothing"
    fi
    grep -qF 'ignored' "$scratch/hostile-raw.err" || fail "the control failed, but not because git refused an ignored path: $(cat "$scratch/hostile-raw.err")"
    isolate_git_config
    pin_setup hostile a b
    $real_git -C "$sb_dir/origin.git" cat-file -e fix/x:.sbx/claude-image || fail "the pin was not committed under a hostile global excludes file"
    isolate_git_config
}

system_mirror_leaves_out_the_hidden_names() {
    local n m="$scratch/m" s1="$scratch/sys1" s2="$scratch/sys2"
    rm -rf "$m" "$s1" "$s2"
    mkdir -p "$s1" "$s2"
    for n in "${system_hidden[@]}"; do
        printf '#!/bin/sh\n' >"$s1/$n"
        chmod +x "$s1/$n"
    done
    for n in keep; do
        printf '#!/bin/sh\n' >"$s1/$n"
        printf '#!/bin/sh\n' >"$s2/$n"
        chmod +x "$s1/$n" "$s2/$n"
    done
    printf '#!/bin/sh\n' >"$s2/only2"
    chmod +x "$s2/only2"
    system_mirror "$m" "$s1" "$s2"
    for n in "${system_hidden[@]}"; do
        [[ ! -e "$m/$n" && ! -L "$m/$n" ]] || fail "$n is in the mirror"
    done
    [[ -e "$m/keep" ]] || fail "keep is not in the mirror"
    [[ -e "$m/only2" ]] || fail "only2 is not in the mirror"
    [[ "$(readlink "$m/keep")" == "$s1/keep" ]] || fail "keep does not link to the first directory"
}

sandbox_owner_namespacing_and_permissions() {
    sb_setup ownerns
    STUB_LOGIN=alice sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "alice issue failed: rc=$sb_rc err=$sb_err"
    STUB_LOGIN=bob sb_run issue 113 fix/x
    ((sb_rc == 0)) || fail "bob issue failed: rc=$sb_rc err=$sb_err"
    [[ -d "$sb_dir/work/codeo-alice-2bd806c9-113" && -d "$sb_dir/work/codeo-bob-81b637d8-113" ]] ||
        fail "owner-scoped sandbox clones missing"
    [[ "$(ls -ld "$sb_dir/work/codeo-alice-2bd806c9-113" | awk '{print substr($1,1,10)}')" == "drwx------" ]] ||
        fail "clone dir mode not 0700: $(ls -ld "$sb_dir/work/codeo-alice-2bd806c9-113")"
    [[ "$(ls -ld "$sb_dir/work/.meta-codeo-alice-2bd806c9-113" | awk '{print substr($1,1,10)}')" == "-rw-------" ]] ||
        fail "meta file mode not 0600: $(ls -ld "$sb_dir/work/.meta-codeo-alice-2bd806c9-113")"
}

sandbox_owner_gate_refuses_foreign_and_unowned_and_records_override() {
    sb_setup ownergate
    echo 'codeo-113 claude running (detached)' >"$sb_dir/sandboxes"
    sb_meta codeo-113 alice
    # Foreign owner bob is refused on open and shell without --override
    STUB_LOGIN=bob sb_run open 113
    ((sb_rc == 1)) || fail "bob open without override: rc=$sb_rc"
    [[ "$sb_err" == *"belongs to alice, not bob"* ]] || fail "bob open err: $sb_err"
    [[ "$(sb_calls)" != *"code "* ]] || fail "bob open launched code"
    STUB_LOGIN=bob sb_run shell 113 </dev/null
    ((sb_rc == 1)) || fail "bob shell without override: rc=$sb_rc"
    [[ "$sb_err" == *"belongs to alice, not bob"* ]] || fail "bob shell err: $sb_err"
    # Failed override recording fails closed and touches nothing
    : >"$sb_dir/calls"
    STUB_LOGIN=bob STUB_OVERRIDE_RC=3 sb_run open 113 --override "alice is OOO"
    ((sb_rc == 1)) || fail "failed override should exit 1: rc=$sb_rc"
    [[ "$sb_err" == *"could not record --override"* && "$(sb_calls)" != *"code "* ]] ||
        fail "failed override not fail-closed: err=$sb_err calls=$(sb_calls)"
    # Valid override records on tracker and proceeds
    : >"$sb_dir/calls"
    STUB_LOGIN=bob sb_run open 113 --override "alice is OOO"
    ((sb_rc == 0)) || fail "valid override failed: rc=$sb_rc err=$sb_err"
    [[ "$(sb_calls)" == *"track override 113 alice alice is OOO"* ]] || fail "override not recorded: $(sb_calls)"
    # Unowned legacy sandbox (no metadata file) is refused without --override
    rm -f "$sb_dir/work/.meta-codeo-113"
    STUB_LOGIN=bob sb_run open 113
    ((sb_rc == 1)) || fail "unowned without override: rc=$sb_rc"
    [[ "$sb_err" == *"has no recorded owner"* ]] || fail "unowned err: $sb_err"
}

cases=(
    sandbox_owner_namespacing_and_permissions
    sandbox_owner_gate_refuses_foreign_and_unowned_and_records_override
    issue_fetch_failure_shows_no_credentials
    issue_create_failure_shows_no_credentials
    end_fetch_failures_show_no_credentials
    issue_clone_failure_shows_no_credentials
    system_mirror_leaves_out_the_hidden_names
    usage_without_arguments_exits_2
    bad_numbers_and_branches_exit_2_before_any_call
    no_sbx_is_one_line
    no_sbx_on_macos_names_the_brew_install
    no_sbx_off_macos_keeps_the_wsl2_message
    codeo_sbx_on_macos_skips_the_message
    a_failing_uname_is_not_macos
    sbx_is_preferred_over_sbx_exe
    codeo_sbx_overrides_both
    sandbox_state_reads_the_ls_rows
    sandbox_state_ignores_a_row_with_fewer_than_three_columns
    a_failed_ls_stops_issue_with_one_line
    the_script_is_committed_executable_with_a_bash_shebang
    config_suite_covers_the_sandbox_folder
    issue_clones_the_branch_on_the_host
    issue_refuses_a_host_clone_on_another_branch
    issue_refuses_a_folder_that_is_not_a_clone
    issue_adds_the_windows_trust_line_once
    issue_skips_the_windows_trust_with_linux_sbx
    issue_without_git_exe_prints_the_trust_command
    issue_without_wsl_distro_name_prints_the_trust_todo
    issue_creates_with_the_limits
    issue_creates_at_the_pinned_image
    a_pin_that_is_not_a_digest_is_refused
    the_pin_file_is_a_digest
    issue_reads_the_pin_from_the_clone
    issue_reads_the_pin_from_the_default_branch_when_the_branch_has_none
    issue_without_any_pin_is_one_line
    issue_pin_override_wins_over_the_clone
    issue_fast_forwards_a_stale_clone_before_creating
    issue_refuses_a_clone_that_cannot_fast_forward
    issue_refuses_when_origin_has_no_branch
    issue_leaves_the_clone_alone_when_the_sandbox_exists
    issue_runs_the_start_script_with_the_identity
    issue_rerun_on_an_existing_sandbox_creates_nothing
    issue_leaves_the_sandbox_running_detached
    issue_writes_the_sandbox_marker
    issue_names_the_next_step_when_the_start_script_fails
    issue_rerun_needs_no_pin
    issue_name_that_disagrees_with_the_lock_is_refused
    check_name_refuses_a_lock_for_another_issue
    check_name_refuses_when_the_lock_cannot_be_read
    check_name_refuses_another_repo
    check_name_refuses_an_unreadable_origin
    check_name_refuses_another_host
    check_name_never_prints_credentials_of_the_origin
    check_name_follows_codeo_repo_url
    an_existing_clone_of_another_repository_is_refused_before_anything_starts
    an_unreadable_origin_is_refused_before_create
    a_matching_origin_goes_on_to_create
    the_origin_of_a_clone_made_from_CODEO_REPO_URL_matches
    check_name_passes_a_matching_lock_and_repo
    sandbox_path_prints_the_working_folder
    open_writes_the_title_and_opens_the_clone_folder
    open_starts_a_stopped_sandbox_detached
    open_on_a_detached_sandbox_runs_nothing_more
    a_failed_run_d_is_one_line
    issue_with_a_failed_run_d_is_one_line
    open_on_a_missing_sandbox_names_the_command_that_creates_it
    open_without_ssh_setup_says_to_run_setup_ssh
    open_with_sbx_exe_launches_through_cmd_exe
    open_checks_ssh_without_prompting
    open_percent_encodes_the_folder_path
    check_name_refuses_no_lock
    issue_takes_the_identity_from_the_host_gitconfig
    issue_on_macos_without_command_line_tools_takes_the_identity_from_the_environment
    issue_on_macos_with_command_line_tools_takes_the_identity_from_gitconfig
    a_missing_xcode_select_on_macos_counts_as_no_git
    open_on_macos_without_code_is_one_line
    issue_on_macos_without_command_line_tools_says_so_before_the_clone
    open_on_macos_with_codeo_code_skips_the_code_check
    open_on_macos_with_code_launches_it
    shell_execs_bash_in_the_clone
    end_with_nothing_to_lose_removes_the_sandbox
    end_with_an_unpushed_commit_removes_nothing
    end_force_removes_and_says_where_the_commits_are
    end_with_uncommitted_changes_removes_nothing
    end_with_a_stash_removes_nothing
    end_on_a_detached_head_removes_nothing
    end_with_unpushed_and_uncommitted_lists_both
    end_force_with_uncommitted_work_says_it_is_not_kept
    end_with_a_failed_status_check_removes_nothing
    end_with_crlf_status_is_clean
    end_on_a_crlf_detached_head_removes_nothing
    end_with_crlf_status_and_stash_lines_prints_no_cr
    end_with_nothing_to_lose_deletes_the_sandbox_refs
    end_force_sets_the_refs_aside
    end_force_does_not_overwrite_refs_set_aside_earlier
    a_second_sandbox_for_the_number_starts_clean
    end_after_a_squash_merge_removes_the_sandbox
    end_lists_a_commit_made_after_the_pull_request_head
    end_with_a_failed_pull_request_fetch_removes_nothing
    end_without_origin_removes_nothing
    end_with_a_failed_sandbox_fetch_removes_nothing
    end_starts_a_stopped_sandbox_first
    end_names_a_way_out_when_a_stopped_sandbox_cannot_start
    end_on_a_missing_sandbox_is_one_line
    end_without_the_clone_is_one_line
    end_with_no_sandbox_refs_removes_nothing
    end_force_with_no_sandbox_refs_removes
    end_lists_at_most_ten_commits
    end_with_sbx_exe_fetches_with_git_exe_from_the_clone
    docs_readme_documents_each_sub_command
    docs_readme_says_issue_and_open_run_detached
    docs_readme_gives_the_download_line
    docs_readme_gives_the_extension_route
    docs_readme_says_end_replaces_the_docker_rm_line
    docs_readme_states_the_stops
    docs_readme_says_how_to_move_the_pin
    docs_readme_says_where_the_pin_is_read
    docs_readme_says_where_forced_refs_go
    docs_readme_says_how_a_unreadable_sandbox_is_removed
    docs_readme_says_the_marker_names_the_sandbox
    docs_readme_names_codeo_code
    docs_the_hand_off_says_whichever_route
    docs_evaluation_page_names_the_script_as_it_is
    docs_changelog_names_the_sandbox_route
    docs_changelog_names_the_sandbox_lock
    docs_the_hand_off_names_the_third_route
    docs_nothing_says_never_macos
    docs_nothing_says_a_sandbox_needs_linux_or_wsl2_only
    docs_sbx_readme_says_what_macos_needs
    docs_changelog_names_the_macos_sandbox
    docs_evaluation_page_records_the_macos_check
    issue_confirms_then_creates_then_adds_the_sandbox_row
    issue_passes_yes_to_confirm
    refusal_leaves_no_clone
    issue_warns_about_a_local_container_with_the_same_name
    issue_warns_about_a_local_container_named_for_the_owner
    a_confirm_stop_creates_nothing
    issue_on_an_existing_sandbox_neither_confirms_nor_adds
    a_failing_tracker_does_not_fail_the_creation
    the_tracker_runs_with_the_default_repository_when_none_is_set
    the_tracker_runs_with_a_set_repository_unchanged
    a_missing_tracker_is_one_note_once
    the_tracker_beside_a_bare_script_name_is_found
    end_marks_the_sandbox_removed_after_the_rm
    a_refused_end_marks_nothing
    pin_setup_ignores_a_global_excludes_file_listing_sbx
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
