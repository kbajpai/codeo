# shellcheck shell=bash
# Template stamps: the revision a managed container file carries, and how a project's copy compares with the plugin's.
# Does nothing when sourced.

# codeo_template_stamp <file>: the revision N from a `# codeo-template: N` or `.\" codeo-template: N` line in the first
# three lines; nothing and exit 1 when there is none or it is not a whole number of at most nine digits.
codeo_template_stamp() {
    local n
    n=$(head -n 3 "$1" 2>/dev/null | tr -d '\r' | sed -En 's/^(# |\.\\" )codeo-template: ([0-9]{1,9})$/\2/p' | head -n 1)
    [[ -n $n ]] || return 1
    printf '%s\n' "$n"
}

# codeo_template_body <file>: the file without its stamp line.
codeo_template_body() {
    awk 'NR <= 3 && /^(# |\.\\" )codeo-template: [0-9][0-9]?[0-9]?[0-9]?[0-9]?[0-9]?[0-9]?[0-9]?[0-9]?\r?$/ && !skipped { skipped = 1; next } { print }' "$1"
}

# codeo_template_body_hash <file>: the sha256 of codeo_template_body.
codeo_template_body_hash() {
    local h
    if command -v sha256sum >/dev/null 2>&1; then h=$(codeo_template_body "$1" | sha256sum); else h=$(codeo_template_body "$1" | shasum -a 256); fi
    printf '%s\n' "${h%% *}"
}

# codeo_template_class <rendered-template> <project-file>: ok | older | newer | edited | missing.
codeo_template_class() {
    local t d
    [[ -f $2 ]] || { echo missing; return 0; }
    if cmp -s "$1" "$2"; then echo ok; return 0; fi
    t=$(codeo_template_stamp "$1") || { echo edited; return 0; }
    d=$(codeo_template_stamp "$2") || { echo older; return 0; }
    if ((10#$d < 10#$t)); then echo older; elif ((10#$d > 10#$t)); then echo newer; else echo edited; fi
}

# The files a project edits: written once, never compared. Everything else the templates ship is managed (stamped).
codeo_template_seeds=(.devcontainer/Dockerfile .devcontainer/devcontainer.json .sbx/claude-image)

# codeo_template_is_seed <path relative to the project>: whether the file is a seed.
codeo_template_is_seed() {
    local s
    [[ $1 == .codeo/overlays/* ]] && return 0
    for s in "${codeo_template_seeds[@]}"; do [[ $1 == "$s" ]] && return 0; done
    return 1
}

# codeo_template_sources <plugin-root>: every file the plugin ships into a project (the templates and the generic
# container scripts), as NUL-separated absolute paths, sorted.
codeo_template_sources() {
    { find "$1/templates/containers" -type f -print0; find "$1/.devcontainer/scripts" -type f -print0; } | sort -z
}

# codeo_template_rel <plugin-root> <source>: the file's path in a project.
codeo_template_rel() {
    case "$2" in
        "$1/templates/containers"/*) printf '%s\n' "${2#"$1/templates/containers"/}" ;;
        *) printf '%s\n' "${2#"$1"/}" ;;
    esac
}

# codeo_template_managed <plugin-root>: codeo_template_sources without the seeds (NUL-separated).
codeo_template_managed() {
    local src
    while IFS= read -r -d '' src; do
        codeo_template_is_seed "$(codeo_template_rel "$1" "$src")" || printf '%s\0' "$src"
    done < <(codeo_template_sources "$1")
}

# codeo_template_stamp_set <file> <n>: the file with its stamp line set to n, in place (line 1 of a man page, else line 2).
codeo_template_stamp_set() {
    local line="# codeo-template: $2" tmp
    [[ $1 == *.1 ]] && line=".\\\" codeo-template: $2"
    tmp=$(mktemp)
    if codeo_template_stamp "$1" >/dev/null; then
        LINE=$line awk 'NR <= 3 && /^(# |\.\\" )codeo-template: [0-9]+\r?$/ && !done { print ENVIRON["LINE"]; done = 1; next } { print }' "$1" >"$tmp"
    elif [[ $1 == *.1 ]]; then
        { printf '%s\n' "$line"; cat "$1"; } >"$tmp"
    else
        { head -n 1 "$1"; printf '%s\n' "$line"; tail -n +2 "$1"; } >"$tmp"
    fi
    cat "$tmp" >"$1"
    rm -f "$tmp"
}

# codeo_template_manifest_get <manifest> <path>: "<revision> <hash>" for the path; nothing when it has no line.
codeo_template_manifest_get() {
    [[ -f $1 ]] || return 0
    awk -v p="$2" '{ r = $1; h = $2; $1 = ""; $2 = ""; sub(/^ +/, ""); if ($0 == p) { print r " " h; exit } }' "$1"
}

# codeo_template_stamp_all <plugin-root>: stamps every managed source and rewrites templates/containers.manifest.
# A changed body (or a missing stamp) gets the manifest's revision + 1 unless the file is already above it; an unchanged
# one keeps its stamp. Prints "containers: stamped <path> <N>" per changed file, else "containers: stamp ok".
codeo_template_stamp_all() {
    local root=$1 manifest="$1/templates/containers.manifest" src rel old oldhash oldrev hash cur new n=0 lines tmp
    lines=$(mktemp)
    while IFS= read -r -d '' src; do
        rel=$(codeo_template_rel "$root" "$src")
        old=$(codeo_template_manifest_get "$manifest" "$rel")
        oldrev=${old%% *}; oldhash=${old#* }
        [[ -n $old ]] || { oldrev=0; oldhash=; }
        hash=$(codeo_template_body_hash "$src")
        cur=$(codeo_template_stamp "$src") || cur=
        new=$cur
        if [[ -z $cur ]]; then
            new=$((10#$oldrev + 1))
        elif [[ $hash != "$oldhash" ]] && ((10#$cur <= 10#$oldrev)); then
            new=$((10#$oldrev + 1))
        fi
        if [[ $new != "$cur" ]]; then
            codeo_template_stamp_set "$src" "$new"
            echo "containers: stamped $rel $new"
            n=$((n + 1))
        fi
        printf '%s %s %s\n' "$((10#$new))" "$hash" "$rel" >>"$lines"
    done < <(codeo_template_managed "$root")
    tmp=$(mktemp)
    LC_ALL=C sort -k3 "$lines" >"$tmp"
    cat "$tmp" >"$manifest"
    rm -f "$lines" "$tmp"
    ((n > 0)) || echo "containers: stamp ok"
}
