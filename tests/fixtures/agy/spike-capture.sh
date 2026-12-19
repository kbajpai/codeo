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
      { ls "$state/$kind" 2>/dev/null || true; } | sort >"$work/$kind-after" || true
      { comm -13 "$work/$kind-before" "$work/$kind-after" || true; } >"$work/$kind-new"
      while IFS= read -r name; do
        [ -n "$name" ] && [ ! -L "$state/$kind/$name" ] || continue
        printf '%s\n' "${name%.db}" | grep -Eq "$uuid" || continue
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
    { ls "$state/$kind" 2>/dev/null || true; } | sort >"$work/$kind-before.part"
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
  args+=(-e 's/code_challenge=[^& "]*/<challenge>/g'
    -e 's#/(home|Users)/[^/ "]+#<home>#g'
    -e 's#/var/folders/[^ "]*#<tmp>#g'
    -e 's#/tmp/[^ "]*#<tmp>#g'
    -E -e "s/$uuid_any/<id>/g")
  sed "${args[@]}"
}

emit() { printf '%s: %s\n' "$1" "$(printf '%s' "$2" | scrub)" >>"$work/pending"; }

rec() { # rec <key> <text>
  local text
  text=$(printf '%s' "$2" | scrub | tr '\n' ' ' | cut -c1-300)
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
    ni_fn=rec; ni_txt="exit $rc with stdin from /dev/null and no prompt; output: $(grep -Eo '\[ok\].*|Installed to.*' "$work/install.txt" | flat)"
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
    rec install-pin-ref "dir@ref: exit $r1 $(grep -m1 Error "$work/pin-dir.txt" | sed "$trim"); repo@tag, no scheme: exit $r2 $(grep -m1 Error "$work/pin-host.txt" | sed "$trim"); https URL@tag: exit $r3 $(grep -m1 Error "$work/pin-url.txt" | sed "$trim"), repo not found: $(if grep -q "not found" "$work/pin-url.txt"; then echo yes; else echo no; fi); same URL unpinned: exit $r4, repo not found: $(if grep -q "not found" "$work/pin-ctl.txt"; then echo yes; else echo no; fi); plugin help install: exit $rh, general usage only: $(if grep -q "^Usage: agy plugin <command>" "$work/pin-help.txt"; then echo yes; else echo no; fi); install --help: $(grep -m1 Error "$work/pin-flag.txt" | sed "$trim")"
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
    conv="; claude-only install: exit $ci, files $(cd "$ISO_HOME/.gemini/config/plugins/spike-probe" 2>/dev/null && find . -type f | sort | tr "\n" " ")"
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
  { grep -E "$ENV_RE" "$1" 2>/dev/null || true; } | { grep -E '^[A-Za-z_][A-Za-z0-9_]*$' || true; } | sort -u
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
  env | cut -d= -f1 | { grep -E "$ENV_RE" || true; } | sort -u >"$work/env-inherited.txt"

  # the hook: PreInvocation writes the names (never the values) of the matching variables, then whether PLUGIN_ROOT
  # is the install directory; the skill's command (run by the agent through run_command) writes its own names file
  IFS= read -r -d '' hcmd <<'HOOKCMD' || true
env | cut -d= -f1 | grep -E '@RE@' | sort >'@W@/hook-env.tmp'; for n in $(env | cut -d= -f1 | grep -E '@RR@'); do eval "v=\${$n}"; if [ "$v" = '@PD@' ]; then echo "$n same"; else echo "$n different"; fi; done >'@W@/hook-root.txt'; mv '@W@/hook-env.tmp' '@W@/hook-env.txt'; echo done >>'@W@/hook-env.txt'
HOOKCMD
  hcmd=${hcmd%$'\n'}
  hcmd=${hcmd//@RE@/$ENV_RE}
  hcmd=${hcmd//@RR@/$ENV_ROOT_RE}
  hcmd=${hcmd//@W@/$work}
  hcmd=${hcmd//@PD@/$pdir}
  printf '%s\n' "env | cut -d= -f1 | grep -E '$ENV_RE' | sort >'$work/skill-env.txt'; echo ran >>'$work/skill-env.txt'" >"$work/skill-cmd.sh"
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
    hwhy=$(env_why "the workspace hook wrote no listing")
    swhy=$(env_why "the agent ran no shell command from the workspace skill (no names file)")
    label="workspace-level form (the plugin-installed form is not-recorded — HOME isolation does not carry the sign-in): "
  fi
  if [ "$ENV_RC" -eq 0 ] && [ "$(tail -n1 "$work/hook-env.txt" 2>/dev/null)" = "done" ]; then hook_ok=1; fi
  if [ "$ENV_RC" -eq 0 ] && [ "$(tail -n1 "$work/skill-env.txt" 2>/dev/null)" = ran ]; then skill_ok=1; fi
  env_names "$work/hook-env.txt" >"$work/hook-names.txt"
  env_names "$work/skill-env.txt" >"$work/skill-names.txt"
  hadd=$(comm -13 "$work/env-inherited.txt" "$work/hook-names.txt" | paste -sd, -)
  sadd=$(comm -13 "$work/env-inherited.txt" "$work/skill-names.txt" | paste -sd, -)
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

# One function per item; the probes arrive in later tasks.
item_skills() { :; }
item_transcripts() { :; }
item_transcripts_interactive() { :; }
item_claude() { :; }

main() {
  local item=${1:-} run
  case "$item" in
    plugins | hooks | env | skills | transcripts | transcripts-interactive | claude | all) ;;
    *)
      echo "usage: spike-capture.sh <plugins|hooks|env|skills|transcripts|transcripts-interactive|claude|all>" >&2
      exit 2
      ;;
  esac
  need_tools "$item"
  signin_gate
  mk_work
  if [ "$item" = all ]; then
    for run in plugins hooks env skills transcripts claude; do "item_$run"; done
  else
    "item_${item//-/_}"
  fi
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  set -euo pipefail
  main "$@"
fi
