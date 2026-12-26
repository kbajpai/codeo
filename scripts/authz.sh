#!/usr/bin/env bash
# GitHub-backed team RBAC helper (team.roles & team.guards).
# Reads .codeo/config.json strictly from origin/<baseBranch> whenever an origin remote exists
# (never trusting unmerged feature-branch edits to lower guards), resolves the caller's verified
# GitHub login, repository permission tier, and GitHub Org Team membership (or personal-repo
# users[] fallback), and fails closed on unauthorized actions or unreadable GitHub answers.
# When .team is absent from the trusted config, every check exits 0 immediately without calling gh.
#
#   authz.sh whoami [--json] [--no-cache]
#   authz.sh check skill <name> [--json] [--no-cache]
#   authz.sh check board-ready [--json] [--no-cache]
#   authz.sh check board-set <status> [--json] [--no-cache]
#   authz.sh check lease <resource> [--json] [--no-cache]
#   authz.sh check release [--json] [--no-cache]
#   authz.sh check git-push [--json] [--no-cache]
#   authz.sh qa-signoff <pr-number> [--no-cache]
#   authz.sh validate-config [<config-file>]
#   authz.sh audit <kind> <issue-number> <actor> <detail> <reason>
#
# Portable to Bash 3.2+ and BSD/macOS tools (no namerefs, associative arrays, or GNU-only flags).
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib/env.sh
source "$script_dir/../lib/env.sh"
# shellcheck source=../lib/identity.sh
source "$script_dir/../lib/identity.sh"

die() {
    echo "authz: $*" >&2
    exit 1
}

lc() {
    printf '%s' "$1" | tr '[:upper:]' '[:lower:]'
}

join_csv() {
    local out="" item
    for item in "$@"; do
        [[ -n $item ]] || continue
        out="${out:+$out, }$item"
    done
    printf '%s' "$out"
}

word_in_list() {
    local needle=$1 list=$2
    [[ " $list " == *" $needle "* ]]
}

# min_perm_ok <role> <perm>: returns 0 when GitHub repository permission <perm> satisfies <role>.
min_perm_ok() {
    local role=$1 perm
    perm=$(lc "${2:-none}")
    case "$perm" in
        push) perm="write" ;;
        pull) perm="read" ;;
    esac
    case "$role" in
        owner)
            [[ $perm == admin ]]
            ;;
        sde | sdet)
            [[ $perm == write || $perm == maintain || $perm == admin ]]
            ;;
        stakeholder)
            [[ $perm == read || $perm == triage || $perm == write || $perm == maintain || $perm == admin ]]
            ;;
        *)
            return 1
            ;;
    esac
}

# validate_team_json <json-string>:
# Validates the .team block of a config JSON object.
# Exit 2 (empty stdout) when .team is absent or null.
# Exit 0 (concise summary on stdout) when valid.
# Exit 1 (error reason on stdout) when invalid.
validate_team_json() {
    local json=$1
    if ! jq -e 'type == "object"' >/dev/null 2>&1 <<<"$json"; then
        printf 'config is not a JSON object\n'
        return 1
    fi
    if ! jq -e 'has("team") and .team != null' >/dev/null 2>&1 <<<"$json"; then
        return 2
    fi
    local err
    if ! err=$(jq -er '
        def valid_slug: type == "string" and test("^[A-Za-z0-9._-]+$") and . != "." and . != "..";
        def valid_team_slug: type == "string" and test("^([A-Za-z0-9._-]+/)?[A-Za-z0-9._-]+$") and (contains("..") | not);
        def valid_login: type == "string" and test("^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?$");
        def valid_role: type == "string" and (. == "owner" or . == "sde" or . == "sdet" or . == "stakeholder");
        .team as $t
        | if ($t | type) != "object" then error("team must be a JSON object") else . end
        | if ($t | has("org")) and $t.org != null and ($t.org | valid_slug | not) then
            error("team.org must be a valid GitHub organization slug")
          else . end
        | if ($t | has("roles") | not) or ($t.roles | type) != "object" or (($t.roles | keys | length) == 0) then
            error("team.roles must be a non-empty object mapping owner/sde/sdet/stakeholder")
          else . end
        | (($t.roles | keys) - ["owner","sde","sdet","stakeholder"]) as $bad_roles
        | if ($bad_roles | length) > 0 then
            error("team.roles has unknown role(s): " + ($bad_roles | join(", ")))
          else . end
        | ($t.org // "") as $org
        | reduce ($t.roles | to_entries[]) as $e (.;
            ($e.key) as $rk | ($e.value) as $rv
            | if ($rv | type) != "object" then error("team.roles." + $rk + " must be an object") else . end
            | (($rv | keys) - ["team","users"]) as $bad_sub
            | if ($bad_sub | length) > 0 then
                error("team.roles." + $rk + " has unknown key(s): " + ($bad_sub | join(", ")))
              else . end
            | if ($rv | has("team")) and $rv.team != null then
                if ($rv.team | valid_team_slug | not) then
                  error("team.roles." + $rk + ".team must be a valid GitHub team slug")
                elif (($rv.team | contains("/")) | not) and ($org == "") then
                  error("team.roles." + $rk + ".team requires team.org (or org/slug format)")
                else . end
              else . end
            | if ($rv | has("users")) and $rv.users != null then
                if ($rv.users | type) != "array" or ([ $rv.users[] | valid_login ] | all | not) then
                  error("team.roles." + $rk + ".users must be an array of valid GitHub logins")
                else . end
              else . end
            | if ((($rv.team // "") == "") and ((($rv.users // []) | length) == 0)) then
                error("team.roles." + $rk + " must set team or a non-empty users list")
              else . end
          )
        | if ($t | has("guards")) and $t.guards != null then
            ($t.guards) as $g
            | if ($g | type) != "object" then error("team.guards must be an object") else . end
            | (($g | keys) - ["readyApprovers","releaseApprovers","qaSignoffRoles","envLeases"]) as $bad_g
            | if ($bad_g | length) > 0 then
                error("team.guards has unknown key(s): " + ($bad_g | join(", ")))
              else . end
            | if ($g | has("readyApprovers")) and $g.readyApprovers != null then
                if ($g.readyApprovers | type) != "array" or ($g.readyApprovers | length) == 0 or ([ $g.readyApprovers[] | valid_role ] | all | not) then
                  error("team.guards.readyApprovers must be a non-empty array of valid roles")
                else . end
              else . end
            | if ($g | has("releaseApprovers")) and $g.releaseApprovers != null then
                if ($g.releaseApprovers | type) != "array" or ($g.releaseApprovers | length) == 0 or ([ $g.releaseApprovers[] | valid_role ] | all | not) then
                  error("team.guards.releaseApprovers must be a non-empty array of valid roles")
                else . end
              else . end
            | if ($g | has("qaSignoffRoles")) and $g.qaSignoffRoles != null then
                if ($g.qaSignoffRoles | type) != "array" or ([ $g.qaSignoffRoles[] | valid_role ] | all | not) then
                  error("team.guards.qaSignoffRoles must be an array of valid roles")
                else . end
              else . end
            | if ($g | has("envLeases")) and $g.envLeases != null then
                if ($g.envLeases | type) != "object" then
                  error("team.guards.envLeases must be an object mapping resource names to role arrays")
                else
                  reduce ($g.envLeases | to_entries[]) as $le (.;
                    if ($le.key | length) == 0 or ($le.value | type) != "array" or ($le.value | length) == 0 or ([ $le.value[] | valid_role ] | all | not) then
                      error("team.guards.envLeases." + $le.key + " must be a non-empty array of valid roles")
                    else . end
                  )
                end
              else . end
          else . end
        | ($t.roles | keys | sort | join(",")) as $rlist
        | ([ $t.roles[] | select((.users // []) | length > 0) ] | length) as $users_n
        | if ($org != "") then
            "org=" + $org + ", roles=" + $rlist + (if $users_n > 0 then " (users[] fallback configured)" else "" end)
          else
            "roles=" + $rlist + " (personal-repo users[] fallback)"
          end
    ' <<<"$json" 2>&1); then
        err=$(printf '%s\n' "${err%%$'\n'*}" | sed -E 's/^jq: error \([^)]*\): //')
        printf '%s\n' "$err"
        return 1
    fi
    printf '%s\n' "$err"
    return 0
}

AUTHZ_CFG_JSON=""
AUTHZ_REPO_OWNER=""
AUTHZ_REPO_NAME=""
AUTHZ_BASE_BRANCH=""
AUTHZ_CFG_SOURCE=""
AUTHZ_HAS_TEAM=0
AUTHZ_TEAM_ORG=""

# load_trusted_config: loads .codeo/config.json strictly from origin/<baseBranch> when an origin
# remote exists (failing closed if unreadable), else from the local working tree when there is no
# origin remote. Sets AUTHZ_* globals.
load_trusted_config() {
    [[ -n ${CODEO_PROJECT_ROOT:-} ]] || die "not inside a git repository"
    local base_branch="" cfg_json="" local_cfg="$CODEO_STATE_DIR/config.json"

    if git -C "$CODEO_PROJECT_ROOT" remote get-url origin >/dev/null 2>&1; then
        base_branch=$(git -C "$CODEO_PROJECT_ROOT" symbolic-ref -q refs/remotes/origin/HEAD 2>/dev/null || true)
        base_branch=${base_branch#refs/remotes/origin/}
        if [[ -z $base_branch && -f $local_cfg ]]; then
            base_branch=$(jq -r '.baseBranch // empty' "$local_cfg" 2>/dev/null || true)
        fi
        [[ -n $base_branch && $base_branch != -* && $base_branch != *..* && ! $base_branch =~ [[:space:]] ]] ||
            die "cannot determine baseBranch to read trusted origin/<baseBranch>:.codeo/config.json"
        if ! git -C "$CODEO_PROJECT_ROOT" rev-parse -q --verify "refs/remotes/origin/$base_branch" >/dev/null 2>&1; then
            GIT_TERMINAL_PROMPT=0 git -C "$CODEO_PROJECT_ROOT" fetch -q origin "$base_branch" 2>/dev/null || true
        fi
        if ! cfg_json=$(git -C "$CODEO_PROJECT_ROOT" show "origin/$base_branch:.codeo/config.json" 2>/dev/null); then
            die "cannot read origin/$base_branch:.codeo/config.json; refusing to trust local team config"
        fi
        jq -e 'type == "object"' >/dev/null 2>&1 <<<"$cfg_json" ||
            die "origin/$base_branch:.codeo/config.json is not valid JSON"
        AUTHZ_CFG_SOURCE=origin
    else
        [[ -f $local_cfg ]] || die "config.json not found at $local_cfg"
        cfg_json=$(cat "$local_cfg")
        jq -e 'type == "object"' >/dev/null 2>&1 <<<"$cfg_json" ||
            die "config.json: invalid JSON in $local_cfg"
        AUTHZ_CFG_SOURCE=local
    fi

    AUTHZ_CFG_JSON=$cfg_json
    AUTHZ_REPO_OWNER=$(jq -r '.repo.owner // empty' <<<"$cfg_json")
    AUTHZ_REPO_NAME=$(jq -r '.repo.name // empty' <<<"$cfg_json")
    AUTHZ_BASE_BRANCH=$(jq -r '.baseBranch // empty' <<<"$cfg_json")
    codeo_valid_slug "$AUTHZ_REPO_OWNER" || die "config.json: invalid repo.owner: ${AUTHZ_REPO_OWNER:-missing}"
    codeo_valid_slug "$AUTHZ_REPO_NAME" || die "config.json: invalid repo.name: ${AUTHZ_REPO_NAME:-missing}"
    [[ -n $AUTHZ_BASE_BRANCH ]] || die "config.json: missing .baseBranch"

    local vrc=0 vout=""
    vout=$(validate_team_json "$cfg_json") || vrc=$?
    case $vrc in
        2)
            AUTHZ_HAS_TEAM=0
            return 0
            ;;
        0)
            AUTHZ_HAS_TEAM=1
            AUTHZ_TEAM_ORG=$(jq -r '.team.org // empty' <<<"$cfg_json")
            return 0
            ;;
        *)
            die "invalid team configuration on $AUTHZ_CFG_SOURCE: $vout"
            ;;
    esac
}

# resolve_verified_caller: sets AUTHZ_CALLER_LOGIN from codeo_whoami; refuses unverified logins.
AUTHZ_CALLER_LOGIN=""
resolve_verified_caller() {
    local row login type
    row=$(codeo_whoami) || exit 1
    login=${row%%$'\t'*}
    type=${row#*$'\t'}
    if [[ $type != User ]]; then
        die "$login is not verified ($type) — a verified GitHub login (gh api user) is required when team RBAC is configured"
    fi
    [[ -n $login ]] || die "could not resolve verified GitHub login"
    AUTHZ_CALLER_LOGIN=$login
}

# check_team_membership <org> <team-slug> <login>:
# Returns 0 if active member, 1 if confirmed not a member (HTTP 404), exits 1 (fail closed) on API error.
check_team_membership() {
    local org=$1 slug=$2 login=$3 out="" rc=0 state=""
    out=$(gh api "orgs/$org/teams/$slug/memberships/$login" 2>&1) || rc=$?
    if ((rc == 0)); then
        state=$(jq -r '.state // empty' <<<"$out" 2>/dev/null || true)
        [[ $state == active ]] && return 0
        return 1
    fi
    local low
    low=$(lc "$out")
    if [[ $low == *"404"* || $low == *"not found"* ]]; then
        return 1
    fi
    if [[ $low == *"403"* || $low == *"read:org"* || $low == *"scope"* || $low == *"resource not accessible"* ]]; then
        die "cannot verify GitHub team membership for $login in $org/$slug (HTTP 403 / missing scope — run 'gh auth refresh -s read:org')"
    fi
    die "cannot verify GitHub team membership for $login in $org/$slug: $(printf '%s' "$out" | head -n 1)"
}

AUTHZ_USER_PERM=""
AUTHZ_USER_ROLES=""
AUTHZ_ROLE_DEMOTED=""

# resolve_user_roles <login> <no-cache 0|1>:
# Populates AUTHZ_USER_PERM, AUTHZ_USER_ROLES (space-separated), and AUTHZ_ROLE_DEMOTED.
resolve_user_roles() {
    local login=$1 no_cache=${2:-0}
    local login_lc ttl git_dir cache_dir cache_key cache_file now cached_ts
    AUTHZ_USER_PERM=""
    AUTHZ_USER_ROLES=""
    AUTHZ_ROLE_DEMOTED=""

    login_lc=$(lc "$login")
    ttl=${CODEO_AUTHZ_CACHE_TTL:-60}
    [[ $ttl =~ ^[0-9]+$ ]] || ttl=60

    git_dir=$(git -C "$CODEO_PROJECT_ROOT" rev-parse --git-dir 2>/dev/null || true)
    cache_dir=""
    cache_file=""
    if [[ -n $git_dir ]]; then
        [[ $git_dir == /* ]] || git_dir="$CODEO_PROJECT_ROOT/$git_dir"
        cache_dir="$git_dir/codeo-authz-cache"
        cache_key=$(printf '%s\n%s/%s\n%s\n' "$login_lc" "$AUTHZ_REPO_OWNER" "$AUTHZ_REPO_NAME" "$AUTHZ_CFG_JSON" | git -C "$CODEO_PROJECT_ROOT" hash-object --stdin)
        cache_file="$cache_dir/$cache_key.json"
    fi

    now=$(date -u +%s)
    if ((no_cache == 0 && ttl > 0)) && [[ -n $cache_file && -r $cache_file ]]; then
        cached_ts=$(jq -r '.ts // 0' "$cache_file" 2>/dev/null || echo 0)
        if [[ $cached_ts =~ ^[0-9]+$ ]] && ((now >= cached_ts && now - cached_ts <= ttl)); then
            AUTHZ_USER_PERM=$(jq -r '.permission // empty' "$cache_file" 2>/dev/null || true)
            AUTHZ_USER_ROLES=$(jq -r '(.roles // []) | join(" ")' "$cache_file" 2>/dev/null || true)
            AUTHZ_ROLE_DEMOTED=$(jq -r '.demoted // empty' "$cache_file" 2>/dev/null || true)
            if [[ -n $AUTHZ_USER_PERM ]]; then
                return 0
            fi
        fi
    fi

    # 1. Resolve real GitHub repository permission tier.
    local perm_out="" perm_rc=0 perm=""
    perm_out=$(gh api "repos/$AUTHZ_REPO_OWNER/$AUTHZ_REPO_NAME/collaborators/$login/permission" 2>&1) || perm_rc=$?
    if ((perm_rc != 0)); then
        die "cannot verify repository permission for $login on $AUTHZ_REPO_OWNER/$AUTHZ_REPO_NAME: $(printf '%s' "$perm_out" | head -n 1)"
    fi
    perm=$(jq -r '.permission // empty' <<<"$perm_out" 2>/dev/null || true)
    perm=$(lc "$perm")
    case "$perm" in
        push) perm="write" ;;
        pull) perm="read" ;;
    esac
    case "$perm" in
        admin | maintain | write | triage | read | none) ;;
        *) die "unexpected repository permission '${perm:-empty}' for $login on $AUTHZ_REPO_OWNER/$AUTHZ_REPO_NAME" ;;
    esac
    AUTHZ_USER_PERM=$perm

    # 2. Check each configured role (owner, sde, sdet, stakeholder).
    local role t_spec t_org t_slug is_member roles_list="" demoted_list=""
    for role in owner sde sdet stakeholder; do
        jq -e --arg r "$role" '.team.roles | has($r) and .[$r] != null' >/dev/null 2>&1 <<<"$AUTHZ_CFG_JSON" || continue
        is_member=0
        t_spec=$(jq -r --arg r "$role" '.team.roles[$r].team // empty' <<<"$AUTHZ_CFG_JSON")
        if [[ -n $t_spec ]]; then
            if [[ $t_spec == */* ]]; then
                t_org=${t_spec%%/*}
                t_slug=${t_spec#*/}
            else
                t_org=$AUTHZ_TEAM_ORG
                t_slug=$t_spec
            fi
            [[ -n $t_org ]] || die "team.org is required for team.roles.$role.team ($t_spec)"
            if check_team_membership "$t_org" "$t_slug" "$login"; then
                is_member=1
            fi
        fi
        if ((is_member == 0)); then
            if jq -e --arg r "$role" --arg u "$login_lc" \
                '(.team.roles[$r].users // []) | map(ascii_downcase) | index($u) != null' \
                >/dev/null 2>&1 <<<"$AUTHZ_CFG_JSON"; then
                is_member=1
            fi
        fi
        if ((is_member == 1)); then
            if min_perm_ok "$role" "$perm"; then
                roles_list="${roles_list:+$roles_list }$role"
            else
                demoted_list="${demoted_list:+$demoted_list; }member of $role but repo permission '$perm' is insufficient"
            fi
        fi
    done

    AUTHZ_USER_ROLES=$roles_list
    AUTHZ_ROLE_DEMOTED=$demoted_list

    if ((ttl > 0)) && [[ -n $cache_dir && -n $cache_file ]]; then
        (
            umask 077
            mkdir -p "$cache_dir"
            local tmp_c roles_json
            tmp_c=$(mktemp "$cache_dir/.tmp.XXXXXX")
            roles_json=$(jq -nc --arg r "$AUTHZ_USER_ROLES" '$r | split(" ") | map(select(length > 0))')
            jq -nc --argjson ts "$now" --arg login "$login" --arg perm "$AUTHZ_USER_PERM" \
                --argjson roles "$roles_json" --arg demoted "$AUTHZ_ROLE_DEMOTED" \
                '{ts:$ts,login:$login,permission:$perm,roles:$roles,demoted:$demoted}' >"$tmp_c"
            mv -f "$tmp_c" "$cache_file"
        ) 2>/dev/null || true
    fi
}

# guard_roles_for_key <jq-array-filter> <default-space-list>: prints space-separated allowed roles.
guard_roles_for_key() {
    local filter=$1 def=$2 got=""
    got=$(jq -r "$filter // empty | if type == \"array\" and length > 0 then join(\" \") else empty end" <<<"$AUTHZ_CFG_JSON" 2>/dev/null || true)
    if [[ -n $got ]]; then
        printf '%s' "$got"
    else
        printf '%s' "$def"
    fi
}

# lease_allowed_roles <resource>: prints space-separated allowed roles for <resource>.
lease_allowed_roles() {
    local res=$1 prefix="" got=""
    got=$(jq -r --arg r "$res" '.team.guards.envLeases[$r] // empty | if type == "array" and length > 0 then join(" ") else empty end' <<<"$AUTHZ_CFG_JSON" 2>/dev/null || true)
    if [[ -n $got ]]; then
        printf '%s' "$got"
        return 0
    fi
    if [[ $res == *:* ]]; then
        prefix=${res%%:*}
        got=$(jq -r --arg r "$prefix" '.team.guards.envLeases[$r] // empty | if type == "array" and length > 0 then join(" ") else empty end' <<<"$AUTHZ_CFG_JSON" 2>/dev/null || true)
        if [[ -n $got ]]; then
            printf '%s' "$got"
            return 0
        fi
    fi
    got=$(jq -r '.team.guards.envLeases["*"] // empty | if type == "array" and length > 0 then join(" ") else empty end' <<<"$AUTHZ_CFG_JSON" 2>/dev/null || true)
    if [[ -n $got ]]; then
        printf '%s' "$got"
        return 0
    fi
    printf 'owner sde sdet'
}

# classify_board_status <status>: prints ready, backlog, or other based on trusted board.statuses.
classify_board_status() {
    local want=$1 ready_name backlog_name
    case "$want" in
        ready) echo ready; return 0 ;;
        backlog) echo backlog; return 0 ;;
        inProgress | inReview | done) echo other; return 0 ;;
    esac
    ready_name=$(jq -r '.board.statuses.ready // "Ready"' <<<"$AUTHZ_CFG_JSON" 2>/dev/null || echo Ready)
    backlog_name=$(jq -r '.board.statuses.backlog // "Backlog"' <<<"$AUTHZ_CFG_JSON" 2>/dev/null || echo Backlog)
    if [[ $want == "$ready_name" ]]; then
        echo ready
    elif [[ $want == "$backlog_name" ]]; then
        echo backlog
    else
        echo other
    fi
}

cmd_whoami() {
    local json_out=0 no_cache=0
    while (($# > 0)); do
        case $1 in
            --json) json_out=1; shift ;;
            --no-cache) no_cache=1; shift ;;
            *) die "usage: authz.sh whoami [--json] [--no-cache]" ;;
        esac
    done

    load_trusted_config
    if ((AUTHZ_HAS_TEAM == 0)); then
        if ((json_out)); then
            jq -nc '{configured:false,login:null,permission:null,roles:[]}'
        else
            echo "authz: unconfigured (no team block in .codeo/config.json)"
        fi
        return 0
    fi

    resolve_verified_caller
    resolve_user_roles "$AUTHZ_CALLER_LOGIN" "$no_cache"

    if ((json_out)); then
        local roles_json
        roles_json=$(jq -nc --arg r "$AUTHZ_USER_ROLES" '$r | split(" ") | map(select(length > 0))')
        jq -nc --arg login "$AUTHZ_CALLER_LOGIN" --arg perm "$AUTHZ_USER_PERM" \
            --argjson roles "$roles_json" --arg src "$AUTHZ_CFG_SOURCE" \
            --arg demoted "$AUTHZ_ROLE_DEMOTED" \
            '{configured:true,source:$src,login:$login,permission:$perm,roles:$roles,demoted:(if $demoted == "" then null else $demoted end)}'
    else
        local rcsv="none"
        if [[ -n $AUTHZ_USER_ROLES ]]; then
            # shellcheck disable=SC2086
            rcsv=$(join_csv $AUTHZ_USER_ROLES)
        fi
        printf 'authz: %s (roles: %s; permission: %s; config: %s)%s\n' \
            "$AUTHZ_CALLER_LOGIN" "$rcsv" "$AUTHZ_USER_PERM" "$AUTHZ_CFG_SOURCE" \
            "${AUTHZ_ROLE_DEMOTED:+ [note: $AUTHZ_ROLE_DEMOTED]}"
    fi
}

cmd_check() {
    local json_out=0 no_cache=0
    local -a pos=()
    while (($# > 0)); do
        case $1 in
            --json) json_out=1; shift ;;
            --no-cache) no_cache=1; shift ;;
            -*) die "unknown option: $1" ;;
            *) pos+=("$1"); shift ;;
        esac
    done
    ((${#pos[@]} >= 1)) || die "usage: authz.sh check <skill|board-ready|board-set|lease|release|git-push> [target] [--json] [--no-cache]"
    local action=${pos[0]} target=${pos[1]:-}

    load_trusted_config
    if ((AUTHZ_HAS_TEAM == 0)); then
        if ((json_out)); then
            jq -nc --arg a "$action" --arg t "$target" '{configured:false,allowed:true,action:$a,target:(if $t == "" then null else $t end)}'
        fi
        return 0
    fi

    local allowed_roles=""
    case "$action" in
        skill)
            [[ -n $target ]] || die "usage: authz.sh check skill <name>"
            case "$target" in
                init | plan | implement | qc | close | cleanup | docs)
                    allowed_roles="owner sde sdet"
                    ;;
                setup)
                    allowed_roles="owner"
                    ;;
                release)
                    allowed_roles=$(guard_roles_for_key '.team.guards.releaseApprovers' 'owner')
                    ;;
                issue | triage | doctor)
                    allowed_roles="owner sde sdet stakeholder"
                    ;;
                *)
                    die "unknown skill '$target'"
                    ;;
            esac
            ;;
        board-ready)
            allowed_roles=$(guard_roles_for_key '.team.guards.readyApprovers' 'owner')
            ;;
        board-set)
            [[ -n $target ]] || die "usage: authz.sh check board-set <status>"
            case "$(classify_board_status "$target")" in
                ready)
                    allowed_roles=$(guard_roles_for_key '.team.guards.readyApprovers' 'owner')
                    ;;
                backlog)
                    allowed_roles="owner sde sdet stakeholder"
                    ;;
                *)
                    allowed_roles="owner sde sdet"
                    ;;
            esac
            ;;
        lease)
            [[ -n $target ]] || die "usage: authz.sh check lease <resource>"
            allowed_roles=$(lease_allowed_roles "$target")
            ;;
        release)
            allowed_roles=$(guard_roles_for_key '.team.guards.releaseApprovers' 'owner')
            ;;
        git-push)
            allowed_roles="owner sde sdet"
            ;;
        *)
            die "unknown check action '$action' (expected skill, board-ready, board-set, lease, release, or git-push)"
            ;;
    esac

    resolve_verified_caller
    resolve_user_roles "$AUTHZ_CALLER_LOGIN" "$no_cache"

    local ok=0 r
    for r in $AUTHZ_USER_ROLES; do
        if word_in_list "$r" "$allowed_roles"; then
            ok=1
            break
        fi
    done

    local rcsv="none" acsv=""
    if [[ -n $AUTHZ_USER_ROLES ]]; then
        # shellcheck disable=SC2086
        rcsv=$(join_csv $AUTHZ_USER_ROLES)
    fi
    # shellcheck disable=SC2086
    acsv=$(join_csv $allowed_roles)

    if ((json_out)); then
        local roles_json req_json
        roles_json=$(jq -nc --arg r "$AUTHZ_USER_ROLES" '$r | split(" ") | map(select(length > 0))')
        req_json=$(jq -nc --arg r "$allowed_roles" '$r | split(" ") | map(select(length > 0))')
        jq -nc --argjson ok "$( ((ok)) && echo true || echo false )" \
            --arg a "$action" --arg t "$target" --arg login "$AUTHZ_CALLER_LOGIN" \
            --arg perm "$AUTHZ_USER_PERM" --argjson roles "$roles_json" --argjson req "$req_json" \
            '{configured:true,allowed:$ok,action:$a,target:(if $t == "" then null else $t end),login:$login,permission:$perm,roles:$roles,required:$req}'
    fi

    if ((ok == 1)); then
        return 0
    fi
    echo "authz: denied $action${target:+ $target} for $AUTHZ_CALLER_LOGIN (roles: $rcsv; permission: $AUTHZ_USER_PERM) — requires one of: $acsv${AUTHZ_ROLE_DEMOTED:+ ($AUTHZ_ROLE_DEMOTED)}" >&2
    return 1
}

cmd_qa_signoff() {
    local no_cache=0 pr_num=""
    while (($# > 0)); do
        case $1 in
            --no-cache) no_cache=1; shift ;;
            -*) die "unknown option: $1" ;;
            *)
                [[ -z $pr_num ]] || die "usage: authz.sh qa-signoff <pr-number> [--no-cache]"
                pr_num=${1#\#}
                shift
                ;;
        esac
    done
    [[ $pr_num =~ ^[0-9]+$ ]] || die "usage: authz.sh qa-signoff <pr-number> [--no-cache]"

    load_trusted_config
    if ((AUTHZ_HAS_TEAM == 0)); then
        return 0
    fi

    local qa_roles=""
    qa_roles=$(jq -r '.team.guards.qaSignoffRoles // [] | join(" ")' <<<"$AUTHZ_CFG_JSON" 2>/dev/null || true)
    if [[ -z $qa_roles ]]; then
        return 0
    fi

    local repo="$AUTHZ_REPO_OWNER/$AUTHZ_REPO_NAME"
    local head_sha="" reviews_raw=""
    head_sha=$(gh api "repos/$repo/pulls/$pr_num" -q '.head.sha // empty' 2>/dev/null) ||
        die "cannot read PR #$pr_num metadata from $repo for QA sign-off"
    reviews_raw=$(gh api --paginate "repos/$repo/pulls/$pr_num/reviews" 2>/dev/null) ||
        die "cannot read PR #$pr_num reviews from $repo for QA sign-off"

    local approvers=""
    approvers=$(jq -rs --arg sha "$head_sha" '
        add // []
        | map(select((.state == "APPROVED" or .state == "CHANGES_REQUESTED" or .state == "DISMISSED") and (.user.login // "") != ""))
        | group_by(.user.login | ascii_downcase)
        | map(sort_by(.submitted_at // "") | last)
        | map(select(.state == "APPROVED" and ($sha == "" or (.commit_id // "") == "" or .commit_id == $sha)))
        | .[].user.login
    ' <<<"$reviews_raw" 2>/dev/null) || die "could not parse PR #$pr_num reviews"

    local reviewer r matched_role=""
    while IFS= read -r reviewer; do
        [[ -n $reviewer ]] || continue
        resolve_user_roles "$reviewer" "$no_cache"
        for r in $AUTHZ_USER_ROLES; do
            if word_in_list "$r" "$qa_roles"; then
                matched_role=$r
                echo "authz: PR #$pr_num has QA sign-off from $reviewer (role: $matched_role)"
                return 0
            fi
        done
    done <<<"$approvers"

    local qcsv
    # shellcheck disable=SC2086
    qcsv=$(join_csv $qa_roles)
    echo "authz: PR #$pr_num lacks required QA sign-off from role(s): $qcsv (team.guards.qaSignoffRoles)" >&2
    return 1
}

cmd_validate_config() {
    local cfg_file=${1:-$CODEO_STATE_DIR/config.json}
    [[ -f $cfg_file ]] || { echo "config file not found: $cfg_file"; return 1; }
    local json
    json=$(cat "$cfg_file")
    validate_team_json "$json"
}

cmd_audit() {
    (($# == 5)) || die "usage: authz.sh audit <kind> <issue-number> <actor> <detail> <reason>"
    local kind=$1 issue=${2#\#} actor=$3 detail=$4 reason=$5
    [[ $issue =~ ^[0-9]+$ ]] || die "audit: invalid issue number '$issue'"

    local ts body_file rc=0
    ts=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    body_file=$(mktemp "${TMPDIR:-/tmp}/codeo-audit.XXXXXX")
    {
        printf '<!-- codeo-audit: %s -->\n' "$kind"
        printf '**codeo audit — %s**\n\n' "$kind"
        printf -- '- **Action:** `%s`\n' "$kind"
        printf -- '- **Issue:** #%s\n' "$issue"
        printf -- '- **Actor:** `%s`\n' "$actor"
        printf -- '- **Detail:** %s\n' "$detail"
        printf -- '- **Timestamp (UTC):** `%s`\n' "$ts"
        printf -- '- **Reason:** %s\n' "$reason"
    } >"$body_file"

    if ! bash "$CODEO_PLUGIN_ROOT/scripts/github.sh" issue comment "$issue" "$body_file" >/dev/null 2>&1; then
        rc=1
    fi
    rm -f "$body_file"
    return "$rc"
}

case "${1:-}" in
    whoami) shift; cmd_whoami "$@" ;;
    check) shift; cmd_check "$@" ;;
    qa-signoff) shift; cmd_qa_signoff "$@" ;;
    validate-config) shift; cmd_validate_config "$@" ;;
    audit) shift; cmd_audit "$@" ;;
    -h | --help)
        cat <<'HELP'
usage: authz.sh whoami [--json] [--no-cache]
       authz.sh check <skill|board-ready|board-set|lease|release|git-push> [target] [--json] [--no-cache]
       authz.sh qa-signoff <pr-number> [--no-cache]
       authz.sh validate-config [<config-file>]
       authz.sh audit <kind> <issue-number> <actor> <detail> <reason>
HELP
        ;;
    *)
        die "usage: authz.sh whoami | check <action> [target] | qa-signoff <pr> | validate-config [file] | audit <kind> <issue> <actor> <detail> <reason>"
        ;;
esac
