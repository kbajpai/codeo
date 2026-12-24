#!/usr/bin/env bash
# Sourced by tests (not run by tests/run.sh: the name is not *.test.sh). Time, in-place edit and hash helpers that
# use only forms stock macOS has, and make_bsd_stubs, which builds a PATH where GNU-only forms fail the way BSD does.
#
#   source "$(dirname "${BASH_SOURCE[0]}")/portable-helpers.sh"
#
# iso_in <seconds>        now plus the offset (may be negative) as YYYY-MM-DDTHH:MM:SSZ
# iso_epoch <iso>         epoch seconds of a YYYY-MM-DDTHH:MM:SSZ time
# edit_in_place [-E] <sed script> <file>   sed through a temp file and mv, keeping the file's mode
# mode_of <path>          the octal permission bits
# modes_of <path>...      the distinct octal permission bits of the paths
# mtime_inode_of <path>   name, mtime in seconds and inode
# file_state <path>       name, type, sub-second mtime and inode, so a rewrite in place shows
# make_pty_run <dest> <bash>  write <dest>, which runs a command under script(1) (GNU or BSD)
# sha256_of <file>        the bare SHA-256 hash, by sha256sum or shasum -a 256
# sha256_text <string>    the bare SHA-256 of exactly the string given (a trailing newline in it counts), same tools
# make_bsd_stubs <dir>    stub date, sed, shasum and wc in <dir>, and <dir>/nosha256, symlinks to the other tools;
#                         the wc stub pads each leading count to width 8 with spaces, as BSD wc does
# bsd_path <dir>          the PATH value that puts the stubs first and leaves sha256sum out

iso_in() { jq -nr --argjson o "$1" '(now + $o) | floor | todate'; }

iso_epoch() { jq -nr --arg t "$1" '$t | fromdateiso8601'; }

edit_in_place() {
    local flag=() script file tmp
    if [[ $1 == -E ]]; then
        flag=(-E)
        shift
    fi
    script=$1 file=$2
    tmp="$file.tmp.$$"
    sed ${flag[@]+"${flag[@]}"} -e "$script" "$file" > "$tmp" || {
        rm -f "$tmp"
        return 1
    }
    # cat over the file keeps its inode, so its mode stays.
    cat "$tmp" > "$file" && rm -f "$tmp"
}

# GNU first in each: GNU's stat -f is a different query that succeeds.
mode_of() { stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"; }
modes_of() { local f; for f; do mode_of "$f"; done | sort -u; }
mtime_inode_of() { stat -c '%n %Y %i' "$1" 2>/dev/null || stat -f '%N %m %i' "$1"; }
file_state() { stat -c '%n %F %y %i' "$1" 2>/dev/null || stat -f '%N %HT %Fm %i' "$1"; }

# make_pty_run <dest> <bash>: write "<dest> <transcript> <command>", which runs the command under script(1) so its
# output is a terminal. The transcript is written as the output comes, so a test can wait on it while the command runs:
# -f for util-linux; BSD script takes the command as arguments and needs -t 0.
make_pty_run() {
    local script_abs
    script_abs=$(command -v script) || return 1
    cat >"$1" <<PTY
#!/bin/bash
if "$script_abs" --version >/dev/null 2>&1; then exec "$script_abs" -qefc "\$2" "\$1"; fi # gnu-free: ok
exec "$script_abs" -q -t 0 "\$1" "$2" -c "\$2"
PTY
    chmod +x "$1"
}

sha256_of() {
    local out
    if command -v sha256sum > /dev/null 2>&1; then
        out=$(sha256sum < "$1")
    else
        out=$(shasum -a 256 < "$1")
    fi
    printf '%s\n' "${out%% *}"
}

sha256_text() {
    local out
    if command -v sha256sum > /dev/null 2>&1; then
        out=$(printf '%s' "$1" | sha256sum)
    else
        out=$(printf '%s' "$1" | shasum -a 256)
    fi
    printf '%s\n' "${out%% *}"
}

# _real_tool <name>: the real tool, skipping stub directories (those holding a .bsd-stub marker, so stubs can
# be made under a stubbed PATH). The $PATH entries come first; /usr/bin/<name> and /bin/<name> are tried last,
# since sha256sum may be hidden from PATH. Returns 1 when there is none.
_real_tool() {
    local p
    local IFS=:
    for p in $PATH; do
        [[ -n $p && -x $p/$1 && ! -e $p/.bsd-stub ]] && { printf '%s\n' "$p/$1"; return 0; }
    done
    for p in "/usr/bin/$1" "/bin/$1"; do
        [[ -x $p ]] && { printf '%s\n' "$p"; return 0; }
    done
    return 1
}

# make_bsd_stubs <dir>: see the header. Both <dir> and <dir>/nosha256 get a .bsd-stub marker file, which
# _real_tool uses to skip them. Where there is no sha256sum (macOS), the shasum stub runs the real shasum.
# The real tools are resolved now, from the current PATH.
# shellcheck disable=SC2016  # the stubs are written out with their $ unexpanded on purpose
make_bsd_stubs() {
    local dir=$1 real_date real_sed real_sha real_wc p f name
    real_date=$(_real_tool date) real_sed=$(_real_tool sed) real_wc=$(_real_tool wc)
    real_sha=$(_real_tool sha256sum) || real_sha=''
    mkdir -p "$dir/nosha256"
    : > "$dir/.bsd-stub" && : > "$dir/nosha256/.bsd-stub"
    {
        printf '#!/bin/bash\n'
        printf 'for a in "$@"; do\n'
        printf '    case $a in -d* | -[!-]*d* | --date*) echo "date: illegal option -- d" >&2; exit 1 ;; esac\n'
        printf 'done\n'
        printf 'exec %q "$@"\n' "$real_date"
    } > "$dir/date"
    {
        printf '#!/bin/bash\n'
        printf 'for a in "$@"; do\n'
        printf '    case $a in\n'
        printf '        -i* | -[!-]*i* | --in-place* | */I | */I\;* | */I\\ *)\n'
        printf '            echo "sed: illegal option -- i (or the I flag): $a" >&2; exit 1 ;;\n'
        printf '    esac\n'
        printf 'done\n'
        printf 'exec %q "$@"\n' "$real_sed"
    } > "$dir/sed"
    {
        printf '#!/bin/bash\n'
        if [[ -n $real_sha ]]; then
            printf 'if [[ ${1:-} == -a && ${2:-} == 256 ]]; then shift 2; fi\n'
            printf 'exec %q "$@"\n' "$real_sha"
        else
            # no sha256sum here (macOS): the real shasum takes -a 256 itself
            printf 'exec %q "$@"\n' "$(_real_tool shasum)"
        fi
    } > "$dir/shasum"
    {
        # BSD wc right-aligns every count to width 8 ("       1"); GNU wc prints "1". Reformat the leading
        # numeric fields with %8d, so a count already padded (the real wc on macOS) comes out the same.
        printf '#!/bin/bash\n'
        printf 'out=$(%q "$@")\n' "$real_wc"
        printf 'rc=$?\n'
        printf 'if [[ -n $out ]]; then\n'
        printf '    printf "%%s\\n" "$out" | awk %q\n' '{ line = $0; pre = ""; while (match(line, /^[ \t]*[0-9]+/)) { n = substr(line, 1, RLENGTH); gsub(/[ \t]/, "", n); pre = pre sprintf("%8d", n); line = substr(line, RLENGTH + 1) } print pre line }'
        printf 'fi\n'
        printf 'exit $rc\n'
    } > "$dir/wc"
    chmod +x "$dir/date" "$dir/sed" "$dir/shasum" "$dir/wc"
    local IFS=:
    for p in $PATH; do
        [[ -d $p ]] || continue
        for f in "$p"/*; do
            [[ -f $f && -x $f ]] || continue
            name=${f##*/}
            case $name in sha256sum | shasum | date | sed | wc) continue ;; esac
            [[ -e $dir/nosha256/$name || -L $dir/nosha256/$name ]] || ln -s "$f" "$dir/nosha256/$name"
        done
    done
}

bsd_path() { printf '%s:%s\n' "$1" "$1/nosha256"; }
