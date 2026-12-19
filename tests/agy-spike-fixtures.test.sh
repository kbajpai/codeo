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

# result_shape <file> <item> <keys...>: the recorded result's header, key order, non-empty values and hygiene
result_shape() {
  local f=$1 item=$2 got want line v
  shift 2
  [ -f "$f" ] || { echo "missing $f" >&2; return 1; }
  [ "$(sed -n 1p "$f")" = "item: $item" ] || { echo "item line" >&2; return 1; }
  grep -Eq '^agy-version: [0-9]+\.[0-9]+\.[0-9]+' "$f" || { echo "agy-version" >&2; return 1; }
  grep -Eq '^claude-version: .+' "$f" || { echo "claude-version" >&2; return 1; }
  grep -Eq '^date: [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]+Z$' "$f" || { echo "date" >&2; return 1; }
  grep -Eq '^status: (recorded|not-recorded — .+)$' "$f" || { echo "status" >&2; return 1; }
  want=$(printf '%s\n' "$@")
  got=$(sed -n '6,$p' "$f" | grep -Eo '^[a-z0-9-]+:' | tr -d ':' || true)
  [ "$got" = "$want" ] || { echo "key order differs: got [$got]" >&2; return 1; }
  while IFS= read -r line; do
    v=${line#*: }
    [ -n "$v" ] && [ "$v" != "$line" ] || { echo "empty value: $line" >&2; return 1; }
  done < <(sed -n '2,$p' "$f" | grep -E '^[a-z0-9-]+:' || true)
  while IFS= read -r line; do
    k=${line%%:*}
    case "$k" in home-isolation | cleanup | item | agy-version | claude-version | date | status) continue ;; esac
    case "${line#*: }" in "recorded — "* | "not-recorded — "*) ;; *) echo "value without recorded/not-recorded: $line" >&2; return 1 ;; esac
  done < <(sed -n '6,$p' "$f" | grep -E '^[a-z0-9-]+:' || true)
  if grep -Eq '/home/|/Users/|/var/folders/|/tmp/|code_challenge=|ya29\.|state=|client_id|[A-Za-z0-9_-]{40,}' "$f"; then
    echo "path or token-shaped text" >&2
    return 1
  fi
}
check "spike-plugins-result.txt has the item-1 shape" result_shape "$fx/spike-plugins-result.txt" plugins \
  home-isolation validate-dual validate-root-only validate-claude-only install-dir install-pin-ref \
  install-noninteractive installed-metadata claude-dual-discovery cleanup


check "spike-hooks-result.txt has the item-2 shape" result_shape "$fx/spike-hooks-result.txt" hooks \
  events-offered stdin-pretooluse stdin-posttooluse stdin-stop stdin-sessionstart stdin-preinvocation \
  output-deny output-allow failing-hook invalid-hook tool-names-edit tool-names-write tool-names-shell \
  tool-names-subagent cleanup
hook_samples_ok() {
  local f n=0
  for f in "$fx"/spike-hooks-stdin-*.json; do
    [ -f "$f" ] || continue
    n=$((n + 1))
    jq -e . "$f" >/dev/null || return 1
    ! grep -Eq '/home/|/tmp/|/Users/' "$f" || return 1
    [ "$(wc -c <"$f")" -le 4096 ] || return 1
  done
  [ "$n" -ge 1 ]
}
check "spike-hooks-stdin-*.json are valid JSON, at most 4 KB, with no /home/ or /tmp/" hook_samples_ok
check "at least one stdin-* key of the hooks result is recorded" bash -c 'grep -Eq "^stdin-[a-z]+: recorded — " "$1"' _ "$fx/spike-hooks-result.txt"
hook_script_logs() {
  local d="$tmp/hk" out
  mkdir -p "$d"
  out=$(bash -c '. "$1"; mk_hook_script "$2/h.sh" "$2/log" "{\"decision\":\"allow\"}"; printf "%s" "{\"hookEventName\":\"PreToolUse\",\"cwd\":\"x\"}" | "$2/h.sh" PreToolUse' _ "$script" "$d")
  [ "$out" = '{"decision":"allow"}' ] || return 1
  [ "$(jq -r '.event + .registered + .stdin.cwd' "$d/log")" = "PreToolUsePreToolUsex" ]
}
check "mk_hook_script logs the stdin as one JSON line and prints the given answer" hook_script_logs

# result_shape must reject a value that is neither recorded nor not-recorded
shape_rejects_garbage() {
  local f="$tmp/garbage-result.txt"
  { printf 'item: plugins\nagy-version: 1.6.1\nclaude-version: 2.1.0\ndate: 2026-01-01T00:00:00Z\nstatus: recorded\n'
    printf 'home-isolation: yes\nvalidate-dual: garbage\ncleanup: done\n'; } >"$f"
  ! result_shape "$f" plugins home-isolation validate-dual cleanup
}
check "result_shape rejects a bare 'garbage' value" shape_rejects_garbage
shape_accepts_good() {
  local f="$tmp/good-result.txt"
  { printf 'item: plugins\nagy-version: 1.6.1\nclaude-version: 2.1.0\ndate: 2026-01-01T00:00:00Z\nstatus: recorded\n'
    printf 'home-isolation: yes\nvalidate-dual: not-recorded — timed out\ncleanup: done\n'; } >"$f"
  result_shape "$f" plugins home-isolation validate-dual cleanup
}
check "result_shape accepts recorded/not-recorded values" shape_accepts_good

# a timed-out probe is never a clean answer: a stub claude sleeps past a 1 s limit
timeout_is_not_recorded() {
  local st="$tmp/sleepstub" got
  mkdir -p "$st"
  printf '#!/usr/bin/env bash\nsleep 8\n' >"$st/claude"
  chmod +x "$st/claude"
  got=$(PATH="$st:$PATH" bash -c '. "$1"; work=$(mktemp -d); : >"$work/pending"; claude_dual_line 1 "$work"; cat "$work/pending"; rm -rf "$work"' _ "$script")
  case "$got" in "claude-dual-discovery: not-recorded — "*) ;; *) echo "$got" >&2; return 1 ;; esac
  case "$got" in *"exit 124"*) return 1 ;; esac
  [ "$(bash -c '. "$1"; exs 124; exs 3' _ "$script")" = "$(printf 'not-recorded: timed out\nexit 3')" ]
}
check "a timed-out claude probe is written not-recorded, never exit 124" timeout_is_not_recorded
in_iso_needs_home() {
  ! bash -c '. "$1"; ISO_HOME=; run_to 5 /dev/null in_iso true' _ "$script"
}
check "run_to refuses in_iso when ISO_HOME is empty" in_iso_needs_home
if [ "$fail" -eq 0 ]; then echo "all cases passed"; else exit 1; fi
