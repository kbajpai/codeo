#!/usr/bin/env bash
# codeo gate: a local, serialized merge queue. It validates a pull request against a fresh trial merge
# with origin/main on this machine and merges it, one PR at a time.
#
#   gate.sh run <PR#> [--dry-run|--no-merge]   validate one PR (the later tasks add the gates)
#   gate.sh next                               take the oldest queued PR and run it
#   gate.sh watch [--interval <s>] [--once]    loop next
#   gate.sh status                             print the settings and who holds the lock
#   gate.sh settings                           print the effective gate.* settings, one key=value per line
#   gate.sh -h | --help                        this text
#
# Settings (.codeo/config.json under gate): mode (github, the default, or local), macHost, macMode (off,
# advisory or required), prReview (off, advisory or required) and queueLabel (default ready-to-merge);
# CODEO_GATE_MAC_HOST overrides gate.macHost. run (without --dry-run), next and watch refuse unless
# gate.mode is "local".
#
# Exit codes: 0 merged, a green --dry-run/--no-merge, or nothing queued; 1 a gate failed or the trial merge
# conflicted; 2 usage, an invalid setting, a missing prerequisite or a refused PR or mode; 3 the PR head or
# origin/main moved during the run; 4 infrastructure failure; 75 another run holds the lock.
# Every line printed starts "codeo gate: ".
set -uo pipefail

# shellcheck disable=SC2034  # used by the later tasks
EX_FAIL=1
EX_USAGE=2
# shellcheck disable=SC2034  # used by the later tasks
EX_MOVED=3
# shellcheck disable=SC2034  # used by the later tasks
EX_INFRA=4
EX_BUSY=75

gate_script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib/env.sh
source "$gate_script_dir/../lib/env.sh"

die() {
    echo "codeo gate: $*" >&2
    exit "$EX_USAGE"
}

usage() {
    cat >&2 <<'USAGE'
codeo gate: usage: gate.sh run <PR#> [--dry-run|--no-merge] | next | watch [--interval <s>] [--once] | status | settings
USAGE
    exit "$EX_USAGE"
}

# Prints the value of a config key, empty when absent.
gate_cfg() {
    local v
    v=$(codeo_cfg "$1") || true
    printf '%s' "$v"
}

# Sets g_mode, g_mac_host, g_mac_mode, g_pr_review and g_label, or dies naming the bad key.
gate_settings() {
    _codeo_config_file > /dev/null 2>&1 || die "no usable .codeo/config.json (is this a codeo project?)"
    g_mode=$(gate_cfg .gate.mode)
    g_mode=${g_mode:-github}
    g_mac_host=${CODEO_GATE_MAC_HOST:-}
    [[ -n $g_mac_host ]] || g_mac_host=$(gate_cfg .gate.macHost)
    local mac_mode_set
    mac_mode_set=$(gate_cfg .gate.macMode)
    g_pr_review=$(gate_cfg .gate.prReview)
    g_pr_review=${g_pr_review:-off}
    g_label=$(gate_cfg .gate.queueLabel)
    g_label=${g_label:-ready-to-merge}

    case $g_mode in
        github | local) ;;
        *) die "gate.mode must be \"github\" or \"local\", not \"$g_mode\"" ;;
    esac
    case $g_pr_review in
        off | advisory | required) ;;
        *) die "gate.prReview must be \"off\", \"advisory\" or \"required\", not \"$g_pr_review\"" ;;
    esac
    if [[ $g_mac_host == -* ]]; then
        die "gate.macHost must not start with \"-\" (it is passed to ssh): $g_mac_host"
    fi
    if [[ -n $mac_mode_set ]]; then
        g_mac_mode=$mac_mode_set
    elif [[ -n $g_mac_host ]]; then
        g_mac_mode=required
    else
        g_mac_mode=off
    fi
    case $g_mac_mode in
        off | advisory | required) ;;
        *) die "gate.macMode must be \"off\", \"advisory\" or \"required\", not \"$g_mac_mode\"" ;;
    esac
    if [[ $g_mac_mode == required && -z $g_mac_host ]]; then
        die "gate.macMode is \"required\" but gate.macHost (or CODEO_GATE_MAC_HOST) is not set"
    fi
}

gate_print_settings() {
    printf 'mode=%s\nmacHost=%s\nmacMode=%s\nprReview=%s\nlabel=%s\n' \
        "$g_mode" "$g_mac_host" "$g_mac_mode" "$g_pr_review" "$g_label"
}

# Prints the directory for the gate's temporary state (under the git common dir), without creating it.
gate_state_dir() {
    local common
    common=$(git rev-parse --git-common-dir 2> /dev/null) || die "not inside a git repository"
    common=$(cd "$common" && pwd) || die "cannot resolve the git directory"
    printf '%s/codeo/gate\n' "$common"
}

# Exit 2 unless the programs a run needs are present.
gate_prereqs() {
    local tool
    for tool in flock gh git jq setsid; do
        command -v "$tool" > /dev/null 2>&1 || die "$tool is required but not on PATH"
    done
}

# Refuses (exit 2) a merging subcommand unless gate.mode is "local".
gate_require_local() {
    [[ $g_mode == local ]] || die "gate.mode is \"$g_mode\"; set it to \"local\" in .codeo/config.json to use $1"
}

gate_lock_held=0
gate_run_file=
gate_state=

# Removes the temporary worktrees and the refs/codeo-gate/* refs. Safe to call twice; it is the EXIT trap's
# work and the sweep of a crashed run's leftovers.
wt_cleanup() {
    [[ -n $gate_state ]] || return 0
    local d ref
    for d in "$gate_state"/main-* "$gate_state"/trial-*; do
        [[ -e $d ]] || continue
        git worktree remove --force "$d" > /dev/null 2>&1 || rm -rf "$d"
    done
    git worktree prune > /dev/null 2>&1 || true
    while read -r ref; do
        [[ -z $ref ]] || git update-ref -d "$ref" > /dev/null 2>&1 || true
    done < <(git for-each-ref --format='%(refname)' refs/codeo-gate 2> /dev/null)
    return 0
}

# gate_kill_group <pgid>: TERM the gate's whole process group, give it about 3 seconds, then KILL what is left,
# so nothing is still writing into a worktree when it is removed.
gate_kill_group() {
    local pgid=$1 i
    kill -TERM -- "-$pgid" > /dev/null 2>&1 || return 0
    for ((i = 0; i < 30; i++)); do
        kill -0 -- "-$pgid" > /dev/null 2>&1 || return 0
        read -r -t 0.1 _ <> <(:) || true
    done
    kill -KILL -- "-$pgid" > /dev/null 2>&1 || true
}

gate_cleanup() {
    if [[ -n $gate_child ]]; then
        gate_kill_group "$gate_child"
        gate_child=
    fi
    if ((gate_lock_held)); then
        wt_cleanup
        rm -f "$gate_run_file"
    fi
}

# Takes the lock (fd 9) without waiting, then writes gate.run. Returns 75 and prints the holder when busy.
# Children started by a run must be started with 9>&- so that they never keep the lock.
gate_lock_take() {
    local pr=$1 state pid hpr
    state=$(gate_state_dir) || exit "$EX_USAGE"
    mkdir -p "$state" || die "cannot create $state"
    exec 9> "$state/gate.lock"
    if ! flock -n 9; then
        pid=$(sed -n 's/^pid=//p' "$state/gate.run" 2> /dev/null | head -n 1)
        hpr=$(sed -n 's/^pr=//p' "$state/gate.run" 2> /dev/null | head -n 1)
        if [[ -n $pid ]]; then
            echo "codeo gate: busy: PR #${hpr:-?} by pid $pid"
        else
            echo "codeo gate: busy: another run holds the lock"
        fi
        return "$EX_BUSY"
    fi
    gate_run_file=$state/gate.run
    gate_state=$state
    gate_lock_held=1
    wt_cleanup # sweep what a crashed run left
    printf 'pid=%s\npr=%s\nstarted=%s\n' "$$" "$pr" "$(date +%s)" > "$gate_run_file"
    return 0
}

# Prints a refusal and exits 2.
gate_refuse() {
    echo "codeo gate: refused: $*" >&2
    exit "$EX_USAGE"
}

gate_pr_number=
gate_run_mode=merge
gate_gates=(qc-verdict containers shellcheck tests)
gate_child=

# gate_res <name>: prints "<result> <seconds>s" for a gate that has a result, nothing otherwise.
gate_res() {
    local v=RES_${1//-/_} s=SECS_${1//-/_}
    [[ -n ${!v:-} ]] || return 0
    printf '%s %ss' "${!v}" "${!s:-0}"
}

# gate_comment_body <gate> <logfile|-> <file>: writes the failure comment for the PR.
gate_comment_body() {
    local gate=$1 log=$2 file=$3 g r
    {
        echo "<!-- codeo-gate -->"
        echo "**codeo gate: \`$gate\` failed** for PR #$gate_pr_number. The PR stays out of the queue until the label is put back."
        echo
        echo "- base (\`$gate_base_branch\`): \`${BASE_SHA:-unknown}\`"
        echo "- PR head: \`${PR_HEAD:-unknown}\`"
        [[ -z ${TRIAL_SHA:-} ]] || echo "- trial merge: \`$TRIAL_SHA\`"
        [[ -z ${FAIL_TEXT:-} ]] || {
            echo
            echo "$FAIL_TEXT"
        }
        local rows=
        for g in "${gate_gates[@]}"; do
            r=$(gate_res "$g")
            [[ -z $r ]] || rows+="| $g | ${r% *} | ${r#* } |"$'\n'
        done
        if [[ -n $rows ]]; then
            echo
            echo "| gate | result | time |"
            echo "|---|---|---|"
            printf '%s' "$rows"
        fi
        if [[ $log != - && -f $log ]]; then
            echo
            echo "Last lines of the \`$gate\` log:"
            echo
            echo '````'
            tail -n 40 "$log"
            echo '````'
        fi
    } > "$file"
}

# gate_fail <gate> <logfile|->: reports a failed gate on stderr (FAIL_TEXT, then the tail of the log) and,
# unless --dry-run, takes the PR out of the queue (label off) and comments on it. Returns 1.
gate_fail() {
    local gate=$1 log=${2:--} body
    echo "codeo gate: $gate failed" >&2
    [[ -z ${FAIL_TEXT:-} ]] || printf 'codeo gate: %s\n' "$FAIL_TEXT" >&2
    if [[ $log != - && -f $log ]]; then
        tail -n 20 "$log" | sed 's/^/codeo gate: | /' >&2
    fi
    if [[ $gate_run_mode != dry-run && -n $gate_pr_number ]]; then
        mkdir -p "$gate_state/logs/$gate_pr_number"
        body=$gate_state/logs/$gate_pr_number/comment.md
        gate_comment_body "$gate" "$log" "$body"
        gh pr edit "$gate_pr_number" --repo "$gate_repo" --remove-label "$g_label" > /dev/null 2>&1 9>&- ||
            echo "codeo gate: could not remove the label \"$g_label\" from PR #$gate_pr_number" >&2
        gh pr comment "$gate_pr_number" --repo "$gate_repo" --body-file "$body" > /dev/null 2>&1 9>&- ||
            echo "codeo gate: could not comment on PR #$gate_pr_number" >&2
    fi
    return "$EX_FAIL"
}

gate_repo=
gate_base_branch=

# pr_load <pr>: reads the PR once; sets PR_HEAD, PR_BASE_REF, PR_AUTHOR (and PR_STATE, PR_DRAFT, PR_CROSS).
pr_load() {
    local pr=$1 owner name json
    owner=$(gate_cfg .repo.owner)
    name=$(gate_cfg .repo.name)
    [[ -n $owner && -n $name ]] || die "config has no repo.owner/repo.name"
    gate_repo=$owner/$name
    gate_base_branch=$(gate_cfg .baseBranch)
    gate_base_branch=${gate_base_branch:-main}
    json=$(gh pr view "$pr" --repo "$gate_repo" \
        --json number,state,isDraft,baseRefName,headRefOid,isCrossRepository,author,labels 2> /dev/null) || {
        echo "codeo gate: gh could not read PR #$pr" >&2
        exit "$EX_INFRA"
    }
    PR_STATE=$(jq -r '.state // ""' <<< "$json" 2> /dev/null) || PR_STATE=
    PR_DRAFT=$(jq -r '.isDraft // false' <<< "$json" 2> /dev/null) || PR_DRAFT=
    PR_BASE_REF=$(jq -r '.baseRefName // ""' <<< "$json" 2> /dev/null) || PR_BASE_REF=
    PR_HEAD=$(jq -r '.headRefOid // ""' <<< "$json" 2> /dev/null) || PR_HEAD=
    PR_CROSS=$(jq -r '.isCrossRepository // false' <<< "$json" 2> /dev/null) || PR_CROSS=
    PR_AUTHOR=$(jq -r '.author.login // ""' <<< "$json" 2> /dev/null) || PR_AUTHOR=
    if [[ ! $PR_HEAD =~ ^[0-9a-f]{40,64}$ ]]; then
        echo "codeo gate: gh returned no usable head commit for PR #$pr" >&2
        exit "$EX_INFRA"
    fi
}

# pr_trust: the gatekeeper runs the PR's own test code, so only same-repository PRs by a writer are accepted.
pr_trust() {
    local pr=$1 perm
    [[ $PR_STATE == OPEN ]] || gate_refuse "PR #$pr is not open (state: ${PR_STATE:-unknown})"
    [[ $PR_DRAFT != true ]] || gate_refuse "PR #$pr is a draft"
    [[ $PR_BASE_REF == "$gate_base_branch" ]] ||
        gate_refuse "PR #$pr targets \"$PR_BASE_REF\", not \"$gate_base_branch\""
    [[ $PR_CROSS != true ]] || gate_refuse "PR #$pr comes from a fork"
    [[ $PR_AUTHOR =~ ^[A-Za-z0-9][A-Za-z0-9-]*(\[bot\])?$ ]] ||
        gate_refuse "PR #$pr has no usable author login"
    perm=$(gh api "repos/$gate_repo/collaborators/$PR_AUTHOR/permission" --jq .permission 2> /dev/null) ||
        gate_refuse "could not read the permission of $PR_AUTHOR (failing closed)"
    case $perm in
        write | maintain | admin) ;;
        *) gate_refuse "$PR_AUTHOR has \"$perm\" permission; write, maintain or admin is required" ;;
    esac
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
        exit "$EX_MOVED"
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
        files=$(git -C "$trial_wt" diff --name-only --diff-filter=U 2> /dev/null | tr '\n' ' ')
        git -C "$trial_wt" merge --abort > /dev/null 2>&1 9>&- || true
        if [[ -z ${files// /} ]]; then
            echo "codeo gate: trial merge failed: $(head -n 1 <<< "$mout")" >&2
            exit "$EX_INFRA"
        fi
        FAIL_TEXT="the trial merge with $PR_BASE_REF conflicts in: $files"
        gate_fail conflict -
        return "$EX_FAIL"
    fi
    # shellcheck disable=SC2034  # used by the later tasks
    TRIAL_SHA=$(git -C "$trial_wt" rev-parse HEAD) || exit "$EX_INFRA"
}

# gate_exec <name> <dir> <cmd...>: runs the command in <dir> as a background child (so a TERM is handled at
# once), output to <state>/logs/<pr>/<name>.log. Records RES_<name> (pass|fail) and SECS_<name>; returns the
# command's status. The child never inherits the lock fd.
gate_exec() {
    local name=$1 dir=$2 key log start rc=0
    shift 2
    key=${name//-/_}
    log=$gate_state/logs/$gate_pr_number/$name.log
    mkdir -p "${log%/*}"
    start=$(date +%s)
    (cd "$dir" && exec setsid "$@") > "$log" 2>&1 9>&- &
    gate_child=$!
    wait "$gate_child" || rc=$?
    gate_child=
    printf -v "SECS_$key" '%s' "$(($(date +%s) - start))"
    if ((rc == 0)); then
        printf -v "RES_$key" pass
    else
        printf -v "RES_$key" fail
    fi
    return "$rc"
}

# run_gates <pr> <mode>: qc-verdict (the main copy, against the trial tree), containers --check, shellcheck,
# then the suite. The first failure stops the rest (they are recorded as skip).
run_gates() {
    local pr=$1 name failed= rc
    for name in "${gate_gates[@]}"; do
        if [[ -n $failed ]]; then
            printf -v "RES_${name//-/_}" skip
            continue
        fi
        rc=0
        case $name in
            qc-verdict)
                gate_exec "$name" "$trial_wt" env -u CODEO_PROJECT_ROOT bash "$main_wt/scripts/qc-verdict.sh" \
                    "$BASE_SHA" "$PR_HEAD" || rc=$?
                ;;
            containers) gate_exec "$name" "$trial_wt" bash scripts/containers.sh --check || rc=$? ;;
            shellcheck) gate_exec "$name" "$trial_wt" bash tools/shellcheck.sh || rc=$? ;;
            tests) gate_exec "$name" "$trial_wt" bash tests/run.sh || rc=$? ;;
        esac
        ((rc == 0)) && continue
        if [[ $name == shellcheck && $rc -eq 2 ]]; then
            echo "codeo gate: shellcheck is not installed or could not run (exit 2); nothing was reported on PR #$pr" >&2
            exit "$EX_INFRA"
        fi
        failed=$name
    done
    if [[ -n $failed ]]; then
        FAIL_TEXT="gate $failed failed"
        gate_fail "$failed" "$gate_state/logs/$pr/$failed.log"
        return "$EX_FAIL"
    fi
    return 0
}

run_pr() {
    # $1 PR number, $2 mode (merge, dry-run or no-merge)
    local pr=$1 mode=$2
    pr_load "$pr"
    pr_trust "$pr"
    wt_setup "$pr"
    gate_pr_number=$pr
    gate_run_mode=$mode
    rm -rf "${gate_state:?}/logs/$pr"
    mkdir -p "$gate_state/logs/$pr"
    trial_merge "$pr" || return $?
    run_gates "$pr" "$mode"
}

gate_install_traps() {
    trap gate_cleanup EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
}

cmd_run() {
    local pr= mode=merge arg
    for arg in "$@"; do
        case $arg in
            --dry-run | --no-merge)
                [[ $mode == merge ]] || die "--dry-run and --no-merge are exclusive"
                mode=${arg#--}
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

cmd_next() {
    (($# == 0)) || die "next takes no arguments"
    gate_require_local "next"
    gate_prereqs
    gate_install_traps
    gate_lock_take "-" || exit "$EX_BUSY"
    # Picking the queued PR arrives in a later task.
    exit 0
}

cmd_watch() {
    local arg
    while (($#)); do
        arg=$1
        case $arg in
            --once) ;;
            --interval)
                [[ ${2:-} =~ ^[1-9][0-9]*$ ]] || die "--interval needs a positive integer (seconds)"
                shift
                ;;
            *) die "unknown option for watch: $arg" ;;
        esac
        shift
    done
    gate_require_local "watch"
    gate_prereqs
    # The loop arrives in a later task.
    exit 0
}

cmd_status() {
    (($# == 0)) || die "status takes no arguments"
    echo "codeo gate: mode=$g_mode"
    local state
    state=$(gate_state_dir) || exit "$EX_USAGE"
    if [[ -f $state/gate.run ]]; then
        echo "codeo gate: run file: $(tr '\n' ' ' < "$state/gate.run")"
    else
        echo "codeo gate: idle"
    fi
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
        run | next | watch | status | settings) ;;
        *) die "unknown subcommand: $sub (run, next, watch, status, settings)" ;;
    esac
    gate_settings
    case $sub in
        settings) gate_print_settings ;;
        run) cmd_run "$@" ;;
        next) cmd_next "$@" ;;
        watch) cmd_watch "$@" ;;
        status) cmd_status "$@" ;;
    esac
}

# Sourced (by a test) the functions are defined and nothing runs.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
