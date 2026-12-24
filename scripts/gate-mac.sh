#!/bin/sh
# The Mac side of `codeo gate`: runs on a Mac (or any machine ssh reaches), shipped there inside the tar stream
# gate.sh sends, together with repo.bundle (a complete git bundle of the trial merge, ref refs/codeo-gate/trial).
# It holds no credential and keeps no state: <dir> is a temporary directory the caller removes.
#
#   gate-mac.sh <dir> <sha>   makes <dir>/repo from <dir>/repo.bundle, checks out <sha> there and runs
#                             `bash tests/mac-check.sh`; its exit status is that script's, except 3, 124, 137 and 255
#
# Exit codes: the status of tests/mac-check.sh (1: a test failed; 1 too when the file is missing), with 3, 124,
# 137 and 255 (which the gatekeeper reads as "the machine cannot run it", "timed out", "timeout KILL" and
# "ssh failed") reported as 1, because a pull request's own script must not be able to raise them; 3 the machine itself cannot run it (no bash 4.3 or
# later, no git, no flock, a bad bundle or a wrong commit). Plain POSIX sh: the remote login shell may be zsh and `sh` is
# bash 3.2 on macOS; only tests/mac-check.sh needs bash 4.3 or later.
PATH=/opt/homebrew/bin:/usr/local/bin:$PATH
export PATH

if [ $# -ne 2 ]; then
    echo "gate-mac: usage: gate-mac.sh <dir> <sha>" >&2
    exit 3
fi
dir=$1
sha=$2
case $sha in
    '' | *[!0-9a-f]*)
        echo "gate-mac: not a commit id: $sha" >&2
        exit 3
        ;;
esac

if ! bash -c '[ "${BASH_VERSINFO[0]}" -gt 4 ] || { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]}" -ge 3 ]; }' > /dev/null 2>&1; then
    echo "gate-mac: bash 4.3 or later not found (try: brew install bash)" >&2
    exit 3
fi
if ! command -v git > /dev/null 2>&1; then
    echo "gate-mac: git not found" >&2
    exit 3
fi
if ! command -v flock > /dev/null 2>&1; then
    echo "gate-mac: flock not found (try: brew install flock)" >&2
    exit 3
fi

gpid=
trap '[ -z "$gpid" ] || { kill -TERM "$gpid" 2> /dev/null; wait "$gpid" 2> /dev/null; }; exit 143' HUP INT TERM

git init -q "$dir/repo" &
gpid=$!
wait "$gpid" || exit 3
gpid=
git -C "$dir/repo" fetch -q "$dir/repo.bundle" refs/codeo-gate/trial &
gpid=$!
wait "$gpid" || {
    echo "gate-mac: cannot read the bundle" >&2
    exit 3
}
gpid=
git -C "$dir/repo" checkout -q --detach FETCH_HEAD &
gpid=$!
wait "$gpid" || exit 3
gpid=
got=$(git -C "$dir/repo" rev-parse HEAD) || exit 3
if [ "$got" != "$sha" ]; then
    echo "gate-mac: the bundle holds $got, not $sha" >&2
    exit 3
fi

cd "$dir/repo" || exit 3
# A PR that deletes or renames tests/mac-check.sh is the PR's failure, not the machine's.
if [ ! -f tests/mac-check.sh ]; then
    echo "gate-mac: tests/mac-check.sh does not exist in the trial merge" >&2
    exit 1
fi
# tests/mac-check.sh runs as a job of its own process group (bash's job control works without a terminal,
# dash's does not), so that a TERM (the connection dropped, the run cancelled) ends all of its children, not
# just the shell — escalating to KILL after a short grace period if the script traps or ignores TERM.
exec bash -c 'set -m
bash tests/mac-check.sh &
pid=$!
grace=${CODEO_MAC_KILL_GRACE:-30}
case $grace in "" | *[!0-9]*) grace=30 ;; esac
trap '\''kill -TERM -- "-$pid" 2> /dev/null
i=0
while [ "$i" -lt "$grace" ]; do
    kill -0 -- "-$pid" 2> /dev/null || break
    rr=0
    read -r -t 0.1 _ <> <(:) 2> /dev/null || rr=$?
    [ "$rr" -gt 128 ] || sleep 0.1 2> /dev/null || sleep 1
    i=$((i + 1))
done
kill -KILL -- "-$pid" 2> /dev/null
wait "$pid" 2> /dev/null
exit 143'\'' HUP INT TERM
wait "$pid"
rc=$?
case $rc in 3 | 124 | 137 | 255) exit 1 ;; esac
exit "$rc"'
