#!/usr/bin/env bash
# Sourced by tests that run a script under a PATH of stubs plus a mirror of the system programs. Never run.
# It is the one file that builds a PATH-able mirror from the system directories, so no test writes /usr/bin or
# /bin into a PATH; tests/system-path.test.sh exempts this file and itself from its scan.
#
# Why a mirror: a real tool in a system directory must not be found when a case deletes its stub. With the
# system directories on PATH, a case that removes the stub sbx would still find a real sbx there.
#
#   system_hidden             array: the names a case deletes or needs absent (sbx, sbx.exe, git.exe, code,
#                             docker, xcode-select, ssh.exe, cmd.exe). A test that needs another name absent
#                             appends it before it builds its mirror (for a single case, it builds its own
#                             mirror with the name appended).
#   system_mirror <dest> [<src-dir>...]
#                             creates <dest> and fills it with a symlink to every entry of each source
#                             directory whose name is not in system_hidden. No source means /usr/bin /bin.
#                             The first directory that has a name wins; a link that fails is skipped.
#                             Use PATH="$stubs:<dest>".
system_hidden=(sbx sbx.exe git.exe code docker xcode-select ssh.exe cmd.exe)

system_mirror() {
    local dest=$1 dir entry name hidden skip
    shift
    if (($# == 0)); then set -- /usr/bin /bin; fi
    mkdir -p "$dest"
    for dir in "$@"; do
        for entry in "$dir"/*; do
            [[ -e "$entry" || -L "$entry" ]] || continue
            name=${entry##*/}
            skip=0
            for hidden in "${system_hidden[@]}"; do
                if [[ "$name" == "$hidden" ]]; then skip=1; fi
            done
            if ((skip)); then continue; fi
            ln -s "$entry" "$dest/$name" 2>/dev/null || true
        done
    done
}
