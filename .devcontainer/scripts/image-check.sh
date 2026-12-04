#!/usr/bin/env bash
# codeo-template: 1
# Whether the image this container runs was built from the Dockerfile in its clone, for
# devcontainer-start.sh and doctor.sh. codeo-container.sh records the SHA-256 of the Dockerfile it
# built from (CRs removed) and the commit it came from, and passes them in as
# CODEO_IMAGE_DOCKERFILE_SHA256 and CODEO_IMAGE_REF.
#
#   image-check.sh [dir]
#       Prints one line "<state>: <text>" and exits 0 whatever the state. dir is anywhere inside the
#       clone (default: the current directory). The states, checked in this order:
#         no-dockerfile  the clone has no .devcontainer/Dockerfile
#         other-route    the sandbox marker exists, or CODEO_CMD_MODE is empty (the image was not
#                        built by codeo-container.sh, so nothing was recorded)
#         unverifiable   the launcher built the image but recorded no Dockerfile hash
#         match          the recorded hash equals the clone's
#         mismatch       the two differ; the text names both (12 hex chars) and the rebuild command
#
# The rebuild command follows the clone folder: '-home' -> codeo home --rebuild, '-<digits>' ->
# codeo issue <digits> --rebuild, anything else names both.
set -euo pipefail

dir=${1:-.}
top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || top=$dir
dockerfile="$top/.devcontainer/Dockerfile"

if [[ ! -f $dockerfile ]]; then
    echo "no-dockerfile: this clone has no .devcontainer/Dockerfile"
    exit 0
fi
if [[ -e ${CODEO_SANDBOX_MARK:-${HOME:-}/.codeo-sandbox} || -z ${CODEO_CMD_MODE:-} ]]; then
    echo "other-route: this image was not built by codeo-container.sh, so it cannot be checked against this clone's Dockerfile"
    exit 0
fi

folder=$(basename "$(cd "$top" && pwd)")
if [[ $folder == *-home ]]; then
    fix="codeo home --rebuild"
elif [[ $folder =~ -([0-9]+)$ ]]; then
    fix="codeo issue ${BASH_REMATCH[1]} --rebuild"
else
    fix="codeo home --rebuild, or codeo issue <N> --rebuild in an issue container"
fi

image=${CODEO_IMAGE_DOCKERFILE_SHA256:-}
if [[ -z $image ]]; then
    echo "unverifiable: the image records no Dockerfile hash, so it cannot be checked against this clone's Dockerfile: a rebuild adds the record ($fix)"
    exit 0
fi

clone=$(tr -d '\r' <"$dockerfile" | sha256sum | cut -d' ' -f1)
if [[ $image == "$clone" ]]; then
    echo "match: the Dockerfile matches the image's (${clone:0:12}, built from ${CODEO_IMAGE_REF:-unknown})"
else
    echo "mismatch: the image was built from a different Dockerfile than this clone's (image ${image:0:12}, built from ${CODEO_IMAGE_REF:-unknown}; clone ${clone:0:12}): rebuild it with $fix"
fi
