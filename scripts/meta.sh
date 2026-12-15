#!/usr/bin/env bash
# Shows the record of the host that created this container or sandbox: the machine, its OS, resources and network.
# It only reads the record file; it needs no git repository, .codeo/, lock or network, and never evals or
# sources the record. Exits 0 after printing a record, a "No host record" line or the help, and 2 on a usage error
# (the only non-zero exit).
#
#   meta.sh [-h | --help] [--] [record-path]
#       -h or --help prints the help and exits 0 before any record is read; -- ends the options; any other
#       argument that begins with - and a second record path are usage errors (exit 2).
#       record-path defaults to ${CODEO_HOST_RECORD:-$HOME/.codeo-host}.
#       With a record: a heading (`Host that created this container`, or `Host record, written after this
#       container was created` for a late record; `sandbox` replaces `container` when the record's source is
#       sandbox), for a late record `Captured after creation: yes — …`, then a Markdown table
#       `| Fact | Value | Likely stale |` of 15 rows in this order: Captured, Created by (Recorded by for a late
#       record), Container, Image, Host name, Pool role, Pool host, Host user, Host OS, Architecture, CPUs, Memory,
#       Engine, LAN IP, Wi-Fi. A fact the file lacks reads `unknown: not recorded`. Captured reads
#       `<time> (<age>)`, the age being `just now` or `n minute(s)`, `hour(s)` or `day(s) ago`, when the time parses
#       and is not in the future; "now" is ${CODEO_NOW:-the current epoch}, and the age is computed in bash arithmetic.
#       A cell escapes only `|` and `\`; the stale column holds `⚠️` on Host OS, Engine, LAN IP and Wi-Fi, the
#       facts most likely to have changed, but only when the value is neither `none` nor `unknown: …`, and is
#       empty on the rest. A last line says the record is a snapshot and that ⚠️ marks those facts (worded for a
#       late record as taken when the record was written). CRLF line endings are tolerated.
#       A record that exists but cannot be read prints `No host record: <path> exists but cannot be read.`
#       Without one, a single `No host record: …` line (the wording depends on whether the sandbox marker
#       ${CODEO_SANDBOX_MARK:-$HOME/.codeo-sandbox} exists, else on whether /.dockerenv or /run/.containerenv
#       exists; CODEO_DOCKERENV and CODEO_CONTAINERENV override those two). When none of the three exists this
#       is a host checkout: the line says so, then `This host, now` (the two-column host table, no marks) and
#       `This checkout, now` (Checkout and codeo rows), the host facts being the output of
#       `bash ${CODEO_HOST:-<plugin>/.devcontainer/codeo-host.sh} capture --source host` parsed as a record (never run
#       when a record exists or in a container or sandbox); a script that is missing, fails or prints nothing gives
#       `Host facts unavailable: <path> was not found, did not run or printed nothing.` in place of the host table.
#       In a container or sandbox (a readable record, or either no-record hint) a second table follows,
#       `This container, now` or `This sandbox, now`, `| Fact | Value |`, read when the command runs; a row appears
#       only when its source answers: Memory limit and CPU limit (cgroup files under ${CODEO_CGROUP:-/sys/fs/cgroup},
#       none when uncapped), Checkout (the role of the current directory by the plugin's role.sh, and its branch),
#       codeo (the plugin's version) and Image freshness (the line of the plugin's image-check.sh).
set -euo pipefail

usage() {
    {
        echo 'usage: meta.sh [-h | --help] [--] [record-path]'
        echo "Try 'meta.sh --help' for more information."
    } >&2
    exit 2
}

# help_text: print the help of the script on stdout.
help_text() {
    cat <<'HELP'
NAME
  meta.sh - show the record of the host that created this container or sandbox

SYNOPSIS
  meta.sh [-h | --help] [--] [record-path]

DESCRIPTION
  Print the host record (the machine, its OS, architecture, CPUs, memory, container engine and network)
  as a Markdown table `| Fact | Value | Likely stale |`, one row per fact, with a closing line saying the
  record is a snapshot. A fact the record lacks reads "unknown: not recorded"; the stale column holds a
  warning mark on Host OS, Engine, LAN IP and Wi-Fi, the facts most likely to have changed, and the mark
  appears only on a real value, never on "none" or "unknown: ...". A record
  written after the container was created says so. CRLF line endings are tolerated.

  Without a readable record in a container or sandbox it prints one "No host record: ..." line, worded by
  whether the sandbox marker exists, else whether /.dockerenv or /run/.containerenv exists, then the live
  table. With none of those (a host checkout) it prints the facts of this machine read now: the host
  table, then a checkout table. It only reads files, plus that one host script (CODEO_HOST, capture
  --source host) on a host checkout: it needs no git repository, lock or network, and never evals or
  sources the record. A record that exists but cannot be read prints one line and no live table.

  -h or --help among the arguments, before any --, prints this help and reads no record. After a --, an
  argument that begins with - is a usage error.

OPTIONS
  record-path   the record to show (default CODEO_HOST_RECORD, else ~/.codeo-host); at most one
  --            end of options
  -h, --help    print this help and exit

EXIT STATUS
  0  the record, or the line saying there is none, was printed
  2  usage error: an unknown option, or more than one record path

ENVIRONMENT
  CODEO_HOST_RECORD    the record to show when no path is given (default ~/.codeo-host)
  CODEO_SANDBOX_MARK   the file whose presence marks a sandbox (default ~/.codeo-sandbox)
  CODEO_DOCKERENV      the file whose presence marks a Docker container (default /.dockerenv)
  CODEO_CONTAINERENV   the file whose presence marks a Podman container (default /run/.containerenv)
  CODEO_NOW            the current time in epoch seconds, for the age after Captured (default: the clock)
  CODEO_CGROUP         the cgroup mount read for the live Memory limit and CPU limit rows (default /sys/fs/cgroup)
  CODEO_HOST           the host-record script run on a host checkout (default <plugin>/.devcontainer/codeo-host.sh)
  CODEO_SERVE_HOME     the serve home that script reads serve.conf under; on a host checkout, when this and
                       CODEO_HOME are unset, it is ~/<codename> from the project's config

EXAMPLES
  meta.sh
  meta.sh ~/.codeo-host
  meta.sh -- ./record
HELP
}

# Options first, before anything is read: help wins over every other check, then -- and the one path.
for arg in "$@"; do
    case $arg in
        --) break ;;
        -h | --help) help_text; exit 0 ;;
    esac
done
path=
ended=
count=0
for arg in "$@"; do
    if [[ -z $ended && $arg == -- ]]; then ended=1; continue; fi
    [[ $arg != -* ]] || usage
    [[ $count -eq 0 ]] || usage
    count=1
    path=$arg
done

plugin_root=$(dirname "${BASH_SOURCE[0]}")/..
# shellcheck source=../lib/mdcell.sh
source "$plugin_root/lib/mdcell.sh"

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

# row <fact> <value> [stale]: one table row. With row_marks=yes (the snapshot table) there is a third cell, the stale
# marker for the facts likely to change, kept off a value that is none or unknown (a fact never read cannot have gone
# stale); otherwise the table has two columns.
row_marks=yes
row() {
    local cell mark=
    cell=$(codeo_md_cell "${2:-unknown: not recorded}")
    if [[ $row_marks != yes ]]; then printf '| %s | %s |\n' "$1" "$cell"; return 0; fi
    if [[ ${3:-} == stale && -n ${2:-} && $2 != none && $2 != unknown:* ]]; then mark=' ⚠️'; fi
    printf '| %s | %s |%s |\n' "$1" "$cell" "$mark"
}

# host_rows: the rows describing the host, shared by the snapshot and the host table.
host_rows() {
    row 'Host name' "$host_name"
    row 'Pool role' "$pool_role"
    row 'Pool host' "$pool_name"
    row 'Host user' "$host_user"
    row 'Host OS' "$host_os" stale
    row 'Architecture' "$host_arch"
    row 'CPUs' "$host_cpus"
    row 'Memory' "$host_memory"
    row 'Engine' "$engine" stale
    row 'LAN IP' "$lan_ip" stale
    row 'Wi-Fi' "$wifi" stale
}

# render_snapshot: heading, the late note, the three-column table and the footer, from the parsed record.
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

    row_marks=yes
    if [[ $after == yes ]]; then echo "Host record, written after this $noun was created"; else echo "Host that created this $noun"; fi
    [[ $after == yes ]] && echo
    [[ $after == yes ]] && echo "Captured after creation: yes — this record was written after the $noun already existed, so it may not describe the host that created it."
    echo
    echo '| Fact | Value | Likely stale |'
    echo '|---|---|---|'
    row 'Captured' "$captured_cell"
    if [[ $after == yes ]]; then row 'Recorded by' "$created"; else row 'Created by' "$created"; fi
    row 'Container' "$container"
    row 'Image' "$image"
    host_rows
    echo
    if [[ $after == yes ]]; then
        echo "This is a snapshot taken when the record was written, after the $noun was created, not a live reading; ⚠️ marks the facts most likely to have changed since."
    else
        echo "This is a snapshot taken when the $noun was created, not a live reading; ⚠️ marks the facts most likely to have changed since."
    fi
    render_live "$noun"
}

# render_host_table: the host rows as a two-column `Fact | Value` table, no marks (the host-checkout table).
render_host_table() {
    row_marks=no
    echo '| Fact | Value |'
    echo '|---|---|'
    host_rows
}

# age_text <captured-utc>: "just now", "<n> minute(s) ago", "<n> hour(s) ago" or "<n> day(s) ago"; nothing for a
# value that is not YYYY-MM-DDTHH:MM:SSZ or lies in the future. Pure bash: a days-from-civil count, no date -d.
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
    if ((diff < 3600)); then n=$((diff / 60)); unit=minute
    elif ((diff < 86400)); then n=$((diff / 3600)); unit=hour
    else n=$((diff / 86400)); unit=day; fi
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
# (the whole GiB and the remainder are rounded apart). Nothing unless the value is 1 to 18 digits.
gib_text() {
    local b=$1 gib=1073741824 whole rem tenths
    [[ $b =~ ^[0-9]{1,18}$ ]] || return 0
    b=$((10#$b))
    whole=$((b / gib)); rem=$((b % gib))
    tenths=$((whole * 10 + (rem * 10 + gib / 2) / gib))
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

# render_live <noun>: the live table headed `This <noun>, now`; each row only when its source answers. The noun
# `checkout` is the host-checkout table: only Checkout and codeo (no cgroup limits, no image freshness).
render_live() {
    local noun=$1 cg=${CODEO_CGROUP:-/sys/fs/cgroup} v mem= cpu= quota period role branch checkout= ver img=
    if [[ $noun != checkout ]]; then
        v=$(first_line "$cg/memory.max")
        [[ -n $v ]] || v=$(first_line "$cg/memory/memory.limit_in_bytes")
        mem=$(gib_text "$v")
        v=$(first_line "$cg/cpu.max")
        quota=${v%% *}; period=${v#* }
        [[ $v == *' '* ]] && cpu=$(cpu_text "$quota" "$period")
        img=$(bash "$plugin_root/.devcontainer/scripts/image-check.sh" . 2>/dev/null | head -n 1) || img=
    fi
    role=$(bash "$plugin_root/.devcontainer/scripts/role.sh" . 2>/dev/null) || role=
    role=${role%%$'\n'*}
    branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null) || branch=
    branch=${branch%%$'\n'*}
    if [[ $role == issue:* ]]; then role="issue #${role#issue:}"; fi
    if [[ -n $role && -n $branch ]]; then checkout="$role on $branch"
    elif [[ -n $role ]]; then checkout=$role
    elif [[ -n $branch ]]; then checkout="branch $branch"; fi
    ver=$(sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$plugin_root/.claude-plugin/plugin.json" 2>/dev/null | head -n 1) || ver=

    row_marks=no
    echo
    echo "This $noun, now"
    echo
    echo '| Fact | Value |'
    echo '|---|---|'
    [[ -z $mem ]] || row 'Memory limit' "$mem"
    [[ -z $cpu ]] || row 'CPU limit' "$cpu"
    [[ -z $checkout ]] || row 'Checkout' "$checkout"
    [[ -z $ver ]] || row 'codeo' "$ver"
    [[ -z $img ]] || row 'Image freshness' "$img"
    return 0
}

# render_host_checkout: no record anywhere, so read this machine now: the host script's live record, then the checkout.
tmp=
trap '[[ -z ${tmp:-} ]] || rm -f "$tmp"' EXIT
render_host_checkout() {
    local host_script=${CODEO_HOST:-$plugin_root/.devcontainer/codeo-host.sh} ok= codename= serve_home=
    echo 'No host record: no record, sandbox marker, /.dockerenv or /run/.containerenv was found here, so this is a host checkout; the facts below were read from this machine now. A sandbox whose start script has not run looks the same: run codeo issue <N> --sandbox on the host to write its record.'
    echo
    # The plugin's own codeo-host.sh is unrendered, so the project's serve home comes from its codename.
    if [[ -z ${CODEO_SERVE_HOME:-} && -z ${CODEO_HOME:-} ]]; then
        codename=$(bash "$plugin_root/scripts/config.sh" get .codename 2>/dev/null) || codename=
        codename=${codename%%$'\n'*}
        if [[ $codename =~ ^[a-z][a-z0-9-]*$ ]]; then serve_home="${HOME:-}/$codename"; else serve_home=; fi
    fi
    tmp=$(mktemp 2>/dev/null) || tmp=
    if [[ -n $tmp && -f $host_script && -r $host_script ]]; then
        if [[ -n $serve_home ]]; then
            CODEO_SERVE_HOME=$serve_home bash "$host_script" capture --source host < /dev/null > "$tmp" 2>/dev/null && [[ -s $tmp ]] && ok=1
        else
            bash "$host_script" capture --source host < /dev/null > "$tmp" 2>/dev/null && [[ -s $tmp ]] && ok=1
        fi
    fi
    if [[ -n $ok ]]; then
        parse_record "$tmp"
        echo 'This host, now'
        echo
        render_host_table
    elif [[ -z $tmp ]]; then
        echo 'Host facts unavailable: no temporary file could be created.'
    else
        echo "Host facts unavailable: $host_script was not found, did not run or printed nothing."
    fi
    [[ -z $tmp ]] || rm -f "$tmp"
    tmp=
    render_live checkout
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
