#!/usr/bin/env bash
# Exercises the solo admin-bypass decision (lib/gate-bypass.sh, issue #677): every condition that must hold
# before a merge may skip a required review, and the refusal when one does not or cannot be read. A gh stub
# serves JSON fixtures by endpoint and logs its calls; makes no network call.
#
#   gate-bypass.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../lib/gate-bypass.sh
source "$plugin_root/lib/gate-bypass.sh"

scratch=$(mktemp -d)
cleanup() { rm -rf "$scratch"; }
trap cleanup EXIT
failures=0
case_desc=""
sha=1111111111111111111111111111111111111111

# The stub: a fixture holds one JSON document per line, one line per page; without --paginate only the first
# page is served. A missing fixture is an HTTP 403.
mkdir -p "$scratch/bin"
cat >"$scratch/bin/gh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" | tr '\n' ' ' >>"$GH_LOG"
printf '\n' >>"$GH_LOG"
paginate=0 endpoint="" query=""
for a in "$@"; do
    case $a in
        --paginate) paginate=1 ;;
        repos/* | graphql) endpoint=${a%%\?*} ;;
        query=*) query=$a ;;
    esac
done
if [[ $1 == pr && $2 == view ]]; then
    f=pr
else
    case $endpoint in
        graphql)
            case $query in
                *reviewThreads*) f=threads ;;
                *statusCheckRollup*) f=rollup ;;
                *) exit 1 ;;
            esac ;;
        */collaborators) f=collaborators ;;
        */rules/branches/*) f=rules ;;
        */rulesets/*) f=ruleset-${endpoint##*/} ;;
        */check-runs) f=check-runs ;;
        */commits/*/status) f=status ;;
        */branches/*/protection) f=protection ;;
        */branches/*) f=branch ;;
        *) exit 1 ;;
    esac
fi
[[ -f $GH_FIX/$f ]] || { echo "gh: HTTP 403" >&2; exit 1; }
if ((paginate)); then cat "$GH_FIX/$f"; else head -n 1 "$GH_FIX/$f"; fi
STUB
chmod +x "$scratch/bin/gh"
export PATH="$scratch/bin:$PATH" GH_FIX="$scratch/fix" GH_LOG="$scratch/gh.log"

# fix <name> <page>...: writes a fixture, one compact JSON document per page
fix() {
    local name=$1 page
    shift
    : >"$GH_FIX/$name"
    for page in "$@"; do jq -c . <<<"$page" >>"$GH_FIX/$name"; done
}

# edit <name> <jq filter>: changes a one-page fixture
edit() {
    jq -c "$2" "$GH_FIX/$1" >"$GH_FIX/$1.tmp"
    mv "$GH_FIX/$1.tmp" "$GH_FIX/$1"
}

user() { printf '{"login":"%s","type":"%s","permissions":{"push":%s}}' "$1" "$2" "$3"; }
threads_page() { # <hasNextPage> <nodes-json>
    printf '{"data":{"repository":{"pullRequest":{"reviewThreads":{"pageInfo":{"hasNextPage":%s,"endCursor":"c"},"nodes":%s}}}}}' "$1" "$2"
}
rollup_page() { # <hasNextPage> <nodes-json>
    printf '{"data":{"repository":{"pullRequest":{"commits":{"nodes":[{"commit":{"oid":"%s","statusCheckRollup":{"contexts":{"pageInfo":{"hasNextPage":%s,"endCursor":"c"},"nodes":%s}}}}]}}}}}' "$sha" "$1" "$2"
}
run_entry() { printf '{"__typename":"CheckRun","name":"%s","conclusion":%s,"databaseId":%s,"checkSuite":{"app":{"databaseId":%s}},"isRequired":%s}' "$1" "$2" "${4:-100}" "${5:-15368}" "$3"; }
ctx_entry() { printf '{"__typename":"StatusContext","context":"%s","state":"%s","isRequired":%s}' "$1" "$2" "$3"; }

# setup: the default fixtures describe a solo repository where the bypass holds
setup() {
    case_desc=$1
    rm -rf "$GH_FIX"
    mkdir -p "$GH_FIX"
    : >"$GH_LOG"
    require_approval=false require_gate=true
    cfg=$scratch/config.json
    echo '{"gate":{}}' >"$cfg"
    fix pr "{\"reviewDecision\":\"REVIEW_REQUIRED\",\"headRefOid\":\"$sha\",\"baseRefName\":\"main\"}"
    fix collaborators "[$(user alice User true)]"
    fix rules '[{"type":"pull_request","ruleset_id":1,"parameters":{"required_approving_review_count":1}},
        {"type":"deletion","ruleset_id":1},
        {"type":"required_status_checks","ruleset_id":2,"parameters":{"required_status_checks":[{"context":"codeo/gate"}]}},
        {"type":"required_status_checks","ruleset_id":3,"parameters":{"required_status_checks":[{"context":"tests","integration_id":15368},{"context":"lint"}]}}]'
    fix ruleset-1 '{"id":1,"rules":[{"type":"pull_request","parameters":{"required_approving_review_count":1}},{"type":"deletion"},{"type":"non_fast_forward"}],"bypass_actors":[{"actor_id":5}],"current_user_can_bypass":"pull_requests_only"}'
    fix ruleset-2 '{"id":2,"rules":[{"type":"required_status_checks","parameters":{"strict_required_status_checks_policy":false,"required_status_checks":[{"context":"codeo/gate"}]}}],"bypass_actors":[],"current_user_can_bypass":"never"}'
    fix ruleset-3 '{"id":3,"rules":[{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"tests","integration_id":15368},{"context":"lint"}]}}],"bypass_actors":[],"current_user_can_bypass":"never"}'
    fix branch '{"name":"main","protection":{"enabled":false,"required_status_checks":{"contexts":[],"checks":[]}}}'
    fix check-runs '{"total_count":1,"check_runs":[{"id":100,"name":"tests","conclusion":"success","app":{"id":15368}}]}'
    fix status '{"statuses":[{"context":"lint","state":"success"}]}'
    fix threads "$(threads_page false '[{"isResolved":true}]')"
    fix rollup "$(rollup_page false "[$(run_entry tests '"SUCCESS"' true),$(ctx_entry lint SUCCESS true)]")"
}

evaluate() {
    rc=0
    GATE_BYPASS=9 GATE_BYPASS_REASON="" GATE_BYPASS_USER=""
    gate_bypass_eval acme/shop main 7 "$sha" "$cfg" "$require_approval" "$require_gate" || rc=$?
}

fail() {
    echo "FAIL: $case_desc — $1"
    failures=$((failures + 1))
}
assert_eq() { [[ $2 == "$3" ]] || fail "$1: expected '$2', got '$3'"; }

# passes <bypass>: rc 0 with GATE_BYPASS=<bypass>
passes() {
    evaluate
    assert_eq "rc ($GATE_BYPASS_REASON)" 0 "$rc"
    assert_eq GATE_BYPASS "$1" "$GATE_BYPASS"
}
# refuses <text>: rc 1, no bypass, a one-line reason containing <text>
refuses() {
    evaluate
    assert_eq rc 1 "$rc"
    assert_eq GATE_BYPASS 0 "$GATE_BYPASS"
    [[ $GATE_BYPASS_REASON == *"$1"* ]] || fail "reason lacks '$1': $GATE_BYPASS_REASON"
    [[ $GATE_BYPASS_REASON != *$'\n'* ]] || fail "reason is not one line"
}
# moved <text>: rc 3, no bypass, a one-line reason containing <text>
moved() {
    evaluate
    assert_eq rc 3 "$rc"
    assert_eq GATE_BYPASS 0 "$GATE_BYPASS"
    [[ $GATE_BYPASS_REASON == *"$1"* ]] || fail "reason lacks '$1': $GATE_BYPASS_REASON"
    [[ $GATE_BYPASS_REASON != *$'\n'* ]] || fail "reason is not one line"
}
# infra <text>: rc 4, no bypass, a one-line reason containing <text>
infra() {
    evaluate
    assert_eq rc 4 "$rc"
    assert_eq GATE_BYPASS 0 "$GATE_BYPASS"
    [[ $GATE_BYPASS_REASON == *"$1"* ]] || fail "reason lacks '$1': $GATE_BYPASS_REASON"
    [[ $GATE_BYPASS_REASON != *$'\n'* ]] || fail "reason is not one line"
}
calls() { grep -c . "$GH_LOG" || true; }

t_approved_needs_no_bypass_and_no_further_call() {
    setup approved
    fix pr "{\"reviewDecision\":\"APPROVED\",\"headRefOid\":\"$sha\",\"baseRefName\":\"main\"}"
    passes 0
    assert_eq calls 1 "$(calls)"
}

t_no_review_rule_needs_no_bypass() {
    setup "no review rule"
    fix pr "{\"reviewDecision\":\"\",\"headRefOid\":\"$sha\",\"baseRefName\":\"main\"}"
    passes 0
    assert_eq calls 1 "$(calls)"
}

t_solo_passes_with_user() {
    setup solo
    passes 1
    assert_eq user alice "$GATE_BYPASS_USER"
    ! grep -qE -- '(-X|--method)' "$GH_LOG" || fail "a write method was used"
    ! grep -qE -- ' (-f|-F) ' <(grep -vE '^(pr view|api graphql) ' "$GH_LOG") || fail "a REST call sent fields"
}

t_changes_requested() {
    setup "changes requested"
    fix pr "{\"reviewDecision\":\"CHANGES_REQUESTED\",\"headRefOid\":\"$sha\",\"baseRefName\":\"main\"}"
    refuses CHANGES_REQUESTED
    fix pr "{\"reviewDecision\":\"SOMETHING_NEW\",\"headRefOid\":\"$sha\",\"baseRefName\":\"main\"}"
    refuses SOMETHING_NEW
}

t_review_decision_unreadable() {
    setup "review decision unreadable"
    rm "$GH_FIX/pr"
    infra "could not read"
    fix pr "{\"headRefOid\":\"$sha\"}"
    infra "could not read"
    echo 'not json' >"$GH_FIX/pr"
    infra "could not read"
}

t_head_moved() {
    setup "head moved"
    fix pr '{"reviewDecision":"REVIEW_REQUIRED","headRefOid":"2222222222222222222222222222222222222222","baseRefName":"main"}'
    moved "head moved"
    fix pr '{"reviewDecision":"APPROVED","headRefOid":"2222222222222222222222222222222222222222","baseRefName":"main"}'
    moved "head moved"
}

t_team_configured() {
    setup "team configured"
    echo '{"team":{}}' >"$cfg"
    refuses team
    echo 'nonsense' >"$cfg"
    refuses team
    rm "$cfg"
    refuses team
    echo '{"team":null}' >"$cfg"
    passes 1
}

t_require_approval() {
    setup "require approval"
    require_approval=true
    refuses requireApproval
}

t_second_pusher_on_page_two() {
    setup "second pusher on page two"
    fix collaborators "[$(user alice User true)]" "[$(user bob User true)]"
    refuses "not solo"
}

t_collaborators_403() {
    setup "collaborators 403"
    rm "$GH_FIX/collaborators"
    infra "could not read"
    fix collaborators '[{"login":"alice","type":"User"}]'
    infra "could not read"
    fix collaborators '{"message":"Forbidden"}'
    infra "could not read"
}

t_bot_pusher_is_not_counted() {
    setup "bot pusher"
    fix collaborators "[$(user ci Bot true),$(user alice User true),$(user carol User false)]"
    passes 1
    assert_eq user alice "$GATE_BYPASS_USER"
    fix collaborators "[$(user ci Bot true)]"
    refuses "not solo"
}

t_no_review_ruleset() {
    setup "no review ruleset"
    fix rules '[]'
    refuses "no admin bypass"
}

t_cannot_bypass_review_ruleset() {
    setup "cannot bypass"
    edit ruleset-1 '.current_user_can_bypass="never"'
    refuses "no admin bypass"
}

t_ruleset_without_bypass_actors() {
    setup "no bypass_actors"
    edit ruleset-2 'del(.bypass_actors)'
    infra "could not read"
    setup "null current_user_can_bypass"
    edit ruleset-1 '.current_user_can_bypass=null'
    infra "could not read"
    setup "no rules"
    edit ruleset-3 'del(.rules)'
    infra "could not read"
    setup "ruleset unreadable"
    rm "$GH_FIX/ruleset-3"
    infra "could not read"
    setup "second page of rules unreadable"
    fix rules "$(head -n 1 "$GH_FIX/rules")" '[{"type":"deletion","ruleset_id":9}]'
    infra "could not read"
}

t_unknown_rule_type_in_bypassed_ruleset() {
    setup "unknown rule type"
    edit ruleset-1 '.rules += [{"type":"required_signatures"}]'
    refuses required_signatures
    setup "exempt is a bypass"
    edit ruleset-3 '.current_user_can_bypass="exempt" | .rules += [{"type":"required_signatures"}]'
    refuses required_signatures
}

t_gate_ruleset_has_bypass_actor() {
    setup "gate bypass actor"
    edit ruleset-2 '.bypass_actors=[{"actor_id":5}]'
    refuses codeo/gate
    setup "gate bypassable"
    edit ruleset-2 '.current_user_can_bypass="always"'
    refuses codeo/gate
}

t_no_gate_ruleset() {
    setup "no gate ruleset"
    edit rules '[.[] | select(.ruleset_id != 2)]'
    refuses codeo/gate
    require_gate=false
    passes 1
}

t_unresolved_thread_on_page_two() {
    setup "unresolved thread"
    fix threads "$(threads_page true '[{"isResolved":true}]')" "$(threads_page false '[{"isResolved":false}]')"
    refuses "unresolved review thread"
    fix threads "$(threads_page true '[{"isResolved":true}]')"
    infra "could not read"
    fix threads '{"data":{"repository":{"pullRequest":null}}}'
    infra "could not read"
    rm "$GH_FIX/threads"
    infra "could not read"
}

t_required_check_never_reported() {
    setup "never reported"
    fix status '{"statuses":[]}'
    fix rollup "$(rollup_page false "[$(run_entry tests '"SUCCESS"' true)]")"
    refuses lint
}

t_required_check_pending() {
    setup "pending"
    fix check-runs '{"check_runs":[{"id":100,"name":"tests","conclusion":null,"app":{"id":15368}}]}'
    refuses tests
    setup "pending status"
    fix status '{"statuses":[{"context":"lint","state":"pending"}]}'
    refuses lint
}

t_required_check_failing() {
    setup "failing on page two"
    fix check-runs '{"check_runs":[{"id":100,"name":"tests","conclusion":"success","app":{"id":15368}}]}' \
        '{"check_runs":[{"id":200,"name":"tests","conclusion":"failure","app":{"id":15368}}]}'
    refuses tests
    setup "status failing on page two"
    fix status '{"statuses":[]}' '{"statuses":[{"context":"lint","state":"failure"}]}'
    refuses lint
    setup "check runs unreadable"
    rm "$GH_FIX/check-runs"
    infra "could not read"
    setup "statuses unreadable"
    rm "$GH_FIX/status"
    infra "could not read"
}

t_required_check_from_wrong_app() {
    setup "wrong app"
    edit check-runs '.check_runs[0].app.id=1'
    refuses tests
    fix status '{"statuses":[{"context":"lint","state":"success"},{"context":"tests","state":"success"}]}'
    refuses tests
}

t_classic_protection_check_missing() {
    setup "classic protection"
    edit branch '.protection.required_status_checks.contexts=["legacy/ci"]'
    refuses legacy/ci
    edit branch 'del(.protection)'
    infra "could not read"
    rm "$GH_FIX/branch"
    infra "could not read"
}

t_is_required_entry_not_success() {
    setup "isRequired check run"
    fix rollup "$(rollup_page true "[]")" "$(rollup_page false "[$(run_entry extra null true 101)]")"
    refuses extra
    fix rollup "$(rollup_page false "[$(ctx_entry other ERROR true)]")"
    refuses other
    fix rollup "$(rollup_page false "[$(run_entry optional '"FAILURE"' false 102)]")"
    passes 1
    fix rollup "$(rollup_page false '[{"__typename":"CheckRun","name":"x","conclusion":"SUCCESS","databaseId":100,"checkSuite":{"app":{"databaseId":15368}}}]')"
    infra "could not read"
    rm "$GH_FIX/rollup"
    infra "could not read"
}

t_codeo_gate_itself_ignored() {
    setup "codeo/gate ignored"
    edit branch '.protection.required_status_checks.contexts=["codeo/gate"]'
    fix rollup "$(rollup_page false "[$(ctx_entry codeo/gate PENDING true)]")"
    passes 1
}

t_no_checks_on_the_head() {
    setup "no checks at all"
    edit rules '[.[] | select(.ruleset_id != 3)]'
    edit rollup '.data.repository.pullRequest.commits.nodes[0].commit.statusCheckRollup=null'
    passes 1
    edit rollup 'del(.data.repository.pullRequest.commits.nodes[0].commit.statusCheckRollup)'
    infra "could not read"
}

t_base_branch_is_url_encoded() {
    setup "encoded base"
    edit pr '.baseRefName="release/2.x"'
    rc=0
    gate_bypass_eval acme/shop release/2.x 7 "$sha" "$cfg" false true || rc=$?
    assert_eq rc 0 "$rc"
    grep -q 'rules/branches/release%2F2\.x' "$GH_LOG" || fail "rules call not encoded"
    grep -q 'repos/acme/shop/branches/release%2F2\.x' "$GH_LOG" || fail "branch call not encoded"
}

t_base_differs() {
    setup "base differs"
    edit pr '.baseRefName="develop"'
    refuses base
    edit pr 'del(.baseRefName)'
    infra "could not read"
}

# jq 1.6 exits 0 from -e when there is no input at all, where later releases exit 4. This shim behaves so, to
# show that no empty gh response is taken for an answer on either.
old_jq() {
    mkdir -p "$scratch/oldjq"
    cat >"$scratch/oldjq/jq" <<SHIM
#!/usr/bin/env bash
e=0 slurp=0 nullin=0
for a in "\$@"; do
    [[ \$a =~ ^-[a-zA-Z]+\$ ]] || continue
    [[ \$a != *e* ]] || e=1
    [[ \$a != *s* ]] || slurp=1
    [[ \$a != *n* ]] || nullin=1
done
if ((e && !slurp && !nullin)); then
    in=\$(cat)
    [[ -n \${in//[[:space:]]/} ]] || exit 0
    exec "$(command -v jq)" "\$@" <<<"\$in"
fi
exec "$(command -v jq)" "\$@"
SHIM
    chmod +x "$scratch/oldjq/jq"
}

# infra_empty <fixture>: a successful but empty response fails as infra, with this jq and with jq 1.6's
infra_empty() {
    setup "empty $1"
    # no required check but codeo/gate and nothing reported, so no later step can refuse in its place
    edit rules '[.[] | select(.ruleset_id != 3)]'
    fix check-runs '{"check_runs":[]}'
    fix status '{"statuses":[]}'
    edit rollup '.data.repository.pullRequest.commits.nodes[0].commit.statusCheckRollup=null'
    : >"$GH_FIX/$1"
    infra "could not read"
    old_jq
    case_desc="empty $1, jq 1.6"
    PATH="$scratch/oldjq:$PATH" infra "could not read"
}

t_empty_pr_response() { infra_empty pr; }
t_empty_ruleset_response() { infra_empty ruleset-2; }
t_empty_branch_response() { infra_empty branch; }

t_classic_check_pinned_to_app() {
    setup "classic check pinned to an app"
    edit branch '.protection.required_status_checks.checks=[{"context":"sec","app_id":15368}]'
    fix status '{"statuses":[{"context":"lint","state":"success"},{"context":"sec","state":"success"}]}'
    refuses sec
    fix check-runs '{"check_runs":[{"id":100,"name":"tests","conclusion":"success","app":{"id":15368}},{"id":101,"name":"sec","conclusion":"success","app":{"id":15368}}]}'
    passes 1
    setup "classic check of any app"
    edit branch '.protection.required_status_checks.checks=[{"context":"sec","app_id":-1}]'
    fix status '{"statuses":[{"context":"lint","state":"success"},{"context":"sec","state":"success"}]}'
    passes 1
    edit branch '.protection.required_status_checks.checks[0].app_id=null'
    passes 1
}

t_classic_context_outside_checks() {
    setup "classic context outside checks"
    edit branch '.protection.required_status_checks.contexts=["legacy/ci"]'
    refuses legacy/ci
}

t_classic_protection_without_checks() {
    setup "classic protection without checks"
    edit branch 'del(.protection.required_status_checks.checks)'
    infra "could not read"
    setup "classic check without app_id"
    edit branch '.protection.required_status_checks.checks=[{"context":"lint"}]'
    infra "could not read"
}

# add_pull_request_rule <ruleset> <parameters-json>
add_pull_request_rule() { edit "ruleset-$1" ".rules += [{\"type\":\"pull_request\",\"parameters\":$2}]"; }
reviewless='{"required_approving_review_count":0,"require_code_owner_review":false,"require_last_push_approval":false}'

t_pull_request_rule_without_review_is_not_a_review_rule() {
    setup "reviewless pull request rule"
    add_pull_request_rule 2 "$reviewless"
    passes 1
}

t_only_reviewless_pull_request_rule() {
    setup "only a reviewless pull request rule"
    edit ruleset-1 ".rules[0].parameters=$reviewless"
    refuses "no admin bypass"
}

t_pull_request_rule_without_parameters() {
    setup "pull request rule without parameters"
    edit ruleset-1 '.rules[0].parameters=null'
    infra "could not read"
    setup "pull request rule without a review count"
    edit ruleset-1 '.rules[0].parameters={}'
    infra "could not read"
}

t_code_owner_review_alone_is_a_review_rule() {
    local demand
    for demand in '"require_code_owner_review":true' '"require_last_push_approval":true' '"required_reviewers":[{}]'; do
        setup "$demand alone"
        add_pull_request_rule 2 "{\"required_approving_review_count\":0,$demand}"
        refuses "no admin bypass"
    done
}

t_strict_policy_in_bypassable_ruleset() {
    setup "strict policy"
    edit ruleset-3 '.current_user_can_bypass="always" | .rules[0].parameters.strict_required_status_checks_policy=true'
    refuses strict_required_status_checks_policy
    edit ruleset-3 '.current_user_can_bypass="never"'
    passes 1
    edit ruleset-3 '.current_user_can_bypass="always" | .rules[0].parameters.strict_required_status_checks_policy=false'
    passes 1
}

t_merge_methods_without_squash() {
    setup "merge methods"
    edit ruleset-1 '.rules[0].parameters.allowed_merge_methods=["merge"]'
    refuses allowed_merge_methods
    edit ruleset-1 '.rules[0].parameters.allowed_merge_methods=["merge","squash","rebase"]'
    passes 1
}

t_second_review_ruleset_cannot_be_bypassed() {
    setup "second review ruleset"
    add_pull_request_rule 2 '{"required_approving_review_count":1}'
    refuses "no admin bypass"
}

t_second_gate_ruleset_has_bypass_actor() {
    setup "second gate ruleset"
    edit rules '. + [{"type":"required_status_checks","ruleset_id":4,"parameters":{"required_status_checks":[{"context":"codeo/gate"}]}}]'
    fix ruleset-4 '{"id":4,"rules":[{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"codeo/gate"}]}}],"bypass_actors":[{"actor_id":5}],"current_user_can_bypass":"never"}'
    refuses codeo/gate
}

t_review_ruleset_exempt() {
    setup "review ruleset exempt"
    edit ruleset-1 '.current_user_can_bypass="exempt"'
    refuses "no admin bypass"
}

t_head_moved_while_checks_were_read() {
    setup "head moved while checks were read"
    edit rollup '.data.repository.pullRequest.commits.nodes[0].commit.oid="2222222222222222222222222222222222222222"'
    moved "head moved"
}

t_thread_query_errors() {
    setup "thread query errors"
    edit threads '.errors=[{"message":"boom"}]'
    infra "could not read"
}

t_superseded_failed_run_beside_newer_success() {
    setup "superseded failure beside newer success"
    fix check-runs '{"check_runs":[{"id":10,"name":"tests","conclusion":"cancelled","app":{"id":15368}}]}' \
        '{"check_runs":[{"id":20,"name":"tests","conclusion":"success","app":{"id":15368}}]}'
    fix rollup "$(rollup_page true "[$(run_entry tests '"CANCELLED"' true 10 15368)]")" \
        "$(rollup_page false "[$(run_entry tests '"SUCCESS"' true 20 15368),$(ctx_entry lint SUCCESS true)]")"
    passes 1

    # Order across pages does not matter (newest on page 1, superseded failure on page 2)
    fix check-runs '{"check_runs":[{"id":20,"name":"tests","conclusion":"success","app":{"id":15368}}]}' \
        '{"check_runs":[{"id":10,"name":"tests","conclusion":"failure","app":{"id":15368}}]}'
    fix rollup "$(rollup_page true "[$(run_entry tests '"SUCCESS"' true 20 15368)]")" \
        "$(rollup_page false "[$(run_entry tests '"FAILURE"' true 10 15368),$(ctx_entry lint SUCCESS true)]")"
    passes 1

    # Newer failure or pending run superseding older success refuses
    fix check-runs '{"check_runs":[{"id":10,"name":"tests","conclusion":"success","app":{"id":15368}},{"id":30,"name":"tests","conclusion":"failure","app":{"id":15368}}]}'
    refuses tests
    fix check-runs '{"check_runs":[{"id":10,"name":"tests","conclusion":"success","app":{"id":15368}},{"id":30,"name":"tests","conclusion":null,"app":{"id":15368}}]}'
    refuses tests

    # Unpinned check: a second app whose newest run failed still refuses
    setup "two apps disagreeing on unpinned check"
    fix check-runs '{"check_runs":[{"id":100,"name":"tests","conclusion":"success","app":{"id":15368}},{"id":200,"name":"lint","conclusion":"success","app":{"id":15368}},{"id":150,"name":"lint","conclusion":"failure","app":{"id":99999}}]}'
    fix status '{"statuses":[]}'
    fix rollup "$(rollup_page false "[$(run_entry tests '"SUCCESS"' true 100 15368),$(run_entry lint '"SUCCESS"' true 200 15368),$(run_entry lint '"FAILURE"' true 150 99999)]")"
    refuses lint

    # Pinned check ignores an unrelated app's failing run and an unrelated failing commit status
    setup "pinned check ignores unrelated app and status"
    fix check-runs '{"check_runs":[{"id":100,"name":"tests","conclusion":"success","app":{"id":15368}},{"id":300,"name":"tests","conclusion":"failure","app":{"id":99999}}]}'
    fix status '{"statuses":[{"context":"lint","state":"success"},{"context":"tests","state":"failure"}]}'
    fix rollup "$(rollup_page false "[$(run_entry tests '"SUCCESS"' true 100 15368),$(run_entry tests '"FAILURE"' false 300 99999),$(ctx_entry lint SUCCESS true)]")"
    passes 1
}

t_skipped_and_neutral_check_runs_pass() {
    setup "skipped check run"
    fix check-runs '{"check_runs":[{"id":100,"name":"tests","conclusion":"skipped","app":{"id":15368}}]}'
    fix rollup "$(rollup_page false "[$(run_entry tests '"SKIPPED"' true 100 15368),$(ctx_entry lint SUCCESS true)]")"
    passes 1

    setup "neutral check run"
    fix check-runs '{"check_runs":[{"id":100,"name":"tests","conclusion":"neutral","app":{"id":15368}}]}'
    fix rollup "$(rollup_page false "[$(run_entry tests '"NEUTRAL"' true 100 15368),$(ctx_entry lint SUCCESS true)]")"
    passes 1

    setup "timed_out and action_required refuse"
    fix check-runs '{"check_runs":[{"id":100,"name":"tests","conclusion":"timed_out","app":{"id":15368}}]}'
    fix rollup "$(rollup_page false "[$(run_entry tests '"TIMED_OUT"' true 100 15368),$(ctx_entry lint SUCCESS true)]")"
    refuses tests
    fix check-runs '{"check_runs":[{"id":100,"name":"tests","conclusion":"action_required","app":{"id":15368}}]}'
    fix rollup "$(rollup_page false "[$(run_entry tests '"ACTION_REQUIRED"' true 100 15368),$(ctx_entry lint SUCCESS true)]")"
    refuses tests
}

t_classic_protection_enforce_admins_with_review() {
    setup "classic protection enforce_admins + required review"
    edit branch '.protection.enabled=true'
    fix protection '{"enforce_admins":{"enabled":true},"required_pull_request_reviews":{"required_approving_review_count":1,"require_code_owner_reviews":false,"require_last_push_approval":false}}'
    refuses "classic branch protection"

    # Code-owner review alone with enforce_admins refuses
    fix protection '{"enforce_admins":{"enabled":true},"required_pull_request_reviews":{"required_approving_review_count":0,"require_code_owner_reviews":true,"require_last_push_approval":false}}'
    refuses "classic branch protection"

    # Last-push approval alone with enforce_admins refuses
    fix protection '{"enforce_admins":{"enabled":true},"required_pull_request_reviews":{"required_approving_review_count":0,"require_code_owner_reviews":false,"require_last_push_approval":true}}'
    refuses "classic branch protection"

    # enforce_admins=false with classic review passes (admin skips classic protection)
    fix protection '{"enforce_admins":{"enabled":false},"required_pull_request_reviews":{"required_approving_review_count":1,"require_code_owner_reviews":false,"require_last_push_approval":false}}'
    passes 1

    # enforce_admins=true with no required review passes
    fix protection '{"enforce_admins":{"enabled":true},"required_pull_request_reviews":null}'
    passes 1
    fix protection '{"enforce_admins":{"enabled":true},"required_pull_request_reviews":{"required_approving_review_count":0,"require_code_owner_reviews":false,"require_last_push_approval":false}}'
    passes 1

    # Unreadable /protection when protection.enabled=true is infra (4)
    rm "$GH_FIX/protection"
    infra "could not read"
    fix protection '{"enforce_admins":{}}'
    infra "could not read"

    # Missing protection.enabled on branch is infra (4)
    edit branch 'del(.protection.enabled)'
    infra "could not read"
}

t_check_run_missing_id_is_infra() {
    setup "check run missing id"
    fix check-runs '{"check_runs":[{"name":"tests","conclusion":"success","app":{"id":15368}}]}'
    infra "could not read"
    setup "rollup check run missing databaseId"
    fix rollup "$(rollup_page false '[{"__typename":"CheckRun","name":"tests","conclusion":"SUCCESS","checkSuite":{"app":{"databaseId":15368}},"isRequired":true}]')"
    infra "could not read"
}

cases=(
    t_base_differs t_empty_pr_response t_empty_ruleset_response t_empty_branch_response
    t_approved_needs_no_bypass_and_no_further_call t_no_review_rule_needs_no_bypass t_solo_passes_with_user
    t_changes_requested t_review_decision_unreadable t_head_moved t_team_configured t_require_approval
    t_second_pusher_on_page_two t_collaborators_403 t_bot_pusher_is_not_counted t_no_review_ruleset
    t_cannot_bypass_review_ruleset t_ruleset_without_bypass_actors t_unknown_rule_type_in_bypassed_ruleset
    t_gate_ruleset_has_bypass_actor t_no_gate_ruleset t_unresolved_thread_on_page_two
    t_required_check_never_reported t_required_check_pending t_required_check_failing
    t_required_check_from_wrong_app t_classic_protection_check_missing t_is_required_entry_not_success
    t_codeo_gate_itself_ignored t_no_checks_on_the_head t_base_branch_is_url_encoded
    t_classic_check_pinned_to_app t_classic_context_outside_checks t_classic_protection_without_checks
    t_pull_request_rule_without_review_is_not_a_review_rule t_only_reviewless_pull_request_rule
    t_pull_request_rule_without_parameters t_code_owner_review_alone_is_a_review_rule
    t_strict_policy_in_bypassable_ruleset t_merge_methods_without_squash t_second_review_ruleset_cannot_be_bypassed
    t_second_gate_ruleset_has_bypass_actor t_review_ruleset_exempt t_head_moved_while_checks_were_read
    t_thread_query_errors t_superseded_failed_run_beside_newer_success t_skipped_and_neutral_check_runs_pass
    t_classic_protection_enforce_admins_with_review t_check_run_missing_id_is_infra
)
for c in "${cases[@]}"; do "$c"; done

if ((failures > 0)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
