#!/usr/bin/env bash
# Every git write of /codeo:docs' docs and man surfaces, and the pull request. The skill decides when;
# the file tools edit inside the worktree this script opens (hooks/home-guard.sh, docs_worktree_p).
# <dir> is the top of such a worktree: a linked worktree of this project whose git dir holds the
# codeo-docs marker and whose branch is docs/refresh-*. diff, publish and remove refuse any other with
# exit 2. The base branch is never committed to or pushed, and nothing is force-pushed.
#
#   docs-branch.sh open <dir>       <dir> must be absent or an empty directory. Fetches origin/<base>, adds a
#                                   worktree at <dir> on a new branch docs/refresh-<YYYYmmdd-HHMMSS> from it,
#                                   writes the marker and prints branch=<b> and dir=<d>.
#   docs-branch.sh manpages <dir>   print the tracked *.1 .. *.8 files of <dir> that are roff (a line starting
#                                   ".TH " or ".Dd " in the first 20), one path per line; none prints nothing
#                                   and exits 0. Reads only.
#   docs-branch.sh diff <dir> <out-file>
#                                   stage every change, write the full diff since the branch left origin/<base>
#                                   to <out-file> and print its stat; the last line is "tree: <id>", the tree
#                                   publish takes. Exit 3 and "docs: no change" when there is none.
#   docs-branch.sh publish <dir> --confirmed --tree <id> --title <t> --body-file <f>
#                                   stage, commit as <t>, push HEAD to the same-named branch of origin, create
#                                   the pull request (github.sh pr create) and print its output. The tree <id> is
#                                   the one diff printed. Exit 2: no --confirmed, another tree (the worktree
#                                   changed since the diff, or a commit hook changed it: the commit is undone),
#                                   no marker or wrong branch. Exit 3: no change. Exit 21: push failed. Exit 22:
#                                   pushed, but the pull request failed (prints the compare URL). On 21 and 22 the
#                                   worktree and its commit are kept, and the same publish may be run again.
#   docs-branch.sh remove <dir>     remove the worktree, discarding what was not committed; delete its local
#                                   branch only when every commit on it is on origin, else print that it was kept.
#
# Every failure is one "codeo:" line. A usage error exits 2, any other failure not listed above exits 1.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"

marker=codeo-docs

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
    gitdir=$(git -C "$dir" rev-parse --absolute-git-dir) || fail 2 "not a docs worktree: $1"
    gitdir=$(physical "$gitdir")
    common=$(cd "$dir" && physical "$(git rev-parse --git-common-dir)")
    ours=$(cd "$CODEO_PROJECT_ROOT" && physical "$(git rev-parse --git-common-dir)")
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

# no_change: succeeds when the staged tree is the one the branch started from.
no_change() { [[ $tree == "$(git -C "$dir" rev-parse "$since^{tree}")" ]]; }

open_worktree() {
    [[ $# -eq 1 ]] || usage
    local want=$1 base branch out gitdir
    if [[ -e $want || -L $want ]]; then
        [[ -d $want && -z $(ls -A "$want") ]] || fail 2 "not an empty directory: $want"
    fi
    base=$(codeo_base_branch) || exit 1
    # Made absolute here: git -C would read a relative path from the project root.
    [[ $want == /* ]] || want="$PWD/$want"
    out=$(git -C "$CODEO_PROJECT_ROOT" fetch --quiet origin "+refs/heads/$base:refs/remotes/origin/$base" 2>&1) \
        || fail 1 "cannot fetch origin/$base: $(why "$out")"
    branch=docs/refresh-$(date +%Y%m%d-%H%M%S)
    out=$(git -C "$CODEO_PROJECT_ROOT" worktree add --quiet --no-track -b "$branch" "$want" "refs/remotes/origin/$base" 2>&1) \
        || fail 1 "cannot add the docs worktree: $(why "$out")"
    gitdir=$(git -C "$want" rev-parse --absolute-git-dir) && : > "$gitdir/$marker" \
        || fail 1 "cannot mark the docs worktree at $want"
    echo "branch=$branch"
    echo "dir=$(physical "$want")"
}

manpages() {
    [[ $# -eq 1 ]] || usage
    local dir=$1 f
    git -C "$dir" rev-parse --git-dir > /dev/null 2>&1 || fail 2 "not a git checkout: $dir"
    git -C "$dir" ls-files -z -- '*.[1-8]' | while IFS= read -r -d '' f; do
        [[ -f $dir/$f && ! -L $dir/$f ]] || continue
        # Read from stdin: awk would take a path holding "=" for an assignment.
        if LC_ALL=C awk 'NR > 20 { exit } /^\.(TH|Dd) / { found = 1; exit } END { exit !found }' < "$dir/$f"; then
            printf '%s\n' "$f"
        fi
    done
}

show_diff() {
    [[ $# -eq 2 ]] || usage
    local dir branch base tree since
    require_worktree "$1"
    stage
    if no_change; then
        echo "docs: no change"
        exit 3
    fi
    git -C "$dir" diff --cached --no-color --no-ext-diff --no-textconv "$since" > "$2" \
        || fail 1 "cannot write the diff to $2"
    git -C "$dir" diff --cached --no-color --no-ext-diff --stat "$since"
    echo "tree: $tree"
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

    local dir branch base tree since out parent owner name
    require_worktree "$want"
    # Read before anything is written, so a bad config cannot fail after the push.
    owner=$(codeo_cfg_required .repo.owner) || exit 1
    name=$(codeo_cfg_required .repo.name) || exit 1
    stage
    [[ $tree == "$seen" ]] || fail 2 "the docs worktree changed since the diff was shown; run diff again"
    if no_change; then
        echo "docs: no change"
        exit 3
    fi
    parent=$(git -C "$dir" rev-parse HEAD)
    if [[ $tree != "$(git -C "$dir" rev-parse 'HEAD^{tree}')" ]]; then
        out=$(git -C "$dir" commit --quiet -m "$title" 2>&1) || fail 1 "cannot commit in $dir: $(why "$out")"
    fi
    # A commit hook may have changed what was committed, or switched the branch.
    require_worktree "$dir"
    if [[ $(git -C "$dir" rev-parse 'HEAD^{tree}') != "$seen" ]]; then
        git -C "$dir" reset --quiet --soft "$parent"
        fail 2 "a commit hook changed the tree, so the commit was undone; run diff again"
    fi
    out=$(git -C "$dir" push --quiet --no-follow-tags origin "HEAD:refs/heads/$branch" 2>&1) \
        || fail 21 "push of $branch failed ($(why "$out")); the commit is kept in $dir"
    local errfile
    errfile=$(mktemp "${TMPDIR:-/tmp}/codeo-docs.XXXXXX")
    if out=$(bash "$CODEO_PLUGIN_ROOT/scripts/github.sh" pr create "$title" "$body" "$branch" "$base" 2> "$errfile"); then
        rm -f -- "$errfile"
        printf '%s\n' "$out"
    else
        out=$(< "$errfile")
        rm -f -- "$errfile"
        fail 22 "pushed $branch but the pull request failed ($(why "$out")); open it at https://github.com/$owner/$name/compare/$base...$branch?expand=1; the worktree is kept in $dir"
    fi
}

remove() {
    [[ $# -eq 1 ]] || usage
    local dir branch base out ahead
    require_worktree "$1"
    out=$(git -C "$CODEO_PROJECT_ROOT" worktree remove --force "$dir" 2>&1) \
        || fail 1 "cannot remove the docs worktree: $(why "$out")"
    ahead=$(git -C "$CODEO_PROJECT_ROOT" rev-list --count "refs/heads/$branch" --not --remotes=origin) \
        || fail 1 "removed $dir but cannot tell whether $branch is on origin; kept it"
    if [[ $ahead -eq 0 ]]; then
        out=$(git -C "$CODEO_PROJECT_ROOT" branch --quiet -D "$branch" 2>&1) \
            || fail 1 "removed $dir but cannot delete $branch: $(why "$out")"
    else
        echo "docs: kept $branch (it has commits origin does not)"
    fi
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
