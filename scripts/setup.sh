#!/usr/bin/env bash
# Creates the project's codeo state: .codeo/ (with a .gitignore for the per-checkout files), a
# starter config.json, and docs/plans/. Run from inside the project.
#
#   setup.sh [--stack <name>]… [--codename <name>] [--containers] [--github]
#
# repo and owner come from `git remote get-url origin` (https or ssh form) and baseBranch from
# `git symbolic-ref refs/remotes/origin/HEAD`. When one does not resolve, the value is the marker
# TODO-set-me and one line on stderr says so, so a guessed value never passes for a real one.
# Newly created configs default to gate.mode "github" and qc.requireDossier true.
# --stack names are recorded under the top-level `stacks` array and do nothing else.
# --codename <name> writes `codename` into the starter config (it names the project's containers, sandboxes,
# images and volumes; /codeo:doctor holds it to lower-case letters, digits and hyphens).
# --containers then writes the dev container and sbx sandbox files (scripts/containers.sh), named from the
# config. On its own, with a config already present, it adds a missing codename (the repository name made to fit,
# or the --codename given; it refuses another one when the config already names one) and the plugin pin, and writes
# those files. It ends by saying the home checkout is the clone whose folder is named <codename>-home, and whether
# this folder is.
# --github installs portable GitHub workflows (ci.yml, qc-verdict.yml), CODEOWNERS, Actions policy
# (.github/actions-policies/qc-verdict.json), structured Issue Forms (.github/ISSUE_TEMPLATE/{bug,feature}.yml),
# and starter rulesets (.github/rulesets/*.json) without overwriting existing files, and fills a missing plugin pin.
# Works on a fresh repo or over an existing config.
# The repository must already exist on GitHub with an origin remote: setup never creates one.
# Refuses (exit 1) when .codeo/config.json already exists, unless --containers and/or --github are the only options besides --codename.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/codename.sh"

stacks=()
codename=""
containers=0
github=0
usage="usage: setup.sh [--stack <name>]... [--codename <name>] [--containers] [--github]"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --stack)
            [[ -n "${2:-}" ]] || codeo_die "$usage"
            stacks+=("$2")
            shift 2
            ;;
        --codename)
            [[ -n "${2:-}" ]] || codeo_die "$usage"
            codename=$2
            shift 2
            ;;
        --containers)
            containers=1
            shift
            ;;
        --github)
            github=1
            shift
            ;;
        *) codeo_die "$usage" ;;
    esac
done

# run_containers: containers.sh, then one note when it kept a seed file (a Dockerfile, devcontainer.json, sandbox image
# or overlay a project already had), because the managed scripts rely on what the seeds provide.
run_containers() {
    local out
    out=$(bash "$CODEO_PLUGIN_ROOT/scripts/containers.sh") || { [[ -z $out ]] || printf '%s\n' "$out"; return 1; }
    printf '%s\n' "$out"
    (($(codeo_kept_seeds "$out") == 0)) || echo "codeo: note: $(codeo_kept_seeds_note)"
}

# run_github: installs portable GitHub workflows, CODEOWNERS, Actions policy, and starter rulesets
# from $CODEO_PLUGIN_ROOT/templates/ without overwriting existing files.
write_github_seed() {
    local dest_rel=$1 src_rel=$2 render=${3:-0} dest src tmp
    dest="$CODEO_PROJECT_ROOT/$dest_rel"
    src="$CODEO_PLUGIN_ROOT/$src_rel"
    [[ -r "$src" ]] || codeo_die "missing template $src_rel"
    if [[ -e "$dest" ]]; then
        echo "codeo: github: skip $dest_rel (already exists)"
        return 0
    fi
    mkdir -p "$(dirname "$dest")"
    tmp=$(mktemp) || codeo_die "cannot create temporary file for $dest_rel"
    if [[ $render -eq 1 ]]; then
        GH_BASE="$gh_base" GH_OWNER="$gh_owner" awk '
            {
                gsub(/\{\{BASE_BRANCH\}\}/, ENVIRON["GH_BASE"])
                gsub(/\{\{OWNER\}\}/, ENVIRON["GH_OWNER"])
                print
            }' "$src" > "$tmp" || { rm -f "$tmp"; codeo_die "cannot render $dest_rel"; }
    else
        cp "$src" "$tmp" || { rm -f "$tmp"; codeo_die "cannot copy $dest_rel"; }
    fi
    if [[ $dest_rel == .github/rulesets/main-checks.json && $gh_checks_json != '[]' ]]; then
        jq --argjson req "$gh_checks_json" '
            (.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks) |= (
                . as $orig |
                ($req | map(. as $c |
                    (([$orig[] | select(.context == $c)] | first) // {context: $c, integration_id: 15368})
                ))
            )' "$tmp" > "$tmp.jq" && mv "$tmp.jq" "$tmp" || { rm -f "$tmp" "$tmp.jq"; codeo_die "cannot render $dest_rel"; }
    fi
    mv "$tmp" "$dest" || { rm -f "$tmp"; codeo_die "cannot write $dest_rel"; }
    echo "codeo: github: wrote $dest_rel"
}

run_github() {
    local cfg="$CODEO_STATE_DIR/config.json"
    gh_owner=$(jq -r '(.repo | objects | .owner) // empty' "$cfg" 2>/dev/null || true)
    gh_name=$(jq -r '(.repo | objects | .name) // empty' "$cfg" 2>/dev/null || true)
    gh_base=$(jq -r '.baseBranch // empty' "$cfg" 2>/dev/null || true)
    [[ -n $gh_owner && -n $gh_name && $gh_owner != TODO-set-me && $gh_name != TODO-set-me ]] ||
        codeo_die "repo.owner/repo.name is TODO-set-me in .codeo/config.json: set them, then run setup.sh --github"
    [[ -n $gh_base && $gh_base != TODO-set-me ]] ||
        codeo_die "baseBranch is TODO-set-me in .codeo/config.json: set it, then run setup.sh --github"
    gh_checks_json=$(jq -c 'if (.ci.requiredChecks | type) == "array" and (.ci.requiredChecks | length) > 0
        then (if all(.ci.requiredChecks[]; type == "string" and length > 0) then .ci.requiredChecks else error("bad") end)
        else [] end' "$cfg" 2>/dev/null) ||
        codeo_die "ci.requiredChecks in .codeo/config.json must be an array of non-empty strings"
    write_github_seed .github/workflows/ci.yml templates/workflows/ci.yml 1
    write_github_seed .github/workflows/qc-verdict.yml templates/workflows/qc-verdict.yml 0
    write_github_seed .github/CODEOWNERS templates/CODEOWNERS 1
    write_github_seed .github/actions-policies/qc-verdict.json templates/actions-policies/qc-verdict.json 0
    write_github_seed .github/rulesets/default-branch.json templates/rulesets/default-branch.json 0
    write_github_seed .github/rulesets/main-checks.json templates/rulesets/main-checks.json 0
    write_github_seed .github/rulesets/issue-branches.json templates/rulesets/issue-branches.json 1
    write_github_seed .github/rulesets/codeo-gate.json templates/rulesets/codeo-gate.json 0
    write_github_seed .github/ISSUE_TEMPLATE/bug.yml templates/issue-templates/bug.yml 0
    write_github_seed .github/ISSUE_TEMPLATE/feature.yml templates/issue-templates/feature.yml 0
    echo "codeo: github: check rulesets with: bash \"$CODEO_PLUGIN_ROOT/scripts/rulesets.sh\" --check; apply with: bash \"$CODEO_PLUGIN_ROOT/scripts/rulesets.sh\" apply; enable the qc-verdict Actions policy with: gh api --method POST repos/$gh_owner/$gh_name/actions/policies --input .github/actions-policies/qc-verdict.json"
}
# --containers fills the codename and the plugin pin into the config where a key is absent or empty, so the config and
# the rendered files agree and the container can install codeo. Only the missing key is written: a fork's plugin.repo
# stays. The ref fails soft: no release, no pin, files still written.
write_pin() {
    local cfg="$CODEO_STATE_DIR/config.json" missing pin="" repo=${CODEO_PLUGIN_REPO:-kbajpai/codeo} r="" sha="" have_repo
    msg=$(codeo_config_shape_error "$cfg") || codeo_die "config.json $msg"
    msg=$(codeo_pin_repo_error "$cfg") || codeo_die "$msg"
    missing=$(codeo_pin_missing "$cfg")
    [[ -n $missing ]] || return 0
    if [[ $missing == *ref* ]]; then
        if ! pin=$(codeo_latest_release "$(codeo_pin_url "$cfg")"); then
            echo "codeo: no codeo release found to pin; set plugin.repo and plugin.ref in .codeo/config.json"
            return 0
        fi
    fi
    [[ $missing == *repo* ]] && r=$repo
    # plugin.sha is recorded beside the plugin.ref setup writes (and only then), from the repo the pin names.
    if [[ -n $pin ]]; then
        have_repo=$(jq -r '(.plugin | objects | .repo) // ""' "$cfg" 2>/dev/null || true)
        sha=$(codeo_pin_sha "${have_repo:-$repo}" "$pin") ||
            echo "codeo: could not resolve plugin.sha for $pin, so plugin.ref is written alone; add plugin.sha to .codeo/config.json to pin the commit"
    fi
    codeo_pin_fill "$cfg" "$r" "$pin" "$sha" || codeo_die "cannot write the plugin pin into .codeo/config.json"
    if [[ -n $pin ]]; then
        echo "codeo: pinned the plugin to $pin in .codeo/config.json"
    else
        echo "codeo: wrote plugin.repo $r to .codeo/config.json"
    fi
}
[[ -z $codename || ($codename =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ && ${#codename} -ge 2 && ${#codename} -le 30) ]] ||
    codeo_die "codename '$codename' must be lower-case letters, digits and single hyphens, starting with a letter, 2-30 characters"
if [[ -e "$CODEO_STATE_DIR/config.json" && ( $containers == 1 || $github == 1 ) && ${#stacks[@]} == 0 ]]; then
    msg=$(codeo_config_shape_error "$CODEO_STATE_DIR/config.json") || codeo_die "config.json $msg"
    msg=$(codeo_pin_repo_error "$CODEO_STATE_DIR/config.json") || codeo_die "$msg"
    msg=$(codeo_base_error "$CODEO_STATE_DIR/config.json") || codeo_die "$msg"
    if ((containers)); then
        msg=$(codeo_containers_error "$CODEO_STATE_DIR/config.json") || codeo_die "$msg"
        existing_cn=$(jq -r '.codename // empty' "$CODEO_STATE_DIR/config.json" 2>/dev/null || true)
        if [[ -n $codename && -n $existing_cn && $codename != "$existing_cn" ]]; then
            codeo_die "$CODEO_STATE_DIR/config.json already names '$existing_cn'; setup does not overwrite it"
        fi
        if [[ -z $existing_cn ]]; then
            existing_name=$(codeo_cfg .repo.name || true)
            existing_owner=$(codeo_cfg .repo.owner || true)
            if [[ $existing_name == TODO-set-me || $existing_owner == TODO-set-me ]]; then
                codeo_die "repo.owner/repo.name is TODO-set-me in .codeo/config.json: set them, then run setup.sh --containers"
            fi
            cn=$codename
            if [[ -z $cn ]]; then
                cn=$(codeo_derive_codename "$existing_name") || codeo_die "cannot derive a codename from '$existing_name'; pass --codename <name>"
            fi
            if ! jq --arg c "$cn" '.codename = $c' "$CODEO_STATE_DIR/config.json" >"$CODEO_STATE_DIR/config.json.new" ||
                ! mv "$CODEO_STATE_DIR/config.json.new" "$CODEO_STATE_DIR/config.json"; then
                rm -f "$CODEO_STATE_DIR/config.json.new"
                codeo_die "cannot write the codename into .codeo/config.json"
            fi
            if [[ -n $codename ]]; then
                echo "codeo: wrote codename $cn to .codeo/config.json"
            else
                echo "codeo: wrote codename $cn to .codeo/config.json (the repository name)"
            fi
            existing_cn=$cn
        fi
    elif [[ -n $codename ]]; then
        codeo_die "$CODEO_STATE_DIR/config.json already exists; setup does not overwrite it"
    fi
    if ((github)); then
        existing_name=$(codeo_cfg .repo.name || true)
        existing_owner=$(codeo_cfg .repo.owner || true)
        if [[ -z $existing_name || -z $existing_owner || $existing_name == TODO-set-me || $existing_owner == TODO-set-me ]]; then
            codeo_die "repo.owner/repo.name is TODO-set-me in .codeo/config.json: set them, then run setup.sh --github"
        fi
    fi
    write_pin
    if ((containers)); then
        run_containers
        codeo_home_lines "$existing_cn" "$CODEO_PROJECT_ROOT" | sed 's/^/codeo: /'
    fi
    if ((github)); then
        run_github
    fi
    exit 0
fi
[[ ! -e "$CODEO_STATE_DIR/config.json" ]] || codeo_die "$CODEO_STATE_DIR/config.json already exists; setup does not overwrite it"

owner=TODO-set-me
name=TODO-set-me
if url=$(git -C "$CODEO_PROJECT_ROOT" remote get-url origin 2>/dev/null) && [[ -n "$url" ]]; then
    # https://host/owner/name(.git) and git@host:owner/name(.git) both end in owner/name.
    path=${url%.git}
    path=${path%/}
    name=${path##*[/:]}
    rest=${path%[/:]*}
    owner=${rest##*[/:]}
    if [[ -z "$owner" || -z "$name" || "$rest" == "$path" ]]; then
        owner=TODO-set-me
        name=TODO-set-me
    fi
fi
if [[ "$owner" == TODO-set-me ]]; then
    echo "codeo: could not read owner/name from the origin remote; set repo in .codeo/config.json" >&2
fi

if ((containers)); then
    [[ $owner != TODO-set-me ]] || codeo_die "--containers needs the repository's owner and name: add the origin remote, then run setup.sh --containers"
    if [[ -z $codename ]]; then
        codename=$(codeo_derive_codename "$name") || codeo_die "cannot derive a codename from '$name'; pass --codename <name>"
    fi
elif ((github)); then
    [[ $owner != TODO-set-me ]] || codeo_die "--github needs the repository's owner and name: add the origin remote, then run setup.sh --github"
fi

base=TODO-set-me
if ref=$(git -C "$CODEO_PROJECT_ROOT" symbolic-ref refs/remotes/origin/HEAD 2>/dev/null) && [[ -n "$ref" ]]; then
    base=${ref#refs/remotes/origin/}
else
    echo "codeo: could not read origin/HEAD; run 'git remote set-head origin -a', or set baseBranch in .codeo/config.json once setup has written it" >&2
fi

if ((containers || github)); then
    flag=--containers; ((containers)) || flag=--github
    [[ $base != TODO-set-me ]] || codeo_die "baseBranch is TODO-set-me; run 'git remote set-head origin -a' and run setup.sh $flag again, or run setup.sh without $flag, set baseBranch in .codeo/config.json and run setup.sh $flag again"
    msg=$(codeo_base_value_error "$base") || codeo_die "$msg"
fi

mkdir -p "$CODEO_STATE_DIR" "$CODEO_PROJECT_ROOT/docs/plans"
printf 'active\nintake/\n' > "$CODEO_STATE_DIR/.gitignore"

stacks_json=$(printf '%s\n' ${stacks[@]+"${stacks[@]}"} | jq -R . | jq -s 'map(select(. != ""))')
jq -n --arg owner "$owner" --arg name "$name" --arg base "$base" --argjson stacks "$stacks_json" --arg codename "$codename" '
    {schema: 1, repo: {owner: $owner, name: $name}, baseBranch: $base, gate: {mode: "github"}, qc: {requireDossier: true}, suites: [], resources: []}
    + (if $codename != "" then {codename: $codename} else {} end)
    + (if ($stacks | length) > 0 then {stacks: $stacks} else {} end)' > "$CODEO_STATE_DIR/config.json"

echo "codeo: created .codeo/config.json for $owner/$name (base $base); run /codeo:doctor next"

if ((containers || github)); then
    write_pin
fi
if ((containers)); then
    run_containers
    codeo_home_lines "$codename" "$CODEO_PROJECT_ROOT" | sed 's/^/codeo: /'
fi
if ((github)); then
    run_github
fi
