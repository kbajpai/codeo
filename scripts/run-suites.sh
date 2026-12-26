#!/usr/bin/env bash
# Generic suite runner for codeo projects (issue #593): runs configured suites from .codeo/config.json
# (build then test) in order from the project root and stops at the first failure. Usable in local
# development, GitHub Actions CI workflows, and codeo gate.
#
#   run-suites.sh [--base <ref> --head <ref>] [--suite <name>]... [--runner <host|container|macos|all>]
#                 [--config <file>] [--allow-head-config] [--dry-run]
#   run-suites.sh -h | --help
#
# Options:
#   --base <ref> --head <ref>   select only suites matching <base>...<head> via scripts/scope.sh;
#                               reads .codeo/config.json from <base> by default unless --config or
#                               --allow-head-config is passed
#   --suite <name>              run only the named suite(s) (repeatable)
#   --runner <kind>             filter by suites[].runner (host, container, macos, or all; default: all)
#   --config <file>             read suites from <file> instead of .codeo/config.json
#   --allow-head-config         with --base/--head, read working-tree .codeo/config.json instead of <base>
#   --dry-run                   print the suites and commands that would run without executing them
#
# Prints "suite: <name> ok", "suite: <name> skip", or "suite: <name> FAIL" per suite.
# Exits 0 when every selected suite passes (or when --base/--head matched zero suites); exits 1 on failure;
# exits 2 on invalid arguments.
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

usage() {
    sed -n '2,/^set -euo/{/^set -euo/d;s/^# \{0,1\}//;p;}' "${BASH_SOURCE[0]}"
}

die_usage() {
    echo "run-suites: $*" >&2
    exit 2
}

base_ref=""
head_ref=""
runner_filter="all"
config_override=""
allow_head_config=0
dry_run=0
suite_filters=()

while (($# > 0)); do
    case $1 in
        -h | --help) usage; exit 0 ;;
        --base)
            (($# >= 2)) || die_usage "--base needs a ref"
            base_ref=$2
            shift 2
            ;;
        --head)
            (($# >= 2)) || die_usage "--head needs a ref"
            head_ref=$2
            shift 2
            ;;
        --suite)
            (($# >= 2)) || die_usage "--suite needs a name"
            suite_filters+=("$2")
            shift 2
            ;;
        --runner)
            (($# >= 2)) || die_usage "--runner needs host, container, macos, or all"
            runner_filter=$2
            shift 2
            ;;
        --config)
            (($# >= 2)) || die_usage "--config needs a file path"
            config_override=$2
            shift 2
            ;;
        --allow-head-config)
            allow_head_config=1
            shift
            ;;
        --dry-run)
            dry_run=1
            shift
            ;;
        *)
            die_usage "unknown argument: $1"
            ;;
    esac
done

case $runner_filter in
    host | container | macos | all) ;;
    *) die_usage "--runner must be host, container, macos, or all (got \"$runner_filter\")" ;;
esac

if [[ ( -n $base_ref && -z $head_ref ) || ( -z $base_ref && -n $head_ref ) ]]; then
    die_usage "--base and --head must be passed together"
fi

root=""
if root=$(git rev-parse --show-toplevel 2>/dev/null); then
    :
elif [[ -f $PWD/.codeo/config.json ]]; then
    root=$PWD
else
    echo "run-suites: not inside a git repository and no $PWD/.codeo/config.json" >&2
    exit 1
fi

tmp_cfg=""
trap 'rm -f "${tmp_cfg:-}"' EXIT

if [[ -n $config_override ]]; then
    config=$config_override
    if [[ $config != /* ]]; then
        config=$PWD/$config
    fi
elif [[ -n $base_ref && $allow_head_config -eq 0 ]]; then
    git -C "$root" rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
        echo "run-suites: --base requires a git repository" >&2
        exit 1
    }
    tmp_cfg=$(mktemp)
    if ! git -C "$root" show "$base_ref:.codeo/config.json" >"$tmp_cfg" 2>/dev/null; then
        echo "run-suites: cannot read .codeo/config.json from $base_ref (pass --allow-head-config or --config to override)" >&2
        exit 1
    fi
    config=$tmp_cfg
else
    config=$root/.codeo/config.json
fi
[[ -r $config ]] || { echo "run-suites: cannot read $config" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || { echo "run-suites: jq is required" >&2; exit 1; }

cd "$root"

# Validate config and read suite records (unit separator preserves empty build/test fields).
list=$(jq -er '(.suites // error("no .suites")) | if type == "array" then . else error("not array") end
    | .[] | [.name, (.runner // "host"), (.build // ""), (.test // "")] | join("\u001f")' "$config" 2>/dev/null) || {
    echo "run-suites: cannot read .suites from $config" >&2
    exit 1
}
[[ -n $list ]] || { echo "run-suites: no suites in $config" >&2; exit 1; }

# Verify every requested --suite exists in .suites[] before applying --base/--head scoping.
if [[ ${#suite_filters[@]} -gt 0 ]]; then
    declare -A known_suites=()
    while IFS=$'\x1f' read -r kname _ _ _; do
        [[ -n $kname ]] && known_suites[$kname]=1
    done <<<"$list"
    for f in "${suite_filters[@]}"; do
        if [[ -z ${known_suites[$f]:-} ]]; then
            echo "run-suites: unknown suite: $f" >&2
            exit 1
        fi
    done
fi

# Optional path scoping via scripts/scope.sh.
declare -A scope_want=()
scoped=0
if [[ -n $base_ref ]]; then
    scoped=1
    scope_out=$(bash "$script_dir/scope.sh" --config "$config" "$base_ref" "$head_ref") || {
        echo "run-suites: scope.sh failed for $base_ref...$head_ref" >&2
        exit 1
    }
    while IFS= read -r line; do
        case $line in
            suite.*=true)
                k=${line#suite.}
                scope_want[${k%=true}]="true"
                ;;
            suite.*=false)
                k=${line#suite.}
                scope_want[${k%=false}]="false"
                ;;
        esac
    done <<<"$scope_out"
fi

suite_wanted_by_name() {
    local name=$1 f
    [[ ${#suite_filters[@]} -gt 0 ]] || return 0
    for f in "${suite_filters[@]}"; do
        [[ $f == "$name" ]] && return 0
    done
    return 1
}

ran=0
matched=0
# Read suites on fd 3 and pass </dev/null to each command so a suite cannot swallow the list.
while IFS=$'\x1f' read -r -u 3 name runner build test; do
    [[ -n $name ]] || continue
    case $runner in
        host | container | macos) ;;
        *)
            echo "run-suites: suite '$name' has invalid runner '$runner' (expected host, container, or macos)" >&2
            exit 1
            ;;
    esac
    if ! suite_wanted_by_name "$name"; then
        continue
    fi
    if [[ $runner_filter != all && $runner != "$runner_filter" ]]; then
        continue
    fi
    if ((scoped)) && [[ ${scope_want[$name]:-} == false ]]; then
        echo "suite: $name skip"
        continue
    fi
    matched=$((matched + 1))
    if ((dry_run)); then
        printf 'suite: %s dry-run (runner=%s) build=[%s] test=[%s]\n' "$name" "$runner" "$build" "$test"
        ran=$((ran + 1))
        continue
    fi
    for cmd in "$build" "$test"; do
        [[ -n $cmd ]] || continue
        if ! bash -c "$cmd" </dev/null 3<&-; then
            echo "suite: $name FAIL"
            exit 1
        fi
    done
    echo "suite: $name ok"
    ran=$((ran + 1))
done 3<<<"$list"

if ((matched == 0)); then
    if ((scoped)); then
        echo "run-suites: no suites matched"
        exit 0
    fi
    echo "run-suites: no matching suites selected" >&2
    exit 1
fi
[[ $ran -gt 0 ]] || { echo "run-suites: no suite ran" >&2; exit 1; }
