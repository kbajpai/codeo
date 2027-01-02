#!/usr/bin/env bash
# codeo gate: a local, serialized merge queue. It validates a pull request against a fresh trial merge
# with the configured base branch on origin on this machine and merges it, one PR at a time.
#
#   gate.sh run <PR#> [--dry-run|--no-merge] [--allow-pr-dockerfile]   validate one PR and merge it
#   gate.sh next                               take the oldest queued PR and run it
#   gate.sh watch [--interval <s>] [--once]    loop next
#   gate.sh queue [<PR#>]                      validate PR eligibility and add the queue label via REST
#   gate.sh unqueue [<PR#>]                    remove the queue label from a PR via REST
#   gate.sh status                             print the effective settings, the lock holder (with active execution hosts) and the queue
#   gate.sh settings                           print the effective gate.* settings, one key=value per line
#   gate.sh config set <key> <value> | unset <key> | show   change or print this user's own settings for this repository
#                                              (user file codeo/gate.json under XDG_CONFIG_HOME when it is an absolute path,
#                                              else $HOME/.config; keys mode, macHost, macMode, prReview). Plumbing for doctor,
#                                              not in the codeo gate help: config get <key> prints the value (exit 0), 1 absent, 2 unusable
#   gate.sh -h | --help                        this text
#
# Settings (.codeo/config.json under gate): mode (github, the default, or local), macHost, macMode (off,
# advisory or required), linuxHost (ssh host or "pool"), linuxMode (off, optional or required), prReview
# (off, advisory or required), queueLabel (default ready-to-merge),
# appId (optional GitHub App integration_id for codeo/gate), requireApproval (optional bool; defaults to true
# when .github/rulesets/default-branch.json requires >= 1 approval with no bypass_actors, else false), and
# allowHostRunner (optional bool, default false, opting in to runner: "host" when requireApproval is active);
# CODEO_GATE_MAC_HOST overrides gate.macHost and CODEO_GATE_LINUX_HOST overrides gate.linuxHost. During a run,
# gate.* and review.* are read strictly from
# $main_wt/.codeo/config.json (never the invoking working tree). run (without --dry-run), next and watch refuse
# unless gate.mode is "local"; queue, unqueue and status need only gh, git and jq (no flock, setsid, tar or local mode).
#
# Solo admin bypass (lib/gate-bypass.sh): when a PR's reviewDecision is not empty, a merging run (run, next, watch;
# never --dry-run, --no-merge or queue) checks it before the first status, again with the trusted base config before
# any PR code runs, and again just before the merge and before each merge retry (re-reading origin/<base> and the PR
# head after the bypass check so a move during the check never merges over unvalidated commits). A required review
# that cannot be bypassed is a refusal (exit 2, the label kept, no comment; after the first status, codeo/gate is set
# to error). A head that moves during the check exits 3 with pending; an unreadable GitHub answer exits 4 (infra) and
# keeps the label (so next does not skip the PR). The merge adds --admin only when the last check needed the bypass,
# and the proof comment says so.
# next and watch also skip a REVIEW_REQUIRED PR that the freshly fetched base branch's config would refuse (a team,
# or requireApproval), so that a stale invoking checkout does not pick it again and again.
#
# Every run except --dry-run reports a codeo/gate commit status on the PR head: pending at the start, failure when a
# gate or the trial merge fails, pending again when the head or base moved or under --no-merge, and success only in a
# merging run, after the last re-check and just before the merge.
#
# Exit codes: 0 merged, queued/unqueued, a green --dry-run/--no-merge, or nothing queued; 1 a gate failed or the trial merge
# conflicted; 2 usage, an invalid setting, a missing prerequisite or a refused PR or mode; 3 the PR head or
# origin/main moved during the run; 4 infrastructure failure; 75 another run holds the lock.
# Every line printed starts "codeo gate: ".
set -uo pipefail

EX_FAIL=1
EX_USAGE=2
EX_MOVED=3
EX_INFRA=4
EX_BUSY=75

gate_script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib/env.sh
source "$gate_script_dir/../lib/env.sh"
# shellcheck source=../lib/engine.sh
source "$gate_script_dir/../lib/engine.sh"
# shellcheck source=../lib/gate-user.sh
source "$gate_script_dir/../lib/gate-user.sh"
# shellcheck source=../lib/ui.sh
source "$gate_script_dir/../lib/ui.sh"
# shellcheck source=../lib/redact.sh
source "$gate_script_dir/../lib/redact.sh"
# shellcheck source=../lib/gate-bypass.sh
source "$gate_script_dir/../lib/gate-bypass.sh"
# shellcheck source=../lib/time.sh
source "$gate_script_dir/../lib/time.sh"
# shellcheck source=../lib/gate-app.sh
source "$gate_script_dir/../lib/gate-app.sh"
# The plugin root above this script: the gatekeeper's own installed copy of review.sh and gate-mac.sh, never a PR's.
GATE_ROOT=$(cd "$gate_script_dir/.." && pwd)

die() {
    echo "codeo gate: $*" >&2
    exit "$EX_USAGE"
}

usage() {
    cat >&2 <<'USAGE'
codeo gate: usage: gate.sh run <PR#> [--dry-run|--no-merge] [--allow-pr-dockerfile] | next | watch [--interval <s>] [--once] | queue [<PR#>] | unqueue [<PR#>] | status | settings | config set <key> <value> | config unset <key> | config show
USAGE
    exit "$EX_USAGE"
}

# The active config file and tree root: starts at the invoking checkout for pre-run commands (settings, status,
# queue, unqueue) and switches strictly to $main_wt/.codeo/config.json as soon as wt_setup creates $main_wt.
gate_cfg_file=
gate_cfg_root=

# Prints the value of a config key from $gate_cfg_file (falling back to codeo_cfg if unset), empty when absent.
gate_cfg() {
    local v
    if [[ -n $gate_cfg_file ]]; then
        v=$(jq -r "$1" "$gate_cfg_file" 2> /dev/null) || return 0
        [[ -n $v && $v != null ]] || return 0
        printf '%s' "$v"
        return 0
    fi
    v=$(codeo_cfg "$1") || true
    printf '%s' "$v"
}

# gate_layer <key>: prints "<source> <value>" for a per-user key: the user layer, else the committed
# gate.<key>, else "default" with an empty value. A user layer that cannot be used dies (exit 2) with its reason.
gate_layer() {
    local key=$1 v rc=0
    # stdout carries only the value (rc 0); on rc 2 the reason is all that is printed
    v=$(gate_user_get "$key" 2>&1) || rc=$?
    if ((rc == 2)); then
        die "${v#codeo gate: }"
    fi
    if ((rc == 0)); then
        printf 'user %s' "$v"
        return 0
    fi
    v=$(gate_cfg ".gate.$key")
    if [[ -n $v ]]; then
        printf 'repo %s' "$v"
    else
        printf 'default'
    fi
}

# Sets g_mode, g_mac_host, g_mac_mode, g_linux_host, g_linux_mode, g_pr_review, g_label, g_app_id,
# g_require_approval, g_allow_host_runner, and the matching g_src_* (env, user, repo or default), or dies
# naming the bad key. Reads repo-level settings from $gate_cfg_file (and default-branch.json from
# $gate_cfg_root when requireApproval is omitted).
gate_settings_load() {
    local r why mac_mode_set linux_mode_set raw
    r=$(gate_layer mode) || exit "$?"
    g_src_mode=${r%% *}
    g_mode=
    [[ $r != *' '* ]] || g_mode=${r#* }
    if [[ -z $g_mode ]]; then
        g_mode=github
        g_src_mode=default
    fi
    r=$(gate_layer macHost) || exit "$?"
    g_src_mac_host=${r%% *}
    g_mac_host=
    [[ $r != *' '* ]] || g_mac_host=${r#* }
    if [[ -n ${CODEO_GATE_MAC_HOST:-} ]]; then
        g_mac_host=$CODEO_GATE_MAC_HOST
        g_src_mac_host="env"
    fi
    r=$(gate_layer macMode) || exit "$?"
    g_src_mac_mode=${r%% *}
    mac_mode_set=
    [[ $r != *' '* ]] || mac_mode_set=${r#* }
    r=$(gate_layer linuxHost) || exit "$?"
    g_src_linux_host=${r%% *}
    g_linux_host=
    [[ $r != *' '* ]] || g_linux_host=${r#* }
    if [[ -n ${CODEO_GATE_LINUX_HOST:-} ]]; then
        g_linux_host=$CODEO_GATE_LINUX_HOST
        g_src_linux_host="env"
    fi
    r=$(gate_layer linuxMode) || exit "$?"
    g_src_linux_mode=${r%% *}
    linux_mode_set=
    [[ $r != *' '* ]] || linux_mode_set=${r#* }
    r=$(gate_layer prReview) || exit "$?"
    g_src_pr_review=${r%% *}
    g_pr_review=
    [[ $r != *' '* ]] || g_pr_review=${r#* }
    if [[ -z $g_pr_review ]]; then
        g_pr_review=off
        g_src_pr_review=default
    fi
    g_label=$(gate_cfg .gate.queueLabel)
    g_src_label=repo
    if [[ -z $g_label ]]; then
        g_label=ready-to-merge
        g_src_label=default
    fi

    # Optional positive integer gate.appId (GitHub App integration_id pinning for codeo/gate).
    raw=$(jq -r 'if (.gate | type) == "object" and (.gate | has("appId")) and .gate.appId != null then
        if (.gate.appId | type) == "number" and (.gate.appId | floor) == .gate.appId and .gate.appId >= 1 then (.gate.appId | tostring)
        else "BAD" end
      else "" end' "$gate_cfg_file" 2> /dev/null) || raw=BAD
    [[ $raw != BAD ]] || die "gate.appId must be a positive integer"
    g_app_id=$raw

    # Optional boolean gate.requireApproval; defaults to true when .github/rulesets/default-branch.json requires
    # >= 1 approval with no bypass_actors (multi-developer repo), else false (preserving solo repos).
    raw=$(jq -r 'if (.gate | type) == "object" and (.gate | has("requireApproval")) and .gate.requireApproval != null then
        if (.gate.requireApproval | type) == "boolean" then (.gate.requireApproval | tostring)
        else "BAD" end
      else "" end' "$gate_cfg_file" 2> /dev/null) || raw=BAD
    [[ $raw != BAD ]] || die "gate.requireApproval must be a boolean (true or false)"
    if [[ -n $raw ]]; then
        g_require_approval=$raw
    elif [[ -n $gate_cfg_root && ! -L "$gate_cfg_root/.github/rulesets/default-branch.json" && -f "$gate_cfg_root/.github/rulesets/default-branch.json" ]] \
        && jq -e '([.rules[]? | select(.type == "pull_request") | .parameters.required_approving_review_count // 0] | max // 0) >= 1 and ((.bypass_actors // []) | length) == 0' \
            "$gate_cfg_root/.github/rulesets/default-branch.json" > /dev/null 2>&1; then
        g_require_approval=true
    else
        g_require_approval=false
    fi

    # Optional boolean gate.allowHostRunner (default false): explicit opt-in for runner: "host" in multi-dev repos.
    raw=$(jq -r 'if (.gate | type) == "object" and (.gate | has("allowHostRunner")) and .gate.allowHostRunner != null then
        if (.gate.allowHostRunner | type) == "boolean" then (.gate.allowHostRunner | tostring)
        else "BAD" end
      else "" end' "$gate_cfg_file" 2> /dev/null) || raw=BAD
    [[ $raw != BAD ]] || die "gate.allowHostRunner must be a boolean (true or false)"
    g_allow_host_runner=${raw:-false}

    why=$(gate_check_value mode "$g_mode") || die "$why"
    why=$(gate_check_value prReview "$g_pr_review") || die "$why"
    why=$(gate_check_value macHost "$g_mac_host") || die "$why"
    if [[ -n $mac_mode_set ]]; then
        g_mac_mode=$mac_mode_set
    elif [[ -n $g_mac_host ]]; then
        g_mac_mode=required
        g_src_mac_mode=default
    else
        g_mac_mode=off
        g_src_mac_mode=default
    fi
    why=$(gate_check_value macMode "$g_mac_mode") || die "$why"
    if [[ $g_mac_mode == required && -z $g_mac_host ]]; then
        die "gate.macMode is \"required\" but gate.macHost (or CODEO_GATE_MAC_HOST) is not set"
    fi
    why=$(gate_check_value linuxHost "$g_linux_host") || die "$why"
    if [[ -n $linux_mode_set ]]; then
        g_linux_mode=$linux_mode_set
    elif [[ -n $g_linux_host ]]; then
        g_linux_mode=optional
        g_src_linux_mode=default
    else
        g_linux_mode=off
        g_src_linux_mode=default
    fi
    why=$(gate_check_value linuxMode "$g_linux_mode") || die "$why"
    if [[ $g_linux_mode == required && -z $g_linux_host ]]; then
        die "gate.linuxMode is \"required\" but gate.linuxHost (or CODEO_GATE_LINUX_HOST) is not set"
    fi
}

gate_settings() {
    # codeo_die exits, so the probe runs in a subshell: it is the die below that must speak, and exit 2.
    [[ -n $CODEO_PROJECT_ROOT ]] || die "not inside a git repository"
    (_codeo_config_file) > /dev/null 2>&1 || die "no usable .codeo/config.json (is this a codeo project?)"
    gate_cfg_file=$(_codeo_config_file)
    gate_cfg_root=$CODEO_PROJECT_ROOT
    gate_settings_load
}

# gate_reload_trusted_settings <pr> <mode>: switch gate_cfg_file strictly to $main_wt/.codeo/config.json,
# reload gate.* settings from the trusted base branch, and re-verify mode and PR trust before any PR code runs.
gate_reload_trusted_settings() {
    local pr=$1 mode=$2 prev_label=$g_label
    local trusted="$main_wt/.codeo/config.json"
    if [[ -L $trusted || ! -f $trusted ]] || ! jq empty "$trusted" > /dev/null 2>&1; then
        die "trusted base branch ($gate_base_branch) has no usable .codeo/config.json"
    fi
    gate_cfg_file=$trusted
    gate_cfg_root=$main_wt
    gate_settings_load
    if [[ $mode != dry-run ]]; then
        gate_require_local "run"
        if [[ -n ${g_app_id:-} ]]; then
            if ! gate_app_init "$g_app_id" "$gate_repo" "$main_wt"; then
                echo "codeo gate: $GATE_APP_ERR; stopping before gates" >&2
                gate_status_sha=
                exit "$EX_INFRA"
            fi
        else
            gate_app_reset
        fi
    fi
    if [[ $g_label != "$prev_label" && -n ${PR_JSON:-} ]]; then
        if jq -e --arg l "$g_label" '(.labels // []) | any(.name == $l)' <<< "$PR_JSON" > /dev/null 2>&1; then
            PR_HAS_LABEL=1
        else
            PR_HAS_LABEL=0
        fi
    fi
    # before pr_trust, so that a requireApproval only the trusted config turns on also writes the error status
    if [[ $mode == merge ]]; then
        local brc=0
        pr_bypass_check "$pr" || brc=$?
        case $brc in
            0) ;;
            1) pr_bypass_stop ;;
            "$EX_MOVED")
                gate_report_moved
                exit "$EX_MOVED"
                ;;
            *) exit "$brc" ;;
        esac
    fi
    pr_trust "$pr"
}

# gate_print_settings [--sources]: the settings lines; with --sources each ends " (<source>)".
gate_print_settings() {
    if (($# == 0)); then
        printf 'mode=%s\nmacHost=%s\nmacMode=%s\nlinuxHost=%s\nlinuxMode=%s\nprReview=%s\nlabel=%s\n' \
            "$g_mode" "$g_mac_host" "$g_mac_mode" "$g_linux_host" "$g_linux_mode" "$g_pr_review" "$g_label"
    elif (($# == 1)) && [[ $1 == --sources ]]; then
        printf 'mode=%s (%s)\nmacHost=%s (%s)\nmacMode=%s (%s)\nlinuxHost=%s (%s)\nlinuxMode=%s (%s)\nprReview=%s (%s)\nlabel=%s (%s)\n' \
            "$g_mode" "$g_src_mode" "$g_mac_host" "$g_src_mac_host" "$g_mac_mode" "$g_src_mac_mode" \
            "$g_linux_host" "$g_src_linux_host" "$g_linux_mode" "$g_src_linux_mode" \
            "$g_pr_review" "$g_src_pr_review" "$g_label" "$g_src_label"
    else
        die "settings takes only --sources"
    fi
}

# Prints the directory for the gate's temporary state (under the git common dir), without creating it.
gate_state_dir() {
    local common
    common=$(git rev-parse --git-common-dir 2> /dev/null) || die "not inside a git repository"
    common=$(cd "$common" && pwd) || die "cannot resolve the git directory"
    printf '%s/codeo/gate\n' "$common"
}

# Exit 2 unless gh, git and jq are present (enough for queue, unqueue and status on any OS or container).
gate_gh_prereqs() {
    local tool
    for tool in gh git jq; do
        command -v "$tool" > /dev/null 2>&1 || die "$tool is required but not on PATH"
    done
}

# Exit 2 unless the programs a run needs are present.
gate_prereqs() {
    local tool
    for tool in flock gh git jq setsid; do
        command -v "$tool" > /dev/null 2>&1 || die "$tool is required but not on PATH"
    done
    # --wait (util-linux 2.24 or later) keeps the child's exit status when setsid has to fork
    setsid --wait true > /dev/null 2>&1 9>&- || die "setsid --wait is required (util-linux 2.24 or later)"
    # tar packs the stream for the Mac or remote Linux worker:
    local need_mac_tar=0 need_linux_tar=0
    if [[ $g_mac_mode != off ]]; then
        if jq -e '[.suites[]? | select((.runner // "host") == "macos")] | length > 0' "$gate_cfg_file" > /dev/null 2>&1 \
            || ! jq -e '(.suites // []) | length > 0' "$gate_cfg_file" > /dev/null 2>&1; then
            need_mac_tar=1
        fi
    fi
    if [[ $g_linux_mode != off ]]; then
        if jq -e '[.suites[]? | select((.runner // "host") != "macos")] | length > 0' "$gate_cfg_file" > /dev/null 2>&1 \
            || ! jq -e '(.suites // []) | length > 0' "$gate_cfg_file" > /dev/null 2>&1; then
            need_linux_tar=1
        fi
    fi
    if ((need_mac_tar == 1 || need_linux_tar == 1)) && ! command -v tar > /dev/null 2>&1; then
        if ((need_mac_tar == 1 && need_linux_tar == 0)); then
            die "tar is required for the mac gate (gate.macMode is \"$g_mac_mode\") but not on PATH"
        elif ((need_linux_tar == 1 && need_mac_tar == 0)); then
            die "tar is required for the remote linux gate (gate.linuxMode is \"$g_linux_mode\") but not on PATH"
        else
            die "tar is required for remote gate offloading (gate.macMode is \"$g_mac_mode\", gate.linuxMode is \"$g_linux_mode\") but not on PATH"
        fi
    fi
}

# Refuses (exit 2) a merging subcommand unless gate.mode is "local".
gate_require_local() {
    [[ $g_mode == local ]] || die "gate.mode is \"$g_mode\"; set it to \"local\" (codeo gate config set mode local, or gate.mode in .codeo/config.json) to use $1"
}

gate_lock_held=0
gate_run_file=
gate_state=
gate_active_container=
gate_active_compose_proj=
gate_active_compose_file=
gate_active_suite_wt=
gate_allow_pr_dockerfile=0
gate_require_labeler=0

# gate_remove_tree <dir>: removes a suite checkout or a linked worktree. A checkout is a repository of its
# own, so rm does it; git is asked first only for a linked worktree (.git is a file), and never inside <dir>.
gate_remove_tree() {
    [[ -e $1 ]] || return 0
    if [[ -f $1/.git ]]; then
        git worktree remove --force "$1" > /dev/null 2>&1 9>&- || true
    fi
    rm -rf "$1" 2> /dev/null || { chmod -R u+rwX "$1" 2> /dev/null; rm -rf "$1"; } || true
}

# gate_container_teardown: stop/remove any active container-runner container, Compose sidecar stack,
# and per-suite isolated checkout.
gate_container_teardown() {
    local cid nid
    if [[ -n ${gate_active_container:-} ]]; then
        docker rm -f "$gate_active_container" > /dev/null 2>&1 9>&- < /dev/null || true
        gate_active_container=
    fi
    if [[ -n ${gate_active_compose_proj:-} ]]; then
        if [[ -n ${gate_active_compose_file:-} && -f $gate_active_compose_file ]]; then
            docker compose -p "$gate_active_compose_proj" -f "$gate_active_compose_file" \
                --project-directory "$(dirname "$gate_active_compose_file")" \
                down -v --remove-orphans > /dev/null 2>&1 9>&- < /dev/null ||
                docker compose -p "$gate_active_compose_proj" down -v --remove-orphans > /dev/null 2>&1 9>&- < /dev/null || true
        else
            docker compose -p "$gate_active_compose_proj" down -v --remove-orphans > /dev/null 2>&1 9>&- < /dev/null || true
        fi
        while IFS= read -r cid; do
            [[ -n $cid ]] || continue
            docker rm -f "$cid" > /dev/null 2>&1 9>&- < /dev/null || true
        done < <(docker ps -aq --filter "label=com.docker.compose.project=$gate_active_compose_proj" 2> /dev/null 9>&- < /dev/null || true)
        while IFS= read -r nid; do
            [[ -n $nid ]] || continue
            docker network rm "$nid" > /dev/null 2>&1 9>&- < /dev/null || true
        done < <(docker network ls -q --filter "label=com.docker.compose.project=$gate_active_compose_proj" 2> /dev/null 9>&- < /dev/null || true)
        gate_active_compose_proj=
        gate_active_compose_file=
    fi
    if [[ -n ${gate_active_suite_wt:-} ]]; then
        gate_remove_tree "$gate_active_suite_wt"
        gate_active_suite_wt=
    fi
}

# Removes the temporary worktrees and the refs/codeo-gate/* refs. Safe to call twice; it is the EXIT trap's
# work and the sweep of a crashed run's leftovers.
wt_cleanup() {
    [[ -n $gate_state ]] || return 0
    local d ref
    for d in "$gate_state"/main-* "$gate_state"/trial-*; do
        gate_remove_tree "$d"
    done
    rm -rf "${gate_state:?}"/macb-* "${gate_state:?}"/linuxb-* "${gate_state:?}"/compose-* # remote bundles and Compose temp files
    git worktree prune > /dev/null 2>&1 || true
    while read -r ref; do
        [[ -z $ref ]] || git update-ref -d "$ref" > /dev/null 2>&1 || true
    done < <(git for-each-ref --format='%(refname)' refs/codeo-gate 2> /dev/null)
    return 0
}

# gate_kill_group <pgid>: TERM the gate's whole process group (the process alone when it has not made its group
# yet), give it about 3 seconds, then KILL what is left, so nothing is still writing into a worktree when it is
# removed.
gate_kill_group() {
    local pgid=$1 i target rr
    target=-$pgid
    if ! kill -TERM -- "$target" > /dev/null 2>&1; then
        # no such group yet: the TERM landed between the fork and the child's setsid, so end the process itself
        target=$pgid
        kill -TERM -- "$target" > /dev/null 2>&1 || return 0
    fi
    for ((i = 0; i < 30; i++)); do
        kill -0 -- "$target" > /dev/null 2>&1 || return 0
        rr=0
        read -r -t 0.1 _ 2> /dev/null <> <(:) || rr=$?
        if ((rr <= 128)); then
            if command -v sleep > /dev/null 2>&1; then
                sleep 0.1 2> /dev/null || sleep 1 2> /dev/null || break
            else
                break
            fi
        fi
    done
    kill -KILL -- "$target" > /dev/null 2>&1 || true
}

gate_prog_spin_pid=
gate_prog_spin_owner=
gate_run_pid=
gate_run_pr=
gate_run_started=
gate_run_t0=0
GATE_LINUX_HOST_ACTIVE=
GATE_LINUX_FALLBACK_REASON=
GATE_MAC_HOST_ACTIVE=
GATE_LINUX_EXEC_HOST=
GATE_LINUX_EXEC_FALLBACK=
GATE_MAC_EXEC_HOST=

# gate_inline_code <text>: sanitize <text> for safe single-line inline code spans in PR comments
# (redacts credentials, collapses whitespace/control chars, replaces backticks, caps at 200 chars).
gate_inline_code() {
    local s
    s=$(printf '%s' "${1:-}" | LC_ALL=C tr '\r\n\t' '   ' | LC_ALL=C tr -d '\000-\037\177' | redact_text | tr '`' "'")
    s=$(printf '%s' "$s" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')
    printf '%s' "${s:0:200}"
}

# gate_run_write <phase>: atomically replace gate.run with pid, pr, started, current phase, and any active
# Linux/macOS execution hosts (plus fallback reason) so readers (codeo gate status) never see a partial file.
# Works regardless of CODEO_PROGRESS.
gate_run_write() {
    local phase=${1:-} tmp lhost="" lfall="" mhost=""
    [[ -n ${gate_run_file:-} && -n ${gate_run_started:-} ]] || return 0
    if [[ -n ${GATE_LINUX_HOST_ACTIVE:-} ]]; then
        lhost=$(printf '%s' "$GATE_LINUX_HOST_ACTIVE" | LC_ALL=C tr '\r\n\t' '   ' | LC_ALL=C tr -d '\000-\037\177')
    fi
    if [[ -n ${GATE_LINUX_FALLBACK_REASON:-} ]]; then
        lfall=$(printf '%s' "$GATE_LINUX_FALLBACK_REASON" | LC_ALL=C tr '\r\n\t' '   ' | LC_ALL=C tr -d '\000-\037\177' | redact_text)
    fi
    if [[ -n ${GATE_MAC_HOST_ACTIVE:-} ]]; then
        mhost=$(printf '%s' "$GATE_MAC_HOST_ACTIVE" | LC_ALL=C tr '\r\n\t' '   ' | LC_ALL=C tr -d '\000-\037\177')
    fi
    tmp="$gate_run_file.tmp.${gate_run_pid:-$$}.${BASHPID:-$$}"
    if {
        printf 'pid=%s\npr=%s\nstarted=%s\nphase=%s\n' "${gate_run_pid:-$$}" "${gate_run_pr:-}" "$gate_run_started" "$phase"
        [[ -z $lhost ]] || printf 'linux_host=%s\n' "$lhost"
        [[ -z $lfall ]] || printf 'linux_fallback=%s\n' "$lfall"
        [[ -z $mhost ]] || printf 'mac_host=%s\n' "$mhost"
    } > "$tmp" 2> /dev/null; then
        mv -f "$tmp" "$gate_run_file" 2> /dev/null || rm -f "$tmp"
    else
        rm -f "$tmp"
    fi
}

# gate_fmt_secs <secs>: format elapsed seconds as "48s" or "1m 48s" (delegates to lib/ui.sh).
gate_fmt_secs() {
    ui_fmt_secs "$1"
}

# gate_parse_progress <log-file>: parse "[done/total] <name> ok|FAIL (<secs>s)" lines and mac completion
# from <log-file>; prints 6 tab-separated fields: done, total, failed, last_file, first_fail, mac_done.
gate_parse_progress() {
    local f=$1
    if [[ -z $f || ! -r $f ]]; then
        printf '0\t0\t0\t\t\t\n'
        return 0
    fi
    awk '
        /^\[[0-9]+\/[0-9]+\] [^ ]+ (ok|FAIL) \([0-9]+s\)$/ {
            s = $1; gsub(/^\[|\]$/, "", s)
            split(s, a, "/")
            done = a[1] + 0; total = a[2] + 0
            last = $2
            if ($3 == "FAIL") {
                failed++
                if (first_fail == "") first_fail = $2
            }
            next
        }
        /^mac-check: suites ok / || /^gate-mac: suites ok$/ { mac_done = "ok"; next }
        /^mac-check: suites FAILED / || /^gate-mac: suite .* FAIL/ { mac_done = "FAILED"; next }
        END { printf "%d\t%d\t%d\t%s\t%s\t%s\n", done + 0, total + 0, failed + 0, last, first_fail, mac_done }
    ' "$f" 2> /dev/null || printf '0\t0\t0\t\t\t\n'
}

gate_prog_is_tty() {
    [[ -t 2 && ${CODEO_PROGRESS:-} != 0 ]]
}

gate_prog_use_color() {
    gate_prog_is_tty && [[ -z ${NO_COLOR:-} ]]
}

gate_prog_spin_stop() {
    if [[ -n $gate_prog_spin_pid ]]; then
        [[ "${BASH_SUBSHELL:-0}" == "${gate_prog_spin_owner:-0}" ]] || return 0
        local spin_pid=$gate_prog_spin_pid child
        # Bash (seen on 4.4, 5.2 and 5.3) can drop a SIGTERM delivered during initialize_subshell()
        # when the parent has a TERM trap installed, deadlocking wait; SIGKILL cannot be caught or
        # dropped. Freeze and reap any direct sleep child first (the fallback path when <> <(:) is
        # refused on macOS/BSD).
        kill -STOP "$spin_pid" > /dev/null 2>&1 || true
        if command -v pgrep > /dev/null 2>&1; then
            for child in $(pgrep -P "$spin_pid" 2> /dev/null || true); do
                kill -KILL "$child" > /dev/null 2>&1 || true
            done
        fi
        kill -KILL "$spin_pid" > /dev/null 2>&1 || true
        wait "$spin_pid" > /dev/null 2>&1 || true
        gate_prog_spin_pid=
        gate_prog_spin_owner=
        [[ -z ${gate_run_file:-} ]] || rm -f "$gate_run_file.tmp.${gate_run_pid:-$$}.$spin_pid"
        if gate_prog_is_tty; then
            if gate_prog_use_color; then
                ui_cursor_show
                printf '\r\033[K' >&2 2> /dev/null || true
            else
                printf '\r%96s\r' '' >&2 2> /dev/null || true
            fi
        fi
    fi
    ui_cursor_show
}

# gate_prog_notice <kind:warn|pass|fail> <phase> <text>: emit a lasting notice line (clearing the active
# TTY spinner line first when on a terminal; plain line with no ANSI/CR otherwise).
gate_prog_notice() {
    local kind=$1 phase=$2 text=$3 mark='!' code=31
    [[ ${CODEO_PROGRESS:-} != 0 ]] || return 0
    case $kind in
        pass) mark='✓' code=32 ;;
        fail) mark='✗' code=31 ;;
        *) mark='!' code=31 ;;
    esac
    if gate_prog_use_color; then
        printf '\r\033[K  \033[%sm%s\033[0m %-16s %s\n' "$code" "$mark" "$phase" "$text" >&2 2> /dev/null || true
    elif gate_prog_is_tty; then
        printf '\r%96s\r  %s %-16s %s\n' '' "$mark" "$phase" "$text" >&2 2> /dev/null || true
    else
        printf 'codeo gate: %-16s %s\n' "$phase" "$text" >&2 2> /dev/null || true
    fi
}

# gate_prog_spin_start <phase> <base_msg> [<linux_log>] [<mac_log>] [<mac_host>] [<linux_host>]:
# Background watcher for an active phase: updates gate.run with live test/Mac counts (even when
# CODEO_PROGRESS=0), draws live progress on a TTY, emits early-failure and Mac-finished notices, and
# prints plain periodic heartbeats on non-TTY stderr (every CODEO_GATE_HEARTBEAT seconds, default 30).
gate_prog_spin_start() {
    local phase=$1 base_msg=$2 llog=${3:-} mlog=${4:-} mhost=${5:-} lhost=${6:-}
    if [[ -n $gate_prog_spin_pid && "${BASH_SUBSHELL:-0}" != "${gate_prog_spin_owner:-0}" ]]; then
        return 0
    fi
    gate_prog_spin_stop
    # When CODEO_PROGRESS=0 and there are no progress logs to follow, no watcher is needed.
    if [[ ${CODEO_PROGRESS:-} == 0 && -z $llog && -z $mlog ]]; then
        return 0
    fi
    local hb=${CODEO_GATE_HEARTBEAT:-30}
    [[ $hb =~ ^[1-9][0-9]*$ ]] || hb=30
    local use_utf8=0 tick=1
    if gate_prog_is_tty; then
        ui_is_utf8 && use_utf8=1
        tick=0.12
        ui_cursor_hide
    fi
    (
        sp=""
        trap '[ -z "$sp" ] || kill "$sp" 2>/dev/null || true; exit 0' INT TERM HUP
        local i=0 start_s=$SECONDS elapsed=0 last_poll=-1 next_hb=$hb f ef line rphase rr
        local l_done=0 l_tot=0 l_fail=0 l_last="" l_ff=""
        local m_done=0 m_tot=0 m_fail=0 m_last="" m_ff="" m_md=""
        local l_fail_noted=0 m_fail_noted=0 m_done_noted=0 last_rphase=""
        local is_tty=0
        gate_prog_is_tty && is_tty=1
        while :; do
            elapsed=$((SECONDS - start_s))
            if ((elapsed != last_poll)); then
                last_poll=$elapsed
                if [[ -n $llog ]]; then
                    IFS=$'\t' read -r l_done l_tot l_fail l_last l_ff _ <<< "$(gate_parse_progress "$llog")"
                fi
                if [[ -n $mlog ]]; then
                    IFS=$'\t' read -r m_done m_tot m_fail m_last m_ff m_md <<< "$(gate_parse_progress "$mlog")"
                fi
            fi
            ef=$(gate_fmt_secs "$elapsed")
            # Build phase string for gate.run and live display line.
            rphase=$phase
            line=$base_msg
            if [[ -n $llog ]]; then
                if ((l_tot > 0)); then
                    line="$l_done/$l_tot ($l_fail failed)"
                    [[ -z $l_last ]] || line+=" · last: $l_last"
                    [[ -z $lhost ]] || line+=" on $lhost"
                    rphase="$phase ($l_done/$l_tot)"
                else
                    line=$base_msg
                    rphase=$phase
                fi
                if [[ -n $mlog ]]; then
                    if [[ $m_md == ok ]]; then
                        line+=" [mac: done on $mhost]"
                        rphase+=" + mac (done)"
                    elif [[ $m_md == FAILED ]]; then
                        line+=" [mac: failed on $mhost]"
                        rphase+=" + mac (failed)"
                    elif ((m_tot > 0)); then
                        line+=" [mac: $m_done/$m_tot on $mhost]"
                        rphase+=" + mac ($m_done/$m_tot)"
                    else
                        line+=" [mac: running on $mhost]"
                        rphase+=" + mac"
                    fi
                fi
            elif [[ $phase == mac ]]; then
                if ((m_tot > 0)); then
                    line="$m_done/$m_tot ($m_fail failed)"
                    [[ -z $m_last ]] || line+=" · last: $m_last"
                    line+=" on $mhost"
                    rphase="mac ($m_done/$m_tot)"
                else
                    line=$base_msg
                    rphase="mac"
                fi
            fi
            if [[ $rphase != "$last_rphase" ]]; then
                gate_run_write "$rphase"
                last_rphase=$rphase
            fi
            # Early failure and Mac-finished lasting notices (both TTY and non-TTY, when progress is enabled).
            if [[ ${CODEO_PROGRESS:-} != 0 ]]; then
                if ((l_fail > 0 && l_fail_noted == 0)); then
                    l_fail_noted=1
                    gate_prog_notice warn "$phase" "first failure: $l_ff ($l_done/$l_tot, $ef)"
                fi
                if ((m_fail > 0 && m_fail_noted == 0)); then
                    m_fail_noted=1
                    gate_prog_notice warn mac "first failure on $mhost: $m_ff ($m_done/$m_tot, $ef)"
                fi
                if [[ -n $llog && -n $mlog && -n $m_md && $m_done_noted -eq 0 ]]; then
                    m_done_noted=1
                    if [[ $m_md == ok ]]; then
                        gate_prog_notice pass mac "finished on $mhost while $phase still running ($ef)"
                    else
                        gate_prog_notice fail mac "failed on $mhost while $phase still running ($ef)"
                    fi
                fi
                if ((is_tty)); then
                    if ((use_utf8)); then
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
                    if [[ -z ${NO_COLOR:-} ]]; then
                        printf '\r  \033[36m%s\033[0m %-16s %s (%s)\033[K' "$f" "$phase" "$line" "$ef" >&2 2> /dev/null || exit 0
                    else
                        printf '\r  %s %-16s %s (%s)   ' "$f" "$phase" "$line" "$ef" >&2 2> /dev/null || exit 0
                    fi
                elif ((elapsed >= next_hb)); then
                    printf 'codeo gate: %-16s %s (%s)\n' "$phase" "$line" "$ef" >&2 2> /dev/null || exit 0
                    next_hb=$((elapsed + hb))
                fi
            fi
            # Pure-bash tick on Bash 4+ (no external sleep child, never touches test sleep stubs);
            # fall back to sleep only when <> <(:) is refused (rr <= 128, e.g., macOS/BSD).
            rr=0
            if [[ ${BASH_VERSINFO[0]:-0} -ge 4 ]]; then
                read -r -t "$tick" _ 2> /dev/null <> <(:) || rr=$?
            fi
            if ((rr <= 128)); then
                command -v sleep > /dev/null 2>&1 || exit 0
                sleep "$tick" &
                sp=$!
                wait "$sp" || exit 0
                sp=""
            fi
            i=$((i + 1))
        done
    ) < /dev/null 9>&- &
    gate_prog_spin_pid=$!
    gate_prog_spin_owner=${BASH_SUBSHELL:-0}
}

# gate_prog_start <phase> <msg> [<linux_log>] [<mac_log>] [<mac_host>] [<linux_host>]: announce a phase on stderr, update
# gate.run, and start the live progress/heartbeat watcher.
gate_prog_start() {
    local phase=$1 msg=$2 llog=${3:-} mlog=${4:-} mhost=${5:-} lhost=${6:-}
    gate_run_write "$phase"
    if [[ ${CODEO_PROGRESS:-} != 0 ]]; then
        if ! gate_prog_is_tty; then
            printf 'codeo gate: %-16s %s\n' "$phase" "$msg" >&2 2> /dev/null || true
        fi
    fi
    gate_prog_spin_start "$phase" "$msg" "$llog" "$mlog" "$mhost" "$lhost"
}

# gate_prog_settle <pass|fail|skip> <phase> <detail> <secs>: settle a completed phase on stderr.
gate_prog_settle() {
    local kind=$1 phase=$2 detail=$3 secs=$4 mark code="" ef
    gate_prog_spin_stop
    [[ ${CODEO_PROGRESS:-} != 0 ]] || return 0
    ef=$(gate_fmt_secs "$secs")
    case $kind in
        pass) mark='✓' code=32 ;;
        fail) mark='✗' code=31 ;;
        *) mark='-' code=33 ;;
    esac
    if gate_prog_use_color; then
        printf '  \033[%sm%s\033[0m %-16s %s (%s)\n' "$code" "$mark" "$phase" "$detail" "$ef" >&2 2> /dev/null || true
    elif gate_prog_is_tty; then
        printf '  %s %-16s %s (%s)\n' "$mark" "$phase" "$detail" "$ef" >&2 2> /dev/null || true
    else
        printf 'codeo gate: %-16s %s (%s)\n' "$phase" "$detail" "$ef" >&2 2> /dev/null || true
    fi
}

gate_cleanup() {
    local rc=$?
    gate_prog_spin_stop
    if [[ -n $gate_child ]]; then
        gate_kill_group "$gate_child"
        gate_child=
    fi
    if [[ -n $gate_mac_child ]]; then
        gate_kill_group "$gate_mac_child"
        gate_mac_child=
    fi
    gate_container_teardown
    # a run that stops here must not leave a success it never merged on, nor pending after an infrastructure failure
    if [[ -n $gate_status_sha ]] &&
        { ((rc == EX_INFRA)) || [[ -n $gate_status_owed ]] || { [[ $gate_status_last == success ]] && ((rc != 0)); }; }; then
        local pr_state=
        if [[ $gate_status_last == success && -n $gate_pr_number && -n $gate_repo ]]; then
            pr_state=$(gh pr view "$gate_pr_number" --repo "$gate_repo" --json state --jq .state 2> /dev/null 9>&-) || pr_state=
        fi
        if [[ $pr_state != MERGED ]]; then
            gate_status_warn error "${gate_status_owed:-run stopped before the merge; not merged}"
        fi
        gate_status_sha=
    fi
    if ((gate_lock_held)); then
        wt_cleanup
        rm -f "$gate_run_file" "$gate_run_file".tmp.*
    fi
}

# Takes the lock (fd 9) without waiting, then writes gate.run. Returns 75 and prints the holder when busy.
# Children started by a run must be started with 9>&- so that they never keep the lock.
gate_lock_take() {
    local pr=${1:-} phase=${2:-starting} state pid hpr
    state=$(gate_state_dir) || exit "$EX_USAGE"
    mkdir -p "$state" || die "cannot create $state"
    exec 9> "$state/gate.lock"
    if ! flock -n 9; then
        pid=$(sed -n 's/^pid=//p' "$state/gate.run" 2> /dev/null | head -n 1)
        hpr=$(sed -n 's/^pr=//p' "$state/gate.run" 2> /dev/null | head -n 1)
        if [[ -n $pid ]]; then
            if [[ $hpr =~ ^[1-9][0-9]*$ ]]; then
                echo "codeo gate: busy: PR #$hpr by pid $pid"
            else
                echo "codeo gate: busy: another run holds the lock (pid $pid)"
            fi
        else
            echo "codeo gate: busy: another run holds the lock"
        fi
        return "$EX_BUSY"
    fi
    gate_run_file=$state/gate.run
    gate_state=$state
    gate_lock_held=1
    gate_run_pid=$$
    gate_run_pr=$pr
    gate_run_started=$(date +%s)
    gate_run_t0=$SECONDS
    GATE_LINUX_HOST_ACTIVE= GATE_LINUX_FALLBACK_REASON= GATE_MAC_HOST_ACTIVE=
    wt_cleanup # sweep what a crashed run left
    gate_run_write "$phase"
    return 0
}

# Prints a refusal and exits 2.
gate_refuse() {
    echo "codeo gate: refused: $*" >&2
    exit "$EX_USAGE"
}

gate_pr_number=
gate_run_mode=merge
gate_gates=(qc-verdict)
gate_child=
gate_mac_child=

# gate_key <name>: normalize a gate/suite name into a safe shell identifier fragment.
gate_key() {
    local k=${1//[^A-Za-z0-9_]/_}
    printf '%s' "$k"
}

# gate_res <name>: prints "<result> <seconds>s" for a gate that has a result, nothing otherwise.
gate_res() {
    local k
    k=$(gate_key "$1")
    local v=RES_$k s=SECS_$k
    [[ -n ${!v:-} ]] || return 0
    printf '%s %ss' "${!v}" "${!s:-0}"
}

# gate_fence <text>: prints a code fence (backticks) longer than the longest backtick run in <text>, at least 3.
gate_fence() {
    local longest n fence
    longest=$(printf '%s' "$1" | grep -o '`*' | awk '{ if (length($0) > m) m = length($0) } END { print m + 0 }')
    n=$((longest + 1))
    ((n >= 3)) || n=3
    printf -v fence '%*s' "$n" ''
    printf '%s' "${fence// /\`}"
}

# GATE_JQ_NEUTRAL: a jq definition, `c`, for text that came from a pull request or a model: whitespace runs and
# control characters become one space, "@" and "<" and "#<digit>" are neutralised so that no mention, markup or
# cross-reference fires, and the result is at most 400 characters.
# shellcheck disable=SC2016  # a jq program
GATE_JQ_NEUTRAL='def c: (if type == "string" then . else "" end) | gsub("[\\p{Cc}\\s]+"; " ") | gsub("@"; "@\u200b")
    | gsub("<"; "\u2039") | gsub("#(?<d>[0-9])"; "#\u200b" + .d) | .[0:400];'

# gate_names_md: reads names, one per line, on stdin; prints them neutralised (at most 20, then "(N more)"),
# the whole at most 2000 bytes, in a code fence no name can close. Prints nothing when there is no name.
gate_names_md() {
    local text fence LC_ALL=C
    # shellcheck disable=SC2016  # a jq program
    text=$(jq -Rrn "$GATE_JQ_NEUTRAL"'[inputs | select(length > 0)] as $l
        | ($l[:20][] | c), (if ($l | length) > 20 then "(\(($l | length) - 20) more)" else empty end)' 2> /dev/null) ||
        text="(the names could not be rendered)"
    [[ -n $text ]] || return 0
    if ((${#text} > 2000)); then
        text=$(printf '%s' "$text" | head -c 2000 | sed '$d')$'\n[truncated]'
    fi
    fence=$(gate_fence "$text")
    printf '%s\n%s\n%s' "$fence" "$text" "$fence"
}

# gate_compose_comment <file> <head-text> <label> <logfile|-> [<lines>]: writes a PR comment: <head-text>, then
# (when a log is given) <label> and the last <lines> (default 40) lines of the log in a code fence that no line
# of the log can close. The whole body is capped at 60000 bytes (GitHub rejects about 65k): the log tail is cut
# from its top first, with a "[truncated]" line.
gate_compose_comment() {
    local file=$1 head=$2 label=$3 log=${4:--} lines=${5:-40}
    local max=60000 tail_txt= fence pre post fixed allow
    local LC_ALL=C # byte semantics for ${#...} and the cuts below; restored when the function returns
    if [[ $log != - && -f $log ]]; then
        tail_txt=$(tail -n "$lines" "$log" | tr -d '\0' | redact_text)
    fi
    if [[ -z $tail_txt ]]; then
        printf '%s\n' "${head:0:$max}" > "$file"
        return 0
    fi
    fence=$(gate_fence "$tail_txt")
    pre=$head$'\n\n'$label$'\n\n'$fence$'\n'
    post=$'\n'$fence
    fixed=$((${#pre} + ${#post} + ${#fence} + 40))
    if ((fixed >= max)); then
        printf '%s\n' "${head:0:$max}" > "$file"
        return 0
    fi
    allow=$((max - fixed))
    if ((${#tail_txt} > allow)); then
        tail_txt=${tail_txt: -allow}
        tail_txt="[truncated]"$'\n'${tail_txt#*$'\n'}
    fi
    printf '%s%s%s\n' "$pre" "$tail_txt" "$post" > "$file"
}

# gate_results_table: prints the gate results as a markdown table (nothing when none ran).
gate_results_table() {
    local g r rows=
    for g in "${gate_gates[@]}" mac review; do
        r=$(gate_res "$g")
        [[ -z $r ]] || rows+="| $g | ${r% *} | ${r#* } |"$'\n'
    done
    [[ -z $rows ]] || printf '| gate | result | time |\n|---|---|---|\n%s' "$rows"
}

# gate_comment_body <gate> <logfile|-> <file>: writes the failure comment for the PR.
gate_comment_body() {
    local gate=$1 log=$2 file=$3 head table
    head="<!-- codeo-gate -->"$'\n'
    head+="**codeo gate: \`$gate\` failed** for PR #$gate_pr_number. The PR stays out of the queue until the label is put back."$'\n\n'
    head+="- base (\`$gate_base_branch\`): \`${BASE_SHA:-unknown}\`"$'\n'
    head+="- PR head: \`${PR_HEAD:-unknown}\`"
    [[ -z ${TRIAL_SHA:-} ]] || head+=$'\n'"- trial merge: \`$TRIAL_SHA\`"
    if [[ -n ${FAIL_TEXT:-} ]]; then
        local fail_red
        fail_red=$(printf '%s' "$FAIL_TEXT" | redact_text)
        head+=$'\n\n'"$fail_red"
    fi
    table=$(gate_results_table)
    [[ -z $table ]] || head+=$'\n\n'"$table"
    gate_compose_comment "$file" "$head" "Last lines of the \`$gate\` log:" "$log" 40
}

# gate_log_tail <logfile> <lines>: prints the last lines of a log for stderr, one "codeo gate: | " line each, with
# the control characters (except newlines) removed: a log is the pull request's or the Mac's text.
gate_log_tail() {
    tail -n "$2" "$1" 2> /dev/null | LC_ALL=C tr -d '\000-\010\013-\037\177' | sed 's/^/codeo gate: | /' >&2
}

gate_label_stuck=0 # 1 when a failed gate could not take the label off (see gate_fail)

# gate_fail <gate> <logfile|->: reports a failed gate on stderr (FAIL_TEXT, then the tail of the log) and,
# unless --dry-run, takes the PR out of the queue (label off) and comments on it. Returns 1.
gate_fail() {
    local gate=$1 log=${2:--} body edit_err label_enc
    echo "codeo gate: $gate failed" >&2
    [[ -z ${FAIL_TEXT:-} ]] || sed 's/^/codeo gate: /' <<< "$FAIL_TEXT" >&2
    if [[ $log != - && -f $log ]]; then
        gate_log_tail "$log" 20
    fi
    if [[ $gate_run_mode != dry-run && -n $gate_pr_number ]]; then
        gate_status_warn failure "gate $gate failed"
        gate_status_sha=
        mkdir -p "$gate_state/logs/$gate_pr_number"
        body=$gate_state/logs/$gate_pr_number/comment.md
        gate_comment_body "$gate" "$log" "$body"
        if ! edit_err=$(gh pr edit "$gate_pr_number" --repo "$gate_repo" --remove-label "$g_label" 2>&1 9>&-); then
            if [[ $edit_err == *projectCards* || $edit_err == *"Projects (classic)"* ]]; then
                label_enc=$(jq -rn --arg l "$g_label" '$l | @uri')
                gh api -X DELETE "repos/$gate_repo/issues/$gate_pr_number/labels/$label_enc" > /dev/null 2>&1 9>&- || {
                    echo "codeo gate: could not remove the label \"$g_label\" from PR #$gate_pr_number" >&2
                    gate_label_stuck=1
                }
            else
                echo "codeo gate: could not remove the label \"$g_label\" from PR #$gate_pr_number" >&2
                gate_label_stuck=1
            fi
        fi
        gh pr comment "$gate_pr_number" --repo "$gate_repo" --body-file "$body" > /dev/null 2>&1 9>&- ||
            echo "codeo gate: could not comment on PR #$gate_pr_number" >&2
    fi
    return "$EX_FAIL"
}

gate_repo=
gate_base_branch=

GATE_STATUS_CONTEXT=codeo/gate
gate_status_sha=  # the head whose status this run owns; empty when it writes none
gate_status_last= # the last state written
GATE_STATUS_ERR=  # the first line of gh's message for the last failed write
gate_status_owed= # the description of an error status a refusal still has to leave on the head

# gate_status <state> <description>: writes the commit status on gate_status_sha (the description cut to 140
# characters, GitHub's limit). Returns 0 when written or when the run owns no head, 1 when gh fails.
gate_status() {
    local state=$1 desc=${2:0:140} msg
    [[ -n $gate_status_sha ]] || return 0
    GATE_STATUS_ERR=
    # recorded before the call: a signal during it runs the EXIT trap before the line after it
    [[ $state != success ]] || gate_status_last=success
    if [[ -n ${g_app_id:-} ]]; then
        if [[ ${_GATE_APP_ID:-} != "$g_app_id" ]]; then
            GATE_STATUS_ERR="GitHub App $g_app_id token is not initialized (refusing operator fallback)"
            return 1
        fi
        if ! gate_app_post_status "$gate_repo" "$gate_status_sha" "$state" "$GATE_STATUS_CONTEXT" "$desc"; then
            GATE_STATUS_ERR=$GATE_APP_ERR
            return 1
        fi
    else
        if ! msg=$(gh api -X POST "repos/$gate_repo/statuses/$gate_status_sha" -f "state=$state" \
            -f "context=$GATE_STATUS_CONTEXT" -f "description=$desc" 2>&1 > /dev/null 9>&-); then
            GATE_STATUS_ERR=${msg%%$'\n'*}
            return 1
        fi
    fi
    gate_status_last=$state
}

# gate_status_warn <state> <description>: gate_status, where a failed write is only a warning. Returns 0.
gate_status_warn() {
    gate_status "$1" "$2" ||
        echo "codeo gate: warning: could not post the $GATE_STATUS_CONTEXT $1 status on ${gate_status_sha:0:12}: $GATE_STATUS_ERR" >&2
    return 0
}

# gate_status_phase <description>: update the pending codeo/gate description on a major phase transition.
# Never writes after success, never writes on --dry-run (gate_status_sha is empty), and a failure is a warning.
gate_status_phase() {
    [[ -n $gate_status_sha && $gate_status_last != success ]] || return 0
    gate_status_warn pending "$1"
}

# gate_status_perm_error <msg>: returns 0 when gh's error indicates a permanent permission/scope/resource failure
# (so running gates would only end in a failed success write), 1 for transient errors.
gate_status_perm_error() {
    local m=${1,,}
    [[ $m == *"http 401"* || $m == *"http 403"* || $m == *"http 404"* || $m == *"resource not accessible"* ||
        $m == *"forbidden"* || $m == *"unauthorized"* || $m == *"not found"* ||
        $m == *"must have push access"* || $m == *"insufficient scope"* ]]
}

# gate_repo_load: sets gate_repo (owner/name) and gate_base_branch from the config, or dies.
gate_repo_load() {
    local owner name
    owner=$(gate_cfg .repo.owner)
    name=$(gate_cfg .repo.name)
    [[ -n $owner && -n $name ]] || die "config has no repo.owner/repo.name"
    gate_repo=$owner/$name
    gate_base_branch=$(gate_cfg .baseBranch)
    gate_base_branch=${gate_base_branch:-main}
}

# pr_load <pr>: reads the PR once; sets PR_JSON, PR_HEAD, PR_BASE_REF, PR_AUTHOR, PR_STATE, PR_DRAFT, PR_CROSS,
# PR_HAS_LABEL, PR_REVIEW_DECISION.
pr_load() {
    local pr=$1 json
    gate_repo_load
    json=$(gh pr view "$pr" --repo "$gate_repo" \
        --json number,state,isDraft,baseRefName,headRefOid,isCrossRepository,author,labels,reviewDecision 2> /dev/null) || {
        echo "codeo gate: gh could not read PR #$pr" >&2
        exit "$EX_INFRA"
    }
    PR_JSON=$json
    PR_STATE=$(jq -r '.state // ""' <<< "$json" 2> /dev/null) || PR_STATE=
    PR_DRAFT=$(jq -r '.isDraft // false' <<< "$json" 2> /dev/null) || PR_DRAFT=
    PR_BASE_REF=$(jq -r '.baseRefName // ""' <<< "$json" 2> /dev/null) || PR_BASE_REF=
    PR_HEAD=$(jq -r '.headRefOid // ""' <<< "$json" 2> /dev/null) || PR_HEAD=
    PR_CROSS=$(jq -r '.isCrossRepository // false' <<< "$json" 2> /dev/null) || PR_CROSS=
    PR_AUTHOR=$(jq -r '.author.login // ""' <<< "$json" 2> /dev/null) || PR_AUTHOR=
    PR_REVIEW_DECISION=$(jq -r '.reviewDecision // ""' <<< "$json" 2> /dev/null) || PR_REVIEW_DECISION=
    if jq -e --arg l "$g_label" '(.labels // []) | any(.name == $l)' <<< "$json" > /dev/null 2>&1; then
        PR_HAS_LABEL=1
    else
        PR_HAS_LABEL=0
    fi
    if [[ ! $PR_HEAD =~ ^[0-9a-f]{40,64}$ ]]; then
        echo "codeo gate: gh returned no usable head commit for PR #$pr" >&2
        exit "$EX_INFRA"
    fi
}

GATE_PERM=

# gate_collaborator_perm <login>: queries the collaborator permission for <login> on $gate_repo.
# Sets GATE_PERM and returns 0 when found; sets GATE_PERM=not-collaborator and returns 1 on HTTP 404
# (e.g. dependabot[bot] or non-collaborator users, which callers skip cleanly with EX_USAGE); exits EX_INFRA
# (failing closed) on 5xx, rate-limit, auth, or transport errors.
gate_collaborator_perm() {
    local login=$1 enc out low rc=0
    GATE_PERM=
    enc=$(jq -rn --arg u "$login" '$u | @uri')
    out=$(gh api "repos/$gate_repo/collaborators/$enc/permission" --jq .permission 2>&1 9>&-) || rc=$?
    if ((rc == 0)); then
        GATE_PERM=$out
        return 0
    fi
    low=$(printf '%s' "$out" | LC_ALL=C tr '[:upper:]' '[:lower:]')
    if [[ $low == *"http 404"* || $low == *"404 not found"* || $low == *'"status":"404"'* || $low == *"is not a user"* ]]; then
        GATE_PERM=not-collaborator
        return 1
    fi
    echo "codeo gate: could not read the permission of $login (failing closed)" >&2
    exit "$EX_INFRA"
}

# pr_check_labeler <pr>: verifies via the GitHub issue events API that the user who most recently applied
# gate.queueLabel holds write, maintain, or admin permission (rejecting triage/read/non-collaborator labels).
pr_check_labeler() {
    local pr=$1 events_raw labeler
    if ! events_raw=$(gh api --paginate "repos/$gate_repo/issues/$pr/events?per_page=100" 2> /dev/null 9>&-); then
        echo "codeo gate: could not read label events for PR #$pr (failing closed)" >&2
        exit "$EX_INFRA"
    fi
    if ! labeler=$(jq -rs --arg l "$g_label" \
        '(add // []) | [.[] | select(.event == "labeled" and (.label.name // "") == $l)] | last | .actor.login // ""' \
        <<< "$events_raw" 2> /dev/null); then
        echo "codeo gate: could not parse label events for PR #$pr (failing closed)" >&2
        exit "$EX_INFRA"
    fi
    [[ -n $labeler ]] ||
        gate_refuse "PR #$pr label \"$g_label\" has no verifiable actor in issue events"
    [[ $labeler =~ ^[A-Za-z0-9][A-Za-z0-9-]*(\[bot\])?$ ]] ||
        gate_refuse "PR #$pr label \"$g_label\" has no usable actor login"
    if [[ $labeler != "$PR_AUTHOR" ]]; then
        if ! gate_collaborator_perm "$labeler"; then
            gate_refuse "PR #$pr label \"$g_label\" was applied by non-collaborator $labeler; write, maintain or admin is required"
        fi
        case $GATE_PERM in
            write | maintain | admin) ;;
            *) gate_refuse "PR #$pr label \"$g_label\" was applied by $labeler with \"$GATE_PERM\" permission; write, maintain or admin is required" ;;
        esac
    fi
}

# pr_trust: the gatekeeper runs the PR's own test code, so only same-repository PRs by a writer are accepted,
# plus APPROVED reviewDecision when gate.requireApproval is active and writer/maintainer/admin labeler verification
# whenever gate.queueLabel is present or selected from the queue.
pr_trust() {
    local pr=$1
    [[ $PR_STATE == OPEN ]] || gate_refuse "PR #$pr is not open (state: ${PR_STATE:-unknown})"
    [[ $PR_DRAFT != true ]] || gate_refuse "PR #$pr is a draft"
    [[ $PR_BASE_REF == "$gate_base_branch" ]] ||
        gate_refuse "PR #$pr targets \"$PR_BASE_REF\", not \"$gate_base_branch\""
    [[ $PR_CROSS != true ]] || gate_refuse "PR #$pr comes from a fork"
    [[ $PR_AUTHOR =~ ^[A-Za-z0-9][A-Za-z0-9-]*(\[bot\])?$ ]] ||
        gate_refuse "PR #$pr has no usable author login"
    if ! gate_collaborator_perm "$PR_AUTHOR"; then
        gate_refuse "$PR_AUTHOR is not a collaborator on $gate_repo; write, maintain or admin is required"
    fi
    case $GATE_PERM in
        write | maintain | admin) ;;
        *) gate_refuse "$PR_AUTHOR has \"$GATE_PERM\" permission; write, maintain or admin is required" ;;
    esac
    if [[ ${g_require_approval:-false} == true && $PR_REVIEW_DECISION != APPROVED ]]; then
        gate_refuse "PR #$pr is not approved (reviewDecision: ${PR_REVIEW_DECISION:-none}); gate.requireApproval requires APPROVED"
    fi
    if ((PR_HAS_LABEL || gate_require_labeler)); then
        pr_check_labeler "$pr"
    fi
}

# pr_bypass_check <pr>: returns 0 when the required review does not stand in the way of a merge of PR_HEAD, with
# GATE_BYPASS=1 when that merge needs the admin bypass; returns 1 (refused, reason printed), 3 (PR head moved),
# or 4 (infrastructure failure, message printed). A PR with no reviewDecision is not read again.
pr_bypass_check() {
    local brc=0
    GATE_BYPASS=0 GATE_BYPASS_USER= GATE_BYPASS_REASON=
    [[ -n $PR_REVIEW_DECISION ]] || return 0
    gate_bypass_eval "$gate_repo" "$gate_base_branch" "$1" "$PR_HEAD" "$gate_cfg_file" \
        "${g_require_approval:-false}" true || brc=$?
    case $brc in
        0) return 0 ;;
        3)
            gate_prog_spin_stop
            echo "codeo gate: $GATE_BYPASS_REASON; nothing merged" >&2
            return "$EX_MOVED"
            ;;
        4)
            gate_prog_spin_stop
            echo "codeo gate: could not check review bypass for PR #$1: $GATE_BYPASS_REASON" >&2
            return "$EX_INFRA"
            ;;
        *)
            gate_prog_spin_stop
            echo "codeo gate: refused: PR #$1 needs a review the gate cannot bypass: $GATE_BYPASS_REASON" >&2
            return 1
            ;;
    esac
}

# pr_bypass_stop: ends a run whose pr_bypass_check failed after the first status write: codeo/gate becomes error
# (when that write fails, gate_cleanup tries it again) and the run exits 2.
pr_bypass_stop() {
    gate_status_owed="not merged: $GATE_BYPASS_REASON"
    gate_status_warn error "$gate_status_owed"
    [[ $gate_status_last != error ]] || gate_status_sha=
    exit "$EX_USAGE"
}

# queued_base_check <pr>: for a queued REVIEW_REQUIRED PR, returns 1 (with the refusal printed) when the freshly
# fetched base branch's config has a team or turns requireApproval on, or cannot be read: the run will judge the PR
# by that config, whatever the invoking checkout holds. Returns 0 for any other PR, without reading anything.
# It changes gate_cfg_file and the settings, so it runs in queued_pr's subshell only.
queued_base_check() {
    local pr=$1 dir=$gate_state/queued-base ref=refs/codeo-gate/queued checkout_cfg=$gate_cfg_file why=
    local checkout_require=${g_require_approval:-false} rules=.github/rulesets/default-branch.json entry
    [[ $PR_REVIEW_DECISION == REVIEW_REQUIRED ]] || return 0
    rm -rf "${dir:?}"
    if ! { mkdir -p "$dir/.codeo" "$dir/.github/rulesets" &&
        GIT_TERMINAL_PROMPT=0 git fetch -q --no-tags origin "+refs/heads/$gate_base_branch:$ref" 9>&- 2> /dev/null &&
        entry=$(git ls-tree --full-tree "$ref" -- .codeo/config.json 2> /dev/null) && [[ $entry == 100* ]] &&
        git show "$ref:.codeo/config.json" > "$dir/.codeo/config.json" 2> /dev/null &&
        jq -es 'length == 1 and (.[0] | type == "object")' "$dir/.codeo/config.json" > /dev/null 2>&1 &&
        entry=$(git ls-tree --full-tree "$ref" -- "$rules" 2> /dev/null) &&
        { [[ $entry != 100* ]] || git show "$ref:$rules" > "$dir/$rules" 2> /dev/null; }; }; then
        why="could not read .codeo/config.json (or $rules) on $gate_base_branch"
    else
        gate_cfg_file=$dir/.codeo/config.json
        gate_cfg_root=$dir
        gate_settings_load
        if jq -e 'has("team") and .team != null' "$gate_cfg_file" > /dev/null 2>&1; then
            why="a team is configured on $gate_base_branch"
        elif [[ $g_require_approval == true ]]; then
            why="gate.requireApproval is active on $gate_base_branch"
        fi
        gate_cfg_file=$checkout_cfg
        g_require_approval=$checkout_require
    fi
    rm -rf "${dir:?}"
    git update-ref -d "$ref" > /dev/null 2>&1 || true
    [[ -n $why ]] || return 0
    echo "codeo gate: refused: PR #$pr needs a review the gate cannot bypass: $why" >&2
    return 1
}

# wt_setup <pr>: fetches the base and the PR head, checks the head is the one the API named, and makes the
# two worktrees (main_wt: the trusted copy at the base; trial_wt: the trial merge, built next).
wt_setup() {
    local pr=$1 got
    export GIT_TERMINAL_PROMPT=0
    git fetch -q --no-tags origin "+refs/heads/$PR_BASE_REF:refs/codeo-gate/base" \
        "+refs/pull/$pr/head:refs/codeo-gate/pr-$pr" 9>&- || {
        echo "codeo gate: git fetch of $PR_BASE_REF and PR #$pr failed" >&2
        exit "$EX_INFRA"
    }
    got=$(git rev-parse "refs/codeo-gate/pr-$pr^{commit}") || exit "$EX_INFRA"
    if [[ $got != "$PR_HEAD" ]]; then
        echo "codeo gate: PR #$pr head moved: the API said ${PR_HEAD:0:12}, the fetch gave ${got:0:12}" >&2
        return "$EX_MOVED"
    fi
    BASE_SHA=$(git rev-parse "refs/codeo-gate/base^{commit}") || exit "$EX_INFRA"
    main_wt=$gate_state/main-${BASE_SHA:0:12}
    trial_wt=$gate_state/trial-$pr
    git worktree add -q --detach "$main_wt" "$BASE_SHA" > /dev/null 2>&1 9>&- &&
        git worktree add -q --detach "$trial_wt" "$BASE_SHA" > /dev/null 2>&1 9>&- || {
        echo "codeo gate: cannot create the temporary worktrees under $gate_state" >&2
        exit "$EX_INFRA"
    }
}

# trial_merge <pr>: merges PR_HEAD into trial_wt; sets TRIAL_SHA. A conflict is aborted and reported (exit 1).
trial_merge() {
    local pr=$1 files mout
    if ! mout=$(GIT_AUTHOR_NAME=codeo-gate GIT_AUTHOR_EMAIL=gate@codeo.invalid GIT_COMMITTER_NAME=codeo-gate \
        GIT_COMMITTER_EMAIL=gate@codeo.invalid git -C "$trial_wt" -c user.name=codeo-gate \
        -c user.email=gate@codeo.invalid -c core.hooksPath=/dev/null -c commit.gpgsign=false \
        -c merge.verifySignatures=false \
        merge -q --no-ff --no-edit -m "codeo gate: trial merge of PR #$pr" "$PR_HEAD" 2>&1 9>&-); then
        files=$(git -C "$trial_wt" diff --name-only --diff-filter=U 2> /dev/null)
        git -C "$trial_wt" merge --abort > /dev/null 2>&1 9>&- || true
        if [[ -z $files ]]; then
            echo "codeo gate: trial merge failed: $(head -n 1 <<< "$mout")" >&2
            exit "$EX_INFRA"
        fi
        FAIL_TEXT="the trial merge with $PR_BASE_REF conflicts in:"$'\n\n'"$(gate_names_md <<< "$files")"
        gate_fail conflict -
        return "$EX_FAIL"
    fi
    TRIAL_SHA=$(git -C "$trial_wt" rev-parse HEAD) || exit "$EX_INFRA"
}

# gate_exec <name> <dir> <cmd...>: runs the command in <dir> as a background child (so a TERM is handled at
# once), output to <state>/logs/<pr>/<name>.log. Records RES_<key> (pass|fail) and SECS_<key>; returns the
# command's status. The child never inherits the lock fd. The command starts with default INT and QUIT (a
# background job of a non-interactive shell starts with both ignored).
gate_exec() {
    local name=$1 dir=$2 key log start rc=0 secs msg llog="" mlog="" mhost="" lhost="" status_desc=""
    shift 2
    key=$(gate_key "$name")
    log=$gate_state/logs/$gate_pr_number/$name.log
    mkdir -p "${log%/*}"
    start=$(date +%s)
    msg="running..."
    status_desc="running $name"
    if [[ $name != qc-verdict && $name != review ]]; then
        llog=$log
        if [[ -n ${GATE_LINUX_FALLBACK_REASON:-} ]]; then
            lhost="local (fallback)"
        else
            lhost="local"
        fi
        msg="running on $lhost..."
        if [[ $MAC_STATE == running ]]; then
            msg="running $name on $lhost... [mac: running on $g_mac_host]"
            mlog=$gate_state/logs/$gate_pr_number/mac.log
            mhost=$g_mac_host
            status_desc="running $name + mac ($g_mac_host)"
        fi
    elif [[ $name == review ]]; then
        status_desc="running agy review"
    fi
    gate_status_phase "$status_desc"
    gate_prog_start "$name" "$msg" "$llog" "$mlog" "$mhost" "$lhost"
    (cd "$dir" && trap - INT QUIT && exec setsid --wait "$@") > "$log" 2>&1 9>&- &
    gate_child=$!
    wait "$gate_child" || rc=$?
    gate_child=
    secs=$(($(date +%s) - start))
    printf -v "SECS_$key" '%s' "$secs"
    if ((rc == 0)); then
        printf -v "RES_$key" pass
        gate_prog_settle pass "$name" "pass" "$secs"
    else
        printf -v "RES_$key" fail
        gate_prog_settle fail "$name" "fail (exit $rc)" "$secs"
    fi
    return "$rc"
}

# gate_host_env_strip: build a strict `env -i` allowlist for host-runner suites, stripping GH_TOKEN,
# GITHUB_TOKEN, SSH_AUTH_SOCK, cloud credentials, and all non-allowlisted host/CODEO_* variables while
# keeping safe OS/locale/path vars and the test runner's own knobs (CODEO_TEST_JOBS, CODEO_TEST_TIMES).
gate_host_env=()
gate_host_env_strip() {
    gate_host_env=(-i)
    local var
    while IFS= read -r var; do
        case "$var" in
            PATH | HOME | LANG | LC_* | TERM | TMPDIR | USER | LOGNAME | XDG_* | TZ | SHELL | NO_COLOR | CI | CODEO_TEST_JOBS | CODEO_TEST_TIMES)
                gate_host_env+=("$var=${!var}")
                ;;
        esac
    done < <(compgen -e)
}

# mac_remote_cmd <sha> [<repo-slug>]: the command line the Mac runs: ONE line of POSIX sh (the remote login shell
# may be zsh). stdin carries the byte count of a tar archive on a line of its own, then the archive, then stays open
# for as long as the run is wanted. The command makes a temporary directory, unpacks exactly that many bytes there
# (not "until EOF": the stream is still open), starts gate-mac.sh as a background job and a watchdog that reads
# the rest of stdin. sshd makes no pty, so when the connection goes away (the gate cancelled the run, was
# interrupted, or the timeout killed ssh) it signals nothing and only closes the command's stdin: the watchdog's
# EOF is the cancel, and it TERMs this shell, whose trap TERMs the job and the EXIT trap removes the directory.
# A run that ends by itself never reaches that: the job exits, so does this shell and its trap ends the watchdog.
# (HUP/INT/TERM sent by anything else take the same path.) A network that drops without closing the
# connection is only noticed by sshd's own keepalive.
mac_remote_cmd() {
    local sha=$1 slug=${2:-default}
    printf '%s' 'd=$(mktemp -d "${TMPDIR:-/tmp}/codeo-gate.XXXXXX") || exit 3; p=; w=; '
    printf '%s' 'trap '"'"'[ -z "$w" ] || kill "$w" 2>/dev/null; rm -rf "$d"'"'"' EXIT; '
    printf '%s' 'trap '"'"'[ -z "$p" ] || { kill -TERM "$p" 2>/dev/null; wait "$p" 2>/dev/null; }; exit 143'"'"' HUP INT TERM; '
    printf '%s' 'read -r n || exit 3; case $n in ""|*[!0-9]*) exit 3;; esac; '
    printf '%s' 'head -c "$n" | tar -x -f - -C "$d" || exit 3; '
    printf '%s' 'exec 3<&0; m=$$; '
    printf '%s' 'sh "$d/gate-mac.sh" "$d" '"$sha"' '"$slug"' </dev/null 3<&- & p=$!; '
    printf '%s' '( cat <&3 >/dev/null 2>&1; kill -TERM "$m" 2>/dev/null ) </dev/null & w=$!; '
    printf '%s' 'wait "$p"'
}

# The local half of the dispatch, run as `setsid bash -c` (one process group for the whole pipeline, which
# gate_cleanup kills): packs the files, then feeds `ssh` the byte count and the archive through a fifo and keeps
# the fifo open until ssh returns (the Mac reads a closed stdin as "cancelled"; see mac_remote_cmd). ssh runs under
# [timeout]. Arguments: <bundle dir> <host> <remote command> <timeout bin|"">. A tar that failed is an
# infrastructure failure (3).
# shellcheck disable=SC2016  # a program text for bash -c
GATE_MAC_PIPELINE='
set -u
dir=$1 host=$2 remote=$3 tmo=$4
if ! command -v ssh > /dev/null 2>&1; then
    echo "gate-mac: ssh not found" >&2
    exit 255
fi
cmd=(ssh -o BatchMode=yes -o ConnectTimeout=10 -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -o ForwardAgent=no -o ClearAllForwardings=yes -- "$host" "$remote")
[[ -z $tmo ]] || cmd=("$tmo" --foreground -k 10 1800 "${cmd[@]}")
if ! tar -c -f "$dir/stream.tar" -C "$dir" gate-mac.sh repo.bundle suites.tsv || ! mkfifo "$dir/in" "$dir/hold"; then
    echo "gate-mac: could not pack the stream for the mac" >&2
    exit 3
fi
size=$(wc -c < "$dir/stream.tar")
{
    printf "%s\n" "$((size))"
    cat "$dir/stream.tar"
    read -r _ <> "$dir/hold" # holds the stream open until killed (a read on a fifo nobody writes to)
} > "$dir/in" &
feeder=$!
"${cmd[@]}" < "$dir/in"
rc=$?
kill "$feeder" > /dev/null 2>&1
wait "$feeder" > /dev/null 2>&1
exit "$rc"
'

# shellcheck disable=SC2034  # RES_mac and SECS_mac are read through gate_res
MAC_STATE=none # none | running | prefail
MAC_KIND=      # pass | fail | infra (what the mac gate came to, whatever macMode is)
MAC_RC=0
mac_start_ts=0
gate_mac_suites_tsv=
gate_mac_suite_names=

# mac_start: bundles the trial commit and matched macos suites.tsv and starts the Mac job in the background
# (its own process group). Does nothing when gate.macMode is off or no macos suite matched.
mac_start() {
    MAC_STATE=none MAC_KIND= MAC_RC=0
    [[ $g_mac_mode != off && -n ${gate_mac_suites_tsv:-} ]] || return 0
    local dir=$gate_state/macb-$gate_pr_number log=$gate_state/logs/$gate_pr_number/mac.log tmo slug
    mac_start_ts=$(date +%s)
    GATE_MAC_EXEC_HOST=$g_mac_host
    rm -rf "$dir"
    mkdir -p "$dir" "${log%/*}"
    cp "$gate_script_dir/gate-mac.sh" "$dir/gate-mac.sh" || true
    printf '%s' "$gate_mac_suites_tsv" > "$dir/suites.tsv"
    : > "$log"
    if ! { git update-ref refs/codeo-gate/trial "$TRIAL_SHA" &&
        git bundle create -q "$dir/repo.bundle" refs/codeo-gate/trial; } > "$log" 2>&1 9>&- ||
        [[ ! -f $dir/gate-mac.sh || ! -s $dir/suites.tsv ]]; then
        echo "codeo gate: could not make the bundle for the mac" >> "$log"
        MAC_STATE=prefail
        return 0
    fi
    tmo=$(codeo_timeout_bin)
    # a timeout that does not know --foreground would exit non-zero at once and look like a PR failure: run
    # the pipeline unbounded instead
    if [[ -n $tmo ]] && ! "$tmo" --foreground 1 true > /dev/null 2>&1 9>&-; then
        echo "codeo gate: $tmo does not support --foreground; the mac run is not time-limited" >&2
        tmo=
    fi
    slug=${gate_repo//[^A-Za-z0-9._-]/-}
    [[ -n $slug ]] || slug=default
    (cd "$dir" && unset CODEO_GATE_APP_KEY_FILE && exec setsid --wait bash -c "$GATE_MAC_PIPELINE" _ "$dir" "$g_mac_host" "$(mac_remote_cmd "$TRIAL_SHA" "$slug")" "$tmo") \
        > "$log" 2>&1 9>&- &
    gate_mac_child=$!
    MAC_STATE=running
    GATE_MAC_HOST_ACTIVE=$g_mac_host
}

# mac_cancel: ends a running Mac job (the Linux suite already failed) and records it as skipped.
mac_cancel() {
    [[ -n $gate_mac_child ]] || return 0
    gate_kill_group "$gate_mac_child"
    wait "$gate_mac_child" > /dev/null 2>&1 || true
    gate_mac_child=
    MAC_STATE=none MAC_KIND=
    GATE_MAC_HOST_ACTIVE= GATE_MAC_EXEC_HOST=
    # shellcheck disable=SC2034  # read through gate_res
    RES_mac=skip SECS_mac=0
}

# mac_wait: collects the Mac job, sets MAC_KIND (pass, fail or infra), RES_mac and SECS_mac. A failure of
# a remote macos suite (its exit status; gate-mac.sh reports a 3, 124, 137 or 255 of the script's own as 1) is "fail";
# ssh 255 (also: no local ssh), a remote that cannot run it (3), a timeout (124) and a timeout -k KILL (137) are
# "infra"; every other status, 127 and other signals included, is the PR's own and a "fail". Under macMode advisory
# the result is recorded as advisory-fail / advisory-infra and never blocks.
mac_wait() {
    local rc=0 pre=
    [[ $MAC_STATE != none ]] || return 0
    if [[ $MAC_STATE == running ]]; then
        gate_status_phase "waiting on mac ($g_mac_host)"
        gate_prog_start mac "waiting on $g_mac_host..." "" "$gate_state/logs/$gate_pr_number/mac.log" "$g_mac_host"
        wait "$gate_mac_child" || rc=$?
        gate_mac_child=
    else
        rc=3
    fi
    MAC_STATE=none
    GATE_MAC_HOST_ACTIVE=
    MAC_RC=$rc
    case $rc in
        0) MAC_KIND=pass ;;
        3 | 124 | 137 | 255) MAC_KIND=infra ;;
        *) MAC_KIND=fail ;;
    esac
    [[ $g_mac_mode == required || $MAC_KIND == pass ]] || pre=advisory-
    # shellcheck disable=SC2034  # RES_mac and SECS_mac are read through gate_res
    RES_mac=$pre$MAC_KIND
    # shellcheck disable=SC2034
    SECS_mac=$(($(date +%s) - mac_start_ts))
    if [[ $MAC_KIND == pass ]]; then
        gate_prog_settle pass mac "pass on $g_mac_host" "$SECS_mac"
    else
        gate_prog_settle fail mac "$RES_mac on $g_mac_host (exit $rc)" "$SECS_mac"
    fi
    if [[ -n $pre ]]; then
        echo "codeo gate: mac (advisory): $MAC_KIND (exit $rc); not blocking" >&2
    fi
}

# mac_verdict: after both halves ran. Returns 0 when the Mac does not block; 1 (after reporting the failure on
# the PR) when it failed under macMode required; exits 4 when a required Mac could not give a verdict.
mac_verdict() {
    [[ $g_mac_mode == required ]] || return 0
    local log=$gate_state/logs/$gate_pr_number/mac.log
    case $MAC_KIND in
        fail)
            FAIL_TEXT="gate mac failed: suite(s) ${gate_mac_suite_names:-mac} exited $MAC_RC on $g_mac_host"
            gate_fail mac "$log"
            return "$EX_FAIL"
            ;;
        infra)
            echo "codeo gate: mac: $g_mac_host gave no verdict (exit $MAC_RC); PR #$gate_pr_number keeps its label" >&2
            gate_log_tail "$log" 10
            exit "$EX_INFRA"
            ;;
    esac
    return 0
}

# gate_pool_script: locate codeo-pool.sh when gate.linuxHost is "pool".
gate_pool_script() {
    local d
    for d in "${CODEO_SERVE_HOME:-}" "${CODEO_HOME:-}" \
        "${HOME:-}/codeo" "${XDG_DATA_HOME:-${HOME:-}/.local/share}/codeo" \
        "$GATE_ROOT/.devcontainer"; do
        [[ -n $d && -f "$d/codeo-pool.sh" ]] || continue
        printf '%s\n' "$d/codeo-pool.sh"
        return 0
    done
    return 1
}

LINUX_RESOLVED_HOST=
LINUX_RESOLVED_PORT=22
LINUX_RESOLVED_LABEL=
LINUX_RESOLVE_ERR=
LINUX_CAND_HOSTS=()
LINUX_CAND_PORTS=()
LINUX_CAND_LABELS=()

# gate_resolve_linux_candidates: resolve g_linux_host into ranked candidate arrays (LINUX_CAND_HOSTS,
# LINUX_CAND_PORTS, LINUX_CAND_LABELS). Supports explicit ssh aliases, user@host, user@host:port, and "pool"
# (which lists all healthy Linux workers from pool.conf in priority/load order via
# `codeo-pool.sh pick --linux-worker --format target --all`, falling back to single-target pick on older scripts).
gate_resolve_linux_candidates() {
    LINUX_RESOLVED_HOST= LINUX_RESOLVED_PORT=22 LINUX_RESOLVED_LABEL= LINUX_RESOLVE_ERR=
    LINUX_CAND_HOSTS=()
    LINUX_CAND_PORTS=()
    LINUX_CAND_LABELS=()
    if [[ $g_linux_host == pool ]]; then
        local pscript out errf rc=0 pname ptarget pport key
        local -A seen=()
        if ! pscript=$(gate_pool_script); then
            LINUX_RESOLVE_ERR="codeo-pool.sh is not installed"
            return 1
        fi
        errf=$(mktemp) || { LINUX_RESOLVE_ERR="cannot create temp file"; return 1; }
        out=$(bash "$pscript" pick --linux-worker --format target --all 2>"$errf" </dev/null 9>&-) || rc=$?
        if ((rc != 0)) && { ((rc == 2)) || grep -qi 'usage:' "$errf" 2>/dev/null; }; then
            rc=0
            : >"$errf"
            out=$(bash "$pscript" pick --linux-worker --format target 2>"$errf" </dev/null 9>&-) || rc=$?
        fi
        if ((rc != 0)) || [[ -z $out ]]; then
            LINUX_RESOLVE_ERR=$(head -n 1 "$errf" 2>/dev/null || true)
            LINUX_RESOLVE_ERR=${LINUX_RESOLVE_ERR#pool: }
            [[ -n $LINUX_RESOLVE_ERR ]] || LINUX_RESOLVE_ERR="no healthy Linux pool worker available"
            rm -f "$errf"
            return 1
        fi
        rm -f "$errf"
        while IFS=$'\t' read -r pname ptarget pport; do
            [[ -n ${pname:-} || -n ${ptarget:-} ]] || continue
            if [[ -z $ptarget || $ptarget == -* ]]; then
                continue
            fi
            if [[ -z ${pport:-} ]]; then
                pport=22
            elif [[ $pport =~ ^[1-9][0-9]{0,4}$ ]] && ((10#$pport <= 65535)); then
                pport=$((10#$pport))
            else
                continue
            fi
            key="${ptarget}:${pport}"
            [[ -z ${seen[$key]:-} ]] || continue
            seen[$key]=1
            LINUX_CAND_HOSTS+=("$ptarget")
            LINUX_CAND_PORTS+=("$pport")
            if [[ -n $pname ]]; then
                LINUX_CAND_LABELS+=("$pname ($ptarget)")
            else
                LINUX_CAND_LABELS+=("$ptarget")
            fi
        done <<<"$out"
        if ((${#LINUX_CAND_HOSTS[@]} == 0)); then
            LINUX_RESOLVE_ERR="pool returned an invalid worker target"
            return 1
        fi
        LINUX_RESOLVED_HOST=${LINUX_CAND_HOSTS[0]}
        LINUX_RESOLVED_PORT=${LINUX_CAND_PORTS[0]}
        LINUX_RESOLVED_LABEL=${LINUX_CAND_LABELS[0]}
        return 0
    fi
    local spec=$g_linux_host rest host=$g_linux_host port=22 label=$g_linux_host
    if [[ $spec == *@*:* ]]; then
        rest=${spec#*@}
        if [[ $rest != *:*:* ]]; then
            local p=${rest#*:}
            if [[ $p =~ ^[1-9][0-9]{0,4}$ ]] && ((10#$p <= 65535)); then
                host="${spec%%@*}@${rest%%:*}"
                port=$((10#$p))
                label=$spec
            fi
        fi
    fi
    LINUX_CAND_HOSTS=("$host")
    LINUX_CAND_PORTS=("$port")
    LINUX_CAND_LABELS=("$label")
    LINUX_RESOLVED_HOST=$host
    LINUX_RESOLVED_PORT=$port
    LINUX_RESOLVED_LABEL=$label
    return 0
}

# gate_linux_fail_reason <logfile>: extracts one concise, sanitized failure reason from a remote Linux
# worker log (preferring the last non-success `gate-linux: ` diagnostic line, else the last non-empty line).
gate_linux_fail_reason() {
    local log=$1 line=""
    [[ -f $log ]] || return 0
    line=$(LC_ALL=C tr -d '\0' < "$log" 2>/dev/null \
        | grep -E '^gate-linux: ' \
        | grep -Ev '^gate-linux: (suites ok|suite [A-Za-z0-9._-]+ ok \([0-9]+s\))$' \
        | tail -n 1 || true)
    if [[ -z $line ]]; then
        line=$(LC_ALL=C tr -d '\0' < "$log" 2>/dev/null | grep -E '[^[:space:]]' | tail -n 1 || true)
    fi
    [[ -n $line ]] || return 0
    line=$(printf '%s' "$line" | LC_ALL=C tr -d '\000-\010\013-\037\177' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')
    printf '%s' "${line:0:200}"
}

# linux_remote_cmd <trial-sha> <base-sha> <repo-slug> <allow-pr-dockerfile> [<base-branch>]: one line of
# POSIX sh with the exact same byte-count tar framing and stdin-EOF cancel watchdog as mac_remote_cmd.
linux_remote_cmd() {
    local tsha=$1 bsha=$2 slug=${3:-default} apdf=${4:-0} base=${5:-main} jobs_prefix="" base_arg=""
    if [[ -n ${CODEO_TEST_JOBS:-} && ${CODEO_TEST_JOBS} =~ ^[1-9][0-9]*$ ]]; then
        jobs_prefix="CODEO_TEST_JOBS=$CODEO_TEST_JOBS "
    fi
    if [[ $base =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && $base != *..* && $base != *//* && $base != */ && $base != *.lock ]]; then
        base_arg=" $base"
    fi
    printf '%s' 'd=$(mktemp -d "${TMPDIR:-/tmp}/codeo-gate-linux.XXXXXX") || exit 3; p=; w=; '
    printf '%s' 'trap '"'"'[ -z "$w" ] || kill "$w" 2>/dev/null; rm -rf "$d"'"'"' EXIT; '
    printf '%s' 'trap '"'"'[ -z "$p" ] || { kill -TERM "$p" 2>/dev/null; wait "$p" 2>/dev/null; }; exit 143'"'"' HUP INT TERM; '
    printf '%s' 'read -r n || exit 3; case $n in ""|*[!0-9]*) exit 3;; esac; '
    printf '%s' 'head -c "$n" | tar -x -f - -C "$d" || exit 3; '
    printf '%s' 'exec 3<&0; m=$$; '
    printf '%s' "${jobs_prefix}"'sh "$d/gate-linux.sh" "$d" '"$tsha"' '"$bsha"' '"$slug"' '"$apdf""$base_arg"' </dev/null 3<&- & p=$!; '
    printf '%s' '( cat <&3 >/dev/null 2>&1; kill -TERM "$m" 2>/dev/null ) </dev/null & w=$!; '
    printf '%s' 'wait "$p"'
}

# The local half of remote Linux dispatch, run as `setsid --wait bash -c` (one process group killed by gate_cleanup).
# Arguments: <bundle dir> <host> <port> <remote command> <timeout bin|"">.
# shellcheck disable=SC2016  # program text for bash -c
GATE_LINUX_PIPELINE='
set -u
dir=$1 host=$2 port=$3 remote=$4 tmo=$5
if ! command -v ssh > /dev/null 2>&1; then
    echo "gate-linux: ssh not found" >&2
    exit 255
fi
cmd=(ssh -o BatchMode=yes -o ConnectTimeout=10 -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -o ForwardAgent=no -o ClearAllForwardings=yes)
[[ $port == 22 || -z $port ]] || cmd+=(-p "$port")
cmd+=(-- "$host" "$remote")
[[ -z $tmo ]] || cmd=("$tmo" --foreground -k 10 1800 "${cmd[@]}")
rm -f "$dir/stream.tar" "$dir/in" "$dir/hold"
if ! tar -c -f "$dir/stream.tar" -C "$dir" gate-linux.sh repo.bundle suites.tsv trusted-config.json || ! mkfifo "$dir/in" "$dir/hold"; then
    echo "gate-linux: could not pack the stream for the linux worker" >&2
    exit 3
fi
size=$(wc -c < "$dir/stream.tar")
{
    printf "%s\n" "$((size))"
    cat "$dir/stream.tar"
    read -r _ <> "$dir/hold"
} > "$dir/in" &
feeder=$!
"${cmd[@]}" < "$dir/in"
rc=$?
kill "$feeder" > /dev/null 2>&1
wait "$feeder" > /dev/null 2>&1
exit "$rc"
'

# gate_run_linux_remote <trusted-cfg> <suites-tsv> <suite-names...>: offload matched Linux host/container
# suites over SSH to gate.linuxHost (running alongside mac_start in parallel). When gate.linuxHost is "pool",
# fails over across remaining healthy Linux workers on infrastructure errors (exit 3, 124, 137, 255) before
# falling back locally (linuxMode optional) or exiting EX_INFRA (linuxMode required).
# Returns: 0 all passed; 1 PR suite failure (already reported via gate_fail); 10 fallback to local execution
# (linuxMode optional when worker/pool is unavailable); exits EX_INFRA (4) under linuxMode required on infra error.
gate_run_linux_remote() {
    local tcfg=$1 l_tsv=$2
    shift 2
    local -a lnames=("$@")
    local dir=$gate_state/linuxb-$gate_pr_number log=$gate_state/logs/$gate_pr_number/linux.log
    local tmo slug rc=0 start_ts secs mlog="" mhost="" status_desc msg failed_suite="" sname k
    local cidx=0 total=0 reason="" next_label=""

    if ! gate_resolve_linux_candidates; then
        if [[ $g_linux_mode == optional ]]; then
            GATE_LINUX_FALLBACK_REASON="$g_linux_host unavailable ($LINUX_RESOLVE_ERR)"
            echo "codeo gate: linux worker ($g_linux_host) unavailable ($LINUX_RESOLVE_ERR); falling back to local execution" >&2
            return 10
        fi
        mac_cancel
        echo "codeo gate: linux: no healthy Linux worker available for \"$g_linux_host\" ($LINUX_RESOLVE_ERR); PR #$gate_pr_number keeps its label" >&2
        exit "$EX_INFRA"
    fi
    total=${#LINUX_CAND_HOSTS[@]}

    rm -rf "$dir"
    mkdir -p "$dir" "${log%/*}"
    cp "$gate_script_dir/gate-linux.sh" "$dir/gate-linux.sh" || true
    cp "$tcfg" "$dir/trusted-config.json" || true
    printf '%s' "$l_tsv" > "$dir/suites.tsv"
    : > "$log"
    if ! { git update-ref refs/codeo-gate/base "$BASE_SHA" &&
        git update-ref refs/codeo-gate/trial "$TRIAL_SHA" &&
        git bundle create -q "$dir/repo.bundle" refs/codeo-gate/base refs/codeo-gate/trial; } > "$log" 2>&1 9>&- ||
        [[ ! -f $dir/gate-linux.sh || ! -s $dir/suites.tsv || ! -f $dir/trusted-config.json ]]; then
        echo "codeo gate: could not make the bundle for the linux worker" >> "$log"
        if [[ $g_linux_mode == optional ]]; then
            GATE_LINUX_FALLBACK_REASON="$LINUX_RESOLVED_LABEL bundle creation failed"
            echo "codeo gate: linux worker ($LINUX_RESOLVED_LABEL) bundle creation failed; falling back to local execution" >&2
            gate_log_tail "$log" 10
            return 10
        fi
        mac_cancel
        echo "codeo gate: linux: could not make the bundle for $LINUX_RESOLVED_LABEL; PR #$gate_pr_number keeps its label" >&2
        gate_log_tail "$log" 10
        exit "$EX_INFRA"
    fi

    # Overlap matched macos suites in parallel with the remote Linux worker (kept running across pool retries).
    if [[ -n ${gate_mac_suites_tsv:-} && $MAC_STATE == none ]]; then
        mac_start
    fi

    tmo=$(codeo_timeout_bin)
    if [[ -n $tmo ]] && ! "$tmo" --foreground 1 true > /dev/null 2>&1 9>&-; then
        echo "codeo gate: $tmo does not support --foreground; the remote linux run is not time-limited" >&2
        tmo=
    fi
    slug=${gate_repo//[^A-Za-z0-9._-]/-}
    [[ -n $slug ]] || slug=default

    local -A l_known=()
    for sname in "${lnames[@]}"; do
        l_known[$sname]=1
    done

    for ((cidx = 0; cidx < total; cidx++)); do
        LINUX_RESOLVED_HOST=${LINUX_CAND_HOSTS[$cidx]}
        LINUX_RESOLVED_PORT=${LINUX_CAND_PORTS[$cidx]}
        LINUX_RESOLVED_LABEL=${LINUX_CAND_LABELS[$cidx]}
        rc=0
        failed_suite=""
        reason=""
        for sname in "${lnames[@]}"; do
            k=$(gate_key "$sname")
            unset "RES_$k" "SECS_$k"
        done
        rm -f "$dir/stream.tar" "$dir/in" "$dir/hold"
        : > "$log"

        msg="running on $LINUX_RESOLVED_LABEL..."
        status_desc="running linux suites on $LINUX_RESOLVED_LABEL"
        mlog=""
        mhost=""
        if [[ $MAC_STATE == running ]]; then
            msg+=" [mac: running on $g_mac_host]"
            mlog=$gate_state/logs/$gate_pr_number/mac.log
            mhost=$g_mac_host
            status_desc+=" + mac ($g_mac_host)"
        fi
        GATE_LINUX_HOST_ACTIVE=$LINUX_RESOLVED_LABEL
        GATE_LINUX_FALLBACK_REASON=
        GATE_LINUX_EXEC_HOST=$LINUX_RESOLVED_LABEL
        GATE_LINUX_EXEC_FALLBACK=
        gate_status_phase "$status_desc"
        gate_prog_start linux "$msg" "$log" "$mlog" "$mhost" "$LINUX_RESOLVED_LABEL"
        start_ts=$(date +%s)
        (cd "$dir" && unset CODEO_GATE_APP_KEY_FILE && trap - INT QUIT && exec setsid --wait bash -c "$GATE_LINUX_PIPELINE" _ "$dir" \
            "$LINUX_RESOLVED_HOST" "$LINUX_RESOLVED_PORT" \
            "$(linux_remote_cmd "$TRIAL_SHA" "$BASE_SHA" "$slug" "$gate_allow_pr_dockerfile" "$gate_base_branch")" "$tmo") \
            > "$log" 2>&1 9>&- &
        gate_child=$!
        wait "$gate_child" || rc=$?
        gate_child=
        secs=$(($(date +%s) - start_ts))

        # Populate per-suite results from gate-linux markers in $log (only for known suites in lnames).
        local mline mname msecs
        while IFS= read -r mline; do
            if [[ $mline =~ ^gate-linux:\ suite\ ([A-Za-z0-9._-]+)\ ok\ \(([0-9]+)s\)$ ]]; then
                mname=${BASH_REMATCH[1]}
                [[ -n ${l_known[$mname]:-} ]] || continue
                msecs=${BASH_REMATCH[2]}
                k=$(gate_key "$mname")
                printf -v "RES_$k" pass
                printf -v "SECS_$k" '%s' "$msecs"
            elif [[ $mline =~ ^gate-linux:\ suite\ ([A-Za-z0-9._-]+)\ FAIL ]]; then
                mname=${BASH_REMATCH[1]}
                [[ -n ${l_known[$mname]:-} ]] || continue
                failed_suite=$mname
                k=$(gate_key "$failed_suite")
                printf -v "RES_$k" fail
                if [[ $mline =~ \(([0-9]+)s\)$ ]]; then
                    printf -v "SECS_$k" '%s' "${BASH_REMATCH[1]}"
                else
                    printf -v "SECS_$k" '%s' "$secs"
                fi
            fi
        done < "$log"

        if ((rc == 0)); then
            for sname in "${lnames[@]}"; do
                k=$(gate_key "$sname")
                local rv="RES_$k"
                if [[ -z ${!rv:-} ]]; then
                    printf -v "RES_$k" pass
                    printf -v "SECS_$k" '%s' "$secs"
                fi
            done
            gate_prog_settle pass linux "pass on $LINUX_RESOLVED_LABEL" "$secs"
            GATE_LINUX_HOST_ACTIVE=
            return 0
        fi

        case $rc in
            3 | 124 | 137 | 255)
                reason=$(gate_linux_fail_reason "$log")
                gate_prog_settle fail linux "unavailable on $LINUX_RESOLVED_LABEL (exit $rc)${reason:+: $reason}" "$secs"
                for sname in "${lnames[@]}"; do
                    k=$(gate_key "$sname")
                    unset "RES_$k" "SECS_$k"
                done
                if ((cidx + 1 < total)); then
                    next_label=${LINUX_CAND_LABELS[$((cidx + 1))]}
                    echo "codeo gate: linux worker ($LINUX_RESOLVED_LABEL) unavailable (exit $rc)${reason:+: $reason}; trying next pool worker ($next_label)" >&2
                    gate_log_tail "$log" 5
                    continue
                fi
                if [[ $g_linux_mode == optional ]]; then
                    GATE_LINUX_HOST_ACTIVE=
                    if ((total > 1)); then
                        GATE_LINUX_FALLBACK_REASON="all Linux pool workers unavailable (last: $LINUX_RESOLVED_LABEL, exit $rc${reason:+: $reason})"
                        echo "codeo gate: all Linux pool workers unavailable (last: $LINUX_RESOLVED_LABEL, exit $rc${reason:+: $reason}); falling back to local execution" >&2
                    else
                        GATE_LINUX_FALLBACK_REASON="$LINUX_RESOLVED_LABEL unavailable (exit $rc)${reason:+: $reason}"
                        echo "codeo gate: linux worker ($LINUX_RESOLVED_LABEL) unavailable (exit $rc)${reason:+: $reason}; falling back to local execution" >&2
                    fi
                    gate_log_tail "$log" 10
                    return 10
                fi
                mac_cancel
                if ((total > 1)); then
                    echo "codeo gate: linux: all Linux pool workers unavailable (last: $LINUX_RESOLVED_LABEL gave no verdict, exit $rc${reason:+: $reason}); PR #$gate_pr_number keeps its label" >&2
                else
                    echo "codeo gate: linux: $LINUX_RESOLVED_LABEL gave no verdict (exit $rc); PR #$gate_pr_number keeps its label" >&2
                fi
                gate_log_tail "$log" 10
                exit "$EX_INFRA"
                ;;
        esac

        gate_prog_settle fail linux "fail on $LINUX_RESOLVED_LABEL (exit $rc)" "$secs"
        mac_cancel
        if [[ -z $failed_suite ]]; then
            for sname in "${lnames[@]}"; do
                k=$(gate_key "$sname")
                local rv="RES_$k"
                if [[ -z ${!rv:-} ]]; then
                    failed_suite=$sname
                    break
                fi
            done
        fi
        [[ -n $failed_suite ]] || failed_suite=${lnames[0]:-linux}
        k=$(gate_key "$failed_suite")
        printf -v "RES_$k" fail
        local sv="SECS_$k"
        [[ -n ${!sv:-} ]] || printf -v "SECS_$k" '%s' "$secs"
        for sname in "${lnames[@]}"; do
            k=$(gate_key "$sname")
            local rv="RES_$k"
            if [[ -z ${!rv:-} ]]; then
                printf -v "RES_$k" skip
                printf -v "SECS_$k" 0
            fi
        done
        FAIL_TEXT="gate $failed_suite failed on $LINUX_RESOLVED_LABEL (exit $rc)"
        gate_fail "$failed_suite" "$log"
        return "$EX_FAIL"
    done
}

# gate_valid_rel_path <path>: returns 0 when <path> is a safe repo-relative path (no leading/trailing slash,
# no "..", no ".", no ".git" or ".codeo" segment in any case, no commas).
gate_valid_rel_path() {
    local p=$1 seg low
    [[ -n $p && $p != /* && $p != */ && $p != *//* && $p != *,* ]] || return 1
    [[ $p =~ ^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$ ]] || return 1
    local IFS=/
    for seg in $p; do
        low=${seg,,}
        [[ $low != . && $low != .. && $low != .git && $low != .codeo ]] || return 1
    done
    return 0
}

# gate_hash_context <worktree> <dockerfile>: prints a 12-hex content digest covering the entire Dockerfile
# build context directory (using git's tree object when available, else hashing all regular files under it).
gate_hash_context() {
    local wt=$1 df=$2 ctx h=""
    ctx=$(dirname "$df")
    if [[ $ctx == "$wt/.devcontainer" ]]; then
        h=$(git -C "$wt" rev-parse "HEAD:.devcontainer" 2> /dev/null || true)
    fi
    if [[ ! $h =~ ^[0-9a-f]{12,}$ ]]; then
        local manifest="" f fh
        while IFS= read -r f; do
            [[ -n $f && ! -L $f && -f $f ]] || continue
            if command -v sha256sum > /dev/null 2>&1; then
                fh=$(sha256sum "$f" | awk '{print $1}')
            elif command -v shasum > /dev/null 2>&1; then
                fh=$(shasum -a 256 "$f" | awk '{print $1}')
            elif command -v openssl > /dev/null 2>&1; then
                fh=$(openssl dgst -sha256 "$f" | awk '{print $NF}')
            else
                fh=$(cksum "$f" | awk '{print $1}')
            fi
            manifest+="${f#"$ctx"/}:$fh"$'\n'
        done < <(find "$ctx" -type f 2> /dev/null | LC_ALL=C sort)
        if command -v sha256sum > /dev/null 2>&1; then
            h=$(printf '%s' "$manifest" | sha256sum | awk '{print $1}')
        elif command -v shasum > /dev/null 2>&1; then
            h=$(printf '%s' "$manifest" | shasum -a 256 | awk '{print $1}')
        elif command -v openssl > /dev/null 2>&1; then
            h=$(printf '%s' "$manifest" | openssl dgst -sha256 | awk '{print $NF}')
        else
            h=$(printf '%s' "$manifest" | cksum | awk '{print $1}')
        fi
    fi
    printf '%s' "${h:0:12}"
}

# GATE_STEP_WRAPPER: runs build ($1, when non-empty and not "true") then test ($2, when non-empty) as two
# independent bash -c invocations so operator precedence (||, ;) or trailing comments (#) in build/test never
# mask a failing build or skip test.
# shellcheck disable=SC2016  # positional args evaluated inside inner bash -c
GATE_STEP_WRAPPER='if [[ -n $1 && $1 != true ]]; then bash -c "$1" </dev/null || exit $?; fi; if [[ -n $2 ]]; then bash -c "$2" </dev/null || exit $?; fi'

# gate_run_bg <dir> <log> <cmd...>: run a foreground-interruptible step (e.g. docker build / compose up) in a
# background setsid --wait child tracked by gate_child so SIGTERM terminates its process group immediately.
gate_run_bg() {
    local dir=$1 log=$2 rc=0
    shift 2
    mkdir -p "${log%/*}"
    (cd "$dir" && trap - INT QUIT && exec setsid --wait "$@") > "$log" 2>&1 9>&- < /dev/null &
    gate_child=$!
    wait "$gate_child" || rc=$?
    gate_child=
    return "$rc"
}

# gate_run_preflight <suite-name> <preflight-cmd>: runs a host suite's declared preflight command in the trusted
# base-branch worktree ($main_wt) with a timeout; exits EX_INFRA (4) without touching the PR on failure.
gate_run_preflight() {
    local sname=$1 pre=$2 tmo out rc=0
    [[ -n $pre ]] || return 0
    tmo=$(codeo_timeout_bin)
    out=$(cd "$main_wt" && ${tmo:+"$tmo" 15} env -u CODEO_GATE_APP_KEY_FILE bash -c "$pre" 2>&1 9>&- < /dev/null) || rc=$?
    if ((rc != 0)); then
        out=$(printf '%s\n' "$out" | tr -d '\r' | awk 'NF { print; exit }')
        echo "codeo gate: ${out:-preflight for suite $sname failed (exit $rc)}; nothing was reported on PR #$gate_pr_number" >&2
        exit "$EX_INFRA"
    fi
}

# gate_run_host_suite <name> <preflight> <build> <test>: enforces multi-dev host-runner opt-in when
# gate.requireApproval is active, runs optional preflight in $main_wt, then runs build + test sequentially
# in $trial_wt under a strict `env -i` allowlist.
gate_run_host_suite() {
    local name=$1 pre=$2 build=$3 test=$4
    if [[ ${g_require_approval:-false} == true ]]; then
        if [[ ${g_allow_host_runner:-false} != true ]]; then
            gate_refuse "suite \"$name\" uses runner \"host\" in a multi-developer repository (gate.requireApproval is active); switch to runner \"container\", gate.mode \"github\", or explicitly set gate.allowHostRunner: true"
        fi
        echo "codeo gate: warning: running suite \"$name\" on the gatekeeper host (runner: \"host\"); prefer runner: \"container\" or gate.mode: \"github\" for multi-developer repositories" >&2
    fi
    [[ -z $pre ]] || gate_run_write "$name"
    gate_run_preflight "$name" "$pre"
    gate_host_env_strip
    gate_exec "$name" "$trial_wt" env "${gate_host_env[@]}" CODEO_TEST_PROGRESS=1 \
        bash -c "$GATE_STEP_WRAPPER" _ "$build" "$test"
}

# gate_suite_checkout <dir>: a complete repository of its own at <dir>, shaped as gate-linux.sh shapes one:
# TRIAL_SHA detached, origin/<base> at BASE_SHA, origin/HEAD on it. Fetched, never linked or cloned --local,
# so <dir>/.git names nothing outside <dir>; FETCH_HEAD and the reflogs would name the source, so they go.
# upload-pack refuses lazy fetches by default, which fails on a partial-clone gatekeeper; the source is the
# gatekeeper's own repository, so letting it fetch its missing objects is safe.
gate_suite_checkout() {
    local dir=$1 fmt
    # git init would adopt a leftover, and its config, which a container could have written
    if [[ -e $dir || -L $dir ]]; then
        echo "cannot remove the old checkout at $dir" >&2
        return 1
    fi
    fmt=$(git rev-parse --show-object-format) &&
        git update-ref refs/codeo-gate/base "$BASE_SHA" &&
        git update-ref refs/codeo-gate/trial "$TRIAL_SHA" &&
        git init -q --template= --object-format="$fmt" "$dir" 9>&- &&
        mkdir -p "$dir/.git/info" &&
        git -C "$dir" fetch -q --no-tags --update-shallow \
            --upload-pack='GIT_NO_LAZY_FETCH=0 git-upload-pack' "${gate_state%/codeo/gate}" \
            "+refs/codeo-gate/base:refs/remotes/origin/$PR_BASE_REF" refs/codeo-gate/trial 9>&- &&
        git -C "$dir" symbolic-ref refs/remotes/origin/HEAD "refs/remotes/origin/$PR_BASE_REF" &&
        git -C "$dir" -c core.hooksPath=/dev/null checkout -q --detach "$TRIAL_SHA" 9>&- &&
        rm -rf "$dir/.git/logs" "$dir/.git/FETCH_HEAD"
}

# gate_run_container_suite <name> <build> <test> <trusted-cfg>: builds/reuses the project's dev container image
# strictly from $main_wt/.devcontainer/Dockerfile by default (or $trial_wt only with --allow-pr-dockerfile),
# prunes stale codeo-gate-<slug>:* images, starts optional per-gate Compose sidecars from committed base-branch
# container.composeFile, mounts an isolated per-suite checkout at /workspaces/<repo> with dropped capabilities,
# no-new-privileges, pids-limit, network isolation (when no Compose stack is used), and resource limits, and
# always tears down afterwards.
gate_run_container_suite() {
    local name=$1 build=$2 test=$3 tcfg=$4
    local key key_low slug repo_name df df_wt img sha cmem ccpus cshm comp_rel cproj cname suite_wt old_img why rc=0
    local log=$gate_state/logs/$gate_pr_number/$name.log
    local -a drun_args=()
    if ! command -v docker > /dev/null 2>&1; then
        echo "codeo gate: docker is required for container suite \"$name\" but not on PATH; nothing was reported on PR #$gate_pr_number" >&2
        exit "$EX_INFRA"
    fi
    if ! docker info > /dev/null 2>&1 9>&- < /dev/null; then
        echo "codeo gate: docker daemon is not reachable for container suite \"$name\"; nothing was reported on PR #$gate_pr_number" >&2
        exit "$EX_INFRA"
    fi
    key=$(gate_key "$name")
    key_low=${key,,}
    slug=${gate_repo//[^A-Za-z0-9._-]/-}
    slug=${slug,,}
    repo_name=${gate_repo#*/}
    if ((gate_allow_pr_dockerfile)); then
        df_wt=$trial_wt
        df=$trial_wt/.devcontainer/Dockerfile
        if [[ -L $df ]]; then
            mkdir -p "${log%/*}"
            echo "codeo gate: .devcontainer/Dockerfile must not be a symbolic link" > "$log"
            printf -v "RES_$key" fail
            printf -v "SECS_$key" 0
            return 1
        fi
        if [[ ! -f $df ]]; then
            df_wt=$main_wt
            df=$main_wt/.devcontainer/Dockerfile
        fi
    else
        df_wt=$main_wt
        df=$main_wt/.devcontainer/Dockerfile
    fi
    if [[ -L $df || ! -f $df ]]; then
        mkdir -p "${log%/*}"
        echo "codeo gate: container suite \"$name\" requires a regular .devcontainer/Dockerfile, which is missing" > "$log"
        printf -v "RES_$key" fail
        printf -v "SECS_$key" 0
        return 1
    fi
    sha=$(gate_hash_context "$df_wt" "$df")
    img="codeo-gate-${slug}:${sha}"
    gate_run_write "$name"
    if ! docker image inspect "$img" > /dev/null 2>&1 9>&- < /dev/null; then
        if ! gate_run_bg "$df_wt" "$log" docker build -f "$df" -t "$img" "$(dirname "$df")"; then
            printf -v "RES_$key" fail
            printf -v "SECS_$key" 0
            return 1
        fi
        # Prune stale images for this repository so old build layers do not accumulate indefinitely.
        while IFS= read -r old_img; do
            [[ -n $old_img && $old_img != "$img" && $old_img != *":<none>" ]] || continue
            docker rmi "$old_img" > /dev/null 2>&1 9>&- < /dev/null || true
        done < <(docker images --format '{{.Repository}}:{{.Tag}}' "codeo-gate-${slug}" 2> /dev/null 9>&- < /dev/null || true)
    fi

    # Non-privileged hardening and resource limits from trusted base-branch config.
    drun_args+=(--cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512)
    cmem=$(jq -r '.container.memory // "4g"' "$tcfg" 2> /dev/null || echo 4g)
    [[ $cmem =~ ^[1-9][0-9]*([kmgKMG])?$ ]] || cmem=4g
    drun_args+=(--memory="$cmem")
    ccpus=$(jq -r '.container.cpus // empty' "$tcfg" 2> /dev/null || true)
    if [[ -n $ccpus && $ccpus =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
        drun_args+=(--cpus="$ccpus")
    fi
    cshm=$(jq -r '.container.shmSize // empty' "$tcfg" 2> /dev/null || true)
    if [[ -n $cshm && $cshm =~ ^[1-9][0-9]*([kmgKMG])?$ ]]; then
        drun_args+=(--shm-size="$cshm")
    fi

    # Optional Compose sidecars from committed base-branch container.composeFile (run with --project-directory
    # inside $main_wt so relative volumes/env_file/build paths resolve against the trusted base branch).
    comp_rel=$(jq -r '.container.composeFile // empty' "$tcfg" 2> /dev/null || true)
    if [[ -n $comp_rel ]]; then
        if ! gate_valid_rel_path "$comp_rel" || [[ -L "$main_wt/$comp_rel" || ! -f "$main_wt/$comp_rel" ]]; then
            mkdir -p "${log%/*}"
            echo "codeo gate: base-branch container.composeFile '$comp_rel' is missing or invalid" > "$log"
            printf -v "RES_$key" fail
            printf -v "SECS_$key" 0
            return 1
        fi
        # Docker Compose v2 normalizes project names to lowercase; use lowercase everywhere for network/labels.
        cproj="codeo-gate-${gate_pr_number}-${key_low}"
        gate_active_compose_proj=$cproj
        gate_active_compose_file="$main_wt/$comp_rel"
        if ! gate_run_bg "$main_wt" "$log" docker compose -p "$cproj" -f "$main_wt/$comp_rel" \
            --project-directory "$(dirname "$main_wt/$comp_rel")" up -d --remove-orphans; then
            gate_container_teardown
            printf -v "RES_$key" fail
            printf -v "SECS_$key" 0
            return 1
        fi
        drun_args+=(--network "${cproj}_default")
    else
        drun_args+=(--network=none)
    fi

    # Isolate each container suite in its own checkout at TRIAL_SHA so suites cannot mutate each other's files.
    # Named as active before it is prepared, so an interrupt part-way still removes it.
    suite_wt="$gate_state/trial-${gate_pr_number}-${key_low}"
    gate_remove_tree "$suite_wt"
    gate_active_suite_wt=$suite_wt
    if ! why=$(gate_suite_checkout "$suite_wt" 2>&1 > /dev/null); then
        gate_container_teardown
        sed 's/^/codeo gate: /' <<< "cannot prepare isolated checkout for container suite \"$name\": $why" >&2
        exit "$EX_INFRA"
    fi

    cname="codeo-gate-${gate_pr_number}-${key_low}-$$"
    gate_active_container=$cname
    drun_args+=(
        --rm --init --name "$cname"
        -v "$suite_wt:/workspaces/$repo_name"
        -w "/workspaces/$repo_name"
        -e CODEO_TEST_PROGRESS=1
        -e GIT_CONFIG_COUNT=1
        -e GIT_CONFIG_KEY_0=safe.directory
        -e "GIT_CONFIG_VALUE_0=/workspaces/$repo_name"
    )
    if [[ -n ${CODEO_TEST_JOBS:-} ]]; then
        drun_args+=(-e "CODEO_TEST_JOBS=$CODEO_TEST_JOBS")
    fi
    gate_exec "$name" "$suite_wt" env -u CODEO_GATE_APP_KEY_FILE docker run "${drun_args[@]}" "$img" \
        bash -c "$GATE_STEP_WRAPPER" _ "$build" "$test" || rc=$?
    gate_container_teardown
    return "$rc"
}

# run_gates <pr> <mode>: always runs qc-verdict from the installed plugin (GATE_ROOT/scripts/qc-verdict.sh),
# then selects and executes matching suites from trusted base-branch .codeo/config.json via scripts/scope.sh.
# Stops on the first local failure (marking remaining suites as skip and cancelling any active Mac job).
run_gates() {
    local pr=$1 trusted_cfg failed="" rc=0 suites_tsv=""
    local -a s_names=() s_runners=() s_preflights=() s_builds=() s_tests=() s_caches=()
    local -a local_indices=() matched_local=()
    local -A scope_hit=() seen_names=() seen_keys=()
    local line sname srunner spreflight sbuild stest scaches k i idx last_local_idx=""

    trusted_cfg=$main_wt/.codeo/config.json
    [[ -r $trusted_cfg ]] || trusted_cfg=$gate_cfg_file

    # Fail closed on any JSON/type error in .suites (never silently drop suites via process substitution).
    if ! suites_tsv=$(jq -r '
        if has("suites") and .suites != null then
            if (.suites | type) != "array" then error(".suites must be an array") else .suites end
        else [] end
        | .[]
        | if type != "object" then error("suite entry must be an object") else . end
        | if (.name | type) != "string" or (.name | length) == 0 then error("suite.name must be a non-empty string") else . end
        | if has("runner") and .runner != null and (.runner | type) != "string" then error("suite.runner must be a string") else . end
        | if has("preflight") and .preflight != null and (.preflight | type) != "string" then error("suite.preflight must be a string") else . end
        | if has("build") and .build != null and (.build | type) != "string" then error("suite.build must be a string") else . end
        | if has("test") and .test != null and (.test | type) != "string" then error("suite.test must be a string") else . end
        | if has("cacheDirs") and .cacheDirs != null then
            if (.cacheDirs | type) != "array" or ([.cacheDirs[] | type == "string" and length > 0 and (contains(",") | not) and (contains("\n") | not) and (contains("\u001f") | not)] | all | not)
            then error("suite.cacheDirs must be an array of non-empty path strings without commas")
            else . end
          else . end
        | [.name, (.runner // "host"), (.preflight // ""), (.build // ""), (.test // ""), ((.cacheDirs // []) | join(","))]
        | if ([.[] | (contains("\n") or contains("\u001f"))] | any) then error("suite fields must not contain newlines") else . end
        | join("\u001f")
    ' "$trusted_cfg" 2>&1); then
        die "invalid suites configuration in $trusted_cfg: $(head -n 1 <<< "$suites_tsv")"
    fi

    # Read validated suites into parallel arrays, rejecting duplicates, key collisions, and reserved names.
    if [[ -n $suites_tsv ]]; then
        while IFS=$'\x1f' read -r sname srunner spreflight sbuild stest scaches; do
            [[ -n $sname ]] || continue
            [[ $sname != . && $sname != .. && $sname =~ ^[A-Za-z0-9._-]+$ ]] || die "suite name \"$sname\" is invalid"
            [[ -z ${seen_names[$sname]:-} ]] || die "duplicate suite name \"$sname\""
            seen_names[$sname]=1
            case $srunner in
                host | container | macos) ;;
                *) die "suite \"$sname\" has invalid runner \"$srunner\" (expected host, container, or macos)" ;;
            esac
            if [[ $srunner != macos ]]; then
                case $sname in
                    qc-verdict | mac | review) die "local suite name \"$sname\" is reserved" ;;
                esac
                k=$(gate_key "$sname")
                [[ -z ${seen_keys[$k]:-} ]] || die "suite \"$sname\" collides with another suite key (\"${seen_keys[$k]}\")"
                seen_keys[$k]=$sname
            fi
            if [[ -n $scaches ]]; then
                local old_ifs=$IFS cdir
                IFS=,
                for cdir in $scaches; do
                    IFS=$old_ifs
                    gate_valid_rel_path "$cdir" || die "suite \"$sname\" has invalid cacheDirs entry \"$cdir\""
                done
                IFS=$old_ifs
            fi
            s_names+=("$sname")
            s_runners+=("$srunner")
            s_preflights+=("$spreflight")
            s_builds+=("$sbuild")
            s_tests+=("$stest")
            s_caches+=("$scaches")
        done <<< "$suites_tsv"
    fi

    # Populate gate_gates for results table (qc-verdict + configured local suites).
    gate_gates=(qc-verdict)
    for i in "${!s_names[@]}"; do
        if [[ ${s_runners[$i]} != macos ]]; then
            gate_gates+=("${s_names[$i]}")
            local_indices+=("$i")
        fi
    done

    # Warn when gate.appId is combined with any local runner: "host" suite (known same-user key access limit).
    if [[ -n ${g_app_id:-} && $g_linux_mode != required ]]; then
        local host_suite_list=""
        for i in "${!s_names[@]}"; do
            if [[ ${s_runners[$i]} == host ]]; then
                host_suite_list="${host_suite_list:+$host_suite_list, }${s_names[$i]}"
            fi
        done
        if [[ -n $host_suite_list ]]; then
            echo "codeo gate: warning: gate.appId ($g_app_id) is combined with local runner \"host\" suite(s) ($host_suite_list); local host-runner suites run as the same OS user and can read the GitHub App private key — prefer runner \"container\" or gate.linuxMode \"required\"" >&2
        fi
    fi

    # 1. Always run qc-verdict from the installed plugin root (never from the PR tree).
    rc=0
    gate_exec qc-verdict "$trial_wt" env -u CODEO_PROJECT_ROOT -u CODEO_GATE_APP_KEY_FILE CODEO_PR_AUTHOR="$PR_AUTHOR" bash "$GATE_ROOT/scripts/qc-verdict.sh" \
        "$BASE_SHA" "$PR_HEAD" || rc=$?
    if ((rc != 0)); then
        for idx in "${local_indices[@]}"; do
            k=$(gate_key "${s_names[$idx]}")
            printf -v "RES_$k" skip
        done
        FAIL_TEXT="gate qc-verdict failed"
        gate_fail qc-verdict "$gate_state/logs/$pr/qc-verdict.log"
        return "$EX_FAIL"
    fi

    # 2. Scope applicable suites against BASE_SHA...PR_HEAD using trusted base-branch config.
    if ((${#s_names[@]} > 0)); then
        local scope_out
        if ! scope_out=$(cd "$trial_wt" && bash "$GATE_ROOT/scripts/scope.sh" --config "$trusted_cfg" "$BASE_SHA" "$PR_HEAD" 2> /dev/null 9>&-); then
            echo "codeo gate: scope.sh failed for $BASE_SHA...$PR_HEAD" >&2
            exit "$EX_INFRA"
        fi
        while IFS= read -r line; do
            case $line in
                suite.*=true)
                    k=${line#suite.}
                    scope_hit[${k%=true}]=true
                    ;;
                suite.*=false)
                    k=${line#suite.}
                    scope_hit[${k%=false}]=false
                    ;;
            esac
        done <<< "$scope_out"
    fi

    # Partition matched local suites and matched macos suites.
    gate_mac_suites_tsv=""
    gate_mac_suite_names=""
    for i in "${!s_names[@]}"; do
        sname=${s_names[$i]}
        if [[ ${scope_hit[$sname]:-true} == false ]]; then
            if [[ ${s_runners[$i]} != macos ]]; then
                k=$(gate_key "$sname")
                printf -v "RES_$k" skip
                printf -v "SECS_$k" 0
            fi
            continue
        fi
        if [[ ${s_runners[$i]} == macos ]]; then
            gate_mac_suites_tsv+="${sname}"$'\x1f'"${s_builds[$i]}"$'\x1f'"${s_tests[$i]}"$'\x1f'"${s_caches[$i]}"$'\n'
            gate_mac_suite_names="${gate_mac_suite_names:+$gate_mac_suite_names, }$sname"
        else
            matched_local+=("$i")
        fi
    done

    # 3. Execute matched Linux suites — offloaded to gate.linuxHost when gate.linuxMode != off (running
    # in parallel with gate.macHost), or locally on this host (overlapping macos with the final local suite).
    local run_local_suites=1
    if ((${#matched_local[@]} > 0)) && [[ $g_linux_mode != off ]]; then
        local l_tsv="" rrc=0
        local -a l_names=()
        for idx in "${matched_local[@]}"; do
            if [[ ${s_runners[$idx]} == host && ${g_require_approval:-false} == true && ${g_allow_host_runner:-false} != true ]]; then
                gate_refuse "suite \"${s_names[$idx]}\" uses runner \"host\" in a multi-developer repository (gate.requireApproval is active); switch to runner \"container\", gate.mode \"github\", or explicitly set gate.allowHostRunner: true"
            fi
            l_tsv+="${s_names[$idx]}"$'\x1f'"${s_runners[$idx]}"$'\x1f'"${s_preflights[$idx]}"$'\x1f'"${s_builds[$idx]}"$'\x1f'"${s_tests[$idx]}"$'\x1f'"${s_caches[$idx]}"$'\n'
            l_names+=("${s_names[$idx]}")
        done
        gate_run_linux_remote "$trusted_cfg" "$l_tsv" "${l_names[@]}" || rrc=$?
        if ((rrc == 0)); then
            run_local_suites=0
        elif ((rrc == 10)); then
            run_local_suites=1
        else
            return "$rrc"
        fi
    fi

    local host_ran=0
    if ((run_local_suites == 1)); then
        if ((${#matched_local[@]} > 0)); then
            last_local_idx=${matched_local[$((${#matched_local[@]} - 1))]}
            GATE_LINUX_HOST_ACTIVE=local
            GATE_LINUX_EXEC_HOST=local
            GATE_LINUX_EXEC_FALLBACK=$GATE_LINUX_FALLBACK_REASON
        fi
        for idx in "${matched_local[@]}"; do
            sname=${s_names[$idx]}
            if [[ -n $failed ]]; then
                k=$(gate_key "$sname")
                printf -v "RES_$k" skip
                continue
            fi
            if [[ $idx == "$last_local_idx" && -n $gate_mac_suites_tsv && $MAC_STATE == none ]]; then
                mac_start
            fi
            rc=0
            case ${s_runners[$idx]} in
                host)
                    if ((host_ran > 0)); then
                        git -C "$trial_wt" reset -q --hard "$TRIAL_SHA" > /dev/null 2>&1 9>&- || true
                        git -C "$trial_wt" clean -q -fdx > /dev/null 2>&1 9>&- || true
                    fi
                    gate_run_host_suite "$sname" "${s_preflights[$idx]}" "${s_builds[$idx]}" "${s_tests[$idx]}" || rc=$?
                    host_ran=$((host_ran + 1))
                    ;;
                container) gate_run_container_suite "$sname" "${s_builds[$idx]}" "${s_tests[$idx]}" "$trusted_cfg" || rc=$? ;;
            esac
            if ((rc != 0)); then
                failed=$sname
                mac_cancel
            fi
        done
        GATE_LINUX_HOST_ACTIVE=
        GATE_LINUX_FALLBACK_REASON=

        if [[ -n $failed ]]; then
            FAIL_TEXT="gate $failed failed"
            gate_fail "$failed" "$gate_state/logs/$pr/$failed.log"
            return "$EX_FAIL"
        fi
    fi

    # 4. Collect (or start, when zero local suites matched) macos suites.
    if [[ -n $gate_mac_suites_tsv ]]; then
        [[ $MAC_STATE != none ]] || mac_start
        mac_wait
        mac_verdict || return $?
    fi

    # 5. Optional PR review gate (reset $trial_wt if host suites ran so review sees clean TRIAL_SHA).
    if ((host_ran > 0)); then
        git -C "$trial_wt" reset -q --hard "$TRIAL_SHA" > /dev/null 2>&1 9>&- || true
        git -C "$trial_wt" clean -q -fdx > /dev/null 2>&1 9>&- || true
    fi
    review_pr || return $?
    return 0
}

REVIEW_PREP_ERR=

# review_prepare: makes the settings review.sh will read the gatekeeper's, not the pull request's. review.sh finds
# its config from its working directory (the trial tree), and the trial tree's .codeo/config.json is the pull
# request's: it could name any program as review.agy.command, and its plansDir (read from the committed HEAD) decides
# which paths the review's diff and repository copy leave out. So the gatekeeper's own file replaces the tree's copy,
# both in the working tree and, as one commit on top of the trial merge, in HEAD (review.sh reads the diff and the
# repository copy from HEAD and leaves .codeo out of both, so the commit adds nothing to what is reviewed). A
# relative review.agy.command with a slash would resolve against the trial tree, so it is refused. Returns 1 with
# REVIEW_PREP_ERR set when the review cannot run.
review_backend_cfg() {
    local b
    b=$(gate_cfg '.review.backend // "agy"')
    case "$b" in
        agy | claude) printf '%s\n' "$b" ;;
        *)
            REVIEW_PREP_ERR="review.backend must be agy or claude (got \"$b\")"
            return 1
            ;;
    esac
}

review_prepare() {
    local b cmd dir=$trial_wt/.codeo
    b=$(review_backend_cfg) || return 1
    cmd=$(gate_cfg ".review.$b.command")
    if [[ $cmd == */* || $cmd == . || $cmd == .. || $cmd == *[[:space:]]* || $cmd == *[[:cntrl:]]* ]]; then
        REVIEW_PREP_ERR="review.$b.command \"$cmd\" must be a bare executable name on PATH (paths containing '/' are forbidden)"
        return 1
    fi
    # a link in the way (the PR's own) is removed, never written through
    [[ ! -L $dir ]] || rm -f "$dir"
    if ! { mkdir -p "$dir" && rm -rf "${dir:?}/config.json" && cp "$gate_cfg_file" "$dir/config.json" &&
        git -C "$trial_wt" add -A -f -- .codeo > /dev/null 2>&1 9>&- &&
        git -C "$trial_wt" -c user.name=codeo-gate -c user.email=gate@codeo.invalid -c core.hooksPath=/dev/null \
            -c commit.gpgsign=false commit -q --allow-empty -m "codeo gate: the gatekeeper's config for the review" \
            > /dev/null 2>&1 9>&-; }; then
        REVIEW_PREP_ERR="could not put the gatekeeper's .codeo/config.json into the trial tree"
        return 1
    fi
}

REVIEW_MD= # the review's summary and findings as markdown, for the comments

# review_findings_md <file>: sets REVIEW_MD from a validated findings document, or returns 1 when it cannot be
# rendered. The text is model-derived, so it goes in a code fence (longer than any backtick run in it; no
# mention or markup fires inside) as plain lines in which every field is whitespace-collapsed, control characters
# are gone, "@" and "<" and "#<digit>" are neutralised, and each field and the number of findings are capped.
review_findings_md() {
    local text fence LC_ALL=C
    # shellcheck disable=SC2016  # a jq program
    text=$(jq -r "$GATE_JQ_NEUTRAL"'
        "summary: \(.summary | c)",
        (.findings[:40][] | "[\(.severity | c)] \(.where | c): \(.title | c) \u2014 \(.detail | c)"),
        (if (.findings | length) == 0 then "no findings"
         elif (.findings | length) > 40 then "(\((.findings | length) - 40) more findings not shown)" else empty end)' "$1" \
        2> /dev/null) || return 1
    [[ -n $text ]] || return 1
    text=$(printf '%s' "$text" | redact_text)
    if ((${#text} > 20000)); then
        text=$(printf '%s' "$text" | head -c 20000 | sed '$d')$'\n[truncated]'
    fi
    fence=$(gate_fence "$text")
    REVIEW_MD="**${REVIEW_BACKEND:-agy} review:**"$'\n\n'"$fence"$'\n'"$text"$'\n'"$fence"
}

# review_pr: the optional agy review (gate.prReview off, advisory or required), run LAST, after every other
# gate passed: `review.sh run pr --base <BASE_SHA>` from this installation, with the trial worktree as the
# working directory, through gate_exec (own process group, killed by gate_cleanup on TERM). stdout is the
# findings document ({summary, findings:[{title, severity, where, detail}]}), stderr goes to review.err.
# Only a status-0 run with a valid, countable findings document carries a verdict:
#   a "blocking" finding (severity compared case-insensitively, surrounding whitespace ignored) -> failure under required (exit 1, through
#                                     gate_fail review), only noted under advisory; none (or only
#                                     non-blocking ones) is a pass
# Everything else gives no verdict: any non-zero status (10-15 agy did not run; 1, 2 a setting or a missing `pr`
# point; 124, 126, 127, signals), or a status 0 whose document is malformed or cannot be counted or rendered. That is
# infrastructure under required (exit 4, label kept, no comment) and a note under advisory; never a pass.
# Returns 0 (does not block) or 1 (failed, already reported); exits 4 when a required review gave no verdict.
review_pr() {
    [[ $g_pr_review != off ]] || return 0
    local dir=$gate_state/logs/$gate_pr_number rc=0 detail= nblock= line allow_rc=0 backend=agy
    local log=$dir/review.log err=$dir/review.err
    REVIEW_BACKEND=agy
    if ! backend=$(review_backend_cfg); then
        detail=$REVIEW_PREP_ERR
    else
        REVIEW_BACKEND=$backend
        codeo_backend_allowed "$backend" || allow_rc=$?
        if ((allow_rc == 1)); then
            detail=$(codeo_backend_single_engine_msg "$backend")
            detail=${detail#codeo: }
        elif ((allow_rc != 0)); then
            detail="invalid cross-engine setting (exit $allow_rc)"
        fi
    fi
    [[ -n $detail ]] || review_prepare || detail=$REVIEW_PREP_ERR
    local -a rb_args=()
    if [[ $backend == agy ]]; then
        rb_args=(--boundary b --require-boundary)
    else
        rb_args=(--backend "$backend")
    fi
    [[ -n $detail ]] || gate_exec review "$trial_wt" bash -c 'e=$1; shift; exec env -u CODEO_PROJECT_ROOT -u CODEO_GATE_APP_KEY_FILE bash "$@" 2> "$e"' _ "$err" \
        "$GATE_ROOT/scripts/review.sh" run ${rb_args[@]+"${rb_args[@]}"} pr --base "$BASE_SHA" || rc=$?
    if [[ -n $detail ]]; then
        :
    elif ((rc != 0)); then
        detail="review.sh exited $rc"
        if ((rc >= 10 && rc <= 16)); then
            detail="$backend did not run (exit $rc)"
        fi
        line=$(grep -m1 'codeo: ' "$err" 2> /dev/null | tr -cd '[:print:]') || line=
        [[ -z $line ]] || detail+=": ${line#codeo: }"
    elif ! jq -e '(.summary // "" | type == "string") and (.findings | type == "array" and
            all(.[]; type == "object" and all(.severity, .title, .where, .detail; . == null or type == "string")))' \
        "$log" > /dev/null 2>&1; then
        detail="review.sh exited 0 but printed no usable findings document"
    elif ! nblock=$(jq -e '[.findings[] | select((.severity // "" | gsub("^\\s+|\\s+$"; "") | ascii_downcase) == "blocking")] | length' "$log" \
        2> /dev/null) || [[ ! $nblock =~ ^[0-9]+$ ]]; then
        detail="the findings could not be counted"
    elif ! review_findings_md "$log"; then
        detail="the findings could not be rendered"
    fi
    if [[ -n $detail ]]; then
        if [[ $g_pr_review == required ]]; then
            # shellcheck disable=SC2034  # read through gate_res
            RES_review=not-run
            echo "codeo gate: review: $detail; PR #$gate_pr_number keeps its label" >&2
            exit "$EX_INFRA"
        fi
        # shellcheck disable=SC2034  # read through gate_res
        RES_review=advisory-not-run
        echo "codeo gate: review (advisory): $detail; not blocking" >&2
        return 0
    fi
    if ((nblock == 0)); then
        # shellcheck disable=SC2034  # read through gate_res
        RES_review=pass
    elif [[ $g_pr_review == required ]]; then
        RES_review=fail
        FAIL_TEXT="the $backend review found $nblock blocking finding(s)"$'\n\n'$REVIEW_MD
        gate_fail review -
        return "$EX_FAIL"
    else
        # shellcheck disable=SC2034  # read through gate_res
        RES_review=advisory-fail
        echo "codeo gate: review (advisory): $nblock blocking finding(s); not blocking" >&2
    fi
    return 0
}

# gate_post_comment <file> <what>: posts the file as a PR comment; a failure is only a warning.
gate_post_comment() {
    gh pr comment "$gate_pr_number" --repo "$gate_repo" --body-file "$1" > /dev/null 2>&1 9>&- || {
        echo "codeo gate: warning: could not post the $2 comment on PR #$gate_pr_number" >&2
        return 1
    }
}

# recheck_moved: re-reads origin/<base> and the PR head; returns 3 when either differs from the run's
# BASE_SHA/PR_HEAD, 4 when the re-read itself fails, 0 otherwise.
recheck_moved() {
    local now head
    git fetch -q --no-tags origin "+refs/heads/$PR_BASE_REF:refs/codeo-gate/base" 9>&- 2> /dev/null || {
        echo "codeo gate: could not re-fetch $PR_BASE_REF before the merge" >&2
        return "$EX_INFRA"
    }
    now=$(git rev-parse "refs/codeo-gate/base^{commit}" 2> /dev/null) || return "$EX_INFRA"
    if [[ $now != "$BASE_SHA" ]]; then
        echo "codeo gate: $PR_BASE_REF moved during the run (${BASE_SHA:0:12} -> ${now:0:12}); nothing merged" >&2
        return "$EX_MOVED"
    fi
    if [[ ${g_require_approval:-false} == true ]]; then
        local rjson rdec
        rjson=$(gh pr view "$gate_pr_number" --repo "$gate_repo" --json headRefOid,reviewDecision 2> /dev/null 9>&-) || {
            echo "codeo gate: gh could not re-read PR #$gate_pr_number before the merge" >&2
            return "$EX_INFRA"
        }
        head=$(jq -r '.headRefOid // ""' <<< "$rjson" 2> /dev/null) || head=
        rdec=$(jq -r '.reviewDecision // ""' <<< "$rjson" 2> /dev/null) || rdec=
        if [[ $head != "$PR_HEAD" ]]; then
            echo "codeo gate: PR #$gate_pr_number head moved during the run (${PR_HEAD:0:12} -> ${head:0:12}); nothing merged" >&2
            return "$EX_MOVED"
        fi
        if [[ $rdec != APPROVED ]]; then
            gate_refuse "PR #$gate_pr_number is no longer approved (reviewDecision: ${rdec:-none}); nothing merged"
        fi
    else
        head=$(gh pr view "$gate_pr_number" --repo "$gate_repo" --json headRefOid --jq .headRefOid 2> /dev/null 9>&-) || {
            echo "codeo gate: gh could not re-read PR #$gate_pr_number before the merge" >&2
            return "$EX_INFRA"
        }
        if [[ $head != "$PR_HEAD" ]]; then
            echo "codeo gate: PR #$gate_pr_number head moved during the run (${PR_HEAD:0:12} -> ${head:0:12}); nothing merged" >&2
            return "$EX_MOVED"
        fi
    fi
    return 0
}

# gate_comment_author_trusted <login>: returns 0 when <login> matches gate.gatekeeper (when set)
# or holds write/maintain/admin repository permission; fails closed otherwise.
gate_comment_author_trusted() {
    local login=${1:-} gk low_l low_g enc perm
    [[ -n $login ]] || return 1
    gk=$(gate_cfg .gate.gatekeeper)
    if [[ -n $gk ]]; then
        low_l=$(printf '%s' "$login" | LC_ALL=C tr '[:upper:]' '[:lower:]')
        low_g=$(printf '%s' "$gk" | LC_ALL=C tr '[:upper:]' '[:lower:]')
        [[ $low_l == "$low_g" ]]
        return $?
    fi
    enc=$(jq -rn --arg u "$login" '$u | @uri')
    perm=$(gh api "repos/$gate_repo/collaborators/$enc/permission" --jq .permission 2> /dev/null 9>&-) || return 1
    [[ $perm == write || $perm == maintain || $perm == admin ]]
}

# gate_report_moved: the PR keeps its label and gets one comment saying it will be re-validated (none in
# --dry-run, and skipped when the latest authenticated codeo-gate comment on the PR is already a moved
# notice). Returns 3.
gate_report_moved() {
    if [[ $gate_run_mode != dry-run ]]; then
        gate_status_warn pending "re-validation pending"
        local last_gate="" comments_json count i author cbody
        comments_json=$(gh pr view "$gate_pr_number" --repo "$gate_repo" --json comments \
            --jq '[.comments[]? | select((.body // "") | contains("<!-- codeo-gate"))] | reverse' \
            2> /dev/null 9>&-) || comments_json='[]'
        count=$(jq -r 'length' <<< "$comments_json" 2> /dev/null || echo 0)
        for ((i = 0; i < count; i++)); do
            author=$(jq -r --argjson idx "$i" '.[$idx].author.login // ""' <<< "$comments_json" 2> /dev/null || true)
            if gate_comment_author_trusted "$author"; then
                cbody=$(jq -r --argjson idx "$i" '.[$idx].body // ""' <<< "$comments_json" 2> /dev/null || true)
                last_gate=$cbody
                break
            fi
        done
        if [[ $last_gate != *"<!-- codeo-gate:moved -->"* ]]; then
            local body=$gate_state/logs/$gate_pr_number/moved.md
            gate_compose_comment "$body" "<!-- codeo-gate -->"$'\n'"<!-- codeo-gate:moved -->"$'\n'"**codeo gate:** the PR head or \`$gate_base_branch\` moved while PR #$gate_pr_number was being validated, so nothing was merged. The PR keeps its label and will be re-validated." "" -
            gate_post_comment "$body" "re-validation" || true
        fi
    fi
    return "$EX_MOVED"
}

# merge_pr: the squash merge, pinned to the head that was validated. Returns 0 merged (also when the call failed
# after merging and a re-read says MERGED); 3 when GitHub or a
# re-read says the head moved; 4 for any other failure. The label is kept and nothing is commented here.
# GitHub can refuse for a moment because it has not counted the success status yet: that refusal is retried up to
# 3 times, after recheck_moved (whose status is returned when not 0).
merge_pr() {
    local mout head state retries=0 admin
    while :; do
        admin=
        ((${GATE_BYPASS:-0} == 0)) || admin=--admin
        if mout=$(gh pr merge "$gate_pr_number" ${admin:+"$admin"} --squash --delete-branch --match-head-commit "$PR_HEAD" \
            --repo "$gate_repo" 2>&1 9>&-); then
            return 0
        fi
        # a merge that went through and failed afterwards (deleting the branch, say) is a merge
        state=$(gh pr view "$gate_pr_number" --repo "$gate_repo" --json state --jq .state 2> /dev/null 9>&-) || state=
        if [[ $state == MERGED ]]; then
            echo "codeo gate: PR #$gate_pr_number is merged, but gh pr merge reported: $(head -n 1 <<< "$mout")" >&2
            return 0
        fi
        head=$(gh pr view "$gate_pr_number" --repo "$gate_repo" --json headRefOid --jq .headRefOid 2> /dev/null 9>&-) || head=
        if [[ -n $head && $head != "$PR_HEAD" ]] || [[ ${mout,,} == *"head branch was modified"* ]]; then
            echo "codeo gate: the head of PR #$gate_pr_number changed before the merge; nothing merged" >&2
            return "$EX_MOVED"
        fi
        if ((retries < 3)) && [[ ${mout,,} == *"base branch policy prohibits"* || ${mout,,} == *"required status check"* ]]; then
            retries=$((retries + 1))
            sleep 5 9>&-
            recheck_moved || return $?
            if [[ -n $PR_REVIEW_DECISION ]]; then
                local brc=0
                pr_bypass_check "$gate_pr_number" || brc=$?
                case $brc in
                    0) ;;
                    1) pr_bypass_stop ;;
                    *) return "$brc" ;;
                esac
                recheck_moved || return $?
            fi
            continue
        fi
        echo "codeo gate: gh pr merge failed for PR #$gate_pr_number: $(head -n 1 <<< "$mout")" >&2
        return "$EX_INFRA"
    done
}

# proof_comment <file> <merged|validated>: writes the proof comment.
proof_comment() {
    local file=$1 what=$2 head table title
    if [[ $what == merged ]]; then
        title="**codeo gate: PR #$gate_pr_number validated and merged** (squash)."
    else
        title="**codeo gate: PR #$gate_pr_number validated, not merged** (\`--no-merge\`)."
    fi
    head="<!-- codeo-gate -->"$'\n'"$title"$'\n\n'
    head+="- base (\`$gate_base_branch\`): \`$BASE_SHA\`"$'\n'
    head+="- PR head: \`$PR_HEAD\`"$'\n'
    if [[ $what == merged ]] && ((${GATE_BYPASS:-0})); then
        head+="- review rule: bypassed with --admin (solo repository: $GATE_BYPASS_USER is the only user with push access)"$'\n'
    fi
    [[ -z ${TRIAL_SHA:-} ]] || head+="- trial merge: \`$TRIAL_SHA\`"$'\n'
    if [[ -n ${GATE_LINUX_EXEC_HOST:-} ]]; then
        if [[ -n ${GATE_LINUX_EXEC_FALLBACK:-} ]]; then
            head+="- linux host: \`$(gate_inline_code "$GATE_LINUX_EXEC_HOST")\` (controller fallback: \`$(gate_inline_code "$GATE_LINUX_EXEC_FALLBACK")\`)"$'\n'
        else
            head+="- linux host: \`$(gate_inline_code "$GATE_LINUX_EXEC_HOST")\`"$'\n'
        fi
    fi
    if [[ -n ${GATE_MAC_EXEC_HOST:-} ]]; then
        head+="- mac host: \`$(gate_inline_code "$GATE_MAC_EXEC_HOST")\`"$'\n'
    fi
    head+="- wall time: $((SECONDS - RUN_START))s"
    table=$(gate_results_table)
    [[ -z $table ]] || head+=$'\n\n'"$table"
    [[ -z ${REVIEW_MD:-} ]] || head+=$'\n\n'"$REVIEW_MD"
    gate_compose_comment "$file" "$head" "" -
}

run_pr() {
    # $1 PR number, $2 mode (merge, dry-run or no-merge)
    local pr=$1 mode=$2 rc n
    gate_run_pr=$pr
    RUN_START=$SECONDS
    while IFS= read -r n; do
        [[ -n $n ]] && unset "$n"
    done < <(compgen -v RES_ SECS_ || true)
    FAIL_TEXT= TRIAL_SHA= REVIEW_MD= MAC_STATE=none MAC_KIND= MAC_RC=0 gate_mac_suites_tsv= gate_mac_suite_names=
    GATE_LINUX_HOST_ACTIVE= GATE_LINUX_FALLBACK_REASON= GATE_MAC_HOST_ACTIVE=
    GATE_LINUX_EXEC_HOST= GATE_LINUX_EXEC_FALLBACK= GATE_MAC_EXEC_HOST=
    # shellcheck disable=SC2034  # gate_status_last is part of the status state, set by gate_status
    gate_status_sha= gate_status_last= GATE_STATUS_ERR= gate_status_owed=
    pr_load "$pr"
    gate_run_mode=$mode
    pr_trust "$pr"
    if [[ $mode == merge ]]; then
        rc=0
        pr_bypass_check "$pr" || rc=$?
        case $rc in
            0) ;;
            1) exit "$EX_USAGE" ;;
            "$EX_MOVED")
                gate_pr_number=$pr
                mkdir -p "$gate_state/logs/$pr"
                gate_report_moved
                return "$EX_MOVED"
                ;;
            *) return "$rc" ;;
        esac
    fi
    gate_pr_number=$pr
    rm -rf "${gate_state:?}/logs/$pr"
    mkdir -p "$gate_state/logs/$pr"
    [[ ${CODEO_PROGRESS:-} == 0 ]] || printf 'codeo gate: PR #%s (%s)\n' "$pr" "${PR_HEAD_REF:-HEAD}" >&2 2> /dev/null || true
    if [[ $mode != dry-run ]]; then
        if [[ -n ${g_app_id:-} ]]; then
            if ! gate_app_init "$g_app_id" "$gate_repo" "$gate_cfg_root"; then
                echo "codeo gate: $GATE_APP_ERR; stopping before gates (no status posted)" >&2
                gate_status_sha=
                return "$EX_INFRA"
            fi
        else
            gate_app_reset
        fi
        gate_status_sha=$PR_HEAD
        if ! gate_status pending "validating"; then
            if gate_status_perm_error "$GATE_STATUS_ERR"; then
                echo "codeo gate: could not post the $GATE_STATUS_CONTEXT pending status on ${gate_status_sha:0:12}: $GATE_STATUS_ERR; stopping before gates (check token permissions: statuses:write / repo scope)" >&2
                gate_status_sha=
                return "$EX_INFRA"
            fi
            echo "codeo gate: warning: could not post the $GATE_STATUS_CONTEXT pending status on ${gate_status_sha:0:12}: $GATE_STATUS_ERR" >&2
        fi
    fi
    local phase_t
    phase_t=$SECONDS
    gate_prog_start "fetch & worktree" "fetching $gate_base_branch and PR #$pr..."
    rc=0
    wt_setup "$pr" || rc=$?
    ((rc == 0)) || {
        gate_prog_settle fail "fetch & worktree" "failed (exit $rc)" "$((SECONDS - phase_t))"
        ((rc == EX_MOVED)) && gate_report_moved
        return "$rc"
    }
    gate_prog_settle pass "fetch & worktree" "$gate_base_branch@${BASE_SHA:0:7}, PR #$pr@${PR_HEAD:0:7}" "$((SECONDS - phase_t))"
    gate_reload_trusted_settings "$pr" "$mode"
    phase_t=$SECONDS
    gate_prog_start "trial merge" "merging PR #$pr into $gate_base_branch..."
    rc=0
    trial_merge "$pr" || rc=$?
    if ((rc != 0)); then
        gate_prog_settle fail "trial merge" "failed (exit $rc)" "$((SECONDS - phase_t))"
        return "$rc"
    fi
    gate_prog_settle pass "trial merge" "clean" "$((SECONDS - phase_t))"
    run_gates "$pr" "$mode" || return $?
    phase_t=$SECONDS
    gate_prog_start "recheck" "verifying $gate_base_branch and PR #$pr head..."
    rc=0
    recheck_moved || rc=$?
    ((rc == 0)) || {
        gate_prog_settle fail "recheck" "moved or failed (exit $rc)" "$((SECONDS - phase_t))"
        ((rc == EX_MOVED)) && gate_report_moved
        return "$rc"
    }
    gate_prog_settle pass "recheck" "unchanged" "$((SECONDS - phase_t))"
    if [[ $mode == dry-run ]]; then
        ui_done_summary "$((SECONDS - gate_run_t0))"
        echo "codeo gate: PR #$pr validated (dry run); nothing merged or written"
        return 0
    fi
    if [[ $mode == no-merge ]]; then
        gate_status_warn pending "validated with --no-merge; not merged"
        gate_status_sha=
        proof_comment "$gate_state/logs/$pr/proof.md" validated
        gate_post_comment "$gate_state/logs/$pr/proof.md" proof || true
        ui_done_summary "$((SECONDS - gate_run_t0))"
        echo "codeo gate: PR #$pr validated, not merged (--no-merge)"
        return 0
    fi
    if [[ -n $PR_REVIEW_DECISION ]]; then
        rc=0
        pr_bypass_check "$pr" || rc=$?
        case $rc in
            0) ;;
            1) pr_bypass_stop ;;
            "$EX_MOVED")
                gate_report_moved
                return "$EX_MOVED"
                ;;
            *) return "$rc" ;;
        esac
        # Re-read base and head AFTER the bypass check so a move during the check never merges over unvalidated commits.
        rc=0
        recheck_moved || rc=$?
        ((rc == 0)) || {
            ((rc == EX_MOVED)) && gate_report_moved
            return "$rc"
        }
    fi
    # before the spinner starts, so a message never prints over it
    gate_status success "all gates passed" || {
        echo "codeo gate: could not post the $GATE_STATUS_CONTEXT success status on ${gate_status_sha:0:12}: $GATE_STATUS_ERR; nothing merged" >&2
        return "$EX_INFRA"
    }
    phase_t=$SECONDS
    gate_prog_start "merge" "merging PR #$pr..."
    merge_pr || {
        rc=$?
        gate_prog_settle fail "merge" "failed (exit $rc)" "$((SECONDS - phase_t))"
        ((rc == EX_MOVED)) && gate_report_moved
        return "$rc"
    }
    gate_status_sha=
    gate_prog_settle pass "merge" "merged PR #$pr" "$((SECONDS - phase_t))"
    ui_done_summary "$((SECONDS - gate_run_t0))"
    echo "codeo gate: merged PR #$pr"
    proof_comment "$gate_state/logs/$pr/proof.md" merged
    gate_post_comment "$gate_state/logs/$pr/proof.md" proof || true
    return 0
}

gate_install_traps() {
    trap gate_cleanup EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM
}

cmd_run() {
    local pr= mode=merge arg
    gate_allow_pr_dockerfile=0
    for arg in "$@"; do
        case $arg in
            --dry-run | --no-merge)
                [[ $mode == merge ]] || die "--dry-run and --no-merge are exclusive"
                mode=${arg#--}
                ;;
            --allow-pr-dockerfile)
                gate_allow_pr_dockerfile=1
                ;;
            -*) die "unknown option for run: $arg" ;;
            *)
                [[ -z $pr ]] || die "run takes one PR number"
                pr=$arg
                ;;
        esac
    done
    [[ $pr =~ ^[1-9][0-9]*$ ]] || die "run needs a PR number (a positive integer)"
    if [[ $mode != dry-run ]]; then
        gate_require_local "run"
    fi
    gate_prereqs
    gate_install_traps
    local rc=0
    gate_lock_take "$pr" || exit "$EX_BUSY"
    run_pr "$pr" "$mode" || rc=$?
    exit "$rc"
}

# gate_queue_json: prints the open PRs carrying the queue label as JSON ([{number, createdAt}]); a failed or
# unreadable read returns 4.
gate_queue_json() {
    local json
    json=$(gh pr list --repo "$gate_repo" --label "$g_label" --state open --base "$gate_base_branch" \
        --limit 1000 --json number,createdAt 2> /dev/null 9>&-) && jq -e 'type == "array"' > /dev/null 2>&1 <<< "$json" || {
        echo "codeo gate: gh could not list the PRs labelled \"$g_label\"" >&2
        return "$EX_INFRA"
    }
    printf '%s\n' "$json"
}

# queued_pr: sets QUEUED_PR to the number of the oldest queued PR the gate would accept (empty when there is none)
# and QUEUED_SKIPPED to how many older ones it would refuse (draft, fork, non-writer author, ...), each named on
# stderr; it changes nothing on them. A failed read returns 4. Not run in a subshell: it sets the variables.
QUEUED_PR= QUEUED_SKIPPED=0
queued_pr() {
    local json n out rc reason
    QUEUED_PR= QUEUED_SKIPPED=0
    json=$(gate_queue_json) || return "$?"
    while read -r n; do
        [[ -n $n ]] || continue
        rc=0
        out=$( (
            gate_require_labeler=1
            pr_load "$n"
            pr_trust "$n"
            queued_base_check "$n" || exit "$EX_USAGE"
            brc=0
            pr_bypass_check "$n" || brc=$?
            case $brc in
                0) ;;
                1) exit "$EX_USAGE" ;;
                *) exit "$brc" ;;
            esac
        ) 2>&1 9>&-) || rc=$?
        case $rc in
            0)
                QUEUED_PR=$n
                return 0
                ;;
            "$EX_USAGE")
                reason=$(head -n 1 <<< "$out")
                echo "codeo gate: skipping PR #$n: ${reason#codeo gate: refused: }" >&2
                QUEUED_SKIPPED=$((QUEUED_SKIPPED + 1))
                ;;
            *)
                printf '%s\n' "$out" >&2
                return "$rc"
                ;;
        esac
    done < <(jq -r 'sort_by(.createdAt)[].number' <<< "$json")
    return 0
}

# Exit status of cmd_next when nothing is queued; the watch loop sets it to tell an idle cycle from a merge.
gate_idle_rc=0
GATE_IDLE=10 # private to the watch loop

cmd_next() {
    (($# == 0)) || die "next takes no arguments"
    gate_require_local "next"
    gate_prereqs
    gate_install_traps
    gate_lock_take "" "checking queue" || exit "$EX_BUSY"
    gate_repo_load
    local pr rc=0
    queued_pr || exit "$?"
    pr=$QUEUED_PR
    if [[ -z $pr ]]; then
        if ((QUEUED_SKIPPED > 0)); then
            echo "codeo gate: nothing queued that can be validated"
        else
            echo "codeo gate: nothing queued"
        fi
        exit "$gate_idle_rc"
    fi
    gate_run_pr=$pr
    gate_run_started=$(date +%s)
    gate_run_write "starting"
    echo "codeo gate: next: PR #$pr"
    gate_require_labeler=1
    run_pr "$pr" merge || rc=$?
    # A failure whose label could not be taken off leaves the PR at the head of the queue: it is the same kind of
    # problem as a failed gh call (4), which watch answers with a nap, not an immediate re-pick and a second comment.
    if ((rc == EX_FAIL && gate_label_stuck)); then
        rc=$EX_INFRA
    fi
    exit "$rc"
}

watch_stop=0
watch_cycle=
watch_nap=

watch_on_signal() {
    watch_stop=1
    [[ -z $watch_cycle ]] || kill -TERM "$watch_cycle" > /dev/null 2>&1 || true
    [[ -z $watch_nap ]] || kill "$watch_nap" > /dev/null 2>&1 || true
}

# watch_wait <pid>: waits for a child; a signal that interrupts the wait does not end it early. Returns the
# child's status (a signal-interrupted wait reports the signal's, which the caller ignores once stopped).
watch_wait() {
    local pid=$1 rc=0
    wait "$pid" || rc=$?
    while kill -0 "$pid" > /dev/null 2>&1; do
        wait "$pid" > /dev/null 2>&1 || true
    done
    return "$rc"
}

cmd_watch() {
    local arg interval=60 once=0
    while (($#)); do
        arg=$1
        case $arg in
            --once) once=1 ;;
            --interval)
                [[ ${2:-} =~ ^[1-9][0-9]*$ ]] || die "--interval needs a positive integer (seconds)"
                interval=$2
                shift
                ;;
            *) die "unknown option for watch: $arg" ;;
        esac
        shift
    done
    trap watch_on_signal INT TERM
    local rc nap
    while :; do
        # The settings are read again before every cycle (main() read them once for the first): the user file may
        # have changed since, and a cycle's subshell cannot change the parent's. A refusal has to be here, in the
        # parent, with no child running: inside the subshell it would only read as a failed cycle and a nap. A cycle
        # already started finishes with the settings it began with.
        gate_settings
        gate_require_local "watch"
        gate_prereqs
        # One cycle per subshell, so that a run's own `exit` ends the cycle, not the loop; the run's EXIT trap
        # removes its worktrees. The loop never holds the lock fd.
        (gate_idle_rc=$GATE_IDLE cmd_next) 9>&- &
        watch_cycle=$!
        ((!watch_stop)) || kill -TERM "$watch_cycle" > /dev/null 2>&1 || true
        rc=0
        watch_wait "$watch_cycle" || rc=$?
        watch_cycle=
        ((!watch_stop)) || break
        nap=0
        case $rc in
            0 | 1) ;;
            "$GATE_IDLE") nap=1 ;;
            *)
                echo "codeo gate: next exited $rc"
                nap=1
                ;;
        esac
        if ((once)); then
            ((rc != GATE_IDLE)) || rc=0
            exit "$rc"
        fi
        if ((nap)); then
            sleep "$interval" 9>&- &
            watch_nap=$!
            ((!watch_stop)) || kill "$watch_nap" > /dev/null 2>&1 || true # a TERM that landed before the pid was known
            wait "$watch_nap" > /dev/null 2>&1 || true
            watch_nap=
            ((!watch_stop)) || break
        fi
    done
    exit 0
}

# gate_when <epoch>: prints a UTC timestamp.
gate_when() {
    local -x TZ=UTC
    printf '%(%Y-%m-%dT%H:%M:%SZ)T' "$1"
}

# gate_resolve_pr <subcommand> [<PR#>]: resolves an explicit PR number or, when omitted on a feature branch,
# asks gh for the current branch's PR number. Sets RESOLVED_PR or dies (exit 2).
RESOLVED_PR=
gate_resolve_pr() {
    local sub=$1 branch num
    shift
    RESOLVED_PR=
    if (($# > 1)); then
        die "$sub takes at most one PR number"
    fi
    if (($# == 1)); then
        [[ $1 =~ ^[1-9][0-9]*$ ]] || die "$sub needs a PR number (a positive integer)"
        RESOLVED_PR=$1
        return 0
    fi
    branch=$(git symbolic-ref --short HEAD 2> /dev/null || true)
    [[ -n $branch ]] || die "$sub needs a PR number (HEAD is detached)"
    [[ $branch != "$gate_base_branch" ]] || die "$sub needs a PR number (currently on \"$gate_base_branch\")"
    num=$(gh pr view "$branch" --repo "$gate_repo" --json number --jq .number 2> /dev/null) || num=
    [[ $num =~ ^[1-9][0-9]*$ ]] || die "no pull request found for branch \"$branch\"; pass a PR number"
    RESOLVED_PR=$num
}

cmd_queue() {
    gate_gh_prereqs
    gate_repo_load
    gate_resolve_pr queue "$@"
    local pr=$RESOLVED_PR
    pr_load "$pr"
    pr_trust "$pr"
    if ((PR_HAS_LABEL)); then
        echo "codeo gate: PR #$pr is already queued (label \"$g_label\")"
        exit 0
    fi
    jq -cn --arg l "$g_label" '{labels: [$l]}' |
        gh api -X POST "repos/$gate_repo/issues/$pr/labels" --input - > /dev/null 2>&1 || {
        echo "codeo gate: could not add the label \"$g_label\" to PR #$pr" >&2
        exit "$EX_INFRA"
    }
    echo "codeo gate: queued PR #$pr (label \"$g_label\")"
    exit 0
}

cmd_unqueue() {
    gate_gh_prereqs
    gate_repo_load
    gate_resolve_pr unqueue "$@"
    local pr=$RESOLVED_PR label_enc del_err
    pr_load "$pr"
    if ((!PR_HAS_LABEL)); then
        echo "codeo gate: PR #$pr is not queued (no label \"$g_label\")"
        exit 0
    fi
    label_enc=$(jq -rn --arg l "$g_label" '$l | @uri')
    if ! del_err=$(gh api -X DELETE "repos/$gate_repo/issues/$pr/labels/$label_enc" 2>&1); then
        if [[ $del_err == *"404"* || $del_err == *"Label does not exist"* ]]; then
            echo "codeo gate: PR #$pr is not queued (no label \"$g_label\")"
            exit 0
        fi
        echo "codeo gate: could not remove the label \"$g_label\" from PR #$pr" >&2
        exit "$EX_INFRA"
    fi
    echo "codeo gate: unqueued PR #$pr (removed label \"$g_label\")"
    exit 0
}

cmd_status() {
    (($# == 0)) || die "status takes no arguments"
    gate_gh_prereqs
    gate_repo_load
    local state lock pid hpr since q
    state=$(gate_state_dir) || exit "$EX_USAGE"
    lock=$state/gate.lock
    printf 'codeo gate: %s\n' "mode=$g_mode ($g_src_mode)" "label=$g_label ($g_src_label)" \
        "macHost=$g_mac_host ($g_src_mac_host)" "macMode=$g_mac_mode ($g_src_mac_mode)" \
        "linuxHost=$g_linux_host ($g_src_linux_host)" "linuxMode=$g_linux_mode ($g_src_linux_mode)" \
        "prReview=$g_pr_review ($g_src_pr_review)"
    [[ -z ${g_app_id:-} ]] || printf 'codeo gate: appId=%s (repo)\n' "$g_app_id"
    # gate.run alone cannot be trusted (a run killed with SIGKILL leaves it behind): ask the lock itself, on a
    # second descriptor, and let it go again at once. Without flock on PATH, an existing lock file cannot be probed.
    if [[ ! -e $lock ]]; then
        echo "codeo gate: lock: free"
    elif ! command -v flock > /dev/null 2>&1; then
        echo "codeo gate: lock: unknown (flock is not on PATH)"
    elif ! (flock -n 8) 8< "$lock" 9>&- 2> /dev/null; then
        pid=$(sed -n 's/^pid=//p' "$state/gate.run" 2> /dev/null | head -n 1)
        hpr=$(sed -n 's/^pr=//p' "$state/gate.run" 2> /dev/null | head -n 1)
        since=$(sed -n 's/^started=//p' "$state/gate.run" 2> /dev/null | head -n 1)
        local phase holder="" lhost lfall mhost
        phase=$(sed -n 's/^phase=//p' "$state/gate.run" 2> /dev/null | head -n 1)
        lhost=$(sed -n 's/^linux_host=//p' "$state/gate.run" 2> /dev/null | head -n 1)
        lfall=$(sed -n 's/^linux_fallback=//p' "$state/gate.run" 2> /dev/null | head -n 1)
        mhost=$(sed -n 's/^mac_host=//p' "$state/gate.run" 2> /dev/null | head -n 1)
        if [[ $since =~ ^[0-9]+$ ]]; then
            since=$(gate_when "$since")
        else
            since=unknown
        fi
        if [[ $hpr =~ ^[1-9][0-9]*$ ]]; then
            holder="PR #$hpr, "
        fi
        if [[ -n $phase ]]; then
            echo "codeo gate: lock: busy: ${holder}phase: $phase, pid ${pid:-?}, since $since"
        else
            echo "codeo gate: lock: busy: ${holder}pid ${pid:-?}, since $since"
        fi
        if [[ -n $lhost ]]; then
            if [[ -n $lfall ]]; then
                echo "codeo gate: active linux host: $lhost (fallback: $lfall)"
            else
                echo "codeo gate: active linux host: $lhost"
            fi
        fi
        if [[ -n $mhost ]]; then
            echo "codeo gate: active mac host: $mhost"
        fi
    else
        echo "codeo gate: lock: free"
    fi
    q=$(gate_queue_json) || exit "$EX_INFRA"
    if [[ $(jq 'length' <<< "$q") == 0 ]]; then
        echo "codeo gate: queued: none"
    else
        jq -r 'sort_by(.createdAt)[] | "codeo gate: queued: PR #\(.number) (\(.createdAt))"' <<< "$q"
    fi
    exit 0
}

# config set <key> <value> | unset <key> | show | get <key>: the per-user layer (lib/gate-user.sh). It needs only the
# project's repo.owner and repo.name, so a broken gate.* setting never blocks set or unset.
cmd_config() {
    [[ -n $CODEO_PROJECT_ROOT ]] || die "not inside a git repository"
    (_codeo_config_file) > /dev/null 2>&1 || die "no usable .codeo/config.json (is this a codeo project?)"
    local op=${1:-} rc=0
    case $op in
        set) (($# == 3)) || usage; gate_user_set "$2" "$3" || rc=$? ;;
        unset) (($# == 2)) || usage; gate_user_unset "$2" || rc=$? ;;
        show) (($# == 1)) || usage; gate_user_show || rc=$? ;;
        get) (($# == 2)) || usage; gate_user_get "$2" || rc=$? ;;
        *) usage ;;
    esac
    exit "$rc"
}

main() {
    (($# > 0)) || usage
    local sub=$1
    shift
    case $sub in
        -h | --help)
            sed -n '2,/^set -uo/p' "${BASH_SOURCE[0]}" | sed '$d' | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        run | next | watch | queue | unqueue | status | settings) ;;
        config) cmd_config "$@" ;;
        *) die "unknown subcommand: $sub (run, next, watch, queue, unqueue, status, settings, config)" ;;
    esac
    gate_settings
    case $sub in
        settings) gate_print_settings "$@" ;;
        run) cmd_run "$@" ;;
        next) cmd_next "$@" ;;
        watch) cmd_watch "$@" ;;
        queue) cmd_queue "$@" ;;
        unqueue) cmd_unqueue "$@" ;;
        status) cmd_status "$@" ;;
    esac
}

# Sourced (by a test) the functions are defined and nothing runs.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
