#!/usr/bin/env bash
# Tells /codeo:triage which finished dossiers it has not read yet, and writes the ledger rows that record it has.
#
#   triage-scan.sh list        one issue number per line, ascending: the done/<N> directories on origin/<baseBranch>
#                              with no `scan:<N>` row in the triage ledger (intake tip plus the local copy), plus
#                              those that have a row but an open fingerprint (so an undecided item is never hidden)
#   triage-scan.sh scanned     one issue number per line, ascending: every `scan:<N>` row of origin/codeo/intake's
#                              ledger alone (what is pushed; the local copy is not read)
#   triage-scan.sh open        one issue number per line, ascending: issues with an open fingerprint (`qc:<N>:...`
#                              or `implement:<N>:...` with a weak row and no firm row) in origin/codeo/intake's
#                              ledger alone
#   triage-scan.sh settle <N>… for each number with no open fingerprint in the intake tip plus the local ledger,
#                              the ledger row to append, in the order given:
#                              | `scan:<N>` | every item decided | scanned | <YYYY-MM-DD> |
#                              for each number with one, nothing on stdout and on stderr
#                              `triage-scan: #<N> has an undecided item; not marked scanned`; exit 0
#
# A decision starting "deferred" or "fix named" is weak, every other is firm (as intake.sh merges them); a fingerprint
# is open when it has a weak row and no firm row. `list` and `settle` read the union of origin/codeo/intake's
# .codeo/intake/triage/ledger.md and the local copy when present (a run in progress may already hold rows the tip
# lacks); `scanned` and `open` read the tip alone, because prune.sh must act only on what is pushed. A missing intake
# branch means an empty tip. Origin is fetched first; a failed fetch is exit 1, never an empty list.
# The date is $CODEO_TODAY when set, else today in UTC. It writes nothing: the caller appends the rows.
#
# Config keys read: baseBranch (see lib/env.sh).
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/mdcell.sh"
die() { echo "triage-scan: $*" >&2; exit 1; }
usage="usage: triage-scan.sh list | scanned | open | settle <issue>… | row <fingerprint> <item> <decision> [date]"

mode=${1:-}
case $mode in
    list | scanned | open) (($# == 1)) || die "$usage" ;;
    settle)
        shift
        (($#)) || die "$usage"
        for n; do [[ $n =~ ^[0-9]+$ ]] || die "$usage (not an issue number: $n)"; done
        ;;
    row)
        shift
        (($# == 3 || $# == 4)) || die "$usage"
        ;;
    *) die "$usage" ;;
esac

if [[ $mode == row ]]; then
    fp=$1 item=$2 decision=$3 row_date=${4:-${CODEO_TODAY:-$(date -u +%F)}}
    [[ -n $fp ]] || die "fingerprint must not be empty"
    [[ $fp != *'|'* && $fp != *$'\n'* && $fp != *$'\r'* && $fp != *'`'* ]] || die "fingerprint must not contain |, backticks, or newlines"
    [[ $row_date =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || die "date must be YYYY-MM-DD, got '$row_date'"
    item_safe=$(codeo_md_cell "$item")
    dec_safe=$(codeo_md_cell "$decision")
    # shellcheck disable=SC2016
    printf '| `%s` | %s | %s | %s |\n' "$fp" "$item_safe" "$dec_safe" "$row_date"
    exit 0
fi

cd "$(git rev-parse --show-toplevel)"
base=$(codeo_base_branch)
state_rel=${CODEO_STATE_DIR#"$CODEO_PROJECT_ROOT"/}
ledger_rel=$state_rel/intake/triage/ledger.md
git fetch -q origin || die "fetch failed"

# The ledger text of the intake tip alone (tip) or the tip followed by the local copy (union).
ledger_text() {
    if git rev-parse -q --verify refs/remotes/origin/codeo/intake >/dev/null; then
        git show "refs/remotes/origin/codeo/intake:$ledger_rel" 2>/dev/null || true
    fi
    if [[ $1 == union && -f $ledger_rel ]]; then cat "$ledger_rel"; fi
}

# The scan numbers of the chosen ledger, lexically sorted and unique (comm's order).
scanned_numbers() {
    # shellcheck disable=SC2016
    ledger_text "$1" | sed -n 's/^| `scan:\([0-9][0-9]*\)`.*/\1/p' | LC_ALL=C sort -u
}

# The issue numbers with an open fingerprint in the chosen ledger, lexically sorted and unique: a qc: or implement:
# fingerprint with a weak row and no firm row. Escaped pipes (`\|`) stay inside their cell; raw pipes
# inside a cell are read conservatively from the Decision column on.
open_numbers() {
    ledger_text "$1" | tr -d '\r' | awk '
        function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
        {
            line = $0
            gsub(/\\\|/, "\001", line)
            n = split(line, f, "|")
            if (n < 5) next
            fp = trim(f[2]); gsub(/`/, "", fp)
            if (fp !~ /^(qc|implement):[0-9]+:/) next
            # A raw "|" in a cell splits it; read every fragment from the Decision on conservatively.
            # Standard 4-column rows have n >= 6 (f[4]..f[n-2] are Decision fragments); a compact
            # 3-column row without an Item cell has n == 5, so its Decision sits at f[3] = f[n-2].
            isweak = 0
            for (i = (n > 5 ? 4 : n - 2); i <= n - 2; i++)
                if (tolower(trim(f[i])) ~ /^(deferred|fix named)/) isweak = 1
            if (isweak) weak[fp] = 1; else firm[fp] = 1
        }
        END {
            for (fp in weak) if (!(fp in firm)) { split(fp, p, ":"); print p[2] }
        }' | LC_ALL=C sort -u
}

if [[ $mode == scanned ]]; then
    scanned_numbers tip | sort -n
    exit 0
fi

if [[ $mode == open ]]; then
    open_numbers tip | sort -n
    exit 0
fi

if [[ $mode == settle ]]; then
    today=${CODEO_TODAY:-$(date -u +%F)}
    [[ $today =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || die "CODEO_TODAY must be YYYY-MM-DD, got '$today'"
    open_now=$(open_numbers union)
    for n; do
        if grep -qx -- "$n" <<<"$open_now"; then
            echo "triage-scan: #$n has an undecided item; not marked scanned" >&2
        else
            # shellcheck disable=SC2016
            printf '| `scan:%s` | every item decided | scanned | %s |\n' "$n" "$today"
        fi
    done
    exit 0
fi

git rev-parse -q --verify "refs/remotes/origin/$base" >/dev/null || die "no origin/$base"
done_numbers=$(git ls-tree -d --name-only "origin/$base" -- "$state_rel/done/" | sed -n 's|.*/\([0-9][0-9]*\)$|\1|p' | LC_ALL=C sort -u)
# comm needs lexical order on both sides; the result is put back in numeric order. A dossier with a scan row is still
# listed while it has an open fingerprint.
done_sorted=$(printf '%s\n' "$done_numbers" | sed '/^$/d')
{
    comm -23 <(printf '%s\n' "$done_sorted") <(scanned_numbers union)
    comm -12 <(printf '%s\n' "$done_sorted") <(open_numbers union)
} | sed '/^$/d' | sort -nu
