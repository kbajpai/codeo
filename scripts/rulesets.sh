#!/usr/bin/env bash
# Portable GitHub rulesets validator and applier for any repository adopting codeo (issue #615).
# Reads .repo, .baseBranch, .gate.mode, and .ci.requiredChecks from the project's .codeo/config.json
# and compares or applies the JSON definitions under .github/rulesets/.
#
#   rulesets.sh check | --check [--repo <owner/name>] [--offline]
#       Read-only. Validates .github/rulesets/*.json and CODEOWNERS (covering /.github/,
#       /.codeo/config.json, and /.codeo/overlays/, /.devcontainer/, /.claude/settings.json when
#       present in the project). Without --offline, compares each ruleset (transformed for the
#       committed gate.mode and ci.requiredChecks) against live GitHub rulesets via gh api.
#       Prints one "rulesets: <name>: <what differs>" line per issue; exits 1 if any, else 0.
#   rulesets.sh apply | --apply [--repo <owner/name>] [--dry-run]
#       Creates each missing ruleset (POST) and updates each existing one by id (PUT), ordering
#       codeo-gate first under local mode and last under github mode so a partial run keeps the
#       required check in place. With --dry-run, prints the planned POST/PUT actions without
#       writing to GitHub. Stops at the first failed write.
#   rulesets.sh -h | --help
#       Prints this help text and exits 0.
#
# The rulesets follow the committed .gate.mode of .codeo/config.json ("github" or "local"; absent
# is "github"; a person's own gate settings are never read):
#   codeo-gate.json      enforcement: local active, github disabled; pins codeo/gate integration_id
#                        to gate.appId when set in .codeo/config.json
#   main-checks.json     enforcement: local disabled, github active; required_status_checks reflects
#                        ci.requiredChecks when set in .codeo/config.json
#   default-branch.json  keeps required_approving_review_count and require_code_owner_review as
#                        declared in the file in both local and github modes
#
# Exit codes: 0 ok, 1 difference or failure, 2 usage error.
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
plugin_root=$(cd "$script_dir/.." && pwd)

usage_text() { sed -n '2,/^set -euo/{/^set -euo/d;s/^# \{0,1\}//;p;}' "${BASH_SOURCE[0]}"; }
usage_error() { echo "rulesets: $*" >&2; usage_text >&2; exit 2; }

cmd=""
repo=""
offline=0
dry_run=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help) usage_text; exit 0 ;;
        check|--check) [[ -z "$cmd" ]] || usage_error "one command only"; cmd=check; shift ;;
        apply|--apply) [[ -z "$cmd" ]] || usage_error "one command only"; cmd=apply; shift ;;
        --repo) [[ $# -ge 2 && -n "$2" ]] || usage_error "--repo needs <owner/name>"; repo=$2; shift 2 ;;
        --offline) offline=1; shift ;;
        --dry-run) dry_run=1; shift ;;
        *) usage_error "unknown argument: $1" ;;
    esac
done
[[ -n "$cmd" ]] || usage_error "a command is required (check/--check or apply/--apply)"
if [[ $offline -eq 1 && $cmd != check ]]; then
    usage_error "--offline is only valid with check/--check"
fi
if [[ $dry_run -eq 1 && $cmd != apply ]]; then
    usage_error "--dry-run is only valid with apply/--apply"
fi

if root=$(git rev-parse --show-toplevel 2>/dev/null); then
    :
elif [[ -f "$PWD/.codeo/config.json" ]]; then
    root=$PWD
else
    echo "rulesets: not inside a git repository and no .codeo/config.json in $PWD" >&2
    exit 1
fi

cfg="$root/.codeo/config.json"

if [[ -z "$repo" ]]; then
    repo=$(jq -r 'if (.repo.owner | type) == "string" and (.repo.name | type) == "string" and .repo.owner != "" and .repo.name != "" then .repo.owner + "/" + .repo.name else empty end' "$cfg" 2>/dev/null) || repo=""
    [[ -n "$repo" && "$repo" != *TODO-set-me* ]] || { echo "rulesets: no repository: pass --repo or set .repo in .codeo/config.json" >&2; exit 1; }
fi

base=main
if [[ -e "$cfg" ]]; then
    base=$(jq -r 'if (.baseBranch | type) == "string" and .baseBranch != "" and .baseBranch != "TODO-set-me" then .baseBranch else "main" end' "$cfg" 2>/dev/null) \
        || { echo "rulesets: cannot read .codeo/config.json" >&2; exit 1; }
fi

mode=github
if [[ -e "$cfg" ]]; then
    mode=$(jq -r 'if .gate.mode == null then "github" else .gate.mode end' "$cfg") \
        || { echo "rulesets: cannot read gate.mode of .codeo/config.json" >&2; exit 1; }
fi
[[ "$mode" == github || "$mode" == local ]] || { echo 'rulesets: gate.mode must be "github" or "local"' >&2; exit 1; }

req_checks_json='[]'
if [[ -e "$cfg" ]]; then
    req_checks_json=$(jq -c 'if (.ci.requiredChecks | type) == "array" and (.ci.requiredChecks | length) > 0
        then (if all(.ci.requiredChecks[]; type == "string" and length > 0) then .ci.requiredChecks else error("bad") end)
        else [] end' "$cfg" 2>/dev/null) \
        || { echo "rulesets: ci.requiredChecks must be an array of non-empty strings" >&2; exit 1; }
fi

app_id_json='null'
if [[ -e "$cfg" ]]; then
    app_id_json=$(jq -c 'if (.gate | type) == "object" and (.gate | has("appId")) and .gate.appId != null then
        if (.gate.appId | type) == "number" and (.gate.appId | floor) == .gate.appId and .gate.appId >= 1 then .gate.appId
        else error("bad") end
      else null end' "$cfg" 2>/dev/null) \
        || { echo "rulesets: gate.appId must be a positive integer" >&2; exit 1; }
fi

shopt -s nullglob
files=("$root"/.github/rulesets/*.json)
[[ ${#files[@]} -gt 0 ]] || { echo "rulesets: no ruleset files under .github/rulesets" >&2; exit 1; }

copies=$(mktemp -d)
trap 'rm -rf "$copies"' EXIT
for i in "${!files[@]}"; do
    f=${files[$i]}
    bname=${f##*/}
    if grep -q '{{[A-Z0-9_]*}}' "$f" 2>/dev/null; then
        echo "rulesets: $bname: contains unrendered template placeholder" >&2
        exit 1
    fi
    copy="$copies/$bname"
    jq --arg mode "$mode" --arg file "$bname" --argjson req "$req_checks_json" --argjson app_id "$app_id_json" '
        if type != "object" or (has("name") | not) or (has("target") | not) or (has("enforcement") | not) or (has("rules") | not) then
            error("invalid ruleset shape")
        else . end
        | if $file == "codeo-gate.json" then
            .enforcement = (if $mode == "local" then "active" else "disabled" end)
            | if $app_id != null then
                (.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks) |=
                  map(if .context == "codeo/gate" then . + {integration_id: $app_id} else . end)
              else . end
          elif $file == "main-checks.json" then
            .enforcement = (if $mode == "local" then "disabled" else "active" end)
            | if ($req | length) > 0 then
                (.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks) |= (
                  . as $orig |
                  ($req | map(. as $c |
                    (([$orig[] | select(.context == $c)] | first) // {context: $c, integration_id: 15368})
                  ))
                )
              else . end
          else . end' "$f" > "$copy" 2>/dev/null && [[ -s "$copy" ]] || { echo "rulesets: cannot read $bname" >&2; exit 1; }
    files[i]=$copy
done

# Gitignore-style CODEOWNERS matching (shared semantics with scripts/doctor.sh).
codeowners_pattern_regex() {
    local p=$1 re='' dir=0 anchored=0 i=0 c n
    if [[ $p == */ ]]; then dir=1; p=${p%/}; fi
    [[ $p == */* ]] && anchored=1
    p=${p#/}
    n=${#p}
    while ((i < n)); do
        c=${p:i:1}
        case $c in
            '*')
                if [[ ${p:i:2} == '**' ]]; then
                    if [[ ${p:i+2:1} == / ]]; then re+='(.*/)?'; i=$((i + 3)); else re+='.*'; i=$((i + 2)); fi
                    continue
                fi
                re+='[^/]*' ;;
            '?') re+='[^/]' ;;
            '.' | '[' | ']' | '(' | ')' | '{' | '}' | '+' | '^' | '$' | '|' | '\') re+="\\$c" ;;
            *) re+=$c ;;
        esac
        i=$((i + 1))
    done
    if ((anchored)); then re="^$re"; else re="^(.*/)?$re"; fi
    if ((dir)); then re+='/.*$'; elif [[ $p == */'*' ]]; then re+='$'; else re+='(/.*)?$'; fi
    printf '%s' "$re"
}

codeowners_covers() {
    local want=$1 text=$2 line pat rest file re o have verdict=0
    local -a owners files_probe
    case $want in
        /.github/) files_probe=(.github/CODEOWNERS .github/codeo-probe .github/workflows/codeo-probe.yml) ;;
        /.codeo/config.json) files_probe=(.codeo/config.json) ;;
        /.codeo/overlays/) files_probe=(.codeo/overlays/codeo-probe.md .codeo/overlays/sub/codeo-probe.md) ;;
        /.devcontainer/) files_probe=(.devcontainer/devcontainer.json .devcontainer/Dockerfile .devcontainer/scripts/codeo-probe.sh) ;;
        /.claude/settings.json) files_probe=(.claude/settings.json) ;;
        *) return 1 ;;
    esac
    set -f
    for file in "${files_probe[@]}"; do
        have=0
        while IFS= read -r line || [[ -n $line ]]; do
            line=${line%$'\r'}
            read -r pat rest <<<"$line"
            [[ -z $pat || $pat == \#* ]] && continue
            re=$(codeowners_pattern_regex "$pat")
            [[ $file =~ $re ]] || continue
            read -ra owners <<<"${rest%%#*}"
            have=0
            for o in ${owners[@]+"${owners[@]}"}; do [[ $o == *@* ]] && { have=1; break; }; done
        done <<<"$text"
        ((have)) || verdict=1
    done
    set +f
    return $verdict
}

check_codeowners() {
    local bad=0 co_file="" co_rel="" text="" p
    for co_rel in .github/CODEOWNERS CODEOWNERS docs/CODEOWNERS; do
        if [[ -f "$root/$co_rel" ]]; then
            co_file="$root/$co_rel"
            break
        fi
    done
    if [[ -z "$co_file" ]]; then
        echo "rulesets: CODEOWNERS: missing (.github/CODEOWNERS, CODEOWNERS, or docs/CODEOWNERS)"
        return 1
    fi
    text=$(cat "$co_file")
    local req=(/.github/ /.codeo/config.json)
    [[ ! -d "$root/.codeo/overlays" ]] || req+=(/.codeo/overlays/)
    [[ ! -d "$root/.devcontainer" ]] || req+=(/.devcontainer/)
    [[ ! -f "$root/.claude/settings.json" ]] || req+=(/.claude/settings.json)
    for p in "${req[@]}"; do
        if ! codeowners_covers "$p" "$text"; then
            echo "rulesets: $co_rel: lacks coverage for $p"
            bad=1
        fi
    done
    return "$bad"
}

if [[ $offline -eq 1 ]]; then
    check_codeowners || exit 1
    exit 0
fi

# --paginate prints one array per page; slurping and adding them makes one listing of every page.
listing=$(gh api --paginate "repos/$repo/rulesets") || { echo "rulesets: cannot list rulesets of $repo" >&2; exit 1; }
listing=$(jq -s 'add // []' <<<"$listing") || { echo "rulesets: cannot read the listing of rulesets of $repo" >&2; exit 1; }
id_for() { jq -r --arg n "$1" '[.[] | select(.name == $n) | .id] | first // empty' <<<"$listing"; }

cmp_defs='
include "refmatch";
def covers($l; $f):
  if ($f | type) == "object" then
    ($l | type) == "object" and all($f | keys[]; . as $k | ($l | has($k)) and covers($l[$k]; $f[$k]))
  elif ($f | type) == "array" then
    ($l | type) == "array" and all($f[]; . as $e | any($l[]; covers(.; $e)))
  else $l == $f end;
def norm_checks:
  map({context: .context, integration_id: (.integration_id // null)}) | sort_by(.context, .integration_id);
def rule_ok($lr; $fr):
  $lr.type == $fr.type
  and covers($lr.parameters // {}; $fr.parameters // {})
  and (if $fr.type == "required_status_checks" then
         (($lr.parameters.required_status_checks // []) | norm_checks) == (($fr.parameters.required_status_checks // []) | norm_checks)
       else true end);
def rules_ok($l; $f):
  all($f[]; . as $r | any($l[]; rule_ok(.; $r)));
def probes($target; $base):
  if . == "~ALL" then
    if $target == "branch" then ["refs/heads/x", "refs/heads/x/y"]
    elif $target == "tag" then ["refs/tags/x"]
    else ["refs/heads/x", "refs/tags/x"] end
  elif . == "~DEFAULT_BRANCH" then ["refs/heads/" + $base]
  else [gsub("\\*\\*"; "x/y") | gsub("[*?]"; "x")] end;
def conditions_ok($l; $f; $target; $base):
  all(($f.ref_name.include // [])[] | probes($target; $base)[]; . as $p | rs_applies({conditions: $l}; $p; $base))
  and all(($f.ref_name.exclude // [])[] | probes($target; $base)[]; . as $p | (rs_applies({conditions: $l}; $p; $base) | not));
'

do_check() {
    local bad=0 f name id live key
    for f in "${files[@]}"; do
        name=$(jq -r .name "$f")
        id=$(id_for "$name")
        if [[ -z "$id" ]]; then echo "rulesets: $name: not found live"; bad=1; continue; fi
        live=$(gh api "repos/$repo/rulesets/$id") || { echo "rulesets: $name: cannot read live ruleset $id"; bad=1; continue; }
        for key in target enforcement; do
            jq -n -e --slurpfile l <(echo "$live") --slurpfile f "$f" --arg k "$key" '$f[0][$k] == $l[0][$k]' >/dev/null \
                || { echo "rulesets: $name: $key differs"; bad=1; }
        done
        jq -n -e -L "$plugin_root/lib" --arg base "$base" --slurpfile l <(echo "$live") --slurpfile f "$f" "$cmp_defs"'
            conditions_ok($l[0].conditions // {}; $f[0].conditions // {}; $f[0].target // ""; $base)' >/dev/null \
            || { echo "rulesets: $name: conditions differ"; bad=1; }
        jq -n -e -L "$plugin_root/lib" --slurpfile l <(echo "$live") --slurpfile f "$f" "$cmp_defs"'
            rules_ok($l[0].rules // []; $f[0].rules // [])' >/dev/null \
            || { echo "rulesets: $name: rules differ"; bad=1; }
        jq -n -e --slurpfile l <(echo "$live") --slurpfile f "$f" \
            '($l[0].bypass_actors // [] | sort) == ($f[0].bypass_actors // [] | sort)' >/dev/null \
            || { echo "rulesets: $name: bypass_actors differ"; bad=1; }
    done
    check_codeowners || bad=1
    return "$bad"
}

apply_stopped() {
    echo "rulesets: $1: apply failed ($2)" >&2
    echo "rulesets: the remaining rulesets were not applied" >&2
}

do_apply() {
    local f name id gate="$copies/codeo-gate.json" ordered=()
    for f in "${files[@]}"; do [[ "$f" == "$gate" ]] || ordered+=("$f"); done
    if [[ -e "$gate" ]]; then
        if [[ "$mode" == local ]]; then ordered=("$gate" "${ordered[@]}"); else ordered+=("$gate"); fi
    fi
    for f in "${ordered[@]}"; do
        name=$(jq -r .name "$f")
        id=$(id_for "$name")
        if [[ -z "$id" ]]; then
            if [[ $dry_run -eq 1 ]]; then
                echo "rulesets: dry-run POST repos/$repo/rulesets ($name)"
            else
                gh api -X POST "repos/$repo/rulesets" --input "$f" >/dev/null || { apply_stopped "$name" create; return 1; }
            fi
        else
            if [[ $dry_run -eq 1 ]]; then
                echo "rulesets: dry-run PUT repos/$repo/rulesets/$id ($name)"
            else
                gh api -X PUT "repos/$repo/rulesets/$id" --input "$f" >/dev/null || { apply_stopped "$name" "update $id"; return 1; }
            fi
        fi
    done
}

case "$cmd" in
    check) do_check || exit 1 ;;
    apply) do_apply || exit 1 ;;
esac
