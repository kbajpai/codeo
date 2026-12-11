#!/usr/bin/env bash
# Checks that the five workflow skills (init, plan, implement, qc, close) are wired to scripts/clock.sh:
# each takes one snapshot per place its Log line is written, appends `clock.sh log` right after
# usage.sh's output, prints `clock.sh table` immediately above its closing block, falls back to
# `clock: unavailable` and `time: unavailable` and never to an estimate, and removes the snapshot file.
# Close also posts the workflow total once at each of the three places the workflow ends. No other
# skill (the standalone ones) names clock.sh.
#
#   clock-skills.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
failures=0
fail() {
    echo "FAIL: $1"
    failures=$((failures + 1))
}

CLK='bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh"'

# $1 skill, $2 fixed string; prints how many lines of the skill carry it.
count() { grep -cF -- "$2" "$root/skills/$1/SKILL.md" || true; }
# $1 skill, $2 fixed string; prints the line numbers that carry it.
lines() { grep -nF -- "$2" "$root/skills/$1/SKILL.md" | cut -d: -f1 || true; }

# skill:snapshot places (the Log-writing places the skill has).
for spec in init:1 plan:1 implement:1 qc:1 close:5; do
    s=${spec%%:*}
    want=${spec##*:}
    f="$root/skills/$s/SKILL.md"
    [[ -f $f ]] || { fail "$s: no skill file"; continue; }

    n=$(count "$s" "$CLK snap $s >\"\$CLOCK\"")
    [[ $n -eq $want ]] || fail "$s: snapshot command for $s appears $n times, want $want"
    [[ $(count "$s" 'CLOCK=$(mktemp)') -eq $want ]] || fail "$s: CLOCK=\$(mktemp) is not once per place ($want)"

    # The log call follows usage.sh's output on the Log line: a clock.sh log call within three lines
    # after a usage.sh call, once per place.
    nl=$(count "$s" "$CLK log \"\$CLOCK\"")
    [[ $nl -eq $want ]] || fail "$s: clock.sh log appears $nl times, want $want"
    ok=0
    while read -r l; do
        [[ -n $l ]] || continue
        grep -qF "scripts/usage.sh\" $s" < <(sed -n "$((l - 6)),${l}p" "$f") && ok=$((ok + 1))
    done < <(lines "$s" "$CLK log \"\$CLOCK\"")
    [[ $ok -eq $want ]] || fail "$s: only $ok of $want clock.sh log calls sit within six lines after usage.sh"

    # The table is printed once, immediately above a closing block.
    [[ $(count "$s" "$CLK table \"\$CLOCK\"") -eq 1 ]] || fail "$s: clock.sh table is not named exactly once"
    t=$(lines "$s" "$CLK table \"\$CLOCK\"" | head -1)
    if [[ -n $t ]]; then
        grep -qiF 'closing block' < <(sed -n "${t},$((t + 4))p" "$f") || fail "$s: no closing block within four lines below the table call"
        grep -qiF 'immediately above' < <(sed -n "$((t - 3)),$((t + 4))p" "$f") || fail "$s: the table is not said to go immediately above the closing block"
    fi

    # The failure wording, and the cleanup.
    grep -qF 'clock: unavailable — <' "$f" || fail "$s: no 'clock: unavailable — <line>' fallback"
    grep -qF ' · time: unavailable' "$f" || fail "$s: no ' · time: unavailable' Log fallback"
    grep -qF 'never an estimate' "$f" || fail "$s: no 'never an estimate'"
    grep -qF 'rm -f "$CLOCK"' "$f" || fail "$s: the snapshot file is never removed"
done

# Close: the workflow total, once at each end, posted with github.sh issue comment.
c="$root/skills/close/SKILL.md"
for st in merged stashed abandoned; do
    n=$(count close "$CLK run <N> --state $st --comment >\"\$BODY\"")
    [[ $n -eq 1 ]] || fail "close: the $st total run appears $n times, want 1"
    l=$(lines close "$CLK run <N> --state $st --comment >\"\$BODY\"" | head -1)
    if [[ -n $l ]]; then
        grep -qF 'scripts/github.sh" issue comment <N> "$BODY"' < <(sed -n "${l},$((l + 4))p" "$c") || fail "close: the $st total is not posted with issue comment within four lines"
    fi
done
# Each site removes BODY after the post (the merged one is after close-21's paragraph, the others on the post's line).
for st in merged stashed abandoned; do
    l=$(lines close "$CLK run <N> --state $st --comment >\"\$BODY\"" | head -1)
    [[ -n $l ]] && { grep -qF 'rm -f "$BODY"' < <(sed -n "${l},$((l + 12))p" "$c") || fail "close: the $st total never removes BODY after the post"; }
done
[[ $(count close 'github.sh" issue comment <N> "$BODY"') -eq 3 ]] || fail "close: the total is not posted exactly three times"
m=$(lines close "$CLK run <N> --state merged" | head -1)
s15=$(grep -n '^15\. \*\*Record it' "$c" | cut -d: -f1)
s16=$(grep -n '^16\. \*\*Release the lock' "$c" | cut -d: -f1)
[[ -n $m && -n $s15 && -n $s16 && $m -gt $s15 && $m -lt $s16 ]] || fail "close: the merged total is not between step 15 and step 16"
st=$(lines close "$CLK run <N> --state stashed" | head -1)
ab=$(lines close "$CLK run <N> --state abandoned" | head -1)
[[ -n $st && -n $ab ]] && {
    stash=$(grep -n '^\*\*Stash\*\* parks' "$c" | cut -d: -f1)
    un=$(grep -n '^\*\*Closed unmerged\*\*' "$c" | cut -d: -f1)
    [[ $st -gt $stash && $st -lt $un ]] || fail "close: the stash total is not in the stash section"
    [[ $ab -gt $un ]] || fail "close: the abandon total is not in the abandon section"
}
grep -qF 'never stops the close' "$c" || fail "close: no sentence that a failed total never stops the close"
grep -qF 'carries the steps as they now stand' "$c" || fail "close: no sentence for a re-run's new comment"
grep -qF 'the earlier comment stands' "$c" || fail "close: no sentence that the earlier total comment stands"
grep -qF 'recorded only on its own' "$c" || fail "close: the post-merge phase is not said to be only on its own PR comment"
# The total waits until the close's own Log line is on disk: it is called after the dossier is written.
[[ $(grep -c '<!-- rule: close-2[01] -->' "$c") -eq 2 ]] || fail "close: the two new rule markers close-20 and close-21 are not each present"

# Standalone and other skills never name clock.sh.
for d in "$root"/skills/*/; do
    s=$(basename "$d")
    case $s in init | plan | implement | qc | close) continue ;; esac
    if grep -qF 'clock.sh' "$d/SKILL.md"; then fail "$s: names clock.sh, but is not one of the five workflow skills"; fi
done

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
