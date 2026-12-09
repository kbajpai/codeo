#!/usr/bin/env bash
# Stages and lands the test files agy writes from a spec, only after the engineer has seen their diff.
#
#   spec-tests.sh stage <answer.json> <stage-dir>
#                               read agy's answer ({"summary": string, "files": [{"path", "content"}]}),
#                               check every file, write them under <stage-dir>/files/<path> and the
#                               list to <stage-dir>/paths.txt (one path per line), print a unified diff
#                               of each against /dev/null on stdout; the repository is not touched
#   spec-tests.sh land <stage-dir>
#                               check every path in <stage-dir>/paths.txt again, then copy each staged
#                               file into the repository root and print `landed: <path>` per file;
#                               nothing is staged or committed, and a refusal lands nothing
#
# The repository is the git top level of the caller's directory; the allowed locations are the
# .suites[].paths globs of its .codeo/config.json. A file is refused unless its path is relative, has
# no `..`, `.`, empty or `-`-leading part, no backslash or control character, does not begin with
# .git/ or .codeo/, matches a suite glob, does not exist, and sits under no symlinked directory. At
# most 20 files, each with content, and no path twice. agy is never called.
# Exit codes: 0 success; 1 a refusal (`codeo: spec tests refused — <path>: <why>` on stderr); 2 a usage error.
set -euo pipefail

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
source "$plugin_root/lib/env.sh"

max_files=20
backslash=\\

usage() {
    echo "usage: spec-tests.sh stage <answer.json> <stage-dir> | land <stage-dir>" >&2
    exit 2
}

# refuse <path> <why>: the one refusal line, with control characters in the path shown as ?.
refuse() {
    local shown
    shown=$(printf '%s' "$1" | tr '[:cntrl:]' '?')
    echo "codeo: spec tests refused — $shown: $2" >&2
    exit 1
}

# load_globs: sets root and globs (one per line) from the caller's repository.
load_globs() {
    root=$CODEO_PROJECT_ROOT
    [[ -n "$root" ]] || codeo_die "not inside a git repository"
    root=$(cd "$root" && pwd -P)
    globs=$(codeo_cfg '.suites[]?.paths[]?') || refuse "(none)" "no suite with paths is configured in .codeo/config.json"
}

# check_path <path>: refuses (exit 1) unless the path may be created. Needs root and globs.
check_path() {
    local path=$1 lower part rest dir cur glob ok=no
    [[ -n "$path" ]] || refuse "$path" "empty path"
    [[ "$path" != /* ]] || refuse "$path" "absolute path"
    [[ "$path" != -* ]] || refuse "$path" "path begins with a dash"
    [[ "$path" != *"$backslash"* ]] || refuse "$path" "path holds a backslash"
    [[ ! "$path" =~ [[:cntrl:]] ]] || refuse "$path" "path holds a control character"
    rest=$path
    while :; do
        part=${rest%%/*}
        case "$part" in
            '' | . | ..) refuse "$path" "path has an empty, . or .. part" ;;
        esac
        [[ "$rest" == */* ]] || break
        rest=${rest#*/}
    done
    lower=$(printf '%s' "$path" | tr '[:upper:]' '[:lower:]')
    case "$lower" in
        .git/* | .codeo/*) refuse "$path" "path is inside .git or .codeo" ;;
    esac
    while IFS= read -r glob; do
        # shellcheck disable=SC2053
        if [[ "$path" == $glob ]]; then
            ok=yes
            break
        fi
    done <<< "$globs"
    [[ "$ok" == yes ]] || refuse "$path" "outside every suite path"
    [[ ! -e "$root/$path" && ! -L "$root/$path" ]] || refuse "$path" "file already exists"
    dir=${path%/*}
    if [[ "$dir" != "$path" ]]; then
        cur=$root
        rest=$dir
        while [[ -n "$rest" ]]; do
            part=${rest%%/*}
            cur=$cur/$part
            if [[ "$rest" == */* ]]; then rest=${rest#*/}; else rest=; fi
            [[ ! -L "$cur" ]] || refuse "$path" "path goes through a symlink"
            [[ -e "$cur" ]] || break
            [[ -d "$cur" ]] || refuse "$path" "a parent of the path is not a directory"
            [[ "$(cd "$cur" && pwd -P)" == "$cur" ]] || refuse "$path" "path leaves the repository through a link"
        done
    fi
}

cmd_stage() {
    [[ $# -eq 2 ]] || usage
    local answer=$1 stage=$2 n i path content_len
    [[ -f "$answer" ]] || refuse "$answer" "answer file not found"
    jq -e '(.files | type == "array") and all(.files[]; (type == "object") and (.path | type == "string") and (.content | type == "string"))' \
        "$answer" > /dev/null 2>&1 || refuse "$answer" "not an answer with a files array of {path, content} strings"
    n=$(jq '.files | length' "$answer")
    [[ "$n" -gt 0 ]] || refuse "$answer" "no files"
    [[ "$n" -le "$max_files" ]] || refuse "$answer" "more than $max_files files ($n)"
    load_globs
    local seen=$'\n'
    for ((i = 0; i < n; i++)); do
        path=$(jq -j ".files[$i].path" "$answer")
        check_path "$path"
        [[ "$seen" != *$'\n'"$path"$'\n'* ]] || refuse "$path" "path listed twice"
        seen+="$path"$'\n'
        content_len=$(jq -j ".files[$i].content | length" "$answer")
        [[ "$content_len" -gt 0 ]] || refuse "$path" "empty content"
    done
    if [[ -e "$stage" ]] && [[ -n "$(ls -A "$stage")" ]]; then
        refuse "$stage" "stage directory is not empty"
    fi
    mkdir -p "$stage/files"
    : > "$stage/paths.txt"
    for ((i = 0; i < n; i++)); do
        path=$(jq -j ".files[$i].path" "$answer")
        mkdir -p "$stage/files/$(dirname "$path")"
        jq -j ".files[$i].content" "$answer" > "$stage/files/$path"
        printf '%s\n' "$path" >> "$stage/paths.txt"
        diff -u --label /dev/null --label "b/$path" /dev/null "$stage/files/$path" || true
    done
}

cmd_land() {
    [[ $# -eq 1 ]] || usage
    local stage=$1 path anc rest part cur
    [[ -f "$stage/paths.txt" ]] || refuse "$stage" "no paths.txt: not a stage directory"
    load_globs
    local paths=() seen=$'\n'
    while IFS= read -r path || [[ -n "$path" ]]; do
        paths+=("$path")
    done < "$stage/paths.txt"
    [[ "${#paths[@]}" -gt 0 ]] || refuse "$stage" "paths.txt lists no files"
    [[ "${#paths[@]}" -le "$max_files" ]] || refuse "$stage" "more than $max_files files"
    for path in "${paths[@]}"; do
        check_path "$path"
        [[ "$seen" != *$'\n'"$path"$'\n'* ]] || refuse "$path" "path listed twice"
        seen+="$path"$'\n'
        [[ -f "$stage/files/$path" && ! -L "$stage/files/$path" ]] || refuse "$path" "staged file is missing"
        [[ -s "$stage/files/$path" ]] || refuse "$path" "empty content"
        # The nearest existing directory must take a new entry.
        anc=$root/$(dirname "$path")
        while [[ ! -d "$anc" ]]; do anc=$(dirname "$anc"); done
        [[ -w "$anc" && -x "$anc" ]] || refuse "$path" "directory is not writable"
    done
    # Copy; any failure undoes what was copied, so a land is all or nothing.
    local copied=() made=()
    rollback() {
        local f d
        for f in ${copied[@]+"${copied[@]}"}; do rm -f "$root/$f"; done
        for ((d = ${#made[@]} - 1; d >= 0; d--)); do rmdir "${made[$d]}" 2> /dev/null || true; done
    }
    for path in "${paths[@]}"; do
        rest=$(dirname "$path")
        cur=$root
        if [[ "$rest" != . ]]; then
            while [[ -n "$rest" ]]; do
                part=${rest%%/*}
                cur=$cur/$part
                if [[ "$rest" == */* ]]; then rest=${rest#*/}; else rest=; fi
                if [[ ! -d "$cur" ]]; then
                    if mkdir "$cur" 2> /dev/null; then
                        made+=("$cur")
                    else
                        rollback
                        refuse "$path" "could not create a directory"
                    fi
                fi
            done
        fi
        if cp "$stage/files/$path" "$root/$path" 2> /dev/null; then
            copied+=("$path")
        else
            rm -f "$root/$path"
            rollback
            refuse "$path" "could not write the file"
        fi
    done
    for path in "${paths[@]}"; do
        echo "landed: $path"
    done
}

[[ $# -ge 1 ]] || usage
mode=$1
shift
case "$mode" in
    stage) cmd_stage "$@" ;;
    land) cmd_land "$@" ;;
    *) usage ;;
esac
