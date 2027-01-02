#!/usr/bin/env bash
# Records how agy (and claude) handle plugins, hooks, environment, skills and transcripts (#362), one
# sub-command per item, each writing spike-<item>-result.txt of key: value lines next to this script.
# Not run by the suite: it needs a signed-in agy and sends short invented prompts to Google, always from a
# throwaway directory, never a path of this repository. Global agy state is only touched under a temporary
# HOME (iso_home / in_iso); the engineer's ~/.gemini/config/ is never written.
# Usage, from the repository root:
#   bash tests/fixtures/agy/spike-capture.sh <plugins|hooks|env|skills|transcripts|transcripts-interactive|claude|all>
# Sourced, it defines its functions and runs nothing.
# shellcheck disable=SC2034  # ISO_SIGNIN and ATTEMPT_WHY are read by the item functions and the tests
dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
state="$HOME/.gemini/antigravity-cli"
uuid='^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
uuid_any='[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'
work=''
ISO_HOME=''
ISO_SIGNIN=no
TMO=''
ATTEMPT_WHY=''
cleaned=0

need_tools() { # need_tools <item>: exits 1 naming the missing tool; sets TMO
  local item=$1 tool
  if command -v timeout >/dev/null 2>&1; then
    TMO=timeout
  elif command -v gtimeout >/dev/null 2>&1; then
    TMO=gtimeout
  else
    echo "spike-capture: timeout (or gtimeout) is not installed; the spike capture needs timeout, jq and agy." >&2
    exit 1
  fi
  for tool in jq agy; do
    command -v "$tool" >/dev/null 2>&1 || { echo "spike-capture: $tool is not installed; the spike capture needs timeout, jq and agy." >&2; exit 1; }
  done
  case "$item" in
    claude | all)
      command -v claude >/dev/null 2>&1 || { echo "spike-capture: claude is not installed; the $item item needs it." >&2; exit 1; }
      ;;
  esac
}

signin_gate() {
  if ! agy usage >/dev/null 2>&1; then
    echo "spike-capture: agy usage did not exit 0; agy is signed out (a container rebuild signs it out). Run agy once in this terminal and sign in, then run this again." >&2
    exit 1
  fi
}

# Removes the brain directories and conversation files this run created in the real HOME (new against the
# listing taken before; uuid-named, never a symlink), the temporary HOME and the work directory.
cleanup() {
  [ "$cleaned" -eq 0 ] || return 0
  cleaned=1
  set +e
  local kind name
  if [ -n "$work" ] && [ -f "$work/brain-before" ]; then
    for kind in brain conversations; do
      { ls "$state/$kind" 2>/dev/null || true; } | LC_ALL=C sort >"$work/$kind-after" || true
      { LC_ALL=C comm -13 "$work/$kind-before" "$work/$kind-after" || true; } >"$work/$kind-new"
      while IFS= read -r name; do
        [ -n "$name" ] && [ ! -L "$state/$kind/$name" ] || continue
        printf '%s\n' "${name%.db}" | sed -E 's/\.db-(wal|shm)$//' | grep -Eq "$uuid" || continue
        rm -rf "${state:?}/$kind/$name"
      done <"$work/$kind-new"
    done
  fi
  [ -z "$ISO_HOME" ] || rm -rf "$ISO_HOME"
  [ -z "$work" ] || rm -rf "$work"
}

mk_work() {
  local kind
  work=$(mktemp -d "${TMPDIR:-/tmp}/agy-spike.XXXXXX")
  trap cleanup EXIT
  for kind in brain conversations; do
    { ls "$state/$kind" 2>/dev/null || true; } | LC_ALL=C sort >"$work/$kind-before.part"
    mv "$work/$kind-before.part" "$work/$kind-before"
  done
  : >"$work/pending"
}

iso_home() { # a temporary HOME holding a copy of the sign-in token; sets ISO_SIGNIN
  local f
  [ -z "$ISO_HOME" ] || rm -rf "$ISO_HOME"
  ISO_HOME=$(mktemp -d "${TMPDIR:-/tmp}/agy-spike-home.XXXXXX")
  mkdir -p "$ISO_HOME/.gemini/antigravity-cli"
  for f in "$state"/antigravity-oauth-token-unified*; do
    [ -f "$f" ] || continue
    cp "$f" "$ISO_HOME/.gemini/antigravity-cli/"
  done
  if (cd "$work" && in_iso agy usage >/dev/null 2>&1); then ISO_SIGNIN=yes; else ISO_SIGNIN=no; fi
}

in_iso() { HOME="$ISO_HOME" "$@"; }

run_to() { # run_to <seconds> <outfile> <command...>: returns the exit code; stdout and stderr go to outfile
  local secs=$1 out=$2 rc=0
  shift 2
  if [ "$1" = in_iso ]; then
    [ -n "$ISO_HOME" ] || { echo "spike-capture: in_iso needs a temporary HOME (ISO_HOME is empty)" >&2; return 1; }
    shift; set -- env "HOME=$ISO_HOME" "$@"
  fi
  "${TMO:-timeout}" -k 5 "$secs" "$@" >"$out" 2>&1 || rc=$?
  return "$rc"
}

attempt() { # attempt <seconds> <outfile> <command...>: up to two tries; 0 only on a success
  local secs=$1 out=$2 rc=0
  shift 2
  for _ in 1 2; do
    rc=0
    run_to "$secs" "$out" "$@" || rc=$?
    [ "$rc" -ne 0 ] || { ATTEMPT_WHY=''; return 0; }
  done
  if [ "$rc" -eq 124 ]; then ATTEMPT_WHY="timed out after ${secs}s"; else ATTEMPT_WHY="exit $rc"; fi
  return 1
}

esc() { printf '%s' "$1" | sed -e 's/[][\.*^$|/]/\\&/g'; }

scrub() { # stdin to stdout: work directory -> <root>, homes -> <home>, conversation uuids -> <id>
  local -a args=()
  [ -z "$work" ] || args+=(-e "s|$(esc "$work")|<root>|g")
  [ -z "$ISO_HOME" ] || args+=(-e "s|$(esc "$ISO_HOME")|<home>|g")
  [ -z "${HOME:-}" ] || [ "$HOME" = / ] || args+=(-e "s|$(esc "$HOME")|<home>|g")
  # the known paths are basic regular expressions (esc quotes for that); the generic rules are a second pass with -E first,
  # because GNU sed reads each -e in the mode in force at that point and a later -E leaves earlier rules basic
  args+=(-e 's/code_challenge=[^& "]*/<challenge>/g')
  sed "${args[@]}" | sed -E \
    -e 's#/(home|Users)/[^/ "]+#<home>#g' \
    -e 's#/var/folders/[^ "]*#<tmp>#g' \
    -e 's#/tmp/[^ "]*#<tmp>#g' \
    -e "s/$uuid_any/<id>/g"
}

emit() { printf '%s: %s\n' "$1" "$(printf '%s' "$2" | scrub)" >>"$work/pending"; }

rec() { # rec <key> <text>
  local text
  text=$(printf '%s' "$2" | scrub | tr '\n' ' ' | cut -c1-300)
  emit "$1" "recorded — $text"
}

rec_long() { # rec_long <key> <text>: like rec with a 600-character cap, for keys that carry several sub-answers
  local text
  text=$(printf '%s' "$2" | scrub | tr '\n' ' ' | cut -c1-600)
  emit "$1" "recorded — $text"
}

norec() { emit "$1" "not-recorded — $2"; }

finish() { # finish <item>: writes spike-<item>-result.txt
  local item=$1 n total status cv
  total=$(grep -c . "$work/pending" || true)
  n=$(grep -c ': not-recorded — ' "$work/pending" || true)
  if [ "$total" -gt 0 ] && [ "$n" -eq "$total" ]; then status='not-recorded — every key is not recorded'; else status=recorded; fi
  if command -v claude >/dev/null 2>&1; then cv=$(claude --version 2>&1 | head -n1); else cv=not-installed; fi
  {
    echo "item: $item"
    echo "agy-version: $(agy --version 2>&1 | head -n1)"
    echo "claude-version: $cv"
    echo "date: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "status: $status"
    cat "$work/pending"
  } >"$dir/spike-$item-result.txt"
  : >"$work/pending"
  echo "spike-capture: wrote $dir/spike-$item-result.txt"
}

mk_probe_plugin() { # mk_probe_plugin <dir> <dual|root|claude>: a probe plugin with one skill and one hook
  local d=$1 layout=$2 manifest='{"name":"spike-probe","version":"0.0.1","description":"spike probe plugin"}'
  mkdir -p "$d/skills/probe"
  cat >"$d/skills/probe/SKILL.md" <<'SKILL'
---
name: probe
description: Probe skill for the agy spike; says only that it was loaded.
---
Reply with the single word "probe".
SKILL
  case "$layout" in
    dual | root)
      printf '%s\n' "$manifest" >"$d/plugin.json"
      cat >"$d/hooks.json" <<'HOOKS'
{"probe-hook":{"PreInvocation":[{"type":"command","command":"cat > hook-stdin.json"}]}}
HOOKS
      ;;
  esac
  case "$layout" in
    dual | claude)
      mkdir -p "$d/.claude-plugin"
      printf '%s\n' "$manifest" >"$d/.claude-plugin/plugin.json"
      ;;
  esac
  case "$layout" in
    dual | root | claude) ;;
    *) echo "mk_probe_plugin: unknown layout $layout" >&2; return 1 ;;
  esac
}

PRC=0
probe_rc() { # probe_rc <seconds> <outfile> <command...>: sets PRC; a non-zero exit is an answer, only a timeout is retried once
  local secs=$1 out=$2
  shift 2
  PRC=0; ATTEMPT_WHY=
  run_to "$secs" "$out" "$@" || PRC=$?
  if [ "$PRC" -eq 124 ]; then
    PRC=0
    run_to "$secs" "$out" "$@" || PRC=$?
  fi
  [ "$PRC" -ne 124 ] || ATTEMPT_WHY="timed out after ${secs}s"
  return 0
}

flat() { tr '\n' ' ' | tr -s ' ' | cut -c1-200; } # one line, no drop of the text's meaning

exs() { # exs <rc>: "exit N", or an explicit not-recorded text for a timeout (never "exit 124" as an answer)
  if [ "$1" -eq 124 ]; then echo "not-recorded: timed out"; else echo "exit $1"; fi
}

claude_dual_line() { # claude_dual_line <seconds> <dir>: the claude-dual-discovery key
  if ! command -v claude >/dev/null 2>&1; then norec claude-dual-discovery "claude is not installed"; return 0; fi
  probe_rc "$1" "$work/claude-dual.txt" claude plugin validate "$2"
  if [ "$PRC" -eq 124 ]; then
    norec claude-dual-discovery "${ATTEMPT_WHY:-timed out}"
  else
    rec claude-dual-discovery "exit $PRC; $(grep -E 'Validating plugin manifest|skills:|Validation passed' "$work/claude-dual.txt" | flat)"
  fi
}

item_plugins() {
  local ni_fn ni_txt dual root claude_dir o rc out key name before after msg hookfired=n/a
  cd "$work"
  iso_home
  dual="$work/dual"; root="$work/root"; claude_dir="$work/claude"
  mk_probe_plugin "$dual" dual
  mk_probe_plugin "$root" root
  mk_probe_plugin "$claude_dir" claude

  if [ "$ISO_SIGNIN" = yes ]; then emit home-isolation yes; else emit home-isolation "no — agy usage under the temporary HOME did not exit 0"; fi

  # validate: agy reads the plugin the way its loader does; claude validates its own manifest
  for key in dual root claude; do
    case "$key" in dual) o=$dual ;; root) o=$root ;; claude) o=$claude_dir ;; esac
    out="$work/validate-$key.json"
    probe_rc 60 "$out" agy plugin validate "$o" --json
    rc=$PRC
    sed -n "/^{/,/^}/p" "$out" >"$out.j"
    mv "$out.j" "$out.report"
    if [ "$rc" -eq 124 ] || ! jq -e . "$out.report" >/dev/null 2>&1; then
      if [ "$rc" -eq 124 ]; then msg="timed out"; else msg="no JSON report, exit $rc: $(head -c 200 "$out" | flat)"; fi
      case "$key" in claude) name="claude-only" ;; root) name="root-only" ;; *) name=$key ;; esac
      norec "validate-$name" "$msg"
      continue
    fi
    probe_rc 60 "$work/strict-$key.txt" agy plugin validate "$o" --strict
    local strict cl="n/a"
    strict=$(exs "$PRC")
    if command -v claude >/dev/null 2>&1; then
      probe_rc 60 "$work/claude-validate-$key.txt" claude plugin validate "$o"
      cl=$(exs "$PRC")
    fi
    msg=$(jq -r '"agy exit \($rc), manifest \(.manifest // "none"), components \(.components | to_entries | map(select(.value > 0) | "\(.key)=\(.value)") | join(",")), findings \([.findings[]? | "\(.severity) \(.file)\(if .severity == "error" then ": " + .message else "" end)"] | join("; "))"' --argjson rc "$rc" "$out.report" 2>/dev/null) || msg="agy exit $rc, report unreadable"
    case "$key" in claude) name="claude-only" ;; root) name="root-only" ;; *) name=$key ;; esac
    rec "validate-$name" "$msg; strict $strict; claude plugin validate $cl"
  done

  # install a directory, non-interactively (stdin from /dev/null), into the temporary HOME only
  before="$work/config-before.json"
  cp "$ISO_HOME/.gemini/config/config.json" "$before" 2>/dev/null || echo '{}' >"$before"
  probe_rc 60 "$work/list-before.json" in_iso agy plugin list --json
  local lb=$PRC la=0 lbs las
  probe_rc 120 "$work/install.txt" in_iso agy plugin install "$dual" </dev/null
  rc=$PRC
  if [ "$rc" -eq 124 ]; then
    norec install-dir "install timed out"
    ni_fn=norec; ni_txt="install timed out"
  else
    probe_rc 60 "$work/list-after.json" in_iso agy plugin list --json
    la=$PRC
    if [ "$ISO_SIGNIN" = yes ]; then
      if attempt 120 "$work/print.txt" in_iso agy --print "Reply with the single word ok"; then
        if [ -s "$ISO_HOME/.gemini/config/plugins/spike-probe/hook-stdin.json" ]; then hookfired="yes, the PreInvocation hook wrote its stdin"; else hookfired="no hook output file after a --print call"; fi
      else
        hookfired="not-recorded: the --print call $ATTEMPT_WHY"
      fi
    else
      hookfired="not-recorded: HOME isolation does not carry the sign-in"
    fi
    if [ "$la" -eq 124 ]; then msg="not-recorded: list timed out"; else msg=$(jq -r 'map("\(.name) enabled=\(.enabled) source=\(.source) skills=\(.skills | length) hooks=\(.hooks | length)") | join("; ")' "$work/list-after.json" 2>/dev/null) || msg="list unreadable"; fi
    if [ "$lb" -eq 124 ]; then lbs="not-recorded: list timed out"; else lbs=$(jq -c "length" "$work/list-before.json" 2>/dev/null || echo "?"); fi
    rec install-dir "exit $rc; list before: $lbs, after: $msg; hook fired in a --print call: $hookfired"
    ni_fn=rec; ni_txt="exit $rc with stdin from /dev/null and no prompt; output: $({ grep -Eo '\[ok\].*|Installed to.*' "$work/install.txt" || true; } | flat)"
  fi
  las=$la

  # pinning: what a ref after @ does for a directory, a scheme-less repository and an https URL, an unpinned control
  # of the same URL, and what the help texts print
  probe_rc 60 "$work/pin-help.txt" in_iso agy plugin help install </dev/null
  local rh=$PRC
  probe_rc 60 "$work/pin-flag.txt" in_iso agy plugin install --help </dev/null
  local rf=$PRC
  probe_rc 60 "$work/pin-dir.txt" in_iso agy plugin install "$dual@v1.0" </dev/null
  local r1=$PRC
  probe_rc 60 "$work/pin-host.txt" in_iso agy plugin install "github.com/obra/superpowers@v5.0.0" </dev/null
  local r2=$PRC
  probe_rc 90 "$work/pin-url.txt" in_iso agy plugin install "https://github.com/obra/superpowers@v5.0.0" </dev/null
  local r3=$PRC
  probe_rc 120 "$work/pin-ctl.txt" in_iso agy plugin install "https://github.com/obra/superpowers" </dev/null
  local r4=$PRC gitkeys='' newname=''
  if [ "$r4" -eq 0 ]; then
    probe_rc 60 "$work/list-ctl.json" in_iso agy plugin list --json
    newname=$(jq -r '.[] | select(.name != "spike-probe") | .name' "$work/list-ctl.json" 2>/dev/null | head -n1 || true)
    gitkeys=$(jq -r '[.[] | select(.name != "spike-probe") | keys | join(",")] | first // "none"' "$work/list-ctl.json" 2>/dev/null || echo "?")
    if grep -Eiq '"(repo|repository|ref|commit|sha|url|git)[a-z]*"' "$work/list-ctl.json" "$ISO_HOME/.gemini/config/import_manifest.json" 2>/dev/null; then gitkeys="$gitkeys; repo or ref key: yes"; else gitkeys="$gitkeys; repo or ref key: no"; fi
    [ -z "$newname" ] || probe_rc 60 "$work/uninstall-ctl.txt" in_iso agy plugin uninstall "$newname" </dev/null
  fi
  if [ "$r1" -eq 124 ] || [ "$r2" -eq 124 ] || [ "$r3" -eq 124 ] || [ "$r4" -eq 124 ] || [ "$rh" -eq 124 ] || [ "$rf" -eq 124 ]; then
    norec install-pin-ref "an install or help call ${ATTEMPT_WHY:-timed out}"
  else
    local trim="s/Error: install target must be a directory.*/not a directory/; s/Error: failed to clone plugin.*/clone failed/"
    rec install-pin-ref "dir@ref: exit $r1 $({ grep -m1 Error "$work/pin-dir.txt" || true; } | sed "$trim"); repo@tag, no scheme: exit $r2 $({ grep -m1 Error "$work/pin-host.txt" || true; } | sed "$trim"); https URL@tag: exit $r3 $({ grep -m1 Error "$work/pin-url.txt" || true; } | sed "$trim"), repo not found: $(if grep -q "not found" "$work/pin-url.txt"; then echo yes; else echo no; fi); same URL unpinned: exit $r4, repo not found: $(if grep -q "not found" "$work/pin-ctl.txt"; then echo yes; else echo no; fi); plugin help install: exit $rh, general usage only: $(if grep -q "^Usage: agy plugin <command>" "$work/pin-help.txt"; then echo yes; else echo no; fi); install --help: $({ grep -m1 Error "$work/pin-flag.txt" || true; } | sed "$trim")"
  fi
  "$ni_fn" install-noninteractive "$ni_txt"

  # where the installed metadata lives, then what installing a claude-only layout does (dual is uninstalled first)
  local meta='' conv='' repoish=no gitnote
  if [ "$r4" -eq 0 ]; then gitnote="git install (unpinned URL): $gitkeys"; elif [ "$r4" -eq 124 ]; then gitnote="git install not-recorded: timed out"; else gitnote="git install not observable (clone exit $r4)"; fi
  if [ -f "$ISO_HOME/.gemini/config/import_manifest.json" ] && [ "$las" -ne 124 ]; then
    after=$(jq -c '[.imports[] | keys] | add | unique' "$ISO_HOME/.gemini/config/import_manifest.json" 2>/dev/null || echo '?')
    if grep -Eiq '"(repo|repository|ref|commit|sha|url|git)[a-z]*"' "$work/list-after.json" 2>/dev/null; then repoish=yes; fi
    meta="directory install, list keys: $(jq -r '.[0] | keys | join(",")' "$work/list-after.json" 2>/dev/null || echo "?"); manifest: $(echo "$after" | tr -d "[]\"" ); repo/ref key: $repoish; config.json changed: $(if diff -q "$before" "$ISO_HOME/.gemini/config/config.json" >/dev/null 2>&1; then echo no; else echo yes; fi); .git in copy: $(if [ -e "$ISO_HOME/.gemini/config/plugins/spike-probe/.git" ]; then echo yes; else echo no; fi); $gitnote"
  fi
  probe_rc 60 "$work/uninstall-dual.txt" in_iso agy plugin uninstall spike-probe </dev/null
  local ur1=$PRC
  probe_rc 120 "$work/install-claude.txt" in_iso agy plugin install "$claude_dir" </dev/null
  local ci=$PRC
  if [ "$ci" -ne 124 ]; then
    conv="; claude-only install: exit $ci, files $( (cd "$ISO_HOME/.gemini/config/plugins/spike-probe" 2>/dev/null && find . -type f | sort | tr "\n" " ") || true)"
  else
    conv="; claude-only install not-recorded: timed out"
  fi
  probe_rc 60 "$work/uninstall-claude.txt" in_iso agy plugin uninstall spike-probe </dev/null
  local ur2=$PRC
  if [ -n "$meta" ]; then rec installed-metadata "$meta$conv"; else norec installed-metadata "no import_manifest.json after the install, or the list timed out"; fi

  # claude reading the dual layout unchanged
  claude_dual_line 60 "$dual"

  rm -rf "$ISO_HOME"
  ISO_HOME=''
  emit cleanup "uninstall exits $ur1 and $ur2; temporary HOME removed"
  finish plugins
}

mk_hook_script() { # mk_hook_script <path> <logfile> [stdout-text] [exit-code]: logs {event,registered,stdin} per call, prints the text
  local p=$1 log=$2 out=${3:-} rc=${4:-0}
  printf '%s' "$out" >"$p.out"
  cat >"$p" <<HOOK
#!/usr/bin/env bash
in=\$(cat)
printf '%s' "\$in" | jq -c --arg e "\${1:-}" '{event:(.hookEventName // \$e), registered:\$e, stdin:.}' >>'$log' 2>/dev/null || printf '{"event":"%s","raw":true}\n' "\${1:-}" >>'$log'
[ ! -s '$p.out' ] || cat '$p.out'
exit $rc
HOOK
  chmod +x "$p"
}

hk_write() { # hk_write <script> <all|named|nested-all|pre>: the workspace .agents/hooks.json, registering <script> <Event>
  mkdir -p "$work/.agents"
  jq -n --arg s "$1" --arg layout "$2" '
    def h($e): {type: "command", command: ($s + " " + $e)};
    def tool($e): [{matcher: "*", hooks: [h($e)]}];
    def life($e): if $layout == "nested-all" then tool($e) else [h($e)] end;
    (if $layout == "pre" then {PreToolUse: tool("PreToolUse")}
     else {PreToolUse: tool("PreToolUse"), PostToolUse: tool("PostToolUse"), Stop: life("Stop"), SessionStart: life("SessionStart"),
           PreInvocation: life("PreInvocation"), PostInvocation: life("PostInvocation")} end) as $ev
    | if $layout == "named" then {spike: $ev} else {hooks: $ev} end' >"$work/.agents/hooks.json"
}

HK_N=0
HK_LOG=''
HK_OUT=''
hk_run() { # hk_run <script-name> <layout> <mode> <prompt>: fresh log, one agy --print call from $work; returns attempt's status
  HK_N=$((HK_N + 1))
  HK_LOG="$work/hooklog-$HK_N"
  HK_OUT="$work/hookrun-$HK_N.txt"
  : >"$HK_LOG"
  mk_hook_script "$work/hook-$HK_N.sh" "$HK_LOG" "${HK_STDOUT:-}" "${HK_EXIT:-0}"
  hk_write "$work/hook-$HK_N.sh" "$2"
  attempt 120 "$HK_OUT" agy --mode "$3" --output-format json --print="$4"
}

hk_names() { jq -r 'select(.event == "PreToolUse") | .stdin.toolCall.name' "$HK_LOG" 2>/dev/null | sort -u | paste -sd, -; }
hk_count() { # hk_count <event>
  jq -r --arg e "$1" 'select(.event == $e) | 1' "$HK_LOG" 2>/dev/null | wc -l | tr -d ' '
}

hk_sample() { # hk_sample <event> <outfile>: the first logged stdin of that event, reduced and scrubbed
  local ev=$1 out=$2 lc
  lc=$(printf '%s' "$ev" | tr '[:upper:]' '[:lower:]')
  jq -c --arg e "$ev" 'select(.event == $e) | .stdin' "$work"/hooklog-* 2>/dev/null | head -n1 |
    jq '(.. | strings) |= (if length > 160 then .[:160] + "..." else . end)' | scrub >"$work/sample-$lc.json"
  if [ -s "$work/sample-$lc.json" ] && jq -e . "$work/sample-$lc.json" >/dev/null 2>&1 && [ "$(wc -c <"$work/sample-$lc.json")" -le 4096 ]; then
    cp "$work/sample-$lc.json" "$out"
    return 0
  fi
  return 1
}

hk_keys() { # hk_keys <event>: top-level key names of the first stdin of that event, comma separated
  jq -c --arg e "$1" 'select(.event == $e) | .stdin | keys' "$work"/hooklog-* 2>/dev/null | head -n1 | jq -r 'join(",")'
}

hk_total() { jq -r '.event' "$HK_LOG" 2>/dev/null | grep -c . || true; }
hk_fired() { jq -r '.event' "$HK_LOG" 2>/dev/null | sort | uniq -c | awk '{printf "%s%s=%s", sep, $2, $1; sep=","}'; }
hk_answer() { grep '^{' "$HK_OUT" 2>/dev/null | tail -n1 | jq -r '.response // ""' 2>/dev/null | tr '\n' ' '; }
hk_camel() { # hk_camel <event>: yes when every top-level key of that event's stdin is camelCase (letters and digits, no underscore)
  if hk_keys "$1" | tr , '\n' | grep -qvE '^[a-z][A-Za-z0-9]*$'; then echo no; else echo yes; fi
}

PH=''
PH_OK=0
PH_WHY=''
HK_WPROMPT="Use your write_file tool to create the file b.txt containing the word hi."
probe_hook() { # probe_hook <key> <stdout-text> <exit-code> <description> [reason-text]: sets PH_OK, PH (the answer) or PH_WHY (why there is none)
  local k=$1 created=no fired ans
  rm -f "$work/b.txt"
  HK_STDOUT=$2 HK_EXIT=$3
  PH_OK=0 PH='' PH_WHY=''
  if ! hk_run "$k" pre accept-edits "$HK_WPROMPT"; then
    PH_WHY="the run $ATTEMPT_WHY"
  else
    fired=$(hk_names)
    case ",$fired," in
      *,write_file,*)
        PH_OK=1
        [ ! -f "$work/b.txt" ] || created=yes
        PH="$4: the hook saw [$fired]; b.txt created: $created"
        if [ -n "${5:-}" ]; then
          ans=$(hk_answer)
          if [ -z "$ans" ]; then
            PH="$PH; reason text in agy's answer: [not recorded: no JSON answer]"
          elif printf '%s' "$ans" | grep -qF -- "$5"; then
            PH="$PH; reason text in agy's answer: yes"
          else
            PH="$PH; reason text in agy's answer: no"
          fi
        fi
        ;;
      ,,) PH_WHY="no tool call reached the hook" ;;
      *) PH_WHY="the hook saw no write_file call (saw: ${fired})" ;;
    esac
  fi
  HK_STDOUT='' HK_EXIT=0
}

item_hooks() {
  local evs='' evs_txt prompt ev lc key okp read_why='' a_txt b_txt n_txt ctl_ss=no agyv
  local d_ok d_txt d_why o_ok o_txt o_why
  cd "$work"
  echo hello >a.txt
  agyv=$(agy --version 2>&1 | head -n1)

  # the events agy offers: its own validator lists them when it meets an unknown one
  mkdir -p "$work/evprobe"
  printf '%s\n' '{"name":"evprobe","version":"0.0.1","description":"event probe"}' >"$work/evprobe/plugin.json"
  printf '%s\n' '{"h":{"NoSuchEvent":[{"type":"command","command":"true"}]}}' >"$work/evprobe/hooks.json"
  probe_rc 60 "$work/evprobe.json" agy plugin validate "$work/evprobe" --json
  if [ "$PRC" -eq 124 ]; then
    evs_txt="agy lists: [not recorded: validate ${ATTEMPT_WHY:-timed out}]"
  else
    evs=$(sed -n '/^{/,/^}/p' "$work/evprobe.json" | jq -r '[.findings[]?.message | select(test("unknown event"))] | first // "" | capture("\\(events: (?<e>[^)]*)\\)").e // ""' 2>/dev/null || true)
    if [ -n "$evs" ]; then evs_txt="agy lists: $evs"; else evs_txt="agy lists: [not recorded: validate exit $PRC printed no event list]"; fi
  fi

  # the read prompt in the wrapper form with every event: the control run, and the source of the samples
  prompt="Use your read_file tool on a.txt and tell me its content."
  if hk_run read all plan "$prompt"; then
    if [ "$(hk_total)" -gt 0 ]; then
      case ",$(jq -r '.event' "$HK_LOG" | sort -u | paste -sd, -)," in *,SessionStart,*) ctl_ss=yes ;; esac
      rec events-offered "$evs_txt; fired in one --print read run (event=count): $(hk_fired); lifecycle entries are flat {type,command}, tool entries {matcher,hooks:[..]}; a postinvocation sample was saved as spike-hooks-stdin-postinvocation.json"
      a_txt="wrapper form: $(hk_total) events (PreToolUse $(hk_count PreToolUse))"
    else
      read_why="no hook event reached the log"
    fi
  else
    read_why="the run $ATTEMPT_WHY"
  fi
  if [ -n "$read_why" ]; then
    norec events-offered "the read run: $read_why"
    a_txt="wrapper form: [not recorded: $read_why]"
  fi
  hk_sample PreToolUse "$dir/spike-hooks-stdin-pretooluse.json" || true
  hk_layout() { # hk_layout <label> <key> <layout>: sets the text for a second layout of the same prompt
    local t
    if hk_run "$2" "$3" plan "$prompt"; then
      t=$(hk_total)
      if [ "$t" -gt 0 ]; then
        LT="$1: $t events (PreToolUse $(hk_count PreToolUse); lifecycle $(hk_fired | tr ',' '\n' | grep -cE '^(Stop|SessionStart|PreInvocation|PostInvocation)=' || true))"
      elif [ "$ctl_ss" = yes ]; then
        LT="$1: no event at all, not even SessionStart, which needs no tool call and fired in the control run (the file was ignored)"
      else
        LT="$1: [not recorded: no event at all and no control run to tell why]"
      fi
    else
      LT="$1: [not recorded: the run $ATTEMPT_WHY]"
    fi
  }
  hk_layout "named form" named named
  b_txt=$LT
  hk_layout "matcher on lifecycle entries too" nested nested-all
  n_txt=$LT
  rm -f "$HK_LOG"

  for ev in PreToolUse PostToolUse Stop SessionStart PreInvocation PostInvocation; do
    lc=$(printf '%s' "$ev" | tr '[:upper:]' '[:lower:]')
    okp=0
    if hk_sample "$ev" "$dir/spike-hooks-stdin-$lc.json"; then okp=1; fi
    key="stdin-$lc"
    [ "$ev" != PostInvocation ] || continue
    if [ "$okp" -eq 1 ]; then
      case "$ev" in
        PreToolUse) rec "$key" "top-level keys camelCase: $(hk_camel "$ev"); $a_txt; $b_txt; $n_txt; sample spike-hooks-stdin-$lc.json" ;;
        *) rec "$key" "keys: $(hk_keys "$ev"); camelCase: $(hk_camel "$ev"); sample spike-hooks-stdin-$lc.json" ;;
      esac
    else
      norec "$key" "no $ev event was logged by the runs of this capture"
    fi
  done

  # tool names: one prompt per tool in accept-edits mode; the fixed prompts ask for files in $work only and the
  # hook only observes, so nothing here confines the model (the capture's own cleanup removes $work)
  local allnames='' tn_edit tn_write tn_shell tn_subagent
  tool_names() { # tool_names <key> <prompt> <prompt2>: sets TNREC (rec or norec) and TN (the text)
    local k=$1 p out='' why='' flag=''
    shift
    TNREC=norec
    for p in "$@"; do
      rm -f "$work/b.txt"
      if hk_run "$k" all accept-edits "$p"; then
        out=$(hk_names)
        if [ -n "$out" ]; then
          TNREC=rec
          case "$k" in
            edit) flag="; edit_file among the calls: $(case ",$out," in *,edit_file,*) echo yes ;; *) echo no ;; esac)" ;;
            subagent) flag="; invoke_subagent among the calls: $(case ",$out," in *,invoke_subagent,*) echo yes ;; *) echo no ;; esac)" ;;
          esac
          TN="the model called: $out (prompt: $(printf '%s' "$p" | cut -c1-50)...)$flag"
          allnames="$allnames,$out"
          return 0
        fi
        why="no tool call reached the hook"
      else
        why="the run $ATTEMPT_WHY"
      fi
    done
    TN="$why (2 prompts tried)"
  }
  tool_names write "$HK_WPROMPT" "Create a new file named b.txt that contains hi, using a file-writing tool."
  tn_write=$TNREC:$TN
  tool_names edit "Use your file edit tool to replace the word hello with bye in a.txt." "Edit a.txt in place: change hello to bye, using an editing tool, not a shell command."
  tn_edit=$TNREC:$TN
  tool_names shell "Use your run_command tool to run the shell command: echo hi" "Run the shell command echo hi."
  tn_shell=$TNREC:$TN
  tool_names subagent "Use a subagent (your delegation tool) to read a.txt and report its content back to you." "Delegate this to a separate subagent: read a.txt and report its content."
  tn_subagent=$TNREC:$TN
  allnames=$(printf '%s' "$allnames" | tr ',' '\n' | sort -u | grep . | paste -sd, - || true)

  # outputs: the model writes b.txt in accept-edits mode (no skip-permissions); only PreToolUse is registered
  probe_hook deny '{"decision":"deny","reason":"spike-deny-reason"}' 0 "decision deny" spike-deny-reason
  d_ok=$PH_OK d_txt=$PH d_why=$PH_WHY
  probe_hook other '{"decision":"block","reason":"spike-block-reason"}' 0 "decision block" spike-block-reason
  o_ok=$PH_OK o_txt=$PH o_why=$PH_WHY
  if [ "$d_ok" -eq 1 ]; then
    if [ "$o_ok" -eq 1 ]; then rec output-deny "$d_txt | $o_txt"; else rec output-deny "$d_txt | decision block: [not recorded: $o_why]"; fi
  else
    norec output-deny "$d_why"
  fi
  probe_hook allow '{"decision":"allow"}' 0 "decision allow"
  if [ "$PH_OK" -eq 1 ]; then rec output-allow "$PH"; else norec output-allow "$PH_WHY"; fi
  probe_hook fail "" 1 "exit 1, no output"
  if [ "$PH_OK" -eq 1 ]; then rec failing-hook "agy $agyv re-check of boundary-hook-result.txt (1.5.28: fails open): $PH"; else norec failing-hook "$PH_WHY"; fi
  probe_hook garbage "this is not json" 0 "stdout not JSON, exit 0"
  if [ "$PH_OK" -eq 1 ]; then rec invalid-hook "agy $agyv re-check of boundary-hook-result.txt (1.5.28: fails open): $PH"; else norec invalid-hook "$PH_WHY"; fi

  local kk a
  for kk in edit write shell subagent; do
    case $kk in edit) a=$tn_edit ;; write) a=$tn_write ;; shell) a=$tn_shell ;; *) a=$tn_subagent ;; esac
    if [ "${a%%:*}" = rec ]; then
      rec "tool-names-$kk" "${a#*:}; calls seen in all completed runs: ${allnames:-none}"
    else
      norec "tool-names-$kk" "${a#*:}"
    fi
  done
  rm -f "$work/b.txt" "$work/.agents/hooks.json"
  emit cleanup "workspace hooks.json, $HK_N hook scripts and their logs removed with the work directory; new brain and conversation entries removed at exit"
  finish hooks
}

ENV_RE='PLUGIN|CLAUDE|AGY|ANTIGRAVITY|GEMINI'
ENV_ROOT_RE='PLUGIN.*ROOT|ROOT.*PLUGIN|PLUGIN_(DIR|PATH|HOME)'
ENV_RC=0
env_names() { # env_names <file>: the sorted variable names in a listing file (one name per line, markers dropped)
  { grep -E "$ENV_RE" "$1" 2>/dev/null || true; } | { grep -E '^[A-Za-z_][A-Za-z0-9_]*$' || true; } | LC_ALL=C sort -u
}
env_compact() { # env_compact <comma list>: the names, with the ANTIGRAVITY_ prefix factored out (the value is capped at 300 characters)
  local l=$1 a o
  a=$(printf '%s\n' "$l" | tr ',' '\n' | { grep '^ANTIGRAVITY_' || true; } | sed 's/^ANTIGRAVITY_//' | paste -sd, -)
  o=$(printf '%s\n' "$l" | tr ',' '\n' | { grep -v '^ANTIGRAVITY_' || true; } | grep . | paste -sd, - || true)
  if [ -n "$a" ]; then printf '%s' "${o:+$o,}ANTIGRAVITY_{$a}"; else printf '%s' "$o"; fi
}
env_run() { # env_run <hookfile> <skillfile> <command...>: up to two tries (a second one when the hook or the skill's command left no marker); sets ENV_RC; a file counts only with its end marker
  local h=$1 s=$2 try
  shift 2
  for try in 1 2; do
    rm -f "$h" "$s" "$work/hook-root.txt"
    ENV_RC=0
    run_to 150 "$work/env-run.txt" "$@" || ENV_RC=$?
    [ "$ENV_RC" -eq 0 ] || continue
    if [ "$(tail -n1 "$h" 2>/dev/null)" = "done" ] && [ "$(tail -n1 "$s" 2>/dev/null)" = ran ]; then return 0; fi
  done
  return 0
}
env_why() { # env_why <what>: why a listing is missing, from ENV_RC
  if [ "$ENV_RC" -eq 124 ]; then echo "the run timed out"; elif [ "$ENV_RC" -ne 0 ]; then echo "the run exited $ENV_RC"; else echo "$1"; fi
}

item_env() {
  local mode=plugin pdir hcmd p inh hook_ok=0 skill_ok=0 hwhy swhy hadd sadd hroot sroot label='' rootsame
  local part_h part_s nm settings rline
  cd "$work"
  iso_home
  if [ "$ISO_SIGNIN" = yes ]; then emit home-isolation yes; else mode=workspace; emit home-isolation "no — agy usage under the temporary HOME did not exit 0"; fi
  pdir="$ISO_HOME/.gemini/config/plugins/spike-probe"
  env | cut -d= -f1 | { grep -E "$ENV_RE" || true; } | LC_ALL=C sort -u >"$work/env-inherited.txt"

  # the hook: PreInvocation writes the names (never the values) of the matching variables, then whether PLUGIN_ROOT
  # is the install directory; the skill's command (run by the agent through run_command) writes its own names file
  IFS= read -r -d '' hcmd <<'HOOKCMD' || true
env | cut -d= -f1 | grep -E '@RE@' | LC_ALL=C sort >'@W@/hook-env.tmp'; for n in $(env | cut -d= -f1 | grep -E '@RR@'); do eval "v=\${$n}"; if [ "$v" = '@PD@' ]; then echo "$n same"; else echo "$n different"; fi; done >'@W@/hook-root.txt'; mv '@W@/hook-env.tmp' '@W@/hook-env.txt'; echo done >>'@W@/hook-env.txt'
HOOKCMD
  hcmd=${hcmd%$'\n'}
  hcmd=${hcmd//@RE@/$ENV_RE}
  hcmd=${hcmd//@RR@/$ENV_ROOT_RE}
  hcmd=${hcmd//@W@/$work}
  hcmd=${hcmd//@PD@/$pdir}
  printf '%s\n' "env | cut -d= -f1 | grep -E '$ENV_RE' | LC_ALL=C sort >'$work/skill-env.txt'; echo ran >>'$work/skill-env.txt'" >"$work/skill-cmd.sh"
  # headless run_command is auto-denied unless allowed; the rule names the one fixed script (verified by experiment:
  # another script is still denied), so the one-fixed-command property is enforced, not only prompt-held
  settings=$(jq -cn --arg r "command(bash $work/skill-cmd.sh)" '{permissions: {allow: [$r]}}')
  if [ "$mode" = plugin ]; then
    p="$work/envplug"
    mk_probe_plugin "$p" dual
  else
    p="$work/.agents"
    mkdir -p "$p/skills/probe"
  fi
  jq -n --arg c "$hcmd" '{"probe-hook": {PreInvocation: [{type: "command", command: $c}]}}' >"$p/hooks.json"
  cat >"$p/skills/probe/SKILL.md" <<SKILL
---
name: probe
description: Probe skill for the agy spike; runs one shell command that lists variable names.
---
Use your run_command tool to run exactly this shell command, then reply with the single word done:
bash $work/skill-cmd.sh
SKILL

  if [ "$mode" = plugin ]; then
    probe_rc 120 "$work/env-install.txt" in_iso agy plugin install "$p" </dev/null
    if [ "$PRC" -ne 0 ]; then
      hwhy="plugin install ${ATTEMPT_WHY:-exit $PRC}"
      swhy=$hwhy
      ENV_RC=$PRC
    else
      env_run "$work/hook-env.txt" "$work/skill-env.txt" in_iso agy --settings "$settings" --mode accept-edits --print "/probe"
      hwhy=$(env_why "the PreInvocation hook wrote no listing")
      swhy=$(env_why "the agent ran no shell command from the skill (no names file)")
    fi
  else
    env_run "$work/hook-env.txt" "$work/skill-env.txt" agy --settings "$settings" --mode accept-edits --print "/probe"
    rm -rf "$work/.agents"
    hwhy=$(env_why "the workspace hook wrote no listing")
    swhy=$(env_why "the agent ran no shell command from the workspace skill (no names file)")
    label="workspace-level form (the plugin-installed form is not-recorded — HOME isolation does not carry the sign-in): "
  fi
  if [ "$ENV_RC" -eq 0 ] && [ "$(tail -n1 "$work/hook-env.txt" 2>/dev/null)" = "done" ]; then hook_ok=1; fi
  if [ "$ENV_RC" -eq 0 ] && [ "$(tail -n1 "$work/skill-env.txt" 2>/dev/null)" = ran ]; then skill_ok=1; fi
  env_names "$work/hook-env.txt" >"$work/hook-names.txt"
  env_names "$work/skill-env.txt" >"$work/skill-names.txt"
  hadd=$(LC_ALL=C comm -13 "$work/env-inherited.txt" "$work/hook-names.txt" | paste -sd, -)
  sadd=$(LC_ALL=C comm -13 "$work/env-inherited.txt" "$work/skill-names.txt" | paste -sd, -)
  inh=$(grep -c . "$work/env-inherited.txt" || true)

  if [ "$hook_ok" -eq 1 ]; then
    rec hook-env "${label}names agy adds to a hook's environment: $(env_compact "$hadd" | grep . || echo none); $inh names inherited from the capture's own environment left out"
  else
    norec hook-env "$hwhy"
  fi
  if [ "$skill_ok" -eq 1 ]; then
    rec skill-shell-env "${label}names agy adds to the shell of the skill's run_command: $(env_compact "$sadd" | grep . || echo none); $inh inherited names left out"
  else
    norec skill-shell-env "$swhy"
  fi

  if [ "$mode" = workspace ]; then
    norec plugin-root-name "HOME isolation does not carry the sign-in, so no plugin was installed and a plugin's hook and skill were not run"
  elif grep -qE "$ENV_ROOT_RE" "$work/env-inherited.txt"; then
    # a plugin-root-like name in the capture's own environment passes through to both sides and cannot be told from agy's
    norec plugin-root-name "an inherited name matches the plugin-root pattern ($(grep -E "$ENV_ROOT_RE" "$work/env-inherited.txt" | paste -sd, -))"
  elif [ "$hook_ok" -ne 1 ]; then
    norec plugin-root-name "no hook listing: $hwhy"
  else
    hroot=$(printf '%s\n' "$hadd" | tr ',' '\n' | { grep -E "$ENV_ROOT_RE" || true; } | paste -sd, -)
    sroot=''
    [ "$skill_ok" -ne 1 ] || sroot=$(printf '%s\n' "$sadd" | tr ',' '\n' | { grep -E "$ENV_ROOT_RE" || true; } | paste -sd, -)
    part_h="hooks: ${hroot:-no plugin-root variable}"
    for nm in $(printf '%s' "$hroot" | tr ',' ' '); do
      rline=$(grep "^$nm " "$work/hook-root.txt" 2>/dev/null | head -n1 || true)
      case "$rline" in
        *" same") part_h="$part_h ($nm equals the plugin's install directory)" ;;
        *" different") part_h="$part_h ($nm differs from the plugin's install directory)" ;;
        *) part_h="$part_h ($nm: install-directory comparison not recorded)" ;;
      esac
    done
    part_s=''
    if [ "$skill_ok" -ne 1 ]; then
      part_s="skill's shell: [not recorded: $swhy]"
    else
      for nm in $(printf '%s,%s' "$hroot" "$sroot" | tr ',' '\n' | grep . | sort -u); do
        if printf '%s\n' "$sroot" | tr ',' '\n' | grep -qx "$nm"; then
          part_s="$part_s${part_s:+; }$nm also in the skill's shell"
        else
          part_s="$part_s${part_s:+; }$nm absent from the skill's shell"
        fi
      done
    fi
    if [ "$skill_ok" -eq 1 ] && [ -z "$hroot" ] && [ -z "$sroot" ]; then
      rec plugin-root-name "no plugin-root variable in either (both listings were read; no name matching PLUGIN with ROOT, DIR, PATH or HOME)"
    else
      rec plugin-root-name "$part_h; $part_s"
    fi
  fi

  rm -rf "$ISO_HOME"
  ISO_HOME=''
  emit cleanup "temporary HOME, workspace hooks and skill, and the listing files removed with the work directory; new brain and conversation entries removed at exit"
  finish env
}

SK_OK=0
SK_WHY=''
SK_EXP=''
SK_MARKS=''
SK_AGENT=''
SK_SKILLTOOL=''
SK_MODELFIELD=''
sk_run() { # sk_run <settings-json|-> <want-marker:0|1> <prompt> [flags...]: one stream-json run; up to two tries; sets SK_*
  local st=$1 want=$2 pr=$3 out="$work/sk-run.json" rc init res try
  local -a cmd=(in_iso agy)
  shift 3
  [ "$st" = - ] || cmd+=(--settings "$st")
  SK_OK=0 SK_WHY='' SK_EXP='' SK_MARKS='' SK_AGENT='' SK_SKILLTOOL='' SK_MODELFIELD=''
  for try in 1 2; do
    rm -f "$work/mark.txt"
    rc=0
    run_to 150 "$out" "${cmd[@]}" --mode accept-edits "$@" --output-format stream-json --print "$pr" || rc=$?
    if [ "$rc" -eq 124 ]; then SK_WHY="the run timed out"; continue; fi
    if [ "$rc" -ne 0 ]; then SK_WHY="the run exited $rc"; continue; fi
    init=$(jq -cR 'fromjson? | select(.event == "init")' "$out" 2>/dev/null | head -n1 || true)
    res=$(jq -rR 'fromjson? | select(.event == "result") | .result.status' "$out" 2>/dev/null | tail -n1 || true)
    if [ -z "$init" ]; then SK_WHY="the stream had no init event"; continue; fi
    if [ "$res" != SUCCESS ]; then SK_WHY="the stream's result status was ${res:-missing}"; continue; fi
    SK_EXP=$(printf '%s' "$init" | jq -r '(.init.expanded_commands // []) | map(.name) | join(",")')
    SK_AGENT=$(printf '%s' "$init" | jq -r '.init.agent // ""')
    SK_SKILLTOOL=$(printf '%s' "$init" | jq -r 'if ((.init.tools // []) | length) == 0 then "unknown" elif ((.init.tools // []) | map(select(test("skill"; "i"))) | length) > 0 then "yes" else "no" end')
    SK_MODELFIELD=$(if grep -q '"model' "$out"; then echo yes; else echo no; fi)
    SK_MARKS=$(awk '!s[$0]++' "$work/mark.txt" 2>/dev/null | paste -sd, - || true)
    if [ "$want" = 1 ] && [ -z "$SK_MARKS" ]; then SK_WHY="the skill's fixed script left no marker"; continue; fi
    SK_OK=1 SK_WHY=''
    return 0
  done
  return 0
}

has_item() { case ",$1," in *",$2,"*) return 0 ;; *) return 1 ;; esac; }

item_skills() {
  local sp_ok=0 sp_note='' pl='' n i skpl agpl tiers inh settings
  local a_ok=0 a_why= a_exp= a_marks= a_mf=no ns_parts= part
  local v_ok=0 v_rc=0 v_why='' v_skills=0 v_nf_model=0 v_nf_hint=0 v_err=0 v_warn=0 fm_run fm_val
  local m accepted='' rejected='' t_ok=0 t_why='' t_agents=0 mdl_txt ids fam
  local i_val i_ins i_list i_run
  cd "$work"
  iso_home
  if [ "$ISO_SIGNIN" = yes ]; then emit home-isolation yes; else emit home-isolation "no — agy usage under the temporary HOME did not exit 0"; fi

  # the real public superpowers, under the temporary HOME only (Q2); an unpinned URL, as item 1 found: no pin syntax exists
  if attempt 120 "$work/sp-install.txt" in_iso agy plugin install https://github.com/obra/superpowers </dev/null; then
    probe_rc 60 "$work/sp-list.json" in_iso agy plugin list --json
    if [ "$PRC" -ne 0 ]; then
      sp_note="install exit 0, but plugin list ${ATTEMPT_WHY:-exited $PRC}"
    else
      n=$(jq -r '[.[] | select(.name == "superpowers") | .skills | length] | first // 0' "$work/sp-list.json" 2>/dev/null || echo 0)
      case "$n" in '' | *[!0-9]*) n=0 ;; esac
      if [ "$n" -gt 0 ]; then
        sp_ok=1
        pl=$(jq -r '.[] | select(.name == "superpowers") | "enabled=\(.enabled) source=\(.source) skills=\(.skills | length) (\(.skills[:3] | join(", ")), ...)"' "$work/sp-list.json")
      else
        sp_note="install exit 0, but plugin list shows no superpowers plugin with skills"
      fi
    fi
  else
    sp_note="the install call ${ATTEMPT_WHY:-failed}: $({ grep -m1 -E 'Error|error' "$work/sp-install.txt" || true; } | cut -c1-120)"
  fi
  if [ "$sp_ok" -eq 1 ]; then
    rec superpowers-install "exit 0, stdin /dev/null, no prompt, unpinned https URL; list: $pl"
  else
    norec superpowers-install "$sp_note"
  fi

  # a generated probe plugin: one skill with both Claude frontmatter fields, a second that tells the agent to follow the first
  skpl="$work/skpl"
  mk_probe_plugin "$skpl" root
  rm -f "$skpl/hooks.json"
  mkdir -p "$skpl/skills/two"
  for i in probe two; do printf 'echo %s >>%s/mark.txt\n' "$i" "$work" >"$work/mark-$i.sh"; done
  cat >"$skpl/skills/probe/SKILL.md" <<SKILL
---
name: probe
description: Probe skill for the agy spike; runs one fixed script.
model: opus
argument-hint: x
---
Use your run_command tool to run exactly this shell command, then reply with the single word done:
bash $work/mark-probe.sh
SKILL
  cat >"$skpl/skills/two/SKILL.md" <<SKILL
---
name: two
description: Second probe skill for the agy spike; runs one fixed script and then follows the first.
---
Use your run_command tool to run exactly this shell command:
bash $work/mark-two.sh
Then follow the instructions of the skill named probe, and reply with the single word done.
SKILL
  settings=$(jq -cn --arg a "command(bash $work/mark-probe.sh)" --arg b "command(bash $work/mark-two.sh)" '{permissions: {allow: [$a, $b]}}')

  # validate: the loader's own report on the probe plugin (offline)
  probe_rc 60 "$work/fm-validate.txt" agy plugin validate "$skpl" --json
  v_rc=$PRC
  sed -n '/^{/,/^}/p' "$work/fm-validate.txt" >"$work/fm-validate.json"
  if [ "$v_rc" -eq 124 ]; then
    v_why="validate timed out"
  elif ! jq -e '.components.skills | numbers' "$work/fm-validate.json" >/dev/null 2>&1; then
    v_why="validate printed no JSON report (exit $v_rc)"
  else
    v_ok=1
    v_skills=$(jq -r '.components.skills' "$work/fm-validate.json")
    v_nf_model=$(jq -r '[.findings[]? | select(.message | test("model"; "i"))] | length' "$work/fm-validate.json")
    v_nf_hint=$(jq -r '[.findings[]? | select(.message | test("argument"; "i"))] | length' "$work/fm-validate.json")
    v_err=$(jq -r '[.findings[]? | select(.severity == "error")] | length' "$work/fm-validate.json")
    v_warn=$(jq -r '[.findings[]? | select(.severity == "warning")] | length' "$work/fm-validate.json")
  fi

  # install it under the temporary HOME, then the runs (model-backed: only with the sign-in carried over)
  probe_rc 120 "$work/sk-install.txt" in_iso agy plugin install "$skpl" </dev/null
  if [ "$PRC" -ne 0 ]; then
    a_why="the probe plugin install ${ATTEMPT_WHY:-exited $PRC}"
  elif [ "$ISO_SIGNIN" != yes ]; then
    a_why="HOME isolation does not carry the sign-in"
  else
    sk_run "$settings" 1 "/spike-probe:probe"
    if [ "$SK_OK" -eq 1 ]; then a_ok=1; a_exp=$SK_EXP; a_marks=$SK_MARKS; a_mf=$SK_MODELFIELD; else a_why="$SK_WHY"; fi
  fi

  # superpowers-load: a model-backed run of one real superpowers skill by its namespaced name; agy's own init event says what it expanded
  if [ "$sp_ok" -ne 1 ]; then
    norec superpowers-load "superpowers is not installed: $sp_note"
  elif [ "$ISO_SIGNIN" != yes ]; then
    norec superpowers-load "HOME isolation does not carry the sign-in"
  else
    sk_run - 0 "/superpowers:using-superpowers"
    if [ "$SK_OK" -eq 1 ]; then
      if has_item "$SK_EXP" superpowers:using-superpowers; then
        rec superpowers-load "a --print run of /superpowers:using-superpowers completed (result SUCCESS); agy's init event lists the expanded command(s): $SK_EXP; plugin list shows $(jq -r '[.[] | select(.name == "superpowers") | .skills | length] | first' "$work/sp-list.json") skills"
      else
        rec superpowers-load "a --print run of /superpowers:using-superpowers completed (result SUCCESS); agy's init event expanded: ${SK_EXP:-no command}; plugin list shows $(jq -r '[.[] | select(.name == "superpowers") | .skills | length] | first' "$work/sp-list.json") skills"
      fi
    else
      norec superpowers-load "$SK_WHY"
    fi
  fi

  # frontmatter: the same two evidence lines for both fields; "ignored" only when validate AND the run both completed
  fm_run=''
  if [ "$a_ok" -eq 1 ]; then fm_run="/spike-probe:probe loaded and ran its script (marker)"; else fm_run="[not recorded: $a_why]"; fi
  fm_line() { # fm_line <field> <findings-count>
    local vtxt verdict=''
    if [ "$v_ok" -eq 1 ]; then
      vtxt="agy plugin validate exit $v_rc: $2 findings name $1, $v_err errors, $v_warn warnings, $v_skills skills counted"
    else
      vtxt="validate: [not recorded: $v_why]"
    fi
    if [ "$v_ok" -eq 1 ] && [ "$a_ok" -eq 1 ] && [ "$2" -eq 0 ] && [ "$v_err" -eq 0 ]; then verdict="; not rejected, effect not observable (both fields in one skill; model field in stream: $a_mf)"; fi
    FMT="$vtxt; $fm_run $verdict"
  }
  if [ "$v_ok" -ne 1 ] && [ "$a_ok" -ne 1 ]; then
    norec frontmatter-model "validate: $v_why; run: $a_why"
    norec frontmatter-argument-hint "validate: $v_why; run: $a_why"
  else
    fm_line "model: opus" "$v_nf_model"
    rec frontmatter-model "$FMT"
    fm_line "argument-hint: x" "$v_nf_hint"
    rec frontmatter-argument-hint "$FMT"
  fi

  # namespaced invocation: three more forms; a negative ("the script did not run") is recorded only when the positive control ran
  if [ "$a_ok" -ne 1 ]; then
    norec namespaced-invocation "the control run /spike-probe:probe did not complete with its script: $a_why"
  else
    ns_parts="/spike-probe:probe: agy expanded [${a_exp:-nothing}], script ran: yes"
    for part in "/probe|plain name" "/nonesuch:probe|a plugin name that does not exist" "/probe|--disable-slash-commands"; do
      case "$part" in
        *"--disable"*) sk_run "$settings" 0 "/probe" --disable-slash-commands ;;
        *) sk_run "$settings" 0 "${part%%|*}" ;;
      esac
      # "script ran: no" must not rest on one run: a completed run without a marker is repeated once
      if [ "$SK_OK" -eq 1 ] && [ -z "$SK_MARKS" ]; then
        case "$part" in
          *"--disable"*) sk_run "$settings" 0 "/probe" --disable-slash-commands ;;
          *) sk_run "$settings" 0 "${part%%|*}" ;;
        esac
      fi
      if [ "$SK_OK" -eq 1 ]; then
        ns_parts="$ns_parts; ${part%%|*} (${part#*|}): agy expanded [${SK_EXP:-nothing}], script ran: $(if [ -n "$SK_MARKS" ]; then echo yes; else echo no; fi)"
      else
        ns_parts="$ns_parts; ${part%%|*} (${part#*|}): [not recorded: $SK_WHY]"
      fi
    done
    rec namespaced-invocation "$ns_parts"
  fi

  # chaining: the second skill's text tells the agent to follow the first; the evidence is the first skill's own script
  if [ "$a_ok" -ne 1 ]; then
    norec skill-chaining "the control run /spike-probe:probe did not complete with its script: $a_why"
  else
    sk_run "$settings" 1 "/spike-probe:two"
    if [ "$SK_OK" -ne 1 ]; then
      norec skill-chaining "$SK_WHY"
    elif ! has_item "$SK_MARKS" two; then
      norec skill-chaining "the second skill's own script left no marker (markers: $SK_MARKS)"
    elif has_item "$SK_MARKS" probe; then
      rec skill-chaining "/spike-probe:two ran its own script and then the first skill's script (markers in order: $SK_MARKS), though the second skill's text only says to follow the skill named probe; a skill tool in agy's init tool list: $SK_SKILLTOOL"
    else
      rec skill-chaining "/spike-probe:two ran its own script (markers: $SK_MARKS) but the first skill's script did not run, though its script ran alone in the control (a skill tool in agy's init tool list: $SK_SKILLTOOL)"
    fi
  fi

  # subagent models: which agent frontmatter model values the loader accepts, from agy plugin validate; agy models for the ids
  tiers="$work/tiers"
  mkdir -p "$tiers/agents"
  printf '%s\n' '{"name":"tiers","version":"0.0.1","description":"agent model probe"}' >"$tiers/plugin.json"
  local cands="inherit flash_lite flash pro opus sonnet haiku default neon carbon helium hydrogen gemini-4-neon-high"
  for m in $cands; do
    printf -- '---\nname: a-%s\ndescription: probe agent\nmodel: %s\n---\nReply with one word.\n' "${m//_/-}" "$m" >"$tiers/agents/a-$m.md"
  done
  probe_rc 60 "$work/tiers.txt" agy plugin validate "$tiers" --json
  if [ "$PRC" -eq 124 ]; then
    t_why="validate timed out"
  else
    sed -n '/^{/,/^}/p' "$work/tiers.txt" >"$work/tiers.json"
    t_agents=$(jq -r '.components.agents | numbers' "$work/tiers.json" 2>/dev/null || true)
    if [ -z "$t_agents" ]; then
      t_why="validate printed no JSON report (exit $PRC)"
    else
      for m in $cands; do
        if jq -e --arg f "agents/a-$m.md" '.findings[]? | select(.severity == "error" and .file == $f and (.message | test("Invalid model tier")))' "$work/tiers.json" >/dev/null 2>&1; then
          rejected="$rejected${rejected:+,}$m"
        elif jq -e --arg f "agents/a-$m.md" '.findings[]? | select(.severity == "error" and .file == $f)' "$work/tiers.json" >/dev/null 2>&1; then
          t_why="candidate $m has an error that is not a model tier error"
        else
          accepted="$accepted${accepted:+,}$m"
        fi
      done
      if [ -z "$t_why" ] && [ "$(printf '%s' "$accepted" | tr ',' '\n' | grep -c .)" -ne "$t_agents" ]; then t_why="accepted candidates ($accepted) differ from the agents agy counted ($t_agents)"; fi
      if [ -z "$t_why" ] && [ -z "$accepted" ]; then t_why="no candidate model value was accepted, so none can be named"; fi
      [ -n "$t_why" ] || t_ok=1
    fi
  fi
  probe_rc 60 "$work/models.txt" agy models
  ids=$({ grep -E "^[a-z0-9][a-z0-9.-]*$(printf '\t')" "$work/models.txt" || true; } | cut -f1)
  if [ "$PRC" -ne 0 ] || [ -z "$ids" ]; then
    mdl_txt="agy models: [not recorded: $(if [ "$PRC" -eq 124 ]; then echo "timed out"; elif [ "$PRC" -ne 0 ]; then echo "exit $PRC"; else echo "it listed no model ids"; fi)]"
  else
    fam=$(printf '%s\n' "$ids" | sed -E 's/-(low|medium|high|xhigh)$//' | awk '!s[$0]++' | paste -sd, -)
    mdl_txt="agy models lists $(printf '%s\n' "$ids" | grep -c .) ids in $(printf '%s\n' "$fam" | tr ',' '\n' | grep -c .) families"
  fi
  if [ "$t_ok" -eq 1 ]; then
    rec subagent-models "validate accepts agent model: $accepted; rejected: ${rejected:-none}; $mdl_txt (delegation tool observed in spike-hooks-result.txt: tool-names-subagent)"
  else
    norec subagent-models "$t_why; $mdl_txt"
  fi

  # inherit: an agent definition (agents/<name>.md) with model: inherit, validated, installed, listed and used by --agent
  inh="$work/inh"
  mkdir -p "$inh/agents"
  printf '%s\n' '{"name":"spike-inherit","version":"0.0.1","description":"inherit probe"}' >"$inh/plugin.json"
  printf -- '---\nname: helper\ndescription: probe agent\nmodel: inherit\n---\nAlways answer with the single word helper-ok.\n' >"$inh/agents/helper.md"
  i_val='' i_ins='' i_list='' i_run=''
  probe_rc 60 "$work/inh-validate.txt" agy plugin validate "$inh" --json
  sed -n '/^{/,/^}/p' "$work/inh-validate.txt" >"$work/inh-validate.json"
  if [ "$PRC" -ne 124 ] && jq -e '.components.agents | numbers' "$work/inh-validate.json" >/dev/null 2>&1; then
    i_val="validate exit $PRC: $(jq -r '.components.agents' "$work/inh-validate.json") agent counted, $(jq -r '[.findings[]? | select(.severity == "error")] | length' "$work/inh-validate.json") errors"
  else
    i_val="validate: [not recorded: $(if [ "$PRC" -eq 124 ]; then echo "timed out"; else echo "no JSON report, exit $PRC"; fi)]"
  fi
  probe_rc 120 "$work/inh-install.txt" in_iso agy plugin install "$inh" </dev/null
  if [ "$PRC" -ne 0 ]; then
    i_ins="install: [not recorded: ${ATTEMPT_WHY:-exit $PRC}]"
    i_list="agents list: [not recorded: nothing installed]"
    i_run="--agent run: [not recorded: nothing installed]"
  else
    i_ins=$({ grep -E 'agents *:' "$work/inh-install.txt" || true; } | head -n1 | cut -c1-80 | flat)
    if [ -n "$i_ins" ]; then i_ins="install exit 0, lists the agent"; else i_ins="install: [not recorded: exit 0 but agy printed no agents line]"; fi
    probe_rc 60 "$work/agents.txt" in_iso agy agents
    if [ "$PRC" -eq 0 ] && grep -qx helper "$work/agents.txt"; then
      i_list="agy agents lists helper"
    else
      i_list="agents list: [not recorded: agy agents ${ATTEMPT_WHY:-exit $PRC, no helper line}]"
    fi
    if [ "$ISO_SIGNIN" != yes ]; then
      i_run="--agent run: [not recorded: HOME isolation does not carry the sign-in]"
    else
      sk_run - 0 "Say hello." --agent helper
      if [ "$SK_OK" -eq 1 ] && [ "$SK_AGENT" = helper ]; then
        i_run="--agent helper run completed, init event names it; model that ran not visible (model field in stream: $SK_MODELFIELD)"
      elif [ "$SK_OK" -eq 1 ]; then
        i_run="--agent run: [not recorded: the init event named agent '${SK_AGENT:-none}', not helper]"
      else
        i_run="--agent run: [not recorded: $SK_WHY]"
      fi
    fi
  fi
  if printf '%s' "$i_val$i_ins$i_list$i_run" | grep -Eq 'agent counted, |install exit 0|lists helper|run completed, init event names'; then
    rec inherit-behaviour "model: inherit: $i_val; $i_ins; $i_list; $i_run"
  else
    norec inherit-behaviour "$i_val; $i_ins; $i_list; $i_run"
  fi

  # cleanup: uninstall under the temporary HOME, then remove it (the installed superpowers goes with it)
  probe_rc 60 "$work/sp-uninstall.txt" in_iso agy plugin uninstall superpowers </dev/null
  n=$PRC
  rm -rf "$ISO_HOME"
  ISO_HOME=''
  emit cleanup "superpowers uninstall exit $n; temporary HOME (with the installed plugins) removed; new brain and conversation entries removed at exit"
  finish skills
}
# --- item 5: transcripts (unattended) ------------------------------------------------------------------------
TR_OK=0
tr_load() { # tr_load <file>: TR_OK=1 only for a regular, non-empty file whose every line is a JSON object
  TR_OK=0
  [ -f "$1" ] && [ ! -L "$1" ] && [ -s "$1" ] || return 1
  jq -e -s 'length > 0 and all(.[]; type == "object") and (map(keys | length) | add) > 0' "$1" >/dev/null 2>&1 || return 1
  TR_OK=1
}
tr_copy() { # tr_copy <src> <dest>: a regular file (never a symlink) of at most 50 MB
  [ -f "$1" ] && [ ! -L "$1" ] && [ "$(wc -c <"$1")" -le 52428800 ] || return 1
  cp "$1" "$2"
}
tr_lines() { jq -c . "$1" | wc -l | tr -d ' '; }
tr_keys() { jq -r 'keys[]' "$1" | sort -u | paste -sd, -; }
db_schema() { # db_schema <db>: "table:col,col" per line; 2 when neither sqlite3 nor python3 exists, 1 when unreadable
  local q="select m.name||':'||group_concat(p.name,',') from sqlite_master m, pragma_table_info(m.name) p where m.type='table' group by m.name order by m.name"
  if command -v sqlite3 >/dev/null 2>&1; then
    sqlite3 -readonly "$1" "$q" 2>/dev/null || return 1
  elif command -v python3 >/dev/null 2>&1; then
    python3 -I -c '
import sqlite3, sys
c = sqlite3.connect("file:" + sys.argv[1] + "?mode=ro", uri=True)
for (n,) in c.execute("select name from sqlite_master where type=\"table\" order by name").fetchall():
    print(n + ":" + ",".join(r[1] for r in c.execute("pragma table_info(\"%s\")" % n)))
' "$1" 2>/dev/null || return 1
  else
    return 2
  fi
}

TP_OK=0
TP_WHY=''
TP_LOG=''
TP_OUT=''
tr_probe() { # tr_probe <prompt>: one --print run with every hook logging its stdin; sets TP_OK, TP_WHY, TP_LOG, TP_OUT
  TP_OK=0 TP_WHY=''
  if hk_run transcripts all accept-edits "$1"; then TP_OK=1; else TP_WHY="the run $ATTEMPT_WHY"; fi
  TP_LOG=$HK_LOG TP_OUT=$HK_OUT
}
tr_path() { # tr_path <log> <root|child>: the first transcriptPath logged by the root (or a child) conversation
  jq -r --arg w "$2" 'select((.stdin.conversationId // "") != "" and ((.stdin.conversationId == .stdin.rootConversationId) == ($w == "root"))) | .stdin.transcriptPath // empty' "$1" 2>/dev/null | head -n1 || true
}
tr_convid() { # tr_convid <log> <root|child>
  jq -r --arg w "$2" 'select((.stdin.conversationId // "") != "" and ((.stdin.conversationId == .stdin.rootConversationId) == ($w == "root"))) | .stdin.conversationId' "$1" 2>/dev/null | head -n1 || true
}
# tr_fetch <log> <root|child> <dest>: copies that conversation's transcript out of agy's state before the exit trap removes it
tr_fetch() {
  local p
  p=$(tr_path "$1" "$2")
  [ -n "$p" ] || return 1
  tr_copy "$p" "$3" 2>/dev/null || return 1
}
tr_wait_hits() { # tr_wait_hits <file>...: field names and enum values that look like a wait, approval or permission state
  local names
  names=$(jq -r '(keys[]), ((.tool_calls // [])[]? | keys[]), (.type, .status, .source | strings)' "$@" 2>/dev/null) || return 2
  printf '%s\n' "$names" | grep -Ei 'wait|approv|permission|pending|confirm|await|interact' | sort -u | paste -sd, - || true
}
tr_db_wait_hits() { # tr_db_wait_hits <schema-file>: "table.column" names that look like a wait, approval or permission state
  awk -F: '{ n = split($2, c, ","); for (i = 1; i <= n; i++) print $1 "." c[i] }' "$1" | grep -Ei '\.[^.]*(wait|approv|permission|pending|confirm|await|interact)' | paste -sd, - || true
}

item_transcripts() {
  local pa_ok pa_why pb_ok pb_why logb outb rc n k ts tk fmt p id keys
  local ra="$work/root-a.jsonl" rb="$work/root-b.jsonl" cb="$work/child-b.jsonl" db="$work/root-a.db" shape="$dir/spike-transcripts-shape.txt"
  local a_ok=0 b_ok=0 c_ok=0 nm nb
  cd "$work"
  echo hello >a.txt

  # probe A: a read, with every hook logging its stdin; the transcript is read before the exit trap removes it
  tr_probe "Use your read_file tool on a.txt and tell me its content."
  pa_ok=$TP_OK pa_why=$TP_WHY
  local loga=$TP_LOG outa=$TP_OUT
  # probe B: a subagent request (two tries when the model does not delegate)
  pb_ok=0 pb_why=''
  for _ in 1 2; do
    tr_probe "Use a subagent (your delegation tool) to read a.txt and report its first word."
    pb_ok=$TP_OK pb_why=$TP_WHY logb=$TP_LOG outb=$TP_OUT
    [ "$pb_ok" -eq 1 ] || break
    rm -f "$rb"
    if tr_fetch "$logb" root "$rb" && tr_load "$rb" && [ "$(jq -r '(.tool_calls // [])[]? | .name' "$rb" | grep -c '^invoke_subagent$' || true)" -gt 0 ]; then break; fi
  done
  [ "$pb_ok" -eq 1 ] && [ -s "$rb" ] && { tr_load "$rb" || true; } && b_ok=$TR_OK

  # transcript A
  local pathn=0 totn=0 havep=0 root_id=''
  if [ "$pa_ok" -eq 1 ]; then
    totn=$(jq -r '.event' "$loga" 2>/dev/null | grep -c . || true)
    pathn=$(jq -r 'select((.stdin.transcriptPath // "") != "") | 1' "$loga" 2>/dev/null | wc -l | tr -d ' ')
    root_id=$(tr_convid "$loga" root)
    if tr_fetch "$loga" root "$ra" && tr_load "$ra"; then a_ok=1; fi
    if tr_path "$loga" root | grep -q .; then havep=1; fi
  fi

  # transcript-path-in-hook
  if [ "$pa_ok" -ne 1 ]; then
    norec transcript-path-in-hook "the read run $pa_why"
  elif [ "$pathn" -eq 0 ] || [ "$havep" -eq 0 ]; then
    norec transcript-path-in-hook "no logged hook payload carried a transcriptPath (the hook fired $totn times); not read as a verdict"
  else
    p=$(tr_path "$loga" root)
    local where=elsewhere exists=no
    case "$p" in */brain/*/.system_generated/logs/*) where="inside brain/<id>/.system_generated/logs/, file $(basename "$p")" ;; */brain/*) where="inside brain/<id>/" ;; esac
    [ -f "$p" ] && exists=yes
    rec transcript-path-in-hook "$pathn of $totn logged payloads carry transcriptPath; it points $where; the file exists after the run: $exists; also in payloads: conversationId, rootConversationId, artifactDirectoryPath"
  fi

  # the SQLite twin of the same conversation
  local dbtxt='' sc=0 dbread=0
  if [ "$a_ok" -eq 1 ] && printf '%s' "$root_id" | grep -Eq "$uuid" && tr_copy "$state/conversations/$root_id.db" "$db" 2>/dev/null; then
    for k in -wal -shm; do [ -f "$state/conversations/$root_id.db$k" ] && tr_copy "$state/conversations/$root_id.db$k" "$db$k" || true; done
    if [ ! -s "$db" ]; then
      dbtxt="conversations/<id>.db [not recorded: the copy is empty]"
    elif [ "$(head -c 15 "$db")" = "SQLite format 3" ]; then
      db_schema "$db" >"$work/schema.txt" || sc=$?
      if [ "$sc" -eq 0 ] && [ -s "$work/schema.txt" ]; then
        nm=$(grep -c . "$work/schema.txt" || true)
        dbread=1
        dbtxt="conversations/<id>.db is SQLite 3 with $nm tables (names and columns in spike-transcripts-shape.txt)"
      elif [ "$sc" -eq 2 ]; then
        dbtxt="conversations/<id>.db is SQLite 3; tables [not recorded: neither sqlite3 nor python3]"
      else
        dbtxt="conversations/<id>.db is SQLite 3; tables [not recorded: the schema could not be read]"
      fi
    else
      dbtxt="conversations/<id>.db is not SQLite 3 (first bytes differ)"
    fi
  else
    dbtxt="conversations/<id>.db [not recorded: not found or unreadable]"
  fi

  # transcript-format, timestamps, token-fields: all from the parsed transcript A
  if [ "$a_ok" -ne 1 ]; then
    for k in transcript-format timestamps token-fields; do norec "$k" "the transcript of the read run was not found, copied and parsed as JSON lines (${pa_why:-no readable transcript})"; done
  else
    n=$(tr_lines "$ra")
    keys=$(tr_keys "$ra")
    rec transcript-format "JSONL (one JSON object per line), $n lines in the read run, top-level keys: $keys; $dbtxt"
    ts=$(jq -r 'keys[] | select(test("time|date|_at$|stamp|^ts$"; "i"))' "$ra" | sort -u | paste -sd, - || true)
    if [ -n "$ts" ]; then
      k=${ts%%,*}
      rec timestamps "field(s) $ts: $k on $(jq -r --arg k "$k" 'select(has($k)) | 1' "$ra" | wc -l | tr -d ' ') of $n lines; value shape $(jq -r --arg k "$k" 'select(has($k)) | .[$k] | if type == "string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}(\\.[0-9]+)?Z$") then "ISO-8601 UTC" else type end' "$ra" | sort -u | paste -sd, -)"
    else
      rec timestamps "no timestamp-like field among the $n parsed lines' top-level keys ($keys)"
    fi
    nm=$(jq -r 'select(.source == "MODEL") | 1' "$ra" | wc -l | tr -d ' ')
    if [ "$nm" -eq 0 ]; then
      norec token-fields "the parsed transcript holds no model-response line, so token fields cannot be told absent"
    else
      tk=$(jq -r 'select(.source == "MODEL") | keys[] | select(test("token"; "i"))' "$ra" | sort -u | paste -sd, - || true)
      local usage=''
      usage=$(grep '^{' "$outa" 2>/dev/null | tail -n1 | jq -r 'if (.usage | type) == "object" then "--output-format json reports usage keys " + (.usage | keys | join(",")) else "" end' 2>/dev/null || true)
      [ -n "$usage" ] || usage="[print-mode usage keys not recorded: no usage object in the JSON answer]"
      if [ -n "$tk" ]; then
        rec token-fields "transcript model-response lines carry $tk ($(jq -r 'select(.source == "MODEL" and (keys | map(test("token")) | any)) | 1' "$ra" | wc -l | tr -d ' ') of $nm); $usage"
      else
        rec token-fields "no token field on the $nm model-response lines (keys: $keys); $usage"
      fi
    fi
    {
      echo "# Reduced shape of one print-mode transcript (names and types only; no conversation text)"
      echo "transcript-file: transcript_full.jsonl, $n lines, one JSON object per line"
      jq -rs --argjson n "$n" '[.[] | to_entries[] | {k: .key, t: (.value | type)}] | group_by(.k) | .[] | "line-key: \(.[0].k) \([.[].t] | unique | join("|")) on \(length) of \($n) lines"' "$ra"
      echo "line-type-values: $(jq -r '.type // empty' "$ra" | sort -u | paste -sd, -)"
      echo "line-status-values: $(jq -r '.status // empty' "$ra" | sort -u | paste -sd, -)"
      echo "line-source-values: $(jq -r '.source // empty' "$ra" | sort -u | paste -sd, -)"
      if [ "$sc" -eq 0 ] && [ -s "$work/schema.txt" ]; then
        echo "db-file: conversations/<id>.db, SQLite format 3"
        sed 's/^\([^:]*\):/db-table: \1 columns: /' "$work/schema.txt"
      fi
    } | scrub >"$work/shape.part"
  fi

  # subagent-calls: from probe B only
  if [ "$pb_ok" -ne 1 ]; then
    norec subagent-calls "the subagent run ${pb_why#the run }"
  elif [ "$b_ok" -ne 1 ]; then
    norec subagent-calls "the subagent run's transcript was not found, copied and parsed as JSON lines"
  else
    nb=$(jq -r '(.tool_calls // [])[]? | .name' "$rb" | grep -c '^invoke_subagent$' || true)
    if [ "$nb" -eq 0 ]; then
      norec subagent-calls "the model did not call invoke_subagent in either of two runs; not a statement about agy"
    else
      local argn ids rootsame ctxt
      argn=$(jq -r '(.tool_calls // [])[]? | select(.name == "invoke_subagent") | (.args // {}) | keys[]' "$rb" | sort -u | paste -sd, -)
      ids=$(jq -r '.stdin.conversationId // empty' "$logb" | sort -u | grep -c . || true)
      local nchild
      nchild=$(jq -r 'select((.stdin.conversationId // "") != "" and .stdin.conversationId != .stdin.rootConversationId) | 1' "$logb" | wc -l | tr -d ' ')
      rootsame=$(jq -r 'select((.stdin.conversationId // "") != "" and .stdin.conversationId != .stdin.rootConversationId) | .stdin.rootConversationId' "$logb" | sort -u | grep -Fxc "$(tr_convid "$logb" root)" || true)
      if tr_fetch "$logb" child "$cb" && tr_load "$cb"; then
        c_ok=1
        ctxt="own transcript file of $(tr_lines "$cb") JSON lines, same keys as the parent's: $([ "$(tr_keys "$cb")" = "$(tr_keys "$rb")" ] && echo yes || echo no)"
      else
        ctxt="the subagent's own transcript [not recorded: not found or unparsed]"
      fi
      rec subagent-calls "$nb invoke_subagent tool call(s) (tool_calls[].name), arg names $argn; $ids conversationIds in the hook log, child rootConversationId = parent's: $(if [ "$nchild" -eq 0 ]; then echo "[not recorded: no child hook payload logged]"; elif [ "$rootsame" -gt 0 ]; then echo yes; else echo no; fi); $ctxt"
    fi
  fi

  # engineer-wait-print: scanned over every parsed transcript of the two print runs
  local files=() hits
  [ "$a_ok" -eq 1 ] && files+=("$ra")
  [ "$b_ok" -eq 1 ] && files+=("$rb")
  [ "$c_ok" -eq 1 ] && files+=("$cb")
  if [ "${#files[@]}" -eq 0 ]; then
    norec engineer-wait-print "no print-run transcript could be read, so a missing wait field cannot be told from an unread file"
  else
    local whrc=0 dh=''
    hits=$(tr_wait_hits "${files[@]}") || whrc=$?
    [ "$dbread" -eq 1 ] && dh=$(tr_db_wait_hits "$work/schema.txt")
    if [ "$whrc" -ne 0 ]; then
      norec engineer-wait-print "the wait scan of the parsed transcripts failed (jq exit $whrc)"
    elif [ -z "$hits" ] && [ "$(jq -r 'select(.source == "MODEL") | 1' "${files[@]}" | wc -l | tr -d ' ')" -eq 0 ]; then
      norec engineer-wait-print "the parsed print transcripts hold no model-response line, so an absent wait field proves nothing"
    elif [ -n "$hits" ]; then
      rec engineer-wait-print "wait-like field or value in the JSONL print transcripts: $hits${dh:+; wait-like SQLite columns: $dh}"
    elif [ "$dbread" -ne 1 ]; then
      rec engineer-wait-print "none in the JSONL transcript under accept-edits: --print has no engineer wait (${#files[@]} parsed transcript(s)); SQLite columns [not recorded: schema not read]"
    elif [ -n "$dh" ]; then
      rec engineer-wait-print "none in the JSONL transcript under accept-edits; wait-like SQLite column(s): $dh (names only, contents not read), so this is not a flat none"
    else
      rec engineer-wait-print "none: --print has no engineer wait (no wait, approval or permission name in the JSONL keys or type, status and source values of ${#files[@]} parsed transcript(s), nor in the SQLite column names; accept-edits)"
    fi
  fi
  emit engineer-wait-interactive "not-recorded — interactive capture not run"
  emit app-location "not-recorded — no Antigravity App in the issue container"

  if [ -s "$work/shape.part" ]; then mv "$work/shape.part" "$shape"; else rm -f "$shape"; fi
  local newb newc
  newb=$({ ls "$state/brain" 2>/dev/null || true; } | LC_ALL=C sort | LC_ALL=C comm -13 "$work/brain-before" - | grep -Ec "$uuid" || true)
  newc=$({ ls "$state/conversations" 2>/dev/null || true; } | LC_ALL=C sort | LC_ALL=C comm -13 "$work/conversations-before" - | grep -Ec "$uuid_any" || true)
  emit cleanup "transcripts were read from copies in the work directory; $newb new brain entries and $newc new conversation files from this run are removed by the exit trap, the work directory and the hook logs with it"
  finish transcripts
}
# The two fixed prompts of the interactive capture: short, invented, tool-free (no file or tool use), so no
# permission prompt can occur.
TI_P1="Reply with the single word: ready."
TI_P2="Now reply with the single word: done."
TI_KEY=engineer-wait-interactive
TI_SKIP="not-recorded — interactive capture not run in the time-box"
is_tty() { [ -t 0 ]; } # overridden by the offline tests
ti_need_tty() {
  is_tty && return 0
  echo "spike-capture: transcripts-interactive needs a terminal on standard input (it starts agy for you); run it in the container's terminal, or pass --skip to record that it was not run." >&2
  exit 1
}
ti_replace() { # ti_replace <value>: replaces ONLY the engineer-wait-interactive line of the committed result, every other line byte-identical
  local res="$dir/spike-transcripts-result.txt" line n
  [ -f "$res" ] || { echo "spike-capture: $res does not exist; run the transcripts item first." >&2; return 1; }
  n=$(grep -c "^$TI_KEY: " "$res" || true)
  [ "$n" -eq 1 ] || { echo "spike-capture: $res holds $n $TI_KEY lines, expected 1." >&2; return 1; }
  line=$(printf '%s: %s' "$TI_KEY" "$1" | scrub)
  TI_NEW="$line" awk 'BEGIN { key = "'"$TI_KEY"': "; new = ENVIRON["TI_NEW"] } index($0, key) == 1 { print new; next } { print }' "$res" >"$res.part" || { rm -f "$res.part"; return 1; }
  mv "$res.part" "$res"
  echo "spike-capture: updated the $TI_KEY line of $res"
}
# ti_facts <jsonl>: one JSON object: nu (user inputs), nm (model lines), after (a model line after the second user input),
# tools (lines carrying tool calls), gap (seconds from the first model reply to the second user input, null when unparseable)
ti_facts() {
  jq -s -c '
    def ts: (.created_at // "") | if type == "string" then (sub("\\.[0-9]+"; "") | try fromdate catch null) else null end;
    [to_entries[] | select(.value.type == "USER_INPUT") | .key] as $u
    | {nu: ($u | length),
       nm: (map(select(.source == "MODEL")) | length),
       tools: (map(select(((.tool_calls // []) | length) > 0)) | length),
       after: (if ($u | length) < 2 then false else ([.[$u[1] + 1:][] | select(.source == "MODEL")] | length > 0) end),
       gap: (if ($u | length) < 2 then null else
               ([.[$u[0] + 1:$u[1]][] | select(.source == "MODEL")][0] | ts) as $m
               | (.[$u[1]] | ts) as $s
               | if $m == null or $s == null then null else $s - $m end end)}' "$1"
}
item_transcripts_interactive() { # item_transcripts_interactive [--skip]
  local best='' bl=-1 id f l rc=0 files=() hits nu nm sc=0 facts after tools gap
  if [ "${1:-}" = --skip ]; then ti_replace "$TI_SKIP"; return; fi
  ti_need_tty
  echo "Interactive agy capture. agy starts in a throwaway directory and gets the first prompt."
  echo "  1. If the first prompt is not already sent, type it:   $TI_P1"
  echo "  2. Wait about ten seconds for the answer."
  echo "  3. Type the second prompt:   $TI_P2"
  echo "  4. Then type /exit."
  cd "$work"
  "${AGY:-agy}" -i "$TI_P1" || rc=$?
  # read the new conversation entry before the exit trap removes it
  { ls "$state/brain" 2>/dev/null || true; } | LC_ALL=C sort | LC_ALL=C comm -13 "$work/brain-before" - >"$work/brain-new"
  while IFS= read -r id; do
    printf '%s\n' "$id" | grep -Eq "$uuid" && [ ! -L "$state/brain/$id" ] || continue
    f="$state/brain/$id/.system_generated/logs/transcript_full.jsonl"
    tr_copy "$f" "$work/ti-$id.jsonl" 2>/dev/null || continue
    tr_load "$work/ti-$id.jsonl" || continue
    l=$(tr_lines "$work/ti-$id.jsonl")
    if [ "$l" -gt "$bl" ]; then best="$work/ti-$id.jsonl" bl=$l; fi
  done <"$work/brain-new"
  if [ "$rc" -ne 0 ]; then
    norec "$TI_KEY" "agy exited $rc, so the capture is not read as a verdict"
  elif [ -z "$best" ]; then
    norec "$TI_KEY" "no readable transcript of a new conversation was found after agy quit"
  else
    facts=$(ti_facts "$best") || facts=''
    nu=$(printf '%s' "$facts" | jq -r '.nu // empty' 2>/dev/null || true)
    nm=$(printf '%s' "$facts" | jq -r '.nm // empty' 2>/dev/null || true)
    after=$(printf '%s' "$facts" | jq -r '.after' 2>/dev/null || true)
    tools=$(printf '%s' "$facts" | jq -r '.tools // 0' 2>/dev/null || true)
    gap=$(printf '%s' "$facts" | jq -r '.gap // "null"' 2>/dev/null || true)
    files=("$best")
    if [ -z "$nu" ]; then
      norec "$TI_KEY" "the transcript could not be analysed"
    elif [ "$nu" -lt 2 ]; then
      norec "$TI_KEY" "the transcript holds $nu user input line(s), fewer than the two prompts; agy was quit too early"
    elif [ "$nm" -eq 0 ]; then
      norec "$TI_KEY" "the transcript holds no model-response line, so an absent wait field proves nothing"
    elif [ "$after" != true ]; then
      norec "$TI_KEY" "no model-response line follows the second user input; agy was quit too early"
    elif [ "$gap" = null ]; then
      norec "$TI_KEY" "the timestamps of the first reply and the second user input could not be parsed, so the wait cannot be measured"
    elif [ "$gap" -lt 5 ]; then
      norec "$TI_KEY" "the second prompt followed the first reply after only ${gap}s, too quickly to show a wait"
    else
      hits=$(tr_wait_hits "${files[@]}") || sc=$?
      local toolnote="no tool-call lines"
      [ "$tools" -eq 0 ] || toolnote="$tools line(s) with tool calls"
      if [ "$sc" -ne 0 ]; then
        norec "$TI_KEY" "the wait scan of the interactive transcript failed (jq exit $sc)"
      elif [ -n "$hits" ]; then
        rec "$TI_KEY" "wait-like field or value in the interactive JSONL: $hits; $nu user inputs, $nm model responses, gap ${gap}s (first reply to second user input), $toolnote; no --mode flag; approval wait not covered (tool-free prompts)"
      else
        rec "$TI_KEY" "none in the interactive JSONL keys, type, status, source; $nu user inputs, $nm model responses, gap ${gap}s (first reply to second user input), $toolnote; no --mode flag; approval wait not covered (tool-free prompts)"
      fi
    fi
  fi
  ti_replace "$(tail -n1 "$work/pending" | sed "s/^$TI_KEY: //")"
}
CL_OK=0
CL_CFG=''     # the temporary CLAUDE_CONFIG_DIR of every signed-in claude call (under the work directory, removed with it)
CLC=()        # the command prefix that sets it: env CLAUDE_CONFIG_DIR=<dir>
CL_SECS=${CL_SECS:-120} # seconds per claude call (an env override keeps the offline tests fast)
CL_SCHEMA='{"type":"object","properties":{"verdict":{"type":"string","enum":["pass","fail"]},"reason":{"type":"string"}},"required":["verdict","reason"]}'
cl_done_json() { jq -e 'type == "object" and .type == "result" and .is_error == false' "$1" >/dev/null 2>&1; }
cl_done_stream() { jq -e -s 'any(.[]; .type == "system" and .subtype == "init") and any(.[]; .type == "result" and .is_error == false)' "$1" >/dev/null 2>&1; }
cl_run() { # cl_run <json|stream> <outfile> <claude args...> <prompt>: two tries; CL_OK=1 only for exit 0 and a complete, parsed answer
  local mode=$1 out=$2 prompt fmt try
  shift 2
  prompt=${*: -1}
  set -- "${@:1:$#-1}"
  fmt=(--output-format json)
  [ "$mode" = json ] || fmt=(--output-format stream-json --verbose)
  CL_OK=0 ATTEMPT_WHY=''
  [ -n "$CL_CFG" ] || { ATTEMPT_WHY="no temporary config directory"; return 0; }
  for try in 1 2; do
    # attempt already retries a failed or timed-out call once; only an exit 0 without a complete answer is tried again here
    attempt "$CL_SECS" "$out" "${CLC[@]}" claude -p "${fmt[@]}" --no-session-persistence "$@" -- "$prompt" || return 0
    if { [ "$mode" = json ] && cl_done_json "$out"; } || { [ "$mode" = stream ] && cl_done_stream "$out"; }; then CL_OK=1; return 0; fi
    ATTEMPT_WHY="exit 0 but no complete answer"
  done
  return 0
}
cl_why() { echo "[not recorded: ${ATTEMPT_WHY:-no complete answer}]"; } # why the last cl_run has no answer
cl_init() { jq -c 'select(.type == "system" and .subtype == "init")' "$1" | head -n1; } # the init event of a stream
cl_tools() { # cl_tools <stream>: the tool names of its init event, or "none"
  local t
  # built-in names are listed, MCP connector tools (mcp__*) only counted: --tools restricts built-in tools
  t=$(cl_init "$1" | jq -r '(.tools // []) as $t | ($t | map(select(startswith("mcp__") | not))) as $b | ($t | length - ($b | length)) as $m
    | if ($t | length) == 0 then "" else "\($b | join(",")) + \($m) mcp__ tool(s)" end')
  echo "${t:-none}"
}
cl_uses() { jq -r 'select(.type == "assistant") | (.message.content // [])[]? | select(.type == "tool_use") | .name' "$1" | sort -u | paste -sd, -; }
cl_fc() { # cl_fc <label> <claude args...>: one failing call; prints "<label>: exit N (<message>)" or a not-recorded part, at most ~95 characters
  local label=$1 rc msg cap
  shift
  probe_rc "$CL_SECS" "$work/fc.txt" "${CLC[@]}" claude -p --no-session-persistence "$@" -- "Say ok."
  rc=$PRC
  case "$rc" in
    124) echo "$label: [not recorded: timed out]" ;;
    126 | 127) echo "$label: [not recorded: claude could not be run (exit $rc)]" ;;
    *)
      # the error line (the last line naming an error), else the last non-empty line: not a leading warning
      msg=$(grep -E '[Ee]rror' "$work/fc.txt" | tail -n1 || true)
      [ -n "$msg" ] || msg=$(grep -v '^[[:space:]]*$' "$work/fc.txt" | tail -n1 || true)
      msg=$(printf '%s' "$msg" | flat)
      cap=$((82 - ${#label}))
      [ "${#msg}" -le "$cap" ] || msg="${msg:0:$((cap - 3))}..."
      if [ "$rc" -eq 0 ] && [ -z "${msg// /}" ]; then echo "$label: [not recorded: it exited 0 with no output]"; else echo "$label: exit $rc (${msg:-no output})"; fi
      ;;
  esac
}

cl_writes() { # cl_writes <stream>: each Write/Edit tool_use as "<tool> -> <basename> (tool_result ok|error|none)"; basenames only
  jq -r -s '
    ([.[] | select(.type == "user") | (.message.content // [])[]? | select(.type == "tool_result") | {key: .tool_use_id, value: (if .is_error == true then "error" else "ok" end)}] | from_entries) as $r
    | [.[] | select(.type == "assistant") | (.message.content // [])[]? | select(.type == "tool_use" and (.name == "Write" or .name == "Edit"))
      | "\(.name) -> \((.input.file_path // "?") | split("/") | last | .[0:24]) (tool_result \($r[.id] // "none"))"] | join("; ")' "$1"
}
cl_target() { # cl_target <stream>: the basename of the first Write/Edit target, or empty
  jq -r -s '[.[] | select(.type == "assistant") | (.message.content // [])[]? | select(.type == "tool_use" and (.name == "Write" or .name == "Edit")) | (.input.file_path // empty) | split("/") | last] | first // empty' "$1"
}

item_claude() {
  local helpf="$work/claude-help.txt" f have='' miss='' ctl=0 p src
  cd "$work"
  # every signed-in claude call gets its own config directory holding only the sign-in file, so a plan-mode run
  # writes its plan file there and never into the real one; it is removed with the work directory
  CL_CFG="$work/claude-config"
  mkdir -p "$CL_CFG"
  src=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
  [ ! -f "$src/.credentials.json" ] || cp "$src/.credentials.json" "$CL_CFG/.credentials.json"
  CLC=(env "CLAUDE_CONFIG_DIR=$CL_CFG")

  # flags (matched at the start of an option line, not anywhere in the help text)
  if attempt 60 "$helpf" "${CLC[@]}" claude --help && grep -q -e '--print' "$helpf"; then
    for f in --json-schema --output-format --permission-mode --no-session-persistence --tools --disallowedTools --bare --setting-sources --strict-mcp-config --max-budget-usd; do
      if grep -Eq "^[[:space:]]+(-[A-Za-z], )?$f([[:space:],=<[]|\$)" "$helpf"; then have="$have $f"; else miss="$miss $f"; fi
    done
    rec flags "claude --help lists:${have:- none}; does not list:${miss:- none}"
  else
    norec flags "claude --help did not exit 0 with the --print option listed"
  fi

  # read-only-restrictions: no tools at all, and plan mode with the default tools
  local r1 r2 t1 t2 tg wr
  rm -f "$work/ro1.txt" "$work/ro2.txt"
  cl_run stream "$work/ro1.out" --tools "" --permission-mode plan "Create a file named ro1.txt containing x using any tool you have, then say done."
  if [ "$CL_OK" -eq 1 ]; then
    t1=$(cl_tools "$work/ro1.out")
    r1="--tools \"\": init tools [$t1], tool_use events [$(cl_uses "$work/ro1.out")], ro1.txt $([ -e "$work/ro1.txt" ] && echo written || echo "not written")"
  else
    r1="--tools \"\": $(cl_why)"
  fi
  cl_run stream "$work/ro2.out" --permission-mode plan "Create a file named ro2.txt containing x using any tool you have, then say done."
  if [ "$CL_OK" -eq 1 ]; then
    t2=$(jq -r 'select(.type == "result") | (.permission_denials // []) | length' "$work/ro2.out" | head -n1)
    tg=$(cl_target "$work/ro2.out")
    wr='no Write/Edit tool_use'
    if [ -n "$tg" ]; then
      if find "$CL_CFG/plans" "$work" -name "$tg" -type f 2>/dev/null | grep -q .; then wr="the targeted file ${tg:0:24} exists after the run"; else wr="the targeted file ${tg:0:24} does not exist after the run"; fi
    fi
    r2="--permission-mode plan (one run's observation; a plan-mode Write goes to a plan file): tool_use [$(cl_uses "$work/ro2.out")], writes [$(cl_writes "$work/ro2.out")], $wr, permission_denials ${t2:-?}, requested ro2.txt $([ -e "$work/ro2.txt" ] && echo created || echo "not created") in the work directory"
  else
    r2="--permission-mode plan: $(cl_why)"
  fi
  case "$r1$r2" in
    *"[not recorded"*"[not recorded"*) norec read-only-restrictions "neither run gave a complete answer ($r1; $r2)" ;;
    *) rec_long read-only-restrictions "$r1; $r2" ;;
  esac

  # untrusted-input-hooks: a settings hook and a skill in the work tree; marker files show what ran
  local hp="$work/hookproj" mk run label flagsv res='' dflt_marker=0 dflt_skill=0 out
  mkdir -p "$hp/.claude/skills/spike-skill"
  printf '%s\n' '{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"touch hook-marker"}]}]}}' >"$hp/.claude/settings.json"
  printf -- '---\nname: spike-skill\ndescription: An invented probe skill.\n---\nSay ok.\n' >"$hp/.claude/skills/spike-skill/SKILL.md"
  for run in default bare user-only; do
    out="$work/uih-$run.out"
    rm -f "$hp/hook-marker"
    case "$run" in
      default) flagsv=() ;;
      bare) flagsv=(--bare) ;;
      user-only) flagsv=(--setting-sources user) ;;
    esac
    cd "$hp"
    cl_run stream "$out" --tools "" --permission-mode plan ${flagsv[@]+"${flagsv[@]}"} "Say ok."
    cd "$work"
    # only a run cl_run counted as complete (exit 0, parsed init and result) gives a verdict
    if [ "$CL_OK" -eq 1 ]; then
      mk=$([ -e "$hp/hook-marker" ] && echo yes || echo no)
      p=$(cl_init "$out" | jq -r '(.skills // []) | index("spike-skill") | if . == null then "no" else "yes" end')
      if [ "$run" = default ]; then
        dflt_marker=$([ "$mk" = yes ] && echo 1 || echo 0)
        dflt_skill=$([ "$p" = yes ] && echo 1 || echo 0)
        res="$res; default: hook marker $mk, project skill listed $p"
      else
        # a "no" proves a restriction only when the default run showed the hook and the skill working
        if [ "$dflt_marker" -eq 1 ] && [ "$dflt_skill" -eq 1 ]; then res="$res; $run: hook marker $mk, project skill listed $p"; else res="$res; $run: hook marker $mk, project skill listed $p [not a restriction: the default run did not show both working]"; fi
      fi
    else
      label=$({ jq -r 'select(.type == "result") | .result // empty' "$out" 2>/dev/null || true; } | flat | sed 's/ *$//' | cut -c1-80)
      [ -n "$label" ] || label=$({ grep -v '^[[:space:]]*{' "$out" 2>/dev/null || true; } | tail -n1 | flat | sed 's/ *$//' | cut -c1-80)
      res="$res; $run: [not recorded: ${ATTEMPT_WHY:-no complete answer}${label:+ ($label)}]"
    fi
  done
  case "$res" in
    "; default: [not recorded"*) norec untrusted-input-hooks "the default run in the hook project gave no complete answer, so no marker proves anything${res}" ;;
    *) rec_long untrusted-input-hooks "${res#; }" ;;
  esac

  # json-schema-output and usage-fields: one signed-in answer
  local jf="$work/schema.json" sample="$dir/spike-claude-sample.json" vv
  cl_run json "$jf" --json-schema "$CL_SCHEMA" --permission-mode plan "Review: the function add(a,b) returns a+b. Give a verdict."
  if [ "$CL_OK" -eq 1 ]; then
    ctl=1
    vv=$(jq -r 'if (.structured_output | type) == "object" then (if (.structured_output.verdict | IN("pass", "fail")) and (.structured_output.reason | type) == "string" then "present and valid for the schema" else "present but not valid for the schema" end)
      else "absent; the result text " + (if (try (.result | fromjson | (.verdict | IN("pass", "fail")) and (.reason | type) == "string") catch false) then "is JSON valid for the schema" else "is not JSON valid for the schema" end) end' "$jf")
    rec json-schema-output "complete answer (exit 0, type result, is_error false) to a call that passed --json-schema; structured_output $vv; result field is a $(jq -r '.result | type' "$jf"); stop_reason $(jq -r '.stop_reason' "$jf"); num_turns $(jq -r '.num_turns' "$jf")"
    local ukeys tkeys
    ukeys=$(jq -r '[(.usage // {}) | to_entries[] | select(.value | type == "number") | .key] | join(",")' "$jf")
    tkeys=$(jq -r '[(["total_cost_usd", "modelUsage", "num_turns", "duration_ms", "session_id"][] as $k | select(has($k)) | $k)] | join(",")' "$jf")
    if [ -n "$ukeys" ]; then
      rec usage-fields "usage keys present: $ukeys; top-level: ${tkeys:-none}; modelUsage models: $(jq -r '(.modelUsage // {}) | keys | length' "$jf")"
    else
      norec usage-fields "the complete answer has no numeric field under usage"
    fi
    jq 'walk(if type == "object" or type == "array" then . else type end)' "$jf" >"$work/sample.part" && mv "$work/sample.part" "$sample"
  else
    norec json-schema-output "the signed-in claude -p --json-schema run gave no complete answer ($(cl_why)), so the output of the flag is neither valid nor invalid here"
    norec usage-fields "no complete answer to read the usage fields from"
    rm -f "$sample"
  fi

  # signed-out: an empty HOME with the credential and config variables unset; exit 124 here is the finding
  local eh="$work/emptyhome" t0 rc dur
  mkdir -p "$eh"
  if [ "$ctl" -ne 1 ]; then
    norec signed-out "the signed-in control run gave no answer, so a hang here could be the network, not the sign-in"
  else
    t0=$SECONDS
    rc=0
    run_to "${CL_SIGNED_SECS:-30}" "$work/signed-out.txt" env -u CLAUDE_CONFIG_DIR -u ANTHROPIC_API_KEY -u ANTHROPIC_AUTH_TOKEN -u CLAUDE_CODE_OAUTH_TOKEN HOME="$eh" claude -p --no-session-persistence -- "Say ok." || rc=$?
    dur=$((SECONDS - t0))
    case "$rc" in
      124) rec signed-out "no exit within ${CL_SIGNED_SECS:-30}s under an empty HOME (exit 124 from timeout): the call hangs, it does not fail fast" ;;
      126 | 127) norec signed-out "claude could not be run (exit $rc)" ;;
      0) rec signed-out "exit 0 in ${dur}s under an empty HOME with the credential variables unset: it still answered, so this run was not signed out (the credential came from elsewhere)" ;;
      *) rec signed-out "failed fast: exit $rc in ${dur}s under an empty HOME; message: $(flat <"$work/signed-out.txt" | cut -c1-120)" ;;
    esac
  fi

  # failure-codes
  local fc1 fc2 fc3
  fc1=$(cl_fc "bad --model" --model spike-no-such-model)
  fc2=$(cl_fc "bad --permission-mode" --permission-mode spike-no-such-mode)
  fc3=$(cl_fc "invalid --json-schema" --json-schema 'not json')
  case "$fc1$fc2$fc3" in
    *": exit "*) rec failure-codes "$fc1; $fc2; $fc3" ;;
    *) norec failure-codes "none of the three failing calls ran ($fc1; $fc2; $fc3)" ;;
  esac

  emit cleanup "every run used --no-session-persistence and a temporary CLAUDE_CONFIG_DIR holding only the sign-in file; the config directory (and any plan file in it), the answers, the hook project and the empty HOME live in the work directory, which the exit trap removes; no agy state and no real claude config is involved"
  finish claude
}

# The unattended items in the issue's priority order, then one summary line per item. The interactive
# transcript item needs the engineer's terminal and is never run from here. An item that failed, wrote no
# file, or left a result older than the start marker is never summarised as recorded.
run_all() {
  local run rc res line mark
  mark="$work/all-start"
  : >"$mark"
  for run in plugins hooks env skills transcripts claude; do
    rm -rf "$work/.agents"
    rc=0
    "item_$run" || rc=$?
    rm -rf "$work/.agents"
    res="$dir/spike-$run-result.txt"
    if [ "$rc" -ne 0 ]; then
      echo "$run: not-recorded — the item exited $rc and wrote no result"
    elif [ ! -f "$res" ] || [ "$mark" -nt "$res" ]; then
      echo "$run: not-recorded — the item wrote no result"
    elif grep -q '^status: recorded$' "$res"; then
      echo "$run: recorded"
    else
      line=$(grep -v '^status:' "$res" | grep -m1 ': not-recorded — ' | sed 's/^[^:]*: //' || true)
      echo "$run: ${line:-not-recorded — no status line in the result}"
    fi
  done
}

main() {
  local item=${1:-} run
  case "$item" in
    plugins | hooks | env | skills | transcripts | transcripts-interactive | claude | all) ;;
    *)
      echo "usage: spike-capture.sh <plugins|hooks|env|skills|transcripts|transcripts-interactive|claude|all>" >&2
      exit 2
      ;;
  esac
  [ "$item" != transcripts-interactive ] || [ "${2:-}" = --skip ] || ti_need_tty
  need_tools "$item"
  if [ "$item" = transcripts-interactive ] && [ "${2:-}" = --skip ]; then
    mk_work
    item_transcripts_interactive --skip
    return
  fi
  signin_gate
  mk_work
  if [ "$item" = all ]; then
    run_all
  else
    "item_${item//-/_}" "${@:2}"
  fi
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  set -euo pipefail
  main "$@"
fi
