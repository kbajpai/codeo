#!/usr/bin/env bash
# Decides whether a merge may use the admin bypass of a required review, for a solo repository (issue #677, #682).
# Source it (scripts/gate.sh and scripts/release.sh do); it defines functions only, needs gh and jq, and stays
# Bash 3.2 compatible.
#
#   gate_bypass_eval <owner/repo> <base> <pr> <head_sha> <cfg_file> <require_approval> <require_gate>
#       <require_approval> and <require_gate> are true or false. Return codes:
#         0  merge may proceed, with GATE_BYPASS=0 (no bypass needed) or GATE_BYPASS=1 and GATE_BYPASS_USER=<login>
#         1  refused: a review, policy, classic-protection, thread, or required-check condition does not hold
#         3  moved: the PR head moved away from <head_sha> while reading the PR or its checks
#         4  infrastructure: a GitHub API read failed, was truncated, or had an unexpected shape
#       On any non-zero return, GATE_BYPASS=0 and GATE_BYPASS_REASON is set to one line. It never exits and
#       never writes to GitHub.
#
# It reads GitHub live and fails closed: an API error, an unexpected shape or a missing field ends with 4
# (infrastructure). A PR whose review is not required (reviewDecision empty or APPROVED) costs one read.
# Otherwise the bypass holds only when the base branch's review is still just required, the config has no team,
# requireApproval is off, exactly one user can push, the admin can bypass the review rulesets (those with a pull
# request rule that demands a review), no ruleset the admin can bypass holds anything else the bypass would skip
# (another rule type, a strict status check policy, merge methods without squash), codeo/gate (with <require_gate>)
# cannot be bypassed, classic branch protection does not enforce administrators on a required review, no review
# thread is open, and every required check but codeo/gate passed on <head_sha> (judged by the newest run per
# (name, app), with success/skipped/neutral passing for check runs and success for commit statuses), from the app
# it is pinned to by a ruleset or by classic protection.

# shellcheck disable=SC2034  # GATE_BYPASS, GATE_BYPASS_USER and GATE_BYPASS_REASON are read by the caller
gate_bypass_eval() {
    GATE_BYPASS=0
    GATE_BYPASS_USER=""
    GATE_BYPASS_REASON=""
    _gate_bypass_check "$@"
}

_gate_bypass_set_reason() {
    GATE_BYPASS_REASON=$(printf '%s' "$1" | tr '\r\n' '  ')
}

# _gate_bypass_refuse <reason>: policy/review refusal (rc 1)
_gate_bypass_refuse() {
    _gate_bypass_set_reason "$1"
    return 1
}

# _gate_bypass_moved <reason>: PR head moved away from <head_sha> (rc 3)
_gate_bypass_moved() {
    _gate_bypass_set_reason "$1"
    return 3
}

# _gate_bypass_infra <reason>: unreadable or failed GitHub read (rc 4)
_gate_bypass_infra() {
    _gate_bypass_set_reason "$1"
    return 4
}

_gate_bypass_api() { gh api "$@" 2> /dev/null 9>&-; }

# shellcheck disable=SC2016  # the $names in the queries and jq programs are not shell variables
_gate_bypass_check() {
    [[ $# -eq 7 ]] || { _gate_bypass_infra "could not read the arguments of the bypass check"; return 4; }
    local repo=$1 base=$2 pr=$3 head=$4 cfg=$5 require_approval=$6 require_gate=$7
    local owner=${repo%%/*} name=${repo#*/}
    local raw out decision now_head now_base user enc_base rules ids id ruleset rulesets classic_enabled branch runs statuses query
    [[ $pr =~ ^[0-9]+$ && $head =~ ^[0-9a-f]{40,64}$ && -n $base ]] ||
        { _gate_bypass_infra "could not read the PR number, base or head commit"; return 4; }

    # 1. The review decision and current head/base.
    raw=$(gh pr view "$pr" --repo "$repo" --json reviewDecision,headRefOid,baseRefName 2> /dev/null 9>&-) &&
        out=$(jq -ers 'select(length == 1) | .[0]
            | select((.reviewDecision | type) == "string" and (.headRefOid | type) == "string"
                and (.baseRefName | type) == "string")
            | "\(.reviewDecision)|\(.headRefOid)|\(.baseRefName)"' <<< "$raw" 2> /dev/null) ||
        { _gate_bypass_infra "could not read the review decision of PR #$pr"; return 4; }
    decision=${out%%|*}
    out=${out#*|}
    now_head=${out%%|*}
    now_base=${out#*|}
    [[ $now_head == "$head" ]] || { _gate_bypass_moved "PR #$pr head moved from $head to $now_head"; return 3; }
    [[ $now_base == "$base" ]] || { _gate_bypass_refuse "PR #$pr targets base $now_base, not $base"; return 1; }
    case $decision in
        "" | APPROVED) return 0 ;;
        REVIEW_REQUIRED) ;;
        *) _gate_bypass_refuse "the review decision of PR #$pr is $decision"; return 1 ;;
    esac

    # 2. The project's config.
    jq -es 'length == 1 and (.[0] | type == "object" and ((has("team") and .team != null) | not))' \
        "$cfg" > /dev/null 2>&1 ||
        { _gate_bypass_refuse "a team is configured, or the config cannot be read to rule out a team"; return 1; }
    [[ $require_approval == false ]] || { _gate_bypass_refuse "gate.requireApproval is active"; return 1; }

    # 3. Exactly one person can push.
    raw=$(_gate_bypass_api --paginate "repos/$repo/collaborators?per_page=100") &&
        user=$(jq -rs 'if length > 0 and all(.[]; type == "array")
              and all(add[]; (.permissions.push | type) == "boolean" and (.type | type) == "string"
                  and (.login | type) == "string" and .login != "")
            then [add[] | select(.permissions.push and .type == "User") | .login]
              | if length == 1 then .[0] else "" end
            else error("shape") end' <<< "$raw" 2> /dev/null) ||
        { _gate_bypass_infra "not solo: could not read the collaborators"; return 4; }
    [[ -n $user ]] || { _gate_bypass_refuse "the repository is not solo: not exactly one user can push"; return 1; }

    # 4. The rulesets of the base branch.
    enc_base=$(jq -rn --arg b "$base" '$b | @uri') ||
        { _gate_bypass_infra "could not read the base branch name"; return 4; }
    raw=$(_gate_bypass_api --paginate "repos/$repo/rules/branches/$enc_base?per_page=100") &&
        rules=$(jq -cs 'if length > 0 and all(.[]; type == "array")
              and all(add[]; (.type | type) == "string" and (.ruleset_id | type) == "number"
                  and (.type != "required_status_checks"
                      or ((.parameters.required_status_checks | type) == "array"
                          and all(.parameters.required_status_checks[]; (.context | type) == "string"))))
            then add else error("shape") end' <<< "$raw" 2> /dev/null) &&
        ids=$(jq -r '[.[].ruleset_id] | unique | .[]' <<< "$rules" 2> /dev/null) ||
        { _gate_bypass_infra "could not read the rules of $base"; return 4; }
    rulesets=""
    for id in $ids; do
        raw=$(_gate_bypass_api "repos/$repo/rulesets/$id") &&
            ruleset=$(jq -ces 'select(length == 1) | .[0] | select((.rules | type) == "array" and (.bypass_actors | type) == "array"
                  and (.current_user_can_bypass | type) == "string"
                  and all(.rules[]; (.type | type) == "string"
                      and (.type != "pull_request"
                          or ((.parameters | type) == "object"
                              and (.parameters.required_approving_review_count | type) == "number"))
                      and (.type != "required_status_checks"
                          or ((.parameters.required_status_checks | type) == "array"
                              and all(.parameters.required_status_checks[]; (.context | type) == "string")))))' \
                <<< "$raw" 2> /dev/null) ||
            { _gate_bypass_infra "could not read ruleset $id (rules, bypass_actors and current_user_can_bypass)"; return 4; }
        rulesets+="$ruleset"$'\n'
    done
    out=$(printf '%s' "$rulesets" | jq -rs --arg gate "$require_gate" '
        def demands: .required_approving_review_count > 0 or .require_code_owner_review == true
            or .require_last_push_approval == true
            or (.required_reviewers | type == "array" and length > 0);
        def reviews: any(.rules[] | select(.type == "pull_request") | .parameters; demands);
        def gates: any(.rules[] | select(.type == "required_status_checks")
            | .parameters.required_status_checks[]; .context == "codeo/gate");
        ([.[] | select(reviews)]) as $review
        | ([.[] | select(.current_user_can_bypass != "never") | .rules[].type
              | select(IN("pull_request", "required_status_checks", "non_fast_forward", "deletion") | not)]) as $other
        | ([.[] | select(.current_user_can_bypass != "never") | .rules[]]) as $skipped
        | ([.[] | select(gates)]) as $gated
        | if ($review | length) == 0
              or any($review[]; .current_user_can_bypass | IN("always", "pull_requests_only") | not)
          then "no admin bypass of the required review"
          elif ($other | length) > 0
          then "the admin merge would skip the \($other[0]) rule unchecked"
          elif any($skipped[]; .type == "required_status_checks"
              and .parameters.strict_required_status_checks_policy != false)
          then "the admin merge would skip strict_required_status_checks_policy unchecked"
          elif any($skipped[]; .type == "pull_request" and (.parameters
              | has("allowed_merge_methods")
                  and (.allowed_merge_methods | type != "array" or all(.[]; . != "squash"))))
          then "the admin merge would skip allowed_merge_methods, which does not include squash"
          elif $gate != "false" and (($gated | length) == 0
              or any($gated[]; .bypass_actors != [] or .current_user_can_bypass != "never"))
          then "codeo/gate is not required by a ruleset without any bypass"
          else "ok" end' 2> /dev/null) ||
        { _gate_bypass_infra "could not read the rulesets of $base"; return 4; }
    [[ $out == ok ]] || { _gate_bypass_refuse "$out"; return 1; }

    # 5. Classic branch protection: read required status checks (for step 7) and, when classic protection is
    # enabled, verify that administrators are not enforced on a classic required review (which --admin cannot skip).
    raw=$(_gate_bypass_api "repos/$repo/branches/$enc_base") &&
        classic_enabled=$(jq -rs 'if length == 1 and (.[0].protection | type) == "object"
                and (.[0].protection.enabled | type) == "boolean"
            then (.[0].protection.enabled | tostring) else error("shape") end' <<< "$raw" 2> /dev/null) &&
        branch=$(jq -ces 'select(length == 1) | .[0].protection.required_status_checks
            | select((.contexts | type) == "array" and all(.contexts[]; type == "string")
                and (.checks | type) == "array"
                and all(.checks[]; type == "object" and (.context | type) == "string" and has("app_id")
                    and (.app_id | type | IN("number", "null"))))
            | [.checks[].context] as $listed
            | [(.checks[] | {context, app: (if .app_id != null and .app_id > 0 then .app_id else null end)}),
               (.contexts[] | select(IN($listed[]) | not) | {context: ., app: null})]' <<< "$raw" 2> /dev/null) ||
        { _gate_bypass_infra "could not read the protection of $base"; return 4; }
    if [[ $classic_enabled == true ]]; then
        raw=$(_gate_bypass_api "repos/$repo/branches/$enc_base/protection") &&
            out=$(jq -rs --arg base "$base" 'if length == 1 and (.[0] | type) == "object"
                    and (.[0].enforce_admins | type) == "object"
                    and (.[0].enforce_admins.enabled | type) == "boolean"
                    and ((.[0] | has("required_pull_request_reviews") | not)
                        or .[0].required_pull_request_reviews == null
                        or ((.[0].required_pull_request_reviews | type) == "object"
                            and ((.[0].required_pull_request_reviews.required_approving_review_count // 0) | type) == "number"
                            and ((.[0].required_pull_request_reviews.require_code_owner_reviews // false) | type) == "boolean"
                            and ((.[0].required_pull_request_reviews.require_last_push_approval // false) | type) == "boolean"))
                then .[0]
                    | if .enforce_admins.enabled
                          and (.required_pull_request_reviews | type) == "object"
                          and ((.required_pull_request_reviews.required_approving_review_count // 0) > 0
                              or .required_pull_request_reviews.require_code_owner_reviews == true
                              or .required_pull_request_reviews.require_last_push_approval == true)
                      then "classic branch protection on \($base) requires a review and enforces administrators"
                      else "ok" end
                else error("shape") end' <<< "$raw" 2> /dev/null) ||
            { _gate_bypass_infra "could not read the classic branch protection of $base"; return 4; }
        [[ $out == ok ]] || { _gate_bypass_refuse "$out"; return 1; }
    fi

    # 6. No review thread is open.
    query='query($owner:String!,$name:String!,$pr:Int!,$endCursor:String){repository(owner:$owner,name:$name){pullRequest(number:$pr){reviewThreads(first:100,after:$endCursor){pageInfo{hasNextPage endCursor} nodes{isResolved}}}}}'
    raw=$(_gate_bypass_api graphql --paginate -f "query=$query" -f "owner=$owner" -f "name=$name" -F "pr=$pr") &&
        out=$(jq -rs '[.[] | if has("errors") then error("errors") else .data.repository.pullRequest.reviewThreads end] as $p
            | if ($p | length) > 0 and all($p[]; (.nodes | type) == "array" and (.pageInfo.hasNextPage | type) == "boolean"
                      and all(.nodes[]; (.isResolved | type) == "boolean"))
                  and $p[-1].pageInfo.hasNextPage == false
              then (if all($p[].nodes[]; .isResolved) then "ok" else "open" end)
              else error("shape") end' <<< "$raw" 2> /dev/null) ||
        { _gate_bypass_infra "could not read the review threads of PR #$pr"; return 4; }
    [[ $out == ok ]] || { _gate_bypass_refuse "PR #$pr has an unresolved review thread"; return 1; }

    # 7. Every required context has a passing newest result on the head. Check runs are judged by the newest run
    # (highest id) per (name, app), with conclusion in (success, skipped, neutral) passing; commit statuses pass
    # only on state == success. A context pinned to an app needs a check run of that app: a commit status does
    # not say which app wrote it.
    raw=$(_gate_bypass_api --paginate "repos/$repo/commits/$head/check-runs?per_page=100") &&
        runs=$(jq -cs 'if length > 0 and all(.[]; (.check_runs | type) == "array")
              and all(.[].check_runs[]; (.id | type) == "number" and (.name | type) == "string"
                  and has("conclusion") and (.app.id | type) == "number")
            then [.[].check_runs[] | {id, name, conclusion, app: .app.id}] else error("shape") end' <<< "$raw" 2> /dev/null) ||
        { _gate_bypass_infra "could not read the check runs of $head"; return 4; }
    raw=$(_gate_bypass_api --paginate "repos/$repo/commits/$head/status?per_page=100") &&
        statuses=$(jq -cs 'if length > 0 and all(.[]; (.statuses | type) == "array")
              and all(.[].statuses[]; (.context | type) == "string" and (.state | type) == "string")
            then [.[].statuses[] | {context, state}] else error("shape") end' <<< "$raw" 2> /dev/null) ||
        { _gate_bypass_infra "could not read the commit statuses of $head"; return 4; }
    out=$(printf '%s\n' "$rules" "$branch" "$runs" "$statuses" | jq -rs '
        . as [$rules, $classic, $runs, $statuses]
        | ($runs | group_by([.name, .app]) | map(max_by(.id))) as $latest
        | [($rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks[]
              | {context, app: .integration_id}),
           $classic[]]
        | [.[] | select(.context != "codeo/gate")
              | . as $want
              | [$latest[] | select(.name == $want.context and ($want.app == null or .app == $want.app))
                    | .conclusion] as $checked
              | [$statuses[] | select(.context == $want.context) | .state] as $posted
              | select(if $want.app != null then
                    ($checked | length) == 0 or any($checked[]; IN("success", "skipped", "neutral") | not)
                  else
                    (($checked + $posted) | length) == 0
                        or any($checked[]; IN("success", "skipped", "neutral") | not)
                        or any($posted[]; . != "success")
                  end)
              | .context]
        | if length == 0 then "ok" else "required check \(.[0]) has not passed on the head commit" end' 2> /dev/null) ||
        { _gate_bypass_infra "could not read the required checks of $base"; return 4; }
    [[ $out == ok ]] || { _gate_bypass_refuse "$out"; return 1; }

    # 8. Nothing GitHub itself marks as required for this PR is short of passing (newest CheckRun by databaseId
    # per (name, app) in SUCCESS/SKIPPED/NEUTRAL; StatusContext == SUCCESS). A null rollup means the commit has
    # no checks at all; step 7 has then already refused any context that should be there.
    query='query($owner:String!,$name:String!,$pr:Int!,$endCursor:String){repository(owner:$owner,name:$name){pullRequest(number:$pr){commits(last:1){nodes{commit{oid statusCheckRollup{contexts(first:100,after:$endCursor){pageInfo{hasNextPage endCursor} nodes{__typename ... on CheckRun{name conclusion databaseId checkSuite{app{databaseId}} isRequired(pullRequestNumber:$pr)} ... on StatusContext{context state isRequired(pullRequestNumber:$pr)}}}}}}}}}}'
    raw=$(_gate_bypass_api graphql --paginate -f "query=$query" -f "owner=$owner" -f "name=$name" -F "pr=$pr") &&
        out=$(jq -rs --arg head "$head" '
            [.[] | if has("errors") then error("errors") else .data.repository.pullRequest.commits.nodes end
                | if type == "array" and length == 1 then .[0].commit else error("shape") end
                | if type == "object" and has("statusCheckRollup") and (.oid | type) == "string" then . else error("shape") end] as $c
            | if ($c | length) == 0 then error("empty")
              elif any($c[]; .oid != $head) then "moved"
              elif all($c[]; .statusCheckRollup == null) then "ok"
              else [$c[] | .statusCheckRollup.contexts] as $p
                | if all($p[]; (.nodes | type) == "array" and (.pageInfo.hasNextPage | type) == "boolean"
                          and all(.nodes[];
                              (.__typename == "CheckRun"
                                  and (.isRequired | type) == "boolean"
                                  and (.name | type) == "string"
                                  and has("conclusion")
                                  and (.databaseId | type) == "number"
                                  and (.checkSuite | type) == "object"
                                  and (.checkSuite.app == null
                                      or ((.checkSuite.app | type) == "object"
                                          and (.checkSuite.app.databaseId | type) == "number")))
                              or (.__typename == "StatusContext"
                                  and (.isRequired | type) == "boolean"
                                  and (.context | type) == "string"
                                  and (.state | type) == "string")))
                      and $p[-1].pageInfo.hasNextPage == false
                  then (([$p[].nodes[] | select(.__typename == "CheckRun" and .isRequired and .name != "codeo/gate")]
                            | group_by([.name, (.checkSuite.app.databaseId // null)])
                            | map(max_by(.databaseId))
                            | [.[] | select((.conclusion | IN("SUCCESS", "SKIPPED", "NEUTRAL")) | not) | .name])
                        + [$p[].nodes[] | select(.__typename == "StatusContext" and .isRequired
                            and .context != "codeo/gate" and .state != "SUCCESS") | .context])
                    | if length == 0 then "ok" else "required check \(.[0]) has not passed on the head commit" end
                  else error("shape") end
              end' <<< "$raw" 2> /dev/null) ||
        { _gate_bypass_infra "could not read the required status of the checks of PR #$pr"; return 4; }
    if [[ $out == moved ]]; then
        _gate_bypass_moved "the PR head moved while its checks were read"
        return 3
    fi
    [[ $out == ok ]] || { _gate_bypass_refuse "$out"; return 1; }

    GATE_BYPASS=1
    GATE_BYPASS_USER=$user
    return 0
}
