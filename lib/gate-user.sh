#!/usr/bin/env bash
# The per-user layer of the gate's settings: ${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate.json, one object per
# lowercase "<owner>/<name>" holding any of mode, macHost, macMode, linuxHost, linuxMode, prReview, appKeyFile. Source it (scripts/gate.sh does,
# after lib/env.sh); it defines functions only. Messages go to stderr and start "codeo gate: ".
#
#   gate_user_file               prints the file's path; returns 1 when XDG_CONFIG_HOME and HOME are both empty
#                                (a relative XDG_CONFIG_HOME is ignored, as the XDG spec says, and counts as empty)
#   gate_user_repo_key           prints the lowercase owner/name from the project's config; returns 1 if either is missing
#   gate_check_value <key> <v>   returns 0 when valid; else prints the one-line reason on stdout and returns 1
#   gate_user_get <key>          prints the value; returns 0 found, 1 absent, 2 unusable (the reason on stderr)
#   gate_user_set <key> <v>      writes the value; returns 0, or 2 after printing the reason
#   gate_user_unset <key>        removes the key; returns 0, or 2 after printing the reason
#   gate_user_show               prints file=<path>, then one key=value line per key set (or "none")
#
# set and unset refuse a gate.json that is a symbolic link (live or dangling) and leave it alone, since writing
# would replace the link with a regular file; get and show follow it.
#
# A file that cannot be parsed, or whose root (or this repository's entry) is not an object, is refused by every
# function and never changed: it may hold other repositories' settings. A key whose value is not a non-empty
# string, or not an allowed value (gate_check_value), is judged by get and show only ("user settings <file>: ...",
# rc 2), so unset (and set) repair it.

gate_user_file() {
    local base=${XDG_CONFIG_HOME:-}
    [[ $base == /* ]] || base=
    if [[ -z $base ]]; then
        [[ -n ${HOME:-} ]] || return 1
        base=$HOME/.config
    fi
    printf '%s/codeo/gate.json\n' "$base"
}

gate_user_repo_key() {
    local o n
    o=$(codeo_cfg .repo.owner) || return 1
    n=$(codeo_cfg .repo.name) || return 1
    [[ -n $o && -n $n ]] || return 1
    printf '%s/%s\n' "$o" "$n" | tr '[:upper:]' '[:lower:]'
}

gate_check_value() {
    local key=$1 v=$2
    case $key in
    mode)
        [[ $v == github || $v == local ]] || { printf 'gate.mode must be "github" or "local", not "%s"\n' "$v"; return 1; }
        ;;
    macMode)
        [[ $v == off || $v == advisory || $v == required ]] ||
            { printf 'gate.macMode must be "off", "advisory" or "required", not "%s"\n' "$v"; return 1; }
        ;;
    linuxMode)
        [[ $v == off || $v == optional || $v == required ]] ||
            { printf 'gate.linuxMode must be "off", "optional" or "required", not "%s"\n' "$v"; return 1; }
        ;;
    prReview)
        [[ $v == off || $v == advisory || $v == required ]] ||
            { printf 'gate.prReview must be "off", "advisory" or "required", not "%s"\n' "$v"; return 1; }
        ;;
    macHost)
        [[ $v != -* ]] || { printf 'gate.macHost must not start with "-" (it is passed to ssh): %s\n' "$v"; return 1; }
        ;;
    linuxHost)
        [[ $v != -* ]] || { printf 'gate.linuxHost must not start with "-" (it is passed to ssh): %s\n' "$v"; return 1; }
        ;;
    appKeyFile)
        case $v in
            *$'\n'*) printf 'gate.appKeyFile must not contain newlines\n'; return 1 ;;
            /*) ;;
            *) printf 'gate.appKeyFile must be an absolute path: %s\n' "$v"; return 1 ;;
        esac
        case "/$v/" in
            */../*) printf 'gate.appKeyFile must not contain ".." segments: %s\n' "$v"; return 1 ;;
        esac
        ;;
    queueLabel)
        printf 'queueLabel is repository-wide; set it in .codeo/config.json\n'
        return 1
        ;;
    *)
        printf '%s is not a per-user setting (per-user: mode, macHost, macMode, linuxHost, linuxMode, prReview, appKeyFile)\n' "$key"
        return 1
        ;;
    esac
}

# _gate_user_setup: sets gu_file and gu_key (the caller declares them local). Returns 1 when there is no file
# path or no repository key (nothing to read), after printing nothing.
_gate_user_setup() {
    gu_file=$(gate_user_file) || return 1
    gu_key=$(gate_user_repo_key) || return 1
}

# _gate_user_structure: 0 when the file is absent or structurally sound, else prints the reason and returns 2.
_gate_user_structure() {
    [[ -e $gu_file ]] || return 0
    if ! jq . "$gu_file" >/dev/null 2>&1; then
        echo "codeo gate: user settings $gu_file: invalid JSON" >&2
        return 2
    fi
    if ! jq -e --arg k "$gu_key" 'type == "object" and ((has($k) | not) or (.[$k] | type) == "object")' "$gu_file" >/dev/null 2>&1; then
        echo "codeo gate: user settings $gu_file: expected an object" >&2
        return 2
    fi
}

# _gate_user_refuse_link: 0 unless gu_file is a symbolic link (live or dangling), else prints the reason and returns 2.
# The write replaces the file by rename, which would swap the link for a regular file, so set and unset refuse;
# reads follow the link. Plain readlink: macOS's has no -f.
_gate_user_refuse_link() {
    if [[ -L $gu_file ]]; then
        echo "codeo gate: user settings $gu_file is a symbolic link (to $(readlink "$gu_file")); edit the target, or remove the link" >&2
        return 2
    fi
}

# _gate_user_value <key>: prints the key's value; returns 0 found, 1 absent, 2 the value is not a non-empty string
# or is not an allowed value (gate_check_value's reason, prefixed with the file). Read path only: set and unset
# never judge a stored value, so a hand-edited bad one can be repaired.
_gate_user_value() {
    local t v why
    [[ -e $gu_file ]] || return 1
    t=$(jq -r --arg k "$gu_key" --arg f "$1" '(.[$k] // {}) as $e | if ($e | has($f)) then ($e[$f] | if type == "string" and . != "" then "s" else "bad" end) else "none" end' "$gu_file") || return 2
    case $t in
    none) return 1 ;;
    bad)
        echo "codeo gate: user settings $gu_file: $1 must be a non-empty string" >&2
        return 2
        ;;
    esac
    v=$(jq -r --arg k "$gu_key" --arg f "$1" '.[$k][$f]' "$gu_file") || return 2
    if ! why=$(gate_check_value "$1" "$v"); then
        echo "codeo gate: user settings $gu_file: $why" >&2
        return 2
    fi
    printf '%s\n' "$v"
}

gate_user_get() {
    local gu_file gu_key rc=0
    _gate_user_setup || return 1
    _gate_user_structure || return 2
    _gate_user_value "$1" || rc=$?
    return "$rc"
}

# _gate_user_write <jq-program> <jq args...>: rewrites the file through a temp file in the same directory.
_gate_user_write() {
    local prog=$1 dir tmp
    shift
    dir=$(dirname "$gu_file")
    (
        umask 077
        mkdir -p "$dir" || exit 1
        tmp=$(mktemp "$dir/.gate.json.XXXXXX") || exit 1
        if { if [[ -e $gu_file ]]; then jq "$@" "$prog" "$gu_file"; else echo "{}" | jq "$@" "$prog"; fi; } >"$tmp"; then
            mv "$tmp" "$gu_file"
        else
            rm -f "$tmp"
            exit 1
        fi
    ) || { echo "codeo gate: cannot write $gu_file" >&2; return 2; }
}

gate_user_set() {
    local gu_file gu_key key=$1 v=$2 why
    if ! why=$(gate_check_value "$key" "$v"); then
        echo "codeo gate: $why" >&2
        return 2
    fi
    [[ -n $v ]] || { echo "codeo gate: $key: an empty value is not allowed (use unset)" >&2; return 2; }
    if ! gu_file=$(gate_user_file); then
        echo "codeo gate: cannot find a place for user settings: XDG_CONFIG_HOME and HOME are both unset" >&2
        return 2
    fi
    gu_key=$(gate_user_repo_key) || { echo "codeo gate: no usable repo.owner and repo.name in .codeo/config.json" >&2; return 2; }
    _gate_user_refuse_link || return 2
    _gate_user_structure || return 2
    _gate_user_write '.[$k] = ((.[$k] // {}) + {($f): $v})' --arg k "$gu_key" --arg f "$key" --arg v "$v"
}

gate_user_unset() {
    local gu_file gu_key key=$1 why
    case $key in
    mode | macHost | macMode | linuxHost | linuxMode | prReview | appKeyFile) ;;
    *)
        why=$(gate_check_value "$key" x) || true
        echo "codeo gate: $why" >&2
        return 2
        ;;
    esac
    if ! gu_file=$(gate_user_file); then
        echo "codeo gate: cannot find a place for user settings: XDG_CONFIG_HOME and HOME are both unset" >&2
        return 2
    fi
    gu_key=$(gate_user_repo_key) || { echo "codeo gate: no usable repo.owner and repo.name in .codeo/config.json" >&2; return 2; }
    _gate_user_refuse_link || return 2
    _gate_user_structure || return 2
    [[ -e $gu_file ]] || return 0
    _gate_user_write 'if has($k) then .[$k] |= del(.[$f]) | (if (.[$k] | length) == 0 then del(.[$k]) else . end) else . end' --arg k "$gu_key" --arg f "$key"
}

gate_user_show() {
    local gu_file gu_key k rc=0 v shown=0
    if ! gu_file=$(gate_user_file); then
        echo "codeo gate: cannot find a place for user settings: XDG_CONFIG_HOME and HOME are both unset" >&2
        return 2
    fi
    gu_key=$(gate_user_repo_key) || { echo "codeo gate: no usable repo.owner and repo.name in .codeo/config.json" >&2; return 2; }
    _gate_user_structure || return 2
    echo "file=$gu_file"
    for k in mode macHost macMode linuxHost linuxMode prReview appKeyFile; do
        rc=0
        v=$(_gate_user_value "$k") || rc=$?
        case $rc in
        0) printf '%s=%s\n' "$k" "$v"; shown=1 ;;
        2) return 2 ;;
        esac
    done
    ((shown)) || echo none
}
