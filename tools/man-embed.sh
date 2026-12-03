#!/usr/bin/env bash
# Embeds the codeo(1) man page in the codeo template, so the host command can install its own page.
# Run from anywhere; this repository only, not part of the shipped plugin scripts.
#
#   man-embed.sh [--check] [<root>]
#       <root> (default: the repository root) holds templates/containers/.devcontainer/codeo and codeo.1.
#       Replaces the lines from "# man-page: begin" through "# man-page: end" in codeo with a codeo_man_page
#       function whose heredoc is codeo.1 without its codeo-template stamp line. With --check, writes nothing.
#
# Exit 0: written, or (--check) in sync. Exit 1: --check found the block different, the markers are not exactly one
# pair, or the page has a line CODEO_MAN_PAGE; nothing is written. Exit 2: a bad call.
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib/container-stamp.sh
source "$here/../lib/container-stamp.sh"

usage() { echo "usage: man-embed.sh [--check] [<root>]" >&2; exit 2; }
die() { echo "man-embed: $1" >&2; exit 1; }

check=0
root=
for arg in "$@"; do
    case "$arg" in
        --check) ((check == 0)) || usage; check=1 ;;
        -*) usage ;;
        *) [[ -z $root ]] || usage; root=$arg ;;
    esac
done
[[ -n $root ]] || root=$(cd "$here/.." && pwd)

dir="$root/templates/containers/.devcontainer"
target="$dir/codeo"
page="$dir/codeo.1"
[[ -f $target ]] || die "no such file: $target"
[[ -f $page ]] || die "no such file: $page"

begin='# man-page: begin'
end='# man-page: end'
nbegin=$(grep -c "^$begin" "$target" || true)
nend=$(grep -cx "$end" "$target" || true)
[[ $nbegin == 1 && $nend == 1 ]] || die "$target needs exactly one '$begin' line and one '$end' line (found $nbegin and $nend)"
bline=$(grep -n "^$begin" "$target" | cut -d: -f1)
eline=$(grep -nx "$end" "$target" | cut -d: -f1)
((bline < eline)) || die "$target has '$end' before '$begin'"
body=$(codeo_template_body "$page"; echo x)
body=${body%x}
if printf '%s' "$body" | grep -qx 'CODEO_MAN_PAGE'; then die "$page has a line CODEO_MAN_PAGE, the heredoc terminator"; fi

tmp=$(mktemp "$target.XXXXXX")
trap 'rm -f "$tmp"' EXIT
{
    head -n $((bline - 1)) "$target"
    echo "$begin (written by tools/man-embed.sh from codeo.1 without its stamp line; do not edit)"
    echo 'codeo_man_page() {'
    echo "    cat <<'CODEO_MAN_PAGE'"
    printf '%s' "$body"
    echo 'CODEO_MAN_PAGE'
    echo '}'
    echo "$end"
    tail -n +$((eline + 1)) "$target"
} >"$tmp"

if cmp -s "$tmp" "$target"; then exit 0; fi
if ((check)); then die "$target is out of date with codeo.1; run: bash tools/man-embed.sh"; fi
chmod --reference="$target" "$tmp" 2>/dev/null || chmod 755 "$tmp"
mv -f "$tmp" "$target"
