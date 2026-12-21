#!/usr/bin/env bash
# Records whether a real, signed-in agy, told the staged file paths (#372), reviews at plan, with
# repoContext and at map without a denied shell command, into paths-result.txt. Not run by the suite:
# it needs bash 4+ (associative arrays), timeout, jq, git and a signed-in agy, and sends three reviews
# of invented content (made-up files in throwaway repositories) to Google, nothing from this repository.
# Cleanup removes every new UUID-named brain/ directory created during the run, a concurrent agy
# session's included, so run it with no other agy session active.
# Usage, from the repository root: bash tests/fixtures/agy/paths.sh
set -euo pipefail
dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=$(cd "$dir/../../.." && pwd)
out="$dir/paths-result.txt"
state="$HOME/.gemini/antigravity-cli"

for tool in timeout jq agy git; do
  command -v "$tool" >/dev/null 2>&1 || { echo "paths: $tool is not installed; the check needs timeout, jq, git and agy." >&2; exit 1; }
done

if ! agy usage >/dev/null 2>&1; then
  echo "paths: agy usage did not exit 0; agy is signed out (a container rebuild signs it out). Run agy once in this terminal and sign in, then run this again." >&2
  exit 1
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/agy-paths.XXXXXX")
cleaned=0
uuid='^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
# Removes the brain directories this run created (new against the listing taken before; uuid-named, never a symlink).
cleanup() {
  [ "$cleaned" -eq 0 ] || return 0
  cleaned=1
  if [ -f "$work/brain-before" ]; then
    { ls "$state/brain" 2>/dev/null || true; } | sort >"$work/brain-after" || true
    { comm -13 "$work/brain-before" "$work/brain-after" | grep -E "$uuid" || true; } >"$work/brain-new"
    while IFS= read -r b; do
      [ -n "$b" ] && [ -d "$state/brain/$b" ] && [ ! -L "$state/brain/$b" ] || continue
      rm -rf "${state:?}/brain/$b"
    done <"$work/brain-new"
  fi
}
trap 'cleanup; rm -rf "$work"' EXIT

{ ls "$state/brain" 2>/dev/null || true; } | sort >"$work/brain-before.part"
mv "$work/brain-before.part" "$work/brain-before"

git_t() { GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git -c user.name=t -c user.email=t@t -c init.defaultBranch=main "$@"; }

# The throwaway repositories: invented content only.
mkdir -p "$work/main/scripts" "$work/main/tests" "$work/main/docs" "$work/main/.codeo" "$work/extra/lib" "$work/in"
git_t -C "$work/main" init -q
echo 'echo hello' >"$work/main/scripts/hello.sh"
echo "for t in tests/*.test.sh; do bash \"\$t\"; done" >"$work/main/tests/run.sh"
echo 'A made-up note.' >"$work/main/docs/a b.md"
git_t -C "$work/main" add scripts tests docs
git_t -C "$work/main" commit -q -m init
git_t -C "$work/extra" init -q
echo 'util() { echo util; }' >"$work/extra/lib/util.sh"
git_t -C "$work/extra" add lib
git_t -C "$work/extra" commit -q -m init

# A wrapper so agy's whole JSON answer can be read after review.sh printed only structured_output.
cat >"$work/agy-tee.sh" <<'WRAP'
#!/usr/bin/env bash
set -o pipefail
agy "$@" | tee "$(dirname "$0")/raw.json"
WRAP
chmod +x "$work/agy-tee.sh"

write_config() { # write_config <review.agy extra json object>
  jq -n --arg cmd "$work/agy-tee.sh" --argjson extra "$1" \
    '{schema: 1, repo: {owner: "o", name: "n"}, baseBranch: "main", review: {agy: ({command: $cmd} + $extra)}}' >"$work/main/.codeo/config.json"
}

printf '1. scripts/hello.sh prints hello.\n' >"$work/in/criteria.md"
printf '# Plan\n\n1. Add scripts/hello.sh that prints hello.\n2. Make it executable.\n3. Run it from tests/run.sh.\n' >"$work/in/draft.md"
printf 'diff --git a/scripts/hello.sh b/scripts/hello.sh\n--- /dev/null\n+++ b/scripts/hello.sh\n+echo hello\n' >"$work/in/diff.patch"
printf 'Map this project for someone adding a second script.\n' >"$work/in/task.md"

# run_one <name> <config extra json> <review.sh arguments...>: records <name>-exit, -structured-output, -denied-actions.
declare -A res
run_one() {
  local name=$1 extra=$2 rc=0 so=no denied=unknown; shift 2
  write_config "$extra"
  rm -f "$work/raw.json"
  (cd "$work/main" && env -u CODEO_PROJECT_ROOT -u CODEO_STATE_DIR -u CLAUDE_PROJECT_DIR \
    timeout 900 bash "$root/scripts/review.sh" run "$@") >"$work/$name.out" 2>"$work/$name.err" || rc=$?
  if jq -e 'type == "object" and (.summary | type == "string")' "$work/$name.out" >/dev/null 2>&1; then so=yes; fi
  if [ -s "$work/raw.json" ] && jq -e . "$work/raw.json" >/dev/null 2>&1; then
    denied=$(jq '(.denied_actions // []) | length' "$work/raw.json")
  fi
  res[$name-exit]=$rc
  res[$name-structured-output]=$so
  res[$name-denied-actions]=$denied
}

run_one plan '{}' plan "$work/in/draft.md" "$work/in/criteria.md"
run_one repocontext '{"repoContext": true}' qc "$work/in/criteria.md" "$work/in/diff.patch"
run_one map "$(jq -n --arg e "$work/extra" '{mapRepos: [$e]}')" map "$work/in/task.md"
cites=no
if jq -e '(.map // "") | contains("repos/extra/")' "$work/map.out" >/dev/null 2>&1; then cites=yes; fi

cleanup
{
  echo "agy-version: $(agy --version 2>&1 | head -n1)"
  echo "date: $(date -u +%Y-%m-%d)"
  for n in plan repocontext map; do
    echo "$n-exit: ${res[$n-exit]}"
    echo "$n-structured-output: ${res[$n-structured-output]}"
    echo "$n-denied-actions: ${res[$n-denied-actions]}"
  done
  echo "map-cites-extra-repository: $cites"
} | sed -e "s#$work#<work>#g" -e "s#$HOME#<home>#g" >"$out"
echo "paths: wrote $out"
