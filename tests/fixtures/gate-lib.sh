#!/usr/bin/env bash
# Sourced by tests/gate*.test.sh. Never run. Builds the scratch world a gate.sh test needs and runs the
# script in it.
#
#   gate_setup [<gate-json>]   makes $scratch/origin.git (bare), $work (a clone on main with
#                              .codeo/config.json; <gate-json> is the value of its "gate" key, none when
#                              omitted), the stubs gh, ssh and sleep in $stubs (each logs its arguments to
#                              $stubs/<name>.log and succeeds), and sets PATH to the stubs plus a mirror of
#                              the system programs. Needs $scratch (a directory the caller removes).
#   gate_config [<gate-json>]  rewrites $work/.codeo/config.json
#   gate_run <args...>         runs scripts/gate.sh in $work; sets out, err (stdout, stderr) and rc
#   gh_calls                   prints the gh stub's log (one call per line)
#   assert_eq, assert_contains, assert_lacks   count failures in $failures; $case_desc names the case
#
# Needs $plugin_root set by the caller.
# shellcheck disable=SC2154,SC2034  # plugin_root and scratch come from the caller; out, err, rc are read by it
# shellcheck source=system-mirror.sh
source "$plugin_root/tests/fixtures/system-mirror.sh"
# shellcheck source=path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}
assert_contains() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack != *"$needle"* ]]; then
        echo "FAIL: $case_desc — $label: [$haystack] does not contain [$needle]"
        failures=$((failures + 1))
    fi
}
assert_lacks() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack == *"$needle"* ]]; then
        echo "FAIL: $case_desc — $label: [$haystack] contains [$needle]"
        failures=$((failures + 1))
    fi
}

gate_config() {
    local gate=${1:-}
    {
        printf '{"schema":1,"repo":{"owner":"o","name":"r"},"baseBranch":"main"'
        [[ -z $gate ]] || printf ',"gate":%s' "$gate"
        printf '}\n'
    } >"$work/.codeo/config.json"
}

gate_setup() {
    export GIT_CONFIG_GLOBAL="$scratch/gitconfig" GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
    export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
    : >"$GIT_CONFIG_GLOBAL"
    unset CODEO_GATE_MAC_HOST CODEO_PROJECT_ROOT
    rm -rf "$scratch/work" "$scratch/origin.git" "$scratch/stubs"
    work=$scratch/work
    stubs=$scratch/stubs
    mkdir -p "$stubs"
    local name
    for name in gh ssh sleep; do
        printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >>"%s/%s.log"\nexit 0\n' "$stubs" "$name" >"$stubs/$name"
        chmod +x "$stubs/$name"
    done
    # the mirror is slow to build, so it is built once per scratch directory
    [[ -d $scratch/mirror ]] || system_mirror "$scratch/mirror"
    gate_path="$stubs:$scratch/mirror"
    git init -q --bare -b main "$scratch/origin.git"
    git clone -q "$scratch/origin.git" "$work" 2>/dev/null
    git -C "$work" checkout -q -b main 2>/dev/null || true
    mkdir -p "$work/.codeo"
    gate_config "${1:-}"
    echo base >"$work/README"
    git -C "$work" add -A
    git -C "$work" commit -q -m base
    git -C "$work" push -q origin main 2>/dev/null
}

gate_run() {
    out=$(cd "$work" && PATH="$gate_path" bash "$plugin_root/scripts/gate.sh" "$@" 2>"$scratch/err") && rc=0 || rc=$?
    err=$(<"$scratch/err")
}

gh_calls() {
    cat "$stubs/gh.log" 2>/dev/null || true
}
