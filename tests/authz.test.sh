#!/usr/bin/env bash
# Exercises GitHub-backed team RBAC (team.roles & team.guards), scripts/authz.sh,
# board.sh readyApprovers gating, intake.sh envLeases + lease steal audit comments,
# lock.sh --override audit comments, release.sh releaseApprovers + qaSignoffRoles,
# and doctor.sh --team server-side drift verification. Runs completely offline with stub gh.
#
#   bash tests/authz.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per failure and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

unset CODEO_HOST_MODE CODEO_AGY_PLUGINS_DIR ANTIGRAVITY_AGENT ANTIGRAVITY_CONVERSATION_ID CLAUDE_CODE_REMOTE CODEO_GITHUB_LOGIN

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
authz="$plugin_root/scripts/authz.sh"
board="$plugin_root/scripts/board.sh"
intake="$plugin_root/scripts/intake.sh"
lock_sh="$plugin_root/scripts/lock.sh"
doctor="$plugin_root/scripts/doctor.sh"
release_sh="$plugin_root/scripts/release.sh"

scratch=$(mktemp -d "${TMPDIR:-/tmp}/codeo-authz-test.XXXXXX")
trap 'rm -rf "$scratch"' EXIT

export HOME="$scratch/home"
export XDG_CONFIG_HOME="$scratch/xdg"
export CODEO_DOCKERENV="$scratch/no-dockerenv"
export CODEO_CONTAINERENV="$scratch/no-containerenv"
export CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark"
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Authz Test"
export GIT_AUTHOR_EMAIL="authz@example.com"
export GIT_COMMITTER_NAME="Authz Test"
export GIT_COMMITTER_EMAIL="authz@example.com"
mkdir -p "$HOME" "$XDG_CONFIG_HOME"

failures=0
case_name=""
out=""
err=""
rc=0

fail() {
    printf 'FAIL %s: %s\n' "$case_name" "$1"
    failures=$((failures + 1))
}

assert_eq() {
    [[ "$3" == "$2" ]] || fail "$1: want [$2], got [$3]"
}

assert_contains() {
    [[ "$3" == *"$2"* ]] || fail "$1: want substring [$2] in [$3]"
}

assert_not_contains() {
    [[ "$3" != *"$2"* ]] || fail "$1: unexpected substring [$2] in [$3]"
}

run_cmd() {
    local so="$scratch/out" se="$scratch/err"
    rc=0
    "$@" >"$so" 2>"$se" || rc=$?
    out=$(cat "$so")
    err=$(cat "$se")
}

# Build a versatile stub `gh` driven by env vars:
#   GH_LOG                 file to append every invocation
#   GH_COMMENT_LOG         file to append POST issue comment bodies
#   GH_USER                login (default alice) or FAIL
#   GH_USER_TYPE           User (default) or Bot
#   GH_OAUTH_SCOPES        x-oauth-scopes header (default "repo, read:org, project") or UNSET
#   GH_PERMS               space-separated login=perm pairs (e.g. "alice=admin bob=write carol=write dave=triage")
#   GH_TEAMS               space-separated org/slug:user1,user2 pairs
#   GH_TEAM_FAIL           if non-empty, fail team membership lookup with this error message
#   GH_PR_HEAD_SHA         head sha for pulls/<N>
#   GH_PR_REVIEWS_JSON     JSON array for pulls/<N>/reviews
#   GH_ORG_2FA             true | false | null | FAIL
#   GH_TEAM_REPO_PERMS     space-separated org/slug=perm pairs (or 404)
#   GH_COLLABS_JSON        JSON array for repos/*/collaborators?affiliation=all
#   GH_CODEOWNERS_BODY     raw CODEOWNERS text (base64-encoded on the fly) or ABSENT
stub_bin="$scratch/bin"
mkdir -p "$stub_bin"
cat >"$stub_bin/gh" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
[[ -z ${GH_LOG:-} ]] || printf '%s\n' "$*" >>"$GH_LOG"

if [[ ${1:-} == auth && ${2:-} == status ]]; then
    exit 0
fi

if [[ ${1:-} == project ]]; then
    sub=${2:-}
    shift 2
    pjq=""
    while (($# > 0)); do
        case "$1" in
            --jq) pjq=$2; shift 2 ;;
            *) shift ;;
        esac
    done
    case "$sub" in
        view) pjson='{"id":"PVT_1","title":"Board"}' ;;
        field-list) pjson='{"fields":[{"id":"F_1","name":"Status","options":[{"id":"O_B","name":"Backlog"},{"id":"O_R","name":"Ready"},{"id":"O_IP","name":"In progress"},{"id":"O_IR","name":"In review"},{"id":"O_D","name":"Done"}]}]}' ;;
        item-add) pjson='{"id":"ITEM_9"}' ;;
        item-edit) exit 0 ;;
        *) exit 0 ;;
    esac
    if [[ -n $pjq ]]; then jq -r "$pjq" <<<"$pjson"; else printf '%s\n' "$pjson"; fi
    exit 0
fi

[[ ${1:-} == api ]] || { echo "gh-stub: unsupported command $*" >&2; exit 1; }
shift

include_hdr=0
method="GET"
query=""
body_file=""
path=""
while (($# > 0)); do
    case "$1" in
        -i | --include) include_hdr=1; shift ;;
        -X | --method) method=$2; shift 2 ;;
        -q | --jq) query=$2; shift 2 ;;
        -F | -f)
            if [[ $2 == body=@* ]]; then body_file=${2#body=@}; fi
            shift 2
            ;;
        --paginate | -H)
            if [[ $1 == -H ]]; then shift 2; else shift; fi
            ;;
        -*) shift ;;
        *) path=$1; shift ;;
    esac
done

emit() {
    local json=$1
    if ((include_hdr == 1)); then
        printf 'HTTP/2.0 200 OK\r\n'
        if [[ ${GH_OAUTH_SCOPES-repo, read:org, project} != UNSET ]]; then
            printf 'x-oauth-scopes: %s\r\n' "${GH_OAUTH_SCOPES-repo, read:org, project}"
        fi
        printf '\r\n'
        printf '%s\n' "$json"
    elif [[ -n $query ]]; then
        jq -rc "$query" <<<"$json"
    else
        printf '%s\n' "$json"
    fi
}

lookup_kv() {
    local needle=$1 pairs=$2 p k v
    for p in $pairs; do
        k=${p%%=*}
        v=${p#*=}
        if [[ $(printf '%s' "$k" | tr '[:upper:]' '[:lower:]') == "$(printf '%s' "$needle" | tr '[:upper:]' '[:lower:]')" ]]; then
            printf '%s' "$v"
            return 0
        fi
    done
    return 1
}

if [[ $path == graphql ]]; then
    printf '{"data":{"repository":{"issue":{"url":"https://github.com/acme/widgets/issues/42","projectItems":{"pageInfo":{"hasNextPage":false,"endCursor":null},"nodes":[{"id":"ITEM_1","project":{"number":2,"title":"Board","owner":{"login":"acme"}},"fieldValueByName":{"name":"Backlog"}}]}}}}}\n'
    exit 0
fi

case "$path" in
    user)
        [[ ${GH_USER:-alice} != FAIL ]] || { echo "gh: HTTP 401 Unauthorized" >&2; exit 1; }
        emit "$(jq -nc --arg l "${GH_USER:-alice}" --arg t "${GH_USER_TYPE:-User}" '{login:$l,id:101,type:$t,email:($l+"@example.com")}')"
        ;;
    user/emails)
        emit '[{"email":"authz@example.com","verified":true}]'
        ;;
    repos/*/*/collaborators/*/permission)
        u=${path%/permission}
        u=${u##*/}
        if perm=$(lookup_kv "$u" "${GH_PERMS:-alice=admin bob=write carol=write dave=triage}"); then
            emit "$(jq -nc --arg p "$perm" '{permission:$p}')"
        else
            emit '{"permission":"none"}'
        fi
        ;;
    repos/*/*/collaborators*)
        if [[ ${GH_COLLABS_JSON:-} == FAIL ]]; then
            echo "gh: HTTP 403 Forbidden" >&2; exit 1
        fi
        emit "${GH_COLLABS_JSON:-[]}"
        ;;
    orgs/*/teams/*/memberships/*)
        if [[ -n ${GH_TEAM_FAIL:-} ]]; then
            echo "$GH_TEAM_FAIL" >&2; exit 1
        fi
        rest=${path#orgs/}
        org=${rest%%/*}
        rest=${rest#*/teams/}
        slug=${rest%%/*}
        u=${rest##*/}
        u_lc=$(printf '%s' "$u" | tr '[:upper:]' '[:lower:]')
        found=0
        for entry in ${GH_TEAMS:-acme/owners:alice acme/sde:bob acme/sdet:carol acme/stakeholders:dave}; do
            ek=${entry%%:*}
            ev=${entry#*:}
            if [[ $ek == "$org/$slug" ]]; then
                IFS=',' read -r -a members <<<"$ev"
                for m in ${members[@]+"${members[@]}"}; do
                    if [[ $(printf '%s' "$m" | tr '[:upper:]' '[:lower:]') == "$u_lc" ]]; then
                        found=1
                        break 2
                    fi
                done
            fi
        done
        if ((found == 1)); then
            emit '{"state":"active","role":"member"}'
        else
            echo "gh: Not Found (HTTP 404)" >&2; exit 1
        fi
        ;;
    orgs/*/teams/*/members)
        rest=${path#orgs/}
        org=${rest%%/*}
        rest=${rest#*/teams/}
        slug=${rest%%/members}
        for entry in ${GH_TEAMS:-acme/owners:alice acme/sde:bob acme/sdet:carol acme/stakeholders:dave}; do
            ek=${entry%%:*}
            ev=${entry#*:}
            if [[ $ek == "$org/$slug" ]]; then
                jq -nc --arg m "$ev" '$m | split(",") | map(select(length>0) | {login:.})'
                exit 0
            fi
        done
        echo "gh: Not Found (HTTP 404)" >&2; exit 1
        ;;
    orgs/*/teams/*/repos/*/*)
        rest=${path#orgs/}
        org=${rest%%/*}
        rest=${rest#*/teams/}
        slug=${rest%%/repos/*}
        if tperm=$(lookup_kv "$org/$slug" "${GH_TEAM_REPO_PERMS:-acme/owners=admin acme/sde=write acme/sdet=write acme/stakeholders=triage}"); then
            if [[ $tperm == 404 ]]; then
                echo "gh: Not Found (HTTP 404)" >&2; exit 1
            fi
            emit "$(jq -nc --arg p "$tperm" '{role_name:$p,permissions:{admin:($p=="admin"),maintain:($p=="maintain" or $p=="admin"),push:($p=="write" or $p=="maintain" or $p=="admin"),triage:($p=="triage" or $p=="write" or $p=="maintain" or $p=="admin"),pull:($p!="none")}}')"
        else
            echo "gh: Not Found (HTTP 404)" >&2; exit 1
        fi
        ;;
    orgs/*)
        case "${GH_ORG_2FA:-true}" in
            true) emit '{"login":"acme","two_factor_requirement_enabled":true}' ;;
            false) emit '{"login":"acme","two_factor_requirement_enabled":false}' ;;
            null) emit '{"login":"acme"}' ;;
            *) echo "gh: HTTP 403 Forbidden" >&2; exit 1 ;;
        esac
        ;;
    repos/*/*/issues/*/comments)
        if [[ $method == POST ]]; then
            if [[ -n ${GH_COMMENT_LOG:-} && -n $body_file && -f $body_file ]]; then
                printf '=== %s ===\n' "$path" >>"$GH_COMMENT_LOG"
                cat "$body_file" >>"$GH_COMMENT_LOG"
                printf '\n' >>"$GH_COMMENT_LOG"
            fi
            emit '{"id":999}'
        else
            emit '[]'
        fi
        ;;
    repos/*/*/issues/*)
        emit '{"number":42,"title":"t","state":"open","closed_at":null,"html_url":"https://github.com/acme/widgets/issues/42","body":"","labels":[],"assignees":[{"login":"alice"},{"login":"bob"},{"login":"carol"}]}'
        ;;
    repos/*/*/pulls/*/reviews)
        emit "${GH_PR_REVIEWS_JSON:-[]}"
        ;;
    repos/*/*/pulls/*)
        emit "$(jq -nc --arg sha "${GH_PR_HEAD_SHA:-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa}" '{number:70,state:"open",head:{sha:$sha,ref:"release/v1.10.0"},base:{ref:"main"},html_url:"https://github.com/acme/widgets/pull/70"}')"
        ;;
    repos/*/*/pulls)
        emit "${GH_OPEN_PRS_JSON:-[]}"
        ;;
    repos/*/*/contents/.github/CODEOWNERS*)
        if [[ ${GH_CODEOWNERS_BODY:-} == ABSENT ]]; then
            echo "gh: Not Found (HTTP 404)" >&2; exit 1
        fi
        b64=$(printf '%s\n' "${GH_CODEOWNERS_BODY:-$'/.github/ @acme/owners\n/.codeo/config.json @acme/owners\n/tests/e2e/ @acme/sdet\n'}" | base64 | tr -d '\n')
        emit "$(jq -nc --arg c "$b64" '{encoding:"base64",content:$c}')"
        ;;
    repos/*/*/contents/*)
        echo "gh: Not Found (HTTP 404)" >&2; exit 1
        ;;
    repos/*/*/rules/branches/*)
        emit '[{"type":"required_status_checks","parameters":{"strict_required_status_checks_policy":true,"required_status_checks":[{"context":"tests","integration_id":15368},{"context":"qc-verdict","integration_id":15368}]}},{"type":"pull_request","parameters":{"required_approving_review_count":1,"require_code_owner_review":true,"dismiss_stale_reviews_on_push":true,"require_last_push_approval":true,"required_review_thread_resolution":true}},{"type":"non_fast_forward"},{"type":"deletion"}]'
        ;;
    repos/*/*/rulesets)
        emit '[]'
        ;;
    repos/*/*)
        emit '{"security_and_analysis":{"secret_scanning":{"status":"enabled"},"secret_scanning_push_protection":{"status":"enabled"}}}'
        ;;
    *)
        echo "gh-stub: unhandled $method $path" >&2
        exit 1
        ;;
esac
STUB
chmod +x "$stub_bin/gh"

team_cfg='{
  "schema": 1,
  "repo": { "owner": "acme", "name": "widgets" },
  "baseBranch": "main",
  "board": { "owner": "acme", "gateProject": 2, "projects": [2] },
  "resources": [
    { "name": "qa" },
    { "name": "staging" },
    { "name": "db" },
    { "name": "env", "parameterised": true }
  ],
  "team": {
    "org": "acme",
    "roles": {
      "owner": { "team": "owners" },
      "sde": { "team": "sde" },
      "sdet": { "team": "sdet" },
      "stakeholder": { "team": "stakeholders" }
    },
    "guards": {
      "readyApprovers": ["owner"],
      "releaseApprovers": ["owner"],
      "qaSignoffRoles": ["sdet"],
      "envLeases": {
        "qa": ["owner", "sdet"],
        "staging": ["owner", "sdet", "sde"],
        "env": ["owner", "sdet"]
      }
    }
  }
}'

no_team_cfg='{
  "schema": 1,
  "repo": { "owner": "acme", "name": "widgets" },
  "baseBranch": "main",
  "board": { "owner": "acme", "gateProject": 2, "projects": [2] },
  "resources": [{ "name": "qa" }]
}'

personal_cfg='{
  "schema": 1,
  "repo": { "owner": "alice", "name": "solo" },
  "baseBranch": "main",
  "team": {
    "roles": {
      "owner": { "users": ["alice"] },
      "sde": { "users": ["bob"] },
      "stakeholder": { "users": ["dave"] }
    },
    "guards": {
      "readyApprovers": ["owner"],
      "releaseApprovers": ["owner"]
    }
  }
}'

make_repo_with_origin() {
    local name=$1 cfg_json=$2
    local base_dir="$scratch/$name"
    local orig="$base_dir/origin.git"
    local wt="$base_dir/repo"
    rm -rf "$base_dir"
    mkdir -p "$orig"
    git init -q --bare "$orig"
    git -C "$orig" symbolic-ref HEAD refs/heads/main
    git init -q -b main "$wt"
    mkdir -p "$wt/.codeo"
    printf '%s\n' "$cfg_json" >"$wt/.codeo/config.json"
    printf 'active\nintake/\n' >"$wt/.codeo/.gitignore"
    git -C "$wt" add .codeo
    git -C "$wt" commit -q -m "seed config"
    git -C "$wt" remote add origin "$orig"
    git -C "$wt" push -q -u origin main
    git -C "$wt" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
    printf '%s' "$wt"
}

export PATH="$stub_bin:$PATH"

# 1. Backward compatibility: repo without team block passes all checks without calling gh.
case_name="backward_compat_no_team"
r=$(make_repo_with_origin "$case_name" "$no_team_cfg")
ghlog="$scratch/gh-noteam.log"
: >"$ghlog"
(cd "$r" && GH_LOG="$ghlog" run_cmd bash "$authz" whoami)
run_cmd bash -c "cd '$r' && GH_LOG='$ghlog' bash '$authz' whoami"
assert_eq "whoami rc" 0 "$rc"
assert_contains "whoami unconfigured" "unconfigured" "$out"
run_cmd bash -c "cd '$r' && GH_LOG='$ghlog' bash '$authz' check skill init"
assert_eq "check skill rc" 0 "$rc"
run_cmd bash -c "cd '$r' && GH_LOG='$ghlog' bash '$authz' check board-ready"
assert_eq "check board-ready rc" 0 "$rc"
run_cmd bash -c "cd '$r' && GH_LOG='$ghlog' bash '$authz' check lease qa"
assert_eq "check lease rc" 0 "$rc"
run_cmd bash -c "cd '$r' && GH_LOG='$ghlog' bash '$authz' check release"
assert_eq "check release rc" 0 "$rc"
run_cmd bash -c "cd '$r' && GH_LOG='$ghlog' bash '$authz' qa-signoff 70"
assert_eq "qa-signoff rc" 0 "$rc"
assert_eq "no gh calls without team" "" "$(cat "$ghlog")"

# 2. validate-config accepts valid configs and rejects malformed ones.
case_name="validate_config"
printf '%s\n' "$team_cfg" >"$scratch/valid.json"
run_cmd bash "$authz" validate-config "$scratch/valid.json"
assert_eq "valid org team rc" 0 "$rc"
assert_contains "valid summary" "org=acme" "$out"

printf '%s\n' "$personal_cfg" >"$scratch/personal.json"
run_cmd bash "$authz" validate-config "$scratch/personal.json"
assert_eq "valid personal rc" 0 "$rc"
assert_contains "personal summary" "personal-repo" "$out"

printf '{"schema":1,"team":{"roles":{"wizard":{"users":["alice"]}}}}\n' >"$scratch/bad1.json"
run_cmd bash "$authz" validate-config "$scratch/bad1.json"
assert_eq "unknown role rc" 1 "$rc"
assert_contains "unknown role msg" "unknown role" "$out"

printf '{"schema":1,"team":{"roles":{"owner":{"team":"owners"}}}}\n' >"$scratch/bad2.json"
run_cmd bash "$authz" validate-config "$scratch/bad2.json"
assert_eq "missing org rc" 1 "$rc"
assert_contains "missing org msg" "requires team.org" "$out"

printf '{"schema":1,"team":{"org":"acme","roles":{"owner":{"team":"owners"}},"guards":{"readyApprovers":[]}}}\n' >"$scratch/bad3.json"
run_cmd bash "$authz" validate-config "$scratch/bad3.json"
assert_eq "empty approvers rc" 1 "$rc"

# 3. Role resolution across all four roles + permission floor + non-member + API failure.
case_name="role_resolution_and_fail_closed"
r=$(make_repo_with_origin "$case_name" "$team_cfg")

run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=alice bash '$authz' whoami --json"
assert_eq "alice rc" 0 "$rc"
assert_eq "alice role" "owner" "$(jq -r '.roles | join(",")' <<<"$out")"
assert_eq "alice perm" "admin" "$(jq -r '.permission' <<<"$out")"

run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=bob bash '$authz' whoami --json"
assert_eq "bob rc" 0 "$rc"
assert_eq "bob role" "sde" "$(jq -r '.roles | join(",")' <<<"$out")"

run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=carol bash '$authz' whoami --json"
assert_eq "carol rc" 0 "$rc"
assert_eq "carol role" "sdet" "$(jq -r '.roles | join(",")' <<<"$out")"

run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=dave bash '$authz' whoami --json"
assert_eq "dave rc" 0 "$rc"
assert_eq "dave role" "stakeholder" "$(jq -r '.roles | join(",")' <<<"$out")"

# Owner team member with insufficient repo permission (read) is demoted and denied.
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=alice GH_PERMS='alice=read' bash '$authz' check release"
assert_eq "demoted owner denied" 1 "$rc"
assert_contains "demoted note" "insufficient" "$err"

# Outsider (no team membership) fails closed.
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=stranger GH_PERMS='stranger=write' bash '$authz' check skill init"
assert_eq "stranger denied" 1 "$rc"
assert_contains "stranger msg" "roles: none" "$err"

# API 403 on team lookup fails closed with read:org hint.
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=bob GH_TEAM_FAIL='gh: HTTP 403 Forbidden (read:org)' bash '$authz' check skill init"
assert_eq "api 403 fails closed" 1 "$rc"
assert_contains "read:org hint" "read:org" "$err"

# Unverified hosted-web login fails closed when team is configured.
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=FAIL CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=alice bash '$authz' check skill init"
assert_eq "unverified web fails closed" 1 "$rc"
assert_contains "unverified msg" "not verified" "$err"

# 4. Strict origin/<baseBranch> trust boundary: local edits cannot relax RBAC.
case_name="strict_origin_base_config"
r=$(make_repo_with_origin "$case_name" "$team_cfg")
git -C "$r" checkout -q -b feat/tamper
# Attempt to remove team block locally on feature branch.
printf '%s\n' "$no_team_cfg" >"$r/.codeo/config.json"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=dave bash '$authz' check skill init"
assert_eq "tampered local config ignored" 1 "$rc"
assert_contains "still denied" "denied skill init for dave" "$err"

# 5. Short-lived cache: avoids repeated team lookups for same login/config, invalidates on --no-cache or login switch.
case_name="per_session_cache"
r=$(make_repo_with_origin "$case_name" "$team_cfg")
ghlog="$scratch/gh-cache.log"
: >"$ghlog"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=60 GH_LOG='$ghlog' GH_USER=bob bash '$authz' check skill init"
assert_eq "first call rc" 0 "$rc"
first_calls=$(wc -l <"$ghlog" | tr -d ' ')
: >"$ghlog"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=60 GH_LOG='$ghlog' GH_USER=bob bash '$authz' check skill plan"
assert_eq "cached call rc" 0 "$rc"
cached_calls=$(wc -l <"$ghlog" | tr -d ' ')
[[ $cached_calls -lt $first_calls ]] || fail "expected cache hit fewer calls ($cached_calls vs $first_calls)"
assert_eq "only user lookup on cache hit" 1 "$cached_calls"
: >"$ghlog"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=60 GH_LOG='$ghlog' GH_USER=bob bash '$authz' check skill plan --no-cache"
assert_eq "no-cache rc" 0 "$rc"
nocache_calls=$(wc -l <"$ghlog" | tr -d ' ')
[[ $nocache_calls -eq $first_calls ]] || fail "expected --no-cache full calls ($nocache_calls vs $first_calls)"

# 6. Skill eligibility matrix.
case_name="skill_eligibility_matrix"
r=$(make_repo_with_origin "$case_name" "$team_cfg")
for sk in init plan implement qc close release cleanup docs setup; do
    run_cmd bash -c "cd '$r' && GH_USER=dave bash '$authz' check skill $sk"
    assert_eq "stakeholder denied $sk" 1 "$rc"
done
for sk in issue triage doctor; do
    run_cmd bash -c "cd '$r' && GH_USER=dave bash '$authz' check skill $sk"
    assert_eq "stakeholder allowed $sk" 0 "$rc"
done
for sk in init plan implement qc close triage issue; do
    run_cmd bash -c "cd '$r' && GH_USER=bob bash '$authz' check skill $sk"
    assert_eq "sde allowed $sk" 0 "$rc"
done
run_cmd bash -c "cd '$r' && GH_USER=bob bash '$authz' check skill release"
assert_eq "sde denied release" 1 "$rc"
run_cmd bash -c "cd '$r' && GH_USER=alice bash '$authz' check skill release"
assert_eq "owner allowed release" 0 "$rc"

# 7. Personal-repo users[] fallback still checks real repo permission.
case_name="personal_users_fallback"
r=$(make_repo_with_origin "$case_name" "$personal_cfg")
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=alice GH_PERMS='alice=admin' bash '$authz' check release"
assert_eq "personal owner allowed" 0 "$rc"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=bob GH_PERMS='bob=write' bash '$authz' check skill implement"
assert_eq "personal sde allowed" 0 "$rc"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=bob GH_PERMS='bob=write' bash '$authz' check board-ready"
assert_eq "personal sde denied ready" 1 "$rc"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=dave GH_PERMS='dave=read' bash '$authz' check skill init"
assert_eq "personal stakeholder denied init" 1 "$rc"

# 8. board.sh set <N> ready gated by readyApprovers.
case_name="board_ready_guard"
r=$(make_repo_with_origin "$case_name" "$team_cfg")
ghlog="$scratch/gh-board.log"
: >"$ghlog"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_LOG='$ghlog' GH_USER=bob bash '$board' set 42 ready"
assert_eq "sde refused board ready" 1 "$rc"
assert_contains "sde board ready err" "denied board-set ready for bob" "$err"
assert_not_contains "no graphql on refusal" "graphql" "$(cat "$ghlog")"

run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=dave bash '$board' set 42 Ready"
assert_eq "stakeholder refused Ready literal" 1 "$rc"

run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=dave bash '$board' set 42 backlog"
assert_eq "stakeholder allowed Backlog" 0 "$rc"

run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=alice bash '$board' set 42 ready"
assert_eq "owner allowed board ready" 0 "$rc"
assert_contains "owner moved card" "Backlog → Ready" "$out"

# 9. intake.sh lease take/steal gated by envLeases + audit comment on steal.
case_name="intake_env_leases_and_steal_audit"
r=$(make_repo_with_origin "$case_name" "$team_cfg")
git -C "$r" checkout -q -b feat/42-test
mkdir -p "$r/.codeo/42"
cat >"$r/.codeo/42/init.md" <<'EOF'
# Issue #42 — init

| | |
|---|---|
| Branch | `feat/42-test` |
| Owner | `carol` |

## Log

- 2026-12-26 — initialized
EOF
git -C "$r" add .codeo/42/init.md
git -C "$r" commit -q -m "dossier"
git -C "$r" push -q -u origin feat/42-test
printf 'issue: 42\nbranch: feat/42-test\nhost: local\nuser: carol\n' >"$r/.codeo/active"

# bob (sde) is refused qa and parameterised env:qa, allowed staging.
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=bob bash '$intake' lease take qa 42 'run e2e'"
assert_eq "sde refused qa lease" 1 "$rc"
assert_contains "sde qa err" "denied lease qa for bob" "$err"

run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=bob bash '$intake' lease take env:qa 42 'run e2e'"
assert_eq "sde refused parameterised env:qa" 1 "$rc"
assert_contains "sde env:qa err" "denied lease env:qa for bob" "$err"

# carol (sdet) takes qa successfully.
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=carol bash '$intake' lease take qa 42 'run e2e'"
assert_eq "sdet took qa" 0 "$rc"
assert_contains "sdet took msg" "#42 took qa" "$out"

# bob (sde) is refused lease steal qa before anything runs.
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=bob bash '$intake' lease steal qa 42 'need it'"
assert_eq "sde refused steal qa" 1 "$rc"
assert_contains "sde steal err" "denied lease qa for bob" "$err"

# carol steals from another checkout (using CODEO_MACHINE=other-box) and posts audit comment.
clog="$scratch/steal-comments.log"
: >"$clog"
# Make live.sh fetch/list succeed cleanly by using empty live signals (no codeo/live refs on origin).
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 CODEO_MACHINE=box-2 GH_COMMENT_LOG='$clog' GH_USER=carol bash '$intake' lease steal qa 42 'previous checkout died'"
assert_eq "sdet stole qa" 0 "$rc"
assert_contains "steal audit marker" "<!-- codeo-audit: lease-steal -->" "$(cat "$clog")"
assert_contains "steal audit actor" "carol" "$(cat "$clog")"
assert_contains "steal audit reason" "previous checkout died" "$(cat "$clog")"

# 10. lock.sh verify --override posts structured audit comment.
case_name="lock_override_audit_comment"
clog="$scratch/lock-comments.log"
: >"$clog"
run_cmd bash -c "cd '$r' && GH_COMMENT_LOG='$clog' GH_USER=alice bash '$lock_sh' verify --no-live --override 'carol is OOO'"
assert_eq "lock override rc" 0 "$rc"
assert_contains "lock audit marker" "<!-- codeo-audit: lock-override -->" "$(cat "$clog")"
assert_contains "lock audit actor" "alice" "$(cat "$clog")"
assert_contains "lock audit reason" "carol is OOO" "$(cat "$clog")"

# 11. qa-signoff checks fresh SDET approval and rejects non-SDET or stale commit approvals.
case_name="qa_signoff_verification"
r=$(make_repo_with_origin "$case_name" "$team_cfg")
head_sha="1111111111111111111111111111111111111111"

# No reviews -> fail.
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_PR_HEAD_SHA='$head_sha' GH_PR_REVIEWS_JSON='[]' bash '$authz' qa-signoff 70"
assert_eq "no reviews fails" 1 "$rc"
assert_contains "lacks qa msg" "lacks required QA sign-off" "$err"

# Only SDE approved -> fail.
sde_rev='[{"user":{"login":"bob"},"state":"APPROVED","submitted_at":"2026-12-26T01:00:00Z","commit_id":"1111111111111111111111111111111111111111"}]'
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_PR_HEAD_SHA='$head_sha' GH_PR_REVIEWS_JSON='$sde_rev' bash '$authz' qa-signoff 70"
assert_eq "sde approval insufficient" 1 "$rc"

# Stale SDET approval (old commit_id) -> fail.
stale_sdet='[{"user":{"login":"carol"},"state":"APPROVED","submitted_at":"2026-12-26T01:00:00Z","commit_id":"0000000000000000000000000000000000000000"}]'
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_PR_HEAD_SHA='$head_sha' GH_PR_REVIEWS_JSON='$stale_sdet' bash '$authz' qa-signoff 70"
assert_eq "stale sdet approval rejected" 1 "$rc"

# Fresh SDET approval on current head -> pass.
fresh_sdet='[{"user":{"login":"carol"},"state":"APPROVED","submitted_at":"2026-12-26T02:00:00Z","commit_id":"1111111111111111111111111111111111111111"}]'
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_PR_HEAD_SHA='$head_sha' GH_PR_REVIEWS_JSON='$fresh_sdet' bash '$authz' qa-signoff 70"
assert_eq "fresh sdet approval passes" 0 "$rc"
assert_contains "qa signoff ok msg" "has QA sign-off from carol (role: sdet)" "$out"

# 12. release.sh enforces releaseApprovers (refuses SDE before preparing anything).
case_name="release_approvers_gate"
rel_base="$scratch/rel-gate"
mkdir -p "$rel_base/origin.git" "$rel_base/codeo-home"
git init -q --bare "$rel_base/origin.git"
git -C "$rel_base/origin.git" symbolic-ref HEAD refs/heads/main
git init -q -b main "$rel_base/codeo-home"
mkdir -p "$rel_base/codeo-home/.codeo" "$rel_base/codeo-home/.claude-plugin" "$rel_base/codeo-home/tools" "$rel_base/codeo-home/templates" "$rel_base/codeo-home/changelog.d"
printf '%s\n' "$team_cfg" >"$rel_base/codeo-home/.codeo/config.json"
printf '{"name":"codeo","version":"1.9.0"}\n' >"$rel_base/codeo-home/.claude-plugin/plugin.json"
printf '#!/usr/bin/env bash\nexit 0\n' >"$rel_base/codeo-home/tools/release.sh"
printf '#!/usr/bin/env bash\nexit 0\n' >"$rel_base/codeo-home/tools/pins.sh"
printf 'manifest\n' >"$rel_base/codeo-home/templates/containers.manifest"
printf -- '- Added RBAC (#619).\n' >"$rel_base/codeo-home/changelog.d/619.md"
git -C "$rel_base/codeo-home" add -A
git -C "$rel_base/codeo-home" commit -q -m seed
git -C "$rel_base/codeo-home" remote add origin "$rel_base/origin.git"
git -C "$rel_base/codeo-home" push -q -u origin main
git -C "$rel_base/codeo-home" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main

run_cmd bash -c "cd '$rel_base/codeo-home' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=bob bash '$release_sh' v1.10.0 --dry-run"
assert_eq "sde denied release" 1 "$rc"
assert_contains "release denial msg" "denied release for bob" "$err"

# Inside a dev container, release.sh takes its read-only preview early-exit before authz (zero gh calls, zero mutations).
: >"$scratch/fake-dockerenv"
ghlog="$scratch/gh-rel-container.log"
: >"$ghlog"
run_cmd bash -c "cd '$rel_base/codeo-home' && CODEO_AUTHZ_CACHE_TTL=0 CODEO_DOCKERENV='$scratch/fake-dockerenv' GH_LOG='$ghlog' GH_USER=bob bash '$release_sh' v1.10.0 --dry-run"
assert_eq "container preview rc" 0 "$rc"
assert_contains "container preview msg" "running inside a dev container or sandbox" "$out"
assert_eq "container preview makes no gh calls" "" "$(cat "$ghlog")"

# 13. doctor.sh --team: healthy org passes all 5 team checks.
case_name="doctor_team_healthy"
r=$(make_repo_with_origin "$case_name" "$team_cfg")
collabs_ok='[
  {"login":"alice","permissions":{"admin":true,"maintain":true,"push":true,"triage":true,"pull":true}},
  {"login":"bob","permissions":{"admin":false,"maintain":false,"push":true,"triage":true,"pull":true}},
  {"login":"carol","permissions":{"admin":false,"maintain":false,"push":true,"triage":true,"pull":true}},
  {"login":"dave","permissions":{"admin":false,"maintain":false,"push":false,"triage":true,"pull":true}}
]'
co_ok=$'/.github/ @acme/owners\n/.codeo/config.json @acme/owners\n/tests/e2e/ @acme/sdet\n'
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=alice GH_ORG_2FA=true GH_COLLABS_JSON='$collabs_ok' GH_CODEOWNERS_BODY='$co_ok' bash '$doctor' --team"
assert_contains "team-config ok" "ok team-config: org=acme" "$out"
assert_contains "team-org-2fa ok" "ok team-org-2fa: organization acme requires two-factor authentication" "$out"
assert_contains "team-members ok" "ok team-members: team memberships and repository permission tiers match team.roles" "$out"
assert_contains "team-codeowners ok" "ok team-codeowners: .github/CODEOWNERS maps protected/config paths to @acme/owners and QA/test paths to @acme/sdet" "$out"
assert_contains "team-token-scopes ok" "ok team-token-scopes: caller alice holds owner role" "$out"

# 14. doctor.sh --team detects drift: 2FA off, stakeholder with write, sde with admin, bad CODEOWNERS, broad non-owner token scopes.
case_name="doctor_team_drift_detected"
collabs_drift='[
  {"login":"alice","permissions":{"admin":true,"maintain":true,"push":true,"triage":true,"pull":true}},
  {"login":"bob","permissions":{"admin":true,"maintain":true,"push":true,"triage":true,"pull":true}},
  {"login":"carol","permissions":{"admin":false,"maintain":false,"push":true,"triage":true,"pull":true}},
  {"login":"dave","permissions":{"admin":false,"maintain":false,"push":true,"triage":true,"pull":true}}
]'
co_drift=$'/.github/ @acme/sde\n/.codeo/config.json @acme/sde\n'
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=bob GH_OAUTH_SCOPES='repo, workflow, admin:org' GH_ORG_2FA=false GH_COLLABS_JSON='$collabs_drift' GH_CODEOWNERS_BODY='$co_drift' bash '$doctor' --team --markdown"
assert_eq "drift fails doctor" 1 "$rc"
assert_contains "2fa fail" "| team-org-2fa | ❌ |" "$out"
assert_contains "sde admin drift" "sde bob has 'admin'" "$out"
assert_contains "stakeholder write drift" "stakeholder dave has 'write'" "$out"
assert_contains "codeowners owner drift" "not mapped to owner (@acme/owners)" "$out"
assert_contains "codeowners sdet drift" "maps no QA/test path" "$out"
assert_contains "broad scope warn" "| team-token-scopes | ⚠️ |" "$out"
assert_contains "broad scope names" "workflow, admin:org" "$out"

# 15. doctor.sh --team warns on personal-repo users[] fallback without an Org.
case_name="doctor_team_personal_fallback_warn"
r_pers=$(make_repo_with_origin "$case_name" "$personal_cfg")
run_cmd bash -c "cd '$r_pers' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=alice GH_PERMS='alice=admin bob=write dave=read' GH_COLLABS_JSON='FAIL' GH_CODEOWNERS_BODY='/.github/ @alice
/.codeo/config.json @alice' bash '$doctor' --team --markdown"
assert_contains "personal team-config warn" "| team-config | ⚠️ |" "$out"
assert_contains "personal org warning text" "require a GitHub Org" "$out"
assert_contains "personal 2fa warn" "| team-org-2fa | ⚠️ |" "$out"

# 16. doctor.sh --team without a team block fails team-config clearly.
case_name="doctor_team_without_config"
r_no=$(make_repo_with_origin "$case_name" "$no_team_cfg")
run_cmd bash -c "cd '$r_no' && bash '$doctor' --team"
assert_eq "no team fails" 1 "$rc"
assert_contains "no team msg" "fail team-config: no team block" "$out"

# 17. authz.sh check git-push allows owner/sde/sdet and denies stakeholder (no-git mode trigger).
case_name="check_git_push_no_git_mode"
run_cmd bash -c "cd '$r_no' && bash '$authz' check git-push"
assert_eq "unconfigured git-push allowed" 0 "$rc"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=alice bash '$authz' check git-push"
assert_eq "owner git-push allowed" 0 "$rc"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=bob bash '$authz' check git-push"
assert_eq "sde git-push allowed" 0 "$rc"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=carol bash '$authz' check git-push"
assert_eq "sdet git-push allowed" 0 "$rc"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=dave bash '$authz' check git-push"
assert_eq "stakeholder git-push denied" 1 "$rc"
assert_contains "stakeholder git-push msg" "authz: denied git-push for dave" "$err"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=dave bash '$authz' check skill issue"
assert_eq "stakeholder skill issue allowed" 0 "$rc"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=dave bash '$authz' check skill triage"
assert_eq "stakeholder skill triage allowed" 0 "$rc"
run_cmd bash -c "cd '$r' && CODEO_AUTHZ_CACHE_TTL=0 GH_USER=dave bash '$authz' check board-set backlog"
assert_eq "stakeholder backlog move allowed" 0 "$rc"

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
