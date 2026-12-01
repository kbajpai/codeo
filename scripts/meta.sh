#!/usr/bin/env bash
# Shows the record of the host that created this container: the machine, its OS, resources and network.
# It only reads the record file; it needs no git repository, .codeo/, lock or network, and never evals or
# sources the record. Always exits 0.
#
#   meta.sh [record-path]
#       record-path defaults to ${CODEO_HOST_RECORD:-$HOME/.codeo-host}.
#       With a record: a heading (`Host that created this container`, or `Host record, written after this
#       container was created` for a late record), for a late record `Captured after creation: yes — …`, then a
#       Markdown table `| Fact | Value | Likely stale |` with one row per fact, `Captured` first (a fact the file
#       lacks reads `unknown: not recorded`; the second row is `Created by`, or `Recorded by` for a late record).
#       A cell escapes only `|` and `\`; the stale column holds `⚠️` on Host OS, Engine, LAN IP and Wi-Fi, the
#       facts most likely to have changed, and is empty on the rest. A last line says the record is a snapshot
#       and that ⚠️ marks those facts (worded for a late record as taken when the record was written). CRLF line
#       endings are tolerated.
#       A record that exists but cannot be read prints `No host record: <path> exists but cannot be read.`
#       Without one, a single `No host record: …` line (the wording depends on whether the sandbox marker
#       ${CODEO_SANDBOX_MARK:-$HOME/.codeo-sandbox} exists, else on whether /.dockerenv or /run/.containerenv
#       exists, else says nothing was found and does not call a sandbox a non-container; CODEO_DOCKERENV and
#       CODEO_CONTAINERENV override those two).
set -euo pipefail

record=${1:-${CODEO_HOST_RECORD:-${HOME:-}/.codeo-host}}

if [[ -e $record && ! -d $record && ! -r $record ]]; then
    echo "No host record: $record exists but cannot be read."
    exit 0
fi

if [[ ! -r $record || -d $record ]]; then
    if [[ -e ${CODEO_SANDBOX_MARK:-${HOME:-}/.codeo-sandbox} ]]; then
        echo 'No host record: this sandbox was created without a record. Run codeo issue <N> --sandbox on the host to write one.'
    elif [[ -e ${CODEO_DOCKERENV:-/.dockerenv} || -e ${CODEO_CONTAINERENV:-/run/.containerenv} ]]; then
        echo 'No host record: this container has none. If a codeo command started it, run codeo shell <N> (an issue container) or codeo home (the home container) on the host to write one (run codeo update first if the host scripts are older than this feature); if VS Code started it, run bash .devcontainer/scripts/devcontainer-start.sh from the clone'\''s root in it.'
    else
        echo 'No host record: no record, sandbox marker, /.dockerenv or /run/.containerenv was found here, so this does not look like a codeo container or sandbox. /codeo:meta reports the host of a codeo container or sandbox; a sandbox whose start script has not run looks the same, and codeo issue <N> --sandbox on the host writes its record.'
    fi
    exit 0
fi

captured= source= after= container= image= host_name= host_user= host_os= host_arch= host_cpus= host_memory= engine= lan_ip= wifi=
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
        host_user) host_user=$value ;;
        host_os) host_os=$value ;;
        host_arch) host_arch=$value ;;
        host_cpus) host_cpus=$value ;;
        host_memory) host_memory=$value ;;
        engine) engine=$value ;;
        lan_ip) lan_ip=$value ;;
        wifi) wifi=$value ;;
    esac
done < "$record"

# shellcheck source=../lib/mdcell.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/mdcell.sh"

# row <fact> <value> [stale]: one table row; the third cell is the stale marker for the facts likely to change.
row() {
    local cell mark=
    cell=$(codeo_md_cell "${2:-unknown: not recorded}")
    [[ ${3:-} == stale ]] && mark=' ⚠️'
    printf '| %s | %s |%s |\n' "$1" "$cell" "$mark"
}

case $source in
    host-command) created='the codeo host command' ;;
    sandbox) created='an sbx sandbox' ;;
    dev-container) created='a VS Code dev container' ;;
    *) created=$source ;;
esac

if [[ $after == yes ]]; then echo 'Host record, written after this container was created'; else echo 'Host that created this container'; fi
[[ $after == yes ]] && echo
[[ $after == yes ]] && echo 'Captured after creation: yes — this record was written after the container already existed, so it may not describe the host that created it.'
echo
echo '| Fact | Value | Likely stale |'
echo '|---|---|---|'
row 'Captured' "$captured"
if [[ $after == yes ]]; then row 'Recorded by' "$created"; else row 'Created by' "$created"; fi
row 'Container' "$container"
row 'Image' "$image"
row 'Host name' "$host_name"
row 'Host user' "$host_user"
row 'Host OS' "$host_os" stale
row 'Architecture' "$host_arch"
row 'CPUs' "$host_cpus"
row 'Memory' "$host_memory"
row 'Engine' "$engine" stale
row 'LAN IP' "$lan_ip" stale
row 'Wi-Fi' "$wifi" stale
echo
if [[ $after == yes ]]; then
    echo 'This is a snapshot taken when the record was written, after the container was created, not a live reading; ⚠️ marks the facts most likely to have changed since.'
else
    echo 'This is a snapshot taken when the container was created, not a live reading; ⚠️ marks the facts most likely to have changed since.'
fi
