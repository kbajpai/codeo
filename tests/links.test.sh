#!/usr/bin/env bash
# Guards every live markdown page's links:
#   scope            every `git ls-files '*.md'` outside docs/plans/, .codeo/, tests/fixtures/ and examples/
#   files            each ](target) outside fences (http(s): and mailto: ignored) resolves, relative to its page
#   anchors          a #anchor on a .md target is a GitHub slug of one of its headings, or an id or name of an
#                    <a id="..."></a> in that file; a bare #anchor resolves in the page itself
#   self-checks      a broken file link, a broken anchor, an <a id> shim and a fenced link are each judged right
#   slugs            a self-check: repeated headings get -1, -2 as GitHub does
#   old_readme_slugs README.md carries each old "##" slug as a heading slug or an <a id> (on by default;
#                    on unless CODEO_LINKS_OLD_SLUGS=0)
#
#   bash tests/links.test.sh
#
# Exits 0 and prints "all cases passed" when every check passes; prints one "FAIL <check>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo"

export LC_ALL=C

failed=0
fail() { printf 'FAIL %s: %s\n' "$1" "$2"; failed=1; }

# prose <file>: the file without fenced code blocks, CRLF removed.
prose() { tr -d '\r' <"$1" | awk '/^```/ { f = !f; next } !f'; }

# slugs <file>: GitHub slugs of every heading of the file outside fences.
slugs() {
    prose "$1" | sed -n 's/^#\{1,6\} \(.*\)$/\1/p' |
        tr 'A-Z' 'a-z' | sed 's/[^a-z0-9 _-]//g; s/ /-/g' |
        awk '{ n = seen[$0]++; print (n ? $0 "-" n : $0) }'
}

# slugs self-check: a repeated heading gets -1, then -2, as on GitHub.
slug_tmp=$(mktemp -d)
printf '# x\n\n## x\n\n## x\n\n## y\n' >"$slug_tmp/h.md"
slug_got=$(slugs "$slug_tmp/h.md" | tr '\n' ' ')
rm -rf "$slug_tmp"
[[ "$slug_got" == "x x-1 x-2 y " ]] || fail slugs "repeated headings give \"$slug_got\", want \"x x-1 x-2 y \""

# has_anchor <file> <anchor>: a heading slug of the file, or an id or name of an <a> tag in it.
has_anchor() {
    grep -qxF -- "$2" <(slugs "$1") && return 0
    grep -qE "<a [^>]*(id|name)=\"$2\"" <(prose "$1") && return 0
    return 1
}

# link_errors <page>: one line per link of the page that does not resolve.
link_errors() {
    local page=$1 dir link target anchor file
    dir=$(dirname "$page")
    while IFS= read -r link; do
        link=${link%% *}
        case "$link" in http:*|https:*|mailto:*) continue ;; esac
        target=${link%%#*}
        anchor=""
        [[ "$link" == *'#'* ]] && anchor=${link#*#}
        if [[ -z "$target" ]]; then
            file=$page
        else
            file="$dir/$target"
            [[ "$dir" == . ]] && file=$target
            if [[ ! -e "$file" ]]; then
                printf '%s: %s points at a missing file\n' "$page" "$link"
                continue
            fi
        fi
        if [[ -n "$anchor" && -f "$file" && "$file" == *.md ]]; then
            has_anchor "$file" "$anchor" || printf '%s: %s has no heading or <a id> %s in %s\n' "$page" "$link" "$anchor" "$file"
        fi
    done < <(prose "$page" | grep -o ']([^)]*)' | sed 's/^](//; s/)$//' | sort -u || true)
}

# Self-checks, each with a temp file.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
printf '# t\n\n## Real heading\n\n<a id="shim"></a>\n\ntext\n' >"$tmp/t.md"

printf '[a](t.md)\n' >"$tmp/p.md"
[[ -z $(link_errors "$tmp/p.md") ]] || fail self-ok "a good file link was flagged"
printf '[a](gone.md)\n' >"$tmp/p.md"
[[ -n $(link_errors "$tmp/p.md") ]] || fail self-file "a broken file link was not flagged"
printf '[a](t.md#real-heading)\n[b](#top)\n\n# Top\n' >"$tmp/p.md"
[[ -z $(link_errors "$tmp/p.md") ]] || fail self-heading "a good heading anchor was flagged"
printf '[a](t.md#nope)\n' >"$tmp/p.md"
[[ -n $(link_errors "$tmp/p.md") ]] || fail self-anchor "a broken anchor was not flagged"
printf '[a](#nope)\n' >"$tmp/p.md"
[[ -n $(link_errors "$tmp/p.md") ]] || fail self-bare "a broken bare anchor was not flagged"
printf '[a](t.md#shim)\n' >"$tmp/p.md"
[[ -z $(link_errors "$tmp/p.md") ]] || fail self-shim "an <a id> shim anchor was flagged"
printf '```\n[a](gone.md#nope)\n```\n[b](https://example.com/x#y)\n' >"$tmp/p.md"
[[ -z $(link_errors "$tmp/p.md") ]] || fail self-fence "a fenced or http link was flagged"

# Every live page.
while IFS= read -r page; do
    case "$page" in docs/plans/*|.codeo/*|tests/fixtures/*|examples/*) continue ;; esac
    [[ -f "$page" ]] || continue
    while IFS= read -r err; do
        fail links "$err"
    done < <(link_errors "$page")
done < <(git ls-files '*.md')

# on by default (CODEO_LINKS_OLD_SLUGS=0 turns it off): README.md keeps each old "##" slug, as a heading or an <a id> shim.
if [[ "${CODEO_LINKS_OLD_SLUGS:-1}" == 1 ]]; then
    for slug in contents start-here requirements installing setting-a-project-up your-first-workflow \
        configuration troubleshooting updating uninstalling more-documentation; do
        has_anchor README.md "$slug" || fail old_readme_slugs "README.md has no heading or <a id> $slug"
    done
fi

if [[ $failed -ne 0 ]]; then
    exit 1
fi
echo "all cases passed"
