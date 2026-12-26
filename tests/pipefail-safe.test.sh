#!/usr/bin/env bash
# Pins pipefail safety in the test suite: no test statement pipes a producer into a quiet grep, an awk with exit or a sed with q
# (`producer | grep -q …`). Under `set -euo pipefail`, grep -q exits at the first match, the
# producer is killed by SIGPIPE and the pipeline reports failure, so the test passes or fails on
# timing. Write `grep -q … <(producer)` or a here-string instead.
#
#   bash tests/pipefail-safe.test.sh          scan every tests/*.test.sh except this file, and the sourced libraries tests/fixtures/*-lib.sh
#
# Prints one "FAIL <detail>" line per problem and exits 1; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
self=$(basename "${BASH_SOURCE[0]}")

# pipefail_hits <file>: prints "<line>:<text>" for each statement whose pipeline ends in a quiet grep
# (-q, a flag cluster containing q, --quiet, --silent), an awk with exit outside END, or a sed with a q command, on one line or across a line ending in "|".
# <line> is the statement's first physical line. It runs fixtures/pipefail-safe/hits.awk with
# only=hard. Quoted strings and comments are blanked before the test.
# Limits: `|&`, `| command grep -q`, `| sudo grep -q` and `xargs`/`egrep`/`fgrep` consumers are missed;
# `grep -e -q x` is flagged although -q is the pattern; lines inside a multi-line quoted string or a heredoc
# body are read as code, so they can be flagged; an unmatched quote hides a later consumer, and an awk or sed program that spans several lines is not read. Consumers that exit
# early without -q (`head`, `grep -m`) are not covered.
# `awk -f`/`sed -f` programs are not read; a quoted string with the text `exit` anywhere outside a one-level `END {
# … }` block flags an `awk` consumer, as a word, in an identifier or in a `/regex/` (`awk '{ n_exit++ }'` and `awk '/exited/'` are flagged) (`BEGIN { exit }` and `-v x=exit` included); `sed` with a delimiter other than
# `/` in `s` or `y` is read as code; the text of a sed `a`, `i` or `c` command is left out of the `q` test; a `}` nested inside an `END` block can leave an `exit` visible.
# Awk string literals are blanked before `exit` and `END` are looked for; sed `s` and `y` are read only at a command start (after `;`, `{`, `}`, `!`, an address or the start), then `/…/` addresses are removed; a `)` after `3q` closes a command substitution.
# A double-quoted `$(…)` is read as a statement of its own up to its matching `)`, so a pipe inside it is checked; backtick substitutions and `$((…))` are not read.
pipefail_hits() {
    awk -v only=hard -f "$repo/tests/fixtures/pipefail-safe/hits.awk" "$1"
}

out=""

# The self-check: the sample below must flag exactly the twenty-one statements that pipe into a quiet grep, an awk with exit or a sed with q.
sample=$(mktemp)
trap 'rm -f "$sample"' EXIT
cat >"$sample" <<'SAMPLE'
p | grep -q x
p | grep -F -q x
p | grep -qF -- x
p | grep --quiet x
p | grep "$(f)" -q
p |
    grep -q x
grep -q x <(p)
grep -q x <<<"$v"
# p | grep -q x
a || grep -q x f
p | grep x
echo 'a | grep -q b'
echo "a | grep -q b"
x=1 # a | grep -q b
p | head -1
p | grep -m1 x
p | awk '{ exit }'
p | awk -F: '$1=="x" {print; exit}'
p | awk -v APPEND=1 'APPEND { print; exit }'
p | sed -n 3q
v=$(p | sed -n 3q)
p | sed '/x/q'
p | sed -n '/x/{p;q}'
p | sed '/s/q; /x/p'
p |
    awk '{ exit }'
p | awk '$0 == "END {" { print; exit }'
p | awk 'END { exit !f }'
p | awk 'END { print "}"; exit }'
assert_eq a b "$(p | awk '/x/ { print; exit }')"
[[ "$(p | sed 3q)" == x ]]
echo "$(p | awk '{ exit }')" > out
p | awk "{ print \"$(echo 1)\" ; exit }"
echo "$(echo "$(p | awk '{print ")"}')")" | awk '{ exit }'
echo "$(p | awk '{ print }')"
echo "$(p | grep -c x) | grep -q y"
echo "$((1 | 2))"
echo "$(echo "$(p | sed -n 1p)")"
p | awk '/a|b/ { print }'
p | sed 's/q/x/'
p | sed 'y/q/x/'
p | sed -n '/q/p'
p | sed -n '/s/p;s/a/q/'
p | sed 'a q'
p | sed '1i q'
p | sed '$a q'
p | sed '/x/c q'
awk '{ exit }' file
SAMPLE
expected=$'p | grep -q x\np | grep -F -q x\np | grep -qF -- x\np | grep --quiet x\np | grep "$(f)" -q\np |\np | awk \'{ exit }\'\np | awk -F: \'$1=="x" {print; exit}\'\np | awk -v APPEND=1 \'APPEND { print; exit }\'\np | sed -n 3q\nv=$(p | sed -n 3q)\np | sed \'/x/q\'\np | sed -n \'/x/{p;q}\'\np | sed \'/s/q; /x/p\'\np |\np | awk \'$0 == "END {" { print; exit }\'\nassert_eq a b "$(p | awk \'/x/ { print; exit }\')"\n[[ "$(p | sed 3q)" == x ]]\necho "$(p | awk \'{ exit }\')" > out\np | awk "{ print \\"$(echo 1)\\" ; exit }"\necho "$(echo "$(p | awk \'{print ")"}\')")" | awk \'{ exit }\''
flagged=$(pipefail_hits "$sample" | sed 's/^[0-9]*://')
if [[ "$flagged" != "$expected" ]]; then
    out+="FAIL self-check: the sample is flagged as:"$'\n'"$flagged"$'\n'
fi

for pair in flagged.sh:17 clean.sh:0; do
    fx=${pair%%:*}
    want=${pair##*:}
    got=$(pipefail_hits "$repo/tests/fixtures/pipefail-safe/$fx" | wc -l | tr -d ' ')
    [[ "$got" == "$want" ]] || out+="FAIL fixture $fx: $got statements under only=hard, expected $want"$'\n'
done

for file in "$repo"/tests/*.test.sh "$repo"/tests/fixtures/*-lib.sh; do
    name=$(basename "$file")
    [[ "$name" == "$self" ]] && continue
    while IFS= read -r hit; do
        [[ -n "$hit" ]] || continue
        out+="FAIL pipefail-safe $name:${hit%%:*}: ${hit#*:} — stop the early-exiting reader: read the file directly, use <(producer) or a here-string, or let it read to the end"$'\n'
    done < <(pipefail_hits "$file")
done

out=$(sed '/^$/d' <<<"$out")
if [[ -n "$out" ]]; then
    echo "$out"
    exit 1
fi
echo "all cases passed"
