#!/usr/bin/env bash
# Shows the record of the host that created this container: the machine, its OS, resources and network.
# It only reads the record file; it needs no git repository, .codeo/, lock or network, and never evals or
# sources the record. Always exits 0.
#
#   meta.sh [record-path]
#       record-path defaults to ${CODEO_HOST_RECORD:-$HOME/.codeo-host}.
#       With a record: a heading (`Host that created this container`, or `Host record, written after this
#       container was created` for a late record), one `Label: value` line per fact (a fact the file lacks reads
#       `unknown: not recorded`; the first is `Created by:`, or `Recorded by:` for a late record),
#       `Captured after creation: yes — …` for a late record, then a note that the record is a snapshot (worded
#       for a late record as taken when the record was written). CRLF line endings are tolerated.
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
        echo 'No host record: this container has none. If a codeo command started it, run codeo shell <N> (an issue container) or codeo home (the home container) on the host to write one (run codeo update first if the host scripts are older than this feature); if VS Code started it, run bash .devcontainer/scripts/devcontainer-start.sh in it.'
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

show() { printf '%s: %s\n' "$1" "${2:-unknown: not recorded}"; }

case $source in
    host-command) created='the codeo host command' ;;
    sandbox) created='an sbx sandbox' ;;
    dev-container) created='a VS Code dev container' ;;
    *) created=$source ;;
esac

if [[ $after == yes ]]; then echo 'Host record, written after this container was created'; else echo 'Host that created this container'; fi
show 'Captured' "$captured"
[[ $after == yes ]] && echo 'Captured after creation: yes — this record was written after the container already existed, so it may not describe the host that created it.'
if [[ $after == yes ]]; then show 'Recorded by' "$created"; else show 'Created by' "$created"; fi
show 'Container' "$container"
show 'Image' "$image"
show 'Host name' "$host_name"
show 'Host user' "$host_user"
show 'Host OS' "$host_os"
show 'Architecture' "$host_arch"
show 'CPUs' "$host_cpus"
show 'Memory' "$host_memory"
show 'Engine' "$engine"
show 'LAN IP' "$lan_ip"
show 'Wi-Fi' "$wifi"
echo
if [[ $after == yes ]]; then
    echo 'This is a snapshot taken when the record was written, after the container was created, not a live reading. Most likely stale: LAN IP, Wi-Fi, and the host OS version and engine after an update; the machine name and user rarely change.'
else
    echo 'This is a snapshot taken when the container was created, not a live reading. Most likely stale: LAN IP, Wi-Fi, and the host OS version and engine after an update; the machine name and user rarely change.'
fi
