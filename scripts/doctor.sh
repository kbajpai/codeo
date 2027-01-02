#!/usr/bin/env bash
# Checks the project is ready to run codeo. Prints one `ok|fail <check>: <detail>` line per check,
# runs every check even after a failure, and exits non-zero if any failed.
#
#   doctor.sh [--markdown] [--run-probes] [--team] [-h|--help]
#
# --help (or -h) prints the usage and the exit statuses on stdout and exits 0; an unknown argument prints
# `usage: doctor.sh [--markdown] [--run-probes] [--team]` on stderr and exits 2.
#
# By default doctor.sh is read-only with respect to unmerged working-tree code: it does not execute
# suites[].preflight commands, and only executes .devcontainer/scripts/{home-launch,image-check}.sh when
# they match committed origin/<baseBranch>. Pass --run-probes to explicitly execute working-tree probes.
#
# With --markdown nothing is printed per check; after the last check the checks are printed once as a
# Markdown table (Check, Status, Detail), one row per check in the order they ran. The exit status is the same.
# With --team, also verifies live GitHub Organization 2FA, team memberships & repository permission tiers,
# CODEOWNERS owner/SDET path mappings, and non-owner token scopes against .codeo/config.json team.roles.
#
# Each row is ok, unverified (the check could not prove anything; printed as `ok` in plain text, so the exit status is
# untouched, and marked ⚠️ in the --markdown table, where ok is ✅ and fail is ❌) or fail.
#
# Checks, in the order they run. Always printed: config, schema, plugin-pin (the installed codeo plugin against
# plugin.ref: read from the installed-plugins file, CODEO_PLUGINS_FILE, else
# $CLAUDE_CONFIG_DIR/plugins/installed_plugins.json, else ~/.claude/plugins/installed_plugins.json, the project's own
# entry before the user's; the running tree's version when that file has no usable codeo entry: absent, unreadable,
# no codeo@... key, or no version; under agy the plugin.json in agy's plugins folder, where in a container any mismatch
# is a reinstall), plugin-allow (the pin against the default branch's allow-list), codename,
# config-keys (every key in the config against lib/config-keys.tsv), gh-auth, gh-scopes, board, ruleset,
# ruleset-base, ruleset-review, ruleset-bypass, ruleset-branches, ruleset-tags (judged only when plugin.repo names
# this repository), ruleset-claims (no active branch ruleset blocks codeo-claim/** or codeo-live/**; judged under
# gate.mode local too), suites, deps, git-identity (user.name and user.email, as git
# sees them in the project, plus advisory alignment with verified GitHub emails / noreply address), overlays and superpowers (found under CLAUDE_CONFIG_DIR).
# Printed only when they apply:
#   priority-labels  only when issue.priority is true.
#   commit-signing   when config is valid: advisory check for required_signatures on baseBranch (with
#                    codeo-claim/** and codeo-live/** exclusion guidance; unverified on GitHub Free 403).
#   secret-scanning  when config is valid: advisory check inspecting repos/<repo> security_and_analysis
#                    for secret_scanning and secret_scanning_push_protection (unverified on Free/403).
#   actions-policy   only when .github/workflows/qc-verdict.yml runs on pull_request_target: checks that an active
#                    Actions policy allows pull_request_target for .github/workflows/qc-verdict.yml (unverified on an
#                    API permission/lookup error).
#   gate             only when the effective gate mode is local (the user's own mode from gate.sh config get mode, else
#                    the committed gate.mode; a fail row for an unusable user file, or for any value other than github or local): the
#                    gatekeeper's core tools (flock, setsid with --wait, git, gh, jq) plus runner-specific tools (docker when any
#                    suite has runner "container"; tar and ssh to gate.macHost when gate.macMode is not off and a "macos" suite is
#                    configured; and any host suite's declared preflight check), with a missing timeout noted as a warning when
#                    macMode is not off. In a container or
#                    sandbox (the file CODEO_DOCKERENV, CODEO_CONTAINERENV or CODEO_SANDBOX_MARK points at exists; defaults
#                    /.dockerenv, /run/.containerenv and ~/.codeo-sandbox) none of those probes runs: the
#                    settings and the user file are still validated, and the row is unverified,
#                    "host-only checks skipped inside a container". The ruleset rows
#                    follow the committed gate.mode, not the effective one: under a committed local, all ruleset
#                    checks (base, review, bypass, branches, tags, claims) remain active, with `ruleset` checking
#                    `codeo/gate` (and optional `gate.appId` integration_id pinning) instead of `ci.requiredChecks`;
#                    when GitHub reports HTTP 403 because rulesets are unavailable on the repository's plan, local
#                    mode reports them as unverified (`ok` in plain text) while github mode fails.
#   tools            only in a dev container, and only when the config lists tools.
#   agy              only when the configured review.agy.command is found or any review.agy.* key is set. Fails only
#                    for an invalid review.agy.* setting; installed or not, signed in or not and the model are
#                    reported, with a warning for a Claude model, and it is unverified when agy cannot be asked.
#   wiki             only when wiki.publish is true. Whether the wiki repository answers, from wiki.sh status;
#                    unverified when that cannot be read.
#   containers       only when the project has .devcontainer/ or .sbx/ scripts; tells files older, locally edited,
#                    newer than the plugin's templates, or missing.
#   host-service     only inside a container (not a sandbox) whose project has home-launch.sh and a serve
#                    directory; ok when a host answers, unverified when none does, fail on a malformed or refused
#                    configuration.
#   image            inside a container, whether the image was built from the Dockerfile in the clone.
#   home-guard       only when committed settings or container files set CODEO_HOME_EDITS=allow or
#                    CODEO_ALLOW_AGENT_MERGE=allow (keep break-glass overrides in personal environment or
#                    untracked local settings only).
#   workspace        only when .workspace is present in .codeo/config.json: validates workspace.runtime and
#                    workspace.capabilities[].
#   qc-config        only when .qc is present in .codeo/config.json: validates qc.requireDossier,
#                    qc.exemptActors[] and qc.exemptGlobs[].
# Every GitHub read is `gh api` except the board check's `gh project view`, which is GraphQL-backed; nothing uses the
# GraphQL-backed `gh issue|pr|run`.
# The ruleset check reads the effective rules for the base branch from
# `gh api repos/<owner>/<repo>/rules/branches/<base>`, which covers rulesets and branch
# protection alike, and compares required_status_checks contexts with ci.requiredChecks
# (default: tests, qc-verdict).
set -uo pipefail

help_text() {
    cat <<'HELP'
usage: doctor.sh [--markdown] [--run-probes] [--team] [-h|--help]

Checks the project is ready to run codeo and prints one `ok|fail <check>: <detail>` line per check.

  --markdown     print the checks once, after the last one, as a Markdown table (Check, Status, Detail)
  --run-probes   execute working-tree suite preflights and modified .devcontainer/scripts probes
  --team         verify GitHub Org 2FA, team memberships/permissions, CODEOWNERS, and token scopes against team.roles
  -h, --help     print this help and exit

Exit status: 0 all rows ok or unverified, 1 a check failed, 2 usage.
HELP
}

markdown=0
run_probes=0
team_mode=0
for arg in "$@"; do
    case $arg in
    --markdown) markdown=1 ;;
    --run-probes) run_probes=1 ;;
    --team) team_mode=1 ;;
    -h | --help)
        help_text
        exit 0
        ;;
    *)
        echo "usage: doctor.sh [--markdown] [--run-probes] [--team]" >&2
        exit 2
        ;;
    esac
done

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/engine.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/codename.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/mdcell.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/version.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/container-config.sh"
# shellcheck source=../lib/ui.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/ui.sh"

doctor_t0=$SECONDS
doctor_probe_label() {
    case "$1" in
        user) printf 'GitHub auth' ;;
        user-emails) printf 'GitHub emails' ;;
        repo-meta) printf 'repository security' ;;
        rulesets* | ruleset-* | rules) printf 'branch rulesets' ;;
        board* | view-* | fields-*) printf 'project board' ;;
        hostservice) printf 'host service SSH' ;;
        wiki*) printf 'wiki remote' ;;
        agy*) printf 'review backend' ;;
        lsremote | pinsha) printf 'plugin pin' ;;
        actions-polic*) printf 'Actions policy' ;;
        contents-*) printf 'CODEOWNERS' ;;
        labels) printf 'priority labels' ;;
        *) printf '%s' "$1" ;;
    esac
}

doctor_probe_ok() {
    local name=$1 rc=$2
    [[ "$rc" == 0 ]] && return 0
    case "$name" in
        hostservice) [[ "$rc" == 3 ]] && return 0 ;;
        contents-* | user-emails | repo-meta) return 0 ;;
    esac
    return 1
}

failed=0
row_status=() row_check=() row_detail=()
report() { # status (ok|unverified|fail) check detail; unverified prints as ok and never fails
    if [[ $markdown -eq 1 ]]; then
        row_status+=("$1") row_check+=("$2") row_detail+=("$3")
    else
        local shown=$1
        [[ $shown != unverified ]] || shown=ok
        printf '%s %s: %s\n' "$shown" "$2" "$3"
    fi
    [[ "$1" == ok || "$1" == unverified ]] || failed=1
}

# Probe the config in a subshell: codeo_die exits, and doctor must carry on past it.
config_msg=$("$CODEO_PLUGIN_ROOT/scripts/config.sh" validate 2>&1) && config_ok=1 || config_ok=0
if [[ $config_ok -eq 1 ]]; then
    report ok config "config.json is valid"
    report ok schema "supported (plugin understands up to $CODEO_SCHEMA)"
else
    report fail config "${config_msg#codeo: }"
    # A newer schema is a separate fact from an unreadable file; say so under its own check.
    schema=$(jq -r '.schema // empty' "$CODEO_STATE_DIR/config.json" 2>/dev/null || true)
    if [[ "$schema" =~ ^[0-9]+$ ]] && ((schema > CODEO_SCHEMA)); then
        report fail schema "$schema is newer than this plugin supports ($CODEO_SCHEMA)"
    elif [[ "$schema" =~ ^[0-9]+$ ]]; then
        report ok schema "supported (plugin understands up to $CODEO_SCHEMA)"
    else
        report fail schema "no usable schema value"
    fi
fi

cfg() { jq -r "$1" "$CODEO_STATE_DIR/config.json" 2>/dev/null; }

# The requireApproval codeo gate applies (the rule of scripts/gate.sh): prints true, false or invalid. An unset
# or null key is true when the project's default-branch.json requires an approval and lets nobody bypass it.
gate_require_approval() {
    local raw file="$CODEO_PROJECT_ROOT/.github/rulesets/default-branch.json"
    raw=$(jq -r 'if (.gate | type) == "object" and (.gate | has("requireApproval")) and .gate.requireApproval != null then
        if (.gate.requireApproval | type) == "boolean" then (.gate.requireApproval | tostring)
        else "BAD" end
      else "" end' "$CODEO_STATE_DIR/config.json" 2>/dev/null) || raw=BAD
    if [[ $raw == true || $raw == false ]]; then
        echo "$raw"
    elif [[ -n $raw ]]; then
        echo invalid
    elif [[ -n $CODEO_PROJECT_ROOT && ! -L $file && -f $file ]] \
        && jq -e '([.rules[]? | select(.type == "pull_request") | .parameters.required_approving_review_count // 0] | max // 0) >= 1 and ((.bypass_actors // []) | length) == 0' \
            "$file" >/dev/null 2>&1; then
        echo true
    else
        echo false
    fi
}

# The fetch phase. Every independent network read starts here, in the background, into a scratch directory; each
# check then reads its answer with fetch_get at the place the call used to be, so the rows, their order and their
# text do not change, only the waiting. A read whose check would not run is never started (same guard as the check).
#   fetch_start [-q] <name> <command...>   runs the command with stdin from /dev/null; its output goes to
#                                          $fetch_dir/<name>.out (stderr merged, or dropped with -q) and its status
#                                          to <name>.rc; the pid is kept in fetch_pid[<name>]
#   fetch_get <name>                       waits for that read and sets fetch_out and fetch_rc
# A background read that fails never ends the script (it runs `set -uo pipefail`, not -e); the EXIT trap stops any read nobody
# asked for (never waiting on it), so nothing outlives the run, and removes the directory.
# The fetch phase needs no bash 4: on bash older than 4 (stock macOS) there is no `declare -A`, so the reads run in the foreground,
# one after the other (CODEO_DOCTOR_SERIAL_READS=1 forces that). Other bash-4 constructs ahead of the deps row (`mapfile`, `${x,,}`)
# are not covered, so bash 3.2 can still abort before that row prints.
fetch_dir=$(mktemp -d "${TMPDIR:-/tmp}/doctor-fetch.XXXXXX" 2>/dev/null) || fetch_dir=$(mktemp -d /tmp/codeo-doctor.XXXXXX 2>/dev/null) \
    || { echo "fail doctor: cannot create a scratch directory"; exit 1; }
fetch_parallel_ok() { [[ -z ${CODEO_DOCTOR_SERIAL_READS:-} && ${BASH_VERSINFO[0]:-0} -ge 4 ]]; }
fetch_parallel=0
if fetch_parallel_ok; then
    fetch_parallel=1
    declare -A fetch_pid=()
fi
fetch_kill_tree() { # recursively stop a background read and every descendant (e.g. git-remote-https)
    local p=$1 c
    for c in $(pgrep -P "$p" 2>/dev/null || true); do
        fetch_kill_tree "$c"
    done
    kill "$p" 2>/dev/null || true
}
fetch_cleanup() { # stop the reads nobody consumed (and all their descendants) without waiting for them, then remove the directory
    ui_cleanup
    local pid
    for pid in ${fetch_pid[@]+"${fetch_pid[@]}"}; do
        if kill -0 "$pid" 2>/dev/null; then
            fetch_kill_tree "$pid"
            wait "$pid" 2>/dev/null || true
        fi
    done
    rm -rf "$fetch_dir"
}
trap fetch_cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
fetch_out="" fetch_rc=0
fetch_start() {
    local quiet=0 name key lbl rc=0
    if [[ ${1:-} == -q ]]; then quiet=1; shift; fi
    name=$1
    shift
    key=${name//[^A-Za-z0-9._-]/_}
    if [[ $fetch_parallel -eq 0 ]]; then
        lbl=$(doctor_probe_label "$name")
        ui_step_start "probe" "checking $lbl..."
        if [[ $quiet -eq 1 ]]; then
            (trap '' TTIN TTOU; "$@" >"$fetch_dir/$key.out" 2>/dev/null </dev/null; echo $? >"$fetch_dir/$key.rc")
        else
            (trap '' TTIN TTOU; "$@" >"$fetch_dir/$key.out" 2>&1 </dev/null; echo $? >"$fetch_dir/$key.rc")
        fi
        rc=$(cat "$fetch_dir/$key.rc" 2>/dev/null || echo 1)
        if doctor_probe_ok "$name" "$rc"; then
            ui_step_done "probe" "$lbl"
        else
            ui_step_fail "probe" "$lbl"
        fi
        return 0
    fi
    if [[ $quiet -eq 1 ]]; then
        (trap '' TTIN TTOU; "$@" >"$fetch_dir/$key.out" 2>/dev/null </dev/null; echo $? >"$fetch_dir/$key.rc") 2>/dev/null &
    else
        (trap '' TTIN TTOU; "$@" >"$fetch_dir/$key.out" 2>&1 </dev/null; echo $? >"$fetch_dir/$key.rc") 2>/dev/null &
    fi
    fetch_pid[$name]=$!
}
fetch_get() {
    local key=${1//[^A-Za-z0-9._-]/_} lbl
    if [[ $fetch_parallel -eq 1 && -n ${fetch_pid[$1]:-} ]]; then
        lbl=$(doctor_probe_label "$1")
        ui_step_start "probe" "checking $lbl..."
        wait "${fetch_pid[$1]}" 2>/dev/null || true
        unset 'fetch_pid[$1]' # reaped: cleanup must not signal a pid that may be reused
        fetch_rc=$(cat "$fetch_dir/$key.rc" 2>/dev/null) || fetch_rc=1
        [[ -n $fetch_rc ]] || fetch_rc=1
        if doctor_probe_ok "$1" "$fetch_rc"; then
            ui_step_done "probe" "$lbl"
        else
            ui_step_fail "probe" "$lbl"
        fi
    else
        fetch_rc=$(cat "$fetch_dir/$key.rc" 2>/dev/null) || fetch_rc=1
        [[ -n $fetch_rc ]] || fetch_rc=1
    fi
    fetch_out=$(cat "$fetch_dir/$key.out" 2>/dev/null) || fetch_out=""
}

# doctor_trusted_base: resolve the trusted origin base branch (preferring origin/HEAD over working-tree config).
doctor_trusted_base() {
    local head_ref="" b="" cfg_b=""
    head_ref=$(git -C "$CODEO_PROJECT_ROOT" symbolic-ref -q refs/remotes/origin/HEAD 2>/dev/null || true)
    head_ref=${head_ref#refs/remotes/origin/}
    if [[ -n "$head_ref" && "$head_ref" != -* && "$head_ref" != *..* ]]; then
        cfg_b=$(git -C "$CODEO_PROJECT_ROOT" show "origin/$head_ref:.codeo/config.json" 2>/dev/null | jq -r '.baseBranch // empty' 2>/dev/null || true)
        if [[ -n "$cfg_b" && "$cfg_b" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && "$cfg_b" != *..* ]]; then
            b=$cfg_b
        else
            b=$head_ref
        fi
    fi
    if [[ -z "$b" && -n "${base:-}" && "$base" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && "$base" != *..* ]]; then
        b=$base
    fi
    printf '%s\n' "${b:-main}"
}

# doctor_matches_base <rel-path>: return 0 iff working-tree <rel-path> matches committed origin/<trusted_base>:<rel-path>.
doctor_matches_base() {
    local rel=$1 tb base_blob wt_blob
    [[ -n "${CODEO_PROJECT_ROOT:-}" && -f "$CODEO_PROJECT_ROOT/$rel" ]] || return 1
    tb=$(doctor_trusted_base)
    base_blob=$(git -C "$CODEO_PROJECT_ROOT" rev-parse -q --verify "origin/$tb:$rel" 2>/dev/null || true)
    [[ -n "$base_blob" ]] || return 1
    wt_blob=$(git -C "$CODEO_PROJECT_ROOT" hash-object -- "$CODEO_PROJECT_ROOT/$rel" 2>/dev/null || true)
    [[ -n "$wt_blob" && "$base_blob" == "$wt_blob" ]]
}

# Wave 1: what the config allows to be read now. Values are computed once here and the checks below reuse them.
fetch_gh=0
command -v gh >/dev/null 2>&1 && fetch_gh=1
[[ $fetch_gh -eq 0 ]] || fetch_start user gh api -i user
[[ $fetch_gh -eq 0 ]] || fetch_start -q user-emails gh api user/emails

board_owner="" projects="" gate="" gate_mode="" gate_repo_mode="" gate_user_err="" has_board=0
repo="" base="" base_enc=""
allow_repo="" allow_ref="" allow_sha="" allow_has_sha="" allow_base="" allow_lsremote_ran=0 allow_ssh_cfg=""
agy_settings="" agy_settings_rc=0 agy_diag="" agy_cmd="" agy_found=0 agy_keys=0
claude_review_rc=0 claude_review_diag=""
host_mode="" agy_allowed=0 agy_cross_rc=0 agy_cross_err=""
host_mode=$(codeo_host_mode 2>/dev/null) || host_mode=claude
hs_script="$CODEO_PROJECT_ROOT/.devcontainer/scripts/home-launch.sh" hs_bin="" hs_start=0 hs_untrusted=0
if [[ $config_ok -eq 1 ]]; then
    board_owner=$(cfg '.board.owner // empty')
    projects=$(cfg '.board.projects[]?')
    has_board=0
    [[ -n "$board_owner" || -n "$projects" ]] && has_board=1
    gate=$(cfg '.board.gateProject // empty')
    gate_mode_set=$(cfg 'if (.gate | type == "object") and (.gate | has("mode")) then "1" else "0" end')
    gate_mode=$(cfg '.gate.mode // empty')
    # The committed mode alone decides whether the ruleset rows are read and judged; a person's own setting never does.
    gate_repo_mode=$gate_mode
    # The effective mode (for the gate row): the user's own (gate.sh config get mode), else the committed gate.mode. A
    # user file that cannot be used is a gate fail row.
    gate_user_err_file=$fetch_dir/gate-user.err
    gate_user_rc=0
    gate_user_mode=$(bash "$CODEO_PLUGIN_ROOT/scripts/gate.sh" config get mode 2>"$gate_user_err_file" </dev/null) || gate_user_rc=$?
    if [[ $gate_user_rc -eq 0 ]]; then
        gate_mode=$gate_user_mode
    elif [[ $gate_user_rc -ne 1 ]]; then
        gate_user_err=$(head -n 1 "$gate_user_err_file")
        gate_user_err=${gate_user_err#codeo gate: }
        [[ -n $gate_user_err ]] || gate_user_err="gate.sh config get mode exited $gate_user_rc"
    fi
    rm -f "$gate_user_err_file"
    [[ -z "$gate" ]] || projects=$(printf '%s\n%s\n' "$projects" "$gate" | awk 'NF && !seen[$0]++')
    repo="$(cfg .repo.owner)/$(cfg .repo.name)"
    base=$(cfg .baseBranch)
    # A base branch such as release/1.x holds a "/" that would split the URL path.
    base_enc=$(jq -rn --arg b "$base" '$b | @uri')
    if [[ $fetch_gh -eq 1 ]]; then
        if [[ $has_board -eq 1 ]]; then
            while IFS= read -r p; do
                [[ -n "$p" ]] || continue
                fetch_start -q "view-$p" gh project view "$p" --owner "$board_owner" --format json
                fetch_start -q "fields-$p" gh project field-list "$p" --owner "$board_owner" --format json
            done <<<"$projects"
        fi
        [[ $(cfg '.issue.priority == true') != true ]] || fetch_start -q labels gh api --paginate "repos/$repo/labels" -q '.[].name'
        # Both the base branch's effective rules and the rulesets list are read under every committed gate.mode.
        fetch_start rules gh api "repos/$repo/rules/branches/$base_enc"
        fetch_start rulesets gh api --paginate "repos/$repo/rulesets"
        fetch_start repo-meta gh api "repos/$repo"
        # actions-policy: only when .github/workflows/qc-verdict.yml uses pull_request_target.
        qc_wf_file="$CODEO_PROJECT_ROOT/.github/workflows/qc-verdict.yml"
        if [[ -f $qc_wf_file ]] && grep -v '^[[:space:]]*#' "$qc_wf_file" | grep -qE '^[[:space:]]*pull_request_target([[:space:]:]|$)'; then
            ap_check=1
            fetch_start actions-policies gh api "repos/$repo/actions/policies"
        fi
    fi

    # plugin-allow: the default branch (origin/HEAD, else asked of origin) and the commit the tag resolves to.
    allow_repo=$(cfg '.plugin.repo // empty | select(type == "string")')
    allow_ref=$(cfg '.plugin.ref // empty | select(type == "string")')
    allow_sha=$(cfg '.plugin.sha // empty')
    allow_has_sha=$(cfg '.plugin | objects | has("sha") and .sha != null and .sha != ""')
    allow_base=$(git symbolic-ref -q refs/remotes/origin/HEAD 2>/dev/null || true)
    allow_base=${allow_base#refs/remotes/origin/}
    if [[ -z $allow_base && -n $allow_repo && -n $allow_ref ]]; then
        allow_lsremote_ran=1
        allow_secs=${CODEO_DOCTOR_LSREMOTE_TIMEOUT:-20}
        [[ "$allow_secs" =~ ^[1-9][0-9]*$ ]] || allow_secs=20
        allow_env=(GIT_TERMINAL_PROMPT=0 SSH_ASKPASS_REQUIRE=never)
        allow_ssh_cfg=$(git config --get core.sshCommand 2>/dev/null || true)
        # Batch-mode ssh only when no variable or core.sshCommand names one: GIT_SSH_COMMAND would override it (#734).
        if [[ -z ${GIT_SSH:-} && -z ${GIT_SSH_COMMAND:-} && -z $allow_ssh_cfg ]]; then
            allow_env+=("GIT_SSH_COMMAND=ssh -o BatchMode=yes -o ConnectTimeout=10")
        fi
        # Bounded by setsid --wait + timeout/gtimeout -k 5 when available (detaching /dev/tty so SSH cannot
        # stop uutils timeout with SIGTTIN), or codeo_run_bounded's pure-bash watchdog when neither is on PATH.
        allow_bin=$(codeo_timeout_bin)
        if [[ -n $allow_bin ]]; then
            allow_bound=()
            if setsid --wait true </dev/null >/dev/null 2>&1; then
                allow_bound=(setsid --wait)
            fi
            allow_bound+=("$allow_bin" -k 5 "$allow_secs")
            fetch_start -q lsremote env "${allow_env[@]}" "${allow_bound[@]}" git ls-remote --symref origin HEAD
        else
            fetch_start -q lsremote codeo_run_bounded "$allow_secs" env "${allow_env[@]}" git ls-remote --symref origin HEAD
        fi
    fi
    if [[ -n $allow_repo && -n $allow_ref && $allow_repo =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ && $allow_repo != ./* && $allow_repo != ../* && $allow_repo != */. && $allow_repo != */.. \
        && $allow_ref =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ && $allow_has_sha == true && $allow_sha =~ ^[0-9a-f]{40}$ ]]; then
        fetch_start -q pinsha codeo_pin_sha "$allow_repo" "$allow_ref"
    fi

    # agy: check host mode / cross-engine opt-in first so single-engine claude mode never invokes agy.
    # Settings are still validated locally (no agy call); the status probe runs only when agy is allowed.
    agy_cross_err_file=$fetch_dir/agy-cross.err
    agy_cross_rc=0
    codeo_agy_allowed >/dev/null 2>"$agy_cross_err_file" || agy_cross_rc=$?
    agy_cross_err=$(head -n 1 "$agy_cross_err_file" 2>/dev/null) || agy_cross_err=""
    rm -f "$agy_cross_err_file"
    [[ $agy_cross_rc -ne 0 ]] || agy_allowed=1

    agy_err=$(mktemp "$fetch_dir/agy.XXXXXX") || agy_err=/dev/null
    agy_settings=$(bash "$CODEO_PLUGIN_ROOT/scripts/review.sh" settings 2>"$agy_err") || agy_settings_rc=$?
    agy_diag=$(head -n 1 "$agy_err" 2>/dev/null) || agy_diag=""
    [[ $agy_err == /dev/null ]] || rm -f "$agy_err"
    # Also validate review.claude.* settings when present so `/` in review.claude.command is caught even when default backend is agy.
    if [[ $agy_settings_rc -eq 0 ]] && jq -e '(.review | type == "object") and (.review | has("claude")) and .review.claude != null' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1; then
        claude_err=$(mktemp "$fetch_dir/claude-rev.XXXXXX") || claude_err=/dev/null
        bash "$CODEO_PLUGIN_ROOT/scripts/review.sh" settings --backend claude >/dev/null 2>"$claude_err" || claude_review_rc=$?
        claude_review_diag=$(head -n 1 "$claude_err" 2>/dev/null) || claude_review_diag=""
        [[ $claude_err == /dev/null ]] || rm -f "$claude_err"
    fi
    agy_cmd=$(sed -n 's/^command=//p' <<<"$agy_settings")
    if [[ $agy_settings_rc -eq 0 && $claude_review_rc -eq 0 ]]; then
        agy_keys=$(jq -r '(.review.agy // {}) | if type == "object" then keys | length else 0 end' "$CODEO_STATE_DIR/config.json" 2>/dev/null) || agy_keys=0
        if [[ -n "$agy_cmd" ]] && command -v -- "$agy_cmd" >/dev/null 2>&1; then
            agy_found=1
        fi
        if [[ $agy_allowed -eq 1 && ( $host_mode == agy || $agy_found -eq 1 || "${agy_keys:-0}" =~ ^[1-9][0-9]*$ ) ]]; then
            # Bounded by timeout, or gtimeout when timeout is absent, or a pure-bash watchdog when neither is on PATH.
            agy_secs=${CODEO_DOCTOR_STATUS_TIMEOUT:-40}
            [[ "$agy_secs" =~ ^[1-9][0-9]*$ ]] || agy_secs=40
            agy_bin=$(codeo_timeout_bin)
            if [[ -n $agy_bin ]]; then
                fetch_start -q agy-status "$agy_bin" "$agy_secs" bash "$CODEO_PLUGIN_ROOT/scripts/review.sh" status
            else
                fetch_start -q agy-status codeo_run_bounded "$agy_secs" bash "$CODEO_PLUGIN_ROOT/scripts/review.sh" status
            fi
        fi
    fi

    # wiki: only when wiki.publish is true.
    if jq -e '(.wiki // {}) | type == "object" and .publish == true' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1; then
        wiki_bound=()
        wiki_bin=$(codeo_timeout_bin)
        [[ -z $wiki_bin ]] || wiki_bound=("$wiki_bin" 40)
        fetch_start -q wiki-status ${wiki_bound[@]+"${wiki_bound[@]}"} bash "$CODEO_PLUGIN_ROOT/scripts/wiki.sh" status
    fi
fi

# host-service: only inside a container (not a sandbox) whose clone ships home-launch.sh and whose serve directory exists;
# the ping is bounded, and with neither timeout nor gtimeout on PATH it is not run. Working-tree home-launch.sh is only
# executed when --run-probes is passed or its blob matches committed origin/<baseBranch>.
if [[ -e ${CODEO_DOCKERENV:-/.dockerenv} || -e ${CODEO_CONTAINERENV:-/run/.containerenv} ]] \
    && [[ ! -e ${CODEO_SANDBOX_MARK:-${HOME:-}/.codeo-sandbox} && -d ${CODEO_SERVE_DIR:-${HOME:-}/.config/codeo-serve} && -f $hs_script ]]; then
    hs_start=1
    if [[ $run_probes -eq 1 ]] || doctor_matches_base ".devcontainer/scripts/home-launch.sh"; then
        hs_bin=$(codeo_timeout_bin)
        # stdout is the read's output; stderr goes to its own file, because the row tells the two apart.
        hs_run() { CODEO_POOL_TIMEOUT=10 "$hs_bin" 40 bash "$hs_script" ping 2>"$fetch_dir/hostservice.err"; }
        [[ -z $hs_bin ]] || fetch_start -q hostservice hs_run
    else
        hs_untrusted=1
    fi
fi

# exec_word <command>: the first word after any leading KEY=VAL assignments; nothing when none is left.
exec_word() {
    local w
    for w in $1; do
        [[ $w =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] && continue
        printf '%s' "$w"
        return 0
    done
}

# plugin-pin: the installed codeo plugin must match the release plugin.ref pins, else teammates and
# containers run another codeo than the project names. Only a ref of exactly vX.Y.Z can be compared; a
# branch or SHA is "cannot verify", and no plugin.ref is "not pinned". When codeo is not installed in the
# active engine's plugin directory, doctor falls back to the running tree's version: a mismatch still fails,
# while a tree match warns (unverified, exit 0) that codeo is not installed in that engine.
plugins_file=${CODEO_PLUGINS_FILE:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json}
if [[ $config_ok -eq 0 ]]; then
    report fail plugin-pin "skipped: config is unusable"
else
    pin_ref=$(cfg '.plugin.ref // empty | select(type == "string")')
    if [[ -z $pin_ref ]]; then
        report ok plugin-pin "not pinned"
    elif [[ ! $pin_ref =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        report unverified plugin-pin "cannot verify, plugin.ref \"$pin_ref\" is not a vX.Y.Z tag"
    else
        pin_installed_ver=""
        pin_from_tree=0
        if [[ $host_mode == agy ]]; then
            pin_installed_ver=$(codeo_agy_installed_version) || pin_installed_ver=""
        else
            pin_installed_ver=$(codeo_installed_version "$plugins_file" "$CODEO_PROJECT_ROOT") || pin_installed_ver=""
        fi
        if [[ -n $pin_installed_ver ]]; then
            running=$pin_installed_ver
        else
            pin_from_tree=1
            running=$(codeo_version) || running=""
        fi
        if [[ -z $running ]]; then
            report unverified plugin-pin "cannot verify, this plugin's version is unreadable"
        elif [[ ! $running =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
            report unverified plugin-pin "cannot verify, this plugin's version ($running) is not a release version"
        elif [[ $(codeo_version_cmp "$running" "${pin_ref#v}") == 0 ]]; then
            if [[ $pin_from_tree -eq 1 ]]; then
                pin_repo=$(cfg '.plugin.repo // empty | select(type == "string")')
                pin_repo=${pin_repo:-kbajpai/codeo}
                if [[ $host_mode == agy ]]; then
                    report unverified plugin-pin "codeo is not installed in agy (running from tree $running, matches plugin.ref); install with: curl -fsSL https://raw.githubusercontent.com/$pin_repo/main/install.sh | bash -s -- --plugin-only --version $pin_ref --engine agy"
                else
                    report unverified plugin-pin "codeo is not installed in claude (running from tree $running, matches plugin.ref); install with: curl -fsSL https://raw.githubusercontent.com/$pin_repo/main/install.sh | bash -s -- --plugin-only --version $pin_ref"
                fi
            else
                report ok plugin-pin "this plugin is $running, as plugin.ref pins"
            fi
        else
            if [[ $host_mode == agy && ( -e ${CODEO_DOCKERENV:-/.dockerenv} || -e ${CODEO_CONTAINERENV:-/run/.containerenv} ) ]]; then
                # agy's plugin folder is shared by every project of one owner, so either direction is a reinstall here.
                report fail plugin-pin "this plugin is $running but plugin.ref pins ${pin_ref#v}; another project's container may have installed it, because agy's plugin folder is shared: run CODEO_HOST_MODE=agy bash .devcontainer/scripts/plugins.sh"
            elif [[ $(codeo_version_cmp "$running" "${pin_ref#v}") == 1 ]]; then
                report fail plugin-pin "this plugin is $running but plugin.ref pins ${pin_ref#v}; the pin is behind, so move it forward instead of downgrading: set plugin.ref to v$running and set plugin.sha to the commit v$running points at (not to the tag); set ref under extraKnownMarketplaces.codeo.source in .claude/settings.json to v$running; commit (see docs/updating.md, Moving a project's pin)"
            else
                pin_repo=$(cfg '.plugin.repo // empty | select(type == "string")')
                pin_repo=${pin_repo:-kbajpai/codeo}
                if [[ $host_mode == agy ]]; then
                    report fail plugin-pin "this plugin is $running but plugin.ref pins ${pin_ref#v}; install the pinned release with: curl -fsSL https://raw.githubusercontent.com/$pin_repo/main/install.sh | bash -s -- --plugin-only --version $pin_ref --engine agy; for a private repository: gh api 'repos/$pin_repo/contents/install.sh?ref=main' -H 'Accept: application/vnd.github.raw' | bash -s -- --plugin-only --version $pin_ref --engine agy (see docs/updating.md, Moving a project's pin)"
                else
                    report fail plugin-pin "this plugin is $running but plugin.ref pins ${pin_ref#v}; install the pinned release with: curl -fsSL https://raw.githubusercontent.com/$pin_repo/main/install.sh | bash -s -- --plugin-only --version $pin_ref; for a private repository: gh api 'repos/$pin_repo/contents/install.sh?ref=main' -H 'Accept: application/vnd.github.raw' | bash -s -- --plugin-only --version $pin_ref (see docs/updating.md, Moving a project's pin)"
                fi
            fi
        fi
    fi
fi

# plugin-allow: the pin must be one the project's default branch allows, the rule .devcontainer/scripts/plugins.sh
# applies before it installs codeo (written twice because plugins.sh runs before any plugin is installed, so it
# cannot source this one; tests/plugin-allow.tsv holds the rows both must agree on). The base copy of
# .codeo/config.json is origin's default branch (from origin/HEAD, never this checkout's baseBranch): plugin.repo
# must be owner/name (no . or .. part) and exactly in that copy's plugin.allow (default: its own plugin.repo),
# plugin.ref a vN.N.N tag, and plugin.sha (required when plugin.ref is set) 40 lower-case hex and the commit the
# tag resolves to (not checked when the tag cannot be looked up, as in plugins.sh). The default
# branch comes from origin/HEAD, else from asking origin (git ls-remote --symref); doctor never fetches, so the
# copy read is the local origin/<branch>. An unreadable base fails.
if [[ $config_ok -eq 0 ]]; then
    report fail plugin-allow "skipped: config is unusable"
else
    # The values and the two reads (lsremote, pinsha) come from the fetch phase above.
    allow_lsremote_rc=0
    if [[ -z $allow_base && $allow_lsremote_ran -eq 1 ]]; then
        fetch_get lsremote
        allow_out=$fetch_out
        allow_lsremote_rc=$fetch_rc
        while IFS= read -r allow_line; do
            if [[ $allow_line == 'ref: refs/heads/'*$'\t'HEAD ]]; then allow_line=${allow_line#ref: refs/heads/}; allow_base=${allow_line%$'\t'HEAD}; break; fi
        done <<<"$allow_out"
        [[ $allow_base != -* ]] || allow_base=
    fi
    allow_origin_url=""
    [[ -n $allow_base ]] || allow_origin_url=$(git remote get-url origin 2>/dev/null || true)
    if [[ -z $allow_repo || -z $allow_ref ]]; then
        report ok plugin-allow "not pinned"
    elif [[ ! $allow_repo =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ || $allow_repo == ./* || $allow_repo == ../* || $allow_repo == */. || $allow_repo == */.. ]]; then
        report fail plugin-allow "plugin.repo $allow_repo is not owner/name"
    elif [[ -z $allow_base && $allow_lsremote_ran -eq 1 && ( $allow_lsremote_rc -eq 124 || $allow_lsremote_rc -eq 137 ) ]]; then
        report unverified plugin-allow "cannot verify, default branch lookup on origin timed out"
    elif [[ -z $allow_base && $allow_lsremote_ran -eq 1 && $allow_lsremote_rc -ne 0 \
        && -n $allow_origin_url && $allow_origin_url != /* && $allow_origin_url != ./* && $allow_origin_url != ../* && $allow_origin_url != file://* \
        && ( $allow_origin_url == *://* || $allow_origin_url == *:* ) ]]; then
        report unverified plugin-allow "cannot verify, origin did not answer default branch lookup"
    elif ! allow_cfg=$(git show "origin/${allow_base:-HEAD}:.codeo/config.json" 2>/dev/null) || ! jq -e 'type == "object"' >/dev/null 2>&1 <<<"$allow_cfg"; then
        report fail plugin-allow "cannot read origin/${allow_base:-HEAD}:.codeo/config.json"
    elif ! jq -e --arg r "$allow_repo" '(.plugin.allow // [.plugin.repo]) | arrays | index($r)' >/dev/null 2>&1 <<<"$allow_cfg"; then
        report fail plugin-allow "plugin.repo $allow_repo is not in the allow-list on origin/$allow_base"
    elif [[ ! $allow_ref =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        report fail plugin-allow "plugin.ref $allow_ref is not a vN.N.N tag"
    elif [[ $allow_has_sha != true ]]; then
        report fail plugin-allow "plugin.sha is required when plugin.ref is set; set plugin.sha to the 40-char commit SHA of $allow_ref"
    elif [[ ! $allow_sha =~ ^[0-9a-f]{40}$ ]]; then
        report fail plugin-allow "plugin.sha is not 40 hex characters"
    elif fetch_get pinsha; tag_sha=$fetch_out; [[ $fetch_rc -ne 0 ]]; then
        report unverified plugin-allow "$allow_repo@$allow_ref, cannot verify plugin.sha (the tag could not be looked up)"
    elif [[ $allow_sha != "$tag_sha" ]]; then
        report fail plugin-allow "plugin.sha does not match the tag $allow_ref (it resolves to $tag_sha); set plugin.sha to it"
    else
        report ok plugin-allow "$allow_repo@$allow_ref, plugin.sha set"
    fi
fi

# codename: the project's own key, used by projects that derive their tooling names from it. Absent is
# fine when .devcontainer/scripts/role.sh is absent, but required whenever role.sh is present (role.sh
# fails closed to stray without codename); present, it must be a string of lower-case letters and digits
# with single hyphens between them, starting with a letter, 2 to 30 characters.
if [[ $config_ok -eq 0 ]]; then
    report fail codename "skipped: config is unusable"
elif [[ $(cfg 'has("codename")') != true ]]; then
    if [[ -f "$CODEO_PROJECT_ROOT/.devcontainer/scripts/role.sh" ]]; then
        report fail codename "not set, but .devcontainer/scripts/role.sh is present (role.sh returns stray without codename); set codename in .codeo/config.json"
    else
        report ok codename "not set"
    fi
elif [[ $(cfg '.codename | type') != string ]]; then
    report fail codename "must be a string, found $(cfg '.codename | type')"
else
    codename=$(cfg '.codename')
    if [[ $codename =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ && ${#codename} -ge 2 && ${#codename} -le 30 ]]; then
        report ok codename "$codename"
    else
        report fail codename "\"$codename\" is not valid: lower-case letters, digits and single hyphens between them, starting with a letter, 2-30 characters"
    fi
fi

# codeowners_pattern_regex <pattern>: prints an extended regex that matches a repository-relative file path
# the way a gitignore-style CODEOWNERS pattern does: a leading or inner / anchors it, a trailing / is a
# directory (its contents match), * stays inside a segment, ** crosses them, ? is one non-/ character, and
# a pattern with no / matches at any depth, and a final /* stays directly inside its directory. Every other
# character is literal.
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

# codeowners_covers <path> <text>: succeeds when <path> (/.github/, /.codeo/config.json, /.codeo/overlays/,
# /.devcontainer/ or /.claude/settings.json) is owned by CODEOWNERS <text> as GitHub reads it. Single files are
# tested directly; directories are tested through direct and nested sample files, and are owned only when every
# sample file is. For each sample file the last non-comment line whose pattern matches it decides, and that line
# must name an owner (a field with an @); a last matching line with no owner leaves the file un-owned. Patterns
# are turned into regexes and never glob-expanded.
codeowners_covers() {
    local want=$1 text=$2 line pat rest file re o have verdict=0
    local -a owners files
    case $want in
        /.github/) files=(.github/CODEOWNERS .github/codeo-probe .github/workflows/codeo-probe.yml) ;;
        /.codeo/config.json) files=(.codeo/config.json) ;;
        /.codeo/overlays/) files=(.codeo/overlays/codeo-probe.md .codeo/overlays/sub/codeo-probe.md) ;;
        /.devcontainer/) files=(.devcontainer/devcontainer.json .devcontainer/Dockerfile .devcontainer/scripts/codeo-probe.sh) ;;
        /.claude/settings.json) files=(.claude/settings.json) ;;
        *) return 1 ;;
    esac
    set -f
    for file in "${files[@]}"; do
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

# codeowners_owners_for_file <rel-path> <text>: prints space-separated owner tokens (fields containing @)
# from the last matching non-comment line in CODEOWNERS <text> for repository-relative <rel-path>.
codeowners_owners_for_file() {
    local file=${1#/} text=$2 line pat rest re o matched=""
    local -a owners
    set -f
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        read -r pat rest <<<"$line"
        [[ -z $pat || $pat == \#* ]] && continue
        re=$(codeowners_pattern_regex "$pat")
        [[ $file =~ $re ]] || continue
        read -ra owners <<<"${rest%%#*}"
        matched=""
        for o in ${owners[@]+"${owners[@]}"}; do
            [[ $o == *@* ]] && matched="${matched:+$matched }$o"
        done
    done <<<"$text"
    set +f
    printf '%s' "$matched"
}

# config-keys: every key the config holds, at every level, must be in lib/config-keys.tsv, else it is a typo
# or was written for a newer codeo and no codeo reads it. One line names every unknown key; one known key
# at the same level a single edit away is offered as the likely intent. A trailing .* in the table marks a
# free map (board.statuses, labelTypes): the map and everything beneath it passes.
keys_within_one_edit() { # a b: succeeds when b is a, or a with one character inserted, deleted or replaced
    local a=$1 b=$2 i
    ((${#a} - ${#b} <= 1 && ${#b} - ${#a} <= 1)) || return 1
    [[ $a != "$b" ]] || return 1
    local n=${#a}; ((${#b} < n)) && n=${#b}
    i=0; while ((i < n)) && [[ ${a:i:1} == "${b:i:1}" ]]; do i=$((i + 1)); done
    if ((${#a} == ${#b})); then
        [[ ${a:i+1} == "${b:i+1}" ]]
    elif ((${#a} > ${#b})); then
        [[ ${a:i+1} == "${b:i}" ]]
    else
        [[ ${a:i} == "${b:i+1}" ]]
    fi
}
if [[ $config_ok -eq 0 ]]; then
    report fail config-keys "skipped: config is unusable"
else
    key_table=$CODEO_PLUGIN_ROOT/lib/config-keys.tsv
    known=() free=() unknown=()
    while IFS= read -r k; do
        [[ -n $k && $k != '#'* ]] || continue
        if [[ $k == *.'*' ]]; then free+=("${k%.\*}"); known+=("${k%.\*}"); else known+=("$k"); fi
    done < "$key_table"
    while IFS= read -r path; do
        [[ -n $path ]] || continue
        for u in ${unknown[@]+"${unknown[@]}"}; do [[ $path == "$u".* ]] && continue 2; done
        for k in "${known[@]}"; do [[ $path == "$k" ]] && continue 2; done
        for k in ${free[@]+"${free[@]}"}; do [[ $path == "$k".* ]] && continue 2; done
        unknown+=("$path")
    done < <(jq -r '[paths | map(if type == "number" then "[]" else gsub("\\."; "\u0001") end) | join(".")] | unique | .[]' "$CODEO_STATE_DIR/config.json" 2>/dev/null)
    if [[ ${#unknown[@]} -eq 0 ]]; then
        report ok config-keys "every key is known"
    else
        parts=()
        for path in "${unknown[@]}"; do
            parent="" leaf=$path
            [[ $path == *.* ]] && { parent=${path%.*}.; leaf=${path##*.}; }
            near=()
            for k in "${known[@]}"; do
                [[ $k == "$parent"* && ${k#"$parent"} != *.* ]] || continue
                keys_within_one_edit "$leaf" "${k#"$parent"}" && near+=("$k")
            done
            if [[ $leaf == *$'\x01'* ]]; then
                flat=${leaf//$'\x01'/.} nested=${path//$'\x01'/.}
                part="unknown key $nested (misspelt, or written for a newer codeo)"
                # Name the nested form only when it is a key codeo reads.
                for k in "${known[@]}"; do
                    [[ $k == "$nested" ]] && { part+="; \"$flat\" is a flat key, nest it as ${nested//./ → }"; break; }
                done
            else
                part="unknown key ${path//$'\x01'/.} (misspelt, or written for a newer codeo)"
                [[ ${#near[@]} -eq 1 ]] && part+="; did you mean ${near[0]}?"
            fi
            parts+=("$part")
        done
        joined=$(printf '%s, ' "${parts[@]}")
        report fail config-keys "${joined%, }"
    fi
fi

# gh-auth and gh-scopes share one call: -i keeps the response headers, which carry the scopes.
if ! command -v gh >/dev/null 2>&1; then
    report fail gh-auth "gh is not installed"
    response=""
elif fetch_get user; response=$fetch_out; [[ $fetch_rc -eq 0 ]]; then
    report ok gh-auth "gh api user succeeded"
else
    report fail gh-auth "gh api user failed: $(printf '%s' "$response" | head -n 1)"
    response=""
fi

# board_owner, projects and has_board come from the fetch phase above.

if [[ $config_ok -eq 0 ]]; then
    # An unusable config says nothing about the board, so "no board configured" would be a false ok.
    report fail gh-scopes "skipped: config is unusable"
elif [[ $has_board -eq 0 ]]; then
    report ok gh-scopes "no board configured; the project scope is not needed"
elif [[ -z "$response" ]]; then
    report fail gh-scopes "cannot read scopes without a working gh login"
else
    scopes=$(printf '%s\n' "$response" | tr -d '\r' | grep -i '^x-oauth-scopes:' | head -n 1 | cut -d: -f2- || true)
    if ! printf '%s\n' "$response" | grep -i '^x-oauth-scopes:' >/dev/null; then
        # Fine-grained PATs and App/Actions tokens send no scopes header; the board check decides.
        report unverified gh-scopes "cannot verify scopes for this token type; the board check decides"
    elif [[ ",$(printf '%s' "$scopes" | tr -d ' ')," == *,project,* ]]; then
        report ok gh-scopes "the project scope is granted"
    else
        report fail gh-scopes "the token lacks the project scope; run 'gh auth refresh -s project'"
    fi
fi

if [[ $config_ok -eq 0 ]]; then
    report fail board "skipped: config is unusable"
elif [[ $has_board -eq 0 ]]; then
    report ok board "no board configured"
elif ! command -v gh >/dev/null 2>&1; then
    report fail board "gh is not installed"
else
    # The five option names the board code uses, honouring board.statuses renames (scripts/board.sh).
    want=()
    for pair in backlog:Backlog ready:Ready inProgress:"In progress" inReview:"In review" done:Done; do
        name=$(cfg ".board.statuses.${pair%%:*} // empty")
        want+=("${name:-${pair#*:}}")
    done
    bad=() lacking=() nostatus=() unreadfields=() notes=()
    while IFS= read -r p; do
        [[ -n "$p" ]] || continue
        fetch_get "view-$p"
        if [[ $fetch_rc -ne 0 ]]; then
            bad+=("$p"); continue
        fi
        fetch_get "fields-$p"
        fields=$fetch_out
        if [[ $fetch_rc -ne 0 ]] || ! jq -e . >/dev/null 2>&1 <<<"$fields"; then
            unreadfields+=("$p"); continue
        fi
        if [[ $(jq -r '[.fields[]? | select(.name == "Status" and .options != null)] | length' <<<"$fields") -eq 0 ]]; then
            if [[ -n "$gate" && "$p" != "$gate" ]]; then
                notes+=("project $p has no Status field: board.sh set skips it")
            else
                nostatus+=("$p")
            fi
            continue
        fi
        have=$(jq -r '.fields[] | select(.name == "Status") | .options[]?.name' <<<"$fields")
        missing=()
        for w in "${want[@]}"; do
            grep -Fxq -- "$w" <<<"$have" || missing+=("$w")
        done
        if [[ ${#missing[@]} -gt 0 ]]; then
            joined=$(printf '%s, ' "${missing[@]}")
            if [[ -n "$gate" && "$p" != "$gate" ]]; then
                for w in "${missing[@]}"; do notes+=("project $p has no Status option $w: board.sh set skips it"); done
            else
                lacking+=("project $p: Status lacks: ${joined%, }")
            fi
        fi
    done <<<"$projects"
    problems=()
    [[ ${#bad[@]} -eq 0 ]] || problems+=("not readable: ${bad[*]}")
    [[ ${#unreadfields[@]} -eq 0 ]] || problems+=("cannot read the fields of project ${unreadfields[*]}")
    [[ ${#nostatus[@]} -eq 0 ]] || problems+=("no Status field on project ${nostatus[*]}")
    [[ ${#lacking[@]} -eq 0 ]] || problems+=("${lacking[@]}")
    if [[ ${#problems[@]} -eq 0 ]]; then
        joined=$(printf '%s, ' "${want[@]}")
        msg="every configured project is readable and its Status field has ${joined%, }"
        if [[ ${#notes[@]} -gt 0 ]]; then
            joined=$(printf '%s; ' "${notes[@]}")
            msg="$msg (${joined%; })"
        fi
        report ok board "$msg"
    else
        joined=$(printf '%s; ' "${problems[@]}")
        report fail board "${joined%; }"
    fi
fi

# priority-labels: only when issue.priority is exactly true (a bool); any other value, or an unusable
# config, prints nothing. Reads the repository's labels with plain `gh api`.
if [[ $config_ok -eq 1 && $(cfg '.issue.priority == true') == true ]]; then
    priority_labels=("priority: blocker" "priority: high" "priority: medium" "priority: low")
    if [[ $fetch_gh -eq 0 ]] || { fetch_get labels; labels=$fetch_out; [[ $fetch_rc -ne 0 ]]; }; then
        report fail priority-labels "cannot read the repository's labels"
    else
        missing=()
        for l in "${priority_labels[@]}"; do
            grep -Fxq -- "$l" <<<"$labels" || missing+=("$l")
        done
        if [[ ${#missing[@]} -eq 0 ]]; then
            report ok priority-labels "all four exist"
        else
            joined=$(printf '%s, ' "${missing[@]}")
            cmds=""; for l in "${missing[@]}"; do cmds+="bash \"$CODEO_PLUGIN_ROOT/scripts/github.sh\" label create '$l'; "; done
            report fail priority-labels "missing: ${joined%, }; create each with: ${cmds%; }"
        fi
    fi
fi

# The ruleset rows share one read of the effective rules (and, for bypass and branches, one read of each
# ruleset). A row that cannot read what it needs fails; nothing here passes on an unreadable answer.
actions_app_id=15368
ruleset_rows=(ruleset-base ruleset-review ruleset-bypass ruleset-branches ruleset-tags ruleset-claims)
# Release tags are judged only where plugin.repo names this repository (owner/name, compared without case), the
# project that publishes the plugin's v* tags. tags_unjudged $repo prints why the row is not judged, and fails when
# it is. It comes before any read of the rulesets, so an unreadable answer cannot fail a row that is not judged.
tags_pin=""
tags_unjudged() {
    tags_pin=$(cfg '.plugin.repo // empty | select(type == "string")')
    if [[ -z $tags_pin ]]; then
        echo "not checked, no plugin.repo is set"
    elif [[ ${tags_pin,,} != "${1,,}" ]]; then
        echo "not checked, plugin.repo $tags_pin is another repository"
    else
        return 1
    fi
}
ruleset_skip() { # reason [repo]: every ruleset row fails with it, keeping one line per check
    local r note
    for r in "${ruleset_rows[@]}"; do
        if [[ $r == ruleset-tags && -n ${2:-} ]] && note=$(tags_unjudged "$2"); then report ok "$r" "$note"
        else report fail "$r" "$1"; fi
    done
}
read_rulesets() { # sets rs_err, rs_all and rs_unavail from the rulesets list and each ruleset
    rs_unavail=""
    rs_err=""
    rs_all='[]'
    fetch_get rulesets
    rs_list=$fetch_out
    if [[ $fetch_rc -eq 0 ]] && ids=$(jq -r '.[].id' <<<"$rs_list" 2>/dev/null); then
        # Wave 2: read each ruleset in bounded batches of 8 so repositories with many rulesets stay under secondary rate limits.
        local -a rs_ids=()
        local rs_i rs_end rs_j
        while IFS= read -r id; do
            [[ -n "$id" ]] || continue
            rs_ids+=("$id")
        done <<<"$ids"
        for ((rs_i = 0; rs_i < ${#rs_ids[@]}; rs_i += 8)); do
            rs_end=$((rs_i + 8))
            ((rs_end <= ${#rs_ids[@]})) || rs_end=${#rs_ids[@]}
            for ((rs_j = rs_i; rs_j < rs_end; rs_j++)); do
                fetch_start "ruleset-${rs_ids[rs_j]}" gh api "repos/$repo/rulesets/${rs_ids[rs_j]}"
            done
            for ((rs_j = rs_i; rs_j < rs_end; rs_j++)); do
                id=${rs_ids[rs_j]}
                fetch_get "ruleset-$id"
                one=$fetch_out
                if [[ $fetch_rc -eq 0 ]] && jq -e 'type == "object"' >/dev/null 2>&1 <<<"$one"; then
                    rs_all=$(jq --argjson o "$one" '. + [$o]' <<<"$rs_all")
                else
                    rs_err="could not read ruleset $id of $repo: $(printf '%s' "$one" | head -n 1)"
                    break 2
                fi
            done
        done
    else
        rs_err="could not read rulesets of $repo: $(printf '%s' "$rs_list" | head -n 1)"
        # GitHub's answer for a repository whose plan has no rulesets; only the local branch treats it as ok.
        if [[ $fetch_rc -ne 0 && $rs_list == *"HTTP 403"* && $rs_list == *"Upgrade to GitHub Pro or make this repository public to enable this feature"* ]]; then
            rs_unavail=1
        fi
    fi
}
judge_claims() { # judges rs_all against base: one ruleset-claims row
    local rl="$CODEO_PLUGIN_ROOT/lib"
    # codeo creates codeo-claim/<N> (a create-only push) and force-pushes and deletes codeo-live/* itself. An active
    # branch ruleset that covers them and restricts creation, update, deletion, force-push or requires signatures (codeo's claim push is an unsigned API commit) stops it; bypass is not
    # judged (the caller cannot be determined), so a match fails.
    if ! blocked=$(jq -r -L "$rl" --arg base "$base" 'include "refmatch"; [.[] | select(.target == "branch" and .enforcement == "active"
        and ([.rules[]?.type] | any(. == "creation" or . == "update" or . == "deletion" or . == "non_fast_forward" or . == "required_signatures")))
        | . as $rs | .name as $n
        | [(if rs_applies($rs; "refs/heads/codeo-claim/1"; $base) then "codeo-claim/**" else empty end),
           (if rs_applies($rs; "refs/heads/codeo-live/1/a/b"; $base) then "codeo-live/**" else empty end)]
        | select(length > 0) | "\($n) blocks \(join(" and ")): it covers them with creation, update, deletion, non_fast_forward or required_signatures"]
        | join("; ")' <<<"$rs_all" 2>/dev/null); then
        report fail ruleset-claims "could not evaluate the rulesets"
    elif [[ -z "$blocked" ]]; then
        report ok ruleset-claims "no active branch ruleset blocks codeo-claim/** or codeo-live/**"
    else
        report fail ruleset-claims "$blocked"
    fi
}

# label_types_invalid: prints an error and returns 0 when .labelTypes is present and malformed or
# has a value outside ^[a-z][a-z0-9-]*$; returns 1 when absent, null or valid.
label_types_invalid() {
    local lt_type bad=() k v
    lt_type=$(cfg 'if has("labelTypes") and .labelTypes != null then (.labelTypes | type) else empty end')
    [[ -n $lt_type ]] || return 1
    if [[ $lt_type != object ]]; then
        printf 'labelTypes must be an object, found %s\n' "$lt_type"
        return 0
    fi
    while IFS=$'\t' read -r k v; do
        [[ -n $k || -n $v ]] || continue
        if ! codeo_valid_label_type "$v"; then
            bad+=("$k=$v")
        fi
    done < <(cfg '.labelTypes | to_entries[] | "\(.key)\t\(.value | if type == "string" then . else tojson end)"')
    if [[ ${#bad[@]} -gt 0 ]]; then
        printf 'invalid labelTypes value(s) (must match ^[a-z][a-z0-9-]*$): %s\n' "${bad[*]}"
        return 0
    fi
    return 1
}

rules="" rules_read_ok=0 rs_err="" rs_all='[]'
if [[ $config_ok -eq 0 && "$(cfg .baseBranch)" == TODO-set-me ]]; then
    report fail ruleset "skipped: baseBranch is not set"
    ruleset_skip "skipped: baseBranch is not set"
elif [[ $config_ok -eq 0 ]]; then
    report fail ruleset "skipped: config is unusable"
    ruleset_skip "skipped: config is unusable"
elif ! command -v gh >/dev/null 2>&1; then
    report fail ruleset "gh is not installed"
    ruleset_skip "gh is not installed" "$(cfg .repo.owner)/$(cfg .repo.name)"
else
    required=$(cfg '.ci.requiredChecks[]?')
    [[ -n "$required" ]] || required=$'tests\nqc-verdict'
    # repo, base and base_enc (the base branch percent-encoded for the URL path) come from the fetch phase above.
    fetch_get rules
    rules=$fetch_out
    if [[ $fetch_rc -eq 0 ]] && jq -e 'type == "array"' >/dev/null 2>&1 <<<"$rules"; then
        rules_read_ok=1
        have=$(jq -r '.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[].context' <<<"$rules")
        if [[ $gate_repo_mode == local ]]; then
            gate_app_id=""
            gate_app_id_bad=0
            if [[ $(jq -r 'if (.gate | type) == "object" and (.gate | has("appId")) and .gate.appId != null then "set" else "unset" end' "$CODEO_STATE_DIR/config.json" 2>/dev/null) == set ]]; then
                gate_app_id=$(jq -r 'if (.gate.appId | type) == "number" and (.gate.appId | floor) == .gate.appId and .gate.appId >= 1 then (.gate.appId | tostring) else "BAD" end' "$CODEO_STATE_DIR/config.json" 2>/dev/null)
                [[ $gate_app_id != BAD ]] || gate_app_id_bad=1
            fi
            if [[ $gate_app_id_bad -eq 1 ]]; then
                report fail ruleset "gate.appId must be a positive integer"
            elif ! grep -Fxq -- "codeo/gate" <<<"$have"; then
                report fail ruleset "$base does not require: codeo/gate"
            elif [[ -n $gate_app_id ]]; then
                if [[ $(jq -r --argjson want "$gate_app_id" '[.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[] | select(.context == "codeo/gate" and (.integration_id // null) == $want)] | length' <<<"$rules") -gt 0 ]]; then
                    report ok ruleset "$base requires: codeo/gate from integration id $gate_app_id"
                else
                    got_id=$(jq -r '[.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[] | select(.context == "codeo/gate") | (.integration_id // "none" | tostring)] | first // "none"' <<<"$rules")
                    report fail ruleset "codeo/gate has integration id $got_id, not $gate_app_id (gate.appId)"
                fi
            else
                got_id=$(jq -r '[.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[] | select(.context == "codeo/gate") | .integration_id | select(. != null) | tostring] | first // empty' <<<"$rules")
                if [[ -n $got_id ]]; then
                    report ok ruleset "$base requires: codeo/gate from integration id $got_id"
                else
                    report unverified ruleset "$base requires: codeo/gate; warning: no integration_id pinned (set gate.appId to pin a GitHub App)"
                fi
            fi
        else
            missing=() wrongid=()
            while IFS= read -r c; do
                grep -Fxq -- "$c" <<<"$have" || missing+=("$c")
            done <<<"$required"
            # qc-verdict is reported by this plugin's workflow, so it must come from GitHub Actions; any other
            # required check must name an integration, since a check with none can be satisfied by any status.
            while IFS= read -r c; do
                [[ -n "$c" ]] || continue
                if [[ "${c%%$'\t'*}" == qc-verdict ]]; then
                    wrongid+=("qc-verdict has integration id ${c#*$'\t'}, not $actions_app_id (GitHub Actions)")
                else
                    wrongid+=("${c%%$'\t'*} has no integration id: pin it to the app that reports it")
                fi
            done < <(jq -r --argjson want "$actions_app_id" --arg req "$required" '
                [.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[]]
                | map(select(.context as $c | ($req | split("\n") | index($c)) != null
                    and (if .context == "qc-verdict" then (.integration_id // null) != $want else (.integration_id // null) == null end)))
                | .[] | [.context, (.integration_id // "none" | tostring)] | join("\t")' <<<"$rules")
            detail=""
            [[ ${#missing[@]} -eq 0 ]] || detail="$base does not require: ${missing[*]}"
            if [[ ${#wrongid[@]} -gt 0 ]]; then
                detail+="${detail:+; }$(printf '%s; ' "${wrongid[@]}" | sed 's/; $//')"
            fi
            if [[ -z "$detail" ]]; then
                list=$(tr '\n' ' ' <<<"$required" | sed 's/ $//')
                if [[ "$(jq -r --argjson want "$actions_app_id" '[.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[] | select(.integration_id != $want)] | length' <<<"$rules")" -eq 0 ]]; then
                    rs_ok_msg="$base requires: $list from GitHub Actions"
                else
                    rs_ok_msg="$base requires: $list; qc-verdict from GitHub Actions, every other check pinned to an integration id"
                fi
                if [[ $(jq '[.[] | select(.type == "required_status_checks" and .parameters.strict_required_status_checks_policy == true)] | length' <<<"$rules") -gt 0 ]]; then
                    report ok ruleset "$rs_ok_msg"
                else
                    report unverified ruleset "$rs_ok_msg; warning: strict_required_status_checks_policy is disabled"
                fi
            else
                report fail ruleset "$detail"
            fi
        fi

        lacks=()
        for t in pull_request non_fast_forward deletion; do
            [[ $(jq --arg t "$t" '[.[] | select(.type == $t)] | length' <<<"$rules") -gt 0 ]] || lacks+=("$t")
        done
        if [[ ${#lacks[@]} -eq 0 ]]; then
            report ok ruleset-base "$base has pull_request, non_fast_forward and deletion"
        else
            report fail ruleset-base "$base lacks: $(printf '%s, ' "${lacks[@]}" | sed 's/, $//')"
        fi

        approvals=$(jq '[.[] | select(.type == "pull_request") | .parameters.required_approving_review_count // 0] | max // 0' <<<"$rules")
        if [[ $(jq '[.[] | select(.type == "pull_request" and .parameters.require_code_owner_review == true)] | length' <<<"$rules") -gt 0 ]]; then
            owner=on
        else
            owner=off
        fi
        if [[ $approvals -ge 1 && $owner == on ]]; then
            # Code-owner review needs a CODEOWNERS file on the base branch; GitHub reads the first of these.
            codeowners=none cerr="" cbody=""
            # Wave 2: the three paths are read together, then judged in this order.
            for cpath in .github/CODEOWNERS CODEOWNERS docs/CODEOWNERS; do
                fetch_start "contents-$cpath" gh api "repos/$repo/contents/$cpath?ref=$base_enc"
            done
            for cpath in .github/CODEOWNERS CODEOWNERS docs/CODEOWNERS; do
                fetch_get "contents-$cpath"
                cout=$fetch_out
                if [[ $fetch_rc -eq 0 ]]; then
                    codeowners=$cpath; cbody=$cout; break
                elif ! grep -Eqi '404|not found' <<<"$cout"; then
                    cerr="could not read $cpath of $repo@$base: $(printf '%s' "$cout" | head -n 1)"; break
                fi
            done
            if [[ -n $cerr ]]; then
                report fail ruleset-review "$cerr"
            elif [[ $codeowners == none ]]; then
                report fail ruleset-review "$base requires code-owner review but has no CODEOWNERS file"
            elif ! text=$(jq -er 'select(.encoding == "base64") | .content | gsub("\\n"; "") | @base64d' <<<"$cbody" 2>/dev/null); then
                report fail ruleset-review "cannot read the content of $codeowners of $repo@$base"
            else
                # Every project must own /.github/ and /.codeo/config.json, plus overlays, devcontainer, and
                # Claude settings when those paths exist in the repository; tools/rulesets.sh keeps codeo-home's longer list.
                co_req=(/.github/ /.codeo/config.json)
                [[ ! -d "$CODEO_PROJECT_ROOT/.codeo/overlays" ]] || co_req+=(/.codeo/overlays/)
                [[ ! -d "$CODEO_PROJECT_ROOT/.devcontainer" ]] || co_req+=(/.devcontainer/)
                [[ ! -f "$CODEO_PROJECT_ROOT/.claude/settings.json" ]] || co_req+=(/.claude/settings.json)
                lackp=()
                for cp in "${co_req[@]}"; do
                    codeowners_covers "$cp" "$text" || lackp+=("$cp")
                done
                if [[ ${#lackp[@]} -gt 0 ]]; then
                    report fail ruleset-review "CODEOWNERS lacks an entry for $(printf '%s, ' "${lackp[@]}" | sed 's/, $//')"
                else
                    pr_warn=()
                    for pflag in dismiss_stale_reviews_on_push require_last_push_approval required_review_thread_resolution; do
                        if [[ $(jq --arg f "$pflag" '[.[] | select(.type == "pull_request" and .parameters[$f] == true)] | length' <<<"$rules") -eq 0 ]]; then
                            pr_warn+=("$pflag")
                        fi
                    done
                    if [[ ${#pr_warn[@]} -eq 0 ]]; then
                        report ok ruleset-review "$base requires $approvals approving review(s), code-owner review on"
                    else
                        report unverified ruleset-review "$base requires $approvals approving review(s), code-owner review on; warning: disabled: $(printf '%s, ' "${pr_warn[@]}" | sed 's/, $//')"
                    fi
                fi
            fi
        else
            review_msg="$base requires $approvals approving review(s), code-owner review $owner"
            # A repository with one writer has nobody to give an approval, so under the local gate 0 is right there.
            # Collaborators are counted only when the row would otherwise fail; any doubt keeps the failure.
            # Where codeo gate would itself require an approval, 0 on GitHub is not right either.
            writers="" writers_err="" approval=""
            [[ $gate_repo_mode != local || $approvals -ne 0 ]] || approval=$(gate_require_approval)
            if [[ $approval == false ]]; then
                fetch_start collaborators gh api --paginate "repos/$repo/collaborators?affiliation=all"
                fetch_get collaborators
                if [[ $fetch_rc -ne 0 ]] || ! writers=$(jq -se 'if length > 0 and all(type == "array") then add | [.[] | select(.permissions.push == true)] | length else error("not a list") end' <<<"$fetch_out" 2>/dev/null); then
                    writers="" writers_err=$(printf '%s' "$fetch_out" | head -n 1)
                    [[ -n $writers_err ]] || writers_err="empty answer"
                fi
            fi
            if [[ -n $writers_err ]]; then
                report fail ruleset-review "$review_msg; could not count collaborators: $writers_err"
            elif [[ $writers == 1 ]]; then
                solo_msg="$base requires 0 approving review(s); none needed: one collaborator has push access (gate.mode local)"
                if [[ $owner == on ]]; then
                    report unverified ruleset-review "$solo_msg; warning: code-owner review is on and still blocks a merge of owned files"
                else
                    report ok ruleset-review "$solo_msg"
                fi
            else
                [[ $approval != true ]] || review_msg+="; the gate requires an approval (gate.requireApproval)"
                report fail ruleset-review "$review_msg"
            fi
        fi
    else
        if [[ $gate_repo_mode == local && $rules == *"HTTP 403"* && $rules == *"Upgrade to GitHub Pro or make this repository public to enable this feature"* ]]; then
            plan_msg="rulesets are not available on this repository's GitHub plan (HTTP 403)"
            report unverified ruleset "$plan_msg"
            report unverified ruleset-base "$plan_msg"
            report unverified ruleset-review "$plan_msg"
        else
            msg="could not read rules for $repo@$base: $(printf '%s' "$rules" | head -n 1)"
            report fail ruleset "$msg"
            report fail ruleset-base "$msg"
            report fail ruleset-review "$msg"
        fi
    fi

    # The rulesets themselves: the list (every page of it) carries no conditions or bypass actors, so each one is
    # read by id. Which refs a ruleset applies to is decided by lib/refmatch.jq (include minus exclude, with the
    # ~ALL, ~DEFAULT_BRANCH, *, ** and ? patterns), the same matcher tools/rulesets.sh uses. Bypass actors are
    # visible to repository admins only; a ruleset without the key was read by a non-admin.
    read_rulesets
    if [[ -n "$rs_err" ]]; then
        if [[ $gate_repo_mode == local && -n $rs_unavail ]]; then
            plan_msg="rulesets are not available on this repository's GitHub plan (HTTP 403)"
            report unverified ruleset-bypass "$plan_msg"
            if lt_err=$(label_types_invalid); then
                report fail ruleset-branches "$lt_err"
            else
                report unverified ruleset-branches "$plan_msg"
            fi
            if note=$(tags_unjudged "$repo"); then report ok ruleset-tags "$note"; else report unverified ruleset-tags "$plan_msg"; fi
            report ok ruleset-claims "rulesets are not available for $repo, so none blocks codeo-claim/** or codeo-live/**"
        else
            report fail ruleset-bypass "$rs_err"
            report fail ruleset-branches "$rs_err"
            if note=$(tags_unjudged "$repo"); then report ok ruleset-tags "$note"; else report fail ruleset-tags "$rs_err"; fi
            report fail ruleset-claims "$rs_err"
        fi
    else
        rl="$CODEO_PLUGIN_ROOT/lib"
        # Rulesets that are active branch rulesets applying to the base branch.
        on_base=$(jq -c -L "$rl" --arg base "$base" 'include "refmatch"; [.[] | select(.target == "branch" and .enforcement == "active"
            and rs_applies(.; "refs/heads/" + $base; $base))]' <<<"$rs_all")
        bypass_bad=$(jq -r '.[] | .name as $n | (.bypass_actors // [])[] | select(.bypass_mode == "always" or .bypass_mode == "exempt")
            | "\($n) lets \(.actor_type) \(.actor_id) bypass \(.bypass_mode): set bypass_mode to pull_request"' <<<"$on_base")
        if [[ -n "$bypass_bad" ]]; then
            report fail ruleset-bypass "$(tr '\n' ';' <<<"$bypass_bad" | sed 's/;$//; s/;/; /g')"
        elif [[ $(jq length <<<"$on_base") -eq 0 ]]; then
            report fail ruleset-bypass "no active ruleset targets $base"
        elif [[ $(jq '[.[] | select(has("bypass_actors") | not)] | length' <<<"$on_base") -gt 0 ]]; then
            report unverified ruleset-bypass "cannot verify, bypass actors are visible to repository admins only"
        else
            report ok ruleset-bypass "no actor bypasses $base always or exempt"
        fi

        # Each prefix codeo cuts must be covered by an active ruleset that blocks both deletion and
        # force-push: chore (an issue with no mapped label) plus each distinct labelTypes value (feat, fix
        # and docs when the key is absent). Every configured labelTypes value must match ^[a-z][a-z0-9-]*$.
        if lt_err=$(label_types_invalid); then
            report fail ruleset-branches "$lt_err"
        else
            mapfile -t want_types < <(cfg '((if (.labelTypes | type) == "object" then [.labelTypes[] | select(type == "string")] else [] end
                | if length > 0 then . else ["feat","fix","docs"] end) + ["chore"]) | unique | .[]' | LC_ALL=C sort -u)
            want=()
            uncovered=()
            for t in "${want_types[@]}"; do
                [[ -n $t ]] || continue
                p="$t/**"
                want+=("$p")
                if [[ $(jq -L "$rl" --arg t "$t" --arg base "$base" 'include "refmatch"; [.[] | select(.target == "branch" and .enforcement == "active"
                    and rs_applies(.; "refs/heads/" + $t + "/probe"; $base)
                    and ([.rules[]?.type] | (index("deletion") != null and index("non_fast_forward") != null)))] | length' <<<"$rs_all") -eq 0 ]]; then
                    uncovered+=("$p")
                fi
            done
            if [[ ${#uncovered[@]} -eq 0 ]]; then
                if [[ ${#want[@]} -eq 1 ]]; then list="${want[0]} blocks"
                else list=$(printf '%s, ' "${want[@]:0:${#want[@]}-1}"); list="${list%, } and ${want[-1]} block"; fi
                report ok ruleset-branches "$list deletion and force-push"
            else
                report fail ruleset-branches "no active ruleset blocks deletion and force-push on: ${uncovered[*]}"
            fi
        fi

        # Release tags (see tags_unjudged): where judged, an active tag ruleset must apply to v* tags (probe
        # refs/tags/v0.0.0) and restrict creation, update and deletion.
        if note=$(tags_unjudged "$repo"); then
            report ok ruleset-tags "$note"
        elif [[ $(jq -L "$rl" --arg base "$base" 'include "refmatch"; [.[] | select(.target == "tag" and .enforcement == "active"
            and rs_applies(.; "refs/tags/v0.0.0"; $base)
            and ([.rules[]?.type] | (index("creation") != null and index("update") != null and index("deletion") != null)))] | length' <<<"$rs_all") -gt 0 ]]; then
            report ok ruleset-tags "v* tags restrict creation, update and deletion"
        else
            report fail ruleset-tags "no active tag ruleset restricts creation, update and deletion of v* tags"
        fi

        judge_claims
    fi
fi

# commit-signing: advisory check for required_signatures on baseBranch (and codeo-claim/**, codeo-live/** exclusions).
# Always unverified (never fail) when disabled or unavailable on GitHub Free plans.
if [[ $config_ok -eq 1 ]]; then
    if ! command -v gh >/dev/null 2>&1; then
        report unverified commit-signing "cannot verify, gh is not installed"
    elif [[ $rules_read_ok -eq 0 ]]; then
        if [[ $rules == *"HTTP 403"* && $rules == *"Upgrade to GitHub Pro or make this repository public"* ]]; then
            report unverified commit-signing "not available on this repository's GitHub plan (HTTP 403); upgrade plan or make public to verify required_signatures"
        else
            report unverified commit-signing "cannot verify commit signing on $repo@$base"
        fi
    elif [[ $(jq '[.[] | select(.type == "required_signatures")] | length' <<<"$rules") -gt 0 ]]; then
        sig_claim_conflict=""
        if [[ -z $rs_err ]]; then
            sig_claim_conflict=$(jq -r -L "$CODEO_PLUGIN_ROOT/lib" --arg base "$base" 'include "refmatch"; [.[] | select(.target == "branch" and .enforcement == "active"
                and ([.rules[]?.type] | index("required_signatures") != null))
                | select(rs_applies(.; "refs/heads/codeo-claim/1"; $base) or rs_applies(.; "refs/heads/codeo-live/1/a/b"; $base))
                | .name] | join(", ")' <<<"$rs_all" 2>/dev/null || true)
        fi
        if [[ -n $sig_claim_conflict ]]; then
            report unverified commit-signing "$base requires signed commits, but signing ruleset ($sig_claim_conflict) also covers codeo-claim/** or codeo-live/** (exclude both refs)"
        else
            cs_git=(git)
            [[ -z ${CODEO_PROJECT_ROOT:-} ]] || cs_git=(git -C "$CODEO_PROJECT_ROOT")
            cs_gpgsign=""
            cs_signingkey=""
            if command -v git >/dev/null 2>&1; then
                cs_gpgsign=$("${cs_git[@]}" config --bool commit.gpgsign 2>/dev/null || true)
                cs_signingkey=$("${cs_git[@]}" config user.signingkey 2>/dev/null || true)
            fi
            if [[ $cs_gpgsign == true && -n $cs_signingkey ]]; then
                report ok commit-signing "$base requires signed commits (codeo-claim/** and codeo-live/** excluded); local git signing configured"
            else
                cs_missing=()
                [[ $cs_gpgsign == true ]] || cs_missing+=("commit.gpgsign is not enabled")
                [[ -n $cs_signingkey ]] || cs_missing+=("user.signingkey is unset")
                cs_detail=$(printf '%s and ' "${cs_missing[@]}")
                report unverified commit-signing "$base requires signed commits (codeo-claim/** and codeo-live/** excluded), but local git signing is not configured (${cs_detail% and }); set git config commit.gpgsign true and user.signingkey"
            fi
        fi
    else
        report unverified commit-signing "$base does not require signed commits (advisory; if enabling required_signatures, exclude refs/heads/codeo-claim/** and refs/heads/codeo-live/**)"
    fi
fi

# secret-scanning: advisory check inspecting repos/<repo> security_and_analysis for secret scanning and push protection.
# Clearly distinguishes GitHub Free 403 / absent security_and_analysis (unverified) from enabled/disabled status.
if [[ $config_ok -eq 1 ]]; then
    if ! command -v gh >/dev/null 2>&1; then
        report unverified secret-scanning "cannot verify, gh is not installed"
    else
        fetch_get repo-meta
        rm_out=$fetch_out
        if [[ $fetch_rc -ne 0 ]]; then
            if [[ $rm_out == *"HTTP 403"* && ( $rm_out == *"Upgrade to GitHub Pro"* || $rm_out == *"make this repository public"* || $rm_out == *"Resource not accessible"* ) ]]; then
                report unverified secret-scanning "unavailable on this repository's GitHub plan or token lacks permission (HTTP 403)"
            else
                report unverified secret-scanning "cannot verify secret scanning for $repo: $(printf '%s' "$rm_out" | head -n 1)"
            fi
        elif ! jq -e 'type == "object"' >/dev/null 2>&1 <<<"$rm_out"; then
            report unverified secret-scanning "cannot verify secret scanning for $repo (unreadable repository metadata)"
        else
            ss_scan=$(jq -r '.security_and_analysis.secret_scanning.status // empty' <<<"$rm_out" 2>/dev/null || true)
            ss_push=$(jq -r '.security_and_analysis.secret_scanning_push_protection.status // empty' <<<"$rm_out" 2>/dev/null || true)
            if [[ -z $ss_scan && -z $ss_push ]]; then
                report unverified secret-scanning "not reported by GitHub API (unavailable on this plan or token lacks security read access)"
            elif [[ $ss_scan == enabled && $ss_push == enabled ]]; then
                report ok secret-scanning "secret_scanning enabled, push_protection enabled"
            else
                report unverified secret-scanning "secret_scanning ${ss_scan:-unknown}, push_protection ${ss_push:-unknown} (advisory: enable both in repository Settings -> Code security)"
            fi
        fi
    fi
fi

# actions-policy: only when .github/workflows/qc-verdict.yml triggers on pull_request_target.
if [[ $config_ok -eq 1 && ${ap_check:-0} -eq 1 ]]; then
    if ! command -v gh >/dev/null 2>&1; then
        report fail actions-policy "gh is not installed"
    else
        fetch_get actions-policies
        ap_list=$fetch_out
        if [[ $fetch_rc -ne 0 ]] || ! ap_ids=$(jq -r '(if type == "array" then . else (.policies // []) end)[] | select(.enforcement == "active") | .id // empty' <<<"$ap_list" 2>/dev/null); then
            report unverified actions-policy "cannot verify Actions policies for $repo: $(printf '%s' "$ap_list" | head -n 1)"
        else
            ap_id_arr=() ap_match="" ap_err=""
            while IFS= read -r ap_id; do
                [[ -n $ap_id ]] || continue
                ap_id_arr+=("$ap_id")
            done <<<"$ap_ids"
            for ((ap_i = 0; ap_i < ${#ap_id_arr[@]}; ap_i += 8)); do
                ap_end=$((ap_i + 8))
                ((ap_end <= ${#ap_id_arr[@]})) || ap_end=${#ap_id_arr[@]}
                for ((ap_j = ap_i; ap_j < ap_end; ap_j++)); do
                    fetch_start "actions-policy-${ap_id_arr[ap_j]}" gh api "repos/$repo/actions/policies/${ap_id_arr[ap_j]}"
                done
                for ((ap_j = ap_i; ap_j < ap_end; ap_j++)); do
                    ap_id=${ap_id_arr[ap_j]}
                    fetch_get "actions-policy-$ap_id"
                    ap_one=$fetch_out
                    if [[ $fetch_rc -ne 0 ]] || ! jq -e 'type == "object"' >/dev/null 2>&1 <<<"$ap_one"; then
                        ap_err="cannot verify Actions policy $ap_id for $repo: $(printf '%s' "$ap_one" | head -n 1)"
                        break 2
                    fi
                    if ap_name=$(jq -r 'select(.enforcement == "active"
                        and ((.conditions.workflow_path.include // []) | any(. == ".github/workflows/qc-verdict.yml" or . == "~ALL"))
                        and ((.conditions.workflow_path.exclude // []) | all(. != ".github/workflows/qc-verdict.yml"))
                        and ((.rules // []) | any(.type == "restrict_action_events" and ((.parameters.allowed_events // []) | any(. == "pull_request_target")))))
                        | .name // "unnamed"' <<<"$ap_one" 2>/dev/null) && [[ -n $ap_name ]]; then
                        ap_match=$ap_name
                        break 2
                    fi
                done
            done
            if [[ -n $ap_match ]]; then
                report ok actions-policy "active policy \"$ap_match\" allows pull_request_target for .github/workflows/qc-verdict.yml"
            elif [[ -n $ap_err ]]; then
                report unverified actions-policy "$ap_err"
            else
                report fail actions-policy "no active Actions policy allows pull_request_target for .github/workflows/qc-verdict.yml; create it from .github/actions-policies/qc-verdict.json with: gh api --method POST repos/$repo/actions/policies --input .github/actions-policies/qc-verdict.json"
            fi
        fi
    fi
fi

# gate_host_preflight_check: run each host suite's declared preflight command (if any) in CODEO_PROJECT_ROOT
# under a timeout. Prints "<first error line>" and returns 1 on the first failing preflight; returns 0 when all pass.
gate_host_preflight_check() {
    local tmo pre out rc
    tmo=$(codeo_timeout_bin)
    while IFS= read -r pre; do
        [[ -n $pre ]] || continue
        rc=0
        out=$(cd "$CODEO_PROJECT_ROOT" && ${tmo:+"$tmo" 15} bash -c "$pre" 2>&1 9>&- </dev/null) || rc=$?
        if [[ $rc -ne 0 ]]; then
            out=$(printf '%s\n' "$out" | tr -d '\r' | awk 'NF { print; exit }')
            printf '%s\n' "${out:-suite preflight exited $rc ($pre)}"
            return 1
        fi
    done < <(jq -r '.suites[]? | select((.runner // "host") == "host" and (.preflight // "") != "") | .preflight' "$CODEO_STATE_DIR/config.json" 2>/dev/null)
    return 0
}

# gate: only when the effective mode is not github: the person's own mode (gate.sh config get mode), else the
# committed gate.mode (local: the gatekeeper runs on this machine). It is also a fail row for a mode that is neither
# github nor local, and for an unusable user settings file. The settings are read by gate.sh itself, so doctor and
# the gatekeeper agree on them.
# Prerequisite probes match only what the project's configured runners/suites require.
# Inside a container or sandbox the row skips every host probe (tools, setsid, preflights, ssh) and is unverified.
if [[ $config_ok -eq 1 && ( -n $gate_user_err || ( -n $gate_mode && $gate_mode != github ) || ( ${gate_mode_set:-0} == 1 && -z $gate_mode ) ) ]]; then
    gate_miss=() gate_found=(flock setsid git gh jq) gate_msg="" gate_mac_state=ok
    if [[ -n $gate_user_err ]]; then
        report fail gate "$gate_user_err"
    elif [[ $gate_mode != local ]]; then
        report fail gate "gate.mode must be \"github\" or \"local\", not \"$gate_mode\""
    elif ! gate_set=$(bash "$CODEO_PLUGIN_ROOT/scripts/gate.sh" settings 2>&1 </dev/null); then
        report fail gate "$(head -n 1 <<<"${gate_set#codeo gate: }")"
    elif [[ $(gate_require_approval) == true ]] \
        && jq -e '[.suites[]? | select((.runner // "host") == "host")] | length > 0' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1 \
        && [[ $(jq -r 'if (.gate | type) == "object" and .gate.allowHostRunner == true then "true" else "false" end' "$CODEO_STATE_DIR/config.json" 2>/dev/null) != true ]]; then
        report fail gate 'multi-developer repo (gate.requireApproval active) has runner "host" suite(s); switch to runner "container", gate.mode "github", or set gate.allowHostRunner: true'
    elif [[ -e ${CODEO_DOCKERENV:-/.dockerenv} || -e ${CODEO_CONTAINERENV:-/run/.containerenv} || -e ${CODEO_SANDBOX_MARK:-${HOME:-}/.codeo-sandbox} ]]; then
        # codeo gate runs on the host: its tools and the Mac are not this container's to probe.
        gate_cfg_app_id=$(jq -r 'if (.gate | type) == "object" and (.gate | has("appId")) and .gate.appId != null and (.gate.appId | type) == "number" and (.gate.appId | floor) == .gate.appId and .gate.appId >= 1 then (.gate.appId | tostring) else "" end' "$CODEO_STATE_DIR/config.json" 2>/dev/null || true)
        gate_linuxmode_pre=$(sed -n 's/^linuxMode=//p' <<<"$gate_set")
        gate_app_host_warn=""
        if [[ -n $gate_cfg_app_id && $gate_linuxmode_pre != required ]] \
            && jq -e '[.suites[]? | select((.runner // "host") == "host")] | length > 0' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1; then
            gate_app_host_warn='; warning: gate.appId is combined with local runner "host" suite(s) (same OS user can read the App key; prefer runner "container" or linuxMode "required")'
        fi
        report unverified gate "local; settings valid; host-only checks skipped inside a container (codeo gate runs on the host; run /codeo:doctor there)${gate_app_host_warn}"
    else
        gate_host=$(sed -n 's/^macHost=//p' <<<"$gate_set")
        gate_macmode=$(sed -n 's/^macMode=//p' <<<"$gate_set")
        gate_linuxhost=$(sed -n 's/^linuxHost=//p' <<<"$gate_set")
        gate_linuxmode=$(sed -n 's/^linuxMode=//p' <<<"$gate_set")
        gate_cfg_app_id=$(jq -r 'if (.gate | type) == "object" and (.gate | has("appId")) and .gate.appId != null and (.gate.appId | type) == "number" and (.gate.appId | floor) == .gate.appId and .gate.appId >= 1 then (.gate.appId | tostring) else "" end' "$CODEO_STATE_DIR/config.json" 2>/dev/null || true)
        gate_app_host_warn=""
        if [[ -n $gate_cfg_app_id && $gate_linuxmode != required ]] \
            && jq -e '[.suites[]? | select((.runner // "host") == "host")] | length > 0' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1; then
            gate_app_host_warn='; warning: gate.appId is combined with local runner "host" suite(s) (same OS user can read the App key; prefer runner "container" or linuxMode "required")'
        fi
        gate_has_container=0
        gate_need_mac=0
        gate_need_linux=0
        gate_need_tar=0
        if jq -e '[.suites[]? | select((.runner // "host") == "container")] | length > 0' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1; then
            gate_has_container=1
        fi
        for r in flock setsid git gh jq; do
            command -v "$r" >/dev/null 2>&1 || gate_miss+=("$r")
        done
        if [[ -n $gate_cfg_app_id ]]; then
            gate_found+=(openssl)
            command -v openssl >/dev/null 2>&1 || gate_miss+=(openssl)
        fi
        if [[ $gate_has_container -eq 1 && $gate_linuxmode != required ]]; then
            gate_found+=(docker)
            command -v docker >/dev/null 2>&1 || gate_miss+=(docker)
        fi
        # tar and ssh are needed when gate.macMode is not off AND (a macos suite is configured, or no suites yet).
        if [[ $gate_macmode != off ]]; then
            if jq -e '[.suites[]? | select((.runner // "host") == "macos")] | length > 0' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1 \
                || ! jq -e '(.suites // []) | length > 0' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1; then
                gate_need_mac=1
                gate_need_tar=1
            fi
        fi
        # tar and ssh are also needed when gate.linuxMode is not off AND (a non-macos suite is configured, or no suites yet).
        if [[ $gate_linuxmode != off ]]; then
            if jq -e '[.suites[]? | select((.runner // "host") != "macos")] | length > 0' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1 \
                || ! jq -e '(.suites // []) | length > 0' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1; then
                gate_need_linux=1
                gate_need_tar=1
            fi
        fi
        if [[ $gate_need_tar -eq 1 ]]; then
            gate_found+=(tar)
            command -v tar >/dev/null 2>&1 || gate_miss+=(tar)
        fi
        gate_has_preflight=$(jq -r '[.suites[]? | select((.runner // "host") == "host" and (.preflight // "") != "")] | length' "$CODEO_STATE_DIR/config.json" 2>/dev/null || echo 0)
        gate_preflight_skipped=0
        if [[ ${#gate_miss[@]} -gt 0 ]]; then
            report fail gate "not on PATH: ${gate_miss[*]}"
        elif ! setsid --wait true >/dev/null 2>&1 </dev/null; then
            # --wait (util-linux 2.24 or later), probed as gate.sh does
            report fail gate "setsid --wait is required (util-linux 2.24 or later)"
        elif [[ ${gate_has_preflight:-0} -gt 0 && $run_probes -eq 1 && $gate_linuxmode != required ]] && ! gate_pre_err=$(gate_host_preflight_check); then
            report fail gate "$gate_pre_err"
        else
            gate_tools_str=$(printf '%s, ' "${gate_found[@]}")
            gate_tools_str="${gate_tools_str%, }"
            gate_tail=""
            if [[ ${gate_has_preflight:-0} -gt 0 && $run_probes -eq 0 && $gate_linuxmode != required ]]; then
                gate_preflight_skipped=1
                gate_tail="; suite preflight skipped (read-only; pass --run-probes to run)"
            fi
            [[ -n $(codeo_timeout_bin) ]] || gate_tail="${gate_tail}; warning: no timeout or gtimeout on PATH, a Mac run is not time-limited"
            [[ -z $gate_app_host_warn ]] || gate_tail="${gate_tail}${gate_app_host_warn}"
            gate_linux_tail=""
            gate_linux_state=ok
            gate_linux_msg=""
            if [[ $gate_linuxmode != off && $gate_need_linux -eq 1 ]]; then
                if [[ $gate_linuxhost == pool ]]; then
                    gate_pscript=""
                    for gate_pd in "${CODEO_SERVE_HOME:-}" "${CODEO_HOME:-}" "${HOME:-}/codeo" "${XDG_DATA_HOME:-${HOME:-}/.local/share}/codeo" "$CODEO_PLUGIN_ROOT/.devcontainer"; do
                        [[ -n $gate_pd && -f "$gate_pd/codeo-pool.sh" ]] && { gate_pscript="$gate_pd/codeo-pool.sh"; break; }
                    done
                    if [[ -z $gate_pscript ]]; then
                        gate_linux_state=bad
                        gate_linux_msg="linuxHost is pool but codeo-pool.sh is not installed (linuxMode $gate_linuxmode)"
                    elif gate_lp_out=$(bash "$gate_pscript" pick --linux-worker --format target 2>/dev/null </dev/null) && [[ -n $gate_lp_out ]]; then
                        gate_linux_tail="; linux pool worker ${gate_lp_out%%$'\t'*} ready (linuxMode $gate_linuxmode)"
                    else
                        gate_linux_state=bad
                        gate_linux_msg="no healthy Linux pool worker available (linuxMode $gate_linuxmode)"
                    fi
                elif ! command -v ssh >/dev/null 2>&1; then
                    gate_linux_state=bad
                    gate_linux_msg="ssh is not installed (linuxMode $gate_linuxmode)"
                else
                    gate_lprobe_bin=$(codeo_timeout_bin)
                    gate_ltarget=$gate_linuxhost
                    gate_lport=22
                    if [[ $gate_ltarget == *@*:* ]]; then
                        gate_lrest=${gate_ltarget#*@}
                        if [[ $gate_lrest != *:*:* ]]; then
                            gate_lp=${gate_lrest#*:}
                            if [[ $gate_lp =~ ^[1-9][0-9]{0,4}$ ]] && ((10#$gate_lp <= 65535)); then
                                gate_ltarget="${gate_ltarget%%@*}@${gate_lrest%%:*}"
                                gate_lport=$((10#$gate_lp))
                            fi
                        fi
                    fi
                    gate_lssh_args=(-o BatchMode=yes -o ConnectTimeout=5 -o ForwardAgent=no -o ClearAllForwardings=yes)
                    [[ $gate_lport == 22 ]] || gate_lssh_args+=(-p "$gate_lport")
                    ui_step_start "ssh" "probing $gate_linuxhost..."
                    if ${gate_lprobe_bin:+"$gate_lprobe_bin" 20} ssh "${gate_lssh_args[@]}" -- "$gate_ltarget" true >/dev/null 2>&1 </dev/null; then
                        ui_step_done "ssh" "$gate_linuxhost reachable"
                        gate_linux_tail="; $gate_linuxhost answers ssh (linuxMode $gate_linuxmode)"
                    else
                        ui_step_fail "ssh" "$gate_linuxhost did not answer"
                        gate_linux_state=bad
                        gate_linux_msg="$gate_linuxhost does not answer ssh (linuxMode $gate_linuxmode)"
                    fi
                fi
            fi
            gate_ok_status=ok
            [[ $gate_preflight_skipped -eq 0 && -z $gate_app_host_warn ]] || gate_ok_status=unverified
            if [[ $gate_linux_state == bad && $gate_linuxmode == required ]]; then
                report fail gate "$gate_linux_msg"
            else
                if [[ $gate_linux_state == bad ]]; then
                    gate_ok_status=unverified
                    gate_linux_tail="; $gate_linux_msg (falling back to local)"
                fi
                if [[ $gate_macmode == off ]]; then
                    report "$gate_ok_status" gate "local; $gate_tools_str found; no Mac${gate_linux_tail}${gate_tail}"
                elif [[ $gate_need_mac -eq 0 ]]; then
                    report "$gate_ok_status" gate "local; $gate_tools_str found; no macos suite configured (macHost $gate_host skipped)${gate_linux_tail}${gate_tail}"
                elif ! command -v ssh >/dev/null 2>&1; then
                    gate_msg="ssh is not installed (macMode $gate_macmode)"
                    gate_mac_state=bad
                else
                    gate_probe_bin=$(codeo_timeout_bin)
                    ui_step_start "ssh" "probing $gate_host..."
                    if ${gate_probe_bin:+"$gate_probe_bin" 20} ssh -o BatchMode=yes -o ConnectTimeout=5 -o ForwardAgent=no -o ClearAllForwardings=yes -- "$gate_host" true >/dev/null 2>&1 </dev/null; then
                        ui_step_done "ssh" "$gate_host reachable"
                        report "$gate_ok_status" gate "local; $gate_tools_str found; $gate_host answers ssh (macMode $gate_macmode)${gate_linux_tail}${gate_tail}"
                    else
                        ui_step_fail "ssh" "$gate_host did not answer"
                        gate_msg="$gate_host does not answer ssh (macMode $gate_macmode)"
                        gate_mac_state=bad
                    fi
                fi
                if [[ $gate_mac_state == bad ]]; then
                    if [[ $gate_macmode == required ]]; then report fail gate "$gate_msg"; else report unverified gate "$gate_msg"; fi
                fi
            fi
        fi
    fi
fi

if [[ $config_ok -eq 0 ]]; then
    report fail suites "skipped: config is unusable"
else
    missing=()
    bad_runner=()
    bad_cache=()
    count=0
    suites_err=""
    suites_tsv=""
    if ! suites_tsv=$(jq -r '
        if has("suites") and .suites != null then
            if (.suites | type) != "array" then error(".suites must be an array") else .suites end
        else [] end
        | .[]
        | if type != "object" then error("suite entry must be an object") else . end
        | if (.name | type) != "string" or (.name | length) == 0 then error("suite.name must be a non-empty string") else . end
        | if has("runner") and .runner != null and (.runner | type) != "string" then error("suite.runner must be a string") else . end
        | if has("build") and .build != null and (.build | type) != "string" then error("suite.build must be a string") else . end
        | if has("test") and .test != null and (.test | type) != "string" then error("suite.test must be a string") else . end
        | if has("cacheDirs") and .cacheDirs != null then
            if (.cacheDirs | type) != "array" or ([.cacheDirs[] | type == "string" and length > 0 and (contains(",") | not) and (contains("\n") | not) and (contains("\u001f") | not)] | all | not)
            then error("suite.cacheDirs must be an array of non-empty path strings without commas")
            else . end
          else . end
        | [.name, (.runner // "host"), (.build // ""), (.test // ""), ((.cacheDirs // []) | join(","))]
        | join("\u001f")
    ' "$CODEO_STATE_DIR/config.json" 2>&1); then
        suites_err=$(head -n 1 <<<"$suites_tsv")
    fi
    if [[ -n $suites_err ]]; then
        report fail suites "invalid suites configuration: $suites_err"
    else
        # A unit separator, not a tab: tab is IFS whitespace, so read would collapse an empty build
        # field and shift the test command into its place.
        if [[ -n $suites_tsv ]]; then
            while IFS=$'\x1f' read -r sname srunner build test scaches; do
                [[ -n "$sname" ]] || continue
                count=$((count + 1))
                case $srunner in
                    host | container | macos) ;;
                    *) bad_runner+=("$sname:runner=$srunner"); continue ;;
                esac
                if [[ -n $scaches ]]; then
                    local_ifs=$IFS
                    IFS=,
                    for cdir in $scaches; do
                        IFS=$local_ifs
                        if [[ -z $cdir || $cdir == /* || $cdir == */ || $cdir == *//* || ! $cdir =~ ^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$ ]]; then
                            bad_cache+=("$sname:$cdir")
                            continue
                        fi
                        seg_ok=1
                        IFS=/
                        for cseg in $cdir; do
                            IFS=$local_ifs
                            cseg_low=${cseg,,}
                            if [[ $cseg_low == . || $cseg_low == .. || $cseg_low == .git || $cseg_low == .codeo ]]; then
                                seg_ok=0
                                break
                            fi
                        done
                        IFS=$local_ifs
                        [[ $seg_ok -eq 1 ]] || bad_cache+=("$sname:$cdir")
                    done
                    IFS=$local_ifs
                fi
                for cmd in "$build" "$test"; do
                    word=$(set -f; exec_word "$cmd")
                    if [[ -z "$word" ]]; then
                        missing+=("$sname:(no command)")
                    elif [[ $srunner == host ]] && ! command -v "$word" >/dev/null 2>&1; then
                        missing+=("$sname:$word")
                    fi
                done
            done <<<"$suites_tsv"
        fi
        if [[ ${#bad_runner[@]} -gt 0 ]]; then
            report fail suites "invalid runner (expected host, container, or macos): ${bad_runner[*]}"
        elif [[ ${#bad_cache[@]} -gt 0 ]]; then
            report fail suites "invalid cacheDirs entry (must be a safe relative path): ${bad_cache[*]}"
        elif [[ ${#missing[@]} -eq 0 ]]; then
            report ok suites "$count suite(s), every build and test command resolves"
        else
            report fail suites "not installed or unset: ${missing[*]}"
        fi
    fi
fi

# tools: command names the project needs. Evaluated in dev containers, sandboxes, and host checkouts
# whenever .codeo/config.json lists .tools. In a dev container, missing tools fail with Dockerfile guidance.
# On a host checkout or sandbox, missing tools fail only when a configured host-runner suite references them,
# and otherwise warn (unverified, exit 0).
tools_in_container=0
if [[ ( -e "${CODEO_DOCKERENV:-/.dockerenv}" || -e "${CODEO_CONTAINERENV:-/run/.containerenv}" ) && ! -e "${CODEO_SANDBOX_MARK:-${HOME:-}/.codeo-sandbox}" ]]; then
    tools_in_container=1
fi
if [[ $config_ok -eq 1 ]]; then
    tools_type=$(cfg '.tools | type')
    if [[ $tools_type == array && $(cfg '.tools | length') -gt 0 ]]; then
        # One jq: the count of entries that are not command names, a tab, and the first of them as JSON (so an empty entry shows as "").
        IFS=$'\t' read -r tools_bad_n tools_bad < <(jq -r '[.tools[] | select((type == "string" and length > 0 and (test("[\\s/]") | not)) | not)] | "\(length)\t\(first | tojson)"' "$CODEO_STATE_DIR/config.json")
        if [[ $tools_bad_n -gt 0 ]]; then
            report fail tools "tools must be a list of command names; not a command name: $tools_bad"
        else
            missing=()
            tools_count=0
            while IFS= read -r tool; do
                tools_count=$((tools_count + 1))
                command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
            done < <(cfg '.tools[]')
            if [[ ${#missing[@]} -eq 0 ]]; then
                report ok tools "$tools_count declared, all resolve"
            elif [[ $tools_in_container -eq 1 ]]; then
                tools_list=$(printf '%s, ' "${missing[@]}")
                report fail tools "not installed in this container: ${tools_list%, }; add each to the Project toolchain section of .devcontainer/Dockerfile and rebuild the container, or remove it from tools in .codeo/config.json"
            else
                host_suite_cmds=$(jq -r '(.suites // [])[] | select((.runner // "host") == "host") | (.build // ""), (.test // ""), (.preflight // "")' "$CODEO_STATE_DIR/config.json" 2>/dev/null || true)
                host_req_missing=()
                host_adv_missing=()
                host_cmd_tokens=""
                if [[ -n $host_suite_cmds ]]; then
                    # Extract only command-position words (never arguments, quoted strings, or redirection targets).
                    host_cmd_tokens=$(awk '
                        {
                            line = $0
                            len = length(line)
                            i = 1
                            expect_cmd = 1
                            skip_next = 0
                            in_env = 0
                            in_command = 0
                            depth = 0
                            in_bt = 0
                            bt_expect = 0
                            while (i <= len) {
                                c = substr(line, i, 1)
                                if (c == " " || c == "\t") { i++; continue }
                                if (c == "#") break
                                # Redirections (&>, [N]<, [N]>) skip their target without changing command position.
                                if ((c == "&" && substr(line, i + 1, 1) == ">") || c == ">" || c == "<" || (c ~ /^[0-9]$/ && substr(line, i) ~ /^[0-9]+[<>]/)) {
                                    if (c == "&") {
                                        i += 2
                                        if (i <= len && substr(line, i, 1) == ">") i++
                                    } else {
                                        while (i <= len && substr(line, i, 1) ~ /^[0-9]$/) i++
                                        op = substr(line, i, 1)
                                        i++
                                        if (i <= len && substr(line, i, 1) == op) {
                                            i++
                                            if (op == "<" && i <= len && (substr(line, i, 1) == "-" || substr(line, i, 1) == "<")) i++
                                        } else if (i <= len && (substr(line, i, 1) == "&" || substr(line, i, 1) == ">" || substr(line, i, 1) == "|")) {
                                            i++
                                        }
                                    }
                                    if (i <= len && substr(line, i, 1) !~ /[ \t;|&()<>#]/) {
                                        while (i <= len) {
                                            rc = substr(line, i, 1)
                                            if (rc ~ /[ \t;|&()<>#]/) break
                                            if (rc == "\\") { i += 2; continue }
                                            if (rc == "'\''") {
                                                i++; while (i <= len && substr(line, i, 1) != "'\''") i++; i++; continue
                                            }
                                            if (rc == "\"") {
                                                i++
                                                while (i <= len) {
                                                    dc = substr(line, i, 1)
                                                    if (dc == "\\") { i += 2; continue }
                                                    if (dc == "\"") { i++; break }
                                                    i++
                                                }
                                                continue
                                            }
                                            i++
                                        }
                                    } else {
                                        skip_next = 1
                                    }
                                    continue
                                }
                                # Unquoted command separators reset command position.
                                if (c == ";" || c == "|" || c == "&") {
                                    if (substr(line, i + 1, 1) == c) i += 2
                                    else if (c == "|" && substr(line, i + 1, 1) == "&") i += 2
                                    else i++
                                    expect_cmd = 1; skip_next = 0; in_env = 0; in_command = 0
                                    continue
                                }
                                if (c == "`") {
                                    if (!in_bt) { bt_expect = expect_cmd; in_bt = 1; expect_cmd = 1 }
                                    else { in_bt = 0; expect_cmd = bt_expect }
                                    skip_next = 0; in_env = 0; in_command = 0
                                    i++; continue
                                }
                                if (c == "(") {
                                    sub_expect[++depth] = 0
                                    expect_cmd = 1; skip_next = 0; in_env = 0; in_command = 0
                                    i++; continue
                                }
                                if (c == "$" && substr(line, i + 1, 1) == "(") {
                                    sub_expect[++depth] = expect_cmd
                                    expect_cmd = 1; skip_next = 0; in_env = 0; in_command = 0
                                    i += 2; continue
                                }
                                if (c == ")") {
                                    if (depth > 0) { expect_cmd = sub_expect[depth]; depth-- }
                                    else expect_cmd = 0
                                    skip_next = 0; in_env = 0; in_command = 0
                                    i++; continue
                                }
                                if (c == "}") {
                                    expect_cmd = 0; skip_next = 0; in_env = 0; in_command = 0
                                    i++; continue
                                }
                                # Read one shell word, stripping outer quote syntax for command matching.
                                w = ""
                                while (i <= len) {
                                    wc = substr(line, i, 1)
                                    if (wc ~ /[ \t;|&()<>`]/ || (wc == "$" && substr(line, i + 1, 1) == "(")) break
                                    if (wc == "\\") {
                                        i++
                                        if (i <= len) { w = w substr(line, i, 1); i++ }
                                        continue
                                    }
                                    if (wc == "'\''") {
                                        i++
                                        while (i <= len && substr(line, i, 1) != "'\''") { w = w substr(line, i, 1); i++ }
                                        if (i <= len) i++
                                        continue
                                    }
                                    if (wc == "\"") {
                                        i++
                                        while (i <= len) {
                                            dc = substr(line, i, 1)
                                            if (dc == "\\") {
                                                i++
                                                if (i <= len) { w = w substr(line, i, 1); i++ }
                                                continue
                                            }
                                            if (dc == "\"") { i++; break }
                                            w = w dc; i++
                                        }
                                        continue
                                    }
                                    w = w wc; i++
                                }
                                if (skip_next) { skip_next = 0; continue }
                                if (!expect_cmd) continue
                                if (in_env) {
                                    if (w == "--") { in_env = 0; continue }
                                    if (w == "-u" || w == "--unset" || w == "-C" || w == "--chdir" || w == "-S" || w == "--split-string") { skip_next = 1; continue }
                                    if (w ~ /^-/) continue
                                    if (w ~ /^[A-Za-z_][A-Za-z0-9_]*=/) continue
                                    in_env = 0
                                }
                                if (in_command) {
                                    if (w == "--") { in_command = 0; continue }
                                    if (w == "-p") continue
                                    if (w ~ /^-[A-Za-z]*[vV]/) { in_command = 0; expect_cmd = 0; continue }
                                    if (w ~ /^-/) continue
                                    in_command = 0
                                }
                                if (w == "env") { in_env = 1; continue }
                                if (w == "command") { in_command = 1; continue }
                                if (w == "{" || w == "!" || w == "if" || w == "then" || w == "elif" || w == "else" || w == "do" || w == "while" || w == "until" || w == "time" || w == "builtin" || w == "exec" || w == "nohup") continue
                                if (w ~ /^[A-Za-z_][A-Za-z0-9_]*=/) continue
                                if (w != "") {
                                    if (!(w in seen)) { seen[w] = 1; print w }
                                    expect_cmd = 0
                                }
                            }
                        }
                    ' <<<"$host_suite_cmds")
                fi
                for tool in "${missing[@]}"; do
                    if [[ -n $host_cmd_tokens ]] && grep -qxF -- "$tool" <<<"$host_cmd_tokens"; then
                        host_req_missing+=("$tool")
                    else
                        host_adv_missing+=("$tool")
                    fi
                done
                tools_list=$(printf '%s, ' "${missing[@]}")
                if [[ ${#host_req_missing[@]} -gt 0 ]]; then
                    req_list=$(printf '%s, ' "${host_req_missing[@]}")
                    if [[ ${#host_adv_missing[@]} -gt 0 ]]; then
                        adv_list=$(printf '%s, ' "${host_adv_missing[@]}")
                        report fail tools "not installed on this host (required by a host-runner suite): ${req_list%, }; also missing (advisory): ${adv_list%, }; install them locally or switch the suite runner to container"
                    else
                        report fail tools "not installed on this host (required by a host-runner suite): ${req_list%, }; install them locally or switch the suite runner to container"
                    fi
                else
                    report unverified tools "not installed on this host: ${tools_list%, } (advisory; install locally if needed on this host)"
                fi
            fi
        fi
    elif [[ $tools_type != array && $tools_type != null ]]; then
        report fail tools "tools must be a list of command names, found $tools_type"
    fi
fi

missing=()
for tool in jq git; do
    command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
done
# scope.sh uses `local -n` (namerefs), which arrived in bash 4.3. Parsed from BASH_VERSION so a test
# can stand in an older version; BASH_VERSINFO is read-only.
bash_ver=${BASH_VERSION%%[!0-9.]*}
bash_major=${bash_ver%%.*}
bash_rest=${bash_ver#*.}
bash_minor=${bash_rest%%.*}
((bash_major > 4 || (bash_major == 4 && bash_minor >= 3))) || missing+=("bash>=4.3 (have $BASH_VERSION)")
if [[ ${#missing[@]} -eq 0 ]]; then
    report ok deps "jq, git, bash $BASH_VERSION"
else
    report fail deps "missing: ${missing[*]}"
fi

# git-identity: every dossier commit needs user.name and user.email; read where the project's commits are made.
# Independent of the config, so it prints even when the config is unusable. When gh api user answered, also
# checks (advisory) that user.email matches a verified GitHub email or <id>+<login>@users.noreply.github.com.
if ! command -v git >/dev/null 2>&1; then
    report fail git-identity "git is not installed"
else
    gi_git=(git)
    [[ -z ${CODEO_PROJECT_ROOT:-} ]] || gi_git=(git -C "$CODEO_PROJECT_ROOT")
    gi_name=$("${gi_git[@]}" config user.name 2>/dev/null || true)
    gi_email=$("${gi_git[@]}" config user.email 2>/dev/null || true)
    gi_missing=()
    [[ -n $gi_name ]] || gi_missing+=('user.name is not set; run: git config --global user.name "Your Name"')
    [[ -n $gi_email ]] || gi_missing+=('user.email is not set; run: git config --global user.email "you@example.com"')
    if [[ ${#gi_missing[@]} -eq 0 ]]; then
        gi_user_json=""
        if [[ -n $response ]]; then
            gi_user_json=$(printf '%s\n' "$response" | tr -d '\r' | awk 'body { print } /^[[:space:]]*$/ && !body { body = 1 }')
        fi
        gi_gh_login="" gi_gh_uid="" gi_gh_pub=""
        if [[ -n $gi_user_json ]] && jq -e 'type == "object" and (.login | type) == "string" and (.login | length) > 0' >/dev/null 2>&1 <<<"$gi_user_json"; then
            gi_gh_login=$(jq -r '.login' <<<"$gi_user_json")
            gi_gh_uid=$(jq -r '.id // empty' <<<"$gi_user_json")
            gi_gh_pub=$(jq -r '.email // empty' <<<"$gi_user_json")
        fi
        if [[ -z $gi_gh_login ]]; then
            report ok git-identity "$gi_name <$gi_email>"
        else
            gi_email_lc=$(printf '%s' "$gi_email" | tr '[:upper:]' '[:lower:]')
            gi_noreply=""
            [[ -z $gi_gh_uid ]] || gi_noreply="${gi_gh_uid}+${gi_gh_login}@users.noreply.github.com"
            gi_noreply_lc=$(printf '%s' "$gi_noreply" | tr '[:upper:]' '[:lower:]')
            if [[ -n $gi_noreply_lc && $gi_email_lc == "$gi_noreply_lc" ]]; then
                report ok git-identity "$gi_name <$gi_email>"
            else
                fetch_get user-emails
                gi_emails_out=$fetch_out
                if [[ $fetch_rc -eq 0 ]] && jq -e 'type == "array"' >/dev/null 2>&1 <<<"$gi_emails_out"; then
                    if jq -e --arg e "$gi_email_lc" '[.[] | select(.verified == true and (.email | type) == "string") | (.email | ascii_downcase)] | index($e) != null' >/dev/null 2>&1 <<<"$gi_emails_out"; then
                        report ok git-identity "$gi_name <$gi_email>"
                    else
                        report unverified git-identity "$gi_name <$gi_email> (warning: user.email does not match a verified GitHub email${gi_noreply:+ or $gi_noreply})"
                    fi
                else
                    gi_pub_lc=$(printf '%s' "$gi_gh_pub" | tr '[:upper:]' '[:lower:]')
                    if [[ -n $gi_pub_lc && $gi_email_lc == "$gi_pub_lc" ]]; then
                        report ok git-identity "$gi_name <$gi_email>"
                    else
                        report unverified git-identity "$gi_name <$gi_email> (cannot verify email against GitHub: grant user:email scope or use ${gi_noreply:-your GitHub noreply email})"
                    fi
                fi
            fi
        fi
    else
        gi_detail=$(printf '%s; ' "${gi_missing[@]}")
        report fail git-identity "${gi_detail%; }"
    fi
fi

# overlays: every "## <name>" in $CODEO_STATE_DIR/overlays/<skill>.md must be a registered
# <skill>/<name>, else overlay.sh would never fetch it and the section would be dead text. Offenders
# are joined on one line so the check stays one line of output. CODEO_EXTENSION_POINTS is tests only.
registry=${CODEO_EXTENSION_POINTS:-$CODEO_PLUGIN_ROOT/lib/extension-points.tsv}
overlay_dir="$CODEO_STATE_DIR/overlays"
if [[ ! -d "$overlay_dir" ]]; then
    report ok overlays "none"
elif [[ ! -r "$registry" ]]; then
    report fail overlays "extension-point registry not readable: $registry"
else
    bad=() sections=0 nfiles=0
    for f in "$overlay_dir"/*.md; do
        [[ -f "$f" ]] || continue
        nfiles=$((nfiles + 1))
        skill=$(basename "$f" .md)
        if [[ $skill == wiki ]]; then
            bad+=("wiki.md: /codeo:wiki is now /codeo:docs — rename it to docs.md (and its role check to --check docs), and refresh the container files")
            continue
        fi
        known_pts=$(awk -F'\t' -v s="$skill" '$1 == s { print $2 }' "$registry" | paste -sd, - | sed 's/,/, /g')
        if [[ -z "$known_pts" ]]; then
            bad+=("$(basename "$f"): no extension points for skill $skill")
            continue
        fi
        # A heading is normalised exactly as overlay.sh does it (CR stripped, trailing blanks trimmed,
        # "## " prefix of three characters) so a section overlay.sh can fetch is never reported as
        # dead here; keep the two in step.
        names=$(awk '{ sub(/\r$/, ""); if (substr($0, 1, 3) == "## ") { h = $0; sub(/[ \t]+$/, "", h); print substr(h, 4) } }' "$f")
        [[ -n "$names" ]] || continue
        dups=$(sort <<<"$names" | uniq -d)
        while IFS= read -r name; do
            [[ -n "$name" ]] || continue
            bad+=("$(basename "$f"): duplicate section ## $name")
        done <<<"$dups"
        while IFS= read -r name; do
            sections=$((sections + 1))
            [[ ",$(sed 's/, /,/g' <<<"$known_pts")," == *",$name,"* ]] && continue
            hint=""
            [[ "$name" == " "* ]] && hint="; a heading is exactly '## <point>' with one space"
            bad+=("$(basename "$f"): ## $name is not an extension point of $skill (known: $known_pts$hint)")
        done <<<"$names"
    done
    if [[ ${#bad[@]} -eq 0 ]]; then
        report ok overlays "$sections section(s) in $nfiles file(s)"
    else
        joined=$(printf '%s; ' "${bad[@]}")
        report fail overlays "${joined%; }"
    fi
fi

# superpowers: plan and implement call its skills. In claude mode, read the installed-plugins file the claude CLI keeps;
# in agy mode, check the agy plugins directory without requiring claude. Neither CLI is invoked here.
if [[ $host_mode == agy ]]; then
    agy_sp_dir="$(codeo_agy_plugins_dir)/superpowers"
    if [[ -d "$agy_sp_dir" && ( -f "$agy_sp_dir/plugin.json" || -d "$agy_sp_dir/skills" ) ]]; then
        report ok superpowers "installed (agy)"
    else
        report fail superpowers "not installed; install it with: agy plugin install https://github.com/obra/superpowers"
    fi
elif [[ -r "$plugins_file" ]] && jq -e '.plugins | type == "object"' "$plugins_file" >/dev/null 2>&1; then
    if jq -e '.plugins | keys | any(startswith("superpowers@"))' "$plugins_file" >/dev/null 2>&1; then
        report ok superpowers "installed"
    else
        report fail superpowers "not installed; install it with: claude plugin install superpowers@superpowers-marketplace"
    fi
else
    report unverified superpowers "cannot verify"
fi

# agy: native host in agy mode, or opt-in second reviewer in claude mode. In single-engine claude mode
# (cross-engine off), agy is never invoked: settings are still validated locally and committed CODEO_REVIEW_DEFAULT
# is still warned on, and when review.agy.* keys exist the row notes that single-engine claude mode is active.
if [[ $config_ok -eq 1 ]]; then
    # Check whether any committed container file sets CODEO_REVIEW_DEFAULT (it must come from the engineer's own environment).
    agy_default_files=()
    for agy_cf in .devcontainer/devcontainer.json .devcontainer/Dockerfile \
        templates/containers/.devcontainer/devcontainer.json templates/containers/.devcontainer/Dockerfile; do
        if [[ -f "$CODEO_PROJECT_ROOT/$agy_cf" ]] && grep -qE '(^|[^A-Za-z0-9_])CODEO_REVIEW_DEFAULT([^A-Za-z0-9_]|$)' "$CODEO_PROJECT_ROOT/$agy_cf" 2>/dev/null; then
            agy_default_files+=("$agy_cf")
        fi
    done
    # The settings, agy_found, agy_keys and agy_allowed come from the fetch phase above.
    if [[ $agy_cross_rc -eq 2 ]]; then
        report fail agy "${agy_cross_err#codeo: }"
    elif [[ $agy_settings_rc -ne 0 ]]; then
        [[ -n "$agy_diag" ]] || agy_diag="review.sh settings failed"
        report fail agy "${agy_diag#codeo: }"
    elif [[ $claude_review_rc -ne 0 ]]; then
        [[ -n "$claude_review_diag" ]] || claude_review_diag="review.sh settings --backend claude failed"
        report fail agy "${claude_review_diag#codeo: }"
    elif [[ $agy_allowed -eq 0 ]]; then
        if [[ "${agy_keys:-0}" =~ ^[1-9][0-9]*$ || ${#agy_default_files[@]} -gt 0 ]]; then
            agy_msg="skipped (single-engine claude mode; set CODEO_CROSS_ENGINE=1 or {\"crossEngine\": true} in ~/.config/codeo/review.json to opt in)"
            if [[ ${#agy_default_files[@]} -gt 0 ]]; then
                agy_msg="$agy_msg; warning: CODEO_REVIEW_DEFAULT is set in ${agy_default_files[*]} (keep it in the engineer's personal environment, not committed container files)"
            fi
            report ok agy "$agy_msg"
        fi
    else
        if [[ $host_mode == agy || $agy_found -eq 1 || "${agy_keys:-0}" =~ ^[1-9][0-9]*$ || ${#agy_default_files[@]} -gt 0 ]]; then
            agy_status=""
            if [[ $host_mode == agy || $agy_found -eq 1 || "${agy_keys:-0}" =~ ^[1-9][0-9]*$ ]]; then
                fetch_get agy-status
                agy_status=$fetch_out
                [[ $fetch_rc -eq 0 ]] || agy_status=""
            fi
            agy_get() { sed -n "s/^$1=//p" <<<"$agy_status" | head -n 1; }
            agy_installed=$(agy_get installed)
            # No answer from status, but the command resolved above: it is installed, only its sign-in is unknown.
            [[ -n "$agy_installed" || $agy_found -ne 1 ]] || agy_installed=yes
            agy_signin=$(agy_get sign-in)
            agy_model=$(agy_get model)
            [[ -n "$agy_model" ]] || agy_model=default
            if [[ "$agy_installed" == yes ]]; then agy_msg="installed"; else agy_msg="not found"; fi
            case "$agy_signin" in
                yes) agy_msg="$agy_msg; sign-in yes" ;;
                no) agy_msg="$agy_msg; sign-in no" ;;
                *) agy_msg="$agy_msg; sign-in not verified (checked on first use)" ;;
            esac
            agy_msg="$agy_msg; model $agy_model"
            [[ "$(agy_get claude-model)" != yes ]] || agy_msg="$agy_msg; warning: the model is a Claude model, which defeats an independent review"
            if [[ ${#agy_default_files[@]} -gt 0 ]]; then
                agy_msg="$agy_msg; warning: CODEO_REVIEW_DEFAULT is set in ${agy_default_files[*]} (keep it in the engineer's personal environment, not committed container files)"
            fi
            if [[ $agy_signin == yes || $agy_signin == no || ( $host_mode != agy && $agy_found -eq 0 && ! "${agy_keys:-0}" =~ ^[1-9][0-9]*$ ) ]]; then report ok agy "$agy_msg"; else report unverified agy "$agy_msg"; fi
        fi
    fi
fi

# wiki: printed only when wiki.publish is true, and always ok: an absent or unreachable wiki never fails doctor. The
# facts come from wiki.sh status (one place for the logic) under a timeout; anything odd reads as "not verified".
if [[ $config_ok -eq 1 ]] && jq -e '(.wiki // {}) | type == "object" and .publish == true' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1; then
    fetch_get wiki-status
    wiki_status=$fetch_out
    [[ $fetch_rc -eq 0 ]] || wiki_status=""
    case "$(sed -n 's/^remote=//p' <<<"$wiki_status" | head -n 1)" in
        reachable) report ok wiki "reachable" ;;
        missing)
            if [[ "$(sed -n 's/^reason=//p' <<<"$wiki_status" | head -n 1)" == credentials ]]; then
                report ok wiki 'no wiki found, or not reachable without credentials — save a first page, or run `gh auth setup-git`'
            else
                report ok wiki "no wiki repository yet: save a first page in GitHub's wiki editor, then /codeo:docs wiki"
            fi
            ;;
        *) report unverified wiki "not verified (checked on first use)" ;;
    esac
fi

# containers: only for a project that has them. Each managed script is classed by scripts/containers.sh --check
# (ok, older, newer, edited, missing); older, edited and missing fail, a file newer than the plugin is an ok line
# that says to update the plugin, and the --force refresh is named only when no file is newer (it would be refused).
# The files a project edits (Dockerfile, devcontainer.json) are its own.
if [[ -e $CODEO_PROJECT_ROOT/.devcontainer/codeo-container.sh || -e $CODEO_PROJECT_ROOT/.sbx/codeo-sandbox.sh ]]; then
    # Without plugin.repo and plugin.ref the container cannot install codeo (plugins.sh, devcontainer-start.sh).
    cont_msg=""
    if [[ $config_ok -eq 0 ]]; then
        report fail containers "skipped: config is unusable"
    else
        cont_rc=0
        cont_out=$(bash "$CODEO_PLUGIN_ROOT/scripts/containers.sh" --check 2>&1) || cont_rc=$?
        cont_old=$(sed -En 's/^containers: (older|missing) //p' <<<"$cont_out" | tr '\n' ' ' | sed 's/ $//')
        cont_missing=$(sed -En 's/^containers: missing //p' <<<"$cont_out" | tr '\n' ' ' | sed 's/ $//')
        cont_edited=$(sed -n 's/^containers: edited //p' <<<"$cont_out" | tr '\n' ' ' | sed 's/ $//')
        cont_newer=$(sed -n 's/^containers: newer //p' <<<"$cont_out" | tr '\n' ' ' | sed 's/ $//')
        if [[ -n $cont_old ]]; then
            cont_msg="older than the plugin's templates or missing: $cont_old"
        fi
        if [[ -n $cont_edited ]]; then
            cont_msg="${cont_msg:+$cont_msg; }locally edited: $cont_edited"
        fi
        if [[ -n $cont_newer ]]; then
            cont_newer_msg="newer than this plugin's templates: $cont_newer; the plugin is behind the project, so set plugin.ref in .codeo/config.json to a release that carries them and update the plugin"
            if [[ -n $cont_missing ]]; then
                cont_newer_msg="$cont_newer_msg; to restore the missing files without touching the newer ones, run: bash $CODEO_PLUGIN_ROOT/scripts/containers.sh (it writes only absent files)"
            fi
            cont_msg="${cont_msg:+$cont_msg; }$cont_newer_msg"
        elif [[ -n $cont_old || -n $cont_edited ]]; then
            # A refresh is refused while a file is newer, so the command is named only when none is.
            cont_msg="$cont_msg; refresh with: bash $CODEO_PLUGIN_ROOT/scripts/containers.sh --force (it overwrites a locally edited file, so review its diff first)"
        fi
        cont_fail=0; [[ $cont_rc -ne 0 ]] && cont_fail=1
        if [[ $cont_rc -ne 0 && -z $cont_msg ]]; then
            cont_msg=$(head -n 1 <<<"$cont_out")
        fi
        pin_gap=$(codeo_pin_missing "$CODEO_STATE_DIR/config.json")
        if [[ -n $pin_gap ]]; then
            pin_gap=${pin_gap//repo/plugin.repo}; pin_gap=${pin_gap//ref/plugin.ref}; pin_gap=${pin_gap// / and }
            pin_them=them; [[ $pin_gap == *" and "* ]] || pin_them=it
            cont_fail=1
            cont_msg="${cont_msg:+$cont_msg; }the container scripts are present but .codeo/config.json has no $pin_gap, so the container cannot install codeo; set $pin_them (see docs/container-templates.md in the codeo plugin ($CODEO_PLUGIN_ROOT/docs/container-templates.md))"
        fi
        if [[ $cont_fail -eq 1 ]]; then
            report fail containers "$cont_msg"
        elif [[ -n $cont_msg ]]; then
            report ok containers "$cont_msg"
        else
            report ok containers "managed scripts match the templates"
        fi
    fi
fi

# codeo-cli: on a host checkout (skipped inside dev containers and sandboxes), check whether the codeo
# host command is on PATH and matches plugin.ref. Runs when the project uses container scripts or when
# codeo is present on PATH; always advisory (ok or unverified, never fail).
if [[ $config_ok -eq 1 && ! -e ${CODEO_DOCKERENV:-/.dockerenv} && ! -e ${CODEO_CONTAINERENV:-/run/.containerenv} && ! -e ${CODEO_SANDBOX_MARK:-${HOME:-}/.codeo-sandbox} ]]; then
    if [[ -e $CODEO_PROJECT_ROOT/.devcontainer/codeo || -e $CODEO_PROJECT_ROOT/.devcontainer/codeo-container.sh || -e $CODEO_PROJECT_ROOT/.sbx/codeo-sandbox.sh ]] || command -v codeo >/dev/null 2>&1; then
        cli_pin=$(cfg '.plugin.ref // empty | select(type == "string")')
        if ! command -v codeo >/dev/null 2>&1; then
            cli_repo=$(cfg '.plugin.repo // empty | select(type == "string")')
            cli_repo=${cli_repo:-kbajpai/codeo}
            report unverified codeo-cli "codeo host command is not on PATH; install with: curl -fsSL https://raw.githubusercontent.com/$cli_repo/main/install.sh | bash -s -- --cli-only"
        else
            cli_rc=0
            cli_raw=$(codeo --version </dev/null 2>/dev/null) || cli_rc=$?
            cli_raw=${cli_raw%%$'\n'*}
            cli_ver=""
            cli_re='(^|[[:space:]])v?([0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?(\+[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?)([[:space:]]|$)'
            if [[ $cli_rc -ne 0 ]]; then
                report unverified codeo-cli "codeo --version exited $cli_rc${cli_raw:+ ($cli_raw)}; run codeo update"
            else
                if [[ $cli_raw =~ $cli_re ]]; then
                    cli_ver=${BASH_REMATCH[2]}
                fi
                if [[ -z $cli_ver ]]; then
                    report unverified codeo-cli "codeo on PATH reported unrecognized version (${cli_raw:-empty}); run codeo update"
                elif [[ $cli_pin =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
                    if [[ $(codeo_version_cmp "$cli_ver" "${cli_pin#v}") == 0 ]]; then
                        report ok codeo-cli "codeo $cli_ver on PATH, matches plugin.ref ($cli_pin)"
                    else
                        report unverified codeo-cli "codeo $cli_ver on PATH does not match plugin.ref ($cli_pin); run codeo update --version $cli_pin"
                    fi
                else
                    report ok codeo-cli "codeo $cli_ver on PATH"
                fi
            fi
        fi
    fi
fi

# host-service: only inside a container (not a sandbox) whose clone ships home-launch.sh and whose serve directory exists.
# `home-launch.sh ping` asks every configured host (exit 0 when one answers, 3 when no service answers, 1 when refused or
# misconfigured). Silence is unverified (a sleeping worker is not a broken setup); a refused or malformed configuration fails.
if [[ $hs_start -eq 1 ]]; then
    if [[ $hs_untrusted -eq 1 ]]; then
        report unverified host-service "not checked: working-tree .devcontainer/scripts/home-launch.sh differs from origin/$(doctor_trusted_base); pass --run-probes to run"
    elif [[ -z $hs_bin ]]; then
        report unverified host-service "not checked: no timeout or gtimeout on PATH"
    else
        fetch_get hostservice
        hs_out=$fetch_out hs_rc=$fetch_rc
        hs_errout=$(cat "$fetch_dir/hostservice.err" 2>/dev/null)
        case $hs_rc in
            0)
                # A pool exits 0 when any host answers, a refusing or hung host included: every answer a refusal fails,
                # and a pool whose every answer hung ("serve: docker did not answer") is unverified, not ok.
                hs_refusal="" hs_hung=0 hs_usable=0
                while IFS= read -r hs_line; do
                    [[ -n $hs_line ]] || continue
                    if [[ $hs_line =~ ^([^:]+:\ )?serve:\ refused(:\ .*)?$ ]]; then
                        [[ -n $hs_refusal ]] || hs_refusal=$hs_line
                    elif [[ $hs_line =~ ^([^:]+:\ )?serve:\ docker\ did\ not\ answer$ ]]; then
                        hs_hung=1
                    else
                        hs_usable=1
                    fi
                done <<<"$hs_out"
                hs_all=$hs_out
                [[ -z $hs_errout ]] || hs_all="${hs_all:+$hs_all$'\n'}$hs_errout"
                hs_all=${hs_all//$'\n'/; }
                if [[ $hs_usable -eq 0 && -n $hs_refusal ]]; then
                    report fail host-service "$hs_refusal"
                elif [[ $hs_usable -eq 0 && $hs_hung -eq 1 ]]; then
                    report unverified host-service "$hs_all; /codeo:init falls back to the manual start"
                else
                    report ok host-service "$hs_all"
                fi
                ;;
            3)
                hs_first=$(head -n 1 <<<"$hs_errout")
                case $hs_first in
                    "home-launch: no host service configured" | "home-launch: ssh is not installed")
                        report unverified host-service "${hs_first#home-launch: }; /codeo:init falls back to the manual start" ;;
                    *) report unverified host-service "no host answered; /codeo:init falls back to the manual start" ;;
                esac
                ;;
            124 | 137) report unverified host-service "no answer within 40 s" ;;
            *) report fail host-service "$(head -n 1 <<<"${hs_errout:-home-launch.sh ping exited $hs_rc}")" ;;
        esac
    fi
fi

# image: only inside a container (not a sandbox) whose clone ships image-check.sh. The script's own
# text is the row, so doctor and the start script give the same fix.
img_script="$CODEO_PROJECT_ROOT/.devcontainer/scripts/image-check.sh"
if [[ -e ${CODEO_DOCKERENV:-/.dockerenv} || -e ${CODEO_CONTAINERENV:-/run/.containerenv} ]] \
    && [[ ! -e ${CODEO_SANDBOX_MARK:-${HOME:-}/.codeo-sandbox} && -f $img_script ]]; then
    if [[ $run_probes -eq 0 ]] && ! doctor_matches_base ".devcontainer/scripts/image-check.sh"; then
        report unverified image "not checked: working-tree .devcontainer/scripts/image-check.sh differs from origin/$(doctor_trusted_base); pass --run-probes to run"
    elif img_out=$(bash "$img_script" "$CODEO_PROJECT_ROOT" 2>&1); then
        img_line=${img_out%%$'\n'*}
        case $img_line in
            mismatch:\ *) report fail image "${img_line#mismatch: }" ;;
            match:\ *) report ok image "${img_line#match: }" ;;
            unverifiable:\ * | other-route:\ *) report unverified image "cannot verify, ${img_line#*: }" ;;
            no-dockerfile:*) ;;
            *) report fail image "the image check failed: ${img_out//$'\n'/ / }" ;;
        esac
    else
        report fail image "the image check failed: ${img_out//$'\n'/ / }"
    fi
fi

# container-config: only when .container is present in .codeo/config.json.
if [[ $config_ok -eq 1 ]]; then
    cc_rc=0
    cc_out=$(codeo_validate_container_config "$CODEO_STATE_DIR/config.json" "$CODEO_PROJECT_ROOT") || cc_rc=$?
    if [[ $cc_rc -eq 0 ]]; then
        report ok container-config "$cc_out"
    elif [[ $cc_rc -eq 1 ]]; then
        report fail container-config "$cc_out"
    fi
fi

# cloud-gcp: when .cloud.gcp is configured OR GCP credentials are active inside a container. Fails closed.
if [[ $config_ok -eq 1 ]]; then
    gcp_in_cont=0
    if [[ -e ${CODEO_DOCKERENV:-/.dockerenv} || -e ${CODEO_CONTAINERENV:-/run/.containerenv} ]] \
        && [[ ! -e ${CODEO_SANDBOX_MARK:-${HOME:-}/.codeo-sandbox} ]]; then
        gcp_in_cont=1
    fi
    gcp_rc=0
    gcp_out=$(codeo_check_cloud_gcp "$CODEO_STATE_DIR/config.json" "$gcp_in_cont") || gcp_rc=$?
    gcp_line=${gcp_out%%$'\n'*}
    case $gcp_line in
        none:*) ;;
        ok:\ *) report ok cloud-gcp "${gcp_line#ok: }" ;;
        fail:\ *) report fail cloud-gcp "${gcp_line#fail: }" ;;
        *) [[ $gcp_rc -eq 0 ]] || report fail cloud-gcp "${gcp_line:-cloud-gcp check failed}" ;;
    esac
fi

# workspace: only when .workspace is present in .codeo/config.json.
if [[ $config_ok -eq 1 ]]; then
    ws_rc=0
    ws_out=$(codeo_validate_workspace_config "$CODEO_STATE_DIR/config.json") || ws_rc=$?
    if [[ $ws_rc -eq 0 ]]; then
        report ok workspace "$ws_out"
    elif [[ $ws_rc -eq 1 ]]; then
        report fail workspace "$ws_out"
    fi
fi

# home-guard: flag committed settings or container files that set CODEO_HOME_EDITS=allow or
# CODEO_ALLOW_AGENT_MERGE=allow (bypassing hooks/home-guard.sh for every contributor).
if [[ -n ${CODEO_PROJECT_ROOT:-} && -d $CODEO_PROJECT_ROOT ]]; then
    hg_bad_files=()
    hg_bad_vars=()
    hg_json_files=(.claude/settings.json .gemini/settings.json .agents/settings.json
        .devcontainer/devcontainer.json templates/containers/.devcontainer/devcontainer.json)
    if git -C "$CODEO_PROJECT_ROOT" ls-files --error-unmatch .claude/settings.local.json >/dev/null 2>&1; then
        hg_json_files+=(.claude/settings.local.json)
    fi
    hg_sh_files=(.devcontainer/Dockerfile templates/containers/.devcontainer/Dockerfile
        .devcontainer/scripts/devcontainer-start.sh .sbx/codeo-sandbox.sh)
    for hg_var in CODEO_HOME_EDITS CODEO_ALLOW_AGENT_MERGE; do
        hg_json_re="\"$hg_var\"[[:space:]]*:[[:space:]]*\"allow\"|(^|[^A-Za-z0-9_])$hg_var=allow([^A-Za-z0-9_]|$)"
        hg_sh_re="(^|[^A-Za-z0-9_])$hg_var([[:space:]]*=[[:space:]]*[\"']?allow[\"']?|[[:space:]]+[\"']?allow[\"']?)([^A-Za-z0-9_]|$)"
        hg_var_hit=0
        for hg_f in "${hg_json_files[@]}"; do
            [[ -f "$CODEO_PROJECT_ROOT/$hg_f" ]] || continue
            if grep -v '^[[:space:]]*//' "$CODEO_PROJECT_ROOT/$hg_f" 2>/dev/null | grep -qE "$hg_json_re"; then
                hg_var_hit=1
                [[ " ${hg_bad_files[*]} " == *" $hg_f "* ]] || hg_bad_files+=("$hg_f")
            fi
        done
        for hg_f in "${hg_sh_files[@]}"; do
            [[ -f "$CODEO_PROJECT_ROOT/$hg_f" ]] || continue
            if grep -v '^[[:space:]]*#' "$CODEO_PROJECT_ROOT/$hg_f" 2>/dev/null | grep -qE "$hg_sh_re"; then
                hg_var_hit=1
                [[ " ${hg_bad_files[*]} " == *" $hg_f "* ]] || hg_bad_files+=("$hg_f")
            fi
        done
        ((hg_var_hit == 0)) || hg_bad_vars+=("$hg_var=allow")
    done
    if [[ ${#hg_bad_files[@]} -gt 0 ]]; then
        report fail home-guard "$(printf '%s, ' "${hg_bad_vars[@]}" | sed 's/, $//') is set in ${hg_bad_files[*]}; remove it from committed settings/container files (keep break-glass overrides in your personal environment or untracked .claude/settings.local.json only)"
    fi
fi

# qc-config: only when .qc is present in .codeo/config.json.
if [[ $config_ok -eq 1 ]] && jq -e 'has("qc") and .qc != null' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1; then
    if qc_summary=$(jq -er '
        if (.qc | type) != "object" then error(".qc must be an object")
        elif (.qc | has("requireDossier")) and .qc.requireDossier != null and (.qc.requireDossier | type) != "boolean" then error("qc.requireDossier must be a boolean")
        elif (.qc | has("exemptActors")) and .qc.exemptActors != null and ((.qc.exemptActors | type) != "array" or ([.qc.exemptActors[] | type == "string" and length > 0 and (test("[\\s]") | not)] | all | not)) then error("qc.exemptActors must be an array of non-empty logins")
        elif (.qc | has("exemptGlobs")) and .qc.exemptGlobs != null and ((.qc.exemptGlobs | type) != "array" or ([.qc.exemptGlobs[] | type == "string" and length > 0 and (contains("\n") | not)] | all | not)) then error("qc.exemptGlobs must be an array of non-empty globs")
        else "requireDossier=\(.qc.requireDossier // false), exemptActors=\((.qc.exemptActors // []) | length), exemptGlobs=\((.qc.exemptGlobs // []) | length)" end
    ' "$CODEO_STATE_DIR/config.json" 2>&1); then
        report ok qc-config "$qc_summary"
    else
        qc_err=$(printf '%s\n' "${qc_summary%%$'\n'*}" | sed -E 's/^jq: error \([^)]*\): //')
        report fail qc-config "$qc_err"
    fi
fi

# team-* checks: team-config runs whenever .team is present in .codeo/config.json (or when --team is passed);
# live GitHub Org 2FA, team membership/permission drift, CODEOWNERS owner/SDET mapping, and non-owner token
# scope checks run when --team is passed.
team_has_cfg=0
if [[ $config_ok -eq 1 ]] && jq -e 'has("team") and .team != null' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1; then
    team_has_cfg=1
fi
if [[ $team_mode -eq 1 && $config_ok -eq 0 ]]; then
    report fail team-config "cannot check team: config is unusable"
elif [[ $team_mode -eq 1 && $team_has_cfg -eq 0 ]]; then
    report fail team-config "no team block in .codeo/config.json; configure team.roles first"
elif [[ $team_has_cfg -eq 1 ]]; then
    team_valid=0
    team_val_out=""
    team_val_rc=0
    team_val_out=$(bash "$CODEO_PLUGIN_ROOT/scripts/authz.sh" validate-config "$CODEO_STATE_DIR/config.json" 2>&1) || team_val_rc=$?
    if [[ $team_val_rc -ne 0 ]]; then
        report fail team-config "$team_val_out"
    else
        team_valid=1
        team_org=$(cfg '.team.org // empty')
        team_users_n=$(cfg '[.team.roles[]? | select((.users // []) | length > 0)] | length')
        team_diff_note=""
        if git -C "$CODEO_PROJECT_ROOT" rev-parse -q --verify "refs/remotes/origin/$base" >/dev/null 2>&1; then
            team_origin_json=$(git -C "$CODEO_PROJECT_ROOT" show "origin/$base:.codeo/config.json" 2>/dev/null | jq -cS '.team // null' 2>/dev/null || true)
            team_local_json=$(jq -cS '.team // null' "$CODEO_STATE_DIR/config.json" 2>/dev/null || true)
            if [[ -n $team_origin_json && $team_origin_json != "$team_local_json" ]]; then
                team_diff_note="; warning: local team config differs from origin/$base (authz.sh reads origin/$base strictly)"
            fi
        fi
        if [[ ${team_users_n:-0} -gt 0 && -z $team_org ]]; then
            report unverified team-config "$team_val_out; warning: users[] fallback used without a GitHub Organization — server-side Triage role and team CODEOWNERS require a GitHub Org$team_diff_note"
        elif [[ ${team_users_n:-0} -gt 0 ]]; then
            report unverified team-config "$team_val_out; warning: users[] fallback configured alongside org $team_org — prefer GitHub Org Teams as the source of truth$team_diff_note"
        elif [[ -n $team_diff_note ]]; then
            report unverified team-config "$team_val_out$team_diff_note"
        else
            report ok team-config "$team_val_out"
        fi
    fi

    if [[ $team_mode -eq 1 && $team_valid -eq 1 ]]; then
        if [[ $fetch_gh -eq 0 ]]; then
            report fail team-org-2fa "gh is not installed"
            report fail team-members "gh is not installed"
            report fail team-codeowners "gh is not installed"
            report fail team-token-scopes "gh is not installed"
        else
            # 1. team-org-2fa: verify GitHub Organization 2FA enforcement when accessible.
            if [[ -z $team_org ]]; then
                report unverified team-org-2fa "no team.org configured (personal repository); Org 2FA enforcement requires a GitHub Organization"
            else
                t_org_out="" t_org_rc=0
                t_org_out=$(gh api "orgs/$team_org" 2>&1) || t_org_rc=$?
                if [[ $t_org_rc -eq 0 ]] && jq -e 'type == "object"' >/dev/null 2>&1 <<<"$t_org_out"; then
                    t_2fa=$(jq -r 'if has("two_factor_requirement_enabled") and .two_factor_requirement_enabled != null then (.two_factor_requirement_enabled | tostring) else "unknown" end' <<<"$t_org_out")
                    case "$t_2fa" in
                        true) report ok team-org-2fa "organization $team_org requires two-factor authentication" ;;
                        false) report fail team-org-2fa "organization $team_org does not require 2FA (two_factor_requirement_enabled is false); enable it in Organization Settings -> Authentication security" ;;
                        *) report unverified team-org-2fa "cannot verify 2FA for organization $team_org (requires org owner permission to read two_factor_requirement_enabled)" ;;
                    esac
                else
                    report unverified team-org-2fa "cannot read organization $team_org metadata: $(printf '%s' "$t_org_out" | head -n 1)"
                fi
            fi

            # 2. team-members: confirm GitHub Org Team memberships & repository permission tiers match team.roles.
            tm_norm_perm() {
                local p
                p=$(printf '%s' "${1:-none}" | tr '[:upper:]' '[:lower:]')
                case "$p" in
                    push) printf 'write' ;;
                    pull) printf 'read' ;;
                    admin | maintain | write | triage | read | none) printf '%s' "$p" ;;
                    *) printf 'none' ;;
                esac
            }
            tm_perm_from_obj() {
                jq -r '
                    if (.permissions | type) == "object" then
                        if .permissions.admin == true then "admin"
                        elif .permissions.maintain == true then "maintain"
                        elif .permissions.push == true then "write"
                        elif .permissions.triage == true then "triage"
                        elif .permissions.pull == true then "read"
                        else "none" end
                    elif (.role_name | type) == "string" and (.role_name | length) > 0 then
                        .role_name
                    else "none" end
                ' <<<"$1" 2>/dev/null || printf 'none'
            }
            tm_role_rank() {
                case "$1" in
                    owner) echo 3 ;;
                    sde | sdet) echo 2 ;;
                    stakeholder) echo 1 ;;
                    *) echo 0 ;;
                esac
            }
            tm_collab_ok=0 tm_collab_json='[]' tm_collab_out="" tm_collab_rc=0
            tm_collab_out=$(gh api --paginate "repos/$repo/collaborators?affiliation=all" 2>&1) || tm_collab_rc=$?
            if [[ $tm_collab_rc -eq 0 ]] && tm_collab_json=$(jq -s 'add // []' <<<"$tm_collab_out" 2>/dev/null); then
                tm_collab_ok=1
            fi
            tm_drift=() tm_unavail=() tm_verified=0
            tm_members_file=$fetch_dir/team-members.tsv
            : >"$tm_members_file"
            for tm_role in owner sde sdet stakeholder; do
                jq -e --arg r "$tm_role" '.team.roles | has($r) and .[$r] != null' "$CODEO_STATE_DIR/config.json" >/dev/null 2>&1 || continue
                tm_spec=$(cfg ".team.roles.$tm_role.team // empty")
                if [[ -n $tm_spec ]]; then
                    if [[ $tm_spec == */* ]]; then
                        tm_torg=${tm_spec%%/*}
                        tm_tslug=${tm_spec#*/}
                    else
                        tm_torg=$team_org
                        tm_tslug=$tm_spec
                    fi
                    tm_tr_out="" tm_tr_rc=0
                    tm_tr_out=$(gh api "orgs/$tm_torg/teams/$tm_tslug/repos/$repo" 2>&1) || tm_tr_rc=$?
                    if [[ $tm_tr_rc -eq 0 ]] && jq -e 'type == "object"' >/dev/null 2>&1 <<<"$tm_tr_out"; then
                        tm_verified=1
                        tm_tperm=$(tm_norm_perm "$(tm_perm_from_obj "$tm_tr_out")")
                        case "$tm_role" in
                            owner)
                                [[ $tm_tperm == admin ]] || tm_drift+=("team $tm_torg/$tm_tslug (owner) has '$tm_tperm' on $repo (expected admin); set team repo role to Admin")
                                ;;
                            sde | sdet)
                                [[ $tm_tperm == write ]] || tm_drift+=("team $tm_torg/$tm_tslug ($tm_role) has '$tm_tperm' on $repo (expected write); set team repo role to Write")
                                ;;
                            stakeholder)
                                [[ $tm_tperm == triage || $tm_tperm == read ]] || tm_drift+=("team $tm_torg/$tm_tslug (stakeholder) has '$tm_tperm' on $repo (expected triage or read); downgrade team repo role to Triage/Read")
                                ;;
                        esac
                    elif grep -Eqi '404|not found' <<<"$tm_tr_out"; then
                        tm_verified=1
                        tm_drift+=("team $tm_torg/$tm_tslug ($tm_role) does not exist or is not granted access to $repo; add the team to $repo with the expected role")
                    else
                        tm_unavail+=("cannot read team $tm_torg/$tm_tslug repo access")
                    fi
                    tm_mem_out="" tm_mem_rc=0
                    tm_mem_out=$(gh api --paginate "orgs/$tm_torg/teams/$tm_tslug/members" 2>&1) || tm_mem_rc=$?
                    if [[ $tm_mem_rc -eq 0 ]] && tm_mem_logins=$(jq -rs 'add // [] | .[].login // empty' <<<"$tm_mem_out" 2>/dev/null); then
                        tm_verified=1
                        while IFS= read -r tm_u; do
                            [[ -n $tm_u ]] || continue
                            printf '%s\t%s\n' "$(printf '%s' "$tm_u" | tr '[:upper:]' '[:lower:]')" "$tm_role" >>"$tm_members_file"
                        done <<<"$tm_mem_logins"
                    elif ! grep -Eqi '404|not found' <<<"$tm_mem_out"; then
                        tm_unavail+=("cannot list members of team $tm_torg/$tm_tslug")
                    fi
                fi
                while IFS= read -r tm_u; do
                    [[ -n $tm_u ]] || continue
                    printf '%s\t%s\n' "$(printf '%s' "$tm_u" | tr '[:upper:]' '[:lower:]')" "$tm_role" >>"$tm_members_file"
                done < <(cfg ".team.roles.$tm_role.users[]? // empty")
            done
            if [[ -s $tm_members_file ]]; then
                while IFS= read -r tm_u_lc; do
                    [[ -n $tm_u_lc ]] || continue
                    tm_best_role="" tm_best_rank=0
                    while IFS=$'\t' read -r mu mr; do
                        [[ $mu == "$tm_u_lc" ]] || continue
                        mr_rank=$(tm_role_rank "$mr")
                        if ((mr_rank > tm_best_rank)); then
                            tm_best_rank=$mr_rank
                            tm_best_role=$mr
                        fi
                    done <"$tm_members_file"
                    tm_uperm=""
                    if [[ $tm_collab_ok -eq 1 ]]; then
                        tm_verified=1
                        tm_uobj=$(jq -c --arg u "$tm_u_lc" '[.[] | select((.login // "" | ascii_downcase) == $u)][0] // empty' <<<"$tm_collab_json")
                        if [[ -n $tm_uobj ]]; then
                            tm_uperm=$(tm_norm_perm "$(tm_perm_from_obj "$tm_uobj")")
                        else
                            tm_uperm="none"
                        fi
                    else
                        tm_pout="" tm_prc=0
                        tm_pout=$(gh api "repos/$repo/collaborators/$tm_u_lc/permission" 2>&1) || tm_prc=$?
                        if [[ $tm_prc -eq 0 ]]; then
                            tm_verified=1
                            tm_uperm=$(tm_norm_perm "$(jq -r '.permission // "none"' <<<"$tm_pout" 2>/dev/null || echo none)")
                        else
                            tm_unavail+=("cannot verify repo permission for $tm_u_lc")
                            continue
                        fi
                    fi
                    case "$tm_best_role" in
                        owner)
                            [[ $tm_uperm == admin ]] || tm_drift+=("owner $tm_u_lc has '$tm_uperm' on $repo (expected admin); grant Admin access or remove from team.roles.owner")
                            ;;
                        sde | sdet)
                            if [[ $tm_uperm == admin || $tm_uperm == maintain ]]; then
                                tm_drift+=("$tm_best_role $tm_u_lc has '$tm_uperm' on $repo (expected write); remove elevated direct collaborator/team grant")
                            elif [[ $tm_uperm != write ]]; then
                                tm_drift+=("$tm_best_role $tm_u_lc has '$tm_uperm' on $repo (expected write); grant Write access")
                            fi
                            ;;
                        stakeholder)
                            if [[ $tm_uperm == write || $tm_uperm == maintain || $tm_uperm == admin ]]; then
                                tm_drift+=("stakeholder $tm_u_lc has '$tm_uperm' on $repo (expected triage or read); downgrade permission to Triage/Read")
                            elif [[ $tm_uperm == none ]]; then
                                tm_drift+=("stakeholder $tm_u_lc has no access to $repo (expected triage or read); grant Triage or Read access")
                            fi
                            ;;
                    esac
                done < <(cut -f1 "$tm_members_file" | LC_ALL=C sort -u)
            fi
            if [[ ${#tm_drift[@]} -gt 0 ]]; then
                tm_joined=$(printf '%s; ' "${tm_drift[@]}")
                report fail team-members "${tm_joined%; }"
            elif [[ $tm_verified -eq 1 ]]; then
                report ok team-members "team memberships and repository permission tiers match team.roles"
            else
                tm_u_joined=$(printf '%s; ' "${tm_unavail[@]}")
                report unverified team-members "cannot verify team memberships/permissions (${tm_u_joined%; })"
            fi

            # 3. team-codeowners: verify CODEOWNERS maps protected/config paths to owner team/users and QA/test paths to sdet.
            tco_found=none tco_err="" tco_body="" tco_text=""
            for tco_path in .github/CODEOWNERS CODEOWNERS docs/CODEOWNERS; do
                tco_out="" tco_rc=0
                tco_out=$(gh api "repos/$repo/contents/$tco_path?ref=$base_enc" 2>&1) || tco_rc=$?
                if [[ $tco_rc -eq 0 ]]; then
                    tco_found=$tco_path tco_body=$tco_out
                    break
                elif ! grep -Eqi '404|not found' <<<"$tco_out"; then
                    tco_err="could not read $tco_path of $repo@$base: $(printf '%s' "$tco_out" | head -n 1)"
                    break
                fi
            done
            if [[ -n $tco_err ]]; then
                report fail team-codeowners "$tco_err"
            elif [[ $tco_found == none ]]; then
                report fail team-codeowners "no CODEOWNERS file on $repo@$base; add .github/CODEOWNERS mapping protected paths to owner team and QA/test paths to sdet team"
            elif ! tco_text=$(jq -er 'select(.encoding == "base64") | .content | gsub("\\n"; "") | @base64d' <<<"$tco_body" 2>/dev/null); then
                report fail team-codeowners "cannot decode $tco_found of $repo@$base"
            else
                tco_handles_for_role() {
                    local r=$1 spec="" out="" u=""
                    spec=$(cfg ".team.roles.$r.team // empty")
                    if [[ -n $spec ]]; then
                        if [[ $spec == */* ]]; then out="@$spec"; else out="@$team_org/$spec"; fi
                    fi
                    while IFS= read -r u; do
                        [[ -n $u ]] || continue
                        out="${out:+$out }@$u"
                    done < <(cfg ".team.roles.$r.users[]? // empty")
                    printf '%s' "$out"
                }
                tco_matches_any() {
                    local owners_lc want_list w
                    owners_lc=" $(printf '%s' "$1" | tr '[:upper:]' '[:lower:]') "
                    want_list=$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')
                    for w in $want_list; do
                        [[ $owners_lc == *" $w "* ]] && return 0
                    done
                    return 1
                }
                tco_issues=()
                tco_owner_handles=$(tco_handles_for_role owner)
                if [[ -n $tco_owner_handles ]]; then
                    tco_prot=(.github/CODEOWNERS .github/workflows/codeo-probe.yml .codeo/config.json)
                    [[ ! -d "$CODEO_PROJECT_ROOT/.codeo/overlays" ]] || tco_prot+=(.codeo/overlays/codeo-probe.md)
                    [[ ! -d "$CODEO_PROJECT_ROOT/.devcontainer" ]] || tco_prot+=(.devcontainer/devcontainer.json)
                    [[ ! -f "$CODEO_PROJECT_ROOT/.claude/settings.json" ]] || tco_prot+=(.claude/settings.json)
                    tco_miss_owner=()
                    for tco_pf in "${tco_prot[@]}"; do
                        tco_got=$(codeowners_owners_for_file "$tco_pf" "$tco_text")
                        if ! tco_matches_any "$tco_got" "$tco_owner_handles"; then
                            tco_miss_owner+=("/$tco_pf")
                        fi
                    done
                    if [[ ${#tco_miss_owner[@]} -gt 0 ]]; then
                        tco_issues+=("protected path(s) not mapped to owner (${tco_owner_handles}): $(printf '%s, ' "${tco_miss_owner[@]}" | sed 's/, $//'); map them in $tco_found")
                    fi
                fi
                tco_sdet_handles=$(tco_handles_for_role sdet)
                if [[ -n $tco_sdet_handles ]]; then
                    tco_qa_probes=()
                    [[ ! -d "$CODEO_PROJECT_ROOT/tests/e2e" ]] || tco_qa_probes+=(tests/e2e/codeo-probe.spec)
                    [[ ! -d "$CODEO_PROJECT_ROOT/qa" ]] || tco_qa_probes+=(qa/codeo-probe.spec)
                    if [[ ${#tco_qa_probes[@]} -gt 0 ]]; then
                        tco_miss_qa=()
                        for tco_qf in "${tco_qa_probes[@]}"; do
                            tco_got=$(codeowners_owners_for_file "$tco_qf" "$tco_text")
                            if ! tco_matches_any "$tco_got" "$tco_sdet_handles"; then
                                tco_miss_qa+=("/${tco_qf%/codeo-probe.spec}/")
                            fi
                        done
                        if [[ ${#tco_miss_qa[@]} -gt 0 ]]; then
                            tco_issues+=("QA/test path(s) not mapped to sdet (${tco_sdet_handles}): $(printf '%s, ' "${tco_miss_qa[@]}" | sed 's/, $//'); add them to $tco_found")
                        fi
                    else
                        tco_got_e2e=$(codeowners_owners_for_file "tests/e2e/codeo-probe.spec" "$tco_text")
                        tco_got_qa=$(codeowners_owners_for_file "qa/codeo-probe.spec" "$tco_text")
                        if ! tco_matches_any "$tco_got_e2e" "$tco_sdet_handles" && ! tco_matches_any "$tco_got_qa" "$tco_sdet_handles"; then
                            tco_issues+=("CODEOWNERS maps no QA/test path (/tests/e2e/ or /qa/) to sdet (${tco_sdet_handles}); add '/tests/e2e/ ${tco_sdet_handles%% *}' or '/qa/ ${tco_sdet_handles%% *}' to $tco_found")
                        fi
                    fi
                fi
                if [[ ${#tco_issues[@]} -eq 0 ]]; then
                    report ok team-codeowners "$tco_found maps protected/config paths to ${tco_owner_handles:-configured owners}${tco_sdet_handles:+ and QA/test paths to $tco_sdet_handles}"
                else
                    tco_joined=$(printf '%s; ' "${tco_issues[@]}")
                    report fail team-codeowners "${tco_joined%; }"
                fi
            fi

            # 4. team-token-scopes: warn when a non-owner token carries overly broad scopes (workflow/workflows/admin:*).
            if [[ -z $response ]]; then
                report unverified team-token-scopes "cannot inspect token scopes without a working gh login"
            else
                ts_whoami="" ts_login="" ts_is_owner=0
                if ts_whoami=$(bash "$CODEO_PLUGIN_ROOT/scripts/authz.sh" whoami --json 2>/dev/null); then
                    ts_login=$(jq -r '.login // empty' <<<"$ts_whoami" 2>/dev/null || true)
                    if jq -e '(.roles // []) | index("owner") != null' >/dev/null 2>&1 <<<"$ts_whoami"; then
                        ts_is_owner=1
                    fi
                fi
                if [[ $ts_is_owner -eq 1 ]]; then
                    report ok team-token-scopes "caller ${ts_login:-owner} holds owner role; token scopes accepted"
                elif ! printf '%s\n' "$response" | grep -iq '^x-oauth-scopes:'; then
                    report unverified team-token-scopes "cannot inspect scopes for fine-grained/app token; ensure non-owner tokens omit Workflows and Administration permissions"
                else
                    ts_raw_scopes=$(printf '%s\n' "$response" | tr -d '\r' | grep -i '^x-oauth-scopes:' | head -n 1 | cut -d: -f2- || true)
                    ts_broad=()
                    IFS=',' read -r -a ts_arr <<<"$ts_raw_scopes"
                    for ts_s in ${ts_arr[@]+"${ts_arr[@]}"}; do
                        ts_s=$(printf '%s' "$ts_s" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')
                        [[ -n $ts_s ]] || continue
                        case "$ts_s" in
                            workflow | workflows | admin:* | delete_repo | site_admin)
                                ts_broad+=("$ts_s")
                                ;;
                        esac
                    done
                    if [[ ${#ts_broad[@]} -gt 0 ]]; then
                        ts_bcsv=$(printf '%s, ' "${ts_broad[@]}")
                        report unverified team-token-scopes "warning: non-owner (${ts_login:-caller}) token carries overly broad scope(s): ${ts_bcsv%, }; narrow scopes with 'gh auth refresh' or use a fine-grained PAT"
                    else
                        report ok team-token-scopes "non-owner (${ts_login:-caller}) token has no overly broad admin/workflow scopes"
                    fi
                fi
            fi
        fi
    fi
fi

if [[ $markdown -eq 1 ]]; then
    printf '%s\n' '| Check | Status | Detail |' '|---|---|---|'
    for i in "${!row_check[@]}"; do
        case ${row_status[i]} in
            ok) mark='✅' ;;
            unverified) mark='⚠️' ;;
            *) mark='❌' ;;
        esac
        printf '| %s | %s | %s |\n' "${row_check[i]}" "$mark" "$(codeo_md_cell "${row_detail[i]}")"
    done
fi

if ((failed == 0)); then
    ui_done_summary "$((SECONDS - doctor_t0))"
else
    ui_done_summary "$((SECONDS - doctor_t0))" "fix failed checks above and re-run /codeo:doctor"
fi

exit "$failed"
