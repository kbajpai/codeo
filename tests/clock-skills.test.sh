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
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
failures=0
fail() {
    echo "FAIL: $1"
    failures=$((failures + 1))
}

CLK='bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh"'
# The snapshot file is a literal path each call names itself: shell variables do not survive between Bash calls.
snapf() { printf '%s' "\${TMPDIR:-/tmp}/codeo-clock-<N>-$1.json"; }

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

    P=$(snapf "$s")
    n=$(count "$s" "$CLK snap $s >\"$P\"")
    [[ $n -eq $want ]] || fail "$s: snapshot command for $s appears $n times, want $want"
    [[ $(count "$s" 'CLOCK') -eq 0 ]] || fail "$s: still uses a \$CLOCK variable, which does not survive between Bash calls"

    # The log call follows usage.sh's output on the Log line: a clock.sh log call within three lines
    # after a usage.sh call, once per place.
    nl=$(count "$s" "$CLK log \"$P\"")
    [[ $nl -eq $want ]] || fail "$s: clock.sh log appears $nl times, want $want"
    ok=0
    while read -r l; do
        [[ -n $l ]] || continue
        grep -qF "scripts/usage.sh\" $s" < <(sed -n "$((l - 6)),${l}p" "$f") && ok=$((ok + 1))
    done < <(lines "$s" "$CLK log \"$P\"")
    [[ $ok -eq $want ]] || fail "$s: only $ok of $want clock.sh log calls sit within six lines after usage.sh"

    # The table is printed once, immediately above a closing block.
    [[ $(count "$s" "$CLK table \"$P\"") -eq 1 ]] || fail "$s: clock.sh table is not named exactly once"
    t=$(lines "$s" "$CLK table \"$P\"" | head -1)
    if [[ -n $t ]]; then
        grep -qiF 'closing block' < <(sed -n "${t},$((t + 4))p" "$f") || fail "$s: no closing block within four lines below the table call"
        grep -qiF 'immediately above' < <(sed -n "$((t - 3)),$((t + 4))p" "$f") || fail "$s: the table is not said to go immediately above the closing block"
    fi

    # The table is empty unless clock.chat is step, and an invalid clock.* value is shown in its place.
    grep -qF 'empty unless `clock.chat` is `step`' "$f" || fail "$s: the table step does not say the output is empty unless clock.chat is step"
    grep -qF 'an invalid `clock.*` value is shown there' "$f" || fail "$s: the table step does not say an invalid clock.* value is shown"

    # The tables go in the assistant's own message text.
    grep -qF "own message text" "$f" || fail "$s: the tables are not said to be printed in the assistant's own message text"

    # The failure wording, and the cleanup.
    grep -qF 'clock: unavailable — <' "$f" || fail "$s: no 'clock: unavailable — <line>' fallback"
    grep -qF ' · time: unavailable' "$f" || fail "$s: no ' · time: unavailable' Log fallback"
    grep -qF 'never an estimate' "$f" || fail "$s: no 'never an estimate'"
    grep -qF "rm -f \"$P\"" "$f" || fail "$s: the snapshot file is never removed"
done

# Close: the workflow total, once at each end, posted with github.sh issue comment.
c="$root/skills/close/SKILL.md"
for st in merged stashed abandoned; do
    n=$(count close "$CLK run <N> --state $st --comment >\"\$BODY\" && ")
    [[ $n -eq 1 ]] || fail "close: the $st total run appears $n times, want 1"
    l=$(lines close "$CLK run <N> --state $st --comment >\"\$BODY\" && " | head -1)
    if [[ -n $l ]]; then
        # Body built and posted in the one command, and removed at its end.
        grep -qF 'BODY=$(mktemp) && ' < <(grep -F "$CLK run <N> --state $st" "$c") || fail "close: the $st total does not build BODY in the same command"
        grep -qF 'if [[ -s "$BODY" ]]; then bash "${CLAUDE_PLUGIN_ROOT}/scripts/github.sh" issue comment <N> "$BODY"; fi; rm -f "$BODY"' < <(grep -F "$CLK run <N> --state $st" "$c") || fail "close: the $st total does not post (only when not empty) and remove BODY in the same command"
        # The chat print: once per end, in that end's region, in the assistant's own message text.
        [[ $(count close "$CLK run <N> --state $st --chat") -eq 1 ]] || fail "close: the $st chat summary run does not appear exactly once"
        cl=$(lines close "$CLK run <N> --state $st --chat" | head -1)
        [[ -n $cl ]] && { grep -qF 'own message text' < <(sed -n "${cl},$((cl + 3))p" "$c") || fail "close: the $st chat summary is not said to go in the own message text"; }
    fi
done
# BODY is never used on a line of its own command: every line naming it also builds it.
stray=$(grep -F '$BODY' "$c" > /dev/null && grep -vF 'BODY=$(mktemp) && ' <(grep -F '$BODY' "$c") || true)
[[ -z $stray ]] || fail "close: BODY is used in a command that does not build it"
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
cm=$(lines close "$CLK run <N> --state merged --chat" | head -1)
[[ -n $cm && $cm -gt $s15 && $cm -lt $s16 ]] || fail "close: the merged chat summary is not between step 15 and step 16"
cs=$(lines close "$CLK run <N> --state stashed --chat" | head -1)
ca=$(lines close "$CLK run <N> --state abandoned --chat" | head -1)
[[ -n $cs && -n $ca && -n ${stash:-} && -n ${un:-} ]] && {
    [[ $cs -gt $stash && $cs -lt $un ]] || fail "close: the stash chat summary is not in the stash section"
    [[ $ca -gt $un ]] || fail "close: the abandon chat summary is not in the abandon section"
}
grep -qiF 'a skipped post under `clock.comment: off` is not a failure' "$c" || fail "close: no sentence that a skipped post under clock.comment: off is not a failure"
grep -qF 'the workflow summary is printed immediately above the closing block, after the step table' "$c" || fail "close: no sentence placing the workflow summary above the closing block"
grep -qF 'never stops the close' "$c" || fail "close: no sentence that a failed total never stops the close"
grep -qF 'carries the steps as they now stand' "$c" || fail "close: no sentence for a re-run's new comment"
grep -qF 'the earlier comment stands' "$c" || fail "close: no sentence that the earlier total comment stands"
grep -qF 'recorded only on its own' "$c" || fail "close: the post-merge phase is not said to be only on its own PR comment"
# The total waits until the close's own Log line is on disk: it is called after the dossier is written.
[[ $(grep -cE '<!-- rule: close-(19|20) -->' "$c") -eq 2 ]] || fail "close: the two new rule markers close-19 and close-20 are not each present"

# Exits without a clock: each skill names its own at the table step, and the docs list the same ones.
clockdoc="$root/docs/clock.md"
exits_for() {
    case $1 in
        init) echo "a stop that writes no Log line" ;;
        plan | implement | qc | close) echo "a role-guard or lock stop" ;;
    esac
}
docphrase_for() {
    case $1 in
        init) echo "a stop that writes no Log line" ;;
        plan | implement | qc | close) echo "a role-guard or lock stop" ;;
    esac
}
for s in init plan implement qc close; do
    f="$root/skills/$s/SKILL.md"
    grep -qF 'Exits that write no time part and print no tables, and take no snapshot:' "$f" || fail "$s: no sentence naming its exits without a clock"
    IFS='|' read -ra sk <<<"$(exits_for "$s")"
    for e in "${sk[@]}"; do grep -qF -- "$e" "$f" || fail "$s: the exit '$e' is not named in the skill"; done
    IFS='|' read -ra dk <<<"$(docphrase_for "$s")"
    bullet=$(grep -F -- "- \`/codeo:$s\`:" "$clockdoc" || true)
    [[ -n $bullet ]] || fail "docs/clock.md: no bullet for /codeo:$s under Exits without a clock"
    for e in "${dk[@]}"; do grep -qF -- "$e" <<<"$bullet" || fail "docs/clock.md: the $s bullet does not name '$e'"; done
done
# Every stop that writes a Log line is clocked, and each skill says so in its table step.
grep -qF 'question stop, overlap stop and step-9 stop write the Log line as at step 11' "$root/skills/qc/SKILL.md" || fail "qc: its clocked stops are not named"
grep -qF 'question stop and overlap stop write the Log line as at step 6' "$root/skills/close/SKILL.md" || fail "close: its clocked stops are not named"
grep -qF "Its question stop (step 4, or step 8's shell question) writes the Log line as at step 10 sub-step 4, with the time part, and prints the compact table only when \`clock.chat\` is \`step\`" "$root/skills/plan/SKILL.md" || fail "plan: its question stop is not said to be clocked"
grep -qF 'Its question stop writes the Log line as at step 8, with the time part, and prints the compact table only when `clock.chat` is `step`' "$root/skills/implement/SKILL.md" || fail "implement: its question stop is not said to be clocked"
grep -qF 'A resume writes its Log line with the time part (step 6, sub-step 3) and prints the compact table only when `clock.chat` is `step`' "$root/skills/init/SKILL.md" || fail "init: its resume is not said to be clocked"
# The question stops write the Log line, with the time part, at the stop itself.
for s in plan implement; do
    f="$root/skills/$s/SKILL.md"
    q=$(grep -n 'Q<first>-Q<last> raised' "$f" | head -1 | cut -d: -f1)
    [[ -n $q ]] || { fail "$s: no question-stop subject"; continue; }
    grep -qF 'its time part' < <(sed -n "${q},$((q + 8))p" "$f") || fail "$s: the question stop does not write the time part"
    grep -qF 'right before writing' < <(sed -n "${q},$((q + 8))p" "$f") || fail "$s: the question stop does not take its snapshot before the Log line"
done
r=$(grep -n 'snapshot right before writing that line and append `clock.sh log`' "$root/skills/init/SKILL.md" | head -1 | cut -d: -f1)
[[ -n $r ]] || fail "init: the resume's Log line does not take the snapshot and the time part"
# Time before an exit's Log line is a measured one: no skill still lists a question stop, a resume or an agy line as an exit without a clock.
for s in init plan implement; do
    ! grep -qF 'a question stop and a role-guard' "$root/skills/$s/SKILL.md" || fail "$s: still lists a question stop as an exit without a clock"
done
! grep -qF 'a resume (its Log line carries the cost part only)' "$root/skills/init/SKILL.md" || fail "init: still lists a resume as an exit without a clock"
grep -qF "Every other stop that writes a Log line is clocked" "$clockdoc" || fail "docs/clock.md: the clocked stops are not said to be off the list"
grep -qF "The snapshot ends right before the Log line" "$clockdoc" || fail "docs/clock.md: Limits does not say the snapshot ends before the Log line"
grep -qF "The time of an exit without a clock is lost" "$clockdoc" || fail "docs/clock.md: no plain statement that the time of such an exit is lost"
! grep -qF "are not lost" "$clockdoc" || fail "docs/clock.md: still says the buckets of such an exit are not lost"

# The snapshot's <N>: init takes it from its argument (the lock comes later), plan with no issue has none.
grep -qF "the issue number from this skill's own argument" "$root/skills/init/SKILL.md" || fail "init: <N> is not said to come from the argument"
! grep -qF 'the issue number the lock names' "$root/skills/init/SKILL.md" || fail "init: still takes <N> from a lock that does not exist yet"
grep -qF 'codeo-clock-plan.json' "$root/skills/plan/SKILL.md" || fail "plan: no fixed snapshot name for a plan with no issue"
for s in implement qc close; do
    grep -qF 'the issue number the lock names' "$root/skills/$s/SKILL.md" || fail "$s: <N> is not said to come from the lock"
done

# Standalone and other skills never name clock.sh.
for d in "$root"/skills/*/; do
    s=$(basename "$d")
    case $s in init | plan | implement | qc | close) continue ;; esac
    if grep -qF 'clock.sh' "$d/SKILL.md"; then fail "$s: names clock.sh, but is not one of the five workflow skills"; fi
done

# One snapshot rule: a stop that writes no Log line takes no snapshot, so no skill says an exit without a Log line takes one.
for s in init plan implement qc close; do
    if grep -qF 'an exit that wrote no Log line takes a snapshot' < <(tr '\n' ' ' <"$root/skills/$s/SKILL.md" | tr -s ' '); then
        fail "$s: says an exit that wrote no Log line takes a snapshot, which contradicts its list of exits with no snapshot"
    fi
done
if grep -qF 'Only the stops that do no work' "$root/docs/clock.md"; then
    fail "docs/clock.md: still says only the stops that do no work are without a clock"
fi

# The settings section of the clock page, and the pages that point at it.
grep -qF '## The settings' "$clockdoc" || fail "docs/clock.md: no 'The settings' section"
grep -qF '| [The settings](#the-settings) |' "$clockdoc" || fail "docs/clock.md: Contents has no row for The settings"
grep -qF 'clock.comment: "off"' "$clockdoc" || fail "docs/clock.md: does not say what clock.comment: \"off\" does"
grep -qF 'compare' <(grep -F -A3 'clock.comment: "off"' "$clockdoc") || fail "docs/clock.md: clock.comment off is not tied to compare"
grep -qF -- '--file' <(grep -F -A3 'clock.comment: "off"' "$clockdoc") || fail "docs/clock.md: clock.comment off is not tied to compare without --file"
grep -qF 'Tokens by model' "$clockdoc" || fail "docs/clock.md: no Tokens by model block"
grep -qF -- '--force' "$clockdoc" || fail "docs/clock.md: --force is not documented"
grep -qF 'clock.chat' "$root/docs/handoff.md" || fail "docs/handoff.md: the clock tables bullet does not name clock.chat"
grep -qF 'clock.chat' "$root/docs/first-workflow.md" || fail "docs/first-workflow.md: the clock sentence does not name clock.chat"

# docs/skills.md: the clock clauses follow clock.chat and clock.comment (#463).
skillsdoc="$root/docs/skills.md"
grep -qF 'and the time and token tables are printed above its closing block' "$skillsdoc" && fail "docs/skills.md: a step bullet still says the time and token tables are printed"
grep -qF 'the clock tables are printed above its closing block on every exit' "$skillsdoc" && fail "docs/skills.md: close still prints the clock tables on every exit"
[[ $(grep -cF 'and, only when [`clock.chat`](clock.md#the-settings) is `step`, the compact clock table is printed above its closing block, not written to a file' "$skillsdoc") -eq 4 ]] || fail "docs/skills.md: init, plan, implement and qc bullets do not all say the compact table prints only when clock.chat is step"
grep -qF 'the compact clock table is printed above its closing block when [`clock.chat`](clock.md#the-settings) is `step`' "$skillsdoc" || fail "docs/skills.md: close bullet does not tie the compact table to clock.chat step"
grep -qF 'it prints the workflow summary unless `clock.chat` is `off` and posts [the workflow total](clock.md#the-workflow-total) as one comment on the issue unless `clock.comment` is `off`' "$skillsdoc" || fail "docs/skills.md: close bullet does not gate the summary and the post on clock.chat and clock.comment"

# The remaining wording follows clock.chat and clock.comment (#463).
bench=$(grep -F '4. End the workflow without a merge' "$root/docs/benchmark-issue.md")
for w in 'only while `clock.comment` is `summary`' '--comment --force'; do
    grep -qF -- "$w" <<<"$bench" || fail "docs/benchmark-issue.md: step 4 does not hold: $w"
done
benchsec=$(grep -F 'is a fixed, throwaway task' "$clockdoc")
for w in 'only while `clock.comment` is `summary`' '--comment --force'; do
    grep -qF -- "$w" <<<"$benchsec" || fail "docs/clock.md: the benchmark section does not hold: $w"
done
grep -qF 'unless `clock.chat` is `off`' "$root/docs/first-workflow.md" || fail "docs/first-workflow.md: close's summary is not tied to clock.chat off"
cfgrow=$(grep -F '| `clock.comment` |' "$root/docs/configuration.md")
grep -qF 'clock.sh: clock.comment must be off or summary' <<<"$cfgrow" || fail "docs/configuration.md: the clock.comment row does not quote its error"
for s in init plan implement qc close; do
    flat=$(tr '\n' ' ' <"$root/skills/$s/SKILL.md" | tr -s ' ')
    grep -qF 'the compact table' <<<"$flat" && grep -qF 'only when `clock.chat` is `step`' <<<"$flat" || fail "$s: the question-stop sentence does not gate the compact table on clock.chat step"
    grep -qE 'and (prints|print) the tables\.|the tables are printed \(step' <<<"$flat" && fail "$s: a stop sentence still prints the tables without the gate"
done

# docs/handoff.md: the clock bullet honours clock.chat off (#463).
hclock=$(grep -F 'The clock tables go above the rule.' "$root/docs/handoff.md")
grep -qF 'also prints the workflow summary there at its three ends, unless `clock.chat` is `off`' <<<"$hclock" || fail "docs/handoff.md: the clock bullet does not say the workflow summary is unless clock.chat is off"

# docs/skills-inventory.md: rule close-19 follows clock.comment and clock.chat (#463).
c19=$(grep -F -- '- [close-19] ' "$root/docs/skills-inventory.md")
for want in 'clock.sh run <N> --comment' 'only when the body is not empty' '`clock.comment` is `off`' 'clock.sh run <N> --chat' '`clock.chat` is `off`'; do
    grep -qF -- "$want" <<<"$c19" || fail "skills-inventory close-19: missing '$want'"
done

# docs/clock.md: the table gate and the empty config; the changelog notes the stricter arguments (#463).
grep -qF 'print nothing when their key says off' "$clockdoc" && fail "docs/clock.md: still says all three print nothing when their key says off"
grep -qF '`clock.sh table` prints only when `clock.chat` is `step`' "$clockdoc" || fail "docs/clock.md: does not say table prints only when clock.chat is step"
cfgline=$(grep -F 'An empty' "$clockdoc" || true)
grep -qF 'the defaults' <<<"$cfgline" || fail "docs/clock.md: the settings section does not say an empty config is the defaults"
if [[ -f "$root/changelog.d/463.md" ]]; then
    grep -qF 'extra argument' "$root/changelog.d/463.md" || fail "changelog.d/463.md: does not note the extra-argument usage error"
else
    # A release commit has assembled the fragment away; its bullet is in CHANGELOG.md.
    grep -qF 'extra argument' "$root/CHANGELOG.md" || fail "neither changelog.d/463.md nor CHANGELOG.md notes the extra-argument usage error"
fi

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
