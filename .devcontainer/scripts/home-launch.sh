#!/usr/bin/env bash
# codeo-template: 20
# The home container's client for the host service (codeo-serve.sh on the host). It asks the host over
# ssh to start or report an issue's dev container, with the key, known_hosts and client.conf that the
# host's `codeo-serve.sh install` put on the volume mounted at ~/.config/codeo-serve. It needs only ssh
# and bash, and runs no container-engine command. The request is checked here with the same rules as
# the service before any ssh call, and the remote command is only the fixed verb and the checked words.
set -euo pipefail
export LC_ALL=C

# help_text: print the help of the script on stdout.
help_text() {
    cat <<'HELP'
NAME
  home-launch.sh - ask the host service to start an issue's dev container

SYNOPSIS
  home-launch.sh start <N> <branch> [--runtime container|worktree] [--host <name>] [--caps <c1,c2,...>] [--engine claude|agy] [--verbose]
  home-launch.sh status <N>
  home-launch.sh ping

DESCRIPTION
  Send one request to the host service over ssh and pass its output through. <N> is a positive
  integer without a leading zero; <branch> starts with a letter or digit, holds only A-Z a-z 0-9 . _ / -
  and has no "..". An invalid word is refused here, with no ssh call. The connection settings are read
  from client.conf (user, host, port) in the serve directory, next to id_ed25519 and known_hosts; the
  host key must match known_hosts. When there is no serve directory, no client.conf or no key, or the
  host does not answer, the caller falls back to the manual way (exit status 3). A client.conf with an
  invalid user, host or port is refused (exit status 1), not a fallback.

  When the serve directory holds pool.conf ("<name> <user> <address> <port>" per host, written by the
  host's codeo-pool.sh) the request goes to a pool of hosts instead and client.conf is not used. Each
  field is checked on read; a bad pool.conf is refused (exit status 1). start runs status <N> on every
  host: a host that already holds the issue's container (any state but missing) refuses the request
  (exit status 1); when no host answers there is no service (exit status 3); otherwise the host after
  the one used last, in file order, among those that answered gets the start, and only that host is
  asked (a failure there is not retried elsewhere; the name is recorded before the start, so the next
  start goes to the next host). A status or ping call that has not finished within CODEO_POOL_TIMEOUT
  seconds is abandoned and reads as "docker did not answer"; the start call itself is never bounded. Hosts that did not
  answer, whose docker did not, or that answered "serve: refused" (an older service, a key it does not accept) are
  reported as skipped and do not get the start; the start goes on with the next host.
  status and ping ask every host and print "<name>: <serve line>" for each; a host that did not answer
  prints "<name>: did not answer" on stderr. They exit 0 when any host answered and 3 when none did.

OPTIONS
  -h, --help  print this help and exit

EXIT STATUS
  0  the service answered: serve: started (start, then "home-launch: started on <host>"), or a serve: line
     (status, ping)
  1  the request was refused here (a malformed client.conf included) or by the service, or the service
     failed; the reason is on stderr
  2  a usage error
  3  no service: nothing is configured, ssh is not installed, or the host did not answer; also start
     with CODEO_LAUNCH=caller, which leaves the start to the caller ("home-launch: left to the caller")

ENVIRONMENT
  CODEO_SERVE_DIR  the directory holding client.conf or pool.conf, id_ed25519 and known_hosts
                   (default ~/.config/codeo-serve)
  CODEO_POOL_TIMEOUT seconds a pool host gets to answer status or ping (a positive number; default 20, 0 and anything else is 20)
  CODEO_POOL_STATE the file holding the name of the pool host used last (default /workspaces/.codeo-pool);
                   an unreadable file or unknown name starts from the first host, a failed write is a warning
  CODEO_LAUNCH     "caller": start prints "home-launch: left to the caller" and exits 3 before reading any
                   configuration, so a caller that starts the container itself (codeo go) is not preempted;
                   status and ping ignore it, and any other value or none changes nothing
  CODEO_LAUNCH_RUNTIME  default runtime ("container" or "worktree") when --runtime is not passed
  CODEO_LAUNCH_HOST     default pool host name when --host is not passed
  CODEO_LAUNCH_CAPS     default comma-separated capability tags when --caps is not passed
  CODEO_HOST_MODE       engine ("claude" or "agy") when --engine is not passed; else agy when
                        ANTIGRAVITY_AGENT or ANTIGRAVITY_CONVERSATION_ID is set, else claude
  CODEO_VERBOSE         1 (or any value but 0) does the same as --verbose on start

EXAMPLES
  home-launch.sh ping
  home-launch.sh start 42 feat/42-help
HELP
}

# usage: print the usage on stderr and exit 2.
usage() {
    {
        echo 'usage: home-launch.sh start <N> <branch> [--runtime container|worktree] [--host <name>] [--caps <c1,c2,...>] [--engine claude|agy] [--verbose] | status <N> | ping'
        echo "Try 'home-launch.sh --help' for more information."
    } >&2
    exit 2
}

# refuse <reason>: print the one refusal line on stderr and exit 1.
refuse() {
    echo "home-launch: refused: $1" >&2
    exit 1
}

# valid_number <N>, valid_branch <branch>: the service's rules. Keep in step with codeo-serve.sh.
valid_number() { [[ "$1" =~ ^[1-9][0-9]*$ ]]; }
valid_branch() { [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && "$1" != *..* ]]; }

# valid_name <word>: only A-Za-z0-9._- and no leading dash (a user or host name).
valid_name() { [[ "$1" =~ ^[A-Za-z0-9._][A-Za-z0-9._-]*$ ]]; }

# valid_codename <name>: 2-30 lowercase letters, digits and single hyphens, starting with a letter.
valid_codename() { [[ "$1" =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ && ${#1} -ge 2 && ${#1} -le 30 ]]; }

# valid_caps <csv>: comma-separated capability tags matching ^[a-z][a-z0-9_-]{0,23}$ with no duplicates.
valid_caps() {
    local csv=$1 rest tag seen=","
    [[ -n "$csv" && "$csv" != ,* && "$csv" != *, && "$csv" != *,,* ]] || return 1
    rest=$csv
    while :; do
        tag=${rest%%,*}
        [[ "$tag" =~ ^[a-z][a-z0-9_-]{0,23}$ ]] || return 1
        case "$seen" in *",$tag,"*) return 1 ;; esac
        seen="$seen$tag,"
        [[ "$rest" == *,* ]] || break
        rest=${rest#*,}
    done
    return 0
}

# caps_match <host-caps-csv> <req-caps-csv>: return 0 when every required capability tag appears in host-caps-csv.
caps_match() {
    local have=",$1," rest=$2 tag
    [[ -n "$rest" ]] || return 0
    while :; do
        tag=${rest%%,*}
        case "$have" in *",$tag,"*) ;; *) return 1 ;; esac
        [[ "$rest" == *,* ]] || break
        rest=${rest#*,}
    done
    return 0
}

# Arguments: help wins anywhere before a lone --.
for a in "$@"; do
    [[ "$a" == -- ]] && break
    if [[ "$a" == -h || "$a" == --help ]]; then
        help_text
        exit 0
    fi
done

req_runtime=${CODEO_LAUNCH_RUNTIME:-container}
req_host=${CODEO_LAUNCH_HOST:-}
req_caps=${CODEO_LAUNCH_CAPS:-}
req_engine=""
req_verbose=""
req_allow_priv=""
req_rebuild=""

pos_n=0
seen_dd=0
while [[ $# -gt 0 ]]; do
    if ((seen_dd == 0)); then
        case "$1" in
            --) seen_dd=1; shift; continue ;;
            --runtime)
                [[ $# -ge 2 ]] || usage
                req_runtime=$2
                shift 2
                continue
                ;;
            --host)
                [[ $# -ge 2 ]] || usage
                req_host=$2
                shift 2
                continue
                ;;
            --caps)
                [[ $# -ge 2 ]] || usage
                req_caps=$2
                shift 2
                continue
                ;;
            --engine)
                [[ $# -ge 2 ]] || usage
                req_engine=$2
                shift 2
                continue
                ;;
            --verbose)
                req_verbose=1
                shift
                continue
                ;;
            --allow-privileged)
                req_allow_priv=1
                shift
                continue
                ;;
            --rebuild)
                req_rebuild=1
                shift
                continue
                ;;
            --*) usage ;;
        esac
    fi
    pos[pos_n]=$1
    pos_n=$((pos_n + 1))
    shift
done

[[ "$req_runtime" == container || "$req_runtime" == worktree ]] || refuse "invalid runtime '$req_runtime' (expected container or worktree)"
if [[ -n "$req_host" ]]; then
    [[ "$req_host" == local || "$req_host" =~ ^[a-z][a-z0-9-]{0,23}$ ]] || refuse "invalid host name '$req_host'"
fi
if [[ -n "$req_caps" ]]; then
    valid_caps "$req_caps" || refuse "invalid capabilities '$req_caps'"
fi
if [[ -n "$req_engine" ]]; then
    [[ "$req_engine" == claude || "$req_engine" == agy ]] || refuse "invalid engine '$req_engine' (expected claude or agy)"
fi

verb=${pos[0]:-}
case "$verb" in
    start)
        [[ $pos_n -eq 3 ]] || usage
        valid_number "${pos[1]}" || refuse "the issue number must be a positive integer"
        valid_branch "${pos[2]}" || refuse "the branch name is not valid"
        if [[ -n "$req_allow_priv" ]]; then
            refuse "--allow-privileged cannot be sent through the host service${req_host:+ to $req_host}; opt in via privileged.json on the host or run codeo issue --allow-privileged"
        fi
        if [[ -n "$req_rebuild" ]]; then
            refuse "--rebuild cannot be sent through the host service${req_host:+ to $req_host}; run codeo issue --rebuild on the host"
        fi
        if [[ -z "$req_engine" ]]; then
            if [[ -n "${CODEO_HOST_MODE:-}" ]]; then
                [[ "$CODEO_HOST_MODE" == claude || "$CODEO_HOST_MODE" == agy ]] || refuse "CODEO_HOST_MODE must be claude or agy (got '$CODEO_HOST_MODE')"
                req_engine=$CODEO_HOST_MODE
            elif [[ -n "${ANTIGRAVITY_AGENT:-}${ANTIGRAVITY_CONVERSATION_ID:-}" ]]; then
                req_engine=agy
            else
                req_engine=claude
            fi
        fi
        if [[ -z "$req_verbose" && -n "${CODEO_VERBOSE:-}" && "${CODEO_VERBOSE}" != 0 ]]; then
            req_verbose=1
        fi
        if [[ "$req_runtime" == worktree ]]; then
            words[0]=start-worktree
        else
            words[0]=start
        fi
        words[1]=${pos[1]} words[2]=${pos[2]}
        if [[ "${CODEO_LAUNCH:-}" == caller ]]; then
            echo 'home-launch: left to the caller' >&2
            exit 3
        fi
        ;;
    status)
        [[ $pos_n -eq 2 ]] || usage
        valid_number "${pos[1]}" || refuse "the issue number must be a positive integer"
        words[0]=$verb words[1]=${pos[1]}
        ;;
    ping)
        [[ $pos_n -eq 1 ]] || usage
        words[0]=$verb
        ;;
    *) usage ;;
esac

dir=${CODEO_SERVE_DIR:-$HOME/.config/codeo-serve}
key="$dir/id_ed25519"
known="$dir/known_hosts"
conf="$dir/client.conf"
poolconf="$dir/pool.conf"
if [[ -f "$poolconf" ]]; then
    if [[ ! -d "$dir" || ! -f "$key" || ! -f "$known" ]]; then
        echo "home-launch: no host service configured" >&2
        exit 3
    fi
elif [[ ! -d "$dir" || ! -f "$conf" || ! -f "$key" || ! -f "$known" ]]; then
    echo "home-launch: no host service configured" >&2
    exit 3
fi
if ! command -v ssh >/dev/null 2>&1; then
    echo "home-launch: ssh is not installed" >&2
    exit 3
fi

# Optional project codename written into the mounted serve volume for multi-project shared host services.
proj=""
if [[ -r "$dir/project" && -f "$dir/project" ]]; then
    IFS= read -r proj <"$dir/project" || true
    proj=${proj//$'\r'/}
    [[ -z "$proj" ]] || valid_codename "$proj" || refuse "project file has an invalid codename"
fi
if [[ -n "$proj" ]]; then
    case "$verb" in
        start) words[${#words[@]}]=$proj ;;
        status) words[2]=$proj ;;
    esac
fi
if [[ "$verb" == start ]]; then
    words[${#words[@]}]=--engine
    words[${#words[@]}]=$req_engine
    if [[ -n "$req_verbose" ]]; then
        words[${#words[@]}]=--verbose
    fi
fi

# bounded <seconds> <command...>: run the command, and stop it after that many seconds (status 124). A background
# watchdog does the waiting (macOS has no timeout); it is stopped, with its sleep, when the command ends first.
bounded() {
    local secs=$1 pid wd rc=0 fired=""
    shift
    "$@" &
    pid=$!
    # The watchdog is a fresh bash, not a fork of this script (a fork carries the caller's EXIT trap and runs it when it is
    # stopped early), and it is signalled only once it has said it is up (its pid, on fd 9); it says "fired" before it kills.
    exec 9< <("${BASH:-bash}" -c '
        sleep "$1" &
        sp=$!
        trap "kill \$sp 2>/dev/null; exit 1" TERM
        echo "$$"
        wait "$sp" || exit 1
        echo fired
        kill "$2" 2>/dev/null
        exit 0
    ' watchdog "$secs" "$pid" 2>/dev/null)
    read -r wd <&9 || true
    wait "$pid" 2>/dev/null || rc=$?
    if [[ -n "$wd" ]]; then kill "$wd" 2>/dev/null || true; fi
    read -r fired <&9 || true
    exec 9<&-
    if [[ "$fired" == fired ]]; then return 124; fi
    return "$rc"
}
# pool_timeout: CODEO_POOL_TIMEOUT when it is a positive number, else 20 (seconds).
pool_timeout() {
    local t=${CODEO_POOL_TIMEOUT:-20}
    [[ "$t" =~ ^[0-9]+$ ]] && ((10#$t > 0)) || t=20
    printf '%s' "$((10#$t))"
}
# pool_main: the pool path, used when pool.conf exists. Never returns.
pool_main() {
    local line name user address port caps extra n=0 i seen=" "
    local pname puser paddr pport pcaps pmatch pdown pline qwords
    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ -n "${line//[[:space:]]/}" && "$line" != '#'* ]] || continue
        name="" user="" address="" port="" caps="" extra=""
        # shellcheck disable=SC2162 # a backslash in a line is data, and is refused below
        read name user address port caps extra <<<"$line" || true
        [[ "$name" =~ ^[a-z][a-z0-9-]{0,23}$ && "$seen" != *" $name "* ]] || refuse "pool.conf has an invalid name"
        [[ "$user" =~ ^[A-Za-z_][A-Za-z0-9_.-]*$ ]] || refuse "pool.conf has an invalid user"
        [[ "$address" =~ ^[A-Za-z0-9._:-]+$ && "$address" != -* ]] || refuse "pool.conf has an invalid address"
        [[ "$port" =~ ^[1-9][0-9]{0,4}$ && -z "$extra" ]] || refuse "pool.conf has an invalid port"
        if [[ -n "$caps" ]]; then
            [[ "$caps" == caps=* ]] && valid_caps "${caps#caps=}" || refuse "pool.conf has an invalid capabilities field"
        fi
        seen="$seen$name "
        pname[n]=$name puser[n]=$user paddr[n]=$address pport[n]=$port pcaps[n]=${caps#caps=}
        pmatch[n]=1
        if [[ -n "$req_host" && "$name" != "$req_host" ]]; then pmatch[n]=0; fi
        if [[ -n "$req_caps" ]] && ! caps_match "${pcaps[n]}" "$req_caps"; then pmatch[n]=0; fi
        n=$((n + 1))
    done <"$poolconf"
    if ((n == 0)); then
        echo "home-launch: no host service configured" >&2
        exit 3
    fi
    local matched_count=0
    if [[ "$verb" == start ]]; then
        for ((i = 0; i < n; i++)); do
            [[ "${pmatch[i]}" != 1 ]] || matched_count=$((matched_count + 1))
        done
        if ((matched_count == 0)); then
            refuse "no pool host matches${req_host:+ host '$req_host'}${req_caps:+ capabilities [$req_caps]}"
        fi
    fi

    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT

    # pool_ssh <index> <words...>: one ssh call to host <index>; stdout in $tmp/out.<index>, stderr in
    # $tmp/err.<index>; sets prc. The words are the validated verb and arguments only.
    pool_ssh() {
        local h=$1
        shift
        set +e
        bounded "$(pool_timeout)" ssh -F /dev/null -i "$key" -o BatchMode=yes -o IdentitiesOnly=yes -o ConnectTimeout=5 \
            -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$known" -o ForwardAgent=no -o ClearAllForwardings=yes \
            -p "${pport[h]}" -- "${puser[h]}@${paddr[h]}" \
            "$@" </dev/null >"$tmp/out.$h" 2>"$tmp/err.$h"
        prc=$?
        set -e
    }
    # serve_line <index>: the first "serve: " line the host printed (stdout, else stderr), or nothing.
    serve_line() {
        local l
        l=$(grep -h '^serve: ' "$tmp/out.$1" "$tmp/err.$1" 2>/dev/null | head -n 1) || true
        printf '%s' "$l"
    }

    # Ask every host: status <N> [<project>] for start and status, ping for ping.
    local answered=0 last_err usable=0
    qwords[0]=$verb
    if [[ "$verb" != ping ]]; then
        qwords[0]=status qwords[1]=${words[1]}
        [[ -z "$proj" ]] || qwords[2]=$proj
    fi
    for ((i = 0; i < n; i++)); do
        pool_ssh "$i" "${qwords[@]}"
        pline[i]=$(serve_line "$i")
        if ((prc == 124)); then
            # ssh got through but the host's docker never answered within the bound: up, and no candidate.
            pdown[i]=2
            pline[i]="serve: docker did not answer"
            answered=$((answered + 1))
        elif ((prc == 255)) || [[ -z "${pline[i]}" ]]; then
            pdown[i]=1
            # ssh's own last word (a changed host key, a refused login) is the reason; the single-host path prints it too.
            last_err=$(grep -v '^[[:space:]]*$' "$tmp/err.$i" 2>/dev/null | tail -n 1) || true
            if [[ -n "$last_err" ]]; then echo "home-launch: ${pname[i]}: $last_err" >&2; fi
        else
            pdown[i]=0
            answered=$((answered + 1))
            # A host whose docker cannot answer is up but cannot start anything: it is not a candidate (2), and the
            # status and ping listings show its line as it came.
            # A host that refuses (an older service, a key it does not accept, a refused status or ping) is up but cannot
            # take the start either: it is skipped (3), and the listings show its line as it came.
            if [[ "${pline[i]}" == "serve: "*" docker unavailable" ]]; then
                if [[ "$verb" == start && "$req_runtime" == worktree ]]; then
                    pdown[i]=0
                    usable=$((usable + 1))
                else
                    pdown[i]=2
                fi
            elif [[ "${pline[i]}" == "serve: refused" || "${pline[i]}" == "serve: refused: "* ]]; then
                pdown[i]=3
            else
                usable=$((usable + 1))
            fi
        fi
    done

    if [[ "$verb" != start ]]; then
        for ((i = 0; i < n; i++)); do
            if [[ "${pdown[i]}" == 1 ]]; then
                echo "${pname[i]}: did not answer" >&2
            else
                echo "${pname[i]}: ${pline[i]}"
            fi
        done
        ((answered > 0)) || exit 3
        exit 0
    fi

    # start: a host holding the issue (or giving an answer of another shape) ends the request.
    local rest state container
    for ((i = 0; i < n; i++)); do
        [[ "${pdown[i]}" == 0 ]] || continue # (a host that did not answer, or whose docker did not, says nothing)
        rest=${pline[i]#serve: }
        container=${rest%% *}
        rest=${rest#"$container"}
        rest=${rest# }
        state=${rest%% *}
        case "$state" in
            missing) ;;
            docker)
                # Under worktree runtime, "serve: <name> docker unavailable" means no worktree exists on the host.
                if [[ "$req_runtime" != worktree || "$rest" != "docker unavailable" ]]; then
                    echo "${pline[i]}" >&2
                    refuse "${pname[i]} gave an answer that is not a container state"
                fi
                ;;
            stopped | running)
                refuse "#${words[1]} is already on ${pname[i]} ($container $state)"
                ;;
            *)
                echo "${pline[i]}" >&2
                refuse "${pname[i]} gave an answer that is not a container state"
                ;;
        esac
    done
    # Every host that cannot take the start is named first, so the verdict below never reads as "all were down" when some
    # were up with docker not answering.
    for ((i = 0; i < n; i++)); do
        if [[ "${pdown[i]}" == 1 ]]; then echo "home-launch: skipped ${pname[i]}: did not answer" >&2; fi
        if [[ "${pdown[i]}" == 2 ]]; then echo "home-launch: skipped ${pname[i]}: docker did not answer" >&2; fi
        if [[ "${pdown[i]}" == 3 ]]; then echo "home-launch: skipped ${pname[i]}: ${pline[i]#serve: }" >&2; fi
    done
    if ((usable == 0)); then
        if [[ -n "$req_host" || -n "$req_caps" ]]; then
            refuse "no matching pool host answered${req_host:+ for host '$req_host'}${req_caps:+ for capabilities [$req_caps]}"
        fi
        echo "home-launch: no host answered" >&2
        exit 3
    fi

    # The cursor holds the name used last; the first healthy matching host after it in file order gets the start.
    local state_file=${CODEO_POOL_STATE:-/workspaces/.codeo-pool} last="" first=0 chosen=-1 k
    if [[ -r "$state_file" ]]; then IFS= read -r last <"$state_file" || true; fi
    for ((i = 0; i < n; i++)); do
        if [[ "${pname[i]}" == "$last" ]]; then first=$((i + 1)); fi
    done
    for ((k = 0; k < n; k++)); do
        i=$(((first + k) % n))
        if [[ "${pdown[i]}" == 0 && "${pmatch[i]}" == 1 ]]; then
            chosen=$i
            break
        fi
    done
    if ((chosen < 0)); then
        if [[ -n "$req_host" || -n "$req_caps" ]]; then
            refuse "no matching pool host answered${req_host:+ for host '$req_host'}${req_caps:+ for capabilities [$req_caps]}"
        fi
        echo "home-launch: no host answered" >&2
        exit 3
    fi
    # The cursor moves to the chosen host before the start: a host whose start fails must not be chosen again by every
    # later start (the request is still not retried on another host).
    if ! { printf '%s\n' "${pname[chosen]}" >"$state_file"; } 2>/dev/null; then
        echo "home-launch: warning: could not record ${pname[chosen]} in $state_file" >&2
    fi

    set +e
    ssh -F /dev/null -i "$key" -o BatchMode=yes -o IdentitiesOnly=yes -o ConnectTimeout=5 \
        -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$known" -o ForwardAgent=no -o ClearAllForwardings=yes \
        -p "${pport[chosen]}" -- "${puser[chosen]}@${paddr[chosen]}" \
        "${words[@]}" </dev/null 2>"$tmp/err.start" | tee "$tmp/out.start"
    prc=${PIPESTATUS[0]}
    set -e
    if ((prc == 255)); then
        grep -v '^[[:space:]]*$' "$tmp/err.start" | tail -n 1 >&2 || true
        echo "home-launch: ${pname[chosen]} did not answer" >&2
        exit 3
    fi
    cat "$tmp/err.start" >&2
    if ((prc == 2)) && grep -qE '^serve: refused: (usage: start|bad project codename)' "$tmp/err.start" 2>/dev/null; then
        echo "home-launch: refused: ${pname[chosen]} rejected the start flags (it may be running an older codeo; run codeo update on ${pname[chosen]})" >&2
        exit 1
    fi
    if ((prc != 0)); then exit 1; fi
    grep -q '^serve: started ' "$tmp/out.start" || { echo "home-launch: the host service did not report a start" >&2; exit 1; }
    echo "home-launch: started on ${pname[chosen]}"
    exit 0
}
if [[ -f "$poolconf" ]]; then pool_main; fi

# client.conf is read with a line loop, never sourced.
user="" host="" port="" client_caps=""
while IFS='=' read -r k v || [[ -n "$k" ]]; do
    case "$k" in
        user) user=$v ;;
        host) host=$v ;;
        port) port=$v ;;
        capabilities) client_caps=$v ;;
    esac
done <"$conf"
valid_name "$user" || refuse "client.conf has an invalid user"
valid_name "$host" || refuse "client.conf has an invalid host"
[[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] || refuse "client.conf has an invalid port"
if [[ -n "$client_caps" ]]; then
    valid_caps "$client_caps" || refuse "client.conf has invalid capabilities"
fi
if [[ "$verb" == start ]]; then
    if [[ -n "$req_host" && "$req_host" != local && "$req_host" != "$host" ]]; then
        refuse "no pool host matches host '$req_host'"
    fi
    if [[ -n "$req_caps" ]] && ! caps_match "$client_caps" "$req_caps"; then
        refuse "no host matches capabilities [$req_caps]"
    fi
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
err="$tmp/err"
set +e
ssh -F /dev/null -i "$key" -o BatchMode=yes -o IdentitiesOnly=yes -o ConnectTimeout=5 \
    -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$known" -o ForwardAgent=no -o ClearAllForwardings=yes \
    -p "$port" -- "$user@$host" \
    "${words[@]}" </dev/null 2>"$err" | tee "$tmp/out"
rc=${PIPESTATUS[0]}
set -e
out=$(cat "$tmp/out")
if ((rc == 255)); then
    grep -v '^[[:space:]]*$' "$err" | tail -n 1 >&2 || true
    echo "home-launch: the host service did not answer" >&2
    exit 3
fi
cat "$err" >&2
if [[ "$verb" == start ]] && ((rc == 2)) && grep -qE '^serve: refused: (usage: start|bad project codename)' "$err" 2>/dev/null; then
    echo "home-launch: refused: $host rejected the start flags (it may be running an older codeo; run codeo update on $host)" >&2
    exit 1
fi
if ((rc != 0)); then exit 1; fi
if [[ "$verb" == start ]]; then
    grep -q '^serve: started ' <<<"$out" || { echo "home-launch: the host service did not report a start" >&2; exit 1; }
    echo "home-launch: started on $host"
else
    grep -q '^serve: ' <<<"$out" || { echo "home-launch: the host service gave no answer" >&2; exit 1; }
    if [[ "$verb" == status ]] && dline=$(grep -m 1 '^serve: .* docker unavailable$' <<<"$out"); then
        dline=${dline#serve: }
        echo "home-launch: refused: ${dline%% *} docker is unavailable on the host" >&2
        exit 1
    fi
fi
exit 0
