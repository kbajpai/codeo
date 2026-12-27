#!/usr/bin/env bash
# Sourced by tests/doctor*.test.sh (issue #421): the scratch repository, HOME, git identity, the gh stub, PATH, fail,
# the config fixtures, sync_origin and run, and the helpers and values more than one part uses. Defines functions and
# variables and runs no case; sourcing it cds into the scratch repository, so a part starts there, and sets the EXIT trap
# that removes the scratch directory.
# A host that sets the gate's Mac or Antigravity session vars must not change the cases; those that need them set them per call.
unset CODEO_GATE_MAC_HOST CODEO_HOST_MODE CODEO_CROSS_ENGINE CODEO_AGY_PLUGINS_DIR
for _dl_v in $(compgen -e); do
    case $_dl_v in ANTIGRAVITY_*) unset "$_dl_v" ;; esac
done
unset _dl_v

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
script="$plugin_root/scripts/doctor.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/home"
# The per-user gate file lives here, never in a developer's real config.
export XDG_CONFIG_HOME="$work/xdg"
export GIT_CONFIG_GLOBAL="$HOME/.gitconfig"
mkdir -p "$HOME" "$work/bin" "$work/repo/.codeo"
git config --global user.name tester
git config --global user.email tester@example.com
git init -q "$work/repo"
cd "$work/repo"

# Stub gh: `api -i user` answers headers with scopes from GH_SCOPES; the rules endpoint answers
# the contexts in GH_CHECKS; `project view` fails for the number in GH_BAD_PROJECT.
cat > "$work/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "${GH_LOG:-/dev/null}"
if [[ -n ${GH_CONCUR_DIR:-} ]]; then
    : > "$GH_CONCUR_DIR/$$"
    n=$(find "$GH_CONCUR_DIR" -maxdepth 1 -type f | wc -l)
    echo "$n" >> "$GH_CONCUR_DIR.counts"
fi
[[ -z ${GH_DELAY:-} ]] || sleep "$GH_DELAY"
[[ -z ${GH_CONCUR_DIR:-} ]] || rm -f "$GH_CONCUR_DIR/$$"
# Collaborators: GH_COLLABORATORS is the answer (two arrays one after another stand for two pages); the default has two
# writers. GH_COLLABORATORS_ERR fails the read.
if [[ "$*" == "api --paginate repos/"*"/collaborators?affiliation=all" ]]; then
    [[ -z "${GH_COLLABORATORS_ERR:-}" ]] || { echo "$GH_COLLABORATORS_ERR" >&2; exit 1; }
    two='[{"login":"a","permissions":{"push":true}},{"login":"b","permissions":{"push":true}}]'
    printf '%s\n' "${GH_COLLABORATORS:-$two}"
    exit 0
fi
# A paginated rulesets list: GH_RULESET_PAGES answers two arrays one after another, as gh does for two pages.
if [[ "$*" == "api --paginate repos/"*"/rulesets" ]]; then
    [[ -z "${GH_RULESET_PAGES:-}" ]] || {
        echo '[{"id":1,"name":"default branch","target":"branch","enforcement":"active"},{"id":2,"name":"issue branches","target":"branch","enforcement":"active"}]'
        echo '[{"id":3,"name":"release tags","target":"tag","enforcement":"active"}]'
        exit 0; }
    exec "$0" api "$3"
fi
case "$1 ${2:-}" in
    "api -i")
        [[ -z "${GH_AUTH_FAIL:-}" ]] || { echo "To get started with GitHub CLI, please run:  gh auth login" >&2; exit 4; }
        _uid="${GH_USER_ID:-12345}" _ulog="${GH_USER_LOGIN:-me}" _uem="${GH_USER_EMAIL:-tester@example.com}"
        _uj=$(jq -nc --argjson id "$_uid" --arg l "$_ulog" --arg e "$_uem" '{id:$id,login:$l} + (if $e != "" then {email:$e} else {} end)')
        [[ -z "${GH_NO_SCOPES_HEADER:-}" ]] || { printf 'HTTP/2.0 200 OK\r\n\r\n%s\n' "$_uj"; exit 0; }
        printf 'HTTP/2.0 200 OK\r\nX-Oauth-Scopes: %s\r\n\r\n%s\n' "${GH_SCOPES:-repo, project}" "$_uj" ;;
    "api user/emails")
        [[ -z "${GH_USER_EMAILS_FAIL:-}" ]] || { echo "gh: Resource not accessible (HTTP 403)" >&2; exit 1; }
        if [[ -n "${GH_USER_EMAILS:-}" ]]; then
            printf '%s\n' "$GH_USER_EMAILS"
        else
            echo '[{"email":"tester@example.com","verified":true,"primary":true}]'
        fi ;;
    "api --paginate")
        [[ -z "${GH_LABELS_FAIL:-}" ]] || { echo "boom" >&2; exit 1; }
        if [[ -v GH_LABELS ]]; then printf '%s\n' "$GH_LABELS"
        else printf '%s\n' "priority: blocker" "priority: high" "priority: medium" "priority: low" "bug"; fi ;;
    "api repos/"*"/rules/branches/"*)
        # The effective rules for the base branch. GH_RULES_NONE answers an empty list; GH_RULES_OMIT
        # drops the named rule types; GH_APPROVALS and GH_CODE_OWNER set the pull_request rule;
        # GH_CHECKS the check contexts; GH_INTEGRATION their integration id ("none" omits it);
        # GH_INTEGRATIONS ("lint=1234 tests=none") sets it per check.
        [[ -z "${GH_RULES_ERR:-}" ]] || { echo "$GH_RULES_ERR" >&2; exit 1; }
        [[ -z "${GH_RULES_NONE:-}" ]] || { echo '[]'; exit 0; }
        jq -n --arg c "${GH_CHECKS:-tests qc-verdict}" --arg omit "${GH_RULES_OMIT:-}" \
            --argjson n "${GH_APPROVALS:-1}" --argjson co "${GH_CODE_OWNER:-true}" --arg i "${GH_INTEGRATION:-15368}" --arg per "${GH_INTEGRATIONS:-}" \
            --argjson dsr "${GH_DISMISS_STALE:-true}" --argjson lpa "${GH_LAST_PUSH:-true}" --argjson rtr "${GH_THREAD_RES:-true}" \
            --argjson strict "${GH_STRICT_CHECKS:-true}" --arg sig "${GH_REQUIRED_SIGNATURES:-}" '
            ($per | split(" ") | map(select(. != "") | split("=") | {key:.[0], value:.[1]}) | from_entries) as $m |
            [{type:"pull_request",parameters:{required_approving_review_count:$n,require_code_owner_review:$co,dismiss_stale_reviews_on_push:$dsr,require_last_push_approval:$lpa,required_review_thread_resolution:$rtr}},
             {type:"non_fast_forward"},{type:"deletion"},
             {type:"required_status_checks",parameters:{strict_required_status_checks_policy:$strict,required_status_checks:($c|split(" ")|map(. as $k | {context:.}
                + (($m[$k] // $i) as $id | if $id == "none" then {} else {integration_id:($id|tonumber)} end)))}}]
            + (if $sig != "" then [{type:"required_signatures"}] else [] end)
            | map(select(.type as $t | ($omit|split(" ")|index($t)) == null))' ;;
    "api repos/"*"/rulesets")
        [[ -z "${GH_RULESET_LIST_ERR:-}" ]] || { echo "$GH_RULESET_LIST_ERR" >&2; exit 1; }
        # The list carries no conditions or bypass actors, as on GitHub. GH_RULESETS_NONE: empty list.
        [[ -z "${GH_RULESET_LIST_FAIL:-}" ]] || { echo "HTTP 403" >&2; exit 1; }
        [[ -z "${GH_RULESETS_NONE:-}" ]] || { echo '[]'; exit 0; }
        # GH_NO_TAG_RULESET leaves the tag ruleset (id 3) out of the list.
        if [[ -n "${GH_NO_TAG_RULESET:-}" ]]; then
            echo '[{"id":1,"name":"default branch","target":"branch","enforcement":"active"},{"id":2,"name":"issue branches","target":"branch","enforcement":"active"}]'
        else
            echo '[{"id":1,"name":"default branch","target":"branch","enforcement":"active"},{"id":2,"name":"issue branches","target":"branch","enforcement":"active"},{"id":3,"name":"release tags","target":"tag","enforcement":"active"}]'
        fi ;;
    "api repos/"*"/contents/"*)
        # CODEOWNERS is at GH_CODEOWNERS_AT (default .github/CODEOWNERS); GH_NO_CODEOWNERS has none.
        path=${2#repos/*/contents/}; path=${path%%\?*}
        # GH_SLOW_CONTENTS makes every path but .github/CODEOWNERS hang for 30 s.
        [[ -z "${GH_SLOW_CONTENTS:-}" || "$path" == .github/CODEOWNERS ]] || sleep 30
        [[ -z "${GH_CODEOWNERS_ERR:-}" ]] || { echo "gh: Internal Server Error (HTTP 500)" >&2; exit 1; }
        [[ -z "${GH_NO_CODEOWNERS:-}" && "$path" == "${GH_CODEOWNERS_AT:-.github/CODEOWNERS}" ]] || { echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
        # GH_CODEOWNERS_BODY is the file's text; GH_CODEOWNERS_NOBODY answers a file with no readable content.
        if [[ -n "${GH_CODEOWNERS_NOBODY:-}" ]]; then echo '{"type":"file","name":"CODEOWNERS"}'; exit 0; fi
        body=${GH_CODEOWNERS_BODY-$'/.github/ @me\n/.codeo/config.json @me\n/.codeo/overlays/ @me\n/.devcontainer/ @me\n/.claude/settings.json @me\n'}
        jq -n --arg b "$body" '{type:"file",name:"CODEOWNERS",encoding:"base64",content:($b|@base64)}' ;;
    "api repos/"*"/rulesets/"*)
        [[ -z "${GH_RULESET_FAIL:-}" ]] || { echo "HTTP 403" >&2; exit 1; }
        id=${2##*/}
        if [[ $id == 3 ]]; then
            jq -n --arg r "${GH_TAG_RULES:-creation update deletion}" --arg inc "${GH_TAG_INCLUDE:-refs/tags/v*}" --arg enf "${GH_TAG_ENFORCEMENT:-active}" '
                {id:3,name:"release tags",target:"tag",enforcement:$enf,
                 conditions:{ref_name:{include:($inc|split(" ")),exclude:[]}},
                 rules:($r|split(" ")|map({type:.})),bypass_actors:[]}'
        elif [[ $id == 1 ]]; then
            jq -n --arg mode "${GH_BYPASS_MODE:-pull_request}" --arg hidden "${GH_BYPASS_HIDDEN:-}" --arg exc "${GH_BASE_EXCLUDE:-}" '
                {id:1,name:"default branch",target:"branch",enforcement:"active",
                 conditions:{ref_name:{include:["~DEFAULT_BRANCH"],exclude:($exc|split(" ")|map(select(. != "")))}},
                 rules:[{type:"pull_request"},{type:"non_fast_forward"},{type:"deletion"}],
                 bypass_actors:[{actor_id:5,actor_type:"RepositoryRole",bypass_mode:$mode}]}
                | if $hidden != "" then del(.bypass_actors) else . end'
        else
            jq -n --arg inc "${GH_PREFIXES:-refs/heads/feat/** refs/heads/fix/** refs/heads/docs/** refs/heads/chore/** refs/heads/issue/**}" \
                --arg r "${GH_ISSUE_RULES:-deletion non_fast_forward}" --arg exc "${GH_EXCLUDE:-}" --arg raw "${GH_INCLUDE_RAW:-}" '
                {id:2,name:"issue branches",target:"branch",enforcement:"active",
                 conditions:{ref_name:{include:(if $raw != "" then ($raw|fromjson) else ($inc|split(" ")) end),exclude:($exc|split(" ")|map(select(. != "")))}},
                 rules:($r|split(" ")|map({type:.})),
                 bypass_actors:[{actor_id:5,actor_type:"RepositoryRole",bypass_mode:"always"}]}'
        fi ;;
    "api repos/"*"/actions/policies")
        [[ -z "${GH_AP_LIST_ERR:-}" ]] || { echo "$GH_AP_LIST_ERR" >&2; exit 1; }
        if [[ -n "${GH_AP_LIST:-}" ]]; then
            printf '%s\n' "$GH_AP_LIST"
        else
            echo '{"total_count":1,"policies":[{"id":99,"name":"Allow pull_request_target for qc-verdict","enforcement":"active"}]}'
        fi ;;
    "api repos/"*"/actions/policies/"*)
        [[ -z "${GH_AP_DETAIL_ERR:-}" ]] || { echo "$GH_AP_DETAIL_ERR" >&2; exit 1; }
        if [[ -n "${GH_AP_DETAIL:-}" ]]; then
            printf '%s\n' "$GH_AP_DETAIL"
        else
            echo '{"id":99,"name":"Allow pull_request_target for qc-verdict","enforcement":"active","conditions":{"workflow_path":{"include":[".github/workflows/qc-verdict.yml"],"exclude":[]}},"rules":[{"type":"restrict_action_events","parameters":{"allowed_events":["pull_request_target"]}}]}'
        fi ;;
    "api repos/"*)
        # Exact repos/<owner>/<name> metadata request (two slashes only).
        if [[ "$2" == repos/*/* && "$2" != repos/*/*/* ]]; then
            [[ -z "${GH_REPO_META_ERR:-}" ]] || { echo "$GH_REPO_META_ERR" >&2; exit 1; }
            if [[ -n "${GH_REPO_META:-}" ]]; then
                printf '%s\n' "$GH_REPO_META"
            else
                echo '{"full_name":"acme/widgets","security_and_analysis":{"secret_scanning":{"status":"enabled"},"secret_scanning_push_protection":{"status":"enabled"}}}'
            fi
        else
            echo '[]'
        fi ;;
    "project view")
        [[ "$3" != "${GH_BAD_PROJECT:-}" ]] || { echo "not found" >&2; exit 1; }
        echo '{}' ;;
    "project field-list")
        [[ -z "${GH_FIELDS_FAIL:-}" ]] || { echo "boom" >&2; exit 1; }
        [[ -z "${GH_NO_STATUS:-}" ]] || { echo '{"fields":[{"name":"Title","type":"ProjectV2Field"}],"totalCount":1}'; exit 0; }
        opts_var="GH_OPTS_$3"
        jq -n --arg o "${!opts_var:-${GH_STATUS_OPTS:-Backlog,Ready,In progress,In review,Done}}" \
            '{fields:[{name:"Title",type:"ProjectV2Field"},{name:"Status",type:"ProjectV2SingleSelectField",options:($o|split(",")|map({id:.,name:.}))}],totalCount:2}' ;;
    *) echo "unexpected gh $*" >&2; exit 1 ;;
esac
STUB
chmod +x "$work/bin/gh"
export PATH="$work/bin:$PATH"
# A host agy must not print the conditional agy row: hide it, and point every case that wants agy at the stub by path.
source "$plugin_root/tests/fixtures/path-without.sh"
mkdir -p "$work/stubbin"
ln -sf "$plugin_root/tests/fixtures/agy/stub-agy.sh" "$work/stubbin/stub-agy"
export PATH="$work/stubbin:$(path_without "$work/mirror" agy)"
stub_agy="stub-agy"
# Neutral by default: not in a container, so the image check prints no row unless a case opts in.
export CODEO_DOCKERENV="$work/no-dockerenv" CODEO_CONTAINERENV="$work/no-containerenv" CODEO_SANDBOX_MARK="$work/no-sandbox-mark"
# No case reaches the network: a tag lookup goes to a repository that does not exist unless a case points it elsewhere.
export CODEO_PLUGIN_URL="$work/no-such-release.git"
# No case reads the real CLAUDE_CONFIG_DIR: the superpowers lookup falls back to $HOME unless a case sets it.
unset CLAUDE_CONFIG_DIR

fail() { echo "FAIL: $1" >&2; echo "$out" >&2; exit 1; }

healthy='{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","board":{"owner":"acme","projects":[2]},"suites":[{"name":"s","paths":["a"],"build":"git status","test":"jq --version"}]}'
# origin/main for the scratch repo: base_json (default: the checkout's own .codeo/config.json, so a pin names an
# allowed repo) committed without touching the work tree; base_json=NONE leaves no origin/main at all.
pinned=$(jq -c '.plugin = {repo: "acme/widgets"}' <<<"$healthy")
base_json=""
origin_head_unset=""
sync_origin() {
    local src blob tree commit
    git update-ref -d refs/remotes/origin/main 2>/dev/null || true
    git symbolic-ref --delete refs/remotes/origin/HEAD 2>/dev/null || true
    [[ $base_json != NONE ]] || return 0
    if [[ -n $base_json ]]; then src=$work/base.json; printf '%s\n' "$base_json" > "$src"; else src=.codeo/config.json; fi
    [[ -f $src ]] || return 0
    blob=$(git hash-object -w "$src")
    tree=$(printf '100644 blob %s\t%s\n' "$blob" config.json | git mktree)
    tree=$(printf '040000 tree %s\t%s\n' "$tree" .codeo | git mktree)
    commit=$(git -c user.name=t -c user.email=t@t commit-tree "$tree" -m base)
    git update-ref refs/remotes/origin/main "$commit"
    [[ -n ${origin_head_unset:-} ]] || git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
}
run() { sync_origin; out=$(bash "$script" "$@" 2>&1) && rc=0 || rc=$?; }

# Helpers and values that cases of more than one part use.
codename_line() { # $1 = JSON for .codename, or "" for none; runs doctor, sets out and rc
    if [[ -n $1 ]]; then
        jq --argjson c "$1" '. + {codename: $c}' <<<"$healthy" > .codeo/config.json
    else
        echo "$healthy" > .codeo/config.json
    fi
    run
}

plugin_allow_row() { grep '^[a-z]* plugin-allow: ' <<<"$out" || true; }

# A directory of symlinks to every tool the real PATH has except $1, to run a case on a machine without it.
path_without_names() {
    local d f dir="$work/without-$1"
    rm -rf "$dir"; mkdir -p "$dir"
    for d in $(tr ':' ' ' <<<"$PATH"); do
        for f in "$d"/*; do
            [[ -x $f && ! -d $f && ${f##*/} != "$1" && ! -e $dir/${f##*/} ]] && ln -s "$f" "$dir/${f##*/}"
        done
    done
    echo "$dir"
}

# config-keys: the config is read as written and every key checked against lib/config-keys.tsv.
keys_line() { grep '^\(ok\|fail\) config-keys: ' <<<"$out" || fail "no config-keys line: $out"; }

plugin_version=$(jq -r .version "$plugin_root/.claude-plugin/plugin.json")
