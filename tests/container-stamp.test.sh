#!/usr/bin/env bash
# Exercises lib/container-stamp.sh: codeo_template_stamp (the revision stamp in the first three lines),
# codeo_template_body / codeo_template_body_hash (the file without its stamp line) and codeo_template_class
# (how a project's copy compares with the plugin's template).
#
#   container-stamp.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
lib="$plugin_root/lib/container-stamp.sh"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

failures=()
check() { # name expected actual
    if [[ "$2" != "$3" ]]; then failures+=("$1: expected [$2] got [$3]"); fi
}

# shellcheck source=../lib/container-stamp.sh
source "$lib"

f() { printf '%s' "$2" > "$scratch/$1"; echo "$scratch/$1"; }

# codeo_template_stamp
stamp() { local out rc=0; out=$(codeo_template_stamp "$1") || rc=$?; echo "$out|$rc"; }
check "stamp line 2" "7|0" "$(stamp "$(f a $'FROM x\n# codeo-template: 7\nRUN y\n')")"
check "stamp man line 1" "7|0" "$(stamp "$(f b $'.\\" codeo-template: 7\n.TH x\n')")"
check "stamp crlf" "7|0" "$(stamp "$(f c $'FROM x\r\n# codeo-template: 7\r\nRUN y\r\n')")"
check "stamp none" "|1" "$(stamp "$(f d $'FROM x\nRUN y\n')")"
check "stamp not a number" "|1" "$(stamp "$(f e $'FROM x\n# codeo-template: x\n')")"
check "stamp trailing text" "|1" "$(stamp "$(f g $'FROM x\n# codeo-template: 7 extra\n')")"
check "stamp line 4" "|1" "$(stamp "$(f h $'a\nb\nc\n# codeo-template: 7\n')")"
check "stamp line 3" "7|0" "$(stamp "$(f h3 $'a\nb\n# codeo-template: 7\n')")"
check "stamp absent file" "|1" "$(stamp "$scratch/nope")"
check "stamp 9 digits" "123456789|0" "$(stamp "$(f n9 $'a\n# codeo-template: 123456789\n')")"
check "stamp 10 digits" "|1" "$(stamp "$(f n10 $'a\n# codeo-template: 1234567890\n')")"
check "stamp 20 digits" "|1" "$(stamp "$(f n20 $'a\n# codeo-template: 99999999999999999999\n')")"

# codeo_template_body_hash
h() { codeo_template_body_hash "$1"; }
check "hash ignores stamp number" "$(h "$(f p1 $'FROM x\n# codeo-template: 1\nRUN y\n')")" "$(h "$(f p2 $'FROM x\n# codeo-template: 22\nRUN y\n')")"
check "hash ignores crlf stamp number" "$(h "$(f q1 $'FROM x\r\n# codeo-template: 1\r\nRUN y\r\n')")" "$(h "$(f q2 $'FROM x\r\n# codeo-template: 9\r\nRUN y\r\n')")"
if [[ $(h "$scratch/p1") == $(h "$(f p3 $'FROM x\n# codeo-template: 1\nRUN z\n')") ]]; then failures+=("hash differs on other byte: equal"); fi
check "body drops stamp crlf" "FROM x|RUN y" "$(codeo_template_body "$scratch/q1" | tr -d '\r' | paste -sd'|')"

# codeo_template_class <rendered> <dest>
cls() { codeo_template_class "$1" "$2"; }
t2=$(f t2 $'FROM x\n# codeo-template: 2\nRUN y\n')
check "class missing" "missing" "$(cls "$t2" "$scratch/absent")"
check "class ok" "ok" "$(cls "$t2" "$(f d_ok $'FROM x\n# codeo-template: 2\nRUN y\n')")"
check "class older unstamped" "older" "$(cls "$t2" "$(f d_un $'FROM x\nRUN y\n')")"
check "class older 1 vs 2" "older" "$(cls "$t2" "$(f d_1 $'FROM x\n# codeo-template: 1\nRUN y\n')")"
check "class newer 3 vs 2" "newer" "$(cls "$t2" "$(f d_3 $'FROM x\n# codeo-template: 3\nRUN y\n')")"
check "class edited equal stamps" "edited" "$(cls "$t2" "$(f d_ed $'FROM x\n# codeo-template: 2\nRUN z\n')")"
check "class edited template unstamped" "edited" "$(cls "$(f t_un $'FROM x\nRUN y\n')" "$(f d_any $'FROM x\n# codeo-template: 1\nRUN y\n')")"
check "class leading zeros not octal" "newer" "$(cls "$(f t8 $'# codeo-template: 8\nx\n')" "$(f d09 $'# codeo-template: 09\ny\n')")"
check "class leading zeros equal" "edited" "$(cls "$(f t7 $'# codeo-template: 7\nx\n')" "$(f d007 $'# codeo-template: 007\ny\n')")"
check "hash keeps an overlong stamp line" "no" "$([[ $(h "$(f o1 $'FROM x\n# codeo-template: 99999999999999999999\nRUN y\n')") == $(h "$(f o2 $'FROM x\nRUN y\n')") ]] && echo yes || echo no)"
check "class 20-digit dest is older" "older" "$(cls "$t2" "$(f d_20 $'FROM x\n# codeo-template: 99999999999999999999\nRUN y\n')")"
check "class 20-digit template is edited" "edited" "$(cls "$(f t_20 $'FROM x\n# codeo-template: 99999999999999999999\nRUN y\n')" "$(f d_o $'FROM x\n# codeo-template: 1\nRUN y\n')")"

# no shipped sed uses \| (GNU-only basic-regex alternation) without -E or -r: BSD sed reads it literally
bre_alt=$(cd "$plugin_root" && { grep -rnE '\bsed\b' scripts lib hooks .devcontainer/scripts 2>/dev/null || true; } \
    | { grep -F '\|' || true; } | { grep -vE 'sed( +-[a-zA-Z]+)* +-[a-zA-Z]*[Er]' || true; } | cut -d: -f1,2)
check "no sed basic-regex alternation" "" "$bre_alt"

if ((${#failures[@]})); then
    printf 'FAIL %s\n' "${failures[@]}" >&2
    exit 1
fi
echo "all cases passed"
