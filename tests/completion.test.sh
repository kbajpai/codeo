#!/usr/bin/env bash
# Guards `codeo completion bash|zsh`: both scripts are valid, the bash one completes what the help texts list, it runs
# nothing when Tab is pressed, and a bad argument is a usage error.
#
#   bash tests/completion.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$repo/.devcontainer/codeo"
# shellcheck source=fixtures/help-harness.sh
source "$repo/tests/fixtures/help-harness.sh"
case_name=""

fail() { h_fail "$case_name" "$1"; }

# in_section <text> <heading>: the lines of a help section.
in_section() { awk -v t="$2" '/^[A-Z][A-Z ]*$/{on=($0==t); next} on' <<<"$1"; }

# command_names: the commands of the overview's Commands: list, one per line.
command_names() {
    h_setup
    h_run "$script" --help
    in_section "$h_out" DESCRIPTION | sed -n 's/^    \([a-z]*\)  .*/\1/p'
}

# gen <shell>: generate the script into $h_dir/comp.<shell>; sets h_status, h_out, h_err.
gen() {
    h_setup
    h_run "$script" completion "$1"
    printf '%s\n' "$h_out" >"$h_dir/comp.$1"
}

# complete_with <words...>: source the bash script and print COMPREPLY, sorted, one per line. The last word is the
# one being completed.
complete_with() {
    local f=$h_dir/comp.bash
    PATH="$h_dir/bin:$h_mirror" bash -c '
        source "$1"; shift
        COMP_WORDS=("$@"); COMP_CWORD=$(($# - 1)); COMPREPLY=()
        _codeo
        printf "%s\n" ${COMPREPLY[@]+"${COMPREPLY[@]}"} | sort
    ' _ "$f" "$@"
}

case_bash_script_is_valid() {
    gen bash
    [[ "$h_status" -eq 0 ]] || fail "status $h_status, want 0: $h_err"
    [[ -z "$h_err" ]] || fail "stderr '$h_err', want empty"
    [[ "$(head -n1 "$h_dir/comp.bash")" == '# bash completion for codeo' ]] || fail "first line is '$(head -n1 "$h_dir/comp.bash")'"
    bash -n "$h_dir/comp.bash" || fail "bash -n failed"
    grep -qF 'complete -F _codeo codeo' "$h_dir/comp.bash" || fail "no 'complete -F _codeo codeo'"
}

case_zsh_script_is_valid() {
    gen zsh
    [[ "$h_status" -eq 0 ]] || fail "status $h_status, want 0: $h_err"
    [[ "$(head -n1 "$h_dir/comp.zsh")" == '#compdef codeo' ]] || fail "first line is '$(head -n1 "$h_dir/comp.zsh")'"
    [[ "$(tail -n1 "$h_dir/comp.zsh")" == 'if [ "$funcstack[1]" = "_codeo" ]; then _codeo "$@"; else compdef _codeo codeo; fi' ]] ||
        fail "last line is '$(tail -n1 "$h_dir/comp.zsh")'"
    if command -v zsh >/dev/null; then
        zsh -n "$h_dir/comp.zsh" || fail "zsh -n failed"
    else
        echo "skip: no zsh"
    fi
}

case_bash_behaviour() {
    local cmds got want
    cmds=$(command_names)
    gen bash
    got=$(complete_with codeo "")
    want=$(printf '%s\n' $cmds --help --version -h -v | sort)
    [[ "$got" == "$want" ]] || fail "codeo <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo he)
    [[ "$got" == help ]] || fail "codeo he offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo rm 5 -)
    want=$(printf '%s\n' --container --force --override --sandbox -h --help | sort)
    [[ "$got" == "$want" ]] || fail "codeo rm 5 - offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo help "")
    want=$(printf '%s\n' $cmds | sort)
    [[ "$got" == "$want" ]] || fail "codeo help <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo default "")
    [[ "$got" == $'container\nsandbox' ]] || fail "codeo default <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo serve "")
    [[ "$got" == $'add\nauthorize\ncheck\ndeauthorize\nenv\nholds\nhosts\ninstall\nremove\nuninstall' ]] || fail "codeo serve <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo rm -- "")
    [[ -z "$got" ]] || fail "codeo rm -- <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo nosuch --)
    [[ -z "$got" ]] || fail "codeo nosuch -- offers: $(tr '\n' ' ' <<<"$got")"
}

case_every_flag_of_every_command_is_completed() {
    local c out flags f got
    local zsh_file
    gen zsh
    zsh_file=$h_scratch/zsh.$$
    cp "$h_dir/comp.zsh" "$zsh_file"
    gen bash
    for c in $(command_names); do
        h_run "$script" "$c" --help
        out=$h_out
        flags=$(in_section "$out" OPTIONS | grep -E '^  -' | sed 's/^ *//;s/  .*//' | grep -oE -- '--?[a-zA-Z][a-zA-Z-]*' | sort -u || true)
        [[ -n "$flags" ]] || fail "codeo $c: no flags found in OPTIONS"
        got=$(complete_with codeo "$c" -)
        for f in $flags; do
            grep -qxF -- "$f" <<<"$got" || fail "codeo $c -<TAB> lacks $f"
            grep -qF -- "$f" "$zsh_file" || fail "codeo $c: the zsh script lacks $f"
        done
    done
}

case_list_completes_verbose_and_full() {
    local got zsh_file c
    gen bash
    got=$(complete_with codeo "")
    grep -qxF ls <<<"$got" || fail "codeo <TAB> lacks ls: $(tr '\n' ' ' <<<"$got")"
    for c in list ls; do
        got=$(complete_with codeo "$c" -)
        grep -qxF -- --verbose <<<"$got" || fail "codeo $c -<TAB> lacks --verbose: $(tr '\n' ' ' <<<"$got")"
        grep -qxF -- --full <<<"$got" || fail "codeo $c -<TAB> lacks --full: $(tr '\n' ' ' <<<"$got")"
    done
    gen zsh
    zsh_file=$h_scratch/zsh.list.$$
    cp "$h_dir/comp.zsh" "$zsh_file"
    grep -qF -- --verbose "$zsh_file" || fail "the zsh script lacks --verbose"
    grep -qF -- --full "$zsh_file" || fail "the zsh script lacks --full"
    grep -qE "^ +'ls:" "$zsh_file" || grep -qF "ls:" "$zsh_file" || fail "the zsh script lacks ls"
}

case_the_script_runs_nothing() {
    gen bash
    complete_with codeo "" >/dev/null
    complete_with codeo rm 5 - >/dev/null
    complete_with codeo help "" >/dev/null
    [[ ! -s "$h_dir/calls" ]] || fail "completing made calls: $(cat "$h_dir/calls")"
}

case_bad_arguments() {
    local a first
    h_setup
    for a in "completion" "completion fish" "completion bash zsh"; do
        # shellcheck disable=SC2086
        h_run "$script" $a
        [[ "$h_status" -eq 2 ]] || fail "$a: status $h_status, want 2"
        [[ -z "$h_out" ]] || fail "$a: stdout '$h_out'"
        [[ "$h_err" == "usage: codeo completion"* ]] || fail "$a: stderr is '$h_err'"
    done
    h_run "$script" completion --help
    first=$h_out
    [[ "$h_status" -eq 0 && -n "$first" ]] || fail "completion --help: status $h_status"
    h_run "$script" help completion
    [[ "$h_status" -eq 0 && "$h_out" == "$first" ]] || fail "help completion differs from completion --help"
}

cases=(
    case_bash_script_is_valid
    case_zsh_script_is_valid
    case_bash_behaviour
    case_every_flag_of_every_command_is_completed
    case_list_completes_verbose_and_full
    case_the_script_runs_nothing
    case_bad_arguments
)
for case_name in "${cases[@]}"; do
    "$case_name"
done
h_finish
