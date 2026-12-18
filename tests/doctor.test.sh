#!/usr/bin/env bash
# Exercises scripts/doctor.sh against a stubbed gh: a healthy project, a missing board scope, an
# uninstalled suite command, a ruleset missing a required check, and every failure reported rather
# than only the first. Makes no network call.
#
#   doctor.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail

# A host that sets the gate's Mac must not change the cases; those that need it set it per call.
unset CODEO_GATE_MAC_HOST

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/doctor.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/home"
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
[[ -z ${GH_DELAY:-} ]] || sleep "$GH_DELAY"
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
        [[ -z "${GH_NO_SCOPES_HEADER:-}" ]] || { printf 'HTTP/2.0 200 OK\r\n\r\n{"login":"me"}\n'; exit 0; }
        printf 'HTTP/2.0 200 OK\r\nX-Oauth-Scopes: %s\r\n\r\n{"login":"me"}\n' "${GH_SCOPES:-repo, project}" ;;
    "api --paginate")
        [[ -z "${GH_LABELS_FAIL:-}" ]] || { echo "boom" >&2; exit 1; }
        if [[ -v GH_LABELS ]]; then printf '%s\n' "$GH_LABELS"
        else printf '%s\n' "priority: blocker" "priority: high" "priority: medium" "priority: low" "bug"; fi ;;
    "api repos/"*"/rules/branches/"*)
        # The effective rules for the base branch. GH_RULES_NONE answers an empty list; GH_RULES_OMIT
        # drops the named rule types; GH_APPROVALS and GH_CODE_OWNER set the pull_request rule;
        # GH_CHECKS the check contexts; GH_INTEGRATION their integration id ("none" omits it);
        # GH_INTEGRATIONS ("lint=1234 tests=none") sets it per check.
        [[ -z "${GH_RULES_NONE:-}" ]] || { echo '[]'; exit 0; }
        jq -n --arg c "${GH_CHECKS:-tests qc-verdict}" --arg omit "${GH_RULES_OMIT:-}" \
            --argjson n "${GH_APPROVALS:-1}" --argjson co "${GH_CODE_OWNER:-true}" --arg i "${GH_INTEGRATION:-15368}" --arg per "${GH_INTEGRATIONS:-}" '
            ($per | split(" ") | map(select(. != "") | split("=") | {key:.[0], value:.[1]}) | from_entries) as $m |
            [{type:"pull_request",parameters:{required_approving_review_count:$n,require_code_owner_review:$co}},
             {type:"non_fast_forward"},{type:"deletion"},
             {type:"required_status_checks",parameters:{required_status_checks:($c|split(" ")|map(. as $k | {context:.}
                + (($m[$k] // $i) as $id | if $id == "none" then {} else {integration_id:($id|tonumber)} end)))}}]
            | map(select(.type as $t | ($omit|split(" ")|index($t)) == null))' ;;
    "api repos/"*"/rulesets")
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
        body=${GH_CODEOWNERS_BODY-$'/.github/ @me\n/.codeo/config.json @me\n'}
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
    "api repos/"*)
        echo '[]' ;;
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
export PATH="$(path_without "$work/mirror" agy)"
stub_agy="$plugin_root/tests/fixtures/agy/stub-agy.sh"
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

doctor_ruleset_honours_exclude() {
    echo "$healthy" > .codeo/config.json
    GH_PREFIXES="~ALL" GH_EXCLUDE="refs/heads/feat/**" run
    grep -qxF 'fail ruleset-branches: no active ruleset blocks deletion and force-push on: feat/**' <<<"$out" || fail "an excluded prefix counted as covered: $out"
    GH_PREFIXES="refs/heads/**" GH_EXCLUDE="refs/heads/codeo-claim/** refs/heads/codeo-live/**" run
    grep -q '^ok ruleset-claims: ' <<<"$out" || fail "an excluded claim prefix still failed: $out"
    GH_PREFIXES="refs/heads/**" GH_EXCLUDE="refs/heads/codeo-claim/**" run
    grep -q '^fail ruleset-claims: issue branches blocks codeo-live/\*\*:' <<<"$out" || fail "live prefix not judged on its own: $out"
}

doctor_ruleset_accepts_wildcard_includes() {
    echo "$healthy" > .codeo/config.json
    GH_PREFIXES="refs/heads/f*/** refs/heads/docs/** refs/heads/chore/**" run
    grep -q '^ok ruleset-branches: ' <<<"$out" || fail "refs/heads/f*/** did not cover feat/** and fix/**: $out"
}

doctor_ruleset_tags_accepts_refs_tags_star() {
    echo "$pinned" > .codeo/config.json
    GH_TAG_INCLUDE="refs/tags/*" run
    grep -qxF 'ok ruleset-tags: v* tags restrict creation, update and deletion' <<<"$out" || fail "refs/tags/* refused: $out"
}

doctor_ruleset_tags_ignores_a_ruleset_that_is_not_active() {
    echo "$pinned" > .codeo/config.json
    for e in evaluate disabled; do
        GH_TAG_ENFORCEMENT=$e run
        grep -q '^fail ruleset-tags: ' <<<"$out" || fail "a $e tag ruleset passed: $out"
    done
}

doctor_ruleset_tags_is_not_checked_for_a_consumer_project() {
    echo "$(jq -c '.plugin = {repo: "kbajpai/codeo"}' <<<"$healthy")" > .codeo/config.json
    GH_NO_TAG_RULESET=1 run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -qxF 'ok ruleset-tags: not checked, plugin.repo kbajpai/codeo is another repository' <<<"$out" || fail "no not-checked line: $out"
    GH_RULESET_FAIL=1 run
    grep -qxF 'ok ruleset-tags: not checked, plugin.repo kbajpai/codeo is another repository' <<<"$out" || fail "unreadable rulesets failed a row that is not judged: $out"
}

# The pin test comes before the read of the rulesets: where the row is not judged it is ok whatever the rulesets
# say; where plugin.repo names this repository an unreadable ruleset fails it with the cause.
doctor_ruleset_tags_not_checked_row_survives_unreadable_rulesets() {
    local nogh
    echo "$healthy" > .codeo/config.json
    GH_RULESET_LIST_FAIL=1 run
    grep -qxF 'ok ruleset-tags: not checked, no plugin.repo is set' <<<"$out" || fail "unset pin, list unreadable: $out"
    grep -q '^fail ruleset-bypass: could not read rulesets of acme/widgets' <<<"$out" || fail "bypass row changed: $out"
    echo "$(jq -c '.plugin = {repo: "kbajpai/codeo"}' <<<"$healthy")" > .codeo/config.json
    GH_RULESET_LIST_FAIL=1 run
    grep -qxF 'ok ruleset-tags: not checked, plugin.repo kbajpai/codeo is another repository' <<<"$out" || fail "other pin, list unreadable: $out"
    echo "$pinned" > .codeo/config.json
    GH_RULESET_LIST_FAIL=1 run
    grep -q '^fail ruleset-tags: could not read rulesets of acme/widgets' <<<"$out" || fail "own pin, list unreadable: $out"
    GH_RULESET_FAIL=1 run
    grep -q '^fail ruleset-tags: could not read ruleset 1 of acme/widgets' <<<"$out" || fail "own pin, ruleset unreadable: $out"
    nogh=$(path_without_names gh)
    echo "$healthy" > .codeo/config.json
    PATH="$nogh" run
    grep -qxF 'ok ruleset-tags: not checked, no plugin.repo is set' <<<"$out" || fail "unset pin, no gh: $out"
    grep -qxF 'fail ruleset-bypass: gh is not installed' <<<"$out" || fail "bypass row changed without gh: $out"
    echo "$pinned" > .codeo/config.json
    PATH="$nogh" run
    grep -qxF 'fail ruleset-tags: gh is not installed' <<<"$out" || fail "own pin, no gh: $out"
}

doctor_ruleset_tags_is_not_checked_without_a_pin() {
    echo "$healthy" > .codeo/config.json
    GH_NO_TAG_RULESET=1 run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -qxF 'ok ruleset-tags: not checked, no plugin.repo is set' <<<"$out" || fail "no not-checked line: $out"
}

doctor_ruleset_tags_compares_the_repository_without_case() {
    echo "$(jq -c '.plugin = {repo: "ACME/Widgets"}' <<<"$healthy")" > .codeo/config.json
    GH_NO_TAG_RULESET=1 run
    grep -qxF 'fail ruleset-tags: no active tag ruleset restricts creation, update and deletion of v* tags' <<<"$out" || fail "a differently cased pin was not judged: $out"
    run
    grep -qxF 'ok ruleset-tags: v* tags restrict creation, update and deletion' <<<"$out" || fail "no ok line: $out"
}

doctor_ruleset_bypass_flags_exempt() {
    echo "$healthy" > .codeo/config.json
    GH_BYPASS_MODE=exempt run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-bypass: default branch lets RepositoryRole 5 bypass exempt: set bypass_mode to pull_request' <<<"$out" || fail "exempt not flagged: $out"
}

doctor_ruleset_bypass_ok_line_names_both_modes_it_fails() {
    echo "$healthy" > .codeo/config.json
    run
    grep -qxF 'ok ruleset-bypass: no actor bypasses main always or exempt' <<<"$out" || fail "ok line: $out"
}

doctor_ruleset_bypass_ignores_an_excluded_base() {
    echo "$healthy" > .codeo/config.json
    GH_BYPASS_MODE=always GH_BASE_EXCLUDE="refs/heads/main" run
    grep -qxF 'fail ruleset-bypass: no active ruleset targets main' <<<"$out" || fail "a ruleset excluding the base was counted: $out"
}

doctor_ruleset_reads_every_page() {
    echo "$pinned" > .codeo/config.json
    GH_RULESET_PAGES=1 run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -qxF 'ok ruleset-tags: v* tags restrict creation, update and deletion' <<<"$out" || fail "the second page was not read: $out"
}

doctor_ruleset_review_fails_when_codeowners_cannot_be_read() {
    echo "$healthy" > .codeo/config.json
    GH_CODEOWNERS_ERR=1 run
    grep -q '^fail ruleset-review: could not read .github/CODEOWNERS of acme/widgets@main: ' <<<"$out" || fail "an HTTP 500 was not reported as unreadable: $out"
}

doctor_wiki_prints_no_row_unless_publish_is_true() {
    echo "$healthy" > .codeo/config.json
    run
    ! grep -q '^[a-z]* wiki:' <<<"$out" || fail "wiki row without wiki.publish: $out"
    jq '.wiki = {publish: false}' <<<"$healthy" > .codeo/config.json
    run
    ! grep -q '^[a-z]* wiki:' <<<"$out" || fail "wiki row with wiki.publish false: $out"
}

doctor_wiki_reports_each_state_as_ok() {
    local wbare="$work/wiki-bare.git" base_rc
    jq '.wiki = {publish: true}' <<<"$healthy" > .codeo/config.json
    git init -q --bare "$wbare"
    GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.$wbare.insteadOf" GIT_CONFIG_VALUE_0="https://github.com/acme/widgets.wiki.git" run
    grep -qxF 'ok wiki: reachable' <<<"$out" || fail "no reachable row: $out"
    [[ $(grep -n '^ok superpowers:' <<<"$out" | cut -d: -f1) -lt $(grep -n '^ok wiki:' <<<"$out" | cut -d: -f1) ]] || fail "wiki not after superpowers: $out"
    base_rc=$rc
    # Git's own words for a wiki that has no repository yet; any other ls-remote failure reads as not verified.
    mkdir -p "$work/gbin"
    printf '#!/usr/bin/env bash\ncase " $* " in\n    *" ls-remote "*) echo "remote: Repository not found." >&2; exit 128 ;;\nesac\nexec %s "$@"\n' "$(command -v git)" > "$work/gbin/git"
    chmod +x "$work/gbin/git"
    PATH="$work/gbin:$PATH" run
    grep -qxF "ok wiki: no wiki repository yet: save a first page in GitHub's wiki editor, then /codeo:wiki" <<<"$out" || fail "no missing row: $out"
    [[ $rc -eq $base_rc ]] || fail "a missing wiki changed doctor's exit status: $rc vs $base_rc"
    # No https credentials: GitHub answers a missing wiki with a sign-in challenge, which reads the same way.
    printf '#!/usr/bin/env bash\ncase " $* " in\n    *" ls-remote "*) echo "fatal: could not read Username for '"'"'https://github.com'"'"': terminal prompts disabled" >&2; exit 128 ;;\nesac\nexec %s "$@"\n' "$(command -v git)" > "$work/gbin/git"
    PATH="$work/gbin:$PATH" run
    grep -qxF 'ok wiki: no wiki found, or not reachable without credentials — save a first page, or run `gh auth setup-git`' <<<"$out" || fail "no credentials row for a credential failure: $out"
    mkdir -p "$work/tbin"
    printf '#!/usr/bin/env bash\nexit 124\n' > "$work/tbin/timeout"
    chmod +x "$work/tbin/timeout"
    PATH="$work/tbin:$PATH" run
    grep -qxF 'ok wiki: not verified (checked on first use)' <<<"$out" || fail "no unknown row: $out"
    PATH="$work/tbin:$PATH" run --markdown
    grep -qF '| wiki | ⚠️ |' <<<"$out" || fail "no markdown wiki row: $out"
}

doctor_agy_absent_prints_nothing() {
    echo "$healthy" > .codeo/config.json
    run
    ! grep -q '^[a-z]* agy:' <<<"$out" || fail "agy printed though absent and unconfigured: $out"
    [[ $(grep -c '^ok ' <<<"$out") -eq 21 ]] || fail "expected twenty-one ok lines: $out"
    run --markdown
    local order; order=$(sed -n '3,$p' <<<"$out" | cut -d'|' -f2 | tr -d ' ' | paste -sd, -)
    [[ $order == config,schema,plugin-pin,plugin-allow,codename,config-keys,gh-auth,gh-scopes,board,ruleset,ruleset-base,ruleset-review,ruleset-bypass,ruleset-branches,ruleset-tags,ruleset-claims,suites,deps,git-identity,overlays,superpowers ]] || fail "wrong order: $order"
}

doctor_agy_installed_reports_ok() {
    jq --arg c "$stub_agy" '.review = {agy: {command: $c}}' <<<"$healthy" > .codeo/config.json
    echo '{"version":2,"plugins":{"superpowers@superpowers-marketplace":[{}]}}' > "$work/plugins.json"
    AGY_STUB_MODE=ok CODEO_PLUGINS_FILE="$work/plugins.json" run
    grep -qxF 'ok agy: installed; sign-in yes; model default' <<<"$out" || fail "no ok agy line: $out"
    [[ $(grep -n '^ok superpowers:' <<<"$out" | cut -d: -f1) -lt $(grep -n '^ok agy:' <<<"$out" | cut -d: -f1) ]] || fail "agy not after superpowers: $out"
    AGY_STUB_MODE=not-signed-in run
    grep -qxF 'ok agy: installed; sign-in no; model default' <<<"$out" || fail "signed-out not reported: $out"
    jq --arg c "$stub_agy" '.review = {agy: {command: $c, model: "gemini-3"}}' <<<"$healthy" > .codeo/config.json
    AGY_STUB_MODE=ok run --markdown
    grep -qF '| agy | ✅ | installed; sign-in yes; model gemini-3 |' <<<"$out" || fail "no markdown agy row: $out"
}

doctor_agy_configured_but_missing_is_ok_not_fail() {
    jq '.review = {agy: {command: "/no/such/agy"}}' <<<"$healthy" > .codeo/config.json
    run
    grep -qxF 'ok agy: not found; sign-in not verified (checked on first use); model default' <<<"$out" || fail "missing agy not ok: $out"
    jq '.review = {agy: {model: "gemini-3"}}' <<<"$healthy" > .codeo/config.json
    run
    grep -qxF 'ok agy: not found; sign-in not verified (checked on first use); model gemini-3' <<<"$out" || fail "a model key alone did not print the row: $out"
}

doctor_agy_claude_model_warns_and_stays_ok() {
    jq --arg c "$stub_agy" '.review = {agy: {command: $c, model: "claude-sonnet-4"}}' <<<"$healthy" > .codeo/config.json
    AGY_STUB_MODE=ok run
    grep -qxF 'ok agy: installed; sign-in yes; model claude-sonnet-4; warning: the model is a Claude model, which defeats an independent review' <<<"$out" || fail "no warning: $out"
    [[ $rc -eq 0 ]] || fail "a warning failed doctor: $rc"
}

doctor_agy_never_fails_when_the_stub_errors() {
    jq --arg c "$stub_agy" '.review = {agy: {command: $c}}' <<<"$healthy" > .codeo/config.json
    AGY_STUB_MODE=error run
    grep -q '^ok agy: installed; sign-in ' <<<"$out" || fail "erroring agy not ok: $out"
    ! grep -q '^fail agy' <<<"$out" || fail "agy failed: $out"
    [[ $rc -eq 0 ]] || fail "doctor failed: $rc"
}

doctor_agy_without_timeout_still_reports_installed() {
    jq --arg c "$stub_agy" '.review = {agy: {command: $c}}' <<<"$healthy" > .codeo/config.json
    local saved=$PATH; PATH=$(path_without "$work/no-timeouts" timeout gtimeout)
    ! PATH=$PATH command -v timeout >/dev/null 2>&1 || fail "the test PATH still has timeout"
    ! PATH=$PATH command -v gtimeout >/dev/null 2>&1 || fail "the test PATH still has gtimeout"
    AGY_STUB_MODE=ok run
    PATH=$saved
    grep -qxF 'ok agy: installed; sign-in yes; model default' <<<"$out" || fail "installed agy not reported without timeout: $out"
    ! grep -q 'not found' <<<"$out" || fail "reported not found without timeout: $out"
}

doctor_agy_uses_gtimeout_when_timeout_is_absent() {
    jq --arg c "$stub_agy" '.review = {agy: {command: $c}}' <<<"$healthy" > .codeo/config.json
    local saved=$PATH tlog="$work/gtimeout.log"
    rm -rf "$work/gt"; mkdir -p "$work/gt"; : > "$tlog"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$work/gt/gtimeout"
    PATH="$work/gt:$(path_without "$work/no-timeouts-g" timeout gtimeout)"
    TIMEOUT_STUB_LOG=$tlog AGY_STUB_MODE=ok run
    PATH=$saved
    grep -qxF 'ok agy: installed; sign-in yes; model default' <<<"$out" || fail "no signed-in agy row with only gtimeout: $out"
    grep -q '^gtimeout 40 bash .*/scripts/review\.sh status$' "$tlog" || fail "doctor's outer guard did not use gtimeout: $(cat "$tlog")"
    grep -qxF "gtimeout -k 5 20 $stub_agy usage" "$tlog" || fail "status did not probe under gtimeout: $(cat "$tlog")"
    ! grep -q '^timeout ' "$tlog" || fail "timeout was called: $(cat "$tlog")"
}

doctor_agy_invalid_settings_fail_naming_the_diagnostic() {
    jq --arg c "$stub_agy" '.review = {agy: {command: $c, timeout: "90"}}' <<<"$healthy" > .codeo/config.json
    AGY_STUB_MODE=ok run
    grep -qxF 'fail agy: review.agy.timeout must be a positive integer' <<<"$out" || fail "no fail agy for a string timeout: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    jq --arg c "$stub_agy" '.review = {agy: {command: $c, timeout: 0, repoContext: "yes"}}' <<<"$healthy" > .codeo/config.json
    AGY_STUB_MODE=ok run
    grep -qxF 'fail agy: review.agy.timeout must be a positive integer' <<<"$out" || fail "no fail agy naming the first bad setting: $out"
    jq '.review = {agy: "x"}' <<<"$healthy" > .codeo/config.json
    run
    grep -qxF 'fail agy: cannot read review.agy settings from the config' <<<"$out" || fail "no fail agy for a non-object: $out"
    jq --arg c "$stub_agy" '.review = {agy: {command: $c}}' <<<"$healthy" > .codeo/config.json
    AGY_STUB_MODE=ok run
    grep -q '^ok agy: installed; ' <<<"$out" || fail "valid settings no longer ok: $out"
    [[ $rc -eq 0 ]] || fail "valid agy failed doctor: $rc"
}

doctor_passes_a_healthy_project() {
    echo "$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc"
    [[ $(grep -c '^ok ' <<<"$out") -eq 21 ]] || fail "expected twenty-one ok lines"
}

board_status_options_are_checked() {
    echo "$healthy" > .codeo/config.json
    run
    grep -q '^ok board: every configured project is readable' <<<"$out" || fail "full set should pass: $out"
    GH_STATUS_OPTS="Backlog,Ready,In progress,Done" run
    grep -q '^fail board: .*Status lacks: In review' <<<"$out" || fail "missing option not named: $out"
    grep -q 'project 2: Status lacks' <<<"$out" || fail "project number missing: $out"
    jq '.board.statuses = {inReview: "Review"}' <<<"$healthy" > .codeo/config.json
    GH_STATUS_OPTS="Backlog,Ready,In progress,Review,Done" run
    grep -q '^ok board:' <<<"$out" || fail "renamed status not honoured: $out"
    GH_STATUS_OPTS="Backlog,Ready,In progress,In review,Done" run
    grep -q '^fail board: .*Status lacks: Review' <<<"$out" || fail "renamed status not required: $out"
    echo "$healthy" > .codeo/config.json
    GH_FIELDS_FAIL=1 run
    grep -q '^fail board:' <<<"$out" || fail "unreadable field list passed: $out"
    GH_NO_STATUS=1 run
    grep -q '^fail board: .*no Status field' <<<"$out" || fail "missing Status field passed: $out"
    jq '.board.projects = [2,5]' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^ok board:' <<<"$out" || fail "plural projects: $out"
}

doctor_board_skips_a_non_gate_project_without_the_option() {
    jq '.board.projects = [2,5] | .board.gateProject = 2' <<<"$healthy" > .codeo/config.json
    GH_OPTS_5="Backlog,Ready,In progress,Done" run
    grep -q '^ok board:.*project 5 has no Status option In review: board.sh set skips it' <<<"$out" || fail "non-gate project not skipped: $out"
    GH_NO_STATUS=1 run
    grep -q '^fail board: .*no Status field' <<<"$out" || fail "gate without Status passed: $out"
}

doctor_board_fails_when_the_gate_project_lacks_an_option() {
    jq '.board.projects = [2,5] | .board.gateProject = 2' <<<"$healthy" > .codeo/config.json
    GH_OPTS_2="Backlog,Ready,In progress,Done" run
    grep -q '^fail board: .*project 2: Status lacks: In review' <<<"$out" || fail "gate lacking option passed: $out"
    GH_BAD_PROJECT=5 run
    grep -q '^fail board: .*not readable: 5' <<<"$out" || fail "unreadable non-gate project passed: $out"
}

doctor_board_without_a_gate_judges_every_project() {
    jq '.board.projects = [2,5]' <<<"$healthy" > .codeo/config.json
    GH_OPTS_5="Backlog,Ready,In progress,Done" run
    grep -q '^fail board: .*project 5: Status lacks: In review' <<<"$out" || fail "ungated project not judged: $out"
}

doctor_fails_when_the_board_scope_is_missing() {
    echo "$healthy" > .codeo/config.json
    GH_SCOPES="repo" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail gh-scopes: ' <<<"$out" || fail "no gh-scopes failure"
}

doctor_ignores_the_project_scope_without_a_board() {
    jq 'del(.board)' <<<"$healthy" > .codeo/config.json
    GH_SCOPES="repo" run
    [[ $rc -eq 0 ]] || fail "board-less project should pass"
}

doctor_fails_when_a_suite_command_is_not_installed() {
    jq '.suites[0].build = "no-such-tool-xyz --go"' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^fail suites: .*no-such-tool-xyz' <<<"$out" || fail "no suites failure"
}

doctor_suites_resolves_the_word_after_env_assignments() {
    jq '.suites[0].test = "CI=1 jq --version" | .suites[0].build = "A=1 B=2 git status"' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^ok suites: 1 suite(s), every build and test command resolves' <<<"$out" || fail "prefixed commands not resolved"
    jq '.suites[0].test = "CI=1 nosuchtool-x"' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^fail suites: not installed or unset: s:nosuchtool-x' <<<"$out" || fail "stray tool not named"
    jq '.suites[0].build = "CI=1"' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^fail suites: .*s:(no command)' <<<"$out" || fail "assignments-only not reported as no command"
}

doctor_fails_when_the_ruleset_lacks_a_required_check() {
    echo "$healthy" > .codeo/config.json
    GH_CHECKS="tests" run
    grep -q '^fail ruleset: .*qc-verdict' <<<"$out" || fail "no ruleset failure"
    jq '.ci.requiredChecks = ["tests"]' <<<"$healthy" > .codeo/config.json
    GH_CHECKS="tests" run
    [[ $rc -eq 0 ]] || fail "ci.requiredChecks not honoured"
}

doctor_fails_ruleset_when_a_check_has_the_wrong_integration_id() {
    echo "$healthy" > .codeo/config.json
    GH_INTEGRATION=999 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail ruleset: .*has integration id 999, not 15368 (GitHub Actions)' <<<"$out" || fail "no integration failure: $out"
    GH_INTEGRATION=none run
    grep -q '^fail ruleset: .*not 15368' <<<"$out" || fail "an absent id passed: $out"
}

doctor_ruleset_accepts_another_app_for_a_non_qc_check() {
    jq '.ci.requiredChecks = ["lint","qc-verdict"]' <<<"$healthy" > .codeo/config.json
    GH_CHECKS="lint qc-verdict" GH_INTEGRATIONS="lint=1234 qc-verdict=15368" run
    grep -q '^ok ruleset: .*lint' <<<"$out" || fail "another app was refused: $out"
    grep -q '^ok ruleset: .*qc-verdict from GitHub Actions' <<<"$out" || fail "ok line does not say so: $out"
}

doctor_ruleset_fails_a_check_with_no_integration_id() {
    jq '.ci.requiredChecks = ["lint","qc-verdict"]' <<<"$healthy" > .codeo/config.json
    GH_CHECKS="lint qc-verdict" GH_INTEGRATIONS="lint=none" run
    grep -q '^fail ruleset: .*lint has no integration id: pin it to the app that reports it' <<<"$out" || fail "no pin failure: $out"
    ! grep -q 'qc-verdict has' <<<"$out" || fail "qc-verdict wrongly failed: $out"
}

doctor_ruleset_fails_qc_verdict_from_another_app() {
    jq '.ci.requiredChecks = ["lint","qc-verdict"]' <<<"$healthy" > .codeo/config.json
    GH_CHECKS="lint qc-verdict" GH_INTEGRATIONS="lint=1234 qc-verdict=1234" run
    grep -q '^fail ruleset: .*qc-verdict has integration id 1234, not 15368 (GitHub Actions)' <<<"$out" || fail "no qc-verdict failure: $out"
}

doctor_fails_ruleset_base_without_non_fast_forward() {
    echo "$healthy" > .codeo/config.json
    GH_RULES_OMIT="non_fast_forward" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-base: main lacks: non_fast_forward' <<<"$out" || fail "no ruleset-base failure: $out"
}

doctor_fails_ruleset_review_at_zero_approvals() {
    echo "$healthy" > .codeo/config.json
    GH_APPROVALS=0 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-review: main requires 0 approving review(s), code-owner review on' <<<"$out" || fail "no review failure: $out"
}

doctor_fails_ruleset_review_without_code_owner_review() {
    echo "$healthy" > .codeo/config.json
    GH_CODE_OWNER=false run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-review: main requires 1 approving review(s), code-owner review off' <<<"$out" || fail "no code-owner failure: $out"
}

doctor_fails_ruleset_review_without_a_codeowners_file() {
    echo "$healthy" > .codeo/config.json
    GH_NO_CODEOWNERS=1 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-review: main requires code-owner review but has no CODEOWNERS file' <<<"$out" || fail "no CODEOWNERS failure: $out"
    GH_CODEOWNERS_AT=docs/CODEOWNERS run
    [[ $rc -eq 0 ]] || fail "docs/CODEOWNERS not accepted: $out"
    GH_CODEOWNERS_AT=CODEOWNERS run
    [[ $rc -eq 0 ]] || fail "CODEOWNERS at the root not accepted: $out"
}

doctor_fails_ruleset_tags_without_a_tag_ruleset() {
    echo "$pinned" > .codeo/config.json
    GH_NO_TAG_RULESET=1 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-tags: no active tag ruleset restricts creation, update and deletion of v* tags' <<<"$out" || fail "no tags failure: $out"
    GH_TAG_INCLUDE="refs/tags/other-*" run
    [[ $rc -ne 0 ]] || fail "a ruleset on other tags passed"
    GH_TAG_INCLUDE="~ALL" run
    [[ $rc -eq 0 ]] || fail "~ALL not accepted: $out"
    grep -qxF 'ok ruleset-tags: v* tags restrict creation, update and deletion' <<<"$out" || fail "no ok line: $out"
}

doctor_fails_ruleset_tags_when_a_rule_is_missing() {
    echo "$pinned" > .codeo/config.json
    GH_TAG_RULES="creation deletion" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-tags: no active tag ruleset restricts creation, update and deletion of v* tags' <<<"$out" || fail "no tags failure: $out"
}

doctor_fails_ruleset_bypass_on_an_always_actor() {
    echo "$healthy" > .codeo/config.json
    GH_BYPASS_MODE=always run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-bypass: default branch lets RepositoryRole 5 bypass always: set bypass_mode to pull_request' <<<"$out" || fail "no bypass failure: $out"
    GH_RULESET_FAIL=1 run
    grep -q '^fail ruleset-bypass: could not read' <<<"$out" || fail "an unreadable ruleset passed: $out"
}

doctor_says_cannot_verify_when_bypass_actors_are_hidden() {
    echo "$healthy" > .codeo/config.json
    GH_BYPASS_HIDDEN=1 run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -q '^ok ruleset-bypass: .*cannot verify, bypass actors are visible to repository admins only' <<<"$out" || fail "no cannot-verify line: $out"
}

doctor_fails_ruleset_branches_when_a_prefix_is_missing() {
    echo "$healthy" > .codeo/config.json
    GH_PREFIXES="refs/heads/feat/** refs/heads/fix/**" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-branches: no active ruleset blocks deletion and force-push on: chore/** docs/**' <<<"$out" || fail "no branches failure: $out"
}

doctor_fails_ruleset_branches_without_chore() {
    echo "$healthy" > .codeo/config.json
    GH_PREFIXES="refs/heads/feat/** refs/heads/fix/** refs/heads/docs/**" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-branches: no active ruleset blocks deletion and force-push on: chore/**' <<<"$out" || fail "no chore failure: $out"
}

doctor_ruleset_branches_follows_label_types() {
    echo "${healthy%\}},\"labelTypes\":{\"bug\":\"hotfix\"}}" > .codeo/config.json
    GH_PREFIXES="refs/heads/hotfix/** refs/heads/chore/**" run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -qxF 'ok ruleset-branches: chore/** and hotfix/** block deletion and force-push' <<<"$out" || fail "no ok line: $out"
    GH_PREFIXES="refs/heads/feat/** refs/heads/chore/**" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-branches: no active ruleset blocks deletion and force-push on: hotfix/**' <<<"$out" || fail "no hotfix failure: $out"
}

doctor_ruleset_branches_never_globs_a_label_type() {
    echo "${healthy%\}},\"labelTypes\":{\"bug\":\"a*\"}}" > .codeo/config.json
    GH_PREFIXES="refs/heads/abc/** refs/heads/chore/**" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-branches: no active ruleset blocks deletion and force-push on: a*/**' <<<"$out" || fail "type treated as a glob: $out"
}

doctor_ruleset_branches_treats_an_empty_label_types_as_the_defaults() {
    echo "${healthy%\}},\"labelTypes\":{}}" > .codeo/config.json
    GH_PREFIXES="refs/heads/chore/**" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-branches: no active ruleset blocks deletion and force-push on: docs/** feat/** fix/**' <<<"$out" || fail "empty labelTypes not defaulted: $out"
    GH_PREFIXES="refs/heads/chore/** refs/heads/feat/** refs/heads/fix/** refs/heads/docs/**" run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
}

doctor_reports_every_new_row_on_a_repository_with_no_rulesets() {
    echo "$pinned" > .codeo/config.json
    GH_RULES_NONE=1 GH_RULESETS_NONE=1 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    for c in ruleset ruleset-base ruleset-review ruleset-bypass ruleset-branches ruleset-tags; do
        grep -q "^fail $c: " <<<"$out" || fail "missing failure for $c: $out"
    done
    grep -q '^ok ruleset-claims: ' <<<"$out" || fail "claims row missing when no ruleset exists: $out"
    grep -qxF 'fail ruleset-base: main lacks: pull_request, non_fast_forward, deletion' <<<"$out" || fail "base lacks wrong: $out"
    ! grep -Eqi 'unbound|syntax error|line [0-9]+:' <<<"$out" || fail "crash leaked: $out"
    [[ $(wc -l <<<"$out") -eq 21 ]] || fail "expected one line per check: $out"
}

doctor_ruleset_branches_wants_only_cut_prefixes() {
    echo "$healthy" > .codeo/config.json
    GH_PREFIXES="refs/heads/feat/** refs/heads/fix/** refs/heads/docs/** refs/heads/chore/**" run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -qxF 'ok ruleset-branches: chore/**, docs/**, feat/** and fix/** block deletion and force-push' <<<"$out" || fail "issue/** still required: $out"
}

doctor_ruleset_review_requires_codeowners_paths() {
    echo "$healthy" > .codeo/config.json
    GH_CODEOWNERS_BODY=$'/.github/ @me\n' run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.codeo/config.json' <<<"$out" || fail "no config.json failure: $out"
    GH_CODEOWNERS_BODY=$'/.codeo/config.json @me\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/' <<<"$out" || fail "no .github failure: $out"
    GH_CODEOWNERS_BODY=$'# /.github/ @me\n/.github/x @me\n/.codeo/config.json\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/, /.codeo/config.json' <<<"$out" || fail "comment or ownerless line accepted: $out"
    GH_CODEOWNERS_BODY=$'* @a\r\n/.github/\r\n/.codeo/config.json @a\r\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/' <<<"$out" || fail "a CRLF ownerless line left the path owned: $out"
    GH_CODEOWNERS_NOBODY=1 run
    grep -q '^fail ruleset-review: .*cannot read' <<<"$out" || fail "an unreadable body passed: $out"
    run
    [[ $rc -eq 0 ]] || fail "both paths present should pass: $out"
    grep -q '^ok ruleset-review: ' <<<"$out" || fail "no ok line: $out"
}

doctor_ruleset_review_accepts_covering_codeowners() {
    echo "$healthy" > .codeo/config.json
    local body
    for body in $'* @team\n' $'/** @team\n' $'.github/ @a\n.codeo/ @a\n' $'/.github/** @a\n/.codeo/** @a\n' \
        $'.github/** a@b.co\n.codeo/config.json @a\n' $'**\t@team\n'; do
        GH_CODEOWNERS_BODY=$body run
        grep -q '^ok ruleset-review: ' <<<"$out" || fail "covering CODEOWNERS refused ($body): $out"
    done
    GH_CODEOWNERS_BODY=$'/docs/ @a\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/, /.codeo/config.json' <<<"$out" || fail "uncovering file accepted: $out"
    GH_CODEOWNERS_BODY=$'* \n# * @a\n' run
    grep -q '^fail ruleset-review: CODEOWNERS lacks' <<<"$out" || fail "ownerless star accepted: $out"
}

doctor_ruleset_review_patterns_are_not_glob_expanded() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .github; : > .github/x
    GH_CODEOWNERS_BODY=$'.github/** @a\n.codeo/** @a\n' run
    rm -f .github/x; rmdir .github 2>/dev/null || true
    grep -q '^ok ruleset-review: ' <<<"$out" || fail "a glob pattern was expanded against the cwd: $out"
    GH_CODEOWNERS_BODY=$'/docs/ *\n' run
    grep -q '^fail ruleset-review: CODEOWNERS lacks' <<<"$out" || fail "a star owner accepted: $out"
}

doctor_codeowners_last_match_wins() {
    echo "$healthy" > .codeo/config.json
    GH_CODEOWNERS_BODY=$'* @team\n/.github/\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/' <<<"$out" || fail "an ownerless later line kept ownership: $out"
    GH_CODEOWNERS_BODY=$'/.github/ @a\n/.github/workflows/ @b\n/.codeo/ @a\n' run
    grep -q '^ok ruleset-review: ' <<<"$out" || fail "a later line for another directory removed ownership: $out"
    GH_CODEOWNERS_BODY=$'* @team\ndocs/ @b\n' run
    grep -q '^ok ruleset-review: ' <<<"$out" || fail "a later unrelated line removed ownership: $out"
}

doctor_codeowners_ownerless_line_removes_ownership() {
    echo "$healthy" > .codeo/config.json
    GH_CODEOWNERS_BODY=$'* @team\n/.codeo/\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.codeo/config.json' <<<"$out" || fail "an ownerless /.codeo/ kept ownership: $out"
}

doctor_codeowners_matches_patterns_not_literals() {
    echo "$healthy" > .codeo/config.json
    GH_CODEOWNERS_BODY=$'.github/* @a\n.codeo/* @a\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/' <<<"$out" || fail ".github/* covered the whole directory: $out"
    GH_CODEOWNERS_BODY=$'/.git* @a\n/.codeo/ @a\n' run
    grep -q '^ok ruleset-review: ' <<<"$out" || fail "/.git* did not cover: $out"
    GH_CODEOWNERS_BODY=$'/.gitx* @a\n/.codeo/ @a\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/' <<<"$out" || fail "/.gitx* covered .github: $out"
}

doctor_codeowners_github_needs_the_whole_directory() {
    echo "$healthy" > .codeo/config.json
    local body
    for body in $'/.github/CODEOWNERS @a\n' $'CODEOWNERS @a\n' $'/.github/ @a\n/.github/workflows/\n' \
        $'/.github/ @a\n*.yml\n' $'/.github/CODEOWNERS @a\n/.github/workflows/ @b\n'; do
        GH_CODEOWNERS_BODY=$body$'/.codeo/config.json @a\n' run
        grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/' <<<"$out" || fail "a partial .github owner passed ($body): $out"
    done
    for body in $'/.github/ @a\n' $'* @a\n' $'.github/** @a\n' $'/.github/ @a\n/.github/workflows/ @b\n'; do
        GH_CODEOWNERS_BODY=$body$'/.codeo/config.json @a\n' run
        grep -q '^ok ruleset-review: ' <<<"$out" || fail "a whole-directory owner refused ($body): $out"
    done
}

doctor_ruleset_claims_fails_when_a_rule_blocks_codeo_refs() {
    echo "$healthy" > .codeo/config.json
    run
    grep -qxF 'ok ruleset-claims: no active branch ruleset blocks codeo-claim/** or codeo-live/**' <<<"$out" || fail "shipped shape did not pass: $out"
    GH_PREFIXES="refs/heads/**" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-claims: issue branches blocks codeo-claim/** and codeo-live/**: it covers them with creation, update, deletion, non_fast_forward or required_signatures' <<<"$out" || fail "no claims failure: $out"
    GH_PREFIXES="~ALL" GH_ISSUE_RULES="creation" run
    grep -q '^fail ruleset-claims: issue branches blocks codeo-claim/\*\* and codeo-live/\*\*' <<<"$out" || fail "~ALL passed: $out"
    GH_PREFIXES="refs/heads/codeo-live/**" run
    grep -q '^fail ruleset-claims: issue branches blocks codeo-live/\*\*:' <<<"$out" || fail "explicit live pattern passed: $out"
    GH_PREFIXES="refs/heads/codeo-claim/**" run
    grep -q '^fail ruleset-claims: issue branches blocks codeo-claim/\*\*:' <<<"$out" || fail "explicit claim pattern passed: $out"
    GH_PREFIXES="~ALL" GH_ISSUE_RULES="pull_request" run
    grep -q '^ok ruleset-claims: ' <<<"$out" || fail "a rule that blocks nothing failed: $out"
}

doctor_ruleset_claims_fails_on_required_signatures() {
    echo "$healthy" > .codeo/config.json
    GH_PREFIXES="~ALL" GH_ISSUE_RULES="required_signatures" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail ruleset-claims: issue branches blocks codeo-claim/\*\* and codeo-live/\*\*: it covers them with .*required_signatures' <<<"$out" || fail "a signature requirement passed: $out"
    GH_PREFIXES="~ALL" GH_ISSUE_RULES="pull_request" run
    grep -q '^ok ruleset-claims: ' <<<"$out" || fail "a rule that blocks nothing failed: $out"
}

doctor_ruleset_claims_fails_when_a_ruleset_cannot_be_read() {
    echo "$healthy" > .codeo/config.json
    GH_RULESET_FAIL=1 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail ruleset-claims: could not read' <<<"$out" || fail "unreadable ruleset passed: $out"
    GH_RULESET_LIST_FAIL=1 run
    grep -q '^fail ruleset-claims: could not read' <<<"$out" || fail "an unreadable list passed: $out"
}

doctor_ruleset_claims_fails_when_the_rulesets_cannot_be_evaluated() {
    echo "$healthy" > .codeo/config.json
    GH_INCLUDE_RAW='[5]' run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-claims: could not evaluate the rulesets' <<<"$out" || fail "an include entry that is not a string passed: $out"
}

doctor_reports_every_failure_not_only_the_first() {
    jq '.suites[0].test = "no-such-tool-xyz"' <<<"$healthy" > .codeo/config.json
    GH_SCOPES="repo" GH_CHECKS="tests" GH_BAD_PROJECT=2 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    for c in gh-scopes board ruleset suites; do
        grep -q "^fail $c: " <<<"$out" || fail "missing failure for $c"
    done
    [[ $(wc -l <<<"$out") -eq 21 ]] || fail "expected one line per check"
}

doctor_survives_an_unusable_config() {
    echo '{"schema":9,"repo":{"owner":"a","name":"b"},"baseBranch":"main"}' > .codeo/config.json
    run
    grep -q '^fail config: ' <<<"$out" && grep -q '^fail schema: ' <<<"$out" || fail "config/schema failures"
    [[ $(wc -l <<<"$out") -eq 21 ]] || fail "later checks did not run"
}

doctor_reports_a_todo_marker_as_a_config_failure_and_skips_the_ruleset() {
    jq '.baseBranch = "TODO-set-me"' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail config: .*baseBranch is still TODO-set-me' <<<"$out" || fail "no config failure"
    grep -q '^fail ruleset: skipped: baseBranch is not set' <<<"$out" || fail "ruleset not skipped"
}

doctor_without_a_base_branch_key_says_config_is_unusable() {
    jq 'del(.baseBranch)' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset: skipped: config is unusable' <<<"$out" || fail "a missing baseBranch key is not config is unusable"
    ! grep -qF 'baseBranch is not set' <<<"$out" || fail "a missing baseBranch key printed baseBranch is not set"
}

doctor_with_a_todo_config_reports_schema_ok_and_no_priority_labels() {
    jq '.repo.name = "TODO-set-me" | .issue.priority = true' <<<"$healthy" > .codeo/config.json
    GH_LABELS_FAIL=1 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail config: .*repo.name is still TODO-set-me' <<<"$out" || fail "no config failure"
    grep -q '^ok schema: ' <<<"$out" || fail "schema is not ok with a TODO repo name"
    ! grep -qF 'priority-labels' <<<"$out" || fail "a priority-labels line printed with an unusable config"
}

doctor_reports_an_unauthenticated_gh_without_hanging() {
    echo "$healthy" > .codeo/config.json
    out=$(GH_AUTH_FAIL=1 timeout 20 bash "$script" 2>&1) && rc=0 || rc=$?
    [[ $rc -ne 0 && $rc -ne 124 ]] || fail "expected a prompt non-zero exit, got $rc"
    grep -q '^fail gh-auth: ' <<<"$out" || fail "no gh-auth failure"
    [[ $(wc -l <<<"$out") -eq 21 ]] || fail "expected one line per check"
}

doctor_outside_a_repository_prints_twenty_one_lines_and_fails_cleanly() {
    local outside; outside=$(mktemp -d "$work/outside.XXXXXX")
    out=$(cd "$outside" && bash "$script" 2>&1) && rc=0 || rc=$?
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    [[ $(wc -l <<<"$out") -eq 21 ]] || fail "expected one line per check"
    ! grep -Eqi 'unbound|traceback|syntax error|line [0-9]+:' <<<"$out" || fail "stack trace leaked"
}

doctor_does_not_call_an_unusable_config_no_board() {
    echo '{"schema":9,"repo":{"owner":"a","name":"b"},"baseBranch":"main","board":{"owner":"a","projects":[2]}}' > .codeo/config.json
    run
    grep -q '^fail gh-scopes: skipped: config is unusable' <<<"$out" || fail "gh-scopes masked: $out"
    grep -q '^fail board: skipped: config is unusable' <<<"$out" || fail "board masked: $out"
}

doctor_accepts_a_token_that_sends_no_scopes_header() {
    echo "$healthy" > .codeo/config.json
    GH_NO_SCOPES_HEADER=1 run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -q '^ok gh-scopes: cannot verify scopes for this token type; the board check decides' <<<"$out" || fail "no unverifiable-scopes line"
}

doctor_names_the_right_command_when_build_is_empty() {
    jq '.suites[0].build = "" | .suites[0].test = "no-such-tool-xyz"' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^fail suites: not installed or unset: s:(no command) s:no-such-tool-xyz$' <<<"$out" || fail "wrong report: $out"
}

doctor_encodes_a_slash_in_the_base_branch() {
    jq '.baseBranch = "release/1.x"' <<<"$healthy" > .codeo/config.json
    : > "$work/gh.log"
    GH_LOG="$work/gh.log" run
    grep -q 'rules/branches/release%2F1.x' "$work/gh.log" || fail "branch not encoded: $(cat "$work/gh.log")"
}

doctor_requires_bash_4_3() {
    echo "$healthy" > .codeo/config.json
    printf 'BASH_VERSION=4.2.46\(2\)-release\n' > "$work/old-bash-env"
    out=$(BASH_ENV="$work/old-bash-env" bash "$script" 2>&1) && rc=0 || rc=$?
    [[ $rc -ne 0 ]] || fail "bash 4.2 accepted"
    grep -q '^fail deps: .*bash>=4.3' <<<"$out" || fail "no deps failure: $out"
    printf 'BASH_VERSION=4.3.0\(1\)-release\n' > "$work/old-bash-env"
    out=$(BASH_ENV="$work/old-bash-env" bash "$script" 2>&1) && rc=0 || rc=$?
    [[ $rc -eq 0 ]] || fail "bash 4.3 refused: $out"
}

# The network reads run in the background: with every gh call taking a second, the run takes well under the sum.
doctor_network_reads_run_in_parallel() {
    local calls elapsed
    echo "$healthy" > .codeo/config.json
    : > "$work/gh.log"
    SECONDS=0
    GH_DELAY=1 GH_LOG="$work/gh.log" run
    elapsed=$SECONDS
    calls=$(wc -l < "$work/gh.log")
    [[ $calls -ge 6 ]] || fail "expected the stub gh to be called at least 6 times, got $calls: $out"
    (( 3 * elapsed < 2 * calls )) || fail "the reads ran in series: $calls calls took $elapsed s"
}

doctor_output_is_the_same_with_parallel_reads() {
    local fast slow
    echo "$pinned" > .codeo/config.json
    GH_DELAY=0 run; fast=$out
    GH_DELAY=1 run; slow=$out
    [[ $fast == "$slow" ]] || fail "plain output differs with slow reads: $(diff <(echo "$fast") <(echo "$slow"))"
    GH_DELAY=0 run --markdown; fast=$out
    GH_DELAY=1 run --markdown; slow=$out
    [[ $fast == "$slow" ]] || fail "markdown output differs with slow reads: $(diff <(echo "$fast") <(echo "$slow"))"
}

doctor_a_failed_background_read_gives_the_same_fail_rows() {
    echo "$healthy" > .codeo/config.json
    GH_AUTH_FAIL=1 run
    grep -q '^fail gh-auth: gh api user failed: ' <<<"$out" || fail "no gh-auth failure: $out"
    GH_RULESET_LIST_FAIL=1 run
    grep -q '^fail ruleset-bypass: could not read rulesets' <<<"$out" || fail "no ruleset-bypass failure: $out"
    GH_FIELDS_FAIL=1 run
    grep -q '^fail board: cannot read the fields' <<<"$out" || fail "no board failure: $out"
}

doctor_removes_its_scratch_directory() {
    echo "$healthy" > .codeo/config.json
    rm -rf "$work/tmp"; mkdir "$work/tmp"
    TMPDIR="$work/tmp" run
    [[ -z $(ls -A "$work/tmp") ]] || fail "doctor left files in TMPDIR: $(ls -A "$work/tmp")"
}

doctor_exit_does_not_wait_for_a_read_nobody_consumed() {
    local plain
    echo "$healthy" > .codeo/config.json
    run; plain=$out
    SECONDS=0
    GH_SLOW_CONTENTS=1 run
    (( SECONDS < 15 )) || fail "doctor waited $SECONDS s for a read it never used"
    [[ $out == "$plain" ]] || fail "output changed with a slow unused read: $(diff <(echo "$plain") <(echo "$out"))"
}

doctor_serial_reads_give_the_same_output() {
    local par ser
    echo "$pinned" > .codeo/config.json
    run; par=$out
    CODEO_DOCTOR_SERIAL_READS=1 run; ser=$out
    [[ $par == "$ser" ]] || fail "serial reads changed the output: $(diff <(echo "$par") <(echo "$ser"))"
    CODEO_DOCTOR_SERIAL_READS=1 run --markdown; ser=$out
    run --markdown
    [[ $out == "$ser" ]] || fail "serial reads changed the markdown output"
    GH_FIELDS_FAIL=1 CODEO_DOCTOR_SERIAL_READS=1 run
    grep -q '^fail board: cannot read the fields' <<<"$out" || fail "serial path lost a fail row: $out"
}

doctor_falls_back_to_tmp_when_tmpdir_is_unusable() {
    local good
    echo "$healthy" > .codeo/config.json
    run; good=$out
    TMPDIR="$work/no-such-dir/x" run
    [[ $out == "$good" ]] || fail "output changed with an unusable TMPDIR: $(diff <(echo "$good") <(echo "$out"))"
}

# Overlay and plugin checks. Each case clears what it made so the others see a bare project.
reg="$work/points.tsv"
printf 'plan\tplan-shape\tdefault\nplan\twiki-rules\tdefault\ninit\thost-workflow\tdefault\n' > "$reg"

doctor_overlays_ok_when_none() {
    echo "$healthy" > .codeo/config.json
    CODEO_EXTENSION_POINTS="$reg" run
    grep -q '^ok overlays: none$' <<<"$out" || fail "no 'none' line: $out"
}

doctor_overlays_ok_counts_sections() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .codeo/overlays
    printf '## plan-shape\nx\n\n## wiki-rules\ny\n' > .codeo/overlays/plan.md
    printf '## host-workflow\nz\n' > .codeo/overlays/init.md
    CODEO_EXTENSION_POINTS="$reg" run
    rm -rf .codeo/overlays
    grep -q '^ok overlays: 3 section(s) in 2 file(s)$' <<<"$out" || fail "wrong count: $out"
}

doctor_overlays_fail_names_file_section_and_known_points() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .codeo/overlays
    printf '## plan-shape\nx\n## plan-shpae\ny\n' > .codeo/overlays/plan.md
    printf '## anything\n' > .codeo/overlays/nosuch.md
    CODEO_EXTENSION_POINTS="$reg" run
    rm -rf .codeo/overlays
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail overlays: .*plan.md: ## plan-shpae is not an extension point of plan (known: plan-shape, wiki-rules)' <<<"$out" || fail "no section failure: $out"
    grep -q 'nosuch.md: no extension points for skill nosuch' <<<"$out" || fail "no unknown-skill failure: $out"
    [[ $(wc -l <<<"$out") -eq 21 ]] || fail "overlays must stay one line: $out"
}

doctor_superpowers_fail_with_install_command() {
    echo "$healthy" > .codeo/config.json
    echo '{"version":2,"plugins":{"other@m":[{}]}}' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qF 'fail superpowers: not installed; install it with: claude plugin install superpowers@superpowers-marketplace' <<<"$out" || fail "no install line: $out"
}

doctor_superpowers_ok_when_present() {
    echo "$healthy" > .codeo/config.json
    echo '{"version":2,"plugins":{"superpowers@superpowers-marketplace":[{}]}}' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    grep -q '^ok superpowers: installed$' <<<"$out" || fail "not ok: $out"
}

doctor_superpowers_undetectable_is_not_a_fail() {
    echo "$healthy" > .codeo/config.json
    CODEO_PLUGINS_FILE="$work/absent.json" run
    grep -q '^ok superpowers: cannot verify$' <<<"$out" || fail "absent file: $out"
    echo 'not json' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    grep -q '^ok superpowers: cannot verify$' <<<"$out" || fail "bad json: $out"
}

doctor_overlays_ok_with_trailing_whitespace_and_crlf() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .codeo/overlays
    printf '## plan-shape  \r\nx\r\n' > .codeo/overlays/plan.md
    CODEO_EXTENSION_POINTS="$reg" run
    rm -rf .codeo/overlays
    grep -q '^ok overlays: 1 section(s) in 1 file(s)$' <<<"$out" || fail "false fail: $out"
}

doctor_overlays_fail_on_a_duplicate_section() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .codeo/overlays
    printf '## plan-shape\nx\n## plan-shape\ny\n' > .codeo/overlays/plan.md
    CODEO_EXTENSION_POINTS="$reg" run
    rm -rf .codeo/overlays
    grep -q '^fail overlays: plan.md: duplicate section ## plan-shape' <<<"$out" || fail "no duplicate failure: $out"
    [[ $(wc -l <<<"$out") -eq 21 ]] || fail "overlays must stay one line: $out"
}

doctor_overlays_hint_at_a_double_space_heading() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .codeo/overlays
    printf '##  wiki-rules\nx\n' > .codeo/overlays/plan.md
    CODEO_EXTENSION_POINTS="$reg" run
    rm -rf .codeo/overlays
    grep -q "exactly '## <point>' with one space" <<<"$out" || fail "no hint: $out"
}

doctor_superpowers_json_without_plugins_key_is_not_a_fail() {
    echo "$healthy" > .codeo/config.json
    echo '{"version":2}' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    grep -q '^ok superpowers: cannot verify$' <<<"$out" || fail "no-plugins-key: $out"
}

doctor_superpowers_reads_claude_config_dir() {
    echo "$healthy" > .codeo/config.json
    mkdir -p "$work/cc/plugins"
    echo '{"plugins":{"superpowers@x":[]}}' > "$work/cc/plugins/installed_plugins.json"
    CLAUDE_CONFIG_DIR="$work/cc" run
    grep -q '^ok superpowers: installed$' <<<"$out" || fail "not installed under CLAUDE_CONFIG_DIR: $out"
    echo '{"plugins":{"other@x":[]}}' > "$work/cc/plugins/installed_plugins.json"
    CLAUDE_CONFIG_DIR="$work/cc" run
    grep -q '^fail superpowers: not installed' <<<"$out" || fail "no not-installed line: $out"
}

doctor_superpowers_unreadable_file_under_claude_config_dir_cannot_verify() {
    echo "$healthy" > .codeo/config.json
    export CODEO_PLUGINS_FILE="$work/plugins-ok.json"
    echo '{"plugins":{"superpowers@x":[]}}' > "$CODEO_PLUGINS_FILE"
    run
    grep -q '^ok superpowers: installed$' <<<"$out" || fail "baseline does not see superpowers installed: $out"
    local base=$rc
    unset CODEO_PLUGINS_FILE
    mkdir -p "$work/cc2/plugins"
    echo 'not json' > "$work/cc2/plugins/installed_plugins.json"
    CLAUDE_CONFIG_DIR="$work/cc2" run
    grep -q '^ok superpowers: cannot verify$' <<<"$out" || fail "bad json under CLAUDE_CONFIG_DIR: $out"
    [[ $rc -eq $base ]] || fail "rc $rc differs from healthy baseline $base: $out"
}

codename_line() { # $1 = JSON for .codename, or "" for none; runs doctor, sets out and rc
    if [[ -n $1 ]]; then
        jq --argjson c "$1" '. + {codename: $c}' <<<"$healthy" > .codeo/config.json
    else
        echo "$healthy" > .codeo/config.json
    fi
    run
}

doctor_codename_ok_when_valid() {
    local c
    for c in '"ab"' '"widgets"' '"my-project-2"'; do
        codename_line "$c"
        grep -qxF "ok codename: ${c//\"/}" <<<"$out" || fail "valid codename $c: $out"
    done
}

doctor_codename_ok_when_not_set() {
    codename_line ""
    grep -qx 'ok codename: not set' <<<"$out" || fail "unset codename: $out"
    [[ $rc -eq 0 ]] || fail "expected exit 0 without a codename, got $rc"
}

doctor_codename_fails_when_malformed() {
    local c
    for c in '""' '7' 'null' '["a"]' '"Widgets"' '"a--b"' '"-ab"' '"ab-"' '"9lives"' '"a"' '"abcdefghijklmnopqrstuvwxyzabcde"'; do
        codename_line "$c"
        [[ $rc -ne 0 ]] || fail "expected non-zero for codename $c"
        grep -q '^fail codename: ' <<<"$out" || fail "no fail codename line for $c: $out"
    done
    codename_line '"a--b"'
    grep -q '^fail codename: "a--b" is not valid' <<<"$out" || fail "value not quoted: $out"
    codename_line '7'
    grep -qx 'fail codename: must be a string, found number' <<<"$out" || fail "type not named: $out"
}

doctor_codename_is_skipped_when_the_config_is_unusable() {
    echo '{ not json' > .codeo/config.json
    run
    grep -qx 'fail codename: skipped: config is unusable' <<<"$out" || fail "unusable config: $out"
}

doctor_priority_labels_ok_when_all_four_exist() {
    jq '.issue.priority = true' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -q '^ok priority-labels: all four exist' <<<"$out" || fail "no priority-labels line: $out"
    [[ $(wc -l <<<"$out") -eq 22 ]] || fail "expected twenty-two lines: $out"
}

doctor_priority_labels_fail_names_the_missing_one() {
    jq '.issue.priority = true' <<<"$healthy" > .codeo/config.json
    GH_LABELS=$'priority: blocker\npriority: high\npriority: medium' run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail priority-labels: missing: priority: low' <<<"$out" || fail "no missing line: $out"
    grep -qF "label create 'priority: low'" <<<"$out" || fail "no create command: $out"
}

doctor_priority_labels_fail_when_labels_cannot_be_read() {
    jq '.issue.priority = true' <<<"$healthy" > .codeo/config.json
    GH_LABELS_FAIL=1 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qx "fail priority-labels: cannot read the repository's labels" <<<"$out" || fail "no read failure: $out"
}

doctor_priority_labels_say_nothing_when_off() {
    local v
    for v in 'false' '"true"' 'null' ''; do
        if [[ -n $v ]]; then jq --argjson v "$v" '.issue.priority = $v' <<<"$healthy" > .codeo/config.json
        else echo "$healthy" > .codeo/config.json; fi
        GH_LABELS_FAIL=1 run
        [[ $rc -eq 0 ]] || fail "expected exit 0 for '$v', got $rc: $out"
        ! grep -q 'priority-labels' <<<"$out" || fail "line printed for '$v': $out"
        [[ $(wc -l <<<"$out") -eq 21 ]] || fail "expected twenty-one lines for '$v': $out"
    done
}

doctor_priority_labels_say_nothing_when_the_config_is_unusable() {
    echo '{ not json' > .codeo/config.json
    run
    ! grep -q 'priority-labels' <<<"$out" || fail "line printed: $out"
    jq '.issue.priority = true | .schema = 9' <<<"$healthy" > .codeo/config.json
    GH_LABELS_FAIL=1 run
    ! grep -q 'priority-labels' <<<"$out" || fail "line printed for schema 9: $out"
}

doctor_priority_create_command_works_with_a_space_in_the_plugin_path() {
    jq '.issue.priority = true' <<<"$healthy" > .codeo/config.json
    mkdir -p "$work/my plugin"
    cp -R "$plugin_root/scripts" "$plugin_root/lib" "$work/my plugin/"
    printf '#!/usr/bin/env bash\necho "ran: $*"\n' > "$work/my plugin/scripts/github.sh"
    local o cmd
    o=$(GH_LABELS=$'priority: blocker\npriority: high\npriority: medium' bash "$work/my plugin/scripts/doctor.sh" 2>&1) || true
    cmd=$(grep '^fail priority-labels:' <<<"$o" | sed 's/.*create each with: //')
    [[ -n $cmd ]] || fail "no create command: $o"
    [[ $(bash -c "$cmd" 2>&1) == "ran: label create priority: low" ]] || fail "command broke on the space: $cmd"
}

doctor_fails_containers_without_the_plugin_pin() {
    jq '.codename = "widgets"' <<<"$healthy" > .codeo/config.json
    bash "$plugin_root/scripts/containers.sh" >/dev/null || fail "render failed"
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail containers: the container scripts are present but .codeo/config.json has no plugin.repo and plugin.ref, so the container cannot install codeo; set them (see docs/container-templates.md in the codeo plugin ('"$plugin_root"'/docs/container-templates.md))' <<<"$out" || fail "no pin failure"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' .codeo/config.json > .codeo/config.json.new && mv .codeo/config.json.new .codeo/config.json
    run
    grep -q '^ok containers' <<<"$out" || fail "pinned project not ok"
    jq '.plugin = {repo: "o/codeo"}' .codeo/config.json > .codeo/config.json.new && mv .codeo/config.json.new .codeo/config.json
    run
    grep -qF "has no plugin.ref, so the container" <<<"$out" || fail "half pin (ref missing): $out"
    row=$(grep '^fail containers' <<<"$out")
    [[ $row != *plugin.repo* ]] || fail "names the present key: $out"
    grep -qF "cannot install codeo; set it (see" <<<"$out" || fail "one key says set it: $out"
    jq '.plugin = {ref: "v1"}' .codeo/config.json > .codeo/config.json.new && mv .codeo/config.json.new .codeo/config.json
    run
    grep -qF "has no plugin.repo, so the container" <<<"$out" || fail "half pin (repo missing): $out"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' .codeo/config.json > .codeo/config.json.new && mv .codeo/config.json.new .codeo/config.json
    echo "# x" >> .devcontainer/codeo
    jq 'del(.plugin)' .codeo/config.json > .codeo/config.json.new && mv .codeo/config.json.new .codeo/config.json
    run
    grep -q '^fail containers: locally edited: .*; the container scripts are present but' <<<"$out" || fail "both problems not reported"
    grep -qF "refresh with: bash $plugin_root/scripts/containers.sh --force" <<<"$out" || fail "refresh path: $out"
    rm -rf .devcontainer .sbx .codeo/overlays
}

image_project() { # opts in to a container; image-check.sh copied in, Dockerfile present
    echo "$healthy" > .codeo/config.json
    mkdir -p .devcontainer/scripts
    cp "$plugin_root/.devcontainer/scripts/image-check.sh" .devcontainer/scripts/
    printf "FROM x\n" > .devcontainer/Dockerfile
    : > "$work/in-container"
    export CODEO_DOCKERENV="$work/in-container" CODEO_CMD_MODE=issue
    unset CODEO_IMAGE_DOCKERFILE_SHA256 CODEO_IMAGE_REF
}
image_cleanup() {
    rm -rf .devcontainer
    export CODEO_DOCKERENV="$work/no-dockerenv"
    unset CODEO_CMD_MODE CODEO_IMAGE_DOCKERFILE_SHA256 CODEO_IMAGE_REF
}

doctor_image_fails_on_a_dockerfile_mismatch_with_the_fix() {
    image_project
    CODEO_IMAGE_DOCKERFILE_SHA256=$(printf "other" | sha256sum | cut -d" " -f1) CODEO_IMAGE_REF=abc1234 run
    local want=$(printf "other" | sha256sum | cut -c1-12) folder fix
    folder=$(basename "$PWD")
    if [[ $folder == *-home ]]; then
        fix="codeo home --rebuild"
    elif [[ $folder =~ -([0-9]+)$ ]]; then
        fix="codeo issue ${BASH_REMATCH[1]} --container --rebuild"
    else
        fix="codeo home --rebuild, or codeo issue <N> --container --rebuild in an issue container"
    fi
    grep -q "^fail image: the image was built from a different Dockerfile.*image $want, built from abc1234; clone $(sha256sum .devcontainer/Dockerfile | cut -c1-12)): rebuild it with $fix\$" <<<"$out" || fail "no image failure: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    image_cleanup
}

doctor_image_is_ok_when_the_hashes_match() {
    image_project
    CODEO_IMAGE_DOCKERFILE_SHA256=$(sha256sum .devcontainer/Dockerfile | cut -d" " -f1) CODEO_IMAGE_REF=abc1234 run
    grep -q "^ok image: the Dockerfile matches the image's ($(sha256sum .devcontainer/Dockerfile | cut -c1-12), built from abc1234)" <<<"$out" || fail "no ok image: $out"
    image_cleanup
}

doctor_image_unrecorded_is_ok_and_says_a_rebuild_adds_it() {
    image_project
    run
    grep -q "^ok image: cannot verify, the image records no Dockerfile hash: a rebuild adds the record (codeo .*rebuild.*)\$" <<<"$out" || fail "unrecorded: $out"
    image_cleanup
}

doctor_image_other_route_is_ok_and_says_why() {
    image_project
    CODEO_CMD_MODE= run
    grep -q "^ok image: cannot verify, this image was not built by codeo-container.sh\$" <<<"$out" || fail "other route: $out"
    image_cleanup
}

doctor_prints_no_image_row_outside_a_container() {
    image_project
    CODEO_DOCKERENV="$work/absent" CODEO_CONTAINERENV="$work/absent2" CODEO_IMAGE_DOCKERFILE_SHA256=deadbeef run
    ! grep -q " image:" <<<"$out" || fail "row outside a container: $out"
    image_cleanup
}

doctor_prints_no_image_row_in_a_sandbox() {
    image_project
    : > "$work/mark"
    CODEO_SANDBOX_MARK="$work/mark" CODEO_IMAGE_DOCKERFILE_SHA256=deadbeef run
    ! grep -q " image:" <<<"$out" || fail "row in a sandbox: $out"
    image_cleanup
}

doctor_prints_no_image_row_without_the_script() {
    image_project
    rm .devcontainer/scripts/image-check.sh
    CODEO_IMAGE_DOCKERFILE_SHA256=deadbeef run
    ! grep -q " image:" <<<"$out" || fail "row without the script: $out"
    image_cleanup
}

containers_project_with_pin() {
    jq '.codename = "widgets" | .plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    bash "$plugin_root/scripts/containers.sh" >/dev/null || fail "render failed"
}

doctor_containers_newer_only_is_ok_and_names_no_force() {
    containers_project_with_pin
    sed -i '2s/.*/# codeo-template: 9/' .devcontainer/codeo-host.sh
    run
    grep -q '^ok containers' <<<"$out" || fail "newer only not ok: $out"
    grep -qF '.devcontainer/codeo-host.sh' <<<"$out" || fail "newer file not named: $out"
    line=$(grep '^ok containers' <<<"$out")
    grep -qF 'plugin.ref' <<<"$line" || fail "containers line does not name plugin.ref: $out"
    ! grep -qF -- '--force' <<<"$line" || fail "--force on the containers line: $line"
    ! grep -qF -- '--force' <<<"$out" || fail "--force printed with a newer file: $out"
    rm -rf .devcontainer .sbx .codeo/overlays
}

doctor_containers_older_names_the_refresh() {
    containers_project_with_pin
    sed -i 2d .devcontainer/codeo-track.sh
    run
    grep -q '^fail containers' <<<"$out" || fail "older not a failure: $out"
    grep -qF "older than the plugin's templates or missing: .devcontainer/codeo-track.sh" <<<"$out" || fail "older clause: $out"
    grep -qF "refresh with: bash $plugin_root/scripts/containers.sh --force" <<<"$out" || fail "refresh path: $out"
    rm -rf .devcontainer .sbx .codeo/overlays
}

doctor_containers_edited_is_named() {
    containers_project_with_pin
    echo "# x" >> .devcontainer/codeo-container.sh
    run
    grep -q '^fail containers' <<<"$out" || fail "edited not a failure: $out"
    grep -qF "locally edited: .devcontainer/codeo-container.sh" <<<"$out" || fail "edited clause: $out"
    line=$(grep '^fail containers' <<<"$out")
    grep -qF "refresh with: bash $plugin_root/scripts/containers.sh --force" <<<"$line" || fail "edited refresh command: $out"
    rm -rf .devcontainer .sbx .codeo/overlays
}

doctor_containers_newer_and_older_names_no_force() {
    containers_project_with_pin
    sed -i '2s/.*/# codeo-template: 9/' .devcontainer/codeo-host.sh
    sed -i 2d .devcontainer/codeo-track.sh
    run
    grep -q '^fail containers' <<<"$out" || fail "mixed not a failure: $out"
    grep -qF "older than the plugin's templates or missing: .devcontainer/codeo-track.sh" <<<"$out" || fail "older clause: $out"
    grep -qF "newer than this plugin's templates: .devcontainer/codeo-host.sh" <<<"$out" || fail "newer clause: $out"
    line=$(grep '^fail containers' <<<"$out")
    ! grep -qF -- '--force' <<<"$line" || fail "--force on the containers line: $line"
    ! grep -qF -- '--force' <<<"$out" || fail "--force printed with a newer file: $out"
    rm -rf .devcontainer .sbx .codeo/overlays
}

doctor_containers_newer_and_missing_names_the_plain_run() {
    containers_project_with_pin
    sed -i '2s/.*/# codeo-template: 9/' .devcontainer/codeo-host.sh
    rm .sbx/codeo-sandbox.sh
    run
    line=$(grep '^fail containers' <<<"$out") || fail "not a failure: $out"
    grep -qF "missing: .sbx/codeo-sandbox.sh" <<<"$line" || fail "missing clause: $line"
    grep -qF "newer than this plugin's templates: .devcontainer/codeo-host.sh" <<<"$line" || fail "newer clause: $line"
    grep -qF "run: bash $plugin_root/scripts/containers.sh (it writes only absent files)" <<<"$line" || fail "plain run not named: $line"
    ! grep -qF -- '--force' <<<"$out" || fail "--force printed with a newer file: $out"
    rm -rf .devcontainer .sbx .codeo/overlays
}

plugin_version=$(jq -r .version "$plugin_root/.claude-plugin/plugin.json")

doctor_plugin_pin_ok_when_the_pin_is_this_plugin() {
    jq --arg r "v$plugin_version" '.plugin = {repo: "o/codeo", ref: $r}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -q '^ok plugin-pin: ' <<<"$out" || fail "no ok plugin-pin line: $out"
}

doctor_plugin_pin_fails_on_an_older_or_newer_pin() {
    local ref line
    for ref in v0.0.1 v99.0.0; do
        jq --arg r "$ref" '.plugin = {repo: "o/codeo", ref: $r}' <<<"$healthy" > .codeo/config.json
        run
        [[ $rc -ne 0 ]] || fail "expected non-zero for $ref"
        line=$(grep '^fail plugin-pin: ' <<<"$out") || fail "no fail plugin-pin for $ref: $out"
        [[ $line == *"${ref#v}"* && $line == *"$plugin_version"* ]] || fail "versions not named for $ref: $line"
        [[ $line == *docs/updating.md* ]] || fail "no pointer to docs/updating.md: $line"
        if [[ $ref == v99.0.0 ]]; then
            [[ $line == *"install the pinned release"* ]] || fail "no install advice for $ref: $line"
            [[ $line == *"install.sh | bash -s -- --plugin-only --version $ref"* ]] || fail "no install command for $ref: $line"
        else
            [[ $line == *"move"*plugin.ref*".claude/settings.json"*"v$plugin_version"* ]] || fail "no move-the-pin advice for $ref: $line"
            [[ $line != *curl* && $line != *"install the pinned release"* ]] || fail "newer plugin told to downgrade: $line"
            [[ $line == *"the pin is behind, so move it forward instead of downgrading: set plugin.ref to v$plugin_version; when plugin.sha is set, set it to the commit v$plugin_version points at (not to the tag), or remove it; set ref under extraKnownMarketplaces.codeo.source in .claude/settings.json to v$plugin_version; commit (see docs/updating.md, Moving a project's pin)" ]] || fail "behind message differs: $line"
        fi
        [[ $(wc -l <<<"$out") -eq 21 ]] || fail "other checks did not print: $out"
        grep -q '^ok config: ' <<<"$out" || fail "config line missing: $out"
    done
}

doctor_plugin_pin_install_command_uses_the_configured_repo() {
    local line
    jq '.plugin = {repo: "acme/codeo", ref: "v99.0.0"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(grep '^fail plugin-pin: ' <<<"$out") || fail "no fail: $out"
    [[ $line == *acme/codeo/main/install.sh* && $line != *kbajpai/codeo* ]] || fail "repo not used: $line"
    jq '.plugin = {ref: "v99.0.0"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(grep '^fail plugin-pin: ' <<<"$out") || fail "no fail: $out"
    [[ $line == *kbajpai/codeo/main/install.sh* ]] || fail "default repo missing: $line"
}

doctor_plugin_pin_remedy_has_a_private_form() {
    local line
    jq '.plugin = {ref: "v99.0.0"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(grep '^fail plugin-pin: ' <<<"$out") || fail "no fail: $out"
    [[ $line == *"install.sh | bash -s -- --plugin-only --version v99.0.0"* ]] || fail "public command changed: $line"
    [[ $line == *"for a private repository: gh api 'repos/kbajpai/codeo/contents/install.sh?ref=main' -H 'Accept: application/vnd.github.raw' | bash -s -- --plugin-only --version v99.0.0"* ]] || fail "no private form: $line"
    [[ $line == *docs/updating.md* ]] || fail "tail lost: $line"
    [[ $(wc -l <<<"$out") -eq 21 ]] || fail "line count changed: $out"
    jq '.plugin = {repo: "acme/codeo", ref: "v99.0.0"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(grep '^fail plugin-pin: ' <<<"$out") || fail "no fail: $out"
    [[ $line == *"'repos/acme/codeo/contents/"* ]] || fail "configured repo not used: $line"
    [[ $(wc -l <<<"$out") -eq 21 ]] || fail "line count changed: $out"
}

doctor_config_keys_rejects_a_flat_dotted_key() {
    local line
    jq '. + {"plugin.ref": "v9.9.9"}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero: $out"
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key plugin.ref'*'"plugin.ref" is a flat key'*'plugin → ref'* ]] || fail "plugin.ref: $out"
    jq '. + {"models.subagent": "haiku"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key models.subagent'*'flat key'* ]] || fail "models.subagent: $out"
    jq '.environment = {"hooks.start": "x"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key environment.hooks.start'*'nest it as environment → hooks → start'* ]] || fail "environment hooks.start: $out"
    [[ $line != *'hooks → start'*'hooks → start'* && $line != *'nest it as hooks'* ]] || fail "parent dropped: $line"
    jq '. + {"foo.bar": "x"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key foo.bar'* && $line != *'nest it'* ]] || fail "foo.bar must get no hint: $out"
    jq '.plugin = {ref: "v1.0.0"} | .models = {subagent: "haiku"} | .labelTypes = {"a.b": "feat"} | .board.statuses = {"x.y": "z"}' <<<"$healthy" > .codeo/config.json
    run
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "nested/free map: $out"
}

doctor_plugin_pin_cannot_verify_a_ref_that_is_not_a_tag() {
    local ref
    for ref in main 3f2a9c1 v1.0 v1.0.0-rc1; do
        jq --arg r "$ref" '.plugin = {repo: "o/codeo", ref: $r}' <<<"$healthy" > .codeo/config.json
        run
        grep -qxF "ok plugin-pin: cannot verify, plugin.ref \"$ref\" is not a vX.Y.Z tag" <<<"$out" || fail "no cannot-verify for $ref: $out"
    done
}

doctor_plugin_pin_ok_when_not_pinned() {
    echo "$healthy" > .codeo/config.json
    run
    grep -qx 'ok plugin-pin: not pinned' <<<"$out" || fail "no key: $out"
    jq '.plugin = {repo: "o/codeo"}' <<<"$healthy" > .codeo/config.json
    run
    grep -qx 'ok plugin-pin: not pinned' <<<"$out" || fail "no ref: $out"
}

doctor_plugin_pin_is_skipped_when_the_config_is_unusable() {
    echo '{ not json' > .codeo/config.json
    run
    grep -qx 'fail plugin-pin: skipped: config is unusable' <<<"$out" || fail "unusable config: $out"
}

doctor_plugin_pin_cannot_verify_an_unreadable_plugin_version() {
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    local copy="$work/noversion"
    mkdir -p "$copy"
    cp -R "$plugin_root/scripts" "$plugin_root/lib" "$copy/"
    out=$(bash "$copy/scripts/doctor.sh" 2>&1) || true
    grep -qxF "ok plugin-pin: cannot verify, this plugin's version is unreadable" <<<"$out" || fail "unreadable version: $out"
}

doctor_plugin_pin_cannot_verify_a_development_plugin_version() {
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    local copy="$work/devversion"
    mkdir -p "$copy/.claude-plugin"
    cp -R "$plugin_root/scripts" "$plugin_root/lib" "$copy/"
    jq '.version = "1.0.14-dev"' "$plugin_root/.claude-plugin/plugin.json" > "$copy/.claude-plugin/plugin.json"
    out=$(bash "$copy/scripts/doctor.sh" 2>&1) || true
    grep -qxF "ok plugin-pin: cannot verify, this plugin's version (1.0.14-dev) is not a release version" <<<"$out" || fail "development version: $out"
}

plugin_allow_row() { grep '^[a-z]* plugin-allow: ' <<<"$out" || true; }

doctor_plugin_allow_is_ok_when_not_pinned() {
    echo "$healthy" > .codeo/config.json
    run
    grep -qx 'ok plugin-allow: not pinned' <<<"$out" || fail "not pinned: $out"
    echo '{ not json' > .codeo/config.json
    run
    grep -qx 'fail plugin-allow: skipped: config is unusable' <<<"$out" || fail "unusable config: $out"
}

doctor_plugin_allow_is_ok_for_an_allowed_pin() {
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    run
    grep -qx 'ok plugin-allow: o/codeo@v1.0.0' <<<"$out" || fail "plain pin: $out"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    run
    grep -qx 'ok plugin-allow: o/codeo@v1.0.0, cannot verify plugin.sha (the tag could not be looked up)' <<<"$out" || fail "with sha: $out"
}

# A scratch repository with an annotated tag v1.0.0; sets tag_sha to the commit the tag peels to.
make_tag_repo() {
    rm -rf "$work/tagged"
    git init -q "$work/tagged"
    git -C "$work/tagged" -c user.name=t -c user.email=t@t commit -q --allow-empty -m seed
    git -C "$work/tagged" -c user.name=t -c user.email=t@t tag -a v1.0.0 -m release
    tag_sha=$(git -C "$work/tagged" rev-parse 'v1.0.0^{commit}')
}

doctor_plugin_allow_fails_a_sha_the_tag_does_not_resolve_to() {
    make_tag_repo
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    CODEO_PLUGIN_URL="$work/tagged" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF "fail plugin-allow: plugin.sha does not match the tag v1.0.0 (it resolves to $tag_sha); set plugin.sha to it or remove plugin.sha" <<<"$out" || fail "mismatch: $(plugin_allow_row)"
    jq --arg s "$tag_sha" '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: $s}' <<<"$healthy" > .codeo/config.json
    CODEO_PLUGIN_URL="$work/tagged" run
    grep -qxF 'ok plugin-allow: o/codeo@v1.0.0, plugin.sha set' <<<"$out" || fail "matching sha: $(plugin_allow_row)"
}

doctor_plugin_allow_cannot_verify_the_sha_when_the_tag_cannot_be_looked_up() {
    make_tag_repo
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    CODEO_PLUGIN_URL="$work/no-such-release.git" run
    grep -qxF 'ok plugin-allow: o/codeo@v1.0.0, cannot verify plugin.sha (the tag could not be looked up)' <<<"$out" || fail "unreachable: $(plugin_allow_row)"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.1", sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    CODEO_PLUGIN_URL="$work/tagged" run
    grep -qxF 'ok plugin-allow: o/codeo@v1.0.1, cannot verify plugin.sha (the tag could not be looked up)' <<<"$out" || fail "missing tag: $(plugin_allow_row)"
}

doctor_plugin_allow_fails_a_repo_off_the_base_allow_list() {
    jq '.plugin = {repo: "evil/codeo", ref: "v1.0.0", allow: ["evil/codeo"]}' <<<"$healthy" > .codeo/config.json
    base_json='{"plugin":{"repo":"o/codeo","allow":["o/codeo"]}}' run
    base_json=""
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qx 'fail plugin-allow: plugin.repo evil/codeo is not in the allow-list on origin/main' <<<"$out" || fail "off the list: $(plugin_allow_row)"
    jq '.plugin = {repo: "o/codeo", ref: "main"}' <<<"$healthy" > .codeo/config.json
    run
    grep -qx 'fail plugin-allow: plugin.ref main is not a vN.N.N tag' <<<"$out" || fail "bad ref: $(plugin_allow_row)"
    jq '.plugin = {repo: "../x", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    run
    grep -qx 'fail plugin-allow: plugin.repo ../x is not owner/name' <<<"$out" || fail "bad repo: $(plugin_allow_row)"
}

doctor_plugin_allow_fails_when_the_base_config_is_unreadable() {
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    base_json=NONE run
    grep -qx 'fail plugin-allow: cannot read origin/HEAD:.codeo/config.json' <<<"$out" || fail "no origin: $(plugin_allow_row)"
    base_json='not json' run
    grep -qx 'fail plugin-allow: cannot read origin/main:.codeo/config.json' <<<"$out" || fail "bad json: $(plugin_allow_row)"
    base_json=""
}

# refs/remotes/origin/HEAD unset: doctor asks origin which branch is the default (as plugins.sh does), then reads the
# local origin/<branch>; it never fetches.
doctor_plugin_allow_asks_origin_when_origin_head_is_unset() {
    rm -rf "$work/origin.git" "$work/origin-seed"
    git init -q -b main "$work/origin-seed"
    git -C "$work/origin-seed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m seed
    git clone -q --bare "$work/origin-seed" "$work/origin.git"
    git remote add origin "$work/origin.git"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    origin_head_unset=1 base_json='{"plugin":{"repo":"o/codeo"}}' run
    origin_head_unset=""; base_json=""
    git remote remove origin
    grep -qx 'ok plugin-allow: o/codeo@v1.0.0' <<<"$out" || fail "origin asked: $(plugin_allow_row)"
}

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

# Stock macOS has no `timeout`: the ls-remote fallback runs without it, as scripts/live.sh does.
doctor_plugin_allow_asks_origin_without_timeout() {
    local nobin
    nobin=$(path_without "$work/no-timeouts-pa" timeout gtimeout)
    rm -rf "$work/origin.git" "$work/origin-seed"
    PATH="$nobin" command -v timeout >/dev/null 2>&1 && fail "the test PATH still has timeout"
    PATH="$nobin" command -v gtimeout >/dev/null 2>&1 && fail "the test PATH still has gtimeout"
    git init -q -b main "$work/origin-seed"
    git -C "$work/origin-seed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m seed
    git clone -q --bare "$work/origin-seed" "$work/origin.git"
    git remote add origin "$work/origin.git"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    PATH="$nobin" origin_head_unset=1 base_json='{"plugin":{"repo":"o/codeo"}}' run
    origin_head_unset=""; base_json=""
    git remote remove origin
    grep -qx 'ok plugin-allow: o/codeo@v1.0.0' <<<"$out" || fail "origin not asked without timeout: $(plugin_allow_row)"
}

# An origin whose HEAD is not recorded locally, so plugin-allow asks it with ls-remote.
plugin_allow_origin_setup() {
    rm -rf "$work/origin.git" "$work/origin-seed"
    git init -q -b main "$work/origin-seed"
    git -C "$work/origin-seed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m seed
    git clone -q --bare "$work/origin-seed" "$work/origin.git"
    git remote add origin "$work/origin.git"
}

doctor_plugin_allow_uses_gtimeout_when_timeout_is_absent() {
    local saved=$PATH tlog="$work/pa-gtimeout.log"
    plugin_allow_origin_setup
    rm -rf "$work/gt"; mkdir -p "$work/gt"; : > "$tlog"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$work/gt/gtimeout"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    PATH="$work/gt:$(path_without "$work/no-timeouts-pg" timeout gtimeout)"
    TIMEOUT_STUB_LOG=$tlog origin_head_unset=1 base_json='{"plugin":{"repo":"o/codeo"}}' run
    PATH=$saved
    origin_head_unset=""; base_json=""
    git remote remove origin
    grep -qx 'ok plugin-allow: o/codeo@v1.0.0' <<<"$out" || fail "origin not asked with only gtimeout: $(plugin_allow_row)"
    grep -qxF 'gtimeout 20 git ls-remote --symref origin HEAD' "$tlog" || fail "plugin-allow did not use gtimeout: $(cat "$tlog")"
    ! grep -q '^timeout ' "$tlog" || fail "timeout was called: $(cat "$tlog")"
}

doctor_wiki_uses_gtimeout_when_timeout_is_absent() {
    local saved=$PATH tlog="$work/wiki-gtimeout.log" wbare="$work/wiki-gt-bare.git"
    rm -rf "$work/gt" "$wbare"; mkdir -p "$work/gt"; : > "$tlog"
    git init -q --bare "$wbare"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$work/gt/gtimeout"
    jq '.wiki = {publish: true}' <<<"$healthy" > .codeo/config.json
    PATH="$work/gt:$(path_without "$work/no-timeouts-wg" timeout gtimeout)"
    GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.$wbare.insteadOf" GIT_CONFIG_VALUE_0="https://github.com/acme/widgets.wiki.git" TIMEOUT_STUB_LOG=$tlog run
    PATH=$saved
    grep -q '^gtimeout 40 bash .*/scripts/wiki\.sh status$' "$tlog" || fail "wiki check did not use gtimeout: $(cat "$tlog")"
    ! grep -q '^timeout ' "$tlog" || fail "timeout was called: $(cat "$tlog")"
    grep -qxF 'ok wiki: reachable' <<<"$out" || fail "no reachable wiki row: $out"
}

doctor_wiki_runs_without_a_timeout_binary() {
    local saved=$PATH wbare="$work/wiki-neither-bare.git" p
    rm -rf "$wbare"; git init -q --bare "$wbare"
    jq '.wiki = {publish: true}' <<<"$healthy" > .codeo/config.json
    p=$(path_without "$work/no-timeouts-wn" timeout gtimeout)
    ! PATH=$p command -v timeout >/dev/null 2>&1 || fail "timeout still on PATH"
    ! PATH=$p command -v gtimeout >/dev/null 2>&1 || fail "gtimeout still on PATH"
    PATH=$p
    GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.$wbare.insteadOf" GIT_CONFIG_VALUE_0="https://github.com/acme/widgets.wiki.git" run
    PATH=$saved
    grep -qxF 'ok wiki: reachable' <<<"$out" || fail "no reachable wiki row without a timeout binary: $out"
}

doctor_bounds_prefer_timeout() {
    local saved=$PATH tlog="$work/prefer.log" wbare="$work/wiki-prefer-bare.git"
    rm -rf "$wbare"; git init -q --bare "$wbare"
    plugin_allow_origin_setup
    rm -rf "$work/gt"; mkdir -p "$work/gt"; : > "$tlog"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$work/gt/gtimeout"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$work/gt/timeout"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"} | .wiki = {publish: true}' <<<"$healthy" > .codeo/config.json
    PATH="$work/gt:$(path_without "$work/no-timeouts-pf" timeout gtimeout)"
    GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.$wbare.insteadOf" GIT_CONFIG_VALUE_0="https://github.com/acme/widgets.wiki.git" TIMEOUT_STUB_LOG=$tlog origin_head_unset=1 base_json='{"plugin":{"repo":"o/codeo"}}' run
    PATH=$saved
    origin_head_unset=""; base_json=""
    git remote remove origin
    grep -qxF 'ok wiki: reachable' <<<"$out" || fail "no reachable wiki row: $out"
    grep -q '^timeout 20 git ls-remote' "$tlog" || fail "plugin-allow did not use timeout: $(cat "$tlog")"
    grep -q '^timeout 40 bash' "$tlog" || fail "wiki did not use timeout: $(cat "$tlog")"
    ! grep -q '^gtimeout ' "$tlog" || fail "gtimeout was called: $(cat "$tlog")"
}

doctor_plugin_allow_fails_when_origin_cannot_say() {
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    git remote add origin "$work/no-such-origin.git"
    origin_head_unset=1 base_json='{"plugin":{"repo":"o/codeo"}}' run
    origin_head_unset=""; base_json=""
    git remote remove origin
    grep -qx 'fail plugin-allow: cannot read origin/HEAD:.codeo/config.json' <<<"$out" || fail "origin silent: $(plugin_allow_row)"
}

doctor_plugin_allow_fails_a_malformed_plugin_sha() {
    local s
    for s in short AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa; do
        jq --arg s "$s" '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: $s}' <<<"$healthy" > .codeo/config.json
        run
        grep -qx 'fail plugin-allow: plugin.sha is not 40 hex characters' <<<"$out" || fail "sha '$s': $(plugin_allow_row)"
    done
}

# One table (tests/plugin-allow.tsv) pins this rule and plugins.sh's: tests/devcontainer.test.sh runs the same rows.
doctor_plugin_allow_gives_the_verdicts_in_the_shared_table() {
    local repo ref base verdict n=0
    while IFS=$'\t' read -r repo ref base verdict rsha; do
        [[ -n $repo && $repo != '#'* ]] || continue
        n=$((n + 1))
        jq -n --argjson h "$healthy" --arg r "$repo" --arg f "$ref" --arg s "${rsha:-}" '$h + {plugin: ({repo: $r, ref: $f} + (if $s == "" then {} elif $s == "\"\"" then {sha: ""} else {sha: $s} end))}' > .codeo/config.json
        base_json=$base run
        base_json=""
        if [[ $verdict == ok ]]; then
            grep -q '^ok plugin-allow: ' <<<"$out" || fail "row '$repo $ref $base' should pass: $(plugin_allow_row)"
        else
            grep -q '^fail plugin-allow: ' <<<"$out" || fail "row '$repo $ref $base' should fail: $(plugin_allow_row)"
        fi
    done < "$plugin_root/tests/plugin-allow.tsv"
    [[ $n -ge 20 ]] || fail "the table has only $n rows"
}

doctor_markdown_has_a_plugin_pin_row() {
    jq --arg r "v$plugin_version" '.plugin = {repo: "o/codeo", ref: $r}' <<<"$healthy" > .codeo/config.json
    run --markdown
    grep -q '^| plugin-pin | ✅ | ' <<<"$out" || fail "no plugin-pin row: $out"
    jq '.plugin = {repo: "o/codeo", ref: "v0.0.1"}' <<<"$healthy" > .codeo/config.json
    run --markdown
    grep -q '^| plugin-pin | ❌ | ' <<<"$out" || fail "no failing plugin-pin row: $out"
}

doctor_markdown_prints_one_row_per_check() {
    echo "$healthy" > .codeo/config.json
    run --markdown
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc"
    [[ $(sed -n 1p <<<"$out") == '| Check | Status | Detail |' ]] || fail "no header: $out"
    [[ $(sed -n 2p <<<"$out") == '|---|---|---|' ]] || fail "no separator: $out"
    [[ $(grep -c '^| .* | \(✅\|⚠️\) |' <<<"$out") -eq 21 ]] || fail "expected twenty-one ok rows: $out"
    [[ $(grep -c '^ok ' <<<"$out") -eq 0 ]] || fail "plain lines leaked: $out"
    local order; order=$(sed -n '3,$p' <<<"$out" | cut -d'|' -f2 | tr -d ' ' | paste -sd, -)
    [[ $order == config,schema,plugin-pin,plugin-allow,codename,config-keys,gh-auth,gh-scopes,board,ruleset,ruleset-base,ruleset-review,ruleset-bypass,ruleset-branches,ruleset-tags,ruleset-claims,suites,deps,git-identity,overlays,superpowers ]] || fail "wrong order: $order"
}

doctor_markdown_marks_an_unverified_row() {
    echo "$healthy" > .codeo/config.json
    CODEO_PLUGINS_FILE="$work/absent-plugins.json" run
    local base_rc=$rc
    grep -qxF 'ok superpowers: cannot verify' <<<"$out" || fail "plain run does not print ok for an unverified row: $out"
    CODEO_PLUGINS_FILE="$work/absent-plugins.json" run --markdown
    grep -qxF '| superpowers | ⚠️ | cannot verify |' <<<"$out" || fail "no warning row: $out"
    [[ $rc -eq $base_rc ]] || fail "markdown exit $rc differs from plain exit $base_rc"
    echo '{"version":2,"plugins":{"superpowers@superpowers-marketplace":[{}]}}' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    [[ $rc -eq $base_rc ]] || fail "an unverified row changed the exit status: $rc vs $base_rc"
}

doctor_markdown_keeps_an_informational_row_verified() {
    echo "$healthy" > .codeo/config.json
    run --markdown
    grep -qxF '| codename | ✅ | not set |' <<<"$out" || fail "codename row not verified: $out"
    grep -qxF '| plugin-pin | ✅ | not pinned |' <<<"$out" || fail "plugin-pin row not verified: $out"
}

doctor_markdown_marks_a_failing_check() {
    echo "$healthy" > .codeo/config.json
    GH_CHECKS="tests" run --markdown
    local md_rc=$rc md_out=$out
    [[ $md_rc -ne 0 ]] || fail "expected non-zero"
    out=$md_out
    grep -qxF '| ruleset | ❌ | main does not require: qc-verdict |' <<<"$md_out" || fail "no failing row"
    [[ $(grep -c '^| .* | ❌ |' <<<"$md_out") -eq 1 ]] || fail "expected exactly one failing row"
    [[ $(grep -c '^| .* | \(✅\|⚠️\) |' <<<"$md_out") -eq 20 ]] || fail "other rows not ok"
    GH_CHECKS="tests" run
    [[ $rc -eq $md_rc ]] || fail "plain exit $rc differs from markdown exit $md_rc"
}

doctor_markdown_keeps_a_pipe_in_one_cell() {
    codename_line '"a|b"'
    run --markdown
    local row header
    row=$(grep '^| codename | ' <<<"$out") || fail "no codename row"
    grep -qF '| codename | ❌ | "a\|b" is not valid: ' <<<"$row" || fail "pipe not escaped: $row"
    header=$(sed -n 1p <<<"$out")
    [[ $(sed 's/\\|//g' <<<"$row" | tr -cd '|' | wc -c) -eq $(tr -cd '|' <<<"$header" | wc -c) ]] || fail "cell count differs: $row"
}

doctor_without_the_flag_is_unchanged() {
    echo "$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc"
    ! grep -q '^|' <<<"$out" || fail "a table line in plain output"
    [[ $(grep -c '^ok ' <<<"$out") -eq 21 ]] || fail "expected twenty-one ok lines"
}

doctor_git_identity_ok_when_both_are_set() {
    echo "$healthy" > .codeo/config.json
    run
    grep -qxF 'ok git-identity: tester <tester@example.com>' <<<"$out" || fail "no git-identity ok line: $out"
}

doctor_git_identity_names_only_what_is_missing() {
    echo "$healthy" > .codeo/config.json
    git config --global --unset user.email
    run
    grep -qxF 'fail git-identity: user.email is not set; run: git config --global user.email "you@example.com"' <<<"$out" || fail "no email failure: $out"
    ! grep -q "git-identity.*user.name" <<<"$out" || fail "user.name named although set: $out"
    git config --global user.email tester@example.com
    git config --global --unset user.name
    run
    grep -qxF 'fail git-identity: user.name is not set; run: git config --global user.name "Your Name"' <<<"$out" || fail "no name failure: $out"
    ! grep -q "git-identity.*user.email" <<<"$out" || fail "user.email named although set: $out"
    git config --global --unset user.email
    run
    grep -qxF 'fail git-identity: user.name is not set; run: git config --global user.name "Your Name"; user.email is not set; run: git config --global user.email "you@example.com"' <<<"$out" || fail "no combined failure: $out"
    [[ $(grep -c '^fail git-identity' <<<"$out") -eq 1 ]] || fail "not one line: $out"
    run --markdown
    grep -q '^| git-identity | ❌ |' <<<"$out" || fail "no failing markdown row: $out"
    git config --global user.name tester
    git config --global user.email tester@example.com
}

doctor_rejects_an_unknown_argument() {
    echo "$healthy" > .codeo/config.json
    local so se
    so=$(bash "$script" --markdwon 2>"$work/stderr") && rc=0 || rc=$?
    se=$(cat "$work/stderr"); out="$so $se"
    [[ $rc -eq 2 ]] || fail "expected exit 2, got $rc"
    [[ -z $so ]] || fail "stdout not empty"
    [[ $se == "usage: doctor.sh"* ]] || fail "no usage on stderr"
}

doctor_help_prints_usage_and_exits_zero() {
    echo "$healthy" > .codeo/config.json
    local a so
    for a in --help -h "--markdown --help"; do
        # shellcheck disable=SC2086
        so=$(bash "$script" $a 2>"$work/stderr") && rc=0 || rc=$?
        [[ $rc -eq 0 ]] || fail "$a: expected exit 0, got $rc"
        [[ $so == *"usage: doctor.sh [--markdown]"* ]] || fail "$a: no usage on stdout"
        [[ ! -s $work/stderr ]] || fail "$a: stderr not empty"
    done
    out=$so
}

# config-keys: the config is read as written and every key checked against lib/config-keys.tsv.
keys_line() { grep '^\(ok\|fail\) config-keys: ' <<<"$out" || fail "no config-keys line: $out"; }

doctor_config_keys_ok_for_a_healthy_config() {
    echo "$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "wrong line: $out"
}

doctor_config_keys_accepts_tools() {
    jq '.tools = ["jq"]' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "wrong line: $out"
}

doctor_config_keys_accepts_review_agy() {
    jq '.review = {agy: {command: "agy", model: "m", effort: "high", timeout: 600, repoContext: false}}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "wrong line: $out"
}

doctor_config_keys_accepts_wiki_publish() {
    jq '.wiki = {publish: true}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "wrong line: $out"
}

doctor_config_keys_accepts_prune_keep() {
    jq '.prune = {keep: 25}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "wrong line: $out"
}

doctor_config_keys_names_a_misspelt_wiki_publish() {
    jq '.wiki = {publsh: true}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    [[ $(keys_line) == 'fail config-keys: unknown key wiki.publsh (misspelt, or written for a newer codeo); did you mean wiki.publish?' ]] || fail "wiki.publsh: $out"
}

doctor_config_keys_names_a_misspelt_key_with_its_nearest_known_key() {
    local line
    jq '.enviroment = {}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key enviroment (misspelt, or written for a newer codeo); did you mean environment?' ]] || fail "top level: $line"
    jq '.board.gateProjct = 3' <<<"$healthy" > .codeo/config.json
    run
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key board.gateProjct (misspelt, or written for a newer codeo); did you mean board.gateProject?' ]] || fail "board: $line"
    jq '.environment = {hooks: {preflght: "true"}}' <<<"$healthy" > .codeo/config.json
    run
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key environment.hooks.preflght (misspelt, or written for a newer codeo); did you mean environment.hooks.preflight?' ]] || fail "hooks: $line"
    [[ $(wc -l <<<"$out") -eq 21 ]] || fail "other checks did not print: $out"
}

doctor_config_keys_reaches_into_arrays_of_objects() {
    jq '.suites[0].tests = "x"' <<<"$healthy" > .codeo/config.json
    run
    [[ $(keys_line) == 'fail config-keys: unknown key suites.[].tests (misspelt, or written for a newer codeo); did you mean suites.[].test?' ]] || fail "suite key: $out"
}

doctor_config_keys_gives_no_hint_when_nothing_is_one_edit_away() {
    jq '.futureThing = {deep: 1}' <<<"$healthy" > .codeo/config.json
    run
    [[ $(keys_line) == 'fail config-keys: unknown key futureThing (misspelt, or written for a newer codeo)' ]] || fail "future key: $out"
}

doctor_config_keys_lets_the_free_maps_name_anything() {
    jq '.board.statuses = {ready: "Todo", "Any Thing": "x", deep: {a: 1}} | .labelTypes = {enhancement: "feat", "my label": "chore"}' <<<"$healthy" > .codeo/config.json
    GH_STATUS_OPTS="Backlog,Todo,In progress,In review,Done" run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "free map: $out"
}

doctor_config_keys_names_every_unknown_key_on_one_line() {
    local line
    jq '.enviroment = {} | .board.gateProjct = 3 | .environment = {hooks: {preflght: "x"}}' <<<"$healthy" > .codeo/config.json
    run
    [[ $(grep -c '^fail config-keys: ' <<<"$out") -eq 1 ]] || fail "not one line: $out"
    line=$(keys_line)
    for k in enviroment board.gateProjct environment.hooks.preflght; do
        [[ $line == *"unknown key"*"$k"* ]] || fail "$k not named: $line"
    done
    [[ $line == *', '* ]] || fail "keys not joined with a comma: $line"
}

doctor_config_keys_is_skipped_when_the_config_is_unusable() {
    echo '{ not json' > .codeo/config.json
    run
    grep -qxF 'fail config-keys: skipped: config is unusable' <<<"$out" || fail "unusable config: $out"
}

doctor_config_keys_passes_every_config_the_project_ships() {
    local f d
    for f in "$plugin_root/.codeo/config.json" "$plugin_root"/examples/*/.codeo/config.json; do
        [[ -f $f ]] || continue
        cp "$f" .codeo/config.json
        run
        grep -qxF 'ok config-keys: every key is known' <<<"$out" || fail "$f: $(grep 'config-keys' <<<"$out")"
    done
    d="$work/setup-repo"
    git init -q "$d"; git -C "$d" remote add origin https://github.com/acme/widgets.git; git -C "$d" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
    (cd "$d" && bash "$plugin_root/scripts/setup.sh" >/dev/null 2>&1) || fail "setup.sh failed"
    cp "$d/.codeo/config.json" .codeo/config.json
    run
    grep -qxF 'ok config-keys: every key is known' <<<"$out" || fail "setup.sh config: $(grep 'config-keys' <<<"$out")"
    (cd "$d" && rm -rf .codeo docs && bash "$plugin_root/scripts/setup.sh" --stack dotnet >/dev/null 2>&1) || fail "setup.sh --stack failed"
    cp "$d/.codeo/config.json" .codeo/config.json
    run
    grep -qxF 'ok config-keys: every key is known' <<<"$out" || fail "setup.sh --stack config: $(grep 'config-keys' <<<"$out")"
}

config_keys_table_lists_plugin_allow_and_sha() {
    local k header
    header=$(awk 'NR>1 && !/^#/{exit} {print}' "$plugin_root/lib/env.sh")
    for k in plugin.allow plugin.allow.[] plugin.sha; do
        grep -qxF "$k" "$plugin_root/lib/config-keys.tsv" || fail "$k is not in lib/config-keys.tsv"
    done
    grep -q 'plugin{repo,ref,sha,allow\[\]}' <<<"$header" || fail 'lib/env.sh header does not list plugin sha and allow'
    echo '{"plugin":{"repo":"a/b","ref":"v1.0.0","sha":"x","allow":["a/b"]}}' | jq --argjson h "$healthy" '. as $p | $h + $p' > .codeo/config.json
    run
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "doctor does not know the keys: $out"
}

doctor_markdown_has_a_config_keys_row() {
    echo "$healthy" > .codeo/config.json
    run --markdown
    grep -qxF '| config-keys | ✅ | every key is known |' <<<"$out" || fail "no ok row: $out"
    jq '.enviroment = {}' <<<"$healthy" > .codeo/config.json
    run --markdown
    grep -q '^| config-keys | ❌ | unknown key enviroment ' <<<"$out" || fail "no failing row: $out"
}

doctor_skill_runs_the_script_with_the_flag() {
    local f="$plugin_root/skills/doctor/SKILL.md"
    grep -qF 'bash "${CLAUDE_PLUGIN_ROOT}/scripts/doctor.sh" --markdown' "$f" || fail "skill does not pass --markdown"
    grep -qF 'Report its output verbatim' "$f" || fail "skill lost the verbatim sentence"
}

doctor_skill_is_cheap_and_names_no_row_counts() {
    local f="$plugin_root/skills/doctor/SKILL.md"
    grep -qx 'model: haiku' "$f" || fail "doctor skill is not on haiku"
    local bad
    for bad in 'twenty' 'six that print' 'always print'; do
        ! grep -qF "$bad" "$f" || fail "doctor skill still says: $bad"
    done
}

doctor_docs_describe_the_new_rows() {
    local sect
    sect=$(awk '/^## doctor$/{f=1;next} /^## meta$/{f=0} f' "$plugin_root/docs/skills.md")
    local want
    for want in 'git-identity' 'host-service' '⚠️' 'CLAUDE_CONFIG_DIR'; do
        grep -qF -- "$want" <<<"$sect" || fail "docs/skills.md doctor section does not mention $want"
    done
}

# host-service: a stub home-launch.sh in the scratch project; hs_stub <exit> <stdout> <stderr> writes it and logs each call.
hs_stub() {
    mkdir -p .devcontainer/scripts "$work/hs-serve"; : > "$work/in-container"; : > "$work/hs.log"
    printf '#!/usr/bin/env bash\necho "$*" >> "%s"\n[[ -z %q ]] || printf "%%s\\n" %q\n[[ -z %q ]] || printf "%%s\\n" %q >&2\nexit %s\n' \
        "$work/hs.log" "$2" "$2" "$3" "$3" "$1" > .devcontainer/scripts/home-launch.sh
}
hs_run() { CODEO_DOCKERENV="$work/in-container" CODEO_SERVE_DIR="$work/hs-serve" run "$@"; }
hs_cleanup() { rm -rf .devcontainer "$work/hs-serve"; }

doctor_host_service_answered_is_ok() {
    echo "$healthy" > .codeo/config.json
    hs_stub 0 'mac: serve: ready' ''
    hs_run
    grep -qxF 'ok host-service: mac: serve: ready' <<<"$out" || fail "no ok row: $out"
    grep -qx 'ping' "$work/hs.log" || fail "ping not called: $(cat "$work/hs.log")"
    hs_cleanup
}

doctor_host_service_pool_names_hosts_that_did_not_answer() {
    echo "$healthy" > .codeo/config.json
    hs_stub 0 'a: serve: ready' 'b: did not answer'
    hs_run
    grep -qxF 'ok host-service: a: serve: ready; b: did not answer' <<<"$out" || fail "detail wrong: $out"
    hs_cleanup
}

doctor_host_service_silent_is_unverified_not_a_failure() {
    echo "$healthy" > .codeo/config.json
    run; local base=$rc
    hs_stub 3 '' ''
    hs_run
    grep -qxF 'ok host-service: no host answered; /codeo:init falls back to the manual start' <<<"$out" || fail "silent row wrong: $out"
    [[ $rc -eq $base ]] || fail "rc $rc differs from baseline $base"
    hs_run --markdown
    grep -qF '| host-service | ⚠️ |' <<<"$out" || fail "no warning mark: $out"
    hs_cleanup
}

doctor_host_service_refused_fails() {
    echo "$healthy" > .codeo/config.json
    hs_stub 1 '' 'home-launch: bad pool.conf'
    hs_run
    grep -qxF 'fail host-service: home-launch: bad pool.conf' <<<"$out" || fail "no fail row: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    hs_cleanup
}

doctor_host_service_pool_refused_by_every_host_fails() {
    echo "$healthy" > .codeo/config.json
    hs_stub 0 $'a: serve: refused: key not accepted\nb: serve: refused' ''
    hs_run
    grep -qxF 'fail host-service: a: serve: refused: key not accepted' <<<"$out" || fail "no fail row: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    hs_stub 0 'a: serve: refused' 'b: did not answer'
    hs_run
    grep -qxF 'fail host-service: a: serve: refused' <<<"$out" || fail "refusal beside a silent host did not fail: $out"
    hs_stub 0 $'a: serve: refused\nb: serve: ready' ''
    hs_run
    grep -qxF 'ok host-service: a: serve: refused; b: serve: ready' <<<"$out" || fail "a usable host did not keep the row ok: $out"
    hs_cleanup
}

doctor_host_service_silent_names_a_broken_setup() {
    local msg
    echo "$healthy" > .codeo/config.json
    for msg in 'home-launch: no host service configured' 'home-launch: ssh is not installed'; do
        hs_stub 3 '' "$msg"
        hs_run
        grep -qxF "ok host-service: ${msg#home-launch: }; /codeo:init falls back to the manual start" <<<"$out" || fail "reason lost for $msg: $out"
    done
    hs_stub 3 '' 'a: did not answer'
    hs_run
    grep -qxF 'ok host-service: no host answered; /codeo:init falls back to the manual start' <<<"$out" || fail "plain silence changed: $out"
    hs_cleanup
}

doctor_host_service_prints_nothing_outside_a_container_or_without_the_serve_directory() {
    echo "$healthy" > .codeo/config.json
    hs_stub 0 'mac: serve: ready' ''
    CODEO_DOCKERENV="$work/absent" CODEO_SERVE_DIR="$work/hs-serve" run
    ! grep -q ' host-service:' <<<"$out" || fail "row outside a container: $out"
    CODEO_DOCKERENV="$work/in-container" CODEO_SERVE_DIR="$work/hs-absent" run
    ! grep -q ' host-service:' <<<"$out" || fail "row without the serve dir: $out"
    [[ ! -s $work/hs.log ]] || fail "script ran: $(cat "$work/hs.log")"
    rm .devcontainer/scripts/home-launch.sh
    hs_run
    ! grep -q ' host-service:' <<<"$out" || fail "row without the script: $out"
    hs_cleanup
}

doctor_host_service_without_timeout_runs_nothing() {
    echo "$healthy" > .codeo/config.json
    hs_stub 0 'mac: serve: ready' ''
    local saved=$PATH; PATH=$(path_without "$work/no-timeouts-hs" timeout gtimeout)
    hs_run
    local plain=$out
    hs_run --markdown
    local md=$out
    PATH=$saved
    grep -qxF 'ok host-service: not checked: no timeout or gtimeout on PATH' <<<"$plain" || fail "row wrong: $plain"
    [[ ! -s $work/hs.log ]] || fail "script ran without a bound: $(cat "$work/hs.log")"
    grep -qF '| host-service | ⚠️ |' <<<"$md" || fail "no warning mark: $md"
    hs_cleanup
}

# Runs doctor as if in a dev container (a file stands in for /.dockerenv), outside a sandbox.
tools_run() {
    : > "$work/fake-dockerenv"
    CODEO_DOCKERENV="$work/fake-dockerenv" CODEO_CONTAINERENV="$work/absent-containerenv" CODEO_SANDBOX_MARK="$work/absent-mark" run "$@"
}
tools_config() { jq --argjson t "$1" '.tools = $t' <<<"$healthy" > .codeo/config.json; }

doctor_tools_fails_naming_every_missing_tool() {
    tools_config '["nosuchtool-a","jq","nosuchtool-b"]'
    tools_run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    [[ $(grep -c '^fail tools: ' <<<"$out") -eq 1 ]] || fail "expected one tools failure: $out"
    grep -qxF 'fail tools: not installed in this container: nosuchtool-a, nosuchtool-b; add each to the Project toolchain section of .devcontainer/Dockerfile and rebuild the container, or remove it from tools in .codeo/config.json' <<<"$out" || fail "wrong text: $out"
}

doctor_tools_is_ok_when_all_resolve() {
    tools_config '["jq","git"]'
    tools_run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -qxF 'ok tools: 2 declared, all resolve' <<<"$out" || fail "no ok row: $out"
}

doctor_tools_prints_no_row_without_a_list() {
    echo "$healthy" > .codeo/config.json
    tools_run
    ! grep -q '^[a-z]* tools:' <<<"$out" || fail "row for absent key: $out"
    tools_config '[]'
    tools_run
    ! grep -q '^[a-z]* tools:' <<<"$out" || fail "row for empty list: $out"
}

doctor_tools_prints_no_row_on_a_host() {
    tools_config '["nosuchtool-a"]'
    CODEO_DOCKERENV="$work/absent-a" CODEO_CONTAINERENV="$work/absent-b" CODEO_SANDBOX_MARK="$work/absent-mark" run
    ! grep -q '^[a-z]* tools:' <<<"$out" || fail "row on a host: $out"
}

doctor_tools_prints_no_row_in_a_sandbox() {
    tools_config '["nosuchtool-a"]'
    : > "$work/fake-dockerenv"; : > "$work/mark"
    CODEO_DOCKERENV="$work/fake-dockerenv" CODEO_CONTAINERENV="$work/absent-b" CODEO_SANDBOX_MARK="$work/mark" run
    ! grep -q '^[a-z]* tools:' <<<"$out" || fail "row in a sandbox: $out"
}

doctor_tools_fails_a_value_that_is_not_a_list() {
    tools_config '"jq"'
    tools_run
    grep -qxF 'fail tools: tools must be a list of command names, found string' <<<"$out" || fail "wrong text: $out"
}

doctor_tools_fails_an_entry_that_is_not_a_command_name() {
    local t want
    for t in '[""]' '["a b"]' '["a/b"]' '["jq",5]'; do
        tools_config "$t"
        tools_run
        [[ $rc -ne 0 ]] || fail "expected non-zero for $t"
        case $t in
            '[""]') want='fail tools: tools must be a list of command names; not a command name: ""' ;;
            '["a b"]') want='fail tools: tools must be a list of command names; not a command name: "a b"' ;;
            '["a/b"]') want='fail tools: tools must be a list of command names; not a command name: "a/b"' ;;
            *) want='fail tools: tools must be a list of command names; not a command name: 5' ;;
        esac
        grep -qxF "$want" <<<"$out" || fail "wrong text for $t: $out"
    done
}

doctor_tools_names_an_empty_entry() {
    tools_config '["jq",""]'
    tools_run
    grep -qxF 'fail tools: tools must be a list of command names; not a command name: ""' <<<"$out" || fail "wrong text: $out"
}

doctor_tools_quotes_an_entry_with_whitespace() {
    tools_config '[" jq"]'
    tools_run
    grep -qxF 'fail tools: tools must be a list of command names; not a command name: " jq"' <<<"$out" || fail "wrong text: $out"
}

doctor_tools_prints_no_row_when_the_config_is_unusable() {
    echo '{ not json' > .codeo/config.json
    tools_run
    ! grep -q '^[a-z]* tools:' <<<"$out" || fail "row for broken config: $out"
    tools_config '["nosuchtool-a"]'
    jq '.schema = 9' .codeo/config.json > .codeo/c.tmp && mv .codeo/c.tmp .codeo/config.json
    tools_run
    ! grep -q '^[a-z]* tools:' <<<"$out" || fail "row for schema 9: $out"
}

doctor_tools_row_appears_in_the_markdown_table() {
    tools_config '["jq"]'
    tools_run --markdown
    grep -q '^| tools | ✅ | 1 declared, all resolve |' <<<"$out" || fail "no ok row: $out"
    tools_config '["nosuchtool-a"]'
    tools_run --markdown
    grep -q '^| tools | ❌ | not installed in this container: nosuchtool-a' <<<"$out" || fail "no failing row: $out"
}

# gate.mode local: the ruleset reads are not made and the seven ruleset rows say so; a conditional gate row follows.
# gate_cfg <json> sets .gate in the scratch config; ssh is a stub answering GATE_SSH_RC (default 0) and logging.
mkdir -p "$work/sshbin"
cat > "$work/sshbin/ssh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "${SSH_LOG:-/dev/null}"
exit "${GATE_SSH_RC:-0}"
STUB
chmod +x "$work/sshbin/ssh"
gate_run() { PATH="$work/sshbin:$PATH" run "$@"; } # the stub ssh first; the PATH mirror was built before it existed
gate_cfg() { jq -c --argjson g "$1" '.gate = $g' <<<"$healthy" > .codeo/config.json; }

doctor_gate_local_skips_the_ruleset_reads() {
    local row
    gate_cfg '{"mode":"local"}'
    : > "$work/gh.log"
    GH_LOG="$work/gh.log" GH_RULESET_LIST_FAIL=1 run
    ! grep -q 'rules/branches\|rulesets' "$work/gh.log" || fail "a ruleset read was started: $(cat "$work/gh.log")"
    for row in ruleset ruleset-base ruleset-review ruleset-bypass ruleset-branches ruleset-tags ruleset-claims; do
        grep -qxF "ok $row: not checked, gate.mode is local" <<<"$out" || fail "no not-checked line for $row: $out"
    done
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
}

doctor_gate_row_ok() {
    gate_cfg '{"mode":"local"}'
    run
    grep -qx 'ok gate: local; flock, setsid, git, gh, jq, shellcheck found.*' <<<"$out" || fail "no ok gate row: $out"
    grep -q '^ok gate: .*no Mac' <<<"$out" || fail "the row does not say there is no Mac: $out"
    gate_cfg '{"mode":"local","macHost":"build-mac","macMode":"required"}'
    : > "$work/ssh.log"
    SSH_LOG="$work/ssh.log" gate_run
    grep -q '^ok gate: local; flock, setsid, git, gh, jq, tar, shellcheck found; build-mac answers ssh (macMode required)' <<<"$out" || fail "no ok gate row with a Mac: $out"
    grep -qxF -- '-o BatchMode=yes -o ConnectTimeout=5 build-mac true' "$work/ssh.log" || fail "wrong probe: $(cat "$work/ssh.log")"
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
}

doctor_gate_row_takes_the_host_from_the_environment() {
    gate_cfg '{"mode":"local"}'
    : > "$work/ssh.log"
    CODEO_GATE_MAC_HOST=env-mac SSH_LOG="$work/ssh.log" gate_run
    grep -q '^ok gate: .*env-mac answers ssh (macMode required)' <<<"$out" || fail "env host not used: $out"
}

doctor_gate_row_fails_without_flock() {
    local nolock
    gate_cfg '{"mode":"local"}'
    nolock=$(path_without_names flock)
    PATH="$nolock" run
    grep -qxF 'fail gate: not on PATH: flock' <<<"$out" || fail "no fail gate row for flock: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero"
}

doctor_gate_row_fails_without_a_required_tool() {
    local tool
    gate_cfg '{"mode":"local"}'
    for tool in setsid shellcheck; do
        PATH="$(path_without_names "$tool")" run
        grep -qxF "fail gate: not on PATH: $tool" <<<"$out" || fail "no fail gate row for $tool: $out"
        [[ $rc -ne 0 ]] || fail "expected non-zero without $tool"
    done
}

# tar is the Mac gate's: required only when gate.macMode is not off (as gate.sh requires it)
doctor_gate_row_needs_tar_only_for_a_mac() {
    gate_cfg '{"mode":"local"}'
    PATH="$(path_without_names tar)" run
    grep -q '^ok gate: local; flock, setsid, git, gh, jq, shellcheck found' <<<"$out" || fail "a missing tar failed a gate without a Mac: $out"
    [[ $rc -eq 0 ]] || fail "a missing tar failed doctor without a Mac: $rc: $out"
    gate_cfg '{"mode":"local","macHost":"build-mac","macMode":"advisory"}'
    PATH="$work/sshbin:$(path_without_names tar)" run
    grep -qxF 'fail gate: not on PATH: tar' <<<"$out" || fail "no fail gate row for tar with a Mac: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero without tar and with a Mac"
}

# gate.sh refuses a setsid without --wait; the doctor row probes the same way
doctor_gate_row_fails_without_setsid_wait() {
    mkdir -p "$work/nowait"
    cat > "$work/nowait/setsid" <<'STUB'
#!/usr/bin/env bash
[[ ${1:-} != --wait ]] || { echo "setsid: unrecognized option '--wait'" >&2; exit 1; }
exit 0
STUB
    chmod +x "$work/nowait/setsid"
    gate_cfg '{"mode":"local"}'
    PATH="$work/nowait:$PATH" run
    grep -qxF 'fail gate: setsid --wait is required (util-linux 2.24 or later)' <<<"$out" || fail "no fail gate row for setsid --wait: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero without setsid --wait"
}

doctor_gate_row_warns_without_timeout() {
    local saved=$PATH
    gate_cfg '{"mode":"local"}'
    PATH="$(path_without "$work/no-timeouts-gate" timeout gtimeout)"
    run
    PATH=$saved
    grep -q '^ok gate: .*warning: no timeout or gtimeout' <<<"$out" || fail "no timeout warning: $out"
    [[ $rc -eq 0 ]] || fail "a missing timeout failed doctor: $rc"
}

doctor_gate_row_required_mac_unreachable_fails() {
    gate_cfg '{"mode":"local","macHost":"build-mac","macMode":"required"}'
    GATE_SSH_RC=255 gate_run
    grep -qxF 'fail gate: build-mac does not answer ssh (macMode required)' <<<"$out" || fail "no fail gate row: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    PATH="$(path_without_names ssh)" run
    grep -qxF 'fail gate: ssh is not installed (macMode required)' <<<"$out" || fail "no fail gate row without ssh: $out"
}

doctor_gate_row_advisory_mac_unreachable_is_unverified() {
    gate_cfg '{"mode":"local","macHost":"build-mac","macMode":"advisory"}'
    GATE_SSH_RC=255 gate_run
    grep -qxF 'ok gate: build-mac does not answer ssh (macMode advisory)' <<<"$out" || fail "no unverified gate row: $out"
    [[ $rc -eq 0 ]] || fail "an advisory Mac failed doctor: $rc"
    GATE_SSH_RC=255 gate_run --markdown
    grep -q '^| gate | ⚠️ |' <<<"$out" || fail "the row is not marked unverified: $out"
}

doctor_gate_row_required_mode_without_host_fails() {
    gate_cfg '{"mode":"local","macMode":"required"}'
    run
    grep -qxF 'fail gate: gate.macMode is "required" but gate.macHost (or CODEO_GATE_MAC_HOST) is not set' <<<"$out" || fail "no fail gate row: $out"
}

doctor_gate_row_invalid_mode_fails() {
    gate_cfg '{"mode":"remote"}'
    run
    grep -qxF 'fail gate: gate.mode must be "github" or "local", not "remote"' <<<"$out" || fail "no fail gate row: $out"
    grep -q '^ok ruleset-base: ' <<<"$out" || fail "an invalid mode changed the ruleset rows: $out"
}

doctor_gate_github_mode_changes_nothing() {
    local want
    echo "$healthy" > .codeo/config.json
    run; want=$out
    gate_cfg '{"mode":"github"}'
    run
    ! grep -q '^[a-z]* gate:' <<<"$out" || fail "a gate row printed in github mode: $out"
    [[ $out == "$want" ]] || fail "github mode changed the rows: $out"
}

doctor_config_keys_accepts_the_gate_keys() {
    gate_cfg '{"mode":"local","macHost":"m","macMode":"off","prReview":"off","queueLabel":"q"}'
    run
    grep -q '^ok config-keys: ' <<<"$out" || fail "the gate keys were refused: $out"
}

doctor_gate_docs_name_the_row() {
    grep -q 'and `gate`, printed only when `gate.mode` is `local`' <(awk '/^## doctor$/{f=1;next} /^## meta$/{f=0} f' "$plugin_root/docs/skills.md") || fail "docs/skills.md doctor section has no gate row"
    grep -q '\*\*gate\.\*\*' "$plugin_root/docs/troubleshooting.md" || fail "docs/troubleshooting.md has no gate entry"
}

for c in doctor_tools_fails_naming_every_missing_tool doctor_tools_is_ok_when_all_resolve doctor_tools_prints_no_row_without_a_list doctor_tools_prints_no_row_on_a_host doctor_tools_prints_no_row_in_a_sandbox doctor_tools_fails_a_value_that_is_not_a_list doctor_tools_fails_an_entry_that_is_not_a_command_name doctor_tools_names_an_empty_entry doctor_tools_quotes_an_entry_with_whitespace doctor_tools_prints_no_row_when_the_config_is_unusable doctor_tools_row_appears_in_the_markdown_table \
    doctor_plugin_pin_install_command_uses_the_configured_repo doctor_config_keys_rejects_a_flat_dotted_key doctor_config_keys_ok_for_a_healthy_config doctor_config_keys_accepts_tools doctor_config_keys_accepts_review_agy doctor_config_keys_accepts_wiki_publish doctor_config_keys_accepts_prune_keep doctor_config_keys_names_a_misspelt_wiki_publish doctor_config_keys_names_a_misspelt_key_with_its_nearest_known_key \
    doctor_config_keys_reaches_into_arrays_of_objects doctor_config_keys_gives_no_hint_when_nothing_is_one_edit_away \
    doctor_config_keys_lets_the_free_maps_name_anything doctor_config_keys_names_every_unknown_key_on_one_line \
    config_keys_table_lists_plugin_allow_and_sha \
    doctor_config_keys_is_skipped_when_the_config_is_unusable doctor_config_keys_passes_every_config_the_project_ships \
    doctor_markdown_has_a_config_keys_row \
    doctor_plugin_pin_ok_when_the_pin_is_this_plugin doctor_plugin_pin_fails_on_an_older_or_newer_pin doctor_plugin_pin_remedy_has_a_private_form \
    doctor_plugin_pin_cannot_verify_a_ref_that_is_not_a_tag doctor_plugin_pin_ok_when_not_pinned \
    doctor_plugin_pin_is_skipped_when_the_config_is_unusable doctor_plugin_pin_cannot_verify_an_unreadable_plugin_version doctor_plugin_pin_cannot_verify_a_development_plugin_version \
    doctor_markdown_has_a_plugin_pin_row \
    doctor_plugin_allow_is_ok_when_not_pinned doctor_plugin_allow_is_ok_for_an_allowed_pin doctor_plugin_allow_fails_a_repo_off_the_base_allow_list \
    doctor_plugin_allow_fails_when_the_base_config_is_unreadable doctor_plugin_allow_asks_origin_when_origin_head_is_unset doctor_plugin_allow_asks_origin_without_timeout doctor_plugin_allow_uses_gtimeout_when_timeout_is_absent doctor_wiki_uses_gtimeout_when_timeout_is_absent doctor_wiki_runs_without_a_timeout_binary doctor_bounds_prefer_timeout doctor_plugin_allow_fails_when_origin_cannot_say doctor_plugin_allow_fails_a_malformed_plugin_sha doctor_plugin_allow_gives_the_verdicts_in_the_shared_table \
    doctor_plugin_allow_fails_a_sha_the_tag_does_not_resolve_to doctor_plugin_allow_cannot_verify_the_sha_when_the_tag_cannot_be_looked_up \
    doctor_markdown_prints_one_row_per_check doctor_markdown_marks_a_failing_check \
    doctor_markdown_keeps_a_pipe_in_one_cell doctor_without_the_flag_is_unchanged doctor_rejects_an_unknown_argument doctor_help_prints_usage_and_exits_zero \
    doctor_skill_runs_the_script_with_the_flag \
    doctor_without_a_base_branch_key_says_config_is_unusable \
    doctor_with_a_todo_config_reports_schema_ok_and_no_priority_labels doctor_fails_containers_without_the_plugin_pin doctor_containers_newer_only_is_ok_and_names_no_force doctor_containers_older_names_the_refresh doctor_containers_edited_is_named doctor_containers_newer_and_older_names_no_force doctor_containers_newer_and_missing_names_the_plain_run doctor_overlays_ok_with_trailing_whitespace_and_crlf doctor_overlays_fail_on_a_duplicate_section \
    doctor_overlays_hint_at_a_double_space_heading doctor_superpowers_json_without_plugins_key_is_not_a_fail \
    doctor_overlays_ok_when_none doctor_overlays_ok_counts_sections \
    doctor_overlays_fail_names_file_section_and_known_points doctor_superpowers_fail_with_install_command \
    doctor_superpowers_ok_when_present doctor_superpowers_undetectable_is_not_a_fail \
    doctor_wiki_prints_no_row_unless_publish_is_true doctor_wiki_reports_each_state_as_ok \
    doctor_agy_absent_prints_nothing doctor_agy_installed_reports_ok doctor_agy_configured_but_missing_is_ok_not_fail doctor_agy_claude_model_warns_and_stays_ok doctor_agy_never_fails_when_the_stub_errors doctor_agy_without_timeout_still_reports_installed doctor_agy_uses_gtimeout_when_timeout_is_absent doctor_agy_invalid_settings_fail_naming_the_diagnostic \
    doctor_reports_an_unauthenticated_gh_without_hanging doctor_git_identity_ok_when_both_are_set doctor_git_identity_names_only_what_is_missing \
    doctor_outside_a_repository_prints_twenty_one_lines_and_fails_cleanly \
    doctor_does_not_call_an_unusable_config_no_board doctor_accepts_a_token_that_sends_no_scopes_header \
    doctor_names_the_right_command_when_build_is_empty doctor_encodes_a_slash_in_the_base_branch \
    doctor_requires_bash_4_3 doctor_codename_ok_when_valid doctor_codename_ok_when_not_set \
    doctor_codename_fails_when_malformed doctor_codename_is_skipped_when_the_config_is_unusable \
    doctor_reports_a_todo_marker_as_a_config_failure_and_skips_the_ruleset doctor_passes_a_healthy_project board_status_options_are_checked doctor_board_skips_a_non_gate_project_without_the_option doctor_board_fails_when_the_gate_project_lacks_an_option doctor_board_without_a_gate_judges_every_project doctor_fails_when_the_board_scope_is_missing \
    doctor_ignores_the_project_scope_without_a_board doctor_fails_when_a_suite_command_is_not_installed \
    doctor_fails_when_the_ruleset_lacks_a_required_check doctor_reports_every_failure_not_only_the_first \
    doctor_survives_an_unusable_config \
    doctor_ruleset_honours_exclude doctor_ruleset_accepts_wildcard_includes doctor_ruleset_tags_accepts_refs_tags_star doctor_ruleset_bypass_flags_exempt doctor_ruleset_bypass_ok_line_names_both_modes_it_fails \
    doctor_ruleset_bypass_ignores_an_excluded_base doctor_ruleset_reads_every_page doctor_ruleset_tags_ignores_a_ruleset_that_is_not_active \
    doctor_ruleset_tags_is_not_checked_for_a_consumer_project doctor_ruleset_tags_not_checked_row_survives_unreadable_rulesets doctor_ruleset_tags_is_not_checked_without_a_pin doctor_ruleset_tags_compares_the_repository_without_case \
    doctor_ruleset_review_fails_when_codeowners_cannot_be_read \
    doctor_fails_ruleset_when_a_check_has_the_wrong_integration_id doctor_ruleset_accepts_another_app_for_a_non_qc_check doctor_ruleset_fails_a_check_with_no_integration_id doctor_ruleset_fails_qc_verdict_from_another_app doctor_fails_ruleset_base_without_non_fast_forward doctor_fails_ruleset_review_at_zero_approvals doctor_fails_ruleset_review_without_code_owner_review doctor_fails_ruleset_review_without_a_codeowners_file doctor_fails_ruleset_tags_without_a_tag_ruleset doctor_fails_ruleset_tags_when_a_rule_is_missing doctor_fails_ruleset_bypass_on_an_always_actor doctor_says_cannot_verify_when_bypass_actors_are_hidden doctor_fails_ruleset_branches_when_a_prefix_is_missing doctor_fails_ruleset_branches_without_chore doctor_ruleset_branches_follows_label_types doctor_ruleset_branches_never_globs_a_label_type doctor_ruleset_branches_treats_an_empty_label_types_as_the_defaults doctor_reports_every_new_row_on_a_repository_with_no_rulesets doctor_ruleset_branches_wants_only_cut_prefixes doctor_ruleset_review_requires_codeowners_paths doctor_ruleset_review_accepts_covering_codeowners doctor_ruleset_review_patterns_are_not_glob_expanded doctor_codeowners_last_match_wins doctor_codeowners_ownerless_line_removes_ownership doctor_codeowners_matches_patterns_not_literals doctor_codeowners_github_needs_the_whole_directory doctor_ruleset_claims_fails_when_a_rule_blocks_codeo_refs doctor_ruleset_claims_fails_on_required_signatures doctor_ruleset_claims_fails_when_a_ruleset_cannot_be_read doctor_ruleset_claims_fails_when_the_rulesets_cannot_be_evaluated \
    doctor_priority_labels_ok_when_all_four_exist doctor_priority_labels_fail_names_the_missing_one \
    doctor_priority_labels_fail_when_labels_cannot_be_read doctor_priority_labels_say_nothing_when_off \
    doctor_priority_labels_say_nothing_when_the_config_is_unusable \
    doctor_image_fails_on_a_dockerfile_mismatch_with_the_fix doctor_image_is_ok_when_the_hashes_match doctor_image_unrecorded_is_ok_and_says_a_rebuild_adds_it doctor_image_other_route_is_ok_and_says_why doctor_prints_no_image_row_outside_a_container doctor_prints_no_image_row_in_a_sandbox doctor_prints_no_image_row_without_the_script \
    doctor_priority_create_command_works_with_a_space_in_the_plugin_path \
    doctor_superpowers_reads_claude_config_dir doctor_superpowers_unreadable_file_under_claude_config_dir_cannot_verify \
    doctor_suites_resolves_the_word_after_env_assignments \
    doctor_markdown_marks_an_unverified_row doctor_markdown_keeps_an_informational_row_verified \
    doctor_host_service_answered_is_ok doctor_host_service_pool_names_hosts_that_did_not_answer doctor_host_service_silent_is_unverified_not_a_failure doctor_host_service_refused_fails doctor_host_service_prints_nothing_outside_a_container_or_without_the_serve_directory doctor_host_service_without_timeout_runs_nothing \
    doctor_network_reads_run_in_parallel doctor_output_is_the_same_with_parallel_reads doctor_a_failed_background_read_gives_the_same_fail_rows doctor_removes_its_scratch_directory doctor_exit_does_not_wait_for_a_read_nobody_consumed \
    doctor_serial_reads_give_the_same_output doctor_falls_back_to_tmp_when_tmpdir_is_unusable \
    doctor_host_service_pool_refused_by_every_host_fails doctor_host_service_silent_names_a_broken_setup \
    doctor_skill_is_cheap_and_names_no_row_counts doctor_docs_describe_the_new_rows \
    doctor_gate_local_skips_the_ruleset_reads doctor_gate_row_ok doctor_gate_row_takes_the_host_from_the_environment doctor_gate_row_fails_without_flock doctor_gate_row_fails_without_a_required_tool doctor_gate_row_needs_tar_only_for_a_mac doctor_gate_row_fails_without_setsid_wait doctor_gate_row_warns_without_timeout doctor_gate_row_required_mac_unreachable_fails doctor_gate_row_advisory_mac_unreachable_is_unverified doctor_gate_row_required_mode_without_host_fails doctor_gate_row_invalid_mode_fails doctor_gate_github_mode_changes_nothing doctor_config_keys_accepts_the_gate_keys doctor_gate_docs_name_the_row; do
    "$c"
done
echo "all cases passed"
