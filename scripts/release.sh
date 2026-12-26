#!/usr/bin/env bash
# End-to-end host-side release runner for kbajpai/codeo — invoked by both `codeo release` and `/codeo:release`.
# Runs all pre-approval checks (version confirmation, pins refresh/check, docs/man check, release prepare,
# PR creation, full codeo gate --no-merge validation) with zero mutation to main, tags, GitHub Releases, or
# the GitHub Wiki, then pauses once for explicit engineer approval before merging, publishing, verifying,
# cleaning up, and handing off post-publish wiki refresh and host updates.
#
#   release.sh [vX.Y.Z] [--dry-run] [--date YYYY-MM-DD] [--skip-pins] [--skip-docs] [--preview]
#   release.sh -h | --help
#
# Exit codes: 0 done (or clean --dry-run / --preview / inside-container preview), 1 refusal or failure, 2 usage error, 3 ref moved during run.
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
plugin_root=$(cd "$script_dir/.." && pwd)
# shellcheck source=../lib/env.sh
source "$plugin_root/lib/env.sh"
# shellcheck source=../lib/version.sh
source "$plugin_root/lib/version.sh"
# shellcheck source=../lib/ui.sh
source "$plugin_root/lib/ui.sh"

version_re='^v[0-9]+\.[0-9]+\.[0-9]+$'
date_re='^[0-9]{4}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$'

rel_tmp=""
rel_cleanup() {
    ui_cleanup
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

usage_text() {
    cat <<'USAGE'
usage: codeo release [vX.Y.Z] [--dry-run] [--date YYYY-MM-DD] [--skip-pins] [--skip-docs] [--preview]
       codeo release -h | --help

  vX.Y.Z        target release tag (when omitted, suggested from changelog.d/*.md and confirmed)
  --dry-run     run all pre-approval checks and print the release summary without prompting or mutating main/tags/releases/wiki
  --date DATE   release date for CHANGELOG.md (YYYY-MM-DD, default today UTC)
  --skip-pins   skip tools/pins.sh refresh and check
  --skip-docs   skip pre-prepare docs/man checks and post-publish wiki refresh hand-off
  --preview     read-only preview of pending changelog.d/ fragments, suggested version, and host command

Environment:
  CODEO_PROGRESS                 0 disables stderr progress; 1 prints plain step lines on non-TTY
  NO_COLOR                       non-empty disables ANSI colour and cursor escapes
  CODEO_RELEASE_CONFIRM          set to 1 in tests to read [y/N] confirmation prompts without a TTY
  CODEO_DOCKERENV                override /.dockerenv container marker path (tests)
  CODEO_CONTAINERENV             override /run/.containerenv container marker path (tests)
  CODEO_SANDBOX_MARK             override ~/.codeo-sandbox marker path (tests)
  CODEO_RELEASE_GATE_CMD         override gate.sh command (tests)
  CODEO_RELEASE_PINS_CMD         override tools/pins.sh command (tests)
  CODEO_RELEASE_TOOL_CMD         override tools/release.sh command (tests)
  CODEO_RELEASE_DOCS_CHECK_CMD   override pre-prepare docs/man check command (tests)
  CODEO_RELEASE_WIKI_CMD         override post-publish wiki hook command (tests)

Exit codes: 0 done, 1 refusal or failure, 2 usage error, 3 ref moved during run.
USAGE
}

usage_error() {
    echo "codeo release: $*" >&2
    echo "usage: codeo release [vX.Y.Z] [--dry-run] [--date YYYY-MM-DD] [--skip-pins] [--skip-docs] [--preview]" >&2
    echo "Try 'codeo release --help' for more information." >&2
    exit 2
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
    if command -v sha256sum >/dev/null 2>&1; then
        (cd "$dir" && sha256sum -c SHA256SUMS >/dev/null)
    elif command -v shasum >/dev/null 2>&1; then
        (cd "$dir" && shasum -a 256 -c SHA256SUMS >/dev/null) # gnu-free: ok
    else
        die "neither sha256sum nor shasum is installed"
    fi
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
    local cur=$1 body=$2 major minor patch bump=patch
    IFS='.' read -r major minor patch <<<"$cur"
    if grep -qE '(^|[[:space:]])(BREAKING CHANGE|Breaking:|breaking change)' <<<"$body"; then
        bump=major
        major=$((major + 1))
        minor=0
        patch=0
    elif grep -qE '(^- (Added|Feature|New)|^### Added|feat(\(|:))' <<<"$body"; then
        bump=minor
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

# find_open_release_pr <owner> <repo> <want-tag-or-empty>: prints "<number>\t<head_ref>\t<head_sha>\t<html_url>" or empty.
find_open_release_pr() {
    local owner=$1 repo=$2 want_tag=$3 json
    json=$(gh api -X GET "repos/$owner/$repo/pulls" -f state=open -f per_page=50 2>/dev/null) || return 1
    if [[ -n $want_tag ]]; then
        jq -r --arg ref "release/$want_tag" \
            '[.[] | select(.head.ref == $ref)][0] | if . == null then empty else [(.number|tostring), .head.ref, .head.sha, .html_url] | @tsv end' \
            <<<"$json"
    else
        jq -r \
            '[.[] | select(.head.ref | startswith("release/v"))][0] | if . == null then empty else [(.number|tostring), .head.ref, .head.sha, .html_url] | @tsv end' \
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

# extract_changelog_section <tag> <changelog-file>
extract_changelog_section() {
    local ver=${1#v} file=$2
    awk -v v="$ver" '
        $0 ~ ("^## \\[" v "\\]") { on = 1; next }
        on && /^## \[/ { exit }
        on { print }
    ' "$file" | sed -e '1{/^[[:space:]]*$/d;}'
}

confirm_interactive() {
    local prompt=$1 reply=""
    if [[ ! -t 0 && ${CODEO_RELEASE_CONFIRM:-0} != 1 ]]; then
        die "cannot prompt for approval without an interactive terminal (pass --dry-run to validate non-interactively)"
    fi
    printf '%s' "$prompt" >&2
    IFS= read -r reply || reply=""
    printf '%s' "$reply"
}

main() {
    local want_tag="" dry_run=0 skip_pins=0 skip_docs=0 preview=0 custom_date=0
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
                usage_error "--yes is not accepted; final release approval is always interactive (use --dry-run for non-interactive validation)"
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

    [[ -n ${CODEO_PROJECT_ROOT:-} ]] || die "not inside a git repository"
    local root=$CODEO_PROJECT_ROOT
    check_codeo_repo "$root"

    local owner repo_name base_branch wiki_publish
    owner=$(codeo_cfg_required .repo.owner)
    repo_name=$(codeo_cfg_required .repo.name)
    base_branch=$(codeo_cfg '.baseBranch // "main"')
    wiki_publish=$(codeo_cfg '.wiki.publish // false')

    local flag_str=""
    ((!dry_run)) || flag_str+=" --dry-run"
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

    # Non-TTY refusal before mutating anything (unless --dry-run or test CODEO_RELEASE_CONFIRM=1).
    if (( ! dry_run )) && [[ ! -t 0 && ${CODEO_RELEASE_CONFIRM:-0} != 1 ]]; then
        die "interactive terminal required for release confirmation (use --dry-run to validate without publishing)"
    fi

    local t0=$SECONDS tot=8
    ((!dry_run)) || tot=6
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
    local cur_ver base_sha
    cur_ver=$(read_current_version "$root" "$base_branch")
    base_sha=$(git -C "$root" rev-parse "origin/$base_branch")
    ui_step_done "[1/$tot] preflight" "codeo v$cur_ver on $base_branch@${base_sha:0:7}"

    # Step 2: Version selection & resumability check
    ui_step_start "[2/$tot] version" "checking open release PRs and changelog.d/..."
    local open_pr="" pr_num="" pr_ref="" pr_head="" pr_url="" tag="" resumed=0
    open_pr=$(find_open_release_pr "$owner" "$repo_name" "$want_tag") || open_pr=""
    if [[ -n $open_pr ]]; then
        IFS=$'\t' read -r pr_num pr_ref pr_head pr_url <<<"$open_pr"
        tag=${pr_ref#release/}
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
        # Ensure target > current and tag absent locally & on origin
        [[ $(codeo_version_cmp "${tag#v}" "$cur_ver") == 1 ]] || die "$tag is not higher than current version v$cur_ver"
        if git -C "$root" rev-parse -q --verify "refs/tags/$tag" >/dev/null 2>&1; then
            die "local tag $tag already exists"
        fi
        if [[ -n $(git -C "$root" ls-remote --tags origin "refs/tags/$tag" 2>/dev/null) ]]; then
            die "tag $tag already exists on origin"
        fi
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
        # Create or reuse clean release worktree
        if [[ -z $wt ]]; then
            local parent_dir
            parent_dir=$(cd "$root/.." && pwd -P)
            wt="$parent_dir/codeo-release-$tag"
            if [[ -e $wt ]]; then
                die "release worktree path $wt already exists; remove it or resume its branch"
            fi
            if git -C "$root" show-ref --verify --quiet "refs/heads/$branch"; then
                git -C "$root" branch -D "$branch" >/dev/null 2>&1 || die "local branch $branch already exists and could not be replaced"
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
                (cd "$wt" && bash -c "$CODEO_RELEASE_PINS_CMD refresh && $CODEO_RELEASE_PINS_CMD check") >"$pins_log" 2>&1 || pins_rc=$?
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
                (cd "$wt" && bash -c "$CODEO_RELEASE_DOCS_CHECK_CMD") >"$docs_log" 2>&1 || docs_rc=$?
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
            (cd "$wt" && bash -c "$CODEO_RELEASE_TOOL_CMD prepare \"\$1\" --date \"\$2\"" _ "$tag" "$rel_date") >"$prep_log" 2>&1 || prep_rc=$?
        else
            (cd "$wt" && bash "$wt/tools/release.sh" prepare "$tag" --date "$rel_date") >"$prep_log" 2>&1 || prep_rc=$?
        fi
        if ((prep_rc != 0)); then
            ui_step_fail "[4/$tot] prepare" "prepare failed"
            cat "$prep_log" >&2
            die "tools/release.sh prepare $tag failed"
        fi
        check_sums "$wt" || die "SHA256SUMS verification failed after prepare"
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
                extract_changelog_section "$tag" "$wt/CHANGELOG.md"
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

    # Step 5: Full gate validation (--no-merge) & verified trial-merge tree
    ui_step_start "[5/$tot] gate" "running full gate validation..."
    local gate_log=$rel_tmp/gate.log verified_tree=""
    if ((dry_run && !resumed)); then
        # Dry-run without an open PR: validate clean merge-tree and local checks without pushing a PR.
        verified_tree=$(git -C "$wt" merge-tree --write-tree "origin/$base_branch" HEAD 2>/dev/null | head -n 1) ||
            die "trial merge of $branch into origin/$base_branch conflicted"
        if [[ -n ${CODEO_RELEASE_GATE_CMD:-} ]]; then
            (cd "$wt" && bash -c "$CODEO_RELEASE_GATE_CMD run 0 --dry-run") >"$gate_log" 2>&1 || {
                ui_step_fail "[5/$tot] gate" "gate validation failed"
                cat "$gate_log" >&2
                die "gate validation failed during --dry-run"
            }
        fi
        ui_step_done "[5/$tot] gate" "dry-run validated (tree ${verified_tree:0:12})"
    else
        local gate_flag="--no-merge" gate_rc=0
        ((!dry_run)) || gate_flag="--dry-run"
        if [[ -n ${CODEO_RELEASE_GATE_CMD:-} ]]; then
            (cd "$root" && bash -c "$CODEO_RELEASE_GATE_CMD run \"\$1\" \"\$2\"" _ "$pr_num" "$gate_flag") >"$gate_log" 2>&1 || gate_rc=$?
        else
            (cd "$root" && bash "$plugin_root/scripts/gate.sh" run "$pr_num" "$gate_flag") >"$gate_log" 2>&1 || gate_rc=$?
        fi
        if ((gate_rc != 0)); then
            ui_step_fail "[5/$tot] gate" "gate validation failed for PR #$pr_num"
            cat "$gate_log" >&2
            die "codeo gate failed for PR #$pr_num ($pr_url); fix and re-run 'codeo release $tag' to resume"
        fi
        git -C "$root" fetch -q origin "$base_branch" "$branch" || die "cannot re-fetch origin after gate"
        local post_base post_head
        post_base=$(git -C "$root" rev-parse "origin/$base_branch")
        post_head=$(git -C "$root" rev-parse "origin/$branch")
        if [[ $post_base != "$base_sha" ]]; then
            ui_step_fail "[5/$tot] gate" "origin/$base_branch moved during gate"
            echo "codeo release: origin/$base_branch moved from ${base_sha:0:7} to ${post_base:0:7} during gate validation; re-run 'codeo release $tag'" >&2
            exit 3
        fi
        if [[ $post_head != "$pr_head" ]]; then
            ui_step_fail "[5/$tot] gate" "origin/$branch moved during gate"
            echo "codeo release: origin/$branch moved from ${pr_head:0:7} to ${post_head:0:7} during gate validation; re-run 'codeo release $tag'" >&2
            exit 3
        fi
        verified_tree=$(git -C "$root" merge-tree --write-tree "$base_sha" "$pr_head" 2>/dev/null | head -n 1) ||
            die "trial merge tree computation failed after gate"
        ui_step_done "[5/$tot] gate" "PR #$pr_num passed ($gate_flag, tree ${verified_tree:0:12})"
    fi

    # Step 6: Release summary & single final engineer approval gate
    local sums_text notes_text
    if [[ -n $wt && -f $wt/SHA256SUMS ]]; then
        sums_text=$(cat "$wt/SHA256SUMS")
        notes_text=$(extract_changelog_section "$tag" "$wt/CHANGELOG.md")
    else
        sums_text=$(git -C "$root" show "origin/$branch:SHA256SUMS" 2>/dev/null || true)
        notes_text=$(git -C "$root" show "origin/$branch:CHANGELOG.md" 2>/dev/null | awk -v v="${tag#v}" '$0 ~ ("^## \\[" v "\\]") { on=1; next } on && /^## \[/ { exit } on { print }')
    fi

    ui_spin_stop
    echo ""
    echo "=== Release Summary: $tag ==="
    echo "PR:       ${pr_url:-(dry-run local worktree $wt)}"
    echo "Base:     $base_branch @ ${base_sha:0:12}"
    echo "Head:     $branch @ ${pr_head:0:12}"
    echo "Tree:     $verified_tree"
    echo "Pins:     $pins_summary"
    echo "Docs:     $( ((skip_docs)) && echo skipped || echo checked )"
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
    git -C "$root" fetch -q origin "$base_branch" "$branch" || die "cannot fetch origin before merge"
    local cur_base cur_head
    cur_base=$(git -C "$root" rev-parse "origin/$base_branch")
    cur_head=$(git -C "$root" rev-parse "origin/$branch")
    if [[ $cur_base != "$base_sha" ]]; then
        ui_step_fail "[6/$tot] merge" "origin/$base_branch moved"
        echo "codeo release: origin/$base_branch moved from ${base_sha:0:7} to ${cur_base:0:7} since gate validation; re-run 'codeo release $tag'" >&2
        exit 3
    fi
    if [[ $cur_head != "$pr_head" ]]; then
        ui_step_fail "[6/$tot] merge" "origin/$branch moved"
        echo "codeo release: origin/$branch moved from ${pr_head:0:7} to ${cur_head:0:7} since gate validation; re-run 'codeo release $tag'" >&2
        exit 3
    fi

    local eff_gate_mode=""
    if [[ -n ${CODEO_RELEASE_GATE_CMD:-} ]]; then
        eff_gate_mode=$(cd "$root" && bash -c "$CODEO_RELEASE_GATE_CMD settings" 2>/dev/null | sed -n 's/^mode=//p' | head -n 1) || eff_gate_mode=""
    else
        eff_gate_mode=$(cd "$root" && bash "$plugin_root/scripts/gate.sh" settings 2>/dev/null | sed -n 's/^mode=//p' | head -n 1) || eff_gate_mode=""
    fi
    if [[ $eff_gate_mode == local ]]; then
        gh api -X POST "repos/$owner/$repo_name/statuses/$pr_head" \
            -f state=success \
            -f context="codeo/gate" \
            -f description="release $tag approved and validated" >/dev/null ||
            die "could not post codeo/gate success status on ${pr_head:0:12}; nothing merged"
    fi
    gh api -X PUT "repos/$owner/$repo_name/pulls/$pr_num/merge" \
        -f merge_method=squash \
        -f "sha=$pr_head" \
        -f "commit_title=release $tag (#$pr_num)" >/dev/null ||
        die "could not merge PR #$pr_num; check PR state at $pr_url"
    git -C "$root" fetch -q origin "$base_branch" || die "cannot fetch origin/$base_branch after merge"
    local merged_sha merged_tree
    merged_sha=$(git -C "$root" rev-parse "origin/$base_branch")
    merged_tree=$(git -C "$root" rev-parse "$merged_sha^{tree}")
    [[ $merged_tree == "$verified_tree" ]] ||
        die "merged commit ${merged_sha:0:12} tree ($merged_tree) differs from gated tree ($verified_tree); aborting publish"
    ui_step_done "[6/$tot] merge" "merged PR #$pr_num at ${merged_sha:0:7}"

    # Step 7: Tag, publish GitHub Release, and verify assets via tools/release.sh publish
    ui_step_start "[7/$tot] publish" "publishing $tag and verifying assets..."
    local pub_log=$rel_tmp/publish.log pub_rc=0
    if [[ -n ${CODEO_RELEASE_TOOL_CMD:-} ]]; then
        (cd "$root" && bash -c "$CODEO_RELEASE_TOOL_CMD publish \"\$1\" --commit \"\$2\" --verified-tree \"\$3\" --yes" _ "$tag" "$merged_sha" "$verified_tree") >"$pub_log" 2>&1 || pub_rc=$?
    else
        (cd "$root" && bash "$root/tools/release.sh" publish "$tag" --commit "$merged_sha" --verified-tree "$verified_tree" --yes) >"$pub_log" 2>&1 || pub_rc=$?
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
            (cd "$root" && bash -c "$CODEO_RELEASE_WIKI_CMD") || echo "codeo release: note: post-publish wiki step exited non-zero; run /codeo:docs wiki to retry" >&2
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
