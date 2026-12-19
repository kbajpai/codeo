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

# One function per item; the probes arrive in later tasks.
item_plugins() { :; }
item_hooks() { :; }
item_env() { :; }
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
