#!/usr/bin/env bash
# Guards -h/--help, the `--` rule and the short usage error of the scripts in the tools array. Each case
# loops over the tools; per-tool data (bad invocations, `--` invocations, the variables it documents) is
# kept in the tool_* functions below, so a later task adds a tool by extending `tools` and those functions.
#
#   bash tests/script-help.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=fixtures/help-harness.sh
source "$repo/tests/fixtures/help-harness.sh"

tools=(.devcontainer/codeo-container.sh .sbx/codeo-sandbox.sh .devcontainer/codeo-host.sh .devcontainer/codeo-track.sh .devcontainer/codeo-pool.sh install.sh scripts/meta.sh)

seven=$'NAME\nSYNOPSIS\nDESCRIPTION\nOPTIONS\nEXIT STATUS\nENVIRONMENT\nEXAMPLES'
case_name=""

fail() { h_fail "$case_name" "$1"; }

# Per-tool data. Each lists invocations one per line; "-" is no arguments at all.
tool_bad() { # invocations that are usage errors
    case "$1" in
        .devcontainer/codeo-container.sh) printf '%s\n' - frob '-h x' ;;
        .sbx/codeo-sandbox.sh) printf '%s\n' - frob '-h x' open 'open 5 x' ;;
        .devcontainer/codeo-host.sh) printf '%s\n' - frob '-h x' capture ;;
        .devcontainer/codeo-track.sh) printf '%s\n' - frob '-h x' add 'add 5 branch' ;;
        .devcontainer/codeo-pool.sh) printf '%s\n' - frob '-h x' add 'add b' 'hosts x' ;;
        install.sh) printf '%s\n' --frob stray ;;
        scripts/meta.sh) printf '%s\n' --frob 'a b' ;;
    esac
}
tool_help_ok() { # invocations, besides --help and -h, that print the help and exit 0
    case "$1" in
        .devcontainer/codeo-container.sh) printf '%s\n' 'issue x --help' 'home --bogus -h' 'shell --help' ;;
        .sbx/codeo-sandbox.sh) printf '%s\n' 'issue x --help' 'open 5 -h' 'shell --help' 'end 5 --force --help' ;;
        .devcontainer/codeo-host.sh) printf '%s\n' 'capture --name x --help' 'capture --bogus -h' ;;
        .devcontainer/codeo-track.sh) printf '%s\n' 'add 5 --help' 'mark -h' 'confirm 5 --yes --help' ;;
        .devcontainer/codeo-pool.sh) printf '%s\n' 'add b --help' 'hosts -h' 'remove --help' ;;
        install.sh) printf '%s\n' 'x --help' '--version v1.0.0 -h' '--frob -h' '-h x' ;;
        scripts/meta.sh) printf '%s\n' 'x --help' '--frob -h' 'a b -h' '--verbose -h' '--full --help' ;;
    esac
}
tool_help_bad() { # invocations with --help that are still usage errors
    case "$1" in
        .devcontainer/codeo-container.sh) printf '%s\n' 'frob --help' 'issue x -- --help' ;;
        .sbx/codeo-sandbox.sh) printf '%s\n' 'frob --help' 'open 5 -- --help' ;;
        .devcontainer/codeo-host.sh) printf '%s\n' 'frob --help' 'capture -- --help' ;;
        .devcontainer/codeo-track.sh) printf '%s\n' 'frob --help' 'add 5 -- --help' ;;
        .devcontainer/codeo-pool.sh) printf '%s\n' 'frob --help' 'add b -- --help' ;;
        install.sh) printf '%s\n' '-- --help' '--scope user -- -h' ;;
        scripts/meta.sh) printf '%s\n' '-- --help' ;;
    esac
}
tool_dashdash_ok() { # invocations with a lone -- that are not a usage error
    case "$1" in
        .devcontainer/codeo-container.sh) printf '%s\n' 'issue -- 5 b' ;;
        .sbx/codeo-sandbox.sh) printf '%s\n' 'open -- 5' ;;
        .devcontainer/codeo-host.sh) printf '%s\n' 'capture --name n --image i --source sandbox --' ;;
        .devcontainer/codeo-track.sh) printf '%s\n' 'add -- 5 branch b' ;;
        .devcontainer/codeo-pool.sh) printf '%s\n' 'hosts --' ;;
        install.sh) printf '%s\n' '--' ;;
        scripts/meta.sh) printf '%s\n' '--' ;;
    esac
}
tool_dashdash_bad() { # invocations with an option-like argument after -- (usage errors)
    case "$1" in
        .devcontainer/codeo-container.sh) printf '%s\n' 'issue 5 b -- --yes' ;;
        .sbx/codeo-sandbox.sh) printf '%s\n' 'issue 5 b -- --yes' 'end 5 -- --force' ;;
        .devcontainer/codeo-host.sh) printf '%s\n' 'capture --name n --image i --source sandbox -- --late' ;;
        .devcontainer/codeo-track.sh) printf '%s\n' 'confirm 5 -- --yes' ;;
        .devcontainer/codeo-pool.sh) printf '%s\n' 'remove -- --x' ;;
        install.sh) printf '%s\n' '-- --version' '--scope user -- --x' ;;
        scripts/meta.sh) printf '%s\n' '-- --x' 'a -- -b' '-- --verbose' '-- --full' ;;
    esac
}
tool_variables() { # the CODEO_* names the tool documents
    case "$1" in
        .devcontainer/codeo-container.sh) printf '%s\n' CODEO_REPO_URL CODEO_TRACK CODEO_CONTEXT CODEO_HOST ;;
        .sbx/codeo-sandbox.sh) printf '%s\n' CODEO_SBX CODEO_REPO_URL CODEO_TRACK CODEO_HOST CODEO_SBX_IMAGE CODEO_CODE ;;
        .devcontainer/codeo-host.sh) printf '%s\n' CODEO_OS_RELEASE CODEO_MEMINFO CODEO_SERVE_HOME CODEO_HOME CODEO_SYS_NET ;;
        .devcontainer/codeo-track.sh) printf '%s\n' CODEO_REPO_URL CODEO_TRACK_HOST CODEO_TRACK_NOW CODEO_TRACK_TTY ;;
        .devcontainer/codeo-pool.sh) printf '%s\n' CODEO_SERVE_HOME CODEO_HOME CODEO_OWNER ;;
        install.sh) printf '%s\n' CLAUDE_CONFIG_DIR CODEO_HOME ;;
        scripts/meta.sh) printf '%s\n' CODEO_HOST_RECORD CODEO_SANDBOX_MARK CODEO_DOCKERENV CODEO_CONTAINERENV CODEO_NOW CODEO_CGROUP CODEO_OS_RELEASE CODEO_HOST CODEO_SERVE_HOME CODEO_HOME ;;
    esac
}

tool_read_variables() { # the environment variables the script reads, one per line
    case "$1" in
        install.sh) grep -oE '\$\{?(CLAUDE_CONFIG_DIR|CODEO_HOME)' "$repo/$1" | tr -d '${' | sort -u ;;
        *) grep -oE '\$\{?CODEO_[A-Z_]+' "$repo/$1" | tr -d '${' | sort -u ;;
    esac
}

# run_inv <tool> <invocation>: run the tool with the words of the invocation.
run_inv() {
    if [[ "$2" == - ]]; then
        h_run "$repo/$1"
    else
        # shellcheck disable=SC2086
        h_run "$repo/$1" $2
    fi
}

# section <text> <heading>: print the non-blank lines of one section of a help page.
section() {
    awk -v h="$2" '$0 == h { on = 1; next } /^[A-Z][A-Z ]*$/ { on = 0 } on && NF' <<<"$1"
}

case_help_forms() {
    h_setup
    local t f first out
    for t in "${tools[@]}"; do
        first=""
        for f in --help -h; do
            h_run "$repo/$t" "$f"
            [[ "$h_status" -eq 0 ]] || fail "$t $f: status $h_status, want 0"
            [[ -z "$h_err" ]] || fail "$t $f: stderr '$h_err', want empty"
            [[ ! -s "$h_dir/calls" ]] || fail "$t $f: made calls: $(cat "$h_dir/calls")"
            if [[ -z "$first" ]]; then first=$h_out; else [[ "$h_out" == "$first" ]] || fail "$t $f: stdout differs from --help"; fi
        done
        out=$(h_headings "$first")
        [[ "$out" == "$seven" ]] || fail "$t: headings are: $(tr '\n' '|' <<<"$out")"
        grep -qE '^  -h, --help ' <<<"$first" || fail "$t: OPTIONS does not list -h, --help"
        grep -q "^  ${t##*/} - " <<<"$first" || fail "$t: NAME line is not '${t##*/} - ...'"
    done
}

case_help_wins_over_validation() {
    h_setup
    local t a want
    for t in "${tools[@]}"; do
        h_run "$repo/$t" --help
        want=$h_out
        while read -r a; do
            [[ -n "$a" ]] || continue
            run_inv "$t" "$a"
            [[ "$h_status" -eq 0 ]] || fail "$t $a: status $h_status, want 0"
            [[ "$h_out" == "$want" ]] || fail "$t $a: stdout is not the help"
            [[ ! -s "$h_dir/calls" ]] || fail "$t $a: made calls"
        done < <(tool_help_ok "$t")
        while read -r a; do
            [[ -n "$a" ]] || continue
            run_inv "$t" "$a"
            [[ "$h_status" -eq 2 ]] || fail "$t $a: status $h_status, want 2"
            [[ -z "$h_out" ]] || fail "$t $a: stdout '$h_out'"
        done < <(tool_help_bad "$t")
    done
}

case_usage_errors() {
    h_setup
    local t a
    for t in "${tools[@]}"; do
        while read -r a; do
            [[ -n "$a" ]] || continue
            run_inv "$t" "$a"
            [[ "$h_status" -eq 2 ]] || fail "$t $a: status $h_status, want 2"
            [[ -z "$h_out" ]] || fail "$t $a: stdout '$h_out'"
            grep -qF "usage: ${t##*/}" <<<"$h_err" || fail "$t $a: no 'usage: ${t##*/}' in stderr"
            [[ "$(tail -n1 <<<"$h_err")" == *"Try '${t##*/} --help' for more information." ]] ||
                fail "$t $a: last stderr line is '$(tail -n1 <<<"$h_err")'"
            [[ ! -s "$h_dir/calls" ]] || fail "$t $a: made calls"
        done < <(tool_bad "$t")
    done
}

case_dashdash() {
    h_setup
    local t a
    for t in "${tools[@]}"; do
        while read -r a; do
            [[ -n "$a" ]] || continue
            run_inv "$t" "$a"
            [[ "$h_status" -ne 2 ]] || fail "$t $a: a usage error: $h_err"
        done < <(tool_dashdash_ok "$t")
        while read -r a; do
            [[ -n "$a" ]] || continue
            run_inv "$t" "$a"
            [[ "$h_status" -eq 2 ]] || fail "$t $a: status $h_status, want 2"
            grep -qF "usage: ${t##*/}" <<<"$h_err" || fail "$t $a: no 'usage: ${t##*/}' in stderr"
        done < <(tool_dashdash_bad "$t")
    done
}

case_every_variable_is_documented() {
    h_setup
    local t v env_section
    for t in "${tools[@]}"; do
        h_run "$repo/$t" --help
        env_section=$(section "$h_out" ENVIRONMENT)
        while read -r v; do
            grep -qw "$v" <<<"$env_section" || fail "$t: $v is documented as needed but not in ENVIRONMENT"
        done < <(tool_variables "$t")
        while read -r v; do
            grep -qw "$v" <<<"$env_section" || fail "$t: $v is read but not in ENVIRONMENT"
        done < <(tool_read_variables "$t")
    done
}

case_exit_status_names_0_and_2() {
    h_setup
    local t s
    for t in "${tools[@]}"; do
        h_run "$repo/$t" --help
        s=$(section "$h_out" "EXIT STATUS")
        grep -q '^  0' <<<"$s" || fail "$t: EXIT STATUS has no line for 0"
        grep -q '^  2' <<<"$s" || fail "$t: EXIT STATUS has no line for 2"
    done
}

case_blank_line_before_each_section() {
    h_setup
    local t h prev line
    for t in "${tools[@]}"; do
        h_run "$repo/$t" --help
        prev=x
        while IFS= read -r line; do
            case "$line" in
                SYNOPSIS | DESCRIPTION | OPTIONS | "EXIT STATUS" | ENVIRONMENT | EXAMPLES)
                    [[ -z "$prev" ]] || fail "$t: $line is not preceded by an empty line"
                    ;;
            esac
            prev=$line
        done <<<"$h_out"
    done
}

cases=(
    case_help_forms
    case_help_wins_over_validation
    case_usage_errors
    case_dashdash
    case_every_variable_is_documented
    case_exit_status_names_0_and_2
    case_blank_line_before_each_section
)
for case_name in "${cases[@]}"; do
    "$case_name"
done
h_finish
