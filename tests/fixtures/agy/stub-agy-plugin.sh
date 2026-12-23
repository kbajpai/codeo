#!/usr/bin/env bash
# A stand-in for agy's plugin commands. Never calls a real agy. A test copies or links it as `agy` on its PATH.
#
#   plugin install <dir>     copies <dir> to $CODEO_AGY_PLUGINS_DIR/<name in <dir>/plugin.json>, replacing it
#   plugin uninstall <name>  removes $CODEO_AGY_PLUGINS_DIR/<name>
#   plugin list --json       prints [{name, version, path, enabled}] for the plugins there
#
#   STUB_AGY_LOG   file that gets one line per call, the arguments
#   STUB_AGY_FAIL  `install` makes plugin install exit 1 with nothing changed
set -euo pipefail

: "${CODEO_AGY_PLUGINS_DIR:?}" "${STUB_AGY_LOG:?}"
printf '%s\n' "$*" >>"$STUB_AGY_LOG"

case "${1:-} ${2:-}" in
    "plugin install")
        [[ ${STUB_AGY_FAIL:-} != install ]] || { echo "stub agy: install failed" >&2; exit 1; }
        name=$(jq -er .name "$3/plugin.json")
        mkdir -p "$CODEO_AGY_PLUGINS_DIR"
        rm -rf "${CODEO_AGY_PLUGINS_DIR:?}/$name"
        cp -R "$3" "$CODEO_AGY_PLUGINS_DIR/$name"
        ;;
    "plugin uninstall") rm -rf "${CODEO_AGY_PLUGINS_DIR:?}/${3:?}" ;;
    "plugin list")
        for f in "$CODEO_AGY_PLUGINS_DIR"/*/plugin.json; do
            [[ -f $f ]] || continue
            jq --arg path "${f%/plugin.json}" '{name, version, path: $path, enabled: true}' "$f"
        done | jq -s .
        ;;
    *) echo "stub agy: unexpected: $*" >&2; exit 2 ;;
esac
