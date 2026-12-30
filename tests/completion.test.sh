#!/usr/bin/env bash
# Guards `codeo completion bash|zsh`: both scripts are valid, the bash one completes what the help texts list, it runs
# nothing when Tab is pressed, and a bad argument is a usage error.
#
#   bash tests/completion.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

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
    want=$(printf '%s\n' $cmds --help --project --version -h -v | sort)
    [[ "$got" == "$want" ]] || fail "codeo <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo he)
    [[ "$got" == help ]] || fail "codeo he offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo rm 5 -)
    want=$(printf '%s\n' --container --force --override --runtime --sandbox --worktree -h --help | sort)
    [[ "$got" == "$want" ]] || fail "codeo rm 5 - offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo help "")
    want=$(printf '%s\n' $cmds | sort)
    [[ "$got" == "$want" ]] || fail "codeo help <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo default "")
    [[ "$got" == $'container\nsandbox' ]] || fail "codeo default <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo serve "")
    [[ "$got" == $'add\ncheck\nhosts\ninstall\nremove\nset\nsync\nuninstall' ]] || fail "codeo serve <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo shell "")
    [[ "$got" == home ]] || fail "codeo shell <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo open "")
    [[ "$got" == home ]] || fail "codeo open <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo gate "")
    want=$(printf '%s\n' config next queue run settings status unqueue watch | sort)
    [[ "$got" == "$want" ]] || fail "codeo gate <TAB> offers: $(tr '\n' ' ' <<<"$got"), want: $(tr '\n' ' ' <<<"$want")"
    got=$(complete_with codeo gate --project demo "")
    [[ "$got" == "$want" ]] || fail "codeo gate --project demo <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo gate run "")
    [[ -z "$got" ]] || fail "codeo gate run <TAB> offers: $got"
    got=$(complete_with codeo rm -- "")
    [[ -z "$got" ]] || fail "codeo rm -- <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo nosuch --)
    [[ -z "$got" ]] || fail "codeo nosuch -- offers: $(tr '\n' ' ' <<<"$got")"
}

case_bash_color_depth_and_value_flags() {
    local got
    gen bash
    # --color= expands to valid values, never bare --color
    got=$(complete_with codeo update --color)
    [[ "$got" == $'--color=always\n--color=auto\n--color=never' ]] || fail "codeo update --color offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo update --color "=" "")
    [[ "$got" == $'always\nauto\nnever' ]] || fail "codeo update --color = offers: $(tr '\n' ' ' <<<"$got")"
    # positional depth: single-value commands stop offering values after first positional
    got=$(complete_with codeo help rm "")
    [[ -z "$got" ]] || fail "codeo help rm <TAB> offers: $got"
    got=$(complete_with codeo default container "")
    [[ -z "$got" ]] || fail "codeo default container <TAB> offers: $got"
    got=$(complete_with codeo completion bash "")
    [[ -z "$got" ]] || fail "codeo completion bash <TAB> offers: $got"
    got=$(complete_with codeo serve install "")
    [[ -z "$got" ]] || fail "codeo serve install <TAB> offers: $got"
    # value-taking flags (--version, --override) do not suggest unrelated positional values
    got=$(complete_with codeo update --version "")
    [[ -z "$got" ]] || fail "codeo update --version <TAB> offers: $got"
    got=$(complete_with codeo shell --override "")
    [[ -z "$got" ]] || fail "codeo shell --override <TAB> offers: $got"
    got=$(complete_with codeo go --runtime "")
    [[ "$got" == $'container\nworktree' ]] || fail "codeo go --runtime <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo go --host "")
    [[ -z "$got" ]] || fail "codeo go --host <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo go --caps "")
    [[ -z "$got" ]] || fail "codeo go --caps <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo serve add --caps "")
    [[ -z "$got" ]] || fail "codeo serve add --caps <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    got=$(complete_with codeo gate watch --interval "")
    [[ -z "$got" ]] || fail "codeo gate watch --interval <TAB> offers: $(tr '\n' ' ' <<<"$got")"
    # generated bash script passes shellcheck when installed
    if command -v shellcheck >/dev/null 2>&1; then
        shellcheck -s bash "$h_dir/comp.bash" || fail "shellcheck failed on generated bash completion"
    fi
}

case_zsh_descriptions_and_serve_filtering() {
    gen zsh
    grep -qF -- '--color=auto:' "$h_dir/comp.zsh" || fail "zsh lacks --color=auto"
    grep -qF -- '--color=always:' "$h_dir/comp.zsh" || fail "zsh lacks --color=always"
    grep -qF -- '--color=never:' "$h_dir/comp.zsh" || fail "zsh lacks --color=never"
    grep -qF "'home:the home dev container'" "$h_dir/comp.zsh" || fail "zsh lacks shell/open home"
    ! grep -qE "'(authorize|deauthorize|holds|env):" "$h_dir/comp.zsh" || fail "zsh exposes internal serve verbs"
    # wrapped OPTIONS descriptions (e.g. --version) include continuation text
    grep -qF 'not with CODEO_RAW_URL' "$h_dir/comp.zsh" || fail "zsh truncated --version continuation line"
    # gate subcommands in zsh match scripts/gate.sh (including run and config)
    local sub
    for sub in run next watch queue unqueue status settings config; do
        grep -qF "'$sub:" "$h_dir/comp.zsh" || fail "zsh lacks gate subcommand '$sub'"
    done
    grep -qF 'return to the repository' "$h_dir/comp.zsh" || fail "zsh truncated gate config continuation line"
}

case_gate_completion_matches_gate_sh() {
    local sub got want
    want=$(awk '/^        run \| / { sub(/\).*/, ""); gsub(/[|]/, " "); for (i=1; i<=NF; i++) print $i } /^        config\)/ { print "config" }' "$repo/scripts/gate.sh" | sort)
    [[ -n "$want" ]] || fail "could not extract gate subcommands from scripts/gate.sh"
    gen bash
    got=$(complete_with codeo gate "")
    [[ "$got" == "$want" ]] || fail "bash gate <TAB> offers '$(tr '\n' ' ' <<<"$got")', gate.sh has '$(tr '\n' ' ' <<<"$want")'"
    gen zsh
    for sub in $want; do
        grep -qF "'$sub:" "$h_dir/comp.zsh" || fail "zsh lacks gate.sh subcommand '$sub'"
    done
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
            if [[ "$f" == --color ]]; then
                for v in --color=auto --color=always --color=never; do
                    grep -qxF -- "$v" <<<"$got" || fail "codeo $c -<TAB> lacks $v"
                    grep -qF -- "$v" "$zsh_file" || fail "codeo $c: the zsh script lacks $v"
                done
                continue
            fi
            grep -qxF -- "$f" <<<"$got" || fail "codeo $c -<TAB> lacks $f"
            grep -qF -- "$f" "$zsh_file" || fail "codeo $c: the zsh script lacks $f"
        done
    done
}

case_each_command_offers_exactly_its_flags() {
    local c flags got want
    gen bash
    while IFS=: read -r c flags; do
        got=$(complete_with codeo "$c" -)
        # shellcheck disable=SC2086
        want=$(printf '%s\n' $flags -h --help | sort)
        [[ "$got" == "$want" ]] || fail "codeo $c -<TAB> offers: $(tr '\n' ' ' <<<"$got"), want: $(tr '\n' ' ' <<<"$want")"
    done <<'TABLE'
home:--engine --rebuild --verbose
issue:--allow-branch-container --allow-privileged --caps --container --engine --host --override --rebuild --runtime --sandbox --verbose --worktree --yes
shell:--container --override --runtime --sandbox --worktree
open:--container --override --runtime --sandbox --worktree
list:--full --verbose
ls:--full --verbose
rm:--container --force --override --runtime --sandbox --worktree
go:--allow-privileged --caps --container --engine --host --runtime --sandbox --verbose --worktree --yes
done:--container --runtime --sandbox --worktree
default:
engine:
project:--base --codename --repo --unset
update:--cli-only --color=always --color=auto --color=never --check --dry-run --host --quiet -q --version
serve:--active --caps --fallback --max-containers --max-load --plain --priority
gate:--dry-run --interval --no-merge --once --project --sources
release:--date --dry-run --prepare-only --preview --project --skip-docs --skip-pins
completion:
help:
TABLE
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
    grep -qF "'ls:alias of list'" "$zsh_file" || fail "the zsh script lacks ls"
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
    case_bash_color_depth_and_value_flags
    case_zsh_descriptions_and_serve_filtering
    case_gate_completion_matches_gate_sh
    case_every_flag_of_every_command_is_completed
    case_each_command_offers_exactly_its_flags
    case_list_completes_verbose_and_full
    case_the_script_runs_nothing
    case_bad_arguments
)
for case_name in "${cases[@]}"; do
    "$case_name"
done
h_finish
