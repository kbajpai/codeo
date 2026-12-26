#!/usr/bin/env bash
# Guards the documentation of the CODEO_* variables: every one the code reads ($CODEO_X or ${CODEO_X...}) is a whole word
# in a documentation file, or is on tests/env-allow.tsv with a reason, and no allowlist row is malformed or stale.
#
#   bash tests/env-docs.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=fixtures/help-harness.sh
source "$repo/tests/fixtures/help-harness.sh"

allow_rel=tests/env-allow.tsv
case_name=""

fail() { h_fail "$case_name" "$1"; }

# reads <root>: each CODEO_* name read under <root>, sorted, unique. A read is $CODEO_X or ${CODEO_X...}; a name only
# assigned, exported or in a comment is not one. Scans scripts lib hooks tools .devcontainer .sbx install.sh, skipping
# *.md *.1 *.json *.tsv and Dockerfile*.
# The pattern sees $CODEO_X and ${CODEO_X...} only. It does not see a read written without a $ (((n > CODEO_X))),
# [[ -v CODEO_X ]] or ${!name} indirection, and it does not scan the bash embedded in skills/**/*.md. A name read only in
# such a form is found only if it also appears with a $ somewhere in the scanned code; otherwise it has to be documented
# or allowlisted by hand.
reads() {
    local root=$1 p
    local -a paths=()
    for p in scripts lib hooks tools .devcontainer .sbx install.sh; do
        [[ -e $root/$p ]] && paths+=("$p")
    done
    ((${#paths[@]} > 0)) || return 0
    (cd "$root" && { grep -rIhoE --exclude='*.md' --exclude='*.1' --exclude='*.json' --exclude='*.tsv' --exclude='Dockerfile*' \
        '\$\{?CODEO_[A-Z0-9_]+' "${paths[@]}" || true; }) | { grep -oE 'CODEO_[A-Z0-9_]+' || true; } | LC_ALL=C sort -u
}

# documented <root> <name>: exit 0 when <name> is a whole word in a documentation file under <root>.
documented() {
    local root=$1 name=$2 f
    local -a files=()
    for f in "$root"/docs/*.md "$root/README.md" "$root/.devcontainer/README.md" "$root/.sbx/README.md" "$root/.devcontainer/codeo.1"; do
        [[ -f $f ]] && files+=("$f")
    done
    ((${#files[@]} > 0)) || return 1
    grep -qw -- "$name" "${files[@]}"
}

# allowed <root>: the names on <root>/tests/env-allow.tsv, one per line (comments and blank lines skipped).
allowed() {
    local f=$1/$allow_rel
    [[ -f $f ]] || return 0
    awk -F'\t' '!/^#/ && NF {print $1}' "$f"
}

# undocumented <root>: each name read that is neither documented nor allowlisted.
undocumented() {
    local root=$1 name allow
    allow=$'\n'$(allowed "$root")$'\n'
    while IFS= read -r name; do
        [[ -n $name ]] || continue
        [[ $allow == *$'\n'"$name"$'\n'* ]] && continue
        documented "$root" "$name" || printf '%s\n' "$name"
    done < <(reads "$root")
}

case_every_variable_read_is_documented_or_allowlisted() {
    local name
    while IFS= read -r name; do
        [[ -n $name ]] || continue
        fail "$name is read by the code but not documented; document it, or add it to $allow_rel with a reason"
    done < <(undocumented "$repo")
}

case_allowlist_rows_are_well_formed() {
    local f=$repo/$allow_rel line n=0 name reason rest prev=""
    [[ -f $f ]] || { fail "$allow_rel: No such file"; return 0; }
    while IFS= read -r line || [[ -n $line ]]; do
        n=$((n + 1))
        [[ -z $line || $line == '#'* ]] && continue
        IFS=$'\t' read -r name reason rest <<<"$line"
        if [[ $line != *$'\t'* || -n ${rest:-} || $(tr -cd '\t' <<<"$line" | wc -c) -ne 1 ]]; then
            fail "$allow_rel:$n: want exactly two tab-separated fields"
            continue
        fi
        [[ $name =~ ^CODEO_[A-Z0-9_]+$ ]] || fail "$allow_rel:$n: '$name' is not a CODEO_* name"
        [[ -n ${reason//[[:space:]]/} ]] || fail "$allow_rel:$n: $name has an empty reason"
        if [[ -n $prev ]]; then
            [[ $prev != "$name" ]] || fail "$allow_rel:$n: $name is listed twice"
            [[ $(LC_ALL=C sort <<<"$prev"$'\n'"$name" | head -n1) == "$prev" ]] || fail "$allow_rel:$n: $name is out of order (sort with LC_ALL=C)"
        fi
        prev=$name
    done <"$f"
}

case_allowlist_has_no_stale_row() {
    local name all
    all=$'\n'$(reads "$repo")$'\n'
    while IFS= read -r name; do
        [[ -n $name ]] || continue
        [[ $all == *$'\n'"$name"$'\n'* ]] || fail "$name is on $allow_rel but the code no longer reads it; remove the row"
        ! documented "$repo" "$name" || fail "$name is on $allow_rel but is now documented; remove the row"
    done < <(allowed "$repo")
}

case_the_scan_sees_the_real_tree() {
    [[ -n $(reads "$repo") ]] || fail "reads found no CODEO_* name under $repo: the scan list matches nothing"
}

case_an_undocumented_read_is_caught() {
    local root got
    h_setup
    root=$h_dir/tree
    mkdir -p "$root/scripts" "$root/docs" "$root/tests"
    cat >"$root/scripts/x.sh" <<'SCRIPT'
echo "${CODEO_ZZ_NEW:-}"
export CODEO_ZZ_SET_ONLY=1
# CODEO_ZZ_COMMENT
SCRIPT
    : >"$root/docs/a.md"
    : >"$root/tests/env-allow.tsv"
    got=$(undocumented "$root")
    [[ $got == CODEO_ZZ_NEW ]] || fail "an undocumented read printed '$got', want CODEO_ZZ_NEW"
    echo CODEO_ZZ_NEW_X >"$root/docs/a.md"
    got=$(undocumented "$root")
    [[ $got == CODEO_ZZ_NEW ]] || fail "a longer documented name hid CODEO_ZZ_NEW; printed '$got'"
    echo CODEO_ZZ_NEW >"$root/docs/a.md"
    got=$(undocumented "$root")
    [[ -z $got ]] || fail "a documented name was still reported: '$got'"
}

cases=(
    case_the_scan_sees_the_real_tree
    case_every_variable_read_is_documented_or_allowlisted
    case_allowlist_rows_are_well_formed
    case_allowlist_has_no_stale_row
    case_an_undocumented_read_is_caught
)
for case_name in "${cases[@]}"; do
    "$case_name"
done
h_finish
