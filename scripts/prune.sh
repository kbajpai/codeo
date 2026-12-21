#!/usr/bin/env bash
# Lists, and with --apply removes from the working tree, the archived dossiers (and the plan each names) that are no longer needed.
#
#   prune.sh            prints, for every archived issue past the newest prune.keep, one tab-separated line:
#                           <N> TAB prune TAB <plan paths separated by spaces, or ->
#                           <N> TAB keep  TAB <reason>
#                       reasons: `no scan row (run /codeo:triage)`,
#                                `undecided triage item (run /codeo:triage)`,
#                                `no removal record (run /codeo:cleanup, or cleanup.sh record <N> then intake.sh commit cleanup)`,
#                                `linked from <path>`
#                       and one stderr line: `prune: <k> newest kept, <p> to prune, <q> held back`
#   prune.sh --apply    refuses on the base branch, then `git rm`s every `prune` line's dossier directory and plan files from
#                       the working tree (every path must be tracked here, or nothing is removed), printing `removed #<N>`
#                       per issue. It never commits, pushes or rewrites history.
#
# Archived issues are the numeric .codeo/done/<N> directories on origin/<baseBranch> (origin is fetched first; a failed fetch is
# exit 1). Recency is the commit time of done/<N>/close.md there (a dossier without one: its newest commit), newest first, ties
# by the higher number first. The first prune.keep (config `prune.keep`, default 25) are kept silently. The rest are pruned
# only when each of these holds, tested in this order: a `scan:<N>` row in the pushed triage ledger (triage-scan.sh scanned;
# a row only in a local ledger does not count), no open triage item for the issue (triage-scan.sh open: a `qc:<N>:…` or
# `implement:<N>:…` fingerprint with a weak row and no firm row), a removal
# record on origin/codeo/intake (as cleanup.sh reads it: /codeo:cleanup finds issues by listing done/<N>, so a pruned issue could
# never be proven again), and no tracked markdown page outside the plans directory, .codeo/ and tests/fixtures/ naming its
# done/<N>/ directory or its plan.
# An issue's plans are every <plansDir>/….md path in done/<N>/plan.md's `## Outcome` that exists on origin/<baseBranch> (`-` when
# none): a plan is never guessed from a file name, so the plans directory is untouched when the Outcome names none. A plan that
# a dossier outside this run's prune set (kept, held back or newest) also names stays; the dossier is still pruned. A plan two
# pruned dossiers name is listed on both lines and removed once.
#
# Config keys read: baseBranch, plansDir, prune.keep (see lib/env.sh).
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
die() { echo "prune: $*" >&2; exit 1; }

apply=0
if [[ ${1:-} == --apply ]] && (($# == 1)); then
    apply=1
elif (($#)); then
    die "usage: prune.sh [--apply]"
fi

cd "$(git rev-parse --show-toplevel)"
base=$(codeo_base_branch)
plans=$(codeo_plans_dir)
plans=${plans%/}
plans_re=$(printf '%s' "$plans" | sed 's/[][\.*^$+?(){}|]/\\&/g')
state_rel=${CODEO_STATE_DIR#"$CODEO_PROJECT_ROOT"/}

keep=$(bash "$CODEO_PLUGIN_ROOT/scripts/config.sh" get '.prune.keep // 25') || die "could not read prune.keep"
[[ $keep =~ ^[0-9]+$ ]] || die "prune.keep must be a whole number"
keep=$((10#$keep))

if ((apply)); then
    branch=$(git symbolic-ref -q --short HEAD) || die "detached HEAD; switch to a chore branch first"
    [[ $branch != "$base" ]] || die "on $base; switch to a chore branch first"
fi

git fetch -q --prune origin || die "fetch failed; nothing listed"
# The removal records are read from refs/remotes/origin/*, which only a clone that fetches every branch keeps whole.
refspecs=$(git config --get-all remote.origin.fetch) || true
grep -Eqx '\+?refs/heads/\*:refs/remotes/origin/\*' <<<"$refspecs" ||
    die "origin's fetch refspec does not cover every branch; nothing listed"
base_sha=$(git rev-parse "origin/$base") || die "no origin/$base"

intake_ref=refs/remotes/origin/codeo/intake
removed_rel=$state_rel/intake/cleanup/removed
recorded=
if git rev-parse -q --verify "$intake_ref" >/dev/null; then
    recorded=$(git ls-tree --name-only "$intake_ref" -- "$removed_rel/" | sed -n 's|.*/\([0-9][0-9]*\)\.md$|\1|p')
fi
scanned=$(bash "$CODEO_PLUGIN_ROOT/scripts/triage-scan.sh" scanned) || die "could not read the triage ledger"
undecided=$(bash "$CODEO_PLUGIN_ROOT/scripts/triage-scan.sh" open) || die "could not read the triage ledger"

# Every archived issue, newest first: `<epoch> <N>` lines sorted by epoch then number, both descending.
numbers=$(git ls-tree -d --name-only "$base_sha" -- "$state_rel/done/" | sed -n 's|.*/\([0-9][0-9]*\)$|\1|p')
ordered=$(
    while IFS= read -r n; do
        [[ -n $n ]] || continue
        t=$(git log -1 --format=%ct "$base_sha" -- "$state_rel/done/$n/close.md")
        [[ -n $t ]] || t=$(git log -1 --format=%ct "$base_sha" -- "$state_rel/done/$n")
        printf '%s %s\n' "${t:-0}" "$n"
    done <<<"$numbers" | sort -k1,1nr -k2,2nr | cut -d' ' -f2
)

# The done/<N> directories and the file names of plans that tracked pages name, one per line (a page outside the plans
# directory, .codeo/ and fixtures). A plan is matched on its file name, so `plans/x.md` and a bare `x.md` count as links; the
# name must not continue a longer one (`y-x.md`), which is what the leading boundary character is for.
page_specs=('*.md' ":(exclude,literal)$plans" ":!$state_rel" ':!tests/fixtures')
name_chars='A-Za-z0-9._-'
# git_grep <args>…: the matches; no match is empty, any other failure ends the run (a swallowed error would read as "no links").
git_grep() {
    local rc=0
    git grep "$@" || rc=$?
    ((rc <= 1)) || die "git grep failed (exit $rc); nothing listed"
}
raw_links=$(git_grep -ohE -e 'done/[0-9]+' -e "(^|[^$name_chars])[$name_chars]+\.md" "$base_sha" -- "${page_specs[@]}") || exit 1
links=$(printf '%s\n' "$raw_links" | sed "s/^[^$name_chars]//" | LC_ALL=C sort -u)

# The plan paths for issue $1 on origin/<base>, one per line without duplicates; nothing when its Outcome names none that exists.
plans_of() {
    local n=$1 p
    declare -A seen=()
    while IFS= read -r p; do
        [[ -n $p && -z ${seen[$p]:-} ]] || continue
        seen[$p]=1
        if git cat-file -e "$base_sha:$p" 2>/dev/null; then echo "$p"; fi
    done < <(git show "$base_sha:$state_rel/done/$n/plan.md" 2>/dev/null |
        awk '/^## /{ inout = ($0 ~ /^## Outcome[ \t]*$/); next } inout' |
        grep -oE "${plans_re}/[A-Za-z0-9._-]+\\.md" || true)
}

# linked_from <N> <plan path>…: sets `page` to the first page naming `done/<N>` or the file name of any plan, or to nothing.
linked_from() {
    local n=$1 p name hit=0 out
    shift
    page=
    local pats=(-e "done/$n([^0-9]|\$)")
    grep -qxF "done/$n" <<<"$links" && hit=1
    for p in "$@"; do
        name=${p##*/}
        grep -qxF "$name" <<<"$links" && hit=1
        pats+=(-e "(^|[^$name_chars])$(printf '%s' "$name" | sed 's/[.]/[.]/g')")
    done
    ((hit)) || return 0
    out=$(git_grep -lE "${pats[@]}" "$base_sha" -- "${page_specs[@]}") || exit 1
    page=$(printf '%s\n' "$out" | sed -n '1s/^[^:]*://p')
    page=${page:-?}
}

# Pass 1 decides each issue, newest first: a keep line is final; a candidate's plans wait for the shared-plan check in pass 2.
kept=0 pruned=0 held=0
order=()
declare -A line=() cand_plans=() is_cand=()
while IFS= read -r n; do
    [[ -n $n ]] || continue
    if ((kept < keep)); then
        kept=$((kept + 1))
        continue
    fi
    order+=("$n")
    if ! grep -qxF "$n" <<<"$scanned"; then
        line[$n]=$(printf '%s\tkeep\tno scan row (run /codeo:triage)' "$n")
        held=$((held + 1))
        continue
    fi
    if grep -qxF "$n" <<<"$undecided"; then
        line[$n]=$(printf '%s\tkeep\tundecided triage item (run /codeo:triage)' "$n")
        held=$((held + 1))
        continue
    fi
    if ! grep -qxF "$n" <<<"$recorded"; then
        line[$n]=$(printf '%s\tkeep\tno removal record (run /codeo:cleanup, or cleanup.sh record %s then intake.sh commit cleanup)' "$n" "$n")
        held=$((held + 1))
        continue
    fi
    mapfile -t plan_list < <(plans_of "$n")
    linked_from "$n" ${plan_list[@]+"${plan_list[@]}"}
    if [[ -n $page ]]; then
        line[$n]=$(printf '%s\tkeep\tlinked from %s' "$n" "$page")
        held=$((held + 1))
        continue
    fi
    is_cand[$n]=1
    if ((${#plan_list[@]})); then
        printf -v "cand_plans[$n]" '%s\n' "${plan_list[@]}"
    else
        cand_plans[$n]=
    fi
    pruned=$((pruned + 1))
done <<<"$ordered"

# Pass 2: a plan any dossier outside the prune set also names stays, though the dossier that shares it is still pruned.
declare -A plan_stays=() plan_checked=()
for n in ${order[@]+"${order[@]}"}; do
    [[ -n ${is_cand[$n]:-} ]] || continue
    while IFS= read -r p; do
        [[ -n $p ]] || continue
        [[ -z ${plan_checked[$p]:-} ]] || continue
        plan_checked[$p]=1
        users=$(git_grep -lF -e "$p" "$base_sha" -- "$state_rel/done") || exit 1
        while IFS= read -r u; do
            [[ -n $u ]] || continue
            m=${u#*:"$state_rel"/done/}
            m=${m%%/*}
            [[ -n ${is_cand[$m]:-} ]] || plan_stays[$p]=1
        done <<<"$users"
    done <<<"${cand_plans[$n]}"
done

listing= prune_dirs=() prune_files=() prune_nums=()
declare -A file_queued=()
for n in ${order[@]+"${order[@]}"}; do
    [[ -n $n ]] || continue
    if [[ -z ${is_cand[$n]:-} ]]; then
        listing+=${line[$n]}$'\n'
        continue
    fi
    removing=()
    while IFS= read -r p; do
        [[ -n $p ]] || continue
        [[ -z ${plan_stays[$p]:-} ]] || continue
        removing+=("$p")
        if [[ -z ${file_queued[$p]:-} ]]; then
            file_queued[$p]=1
            prune_files+=("$p")
        fi
    done <<<"${cand_plans[$n]}"
    col=-
    ((${#removing[@]})) && col=${removing[*]}
    listing+=$(printf '%s\tprune\t%s' "$n" "$col")$'\n'
    prune_nums+=("$n")
    prune_dirs+=("$state_rel/done/$n")
done
if ((!apply)); then
    printf '%s' "$listing"
    echo "prune: $kept newest kept, $pruned to prune, $held held back" >&2
    exit 0
fi

if ((!pruned)); then
    echo "prune: $kept newest kept, $pruned to prune, $held held back" >&2
    exit 0
fi

# All or nothing: every path must be tracked in this working tree and clean before printing the summary or removing anything.
paths=("${prune_dirs[@]}" ${prune_files[@]+"${prune_files[@]}"})
for p in "${paths[@]}"; do
    [[ -n $(git ls-files -- "$p") ]] || die "$p is not tracked here; nothing removed"
    [[ -z $(git status --porcelain --untracked-files=no -- "$p") ]] || die "$p has local changes; nothing removed"
done
echo "prune: $kept newest kept, $pruned to prune, $held held back" >&2
git rm -q -r -- "${paths[@]}"
for n in "${prune_nums[@]}"; do printf 'removed #%s\n' "$n"; done
