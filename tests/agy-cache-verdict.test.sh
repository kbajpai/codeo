#!/usr/bin/env bash
# Runs tests/fixtures/agy/cache.sh against a stub agy and checks the verdict it records: never "yes", and
# "no" only when the second run has cached tokens.
#
#   agy-cache-verdict.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

if ! command -v timeout >/dev/null 2>&1; then
    echo "skip: timeout is not installed"
    exit 0
fi

scratch_root=$(mktemp -d)
trap 'rm -rf "$scratch_root"' EXIT

failures=0
case_desc=
assert_eq() {
    if [[ $2 != "$3" ]]; then
        echo "FAIL: $case_desc — $1: want [$2] got [$3]"
        failures=$((failures + 1))
    fi
}

mkdir -p "$scratch_root/bin"
cat >"$scratch_root/bin/agy" <<'STUB'
#!/usr/bin/env bash
if [ "${1:-}" = usage ]; then exit 0; fi
n=$(cat "$STUB_DIR/count" 2>/dev/null || echo 0)
n=$((n + 1))
echo "$n" >"$STUB_DIR/count"
cat "$STUB_DIR/run-$n.json"
STUB
chmod +x "$scratch_root/bin/agy"

run_json() { # input cached output total
    jq -nc --argjson i "$1" --argjson c "$2" --argjson o "$3" --argjson t "$4" \
        '{status:"SUCCESS", usage:{input_tokens:$i, cache_read_tokens:$c, output_tokens:$o, total_tokens:$t}}'
}

run_case() { # name want first(4 numbers) second(4 numbers)
    local name=$1 want=$2 got
    # shellcheck disable=SC2086
    set -- $3 $4
    case_desc=$name
    local d="$scratch_root/$name"
    mkdir -p "$d/fx" "$d/stub" "$d/home"
    cp "$plugin_root/tests/fixtures/agy/cache.sh" "$d/fx/cache.sh"
    run_json "$1" "$2" "$3" "$4" >"$d/stub/run-1.json"
    run_json "$5" "$6" "$7" "$8" >"$d/stub/run-2.json"
    HOME="$d/home" STUB_DIR="$d/stub" PATH="$scratch_root/bin:$PATH" bash "$d/fx/cache.sh" >"$d/out" 2>&1 || true
    got=$(sed -n 's/^input-includes-cache: //p' "$d/fx/cache-result.txt" 2>/dev/null || true)
    assert_eq verdict "$want" "$got"
}

run_case copilot unverified "1000 400 50 1050" "1000 400 50 1050"
run_case cached_first_zero_second unverified "1000 400 50 1050" "1000 0 50 1050"
run_case cache_above_input no "14842 18253 4902 19744" "14842 18253 4902 19744"
run_case total_sums_cache no "1000 400 50 1450" "1000 400 50 1450"
run_case both_zero unverified "1000 0 50 1050" "1000 0 50 1050"

if [[ $failures -gt 0 ]]; then
    echo "$failures failure(s)"
    exit 1
fi
echo "all cases passed"
