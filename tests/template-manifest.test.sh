#!/usr/bin/env bash
# Checks the stamps on the plugin's managed container sources against templates/containers.manifest: each managed source
# carries exactly one stamp line in its first three lines, the manifest has a "<revision> <hash> <path>" line for it with
# the stamp's revision and the body's hash, and no manifest line names a file that is not managed. A failure means a
# source changed without being stamped.
#
#   template-manifest.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
manifest="$plugin_root/templates/containers.manifest"
# shellcheck source=../lib/container-stamp.sh
source "$plugin_root/lib/container-stamp.sh"

failures=()
hint="run: bash scripts/containers.sh --stamp"
bad() { failures+=("$1: $2; $hint"); }

[[ -f $manifest ]] || { echo "FAIL: templates/containers.manifest is missing; $hint" >&2; exit 1; }

managed=()
while IFS= read -r -d '' src; do
    rel=$(codeo_template_rel "$plugin_root" "$src")
    managed+=("$rel")
    n=$(head -n 3 "$src" | grep -cE '^(# |\.\\" )codeo-template: ' || true)
    [[ $n == 1 ]] || { bad "$rel" "has $n stamp lines in its first three lines, want 1"; continue; }
    stamp=$(codeo_template_stamp "$src") || { bad "$rel" "has a malformed stamp"; continue; }
    entry=$(grep -E " $(printf '%s' "$rel" | sed 's/[.[\*^$/]/\\&/g')\$" "$manifest" || true)
    [[ -n $entry && $(printf '%s\n' "$entry" | wc -l) == 1 ]] || { bad "$rel" "has no single manifest line"; continue; }
    read -r mrev mhash mpath <<<"$entry"
    [[ $mpath == "$rel" ]] || bad "$rel" "manifest path is $mpath"
    [[ $mrev == "$stamp" ]] || bad "$rel" "manifest revision $mrev, stamp $stamp"
    [[ $mhash == "$(codeo_template_body_hash "$src")" ]] || bad "$rel" "manifest hash is stale"
done < <(codeo_template_managed "$plugin_root")

while read -r _ _ mpath; do
    found=0
    for m in "${managed[@]}"; do [[ $m == "$mpath" ]] && found=1; done
    ((found)) || bad "$mpath" "is in the manifest but is not a managed file"
done <"$manifest"

if ((${#failures[@]})); then
    printf 'FAIL: %s\n' "${failures[@]}" >&2
    exit 1
fi
echo "all cases passed"
