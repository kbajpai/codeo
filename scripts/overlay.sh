#!/usr/bin/env bash
# Prints one section of a project's skill overlay, .codeo/overlays/<skill>.md, read from committed
# origin/<baseBranch> by default so an unmerged PR branch cannot inject commands into skills.
#
#   overlay.sh [--allow-working-tree] <skill> <point>
#       0  the section body on stdout (lines after the "## <point>" heading up to the next "## "
#          heading or end of file, surrounding blank lines trimmed, CRLF normalised)
#       3  the file or the section is absent or empty; nothing printed, the skill uses its default
#       2  usage error, or <skill>/<point> is not a row of lib/extension-points.tsv; one "codeo:" line,
#          so a typo in a skill fails at the call instead of silently falling back to the default
#       4  the section appears twice; one "codeo:" line naming the line numbers
#       1  environment/read error (including refusing an unverified working-tree overlay when
#          origin/<baseBranch> is missing)
#
# --allow-working-tree (or CODEO_ALLOW_WORKING_TREE_OVERLAYS=1) opts in to reading the working-tree
# file directly when developing or testing overlay edits on a branch.
# CODEO_EXTENSION_POINTS overrides the registry path. It exists for the tests only.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"

allow_wt=0
[[ "${CODEO_ALLOW_WORKING_TREE_OVERLAYS:-0}" != 1 ]] || allow_wt=1
while [[ $# -gt 0 ]]; do
    case "$1" in
        --allow-working-tree)
            allow_wt=1
            shift
            ;;
        --)
            shift
            break
            ;;
        -*)
            echo "codeo: usage: overlay.sh [--allow-working-tree] <skill> <point>" >&2
            exit 2
            ;;
        *) break ;;
    esac
done

if [[ $# -ne 2 ]]; then
    echo "codeo: usage: overlay.sh [--allow-working-tree] <skill> <point>" >&2
    exit 2
fi
skill=$1
point=$2
registry=${CODEO_EXTENSION_POINTS:-$CODEO_PLUGIN_ROOT/lib/extension-points.tsv}

# An unreadable registry is an environment fault, not an unknown point: exit 2 is reserved for the
# latter, and no awk text may leak.
[[ -f "$registry" && -r "$registry" ]] || codeo_die "extension-point registry not readable: $registry"

# Both comparisons go through ENVIRON, not awk -v: -v interprets backslash escapes, so a point
# containing one would not match itself. Equality, not a regex, so "a.b*c" means exactly that.
if ! SKILL=$skill POINT=$point awk -F'\t' '$1 == ENVIRON["SKILL"] && $2 == ENVIRON["POINT"] { found = 1 } END { exit !found }' "$registry"; then
    echo "codeo: unknown extension point $skill/$point (see lib/extension-points.tsv)" >&2
    exit 2
fi

[[ -n "$CODEO_PROJECT_ROOT" ]] || codeo_die "not inside a git repository"

# overlay_base_branch: resolve the trusted base branch on origin. Prefer origin/HEAD (reading baseBranch
# from origin/<head>:.codeo/config.json so a PR editing working-tree baseBranch cannot redirect the ref),
# falling back to working-tree .codeo/config.json only when origin/HEAD is unset.
overlay_base_branch() {
    local head_ref="" b="" cfg_b=""
    head_ref=$(git -C "$CODEO_PROJECT_ROOT" symbolic-ref -q refs/remotes/origin/HEAD 2>/dev/null || true)
    head_ref=${head_ref#refs/remotes/origin/}
    if [[ -n "$head_ref" && "$head_ref" != -* && "$head_ref" != *..* ]]; then
        if command -v jq >/dev/null 2>&1; then
            cfg_b=$(git -C "$CODEO_PROJECT_ROOT" show "origin/$head_ref:.codeo/config.json" 2>/dev/null | jq -r '.baseBranch // empty' 2>/dev/null || true)
        fi
        if [[ -n "$cfg_b" && "$cfg_b" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && "$cfg_b" != *..* ]]; then
            b=$cfg_b
        else
            b=$head_ref
        fi
    fi
    if [[ -z "$b" && -f "$CODEO_STATE_DIR/config.json" ]] && command -v jq >/dev/null 2>&1; then
        cfg_b=$(jq -r '.baseBranch // empty' "$CODEO_STATE_DIR/config.json" 2>/dev/null || true)
        if [[ -n "$cfg_b" && "$cfg_b" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && "$cfg_b" != *..* ]]; then
            b=$cfg_b
        fi
    fi
    printf '%s\n' "${b:-main}"
}

rel=".codeo/overlays/$skill.md"
wt_file="$CODEO_STATE_DIR/overlays/$skill.md"
tmp_file=""
trap '[[ -z "${tmp_file:-}" ]] || rm -f "$tmp_file"' EXIT

if ((allow_wt == 1)); then
    file=$wt_file
    label=$wt_file
    [[ -e "$file" ]] || exit 3
    # Exit 2 belongs to the registry check, so a file that exists but cannot be read must not reach awk.
    [[ -f "$file" && -r "$file" ]] || codeo_die "$file is not readable"
else
    base=$(overlay_base_branch)
    if ! git -C "$CODEO_PROJECT_ROOT" rev-parse -q --verify "refs/remotes/origin/$base^{commit}" >/dev/null 2>&1; then
        [[ -e "$wt_file" ]] || exit 3
        codeo_die "cannot read $rel from origin/$base (ref missing; fetch origin or pass --allow-working-tree / CODEO_ALLOW_WORKING_TREE_OVERLAYS=1 to test local edits)"
    fi
    if ! git -C "$CODEO_PROJECT_ROOT" cat-file -e "origin/$base:$rel" 2>/dev/null; then
        if [[ -e "$wt_file" ]]; then
            echo "codeo: warning: ignoring unmerged working-tree overlay $rel (not on origin/$base; pass --allow-working-tree or set CODEO_ALLOW_WORKING_TREE_OVERLAYS=1 to test local edits)" >&2
        fi
        exit 3
    fi
    if [[ -e "$wt_file" ]]; then
        base_blob=$(git -C "$CODEO_PROJECT_ROOT" rev-parse "origin/$base:$rel" 2>/dev/null || true)
        wt_blob=$(git -C "$CODEO_PROJECT_ROOT" hash-object -- "$wt_file" 2>/dev/null || echo unreadable)
        if [[ "$base_blob" != "$wt_blob" ]]; then
            echo "codeo: warning: $rel differs from origin/$base; reading committed origin/$base copy (pass --allow-working-tree or set CODEO_ALLOW_WORKING_TREE_OVERLAYS=1 to test local edits)" >&2
        fi
    fi
    tmp_file=$(mktemp "${TMPDIR:-/tmp}/codeo-overlay.XXXXXX") || codeo_die "could not create a temporary file"
    git -C "$CODEO_PROJECT_ROOT" show "origin/$base:$rel" >"$tmp_file" || codeo_die "could not read origin/$base:$rel"
    file=$tmp_file
    label="origin/$base:$rel"
fi

# Sections are delimited by "## " headings only, so a "## " line inside a fenced code block ends the
# section too; an overlay that needs one in a code sample must indent it.
# One pass: record where each matching heading is, keep only the first section's lines, and decide
# at the end so a duplicate prints nothing.
rc=0
POINT=$point FILE=$label awk '
    BEGIN { want = "## " ENVIRON["POINT"]; inside = 0; n = 0 }
    {
        sub(/\r$/, "")
        head = $0
        sub(/[ \t]+$/, "", head)
        if (head == want) {
            hits++
            lines[hits] = NR
            inside = (hits == 1)
            next
        }
        if (substr($0, 1, 3) == "## ") { inside = 0; next }
        if (inside) body[++n] = $0
    }
    END {
        if (hits > 1) {
            printf "codeo: %s: duplicate section \"%s\" at lines %s\n", ENVIRON["FILE"], want, lines[1] " and " lines[2] > "/dev/stderr"
            exit 4
        }
        first = 1
        while (first <= n && body[first] ~ /^[ \t]*$/) first++
        last = n
        while (last >= first && body[last] ~ /^[ \t]*$/) last--
        if (first > last) exit 3
        for (i = first; i <= last; i++) print body[i]
    }
' "$file" || rc=$?
exit "$rc"
