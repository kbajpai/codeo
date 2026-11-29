#!/usr/bin/env bash
# Moves a finished issue's dossier into the state directory's done/ folder, or back out of it.
# A bare `git mv <state>/<N> <state>/done/<N>` nests the directory as done/<N>/<N>/ when
# done/<N> already exists, and reports success; this script checks first and refuses instead.
#
#   archive.sh <issue>
#       Moves <state>/<issue> to <state>/done/<issue> (done/ is created when absent).
#   archive.sh --undo <issue>
#       Moves <state>/done/<issue> back to <state>/<issue>.
#
#   <issue> is a positive integer. Run from anywhere inside the project; the state directory is
#   lib/env.sh's CODEO_STATE_DIR. Exit 0: moved, one "archive: moved <from> to <to>" line. Exit 1:
#   a usage error, the source is missing, or the destination already exists — one "archive: …"
#   line on stderr, and nothing is touched.
#
# It never commits and never pushes: it only stages the rename with git mv.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
die() { echo "archive: $*" >&2; exit 1; }

undo=0
if [[ ${1:-} == --undo ]]; then
    undo=1
    shift
fi
(($# == 1)) && [[ $1 =~ ^[1-9][0-9]*$ ]] || die "usage: archive.sh [--undo] <issue>"
n=$1

[[ -n $CODEO_PROJECT_ROOT ]] || die "not inside a git repository"
cd "$CODEO_PROJECT_ROOT"
state_rel=${CODEO_STATE_DIR#"$CODEO_PROJECT_ROOT"/}

if ((undo)); then
    from=$state_rel/done/$n
    to=$state_rel/$n
else
    from=$state_rel/$n
    to=$state_rel/done/$n
fi

[[ -e $from ]] || die "$from does not exist; nothing moved"
[[ ! -e $to ]] || die "$to already exists; nothing moved"
[[ -n $(git ls-files -- "$from") ]] || die "$from is not tracked; nothing moved"

mkdir -p "$(dirname "$to")"
git mv "$from" "$to"
echo "archive: moved $from to $to"
