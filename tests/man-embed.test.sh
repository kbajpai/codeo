#!/usr/bin/env bash
# Guards tools/man-embed.sh, which embeds the codeo(1) man page (templates/containers/.devcontainer/codeo.1, without its
# stamp line) in the codeo template between the `# man-page: begin` and `# man-page: end` markers. Every case builds a
# scratch root under mktemp -d; the real templates are never touched.
#
#   bash tests/man-embed.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tool="$repo/tools/man-embed.sh"
case_name=""
failed=0
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

fail() { echo "FAIL $case_name: $1"; failed=1; }

# make_root: a scratch root with a codeo fixture around an empty marked block and a small page; prints its path.
make_root() {
    local r
    r=$(mktemp -d "$scratch/root.XXXXXX")
    mkdir -p "$r/templates/containers/.devcontainer"
    printf '%s\n' '#!/usr/bin/env bash' '# man-page: begin' '# man-page: end' 'echo done' >"$r/templates/containers/.devcontainer/codeo"
    printf '%s\n' '.\" codeo-template: 7' '.TH CODEO 1' '.SH NAME' 'codeo \- a \fBtest\fR page' "it's \$HOME and \`ticks\`" >"$r/templates/containers/.devcontainer/codeo.1"
    printf '%s\n' "$r"
}

case_write_embeds_the_page_without_its_stamp() {
    local r f p
    r=$(make_root); f="$r/templates/containers/.devcontainer/codeo"; p="$r/templates/containers/.devcontainer/codeo.1"
    bash "$tool" "$r" || { fail "exit $?, want 0"; return; }
    diff <(awk '/^    cat <<.CODEO_MAN_PAGE.$/ {on=1; next} /^CODEO_MAN_PAGE$/ {on=0} on' "$f") <(tail -n +2 "$p") >/dev/null \
        || fail "embedded body differs from the page minus its stamp line"
    ! grep -q 'codeo-template' "$f" || fail "stamp text appears in codeo"
    diff <(awk '/^# man-page: begin/ {skip=1} !skip {print} /^# man-page: end$/ {skip=0}' "$f") \
         <(printf '%s\n' '#!/usr/bin/env bash' 'echo done') >/dev/null || fail "lines outside the markers changed"
}

case_check_is_green_after_write_and_red_after_a_page_edit() {
    local r f p before err
    r=$(make_root); f="$r/templates/containers/.devcontainer/codeo"; p="$r/templates/containers/.devcontainer/codeo.1"
    bash "$tool" "$r"
    bash "$tool" --check "$r" || fail "--check exit $? after a write, want 0"
    echo '.PP more' >>"$p"
    before=$(cksum <"$f")
    err=$(bash "$tool" --check "$r" 2>&1 >/dev/null) && fail "--check exit 0 after a page edit, want 1"
    [[ $err == *"run: bash tools/man-embed.sh"* ]] || fail "stderr lacks the fix command: $err"
    [[ $(cksum <"$f") == "$before" ]] || fail "--check changed the file"
}

case_write_is_idempotent() {
    local r f a b
    r=$(make_root); f="$r/templates/containers/.devcontainer/codeo"
    bash "$tool" "$r"; a=$(cksum <"$f")
    bash "$tool" "$r"; b=$(cksum <"$f")
    [[ $a == "$b" ]] || fail "second write changed the file"
}

case_missing_or_doubled_markers_are_refused() {
    local r f before rc
    r=$(make_root); f="$r/templates/containers/.devcontainer/codeo"
    printf '%s\n' '#!/usr/bin/env bash' 'echo done' >"$f"; before=$(cksum <"$f")
    rc=0; bash "$tool" "$r" 2>/dev/null || rc=$?
    [[ $rc == 1 ]] || fail "no markers: exit $rc, want 1"
    [[ $(cksum <"$f") == "$before" ]] || fail "no markers: file changed"
    printf '%s\n' '# man-page: begin' '# man-page: end' 'x' '# man-page: begin' '# man-page: end' >"$f"; before=$(cksum <"$f")
    rc=0; bash "$tool" "$r" 2>/dev/null || rc=$?
    [[ $rc == 1 ]] || fail "two pairs: exit $rc, want 1"
    [[ $(cksum <"$f") == "$before" ]] || fail "two pairs: file changed"
}

case_terminator_line_in_the_page_is_refused() {
    local r f before rc
    r=$(make_root); f="$r/templates/containers/.devcontainer/codeo"
    echo 'CODEO_MAN_PAGE' >>"$r/templates/containers/.devcontainer/codeo.1"; before=$(cksum <"$f")
    rc=0; bash "$tool" "$r" 2>/dev/null || rc=$?
    [[ $rc == 1 ]] || fail "exit $rc, want 1"
    [[ $(cksum <"$f") == "$before" ]] || fail "file changed"
}

case_usage_errors() {
    local r rc
    r=$(make_root)
    rc=0; bash "$tool" --bogus "$r" 2>/dev/null || rc=$?
    [[ $rc == 2 ]] || fail "unknown flag: exit $rc, want 2"
    rc=0; bash "$tool" "$r" "$r" 2>/dev/null || rc=$?
    [[ $rc == 2 ]] || fail "two roots: exit $rc, want 2"
}

case_repo_is_in_sync() {
    local out rc=0
    out=$(bash "$tool" --check 2>&1) || rc=$?
    [[ $rc == 0 ]] || fail "exit $rc: $out"
}

for case_name in $(declare -F | awk '$3 ~ /^case_/ {print $3}'); do
    "$case_name"
done
case_name=""
((failed == 0)) || exit 1
echo "all cases passed"
