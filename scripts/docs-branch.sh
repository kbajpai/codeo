#!/usr/bin/env bash
# Every git write of /codeo:docs' docs and man surfaces, and the pull request. The skill decides when;
# the file tools edit inside the worktree this script opens (hooks/home-guard.sh, docs_worktree_p).
# <dir> is the top of such a worktree: a linked worktree of this project whose git dir holds the
# codeo-docs marker and whose branch is docs/refresh-*. diff, publish and remove refuse any other with
# exit 2. The base branch is never committed to or pushed, and nothing is force-pushed.
#
#   docs-branch.sh open <dir>       <dir> must be absent or an empty directory. Fetches origin/<base>, adds a
#                                   worktree at <dir> on a new branch docs/refresh-<YYYYmmdd-HHMMSS> from it,
#                                   writes the marker and prints branch=<b> and dir=<d>. Exit 1 when that
#                                   branch exists already (nothing is touched), or when the worktree cannot be
#                                   added, as when a post-checkout hook fails: what the attempt left, directory
#                                   and branch, is removed first, a locked worktree too, or one the hook moved
#                                   with git or broke, and the one line says removed or names what is left. A
#                                   copy the hook made with a plain mv stays. No other worktree is touched: one
#                                   that was registered at <dir> before, or is there on another docs/refresh-*
#                                   branch (another run's), is left with <dir>, and only this run's branch goes.
#                                   The line names the cause git or the hook gave, blank lines and colour codes
#                                   apart, else git's exit status.
#   docs-branch.sh manpages <dir>   print the tracked *.1 .. *.8 files of <dir> that are roff (a line starting
#                                   ".TH " or ".Dd ", on any line), one path per line; none prints nothing
#                                   and exits 0. Reads only.
#   docs-branch.sh diff <dir> <out-file>
#                                   stage every change, write the full diff since the branch left origin/<base>
#                                   to <out-file> (binary and "-diff" files as text) and print its stat and one
#                                   "docs: binary file: <path> ..." line per file git takes for binary; the last
#                                   line is "tree: <id>", the tree publish takes. Exit 3 and "docs: no change"
#                                   when there is none. Before either, one "docs: ignored, not in the diff:
#                                   <path>" line per path an ignore rule keeps out of the commit. With no change,
#                                   and <branch> pushed earlier, a "docs: left on origin: <branch>, ..." line
#                                   before "docs: no change" names it and the command that deletes it; nothing
#                                   on origin is changed. Origin is asked; when it cannot be, the tracking ref,
#                                   or the codeo-docs-no-pr marker publish leaves at exit 22, decides.
#   docs-branch.sh publish <dir> --confirmed --tree <id> --title <t> --body-file <f>
#                                   stage, commit as <t>, push HEAD to the same-named branch of origin, create
#                                   the pull request (github.sh pr create) and print its output. The tree <id> is
#                                   the one diff printed. What is pushed is one new commit on origin/<branch>, asked
#                                   for and fetched first, else (not on origin) on the point the branch left the
#                                   base; when origin cannot be asked, on the tracking ref, else on that point.
#                                   Other commits in the worktree are squashed into it (a HEAD that already is
#                                   one commit there with that tree is pushed as it is). Exit 2: no --confirmed,
#                                   another tree (the worktree changed since the diff), a commit hook changed
#                                   the tree or added commits (the commit is undone), origin/<branch> has commits
#                                   the worktree does not, a merge in progress, no marker or wrong branch.
#                                   Exit 3: no change, with the "left on origin" line as for diff. Exit 21: push
#                                   failed. Exit 22:
#                                   pushed, but the pull request failed (prints the compare URL). On 21 and 22 the
#                                   worktree and its commit are kept, and the same publish may be run again.
#                                   Exit 1 when origin has <branch> but it cannot be fetched. Exit 22 leaves a
#                                   codeo-docs-no-pr marker in the worktree's git dir; a later publish that
#                                   creates the pull request removes it.
#   docs-branch.sh remove <dir>     remove the worktree, discarding what was not committed; delete its local
#                                   branch only when origin, asked with ls-remote, has every commit on it; else,
#                                   or when origin cannot be asked, print that it was kept. With the
#                                   codeo-docs-no-pr marker there, and <branch> on origin (or origin not to be
#                                   asked), then print a "docs: left on origin: <branch>, pushed without a pull
#                                   request; ..." line with the command that deletes it, also when the worktree
#                                   cannot be fully removed (exit 1). Run from the project or from the worktree
#                                   itself.
#
# Every failure is one "codeo:" line. A usage error exits 2, any other failure not listed above exits 1.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"

marker=codeo-docs
nopr=codeo-docs-no-pr

fail() { local rc=$1; shift; echo "codeo: $*" >&2; exit "$rc"; }
usage() { fail 2 "usage: docs-branch.sh open|manpages|diff|publish|remove <dir> [...] (see the script's header)"; }

# why <text>: the line of git's or gh's output that says what went wrong, else its first line.
why() {
    printf '%s\n' "$1" | awk '/fatal|error|rejected/ && !hit { hit = $0 } NR == 1 { first = $0 } END { print hit ? hit : first }'
}

# physical <dir>: its absolute path with symlinks resolved.
physical() { (cd "$1" 2>/dev/null && pwd -P); }

# require_worktree <dir>: exit 2 unless <dir> is the top of this project's marked docs worktree; sets
# dir (physical), branch and base.
require_worktree() {
    local top gitdir common ours ref
    base=$(codeo_base_branch) || exit 1
    dir=$(physical "$1") || fail 2 "not a docs worktree (no such directory): $1"
    top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || fail 2 "not a docs worktree: $1"
    [[ $(physical "$top") == "$dir" ]] || fail 2 "not the top of a docs worktree: $1"
    gitdir=$(git -C "$dir" rev-parse --absolute-git-dir 2>/dev/null) && gitdir=$(physical "$gitdir") \
        || fail 2 "not a docs worktree: $1"
    common=$(cd "$dir" && physical "$(git rev-parse --git-common-dir 2>/dev/null)") || fail 2 "not a docs worktree: $1"
    ours=$(cd "$CODEO_PROJECT_ROOT" && physical "$(git rev-parse --git-common-dir 2>/dev/null)") \
        || fail 1 "cannot find the git directory of $CODEO_PROJECT_ROOT"
    [[ $common == "$ours" && $gitdir != "$common" && -f $gitdir/$marker ]] \
        || fail 2 "not a docs worktree (no $marker marker for this project): $1"
    ref=$(git -C "$dir" symbolic-ref -q HEAD) || fail 2 "the docs worktree has no branch checked out: $1"
    branch=${ref#refs/heads/}
    [[ $branch == docs/refresh-* && $branch != "$base" ]] \
        || fail 2 "the docs worktree is on $branch, not a docs/refresh-* branch: $1"
}

# stage: stage every change; sets tree (what a commit would hold) and since (where the branch left the base).
stage() {
    local out
    out=$(git -C "$dir" add -A 2>&1) || fail 1 "cannot stage the changes: $(why "$out")"
    tree=$(git -C "$dir" write-tree 2>/dev/null) || fail 1 "cannot write the tree of $dir (unmerged paths?)"
    since=$(git -C "$dir" merge-base HEAD "refs/remotes/origin/$base" 2>/dev/null) \
        || fail 1 "origin/$base and $branch share no history"
}

# object <rev>: the object id <rev> names in the worktree.
object() { git -C "$dir" rev-parse -q --verify "$1" 2>/dev/null || fail 1 "cannot read $1 in $dir"; }

# no_change: succeeds when the staged tree is the one the branch started from.
no_change() {
    local start
    start=$(object "$since^{tree}") || exit 1
    [[ $tree == "$start" ]]
}

# left_on_origin: at the no-change exit, name $branch when an earlier publish left it on origin; uses the
# caller's dir and branch. The tracking ref or the no-pr marker decides when origin cannot be asked. Always
# returns 0.
left_on_origin() {
    local asked=0 gitdir
    to_origin ls-remote --exit-code origin "refs/heads/$branch" > /dev/null 2>&1 || asked=$?
    case $asked in
        0) ;;
        2) return 0 ;;
        *) git -C "$dir" rev-parse -q --verify "refs/remotes/origin/$branch" > /dev/null 2>&1 \
            || { gitdir=$(git -C "$dir" rev-parse --absolute-git-dir 2>/dev/null) && [[ -f $gitdir/$nopr ]]; } \
            || return 0 ;;
    esac
    echo "docs: left on origin: $branch, pushed earlier and now with nothing to carry; when no pull request uses it, delete it with: git push origin --delete $branch"
}

# branch_exists <branch>: in the project.
branch_exists() { git -C "$CODEO_PROJECT_ROOT" rev-parse -q --verify "refs/heads/$1" > /dev/null 2>&1; }

# dir_left <dir> <had-dir>: succeeds when a worktree add left something behind at <dir>: anything in it, or
# <dir> itself when it was not there before.
dir_left() {
    [[ -d $1 && -n $(ls -A "$1/" 2>/dev/null) ]] || [[ $2 -eq 0 && -e $1 ]]
}

# worktree_of <branch>: the path of the project's worktree registered with <branch> checked out, if any.
worktree_of() {
    git -C "$CODEO_PROJECT_ROOT" worktree list --porcelain 2>/dev/null \
        | awk -v ref="branch refs/heads/$1" '/^worktree / { path = substr($0, 10) } $0 == ref && !found { print path; found = 1 }'
}

# registered_at <path>: succeeds when a worktree of the project is registered at <path>; prints the ref it has
# checked out, if it has one.
registered_at() {
    git -C "$CODEO_PROJECT_ROOT" worktree list --porcelain 2>/dev/null \
        | WANT="$1" awk '/^worktree / { here = substr($0, 10) == ENVIRON["WANT"]; if (here) found = 1 }
            here && /^branch / { print substr($0, 8) } END { exit !found }'
}

# resolved <absolute path>: the path as git would register it, symlinks resolved, whether or not it exists.
resolved() {
    local path=${1%/} rest=''
    while [[ -n $path && ! -d $path ]]; do
        rest=/${path##*/}$rest
        path=${path%/*}
    done
    path=$(physical "${path:-/}") || return 1
    printf '%s%s\n' "${path%/}" "$rest"
}

# add_failed <dir> <had-dir> <branch> <resolved-dir> <was-registered> <status> <output>: remove what a failed
# worktree add left (a failing post-checkout hook leaves both the worktree and the branch) and exit 1. This
# run made <branch>. <was-registered> is 1 when a worktree was registered at <dir> before the add.
add_failed() {
    local want=$1 had=$2 branch=$3 real=$4 foreign=$5 cause at='' here=0 registered left=''
    # why falls back to the first line, so colour codes and then blank lines go first: a hook's message may
    # start with either.
    cause=$(why "$(printf '%s\n' "$7" | LC_ALL=C sed "s/"$'\033'"\[[0-9;?]*[A-Za-z]//g" | awk '!/^[[:space:]]*$/')")
    [[ -n $cause ]] || cause="git worktree add exited $6 with no message (a post-checkout hook may have refused)"
    ! at=$(registered_at "$real") || here=1
    # Another docs run's worktree at <dir> is not this run's to touch, nor is one that was there before.
    [[ $at != refs/heads/docs/refresh-* || $at == "refs/heads/$branch" ]] || foreign=1
    if [[ $foreign -eq 0 ]]; then
        if [[ -e $want ]]; then
            # Twice forced: the hook may have locked it.
            git -C "$CODEO_PROJECT_ROOT" worktree remove --force --force "$want" > /dev/null 2>&1 || true
        fi
        # Still registered: the hook removed, emptied or moved the directory, or deleted its .git file. Found by
        # the branch, else, when the hook detached HEAD or renamed the branch, by <dir>.
        registered=$(worktree_of "$branch") || registered=
        if [[ -z $registered && $here -eq 1 ]] && registered_at "$real" > /dev/null; then
            registered=$real
        fi
        if [[ -n $registered ]]; then
            # git refuses a directory with no .git file. <dir> was absent or empty before, so it is this run's.
            if [[ -d $registered && $registered == "$real" ]]; then
                rm -rf -- "$registered" 2>/dev/null || true
            fi
            git -C "$CODEO_PROJECT_ROOT" worktree remove --force --force "$registered" > /dev/null 2>&1 || true
        fi
    fi
    if branch_exists "$branch"; then
        git -C "$CODEO_PROJECT_ROOT" branch --quiet -D "$branch" > /dev/null 2>&1 || true
    fi
    if [[ $foreign -eq 1 ]]; then
        ! branch_exists "$branch" || fail 1 "cannot add the docs worktree: $cause; could not remove $branch"
        fail 1 "cannot add the docs worktree: $cause; removed $branch"
    fi
    ! dir_left "$want" "$had" || left=$want
    ! branch_exists "$branch" || left=${left:+$left or }$branch
    [[ -z $left ]] || fail 1 "cannot add the docs worktree: $cause; could not remove $left"
    fail 1 "cannot add the docs worktree: $cause; removed it and $branch"
}

open_worktree() {
    [[ $# -eq 1 ]] || usage
    local want=$1 base branch out gitdir had=0 real registered=0
    if [[ -e $want || -L $want ]]; then
        [[ -d $want && -r $want && -z $(ls -A "$want" 2>/dev/null) ]] || fail 2 "not an empty directory: $want"
        had=1
    fi
    base=$(codeo_base_branch) || exit 1
    # Made absolute here: git -C would read a relative path from the project root.
    [[ $want == /* ]] || want="$PWD/$want"
    out=$(git -C "$CODEO_PROJECT_ROOT" fetch --quiet origin "+refs/heads/$base:refs/remotes/origin/$base" 2>&1) \
        || fail 1 "cannot fetch origin/$base: $(why "$out")"
    branch=docs/refresh-$(date +%Y%m%d-%H%M%S)
    # Claimed first and atomically, so that the branch is this run's own, and may be deleted when the add fails.
    if ! out=$(git -C "$CODEO_PROJECT_ROOT" branch --quiet --no-track "$branch" "refs/remotes/origin/$base" 2>&1); then
        ! branch_exists "$branch" || fail 1 "$branch exists already; run open again"
        fail 1 "cannot create $branch: $(why "$out")"
    fi
    real=$(resolved "$want") || real=$want
    ! registered_at "$real" > /dev/null || registered=1
    out=$(git -C "$CODEO_PROJECT_ROOT" worktree add --quiet "$want" "$branch" 2>&1) \
        || add_failed "$want" "$had" "$branch" "$real" "$registered" "$?" "$out"
    if ! { gitdir=$(git -C "$want" rev-parse --absolute-git-dir 2>/dev/null) && : 2>/dev/null > "$gitdir/$marker"; }; then
        git -C "$CODEO_PROJECT_ROOT" worktree remove --force "$want" > /dev/null 2>&1 \
            && git -C "$CODEO_PROJECT_ROOT" branch --quiet -D "$branch" > /dev/null 2>&1 \
            || fail 1 "cannot mark the docs worktree at $want, nor remove it and $branch"
        fail 1 "cannot mark the docs worktree at $want; removed it and $branch"
    fi
    echo "branch=$branch"
    want=$(physical "$want") || fail 1 "cannot enter the docs worktree at $want"
    echo "dir=$want"
}

manpages() {
    [[ $# -eq 1 ]] || usage
    local dir=$1 f
    git -C "$dir" rev-parse --git-dir > /dev/null 2>&1 || fail 2 "not a git checkout: $dir"
    git -C "$dir" ls-files -z -- '*.[1-8]' 2>/dev/null | while IFS= read -r -d '' f; do
        [[ -f $dir/$f && ! -L $dir/$f ]] || continue
        # Read from stdin: awk would take a path holding "=" for an assignment.
        if LC_ALL=C awk '/^\.(TH|Dd) / { found = 1; exit } END { exit !found }' 2>/dev/null < "$dir/$f"; then
            printf '%s\n' "$f"
        fi
    done || fail 1 "cannot list the tracked files of $dir"
}

# ignored: print one line per path of $dir that an ignore rule keeps out of the commit.
ignored() {
    local entry
    git -C "$dir" status --porcelain -z --ignored --untracked-files=normal 2>/dev/null \
        | while IFS= read -r -d '' entry; do
            case $entry in
                # A control character in a name must not start a line that reads as this script's own.
                '!! '*) entry=${entry:3}; printf 'docs: ignored, not in the diff: %s\n' "${entry//[[:cntrl:]]/?}" ;;
                # A rename or copy entry is followed by the old path as a field of its own.
                [RC]*) IFS= read -r -d '' entry || true ;;
            esac
        done || fail 1 "cannot list the ignored files of $dir"
}

show_diff() {
    [[ $# -eq 2 ]] || usage
    local dir branch base tree since
    require_worktree "$1"
    stage
    ignored
    if no_change; then
        left_on_origin
        echo "docs: no change"
        exit 3
    fi
    # Nothing may be hidden from the engineer: no external or textconv filter, no "-diff" attribute, no
    # ignored submodule. 2>/dev/null comes first so that an unwritable out-file is reported once.
    local -a all=(--cached --no-color --no-ext-diff --no-textconv --ignore-submodules=none)
    local stat numstat added deleted path
    git -C "$dir" diff "${all[@]}" --text "$since" 2>/dev/null > "$2" || fail 1 "cannot write the diff to $2"
    stat=$(git -C "$dir" diff "${all[@]}" --stat "$since" 2>/dev/null) \
        && numstat=$(git -C "$dir" diff "${all[@]}" --no-renames --numstat "$since" 2>/dev/null) \
        || fail 1 "cannot read the changes of $dir"
    printf '%s\n' "$stat"
    while IFS=$'\t' read -r added deleted path; do
        [[ $added == - && $deleted == - ]] && echo "docs: binary file: $path (shown as text in $2; show it to the engineer)"
    done <<< "$numstat"
    echo "tree: $tree"
}

# to_origin <args>...: git in the docs worktree, for a command that reaches origin; uses publish's dir. git
# resolves a relative origin URL from the current directory, which names another place from the worktree
# than from the main checkout, so each one is rewritten to what the main checkout's top means by it. -C
# stays on the worktree, so that a pre-push hook sees the docs branch.
to_origin() {
    local common main url i=0
    local -a rewrite=()
    common=$(cd "$dir" && physical "$(git rev-parse --git-common-dir 2>/dev/null)") \
        || fail 1 "cannot find the git directory of $dir"
    main=${common%/.git}
    while IFS= read -r url; do
        # Not a path when absolute, under ~, or with a colon before any slash (a scheme or host:path).
        case $url in ''|/*|'~'*) continue ;; esac
        [[ ${url%%/*} != *:* && ( -e $main/$url || -e $main/$url.git ) ]] || continue
        # --config-env, not -c: the path may hold "=".
        export "CODEO_ORIGIN_URL_$i=$url"
        rewrite+=("--config-env=url.$main/$url.insteadOf=CODEO_ORIGIN_URL_$i")
        i=$((i + 1))
    done <<< "$(git -C "$dir" config --get-regexp '^remote\.origin\.(push)?url$' 2>/dev/null | cut -d ' ' -f 2-)"
    git -C "$dir" ${rewrite[@]+"${rewrite[@]}"} "$@"
}

# commit_confirmed <title>: leave HEAD as what may be pushed: nothing but the confirmed tree on top of what
# origin already has. Commits made in the worktree by anyone else are never pushed, as their contents were not
# shown. Uses publish's dir, branch, since and seen.
commit_confirmed() {
    local head parent out made asked=0
    head=$(object HEAD) || exit 1
    if [[ $(git -C "$dir" rev-list --count "$since..$head" 2>/dev/null) == 1 \
        && $(git -C "$dir" rev-parse -q --verify "$head^" 2>/dev/null) == "$since" \
        && $(git -C "$dir" rev-parse "$head^{tree}" 2>/dev/null) == "$seen" ]]; then
        return 0
    fi
    # A commit on origin/<branch> that the worktree never had is not in its index: committing on top of it
    # would revert it, unseen.
    # Origin is asked, since a single-branch clone keeps no tracking ref for the branch and a tracking ref
    # outlives a branch deleted there. When it cannot be asked, the tracking ref stands and the push fails.
    to_origin ls-remote --exit-code origin "refs/heads/$branch" > /dev/null 2>&1 || asked=$?
    if [[ $asked -eq 0 ]]; then
        out=$(to_origin fetch --quiet origin "+refs/heads/$branch:refs/remotes/origin/$branch" 2>&1) \
            || fail 1 "cannot fetch origin/$branch: $(why "$out"); nothing done"
    fi
    if [[ $asked -ne 2 ]] && parent=$(git -C "$dir" rev-parse -q --verify "refs/remotes/origin/$branch^{commit}" 2>/dev/null); then
        git -C "$dir" merge-base --is-ancestor "$parent" "$head" 2>/dev/null \
            || fail 2 "$branch moved on origin and $dir does not have those commits; nothing done"
    else
        parent=$since
    fi
    git -C "$dir" reset --quiet --soft "$parent" > /dev/null 2>&1 || fail 1 "cannot reset $branch to $parent in $dir"
    out=$(object "$parent^{tree}") || exit 1
    [[ $out != "$seen" ]] || return 0
    out=$(git -C "$dir" commit --quiet -m "$1" 2>&1) || fail 1 "cannot commit in $dir: $(why "$out")"
    # A commit hook may have changed the tree, added commits or switched the branch.
    require_worktree "$dir"
    made=$(object HEAD) || exit 1
    if [[ $(git -C "$dir" rev-parse -q --verify "$made^" 2>/dev/null) != "$parent" \
        || $(git -C "$dir" rev-parse "$made^{tree}" 2>/dev/null) != "$seen" ]]; then
        git -C "$dir" reset --quiet --soft "$parent" > /dev/null 2>&1 \
            || fail 2 "a commit hook changed what was committed, and the commit could not be undone in $dir"
        fail 2 "a commit hook changed what was committed, so the commit was undone; run diff again"
    fi
}

publish() {
    [[ $# -ge 1 ]] || usage
    local want=$1 confirmed=0 seen='' title='' body=''
    shift
    while [[ $# -gt 0 ]]; do
        case $1 in
            --confirmed) confirmed=1; shift ;;
            --tree) [[ $# -ge 2 ]] || usage; seen=$2; shift 2 ;;
            --title) [[ $# -ge 2 ]] || usage; title=$2; shift 2 ;;
            --body-file) [[ $# -ge 2 ]] || usage; body=$2; shift 2 ;;
            *) usage ;;
        esac
    done
    [[ $confirmed -eq 1 ]] || fail 2 "publish needs --confirmed; nothing done"
    [[ -n $seen && -n $title && -n $body ]] || usage
    [[ -f $body && -r $body ]] || fail 2 "not a readable file: $body"

    local dir branch base tree since out owner name gitdir
    require_worktree "$want"
    # Read before anything is written, so a bad config cannot fail after the push.
    owner=$(codeo_cfg_required .repo.owner) || exit 1
    name=$(codeo_cfg_required .repo.name) || exit 1
    if git -C "$dir" rev-parse -q --verify MERGE_HEAD > /dev/null 2>&1; then
        fail 2 "a merge is in progress in $dir; nothing done"
    fi
    stage
    [[ $tree == "$seen" ]] || fail 2 "the docs worktree changed since the diff was shown; run diff again"
    if no_change; then
        left_on_origin
        echo "docs: no change"
        exit 3
    fi
    # Made before anything is committed or pushed, so that failing to make it leaves nothing half done.
    errfile=$(mktemp "${TMPDIR:-/tmp}/codeo-docs.XXXXXX" 2>/dev/null) || fail 1 "cannot create a temporary file"
    trap 'rm -f -- "$errfile"' EXIT
    commit_confirmed "$title"
    out=$(to_origin push --quiet --no-follow-tags origin "HEAD:refs/heads/$branch" 2>&1) \
        || fail 21 "push of $branch failed ($(why "$out")); the commit is kept in $dir"
    gitdir=$(git -C "$dir" rev-parse --absolute-git-dir 2>/dev/null) || gitdir=
    if out=$(bash "$CODEO_PLUGIN_ROOT/scripts/github.sh" pr create "$title" "$body" "$branch" "$base" 2> "$errfile"); then
        printf '%s\n' "$out"
        [[ -z $gitdir ]] || rm -f -- "$gitdir/$nopr" 2>/dev/null || true
    else
        out=$(< "$errfile")
        # For remove: the branch is on origin with no pull request.
        [[ -z $gitdir ]] || : 2>/dev/null > "$gitdir/$nopr" || true
        fail 22 "pushed $branch but the pull request failed ($(why "$out")); open it at https://github.com/$owner/$name/compare/$base...$branch?expand=1; the worktree is kept in $dir"
    fi
}

remove() {
    [[ $# -eq 1 ]] || usage
    local dir branch base common out gitdir unopened=0 failed=0
    require_worktree "$1"
    # Noted now: the marker goes with the worktree.
    gitdir=$(git -C "$dir" rev-parse --absolute-git-dir 2>/dev/null) && [[ -f $gitdir/$nopr ]] && unopened=1
    # The current directory, and so the project root, may be the worktree that is about to go.
    # git resolves a relative origin URL from the current directory, so that is the main checkout's top, or
    # the common git dir itself when it is not a checkout's .git.
    common=$(cd "$dir" && physical "$(git rev-parse --git-common-dir 2>/dev/null)") && cd "${common%/.git}" \
        || fail 1 "cannot leave $dir for the main checkout"
    if ! out=$(git --git-dir="$common" worktree remove --force "$dir" 2>&1); then
        # git may have dropped the marker before failing, so no later run can name the branch.
        [[ $unopened -eq 0 ]] || without_pr
        fail 1 "cannot remove the docs worktree: $(why "$out")"
    fi
    if ! on_origin; then
        echo "docs: kept $branch ($why_kept)"
    else
        # Reported after without_pr: the marker is gone with the worktree, so no later run can name the branch.
        out=$(git --git-dir="$common" branch --quiet -D "$branch" 2>&1) || failed=1
    fi
    [[ $unopened -eq 0 ]] || without_pr
    [[ $failed -eq 0 ]] || fail 1 "removed $dir but cannot delete $branch: $(why "$out")"
}

# without_pr: name $branch, pushed with no pull request, unless origin says it no longer has it. Uses remove's
# common and branch. Always returns 0.
without_pr() {
    local asked=0
    git --git-dir="$common" ls-remote --exit-code origin "refs/heads/$branch" > /dev/null 2>&1 || asked=$?
    [[ $asked -ne 2 ]] || return 0
    echo "docs: left on origin: $branch, pushed without a pull request; when no pull request uses it, delete it with: git push origin --delete $branch"
}

# on_origin: succeeds when origin has, right now, every commit of $branch; else sets why_kept. The remote
# is asked, since a tracking ref outlives a branch deleted there. Uses remove's common, branch and base.
on_origin() {
    local heads sha ref ahead
    local -a have=()
    why_kept="cannot reach origin to check it"
    # So that the base's current head is here to compare with; ls-remote below decides.
    git --git-dir="$common" fetch --quiet origin "+refs/heads/$base:refs/remotes/origin/$base" > /dev/null 2>&1 || true
    heads=$(git --git-dir="$common" ls-remote origin "refs/heads/$base" "refs/heads/$branch" 2>/dev/null) || return 1
    while read -r sha ref; do
        [[ -n $sha ]] && git --git-dir="$common" cat-file -e "$sha^{commit}" 2>/dev/null && have+=("$sha")
    done <<< "$heads"
    why_kept="it has commits origin does not"
    [[ ${#have[@]} -gt 0 ]] || return 1
    ahead=$(git --git-dir="$common" rev-list --count "refs/heads/$branch" --not "${have[@]}" 2>/dev/null) || return 1
    [[ $ahead -eq 0 ]]
}

verb=${1:-}
[[ $# -gt 0 ]] && shift
case $verb in
    open) open_worktree "$@" ;;
    manpages) manpages "$@" ;;
    diff) show_diff "$@" ;;
    publish) publish "$@" ;;
    remove) remove "$@" ;;
    *) usage ;;
esac
