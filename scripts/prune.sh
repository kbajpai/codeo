#!/usr/bin/env bash
# Lists, and with --apply removes from the working tree, the archived dossiers (and the plan each names) that are no longer needed.
#
#   prune.sh            prints, for every archived issue past the newest prune.keep, one tab-separated line:
#                           <N> TAB prune TAB <plan path, or ->
#                           <N> TAB keep  TAB <reason>
#                       reasons: `no scan row (run /codeo:triage)`,
#                                `undecided triage item (run /codeo:triage)`,
#                                `no removal record (run /codeo:cleanup, or cleanup.sh record <N> then intake.sh commit cleanup)`,
#                                `linked from <path>`
#                       and one stderr line: `prune: <k> newest kept, <p> to prune, <q> held back`
#   prune.sh --apply    refuses on the base branch, then `git rm`s every `prune` line's dossier directory and plan file from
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
# An issue's plan is the first <plansDir>/….md path in done/<N>/plan.md's `## Outcome` that exists on origin/<baseBranch>, else
# `-`: a plan is never guessed from a file name, so the plans directory is untouched when the Outcome names none.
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

# The plan path for issue $1 on origin/<base>, or `-`.
plan_of() {
    local n=$1 p
    while IFS= read -r p; do
        [[ -n $p ]] || continue
        if git cat-file -e "$base_sha:$p" 2>/dev/null; then echo "$p"; return; fi
    done < <(git show "$base_sha:$state_rel/done/$n/plan.md" 2>/dev/null |
        awk '/^## /{ inout = ($0 ~ /^## Outcome[ \t]*$/); next } inout' |
        grep -oE "$plans/[A-Za-z0-9._-]+\\.md" || true)
    echo -
}

# Sets `page` to the first page naming `done/<N>` or the plan's file name, or to nothing.
linked_from() {
    local n=$1 plan=$2 name='' out
    page=
    [[ $plan == - ]] || name=${plan##*/}
    grep -qxF "done/$n" <<<"$links" || { [[ -n $name ]] && grep -qxF "$name" <<<"$links"; } || return 0
    local pats=(-e "done/$n([^0-9]|\$)")
    if [[ -n $name ]]; then pats+=(-e "(^|[^$name_chars])$(printf '%s' "$name" | sed 's/[.]/[.]/g')"); fi
    out=$(git_grep -lE "${pats[@]}" "$base_sha" -- "${page_specs[@]}") || exit 1
    page=$(printf '%s\n' "$out" | sed -n '1s/^[^:]*://p')
    page=${page:-?}
}

kept=0 pruned=0 held=0 listing=
prune_dirs=() prune_files=() prune_nums=()
while IFS= read -r n; do
    [[ -n $n ]] || continue
    if ((kept < keep)); then
        kept=$((kept + 1))
        continue
    fi
    if ! grep -qxF "$n" <<<"$scanned"; then
        listing+=$(printf '%s\tkeep\tno scan row (run /codeo:triage)' "$n")$'\n'
        held=$((held + 1))
        continue
    fi
    if grep -qxF "$n" <<<"$undecided"; then
        listing+=$(printf '%s\tkeep\tundecided triage item (run /codeo:triage)' "$n")$'\n'
        held=$((held + 1))
        continue
    fi
    if ! grep -qxF "$n" <<<"$recorded"; then
        listing+=$(printf '%s\tkeep\tno removal record (run /codeo:cleanup, or cleanup.sh record %s then intake.sh commit cleanup)' "$n" "$n")$'\n'
        held=$((held + 1))
        continue
    fi
    plan=$(plan_of "$n")
    linked_from "$n" "$plan"
    if [[ -n $page ]]; then
        listing+=$(printf '%s\tkeep\tlinked from %s' "$n" "$page")$'\n'
        held=$((held + 1))
        continue
    fi
    listing+=$(printf '%s\tprune\t%s' "$n" "$plan")$'\n'
    pruned=$((pruned + 1))
    prune_nums+=("$n")
    prune_dirs+=("$state_rel/done/$n")
    if [[ $plan != - ]]; then prune_files+=("$plan"); fi
done <<<"$ordered"
if ((!apply)); then printf '%s' "$listing"; fi
echo "prune: $kept newest kept, $pruned to prune, $held held back" >&2

((apply)) || exit 0
((pruned)) || exit 0

# All or nothing: every path must be tracked in this working tree.
paths=("${prune_dirs[@]}" ${prune_files[@]+"${prune_files[@]}"})
for p in "${paths[@]}"; do
    [[ -n $(git ls-files -- "$p") ]] || die "$p is not tracked here; nothing removed"
    [[ -z $(git status --porcelain --untracked-files=no -- "$p") ]] || die "$p has local changes; nothing removed"
done
git rm -q -r -- "${paths[@]}"
for n in "${prune_nums[@]}"; do printf 'removed #%s\n' "$n"; done
