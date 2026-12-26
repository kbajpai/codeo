#!/usr/bin/env bash
# codeo-template: 22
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

  When the serve directory holds pool.conf ("<name> <user> <address> <port> [key=value ...]" per host,
  written by the host's codeo-pool.sh) the request goes to a pool of hosts instead and client.conf is not
  used. Each field is checked on read; a bad pool.conf is refused (exit status 1). start probes every host
  in parallel with status <N> (bounded by CODEO_POOL_TIMEOUT and CODEO_POOL_CONNECT_TIMEOUT): a host that
  already holds the issue's container (any state but missing) refuses the request (exit status 1); when no
  host answers there is no service (exit status 3); otherwise healthy matching hosts are probed in parallel
  with info for live running container counts and normalized CPU load. The least-loaded under-threshold
  matching host in the highest-priority tier gets the start (with local defaulting to fallback priority 100
  behind workers at priority 10 unless role=active or priority= is set, and ties broken by the round-robin
  cursor); only that host is asked (a failure there is not retried elsewhere; the name is recorded before
  the start, so the next start advances ties). When all matching primary workers are unreachable or over
  their max_containers/max_load threshold, start spills over to local with a clear notice on stderr. An
  explicit --host <name> targets that host regardless of fallback tier or thresholds. Hosts that did not
  answer, whose docker did not, or that answered "serve: refused" (an older service, a key it does not
  accept) are reported as skipped and do not get the start.
  status and ping ask every host in parallel and print "<name>: <serve line>" for each; a host that did
  not answer prints "<name>: did not answer" on stderr. They exit 0 when any host answered and 3 when none did.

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
  CODEO_POOL_TIMEOUT seconds a pool host gets to answer status, info or ping (a positive number; default 20, 0 and anything else is 20)
  CODEO_POOL_CONNECT_TIMEOUT  SSH connect timeout in seconds for pool probes (positive integer; default 3, clamped to CODEO_POOL_TIMEOUT)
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
# pool_connect_timeout: CODEO_POOL_CONNECT_TIMEOUT when it is a positive number, else 3 (seconds), clamped to pool_timeout.
pool_connect_timeout() {
    local c=${CODEO_POOL_CONNECT_TIMEOUT:-3} t
    [[ "$c" =~ ^[0-9]+$ ]] && ((10#$c > 0)) || c=3
    c=$((10#$c))
    t=$(pool_timeout)
    ((c <= t)) || c=$t
    printf '%s' "$c"
}
valid_priority() { [[ "$1" =~ ^[1-9][0-9]{0,2}$ ]]; }
valid_sched_role() { [[ "$1" == active || "$1" == fallback ]]; }
valid_max_containers() { [[ "$1" =~ ^[1-9][0-9]{0,2}$ ]]; }
valid_max_load() {
    [[ "$1" =~ ^[0-9]+(\.[0-9]{1,2})?$ ]] || return 1
    LC_ALL=C awk -v x="$1" 'BEGIN { exit !(x > 0 && x <= 99.99) }' 2>/dev/null
}

# pool_main: the pool path, used when pool.conf exists. Never returns.
pool_main() {
    local line name user address port rest n=0 i seen=" " has_workers=0 ctmo
    local pname puser paddr pport pcaps pprio prole pmaxc pmaxl pmatch pdown pline qwords
    local pover preason pscore prun plnorm ppid
    while IFS= read -r line || [[ -n "$line" ]]; do
        line=${line//$'\r'/}
        [[ -n "${line//[[:space:]]/}" && "$line" != '#'* ]] || continue
        name="" user="" address="" port="" rest=""
        # shellcheck disable=SC2162 # a backslash in a line is data, and is refused below
        read name user address port rest <<<"$line" || true
        [[ "$name" =~ ^[a-z][a-z0-9-]{0,23}$ && "$seen" != *" $name "* ]] || refuse "pool.conf has an invalid name"
        [[ "$user" =~ ^[A-Za-z_][A-Za-z0-9_.-]*$ ]] || refuse "pool.conf has an invalid user"
        [[ "$address" =~ ^[A-Za-z0-9._:-]+$ && "$address" != -* ]] || refuse "pool.conf has an invalid address"
        [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && ((10#$port <= 65535)) || refuse "pool.conf has an invalid port"
        local oc="" op="" orl="" omc="" oml="" oseen=" " tok ok ov rem
        rem=$rest
        while [[ -n "${rem//[[:space:]]/}" ]]; do
            tok=""
            # shellcheck disable=SC2162
            read tok rem <<<"$rem" || true
            [[ -n "$tok" ]] || break
            case "$tok" in
                *=*) ok=${tok%%=*}; ov=${tok#*=} ;;
                *) refuse "pool.conf has an invalid option field" ;;
            esac
            case "$oseen" in *" $ok "*) refuse "pool.conf has a duplicate option '$ok'" ;; esac
            oseen="$oseen$ok "
            case "$ok" in
                caps) valid_caps "$ov" || refuse "pool.conf has an invalid capabilities field"; oc=$ov ;;
                priority) valid_priority "$ov" || refuse "pool.conf has an invalid priority field"; op=$ov ;;
                role) valid_sched_role "$ov" || refuse "pool.conf has an invalid role field"; orl=$ov ;;
                max_containers) valid_max_containers "$ov" || refuse "pool.conf has an invalid max_containers field"; omc=$ov ;;
                max_load) valid_max_load "$ov" || refuse "pool.conf has an invalid max_load field"; oml=$ov ;;
                *) refuse "pool.conf has an invalid option '$ok'" ;;
            esac
        done
        seen="$seen$name "
        [[ "$name" == local ]] || has_workers=1
        pname[n]=$name puser[n]=$user paddr[n]=$address pport[n]=$port
        pcaps[n]=$oc pprio[n]=$op prole[n]=$orl pmaxc[n]=$omc pmaxl[n]=$oml
        pmatch[n]=1
        if [[ -n "$req_host" && "$name" != "$req_host" ]]; then pmatch[n]=0; fi
        if [[ -n "$req_caps" ]] && ! caps_match "${pcaps[n]}" "$req_caps"; then pmatch[n]=0; fi
        n=$((n + 1))
    done <"$poolconf"
    if ((n == 0)); then
        echo "home-launch: no host service configured" >&2
        exit 3
    fi
    # Compute effective priority for every host (workers default to 10; local defaults to 100 fallback when workers exist).
    for ((i = 0; i < n; i++)); do
        if [[ -n "${pprio[i]}" ]]; then
            pprio[i]=$((10#${pprio[i]}))
        elif [[ "${prole[i]}" == fallback ]]; then
            pprio[i]=100
        elif [[ "${prole[i]}" == active ]]; then
            pprio[i]=10
        elif [[ "${pname[i]}" == local && "$has_workers" == 1 ]]; then
            pprio[i]=100
        else
            pprio[i]=10
        fi
    done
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
    ctmo=$(pool_connect_timeout)

    # pool_ssh_to <suffix> <index> <words...>: run one bounded ssh call to host <index>, saving stdout/stderr/rc
    # under $tmp/{out,err,rc}.<suffix>.<index>. Safe to launch in parallel background subshells.
    pool_ssh_to() {
        local sfx=$1 h=$2 rc=0
        shift 2
        set +e
        bounded "$(pool_timeout)" ssh -F /dev/null -i "$key" -o BatchMode=yes -o IdentitiesOnly=yes \
            -o "ConnectTimeout=$ctmo" -o ConnectionAttempts=1 \
            -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$known" -o ForwardAgent=no -o ClearAllForwardings=yes \
            -p "${pport[h]}" -- "${puser[h]}@${paddr[h]}" \
            "$@" </dev/null >"$tmp/out.$sfx.$h" 2>"$tmp/err.$sfx.$h"
        rc=$?
        set -e
        printf '%s\n' "$rc" >"$tmp/rc.$sfx.$h"
    }
    # serve_line <suffix> <index>: the first "serve: " line the host printed (stdout, else stderr), or nothing.
    serve_line() {
        local l
        l=$(grep -h '^serve: ' "$tmp/out.$1.$2" "$tmp/err.$1.$2" 2>/dev/null | head -n 1) || true
        printf '%s' "$l"
    }

    # Phase 1: Ask every host in parallel: status <N> [<project>] for start and status, ping for ping.
    local answered=0 last_err usable=0 prc
    qwords[0]=$verb
    if [[ "$verb" != ping ]]; then
        qwords[0]=status qwords[1]=${words[1]}
        [[ -z "$proj" ]] || qwords[2]=$proj
    fi
    for ((i = 0; i < n; i++)); do
        pool_ssh_to q "$i" "${qwords[@]}" &
        ppid[i]=$!
    done
    for ((i = 0; i < n; i++)); do
        wait "${ppid[i]}" 2>/dev/null || true
    done
    for ((i = 0; i < n; i++)); do
        prc=255
        [[ -r "$tmp/rc.q.$i" ]] && read -r prc <"$tmp/rc.q.$i" || prc=255
        pline[i]=$(serve_line q "$i")
        preason[i]=""
        if ((prc == 124)); then
            # ssh got through but the host's docker never answered within the bound: up, and no candidate.
            pdown[i]=2
            pline[i]="serve: docker did not answer"
            preason[i]="${pname[i]} timeout"
            answered=$((answered + 1))
        elif ((prc == 255)) || [[ -z "${pline[i]}" ]]; then
            pdown[i]=1
            preason[i]="${pname[i]} unreachable"
            # ssh's own last word (a changed host key, a refused login) is the reason; the single-host path prints it too.
            last_err=$(grep -v '^[[:space:]]*$' "$tmp/err.q.$i" 2>/dev/null | tail -n 1) || true
            if [[ -n "$last_err" ]]; then echo "home-launch: ${pname[i]}: $last_err" >&2; fi
        else
            pdown[i]=0
            answered=$((answered + 1))
            if [[ "${pline[i]}" == "serve: "*" docker unavailable" ]]; then
                if [[ "$verb" == start && "$req_runtime" == worktree ]]; then
                    pdown[i]=0
                    usable=$((usable + 1))
                else
                    pdown[i]=2
                    preason[i]="${pname[i]} docker unavailable"
                fi
            elif [[ "${pline[i]}" == "serve: refused" || "${pline[i]}" == "serve: refused: "* ]]; then
                pdown[i]=3
                preason[i]="${pname[i]} refused"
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
    local rest_st state container
    for ((i = 0; i < n; i++)); do
        [[ "${pdown[i]}" == 0 ]] || continue # (a host that did not answer, or whose docker did not, says nothing)
        rest_st=${pline[i]#serve: }
        container=${rest_st%% *}
        rest_st=${rest_st#"$container"}
        rest_st=${rest_st# }
        state=${rest_st%% *}
        case "$state" in
            missing) ;;
            docker)
                # Under worktree runtime, "serve: <name> docker unavailable" means no worktree exists on the host.
                if [[ "$req_runtime" != worktree || "$rest_st" != "docker unavailable" ]]; then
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

    # Count healthy matching candidates and determine whether Phase 2 live info probing is needed.
    local healthy_matched=0 need_info=0
    for ((i = 0; i < n; i++)); do
        pover[i]=0 pscore[i]=50 prun[i]="-" plnorm[i]="-"
        if [[ "${pdown[i]}" == 0 && "${pmatch[i]}" == 1 ]]; then
            healthy_matched=$((healthy_matched + 1))
            if [[ -n "${pmaxc[i]}" || -n "${pmaxl[i]}" ]]; then need_info=1; fi
        fi
    done
    if ((healthy_matched == 0)); then
        if [[ -n "$req_host" || -n "$req_caps" ]]; then
            refuse "no matching pool host answered${req_host:+ for host '$req_host'}${req_caps:+ for capabilities [$req_caps]}"
        fi
        echo "home-launch: no host answered" >&2
        exit 3
    fi
    if [[ -z "$req_host" ]] && ((healthy_matched >= 2 || need_info == 1)); then
        # Phase 2: Probe live container counts and CPU load in parallel across healthy matching candidates.
        for ((i = 0; i < n; i++)); do
            ppid[i]=""
            if [[ "${pdown[i]}" == 0 && "${pmatch[i]}" == 1 ]]; then
                pool_ssh_to info "$i" info &
                ppid[i]=$!
            fi
        done
        for ((i = 0; i < n; i++)); do
            [[ -z "${ppid[i]}" ]] || wait "${ppid[i]}" 2>/dev/null || true
        done
        local irc ifirst ik iv cr
        cr=$(printf '\r')
        for ((i = 0; i < n; i++)); do
            [[ "${pdown[i]}" == 0 && "${pmatch[i]}" == 1 ]] || continue
            irc=1
            [[ -r "$tmp/rc.info.$i" ]] && read -r irc <"$tmp/rc.info.$i" || irc=1
            ifirst=""
            [[ -r "$tmp/out.info.$i" ]] && IFS= read -r ifirst <"$tmp/out.info.$i" || ifirst=""
            ifirst=${ifirst%"$cr"}
            if ((irc == 0)) && [[ "$ifirst" == "serve: info" ]]; then
                while IFS='=' read -r ik iv || [[ -n "$ik" ]]; do
                    iv=${iv%"$cr"}
                    case "$ik" in
                        running) prun[i]=$iv ;;
                        load_norm) plnorm[i]=$iv ;;
                    esac
                done <"$tmp/out.info.$i"
                local ov=0 rs=""
                if [[ -n "${pmaxc[i]}" && "${prun[i]}" =~ ^[0-9]+$ ]]; then
                    if ((10#${prun[i]} >= 10#${pmaxc[i]})); then
                        ov=1
                        rs="${pname[i]} ${prun[i]}/${pmaxc[i]} containers"
                    fi
                fi
                if [[ -n "${pmaxl[i]}" && "${plnorm[i]}" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
                    if LC_ALL=C awk -v l="${plnorm[i]}" -v m="${pmaxl[i]}" 'BEGIN { exit !(l >= m) }' 2>/dev/null; then
                        ov=1
                        rs="${rs:+$rs, }${pname[i]} load ${plnorm[i]}>=${pmaxl[i]}"
                    fi
                fi
                pover[i]=$ov
                [[ -z "$rs" ]] || preason[i]=$rs
                pscore[i]=$(LC_ALL=C awk -v ln="${plnorm[i]}" -v r="${prun[i]}" '
                    BEGIN {
                        has_ln = (ln ~ /^[0-9]+(\.[0-9]+)?$/)
                        has_r  = (r ~ /^[0-9]+$/)
                        s = (has_ln ? int(ln * 100 + 0.5) : 50)
                        if (has_r) s += (r + 0) * 25
                        print s
                    }')
                [[ -n "${pscore[i]}" ]] || pscore[i]=50
            fi
        done
    fi

    # Select the best healthy matching host:
    # - Explicit --host <name> always wins directly (ignoring fallback tier and capacity thresholds).
    # - Otherwise iterate from the round-robin cursor so equal-priority/equal-load ties rotate cleanly,
    #   preferring under-threshold hosts (over=0), then lowest priority number (primary before fallback),
    #   then lowest composite load score.
    local state_file=${CODEO_POOL_STATE:-/workspaces/.codeo-pool} last="" first=0 chosen=-1 k
    if [[ -r "$state_file" ]]; then IFS= read -r last <"$state_file" || true; fi
    for ((i = 0; i < n; i++)); do
        if [[ "${pname[i]}" == "$last" ]]; then first=$((i + 1)); fi
    done
    local best_over=2 best_prio=99999 best_score=999999999
    for ((k = 0; k < n; k++)); do
        i=$(((first + k) % n))
        [[ "${pdown[i]}" == 0 && "${pmatch[i]}" == 1 ]] || continue
        if [[ -n "$req_host" ]]; then
            chosen=$i
            break
        fi
        local ov=${pover[i]} pr=${pprio[i]} sc=${pscore[i]}
        if ((ov < best_over)) ||
           ((ov == best_over && pr < best_prio)) ||
           ((ov == best_over && pr == best_prio && sc < best_score)); then
            chosen=$i
            best_over=$ov
            best_prio=$pr
            best_score=$sc
        fi
    done
    if ((chosen < 0)); then
        if [[ -n "$req_host" || -n "$req_caps" ]]; then
            refuse "no matching pool host answered${req_host:+ for host '$req_host'}${req_caps:+ for capabilities [$req_caps]}"
        fi
        echo "home-launch: no host answered" >&2
        exit 3
    fi
    # Emit a clear spillover notice if local was chosen while higher-priority matching workers existed.
    if [[ -z "$req_host" && "${pname[chosen]}" == local ]]; then
        local sp_reasons="" had_prim=0
        for ((i = 0; i < n; i++)); do
            [[ "$i" != "$chosen" && "${pmatch[i]}" == 1 ]] || continue
            if ((${pprio[i]} < ${pprio[chosen]})); then
                had_prim=1
                [[ -z "${preason[i]}" ]] || sp_reasons="${sp_reasons:+$sp_reasons, }${preason[i]}"
            fi
        done
        if ((had_prim == 1)); then
            echo "home-launch: spilling over to local (primary workers unavailable: ${sp_reasons:-over threshold})" >&2
        fi
    fi
    # The cursor moves to the chosen host before the start: a host whose start fails must not be chosen again by every
    # later start (the request is still not retried on another host).
    if ! { printf '%s\n' "${pname[chosen]}" >"$state_file"; } 2>/dev/null; then
        echo "home-launch: warning: could not record ${pname[chosen]} in $state_file" >&2
    fi

    set +e
    ssh -F /dev/null -i "$key" -o BatchMode=yes -o IdentitiesOnly=yes -o "ConnectTimeout=$ctmo" -o ConnectionAttempts=1 \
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
