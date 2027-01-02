#!/usr/bin/env bash
# Shows live container/checkout context and the record of the host that created this container or sandbox:
# the machine, its OS, resources and network. It only reads local files and commands; it needs no git
# repository, .codeo/, lock or network, and never evals or sources any record or config. Exits 0 after
# printing the report, a "No host record" line or the help, and 2 on a usage error (the only non-zero exit).
#
#   meta.sh [-h | --help] [--verbose | --full] [--] [record-path]
#       -h or --help prints the help and exits 0 before any record is read; --verbose (alias --full) adds
#       developer details (workspace path and free disk, uptime/TZ, git identity, auth/SSH wiring, project
#       config summary, core CLI versions and project tools from .codeo/config.json); -- ends the options;
#       any other argument that begins with - and a second record path are usage errors (exit 2).
#       record-path defaults to ${CODEO_HOST_RECORD:-$HOME/.codeo-host}.
#       With a readable record: first the live table (`### This container, now`, or `### This sandbox, now`
#       when source=sandbox), then the host snapshot (`### Host that created this container`, or
#       `### Host record, written after this container was created` for a late record; `sandbox` replaces
#       `container` when source=sandbox), for a late record `Captured after creation: yes — …`, then a
#       two-column Markdown table `| Fact | Value |` of 15 rows in this order: Captured, Created by (Recorded
#       by for a late record), Container, Image, Host name, Pool role, Pool host, Host user, Host OS,
#       Architecture, CPUs, Memory, Engine, LAN IP, Wi-Fi. A fact the file lacks reads `unknown: not recorded`.
#       Captured reads `<time> (<age>)`, rounded to the nearest minute, hour or day (`just now` under a
#       minute), when the time parses and is not in the future; "now" is ${CODEO_NOW:-the current epoch}, and
#       the age is computed in bash arithmetic. A cell escapes only `|` and `\`. A last line says the record
#       is a snapshot (worded for a late record as taken when the record was written). CRLF line endings are
#       tolerated.
#       A record that exists but cannot be read prints `No host record: <path> exists but cannot be read.`
#       Without one, a single `No host record: …` line inside a container or sandbox (the wording depends on
#       whether the sandbox marker ${CODEO_SANDBOX_MARK:-$HOME/.codeo-sandbox} exists, else on whether
#       /.dockerenv or /run/.containerenv exists; CODEO_DOCKERENV and CODEO_CONTAINERENV override those two).
#       When none of the three exists this is a host checkout: it prints an informational `Host checkout: …`
#       line, then `### This checkout, now` and `### This host, now` (the two-column host table), the host
#       facts being the output of `bash ${CODEO_HOST:-<plugin>/.devcontainer/codeo-host.sh} capture --source host`
#       parsed as a record (never run when a record exists or in a container or sandbox); a script that is
#       missing, fails or prints nothing gives `Host facts unavailable: <path> was not found, did not run or
#       printed nothing.` in place of the host table. If the host readings indicate a restricted agent terminal
#       sandbox, a trailing `Note:` explains that host/auth/Docker/network facts may reflect the sandbox.
set -euo pipefail

usage() {
    {
        echo 'usage: meta.sh [-h | --help] [--verbose | --full] [--] [record-path]'
        echo "Try 'meta.sh --help' for more information."
    } >&2
    exit 2
}

# help_text: print the help of the script on stdout.
help_text() {
    cat <<'HELP'
NAME
  meta.sh - show live environment context and the record of the host that created this container or sandbox

SYNOPSIS
  meta.sh [-h | --help] [--verbose | --full] [--] [record-path]

DESCRIPTION
  Print live facts for this container, sandbox or checkout (`### This container, now`, `### This sandbox,
  now` or `### This checkout, now`), followed by the host record (`### Host that created this container` or
  `### This host, now`) as two-column Markdown tables `| Fact | Value |`. A fact the host record lacks reads
  "unknown: not recorded". A record written after the container was created says so, and the host snapshot
  ends with a line noting it is a snapshot, not a live reading. CRLF line endings are tolerated.

  With --verbose (or --full), the live table also includes developer context: workspace path and free disk,
  uptime and timezone, git identity, auth/SSH wiring (presence only, never secret values), local project
  config summary, core CLI versions and project tools from .codeo/config.json.

  Without a readable record in a container or sandbox it prints one "No host record: ..." line, worded by
  whether the sandbox marker exists, else whether /.dockerenv or /run/.containerenv exists, then the live
  table. With none of those (a host checkout) it prints the checkout table followed by the facts of this
  machine read now. It only reads local files and commands, plus that one host script (CODEO_HOST, capture
  --source host) on a host checkout: it needs no git repository, lock or network, and never evals or
  sources any record. A record that exists but cannot be read prints one line and no live table.

  -h or --help among the arguments, before any --, prints this help and reads no record. After a --, an
  argument that begins with - is a usage error.

OPTIONS
  record-path       the record to show (default CODEO_HOST_RECORD, else ~/.codeo-host); at most one
  --verbose, --full include extended developer details in the live table (workspace/disk, uptime/TZ, git
                    identity, auth/SSH presence, project config, core CLI versions and project tools)
  --                end of options
  -h, --help        print this help and exit

EXIT STATUS
  0  the record, or the line saying there is none, was printed
  2  usage error: an unknown option, or more than one record path

ENVIRONMENT
  CODEO_HOST_RECORD    the record to show when no path is given (default ~/.codeo-host)
  CODEO_SANDBOX_MARK   the file whose presence marks a sandbox (default ~/.codeo-sandbox)
  CODEO_DOCKERENV      the file whose presence marks a Docker container (default /.dockerenv)
  CODEO_CONTAINERENV   the file whose presence marks a Podman container (default /run/.containerenv)
  CODEO_NOW            the current time in epoch seconds, for the age after Captured (default: the clock)
  CODEO_CGROUP         the cgroup mount read for live Memory and CPU limit rows (default /sys/fs/cgroup)
  CODEO_OS_RELEASE     the OS release file read for the live Runtime row (default /etc/os-release)
  CODEO_PROC_UPTIME    the uptime file read for host-checkout uptime on Linux (default /proc/uptime)
  CODEO_HOST_MODE      override active host mode (claude or agy); auto-detected from ANTIGRAVITY_* when unset
  CODEO_HOST           the host-record script run on a host checkout (default <plugin>/.devcontainer/codeo-host.sh)
  CODEO_SERVE_HOME     the serve home that script reads serve.conf under; on a host checkout, when this and
                       CODEO_HOME are unset, it is ~/<codename> from the project's config
  CODEO_HOME           the fallback serve home checked before deriving ~/<codename>

EXAMPLES
  meta.sh
  meta.sh --verbose
  meta.sh --full ~/.codeo-host
  meta.sh -- ./record
HELP
}

# Options first, before anything is read: help wins over every other check, then flags, -- and the one path.
for arg in "$@"; do
    case $arg in
        --) break ;;
        -h | --help) help_text; exit 0 ;;
    esac
done
path=
ended=
verbose=0
count=0
for arg in "$@"; do
    if [[ -z $ended && $arg == -- ]]; then ended=1; continue; fi
    if [[ -z $ended ]]; then
        case $arg in
            --verbose | --full) verbose=1; continue ;;
        esac
    fi
    [[ $arg != -* ]] || usage
    [[ $count -eq 0 ]] || usage
    count=1
    path=$arg
done

plugin_root=$(dirname "${BASH_SOURCE[0]}")/..
# shellcheck source=../lib/mdcell.sh
source "$plugin_root/lib/mdcell.sh"
# shellcheck source=../lib/engine.sh
source "$plugin_root/lib/engine.sh"

# reset_facts: every fact starts empty, so a key the record lacks reads "unknown: not recorded".
reset_facts() {
    local v
    for v in captured source after container image host_name pool_role pool_name host_user host_os host_arch host_cpus host_memory engine lan_ip wifi; do
        printf -v "$v" '%s' ''
    done
}

# parse_record <file>: read the record with a line loop into the fact variables (never eval or source); CRLF is tolerated.
parse_record() {
    local line key value
    reset_facts
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        [[ $line == '#'* || $line != *=* ]] && continue
        key=${line%%=*}
        value=${line#*=}
        case $key in
            captured) captured=$value ;;
            source) source=$value ;;
            after_creation) after=$value ;;
            container) container=$value ;;
            image) image=$value ;;
            host_name) host_name=$value ;;
            pool_role) pool_role=$value ;;
            pool_name) pool_name=$value ;;
            host_user) host_user=$value ;;
            host_os) host_os=$value ;;
            host_arch) host_arch=$value ;;
            host_cpus) host_cpus=$value ;;
            host_memory) host_memory=$value ;;
            engine) engine=$value ;;
            lan_ip) lan_ip=$value ;;
            wifi) wifi=$value ;;
        esac
    done < "$1"
}

# row <fact> <value>: one two-column Markdown table row, escaping | and \.
row() {
    local cell
    cell=$(codeo_md_cell "${2:-unknown: not recorded}")
    printf '| %s | %s |\n' "$1" "$cell"
}

# host_rows: the rows describing the host, shared by the snapshot and the host table.
host_rows() {
    row 'Host name' "$host_name"
    row 'Pool role' "$pool_role"
    row 'Pool host' "$pool_name"
    row 'Host user' "$host_user"
    row 'Host OS' "$host_os"
    row 'Architecture' "$host_arch"
    row 'CPUs' "$host_cpus"
    row 'Memory' "$host_memory"
    row 'Engine' "$engine"
    row 'LAN IP' "$lan_ip"
    row 'Wi-Fi' "$wifi"
}

# render_snapshot: live table first, then the host snapshot heading, optional late note, two-column table and footer.
render_snapshot() {
    local created noun=container captured_cell age
    case $source in
        host-command) created='the codeo host command' ;;
        sandbox) created='an sbx sandbox' ;;
        dev-container) created='a VS Code dev container' ;;
        *) created=$source ;;
    esac
    [[ $source == sandbox ]] && noun=sandbox
    captured_cell=$captured
    if [[ -n $captured ]] && age=$(age_text "$captured") && [[ -n $age ]]; then captured_cell="$captured ($age)"; fi

    render_live "$noun" 1
    echo
    if [[ $after == yes ]]; then echo "### Host record, written after this $noun was created"; else echo "### Host that created this $noun"; fi
    [[ $after == yes ]] && echo
    [[ $after == yes ]] && echo "Captured after creation: yes — this record was written after the $noun already existed, so it may not describe the host that created it."
    echo
    echo '| Fact | Value |'
    echo '|---|---|'
    row 'Captured' "$captured_cell"
    if [[ $after == yes ]]; then row 'Recorded by' "$created"; else row 'Created by' "$created"; fi
    row 'Container' "$container"
    row 'Image' "$image"
    host_rows
    echo
    if [[ $after == yes ]]; then
        echo "This is a snapshot taken when the record was written, after the $noun was created, not a live reading."
    else
        echo "This is a snapshot taken when the $noun was created, not a live reading."
    fi
}

# render_host_table: the host rows as a two-column `Fact | Value` table (the host-checkout table).
render_host_table() {
    echo '| Fact | Value |'
    echo '|---|---|'
    host_rows
}

# age_text <captured-utc>: "just now", "<n> minute(s) ago", "<n> hour(s) ago" or "<n> day(s) ago" (rounded to
# the nearest unit); nothing for a value that is not YYYY-MM-DDTHH:MM:SSZ or lies in the future. Pure bash.
age_text() {
    local t=$1 y m d hh mm ss era yoe doy doe days at now diff n unit
    [[ $t =~ ^([0-9]{4})-([0-9]{2})-([0-9]{2})T([0-9]{2}):([0-9]{2}):([0-9]{2})Z$ ]] || return 0
    y=$((10#${BASH_REMATCH[1]})); m=$((10#${BASH_REMATCH[2]})); d=$((10#${BASH_REMATCH[3]}))
    hh=$((10#${BASH_REMATCH[4]})); mm=$((10#${BASH_REMATCH[5]})); ss=$((10#${BASH_REMATCH[6]}))
    ((m >= 1 && m <= 12 && d >= 1 && d <= 31 && hh < 24 && mm < 60 && ss < 61)) || return 0
    ((m <= 2)) && y=$((y - 1))
    era=$((y / 400)); yoe=$((y - era * 400))
    doy=$(((153 * (m > 2 ? m - 3 : m + 9) + 2) / 5 + d - 1))
    doe=$((yoe * 365 + yoe / 4 - yoe / 100 + doy))
    days=$((era * 146097 + doe - 719468))
    at=$((days * 86400 + hh * 3600 + mm * 60 + ss))
    now=${CODEO_NOW:-$(date +%s)}
    [[ $now =~ ^[0-9]+$ ]] || return 0
    now=$((10#$now))
    diff=$((now - at))
    ((diff >= 0)) || return 0
    if ((diff < 60)); then echo 'just now'; return 0; fi
    if ((diff < 3600)); then
        n=$(((diff + 30) / 60))
        if ((n >= 60)); then n=1; unit=hour; else unit=minute; fi
    elif ((diff < 86400)); then
        n=$(((diff + 1800) / 3600))
        if ((n >= 24)); then n=1; unit=day; else unit=hour; fi
    else
        n=$(((diff + 43200) / 86400))
        unit=day
    fi
    ((n == 1)) || unit=${unit}s
    echo "$n $unit ago"
}

# first_line <file>: the first line of a readable file, else nothing; never fails.
first_line() {
    local l=
    [[ -r $1 && ! -d $1 ]] && { IFS= read -r l < "$1" || true; }
    printf '%s' "${l%$'\r'}"
}

# gib_text <bytes>: "<n> GiB" rounded to one decimal with a .0 dropped, in integer arithmetic that cannot overflow
# (the whole GiB and the remainder are rounded apart). Values under 0.05 GiB (positive) print as "<m> MiB".
# Nothing unless the value is 1 to 18 digits.
gib_text() {
    local b=$1 gib=1073741824 mib=1048576 whole rem tenths mb
    [[ $b =~ ^[0-9]{1,18}$ ]] || return 0
    b=$((10#$b))
    whole=$((b / gib)); rem=$((b % gib))
    tenths=$((whole * 10 + (rem * 10 + gib / 2) / gib))
    if ((tenths == 0 && b > 0)); then
        mb=$(((b + mib / 2) / mib))
        ((mb > 0)) || mb=1
        echo "$mb MiB"
        return 0
    fi
    if ((tenths % 10 == 0)); then echo "$((tenths / 10)) GiB"; else echo "$((tenths / 10)).$((tenths % 10)) GiB"; fi
}

# cpu_text <quota> <period>: "<quota/period> CPUs" to one decimal with a .0 dropped; nothing for a non-number or a
# zero period.
cpu_text() {
    local q=$1 p=$2 tenths
    [[ $q =~ ^[0-9]{1,15}$ && $p =~ ^[0-9]{1,15}$ ]] || return 0
    q=$((10#$q)); p=$((10#$p))
    ((p > 0)) || return 0
    tenths=$(((q * 10 + p / 2) / p))
    if ((tenths % 10 == 0)); then echo "$((tenths / 10)) CPUs"; else echo "$((tenths / 10)).$((tenths % 10)) CPUs"; fi
}

# short_image_ref <text>: abbreviate a 40-hex commit SHA after "built from " to 12 chars.
short_image_ref() {
    local s=$1
    if [[ $s =~ ^(.*built\ from\ )([0-9a-fA-F]{40})(.*)$ ]]; then
        printf '%s%s%s' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]:0:12}" "${BASH_REMATCH[3]}"
    else
        printf '%s' "$s"
    fi
}

# format_image_check <line>: turn image-check.sh's "<state>: <text>" into a clean status cell; omit no-dockerfile.
format_image_check() {
    local line=$1
    [[ -n $line ]] || return 0
    case $line in
        no-dockerfile:*) return 0 ;;
        match:\ *) printf '✅ %s' "$(short_image_ref "${line#match: }")" ;;
        mismatch:\ *) printf '❌ %s' "$(short_image_ref "${line#mismatch: }")" ;;
        unverifiable:\ *) printf '⚠️ %s' "$(short_image_ref "${line#unverifiable: }")" ;;
        other-route:\ *) printf '⚠️ %s' "$(short_image_ref "${line#other-route: }")" ;;
        *) short_image_ref "$line" ;;
    esac
}

# live_memory <cg>: "<current> / <limit>", "<limit>", or "<current> (uncapped)", with OOM kill count when > 0.
live_memory() {
    local cg=$1 v_lim v_cur lim= cur= line key val oom=0 suffix=
    v_lim=$(first_line "$cg/memory.max")
    [[ -n $v_lim ]] || v_lim=$(first_line "$cg/memory/memory.limit_in_bytes")
    lim=$(gib_text "$v_lim")
    v_cur=$(first_line "$cg/memory.current")
    [[ -n $v_cur ]] || v_cur=$(first_line "$cg/memory/memory.usage_in_bytes")
    cur=$(gib_text "$v_cur")
    if [[ -r $cg/memory.events && ! -d $cg/memory.events ]]; then
        while IFS= read -r line || [[ -n $line ]]; do
            line=${line%$'\r'}
            key=${line%% *}; val=${line#* }
            if [[ $key == oom_kill && $val =~ ^[0-9]+$ ]]; then
                oom=$((10#$val))
                break
            fi
        done < "$cg/memory.events"
    fi
    if ((oom > 0)); then
        if ((oom == 1)); then suffix=' (⚠️ 1 OOM kill)'; else suffix=" (⚠️ $oom OOM kills)"; fi
    fi
    if [[ -n $cur && -n $lim ]]; then
        printf '%s / %s%s' "$cur" "$lim" "$suffix"
    elif [[ -n $lim ]]; then
        printf '%s%s' "$lim" "$suffix"
    elif [[ -n $cur ]]; then
        printf '%s (uncapped)%s' "$cur" "$suffix"
    fi
}

# live_cpu <cg>: "<n> CPUs" when capped, "uncapped" when cpu.max reads "max <period>", else nothing.
live_cpu() {
    local cg=$1 v quota period
    v=$(first_line "$cg/cpu.max")
    [[ $v == *' '* ]] || return 0
    quota=${v%% *}; period=${v#* }
    if [[ $quota == max && $period =~ ^[0-9]{1,15}$ ]] && ((10#$period > 0)); then
        echo 'uncapped'
    else
        cpu_text "$quota" "$period"
    fi
}

# live_runtime: container OS, architecture and user/uid from local files and builtins; never sources os-release.
live_runtime() {
    local rel=${CODEO_OS_RELEASE:-/etc/os-release} line os= arch= usr= uid= out=
    if [[ -r $rel && ! -d $rel ]]; then
        while IFS= read -r line || [[ -n $line ]]; do
            line=${line%$'\r'}
            case $line in
                PRETTY_NAME=*)
                    os=${line#PRETTY_NAME=}
                    os=${os#\"}; os=${os%\"}; os=${os#\'}; os=${os%\'}
                    break ;;
            esac
        done < "$rel"
    fi
    arch=$(uname -m 2>/dev/null) || arch=
    usr=$(id -un 2>/dev/null) || usr=
    uid=$(id -u 2>/dev/null) || uid=
    if [[ -n $os && -n $arch ]]; then out="$os ($arch)"
    elif [[ -n $os ]]; then out=$os
    elif [[ -n $arch ]]; then out=$arch; fi
    if [[ -n $usr && -n $uid ]]; then
        out="${out:+$out · }$usr (uid $uid)"
    elif [[ -n $usr ]]; then
        out="${out:+$out · }$usr"
    fi
    printf '%s' "$out"
}

# live_checkout <top>: "<role> on <branch> [@ <sha>] (<status>[ · <ahead/behind>])"; empty outside a git repo.
live_checkout() {
    local top=$1 role branch sha= st_out line mod=0 unt=0 state= ab ahead behind sync= detail= out=
    role=$(bash "$plugin_root/.devcontainer/scripts/role.sh" . 2>/dev/null) || role=
    role=${role%%$'\n'*}
    branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null) || branch=
    branch=${branch%%$'\n'*}
    if [[ $role == issue:* ]]; then role="issue #${role#issue:}"; fi
    if [[ -n $role && -n $branch ]]; then out="$role on $branch"
    elif [[ -n $role ]]; then out=$role
    elif [[ -n $branch ]]; then out="branch $branch"; fi
    [[ -n $out ]] || return 0
    if [[ -n $top ]]; then
        sha=$(git rev-parse --short HEAD 2>/dev/null) || sha=
        sha=${sha%%$'\n'*}
        [[ -z $sha ]] || out="$out @ $sha"
        if st_out=$(git status --porcelain 2>/dev/null); then
            while IFS= read -r line; do
                [[ -n $line ]] || continue
                if [[ $line == '??'* ]]; then unt=$((unt + 1)); else mod=$((mod + 1)); fi
            done <<<"$st_out"
            if ((mod == 0 && unt == 0)); then
                state=clean
            elif ((mod > 0 && unt > 0)); then
                state="$mod modified, $unt untracked"
            elif ((mod > 0)); then
                state="$mod modified"
            else
                state="$unt untracked"
            fi
        fi
        if ab=$(git rev-list --left-right --count 'HEAD...@{u}' 2>/dev/null) && [[ $ab =~ ^([0-9]+)[[:space:]]+([0-9]+)$ ]]; then
            ahead=${BASH_REMATCH[1]}; behind=${BASH_REMATCH[2]}
            if ((ahead > 0 && behind > 0)); then sync="$ahead ahead, $behind behind"
            elif ((ahead > 0)); then sync="$ahead ahead"
            elif ((behind > 0)); then sync="$behind behind"; fi
        fi
        detail=$state
        [[ -z $sync ]] || detail="${detail:+$detail · }$sync"
        [[ -z $detail ]] || out="$out ($detail)"
    fi
    printf '%s' "$out"
}

# live_lock <top>: summary of .codeo/active when present (never sourced); empty when no lock exists.
live_lock() {
    local top=$1 f line key val issue= user= started= host= out=
    [[ -n $top ]] || return 0
    f="$top/.codeo/active"
    [[ -f $f && -r $f ]] || return 0
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        [[ $line == *:* ]] || continue
        key=${line%%:*}
        val=${line#*:}
        val=${val#"${val%%[![:space:]]*}"}
        val=${val%"${val##*[![:space:]]}"}
        case $key in
            issue) issue=${val#\#} ;;
            user) user=$val ;;
            started) started=$val ;;
            host) host=$val ;;
        esac
    done < "$f"
    [[ -z $issue ]] || out="issue #$issue"
    [[ -z $user ]] || out="${out:+$out · }owner $user"
    [[ -z $started ]] || out="${out:+$out · }since $started"
    [[ -z $host ]] || out="${out:+$out }($host)"
    printf '%s' "$out"
}

# live_codeo <top>: plugin version, with local plugin.ref comparison when .codeo/config.json is readable.
# Reads .claude-plugin/plugin.json first, falling back to root plugin.json (native agy plugin layout).
live_codeo() {
    local top=$1 ver="" pin="" pjson
    for pjson in "$plugin_root/.claude-plugin/plugin.json" "$plugin_root/plugin.json"; do
        [[ -r $pjson ]] || continue
        if command -v jq >/dev/null 2>&1; then
            ver=$(jq -r '.version // empty | select(type == "string")' "$pjson" 2>/dev/null) || ver=""
        else
            ver=$(awk '
                { s = s $0 "\n" }
                END {
                    n = length(s)
                    i = 1
                    depth = 0
                    in_root_obj = 0
                    expect_key = 0
                    want_val = 0
                    after_colon = 0
                    while (i <= n) {
                        c = substr(s, i, 1)
                        if (c ~ /[ \t\r\n]/) { i++; continue }
                        if (c == "\"") {
                            i++
                            str = ""
                            closed = 0
                            while (i <= n) {
                                ch = substr(s, i, 1)
                                if (ch == "\\") {
                                    i++
                                    if (i > n) break
                                    ec = substr(s, i, 1)
                                    if (ec == "\"" || ec == "\\" || ec == "/") str = str ec
                                    else if (ec == "n") str = str "\n"
                                    else if (ec == "r") str = str "\r"
                                    else if (ec == "t") str = str "\t"
                                    else str = str "\\" ec
                                    i++
                                } else if (ch == "\"") {
                                    closed = 1
                                    i++
                                    break
                                } else {
                                    str = str ch
                                    i++
                                }
                            }
                            if (!closed) exit 1
                            if (in_root_obj && depth == 1) {
                                if (expect_key) {
                                    want_val = (str == "version")
                                    expect_key = 0
                                    after_colon = 0
                                } else if (want_val && after_colon) {
                                    printf "%s\n", str
                                    exit 0
                                }
                            }
                            continue
                        }
                        if (c == "{") {
                            if (depth == 0) in_root_obj = 1
                            depth++
                            if (in_root_obj && depth == 1) { expect_key = 1; want_val = 0; after_colon = 0 }
                            else if (in_root_obj && depth == 2 && want_val && after_colon) { want_val = 0; after_colon = 0 }
                            i++; continue
                        }
                        if (c == "}") {
                            depth--
                            if (depth <= 0) exit 0
                            i++; continue
                        }
                        if (c == "[") {
                            if (depth == 0) exit 0
                            if (in_root_obj && depth == 1 && want_val && after_colon) { want_val = 0; after_colon = 0 }
                            depth++
                            i++; continue
                        }
                        if (c == "]") {
                            depth--
                            if (depth <= 0) exit 0
                            i++; continue
                        }
                        if (in_root_obj && depth == 1) {
                            if (c == ":") { after_colon = 1; i++; continue }
                            if (c == ",") { expect_key = 1; want_val = 0; after_colon = 0; i++; continue }
                            if (want_val && after_colon) { want_val = 0; after_colon = 0 }
                        }
                        i++
                    }
                }
            ' "$pjson" 2>/dev/null) || ver=""
        fi
        ver=${ver%%$'\n'*}
        [[ -z $ver ]] || break
    done
    [[ -n $ver ]] || return 0
    if [[ -n $top && -r $top/.codeo/config.json ]] && command -v jq >/dev/null 2>&1; then
        pin=$(jq -r '.plugin.ref // empty' "$top/.codeo/config.json" 2>/dev/null) || pin=
        pin=${pin%%$'\n'*}
    fi
    if [[ -n $pin ]]; then
        if [[ $pin == "v$ver" || $pin == "$ver" ]]; then
            printf '%s (matches pin %s)' "$ver" "$pin"
        else
            printf '%s (⚠️ pin is %s)' "$ver" "$pin"
        fi
    else
        printf '%s' "$ver"
    fi
}

# run_quick <cmd...>: run a read-only local probe bounded by timeout/gtimeout (2s) when available; stdin closed.
run_quick() {
    if command -v timeout >/dev/null 2>&1; then
        timeout 2 "$@" </dev/null 2>/dev/null
    elif command -v gtimeout >/dev/null 2>&1; then
        gtimeout 2 "$@" </dev/null 2>/dev/null
    else
        "$@" </dev/null 2>/dev/null
    fi
}

# first_semver <text>: pull the first N.N[.N] version token from text, else empty.
first_semver() {
    if [[ $1 =~ ([0-9]+\.[0-9]+(\.[0-9]+)?) ]]; then
        printf '%s' "${BASH_REMATCH[1]}"
    fi
}

# duration_text <seconds>: compact human duration like "9h 58m", "3d 4h", "12m", "<1m".
duration_text() {
    local s=$1 d h m
    ((s >= 0)) || return 0
    if ((s < 60)); then echo '<1m'; return 0; fi
    d=$((s / 86400)); h=$(((s % 86400) / 3600)); m=$(((s % 3600) / 60))
    if ((d > 0)); then
        if ((h > 0)); then echo "${d}d ${h}h"; else echo "${d}d"; fi
    elif ((h > 0)); then
        if ((m > 0)); then echo "${h}h ${m}m"; else echo "${h}h"; fi
    else
        echo "${m}m"
    fi
}

# live_workspace <top>: path + free disk space (via POSIX df -Pk).
live_workspace() {
    local top=$1 dir df_line avail_kb free_str=
    dir=${top:-$PWD}
    if df_line=$(df -Pk "$dir" 2>/dev/null | tail -n 1); then
        # POSIX df -Pk columns: Filesystem 1024-blocks Used Available Capacity Mounted-on
        read -r _ _ _ avail_kb _ <<<"$df_line" || avail_kb=
        if [[ $avail_kb =~ ^[0-9]{1,15}$ ]]; then
            free_str=$(gib_text "$((10#$avail_kb * 1024))")
        fi
    fi
    if [[ -n $free_str ]]; then
        printf '%s · %s free' "$dir" "$free_str"
    else
        printf '%s' "$dir"
    fi
}

# live_uptime_tz <noun>: uptime (from /proc/1 in containers, or /proc/uptime / sysctl kern.boottime on host
# checkouts) and local timezone. Purely offline; falls back cleanly to timezone-only when unavailable.
live_uptime_tz() {
    local noun=$1 up= tz= now p1_mtime diff up_file up_line up_sec boot_raw boot_sec
    if [[ $noun != checkout && -d /proc/1 ]]; then
        now=${CODEO_NOW:-$(date +%s)}
        p1_mtime=$(stat -c %Y /proc/1 2>/dev/null) || p1_mtime=
        if [[ $now =~ ^[0-9]+$ && $p1_mtime =~ ^[0-9]+$ ]]; then
            diff=$((10#$now - 10#$p1_mtime))
            if ((diff >= 0)); then up="up $(duration_text "$diff")"; fi
        fi
    elif [[ $noun == checkout ]]; then
        up_file=${CODEO_PROC_UPTIME:-/proc/uptime}
        if [[ -r $up_file && ! -d $up_file ]]; then
            up_line=$(first_line "$up_file")
            up_sec=${up_line%%[[:space:]]*}
            up_sec=${up_sec%%.*}
            if [[ $up_sec =~ ^[0-9]{1,12}$ ]]; then
                up="up $(duration_text "$((10#$up_sec))")"
            fi
        elif command -v sysctl >/dev/null 2>&1; then
            boot_raw=$(run_quick sysctl -n kern.boottime) || boot_raw=
            if [[ $boot_raw =~ sec[[:space:]]*=[[:space:]]*([0-9]+) ]]; then
                boot_sec=${BASH_REMATCH[1]}
                now=${CODEO_NOW:-$(date +%s)}
                if [[ $now =~ ^[0-9]+$ ]]; then
                    diff=$((10#$now - 10#$boot_sec))
                    if ((diff >= 0)); then up="up $(duration_text "$diff")"; fi
                fi
            fi
        fi
    fi
    tz=$(date +%Z 2>/dev/null) || tz=
    if [[ -n $up && -n $tz ]]; then printf '%s · TZ %s' "$up" "$tz"
    elif [[ -n $up ]]; then printf '%s' "$up"
    elif [[ -n $tz ]]; then printf 'TZ %s' "$tz"; fi
}

# live_git_identity: git user.name, user.email and commit.gpgsign (+ gpg.format); never reads remotes.
live_git_identity() {
    local name email sign fmt out=
    name=$(git config user.name 2>/dev/null) || name=
    email=$(git config user.email 2>/dev/null) || email=
    sign=$(git config --bool commit.gpgsign 2>/dev/null) || sign=
    if [[ -n $name && -n $email ]]; then out="$name <$email>"
    elif [[ -n $name ]]; then out=$name
    elif [[ -n $email ]]; then out="<$email>"
    else out='not configured'; fi
    if [[ $sign == true ]]; then
        fmt=$(git config gpg.format 2>/dev/null) || fmt=
        case "${fmt,,}" in
            ssh) out="$out (SSH sign on)" ;;
            x509) out="$out (X.509 sign on)" ;;
            *) out="$out (GPG sign on)" ;;
        esac
    fi
    printf '%s' "$out"
}

# dir_nonempty <dir>: succeeds when <dir> exists and holds at least one entry besides . and .. (pure bash).
dir_nonempty() {
    local d=$1 f
    [[ -d $d ]] || return 1
    for f in "$d"/* "$d"/.[!.]* "$d"/..?*; do
        [[ -e $f || -L $f ]] && return 0
    done
    return 1
}

# live_auth_wiring: presence-only check of gh, claude, agy and SSH agent (never prints secrets or calls network).
live_auth_wiring() {
    local gh_dir=${GH_CONFIG_DIR:-${HOME:-}/.config/gh} claude_dir=${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}
    local agy_cli_dir=${HOME:-}/.gemini/antigravity-cli gemini_dir=${HOME:-}/.gemini
    local gh_s claude_s agy_s ssh_s
    if [[ -n ${GH_TOKEN:-} || -n ${GITHUB_TOKEN:-} ]]; then
        gh_s='gh: token in env'
    elif [[ -s $gh_dir/hosts.yml ]]; then
        gh_s='gh: configured'
    else
        gh_s='gh: not configured'
    fi
    if dir_nonempty "$claude_dir"; then
        claude_s='claude: configured'
    else
        claude_s='claude: not configured'
    fi
    if dir_nonempty "$agy_cli_dir" || dir_nonempty "$gemini_dir"; then
        agy_s='agy: configured'
    else
        agy_s='agy: not configured'
    fi
    if [[ -n ${SSH_AUTH_SOCK:-} && -S ${SSH_AUTH_SOCK:-} ]]; then
        ssh_s='SSH agent: forwarded'
    else
        ssh_s='SSH agent: unset'
    fi
    printf '%s · %s · %s · %s' "$gh_s" "$claude_s" "$agy_s" "$ssh_s"
}

# live_project_config <top>: concise summary of suites, gate mode and wiki from .codeo/config.json.
live_project_config() {
    local top=$1 cfg suites gate_mode mac_host wiki out=
    [[ -n $top ]] || return 0
    cfg="$top/.codeo/config.json"
    [[ -r $cfg ]] && command -v jq >/dev/null 2>&1 || return 0
    suites=$(jq -r '(.suites // []) | map(.name // empty) | join(", ")' "$cfg" 2>/dev/null) || suites=
    gate_mode=$(jq -r '.gate.mode // empty' "$cfg" 2>/dev/null) || gate_mode=
    mac_host=$(jq -r '.gate.macHost // empty' "$cfg" 2>/dev/null) || mac_host=
    wiki=$(jq -r 'if .wiki.publish == true then "on" else empty end' "$cfg" 2>/dev/null) || wiki=
    [[ -z $suites ]] || out="suites: $suites"
    if [[ -n $gate_mode ]]; then
        if [[ -n $mac_host ]]; then
            out="${out:+$out · }gate: $gate_mode ($mac_host)"
        else
            out="${out:+$out · }gate: $gate_mode"
        fi
    fi
    [[ -z $wiki ]] || out="${out:+$out · }wiki: $wiki"
    printf '%s' "$out"
}

# live_core_clis: local versions of installed core CLIs (codeo, claude, agy, gh, git, jq, bash).
live_core_clis() {
    local cmd raw ver out=
    for cmd in codeo claude agy gh git jq; do
        command -v "$cmd" >/dev/null 2>&1 || continue
        raw=$(run_quick "$cmd" --version) || raw=
        raw=${raw%%$'\n'*}
        ver=$(first_semver "$raw")
        if [[ -n $ver ]]; then
            out="${out:+$out · }$cmd $ver"
        else
            out="${out:+$out · }$cmd"
        fi
    done
    out="${out:+$out · }bash ${BASH_VERSION%%(*}"
    printf '%s' "$out"
}

# live_project_tools <top>: presence and version of each tool listed in .codeo/config.json .tools[].
live_project_tools() {
    local top=$1 cfg tool raw ver out=
    [[ -n $top ]] || return 0
    cfg="$top/.codeo/config.json"
    [[ -r $cfg ]] && command -v jq >/dev/null 2>&1 || return 0
    while IFS= read -r tool; do
        [[ -n $tool ]] || continue
        if command -v "$tool" >/dev/null 2>&1; then
            raw=$(run_quick "$tool" --version) || raw=
            ver=$(first_semver "$raw")
            if [[ -n $ver ]]; then
                out="${out:+$out · }✅ $tool $ver"
            else
                out="${out:+$out · }✅ $tool"
            fi
        else
            out="${out:+$out · }❌ $tool (missing)"
        fi
    done < <(jq -r '(.tools // [])[] | strings' "$cfg" 2>/dev/null || true)
    printf '%s' "$out"
}

# render_live <noun> [leading-none]: the live table headed `### This <noun>, now`; each row only when its source
# answers. The noun `checkout` is the host-checkout table (no cgroup limits, no Runtime, no Image freshness).
render_live() {
    local noun=$1 no_lead=${2:-0} cg=${CODEO_CGROUP:-/sys/fs/cgroup}
    local top= rt= mem= cpu= checkout= lock= ver= host_mode= img_raw= img=
    local ws= up_tz= git_id= auth= pcfg= clis= ptools=

    top=$(git rev-parse --show-toplevel 2>/dev/null) || top=
    top=${top%%$'\n'*}

    if [[ $noun != checkout ]]; then
        rt=$(live_runtime)
        mem=$(live_memory "$cg")
        cpu=$(live_cpu "$cg")
        img_raw=$(bash "$plugin_root/.devcontainer/scripts/image-check.sh" . 2>/dev/null) || img_raw=
        img_raw=${img_raw%%$'\n'*}
        img=$(format_image_check "$img_raw")
    fi
    checkout=$(live_checkout "$top")
    lock=$(live_lock "$top")
    ver=$(live_codeo "$top")
    if ! host_mode=$(codeo_host_mode 2>/dev/null); then
        host_mode="⚠️ invalid CODEO_HOST_MODE (${CODEO_HOST_MODE:-}; expected claude or agy)"
    fi

    if ((verbose)); then
        ws=$(live_workspace "$top")
        up_tz=$(live_uptime_tz "$noun")
        git_id=$(live_git_identity)
        auth=$(live_auth_wiring)
        pcfg=$(live_project_config "$top")
        clis=$(live_core_clis)
        ptools=$(live_project_tools "$top")
    fi

    ((no_lead)) || echo
    echo "### This $noun, now"
    echo
    echo '| Fact | Value |'
    echo '|---|---|'
    [[ -z $rt ]] || row 'Runtime' "$rt"
    [[ -z $mem ]] || row 'Memory' "$mem"
    [[ -z $cpu ]] || row 'CPU limit' "$cpu"
    [[ -z $checkout ]] || row 'Checkout' "$checkout"
    [[ -z $lock ]] || row 'Workflow lock' "$lock"
    [[ -z $ver ]] || row 'codeo' "$ver"
    [[ -z $host_mode ]] || row 'Host mode' "$host_mode"
    [[ -z $img ]] || row 'Image freshness' "$img"
    if ((verbose)); then
        [[ -z $ws ]] || row 'Workspace' "$ws"
        [[ -z $up_tz ]] || row 'Uptime & TZ' "$up_tz"
        [[ -z $git_id ]] || row 'Git identity' "$git_id"
        [[ -z $auth ]] || row 'Auth & SSH' "$auth"
        [[ -z $pcfg ]] || row 'Project config' "$pcfg"
        [[ -z $clis ]] || row 'Core CLIs' "$clis"
        [[ -z $ptools ]] || row 'Project tools' "$ptools"
    fi
    return 0
}

# render_host_checkout: no record anywhere, so show this checkout now, then this host's live facts.
tmp=
trap '[[ -z ${tmp:-} ]] || rm -f "$tmp"' EXIT
render_host_checkout() {
    local host_script=${CODEO_HOST:-$plugin_root/.devcontainer/codeo-host.sh} ok= codename= serve_home=
    echo 'Host checkout: no container or sandbox markers found, so the facts below were read live from this machine. (If you expected an sbx sandbox whose start script has not run yet, run codeo issue <N> --sandbox on the host.)'
    render_live checkout
    echo
    # The plugin's own codeo-host.sh is unrendered, so the project's serve home comes from its codename.
    if [[ -z ${CODEO_SERVE_HOME:-} && -z ${CODEO_HOME:-} ]]; then
        codename=$(bash "$plugin_root/scripts/config.sh" get .codename 2>/dev/null) || codename=
        codename=${codename%%$'\n'*}
        if [[ $codename =~ ^[a-z][a-z0-9-]*$ ]]; then serve_home="${HOME:-}/$codename"; else serve_home=; fi
    fi
    local td=${TMPDIR:-/tmp}
    td=${td%/}
    tmp=$(mktemp "${td:-/tmp}/codeo-meta.XXXXXX" 2>/dev/null) || tmp=
    if [[ -n $tmp && -f $host_script && -r $host_script ]]; then
        if [[ -n $serve_home ]]; then
            CODEO_SERVE_HOME=$serve_home bash "$host_script" capture --source host < /dev/null > "$tmp" 2>/dev/null && [[ -s $tmp ]] && ok=1
        else
            bash "$host_script" capture --source host < /dev/null > "$tmp" 2>/dev/null && [[ -s $tmp ]] && ok=1
        fi
    fi
    if [[ -n $ok ]]; then
        parse_record "$tmp"
        echo '### This host, now'
        echo
        render_host_table
        if [[ ${host_name,,} == sandbox ]] || \
            [[ $engine == unknown:* && $lan_ip == unknown:* && $(CODEO_HOST_MODE= codeo_host_mode 2>/dev/null) == agy ]]; then
            echo
            echo 'Note: this shell appears to be running inside a restricted agent terminal sandbox; host, auth, Docker, and network readings above may reflect the sandbox rather than the underlying host (run `codeo meta --verbose` in a regular host terminal for unmasked host facts).'
        fi
    elif [[ -z $tmp ]]; then
        echo 'Host facts unavailable: no temporary file could be created.'
    else
        echo "Host facts unavailable: $host_script was not found, did not run or printed nothing."
    fi
    [[ -z $tmp ]] || rm -f "$tmp"
    tmp=
}

record=${path:-${CODEO_HOST_RECORD:-${HOME:-}/.codeo-host}}

if [[ -e $record && ! -d $record && ! -r $record ]]; then
    echo "No host record: $record exists but cannot be read."
    exit 0
fi

if [[ ! -r $record || -d $record ]]; then
    if [[ -e ${CODEO_SANDBOX_MARK:-${HOME:-}/.codeo-sandbox} ]]; then
        echo 'No host record: this sandbox was created without a record. Run codeo issue <N> --sandbox on the host to write one.'
        render_live sandbox
    elif [[ -e ${CODEO_DOCKERENV:-/.dockerenv} || -e ${CODEO_CONTAINERENV:-/run/.containerenv} ]]; then
        echo 'No host record: this container has none. If a codeo command started it, run codeo shell <N> (an issue container) or codeo home (the home container) on the host to write one (run codeo update first if the host scripts are older than this feature); if VS Code started it, run bash .devcontainer/scripts/devcontainer-start.sh from the clone'\''s root in it.'
        render_live container
    else
        render_host_checkout
    fi
    exit 0
fi

parse_record "$record"
render_snapshot
