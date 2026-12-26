#!/usr/bin/env bash
# Every GitHub call the pipeline's skills and scripts make, as plain REST through `gh api` —
# never gh issue/pr/run, which are GraphQL underneath and refused by a Claude Code on the web
# session's egress proxy regardless of token.
# A container's `gh` login and a web session's `GH_TOKEN` — required there, since `gh` makes no
# call at all without a token — both satisfy plain `gh api`, so this one script is the whole
# call surface in both hosts.
#
#   github.sh <verb> [args...]
#       Prints JSON (or plain text, one per line, for list verbs) on stdout and exits 0, or one
#       reason on stderr and exits non-zero. The repository is repo.owner/repo.name from the
#       project's .codeo/config.json.
#
#   Verbs: issue view|assignee-add|assignee-remove|search|list|comment|comments|create|list-label, issue-types (prints nothing
#   when the owner is a user, who has none), user login|whoami (whoami: <login><TAB><type>, a person only),
#   pr list-for-branch|view|get|files|reviews|comments|review-comments|checks|gate-status|create [--draft]|comment
#   (issue list [open|closed|all] prints {number,title,state} only; read one issue's body with
#   issue view <N>; issue comment <N> <body-file> prints nothing; issue comments <N> and issue list-label <label>
#   print one compact JSON object per line; issue create <title> <body-file> [label...] prints
#   {number,html_url}; bodies always come from a file),
#   (files <N>: the changed paths, one per line), run list,
#   workflow dispatch <workflow-file> <ref> (prints nothing on success; the ref must carry the
#   workflow file and the caller needs `actions: write`), label list | label create <name>
#   (prints nothing on success; an existing label fails),
#   ref put <ref> <message-file> (prints the new root commit's sha) | ref delete <ref> (prints
#   nothing, also when the ref is already gone); both only for refs/codeo/live/<issue>/<login>/<machine> where <login> is the caller's own
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/identity.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/machine.sh"
# Read inside $(...), where codeo_cfg_required's exit ends only the subshell; the || exit then
# ends the script, for an unusable config and for a key that is merely absent alike.
owner=$(codeo_cfg_required .repo.owner) || exit 1
name=$(codeo_cfg_required .repo.name) || exit 1
die() { echo "github: $*" >&2; exit 1; }
codeo_valid_slug "$owner" || die "invalid repo.owner: $owner"
codeo_valid_slug "$name" || die "invalid repo.name: $name"
repo=$owner/$name

require_uint() {
    local label=$1 val=${2:-}
    [[ $val =~ ^[0-9]+$ ]] || die "invalid $label: $val (expected numeric ID)"
}

require_workflow() {
    local val=${1:-}
    codeo_valid_slug "$val" || die "invalid workflow file: $val"
}

lc() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# GET /user (User accounts only), else (web session only) $CODEO_GITHUB_LOGIN, else nothing — both
# `/user` and the org-level issue-types endpoint are refused on a web session's proxy credential
# regardless of token, because neither is scoped to this repository.
user_login() {
    local row login type
    if row=$(gh api user -q '[.login,.type]|@tsv' 2>/dev/null); then
        login=${row%%$'\t'*}
        type=${row#*$'\t'}
        if [[ $type != User ]]; then
            echo "github: $login is a ${type:-unknown} account, not a person: sign in with your own GitHub login" >&2
            return 1
        fi
        echo "$login"
    elif codeo_is_web_session && [[ -n ${CODEO_GITHUB_LOGIN:-} ]]; then
        echo "$CODEO_GITHUB_LOGIN"
    else
        echo "github: no login: GET /user was refused and \$CODEO_GITHUB_LOGIN is unset (or ignored outside a hosted web session)" >&2
        return 1
    fi
}

# REST's mergeable_state to the GraphQL-style token the close step's prose already names.
normalize_mergeable_state() {
    case $1 in
        behind) echo BEHIND ;;
        dirty) echo CONFLICTING ;;
        clean) echo CLEAN ;;
        blocked) echo BLOCKED ;;
        unstable) echo UNSTABLE ;;
        draft) echo DRAFT ;;
        *) echo UNKNOWN ;;
    esac
}

# The PR for a branch plus its review decision. A function so the temp file has one owner.
pr_list_for_branch() {
    local branch=$1 n decision=null
    # Not local: the trap fires at exit, when a local is gone, so the path is expanded by the
    # trap itself (single quotes) rather than baked into it now — a quote in $TMPDIR would end a
    # baked-in path early and leave the file behind.
    tmp=$(mktemp)
    # EXIT, not RETURN: die calls exit, which never fires a RETURN trap, and nothing else in this
    # script sets an EXIT trap for this one to clobber.
    trap 'rm -f "$tmp"' EXIT
    gh api -X GET "repos/$repo/pulls" -f "head=$owner:$branch" -f state=all \
        -q '.[0] | {number,html_url,state,merged_at,merge_commit_sha,head_sha:.head.sha,base_ref:.base.ref}' \
        > "$tmp" || die "pr list-for-branch $branch: GET failed"
    n=$(jq -r '.number // empty' "$tmp")
    if [[ -n $n ]]; then
        require_uint "PR number" "$n"
        # -q runs per page, which would break group_by across pages, so page first and merge with
        # jq -s. Like GitHub's reviewDecision, only APPROVED / CHANGES_REQUESTED / DISMISSED count:
        # a later COMMENTED (or PENDING) review must not erase an approval, and a reviewer whose
        # last counting review was DISMISSED has no decision.
        decision=$(gh api --paginate "repos/$repo/pulls/$n/reviews" \
            | jq -rs 'add // []
                | map(select(.state == "APPROVED" or .state == "CHANGES_REQUESTED" or .state == "DISMISSED"))
                | group_by(.user.login) | map(sort_by(.submitted_at) | last.state)
                | if any(. == "CHANGES_REQUESTED") then "CHANGES_REQUESTED"
                  elif any(. == "APPROVED") then "APPROVED" else "null" end') \
            || die "pr list-for-branch $branch: could not read reviews for PR $n"
    fi
    jq --arg d "$decision" '. + {review_decision: ($d | if . == "null" then null else . end)}' "$tmp"
}

group=${1:-}; shift || true
case $group in
    issue)
        sub=${1:?issue subcommand}; shift
        case $sub in
            view)
                n=${1:?issue number}
                require_uint "issue number" "$n"
                # Captured, then printed: gh api writes a failed call's error body to stdout, and a
                # failure must leave stdout empty with one reason on stderr.
                out=$(gh api "repos/$repo/issues/$n" \
                    -q '{number,title,state,closed_at,html_url,body,labels:[.labels[].name],assignees:[.assignees[].login]}') \
                    || die "issue $n: GET failed"
                printf '%s\n' "$out"
                ;;
            assignee-add)
                n=${1:?issue number}
                require_uint "issue number" "$n"
                login=${2:-$(user_login)} || exit 1
                gh api -X POST "repos/$repo/issues/$n/assignees" -f "assignees[]=$login" >/dev/null \
                    || die "issue $n: could not add assignee $login"
                ;;
            assignee-remove)
                n=${1:?issue number}
                require_uint "issue number" "$n"
                login=${2:-}
                [[ -n $login ]] || die "issue assignee-remove needs the login to remove"
                gh api -X DELETE "repos/$repo/issues/$n/assignees" -f "assignees[]=$login" >/dev/null \
                    || die "issue $n: could not remove assignee $login"
                ;;
            search)
                q=${1:?query}
                # /search/* is refused by a web session's proxy as not repository-scoped, whatever
                # the query, so on any failure the check is redone locally over the repository's
                # own issue list, which is scoped. Every word must appear (GitHub search ANDs
                # terms too), case-insensitively, in the title or body. The primary call is
                # captured so a refused call's error body never reaches stdout.
                if out=$(gh api -X GET "search/issues" -f "q=repo:$repo is:issue $q" \
                        -q '.items[] | {number,title,state}' 2>/dev/null); then
                    [[ -z $out ]] || printf '%s\n' "$out"
                else
                    echo "github: search refused; matched locally against the repository's issues" >&2
                    # gh's -q takes no --arg, so the query reaches the filter through the environment.
                    out=$(Q="$q" gh api -X GET "repos/$repo/issues" -f state=all --paginate \
                        -q '.[] | select(.pull_request == null)
                            | ((.title + " " + (.body // "")) | ascii_downcase) as $text
                            | select(all((env.Q | ascii_downcase | split(" "))[] | select(length > 0); . as $w | $text | contains($w)))
                            | {number,title,state}') \
                        || die "search failed"
                    [[ -z $out ]] || printf '%s\n' "$out"
                fi
                ;;
            list)
                state=${1:-all}
                [[ $state == open || $state == closed || $state == all ]] || die "usage: github.sh issue list [open|closed|all]"
                out=$(gh api -X GET "repos/$repo/issues" -f "state=$state" --paginate \
                    -q '.[] | select(.pull_request == null) | {number,title,state}') \
                    || die "issue list failed"
                [[ -z $out ]] || printf '%s\n' "$out"
                ;;
            comment)
                n=${1:?issue number}; body_file=${2:?body file}
                require_uint "issue number" "$n"
                gh api -X POST "repos/$repo/issues/$n/comments" -F "body=@$body_file" >/dev/null \
                    || die "issue comment $n: POST failed"
                ;;
            comments)
                n=${1:?issue number}
                require_uint "issue number" "$n"
                out=$(gh api -X GET "repos/$repo/issues/$n/comments" --paginate \
                    -q '.[] | {id,body,created_at,user:.user.login}') \
                    || die "issue comments $n: GET failed"
                [[ -z $out ]] || printf '%s\n' "$out"
                ;;
            create)
                title=${1:?title}; body_file=${2:?body file}; shift 2
                labels=()
                for l in "$@"; do labels+=(-f "labels[]=$l"); done
                # Captured, then printed, like pr create: a failed POST's error body stays off stdout.
                out=$(gh api -X POST "repos/$repo/issues" -f "title=$title" -F "body=@$body_file" \
                    ${labels[@]+"${labels[@]}"} -q '{number,html_url}') \
                    || die "issue create: POST failed"
                printf '%s\n' "$out"
                ;;
            list-label)
                label=${1:?label}
                out=$(gh api -X GET "repos/$repo/issues" -f state=all -f "labels=$label" --paginate \
                    -q '.[] | select(.pull_request == null) | {number,title,state}') \
                    || die "issue list-label $label: GET failed"
                [[ -z $out ]] || printf '%s\n' "$out"
                ;;
            *) die "unknown issue subcommand: $sub" ;;
        esac
        ;;
    issue-types)
        # A user-owned repository has no issue types and no org endpoint to ask, so the answer is
        # nothing rather than the fixed list. A failed lookup is not proof of a user: carry on as
        # for an org, whose own fallback below covers a refusal.
        if [[ $(gh api "users/$owner" -q .type 2>/dev/null || true) == User ]]; then
            exit 0
        fi
        if out=$(gh api "orgs/$owner/issue-types" -q '.[].name' 2>/dev/null); then
            printf '%s\n' "$out"
        else
            echo "github: orgs/$owner/issue-types refused; falling back to the fixed list" >&2
            printf '%s\n' Bug Feature Task
        fi
        ;;
    user)
        sub=${1:?user subcommand}; shift
        case $sub in
            login) user_login ;;
            whoami) codeo_whoami ;;
            *) die "unknown user subcommand: $sub" ;;
        esac
        ;;
    pr)
        sub=${1:?pr subcommand}; shift
        case $sub in
            list-for-branch) pr_list_for_branch "${1:?branch}" ;;
            view)
                n=${1:?pr number}
                require_uint "PR number" "$n"
                # One fetch, so state and mergeable come from the same moment.
                pr=$(gh api "repos/$repo/pulls/$n") || die "pr view $n: GET failed"
                [[ -n $pr ]] || die "pr view $n: empty response"
                # mergeable is JSON null while GitHub computes it; jq passes it through as null.
                state=$(jq -r '.mergeable_state // ""' <<<"$pr") || die "pr view $n: unreadable response"
                jq -n --arg s "$(normalize_mergeable_state "$state")" \
                    --argjson m "$(jq -c '.mergeable' <<<"$pr")" \
                    '{mergeable: $m, mergeStateStatus: $s}'
                ;;
            get)
                # What cleanup.sh proves from: the PR's state, when it merged (null when not) and its head branch.
                n=${1:?pr number}
                require_uint "PR number" "$n"
                out=$(gh api "repos/$repo/pulls/$n" -q '{state,merged_at,head_ref:.head.ref}') || die "pr get $n: GET failed"
                [[ -n $out ]] || die "pr get $n: empty response"
                printf '%s\n' "$out"
                ;;
            files)
                # The paths a PR changes (each page of the paginated list), one per line; a rename prints its new path and the path it left.
                n=${1:?pr number}
                require_uint "PR number" "$n"
                out=$(gh api --paginate -X GET "repos/$repo/pulls/$n/files" -q '.[] | .filename, (.previous_filename // empty)') || die "pr files $n: GET failed"
                [[ -z $out ]] || printf '%s\n' "$out"
                ;;
            reviews)
                n=${1:?pr number}
                require_uint "PR number" "$n"
                out=$(gh api "repos/$repo/pulls/$n/reviews") || die "pr reviews $n: GET failed"
                printf '%s\n' "$out"
                ;;
            comments)
                n=${1:?pr number}
                require_uint "PR number" "$n"
                out=$(gh api "repos/$repo/issues/$n/comments") || die "pr comments $n: GET failed"
                printf '%s\n' "$out"
                ;;
            review-comments)
                n=${1:?pr number}
                require_uint "PR number" "$n"
                out=$(gh api "repos/$repo/pulls/$n/comments") || die "pr review-comments $n: GET failed"
                printf '%s\n' "$out"
                ;;
            checks)
                n=${1:?pr number}
                require_uint "PR number" "$n"
                sha=$(gh api "repos/$repo/pulls/$n" -q '.head.sha') || die "pr checks $n: could not read head sha"
                [[ $sha =~ ^[0-9A-Fa-f]{7,64}$ ]] || die "pr checks $n: invalid head sha: $sha"
                # -q runs per page, so each page emits its runs one per line and jq -s folds them
                # into the single array a caller expects.
                out=$(gh api --paginate "repos/$repo/commits/$sha/check-runs" -q '.check_runs[]') \
                    || die "pr checks $n: GET failed"
                jq -s '.' <<<"$out"
                ;;
            gate-status)
                n=${1:?pr number}
                require_uint "PR number" "$n"
                qlabel=${2:-ready-to-merge}
                pr=$(gh api "repos/$repo/pulls/$n") || die "pr gate-status $n: GET failed"
                [[ -n $pr ]] || die "pr gate-status $n: empty response"
                comments=$(gh api --paginate "repos/$repo/issues/$n/comments") \
                    || die "pr gate-status $n: could not read comments"
                all_comments=$(jq -s 'add // []' <<<"$comments") \
                    || die "pr gate-status $n: unreadable comments"
                sha=$(jq -r '.head.sha // ""' <<<"$pr") || die "pr gate-status $n: unreadable response"
                gate_commit_state=""
                if [[ $sha =~ ^[0-9A-Fa-f]{6,64}$ ]]; then
                    status_json=$(gh api "repos/$repo/commits/$sha/status") \
                        || die "pr gate-status $n: could not read commit status"
                    gate_commit_state=$(jq -r '[(.statuses // [])[] | select(.context == "codeo/gate") | .state] | first // ""' <<<"$status_json") \
                        || die "pr gate-status $n: unreadable commit status"
                fi
                gatekeeper=$(codeo_cfg .gate.gatekeeper 2>/dev/null || true)
                gatekeeper_low=$(printf '%s' "$gatekeeper" | LC_ALL=C tr '[:upper:]' '[:lower:]')
                trusted_logins=()
                while IFS= read -r author; do
                    [[ -n $author ]] || continue
                    if [[ -n $gatekeeper ]]; then
                        author_low=$(printf '%s' "$author" | LC_ALL=C tr '[:upper:]' '[:lower:]')
                        [[ $author_low == "$gatekeeper_low" ]] && trusted_logins+=("$author")
                    else
                        author_enc=$(jq -rn --arg u "$author" '$u | @uri')
                        perm=$(gh api "repos/$repo/collaborators/$author_enc/permission" -q .permission 2>/dev/null || true)
                        if [[ $perm == write || $perm == maintain || $perm == admin ]]; then
                            trusted_logins+=("$author")
                        fi
                    fi
                done < <(jq -r '[.[] | select((.body // "") | contains("<!-- codeo-gate -->")) | .user.login // empty] | unique[]' <<<"$all_comments")
                if [[ ${#trusted_logins[@]} -gt 0 ]]; then
                    trusted_json=$(printf '%s\n' "${trusted_logins[@]}" | jq -R . | jq -s -c .)
                else
                    trusted_json='[]'
                fi
                jq -n --argjson pr "$pr" --arg l "$qlabel" --argjson cs "$all_comments" \
                    --argjson trusted "$trusted_json" --arg cstate "$gate_commit_state" '
                    ($pr.head.sha // "") as $sha
                    | ([($pr.labels // [])[].name] | any(. == $l)) as $queued
                    | ([$cs[] | select(((.body // "") | contains("<!-- codeo-gate -->"))
                        and ((.user.login // "") as $u | ($u != "") and (($trusted | index($u)) != null)))] | last // null) as $last
                    | if $last == null then
                        {comment_kind: "none", failed_gate: null, stale: false, comment_url: null, comment_body: null,
                         status: (if $queued then "queued" else "not_queued" end)}
                      elif (($last.body // "") | contains("<!-- codeo-gate:moved -->")) then
                        {comment_kind: "moved", failed_gate: null, stale: false,
                         comment_url: ($last.html_url // null), comment_body: ($last.body // null),
                         status: (if $queued then "revalidating" else "not_queued" end)}
                      elif (($last.body // "") | test("\\*\\*codeo gate: `[^`]+` failed\\*\\*")) then
                        (($last.body // "") | capture("\\*\\*codeo gate: `(?<g>[^`]+)` failed\\*\\*").g) as $gate
                        | (($sha != "") and (($last.body // "") | contains("- PR head: `" + $sha + "`"))) as $matches_head
                        | ($matches_head and ($cstate == "failure" or $cstate == "error")) as $confirmed_fail
                        | {comment_kind: "failed", failed_gate: $gate, stale: ($confirmed_fail | not),
                           comment_url: ($last.html_url // null), comment_body: ($last.body // null),
                           status: (if $confirmed_fail then "failed"
                                    elif ($matches_head and $cstate == "pending" and $queued) then "revalidating"
                                    elif ($matches_head and $cstate == "success" and ($queued | not)) then "validated"
                                    elif $queued then "queued" else "not_queued" end)}
                      else
                        {comment_kind: "validated", failed_gate: null, stale: false,
                         comment_url: ($last.html_url // null), comment_body: ($last.body // null),
                         status: (if $queued then "queued" else "validated" end)}
                      end
                    | {number: ($pr.number // null), state: ($pr.state // ""), head_sha: $sha, label: $l, queued: $queued,
                       commit_status: (if $cstate == "" then null else $cstate end)} + .
                ' || die "pr gate-status $n: unreadable response"
                ;;
            create)
                # --draft opens it as a draft; -F so GitHub receives the boolean, not the string. The +
                # expansion keeps an empty array legal under set -u on bash 4.3.
                draft=()
                [[ ${1:-} == --draft ]] && { draft=(-F draft=true); shift; }
                title=${1:?title}; body_file=${2:?body file}; head=${3:?head}; base=${4:?base}
                # Captured, then printed, like every read verb: a failed POST's error body must
                # not reach stdout, which close reads {number,html_url} from.
                out=$(gh api -X POST "repos/$repo/pulls" -f "title=$title" -F "body=@$body_file" \
                    -f "head=$head" -f "base=$base" ${draft[@]+"${draft[@]}"} -q '{number,html_url}') \
                    || die "pr create: POST failed"
                printf '%s\n' "$out"
                ;;
            comment)
                n=${1:?pr number}; body_file=${2:?body file}
                require_uint "PR number" "$n"
                gh api -X POST "repos/$repo/issues/$n/comments" -F "body=@$body_file" >/dev/null \
                    || die "pr comment $n: POST failed"
                ;;
            *) die "unknown pr subcommand: $sub" ;;
        esac
        ;;
    run)
        sub=${1:?run subcommand}; shift
        [[ $sub == list ]] || die "unknown run subcommand: $sub"
        workflow=${1:?workflow file}; sha=${2:?commit sha}
        require_workflow "$workflow"
        out=$(gh api -X GET "repos/$repo/actions/workflows/$workflow/runs" -f "head_sha=$sha" \
            -q '.workflow_runs[] | {status,conclusion,html_url}') || die "run list: GET failed"
        [[ -z $out ]] || printf '%s\n' "$out"
        ;;
    workflow)
        sub=${1:?workflow subcommand}; shift
        [[ $sub == dispatch ]] || die "unknown workflow subcommand: $sub"
        file=${1:?workflow file}; ref=${2:?ref}
        require_workflow "$file"
        # GitHub answers 204 with no body, so success prints nothing. The ref must carry the
        # workflow file (a workflow_dispatch trigger only exists on the ref it is defined on), and
        # the caller's token needs `actions: write`; either shortfall fails the POST.
        gh api -X POST "repos/$repo/actions/workflows/$file/dispatches" -f "ref=$ref" >/dev/null \
            || die "workflow dispatch $file $ref: POST failed"
        ;;
    label)
        sub=${1:?label subcommand}; shift
        case $sub in
            list)
                out=$(gh api --paginate "repos/$repo/labels" -q '.[].name') || die "label list: GET failed"
                [[ -z $out ]] || printf '%s\n' "$out"
                ;;
            create)
                label=${1:?label name}
                # GitHub's default colour; an existing label fails the POST (422) like any other error.
                gh api -X POST "repos/$repo/labels" -f "name=$label" >/dev/null \
                    || die "label create $label: POST failed"
                ;;
            *) die "unknown label subcommand: $sub" ;;
        esac
        ;;
    ref)
        sub=${1:?ref subcommand}; shift
        case $sub in
            put|delete) ;;
            *) die "unknown ref subcommand: $sub" ;;
        esac
        # Only the live-session signal's namespace may be written through this verb.
        # The whole shape is checked: a glob would let `*` match `/` and `..` and walk out of it.
        [[ ${1:-} =~ ^refs/codeo/live/[0-9]+/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ && ${1:-} != *..* ]] \
            || die "ref $sub: only refs/codeo/live/<issue>/<login>/<machine> may be written, got ${1:-nothing}"
        ref=$1; api_ref=${ref#refs/}
        # A signal is written only under the caller's own login: the segment after the issue must be the
        # login (case-insensitively; a ref label is the login made a valid ref component).
        [[ $ref =~ ^refs/codeo/live/[0-9]+/([A-Za-z0-9._-]+)/[A-Za-z0-9._-]+$ ]]
        owner_seg=${BASH_REMATCH[1]}
        me=$(user_login) || die "ref $sub: cannot tell who you are, so $ref is not written"
        [[ -n $me ]] || die "ref $sub: cannot tell who you are, so $ref is not written"
        my_label=$(codeo_ref_label "$me")
        [[ $(lc "$owner_seg") == "$(lc "$my_label")" ]] || die "ref $sub: $ref belongs to $owner_seg, you are $me"
        case $sub in
            put)
                msg_file=${2:?message file}
                base=$(codeo_base_branch) || exit 1
                head=$(gh api "repos/$repo/git/ref/heads/$base" -q .object.sha) \
                    || die "ref put $ref: could not read the head of $base"
                # The commit reuses the base head's tree; the signal's own tree is irrelevant to readers.
                tree=$(gh api "repos/$repo/git/commits/$head" -q .tree.sha) \
                    || die "ref put $ref: could not read the tree of $head"
                # No parents field: the commit is a root, so the signal drags no history along.
                sha=$(gh api -X POST "repos/$repo/git/commits" -F "message=@$msg_file" -f "tree=$tree" \
                    -f 'author[name]=codeo-live' -f 'author[email]=codeo-live@invalid' \
                    -f 'committer[name]=codeo-live' -f 'committer[email]=codeo-live@invalid' \
                    -q .sha) || die "ref put $ref: could not create the commit"
                [[ -n $sha ]] || die "ref put $ref: empty commit response"
                if ! gh api -X PATCH "repos/$repo/git/refs/$api_ref" -f "sha=$sha" -F force=true >/dev/null 2>&1; then
                    gh api -X POST "repos/$repo/git/refs" -f "ref=$ref" -f "sha=$sha" >/dev/null \
                        || die "ref put $ref: could not create or move the ref"
                fi
                printf '%s\n' "$sha"
                ;;
            delete)
                if ! out=$(gh api -X DELETE "repos/$repo/git/refs/$api_ref" 2>&1); then
                    # An already-gone ref is the state the caller wanted. GitHub answers 422
                    # "Reference does not exist" for a missing ref and 404 for a write the
                    # token may not make, so only the former counts as gone.
                    [[ $out == *"Reference does not exist"* ]] \
                        || die "ref delete $ref: DELETE failed"
                fi
                ;;
        esac
        ;;
    *)
        die "usage: github.sh issue view|assignee-add|assignee-remove|search|list|comment|comments|create|list-label | issue-types | user login | pr list-for-branch|view|get|files|reviews|comments|review-comments|checks|gate-status|create|comment | run list | workflow dispatch | label list|create | ref put|delete"
        ;;
esac
