#!/usr/bin/env bash
# init's atomic claim: the branch push itself, made create-only so that of two inits on one issue
# exactly one succeeds. "<base>" below is the config's baseBranch, and ".codeo" the state
# directory as git sees it (the dossiers live in the repo, so the path is relative).
#
#   claim.sh <issue> <branch> <worktree> <login>
#       One atomic push (--atomic) of <branch> from <worktree> and the per-issue claim ref
#       refs/heads/codeo-claim/<issue> (a heads ref: a hosted web session's proxy refuses
#       refs/codeo/*), each with an empty --force-with-lease expected value, so origin refuses the
#       WHOLE push, writing neither ref, whenever either already exists — even when a plain push
#       would fast-forward. The claim ref points at an empty-tree commit made by claim_commit:
#       author and committer "codeo-claim <codeo-claim@invalid>", both dates the branch tip's
#       committer date, subject "codeo-claim #N [skip ci]" (push-triggered CI skips it, as it does a live signal), a blank line, then "Issue: N", "Branch: <branch>"
#       and "Claimant: <login>" (<login> is the 4th argument, required: an absent or empty one is refused,
#       exit 1, "claim: <login> is required ...", before anything is pushed). A claim ref written by an earlier version has the subject without " [skip ci]";
#       read_claim reads both. The same inputs give the same commit. This is what stops two inits on one issue
#       under DIFFERENT branch names (a retitle): the claim ref is one name for the issue.
#         0  pushed: "claim: #N claimed <branch>"
#         2  refused, writing nothing. When origin has codeo-claim/<N>, one stderr line: "claim: #N
#            is already claimed by <claimant> on <branch>, since <YYYY-MM-DD>; resume it there, or
#            delete <branch> and codeo-claim/<N> on origin to start over". When there is no claim
#            ref but the branch exists, one stderr line naming who pushed it and what it carries
#            (this issue's init.md, another issue's dossier, or no dossier)
#         1  any other push failure, with git's own stderr (an atomic push the remote or proxy
#            refuses stops here; it never falls back to a branch-only push)
#       Re-running it from the SAME worktree with an identical tip exits 0: git answers "Everything
#       up-to-date" for unchanged refs before it evaluates --force-with-lease. The create-only
#       invariant still holds across checkouts, because a second init makes a different commit and
#       is refused.
#
#   claim.sh --claimed <issue> <repo>
#       Reads origin/codeo-claim/<issue> in <repo> (the caller fetches first).
#         0  "claim: #N is claimed by <claimant> on <branch> since <date>" (<date> is the claim
#            commit's committer date, %cs)
#         3  "claim: #N has no claim"
#         1  the ref cannot be read, or its message does not parse (a message whose "Issue:" line is
#            not <issue> does not parse: the ref name and the commit must agree)
#
#   claim.sh --carries <issue> <branch> <repo>
#       Reads origin/<branch> in <repo> (the caller fetches first) and says what the branch adds
#       beyond origin/<base> under .codeo/: this issue's init.md, another issue's dossier (any
#       .codeo/<M>/ or done/<M>/, the first by path), or none. `init` runs it on the derived branch
#       name when origin has it, and on a branch found by its dossier, to tell a resume from a
#       collision.
#         0  "claim: <branch> carries #N's init.md (| Issue | …)": this issue's branch, a resume
#         2  one stdout line "claim: <branch> already exists on origin — pushed by <author, date>;
#            it carries #M's dossier (| Issue | …)" (or "it carries no dossier"), then one line
#            saying what to do: rename or delete the branch on origin, as for a branch that is
#            not a pipeline one. When the branch carries only #N's OWN archived dossier
#            (.codeo/done/<N>/…) the second line says so: "claim: <branch> carries only #N's
#            own archived dossier — #N has already been through close; finish or verify it with
#            close in its container, and retitle #N only for an issue reopened after
#            its merge". A fourth reading: the branch added nothing under
#            .codeo/ because it is already an ancestor of origin/<base> (merged with a merge
#            commit, then left on origin) and <base> holds .codeo/done/<N>: the first line ends
#            "; it was merged into <base> and left behind", the second says "claim: #N has already
#            been through close — delete <branch> on origin (close normally does), and retitle #N
#            only for an issue reopened after its merge". A fifth reading: the same, but the branch
#            tip is on origin/<base>'s first-parent chain — a branch cut from <base> with nothing added
#            (or once <base> itself): the first line ends "; it is bare — cut from <base> with nothing
#            of its own, and <base> holds #N's archive", the second is the same. Known limit: a
#            fast-forwarded branch reads bare too (the remedy is the same). A merged-and-left branch of
#            another issue M that init did not cut (one pushed under #N's name by hand) still reads
#            `no dossier` — it adds nothing beyond <base>, so nothing names M; renaming or deleting it
#            is the remedy.
#         1  the branch or ref is missing
#
#   claim.sh --stash-live <issue> <branch> <repo>
#       Reads origin/<branch> in <repo> (the caller fetches first). It counts what two dossier files
#       say at the tip, not when they were committed: parks = lines "### Round <n> — stashed" or
#       "### Round <n> — abandoned" in .codeo/<issue>/close.md (a park is a stash or an abandon
#       heading), resumes = lines "- … — resumed: by … after the stash of " or "… after the abandon
#       of " in .codeo/<issue>/init.md. The workflow is parked while parks > resumes, and the
#       LAST park heading says which kind. Lines are trimmed of trailing whitespace (CR included)
#       first, and a heading may carry a note before or after `stashed` / `abandoned`. A file absent
#       at its path counts 0; renames, archive moves and later close rounds change neither count.
#         0  live: "claim: #N's stash is live"
#         3  not live, one stdout line: "claim: #N has no stash" (parks == 0), or "claim: #N's stash
#            was already resumed — <the last resume line, without its leading "- ">" ("abandon" in
#            place of "stash" when the last park was an abandon)
#         4  the last park is an abandon and is unresumed: one stdout line "claim: #N was abandoned
#            on <date> (close.md round <n>)"; the date is the committer date (%cs) of the commit that
#            added that heading, and <n> is the heading's round number
#         1  the branch or ref is missing
#
#   claim.sh --resume-line <issue> <branch> <repo> <login>
#       Reads origin/<branch> in <repo> (the caller fetches first), with the same two counts as
#       --stash-live, and prints the one line `init` appends to init.md's ## Log (before its
#       " · cost: …"): "- <today> — resumed: by <login> after the stash of <date>" or "… after the
#       abandon of <date>" (by the last park's kind) while parks > resumes, else "- <today> —
#       resumed: by <login> after a lost container". <today> is `date -u +%F`; <login> is required
#       (a missing or empty one exits 1: a resume line never says "no login"); <date> is the committer date (%cs) of the newest commit on
#       origin/<branch> that added a heading of that kind to .codeo/<issue>/close.md (the
#       newest touching it, when none did). The writer and the reader of the line are this one
#       file, so they cannot disagree.
#         0  printed
#         1  the branch or ref is missing
#
#   claim.sh --resume <issue> <branch> <worktree> <seen-sha> <login>
#       Pushes <branch> from <worktree> with --force-with-lease=refs/heads/<branch>:<seen-sha>, so
#       origin refuses the push unless the tip is still the commit this resume read, and makes sure
#       origin has the per-issue claim ref. It first asks origin (git ls-remote) for
#       refs/heads/codeo-claim/<issue>. Absent (a branch from before claim refs, or one whose claim
#       was released): ONE atomic push of the branch (that lease) and the claim ref (create-only),
#       the claim commit built by claim_commit as for a fresh claim (<login> is the 5th
#       argument, required: an absent or empty one is refused, exit 1, nothing pushed). Present and naming <branch>: the single-ref push
#       above, the claim ref untouched. Present and naming ANOTHER branch (or one whose message does
#       not parse): refused with the fresh claim's stderr line, nothing pushed.
#         0  pushed: "claim: #N resumed <branch>"
#         2  refused: one stderr line, "was resumed since <seen> — <the last resume line>" when
#            init.md has more resume lines at the tip than at <seen>, else "moved since <seen> —
#            pushed by <author, date>"; or the "already claimed by …" line (or the "message does
#            not parse" one) when the claim ref names another branch, whether origin showed it
#            before the push or it appeared during it
#         1  any other failure, with git's own stderr (ls-remote included)
#
#   claim.sh --release <issue> <repo> <branch>
#       Deletes origin's per-issue claim ref (git push --delete refs/heads/codeo-claim/<issue>
#       from <repo>) once the issue's work is finished. The delete is leased on the sha the
#       ls-remote line showed (--force-with-lease=<ref>:<sha>), so a claim that changed since it
#       was read is never deleted. <branch> is required (without it: exit 2, the usage line, nothing deleted). The claim ref is fetched and read first, and a
#       claim naming another branch (or one that does not parse) is left in place — in a hosted
#       session too, since fetching works there. With CLAUDE_CODE_REMOTE=true (a hosted web session
#       cannot delete branches) it deletes nothing and prints the command to run by hand, once the
#       claim is known to name <branch>.
#         0  "claim: #N released"; "claim: #N has no claim" when origin has no claim ref; in a
#            hosted session with a claim ref present (naming <branch>), "claim: a hosted session cannot delete
#            branches — delete codeo-claim/N on origin by hand"; with <branch>, "claim: #N is
#            claimed on <other-branch>, not <branch>; left in place" (<other-branch> is "an
#            unreadable claim" when the message does not parse); or, when the lease was lost,
#            "claim: #N changed since it was read; left in place"
#         1  origin cannot be reached, the claim ref cannot be fetched (with <branch>), or origin
#            refuses the delete, with git's own stderr
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/identity.sh"

die() { echo "claim: $*" >&2; exit 1; }
lc() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# need_number <issue>: the issue number is part of a ref name (and --release deletes that ref), so it must
# be digits before any git command sees it.
need_number() { [[ $1 =~ ^[0-9]+$ ]] || die "<issue> must be a number, got '$1'"; }

# need_login <login>: validate a GitHub login before writing it to a claim commit or init.md resume line.
need_login() {
    local who=${1:-}
    [[ $who =~ ^[A-Za-z0-9][A-Za-z0-9-]{0,38}$ ]] || die "<login> must be a valid GitHub login (letters, digits, hyphens), got '$who'"
}

# The markers the park predicate counts (the dashes are em dashes, U+2014). Lines are trimmed
# of trailing whitespace (CR included) first. A stash heading has "stashed" right after an "— ",
# with an optional note before it ("— 2026-10-01 — stashed") or after it ("— stashed (2026-10-01)"),
# but "not stashed", "unstashed" and "(was stashed)" do not match. An abandon heading is the same
# with "abandoned"; a park is either, and a resume spends one of either kind.
stash_re='^### Round [0-9]+ — (.+ — )?stashed([^[:alnum:]].*)?$'
abandon_re='^### Round [0-9]+ — (.+ — )?abandoned([^[:alnum:]].*)?$'
park_re='^### Round [0-9]+ — (.+ — )?(stashed|abandoned)([^[:alnum:]].*)?$'
resume_re='^- .* — resumed: by .* after the (stash|abandon) of '

# [[:space:]] includes CR, so one POSIX expression trims both.
trim='s/[[:space:]]*$//'

# section_of <dir> <ref> <path> <section>: non-fenced lines of <section> (or all non-fenced lines when
# <section> is absent) at that ref in <dir>; empty when the file is absent.
section_of() {
    local text
    text=$(git -C "$1" show "$2:$3" 2>/dev/null) || return 0
    codeo_md_section_or_all "$4" <<<"$text"
}

# count_lines <dir> <ref> <path> <regex> [section]: matching non-fenced lines of the file at that ref
# in <dir>; 0 when it is absent.
count_lines() {
    local sec=${5:-} text
    text=$(git -C "$1" show "$2:$3" 2>/dev/null) || { echo 0; return 0; }
    if [[ -n $sec ]]; then
        codeo_md_section_or_all "$sec" <<<"$text" | sed "$trim" | grep -cE "$4" || true
    else
        codeo_md_strip_fences <<<"$text" | sed "$trim" | grep -cE "$4" || true
    fi
}

# last_resume <dir> <ref> <path>: the last resume line (under ## Log, ignoring fences), without "- ".
last_resume() { section_of "$1" "$2" "$3" Log | sed "$trim" | grep -E "$resume_re" | tail -n1 | sed 's/^- //' || true; }

# last_park <dir> <ref> <path>: the last park heading (under ## Outcome, ignoring fences), trimmed.
last_park() { section_of "$1" "$2" "$3" Outcome | sed "$trim" | grep -E "$park_re" | tail -n1 || true; }

# park_kind <dir> <ref> <path>: sets park_last (the last park heading, as last_park prints it), kind
# (abandon when it matches abandon_re, else stash) and kind_re (that kind's regex), so the callers
# select the kind in one place.
park_kind() {
    park_last=$(last_park "$1" "$2" "$3")
    if [[ $park_last =~ $abandon_re ]]; then kind=abandon kind_re=$abandon_re; else kind=stash kind_re=$stash_re; fi
}

# park_date <dir> <ref> <path> <re>: %cs of the newest commit on <ref> that increased the fence-aware
# count of headings matching <re> in <path> — not of the newest commit touching it, which a later
# close.md edit (a log line or fenced example) would make the wrong day. When no commit's count
# increased (a heading that arrived by a rename or merge, say), the newest commit touching the path is
# the best answer left.
park_date() {
    local dir=$1 ref=$2 path=$3 re=$4 sha now_cnt prev_cnt
    while read -r sha; do
        now_cnt=$(count_lines "$dir" "$sha" "$path" "$re" Outcome)
        prev_cnt=0
        if git -C "$dir" rev-parse -q --verify "$sha^" >/dev/null 2>&1; then
            prev_cnt=$(count_lines "$dir" "$sha^" "$path" "$re" Outcome)
        fi
        if ((now_cnt > prev_cnt)); then
            git -C "$dir" log -1 --format=%cs "$sha"
            return 0
        fi
    done < <(git -C "$dir" log --format=%H "$ref" -- "$path")
    git -C "$dir" log -1 --format=%cs "$ref" -- "$path"
}

# carries <dir> <ref>: what <ref> (in the repo at <dir>) adds beyond origin/<base> under the dossier
# directories, for issue $n. Sets what ("#N's init.md (| Issue | …)", "#M's dossier" or "no dossier"),
# other (M, the first other issue's number by path, from .codeo/<M>/ or .codeo/done/<M>/)
# and other_line (that dossier's "| Issue |" row, when its init.md is at <ref>).
carries() {
    local dir=$1 ref=$2 added issue_line other_path
    added=$(git -C "$dir" diff --name-only --diff-filter=A "origin/$base...$ref" -- .codeo/ || true)
    what="no dossier" other="" other_line=""
    if grep -qx ".codeo/$n/init.md" <<<"$added"; then
        issue_line=$(git -C "$dir" show "$ref:.codeo/$n/init.md" | codeo_md_preamble | grep -m1 '^| Issue |' || true)
        what="#$n's init.md"
        [[ -z $issue_line ]] || what="$what ($issue_line)"
    else
        other_path=$(grep -E '^\.codeo/(done/)?[0-9]+/' <<<"$added" | head -n1 || true)
        other=$(sed -nE 's#^\.codeo/(done/)?([0-9]+)/.*#\2#p' <<<"$other_path")
        [[ -z $other ]] || what="#$other's dossier"
        if [[ -n $other ]]; then
            other_line=$(git -C "$dir" show "$ref:${other_path%/*}/init.md" 2>/dev/null | codeo_md_preamble | grep -m1 '^| Issue |' || true)
        fi
    fi
}

# merged_and_left <dir> <ref>: <ref> is already an ancestor of origin/<base> (a merge commit put it
# there) and <base> holds .codeo/done/$n. A merged branch makes origin/<base>...<ref> empty, so
# carries() cannot see its dossier and would call it "no dossier"; this reads <base> instead.
merged_and_left() {
    git -C "$1" merge-base --is-ancestor "$2" "origin/$base" &&
        git -C "$1" cat-file -e "origin/$base:.codeo/done/$n" 2>/dev/null
}

# bare_branch <repo> <ref>: <ref>'s commit is on origin/<base>'s first-parent chain. A merge commit's
# branch tip is a second parent, so a merged branch is off that line; a branch cut from <base> with
# nothing added (or once <base> itself) is on it. Limit: a fast-forwarded branch reads bare too — the
# remedy is the same. Called only once merged_and_left holds. The list is captured, not piped into
# grep -q: -q quits at the first match, and a rev-list still writing (a few hundred KB of history)
# would take SIGPIPE, which pipefail reads as "not on the chain".
bare_branch() {
    local list sha
    list=$(git -C "$1" rev-list --first-parent "origin/$base")
    sha=$(git -C "$1" rev-parse "$2")
    grep -qx "$sha" <<<"$list"
}

# claim_commit <worktree> <issue> <branch> <login>: prints the sha of the claim commit — an empty-tree
# commit whose message names the issue, the branch and the claimant. Identity and both dates come from
# the environment of the one command (no git config is read), and the dates are the branch tip's
# committer date, so the same inputs make the same commit.
claim_commit() {
    local wt=$1 issue=$2 br=$3 who=${4:-} tree date msg
    [[ -n $who ]] || return 1
    tree=$(git -C "$wt" hash-object -w -t tree /dev/null)
    date=$(git -C "$wt" log -1 --format=%cI "refs/heads/$br") || return 1
    msg=$(printf 'codeo-claim #%s [skip ci]\n\nIssue: %s\nBranch: %s\nClaimant: %s' "$issue" "$issue" "$br" "$who")
    GIT_AUTHOR_NAME=codeo-claim GIT_AUTHOR_EMAIL=codeo-claim@invalid GIT_AUTHOR_DATE=$date \
        GIT_COMMITTER_NAME=codeo-claim GIT_COMMITTER_EMAIL=codeo-claim@invalid GIT_COMMITTER_DATE=$date \
        git -C "$wt" commit-tree "$tree" -m "$msg"
}

# read_claim <repo> <ref>: sets claim_branch, claim_claimant and claim_date from the claim commit at
# <ref>; returns 1 when the commit cannot be read, its message does not parse, or its "Issue:" line is not
# $n (the issue the ref is for; every caller has it set).
read_claim() {
    local msg
    msg=$(git -C "$1" log -1 --format=%B "$2" 2>/dev/null) || return 1
    claim_branch=$(sed -n 's/^Branch: //p' <<<"$msg" | head -n1)
    claim_claimant=$(sed -n 's/^Claimant: //p' <<<"$msg" | head -n1)
    claim_issue=$(sed -n 's/^Issue: //p' <<<"$msg" | head -n1)
    [[ $(head -n1 <<<"$msg") == "codeo-claim #"* && -n $claim_branch && -n $claim_claimant && $claim_issue == "$n" ]] || return 1
    claim_date=$(git -C "$1" log -1 --format=%cs "$2")
}

mode=claim
case ${1:-} in
    --carries | --claimed | --stash-live | --resume-line | --resume | --release) mode=${1#--}; shift ;;
esac

# A bare assignment, so a failing config read (which already printed its one line) ends the script.
base=$(codeo_base_branch)

if [[ $mode == claimed ]]; then
    n=${1:?usage: claim.sh --claimed <issue> <repo>}
    repo=${2:?usage: claim.sh --claimed <issue> <repo>}
    ref="refs/remotes/origin/codeo-claim/$n"
    git -C "$repo" rev-parse -q --verify "$ref^{commit}" >/dev/null || { echo "claim: #$n has no claim"; exit 3; }
    read_claim "$repo" "$ref" || die "the claim ref for #$n cannot be read or its message does not parse"
    echo "claim: #$n is claimed by $claim_claimant on $claim_branch since $claim_date"
    exit 0
fi

if [[ $mode == carries ]]; then
    n=${1:?usage: claim.sh --carries <issue> <branch> <repo>}
    branch=${2:?usage: claim.sh --carries <issue> <branch> <repo>}
    repo=${3:?usage: claim.sh --carries <issue> <branch> <repo>}
    ref="origin/$branch"
    git -C "$repo" rev-parse -q --verify "$ref^{commit}" >/dev/null || die "$ref does not exist in $repo"
    carries "$repo" "$ref"
    if [[ $what == "#$n's init.md"* ]]; then
        echo "claim: $branch carries $what"
        exit 0
    fi
    pusher=$(git -C "$repo" log -1 --format='%an <%ae>, %cs' "$ref")
    if [[ $other == "$n" ]]; then
        echo "claim: $branch already exists on origin — pushed by $pusher; it carries $what${other_line:+ ($other_line)}"
        echo "claim: $branch carries only #$n's own archived dossier — #$n has already been through close; finish or verify it with close in its container, and retitle #$n only for an issue reopened after its merge"
    elif [[ -n $other ]]; then
        echo "claim: $branch already exists on origin — pushed by $pusher; it carries $what${other_line:+ ($other_line)}"
        echo "claim: $branch carries #$other's dossier, not #$n's — rename or delete it on origin"
    elif merged_and_left "$repo" "$ref"; then
        if bare_branch "$repo" "$ref"; then
            echo "claim: $branch already exists on origin — pushed by $pusher; it is bare — cut from $base with nothing of its own, and $base holds #$n's archive"
        else
            echo "claim: $branch already exists on origin — pushed by $pusher; it was merged into $base and left behind"
        fi
        echo "claim: #$n has already been through close — delete $branch on origin (close normally does), and retitle #$n only for an issue reopened after its merge"
    else
        echo "claim: $branch already exists on origin — pushed by $pusher; it carries no dossier"
        echo "claim: $branch is not a pipeline branch — rename or delete it on origin"
    fi
    exit 2
fi

if [[ $mode == stash-live ]]; then
    n=${1:?usage: claim.sh --stash-live <issue> <branch> <repo>}
    branch=${2:?usage: claim.sh --stash-live <issue> <branch> <repo>}
    repo=${3:?usage: claim.sh --stash-live <issue> <branch> <repo>}
    ref="origin/$branch"
    git -C "$repo" rev-parse -q --verify "$ref^{commit}" >/dev/null || die "$ref does not exist in $repo"
    parks=$(count_lines "$repo" "$ref" ".codeo/$n/close.md" "$park_re" Outcome)
    resumes=$(count_lines "$repo" "$ref" ".codeo/$n/init.md" "$resume_re" Log)
    if ((parks == 0)); then
        echo "claim: #$n has no stash"
        exit 3
    fi
    park_kind "$repo" "$ref" ".codeo/$n/close.md"
    if ((parks > resumes)); then
        if [[ $kind == abandon ]]; then
            round=$(sed -E 's/^### Round ([0-9]+) .*/\1/' <<<"$park_last")
            echo "claim: #$n was abandoned on $(park_date "$repo" "$ref" ".codeo/$n/close.md" "$abandon_re") (close.md round $round)"
            exit 4
        fi
        echo "claim: #$n's stash is live"
        exit 0
    fi
    echo "claim: #$n's $kind was already resumed — $(last_resume "$repo" "$ref" ".codeo/$n/init.md")"
    exit 3
fi

if [[ $mode == resume-line ]]; then
    n=${1:?usage: claim.sh --resume-line <issue> <branch> <repo> <login>}
    branch=${2:?usage: claim.sh --resume-line <issue> <branch> <repo> <login>}
    repo=${3:?usage: claim.sh --resume-line <issue> <branch> <repo> <login>}
    login=${4:-}
    [[ -n $login ]] || die '--resume-line needs the acting login (a resume line never says "no login")'
    need_login "$login"
    ref="origin/$branch"
    git -C "$repo" rev-parse -q --verify "$ref^{commit}" >/dev/null || die "$ref does not exist in $repo"
    parks=$(count_lines "$repo" "$ref" ".codeo/$n/close.md" "$park_re" Outcome)
    resumes=$(count_lines "$repo" "$ref" ".codeo/$n/init.md" "$resume_re" Log)
    if ((parks > resumes)); then
        park_kind "$repo" "$ref" ".codeo/$n/close.md"
        after="the $kind of $(park_date "$repo" "$ref" ".codeo/$n/close.md" "$kind_re")"
    else
        after="a lost container"
    fi
    echo "- $(date -u +%F) — resumed: by $login after $after"
    exit 0
fi

if [[ $mode == release ]]; then
    usage='usage: claim.sh --release <issue> <repo> <branch> [--force]'
    force=0
    pos=()
    while (($# > 0)); do
        case $1 in
            --force) force=1; shift ;;
            *) pos+=("$1"); shift ;;
        esac
    done
    n=${pos[0]:-} repo=${pos[1]:-} rbranch=${pos[2]:-}
    if ((${#pos[@]} != 3)) || [[ -z $n || -z $repo || -z $rbranch ]]; then
        echo "$usage" >&2
        exit 2
    fi
    need_number "$n"
    claim_ref="refs/heads/codeo-claim/$n"
    errfile=$(mktemp)
    trap 'rm -f "$errfile" "$errfile.git"' EXIT
    listed=$(git -C "$repo" ls-remote --heads origin "$claim_ref" 2>"$errfile") || { cat "$errfile" >&2; exit 1; }
    if [[ -z $listed ]]; then
        echo "claim: #$n has no claim"
        exit 0
    fi
    # The claim is fetched and read first (fetching works in a hosted session), so a claim
    # naming another branch is left in place there too.
    tracking="refs/remotes/origin/codeo-claim/$n"
    git -C "$repo" fetch -q origin "+$claim_ref:$tracking" 2>"$errfile" || { cat "$errfile" >&2; exit 1; }
    if ! read_claim "$repo" "$tracking"; then
        echo "claim: #$n is claimed on an unreadable claim, not $rbranch; left in place"
        exit 0
    fi
    if [[ $claim_branch != "$rbranch" ]]; then
        echo "claim: #$n is claimed on $claim_branch, not $rbranch; left in place"
        exit 0
    fi
    # Verify claimant ownership unless --force was given or the branch's PR is verified merged.
    if ((!force)); then
        who_row=$(codeo_whoami 2>/dev/null) || who_row=
        who_login=${who_row%%$'\t'*}
        if [[ -z $who_login || $(lc "$who_login") != "$(lc "$claim_claimant")" ]]; then
            pr_merged=
            if pr_json=$(bash "$(dirname "${BASH_SOURCE[0]}")/github.sh" pr list-for-branch "$rbranch" 2>/dev/null); then
                pr_merged=$(jq -r '.merged_at // empty' <<<"$pr_json" 2>/dev/null || true)
            fi
            if [[ -z $pr_merged ]]; then
                if [[ -n $who_login ]]; then
                    echo "claim: #$n is claimed by $claim_claimant, not $who_login; pass --force to release another developer's claim" >&2
                else
                    echo "claim: cannot verify who you are to release #$n (claimed by $claim_claimant); pass --force to release" >&2
                fi
                exit 1
            fi
        fi
    fi
    if [[ ${CLAUDE_CODE_REMOTE:-} == true ]]; then
        echo "claim: a hosted session cannot delete branches — delete codeo-claim/$n on origin by hand"
        exit 0
    fi
    read -r seen_sha _ <<<"$listed"
    if ! git -C "$repo" push -q --no-verify --force-with-lease="$claim_ref:$seen_sha" origin --delete "$claim_ref" 2>"$errfile"; then
        # Git's own wording only (see the classifier below): a lost lease is not an error, anything else is.
        grep -v '^remote:' "$errfile" >"$errfile.git" || true
        if grep -Eq '\[rejected\]|stale info' "$errfile.git"; then
            echo "claim: #$n changed since it was read; left in place"
            exit 0
        fi
        cat "$errfile" >&2
        exit 1
    fi
    echo "claim: #$n released"
    exit 0
fi

if [[ $mode == resume ]]; then
    n=${1:?usage: claim.sh --resume <issue> <branch> <worktree> <seen-sha> <login>}
    branch=${2:?usage: claim.sh --resume <issue> <branch> <worktree> <seen-sha> <login>}
    worktree=${3:?usage: claim.sh --resume <issue> <branch> <worktree> <seen-sha> <login>}
    seen=${4:?usage: claim.sh --resume <issue> <branch> <worktree> <seen-sha> <login>}
    login=${5:-}
    [[ -n $login ]] || die '<login> is required for --resume (a claim never says "unknown")'
    need_login "$login"
    expect=$seen
else
    n=${1:?usage: claim.sh <issue> <branch> <worktree> <login>}
    branch=${2:?usage: claim.sh <issue> <branch> <worktree> <login>}
    worktree=${3:?usage: claim.sh <issue> <branch> <worktree> <login>}
    login=${4:-}
    [[ -n $login ]] || die '<login> is required (a claim never says "unknown")'
    need_login "$login"
    expect=
fi

need_number "$n"
errfile=$(mktemp)
trap 'rm -f "$errfile" "$errfile.git"' EXIT

# fetch_claim: fetches origin's claim ref into the worktree's remote-tracking namespace; fails when origin has none.
fetch_claim() { git -C "$worktree" fetch -q origin "+$claim_ref:refs/remotes/origin/codeo-claim/$n" 2>/dev/null; }

# refuse_claimed: says who holds the claim ref (just fetched) and exits 2.
refuse_claimed() {
    if ! read_claim "$worktree" "refs/remotes/origin/codeo-claim/$n"; then
        echo "claim: #$n is already claimed on origin (codeo-claim/$n), and its message does not parse; delete codeo-claim/$n on origin to start over" >&2
        exit 2
    fi
    echo "claim: #$n is already claimed by $claim_claimant on $claim_branch, since $claim_date; resume it there, or delete $claim_branch and codeo-claim/$n on origin to start over" >&2
    exit 2
}

claim_ref="refs/heads/codeo-claim/$n"
lease_branch="--force-with-lease=refs/heads/$branch:"
lease_claim="--force-with-lease=$claim_ref:"
atomic=1
if [[ $mode == resume ]]; then
    lease_branch="--force-with-lease=refs/heads/$branch:$expect"
    listed=$(git -C "$worktree" ls-remote --heads origin "$claim_ref" 2>"$errfile") || { cat "$errfile" >&2; exit 1; }
    if [[ -n $listed ]]; then
        # A claim ref that names this branch is the usual resume; if ownership changed (handoff),
        # atomically update Claimant: on the claim ref alongside the branch push.
        fetch_claim || die "origin has $claim_ref, and fetching it failed"
        if read_claim "$worktree" "refs/remotes/origin/codeo-claim/$n" && [[ $claim_branch == "$branch" ]]; then
            if [[ $(lc "$claim_claimant") == "$(lc "$login")" ]]; then
                atomic=0
            else
                read -r claim_seen_sha _ <<<"$listed"
                lease_claim="--force-with-lease=$claim_ref:$claim_seen_sha"
                atomic=1
            fi
        else
            refuse_claimed
        fi
    fi
fi

# Create-only expects nothing at the ref; a resume expects the tip it read (and on handoff, the claim sha it read).
if ((atomic)); then
    claim_sha=$(claim_commit "$worktree" "$n" "$branch" "$login") || die "cannot build the claim commit for $branch"
    push=(git -C "$worktree" push -q --atomic "$lease_branch" "$lease_claim" \
        -u origin "$branch" "$claim_sha:$claim_ref")
else
    push=(git -C "$worktree" push -q "$lease_branch" -u origin "$branch")
fi
if "${push[@]}" 2>"$errfile"; then
    if [[ $mode == resume ]]; then echo "claim: #$n resumed $branch"; else echo "claim: #$n claimed $branch"; fi
    exit 0
fi

# Only git's own wording tells a refusal because the ref exists from a push that never got there:
# the client-side lease check ("[rejected]", "stale info", "fetch first"), or a race lost at the
# SERVER, where both pushes saw empty refs and the loser's transaction fails ("atomic transaction
# failed", "atomic push failed", "reference already exists"). A bare "[remote rejected]" is NOT
# matched: a permission or hook failure ("pre-receive hook declined") stays exit 1 with git's stderr.
# Lines a server hook printed (prefixed "remote:") are not git's wording and are left out of the match.
# A lost compare-and-swap at the server prints " ! [remote rejected] … (incorrect old value provided)"
# or "error: cannot lock ref … but expected …".
grep -v '^remote:' "$errfile" >"$errfile.git" || true
if ! grep -Eq '\[rejected\]|stale info|fetch first|atomic (push|transaction) fail|reference already exists|^[[:space:]]*! .*incorrect old value|^error: cannot lock ref.*but expected' "$errfile.git"; then
    cat "$errfile" >&2
    exit 1
fi

if ((atomic)) && fetch_claim; then
    if [[ $mode == claim ]]; then
        # The branch too, when origin has it (the refused caller may want its tip); a retitle has none.
        git -C "$worktree" fetch -q origin "+refs/heads/$branch:refs/remotes/origin/$branch" 2>/dev/null || true
        refuse_claimed
    fi
    # A resume: a claim ref for ANOTHER branch (or an unparsable one) is the refusal; one naming this
    # branch means a concurrent resume won, which the branch checks below report.
    if ! read_claim "$worktree" "refs/remotes/origin/codeo-claim/$n" || [[ $claim_branch != "$branch" ]]; then
        refuse_claimed
    fi
fi

git -C "$worktree" fetch -q origin \
    "+refs/heads/$branch:refs/remotes/origin/$branch" "+refs/heads/$base:refs/remotes/origin/$base" 2>/dev/null ||
    die "$branch already exists on origin, and fetching it to say who pushed it failed"
pusher=$(git -C "$worktree" log -1 --format='%an <%ae>, %cs' "origin/$branch")

if [[ $mode == resume ]]; then
    short=$(git -C "$worktree" rev-parse --short "$seen")
    init_path=".codeo/$n/init.md"
    if (($(count_lines "$worktree" "origin/$branch" "$init_path" "$resume_re" Log) > $(count_lines "$worktree" "$seen" "$init_path" "$resume_re" Log))); then
        echo "claim: $branch was resumed since $short — $(last_resume "$worktree" "origin/$branch" "$init_path")" >&2
    else
        echo "claim: $branch moved since $short — pushed by $pusher" >&2
    fi
    exit 2
fi

carries "$worktree" "origin/$branch"
echo "claim: $branch already exists on origin — pushed by $pusher; it carries $what" >&2
exit 2
