#!/usr/bin/env bash
# End-to-end host-side release runner for kbajpai/codeo — invoked by both `codeo release` and `/codeo:release`.
# Runs all pre-approval checks (version confirmation, pins refresh/check, docs/man check, release prepare,
# PR creation, full codeo gate --no-merge validation) with zero mutation to main, tags, GitHub Releases, or
# the GitHub Wiki, then pauses once for explicit interactive engineer approval before merging, publishing,
# verifying, cleaning up, and handing off post-publish wiki refresh and host updates.
#
#   release.sh [vX.Y.Z] [--dry-run] [--prepare-only] [--date YYYY-MM-DD] [--skip-pins] [--skip-docs] [--preview]
#   release.sh -h | --help
#
# Exit codes: 0 done (or clean --dry-run / --prepare-only / --preview / inside-container preview),
#             1 refusal or failure, 2 usage error, 3 ref moved during run.
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
plugin_root=$(cd "$script_dir/.." && pwd)
# shellcheck source=../lib/env.sh
source "$plugin_root/lib/env.sh"
# shellcheck source=../lib/version.sh
source "$plugin_root/lib/version.sh"
# shellcheck source=../lib/ui.sh
source "$plugin_root/lib/ui.sh"
# shellcheck source=../lib/gate-bypass.sh
source "$plugin_root/lib/gate-bypass.sh"

version_re='^v[0-9]+\.[0-9]+\.[0-9]+$'
date_re='^[0-9]{4}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$'
sha40_re='^[0-9a-f]{40}$'

rel_tmp=""
rel_pub_wt=""
rel_repo_root=""
rel_cleanup() {
    ui_cleanup
    if [[ -n $rel_pub_wt && -n $rel_repo_root ]]; then
        git -C "$rel_repo_root" worktree remove --force "$rel_pub_wt" >/dev/null 2>&1 || true
        rel_pub_wt=""
    fi
    [[ -z $rel_tmp ]] || rm -rf "$rel_tmp"
    rel_tmp=""
}
trap 'rel_cleanup' EXIT
trap 'rel_cleanup; exit 130' INT
trap 'rel_cleanup; exit 143' TERM

die() {
    if [[ -n ${_ui_step_tag:-} ]]; then
        ui_step_fail "$_ui_step_tag" "$*"
    else
        ui_spin_stop
    fi
    echo "codeo release: $*" >&2
    exit 1
}

die_moved() {
    if [[ -n ${_ui_step_tag:-} ]]; then
        ui_step_fail "$_ui_step_tag" "$*"
    else
        ui_spin_stop
    fi
    echo "codeo release: $*" >&2
    exit 3
}

usage_text() {
    cat <<'USAGE'
usage: codeo release [vX.Y.Z] [--dry-run] [--prepare-only] [--date YYYY-MM-DD] [--skip-pins] [--skip-docs] [--preview]
       codeo release -h | --help

  vX.Y.Z          target release tag (when omitted, suggested from changelog.d/*.md and confirmed)
  --dry-run       run all pre-approval checks locally and print the summary without pushing, merging, or publishing
  --prepare-only  run pins, docs/man check, prepare, push/open PR, and gate (--no-merge), print the summary, and stop
                  before merging (non-TTY safe; run `codeo release vX.Y.Z` interactively on the host to approve and publish)
  --date DATE     release date for CHANGELOG.md (YYYY-MM-DD, default today UTC)
  --skip-pins     skip tools/pins.sh refresh and check
  --skip-docs     skip pre-prepare docs/man checks and post-publish wiki refresh hand-off
  --preview       read-only preview of pending changelog.d/ fragments, suggested version, and host command

Environment:
  CODEO_PROGRESS  0 disables stderr progress; 1 prints plain step lines on non-TTY
  NO_COLOR        non-empty disables ANSI colour and cursor escapes

Exit codes: 0 done, 1 refusal or failure, 2 usage error, 3 ref moved during run.
USAGE
}

usage_error() {
    echo "codeo release: $*" >&2
    echo "usage: codeo release [vX.Y.Z] [--dry-run] [--prepare-only] [--date YYYY-MM-DD] [--skip-pins] [--skip-docs] [--preview]" >&2
    echo "Try 'codeo release --help' for more information." >&2
    exit 2
}

to_lower() {
    printf '%s' "$1" | tr '[:upper:]' '[:lower:]'
}

in_container() {
    [[ -e ${CODEO_DOCKERENV:-/.dockerenv} || -e ${CODEO_CONTAINERENV:-/run/.containerenv} || -e ${CODEO_SANDBOX_MARK:-${HOME:-}/.codeo-sandbox} ]]
}

check_codeo_repo() {
    local root=$1
    [[ -n $root && -f $root/tools/release.sh && -f $root/tools/pins.sh && -f $root/.claude-plugin/plugin.json && -f $root/templates/containers.manifest ]] ||
        die "this repository ($root) is not codeo (missing tools/release.sh, tools/pins.sh, .claude-plugin/plugin.json, or templates/containers.manifest); codeo release only releases the codeo plugin repository"
}

check_sums() {
    local dir=$1
    if command -v sha256sum >/dev/null 2>&1; then # gnu-free: ok
        (cd "$dir" && sha256sum -c SHA256SUMS >/dev/null) # gnu-free: ok
    elif command -v shasum >/dev/null 2>&1; then
        (cd "$dir" && shasum -a 256 -c SHA256SUMS >/dev/null)
    else
        die "neither sha256sum nor shasum is installed" # gnu-free: ok
    fi
}

# check_tag_absent <root> <tag>: fails cleanly if tag exists locally, on origin, or if origin cannot be reached.
check_tag_absent() {
    local root=$1 tag=$2 ls_rc=0
    if git -C "$root" rev-parse -q --verify "refs/tags/$tag" >/dev/null 2>&1; then
        die "local tag $tag already exists"
    fi
    git -C "$root" ls-remote --exit-code --tags origin "refs/tags/$tag" >/dev/null 2>&1 || ls_rc=$?
    case $ls_rc in
        0) die "tag $tag already exists on origin" ;;
        2) ;;
        *) die "cannot reach origin to check for tag $tag" ;;
    esac
}

# read_current_version <root> <base>: prints current semver (without leading v) from origin/<base>:.claude-plugin/plugin.json, else working tree.
read_current_version() {
    local root=$1 base=$2 v=""
    v=$(git -C "$root" show "origin/$base:.claude-plugin/plugin.json" 2>/dev/null | jq -r '.version // empty' 2>/dev/null) || v=""
    if [[ -z $v ]]; then
        v=$(jq -r '.version // empty' "$root/.claude-plugin/plugin.json" 2>/dev/null) || v=""
    fi
    [[ $v =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "could not read current semver from .claude-plugin/plugin.json (got '${v:-empty}')"
    printf '%s\n' "$v"
}

# list_fragments <root> <base>: prints changelog.d/*.md paths on origin/<base> (or local tree when origin/<base> absent).
list_fragments() {
    local root=$1 base=$2
    if git -C "$root" rev-parse -q --verify "refs/remotes/origin/$base" >/dev/null 2>&1; then
        git -C "$root" ls-tree --name-only "origin/$base" changelog.d/ 2>/dev/null | grep -E '^changelog\.d/.*\.md$' | LC_ALL=C sort || true
    else
        local f
        for f in "$root"/changelog.d/*.md; do
            [[ -f $f ]] || continue
            printf 'changelog.d/%s\n' "$(basename "$f")"
        done | LC_ALL=C sort
    fi
}

read_fragment_body() {
    local root=$1 base=$2 rel=$3
    if git -C "$root" rev-parse -q --verify "refs/remotes/origin/$base" >/dev/null 2>&1; then
        git -C "$root" show "origin/$base:$rel" 2>/dev/null || true
    else
        cat "$root/$rel" 2>/dev/null || true
    fi
}

# suggest_version <current-semver> <fragments-body>: prints "<vX.Y.Z> <bump>" (major|minor|patch).
suggest_version() {
    local cur=$1 body=$2 major minor patch bump="patch"
    IFS='.' read -r major minor patch <<<"$cur"
    major=$((10#$major))
    minor=$((10#$minor))
    patch=$((10#$patch))
    if grep -qE '(^|[[:space:]])(BREAKING CHANGE|Breaking:|breaking change)' <<<"$body"; then
        bump="major"
        major=$((major + 1))
        minor=0
        patch=0
    elif grep -qE '(^- (Added|Feature|New)|^### Added|(^|[[:space:]])feat(\(|:))' <<<"$body"; then
        bump="minor"
        minor=$((minor + 1))
        patch=0
    else
        bump="patch"
        patch=$((patch + 1))
    fi
    printf 'v%s.%s.%s %s\n' "$major" "$minor" "$patch" "$bump"
}

# print_preview <root> <base> <explicit-tag> <flags-display> <container-mode 0|1>
print_preview() {
    local root=$1 base=$2 want_tag=$3 flags=$4 is_cont=$5
    local cur frags f body all_bodies="" sug sug_tag sug_bump target_tag
    cur=$(read_current_version "$root" "$base")
    frags=$(list_fragments "$root" "$base")
    if [[ -z $frags ]]; then
        die "changelog.d/ has no pending fragments on $base; nothing to release"
    fi
    while IFS= read -r f; do
        [[ -n $f ]] || continue
        body=$(read_fragment_body "$root" "$base" "$f")
        all_bodies+=$'\n'"$body"
    done <<<"$frags"
    sug=$(suggest_version "$cur" "$all_bodies")
    sug_tag=${sug%% *}
    sug_bump=${sug#* }
    target_tag=${want_tag:-$sug_tag}

    if ((is_cont)); then
        echo "codeo release: running inside a dev container or sandbox — previewing pending release without mutating the repository"
    fi
    echo "codeo release: current version v$cur → suggested $sug_tag ($sug_bump)"
    echo "codeo release: pending changelog.d/ fragments:"
    while IFS= read -r f; do
        [[ -n $f ]] || continue
        local first_line
        first_line=$(read_fragment_body "$root" "$base" "$f" | awk 'NF { print; exit }')
        echo "  - $f: $first_line"
    done <<<"$frags"
    echo "codeo release: run on the host to execute the release:"
    echo "  codeo release $target_tag${flags:+ $flags}"
}

# find_open_release_pr <owner> <repo> <base> <want-tag-or-empty>:
# prints "<number>\t<head_ref>\t<head_sha>\t<html_url>" or empty; fails non-zero if gh api fails.
find_open_release_pr() {
    local owner=$1 repo=$2 base=$3 want_tag=$4 json full_repo="$1/$2"
    json=$(gh api -X GET "repos/$owner/$repo/pulls" -f state=open -f base="$base" -f per_page=50 2>/dev/null) || return 1
    if [[ -n $want_tag ]]; then
        jq -r --arg ref "release/$want_tag" --arg base "$base" --arg full "$full_repo" \
            '[.[] | select(.base.ref == $base and (.head.repo.full_name // "") == $full and .head.ref == $ref)][0]
             | if . == null then empty else [(.number|tostring), .head.ref, .head.sha, .html_url] | @tsv end' \
            <<<"$json"
    else
        jq -r --arg base "$base" --arg full "$full_repo" \
            '[.[] | select(.base.ref == $base and (.head.repo.full_name // "") == $full and (.head.ref | test("^release/v[0-9]+\\.[0-9]+\\.[0-9]+$")))][0]
             | if . == null then empty else [(.number|tostring), .head.ref, .head.sha, .html_url] | @tsv end' \
            <<<"$json"
    fi
}

# find_release_worktree <root> <branch>: prints path of existing linked worktree checked out on <branch>, or empty.
find_release_worktree() {
    local root=$1 branch=$2
    local want="refs/heads/$branch" line cur_wt="" cur_br="" root_real wt_real
    root_real=$(cd "$root" && pwd -P)
    while IFS= read -r line || [[ -n $line ]]; do
        if [[ -z $line ]]; then
            if [[ -n $cur_wt && $cur_br == "$want" && -d $cur_wt ]]; then
                wt_real=$(cd "$cur_wt" && pwd -P)
                if [[ $wt_real != "$root_real" ]]; then
                    printf '%s\n' "$cur_wt"
                    return 0
                fi
            fi
            cur_wt="" cur_br=""
        elif [[ $line == "worktree "* ]]; then
            cur_wt=${line#worktree }
        elif [[ $line == "branch "* ]]; then
            cur_br=${line#branch }
        fi
    done < <(git -C "$root" worktree list --porcelain; printf '\n')
}

# extract_changelog_section <tag> [changelog-file]: prints the lines between "## <tag>" (exact heading prefix,
# matching tools/release.sh publish_notes) and the next "## " heading, without leading/trailing blank lines.
extract_changelog_section() {
    local tag=$1 file=${2:-}
    awk -v h="## $tag" '
        /^## / {
            if (on) exit
            if (index($0, h) == 1 && (length($0) == length(h) || substr($0, length(h) + 1, 1) == " ")) { on = 1 }
            next
        }
        on { lines[++n] = $0 }
        END {
            s = 1; while (s <= n && lines[s] == "") s++
            e = n; while (e >= s && lines[e] == "") e--
            for (i = s; i <= e; i++) print lines[i]
        }
    ' ${file:+"$file"}
}

confirm_interactive() {
    local prompt=$1 reply=""
    if [[ ! -t 0 ]]; then
        if [[ ${CODEO_RELEASE_CONFIRM:-0} == 1 ]]; then
            echo "codeo release: warning: CODEO_RELEASE_CONFIRM=1 is set (non-TTY test harness override)" >&2
        else
            die "cannot prompt for approval without an interactive terminal (use --prepare-only or --dry-run non-interactively)"
        fi
    fi
    printf '%s' "$prompt" >&2
    IFS= read -r reply || reply=""
    printf '%s' "$reply"
}

warn_override() {
    local name=$1 val=$2
    echo "codeo release: warning: $name is set ($val); it replaces the default command" >&2
}

# read_gate_mode <root>: the effective gate mode, or nothing when it cannot be read.
read_gate_mode() {
    local root=$1 out=""
    local cmd=(bash "$plugin_root/scripts/gate.sh")
    [[ -z ${CODEO_RELEASE_GATE_CMD:-} ]] || cmd=("$CODEO_RELEASE_GATE_CMD")
    # A failed command's output is discarded: a mode it printed must not be used.
    out=$(cd "$root" && "${cmd[@]}" settings 2>/dev/null) || return 0
    sed -n 's/^mode=//p' <<<"$out" | head -n 1
}

# check_bypass <root> <owner/repo> <base> <pr> <head_sha> <gate_mode>: GitHub applies an admin's bypass to the
# REST merge by itself, so this is the only limit there (issue #677, #682). Returns gate_bypass_eval's status:
# 0 allowed (GATE_BYPASS and GATE_BYPASS_USER set), 1 refusal, 3 PR head moved, 4 infrastructure failure
# (GATE_BYPASS_REASON set on non-zero). The config and ruleset are read from origin/<base>.
check_bypass() {
    local root=$1 full_repo=$2 base=$3 pr=$4 head=$5 mode=$6
    local cfg=$rel_tmp/base-config.json rules=.github/rulesets/default-branch.json
    local require_approval="" require_gate=true entry="" body=""
    # An unreadable config leaves no file, which gate_bypass_eval refuses when a review is required.
    git -C "$root" show "origin/$base:.codeo/config.json" >"$cfg" 2>/dev/null || rm -f "$cfg"
    # requireApproval as gate_settings_load in scripts/gate.sh reads it; anything unreadable counts as true.
    require_approval=$(jq -r 'if (.gate | type) == "object" and (.gate | has("requireApproval")) and .gate.requireApproval != null
        then (if (.gate.requireApproval | type) == "boolean" then (.gate.requireApproval | tostring) else "true" end)
        else "" end' "$cfg" 2>/dev/null) || require_approval=true
    if [[ -z $require_approval ]]; then
        require_approval=false
        if ! entry=$(git -C "$root" ls-tree --full-tree "origin/$base" -- "$rules" 2>/dev/null); then
            require_approval=true
        elif [[ $entry == 100* ]]; then
            body=$(git -C "$root" show "origin/$base:$rules" 2>/dev/null) || require_approval=true
            # A file that cannot be parsed counts as requiring approval.
            if [[ $(jq -rs 'if length == 1 and (.[0] | type) == "object"
                then .[0] | ([.rules[]? | select(.type == "pull_request") | .parameters.required_approving_review_count // 0] | max // 0) >= 1
                    and ((.bypass_actors // []) | length) == 0
                else true end' <<<"$body" 2>/dev/null) != false ]]; then
                require_approval=true
            fi
        fi
    fi
    # In github mode codeo/gate is disabled; an unreadable mode keeps the requirement.
    [[ $mode != github ]] || require_gate=false
    gate_bypass_eval "$full_repo" "$base" "$pr" "$head" "$cfg" "$require_approval" "$require_gate"
}

# recheck_release_refs <root> <base> <branch> <base_sha> <pr_head> <when> <tag> [<reset_status_repo> <gate_mode>]:
# Re-fetches origin/<base> and origin/<branch> and dies with exit 3 if either moved. When <reset_status_repo> is
# set and <gate_mode> is local (after codeo/gate success was already posted), resets codeo/gate to pending first.
recheck_release_refs() {
    local root=$1 base=$2 branch=$3 base_sha=$4 pr_head=$5 when=$6 tag=$7 status_repo=${8:-} mode=${9:-}
    local cur_base cur_head
    git -C "$root" fetch -q origin "$base" "$branch" || die "cannot fetch origin $when"
    cur_base=$(git -C "$root" rev-parse "origin/$base")
    cur_head=$(git -C "$root" rev-parse "origin/$branch")
    if [[ $cur_base != "$base_sha" ]]; then
        if [[ -n $status_repo && $mode == local ]]; then
            gh api -X POST "repos/$status_repo/statuses/$pr_head" \
                -f state=pending -f context="codeo/gate" -f description="re-validation pending" >/dev/null 2>&1 || true
        fi
        die_moved "origin/$base moved from ${base_sha:0:7} to ${cur_base:0:7} $when; re-run 'codeo release $tag'"
    fi
    if [[ $cur_head != "$pr_head" ]]; then
        if [[ -n $status_repo && $mode == local ]]; then
            gh api -X POST "repos/$status_repo/statuses/$pr_head" \
                -f state=pending -f context="codeo/gate" -f description="re-validation pending" >/dev/null 2>&1 || true
        fi
        die_moved "origin/$branch moved from ${pr_head:0:7} to ${cur_head:0:7} $when; re-run 'codeo release $tag'"
    fi
}

# recheck_bypass <shown_user> <tag> <check_bypass args...>: check_bypass for a merge the engineer already approved.
# Returns 0 when allowed, 3 when the PR head moved, 4 on an unreadable GitHub response, or 1 on a refusal (including
# when a bypass is now needed that the release summary did not show). Sets BYPASS_REFUSAL on any non-zero return.
recheck_bypass() {
    local shown=$1 tag=$2 brc=0
    shift 2
    check_bypass "$@" || brc=$?
    case $brc in
        0) ;;
        3)
            BYPASS_REFUSAL="PR #$4 head moved ($GATE_BYPASS_REASON); re-run 'codeo release $tag'"
            return 3
            ;;
        4)
            BYPASS_REFUSAL="could not check the review bypass for PR #$4: $GATE_BYPASS_REASON"
            return 4
            ;;
        *)
            BYPASS_REFUSAL="PR #$4 needs a review the release cannot bypass: $GATE_BYPASS_REASON"
            return 1
            ;;
    esac
    ((!GATE_BYPASS)) || [[ -n $shown ]] || {
        GATE_BYPASS_REASON="the release summary did not show the bypass; re-run 'codeo release $tag'"
        BYPASS_REFUSAL="PR #$4 needs a review: $GATE_BYPASS_REASON"
        return 1
    }
}

# refuse_approved_merge <owner/repo> <head_sha> <gate_mode>: dies with BYPASS_REFUSAL after a failed
# recheck_bypass. In local mode codeo/gate is pending or success by then, so it is replaced with error.
refuse_approved_merge() {
    local full_repo=$1 head=$2 mode=$3
    local refused=$BYPASS_REFUSAL desc="not merged: $GATE_BYPASS_REASON"
    # GitHub limits a status description to 140 characters.
    if [[ $mode == local ]]; then
        gh api -X POST "repos/$full_repo/statuses/$head" \
            -f state=error \
            -f context="codeo/gate" \
            -f "description=${desc:0:140}" >/dev/null ||
            refused+="; could not post the codeo/gate error status on ${head:0:12}"
    fi
    die "$refused"
}

# merge_release_pr <root> <owner> <repo> <base> <branch> <pr_num> <base_sha> <pr_head> <tag> <pr_url> <gate_mode>
#   <shown_bypass_user>
# Sets global merged_sha on success. Retries up to 3 times on GitHub required-status propagation lag;
# exits 3 if head or base moves, exits 1 on other failures.
merge_release_pr() {
    local root=$1 owner=$2 repo=$3 base=$4 branch=$5 pr_num=$6 base_sha=$7 pr_head=$8 tag=$9 pr_url=${10} gate_mode=${11} shown_user=${12}
    local retries=0 delay=${CODEO_RELEASE_MERGE_RETRY_DELAY:-5}
    local mout="" mrc=0 mlow="" pr_state="" pr_merged="" pr_head_now="" cur_base="" cur_head=""
    merged_sha=""
    while :; do
        mrc=0
        mout=$(gh api -X PUT "repos/$owner/$repo/pulls/$pr_num/merge" \
            -f merge_method=squash \
            -f "sha=$pr_head" \
            -f "commit_title=release $tag (#$pr_num)" 2>&1) || mrc=$?
        if ((mrc == 0)); then
            merged_sha=$(jq -r '.sha // empty' <<<"$mout" 2>/dev/null) || merged_sha=""
            if [[ ! $merged_sha =~ $sha40_re ]]; then
                merged_sha=$(gh api -X GET "repos/$owner/$repo/pulls/$pr_num" --jq '.merge_commit_sha // empty' 2>/dev/null) || merged_sha=""
            fi
            [[ $merged_sha =~ $sha40_re ]] || die "merge succeeded for PR #$pr_num but could not read merge commit SHA"
            return 0
        fi
        # Re-read PR state in case the merge landed despite a transient client error.
        pr_state=$(gh api -X GET "repos/$owner/$repo/pulls/$pr_num" 2>/dev/null) || pr_state=""
        pr_merged=$(jq -r '.merged // false' <<<"$pr_state" 2>/dev/null) || pr_merged=false
        if [[ $pr_merged == true ]]; then
            merged_sha=$(jq -r '.merge_commit_sha // empty' <<<"$pr_state" 2>/dev/null) || merged_sha=""
            [[ $merged_sha =~ $sha40_re ]] || die "PR #$pr_num is merged but merge_commit_sha could not be read"
            return 0
        fi
        pr_head_now=$(jq -r '.head.sha // empty' <<<"$pr_state" 2>/dev/null) || pr_head_now=""
        mlow=$(to_lower "$mout")
        if [[ -n $pr_head_now && $pr_head_now != "$pr_head" ]] || [[ $mlow == *"head branch was modified"* ]]; then
            die_moved "PR #$pr_num head moved before merge; nothing merged — re-run 'codeo release $tag'"
        fi
        if ((retries < 3)) && [[ $mlow == *"base branch policy prohibits"* || $mlow == *"required status check"* ]]; then
            retries=$((retries + 1))
            sleep "$delay"
            recheck_release_refs "$root" "$base" "$branch" "$base_sha" "$pr_head" "while retrying merge" "$tag" "$owner/$repo" "$gate_mode"
            local brc=0
            recheck_bypass "$shown_user" "$tag" "$root" "$owner/$repo" "$base" "$pr_num" "$pr_head" "$gate_mode" || brc=$?
            if ((brc == 3)); then
                if [[ $gate_mode == local ]]; then
                    gh api -X POST "repos/$owner/$repo/statuses/$pr_head" \
                        -f state=pending -f context="codeo/gate" -f description="re-validation pending" >/dev/null 2>&1 || true
                fi
                die_moved "$BYPASS_REFUSAL"
            elif ((brc != 0)); then
                refuse_approved_merge "$owner/$repo" "$pr_head" "$gate_mode"
            fi
            # Re-read base and head AFTER the bypass check so a move during the check never merges over unvalidated commits.
            recheck_release_refs "$root" "$base" "$branch" "$base_sha" "$pr_head" "while retrying merge" "$tag" "$owner/$repo" "$gate_mode"
            continue
        fi
        die "could not merge PR #$pr_num ($(head -n 1 <<<"$mout")); check PR state at $pr_url"
    done
}

main() {
    local want_tag="" dry_run=0 prepare_only=0 skip_pins=0 skip_docs=0 preview=0 custom_date=0
    local rel_date
    rel_date=$(date -u +%F)

    while (($# > 0)); do
        case $1 in
            -h | --help)
                usage_text
                exit 0
                ;;
            --dry-run)
                dry_run=1
                shift
                ;;
            --prepare-only)
                prepare_only=1
                shift
                ;;
            --skip-pins)
                skip_pins=1
                shift
                ;;
            --skip-docs)
                skip_docs=1
                shift
                ;;
            --preview)
                preview=1
                shift
                ;;
            --date)
                (($# >= 2)) || usage_error "--date needs a value (YYYY-MM-DD)"
                [[ $2 =~ $date_re ]] || usage_error "--date must be YYYY-MM-DD, got: $2"
                rel_date=$2
                custom_date=1
                shift 2
                ;;
            --yes)
                usage_error "--yes is not accepted; final release approval is always interactive (use --dry-run or --prepare-only for non-interactive runs)"
                ;;
            --)
                shift
                while (($# > 0)); do
                    [[ -z $want_tag ]] || usage_error "unexpected argument: $1"
                    [[ $1 =~ $version_re ]] || usage_error "version must look like vX.Y.Z, got: $1"
                    want_tag=$1
                    shift
                done
                ;;
            -*)
                usage_error "unknown option: $1"
                ;;
            *)
                [[ -z $want_tag ]] || usage_error "unexpected argument: $1"
                [[ $1 =~ $version_re ]] || usage_error "version must look like vX.Y.Z, got: $1"
                want_tag=$1
                shift
                ;;
        esac
    done

    if ((dry_run && prepare_only)); then
        usage_error "--dry-run and --prepare-only cannot be combined"
    fi

    [[ -n ${CODEO_PROJECT_ROOT:-} ]] || die "not inside a git repository"
    local root=$CODEO_PROJECT_ROOT
    rel_repo_root=$root
    check_codeo_repo "$root"

    local owner repo_name base_branch wiki_publish
    owner=$(codeo_cfg_required .repo.owner)
    repo_name=$(codeo_cfg_required .repo.name)
    base_branch=$(codeo_cfg '.baseBranch // "main"')
    wiki_publish=$(codeo_cfg '.wiki.publish // false')

    local flag_str=""
    ((!dry_run)) || flag_str+=" --dry-run"
    ((!prepare_only)) || flag_str+=" --prepare-only"
    ((!custom_date)) || flag_str+=" --date $rel_date"
    ((!skip_pins)) || flag_str+=" --skip-pins"
    ((!skip_docs)) || flag_str+=" --skip-docs"
    flag_str=${flag_str# }

    # Preview mode or inside a dev container/sandbox: read-only preview + host hand-off, zero mutations.
    if ((preview)) || in_container; then
        git -C "$root" fetch -q origin "$base_branch" --tags 2>/dev/null || true
        print_preview "$root" "$base_branch" "$want_tag" "$flag_str" "$(in_container && echo 1 || echo 0)"
        exit 0
    fi

    # Non-TTY refusal before mutating anything (unless --dry-run, --prepare-only, or internal test override).
    if ((!dry_run && !prepare_only)) && [[ ! -t 0 ]]; then
        if [[ ${CODEO_RELEASE_CONFIRM:-0} == 1 ]]; then
            echo "codeo release: warning: CODEO_RELEASE_CONFIRM=1 is set (non-TTY test harness override)" >&2
        else
            die "interactive terminal required for release approval (use --prepare-only or --dry-run non-interactively, then run 'codeo release' on the host terminal)"
        fi
    fi

    local t0=$SECONDS tot=8
    ((!dry_run && !prepare_only)) || tot=6
    rel_tmp=$(mktemp -d "${TMPDIR:-/tmp}/codeo-release-run.XXXXXX")

    # Step 1: Preflight
    ui_step_start "[1/$tot] preflight" "checking tools, auth, and origin/$base_branch..."
    local missing="" t
    for t in git gh jq curl; do
        command -v "$t" >/dev/null 2>&1 || missing+=" $t"
    done
    command -v sha256sum >/dev/null 2>&1 || command -v shasum >/dev/null 2>&1 || missing+=" sha256sum-or-shasum" # gnu-free: ok
    [[ -z $missing ]] || die "missing required tools:$missing"
    gh auth status >/dev/null 2>&1 || die "gh is not signed in (run: gh auth login)"
    git -C "$root" fetch -q origin "$base_branch" --tags || die "cannot fetch $base_branch and tags from origin"
    local authz_err=""
    if ! authz_err=$(cd "$root" && bash "$plugin_root/scripts/authz.sh" check release 2>&1); then
        die "${authz_err#authz: }"
    fi
    local cur_ver base_sha
    cur_ver=$(read_current_version "$root" "$base_branch")
    base_sha=$(git -C "$root" rev-parse "origin/$base_branch")
    ui_step_done "[1/$tot] preflight" "codeo v$cur_ver on $base_branch@${base_sha:0:7}"

    # Step 2: Version selection & resumability check
    ui_step_start "[2/$tot] version" "checking open release PRs and changelog.d/..."
    local open_pr="" pr_num="" pr_ref="" pr_head="" pr_url="" tag="" resumed=0
    open_pr=$(find_open_release_pr "$owner" "$repo_name" "$base_branch" "$want_tag") ||
        die "cannot query open pull requests for $owner/$repo_name from GitHub"
    if [[ -n $open_pr ]]; then
        IFS=$'\t' read -r pr_num pr_ref pr_head pr_url <<<"$open_pr"
        tag=${pr_ref#release/}
        [[ $tag =~ $version_re ]] || die "open PR #$pr_num branch '$pr_ref' is not a valid release/vX.Y.Z tag"
        [[ $(codeo_version_cmp "${tag#v}" "$cur_ver") == 1 ]] ||
            die "open PR #$pr_num targets $tag, which is not higher than current version v$cur_ver"
        check_tag_absent "$root" "$tag"
        resumed=1
        ui_step_done "[2/$tot] version" "resuming open PR #$pr_num ($pr_ref)"
    else
        local frags f body all_bodies="" sug sug_tag sug_bump
        frags=$(list_fragments "$root" "$base_branch")
        [[ -n $frags ]] || die "changelog.d/ has no pending fragments on origin/$base_branch; nothing to release"
        while IFS= read -r f; do
            [[ -n $f ]] || continue
            body=$(read_fragment_body "$root" "$base_branch" "$f")
            all_bodies+=$'\n'"$body"
        done <<<"$frags"
        sug=$(suggest_version "$cur_ver" "$all_bodies")
        sug_tag=${sug%% *}
        sug_bump=${sug#* }
        ui_spin_stop
        if [[ -n $want_tag ]]; then
            tag=$want_tag
        elif ((dry_run)); then
            tag=$sug_tag
        elif ((prepare_only)) && [[ ! -t 0 && ${CODEO_RELEASE_CONFIRM:-0} != 1 ]]; then
            die "--prepare-only without a TTY requires an explicit version argument (suggested: $sug_tag ($sug_bump))"
        else
            echo "codeo release: pending changelog.d/ fragments (current v$cur_ver):" >&2
            while IFS= read -r f; do
                [[ -n $f ]] || continue
                local first_line
                first_line=$(read_fragment_body "$root" "$base_branch" "$f" | awk 'NF { print; exit }')
                echo "  - $f: $first_line" >&2
            done <<<"$frags"
            local ans
            ans=$(confirm_interactive "codeo release: target version [$sug_tag ($sug_bump), enter version or q to abort]: ")
            case $ans in
                q | Q | quit | n | N | no) die "aborted before preparing release" ;;
                "") tag=$sug_tag ;;
                *) tag=$ans ;;
            esac
            [[ $tag =~ $version_re ]] || die "version must look like vX.Y.Z, got: $tag"
        fi
        [[ $(codeo_version_cmp "${tag#v}" "$cur_ver") == 1 ]] || die "$tag is not higher than current version v$cur_ver"
        check_tag_absent "$root" "$tag"
        ui_step_done "[2/$tot] version" "$tag (from v$cur_ver)"
    fi

    # Step 3: Release worktree + pins + docs/man check + prepare + PR (skipped when resuming an open PR)
    local branch="release/$tag"
    local wt="" pins_summary="skipped"
    wt=$(find_release_worktree "$root" "$branch") || wt=""

    if ((resumed)); then
        ui_step_start "[3/$tot] pins & docs" "resumed PR #$pr_num — skipping prepare"
        ui_step_done "[3/$tot] pins & docs" "skipped (resumed PR #$pr_num)"
        ui_step_start "[4/$tot] prepare" "fetching $branch for PR #$pr_num..."
        git -C "$root" fetch -q origin "$branch" || die "cannot fetch origin/$branch for open PR #$pr_num"
        pr_head=$(git -C "$root" rev-parse "origin/$branch")
        ui_step_done "[4/$tot] prepare" "PR #$pr_num @ ${pr_head:0:7} ($pr_url)"
    else
        # Create or reuse clean release worktree; never discard an existing local release branch with unmerged commits.
        if [[ -z $wt ]]; then
            local parent_dir
            parent_dir=$(cd "$root/.." && pwd -P)
            wt="$parent_dir/codeo-release-$tag"
            if [[ -e $wt ]]; then
                die "release worktree path $wt already exists; remove it or resume its branch"
            fi
            if git -C "$root" show-ref --verify --quiet "refs/heads/$branch"; then
                if git -C "$root" merge-base --is-ancestor "$branch" "origin/$base_branch" 2>/dev/null; then
                    git -C "$root" branch -d "$branch" >/dev/null 2>&1 || die "local branch $branch exists and could not be removed"
                else
                    die "local branch $branch already exists with commits not on origin/$base_branch; inspect or remove it first"
                fi
            fi
            git -C "$root" worktree add -q -b "$branch" "$wt" "origin/$base_branch" || die "could not create release worktree $wt"
        else
            [[ -z $(git -C "$wt" status --porcelain 2>/dev/null) ]] || die "existing release worktree $wt has uncommitted changes"
        fi

        # Step 3: Pins refresh/check + pre-prepare docs/man check
        ui_step_start "[3/$tot] pins & docs" "checking image pins and docs/man sync..."
        if ((!skip_pins)); then
            local pins_log=$rel_tmp/pins.log pins_rc=0
            if [[ -n ${CODEO_RELEASE_PINS_CMD:-} ]]; then
                warn_override CODEO_RELEASE_PINS_CMD "$CODEO_RELEASE_PINS_CMD"
                (cd "$wt" && "$CODEO_RELEASE_PINS_CMD" refresh && "$CODEO_RELEASE_PINS_CMD" check) >"$pins_log" 2>&1 || pins_rc=$?
            else
                (cd "$wt" && bash "$wt/tools/pins.sh" refresh && bash "$wt/tools/pins.sh" check) >"$pins_log" 2>&1 || pins_rc=$?
            fi
            if ((pins_rc != 0)); then
                ui_step_fail "[3/$tot] pins & docs" "pins check failed"
                cat "$pins_log" >&2
                die "tools/pins.sh failed; inspect $wt and re-run"
            fi
            if grep -qE 'CHANGED under the same version|--accept-key' "$pins_log"; then
                ui_step_fail "[3/$tot] pins & docs" "pin anomaly needs engineer review"
                cat "$pins_log" >&2
                die "tools/pins.sh reported a pin or key-fingerprint change requiring engineer confirmation in $wt"
            fi
            if [[ -n $(git -C "$wt" status --porcelain) ]]; then
                git -C "$wt" add -A
                git -C "$wt" commit -q -m "chore: refresh the image pins"
                pins_summary="refreshed and committed"
            else
                pins_summary="up to date"
            fi
        fi

        if ((!skip_docs)); then
            local docs_log=$rel_tmp/docs.log docs_rc=0
            if [[ -n ${CODEO_RELEASE_DOCS_CHECK_CMD:-} ]]; then
                warn_override CODEO_RELEASE_DOCS_CHECK_CMD "$CODEO_RELEASE_DOCS_CHECK_CMD"
                (cd "$wt" && "$CODEO_RELEASE_DOCS_CHECK_CMD") >"$docs_log" 2>&1 || docs_rc=$?
            else
                (cd "$wt" && bash "$wt/tools/man-embed.sh" --check && bash "$wt/scripts/containers.sh" --check) >"$docs_log" 2>&1 || docs_rc=$?
            fi
            if ((docs_rc != 0)); then
                ui_step_fail "[3/$tot] pins & docs" "docs/man check failed"
                cat "$docs_log" >&2
                die "pre-release docs/man check failed (run /codeo:docs docs man or pass --skip-docs)"
            fi
        fi
        ui_step_done "[3/$tot] pins & docs" "pins: $pins_summary; docs: $( ((skip_docs)) && echo skipped || echo ok )"

        # Step 4: Prepare release commit, verify checksums, push, open PR
        ui_step_start "[4/$tot] prepare" "running tools/release.sh prepare $tag..."
        local prep_log=$rel_tmp/prepare.log prep_rc=0
        if [[ -n ${CODEO_RELEASE_TOOL_CMD:-} ]]; then
            warn_override CODEO_RELEASE_TOOL_CMD "$CODEO_RELEASE_TOOL_CMD"
            (cd "$wt" && "$CODEO_RELEASE_TOOL_CMD" prepare "$tag" --date "$rel_date") >"$prep_log" 2>&1 || prep_rc=$?
        else
            (cd "$wt" && bash "$wt/tools/release.sh" prepare "$tag" --date "$rel_date") >"$prep_log" 2>&1 || prep_rc=$?
        fi
        if ((prep_rc != 0)); then
            ui_step_fail "[4/$tot] prepare" "prepare failed"
            cat "$prep_log" >&2
            die "tools/release.sh prepare $tag failed"
        fi
        check_sums "$wt" || die "SHA256SUMS verification failed after prepare"
        local prep_notes
        prep_notes=$(extract_changelog_section "$tag" "$wt/CHANGELOG.md")
        [[ -n $prep_notes ]] || die "CHANGELOG.md has no '## $tag' section after prepare"
        git -C "$wt" add -A
        git -C "$wt" commit -q -m "release $tag"
        pr_head=$(git -C "$wt" rev-parse HEAD)

        if ((dry_run)); then
            ui_step_done "[4/$tot] prepare" "prepared locally in $wt @ ${pr_head:0:7} (dry-run; not pushed)"
        else
            git -C "$wt" push -q -u origin "$branch" || die "could not push $branch to origin"
            local pr_body_file=$rel_tmp/pr-body.md
            {
                echo "Automated release preparation for \`$tag\` via \`codeo release\`."
                echo ""
                echo "### Release Notes"
                echo ""
                printf '%s\n' "$prep_notes"
            } >"$pr_body_file"
            local pr_json
            pr_json=$(gh api -X POST "repos/$owner/$repo_name/pulls" \
                -f "title=release $tag" \
                -f "head=$branch" \
                -f "base=$base_branch" \
                -F "body=@$pr_body_file") || die "could not open pull request for $branch"
            pr_num=$(jq -r '.number // empty' <<<"$pr_json")
            pr_url=$(jq -r '.html_url // empty' <<<"$pr_json")
            [[ -n $pr_num && -n $pr_url ]] || die "unexpected GitHub response when opening PR for $branch"
            ui_step_done "[4/$tot] prepare" "opened PR #$pr_num ($pr_url)"
        fi
    fi

    # A merge the guard would refuse stops here, before the long gate run; it is checked again after approval.
    local eff_gate_mode="" bypass_user="" bypass_rc=0
    if ((!dry_run && !prepare_only)); then
        eff_gate_mode=$(read_gate_mode "$root")
        check_bypass "$root" "$owner/$repo_name" "$base_branch" "$pr_num" "$pr_head" "$eff_gate_mode" || bypass_rc=$?
        case $bypass_rc in
            0) ((!GATE_BYPASS)) || bypass_user=$GATE_BYPASS_USER ;;
            3) die_moved "PR #$pr_num head moved ($GATE_BYPASS_REASON); re-run 'codeo release $tag'" ;;
            4) die "could not check the review bypass for PR #$pr_num: $GATE_BYPASS_REASON" ;;
            *) die "PR #$pr_num needs a review the release cannot bypass: $GATE_BYPASS_REASON" ;;
        esac
    fi

    # Step 5: Full gate validation (--no-merge) & verified trial-merge tree
    ui_step_start "[5/$tot] gate" "running full gate validation..."
    local gate_log=$rel_tmp/gate.log verified_tree="" gate_summary=""
    if ((dry_run && !resumed)); then
        # Dry-run without an open PR: validate clean merge-tree and run real verification checks against $wt.
        verified_tree=$(git -C "$wt" merge-tree --write-tree "origin/$base_branch" HEAD 2>/dev/null | head -n 1) ||
            die "trial merge of $branch into origin/$base_branch conflicted"
        [[ $verified_tree =~ $sha40_re ]] || die "unexpected trial-merge tree SHA: '$verified_tree'"
        ui_spin_stop
        local dry_rc=0
        if [[ -n ${CODEO_RELEASE_GATE_CMD:-} ]]; then
            warn_override CODEO_RELEASE_GATE_CMD "$CODEO_RELEASE_GATE_CMD"
            set +e
            (cd "$wt" && "$CODEO_RELEASE_GATE_CMD" run 0 --dry-run) 2>&1 | tee "$gate_log" >&2
            dry_rc=${PIPESTATUS[0]}
            set -e
        else
            # Real local validation matching gate checks: containers, shellcheck, and test suite.
            if [[ -n ${CODEO_RELEASE_TEST_CMD:-} ]]; then
                warn_override CODEO_RELEASE_TEST_CMD "$CODEO_RELEASE_TEST_CMD"
            fi
            set +e
            (
                cd "$wt" && \
                echo "dry-run gate: containers.sh --check" && \
                bash "$wt/scripts/containers.sh" --check && \
                echo "dry-run gate: tools/shellcheck.sh" && \
                bash "$wt/tools/shellcheck.sh" && \
                echo "dry-run gate: test suite" && \
                if [[ -n ${CODEO_RELEASE_TEST_CMD:-} ]]; then
                    bash -c "$CODEO_RELEASE_TEST_CMD"
                else
                    bash "$wt/tests/run.sh"
                fi
            ) 2>&1 | tee "$gate_log" >&2
            dry_rc=${PIPESTATUS[0]}
            set -e
        fi
        if ((dry_rc != 0)); then
            die "gate validation failed during --dry-run (exit $dry_rc)"
        fi
        gate_summary=$(tail -n 20 "$gate_log" 2>/dev/null || true)
        ui_step_done "[5/$tot] gate" "dry-run validated (tree ${verified_tree:0:12})"
    else
        local gate_flag="--no-merge" gate_rc=0
        ((!dry_run)) || gate_flag="--dry-run"
        ui_spin_stop
        if [[ -n ${CODEO_RELEASE_GATE_CMD:-} ]]; then
            warn_override CODEO_RELEASE_GATE_CMD "$CODEO_RELEASE_GATE_CMD"
            set +e
            (cd "$root" && "$CODEO_RELEASE_GATE_CMD" run "$pr_num" "$gate_flag") 2>&1 | tee "$gate_log" >&2
            gate_rc=${PIPESTATUS[0]}
            set -e
        else
            set +e
            (cd "$root" && bash "$plugin_root/scripts/gate.sh" run "$pr_num" "$gate_flag") 2>&1 | tee "$gate_log" >&2
            gate_rc=${PIPESTATUS[0]}
            set -e
        fi
        if ((gate_rc == 3)); then
            die_moved "codeo gate reported origin/$base_branch or PR #$pr_num moved during validation; re-run 'codeo release $tag'"
        elif ((gate_rc == 75)); then
            die "another codeo gate run holds the lock (exit 75); wait and re-run 'codeo release $tag'"
        elif ((gate_rc != 0)); then
            die "codeo gate failed for PR #$pr_num ($pr_url, exit $gate_rc); fix and re-run 'codeo release $tag' to resume"
        fi
        git -C "$root" fetch -q origin "$base_branch" "$branch" || die "cannot re-fetch origin after gate"
        local post_base post_head
        post_base=$(git -C "$root" rev-parse "origin/$base_branch")
        post_head=$(git -C "$root" rev-parse "origin/$branch")
        [[ $post_base == "$base_sha" ]] ||
            die_moved "origin/$base_branch moved from ${base_sha:0:7} to ${post_base:0:7} during gate validation; re-run 'codeo release $tag'"
        [[ $post_head == "$pr_head" ]] ||
            die_moved "origin/$branch moved from ${pr_head:0:7} to ${post_head:0:7} during gate validation; re-run 'codeo release $tag'"
        verified_tree=$(git -C "$root" merge-tree --write-tree "$base_sha" "$pr_head" 2>/dev/null | head -n 1) ||
            die "trial merge tree computation failed after gate"
        [[ $verified_tree =~ $sha40_re ]] || die "unexpected trial-merge tree SHA after gate: '$verified_tree'"
        gate_summary=$(tail -n 20 "$gate_log" 2>/dev/null || true)
        ui_step_done "[5/$tot] gate" "PR #$pr_num passed ($gate_flag, tree ${verified_tree:0:12})"
    fi

    # Step 6: Release summary & single final engineer approval gate
    local sums_text notes_text
    if [[ -n $wt && -f $wt/SHA256SUMS ]]; then
        sums_text=$(cat "$wt/SHA256SUMS")
        notes_text=$(extract_changelog_section "$tag" "$wt/CHANGELOG.md")
    else
        sums_text=$(git -C "$root" show "origin/$branch:SHA256SUMS" 2>/dev/null || true)
        notes_text=$(git -C "$root" show "origin/$branch:CHANGELOG.md" 2>/dev/null | extract_changelog_section "$tag")
    fi
    [[ -n $notes_text ]] || die "CHANGELOG.md on $branch has no '## $tag' section"
    [[ -n $sums_text ]] || die "SHA256SUMS missing on $branch"

    ui_spin_stop
    echo ""
    echo "=== Release Summary: $tag ==="
    echo "PR:       ${pr_url:-(dry-run local worktree $wt)}"
    echo "Base:     $base_branch @ ${base_sha:0:12}"
    echo "Head:     $branch @ ${pr_head:0:12}"
    echo "Tree:     $verified_tree"
    echo "Pins:     $pins_summary"
    echo "Docs:     $( ((skip_docs)) && echo skipped || echo checked )"
    [[ -z $bypass_user ]] || echo "Review:   required; will be bypassed (solo repository: $bypass_user)"
    echo ""
    echo "--- Gate Results ---"
    if [[ -n $gate_summary ]]; then
        printf '%s\n' "$gate_summary"
    else
        echo "gate passed (tree ${verified_tree:0:12})"
    fi
    echo ""
    echo "--- Release Notes ---"
    printf '%s\n' "$notes_text"
    echo ""
    echo "--- SHA256SUMS ---"
    printf '%s\n' "$sums_text"
    echo "====================="
    echo ""

    if ((dry_run)); then
        ui_step_start "[6/$tot] dry-run" "finalizing dry-run..."
        ui_step_done "[6/$tot] dry-run" "nothing mutated on main, tags, GitHub Releases, or wiki"
        if [[ -n $wt && -d $wt ]] && ((!resumed)); then
            git -C "$root" worktree remove --force "$wt" >/dev/null 2>&1 || true
            git -C "$root" branch -D "$branch" >/dev/null 2>&1 || true
        fi
        echo "codeo release: dry-run complete for $tag; main, tags, GitHub Releases, and wiki untouched"
        ui_done_summary "$((SECONDS - t0))"
        exit 0
    fi

    if ((prepare_only)); then
        local qa_roles_cfg=""
        qa_roles_cfg=$(git -C "$root" show "origin/$base_branch:.codeo/config.json" 2>/dev/null | jq -r '.team.guards.qaSignoffRoles // [] | join(", ")' 2>/dev/null || true)
        if [[ -n $qa_roles_cfg ]]; then
            echo "codeo release: QA sign-off required from [$qa_roles_cfg] on PR #$pr_num before merging"
        fi
        ui_step_start "[6/$tot] hand-off" "prepared and gated — awaiting interactive approval on host..."
        ui_step_done "[6/$tot] hand-off" "PR #$pr_num ready ($pr_url)"
        echo "codeo release: prepare-only complete for $tag (PR #$pr_num: $pr_url); main, tags, GitHub Releases, and wiki untouched"
        echo "codeo release: run on your interactive host terminal to approve, merge, and publish:"
        echo "  codeo release $tag$( ((skip_docs)) && echo ' --skip-docs' || true )"
        ui_done_summary "$((SECONDS - t0))"
        exit 0
    fi

    local qa_out=""
    if ! qa_out=$(cd "$root" && bash "$plugin_root/scripts/authz.sh" qa-signoff "$pr_num" 2>&1); then
        die "${qa_out#authz: }"
    fi
    [[ -z $qa_out ]] || echo "$qa_out"

    local reply
    reply=$(confirm_interactive "codeo release: approve merge and publish of $tag (PR #$pr_num)? [y/N] ")
    case $reply in
        y | Y | yes | YES) ;;
        *)
            echo "codeo release: aborted by engineer; main, tags, GitHub Releases, and wiki untouched (PR #$pr_num stays open at $pr_url)" >&2
            exit 1
            ;;
    esac

    # Step 6: Post-approval re-check & merge
    ui_step_start "[6/$tot] merge" "verifying refs and merging PR #$pr_num..."
    recheck_release_refs "$root" "$base_branch" "$branch" "$base_sha" "$pr_head" "since gate validation" "$tag"

    # The mode may have changed while the release waited; the statuses and the merge follow the current one.
    eff_gate_mode=$(read_gate_mode "$root")
    bypass_rc=0
    recheck_bypass "$bypass_user" "$tag" "$root" "$owner/$repo_name" "$base_branch" "$pr_num" "$pr_head" "$eff_gate_mode" || bypass_rc=$?
    if ((bypass_rc == 3)); then
        die_moved "$BYPASS_REFUSAL"
    elif ((bypass_rc != 0)); then
        refuse_approved_merge "$owner/$repo_name" "$pr_head" "$eff_gate_mode"
    fi
    # Re-read base and head AFTER the bypass check so a move during the check never merges over unvalidated commits.
    recheck_release_refs "$root" "$base_branch" "$branch" "$base_sha" "$pr_head" "during the bypass check" "$tag"
    if [[ $eff_gate_mode == local ]]; then
        gh api -X POST "repos/$owner/$repo_name/statuses/$pr_head" \
            -f state=success \
            -f context="codeo/gate" \
            -f description="release $tag approved and validated" >/dev/null ||
            die "could not post codeo/gate success status on ${pr_head:0:12}; nothing merged"
    fi

    merged_sha=""
    merge_release_pr "$root" "$owner" "$repo_name" "$base_branch" "$branch" "$pr_num" "$base_sha" "$pr_head" "$tag" "$pr_url" "$eff_gate_mode" "$bypass_user"

    git -C "$root" fetch -q origin "$base_branch" || die "cannot fetch origin/$base_branch after merge"
    git -C "$root" merge-base --is-ancestor "$merged_sha" "origin/$base_branch" 2>/dev/null ||
        die "merged commit ${merged_sha:0:12} is not an ancestor of origin/$base_branch; aborting publish"
    local merged_tree
    merged_tree=$(git -C "$root" rev-parse "$merged_sha^{tree}")
    [[ $merged_tree == "$verified_tree" ]] ||
        die "merged commit ${merged_sha:0:12} tree ($merged_tree) differs from gated tree ($verified_tree); aborting publish"
    ui_step_done "[6/$tot] merge" "merged PR #$pr_num at ${merged_sha:0:7}"

    # Step 7: Tag, publish GitHub Release, and verify assets via tools/release.sh at $merged_sha (never a stale $root copy)
    ui_step_start "[7/$tot] publish" "publishing $tag and verifying assets..."
    local pub_log=$rel_tmp/publish.log pub_rc=0
    if [[ -n ${CODEO_RELEASE_TOOL_CMD:-} ]]; then
        (cd "$root" && "$CODEO_RELEASE_TOOL_CMD" publish "$tag" --commit "$merged_sha" --verified-tree "$verified_tree" --yes) >"$pub_log" 2>&1 || pub_rc=$?
    else
        rel_pub_wt="$rel_tmp/pub-wt"
        git -C "$root" worktree add -q --detach "$rel_pub_wt" "$merged_sha" || die "cannot create detached checkout of $merged_sha for publish"
        (cd "$rel_pub_wt" && bash "$rel_pub_wt/tools/release.sh" publish "$tag" --commit "$merged_sha" --verified-tree "$verified_tree" --yes) >"$pub_log" 2>&1 || pub_rc=$?
        git -C "$root" worktree remove --force "$rel_pub_wt" >/dev/null 2>&1 || true
        rel_pub_wt=""
    fi
    if ((pub_rc != 0)); then
        ui_step_fail "[7/$tot] publish" "publish failed"
        cat "$pub_log" >&2
        die "tools/release.sh publish $tag failed"
    fi
    ui_step_done "[7/$tot] publish" "published $tag at ${merged_sha:0:7}"

    # Step 8: Cleanup (remote branch, worktree, fast-forward home checkout) & post-publish wiki hand-off
    ui_step_start "[8/$tot] cleanup" "cleaning release branch/worktree and syncing home..."
    git -C "$root" push -q origin --delete "$branch" >/dev/null 2>&1 || true
    if [[ -n $wt && -d $wt ]]; then
        if [[ -z $(git -C "$wt" status --porcelain 2>/dev/null || echo dirty) ]]; then
            git -C "$root" worktree remove "$wt" >/dev/null 2>&1 || true
        fi
    fi
    git -C "$root" branch -D "$branch" >/dev/null 2>&1 || true
    local cur_branch
    cur_branch=$(git -C "$root" branch --show-current 2>/dev/null || true)
    if [[ $cur_branch == "$base_branch" && -z $(git -C "$root" status --porcelain 2>/dev/null) ]]; then
        git -C "$root" merge --ff-only -q "origin/$base_branch" 2>/dev/null || true
    fi
    ui_step_done "[8/$tot] cleanup" "cleaned $branch and fast-forwarded $base_branch"

    echo "codeo release: published $tag at $merged_sha (PR #$pr_num)"
    if ((!skip_docs)) && [[ $wiki_publish == true ]]; then
        if [[ -n ${CODEO_RELEASE_WIKI_CMD:-} ]]; then
            warn_override CODEO_RELEASE_WIKI_CMD "$CODEO_RELEASE_WIKI_CMD"
            (cd "$root" && "$CODEO_RELEASE_WIKI_CMD") || echo "codeo release: note: post-publish wiki step exited non-zero; run /codeo:docs wiki to retry" >&2
        else
            echo "codeo release: wiki refresh: run /codeo:docs wiki from your home checkout to review and publish updated wiki pages"
        fi
    fi
    echo "codeo release: next steps on each host:"
    echo "  codeo update"
    if [[ $pins_summary == "refreshed and committed" ]]; then
        echo "  (Dockerfiles updated — rebuild dev containers with: codeo home --rebuild)"
    fi
    ui_done_summary "$((SECONDS - t0))"
}

main "$@"
