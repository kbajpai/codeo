#!/usr/bin/env bash
# Guards that no test file writes a system directory (/usr/bin, /bin, /usr/sbin, /sbin, /usr/local/bin,
# /opt/homebrew/bin) into a PATH, so a host tool never leaks into a test's PATH. Each case is a function
# named in the final cases=( ... ) array; add a case by writing a function and listing it. A line is flagged
# when it mentions PATH and one of those directories stands as a whole PATH element: preceded by = : " or ',
# and followed by : " ', a space or the end of the line. The scan covers tests/*.sh and tests/fixtures/*.sh,
# except tests/fixtures/system-mirror.sh (which builds the mirror) and this file.
#
#   bash tests/system-path.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail

repo_root() { cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd; }
repo=$(repo_root)

failures=0
current=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# system_path_hits <file>: print "<line-number>:<line>" for each line that mentions PATH and holds a system
# directory as a whole PATH element.
system_path_hits() {
    local file=$1 line n=0
    local re="[=:\"']((/usr/local/bin)|(/usr/bin)|(/usr/sbin)|(/opt/homebrew/bin)|(/sbin)|(/bin))([:\"' ]|\$)"
    while IFS= read -r line || [[ -n $line ]]; do
        n=$((n + 1))
        if [[ $line == *PATH* && $line =~ $re ]]; then
            printf '%s:%s\n' "$n" "$line"
        fi
    done <"$file"
}

a_system_directory_in_a_path_is_caught() {
    local f="$scratch/caught.sh" want got
    cat >"$f" <<'LINES'
PATH=/usr/bin:/bin
PATH="$dir/bin:/usr/bin"
PATH="/usr/local/bin:$PATH"
env -i PATH=/bin bash
PATH="$a:/opt/homebrew/bin:$b"
LINES
    got=$(system_path_hits "$f" | cut -d: -f1 | tr '\n' ' ')
    want="1 2 3 4 5 "
    [[ $got == "$want" ]] || fail "expected lines '$want' flagged, got '$got'"
}

a_path_without_a_system_directory_is_not_caught() {
    local f="$scratch/clean.sh" got
    cat >"$f" <<'LINES'
PATH="$dir/bin:$mirror"
#!/usr/bin/env bash
exec /usr/bin/uname "$@"
for d in /usr/bin /bin; do
PATH="$scratch/bin:$PATH"
LINES
    got=$(system_path_hits "$f")
    [[ -z $got ]] || fail "expected no hits, got: $got"
}

no_test_writes_a_system_directory_into_a_path() {
    local f hit
    for f in "$repo"/tests/*.sh "$repo"/tests/fixtures/*.sh; do
        [[ -f $f ]] || continue
        case $f in
            "$repo/tests/fixtures/system-mirror.sh" | "$repo/tests/system-path.test.sh") continue ;;
        esac
        while IFS= read -r hit; do
            [[ -n $hit ]] || continue
            fail "${f#"$repo"/}:$hit"
        done < <(system_path_hits "$f")
    done
}

cases=(
    a_system_directory_in_a_path_is_caught
    a_path_without_a_system_directory_is_not_caught
    no_test_writes_a_system_directory_into_a_path
)
for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
