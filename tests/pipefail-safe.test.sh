#!/usr/bin/env bash
# Pins pipefail safety in the test suite: no test statement pipes a producer into a quiet grep
# (`producer | grep -q …`). Under `set -euo pipefail`, grep -q exits at the first match, the
# producer is killed by SIGPIPE and the pipeline reports failure, so the test passes or fails on
# timing. Write `grep -q … <(producer)` or a here-string instead.
#
#   bash tests/pipefail-safe.test.sh          scan tests/*.test.sh, skipping the pending files
#   bash tests/pipefail-safe.test.sh --all    scan them too
#
# Prints one "FAIL <detail>" line per problem and exits 1; prints "all cases passed" otherwise.
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
self=$(basename "${BASH_SOURCE[0]}")

# Test files not yet fixed. Each fixing task deletes its entries.
pending=(
    cmd-mode.test.sh
    devcontainer.test.sh
    close-skill.test.sh
    role-guard.test.sh
    init-skill.test.sh
    codeo-command.test.sh
    example.test.sh
    install.test.sh
    sync-main.test.sh
)

# pipefail_hits <file>: prints "<line>:<text>" for each non-comment statement whose pipeline ends in
# a quiet grep (-q, a flag cluster containing q, --quiet, --silent), on one line or across a line
# ending in "|" or "| \". The line is the statement's first physical line. Always returns 0.
# Limit: the match is textual, so a quoted "| grep -q" inside a string is flagged too.
pipefail_hits() {
    awk '
        function trim(s) { sub(/^[[:space:]]+/, "", s); return s }
        {
            if (buf == "" && trim($0) ~ /^#/) next
            if (buf == "") { start = NR; first = trim($0); buf = $0 }
            else if (trim($0) ~ /^#/) next
            else buf = buf " " trim($0)
            if (buf ~ /(^|[^|])[|][[:space:]]*\\?[[:space:]]*$/) { sub(/[[:space:]]*\\[[:space:]]*$/, "", buf); next }
            if (buf ~ /(^|[^|])[|][[:space:]]*grep[[:space:]]+(-[^[:space:]]+[[:space:]]+)*(-[A-Za-z]*q[A-Za-z]*|--quiet|--silent)/)
                print start ":" first
            buf = ""
        }
    ' "$1"
}

all=0
[[ "${1:-}" == "--all" ]] && all=1

out=""

# The self-check: the sample below must flag exactly the five statements that pipe into a quiet grep.
sample=$(mktemp)
trap 'rm -f "$sample"' EXIT
cat >"$sample" <<'SAMPLE'
p | grep -q x
p | grep -F -q x
p | grep -qF -- x
p | grep --quiet x
p |
    grep -q x
grep -q x <(p)
grep -q x <<<"$v"
# p | grep -q x
a || grep -q x f
p | grep x
SAMPLE
expected=$'p | grep -q x\np | grep -F -q x\np | grep -qF -- x\np | grep --quiet x\np |'
flagged=$(pipefail_hits "$sample" | sed 's/^[0-9]*://')
if [[ "$flagged" != "$expected" ]]; then
    out+="FAIL self-check: the sample is flagged as:"$'\n'"$flagged"$'\n'
fi

for file in "$repo"/tests/*.test.sh; do
    name=$(basename "$file")
    [[ "$name" == "$self" ]] && continue
    if [[ "$all" -eq 0 ]] && [[ " ${pending[*]} " == *" $name "* ]]; then continue; fi
    while IFS= read -r hit; do
        [[ -n "$hit" ]] || continue
        out+="FAIL pipefail-safe $name:${hit%%:*}: ${hit#*:} — use grep -q … <(producer) or a here-string"$'\n'
    done < <(pipefail_hits "$file")
done

out=$(sed '/^$/d' <<<"$out")
if [[ -n "$out" ]]; then
    echo "$out"
    exit 1
fi
echo "all cases passed"
