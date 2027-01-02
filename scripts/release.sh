#!/usr/bin/env bash
# End-to-end host-side release runner for kbajpai/codeo — invoked by both `codeo release` and `/codeo:release`.
# Runs all pre-approval checks (version confirmation, pins refresh/check, docs/man check, release prepare,
# PR creation, full codeo gate --no-merge validation) with zero mutation to main, tags, GitHub Releases, or
# the GitHub Wiki, then pauses once for explicit interactive engineer approval before merging, publishing,
# verifying, pinning plugin.sha via a gated follow-up PR, cleaning up, and handing off post-publish wiki
# refresh and host updates. Re-running after a failed pin completes the pin without republishing.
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
# shellcheck source=../lib/time.sh
source "$plugin_root/lib/time.sh"
# shellcheck source=../lib/gate-user.sh
source "$plugin_root/lib/gate-user.sh"
# shellcheck source=../lib/gate-app.sh
source "$plugin_root/lib/gate-app.sh"

version_re='^v[0-9]+\.[0-9]+\.[0-9]+$'
date_re='^[0-9]{4}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$'
sha40_re='^[0-9a-f]{40}$'

rel_tmp=""
rel_pub_wt=""
rel_pin_wt=""
rel_repo_root=""
_rel_watch_pid=""
_rel_watch_owner=""
_rel_step_t=0
rel_dry_test_watch_stop() {
    if [[ -n $_rel_watch_pid ]]; then
        [[ "${BASH_SUBSHELL:-0}" == "${_rel_watch_owner:-0}" ]] || return 0
        kill -STOP "$_rel_watch_pid" 2>/dev/null || true
        _codeo_kill_tree KILL "$_rel_watch_pid"
        wait "$_rel_watch_pid" >/dev/null 2>&1 || true
        _rel_watch_pid=""
        _rel_watch_owner=""
        if ui_is_tty; then
            if ui_use_color; then
                ui_cursor_show
                printf '\r\033[K' >&2 2>/dev/null || true
            else
                printf '\r%96s\r' '' >&2 2>/dev/null || true
            fi
        fi
    fi
    ui_cursor_show
}
rel_cleanup() {
    rel_dry_test_watch_stop
    ui_cleanup
    if [[ -n $rel_pub_wt && -n $rel_repo_root ]]; then
        git -C "$rel_repo_root" worktree remove --force "$rel_pub_wt" >/dev/null 2>&1 || true
        rel_pub_wt=""
    fi
    if [[ -n $rel_pin_wt && -n $rel_repo_root ]]; then
        git -C "$rel_repo_root" worktree remove --force "$rel_pin_wt" >/dev/null 2>&1 || true
        rel_pin_wt=""
    fi
    [[ -z $rel_tmp ]] || rm -rf "$rel_tmp"
    rel_tmp=""
}
trap 'rel_cleanup' EXIT
trap 'rel_cleanup; exit 130' INT
trap 'rel_cleanup; exit 143' TERM

rel_progress_enabled() {
    [[ ${CODEO_PROGRESS:-} != 0 ]]
}

rel_step_start() {
    _rel_step_t=$SECONDS
    ui_step_start "$1" "$2" 1
}

rel_step_done() {
    ui_step_done "$1" "$2" 1
}

rel_step_fail() {
    ui_step_fail "$1" "$2" 1
}

# rel_substep_status <tag> <msg> <offset>: show a sub-step while running inside a step (TTY live spinner
# with elapsed offset, or plain stderr line off-TTY when progress is enabled; silent when CODEO_PROGRESS=0).
rel_substep_status() {
    local tag=$1 msg=$2 offset=${3:-0}
    ui_spin_stop
    rel_progress_enabled || return 0
    if ui_is_tty; then
        ui_spin_start "$tag  $msg" "$offset"
    else
        printf '  %s  %s\n' "$tag" "$msg" >&2 2>/dev/null || true
    fi
}

# rel_parse_test_progress <log>: prints "done<TAB>total<TAB>failed<TAB>last<TAB>first_fail" from tests/run.sh
# CODEO_TEST_PROGRESS=1 lines ("[k/N] <name> (ok|FAIL) (<secs>s)").
rel_parse_test_progress() {
    local f=$1
    if [[ ! -r $f ]]; then
        printf '0\t0\t0\t\t\n'
        return 0
    fi
    awk '
        /^\[[0-9]+\/[0-9]+\] [^ ]+ (ok|FAIL) \(/ {
            s = $1
            gsub(/^\[|\]$/, "", s)
            split(s, a, "/")
            d = a[1] + 0
            t = a[2] + 0
            if (d > done) done = d
            if (t > total) total = t
            last = $2
            if ($3 == "FAIL") {
                failed++
                if (first_fail == "") first_fail = $2
            }
        }
        END { printf "%d\t%d\t%d\t%s\t%s\n", done + 0, total + 0, failed + 0, last, first_fail }
    ' "$f" 2>/dev/null || printf '0\t0\t0\t\t\n'
}

# rel_dry_test_watch_start <test_log> <tag> <elapsed_offset>: TTY live spinner showing completed/total test
# file counts and elapsed time while dry-run tests run. Only runs when stderr is a progress-enabled TTY.
rel_dry_test_watch_start() {
    local tlog=$1 tag=$2 offset=${3:-0}
    if [[ -n $_rel_watch_pid && "${BASH_SUBSHELL:-0}" != "${_rel_watch_owner:-0}" ]]; then
        return 0
    fi
    rel_dry_test_watch_stop
    ui_is_tty || return 0
    local tick use_utf8=0 use_color=0
    tick=$(ui_tick_interval)
    ui_is_utf8 && use_utf8=1
    ui_use_color && use_color=1
    ui_cursor_hide
    (
        sp=""
        trap '[ -z "$sp" ] || kill "$sp" 2>/dev/null || true; exit 0' INT TERM HUP
        local i=0 start_s=$SECONDS elapsed ef f line rr
        local d=0 t=0 fl=0 last="" ff="" fail_noted=0
        while :; do
            elapsed=$((offset + SECONDS - start_s))
            ef=$(ui_fmt_secs "$elapsed")
            IFS=$'\t' read -r d t fl last ff <<<"$(rel_parse_test_progress "$tlog")"
            if ((fl > 0 && fail_noted == 0)); then
                fail_noted=1
                ui_notice warn "$tag  first failure: $ff ($d/$t, $ef)"
            fi
            if ((t > 0)); then
                line="tests $d/$t ($fl failed)"
                [[ -z $last ]] || line+=" · last: $last"
            else
                line="running test suite..."
            fi
            if [[ $use_utf8 == 1 ]]; then
                case $((i % 4)) in
                    0) f='◰' ;;
                    1) f='◳' ;;
                    2) f='◲' ;;
                    *) f='◱' ;;
                esac
            else
                case $((i % 4)) in
                    0) f='-' ;;
                    1) f='\' ;;
                    2) f='|' ;;
                    *) f='/' ;;
                esac
            fi
            if [[ $use_color == 1 ]]; then
                printf '\r  \033[36m%s\033[0m %s  %s (%s)\033[K' "$f" "$tag" "$line" "$ef" >&2 2>/dev/null || exit 0
            else
                printf '\r  %s %s  %-64s (%s)   ' "$f" "$tag" "$line" "$ef" >&2 2>/dev/null || exit 0
            fi
            rr=0
            if [[ ${BASH_VERSINFO[0]:-0} -ge 4 ]]; then
                read -r -t "$tick" _ 2>/dev/null <> <(:) || rr=$?
            fi
            if ((rr <= 128)); then
                command -v sleep >/dev/null 2>&1 || exit 0
                sleep "$tick" &
                sp=$!
                wait "$sp" || exit 0
                sp=""
            fi
            i=$((i + 1))
        done
    ) </dev/null &
    _rel_watch_pid=$!
    _rel_watch_owner=${BASH_SUBSHELL:-0}
}

# rel_parse_gate_progress <log>: prints the latest non-empty status line from a gate log (stripping a
# leading "codeo gate: " prefix and normalizing repeated spaces), or empty when none has arrived yet.
rel_parse_gate_progress() {
    local f=$1
    [[ -r $f ]] || return 0
    awk '
        {
            line = $0
            sub(/^[[:space:]]+/, "", line)
            sub(/[[:space:]]+$/, "", line)
            if (line == "") next
            sub(/^codeo gate:[[:space:]]*/, "", line)
            if (line ~ /^\|/) next
            gsub(/[[:space:]]+/, " ", line)
            last = line
        }
        END { if (last != "") print last }
    ' "$f" 2>/dev/null || true
}

# rel_gate_watch_start <gate_log> <tag> <base_msg> <elapsed_offset>: TTY live spinner showing the latest
# gate progress line and live 1s-ticking elapsed time while gate.sh (or a stub gate) runs with clean log
# capture. Only runs when stderr is a progress-enabled TTY.
rel_gate_watch_start() {
    local glog=$1 tag=$2 base_msg=$3 offset=${4:-0}
    if [[ -n $_rel_watch_pid && "${BASH_SUBSHELL:-0}" != "${_rel_watch_owner:-0}" ]]; then
        return 0
    fi
    rel_dry_test_watch_stop
    ui_is_tty || return 0
    local tick use_utf8=0 use_color=0
    tick=$(ui_tick_interval)
    ui_is_utf8 && use_utf8=1
    ui_use_color && use_color=1
    ui_cursor_hide
    (
        sp=""
        trap '[ -z "$sp" ] || kill "$sp" 2>/dev/null || true; exit 0' INT TERM HUP
        local i=0 start_s=$SECONDS elapsed ef f status line rr
        while :; do
            elapsed=$((offset + SECONDS - start_s))
            ef=$(ui_fmt_secs "$elapsed")
            status=$(rel_parse_gate_progress "$glog")
            line=${status:-$base_msg}
            if [[ $use_utf8 == 1 ]]; then
                case $((i % 4)) in
                    0) f='◰' ;;
                    1) f='◳' ;;
                    2) f='◲' ;;
                    *) f='◱' ;;
                esac
            else
                case $((i % 4)) in
                    0) f='-' ;;
                    1) f='\' ;;
                    2) f='|' ;;
                    *) f='/' ;;
                esac
            fi
            if [[ $use_color == 1 ]]; then
                printf '\r  \033[36m%s\033[0m %s  %s (%s)\033[K' "$f" "$tag" "$line" "$ef" >&2 2>/dev/null || exit 0
            else
                printf '\r  %s %s  %-64s (%s)   ' "$f" "$tag" "$line" "$ef" >&2 2>/dev/null || exit 0
            fi
            rr=0
            if [[ ${BASH_VERSINFO[0]:-0} -ge 4 ]]; then
                read -r -t "$tick" _ 2>/dev/null <> <(:) || rr=$?
            fi
            if ((rr <= 128)); then
                command -v sleep >/dev/null 2>&1 || exit 0
                sleep "$tick" &
                sp=$!
                wait "$sp" || exit 0
                sp=""
            fi
            i=$((i + 1))
        done
    ) </dev/null &
    _rel_watch_pid=$!
    _rel_watch_owner=${BASH_SUBSHELL:-0}
}

# rel_run_gate_cmd <dir> <log_file> <tag> <base_msg> <cmd...>: runs a gate command capturing clean output
# into <log_file>. On TTY (CODEO_PROGRESS != 0), runs the gate in the foreground (preserving default
# SIGINT/SIGQUIT) while the progress watcher animates live elapsed + latest-progress in the background;
# off-TTY streams via tee; under CODEO_PROGRESS=0 stays silent and prints <log_file> only on non-zero
# exit. Returns the gate command's exit status.
rel_run_gate_cmd() {
    local dir=$1 glog=$2 tag=$3 base_msg=$4 rc=0
    shift 4
    : >"$glog"
    if ! rel_progress_enabled; then
        ui_spin_stop
        (cd "$dir" && CODEO_PROGRESS=0 "$@") >"$glog" 2>&1 || rc=$?
        ((rc == 0)) || cat "$glog" >&2
        return "$rc"
    fi
    if ui_is_tty; then
        ui_spin_stop
        rel_gate_watch_start "$glog" "$tag" "$base_msg" "$((SECONDS - _rel_step_t))"
        (cd "$dir" && "$@") >"$glog" 2>&1 || rc=$?
        rel_dry_test_watch_stop
        ((rc == 0)) || cat "$glog" >&2
        return "$rc"
    fi
    set +e
    (cd "$dir" && "$@") 2>&1 | tee "$glog" >&2
    rc=${PIPESTATUS[0]}
    set -e
    return "$rc"
}

die() {
    rel_dry_test_watch_stop
    if [[ -n ${_ui_step_tag:-} ]]; then
        rel_step_fail "$_ui_step_tag" "$*"
    else
        ui_spin_stop
    fi
    echo "codeo release: $*" >&2
    exit 1
}

die_moved() {
    rel_dry_test_watch_stop
    if [[ -n ${_ui_step_tag:-} ]]; then
        rel_step_fail "$_ui_step_tag" "$*"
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
  CODEO_PROGRESS  0 disables stderr progress; default shows TTY spinners or plain step lines off-TTY (1 explicit)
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

# resolve_origin_tag_sha <root> <tag>: prints the 40-char commit SHA of refs/tags/<tag> on origin
# (peeling annotated tags). Returns 0 when found, 2 when absent, 1 when origin cannot be reached.
resolve_origin_tag_sha() {
    local root=$1 tag=$2 out="" line="" peeled="" plain="" sha=""
    out=$(GIT_TERMINAL_PROMPT=0 git -C "$root" ls-remote --tags origin "refs/tags/$tag" "refs/tags/$tag^{}" 2>/dev/null) || return 1
    while IFS= read -r line; do
        case ${line#*[[:space:]]} in
            "refs/tags/$tag^{}") peeled=${line%%[[:space:]]*} ;;
            "refs/tags/$tag") plain=${line%%[[:space:]]*} ;;
        esac
    done <<<"$out"
    sha=${peeled:-$plain}
    [[ $sha =~ $sha40_re ]] || return 2
    printf '%s\n' "$sha"
}

# read_base_plugin_pin <root> <base>: sets PIN_BASE_REF and PIN_BASE_SHA from origin/<base>:.codeo/config.json.
# Returns 1 when origin/<base>:.codeo/config.json cannot be read or is not a JSON object.
read_base_plugin_pin() {
    local root=$1 base=$2 cfg=""
    PIN_BASE_REF=""
    PIN_BASE_SHA=""
    cfg=$(git -C "$root" show "origin/$base:.codeo/config.json" 2>/dev/null) || return 1
    jq -e 'type == "object"' >/dev/null 2>&1 <<<"$cfg" || return 1
    PIN_BASE_REF=$(jq -r '.plugin.ref // ""' <<<"$cfg" 2>/dev/null) || return 1
    PIN_BASE_SHA=$(jq -r '.plugin.sha // ""' <<<"$cfg" 2>/dev/null) || return 1
}

# check_pending_pin <root> <base> <want_tag>: returns 0 (setting PENDING_PIN_TAG and PENDING_PIN_SHA) when
# origin/<base>:.codeo/config.json pins plugin.ref to a tag already published on origin whose commit SHA does not
# match plugin.sha (missing or mismatched), and want_tag is empty or equals that tag.
# Returns 2 when no pending pin applies, or 1 if origin cannot be reached.
check_pending_pin() {
    local root=$1 base=$2 want_tag=$3 tag_sha="" rc=0
    PENDING_PIN_TAG=""
    PENDING_PIN_SHA=""
    read_base_plugin_pin "$root" "$base" || return 2
    [[ $PIN_BASE_REF =~ $version_re ]] || return 2
    [[ -z $want_tag || $want_tag == "$PIN_BASE_REF" ]] || return 2
    tag_sha=$(resolve_origin_tag_sha "$root" "$PIN_BASE_REF") || rc=$?
    case $rc in
        0) ;;
        2) return 2 ;;
        *) return 1 ;;
    esac
    [[ $PIN_BASE_SHA != "$tag_sha" ]] || return 2
    PENDING_PIN_TAG=$PIN_BASE_REF
    PENDING_PIN_SHA=$tag_sha
    return 0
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
    local cur frags f body all_bodies="" sug sug_tag sug_bump target_tag pin_rc=0
    check_pending_pin "$root" "$base" "$want_tag" || pin_rc=$?
    if ((pin_rc == 0)); then
        if ((is_cont)); then
            echo "codeo release: running inside a dev container or sandbox — previewing pending release without mutating the repository"
        fi
        echo "codeo release: tag $PENDING_PIN_TAG is published at $PENDING_PIN_SHA, but plugin.sha on $base is not pinned"
        echo "codeo release: run on the host to complete the plugin.sha pin:"
        echo "  codeo release $PENDING_PIN_TAG${flags:+ $flags}"
        return 0
    fi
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

# find_open_pin_pr <owner> <repo> <base> <tag>:
# prints "<number>\t<head_ref>\t<head_sha>\t<html_url>" or empty; fails non-zero if gh api fails.
find_open_pin_pr() {
    local owner=$1 repo=$2 base=$3 tag=$4 json full_repo="$1/$2"
    json=$(gh api -X GET "repos/$owner/$repo/pulls" -f state=open -f base="$base" -f per_page=50 2>/dev/null) || return 1
    jq -r --arg ref "chore/pin-sha-$tag" --arg base "$base" --arg full "$full_repo" \
        '[.[] | select(.base.ref == $base and (.head.repo.full_name // "") == $full and .head.ref == $ref)][0]
         | if . == null then empty else [(.number|tostring), .head.ref, .head.sha, .html_url] | @tsv end' \
        <<<"$json"
}

rel_app_id=""

# read_gate_app_id <root> <base>: prints gate.appId from origin/<base>:.codeo/config.json (empty when unset),
# or dies if present and not a positive integer.
read_gate_app_id() {
    local root=$1 base=$2 raw="" cfg=$rel_tmp/app-base-config.json
    git -C "$root" show "origin/$base:.codeo/config.json" >"$cfg" 2>/dev/null || { rm -f "$cfg"; return 0; }
    raw=$(jq -r 'if (.gate | type) == "object" and (.gate | has("appId")) and .gate.appId != null then
        if (.gate.appId | type) == "number" and (.gate.appId | floor) == .gate.appId and .gate.appId >= 1 then (.gate.appId | tostring)
        else "BAD" end
      else "" end' "$cfg" 2>/dev/null) || raw=BAD
    rm -f "$cfg"
    [[ $raw != BAD ]] || die "gate.appId in origin/$base:.codeo/config.json must be a positive integer"
    printf '%s' "$raw"
}

# init_release_gate_app <root> <owner/repo> <base> <eff_mode>: when eff_mode is local and gate.appId is set,
# validates the App private key and mints/verifies an installation access token upfront (fail closed, no
# operator fallback). When eff_mode != local or gate.appId is unset, resets App state and reads no key.
init_release_gate_app() {
    local root=$1 full_repo=$2 base=$3 mode=$4
    rel_app_id=""
    if [[ $mode != local ]]; then
        gate_app_reset
        return 0
    fi
    rel_app_id=$(read_gate_app_id "$root" "$base")
    if [[ -z $rel_app_id ]]; then
        gate_app_reset
        return 0
    fi
    if ! gate_app_init "$rel_app_id" "$full_repo" "$root"; then
        die "$GATE_APP_ERR; stopping before suites or merge (no status posted)"
    fi
}

# post_gate_status <owner/repo> <sha> <state> <description>: single place posting codeo/gate commit statuses.
post_gate_status() {
    local full_repo=$1 sha=$2 state=$3 desc=${4:0:140}
    if [[ -n ${rel_app_id:-} ]]; then
        if [[ ${_GATE_APP_ID:-} != "$rel_app_id" ]]; then
            echo "codeo release: GitHub App $rel_app_id token is not initialized (refusing operator fallback)" >&2
            return 1
        fi
        if ! gate_app_post_status "$full_repo" "$sha" "$state" "codeo/gate" "$desc"; then
            echo "codeo release: $GATE_APP_ERR" >&2
            return 1
        fi
        return 0
    fi
    gh api -X POST "repos/$full_repo/statuses/$sha" \
        -f "state=$state" \
        -f context="codeo/gate" \
        -f "description=$desc" >/dev/null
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
            post_gate_status "$status_repo" "$pr_head" pending "re-validation pending" 2>/dev/null || true
        fi
        die_moved "origin/$base moved from ${base_sha:0:7} to ${cur_base:0:7} $when; re-run 'codeo release $tag'"
    fi
    if [[ $cur_head != "$pr_head" ]]; then
        if [[ -n $status_repo && $mode == local ]]; then
            post_gate_status "$status_repo" "$pr_head" pending "re-validation pending" 2>/dev/null || true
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

# refuse_approved_merge <owner/repo> <head_sha> <gate_mode> [note]: dies with BYPASS_REFUSAL after a failed
# recheck_bypass. In local mode codeo/gate is pending or success by then, so it is replaced with error.
refuse_approved_merge() {
    local full_repo=$1 head=$2 mode=$3 note=${4:-}
    local refused=$BYPASS_REFUSAL desc="not merged: $GATE_BYPASS_REASON"
    if [[ $mode == local ]]; then
        post_gate_status "$full_repo" "$head" error "$desc" ||
            refused+="; could not post the codeo/gate error status on ${head:0:12}"
    fi
    [[ -z $note ]] || refused+="; $note"
    die "$refused"
}

# merge_release_pr <root> <owner> <repo> <base> <branch> <pr_num> <base_sha> <pr_head> <tag> <pr_url> <gate_mode>
#   <shown_bypass_user> [commit_title] [refusal_note]
# Sets global merged_sha on success. Retries up to 3 times on GitHub required-status propagation lag;
# exits 3 if head or base moves, exits 1 on other failures.
merge_release_pr() {
    local root=$1 owner=$2 repo=$3 base=$4 branch=$5 pr_num=$6 base_sha=$7 pr_head=$8 tag=$9 pr_url=${10} gate_mode=${11} shown_user=${12}
    local commit_title=${13:-"release $tag (#$pr_num)"} refusal_note=${14:-}
    local retries=0 delay=${CODEO_RELEASE_MERGE_RETRY_DELAY:-5}
    local mout="" mrc=0 mlow="" pr_state="" pr_merged="" pr_head_now=""
    merged_sha=""
    while :; do
        mrc=0
        mout=$(gh api -X PUT "repos/$owner/$repo/pulls/$pr_num/merge" \
            -f merge_method=squash \
            -f "sha=$pr_head" \
            -f "commit_title=$commit_title" 2>&1) || mrc=$?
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
                    post_gate_status "$owner/$repo" "$pr_head" pending "re-validation pending" 2>/dev/null || true
                fi
                die_moved "$BYPASS_REFUSAL"
            elif ((brc != 0)); then
                refuse_approved_merge "$owner/$repo" "$pr_head" "$gate_mode" "$refusal_note"
            fi
            # Re-read base and head AFTER the bypass check so a move during the check never merges over unvalidated commits.
            recheck_release_refs "$root" "$base" "$branch" "$base_sha" "$pr_head" "while retrying merge" "$tag" "$owner/$repo" "$gate_mode"
            continue
        fi
        die "could not merge PR #$pr_num ($(head -n 1 <<<"$mout")); check PR state at $pr_url and re-run 'codeo release $tag'"
    done
}

# verify_pin_commit <root> <base_sha> <head_sha> <tag> <tag_sha>: proves <head_sha> touches strictly
# .codeo/config.json relative to <base_sha>, trial-merges cleanly with <base_sha>, and sets
# .plugin.ref == <tag> and .plugin.sha == <tag_sha>. Prints a single error line to stderr and returns 1 on failure.
verify_pin_commit() {
    local root=$1 base_sha=$2 head_sha=$3 tag=$4 tag_sha=$5
    local changed="" tree="" cfg="" got_ref="" got_sha=""
    changed=$(git -C "$root" diff --name-only "$base_sha...$head_sha" 2>/dev/null) || {
        echo "cannot diff $base_sha...$head_sha" >&2
        return 1
    }
    if [[ $changed != ".codeo/config.json" ]]; then
        echo "pin branch changes unexpected paths (expected only .codeo/config.json, got: $(tr '\n' ' ' <<<"$changed"))" >&2
        return 1
    fi
    tree=$(git -C "$root" merge-tree --write-tree "$base_sha" "$head_sha" 2>/dev/null | head -n 1) || {
        echo "trial merge of pin branch into base conflicted" >&2
        return 1
    }
    [[ $tree =~ $sha40_re ]] || {
        echo "unexpected trial-merge tree SHA for pin branch: '$tree'" >&2
        return 1
    }
    cfg=$(git -C "$root" show "$tree:.codeo/config.json" 2>/dev/null) || {
        echo "cannot read .codeo/config.json from pin trial-merge tree" >&2
        return 1
    }
    got_ref=$(jq -r '.plugin.ref // ""' <<<"$cfg" 2>/dev/null) || got_ref=""
    got_sha=$(jq -r '.plugin.sha // ""' <<<"$cfg" 2>/dev/null) || got_sha=""
    if [[ $got_ref != "$tag" || $got_sha != "$tag_sha" ]]; then
        echo "pin branch sets plugin.ref='$got_ref' plugin.sha='$got_sha' (expected '$tag' / '$tag_sha')" >&2
        return 1
    fi
}

# run_pin_sha_in_wt <wt> <tag>: runs tools/release.sh pin-sha <tag> (or CODEO_RELEASE_TOOL_CMD) inside <wt>.
run_pin_sha_in_wt() {
    local wt=$1 tag=$2 log=$rel_tmp/pin-sha.log prc=0
    if [[ -n ${CODEO_RELEASE_TOOL_CMD:-} ]]; then
        (cd "$wt" && "$CODEO_RELEASE_TOOL_CMD" pin-sha "$tag") >"$log" 2>&1 || prc=$?
    else
        (cd "$wt" && bash "$wt/tools/release.sh" pin-sha "$tag") >"$log" 2>&1 || prc=$?
    fi
    if ((prc != 0)); then
        cat "$log" >&2
        die "tag $tag is published, but tools/release.sh pin-sha $tag failed; re-run 'codeo release $tag' to complete the plugin.sha pin"
    fi
}

# prepare_pin_pr <root> <owner> <repo> <base> <tag> <tag_sha> <pin_base_sha>:
# Ensures an open chore/pin-sha-<tag> PR exists with verified .codeo/config.json contents.
# Sets globals PIN_PR_NUM, PIN_PR_URL, PIN_HEAD, PIN_RESUMED.
prepare_pin_pr() {
    local root=$1 owner=$2 repo=$3 base=$4 tag=$5 tag_sha=$6 pin_base_sha=$7
    local pin_branch="chore/pin-sha-$tag" open_pin="" _pin_ref="" verr="" ls_rc=0
    PIN_PR_NUM=""
    PIN_PR_URL=""
    PIN_HEAD=""
    PIN_RESUMED=0

    open_pin=$(find_open_pin_pr "$owner" "$repo" "$base" "$tag") ||
        die "tag $tag is published, but cannot query open pull requests to check for $pin_branch; re-run 'codeo release $tag' to complete the plugin.sha pin"
    if [[ -n $open_pin ]]; then
        IFS=$'\t' read -r PIN_PR_NUM _pin_ref PIN_HEAD PIN_PR_URL <<<"$open_pin"
        git -C "$root" fetch -q origin "$pin_branch" ||
            die "tag $tag is published, but cannot fetch origin/$pin_branch for open pin PR #$PIN_PR_NUM; re-run 'codeo release $tag' to complete the plugin.sha pin"
        PIN_HEAD=$(git -C "$root" rev-parse "origin/$pin_branch")
        if ! verr=$(verify_pin_commit "$root" "$pin_base_sha" "$PIN_HEAD" "$tag" "$tag_sha" 2>&1); then
            die "tag $tag is published, but open pin PR #$PIN_PR_NUM ($PIN_PR_URL) is invalid ($verr); fix or close PR #$PIN_PR_NUM and re-run 'codeo release $tag'"
        fi
        PIN_RESUMED=1
        return 0
    fi

    git -C "$root" ls-remote --exit-code --heads origin "refs/heads/$pin_branch" >/dev/null 2>&1 || ls_rc=$?
    case $ls_rc in
        0)
            git -C "$root" fetch -q origin "$pin_branch" ||
                die "tag $tag is published, but cannot fetch existing origin/$pin_branch; re-run 'codeo release $tag' to complete the plugin.sha pin"
            PIN_HEAD=$(git -C "$root" rev-parse "origin/$pin_branch")
            if ! verr=$(verify_pin_commit "$root" "$pin_base_sha" "$PIN_HEAD" "$tag" "$tag_sha" 2>&1); then
                die "tag $tag is published, but remote branch origin/$pin_branch exists without an open PR and is invalid ($verr); delete origin/$pin_branch and re-run 'codeo release $tag'"
            fi
            ;;
        2)
            rel_pin_wt="$rel_tmp/pin-wt"
            git -C "$root" worktree add -q --detach "$rel_pin_wt" "$pin_base_sha" ||
                die "tag $tag is published, but cannot create detached worktree for $pin_branch; re-run 'codeo release $tag' to complete the plugin.sha pin"
            run_pin_sha_in_wt "$rel_pin_wt" "$tag"
            local st
            st=$(git -C "$rel_pin_wt" status --porcelain)
            if [[ -z $st ]]; then
                die "tag $tag is published, but tools/release.sh pin-sha $tag left .codeo/config.json unchanged; re-run 'codeo release $tag' to complete the plugin.sha pin"
            fi
            git -C "$rel_pin_wt" add .codeo/config.json
            git -C "$rel_pin_wt" commit -q -m "chore: pin plugin.sha for $tag" ||
                die "tag $tag is published, but could not commit plugin.sha pin for $tag; re-run 'codeo release $tag' to complete the plugin.sha pin"
            PIN_HEAD=$(git -C "$rel_pin_wt" rev-parse HEAD)
            if ! verr=$(verify_pin_commit "$root" "$pin_base_sha" "$PIN_HEAD" "$tag" "$tag_sha" 2>&1); then
                die "tag $tag is published, but generated pin commit is invalid ($verr); re-run 'codeo release $tag' to complete the plugin.sha pin"
            fi
            git -C "$rel_pin_wt" push -q origin "HEAD:refs/heads/$pin_branch" ||
                die "tag $tag is published, but could not push $pin_branch to origin; re-run 'codeo release $tag' to complete the plugin.sha pin"
            git -C "$root" worktree remove --force "$rel_pin_wt" >/dev/null 2>&1 || true
            rel_pin_wt=""
            git -C "$root" fetch -q origin "$pin_branch" ||
                die "tag $tag is published, but cannot fetch pushed origin/$pin_branch; re-run 'codeo release $tag' to complete the plugin.sha pin"
            ;;
        *)
            die "tag $tag is published, but cannot reach origin to check branch $pin_branch; re-run 'codeo release $tag' to complete the plugin.sha pin"
            ;;
    esac

    local pin_body_file=$rel_tmp/pin-pr-body.md pin_pr_json=""
    {
        echo "Automated \`plugin.sha\` pin for published release \`$tag\` (\`$tag_sha\`) via \`codeo release\`."
    } >"$pin_body_file"
    pin_pr_json=$(gh api -X POST "repos/$owner/$repo/pulls" \
        -f "title=chore: pin plugin.sha for $tag" \
        -f "head=$pin_branch" \
        -f "base=$base" \
        -F "body=@$pin_body_file") ||
        die "tag $tag is published, but could not open pin PR for $pin_branch; re-run 'codeo release $tag' to complete the plugin.sha pin"
    PIN_PR_NUM=$(jq -r '.number // empty' <<<"$pin_pr_json")
    PIN_PR_URL=$(jq -r '.html_url // empty' <<<"$pin_pr_json")
    [[ -n $PIN_PR_NUM && -n $PIN_PR_URL ]] ||
        die "tag $tag is published, but received an unexpected GitHub response when opening pin PR for $pin_branch; re-run 'codeo release $tag' to complete the plugin.sha pin"
}

# run_pin_gate <root> <base> <pin_branch> <pin_pr_num> <pin_pr_url> <pin_base_sha> <pin_head> <tag> <gate_flag>
# Sets global PIN_GATE_SUMMARY on success.
run_pin_gate() {
    local root=$1 base=$2 pin_branch=$3 pin_pr_num=$4 pin_pr_url=$5 pin_base_sha=$6 pin_head=$7 tag=$8 gate_flag=$9
    local pin_gate_log=$rel_tmp/pin-gate.log pin_gate_rc=0
    local pin_tag=${_ui_step_tag:-gate}
    PIN_GATE_SUMMARY=""
    if [[ -n ${CODEO_RELEASE_GATE_CMD:-} ]]; then
        rel_run_gate_cmd "$root" "$pin_gate_log" "$pin_tag" "validating pin PR #$pin_pr_num..." \
            "$CODEO_RELEASE_GATE_CMD" run "$pin_pr_num" "$gate_flag" || pin_gate_rc=$?
    else
        rel_run_gate_cmd "$root" "$pin_gate_log" "$pin_tag" "validating pin PR #$pin_pr_num..." \
            bash "$plugin_root/scripts/gate.sh" run "$pin_pr_num" "$gate_flag" || pin_gate_rc=$?
    fi
    if ((pin_gate_rc == 3)); then
        die_moved "tag $tag is published, but origin/$base or pin PR #$pin_pr_num moved during gate validation; re-run 'codeo release $tag' to complete the plugin.sha pin"
    elif ((pin_gate_rc == 75)); then
        die "tag $tag is published, but another codeo gate run holds the lock (exit 75); wait and re-run 'codeo release $tag' to complete the plugin.sha pin"
    elif ((pin_gate_rc != 0)); then
        die "tag $tag is published, but codeo gate failed for pin PR #$pin_pr_num ($pin_pr_url, exit $pin_gate_rc); fix and re-run 'codeo release $tag' to complete the plugin.sha pin"
    fi
    recheck_release_refs "$root" "$base" "$pin_branch" "$pin_base_sha" "$pin_head" "during pin PR gate validation" "$tag"
    PIN_GATE_SUMMARY=$(tail -n 20 "$pin_gate_log" 2>/dev/null || true)
}

# merge_verified_pin_pr <root> <owner> <repo> <base> <tag> <tag_sha> <pin_base_sha> <pin_pr_num> <pin_pr_url> <pin_head> <shown_bypass_user>
# Re-checks refs and bypass, posts codeo/gate success in local mode, squash-merges the pin PR, verifies
# origin/<base>:.codeo/config.json now carries plugin.sha == tag_sha, and deletes origin/chore/pin-sha-<tag>.
merge_verified_pin_pr() {
    local root=$1 owner=$2 repo=$3 base=$4 tag=$5 tag_sha=$6 pin_base_sha=$7 pin_pr_num=$8 pin_pr_url=$9 pin_head=${10} shown_user=${11}
    local pin_branch="chore/pin-sha-$tag"
    local pin_note="tag $tag is published; resolve and re-run 'codeo release $tag' to finish pinning plugin.sha"
    local eff_mode="" brc=0

    recheck_release_refs "$root" "$base" "$pin_branch" "$pin_base_sha" "$pin_head" "before merging pin PR" "$tag"
    eff_mode=$(read_gate_mode "$root")
    init_release_gate_app "$root" "$owner/$repo" "$base" "$eff_mode"
    recheck_bypass "$shown_user" "$tag" "$root" "$owner/$repo" "$base" "$pin_pr_num" "$pin_head" "$eff_mode" || brc=$?
    if ((brc == 3)); then
        die_moved "$BYPASS_REFUSAL"
    elif ((brc != 0)); then
        refuse_approved_merge "$owner/$repo" "$pin_head" "$eff_mode" "$pin_note"
    fi
    # Re-read base and head AFTER the bypass check so a move during the check never merges over unvalidated commits.
    recheck_release_refs "$root" "$base" "$pin_branch" "$pin_base_sha" "$pin_head" "during the pin PR bypass check" "$tag"
    if [[ $eff_mode == local ]]; then
        post_gate_status "$owner/$repo" "$pin_head" success "pin plugin.sha for $tag approved and validated" ||
            die "tag $tag is published, but could not post codeo/gate success status on pin PR #$pin_pr_num (${pin_head:0:12}); re-run 'codeo release $tag' to complete the plugin.sha pin"
    fi

    merged_sha=""
    merge_release_pr "$root" "$owner" "$repo" "$base" "$pin_branch" "$pin_pr_num" "$pin_base_sha" "$pin_head" "$tag" "$pin_pr_url" "$eff_mode" "$shown_user" "chore: pin plugin.sha for $tag (#$pin_pr_num)" "$pin_note"

    git -C "$root" fetch -q origin "$base" ||
        die "tag $tag is published and pin PR #$pin_pr_num merged, but cannot fetch origin/$base to verify plugin.sha; re-run 'codeo release $tag'"
    git -C "$root" merge-base --is-ancestor "$merged_sha" "origin/$base" 2>/dev/null ||
        die "tag $tag is published, but merged pin commit ${merged_sha:0:12} is not an ancestor of origin/$base; re-run 'codeo release $tag'"
    read_base_plugin_pin "$root" "$base" ||
        die "tag $tag is published, but cannot read .codeo/config.json on origin/$base after merging pin PR #$pin_pr_num"
    if [[ $PIN_BASE_REF != "$tag" || $PIN_BASE_SHA != "$tag_sha" ]]; then
        die "tag $tag is published, but origin/$base:.codeo/config.json has plugin.ref='$PIN_BASE_REF' plugin.sha='$PIN_BASE_SHA' (expected $tag / $tag_sha); re-run 'codeo release $tag'"
    fi
    git -C "$root" push -q origin --delete "$pin_branch" >/dev/null 2>&1 || true
}

# cleanup_release_artifacts <root> <base> <tag> [wt]: deletes remote/local release/<tag> branch & clean worktree,
# and fast-forwards <root> if it is cleanly checked out on <base>.
cleanup_release_artifacts() {
    local root=$1 base=$2 tag=$3 wt=${4:-}
    local rel_branch="release/$tag"
    if [[ -z $wt ]]; then
        wt=$(find_release_worktree "$root" "$rel_branch") || wt=""
    fi
    git -C "$root" push -q origin --delete "$rel_branch" >/dev/null 2>&1 || true
    if [[ -n $wt && -d $wt ]]; then
        if [[ -z $(git -C "$wt" status --porcelain 2>/dev/null || echo dirty) ]]; then
            git -C "$root" worktree remove "$wt" >/dev/null 2>&1 || true
        fi
    fi
    git -C "$root" branch -D "$rel_branch" >/dev/null 2>&1 || true
    local cur_branch
    cur_branch=$(git -C "$root" branch --show-current 2>/dev/null || true)
    if [[ $cur_branch == "$base" && -z $(git -C "$root" status --porcelain 2>/dev/null) ]]; then
        git -C "$root" merge --ff-only -q "origin/$base" 2>/dev/null || true
    fi
}

# run_pin_only_resume <root> <owner> <repo> <base> <tag> <tag_sha> <base_sha> <dry_run> <prepare_only> <skip_docs> <wiki_publish> <t0>
# Completes an incomplete plugin.sha pin for an already-published tag without re-running prepare or publish.
run_pin_only_resume() {
    local root=$1 owner=$2 repo=$3 base=$4 tag=$5 tag_sha=$6 pin_base_sha=$7 dry_run=$8 prepare_only=$9 skip_docs=${10} wiki_publish=${11} t0=${12}
    local pin_tot=5 pin_branch="chore/pin-sha-$tag"
    ((!dry_run && !prepare_only)) || pin_tot=4
    local pin_bypass_user="" eff_gate_mode="" bypass_rc=0

    rel_step_done "[2/$pin_tot] version" "resuming incomplete plugin.sha pin for published $tag (${tag_sha:0:7})"

    if ((dry_run)); then
        rel_step_start "[3/$pin_tot] pin-sha" "verifying plugin.sha pin locally for $tag (dry-run)..."
        local open_pin="" _pin_ref="" verr=""
        PIN_PR_NUM="" PIN_PR_URL="" PIN_HEAD="" PIN_RESUMED=0
        open_pin=$(find_open_pin_pr "$owner" "$repo" "$base" "$tag") ||
            die "cannot query open pull requests to check for $pin_branch"
        if [[ -n $open_pin ]]; then
            IFS=$'\t' read -r PIN_PR_NUM _pin_ref PIN_HEAD PIN_PR_URL <<<"$open_pin"
            git -C "$root" fetch -q origin "$pin_branch" || die "cannot fetch origin/$pin_branch for open pin PR #$PIN_PR_NUM"
            PIN_HEAD=$(git -C "$root" rev-parse "origin/$pin_branch")
            if ! verr=$(verify_pin_commit "$root" "$pin_base_sha" "$PIN_HEAD" "$tag" "$tag_sha" 2>&1); then
                die "open pin PR #$PIN_PR_NUM ($PIN_PR_URL) is invalid ($verr)"
            fi
            PIN_RESUMED=1
            rel_step_done "[3/$pin_tot] pin-sha" "verified open pin PR #$PIN_PR_NUM ($PIN_PR_URL)"
        else
            rel_pin_wt="$rel_tmp/pin-wt"
            git -C "$root" worktree add -q --detach "$rel_pin_wt" "$pin_base_sha" || die "cannot create detached worktree for dry-run pin check"
            run_pin_sha_in_wt "$rel_pin_wt" "$tag"
            git -C "$rel_pin_wt" add .codeo/config.json
            git -C "$rel_pin_wt" commit -q -m "chore: pin plugin.sha for $tag" || die "could not commit dry-run pin check"
            PIN_HEAD=$(git -C "$rel_pin_wt" rev-parse HEAD)
            if ! verr=$(verify_pin_commit "$root" "$pin_base_sha" "$PIN_HEAD" "$tag" "$tag_sha" 2>&1); then
                die "dry-run pin commit is invalid ($verr)"
            fi
            git -C "$root" worktree remove --force "$rel_pin_wt" >/dev/null 2>&1 || true
            rel_pin_wt=""
            rel_step_done "[3/$pin_tot] pin-sha" "verified locally @ ${PIN_HEAD:0:7} (dry-run; not pushed)"
        fi

        rel_step_start "[4/$pin_tot] gate" "validating pin (dry-run)..."
        if ((PIN_RESUMED)); then
            run_pin_gate "$root" "$base" "$pin_branch" "$PIN_PR_NUM" "$PIN_PR_URL" "$pin_base_sha" "$PIN_HEAD" "$tag" "--dry-run"
            rel_step_done "[4/$pin_tot] gate" "PR #$PIN_PR_NUM dry-run passed"
        else
            PIN_GATE_SUMMARY="dry-run verified: .codeo/config.json sets plugin.ref=$tag plugin.sha=$tag_sha"
            rel_step_done "[4/$pin_tot] gate" "dry-run verified"
        fi
    else
        rel_step_start "[3/$pin_tot] pin-sha" "preparing pin PR $pin_branch for $tag..."
        prepare_pin_pr "$root" "$owner" "$repo" "$base" "$tag" "$tag_sha" "$pin_base_sha"
        if ((PIN_RESUMED)); then
            rel_step_done "[3/$pin_tot] pin-sha" "resumed pin PR #$PIN_PR_NUM ($PIN_PR_URL)"
        else
            rel_step_done "[3/$pin_tot] pin-sha" "opened pin PR #$PIN_PR_NUM ($PIN_PR_URL)"
        fi

        if ((!prepare_only)); then
            eff_gate_mode=$(read_gate_mode "$root")
            init_release_gate_app "$root" "$owner/$repo" "$base" "$eff_gate_mode"
            check_bypass "$root" "$owner/$repo" "$base" "$PIN_PR_NUM" "$PIN_HEAD" "$eff_gate_mode" || bypass_rc=$?
            case $bypass_rc in
                0) ((!GATE_BYPASS)) || pin_bypass_user=$GATE_BYPASS_USER ;;
                3) die_moved "pin PR #$PIN_PR_NUM head moved ($GATE_BYPASS_REASON); re-run 'codeo release $tag'" ;;
                4) die "could not check the review bypass for pin PR #$PIN_PR_NUM: $GATE_BYPASS_REASON" ;;
                *) die "pin PR #$PIN_PR_NUM needs a review the release cannot bypass: $GATE_BYPASS_REASON" ;;
            esac
        fi

        rel_step_start "[4/$pin_tot] gate" "running gate validation on pin PR #$PIN_PR_NUM..."
        run_pin_gate "$root" "$base" "$pin_branch" "$PIN_PR_NUM" "$PIN_PR_URL" "$pin_base_sha" "$PIN_HEAD" "$tag" "--no-merge"
        rel_step_done "[4/$pin_tot] gate" "pin PR #$PIN_PR_NUM passed (--no-merge)"
    fi

    ui_spin_stop
    echo ""
    echo "=== Pin Summary: $tag ==="
    echo "PR:       ${PIN_PR_URL:-(dry-run local check)}"
    echo "Base:     $base @ ${pin_base_sha:0:12}"
    echo "Head:     $pin_branch @ ${PIN_HEAD:0:12}"
    echo "Tag SHA:  $tag_sha"
    [[ -z $pin_bypass_user ]] || echo "Review:   required; will be bypassed (solo repository: $pin_bypass_user)"
    echo ""
    echo "--- Gate Results ---"
    if [[ -n ${PIN_GATE_SUMMARY:-} ]]; then
        printf '%s\n' "$PIN_GATE_SUMMARY"
    else
        echo "gate passed"
    fi
    echo "====================="
    echo ""

    if ((dry_run)); then
        echo "codeo release: dry-run complete for plugin.sha pin of $tag; $base untouched"
        ui_done_summary "$((SECONDS - t0))"
        exit 0
    fi

    if ((prepare_only)); then
        echo "codeo release: prepare-only complete for plugin.sha pin of $tag (PR #$PIN_PR_NUM: $PIN_PR_URL); $base untouched"
        echo "codeo release: run on your interactive host terminal to approve and merge the pin PR:"
        echo "  codeo release $tag$( ((skip_docs)) && echo ' --skip-docs' || true )"
        ui_done_summary "$((SECONDS - t0))"
        exit 0
    fi

    local reply
    reply=$(confirm_interactive "codeo release: approve merge of plugin.sha pin for $tag (PR #$PIN_PR_NUM)? [y/N] ")
    case $reply in
        y | Y | yes | YES) ;;
        *)
            echo "codeo release: aborted by engineer; $base untouched (pin PR #$PIN_PR_NUM stays open at $PIN_PR_URL)" >&2
            exit 1
            ;;
    esac

    rel_step_start "[5/$pin_tot] merge" "merging pin PR #$PIN_PR_NUM and syncing $base..."
    merge_verified_pin_pr "$root" "$owner" "$repo" "$base" "$tag" "$tag_sha" "$pin_base_sha" "$PIN_PR_NUM" "$PIN_PR_URL" "$PIN_HEAD" "$pin_bypass_user"
    cleanup_release_artifacts "$root" "$base" "$tag"
    rel_step_done "[5/$pin_tot] merge" "pinned plugin.sha for $tag to ${tag_sha:0:7} (PR #$PIN_PR_NUM)"

    echo "codeo release: pinned plugin.sha for $tag to $tag_sha on $base (PR #$PIN_PR_NUM)"
    if ((!skip_docs)) && [[ $wiki_publish == true ]]; then
        echo "codeo release: wiki refresh: run /codeo:docs wiki from your home checkout to review and publish updated wiki pages"
    fi
    echo "codeo release: next steps on each host:"
    echo "  codeo update"
    ui_done_summary "$((SECONDS - t0))"
    exit 0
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

    local t0=$SECONDS tot=9
    ((!dry_run && !prepare_only)) || tot=6
    rel_tmp=$(mktemp -d "${TMPDIR:-/tmp}/codeo-release-run.XXXXXX")

    # Step 1: Preflight
    rel_step_start "[1/$tot] preflight" "checking tools, auth, and origin/$base_branch..."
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
    rel_step_done "[1/$tot] preflight" "codeo v$cur_ver on $base_branch@${base_sha:0:7}"

    # Step 2: Version selection & resumability check
    rel_step_start "[2/$tot] version" "checking open release PRs and changelog.d/..."
    local pin_chk_rc=0
    check_pending_pin "$root" "$base_branch" "$want_tag" || pin_chk_rc=$?
    case $pin_chk_rc in
        0)
            run_pin_only_resume "$root" "$owner" "$repo_name" "$base_branch" "$PENDING_PIN_TAG" "$PENDING_PIN_SHA" \
                "$base_sha" "$dry_run" "$prepare_only" "$skip_docs" "$wiki_publish" "$t0"
            ;;
        1) die "cannot reach origin to check for published tag $PIN_BASE_REF" ;;
        2) ;;
    esac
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
        rel_step_done "[2/$tot] version" "resuming open PR #$pr_num ($pr_ref)"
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
        if [[ -n $want_tag ]]; then
            tag=$want_tag
        elif ((dry_run)); then
            tag=$sug_tag
        elif ((prepare_only)) && [[ ! -t 0 && ${CODEO_RELEASE_CONFIRM:-0} != 1 ]]; then
            die "--prepare-only without a TTY requires an explicit version argument (suggested: $sug_tag ($sug_bump))"
        else
            ui_spin_stop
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
            if ui_is_tty; then
                ui_spin_start "[2/$tot] version  verifying $tag..." "$((SECONDS - _rel_step_t))"
            fi
        fi
        [[ $(codeo_version_cmp "${tag#v}" "$cur_ver") == 1 ]] || die "$tag is not higher than current version v$cur_ver"
        check_tag_absent "$root" "$tag"
        rel_step_done "[2/$tot] version" "$tag (from v$cur_ver)"
    fi

    # Step 3: Release worktree + pins + docs/man check + prepare + PR (skipped when resuming an open PR)
    local branch="release/$tag"
    local wt="" pins_summary="skipped"
    wt=$(find_release_worktree "$root" "$branch") || wt=""

    if ((resumed)); then
        rel_step_start "[3/$tot] pins & docs" "resumed PR #$pr_num — skipping prepare"
        rel_step_done "[3/$tot] pins & docs" "skipped (resumed PR #$pr_num)"
        rel_step_start "[4/$tot] prepare" "fetching $branch for PR #$pr_num..."
        git -C "$root" fetch -q origin "$branch" || die "cannot fetch origin/$branch for open PR #$pr_num"
        pr_head=$(git -C "$root" rev-parse "origin/$branch")
        rel_step_done "[4/$tot] prepare" "PR #$pr_num @ ${pr_head:0:7} ($pr_url)"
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
        rel_step_start "[3/$tot] pins & docs" "checking image pins and docs/man sync..."
        if ((!skip_pins)); then
            local pins_log=$rel_tmp/pins.log pins_rc=0
            if [[ -n ${CODEO_RELEASE_PINS_CMD:-} ]]; then
                warn_override CODEO_RELEASE_PINS_CMD "$CODEO_RELEASE_PINS_CMD"
                (cd "$wt" && "$CODEO_RELEASE_PINS_CMD" refresh && "$CODEO_RELEASE_PINS_CMD" check) >"$pins_log" 2>&1 || pins_rc=$?
            else
                (cd "$wt" && bash "$wt/tools/pins.sh" refresh && bash "$wt/tools/pins.sh" check) >"$pins_log" 2>&1 || pins_rc=$?
            fi
            if ((pins_rc != 0)); then
                rel_step_fail "[3/$tot] pins & docs" "pins check failed"
                cat "$pins_log" >&2
                die "tools/pins.sh failed; inspect $wt and re-run"
            fi
            if grep -qE 'CHANGED under the same version|--accept-key' "$pins_log"; then
                rel_step_fail "[3/$tot] pins & docs" "pin anomaly needs engineer review"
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
                rel_step_fail "[3/$tot] pins & docs" "docs/man check failed"
                cat "$docs_log" >&2
                die "pre-release docs/man check failed (run /codeo:docs docs man or pass --skip-docs)"
            fi
        fi
        rel_step_done "[3/$tot] pins & docs" "pins: $pins_summary; docs: $( ((skip_docs)) && echo skipped || echo ok )"

        # Step 4: Prepare release commit, verify checksums, push, open PR
        rel_step_start "[4/$tot] prepare" "running tools/release.sh prepare $tag..."
        local prep_log=$rel_tmp/prepare.log prep_rc=0
        if [[ -n ${CODEO_RELEASE_TOOL_CMD:-} ]]; then
            warn_override CODEO_RELEASE_TOOL_CMD "$CODEO_RELEASE_TOOL_CMD"
            (cd "$wt" && "$CODEO_RELEASE_TOOL_CMD" prepare "$tag" --date "$rel_date") >"$prep_log" 2>&1 || prep_rc=$?
        else
            (cd "$wt" && bash "$wt/tools/release.sh" prepare "$tag" --date "$rel_date") >"$prep_log" 2>&1 || prep_rc=$?
        fi
        if ((prep_rc != 0)); then
            rel_step_fail "[4/$tot] prepare" "prepare failed"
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
            rel_step_done "[4/$tot] prepare" "prepared locally in $wt @ ${pr_head:0:7} (dry-run; not pushed)"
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
            rel_step_done "[4/$tot] prepare" "opened PR #$pr_num ($pr_url)"
        fi
    fi

    # A merge the guard would refuse stops here, before the long gate run; it is checked again after approval.
    local eff_gate_mode="" bypass_user="" bypass_rc=0
    if ((!dry_run && !prepare_only)); then
        eff_gate_mode=$(read_gate_mode "$root")
        init_release_gate_app "$root" "$owner/$repo_name" "$base_branch" "$eff_gate_mode"
        check_bypass "$root" "$owner/$repo_name" "$base_branch" "$pr_num" "$pr_head" "$eff_gate_mode" || bypass_rc=$?
        case $bypass_rc in
            0) ((!GATE_BYPASS)) || bypass_user=$GATE_BYPASS_USER ;;
            3) die_moved "PR #$pr_num head moved ($GATE_BYPASS_REASON); re-run 'codeo release $tag'" ;;
            4) die "could not check the review bypass for PR #$pr_num: $GATE_BYPASS_REASON" ;;
            *) die "PR #$pr_num needs a review the release cannot bypass: $GATE_BYPASS_REASON" ;;
        esac
    fi

    # Step 5: Full gate validation (--no-merge) & verified trial-merge tree
    rel_step_start "[5/$tot] gate" "running full gate validation..."
    local gate_log=$rel_tmp/gate.log verified_tree="" gate_summary=""
    if ((dry_run && !resumed)); then
        # Dry-run without an open PR: validate clean merge-tree and run real verification checks against $wt.
        verified_tree=$(git -C "$wt" merge-tree --write-tree "origin/$base_branch" HEAD 2>/dev/null | head -n 1) ||
            die "trial merge of $branch into origin/$base_branch conflicted"
        [[ $verified_tree =~ $sha40_re ]] || die "unexpected trial-merge tree SHA: '$verified_tree'"
        local dry_rc=0
        if [[ -n ${CODEO_RELEASE_GATE_CMD:-} ]]; then
            warn_override CODEO_RELEASE_GATE_CMD "$CODEO_RELEASE_GATE_CMD"
            rel_run_gate_cmd "$wt" "$gate_log" "[5/$tot] gate" "running dry-run gate validation..." \
                "$CODEO_RELEASE_GATE_CMD" run 0 --dry-run || dry_rc=$?
        else
            # Real local validation matching gate checks: containers, shellcheck, and test suite.
            if [[ -n ${CODEO_RELEASE_TEST_CMD:-} ]]; then
                warn_override CODEO_RELEASE_TEST_CMD "$CODEO_RELEASE_TEST_CMD"
            fi
            : >"$gate_log"
            local sub_log=$rel_tmp/dry-sub.log test_log=$rel_tmp/dry-tests.log
            local test_done=0 test_tot=0
            rel_substep_status "[5/$tot] gate" "containers.sh --check..." "$((SECONDS - _rel_step_t))"
            printf 'dry-run gate: containers.sh --check\n' >>"$gate_log"
            (cd "$wt" && bash "$wt/scripts/containers.sh" --check) >"$sub_log" 2>&1 || dry_rc=$?
            cat "$sub_log" >>"$gate_log"
            if ((dry_rc != 0)); then
                ui_spin_stop
                cat "$sub_log" >&2
                die "gate validation failed during --dry-run (exit $dry_rc)"
            fi
            rel_substep_status "[5/$tot] gate" "tools/shellcheck.sh..." "$((SECONDS - _rel_step_t))"
            printf 'dry-run gate: tools/shellcheck.sh\n' >>"$gate_log"
            (cd "$wt" && bash "$wt/tools/shellcheck.sh") >"$sub_log" 2>&1 || dry_rc=$?
            cat "$sub_log" >>"$gate_log"
            if ((dry_rc != 0)); then
                ui_spin_stop
                cat "$sub_log" >&2
                die "gate validation failed during --dry-run (exit $dry_rc)"
            fi
            printf 'dry-run gate: test suite\n' >>"$gate_log"
            : >"$test_log"
            if ! rel_progress_enabled; then
                ui_spin_stop
                if [[ -n ${CODEO_RELEASE_TEST_CMD:-} ]]; then
                    (cd "$wt" && bash -c "$CODEO_RELEASE_TEST_CMD") >"$test_log" 2>&1 || dry_rc=$?
                else
                    (cd "$wt" && bash "$wt/tests/run.sh") >"$test_log" 2>&1 || dry_rc=$?
                fi
                cat "$test_log" >>"$gate_log"
                ((dry_rc == 0)) || cat "$test_log" >&2
            elif ui_is_tty; then
                ui_spin_stop
                rel_dry_test_watch_start "$test_log" "[5/$tot] gate" "$((SECONDS - _rel_step_t))"
                if [[ -n ${CODEO_RELEASE_TEST_CMD:-} ]]; then
                    (cd "$wt" && CODEO_TEST_PROGRESS=1 bash -c "$CODEO_RELEASE_TEST_CMD") >"$test_log" 2>&1 || dry_rc=$?
                else
                    (cd "$wt" && CODEO_TEST_PROGRESS=1 bash "$wt/tests/run.sh") >"$test_log" 2>&1 || dry_rc=$?
                fi
                rel_dry_test_watch_stop
                cat "$test_log" >>"$gate_log"
                IFS=$'\t' read -r test_done test_tot _ <<<"$(rel_parse_test_progress "$test_log")"
                ((dry_rc == 0)) || cat "$test_log" >&2
            else
                printf '  [5/%s] gate  running test suite...\n' "$tot" >&2 2>/dev/null || true
                set +e
                if [[ -n ${CODEO_RELEASE_TEST_CMD:-} ]]; then
                    (cd "$wt" && CODEO_TEST_PROGRESS=1 bash -c "$CODEO_RELEASE_TEST_CMD") 2>&1 | tee "$test_log" >&2
                    dry_rc=${PIPESTATUS[0]}
                else
                    (cd "$wt" && CODEO_TEST_PROGRESS=1 bash "$wt/tests/run.sh") 2>&1 | tee "$test_log" >&2
                    dry_rc=${PIPESTATUS[0]}
                fi
                set -e
                cat "$test_log" >>"$gate_log"
                IFS=$'\t' read -r test_done test_tot _ <<<"$(rel_parse_test_progress "$test_log")"
            fi
        fi
        if ((dry_rc != 0)); then
            die "gate validation failed during --dry-run (exit $dry_rc)"
        fi
        gate_summary=$(tail -n 20 "$gate_log" 2>/dev/null || true)
        if (( ${test_tot:-0} > 0 )); then
            rel_step_done "[5/$tot] gate" "dry-run validated ($test_done/$test_tot tests, tree ${verified_tree:0:12})"
        else
            rel_step_done "[5/$tot] gate" "dry-run validated (tree ${verified_tree:0:12})"
        fi
    else
        local gate_flag="--no-merge" gate_rc=0
        ((!dry_run)) || gate_flag="--dry-run"
        if [[ -n ${CODEO_RELEASE_GATE_CMD:-} ]]; then
            warn_override CODEO_RELEASE_GATE_CMD "$CODEO_RELEASE_GATE_CMD"
            rel_run_gate_cmd "$root" "$gate_log" "[5/$tot] gate" "running gate validation on PR #$pr_num..." \
                "$CODEO_RELEASE_GATE_CMD" run "$pr_num" "$gate_flag" || gate_rc=$?
        else
            rel_run_gate_cmd "$root" "$gate_log" "[5/$tot] gate" "running gate validation on PR #$pr_num..." \
                bash "$plugin_root/scripts/gate.sh" run "$pr_num" "$gate_flag" || gate_rc=$?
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
        rel_step_done "[5/$tot] gate" "PR #$pr_num passed ($gate_flag, tree ${verified_tree:0:12})"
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
    echo "Pin SHA:  follow-up PR chore/pin-sha-$tag will pin plugin.sha after publish"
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
        rel_step_start "[6/$tot] dry-run" "finalizing dry-run..."
        rel_step_done "[6/$tot] dry-run" "nothing mutated on main, tags, GitHub Releases, or wiki"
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
        rel_step_start "[6/$tot] hand-off" "prepared and gated — awaiting interactive approval on host..."
        rel_step_done "[6/$tot] hand-off" "PR #$pr_num ready ($pr_url)"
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
    reply=$(confirm_interactive "codeo release: approve merge, publish, and plugin.sha pin of $tag (PR #$pr_num)? [y/N] ")
    case $reply in
        y | Y | yes | YES) ;;
        *)
            echo "codeo release: aborted by engineer; main, tags, GitHub Releases, and wiki untouched (PR #$pr_num stays open at $pr_url)" >&2
            exit 1
            ;;
    esac

    # Step 6: Post-approval re-check & merge
    rel_step_start "[6/$tot] merge" "verifying refs and merging PR #$pr_num..."
    recheck_release_refs "$root" "$base_branch" "$branch" "$base_sha" "$pr_head" "since gate validation" "$tag"

    # The mode may have changed while the release waited; the statuses and the merge follow the current one.
    eff_gate_mode=$(read_gate_mode "$root")
    init_release_gate_app "$root" "$owner/$repo_name" "$base_branch" "$eff_gate_mode"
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
        post_gate_status "$owner/$repo_name" "$pr_head" success "release $tag approved and validated" ||
            die "could not post codeo/gate success status on ${pr_head:0:12}; nothing merged"
    fi

    merged_sha=""
    merge_release_pr "$root" "$owner" "$repo_name" "$base_branch" "$branch" "$pr_num" "$base_sha" "$pr_head" "$tag" "$pr_url" "$eff_gate_mode" "$bypass_user"
    local release_sha=$merged_sha

    git -C "$root" fetch -q origin "$base_branch" || die "cannot fetch origin/$base_branch after merge"
    git -C "$root" merge-base --is-ancestor "$release_sha" "origin/$base_branch" 2>/dev/null ||
        die "merged commit ${release_sha:0:12} is not an ancestor of origin/$base_branch; aborting publish"
    local merged_tree
    merged_tree=$(git -C "$root" rev-parse "$release_sha^{tree}")
    [[ $merged_tree == "$verified_tree" ]] ||
        die "merged commit ${release_sha:0:12} tree ($merged_tree) differs from gated tree ($verified_tree); aborting publish"
    rel_step_done "[6/$tot] merge" "merged PR #$pr_num at ${release_sha:0:7}"

    # Step 7: Tag, publish GitHub Release, and verify assets via tools/release.sh at $release_sha (never a stale $root copy)
    rel_step_start "[7/$tot] publish" "publishing $tag and verifying assets..."
    local pub_log=$rel_tmp/publish.log pub_rc=0
    if [[ -n ${CODEO_RELEASE_TOOL_CMD:-} ]]; then
        (cd "$root" && "$CODEO_RELEASE_TOOL_CMD" publish "$tag" --commit "$release_sha" --verified-tree "$verified_tree" --yes) >"$pub_log" 2>&1 || pub_rc=$?
    else
        rel_pub_wt="$rel_tmp/pub-wt"
        git -C "$root" worktree add -q --detach "$rel_pub_wt" "$release_sha" || die "cannot create detached checkout of $release_sha for publish"
        (cd "$rel_pub_wt" && bash "$rel_pub_wt/tools/release.sh" publish "$tag" --commit "$release_sha" --verified-tree "$verified_tree" --yes) >"$pub_log" 2>&1 || pub_rc=$?
        git -C "$root" worktree remove --force "$rel_pub_wt" >/dev/null 2>&1 || true
        rel_pub_wt=""
    fi
    if ((pub_rc != 0)); then
        rel_step_fail "[7/$tot] publish" "publish failed"
        cat "$pub_log" >&2
        die "tools/release.sh publish $tag failed"
    fi
    rel_step_done "[7/$tot] publish" "published $tag at ${release_sha:0:7}"

    # Step 8: Pin plugin.sha on $base_branch via a gated follow-up PR (covered by the single release approval)
    rel_step_start "[8/$tot] pin-sha" "pinning plugin.sha for $tag on $base_branch..."
    local pub_tag_sha="" tag_res_rc=0 pin_base_sha="" pin_pr_num=""
    pub_tag_sha=$(resolve_origin_tag_sha "$root" "$tag") || tag_res_rc=$?
    if ((tag_res_rc != 0)); then
        die "tag $tag publish finished, but origin does not list refs/tags/$tag; check the tag and re-run 'codeo release $tag' to finish pinning plugin.sha"
    fi
    [[ $pub_tag_sha == "$release_sha" ]] ||
        die "tag $tag on origin resolves to ${pub_tag_sha:0:12}, not merged release commit ${release_sha:0:12}; inspect the tag before pinning plugin.sha"
    git -C "$root" fetch -q origin "$base_branch" --tags ||
        die "tag $tag is published, but cannot fetch origin/$base_branch to pin plugin.sha; re-run 'codeo release $tag'"
    pin_base_sha=$(git -C "$root" rev-parse "origin/$base_branch")
    read_base_plugin_pin "$root" "$base_branch" ||
        die "tag $tag is published, but cannot read .codeo/config.json on origin/$base_branch; re-run 'codeo release $tag'"
    if [[ $PIN_BASE_REF == "$tag" && $PIN_BASE_SHA == "$pub_tag_sha" ]]; then
        rel_step_done "[8/$tot] pin-sha" "plugin.sha already pinned to ${pub_tag_sha:0:7}"
    else
        [[ $PIN_BASE_REF == "$tag" ]] ||
            die "tag $tag is published, but origin/$base_branch:.codeo/config.json has plugin.ref='$PIN_BASE_REF' (expected $tag); inspect $base_branch and pin plugin.sha manually"
        local pin_branch="chore/pin-sha-$tag"
        prepare_pin_pr "$root" "$owner" "$repo_name" "$base_branch" "$tag" "$pub_tag_sha" "$pin_base_sha"
        pin_pr_num=$PIN_PR_NUM
        run_pin_gate "$root" "$base_branch" "$pin_branch" "$PIN_PR_NUM" "$PIN_PR_URL" "$pin_base_sha" "$PIN_HEAD" "$tag" "--no-merge"
        if ui_is_tty; then
            ui_spin_start "[8/$tot] pin-sha  merging pin PR #$pin_pr_num..." "$((SECONDS - _rel_step_t))"
        fi
        merge_verified_pin_pr "$root" "$owner" "$repo_name" "$base_branch" "$tag" "$pub_tag_sha" "$pin_base_sha" "$PIN_PR_NUM" "$PIN_PR_URL" "$PIN_HEAD" "$bypass_user"
        rel_step_done "[8/$tot] pin-sha" "pinned plugin.sha to ${pub_tag_sha:0:7} (PR #$pin_pr_num)"
    fi

    # Step 9: Cleanup (remote branch, worktree, fast-forward home checkout) & post-publish wiki hand-off
    rel_step_start "[9/$tot] cleanup" "cleaning release branch/worktree and syncing home..."
    cleanup_release_artifacts "$root" "$base_branch" "$tag" "$wt"
    rel_step_done "[9/$tot] cleanup" "cleaned $branch and fast-forwarded $base_branch"

    if [[ -n $pin_pr_num ]]; then
        echo "codeo release: published $tag at $release_sha (PR #$pr_num); pinned plugin.sha (PR #$pin_pr_num)"
    else
        echo "codeo release: published $tag at $release_sha (PR #$pr_num)"
    fi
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
