#!/usr/bin/env bash
# Guards the help framework of .devcontainer/codeo: -h/--help and `codeo help`, the overview, the
# `--` rule and the short usage error. Each case is a function named in the cases=( ... ) array.
#
#   bash tests/codeo-help.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$repo/.devcontainer/codeo"
# shellcheck source=fixtures/help-harness.sh
source "$repo/tests/fixtures/help-harness.sh"

commands="home issue shell open list rm go done default update help"
seven=$'NAME\nSYNOPSIS\nDESCRIPTION\nOPTIONS\nEXIT STATUS\nENVIRONMENT\nEXAMPLES'
case_name=""

fail() { h_fail "$case_name" "$1"; }

case_overview_forms_agree() {
    h_setup
    local f first="" out
    for f in --help -h help; do
        h_run "$script" "$f"
        [[ "$h_status" -eq 0 ]] || fail "$f: status $h_status, want 0"
        [[ -z "$h_err" ]] || fail "$f: stderr '$h_err', want empty"
        [[ ! -s "$h_dir/calls" ]] || fail "$f: made calls: $(cat "$h_dir/calls")"
        if [[ -z "$first" ]]; then first=$h_out; else [[ "$h_out" == "$first" ]] || fail "$f: stdout differs from --help"; fi
    done
    out=$(h_headings "$first")
    [[ "$out" == "$seven" ]] || fail "headings are: $(tr '\n' '|' <<<"$out")"
    local c
    for c in $commands --version; do
        grep -qF -- "$c" <<<"$first" || fail "overview does not name $c"
    done
}

case_overview_has_the_path_hint_only_when_off_path() {
    h_setup
    h_run "$script" help
    [[ "$(tail -n1 <<<"$h_out")" == 'export PATH="$HOME/.local/bin:$PATH"' ]] || fail "off PATH: last line is not the export line"
    h_status=0
    env -i HOME="$h_dir/home" PATH="$h_dir/home/.local/bin:$h_dir/bin:/usr/bin:/bin" CODEO_HOME="$h_dir/codeo" \
        bash "$script" help >"$h_dir/out" 2>"$h_dir/err" || h_status=$?
    ! grep -qF 'export PATH=' "$h_dir/out" || fail "on PATH: the export line is printed"
}

case_help_about_help() {
    h_setup
    local a
    for a in "help help" "help --help"; do
        # shellcheck disable=SC2086
        h_run "$script" $a
        [[ "$h_status" -eq 0 ]] || fail "$a: status $h_status"
        grep -qxF '  codeo help - show help for codeo or one of its commands' <<<"$h_out" || fail "$a: NAME line missing"
        [[ "$(h_headings "$h_out")" == "$seven" ]] || fail "$a: headings wrong"
    done
}

case_help_needs_nothing() {
    h_setup
    h_status=0
    env -i PATH="$h_dir/bin:/usr/bin:/bin" bash "$script" --help >"$h_dir/out" 2>"$h_dir/err" || h_status=$?
    [[ "$h_status" -eq 0 ]] || fail "HOME unset: status $h_status"
    mkdir -p "$h_dir/checkout/.git"
    h_status=0
    env -i HOME="$h_dir/home" PATH="$h_dir/bin:/usr/bin:/bin" CODEO_HOME="$h_dir/checkout" bash "$script" --help \
        >"$h_dir/out" 2>"$h_dir/err" || h_status=$?
    [[ "$h_status" -eq 0 ]] || fail "CODEO_HOME with .git: status $h_status"
    h_run "$script" --help
    [[ "$h_status" -eq 0 && ! -e "$h_dir/codeo" ]] || fail "absent CODEO_HOME: status $h_status or it was created"
    [[ ! -s "$h_dir/calls" ]] || fail "made calls: $(cat "$h_dir/calls")"
}

case_dashdash() {
    h_setup
    h_run "$script" default -- sandbox
    [[ "$h_status" -eq 0 ]] || fail "default -- sandbox: status $h_status, err $h_err"
    h_run "$script" default
    [[ "$h_out" == sandbox ]] || fail "default then prints '$h_out', want sandbox"
    h_run "$script" default sandbox -- --force
    [[ "$h_status" -eq 2 ]] || fail "default sandbox -- --force: status $h_status, want 2"
    h_run "$script" default -- --help
    [[ "$h_status" -eq 2 ]] || fail "default -- --help: status $h_status, want 2"
}

case_usage_is_short() {
    h_setup
    local a want=$'usage: codeo <command> [args]\nTry '"'codeo --help'"' for more information.'
    for a in "" frob "help frob" "frob --help" "help rm extra" "--help rm" "--version x"; do
        # shellcheck disable=SC2086
        h_run "$script" $a
        [[ "$h_status" -eq 2 ]] || fail "'$a': status $h_status, want 2"
        [[ -z "$h_out" ]] || fail "'$a': stdout '$h_out'"
        [[ "$h_err" == "$want" ]] || fail "'$a': stderr is: $h_err"
    done
}

case_every_variable_is_documented() {
    h_setup
    h_run "$script" --help
    local v env_section
    env_section=$(sed -n '/^ENVIRONMENT$/,/^EXAMPLES$/p' <<<"$h_out")
    while read -r v; do
        [[ "$v" == CODEO_VERSION ]] && continue
        grep -qw "$v" <<<"$env_section" || fail "$v is read but not in the overview's ENVIRONMENT"
    done < <(grep -oE '\$\{?CODEO_[A-Z_]+' "$script" | tr -d '${' | sort -u)
}

case_every_command_has_a_page_of_help() {
    local got want
    got=$(grep -E '^ +[a-z|-]+\) cmd_' "$script" | grep -oE 'cmd_[a-z]+' | sed 's/^cmd_//' | sort -u | tr '\n' ' ')
    want=$(printf '%s\n' $commands version | sort | tr '\n' ' ')
    [[ "$got" == "$want" ]] || fail "main dispatches: $got; want: $want"
}

cases=(
    case_overview_forms_agree
    case_overview_has_the_path_hint_only_when_off_path
    case_help_about_help
    case_help_needs_nothing
    case_dashdash
    case_usage_is_short
    case_every_variable_is_documented
    case_every_command_has_a_page_of_help
)
for case_name in "${cases[@]}"; do
    "$case_name"
done
h_finish
