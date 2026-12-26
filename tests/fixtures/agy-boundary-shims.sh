#!/usr/bin/env bash
# Fake commands for the boundary library's tests, so its whole lifecycle runs without a real user.
# Source it and call `shims_install <dir>`; then put <dir>/bin first on PATH.
#
# <dir> holds the shims' world: passwd (the fake user database), home/ (the fake homes), calls.log
# (one `<command> <args>` line per call), owned.list (what the fake chown handed to the user) and
# flag.<name> files, each of which makes one shim misbehave:
#   flag.platform        uname prints Darwin          flag.sudo             sudo -n <anything> fails
#   flag.useradd         useradd fails                flag.userdel          userdel fails (the user stays)
#   next.uid             (a file) the uid the next useradd gives
#   deny.paths           (a file) path prefixes the fake touch refuses the user
#   flag.useradd-slow    useradd takes two seconds
#   flag.sudo-as-user    sudo works for the user      flag.ls-readable      ls succeeds for the user anywhere
#   flag.survivor        ps and pkill still find a live process of the user (it survives every kill)
#   flag.zombie          ps lists only zombie processes (stat Z) of the user
#   flag.handback-fails  the hand-back find exits non-zero
#   flag.owned           the set-up ownership find (-user ... -print) prints /srv/leftover: the uid owns a file
#   flag.sweepfail       the sweep find (-user ... -delete) exits 2   flag.sweepnoise  it exits 1 (expected noise)
#   flag.walk127         the set-up ownership find exits 127          flag.walk-eacces  rc 1, stderr Permission denied
#   flag.walk-enoent     rc 1, stderr only `find: '<path>': No such file or directory` lines (and a blank one)
#   flag.walk-enoent-typographic  as walk-enoent, with the typographic quotes GNU find prints in a UTF-8 locale
#   flag.walk-rc2        rc 2        flag.walk-sudo-enoent  rc 1, stderr `sudo: x: No such file or directory`
#   flag.walk-block      writes a stderr line, then blocks two seconds (an interrupted walk)
#   flag.timeout-setup   the set-up ownership scan (timeout ... find ... -quit) times out (exit 124)
#   flag.timeout-sweep   the teardown sweep (timeout ... -delete) times out (exit 124)
# The find shim logs, then runs the real find (-exec calls reach the chown shim); the chown shim only logs and
# records what it was given (owned.list). The ipcrm shim only logs its arguments.
#
# The fake runuser runs the command as the caller, but marks the environment with SHIM_AS_USER=<name>
# (it also puts the shim directory back on the PATH `env -i` replaced), and the fake touch and ls then
# judge the user by the real mode bits: a write needs "other" write on the directory (or the directory
# to be the user's home or something chown handed to it), a listing needs "other" read and execute.
# So the library's real chmod calls are tested for real; only the user is a fiction.

# shims_install <dir>: write the shims into <dir>/bin. SHIMS_OMIT lists commands to leave out.
shims_install() {
    local dir=$1
    mkdir -p "$dir/bin" "$dir/home"
    : >"$dir/passwd"
    : >"$dir/calls.log"
    : >"$dir/owned.list"
    {
        printf 'root=%q\n' "$dir"
        cat <<'EOF'
rp=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
log() { printf '%s\n' "$*" >>"$root/calls.log"; }
flag() { [[ -e $root/flag.$1 ]]; }
real() { local c=$1; shift; env "PATH=$rp" "$c" "$@"; }
EOF
    } >"$dir/bin/.common"

    shim() {
        local n=$1
        case " ${SHIMS_OMIT:-} " in *" $n "*) return 0 ;; esac
        { printf '#!/usr/bin/env bash\nsource "%s/bin/.common"\n' "$dir"; cat; } >"$dir/bin/$n"
        chmod +x "$dir/bin/$n"
    }

    shim sudo <<'EOF'
[[ ${1:-} == -n ]] && shift
if [[ -n ${SHIM_AS_USER:-} ]]; then
    log "sudo-as-user -n $*"
    flag sudo-as-user || exit 1
    exit 0
fi
flag sudo && exit 1
# the library runs the root find calls under a fixed PATH: the shim keeps its own, so the call is still logged
if [[ ${1:-} == env && ${2:-} == PATH=* ]]; then log "sudo-env $2"; shift 2; fi
if [[ ${1:-} == LC_ALL=* ]]; then log "sudo-env-locale $1"; shift; fi
if [[ ${1:-} == true ]]; then log "sudo -n true"; exit 0; fi
exec "$@"
EOF

    shim uname <<'EOF'
log "uname $*"
if flag platform; then echo Darwin; exit 0; fi
real uname "$@"
EOF

    shim useradd <<'EOF'
log "useradd $*"
if flag useradd-slow; then sleep 2; fi
flag useradd && { echo "useradd: cannot lock /etc/passwd; try again later." >&2; exit 1; }
comment=
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
    [[ ${args[i]} == --comment ]] && comment=${args[i + 1]}
done
name=${args[${#args[@]} - 1]}
grep -q "^$name:" "$root/passwd" && { echo "useradd: user '$name' already exists" >&2; exit 9; }
uid=$((2000 + $(wc -l <"$root/passwd")))
[[ -s $root/next.uid ]] && uid=$(<"$root/next.uid")
mkdir -p "$root/home/$name"
echo "$name:x:$uid:$uid:$comment:$root/home/$name:/bin/bash" >>"$root/passwd"
EOF

    shim userdel <<'EOF'
log "userdel $*"
flag userdel && exit 1
name=${*: -1}
rm_home=0
for a in "$@"; do [[ $a == -r ]] && rm_home=1; done
grep -v "^$name:" "$root/passwd" >"$root/passwd.new" || true
mv "$root/passwd.new" "$root/passwd"
[[ $rm_home -eq 1 ]] && rm -rf "$root/home/$name"
exit 0
EOF

    shim getent <<'EOF'
log "getent $*"
[[ ${1:-} == passwd ]] || exit 2
if [[ -n ${2:-} ]]; then grep "^$2:" "$root/passwd" || exit 2; else cat "$root/passwd"; fi
EOF

    shim pkill <<'EOF'
log "pkill $*"
flag survivor && exit 0
exit 1
EOF

    shim ps <<'EOF'
log "ps $*"
flag survivor && { echo "Ss"; exit 0; }
flag zombie && { echo "Z"; exit 0; }
exit 1
EOF

    shim chown <<'EOF'
log "chown $*"
args=()
for a in "$@"; do [[ $a == -- ]] || args+=("$a"); done
for ((i = 1; i < ${#args[@]}; i++)); do echo "${args[i]}" >>"$root/owned.list"; done
EOF

    shim install <<'EOF'
log "install $*"
args=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        -o | -g) shift 2 ;;
        *) args+=("$1"); shift ;;
    esac
done
real install "${args[@]}"
EOF

    shim find <<'EOF'
log "find $*"
flag handback-fails && [[ " $* " == *" -execdir "* ]] && exit 1
for a in "$@"; do
    # the ownership scan, the sweep and the hand-back name a uid: no file here belongs to one unless
    # a flag says so, and nothing is deleted
    if [[ $a == -user ]]; then
        flag owned && [[ " $* " == *" -print "* ]] && echo /srv/leftover
        flag sweepfail && [[ " $* " == *" -delete "* ]] && exit 2
        flag sweepnoise && [[ " $* " == *" -delete "* ]] && exit 1
        if [[ " $* " == *" -print "* ]]; then
            flag walk127 && exit 127
            flag walk-eacces && { echo "find: '/x': Permission denied" >&2; exit 1; }
            flag walk-enoent-typographic && { printf "find: \xe2\x80\x98/tmp/a\xe2\x80\x99: No such file or directory\n" >&2; exit 1; }
            flag walk-rc2 && exit 2
            flag walk-sudo-enoent && { echo "sudo: x: No such file or directory" >&2; exit 1; }
            flag walk-block && { echo "find: '/x': Permission denied" >&2; sleep 2; exit 1; }
            flag walk-enoent && { printf "find: '/tmp/a': No such file or directory\n\nfind: '/tmp/b': No such file or directory\n" >&2; exit 1; }
        fi
        exit 0
    fi
done
# -exec runs the shims' commands (chown, chmod), so the real find keeps the shim directory on its PATH
if [[ " $* " == *" -exec "* ]]; then
    exec env "PATH=$root/bin:$rp" "$(PATH=$rp command -v find)" "$@"
fi
real find "$@"
EOF

    shim ipcrm <<'EOF'
log "ipcrm $*"
EOF

    shim timeout <<'EOF'
all=" $* "
flag timeout-setup && [[ $all == *" -user "* && $all == *" -quit "* ]] && exit 124
flag timeout-sweep && [[ $all == *" -delete "* ]] && exit 124
# no limit is enforced: run the command on the shims' PATH (the real timeout would not find them)
[[ ${1:-} == -k ]] && shift 2
shift
exec "$@"
EOF

    shim runuser <<'EOF'
log "runuser $*"
[[ ${1:-} == -u ]] || exit 2
user=$2
shift 2
[[ ${1:-} == -- ]] && shift
# the in-kernel kill must never run for real: it would signal the caller's own processes
[[ ${1:-} == kill ]] && exit 0
if [[ ${1:-} == env && ${2:-} == -i ]]; then
    shift 2
    vars=()
    while [[ ${1:-} == *=* ]]; do
        case "$1" in
            PATH=*) vars+=("PATH=$root/bin:${1#PATH=}") ;;
            *) vars+=("$1") ;;
        esac
        shift
    done
    exec env -i "${vars[@]}" "SHIM_AS_USER=$user" "$@"
fi
SHIM_AS_USER=$user exec "$@"
EOF

    shim id <<'EOF'
if [[ -n ${SHIM_AS_USER:-} && ${1:-} == -un ]]; then echo "$SHIM_AS_USER"; exit 0; fi
real id "$@"
EOF

    shim bwrap <<'EOF'
flag bwrap || exit 1
log "bwrap $*"
rw_paths=()
ro_paths=()
vars=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --unshare-* | --die-with-parent | --new-session | --clearenv) shift ;;
        --tmpfs | --dev | --proc | --dir) shift 2 ;;
        --symlink | --chmod) shift 3 ;;
        --bind)
            rw_paths+=("$2")
            shift 3
            ;;
        --ro-bind)
            ro_paths+=("$2")
            shift 3
            ;;
        --setenv)
            case "$2" in
                PATH) vars+=("PATH=$root/bin:$3") ;;
                *) vars+=("$2=$3") ;;
            esac
            shift 3
            ;;
        --) shift; break ;;
        -*) shift ;;
        *) break ;;
    esac
done
# Probe call: /bin/true
if [[ ${1:-} == /bin/true ]]; then exit 0; fi
# Simulate bwrap mount namespace in touch/ls/sudo shims via SHIM_BWRAP_* env vars
rw_join=$(IFS=:; printf '%s' "${rw_paths[*]}")
ro_join=$(IFS=:; printf '%s' "${ro_paths[*]}")
exec env -i "${vars[@]}" "SHIM_AS_USER=bwrap" "SHIM_BWRAP=1" "SHIM_BWRAP_RW=$rw_join" "SHIM_BWRAP_RO=$ro_join" "$@"
EOF

    shim touch <<'EOF'
if [[ -z ${SHIM_AS_USER:-} ]]; then real touch "$@"; exit $?; fi
if [[ ${SHIM_BWRAP:-0} == 1 ]]; then
    args=()
    for a in "$@"; do [[ $a == -- ]] || args+=("$a"); done
    for f in "${args[@]}"; do
        d=$(dirname -- "$f")
        ok=0
        IFS=: read -r -a rws <<<"${SHIM_BWRAP_RW:-}"
        for p in "${rws[@]}"; do
            [[ -n $p && ( $d == "$p" || $d == "$p"/* ) ]] && ok=1
        done
        if [[ $ok -eq 0 ]]; then echo "touch: cannot touch '$f': Read-only file system" >&2; exit 1; fi
        real touch -- "$f"
    done
    exit 0
fi
deny() { [[ -s $root/deny.paths ]] && while IFS= read -r p; do [[ $1 == "$p"/* ]] && return 0; done <"$root/deny.paths"; return 1; }
args=()
for a in "$@"; do [[ $a == -- ]] || args+=("$a"); done
for f in "${args[@]}"; do
    d=$(dirname -- "$f")
    ok=0
    if deny "$f"; then echo "touch: cannot touch '$f': Permission denied" >&2; exit 1; fi
    [[ $(( 0$(stat -c %a -- "$d" 2>/dev/null || echo 0) & 2 )) -ne 0 ]] && ok=1
    [[ $d == "$root/home/$SHIM_AS_USER" || $d == "$root/home/$SHIM_AS_USER"/* ]] && ok=1
    while IFS= read -r o; do
        [[ -n $o && ( $d == "$o" || $d == "$o"/* ) ]] && ok=1
    done <"$root/owned.list"
    if [[ $ok -eq 0 ]]; then echo "touch: cannot touch '$f': Permission denied" >&2; exit 1; fi
    real touch -- "$f"
done
EOF

    shim ls <<'EOF'
if [[ -z ${SHIM_AS_USER:-} ]] || flag ls-readable; then real ls "$@"; exit $?; fi
d=${*: -1}
if [[ ${SHIM_BWRAP:-0} == 1 ]]; then
    ok=0
    IFS=: read -r -a rws <<<"${SHIM_BWRAP_RW:-}"
    for p in "${rws[@]}"; do
        [[ -n $p && ( $d == "$p" || $d == "$p"/* ) ]] && ok=1
    done
    IFS=: read -r -a ros <<<"${SHIM_BWRAP_RO:-}"
    for p in "${ros[@]}"; do
        [[ -n $p && ( $d == "$p" || $d == "$p"/* ) ]] && ok=1
    done
    if [[ $ok -eq 0 ]]; then echo "ls: cannot access '$d': No such file or directory" >&2; exit 2; fi
    real ls "$@"
    exit $?
fi
# a directory chown handed to the user is the user's, whatever its mode bits say (as for `touch`)
while IFS= read -r o; do
    [[ -n $o && $d == "$o" ]] && { real ls "$@"; exit $?; }
done <"$root/owned.list"
mode=$(stat -c %a -- "$d") || exit 2
if [[ $(( 0$mode & 5 )) -ne 5 ]]; then echo "ls: cannot open directory '$d': Permission denied" >&2; exit 2; fi
real ls "$@"
EOF
    unset -f shim
}
