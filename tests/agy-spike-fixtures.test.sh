#!/usr/bin/env bash
# The agy spike capture script (#362): its hygiene, offline. It never calls a real agy or claude; stubs
# stand in. Run: bash tests/run.sh agy-spike-fixtures
# shellcheck disable=SC2016  # the bash -c bodies are single-quoted on purpose
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
fx="$here/fixtures/agy"
script="$fx/spike-capture.sh"
# shellcheck disable=SC1091
. "$here/fixtures/path-without.sh"
fail=0
check() { # check <description> <command...>
  local d=$1; shift
  if "$@" >/dev/null 2>&1; then echo "ok    $d"; else echo "FAIL  $d"; fail=1; fi
}

tmp=$(mktemp -d "${TMPDIR:-/tmp}/agy-spike-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

check "spike-capture.sh exists and is executable" test -x "$script"
check "spike-capture.sh passes bash -n" bash -n "$script"
if command -v shellcheck >/dev/null 2>&1; then
  check "spike-capture.sh passes shellcheck" shellcheck "$script"
fi

# exits_with <code> <stderr-needle> <PATH> <args...>: runs the script with that PATH,
exits_with() {
  local want=$1 needle=$2 p=$3 rc=0 err
  shift 3
  err=$(PATH="$p" bash "$script" "$@" 2>&1 >/dev/null) || rc=$?
  [ "$rc" -eq "$want" ] || return 1
  [ -z "$needle" ] || printf '%s\n' "$err" | grep -q -- "$needle"
}

mirror_nojq=$(path_without "$tmp/nojq" jq)
mirror_notimeout=$(path_without "$tmp/notimeout" timeout gtimeout)
check "without jq it exits 1 naming jq" exits_with 1 jq "$mirror_nojq" plugins
check "without timeout it exits 1 naming timeout" exits_with 1 timeout "$mirror_notimeout" plugins

# a stub agy whose usage exits 1, logging every call
stubs="$tmp/stubs"
mkdir -p "$stubs"
cat >"$stubs/agy" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$tmp/agy-calls"
exit 1
EOF
chmod +x "$stubs/agy"
mirror_stub=$(path_without "$tmp/withstub" agy)
check "a signed-out agy exits 1 naming agy usage" exits_with 1 "agy usage" "$stubs:$mirror_stub" plugins
check "only agy usage was called on the signed-out stub" test "$(cat "$tmp/agy-calls")" = "usage"
check "an unknown sub-command exits 2" exits_with 2 "" "$stubs:$mirror_stub" nonsense

# the sourced helpers
check "sourcing defines the functions and runs nothing" bash -c '. "$1" && declare -F attempt scrub mk_work need_tools >/dev/null' _ "$script"
attempt_exit3() {
  bash -c '. "$1"; attempt 5 "$2" bash -c "exit 3" && exit 9; [ "$ATTEMPT_WHY" = "exit 3" ]' _ "$script" "$tmp/att1"
}
check "attempt returns non-zero with ATTEMPT_WHY exit 3" attempt_exit3
attempt_timeout() {
  bash -c '. "$1"; attempt 1 "$2" sleep 5 && exit 9; [ "$ATTEMPT_WHY" = "timed out after 1s" ]' _ "$script" "$tmp/att2"
}
check "attempt reports timed out after 1s" attempt_timeout
scrub_case() {
  local got
  got=$(bash -c '. "$1"; work=$(mktemp -d); printf "%s\n" "$work/x /home/dev/y code_challenge=abc" | scrub; rm -rf "$work"' _ "$script")
  case "$got" in *"/home/"* | *"code_challenge="*) return 1 ;; esac
  case "$got" in *"<root>"*) return 0 ;; esac
  return 1
}
check "scrub leaves no /home/ or code_challenge= and shows <root>" scrub_case

iso_home_once() {
  local h="$tmp/fakehome" d="$tmp/isotmp" st="$tmp/isostub" n1 n2
  mkdir -p "$h/.gemini/antigravity-cli" "$d" "$st"
  echo tok >"$h/.gemini/antigravity-cli/antigravity-oauth-token-unified.json"
  printf '#!/usr/bin/env bash\nexit 0\n' >"$st/agy"
  chmod +x "$st/agy"
  n1=$(HOME="$h" TMPDIR="$d" PATH="$st:$PATH" bash -c '. "$1"; mk_work; iso_home; iso_home; ls "$TMPDIR" | grep -c agy-spike-home' _ "$script")
  [ "$n1" -eq 1 ] || return 1
  n2=$(find "$d" -mindepth 1 | wc -l)
  [ "$n2" -eq 0 ]
}
check "iso_home twice leaves one temporary HOME and the exit trap removes it" iso_home_once

# static hygiene
check "every agy plugin install/uninstall/enable/disable/import line goes through in_iso" bash -c '
  ! grep -E "agy plugin (install|uninstall|enable|disable|import)" "$1" | grep -qv in_iso' _ "$script"
check "the script has no --add-dir" bash -c '! grep -q -e "--add-dir" "$1"' _ "$script"
item_bodies_cd_work() {
  local name body
  for name in $(grep -Eo '^item_[a-z_]+\(\)' "$script" | tr -d '()'); do
    body=$(awk -v n="$name() {" 'index($0, n) == 1 { p = 1; print; if ($0 ~ /}$/) exit; next } p { print; if ($0 == "}") exit }' "$script")
    if printf '%s\n' "$body" | grep -Eq '(^|[^a-z_])(agy|claude) '; then
      printf '%s\n' "$body" | grep -q 'cd "$work"' || return 1
    fi
  done
}
check "every item_ function that calls agy or claude has cd \"\$work\"" item_bodies_cd_work
check "the item stubs are defined" bash -c '
  for n in plugins hooks env skills transcripts transcripts_interactive claude; do grep -q "^item_$n() {" "$1" || exit 1; done' _ "$script"

if [ "$fail" -eq 0 ]; then echo "all cases passed"; else exit 1; fi
