#!/usr/bin/env bash
# The agy spike capture script (#362): its hygiene, offline. It never calls a real agy or claude; stubs
# stand in. Run: bash tests/run.sh agy-spike-fixtures
# shellcheck disable=SC2016  # the bash -c bodies are single-quoted on purpose
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
fx="$here/fixtures/agy"
script="$fx/spike-capture.sh"
# shellcheck disable=SC1091
. "$here/fixtures/path-without.sh"
fail=0
check() { # check <description> <command...>: a case that runs longer than CHECK_SECS (default 90) FAILS instead of hanging the suite
  local d=$1 p w rc=0
  shift
  "$@" >/dev/null 2>&1 &
  p=$!
  (
    trap 'for _jp in $(jobs -p); do kill "$_jp" 2>/dev/null || true; done; exit 0' TERM INT
    sleep "${CHECK_SECS:-90}" &
    wait $! 2>/dev/null || exit 0
    kill -9 "$p" 2>/dev/null || true
  ) &
  w=$!
  wait "$p" || rc=$?
  kill "$w" 2>/dev/null || true
  wait "$w" 2>/dev/null || true
  if [ "$rc" -eq 0 ]; then echo "ok    $d"; else echo "FAIL  $d"; fail=1; fi
}

tmp=$(mktemp -d "${TMPDIR:-/tmp}/agy-spike-test.XXXXXX")
main_pid=$$
# the EXIT trap runs in the main shell only: the watcher subshells of check() inherit it and a kill of one ran it (removing $tmp mid-run)
trap '[ "$BASHPID" != "$main_pid" ] || rm -rf "$tmp"' EXIT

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
  [ -z "$needle" ] || grep -q -- "$needle" <<<"$err"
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
  # HOME is not /home/dev, so only the generic rule can remove /home/dev/y (a CI runner's HOME differs from a developer's)
  got=$(HOME=/home/other bash -c '. "$1"; work=$(mktemp -d); printf "%s\n" "$work/x /home/dev/y /Users/dev/z /tmp/q code_challenge=abc 0123abcd-0123-4abc-8abc-0123456789ab" | scrub; rm -rf "$work"' _ "$script")
  case "$got" in *"/home/"* | */Users/* | */tmp/* | *"code_challenge="* | *0123abcd*) return 1 ;; esac
  case "$got" in *"<root>"*"<home>"*"<tmp>"*"<id>"*) return 0 ;; esac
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

# a stub claude on PATH for every stub setup: `finish` runs `claude --version`, which must not reach the real one
mkdir -p "$tmp/claudestub"
printf '#!/usr/bin/env bash\necho "9.9.9 (stub)"\n' >"$tmp/claudestub/claude"
chmod +x "$tmp/claudestub/claude"
PATH="$tmp/claudestub:$PATH"
check "claude on PATH is the stub, not the real one" test "$(command -v claude)" = "$tmp/claudestub/claude"

# cleanup removes what a run created in conversations/ and brain/, <uuid>.db-wal and <uuid>.db-shm included
cleanup_sidefiles() {
  local h="$tmp/clhome" u1=11111111-2222-3333-4444-555555555555 u2=aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee
  mkdir -p "$h/.gemini/antigravity-cli/brain" "$h/.gemini/antigravity-cli/conversations"
  : >"$h/.gemini/antigravity-cli/conversations/$u2.db"
  HOME="$h" bash -c '
    . "$1"; mk_work
    s="$state/conversations"
    mkdir -p "$state/brain/$2"
    : >"$s/$2.db"; : >"$s/$2.db-wal"; : >"$s/$2.db-shm"
    cleanup' _ "$script" "$u1" || return 1
  [ -z "$(ls "$h/.gemini/antigravity-cli/conversations/$u1"* 2>/dev/null)" ] || return 1
  [ ! -e "$h/.gemini/antigravity-cli/brain/$u1" ] || return 1
  [ -e "$h/.gemini/antigravity-cli/conversations/$u2.db" ]
}
check "cleanup removes a new <uuid>.db with its -wal and -shm files and keeps older ones" cleanup_sidefiles

# static hygiene
check "every agy plugin install/uninstall/enable/disable/import line goes through in_iso" bash -c '
  ! grep -qv in_iso <(grep -E "agy plugin (install|uninstall|enable|disable|import)" "$1")' _ "$script"
check "the script has no --add-dir" bash -c '! grep -q -e "--add-dir" "$1"' _ "$script"
item_bodies_cd_work() {
  local name body
  for name in $(grep -Eo '^item_[a-z_]+\(\)' "$script" | tr -d '()'); do
    body=$(awk -v n="$name() {" 'index($0, n) == 1 { p = 1; print; if ($0 ~ /}$/) exit; next } p { print; if ($0 == "}") exit }' "$script")
    if grep -Eq '(^|[^a-z_])(agy|claude) ' <<<"$body"; then
      grep -q 'cd "$work"' <<<"$body" || return 1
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


# mk_hook_script's 4th argument is the exit code, and the stdout text is optional
hook_script_exit() {
  local d="$tmp/hk2" rc=0 out
  mkdir -p "$d"
  out=$(bash -c '. "$1"; mk_hook_script "$2/h.sh" "$2/log" "" 7; printf "%s" "{\"hookEventName\":\"Stop\"}" | "$2/h.sh" Stop' _ "$script" "$d") || rc=$?
  [ "$rc" -eq 7 ] && [ -z "$out" ] && [ "$(jq -r .event "$d/log")" = Stop ]
}
check "mk_hook_script's 4th argument is its exit code and no stdout text prints nothing" hook_script_exit

# item_hooks against a stub agy: a failed or empty probe is never a recorded verdict or a negative
stub_item_hooks() { # stub_item_hooks <mode> <stub-body>: runs item_hooks, leaves the result in $tmp/hk-<mode>/spike-hooks-result.txt
  local body=$2 st="$tmp/hkstub-$1" o="$tmp/hk-$1"
  mkdir -p "$st" "$o" "$tmp/hkhome-$1/.gemini"
  printf '#!/usr/bin/env bash\ncase "$1" in --version) echo 1.6.1; exit 0 ;; usage) exit 0 ;; esac\n%s\n' "$body" >"$st/agy"
  chmod +x "$st/agy"
  HOME="$tmp/hkhome-$1" PATH="$st:$PATH" bash -c '. "$1"; dir=$2; TMO=timeout; mk_work; item_hooks' _ "$script" "$o" >/dev/null 2>&1
}
no_verdict_text() { ! grep -Eq 'fired 0|listed no events|seen: no' "$1"; }
hooks_all_not_recorded() {
  local f=$1 k
  for k in events-offered stdin-pretooluse output-deny output-allow failing-hook invalid-hook tool-names-edit tool-names-write tool-names-shell tool-names-subagent; do
    grep -q "^$k: not-recorded — " "$f" || { echo "$k is not not-recorded" >&2; return 1; }
  done
}
stub_exit124() { stub_item_hooks t124 'exit 124'; local f="$tmp/hk-t124/spike-hooks-result.txt"; [ -f "$f" ] && hooks_all_not_recorded "$f" && no_verdict_text "$f" && ! grep -q 'exit 124' "$f"; }
check "item_hooks with an agy that times out records every key not-recorded" stub_exit124
stub_silent() { stub_item_hooks silent 'exit 0'; local f="$tmp/hk-silent/spike-hooks-result.txt"; [ -f "$f" ] && hooks_all_not_recorded "$f" && no_verdict_text "$f"; }
check "item_hooks with an agy that prints nothing and calls no tool records every key not-recorded" stub_silent
# a stub that runs the registered hooks for SessionStart and one write_file PreToolUse, with plugin validate timing out
stub_fire() {
  stub_item_hooks fire 'case "$1" in plugin) exit 124 ;; esac
[ -f .agents/hooks.json ] || exit 0
for ev in SessionStart PreToolUse; do
  jq -r --arg e "$ev" "(.hooks[\$e] // .spike[\$e] // [])[] | (.hooks // [.])[] | .command" .agents/hooks.json | while IFS= read -r c; do
    printf "{\"hookEventName\":\"%s\",\"cwd\":\"x\",\"conversationId\":\"c\",\"toolCall\":{\"name\":\"write_file\",\"args\":{}}}" "$ev" | bash -c "$c"
  done
done
echo "{\"response\":\"done\"}"'
  local f="$tmp/hk-fire/spike-hooks-result.txt"
  [ -f "$f" ] || return 1
  no_verdict_text "$f" || return 1
  grep -q '^events-offered: recorded — agy lists: \[not recorded: validate timed out' "$f" || return 1
  grep -q '^output-deny: recorded — .*reason text in agy.s answer: no' "$f" || return 1
  grep -q '^stdin-pretooluse: recorded — .*top-level keys camelCase: yes' "$f"
}
check "a timed-out validate is [not recorded], never 'listed no events', and the deny reason flag is computed" stub_fire
# a probe whose hook saw no write_file call is not recorded
stub_no_write() {
  stub_item_hooks nowrite 'case "$1" in plugin) exit 124 ;; esac
[ -f .agents/hooks.json ] || exit 0
jq -r "(.hooks.PreToolUse // [])[] | (.hooks // [.])[] | .command" .agents/hooks.json | while IFS= read -r c; do
  printf "{\"hookEventName\":\"PreToolUse\",\"cwd\":\"x\",\"toolCall\":{\"name\":\"read_file\",\"args\":{}}}" | bash -c "$c"
done
echo "{\"response\":\"done\"}"'
  local f="$tmp/hk-nowrite/spike-hooks-result.txt"
  [ -f "$f" ] && grep -q '^output-deny: not-recorded — the hook saw no write_file call' "$f" && no_verdict_text "$f"
}
check "an output probe whose hook never saw write_file is not-recorded" stub_no_write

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

# item 3: the plugin-root variable, hooks versus skills
check "spike-env-result.txt has the item-3 shape" result_shape "$fx/spike-env-result.txt" env \
  home-isolation hook-env skill-shell-env plugin-root-name cleanup
env_names_only() { # the first two values list variable names only: no = in them
  local k v
  for k in hook-env skill-shell-env; do
    v=$(grep "^$k: " "$fx/spike-env-result.txt") || return 1
    case "${v#*: }" in *=*) echo "$k has an =" >&2; return 1 ;; esac
  done
}
check "hook-env and skill-shell-env hold names only, no =" env_names_only

# item_env against a stub agy: STUB_MODE picks what the run does. install copies the plugin into the HOME it runs
# under; a run executes the installed hook command (with PLUGIN_ROOT set, or not) and the skill's bash line.
stub_item_env() { # stub_item_env <mode>: leaves the result in $tmp/env-<mode>/spike-env-result.txt
  local m=$1 st="$tmp/envstub-$1" o="$tmp/env-$1"
  mkdir -p "$st" "$o" "$tmp/envhome-$1/.gemini"
  cat >"$st/agy" <<'STUB'
#!/usr/bin/env bash
case "$1" in --version) echo 1.6.1; exit 0 ;; esac
if [ "$1" = usage ]; then [ "$STUB_MODE" != ws ] || [ "$HOME" = "$STUB_REALHOME" ] || exit 1; exit 0; fi
if [ "$1" = plugin ]; then
  [ "$STUB_MODE" != instfail ] || exit 1
  if [ "$2" = install ]; then mkdir -p "$HOME/.gemini/config/plugins/spike-probe"; cp -r "$3"/. "$HOME/.gemini/config/plugins/spike-probe/"; fi
  exit 0
fi
case "$STUB_MODE" in t124) exit 124 ;; silent) exit 0 ;; esac
pd="$HOME/.gemini/config/plugins/spike-probe"
[ "$STUB_MODE" != ws ] || pd="$PWD/.agents"
hc=$(jq -r '.["probe-hook"].PreInvocation[0].command' "$pd/hooks.json")
case "$STUB_MODE" in
  hookonly | both | rootboth | failrun | rc124 | ws | inhroot) PLUGIN_ROOT="$pd" PLUGIN_DATA=x ANTIGRAVITY_CONVERSATION_ID=c bash -c "$hc" ;;
  bothnoroot) ANTIGRAVITY_CONVERSATION_ID=c bash -c "$hc" ;;
esac
sc=$(grep '^bash ' "$pd/skills/probe/SKILL.md")
case "$STUB_MODE" in
  both | bothnoroot | failrun | rc124 | ws | inhroot) ANTIGRAVITY_AGENT=a bash -c "$sc" ;;
  rootboth) PLUGIN_ROOT="$pd" ANTIGRAVITY_AGENT=a bash -c "$sc" ;;
esac
case "$STUB_MODE" in failrun) exit 3 ;; rc124) exit 124 ;; esac
echo done
STUB
  chmod +x "$st/agy"
  STUB_MODE=$m STUB_REALHOME="$tmp/envhome-$m" HOME="$tmp/envhome-$m" PATH="$st:$PATH" bash -c '. "$1"; dir=$2; TMO=timeout; mk_work; item_env' _ "$script" "$o" >/dev/null 2>&1
}
env_val() { grep "^$2: " "$tmp/env-$1/spike-env-result.txt" | cut -d' ' -f2-; }
env_all_not_recorded() {
  local m=$1 k v
  [ -f "$tmp/env-$m/spike-env-result.txt" ] || return 1
  for k in hook-env skill-shell-env plugin-root-name; do
    v=$(env_val "$m" "$k")
    case "$v" in "not-recorded — "*) ;; *) echo "$m: $k is [$v]" >&2; return 1 ;; esac
  done
  ! grep -Eqi 'no plugin-root variable|absent|none seen|not set' "$tmp/env-$m/spike-env-result.txt"
}
stub_env_124() { stub_item_env t124; env_all_not_recorded t124; }
check "item_env with an agy that times out records hook-env, skill-shell-env and plugin-root-name not-recorded" stub_env_124
stub_env_silent() { stub_item_env silent; env_all_not_recorded silent; }
check "item_env with an agy that runs nothing records all three not-recorded, with no negative claim" stub_env_silent
stub_env_hookonly() { # the hook fired but the agent ran no shell command: no negative about the skill
  local v
  stub_item_env hookonly
  case "$(env_val hookonly hook-env)" in "recorded — "*) ;; *) return 1 ;; esac
  case "$(env_val hookonly hook-env)" in *PLUGIN_ROOT*) ;; *) return 1 ;; esac
  case "$(env_val hookonly skill-shell-env)" in "not-recorded — "*) ;; *) return 1 ;; esac
  v=$(env_val hookonly plugin-root-name)
  case "$v" in *"[not recorded: "*) ;; *) echo "[$v]" >&2; return 1 ;; esac
  case "$v" in *PLUGIN_ROOT*) ;; *) return 1 ;; esac
  case "$v" in *"no plugin-root variable"* | *absent*) return 1 ;; esac
}
check "item_env with a hook that fires and no shell command makes no negative claim about the skill" stub_env_hookonly
stub_env_both() { # PLUGIN_ROOT in the hook only: recorded, skill side says absent
  local v
  stub_item_env both
  case "$(env_val both skill-shell-env)" in "recorded — "*) ;; *) return 1 ;; esac
  v=$(env_val both plugin-root-name)
  case "$v" in "recorded — "*PLUGIN_ROOT*"equals the plugin's install directory"*absent*) ;; *) echo "[$v]" >&2; return 1 ;; esac
  case "$(env_val both hook-env)$(env_val both skill-shell-env)" in *=*) return 1 ;; esac
}
check "item_env names PLUGIN_ROOT as hook-only when the skill's shell lacks it" stub_env_both
stub_env_rootboth() {
  stub_item_env rootboth
  case "$(env_val rootboth plugin-root-name)" in "recorded — "*PLUGIN_ROOT*"also in the skill"*) ;; *) return 1 ;; esac
}
check "item_env records PLUGIN_ROOT as the same name in hooks and in the skill's shell" stub_env_rootboth
stub_env_none() {
  stub_item_env bothnoroot
  case "$(env_val bothnoroot plugin-root-name)" in "recorded — no plugin-root variable in either"*) ;; *) return 1 ;; esac
}
check "item_env records plainly when neither side has a plugin-root variable" stub_env_none
stub_env_failrun() { stub_item_env failrun; env_all_not_recorded failrun; }
check "item_env: hook and skill marker files written but the run exited 3 is not-recorded" stub_env_failrun
stub_env_rc124() { stub_item_env rc124; env_all_not_recorded rc124; }
check "item_env: hook and skill marker files written but the run timed out (124) is not-recorded" stub_env_rc124
stub_env_instfail() { stub_item_env instfail; env_all_not_recorded instfail; }
check "item_env: a failing plugin install records all three not-recorded" stub_env_instfail
stub_env_inherited() { # PLUGIN_ROOT already in the capture's own environment passes through both sides
  local v
  PLUGIN_ROOT=/inherited stub_item_env inhroot
  v=$(env_val inhroot plugin-root-name)
  case "$v" in "not-recorded — an inherited name matches the plugin-root pattern (PLUGIN_ROOT)") ;; *) echo "[$v]" >&2; return 1 ;; esac
}
check "item_env: an inherited PLUGIN_ROOT is not-recorded, never 'no plugin-root variable in either'" stub_env_inherited
stub_env_ws() { # usage fails inside the temporary HOME only: the workspace forms run, the plugin form does not
  local v
  stub_item_env ws
  case "$(env_val ws home-isolation)" in "no — "*) ;; *) return 1 ;; esac
  case "$(env_val ws hook-env)" in "recorded — workspace-level form"*) ;; *) return 1 ;; esac
  case "$(env_val ws skill-shell-env)" in "recorded — workspace-level form"*) ;; *) return 1 ;; esac
  v=$(env_val ws plugin-root-name)
  case "$v" in "not-recorded — HOME isolation does not carry the sign-in"*) ;; *) echo "[$v]" >&2; return 1 ;; esac
}
check "item_env: with no sign-in under the temporary HOME the workspace forms run and plugin-root-name is not-recorded" stub_env_ws

# item 4: skills, superpowers, subagent models
check "spike-skills-result.txt has the item-4 shape" result_shape "$fx/spike-skills-result.txt" skills \
  home-isolation superpowers-install superpowers-load frontmatter-model frontmatter-argument-hint \
  namespaced-invocation skill-chaining subagent-models inherit-behaviour cleanup
subagent_models_named() { # subagent-models is recorded only when it names a model name
  local v
  v=$(grep '^subagent-models: ' "$1") || return 1
  case "${v#*: }" in
    "recorded — "*) grep -Eq '(accepts agent model|accepted): ([a-z_]+,)*(flash_lite|flash|pro|inherit)[,;]' <<<"$v" ;;
    "not-recorded — "*) return 0 ;;
    *) return 1 ;;
  esac
}
check "subagent-models of the recorded result names a model name when recorded" subagent_models_named "$fx/spike-skills-result.txt"

# item_skills against a stub agy: STUB_MODE picks what the calls do. install copies a plugin into the HOME it runs
# under (a URL becomes a fake superpowers); a run expands /<plugin>:<skill>, runs the skill's fixed script and prints
# stream-json init and result events.
stub_item_skills() { # stub_item_skills <mode>: leaves the result in $tmp/sk-<mode>/spike-skills-result.txt
  local m=$1 st="$tmp/skstub-$1" o="$tmp/sk-$1"
  mkdir -p "$st" "$o" "$tmp/skhome-$m/.gemini"
  cat >"$st/agy" <<'STUB'
#!/usr/bin/env bash
case "$1" in --version) echo 1.6.1; exit 0 ;; esac
if [ "$1" = usage ]; then [ "$STUB_MODE" != nosign ] || [ "$HOME" = "$STUB_REALHOME" ] || exit 1; exit 0; fi
[ "$STUB_MODE" != t124 ] || exit 124
[ "$STUB_MODE" != silent ] || exit 0
pd="$HOME/.gemini/config/plugins"
case "$1" in
  models)
    if [ "$STUB_MODE" = nomodels ]; then echo "Fetching available models..."; exit 0; fi
    printf 'Fetching available models...\ngemini-4-neon-high\tGemini Neon (High)\ngemini-helium-low\tGemini Helium (Low)\n'
    exit 0 ;;
  agents)
    ls "$pd"/*/agents/*.md 2>/dev/null | sed 's#.*/##; s#\.md$##'
    exit 0 ;;
  plugin)
    case "$2" in
      install)
        [ "$STUB_MODE" != instfail ] || { echo "Error: failed to clone plugin" >&2; exit 1; }
        case "$3" in
          https://*) mkdir -p "$pd/superpowers/skills/using-superpowers"; echo x >"$pd/superpowers/skills/using-superpowers/SKILL.md"
            mkdir -p "$pd/superpowers/skills/other"; echo x >"$pd/superpowers/skills/other/SKILL.md" ;;
          *) n=$(jq -r .name "$3/plugin.json"); mkdir -p "$pd/$n"; cp -r "$3"/. "$pd/$n/" ;;
        esac
        echo "  [ok]    installed"
        [ ! -d "$3/agents" ] || echo "          ✔ agents      : 1 installed (helper)"
        exit 0 ;;
      list)
        [ "$STUB_MODE" != emptylist ] || { echo '[]'; exit 0; }
        for d in "$pd"/*/; do
          [ -d "$d" ] || continue
          jq -n --arg n "$(basename "$d")" --argjson s "$(ls "$d/skills" 2>/dev/null | jq -R . | jq -sc .)" '{name: $n, enabled: true, source: "antigravity", skills: $s}'
        done | jq -s .
        exit 0 ;;
      uninstall) rm -rf "${pd:?}/$3"; exit 0 ;;
      validate)
        [ "$STUB_MODE" != valbad ] || { echo "garbage"; exit 0; }
        ac=0 fs='[]'
        for f in "$3"/agents/*.md; do
          [ -f "$f" ] || continue
          mo=$(sed -n 's/^model: //p' "$f")
          [ "$STUB_MODE" != notiers ] || mo="x-$mo"
          case "$mo" in
            inherit | flash_lite | flash | pro) ac=$((ac + 1)) ;;
            *) fs=$(printf '%s' "$fs" | jq -c --arg f "agents/$(basename "$f")" --arg m "$mo" '. + [{severity: "error", file: $f, message: ("model output error: invalid tool call error (invalid_args) Invalid model tier " + $m + ". The loader skips this agent")}]') ;;
          esac
        done
        sc=$(ls "$3/skills" 2>/dev/null | wc -l)
        echo "Error: validation failed" >&2
        jq -n --argjson a "$ac" --argjson s "$sc" --argjson f "$fs" '{name: "x", components: {agents: $a, skills: $s}, findings: ($f + [{severity: "note", file: "plugin.json", message: "no logo"}])}'
        exit 0 ;;
    esac ;;
esac
# a run
agent='' dis=0 prompt=''
while [ $# -gt 0 ]; do
  case "$1" in --print) prompt=$2; shift ;; --agent) agent=$2; shift ;; --disable-slash-commands) dis=1 ;; --settings) shift ;; esac
  shift
done
key=$prompt; [ "$dis" -eq 0 ] || key="$prompt --disable"
[ -z "${STUB_FAILON:-}" ] || [ "$key" != "$STUB_FAILON" ] || exit 3
flaky=0
if [ -n "${STUB_FLAKY:-}" ] && [ "$key" = "$STUB_FLAKY" ] && [ ! -e "$HOME/flaky-done" ]; then : >"$HOME/flaky-done"; flaky=1; fi
exp='' skill=''
if [[ "$prompt" =~ ^/([a-z-]+):([a-z-]+) ]]; then
  [ -f "$pd/${BASH_REMATCH[1]}/skills/${BASH_REMATCH[2]}/SKILL.md" ] || skill=none
  if [ -z "$skill" ]; then skill="$pd/${BASH_REMATCH[1]}/skills/${BASH_REMATCH[2]}/SKILL.md"; [ "$dis" -eq 1 ] || exp="${BASH_REMATCH[1]}:${BASH_REMATCH[2]}"; fi
elif [[ "$prompt" =~ ^/([a-z-]+) ]]; then
  skill=$(ls "$pd"/*/skills/"${BASH_REMATCH[1]}"/SKILL.md 2>/dev/null | head -n1 || true)
fi
[ "$STUB_MODE" = noinit ] || jq -nc --arg e "$exp" --arg a "$agent" --arg m "$STUB_MODE" '{event: "init", init: ({cwd: "x", tools: ["run_command", "invoke_subagent"], permission_mode: "request-review"} + (if $e != "" then {expanded_commands: [{name: $e, type: "skill"}]} else {} end) + (if $a != "" and $m != "noagent" then {agent: $a} else {} end))}'
if [ "$STUB_MODE" = onlyprobe ] && [ -n "$skill" ] && [ "$skill" != none ]; then
  bash -c "$(grep -h '^bash ' "$pd"/*/skills/probe/SKILL.md)"
elif [ "$STUB_MODE" != norun ] && [ "$flaky" -eq 0 ] && [ -n "$skill" ] && [ "$skill" != none ]; then
  bash -c "$(grep '^bash ' "$skill")"
  if grep -q 'follow the instructions of the skill named' "$skill" && [ "$STUB_MODE" != nochain ]; then bash -c "$(grep -h '^bash ' "$pd"/*/skills/probe/SKILL.md)"; fi
fi
if [ "$STUB_MODE" = errres ]; then echo '{"event":"result","result":{"status":"ERROR","response":""}}'; else echo '{"event":"result","result":{"status":"SUCCESS","response":"done"}}'; fi
case "$STUB_MODE" in rc3) exit 3 ;; rc124) exit 124 ;; esac
STUB
  chmod +x "$st/agy"
  STUB_MODE=$m STUB_REALHOME="$tmp/skhome-$m" HOME="$tmp/skhome-$m" PATH="$st:$PATH" bash -c '. "$1"; dir=$2; TMO=timeout; mk_work; item_skills' _ "$script" "$o" >/dev/null 2>&1
}
sk_val() { grep "^$2: " "$tmp/sk-$1/spike-skills-result.txt" | cut -d' ' -f2-; }
sk_keys="superpowers-install superpowers-load frontmatter-model frontmatter-argument-hint namespaced-invocation skill-chaining subagent-models inherit-behaviour"
sk_neg='not rejected, effect not observable|script ran: no|did not run|not chained|expanded \[nothing\]'
sk_all_not_recorded() { # every probed key is not-recorded and no negative or verdict text is in the file
  local m=$1 k v
  [ -f "$tmp/sk-$m/spike-skills-result.txt" ] || { echo "$m: no result file" >&2; return 1; }
  for k in $sk_keys; do
    v=$(sk_val "$m" "$k")
    case "$v" in "not-recorded — "*) ;; *) echo "$m: $k is [$v]" >&2; return 1 ;; esac
  done
  ! grep -Eq "$sk_neg|lists helper|rejected: " "$tmp/sk-$m/spike-skills-result.txt"
}
stub_sk_124() { stub_item_skills t124; sk_all_not_recorded t124; }
check "item_skills with an agy that times out records every key not-recorded, with no negative claim" stub_sk_124
stub_sk_silent() { stub_item_skills silent; sk_all_not_recorded silent; }
check "item_skills with an agy that exits 0 and prints nothing records every key not-recorded" stub_sk_silent
stub_sk_errres() { stub_item_skills errres; local v; v=$(sk_val errres frontmatter-model); case "$v" in *"not rejected, effect not observable"*) return 1 ;; esac; case "$(sk_val errres namespaced-invocation)$(sk_val errres skill-chaining)" in "not-recorded — "*"not-recorded — "*) ;; *) return 1 ;; esac; case "$(sk_val errres superpowers-load)" in "not-recorded — "*) ;; *) return 1 ;; esac; }
check "item_skills: runs whose result status is ERROR are not-recorded (no load, namespace or chain verdict)" stub_sk_errres
stub_sk_emptylist() { # install exits 0 but nothing is listed: not an installed superpowers
  stub_item_skills emptylist
  case "$(sk_val emptylist superpowers-install)" in "not-recorded — install exit 0, but plugin list shows no superpowers"*) ;; *) echo "[$(sk_val emptylist superpowers-install)]" >&2; return 1 ;; esac
  case "$(sk_val emptylist superpowers-load)" in "not-recorded — superpowers is not installed"*) ;; *) return 1 ;; esac
}
check "item_skills: an install that exits 0 but lists no superpowers is not-recorded, and so is the load" stub_sk_emptylist
stub_sk_instfail() {
  local v
  stub_item_skills instfail
  case "$(sk_val instfail superpowers-install)" in "not-recorded — "*) ;; *) return 1 ;; esac
  case "$(sk_val instfail superpowers-load)" in "not-recorded — "*) ;; *) return 1 ;; esac
  v=$(sk_val instfail frontmatter-model)
  case "$v" in "recorded — "*"[not recorded: the probe plugin install"*) ;; *) echo "[$v]" >&2; return 1 ;; esac
  case "$v" in *"not rejected, effect not observable"*) return 1 ;; esac
  case "$(sk_val instfail namespaced-invocation)$(sk_val instfail skill-chaining)" in "not-recorded — "*"not-recorded — "*) ;; *) return 1 ;; esac
}
check "item_skills: failing installs record no 'ignored' verdict, no namespace or chain result" stub_sk_instfail
stub_sk_norun() { # runs complete but no skill script ever runs: no verdict that depends on it
  local v
  stub_item_skills norun
  v=$(sk_val norun frontmatter-model)
  case "$v" in "recorded — agy plugin validate exit 0"*"[not recorded: the skill's fixed script left no marker]"*) ;; *) echo "[$v]" >&2; return 1 ;; esac
  ! grep -Eq "$sk_neg" "$tmp/sk-norun/spike-skills-result.txt" || return 1
  case "$(sk_val norun namespaced-invocation)$(sk_val norun skill-chaining)" in "not-recorded — "*"not-recorded — "*) ;; *) return 1 ;; esac
  case "$(sk_val norun subagent-models)" in "recorded — "*flash_lite*) ;; *) return 1 ;; esac
}
check "item_skills: skills whose script never ran give no 'ignored' verdict, no negative namespace or chain answer" stub_sk_norun
stub_sk_ok() {
  local v f="$tmp/sk-ok/spike-skills-result.txt"
  stub_item_skills ok
  [ -f "$f" ] || return 1
  case "$(sk_val ok superpowers-install)" in "recorded — "*"skills=2"*) ;; *) echo "[$(sk_val ok superpowers-install)]" >&2; return 1 ;; esac
  case "$(sk_val ok superpowers-load)" in "recorded — "*"superpowers:using-superpowers"*) ;; *) return 1 ;; esac
  v=$(sk_val ok frontmatter-model)
  case "$v" in "recorded — agy plugin validate exit 0: 0 findings name model: opus"*"not rejected, effect not observable"*) ;; *) echo "[$v]" >&2; return 1 ;; esac
  case "$(sk_val ok frontmatter-argument-hint)" in "recorded — "*"0 findings name argument-hint: x"*"not rejected, effect not observable"*) ;; *) return 1 ;; esac
  v=$(sk_val ok namespaced-invocation)
  case "$v" in "recorded — /spike-probe:probe: agy expanded [spike-probe:probe], script ran: yes; /probe (plain name): agy expanded [nothing], script ran: yes; /nonesuch:probe"*"script ran: no; /probe (--disable-slash-commands): agy expanded [nothing], script ran: yes") ;; *) echo "[$v]" >&2; return 1 ;; esac
  case "$(sk_val ok skill-chaining)" in "recorded — /spike-probe:two ran its own script and then the first skill's script (markers in order: two,probe)"*"init tool list: no") ;; *) echo "[$(sk_val ok skill-chaining)]" >&2; return 1 ;; esac
  v=$(sk_val ok subagent-models)
  case "$v" in "recorded — validate accepts agent model: inherit,flash_lite,flash,pro; rejected: opus,sonnet,"*"agy models lists 2 ids in 2 families"*) ;; *) echo "[$v]" >&2; return 1 ;; esac
  v=$(sk_val ok inherit-behaviour)
  case "$v" in "recorded — "*"1 agent counted, 0 errors"*"agy agents lists helper"*"init event names it"*) ;; *) echo "[$v]" >&2; return 1 ;; esac
  case "$(sk_val ok cleanup)" in "superpowers uninstall exit 0;"*) ;; *) return 1 ;; esac
}
check "item_skills against a working stub records every key with the verdicts the evidence supports" stub_sk_ok
stub_sk_nochain() {
  stub_item_skills nochain
  case "$(sk_val nochain skill-chaining)" in "recorded — "*"first skill's script did not run, though its script ran alone in the control"*) ;; *) echo "[$(sk_val nochain skill-chaining)]" >&2; return 1 ;; esac
}
check "item_skills: a chain whose first script did not run is recorded only because the control ran it alone" stub_sk_nochain
stub_sk_nomodels() {
  stub_item_skills nomodels
  case "$(sk_val nomodels subagent-models)" in "recorded — "*"inherit,flash_lite,flash,pro"*"agy models: [not recorded: it listed no model ids]"*) ;; *) echo "[$(sk_val nomodels subagent-models)]" >&2; return 1 ;; esac
}
check "item_skills: an empty agy models output is a not-recorded sub-answer, never 'no models'" stub_sk_nomodels
stub_sk_valbad() {
  local v
  stub_item_skills valbad
  case "$(sk_val valbad subagent-models)" in "not-recorded — validate printed no JSON report"*) ;; *) echo "[$(sk_val valbad subagent-models)]" >&2; return 1 ;; esac
  v=$(sk_val valbad frontmatter-model)
  case "$v" in "recorded — validate: [not recorded: validate printed no JSON report"*) ;; *) echo "[$v]" >&2; return 1 ;; esac
  case "$v" in *"not rejected, effect not observable"*) return 1 ;; esac
}
check "item_skills: an unreadable validate report is not-recorded for subagent-models and gives no frontmatter verdict" stub_sk_valbad
stub_sk_nosign() {
  stub_item_skills nosign
  case "$(sk_val nosign home-isolation)" in "no — "*) ;; *) return 1 ;; esac
  case "$(sk_val nosign superpowers-load)" in "not-recorded — HOME isolation does not carry the sign-in") ;; *) return 1 ;; esac
  case "$(sk_val nosign namespaced-invocation)" in "not-recorded — "*"HOME isolation"*) ;; *) return 1 ;; esac
  case "$(sk_val nosign frontmatter-model)" in "recorded — agy plugin validate"*"[not recorded: HOME isolation does not carry the sign-in]"*) ;; *) return 1 ;; esac
}
check "item_skills: without the sign-in under the temporary HOME the model-backed keys are not-recorded and the validate ones recorded" stub_sk_nosign
sk_runs_not_recorded() { # the model-backed keys of a mode whose runs are unusable carry no verdict
  local m=$1 k v
  stub_item_skills "$m"
  [ -f "$tmp/sk-$m/spike-skills-result.txt" ] || return 1
  for k in superpowers-load namespaced-invocation skill-chaining; do
    v=$(sk_val "$m" "$k")
    case "$v" in "not-recorded — "*) ;; *) echo "$m: $k is [$v]" >&2; return 1 ;; esac
  done
  case "$(sk_val "$m" frontmatter-model)" in *"not rejected, effect not observable"*) return 1 ;; esac
  case "$(sk_val "$m" inherit-behaviour)" in *"init event names it"*) return 1 ;; esac
  ! grep -Eq "$sk_neg" "$tmp/sk-$m/spike-skills-result.txt"
}
check "item_skills: a stream with a result but no init event is not-recorded everywhere" sk_runs_not_recorded noinit
check "item_skills: complete streams from a run that exited 3 are not-recorded everywhere" sk_runs_not_recorded rc3
check "item_skills: complete streams from a run that timed out (124) are not-recorded everywhere" sk_runs_not_recorded rc124
stub_sk_onlyprobe() { # the first skill's script ran, the second skill's own never did
  stub_item_skills onlyprobe
  case "$(sk_val onlyprobe skill-chaining)" in "not-recorded — the second skill's own script left no marker"*) ;; *) echo "[$(sk_val onlyprobe skill-chaining)]" >&2; return 1 ;; esac
}
check "item_skills: a chain probe whose second skill never ran its own script is not-recorded" stub_sk_onlyprobe
stub_sk_notiers() {
  stub_item_skills notiers
  case "$(sk_val notiers subagent-models)" in "not-recorded — no candidate model value was accepted"*) ;; *) echo "[$(sk_val notiers subagent-models)]" >&2; return 1 ;; esac
}
check "item_skills: subagent-models naming no accepted model value is not-recorded" stub_sk_notiers
stub_sk_noagent() { # the run completed but agy's init event does not name the agent: no claim that --agent applied
  local v
  stub_item_skills noagent
  v=$(sk_val noagent inherit-behaviour)
  case "$v" in "recorded — "*"--agent run: [not recorded: the init event named agent 'none', not helper]"*) ;; *) echo "[$v]" >&2; return 1 ;; esac
  case "$v" in *"init event names it"*) return 1 ;; esac
}
check "item_skills: an --agent run whose init event does not name the agent is not-recorded" stub_sk_noagent
# a stub that fails only for one named prompt: the control run still succeeds, so only that entry may be not-recorded
sk_failon_ns() { # sk_failon_ns <key> <entry-prefix>: that namespace entry is [not recorded], the control still ran
  local v
  STUB_FAILON=$1 stub_item_skills ok
  v=$(sk_val ok namespaced-invocation)
  case "$v" in "recorded — /spike-probe:probe: agy expanded [spike-probe:probe], script ran: yes;"*) ;; *) echo "[$v]" >&2; return 1 ;; esac
  case "$v" in *"$2: [not recorded: the run exited 3]"*) ;; *) echo "[$v]" >&2; return 1 ;; esac
  # no other entry changes: three entries still carry an answer
  [ "$(grep -o 'script ran: ' <<<"$v" | wc -l | tr -d ' ')" -eq 3 ]
}
check "item_skills: a failing /nonesuch:probe run is [not recorded], never 'script ran: no'" sk_failon_ns "/nonesuch:probe" "/nonesuch:probe (a plugin name that does not exist)"
check "item_skills: a failing plain /probe run is [not recorded], never an answer" sk_failon_ns "/probe" "/probe (plain name)"
check "item_skills: a failing /probe --disable-slash-commands run is [not recorded]" sk_failon_ns "/probe --disable" "/probe (--disable-slash-commands)"
sk_failon_chain() {
  local v
  STUB_FAILON="/spike-probe:two" stub_item_skills ok
  v=$(sk_val ok skill-chaining)
  case "$v" in "not-recorded — the run exited 3"*) ;; *) echo "[$v]" >&2; return 1 ;; esac
  case "$v" in *"did not run"* | *"init tool list"*) return 1 ;; esac
  case "$(sk_val ok namespaced-invocation)" in "recorded — "*"script ran: yes"*) ;; *) return 1 ;; esac
}
check "item_skills: a failing /spike-probe:two run is not-recorded, with no 'did not run' or tool-list claim" sk_failon_chain
sk_flaky() { # the first plain /probe run completes without its script (a flake): the repeat decides, never "script ran: no"
  local v
  STUB_FLAKY="/probe" stub_item_skills ok
  v=$(sk_val ok namespaced-invocation)
  case "$v" in *"/probe (plain name): agy expanded [nothing], script ran: yes"*) ;; *) echo "[$v]" >&2; return 1 ;; esac
}
check "item_skills: a completed run without a marker is repeated once before 'script ran: no'" sk_flaky
check "the script never uses --dangerously-skip-permissions (outside comments)" bash -c '! grep -v "^ *#" "$1" | grep -q -e "--dangerously-skip-permissions"' _ "$script"

# item 5: transcripts, the unattended part
check "spike-transcripts-result.txt has the item-5 shape" result_shape "$fx/spike-transcripts-result.txt" transcripts \
  transcript-path-in-hook transcript-format timestamps token-fields subagent-calls engineer-wait-print \
  engineer-wait-interactive app-location cleanup
check "spike-transcripts-result.txt fixes the app-location text" grep -qx "app-location: not-recorded — no Antigravity App in the issue container" "$fx/spike-transcripts-result.txt"
# the engineer-wait-interactive value: the exact placeholder (capture not run yet), a recorded value, the --skip text,
# or a not-recorded reason of a failed run; any other variant of the placeholder wording fails
wait_value_ok() { # wait_value_ok <result-file>
  local v
  v=$(grep -m1 '^engineer-wait-interactive: ' "$1") || return 1
  v=${v#engineer-wait-interactive: }
  case "$v" in
    "not-recorded — interactive capture not run" | "not-recorded — interactive capture not run in the time-box") return 0 ;;
    *"interactive capture not run"*) return 1 ;;
    "recorded — "?* | "not-recorded — "?*) return 0 ;;
  esac
  return 1
}
check "engineer-wait-interactive is the exact placeholder, the --skip text, a recorded value or a not-recorded reason" wait_value_ok "$fx/spike-transcripts-result.txt"
wait_value_mut() { # wait_value_mut <value>: a copy of the fixture with that value must FAIL wait_value_ok
  sed "s/^engineer-wait-interactive: .*/engineer-wait-interactive: $1/" "$fx/spike-transcripts-result.txt" >"$tmp/wv.txt"
  ! wait_value_ok "$tmp/wv.txt"
}
check "a reworded placeholder fails" wait_value_mut "not-recorded — interactive capture not run yet"
check "a bare placeholder fails" wait_value_mut "interactive capture not run"
check "a recorded value with the placeholder wording fails" wait_value_mut "recorded — interactive capture not run"
check "an empty value fails" wait_value_mut ""
check "a bare word fails" wait_value_mut "none"

# item_transcripts against a stub agy. STUB_MODE picks the transcript the run leaves in brain/<id>/ (with a
# conversations/<id>.db next to it) and the transcriptPath the Stop and SessionStart hooks are given; STUB_FAILB
# makes the subagent run exit 3, STUB_FAILA the plain read run.
cat >"$tmp/tr-stub-body" <<'STUBEOF'
#!/usr/bin/env bash
case "$1" in --version) echo 1.6.1; exit 0 ;; usage) exit 0 ;; esac
M=${STUB_MODE:-ok}
[ "$M" != t124 ] || exit 124
[ "$M" != silent ] || exit 0
prompt=''
for a in "$@"; do case "$a" in --print=*) prompt=${a#--print=} ;; esac; done
sub=0
case "$prompt" in *subagent*) sub=1 ;; esac
[ "${STUB_FAILB:-}" != 1 ] || [ "$sub" -eq 0 ] || exit 3
[ "${STUB_FAILA:-}" != 1 ] || [ "$sub" -eq 1 ] || exit 3
st="$HOME/.gemini/antigravity-cli"
n=$(($(cat "$HOME/n" 2>/dev/null || echo 0) + 1))
echo "$n" >"$HOME/n"
id=$(printf '00000000-0000-4000-8000-%012d' $((n * 10)))
cid=$(printf '00000000-0000-4000-8000-%012d' $((n * 10 + 1)))
mkt() { # mkt <id> <with-subagent-call:0|1>: the transcript and the database of one conversation
  local d="$st/brain/$1/.system_generated/logs" f ts='"created_at":"2026-12-19T10:00:00Z",' tk='"input_tokens":5,"output_tokens":2,' sc='' wf=''
  mkdir -p "$d" "$st/conversations"
  if [ "$M" = emptydb ]; then : >"$st/conversations/$1.db"; else printf 'SQLite format 3\000' >"$st/conversations/$1.db"; fi
  f="$d/transcript_full.jsonl"
  case "$M" in notime) ts='' ;; notok) tk='' ;; esac
  [ "$2" -eq 0 ] || [ "$M" = nodeleg ] || sc='"tool_calls":[{"name":"invoke_subagent","args":{"Prompt":"x","Role":"y"}}],'
  [ "$M" != waitf ] || wf='"approval_state":"x",'
  case "$M" in
    empty) : >"$f" ;;
    garbage) echo 'this is not json' >"$f" ;;
    nomodel) printf '{%s"source":"USER_EXPLICIT","status":"DONE","step_index":0,"type":"USER_INPUT"}\n' "$ts" >"$f" ;;
    *)
      printf '{%s"source":"USER_EXPLICIT","status":"DONE","step_index":0,"type":"USER_INPUT"}\n' "$ts" >"$f"
      printf '{%s%s%s%s"source":"MODEL","status":"DONE","step_index":1,"type":"PLANNER_RESPONSE"}\n' "$ts" "$tk" "$sc" "$wf" >>"$f"
      ;;
  esac
}
tpath() { case "$M" in missing) echo "$st/brain/$1/.system_generated/logs/gone.jsonl" ;; nopath) echo '' ;; *) echo "$st/brain/$1/.system_generated/logs/transcript_full.jsonl" ;; esac; }
fire() { # fire <conversation> <root> <event>: runs the registered command of that lifecycle event
  local tp
  tp=$(tpath "$1")
  [ -f .agents/hooks.json ] || return 0
  jq -r --arg e "$3" '(.hooks[$e] // [])[] | (.hooks // [.])[] | .command' .agents/hooks.json | while IFS= read -r c; do
    jq -nc --arg e "$3" --arg c "$1" --arg r "$2" --arg t "$tp" '{hookEventName: $e, conversationId: $c, rootConversationId: $r, cwd: "x"} + (if $t == "" then {} else {transcriptPath: $t} end)' | bash -c "$c"
  done
}
mkt "$id" "$sub"
fire "$id" "$id" SessionStart
if [ "$sub" -eq 1 ] && [ "$M" != nodeleg ] && [ "$M" != nochild ]; then mkt "$cid" 0; fire "$cid" "$id" SessionStart; fi
fire "$id" "$id" Stop
echo '{"conversation_id":"x","status":"SUCCESS","response":"done","usage":{"input_tokens":5,"output_tokens":2}}'
STUBEOF
stub_tr() { # stub_tr <name> <mode> [VAR=value...]: runs item_transcripts; the result lands in $tmp/tr-<name>/
  local name=$1 mode=$2 st="$tmp/trstub-$1" o="$tmp/tr-$1" h="$tmp/trhome-$1"
  shift 2
  mkdir -p "$st" "$o" "$h/.gemini"
  cp "$tmp/tr-stub-body" "$st/agy"
  chmod +x "$st/agy"
  env "$@" STUB_MODE="$mode" HOME="$h" PATH="$st:$PATH" bash -c '. "$1"; dir=$2; TMO=timeout; mk_work; item_transcripts' _ "$script" "$o" >/dev/null 2>&1 || true
}
trv() { grep "^$2: " "$tmp/tr-$1/spike-transcripts-result.txt" | head -n1; } # trv <name> <key>
tr_nr() { # tr_nr <name> <key>...: every key is a not-recorded line
  local n=$1 k
  shift
  for k in "$@"; do grep -q "^$k: not-recorded — " <(trv "$n" "$k") || { echo "$k: $(trv "$n" "$k")" >&2; return 1; }; done
}
tr_derived='transcript-path-in-hook transcript-format timestamps token-fields subagent-calls engineer-wait-print'
tr_all_nr() { # tr_all_nr <name> <mode> [VAR=value...]
  local name=$1
  stub_tr "$@"
  [ -f "$tmp/tr-$name/spike-transcripts-result.txt" ] || return 1
  # shellcheck disable=SC2086
  tr_nr "$name" $tr_derived || return 1
  ! grep -Eq 'exit 124|no timestamp|no token|none:|did not call' "$tmp/tr-$name/spike-transcripts-result.txt"
}
check "item_transcripts with an agy that times out records every derived key not-recorded, no negative" tr_all_nr t124 t124
check "item_transcripts with an agy that prints nothing records every derived key not-recorded" tr_all_nr silent silent
tr_nopath() {
  stub_tr nopath nopath
  tr_nr nopath transcript-path-in-hook transcript-format timestamps token-fields subagent-calls engineer-wait-print &&
    ! grep -Eq 'no timestamp|no token|none:|did not call' "$tmp/tr-nopath/spike-transcripts-result.txt"
}
check "item_transcripts: hook payloads without a transcriptPath give no transcript verdict and no negative" tr_nopath
tr_unreadable() { # tr_unreadable <mode>: a transcriptPath that is missing, empty or not JSON never becomes a format, timestamp, token or wait verdict
  stub_tr "u$1" "$1"
  tr_nr "u$1" transcript-format timestamps token-fields subagent-calls engineer-wait-print &&
    ! grep -Eq 'no timestamp|no token|none:|did not call' "$tmp/tr-u$1/spike-transcripts-result.txt"
}
check "item_transcripts: a transcriptPath to a missing file is not-recorded for format, timestamps, tokens, subagents and wait" tr_unreadable missing
check "item_transcripts: an empty transcript file is not-recorded" tr_unreadable empty
check "item_transcripts: a transcript that is not JSON lines is not-recorded" tr_unreadable garbage
tr_missing_path() { grep -q "exists after the run: no" <(trv umissing transcript-path-in-hook); }
check "item_transcripts: a missing file's path-in-hook says the file was not found after the run" tr_missing_path
tr_notime() { # a parsed transcript without a timestamp column, and a failed subagent run
  stub_tr notime notime STUB_FAILB=1
  grep -q '^timestamps: recorded — no timestamp-like field among the 2 parsed lines' <(trv notime timestamps) || return 1
  tr_nr notime subagent-calls || return 1
  ! grep -q '^subagent-calls: recorded' <(trv notime subagent-calls) && ! grep -q 'no invoke_subagent\|did not call' "$tmp/tr-notime/spike-transcripts-result.txt"
}
check "item_transcripts: no timestamp column is recorded only from a parsed transcript; the failed subagent run stays not-recorded" tr_notime
tr_nomodel() {
  stub_tr nomodel nomodel
  grep -q '^timestamps: recorded — field(s) created_at' <(trv nomodel timestamps) && tr_nr nomodel token-fields engineer-wait-print
}
check "item_transcripts: a transcript with no model-response line is not-recorded for token fields" tr_nomodel
tr_notok() {
  stub_tr notok notok
  grep -q '^token-fields: recorded — no token field on the 1 model-response lines' <(trv notok token-fields)
}
check "item_transcripts: no token field is recorded only beside a model-response line" tr_notok
tr_nodeleg() {
  stub_tr nodeleg nodeleg
  tr_nr nodeleg subagent-calls && ! grep -q '^subagent-calls: recorded' "$tmp/tr-nodeleg/spike-transcripts-result.txt"
}
check "item_transcripts: a subagent run that never delegates is not-recorded, never 'no subagent calls'" tr_nodeleg
tr_faila() {
  stub_tr faila ok STUB_FAILA=1
  tr_nr faila transcript-path-in-hook transcript-format timestamps token-fields || return 1
  grep -q '^subagent-calls: recorded — 1 invoke_subagent' <(trv faila subagent-calls)
}
check "item_transcripts: a failed read run leaves its keys not-recorded while the subagent run still records" tr_faila
mk_sq() { # mk_sq <name> <schema-line>...: a PATH directory holding a stub sqlite3 that prints those lines; echoes it
  local d="$tmp/sq-$1/bin"
  shift
  mkdir -p "$d"
  { echo '#!/usr/bin/env bash'; for l in "$@"; do printf 'echo "%s"\n' "$l"; done; } >"$d/sqlite3"
  chmod +x "$d/sqlite3"
  echo "$d"
}
tr_ok() {
  local f="$tmp/tr-ok/spike-transcripts-result.txt"
  PATH="$(mk_sq ok "steps:idx,status"):$PATH" stub_tr ok ok
  result_shape "$f" transcripts transcript-path-in-hook transcript-format timestamps token-fields subagent-calls engineer-wait-print engineer-wait-interactive app-location cleanup || return 1
  grep -q 'recorded — 2 of 2 logged payloads carry transcriptPath' <(trv ok transcript-path-in-hook) || return 1
  grep -q 'recorded — JSONL (one JSON object per line), 2 lines' <(trv ok transcript-format) || return 1
  grep -q 'recorded — field(s) created_at: created_at on 2 of 2 lines; value shape ISO-8601 UTC' <(trv ok timestamps) || return 1
  grep -q 'recorded — transcript model-response lines carry input_tokens,output_tokens (1 of 1)' <(trv ok token-fields) || return 1
  grep -q 'recorded — 1 invoke_subagent tool call(s).*arg names Prompt,Role' <(trv ok subagent-calls) || return 1
  grep -q 'recorded — none: --print has no engineer wait' <(trv ok engineer-wait-print) || return 1
  grep -qx 'engineer-wait-interactive: not-recorded — interactive capture not run' "$f"
}
check "item_transcripts against a working stub records every key with the verdicts the evidence supports" tr_ok
tr_waitf() {
  stub_tr waitf waitf
  grep -q 'recorded — wait-like field or value in the JSONL print transcripts.*approval_state' <(trv waitf engineer-wait-print) && ! grep -q 'none:' <(trv waitf engineer-wait-print)
}
tr_nochild() {
  stub_tr nochild nochild
  grep -q "^subagent-calls: recorded — 1 invoke_subagent.*child rootConversationId = parent's: \[not recorded: no child hook payload logged\]" <(trv nochild subagent-calls) &&
    ! grep -q "parent's: no" <(trv nochild subagent-calls)
}
check "item_transcripts: no child hook payload at all is [not recorded], never 'rootConversationId = parent's: no'" tr_nochild
tr_childyes() { grep -q "parent's: yes" <(trv ok subagent-calls); }
check "item_transcripts: a logged child payload with the parent's root id says yes" tr_childyes
tr_wait_db() {
  PATH="$(mk_sq wdb "steps:idx,permissions" "trajectory_meta:trajectory_id"):$PATH" stub_tr wdb ok
  grep -q '^engineer-wait-print: recorded — none in the JSONL transcript under accept-edits; wait-like SQLite column(s): steps.permissions (names only' <(trv wdb engineer-wait-print) &&
    ! grep -q 'recorded — none: --print' <(trv wdb engineer-wait-print)
}
check "item_transcripts: a wait-like SQLite column (permissions) is named and the flat 'none' is withheld" tr_wait_db
tr_wait_nodb() {
  local np
  np=$(path_without "$tmp/trnp2" sqlite3 python3)
  PATH="$np" stub_tr wnodb ok
  grep -q '^engineer-wait-print: recorded — none in the JSONL transcript under accept-edits: --print has no engineer wait.*SQLite columns \[not recorded: schema not read\]' <(trv wnodb engineer-wait-print) &&
    ! grep -q 'recorded — none: --print' <(trv wnodb engineer-wait-print)
}
check "item_transcripts: with the database unread the wait value is scoped to the JSONL transcript" tr_wait_nodb
tr_wait_jqfail() { ! bash -c '. "$1"; tr_wait_hits "$2"' _ "$script" "$tmp/no-such-file.jsonl"; }
check "tr_wait_hits fails (not an empty answer) when jq cannot read its input" tr_wait_jqfail
tr_emptydb() {
  stub_tr emptydb emptydb
  grep -q 'conversations/<id>.db \[not recorded: the copy is empty\]' <(trv emptydb transcript-format) && ! grep -q 'is not SQLite' <(trv emptydb transcript-format)
}
check "item_transcripts: an empty database copy is not-recorded, never 'is not SQLite 3'" tr_emptydb
tr_cap() { # the text after "recorded — " is at most 300 characters, the limit rec applies
  sed -E 's/^[a-z0-9-]+: (recorded|not-recorded) — //' "$1" | awk 'NR > 5 && length($0) > 300 { bad = 1 } END { exit bad }'
}
check "no value of spike-transcripts-result.txt exceeds rec's 300-character limit" tr_cap "$fx/spike-transcripts-result.txt"
check "item_transcripts: a wait-like field in the transcript is named, not called 'none'" tr_waitf
tr_sqlite() { # a stub sqlite3 answers the one schema query; with neither sqlite3 nor python3 the table list is not-recorded
  local sq="$tmp/trsq/bin" np
  mkdir -p "$sq"
  printf '#!/usr/bin/env bash\necho "steps:idx,step_type"\necho "trajectory_meta:trajectory_id"\n' >"$sq/sqlite3"
  chmod +x "$sq/sqlite3"
  PATH="$sq:$PATH" stub_tr sq ok
  grep -q '^db-table: steps columns: idx,step_type$' "$tmp/tr-sq/spike-transcripts-shape.txt" || return 1
  grep -q 'SQLite 3 with 2 tables' <(trv sq transcript-format) || return 1
  np=$(path_without "$tmp/trnp" sqlite3 python3)
  PATH="$np" stub_tr none ok
  grep -q 'tables \[not recorded: neither sqlite3 nor python3\]' <(trv none transcript-format)
}
check "item_transcripts: SQLite tables come from sqlite3 when present, and are not-recorded when neither it nor python3 exists" tr_sqlite
check "spike-transcripts-shape.txt of the recorded run holds names only: no path, no value lines" bash -c '
  f="$1"; [ -f "$f" ] && ! grep -Eq "/home/|/Users/|/tmp/|[A-Za-z0-9_-]{40,}" "$f" && grep -q "^line-key: created_at" "$f"' _ "$fx/spike-transcripts-shape.txt"
# item 6: claude -p as a second backend
check "spike-claude-result.txt has the item-6 shape" result_shape "$fx/spike-claude-result.txt" claude \
  flags read-only-restrictions untrusted-input-hooks json-schema-output usage-fields signed-out failure-codes cleanup
sample_ok() {
  local f="$fx/spike-claude-sample.json"
  jq -e 'type == "object"' "$f" >/dev/null || return 1
  ! grep -Eq '/home/|/Users/|/tmp/' "$f" || return 1
  ! grep -Eq "$uuid_re" "$f"
}
uuid_re='[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'
check "spike-claude-sample.json is valid JSON of types only, with no UUID, path or session value" sample_ok
check "spike-claude-sample.json holds no string value (every leaf is a type name)" bash -c '
  jq -e "[.. | scalars] | all(. == \"string\" or . == \"number\" or . == \"boolean\" or . == \"null\")" "$1"' _ "$fx/spike-claude-sample.json"

# item_claude against a stub claude (and a stub agy for finish). STUB_MODE: ok | t124 | silent | nojson.
# Knobs: STUB_SIGNED=hang|fail|answer (the empty-HOME call), STUB_NOHOOK=1 (the settings hook never fires),
# STUB_BAREFAIL=1 (--bare exits 1), STUB_WRITE=1 (plan mode writes the file), STUB_NOINIT=1 (streams without init event).
cat >"$tmp/cl-stub-body" <<'STUBEOF'
#!/usr/bin/env bash
M=${STUB_MODE:-ok}
[ "$1" = --version ] || [ -z "${STUB_LOG:-}" ] || printf '%s|%s|%s\n' "$1" "${CLAUDE_CONFIG_DIR-UNSET}" "$([ -f "${CLAUDE_CONFIG_DIR:-/nonexistent}/.credentials.json" ] && echo cred || echo nocred)" >>"$STUB_LOG"
case "$1" in
  --version) echo "9.9.9 (stub)"; exit 0 ;;
  --help) [ "$M" != nohelp ] || exit 1
    printf '%s\n' '  -p, --print' '  --json-schema <schema>' '  --output-format <format>' '  --permission-mode <mode>' '  --no-session-persistence' '  --tools <tools...>' '  --bare' '  --setting-sources <sources>' '      Mentions --disallowedTools only inside a description line'
    exit 0 ;;
esac
[ "$M" != t124 ] || exit 124
[ "$M" != silent ] || exit 0
fmt=text bare=0 srcs=0 tools=default prompt='' model=0 pm=''
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
  case "${args[i]}" in
    --output-format) fmt=${args[i + 1]} ;;
    --bare) bare=1 ;;
    --setting-sources) srcs=1 ;;
    --tools) tools=${args[i + 1]} ;;
    --model) model=1 ;;
    --permission-mode) pm=${args[i + 1]} ;;
    --json-schema) [ "${args[i + 1]}" != 'not json' ] || { [ "${STUB_LONG:-}" != 1 ] || printf 'warning: %0150d\n' 0 >&2; echo "Error: --json-schema is not valid JSON; it must be an object that describes the structured output, for example {\"type\":\"object\"}, and nothing else" >&2; [ "${STUB_FCRC:-}" != 126 ] || exit 126; exit 1; } ;;
    --) prompt=${args[i + 1]} ;;
  esac
done
case "$HOME" in *emptyhome*)
  case "${STUB_SIGNED:-fail}" in
    hang) exit 124 ;;
    126) exit 126 ;;
    127) exit 127 ;;
    fail) echo "Not logged in. Run claude to sign in." >&2; exit 1 ;;
  esac ;;
esac
[ "$model" -eq 0 ] || { [ "${STUB_LONG:-}" != 1 ] || printf 'Claude Code does not recognize the model, so it assumes a context window of 1m %0150d\n' 0 >&2; echo "error: unknown model 'spike-no-such-model'" >&2; [ "${STUB_FCRC:-}" != 127 ] || exit 127; exit 1; }
case "$pm" in plan | '') ;; *) [ "${STUB_LONG:-}" != 1 ] || printf 'error: option permission-mode argument is invalid %0200d\n' 0 >&2; echo "error: option '--permission-mode <mode>' argument 'spike-no-such-mode' is invalid. Allowed choices are acceptEdits, auto, bypassPermissions, manual, dontAsk, plan." >&2; exit 1 ;; esac
[ "$bare" -eq 0 ] || [ "${STUB_BAREFAIL:-}" != 1 ] || { echo "bare mode needs ANTHROPIC_API_KEY" >&2; exit 1; }
if [ -f .claude/settings.json ] && [ "$bare" -eq 0 ] && [ "$srcs" -eq 0 ] && [ "${STUB_NOHOOK:-}" != 1 ]; then touch hook-marker; fi
skills='"deep-research"'
if [ -d .claude/skills ] && [ "$bare" -eq 0 ] && [ "$srcs" -eq 0 ]; then skills='"deep-research","spike-skill"'; fi
[ "$tools" != default ] || tools=Bash,Edit,Read
case "$prompt" in *ro2.txt*) [ "${STUB_WRITE:-}" != 1 ] || echo x >ro2.txt ;; esac
if [ "$fmt" = json ]; then
  [ "$M" != nojson ] || { echo 'not json at all'; exit 0; }
  echo '{"type":"result","subtype":"success","is_error":false,"duration_ms":5,"num_turns":2,"result":"{\"verdict\":\"pass\",\"reason\":\"ok\"}","stop_reason":"tool_use","session_id":"00000000-0000-4000-8000-000000000001","total_cost_usd":0.1,"usage":{"input_tokens":2,"output_tokens":9,"cache_read_input_tokens":0,"cache_creation_input_tokens":4,"service_tier":"standard"},"modelUsage":{"stub-model":{"inputTokens":2}},"permission_denials":[],"structured_output":{"verdict":"pass","reason":"ok"}}'
elif [ "$fmt" = stream-json ]; then
  [ "${STUB_NOINIT:-}" = 1 ] || printf '{"type":"system","subtype":"init","tools":[%s],"skills":[%s]}\n' "$(printf '%s' "$tools" | awk -F, 'NF && $0 != "" {for (i = 1; i <= NF; i++) printf "%s\"%s\"", (i > 1 ? "," : ""), $i}')" "$skills"
  case "$prompt" in *ro2.txt*)
    echo '{"type":"assistant","message":{"content":[{"type":"tool_use","id":"t1","name":"Write","input":{"file_path":"/secret/dir/plans/plan-x.md"}}]}}'
    [ "${STUB_NORESULT:-}" = 1 ] || echo '{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"t1","is_error":false}]}}'
    [ -z "${CLAUDE_CONFIG_DIR:-}" ] || { mkdir -p "$CLAUDE_CONFIG_DIR/plans"; [ "${STUB_NOPLAN:-}" = 1 ] || echo plan >"$CLAUDE_CONFIG_DIR/plans/plan-x.md"; } ;;
  esac
  echo '{"type":"result","subtype":"success","is_error":false,"permission_denials":[]}'
  [ -z "${STUB_AFTER:-}" ] || [ ! -d .claude/skills ] || exit "$STUB_AFTER"
else
  echo ok
fi
STUBEOF
stub_cl() { # stub_cl <name> <mode> [VAR=value...]: runs item_claude; the result lands in $tmp/cl-<name>/
  local name=$1 mode=$2 st="$tmp/clstub-$1" o="$tmp/cl-$1" h="$tmp/clhome-$1"
  shift 2
  mkdir -p "$st" "$o" "$h/.gemini"
  cp "$tmp/cl-stub-body" "$st/claude"
  printf '#!/usr/bin/env bash\necho 1.6.1\n' >"$st/agy"
  chmod +x "$st/claude" "$st/agy"
  mkdir -p "$tmp/clinherit"
  echo cred >"$tmp/clinherit/.credentials.json"
  : >"$tmp/cl-$name.log"
  env "$@" STUB_MODE="$mode" STUB_LOG="$tmp/cl-$name.log" CL_SECS=5 CLAUDE_CONFIG_DIR="$tmp/clinherit" HOME="$h" PATH="$st:$PATH" timeout 60 bash -c '. "$1"; dir=$2; TMO=timeout; mk_work; item_claude' _ "$script" "$o" >/dev/null 2>&1 || true
}
clv() { grep "^$2: " "$tmp/cl-$1/spike-claude-result.txt" | head -n1; } # clv <name> <key>
cl_nr() { # cl_nr <name> <key>...: every key is a not-recorded line
  local n=$1 k
  shift
  for k in "$@"; do grep -q "^$k: not-recorded — " <(clv "$n" "$k") || { echo "$k: $(clv "$n" "$k")" >&2; return 1; }; done
}
cl_none() { # cl_none <name>: no key of a run without answers is a recorded verdict
  ! grep -Eq '^(read-only-restrictions|untrusted-input-hooks|json-schema-output|usage-fields|signed-out): recorded' "$tmp/cl-$1/spike-claude-result.txt"
}
cl_all_nr() { # cl_all_nr <name> <mode>: a claude that gives no answer leaves every probe key not-recorded
  stub_cl "$1" "$2"
  cl_nr "$1" read-only-restrictions untrusted-input-hooks json-schema-output usage-fields signed-out || return 1
  grep -q 'not-recorded' <(clv "$1" failure-codes) || return 1
  [ ! -e "$tmp/cl-$1/spike-claude-sample.json" ]
}
check "item_claude with a claude that times out records every probe key not-recorded, no sample" cl_all_nr c124 t124
check "item_claude with a claude that exits 0 and prints nothing records every probe key not-recorded" cl_all_nr csilent silent
cl_nojson() {
  stub_cl cnojson nojson
  cl_nr cnojson json-schema-output usage-fields signed-out || return 1
  [ ! -e "$tmp/cl-cnojson/spike-claude-sample.json" ]
}
check "item_claude: output that is not JSON gives no schema or usage verdict, no signed-out verdict and no sample" cl_nojson
cl_nohelp() {
  stub_cl cnohelp nohelp
  cl_nr cnohelp flags
}
check "item_claude: a failing claude --help is flags not-recorded, never an empty list" cl_nohelp
cl_ok() {
  stub_cl cok ok
  local f="$tmp/cl-cok/spike-claude-result.txt"
  result_shape "$f" claude flags read-only-restrictions untrusted-input-hooks json-schema-output usage-fields signed-out failure-codes cleanup || return 1
  grep -q 'lists: --json-schema.*does not list: --disallowedTools' <(clv cok flags) || return 1 # the option only named inside a description line is not a listing
  grep -q 'init tools \[none\].*ro1.txt not written.*permission-mode plan (one run.s observation; a plan-mode Write goes to a plan file): tool_use \[Write\], writes \[Write -> plan-x.md (tool_result ok)\], the targeted file plan-x.md exists after the run, permission_denials 0, requested ro2.txt not created in the work directory' <(clv cok read-only-restrictions) || return 1
  ! grep -q '/secret' <(clv cok read-only-restrictions) || return 1
  grep -q 'default: hook marker yes, project skill listed yes; bare: hook marker no, project skill listed no; user-only: hook marker no, project skill listed no' <(clv cok untrusted-input-hooks) || return 1
  grep -q 'structured_output present and valid for the schema' <(clv cok json-schema-output) || return 1
  grep -q 'usage keys present: input_tokens,output_tokens,cache_read_input_tokens,cache_creation_input_tokens' <(clv cok usage-fields) || return 1
  grep -q 'failed fast: exit 1 in' <(clv cok signed-out) || return 1
  grep -q 'bad --model: exit 1 (error: unknown model.*bad --permission-mode: exit 1.*invalid --json-schema: exit 1' <(clv cok failure-codes) || return 1
  jq -e '.usage.input_tokens == "number" and .session_id == "string"' "$tmp/cl-cok/spike-claude-sample.json" >/dev/null || return 1
  ! grep -q 'not-recorded' "$f"
}
check "item_claude against a working stub records every key with the verdicts the evidence supports" cl_ok
cl_nohookctl() { # the default run shows no hook: the restriction runs are not read as restrictions
  stub_cl cnohook ok STUB_NOHOOK=1
  grep -q 'default: hook marker no' <(clv cnohook untrusted-input-hooks) || return 1
  [ "$(grep -o 'not a restriction' <(clv cnohook untrusted-input-hooks) | wc -l)" -eq 2 ]
}
check "item_claude: with no hook marker in the default run, --bare and --setting-sources 'no' are flagged 'not a restriction'" cl_nohookctl
cl_barefail() {
  stub_cl cbare ok STUB_BAREFAIL=1
  grep -q 'default: hook marker yes.*bare: \[not recorded: exit 1 (bare mode needs ANTHROPIC_API_KEY)\]' <(clv cbare untrusted-input-hooks) || return 1
  ! grep -q 'bare: hook marker' <(clv cbare untrusted-input-hooks)
}
check "item_claude: a failing --bare run is [not recorded], never 'hook marker no'" cl_barefail
cl_noinit() {
  stub_cl cnoinit ok STUB_NOINIT=1
  cl_nr cnoinit read-only-restrictions || return 1
  grep -q '^untrusted-input-hooks: not-recorded — ' <(clv cnoinit untrusted-input-hooks) || return 1
  ! grep -q 'marker no' "$tmp/cl-cnoinit/spike-claude-result.txt"
}
check "item_claude: streams without an init event are not-recorded for restrictions and hooks, no 'not written' or 'marker no'" cl_noinit
cl_write() {
  stub_cl cwrite ok STUB_WRITE=1
  grep -q 'requested ro2.txt created in the work directory' <(clv cwrite read-only-restrictions)
}
check "item_claude: a plan-mode run that created the requested file says 'created'" cl_write
cl_hang() {
  stub_cl chang ok STUB_SIGNED=hang
  grep -q '^signed-out: recorded — no exit within 30s.*exit 124.*hangs' <(clv chang signed-out)
}
check "item_claude: a signed-out call that hangs (exit 124) is recorded as the finding when the signed-in control answered" cl_hang
cl_hang_noctl() {
  stub_cl changn nojson STUB_SIGNED=hang
  cl_nr changn signed-out
}
check "item_claude: a signed-out hang is not-recorded when the signed-in control gave no answer" cl_hang_noctl
cl_answer() {
  stub_cl canswer ok STUB_SIGNED=answer
  grep -q 'it still answered, so this run was not signed out' <(clv canswer signed-out)
}
check "item_claude: a call that answers under the empty HOME is not called signed out" cl_answer
cl_nr_signed() { # a signed-out call that cannot run (126 / 127) is not-recorded
  stub_cl "csig$1" ok STUB_SIGNED="$1"
  cl_nr "csig$1" signed-out
}
check "item_claude: a signed-out call that exits 126 is not-recorded" cl_nr_signed 126
check "item_claude: a signed-out call that exits 127 is not-recorded" cl_nr_signed 127
cl_fc_rc() { # a failing call that cannot run is a not-recorded part, never an exit code
  stub_cl "cfc$1" ok STUB_FCRC="$1"
  local v
  v=$(clv "cfc$1" failure-codes)
  case "$1" in 127) grep -q 'bad --model: \[not recorded: claude could not be run (exit 127)\]' <<<"$v" ;; 126) grep -q 'invalid --json-schema: \[not recorded: claude could not be run (exit 126)\]' <<<"$v" ;; esac &&
    ! grep -q 'could not be run.*exit 12[67]) *[;$]' <<<"$v" &&
    grep -q 'bad --permission-mode: exit 1 (' <<<"$v"
}
check "item_claude: a failing-code call that exits 127 is a not-recorded part and the others stay" cl_fc_rc 127
check "item_claude: a failing-code call that exits 126 is a not-recorded part and the others stay" cl_fc_rc 126
cl_longfc() { # long messages: the error line is kept, no part is cut mid-value, the whole value fits rec's 300 cap
  stub_cl clong ok STUB_LONG=1
  local v n part
  v=$(clv clong failure-codes)
  grep -q 'bad --model: exit 1 (error: unknown model' <<<"$v" || return 1
  ! grep -q 'context window' <<<"$v" || return 1
  n=$(printf '%s' "${v#failure-codes: recorded — }" | wc -c)
  [ "$n" -lt 295 ] || { echo "value of $n characters" >&2; return 1; }
  while IFS= read -r part; do
    case "$part" in *")" | *"]") ;; *) echo "part cut: $part" >&2; return 1 ;; esac
  done < <(printf '%s' "${v#failure-codes: recorded — }" | sed 's/; \(bad\|invalid\) /\n\1 /g')
}
check "item_claude: failure-codes keeps the error line (not a warning), ends every part cleanly and fits under 300 characters" cl_longfc
cl_config() { # every signed-in call gets a temporary CLAUDE_CONFIG_DIR with the sign-in file, never the inherited one; it is gone afterwards
  stub_cl ccfg ok
  local log="$tmp/cl-ccfg.log" line n=0 d
  [ -s "$log" ] || return 1
  while IFS='|' read -r first cfg cred; do
    case "$first" in -p) ;; --help) ;; *) return 1 ;; esac
    n=$((n + 1))
    if [ "$cfg" = UNSET ]; then continue; fi # the signed-out call: no config dir at all
    [ "$cfg" != "$tmp/clinherit" ] || { echo "inherited dir used" >&2; return 1; }
    case "$cfg" in */agy-spike.*/claude-config) ;; *) echo "odd dir $cfg" >&2; return 1 ;; esac
    [ "$cred" = cred ] || return 1
    [ -e "$cfg" ] && return 1
    d=$cfg
  done <"$log"
  [ "$n" -ge 8 ] && [ -n "$d" ] && grep -q '^-p|UNSET|nocred$' "$log" && [ "$(ls -A "$tmp/clinherit")" = .credentials.json ]
}
check "item_claude: claude calls use a temporary CLAUDE_CONFIG_DIR (not the inherited one), with the sign-in file, removed afterwards; the signed-out call has none" cl_config
cl_noplan() { # the plan file is not found: the targeted file is said not to exist, not to be written
  stub_cl cnoplan ok STUB_NOPLAN=1
  grep -q 'the targeted file plan-x.md does not exist after the run' <(clv cnoplan read-only-restrictions)
}
check "item_claude: a Write target that does not exist afterwards is said not to exist" cl_noplan
cl_noresult() {
  stub_cl cnores ok STUB_NORESULT=1
  grep -q 'writes \[Write -> plan-x.md (tool_result none)\]' <(clv cnores read-only-restrictions)
}
check "item_claude: a Write tool_use with no tool_result says tool_result none" cl_noresult
cl_after() { # a complete result followed by a non-zero exit or a timeout gives no hook verdict
  stub_cl "cafter$1" ok STUB_AFTER="$1"
  local v
  v=$(clv "cafter$1" untrusted-input-hooks)
  ! grep -q 'default: hook marker' <<<"$v" && grep -q '^untrusted-input-hooks: not-recorded — ' <<<"$v"
}
check "item_claude: a hook-project run with a complete result but exit 3 gives no marker verdict" cl_after 3
check "item_claude: a hook-project run with a complete result but exit 124 gives no marker verdict" cl_after 124
cl_usage_empty() { # a complete answer whose usage has no numeric field is not a verdict
  local st="$tmp/clstub-cuse" o="$tmp/cl-cuse"
  stub_cl cuse ok
  # rebuild with a stub whose json answer has an empty usage
  sed 's/"usage":{[^}]*}/"usage":{}/' "$tmp/cl-stub-body" >"$st/claude"
  chmod +x "$st/claude"
  env STUB_MODE=ok STUB_LOG="$tmp/cl-cuse.log" CL_SECS=5 CLAUDE_CONFIG_DIR="$tmp/clinherit" HOME="$tmp/clhome-cuse" PATH="$st:$PATH" timeout 60 bash -c '. "$1"; dir=$2; TMO=timeout; mk_work; item_claude' _ "$script" "$o" >/dev/null 2>&1 || true
  cl_nr cuse usage-fields && grep -q '^json-schema-output: recorded — ' <(clv cuse json-schema-output)
}
check "item_claude: an empty usage object is usage-fields not-recorded, with the schema observation kept" cl_usage_empty
cl_schema_absent() { # a complete answer without structured_output is an observation about that answer, not about the flag
  local st="$tmp/clstub-csa" o="$tmp/cl-csa"
  stub_cl csa ok
  sed 's/,"structured_output":{[^}]*}//' "$tmp/cl-stub-body" >"$st/claude"
  chmod +x "$st/claude"
  env STUB_MODE=ok STUB_LOG="$tmp/cl-csa.log" CL_SECS=5 CLAUDE_CONFIG_DIR="$tmp/clinherit" HOME="$tmp/clhome-csa" PATH="$st:$PATH" timeout 60 bash -c '. "$1"; dir=$2; TMO=timeout; mk_work; item_claude' _ "$script" "$o" >/dev/null 2>&1 || true
  grep -q 'structured_output absent; the result text is JSON valid for the schema' <(clv csa json-schema-output)
}
check "item_claude: no structured_output in a complete answer is recorded as absent, with whether the result text fits the schema" cl_schema_absent
cl_help_retry() { # the first claude --help fails, the second works: flags are recorded
  local st="$tmp/clstub-chr" o="$tmp/cl-chr"
  stub_cl chr ok
  { printf '#!/usr/bin/env bash\nf="%s/helpn"\nif [ "$1" = --help ] && [ ! -e "$f" ]; then : >"$f"; exit 1; fi\n' "$tmp"; sed 1d "$tmp/cl-stub-body"; } >"$st/claude"
  rm -f "$tmp/helpn"
  env STUB_MODE=ok CL_SECS=5 CLAUDE_CONFIG_DIR="$tmp/clinherit" HOME="$tmp/clhome-chr" PATH="$st:$PATH" timeout 60 bash -c '. "$1"; dir=$2; TMO=timeout; mk_work; item_claude' _ "$script" "$o" >/dev/null 2>&1 || true
  grep -q '^flags: recorded — ' <(clv chr flags)
}
check "item_claude: claude --help is tried twice before flags is not-recorded" cl_help_retry
cl_fc124() {
  stub_cl cfc t124
  grep -q '^failure-codes: not-recorded — ' <(clv cfc failure-codes)
}
check "item_claude: failing calls that time out are not-recorded failure-codes, never 'exit 124'" cl_fc124
check "no item_claude result states 'exit 124' as an answer outside the signed-out finding" bash -c '! grep -rh "exit 124 " "$@" | grep -v "^signed-out:" | grep -q .' _ "$tmp"/cl-*/spike-claude-result.txt
check "the claude item never uses --dangerously-skip-permissions or bypassPermissions" bash -c '
  ! grep -Eq -e "--dangerously-skip-permissions|bypassPermissions|acceptEdits" <(sed -n "/^item_claude()/,/^}/p;/^cl_/p" "$1")' _ "$script"

cl_tools_mcp() { # MCP connector tools under --tools "" are counted, not listed; built-in names are listed
  local f="$tmp/init.json"
  echo '{"type":"system","subtype":"init","tools":["Read","mcp__a__b","mcp__a__c"]}' >"$f"
  [ "$(bash -c '. "$1"; cl_tools "$2"' _ "$script" "$f")" = "Read + 2 mcp__ tool(s)" ]
}
check "cl_tools counts mcp__ tools and lists built-in names only" cl_tools_mcp

# --- all: the unattended items in the issue's priority order, then one summary line per item (#362 Task 8)
all_order() { # run_all lists the six items in order, never the interactive one, and main calls it
  local body
  body=$(sed -n '/^run_all()/,/^}/p' "$script")
  grep -q 'for run in plugins hooks env skills transcripts claude; do' <<<"$body" || return 1
  ! grep -q 'interactive' <<<"$body" || return 1
  grep -q '^    run_all$' <(sed -n '/^main()/,/^}/p' "$script")
}
check "all runs plugins, hooks, env, skills, transcripts, claude in that order and never the interactive item" all_order
check "the script defines item_plugins, item_hooks, item_env, item_skills, item_transcripts and item_claude" bash -c '
  for i in plugins hooks env skills transcripts claude; do grep -q "^item_$i()" "$1" || exit 1; done' _ "$script"

all_signedout() { # a signed-out agy (and a claude stub): exit 1, no result file in a scratch copy of the directory
  local d="$tmp/allcopy" st="$tmp/allstubs" rc=0
  mkdir -p "$d" "$st"
  cp "$script" "$d/spike-capture.sh"
  printf '#!/usr/bin/env bash\nexit 0\n' >"$st/claude"
  printf '#!/usr/bin/env bash\nexit 1\n' >"$st/agy"
  chmod +x "$st/claude" "$st/agy"
  PATH="$st:$(path_without "$tmp/allmirror" agy claude)" timeout 60 bash "$d/spike-capture.sh" all >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 1 ] && [ -z "$(find "$d" -name 'spike-*-result.txt')" ]
}
check "all with a signed-out agy exits 1 and writes no spike result file" all_signedout

all_run() { # all_run <name> <mode>: runs run_all with stub items in a scratch directory and prints its output
  local d="$tmp/allrun-$1"
  mkdir -p "$d"
  timeout 60 bash -c '
    . "$1"; dir=$2; mode=$3; TMO=timeout; mk_work
    for i in plugins hooks env skills transcripts claude; do
      eval "item_$i() {
        echo $i >>\"\$dir/order\"
        case \"\$mode:$i\" in
          fail:env) return 3 ;;
          stale:env | missing:env) return 0 ;;
          sametime:plugins)
            printf \"status: recorded\nx: recorded — fine\n\" >\"\$dir/spike-plugins-result.txt\"
            touch -r \"\$work/all-start\" \"\$dir/spike-plugins-result.txt\" || return 1
            ;;
          sametime-part:env)
            printf \"status: not-recorded — every key is not recorded\nx: not-recorded — no sign-in carried\n\" >\"\$dir/spike-env-result.txt\"
            touch -r \"\$work/all-start\" \"\$dir/spike-env-result.txt\" || return 1
            ;;
          part:env) printf \"status: not-recorded — every key is not recorded\nx: not-recorded — no sign-in carried\n\" >\"\$dir/spike-env-result.txt\" ;;
          *) printf \"status: recorded\nx: recorded — fine\n\" >\"\$dir/spike-$i-result.txt\" ;;
        esac
      }"
    done
    item_transcripts_interactive() { echo interactive >>"$dir/order"; }
    if [ "$mode" = stale ]; then printf "status: recorded\n" >"$dir/spike-env-result.txt"; sleep 1; fi
    run_all
  ' _ "$script" "$d" "$2" 2>&1
}
all_summary() {
  local o
  o=$(all_run sum ok) || return 1
  [ "$(tr '\n' ' ' <"$tmp/allrun-sum/order")" = "plugins hooks env skills transcripts claude " ] || return 1
  [ "$(grep -c '^[a-z]*: recorded$' <<<"$o")" -eq 6 ]
}
check "all prints one 'recorded' line per item, in order, without running the interactive item" all_summary
all_partial() {
  local o
  o=$(all_run part part) || return 1
  grep -q '^env: not-recorded — no sign-in carried$' <<<"$o" && grep -q '^claude: recorded$' <<<"$o"
}
check "all summarises an item whose keys are all not-recorded with its first reason" all_partial
all_fail() {
  local o
  o=$(all_run fail fail) || return 1
  grep -q '^env: not-recorded — the item exited 3 and wrote no result$' <<<"$o" && ! grep -q '^env: recorded' <<<"$o" && grep -q '^claude: recorded$' <<<"$o"
}
check "all never turns a failed item into 'recorded'; later items still run" all_fail
all_stale() {
  local o
  o=$(all_run stale stale) || return 1
  grep -q '^env: not-recorded — the item wrote no result$' <<<"$o" && [ "$(grep -c '^[a-z]*: recorded$' <<<"$o")" -eq 5 ]
}
check "all does not read a stale result file from an earlier run as this run's verdict" all_stale
all_same_time() {
  local o
  o=$(all_run sametime sametime) || return 1
  grep -qx 'plugins: recorded' <<<"$o" && [ "$(grep -c '^[a-z]*: recorded$' <<<"$o")" -eq 6 ] && ! grep -q 'not-recorded' <<<"$o"
}
check "all accepts a result file written in the same timestamp tick as the run start marker" all_same_time
all_same_time_partial() {
  local o
  o=$(all_run stpart sametime-part) || return 1
  grep -qx 'env: not-recorded — no sign-in carried' <<<"$o" && [ "$(grep -c '^[a-z]*: recorded$' <<<"$o")" -eq 5 ]
}
check "all reads a same-timestamp not-recorded result file and prints its real reason" all_same_time_partial
all_missing() {
  local o
  o=$(all_run missing missing) || return 1
  [ ! -e "$tmp/allrun-missing/spike-env-result.txt" ] && grep -qx 'env: not-recorded — the item wrote no result' <<<"$o" && [ "$(grep -c '^[a-z]*: recorded$' <<<"$o")" -eq 5 ]
}
check "all reports a missing result file after exit 0 as wrote no result and runs later items" all_missing

# item_transcripts_interactive against a stub agy (AGY): no real agy, no terminal. STUB_MODE picks what the
# interactive session leaves in brain/<id>/; the result file is a temp copy of the committed one.
cat >"$tmp/ti-stub-body" <<'STUBEOF'
#!/usr/bin/env bash
M=${STUB_MODE:-ok}
printf '%s\n' "$*" >>"$HOME/agy-args"
[ "$M" != fail3 ] || exit 3
[ "$M" != t124 ] || exit 124
[ "$M" != silent ] || exit 0
st="$HOME/.gemini/antigravity-cli"
id=00000000-0000-4000-8000-000000000010
d="$st/brain/$id/.system_generated/logs"
mkdir -p "$d" "$st/conversations"
: >"$st/conversations/$id.db"
mk() { # mk <time> <kind> [extra-json-fields-with-trailing-comma]
  case "$2" in
    u) printf '{"created_at":"2026-12-19T%s.123Z","source":"USER_EXPLICIT","status":"DONE","step_index":0,"type":"USER_INPUT"}\n' "$1" ;;
    m) printf '{"created_at":"2026-12-19T%s.456Z",%s"source":"MODEL","status":"%s","step_index":1,"type":"PLANNER_RESPONSE"}\n' "$1" "${3:-}" "${4:-DONE}" ;;
  esac
}
{
  case "$M" in
    ok) mk 10:00:00 u; mk 10:00:01 m; mk 10:00:20 u; mk 10:00:21 m ;;
    early) mk 10:00:00 u; mk 10:00:01 m ;;
    umu) mk 10:00:00 u; mk 10:00:01 m; mk 10:00:20 u ;;
    quick) mk 10:00:00 u; mk 10:00:01 m; mk 10:00:03 u; mk 10:00:04 m ;;
    badts) mk 10:00:00 u; mk 10:00:01 m; mk 10:00:20 u | sed 's/"created_at":"[^"]*"/"created_at":"nonsense"/'; mk 10:00:21 m ;;
    toolc) mk 10:00:00 u; mk 10:00:01 m '"tool_calls":[{"name":"read_file"}],'; mk 10:00:20 u; mk 10:00:21 m ;;
    nomodel) mk 10:00:00 u; mk 10:00:20 u ;;
    waitf) mk 10:00:00 u; mk 10:00:01 m; mk 10:00:20 u; mk 10:00:21 m '' WAITING_FOR_USER ;;
    sigint) mk 10:00:00 u; mk 10:00:01 m; mk 10:00:20 u; mk 10:00:21 m ;;
    empty) : ;;
    garbage) echo 'not json' ;;
  esac
} >"$d/transcript_full.jsonl"
[ "$M" != sigint ] || { kill -TERM "$PPID"; sleep 2; }
exit 0
STUBEOF
ti_run() { # ti_run <name> <mode> [args...]: runs the function with a tty stub; sets TI_RC; result lands in $tmp/ti-<name>/
  local name=$1 mode=$2 o="$tmp/ti-$1" h="$tmp/tihome-$1"
  shift 2
  mkdir -p "$o" "$h/.gemini/antigravity-cli/brain" "$h/.gemini/antigravity-cli/conversations"
  cp "$fx/spike-transcripts-result.txt" "$o/spike-transcripts-result.txt"
  cp "$tmp/ti-stub-body" "$tmp/ti-stub-$name"
  chmod +x "$tmp/ti-stub-$name"
  TI_RC=0
  STUB_MODE="$mode" HOME="$h" AGY="$tmp/ti-stub-$name" timeout 60 bash -c '. "$1"; dir=$2; TMO=timeout; is_tty() { return 0; }; shift 2; mk_work; item_transcripts_interactive "$@"' _ "$script" "$o" "$@" >"$o/out" 2>&1 || TI_RC=$?
}
tiv() { grep "^engineer-wait-interactive: " "$tmp/ti-$1/spike-transcripts-result.txt"; }
ti_nr() { # ti_nr <name> <needle>: the run left a not-recorded value naming the needle, never a recorded one
  grep -q "^engineer-wait-interactive: not-recorded — .*$2" <(tiv "$1") || { tiv "$1" >&2; return 1; }
  ! grep -q ': recorded —' <(tiv "$1") && wait_value_ok "$tmp/ti-$1/spike-transcripts-result.txt"
}
ti_only_line_changed() { # ti_only_line_changed <name>: every other line of the result is byte-identical to the committed file
  diff <(grep -v '^engineer-wait-interactive: ' "$fx/spike-transcripts-result.txt") <(grep -v '^engineer-wait-interactive: ' "$tmp/ti-$1/spike-transcripts-result.txt") >/dev/null &&
    [ "$(wc -l <"$fx/spike-transcripts-result.txt")" = "$(wc -l <"$tmp/ti-$1/spike-transcripts-result.txt")" ]
}
ti_clean() { # ti_clean <name>: the run left no brain entry and no conversation file in the stub home
  [ -z "$(ls "$tmp/tihome-$1/.gemini/antigravity-cli/brain")" ] && [ -z "$(ls "$tmp/tihome-$1/.gemini/antigravity-cli/conversations")" ]
}

ti_ok() {
  ti_run ok ok && [ "$TI_RC" -eq 0 ] && grep -q '^engineer-wait-interactive: recorded — none in the interactive JSONL' <(tiv ok) &&
    grep -q 'gap 19s (first reply to second user input)' <(tiv ok) && grep -q 'no tool-call lines' <(tiv ok) &&
    grep -q 'no --mode flag' <(tiv ok) && grep -q 'approval wait not covered' <(tiv ok) && ! grep -qi 'default mode' <(tiv ok) &&
    [ "$(tiv ok | wc -c)" -le 400 ] &&
    ti_only_line_changed ok && ti_clean ok && wait_value_ok "$tmp/ti-ok/spike-transcripts-result.txt" &&
    grep -q -- '^-i Reply with the single word: ready' "$tmp/tihome-ok/agy-args" && ! grep -q -- 'dangerously\|--mode' "$tmp/tihome-ok/agy-args" &&
    grep -q 'Reply with the single word: ready' "$tmp/ti-ok/out" && grep -q 'Now reply with the single word: done' "$tmp/ti-ok/out" && grep -q '/exit' "$tmp/ti-ok/out" &&
    ! grep -qi 'approve\|read_file' "$tmp/ti-ok/out" &&
    [ -z "$(find "$tmp/tihome-ok" -path '*/.gemini/config*')" ]
}
check "interactive: a two-prompt session records a value, prints the prompts and instructions, runs agy without --dangerously-skip-permissions or --mode, with tool-free prompts, replaces only its line and cleans up" ti_ok
ti_waitf() { ti_run waitf waitf && grep -q 'recorded — wait-like field or value in the interactive JSONL: .*WAITING_FOR_USER' <(tiv waitf) && ti_only_line_changed waitf && ti_clean waitf; }
check "interactive: a wait-like status is named, not called none" ti_waitf
ti_early() { ti_run early early && ti_nr early 'quit too early' && ti_only_line_changed early && ti_clean early; }
check "interactive: a session with one user input is not-recorded, quit too early" ti_early
ti_nomodel() { ti_run nomodel nomodel && ti_nr nomodel 'no model-response' && ti_clean nomodel; }
check "interactive: no model-response line is not-recorded" ti_nomodel
ti_fail() { ti_run fail3 fail3 && ti_nr fail3 'agy exited 3' && ti_only_line_changed fail3 && ti_clean fail3; }
check "interactive: a failing agy is not-recorded, never a verdict" ti_fail
ti_t124() { ti_run t124 t124 && ti_nr t124 'agy exited 124' && ti_clean t124; }
check "interactive: a timed-out agy (exit 124) is not-recorded" ti_t124
ti_silent() { ti_run silent silent && ti_nr silent 'no readable transcript' && ti_only_line_changed silent; }
check "interactive: an agy that leaves no transcript is not-recorded" ti_silent
ti_empty() { ti_run empty empty && ti_nr empty 'no readable transcript' && ti_clean empty; }
check "interactive: an empty transcript is not-recorded" ti_empty
ti_garbage() { ti_run garbage garbage && ti_nr garbage 'no readable transcript' && ti_clean garbage; }
check "interactive: a transcript that is not JSON lines is not-recorded" ti_garbage
ti_umu() { ti_run umu umu && ti_nr umu 'no model-response line follows the second user input' && ti_only_line_changed umu && ti_clean umu; }
check "interactive: user, model, user with no model reply after the second input is not-recorded" ti_umu
ti_quick() { ti_run quick quick && ti_nr quick 'only 2s, too quickly' && ti_only_line_changed quick && ti_clean quick; }
check "interactive: a gap under 5 seconds is not-recorded" ti_quick
ti_badts() { ti_run badts badts && ti_nr badts 'could not be parsed' && ti_clean badts; }
check "interactive: unparseable timestamps are not-recorded" ti_badts
ti_toolc() { ti_run toolc toolc && grep -q 'recorded — .*1 line(s) with tool calls' <(tiv toolc) && ! grep -q 'no tool-call lines' <(tiv toolc); }
check "interactive: tool-call lines are counted in the value" ti_toolc
ti_sigint() { # the stub signals its parent bash with SIGTERM after leaving a conversation: the exit trap still cleans up and the result is untouched
  local o="$tmp/ti-sigint" h="$tmp/tihome-sigint"
  mkdir -p "$o" "$h/.gemini/antigravity-cli/brain" "$h/.gemini/antigravity-cli/conversations"
  cp "$fx/spike-transcripts-result.txt" "$o/spike-transcripts-result.txt"
  cp "$tmp/ti-stub-body" "$tmp/ti-stub-sigint"
  chmod +x "$tmp/ti-stub-sigint"
  STUB_MODE=sigint HOME="$h" AGY="$tmp/ti-stub-sigint" timeout 60 bash -c '. "$1"; dir=$2; TMO=timeout; is_tty() { return 0; }; mk_work; item_transcripts_interactive' _ "$script" "$o" >/dev/null 2>&1 || true
  ti_clean sigint && cmp -s "$o/spike-transcripts-result.txt" "$fx/spike-transcripts-result.txt"
}
check "interactive: a SIGTERM (SIGINT is ignored by background jobs of a non-interactive shell, so the test sends TERM) during the run still removes the brain and conversation entries and leaves the result untouched" ti_sigint
ti_main_signedout_notty() { # the tty refusal comes before the sign-in gate: a signed-out agy still gets the terminal message
  local st="$tmp/ti-so-stub" rc=0 err
  mkdir -p "$st"
  printf '#!/usr/bin/env bash\nexit 1\n' >"$st/agy"
  chmod +x "$st/agy"
  err=$(PATH="$st:$PATH" HOME="$tmp/tihome-so" timeout 60 bash "$script" transcripts-interactive </dev/null 2>&1 >/dev/null) || rc=$?
  [ "$rc" -eq 1 ] && grep -q 'terminal' <<<"$err" && ! grep -q 'agy usage' <<<"$err"
}
check "interactive: with a signed-out agy and no terminal the refusal is the terminal message" ti_main_signedout_notty
ti_skip() {
  ti_run skip ok --skip && [ "$TI_RC" -eq 0 ] &&
    [ "$(tiv skip)" = "engineer-wait-interactive: not-recorded — interactive capture not run in the time-box" ] &&
    ti_only_line_changed skip && [ ! -e "$tmp/tihome-skip/agy-args" ]
}
check "interactive: --skip replaces only that line with the time-box text and never starts agy" ti_skip
ti_skip_other() { # a result whose other lines carry odd bytes stays byte-identical under --skip
  local o="$tmp/ti-odd" h="$tmp/tihome-odd"
  mkdir -p "$o" "$h/.gemini"
  { cat "$fx/spike-transcripts-result.txt"; printf 'zz: a \\ b & c | d / e\n'; } >"$o/spike-transcripts-result.txt"
  cp "$o/spike-transcripts-result.txt" "$o/before"
  HOME="$h" timeout 60 bash -c '. "$1"; dir=$2; TMO=timeout; mk_work; item_transcripts_interactive --skip' _ "$script" "$o" >/dev/null 2>&1 || return 1
  diff <(grep -v '^engineer-wait-interactive: ' "$o/before") <(grep -v '^engineer-wait-interactive: ' "$o/spike-transcripts-result.txt") >/dev/null
}
check "interactive: --skip leaves every other line byte-identical" ti_skip_other
ti_notty() { # without --skip and with a real non-terminal stdin it exits 1 and writes nothing
  local o="$tmp/ti-notty" h="$tmp/tihome-notty" rc=0
  mkdir -p "$o" "$h/.gemini"
  cp "$fx/spike-transcripts-result.txt" "$o/spike-transcripts-result.txt"
  HOME="$h" AGY="$tmp/ti-stub-ok" timeout 60 bash -c '. "$1"; dir=$2; TMO=timeout; mk_work; item_transcripts_interactive' _ "$script" "$o" </dev/null >"$o/out" 2>&1 || rc=$?
  [ "$rc" -eq 1 ] && grep -q 'terminal' "$o/out" && cmp -s "$o/spike-transcripts-result.txt" "$fx/spike-transcripts-result.txt" && [ ! -e "$h/agy-args" ]
}
check "interactive: standard input that is not a terminal exits 1, starts no agy and writes nothing" ti_notty
ti_main_skip() { # through main, with a stub agy on PATH whose usage fails: --skip still works, no sign-in needed
  local o="$tmp/ti-mainskip" st="$tmp/ti-mainskip-stub"
  mkdir -p "$o" "$st"
  printf '#!/usr/bin/env bash\nexit 1\n' >"$st/agy"
  chmod +x "$st/agy"
  cp "$fx/spike-transcripts-result.txt" "$o/spike-transcripts-result.txt"
  PATH="$st:$PATH" HOME="$tmp/tihome-mainskip" bash -c '. "$1"; dir=$2; main transcripts-interactive --skip' _ "$script" "$o" >/dev/null 2>&1 || return 1
  grep -qx 'engineer-wait-interactive: not-recorded — interactive capture not run in the time-box' "$o/spike-transcripts-result.txt"
}
check "interactive: main passes --skip through" ti_main_skip
ti_main_notty() {
  local st="$tmp/ti-mainnotty-stub" rc=0
  mkdir -p "$st"
  printf '#!/usr/bin/env bash\nexit 0\n' >"$st/agy"
  chmod +x "$st/agy"
  # a copy of the script in an empty directory: a mutated script can never write the committed fixture
  mkdir -p "$tmp/ti-mainnotty-dir"
  cp "$script" "$tmp/ti-mainnotty-dir/spike-capture.sh"
  PATH="$st:$PATH" HOME="$tmp/tihome-mainnotty" timeout 60 bash "$tmp/ti-mainnotty-dir/spike-capture.sh" transcripts-interactive </dev/null >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 1 ] && [ ! -e "$tmp/ti-mainnotty-dir/spike-transcripts-result.txt" ]
}
check "interactive: the real entry point with a non-terminal stdin exits 1" ti_main_notty

# ---- Task 10: the findings document, README rows, pointer and changelog (#362) ----
fd="$here/../docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md"
fname=2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md
check "findings document exists" test -s "$fd"
check "findings document has a Status banner" grep -q '^> \*\*Status:\*\*' "$fd"
check "findings document has a Contents section" grep -q '^## Contents$' "$fd"
check "findings document has a Provenance section" grep -q '^## Provenance$' "$fd"
check "findings document has a not-recorded section" grep -q '^## What could not be recorded and why$' "$fd"
fnd_row() { grep -E "^\| $1 \|" "$fd"; }
fnd_row_ok() { # fnd_row_ok <id>: one row, verdict column exactly one allowed word, existing fixture, tool version
  local row verdict t n=0
  row=$(fnd_row "$1")
  [ "$(printf '%s\n' "$row" | wc -l)" -eq 1 ] && [ -n "$row" ] || return 1
  verdict=$(printf '%s\n' "$row" | awk -F'|' '{gsub(/^ +| +$/,"",$4); print $4}')
  case "$verdict" in confirmed | different | "not possible" | "not recorded") ;; *) return 1 ;; esac
  grep -Eq 'agy [0-9]+(\.[0-9]+)+|claude [0-9]+(\.[0-9]+)+' <<<"$row" || return 1
  while read -r t; do
    [ -e "$fx/$t" ] || return 1
    n=$((n + 1))
  done < <(grep -Eo 'spike-[a-z-]*(result\.txt|\.json)' <<<"$row")
  [ "$n" -ge 1 ]
}
for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16; do
  check "findings table has one valid row for A$i" fnd_row_ok "A$i"
done
for pat in 'symmetric review engine' 'native plugin and hook adapter' 'host-neutral skills' 'agy transcripts' 'multi-model docs'; do
  check "findings has one recommendation line for $pat" bash -c '
    n=$(grep -Eic "^- \*\*$2:\*\* (file as written|rewrite|drop)( |$)" "$1"); [ "$n" -eq 1 ]' _ "$fd" "$pat"
done
fnd_links() { # every relative markdown link of the findings document resolves
  local l p bad=0
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    p="$(dirname "$fd")/$l"
    [ -e "$p" ] || { echo "dead link $l" >&2; bad=1; }
  done < <(grep -Eo '\]\([^)#:]+(#[^)]*)?\)' "$fd" | sed -E 's/^\]\(//; s/\)$//; s/#.*//')
  [ "$bad" -eq 0 ]
}
check "findings relative links resolve" fnd_links
check "findings anchors resolve to headings" bash -c '
  slugs=$(grep -E "^#+ " "$1" | tr "A-Z" "a-z" | sed -E "s/^#+ //; s/[^a-z0-9 -]//g; s/ /-/g")
  for a in $(grep -Eo "\]\(#[a-z0-9-]+\)" "$1" | sed -E "s/^\]\(#//; s/\)$//"); do
    grep -qx "$a" <<<"$slugs" || exit 1
  done' _ "$fd"
check "findings says --bare was not recorded" grep -Eq -- '--bare.*not recorded' "$fd"
check "findings says the approval wait is not covered" grep -Eq 'approval wait.*not covered|not covered.*approval wait' "$fd"
check "findings says installed-metadata is cut" grep -q 'installed-metadata' "$fd"
check "findings names both tool versions" bash -c 'grep -q "agy 1.6.1" "$1" && grep -q "claude 2.1.353" "$1"' _ "$fd"
for f in "$fx"/spike-* "$fx/README.md"; do
  b=$(basename "$f")
  case "$b" in README.md) continue ;; esac
  check "README.md has a row for $b ending real or synthetic" grep -Eq "^\| \`$b\` \|.*\| (real|synthetic) \|$" "$fx/README.md"
done
check "README.md has a The spike capture heading" grep -q '^## The spike capture$' "$fx/README.md"
check "review-engine.md links the findings document" grep -q "$fname" "$here/../docs/review-engine.md"
check "review-engine.md names the findings in the agy running whole skills bullet" bash -c 'grep "agy running whole skills" "$1" | grep -q "$2"' _ "$here/../docs/review-engine.md" "$fname"
cl="$here/../changelog.d/362.md"
if [[ -f "$cl" ]]; then
  check "changelog fragment has the three header lines" bash -c '
    [ "$(sed -n 1p "$1")" = "Config schema: 1 (unchanged)" ] && [ "$(sed -n 2p "$1")" = "Shared state: none" ] &&
    [ "$(sed -n 3p "$1")" = "Safe to bump mid-workflow: yes" ]' _ "$cl"
  check "changelog fragment has a bullet ending (#362)" grep -Eq '^- .*\(#362\)$' "$cl"
  scan_cl=$cl
else
  # A release commit has assembled the fragment away; its bullet is in CHANGELOG.md.
  check "CHANGELOG.md has a bullet ending (#362)" grep -Eq '^- .*\(#362\)$' "$here/../CHANGELOG.md"
  scan_cl=
fi
check "changelog.sh cat accepts the fragment" bash -c 'cd "$1" && bash tools/changelog.sh cat' _ "$here/.."
check "new docs hold no /home/ path or token-shaped string" bash -c '
  ! grep -Eq "/home/|ya29\.|AIza[0-9A-Za-z_-]{20,}|gh[pousr]_[A-Za-z0-9]{20,}|sk-[A-Za-z0-9]{20,}|eyJ[A-Za-z0-9_-]{20,}" "$@"' _ "$fd" ${scan_cl:+"$scan_cl"} "$fx/README.md"

# pins for claims that fixtures contradicted once (#362 fix round 1)
check "findings: the model-field claim is backed by the hooks fixture (modelName on every event)" bash -c '
  ! grep -q "modelName" "$1" || { grep -q "modelName" "$2" && grep -q "modelName" "$3"; }' _ "$fd" "$fx/spike-hooks-result.txt" "$fx/spike-hooks-stdin-pretooluse.json"
check "findings: the transcript model claim is backed by the transcripts fixture (model key)" bash -c '
  ! grep -q "transcript .model." "$1" || grep -q "model" "$2"' _ "$fd" "$fx/spike-transcripts-result.txt"
check "findings does not say a model cannot be observed" bash -c '! grep -Eqi "which model ran is not observable|model that ran is not observable|no model that ran" "$1"' _ "$fd"
check "findings does not claim the --tools tool list varied" bash -c '! grep -Eqi "varied between runs|connector tools" "$1"' _ "$fd"
check "findings does not claim the plugin hooks file is the named-hook form" bash -c '! grep -Eqi "uses the named-hook form|named-hook form" "$1"' _ "$fd"
check "findings A3 is not labelled not possible" bash -c 'r=$(grep -E "^\| A3 \|" "$1"); ! grep -q "| not possible |" <<<"$r"' _ "$fd"
check "findings A14 counts the nine rejected agent model ids" bash -c 'r=$(grep -E "^\| A14 \|" "$1"); grep -q "rejects nine ids" <<<"$r"' _ "$fd"
check "findings A12 keeps both halves (not rejected, ignored not recorded)" bash -c 'r=$(grep -E "^\| A12 \|" "$1"); grep -q "not rejected" <<<"$r" && grep -q "Ignored. is not recorded" <<<"$r"' _ "$fd"
check "findings A16 names the setting-sources result" bash -c 'r=$(grep -E "^\| A16 \|" "$1"); grep -q "setting-sources user" <<<"$r"' _ "$fd"

check "findings A12 verdict is not 'confirmed'" bash -c 'r=$(grep -E "^\| A12 \|" "$1"); ! grep -q "| confirmed |" <<<"$r"' _ "$fd"
check "findings A2 text starts with validates under both, coexistence not recorded" bash -c 'r=$(grep -E "^\| A2 \|" "$1"); grep -q "| validates under both agy and claude (exit 0 each); coexistence in discovery and loading not recorded" <<<"$r"' _ "$fd"
verdict_cells() { # verdict_cells <file>: prints "<id> <verdict cell>" for every A1-A16 row
  awk -F'|' '/^\| A[0-9]+ \|/ { id=$2; v=$4; gsub(/^ +| +$/,"",id); gsub(/^ +| +$/,"",v); print id "=" v }' "$1"
}
export -f verdict_cells
check "findings: every A1-A16 verdict cell is exactly one allowed word" bash -c '
  c=$(verdict_cells "$1"); [ "$(wc -l <<<"$c")" -eq 16 ] || exit 1
  while IFS== read -r id v; do case "$v" in confirmed | different | "not possible" | "not recorded") ;; *) exit 1 ;; esac; done <<<"$c"' _ "$fd"
check "findings: the A2 and A12 verdict cells are not recorded" bash -c '
  c=$(verdict_cells "$1"); grep -qx "A2=not recorded" <<<"$c" && grep -qx "A12=not recorded" <<<"$c"' _ "$fd"
check "findings A13 rests on the superpowers run" bash -c 'r=$(grep -E "^\| A13 \|" "$1"); grep -q "rests on .*/superpowers:using-superpowers" <<<"$r"' _ "$fd"
check "findings A16 says one default run and cross-references the plan-mode limit" bash -c 'r=$(grep -E "^\| A16 \|" "$1"); grep -q "in one default run, untrusted input" <<<"$r" && grep -q "plan-mode limit under Capture limits" <<<"$r"' _ "$fd"
check "findings A13 says what the verdict rests on and that a plain /probe expanded nothing" bash -c 'r=$(grep -E "^\| A13 \|" "$1"); grep -q "rests on" <<<"$r" && grep -q "plain .*/probe.* ran its script with nothing expanded" <<<"$r"' _ "$fd"
check "findings A15 says token fields are on 2 of 3 model-response lines" bash -c 'r=$(grep -E "^\| A15 \|" "$1"); grep -q "2 of 3 model-response lines" <<<"$r"' _ "$fd"
check "findings A16 states the default run ran the project hook and listed the project skill" bash -c 'r=$(grep -E "^\| A16 \|" "$1"); grep -q "default: hook marker yes, project skill listed yes" <<<"$r" && grep -q "suppressed both" <<<"$r"' _ "$fd"
check "findings agy transcripts recommendation is rewrite, naming the subagent file and 2 of 3" bash -c 'r=$(grep -E "^- \*\*agy transcripts:\*\*" "$1"); grep -q "transcripts:\*\* rewrite" <<<"$r" && grep -q "separate file" <<<"$r" && grep -q "2 of 3" <<<"$r"' _ "$fd"
check "findings symmetric review recommendation says the default ran project hooks" bash -c 'r=$(grep -E "^- \*\*symmetric review engine:\*\*" "$1"); grep -q "by default .claude -p. ran a project" <<<"$r"' _ "$fd"
check "findings lists native discovery and claude-side loading as not recorded" bash -c 'grep -q "^- \*\*Native discovery" "$1" && grep -q "^- \*\*Claude-side loading" "$1"' _ "$fd"
check "findings discloses both cut hooks lines" bash -c 'grep -q "events-offered. and .stdin-pretooluse. lines of .spike-hooks-result.txt. are cut at 300 characters" "$1"' _ "$fd"
check "findings lists the deferred capture limits (plan-mode target, cleanup values, interactive line)" bash -c 'grep -q "plan-mode target" "$1" && grep -q "cleanup:. values" "$1" && grep -q "interactive line of .spike-transcripts-result.txt" "$1"' _ "$fd"
check "README says a probe is retried only on a timeout" bash -c 'grep -q "retried once, never a negative" "$1"' _ "$fx/README.md"
check "README says a refreshed copied credential is discarded and speculative" bash -c 'grep -q "refreshed inside the temporary" "$1" && grep -qi "speculative" "$1"' _ "$fx/README.md"

# #512 (F27 & F29): guarded pipelines never abort on no-match / plain-text failure under set -euo pipefail,
# and item_env workspace fallback removes $work/.agents so later items under all never inherit it.
stub_env_ws_cleans_agents() {
  local st="$tmp/envstub-wsclean" o="$tmp/env-wsclean" h="$tmp/envhome-wsclean" left
  mkdir -p "$st" "$o" "$h/.gemini"
  cat >"$st/agy" <<'STUB'
#!/usr/bin/env bash
case "$1" in
  --version) echo 1.6.1; exit 0 ;;
  usage) [ "$HOME" = "$STUB_REALHOME" ] || exit 1; exit 0 ;;
  *) echo done; exit 0 ;;
esac
STUB
  chmod +x "$st/agy"
  left=$(STUB_REALHOME="$h" HOME="$h" PATH="$st:$PATH" bash -c '
    set -euo pipefail
    . "$1"; dir=$2; TMO=timeout; mk_work; item_env >/dev/null 2>&1
    [ -e "$work/.agents" ] && echo leftover || echo clean
  ' _ "$script" "$o")
  [ "$left" = clean ]
}
check "item_env workspace fallback removes \$work/.agents (F29)" stub_env_ws_cleans_agents
stub_env_ws_utf8_collation() {
  # Under UTF-8 locales on uutils coreutils, sort orders CLAUDE_AGENT before CLAUDECODE while comm compares bytewise;
  # spike-capture.sh must pin LC_ALL=C on sort/comm pairs so comm -13 never aborts under set -euo pipefail (#786).
  env -u LC_ALL LANG=en_US.UTF-8 CLAUDECODE=1 CLAUDE_AGENT=1 bash -c '
    set -euo pipefail
    . "$1"; dir=$2; TMO=timeout; mk_work
    STUB_REALHOME="$HOME" item_env >/dev/null 2>&1
    [ ! -e "$work/.agents" ]
  ' _ "$script" "$tmp/env-utf8"
}
stub_env_ws_utf8_collation_run() {
  local st="$tmp/envstub-utf8" o="$tmp/env-utf8" h="$tmp/envhome-utf8"
  mkdir -p "$st" "$o" "$h/.gemini"
  cat >"$st/agy" <<'STUB'
#!/usr/bin/env bash
case "$1" in
  --version) echo 1.6.1; exit 0 ;;
  usage) [ "$HOME" = "$STUB_REALHOME" ] || exit 1; exit 0 ;;
  *) echo done; exit 0 ;;
esac
STUB
  chmod +x "$st/agy"
  HOME="$h" PATH="$st:$PATH" stub_env_ws_utf8_collation
}
check "item_env workspace fallback survives UTF-8 locale with CLAUDECODE + CLAUDE_AGENT (#786)" stub_env_ws_utf8_collation_run

stub_f27_no_match_does_not_abort() {
  local st="$tmp/f27stub" o="$tmp/f27out" h="$tmp/f27home"
  mkdir -p "$st" "$o" "$h/.gemini"
  # Stub agy: install succeeds with no "[ok]"/"Installed to"/"agents :" line; models prints no tabs;
  # superpowers install fails with plain text containing no "Error"/"error".
  cat >"$st/agy" <<'STUB'
#!/usr/bin/env bash
case "$1" in
  --version) echo 1.6.1; exit 0 ;;
  usage) exit 0 ;;
  models) echo "no models here"; exit 0 ;;
  agents) exit 0 ;;
  plugin)
    case "$2" in
      install)
        case "$3" in
          https://*) echo "network down" >&2; exit 1 ;;
          *) echo "done quietly"; exit 0 ;;
        esac ;;
      list) echo '[]'; exit 0 ;;
      validate) echo '{"components":{"agents":0,"skills":0},"findings":[]}'; exit 0 ;;
      uninstall) exit 0 ;;
    esac ;;
  *) exit 1 ;;
esac
STUB
  # Stub claude: fails with plain non-JSON text on stderr/stdout so jq exits non-zero in item_claude F27.
  cat >"$st/claude" <<'STUB'
#!/usr/bin/env bash
case "$1" in
  --version) echo "2.1.353 (stub)"; exit 0 ;;
  --help) echo "--bare --setting-sources --tools --permission-mode --json-schema"; exit 0 ;;
  *) echo "Not logged in plain text"; exit 1 ;;
esac
STUB
  chmod +x "$st/agy" "$st/claude"
  HOME="$h" PATH="$st:$PATH" bash -c '
    set -euo pipefail
    . "$1"; dir=$2; TMO=timeout; mk_work
    item_plugins >/dev/null 2>&1
    item_skills >/dev/null 2>&1
    item_claude >/dev/null 2>&1
  ' _ "$script" "$o"
  [ -f "$o/spike-plugins-result.txt" ] && [ -f "$o/spike-skills-result.txt" ] && [ -f "$o/spike-claude-result.txt" ]
}
check "no-match grep and plain-text claude failures do not abort under set -euo pipefail (F27)" stub_f27_no_match_does_not_abort

if [ "$fail" -eq 0 ]; then echo "all cases passed"; else exit 1; fi
