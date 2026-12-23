#!/usr/bin/env bash
# codeo-template: 1
# Prints the engine this container script runs for: claude or agy.
#
#   .devcontainer/scripts/host-mode.sh
#
# Order: $CODEO_HOST_MODE when non-empty (the launcher passes it in; empty counts as unset), else agy when
# ANTIGRAVITY_AGENT or ANTIGRAVITY_CONVERSATION_ID is non-empty, else claude.
# Exit 0 with the engine on stdout; exit 2 with one "host-mode:" line on stderr for any other CODEO_HOST_MODE.
set -euo pipefail

case "${CODEO_HOST_MODE:-}" in
    claude | agy) echo "$CODEO_HOST_MODE" ;;
    "")
        if [[ -n ${ANTIGRAVITY_AGENT:-}${ANTIGRAVITY_CONVERSATION_ID:-} ]]; then echo agy; else echo claude; fi
        ;;
    *)
        echo "host-mode: CODEO_HOST_MODE must be claude or agy (got '$CODEO_HOST_MODE')" >&2
        exit 2
        ;;
esac
