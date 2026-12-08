#!/usr/bin/env bash
# Sourced by tests that must not resolve some commands from PATH.
#
#   path_without <dest-dir> <name>...
#       Fills <dest-dir> with a symlink to every executable in the directories of the caller's
#       current PATH except those named, the first directory to hold a name winning, and prints
#       <dest-dir>. Use PATH="$stubs:$(path_without "$mirror" agy)". It reads PATH when called and
#       writes no directory name of its own.
path_without() {
    local dest=$1 dir f name skip n
    shift
    mkdir -p "$dest"
    # shellcheck disable=SC2086  # PATH entries are split on purpose; a directory name with a space is not supported
    for dir in ${PATH//:/ }; do
        [[ -d "$dir" ]] || continue
        for f in "$dir"/*; do
            [[ -f "$f" && -x "$f" ]] || continue
            name=${f##*/}
            skip=0
            for n in "$@"; do
                [[ "$n" == "$name" ]] && skip=1
            done
            [[ $skip -eq 0 && ! -e "$dest/$name" ]] || continue
            ln -s "$f" "$dest/$name"
        done
    done
    printf '%s\n' "$dest"
}
