#!/usr/bin/env bash
# Tells /codeo:triage which finished dossiers it has not read yet, and writes the ledger rows that record it has.
#
#   triage-scan.sh list      one issue number per line, ascending: the done/<N> directories on origin/<baseBranch>
#                            with no `scan:<N>` row in the triage ledger
#   triage-scan.sh scanned   one issue number per line, ascending: every `scan:<N>` row in the ledger
#   triage-scan.sh rows <N>… the ledger rows to append, one per number:
#                            | `scan:<N>` | dossier read, nothing left to ask | scanned | <YYYY-MM-DD> |
#
# The ledger read is the union of origin/codeo/intake's .codeo/intake/triage/ledger.md and the local copy when present
# (the intake tip is authoritative, but a run in progress may already hold rows the tip lacks). A missing intake branch
# and no local ledger means nothing is scanned. Origin is fetched first; a failed fetch is exit 1, never an empty list.
# The date is $CODEO_TODAY when set, else today in UTC. It writes nothing: the caller appends the rows.
#
# Config keys read: baseBranch (see lib/env.sh).
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
die() { echo "triage-scan: $*" >&2; exit 1; }
usage="usage: triage-scan.sh list | scanned | rows <issue>…"

mode=${1:-}
case $mode in
    list | scanned) (($# == 1)) || die "$usage" ;;
    rows)
        shift
        (($#)) || die "$usage"
        for n; do [[ $n =~ ^[0-9]+$ ]] || die "$usage (not an issue number: $n)"; done
        ;;
    *) die "$usage" ;;
esac

if [[ $mode == rows ]]; then
    today=${CODEO_TODAY:-$(date -u +%F)}
    for n; do
        # shellcheck disable=SC2016
        printf '| `scan:%s` | dossier read, nothing left to ask | scanned | %s |\n' "$n" "$today"
    done
    exit 0
fi

cd "$(git rev-parse --show-toplevel)"
base=$(codeo_base_branch)
state_rel=${CODEO_STATE_DIR#"$CODEO_PROJECT_ROOT"/}
ledger_rel=$state_rel/intake/triage/ledger.md
git fetch -q origin || die "fetch failed"

# The scan numbers of the intake tip's ledger and the local one, lexically sorted and unique (comm's order).
scanned_numbers() {
    local tip=
    if git rev-parse -q --verify refs/remotes/origin/codeo/intake >/dev/null; then
        tip=$(git show "refs/remotes/origin/codeo/intake:$ledger_rel" 2>/dev/null || true)
    fi
    # shellcheck disable=SC2016
    {
        printf '%s\n' "$tip"
        if [[ -f $ledger_rel ]]; then cat "$ledger_rel"; fi
    } | sed -n 's/^| `scan:\([0-9][0-9]*\)`.*/\1/p' | LC_ALL=C sort -u
}

if [[ $mode == scanned ]]; then
    scanned_numbers | sort -n
    exit 0
fi

git rev-parse -q --verify "refs/remotes/origin/$base" >/dev/null || die "no origin/$base"
done_numbers=$(git ls-tree -d --name-only "origin/$base" -- "$state_rel/done/" | sed -n 's|.*/\([0-9][0-9]*\)$|\1|p' | LC_ALL=C sort -u)
# comm needs lexical order on both sides; the result is put back in numeric order.
comm -23 <(printf '%s\n' "$done_numbers" | sed '/^$/d') <(scanned_numbers) | sort -n
