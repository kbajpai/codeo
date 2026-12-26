# shellcheck shell=bash
# Shared setup for tests/wiki.test.sh and tests/wiki-fingerprint.test.sh: the scratch directory and its cleanup, the git and PATH
# environment, the stub agy, the scratch extension-point registry and the helpers both files use. Sourced; defines, runs nothing.
# Sets scratch, plugin_root, script, stub, failures and case_desc, and installs the EXIT trap that removes the scratch directory.

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
export GIT_AUTHOR_NAME="Wiki Test" GIT_AUTHOR_EMAIL="wiki-test@example.com"
export GIT_COMMITTER_NAME="Wiki Test" GIT_COMMITTER_EMAIL="wiki-test@example.com"
export HOME="$scratch/home"
# The exit-14 runs keep a diagnostic log in TMPDIR: keep them out of the machine's own.
export TMPDIR="$scratch/tmp"
mkdir -p "$HOME" "$TMPDIR"
export CODEO_CROSS_ENGINE=1

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
script="$plugin_root/scripts/wiki.sh"
mkdir -p "$scratch/stubbin"
printf '#!/usr/bin/env bash\nexec "%s" "$@"\n' "$plugin_root/tests/fixtures/agy/stub-agy.sh" > "$scratch/stubbin/stub-agy"
chmod +x "$scratch/stubbin/stub-agy"
stub="stub-agy"
# shellcheck source=path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"
PATH="$scratch/stubbin:$(path_without "$scratch/realpath" agy)"
export PATH

# A registry holding only the row this script reads; the real rows arrive with the docs skill.
printf 'docs\tpages\tdefault\n' > "$scratch/points.tsv"
export CODEO_EXTENSION_POINTS="$scratch/points.tsv"

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}

# new_repo: a repository on main with a bare origin, pushed; sets repo and origin. The config sets the stub as agy.
new_repo() {
    last_tree=
    if [[ -z "${tpl_repo:-}" ]]; then
        # Built once, copied by every call; no case writes to either template.
        tpl_origin="$scratch/origin-template"
        tpl_repo="$scratch/repo-template"
        mkdir -p "$tpl_origin" "$tpl_repo"
        git init -q --bare -b main "$tpl_origin"
        git -C "$tpl_repo" -c init.defaultBranch=main init -q
        git -C "$tpl_repo" remote add origin "$tpl_origin"
        mkdir -p "$tpl_repo/docs/plans" "$tpl_repo/skills/foo" "$tpl_repo/skills/bar" "$tpl_repo/.codeo"
        echo "# The project" > "$tpl_repo/README.md"
        echo "# Alpha" > "$tpl_repo/docs/alpha.md"
        echo "# Beta" > "$tpl_repo/docs/beta.md"
        echo "# A plan" > "$tpl_repo/docs/plans/p.md"
        printf '# Dossier\n\n# Issue #12 — plan\n' > "$tpl_repo/docs/dossier.md"
        printf -- '---\nname: foo\ndescription: Does the foo thing.\nmodel: sonnet\n---\n\nBody text that must not leak.\n' > "$tpl_repo/skills/foo/SKILL.md"
        printf -- '---\nname: bar\ndescription: Does the bar thing.\n---\n\nMore body.\n' > "$tpl_repo/skills/bar/SKILL.md"
        git -C "$tpl_repo" add -A
        git -C "$tpl_repo" commit -q -m init
        git -C "$tpl_repo" push -q origin main
        jq -n --arg c "$stub" '{schema: 1, repo: {owner: "acme", name: "widget"}, baseBranch: "main", review: {agy: {command: $c}}}' > "$tpl_repo/.codeo/config.json"
    fi
    origin=$(mktemp -d -p "$scratch")
    repo=$(mktemp -d -p "$scratch")
    cp -a "$tpl_origin/." "$origin/"
    cp -a "$tpl_repo/." "$repo/"
    git -C "$repo" remote set-url origin "$origin"
}

# run_wiki <args>...: runs wiki.sh in $repo; sets out, err, rc.
# The tree id of the last diff is handed to a publish that names none (last_tree), as the skill does; a case that tests the
# missing or the wrong id passes --tree itself or clears last_tree.
last_tree=
run_wiki() {
    rc=0
    local -a args=("$@")
    if [[ "${1:-}" == publish && -n "$last_tree" && " $* " != *" --tree "* ]]; then args+=(--tree "$last_tree"); fi
    (cd "$repo" && bash "${wiki_script:-$script}" "${args[@]}" > "$scratch/o" 2> "$scratch/e") || rc=$?
    out=$(< "$scratch/o")
    err=$(< "$scratch/e")
    if [[ "${1:-}" == diff ]]; then last_tree=$(sed -n 's/^tree: //p' "$scratch/o" | tail -n1); fi
}


# new_wiki: a bare wiki repository on master (not main) with three pages and a non-page file, which the
# https wiki URL resolves to through git's own config; sets wbare.
new_wiki() {
    local w
    if [[ -z "${tpl_wiki:-}" ]]; then
        # Built once, copied by every call; no case writes to the template.
        tpl_wiki="$scratch/wiki-template"
        mkdir -p "$tpl_wiki"
        git init -q --bare -b master "$tpl_wiki"
        w=$(mktemp -d -p "$scratch")
        git -C "$w" init -q -b master
        printf 'old home\n' > "$w/Home.md"
        printf 'gone soon\n' > "$w/Old.md"
        printf 'old side\n' > "$w/_Sidebar.md"
        printf 'keep me\n' > "$w/notes.txt"
        git -C "$w" add -A
        git -C "$w" commit -q -m seed
        git -C "$w" push -q "$tpl_wiki" master
        rm -rf "$w"
    fi
    wbare=$(mktemp -d -p "$scratch")
    cp -a "$tpl_wiki/." "$wbare/"
    point_wiki_at "$wbare"
}

point_wiki_at() {
    export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.$1.insteadOf" GIT_CONFIG_VALUE_0="https://github.com/acme/widget.wiki.git"
}

wiki_head() { git -C "$wbare" rev-parse master; }
