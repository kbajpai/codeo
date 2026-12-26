#!/usr/bin/env bash
# Proves, against a real sshd, that the host service's key line serves only the holder of the key: an
# unprivileged sshd runs as the current user in a scratch directory, trusting one key (A) through the very
# line the service writes (`authorize` -> add_key_line in .devcontainer/codeo-serve.sh). Then
#   1. key A, `ping`           -> the service answers "serve: ok"
#   2. key A, a shell command  -> the forced command refuses it ("serve: refused:"), `id` never runs
#   3. key B (not authorized)  -> exit 255, "Permission denied"
#   4. no identity at all      -> exit 255, "Permission denied"
# Prints "skip: no sshd" and exits 0 when there is no sshd (on PATH or in the usual sbin directories) or no
# ssh and ssh-keygen. Never leaves sshd running: a trap kills it and removes the scratch directory.
#
#   bash tests/serve-sshd.test.sh
#
# Exits 0 and prints "all cases passed" when every assertion holds; prints one "FAIL <what>: <detail>" line
# per problem (and sshd's log when it would not start) and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
serve="$repo/.devcontainer/codeo-serve.sh"

sshd_bin=""
for dir in /usr/sbin /usr/local/sbin /opt/homebrew/sbin; do
    if [[ -x "$dir/sshd" ]]; then
        sshd_bin="$dir/sshd"
        break
    fi
done
if [[ -z "$sshd_bin" ]]; then sshd_bin=$(command -v sshd || true); fi
if [[ -z "$sshd_bin" ]]; then
    echo "skip: no sshd"
    exit 0
fi
if ! command -v ssh >/dev/null 2>&1 || ! command -v ssh-keygen >/dev/null 2>&1; then
    echo "skip: no ssh client"
    exit 0
fi

failures=0
fail() {
    printf 'FAIL %s: %s\n' "$1" "$2"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
sshd_pid=""
cleanup() {
    if [[ -n "$sshd_pid" ]]; then
        kill "$sshd_pid" 2>/dev/null || true
        wait "$sshd_pid" 2>/dev/null || true
    fi
    rm -rf "$scratch"
}
trap cleanup EXIT
trap 'exit 1' INT TERM

user=$(id -un)
mkdir -p "$scratch/home"
ssh-keygen -q -t ed25519 -N '' -f "$scratch/hostkey"
ssh-keygen -q -t ed25519 -N '' -f "$scratch/keyA"
ssh-keygen -q -t ed25519 -N '' -f "$scratch/keyB"

# The line is written by the service itself: `authorize` (cmd_authorize -> add_key_line) with a stub docker (the
# only thing it asks of docker is to be on the PATH), the scratch host key as the host's, a scratch ssh directory
# and serve home. Nothing here reproduces the line, so it cannot drift from what install and authorize write.
mkdir -p "$scratch/bin"
printf '#!/bin/sh\nexit 0\n' >"$scratch/bin/docker"
chmod +x "$scratch/bin/docker"
read -r key_type key_blob _ <"$scratch/keyA.pub"
if ! authorize_out=$(CODEO_SERVE_HOME="$scratch/home" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
    CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$scratch/bin:$PATH" \
    bash "$serve" authorize "$key_type" "$key_blob" sshdtest "$user" 2>&1); then
    echo "FAIL authorize wrote no key line: $authorize_out"
    exit 1
fi
if [[ ! -s "$scratch/ssh/authorized_keys" ]]; then
    echo "FAIL authorize wrote no key line: $authorize_out"
    exit 1
fi

# A free port: one nothing answers on (a refused connection), tried from a spread of candidates.
port_in_use() {
    (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null
}
port=""
tries=0
while ((tries < 50)); do
    candidate=$((20000 + RANDOM % 20000))
    if ! port_in_use "$candidate"; then
        port=$candidate
        break
    fi
    tries=$((tries + 1))
done
if [[ -z "$port" ]]; then
    echo "FAIL a free port: none found in 50 tries"
    exit 1
fi

cat >"$scratch/sshd_config" <<CFG
ListenAddress 127.0.0.1
HostKey $scratch/hostkey
AuthorizedKeysFile $scratch/ssh/authorized_keys
PasswordAuthentication no
PubkeyAuthentication yes
UsePAM no
StrictModes no
PidFile $scratch/sshd.pid
AllowUsers $user
CFG

# The forced command runs through the user's login shell (-c), so a nologin shell could not run it.
# -D keeps it in the foreground (so the shell can kill it), -e logs to stderr (the file).
"$sshd_bin" -D -e -f "$scratch/sshd_config" -p "$port" -h "$scratch/hostkey" >"$scratch/sshd.log" 2>&1 &
sshd_pid=$!

up=""
waited=0
while ((waited < 100)); do
    if ! kill -0 "$sshd_pid" 2>/dev/null; then break; fi
    if port_in_use "$port"; then
        up=1
        break
    fi
    sleep 0.1
    waited=$((waited + 1))
done
if [[ -z "$up" ]]; then
    echo "FAIL sshd did not come up on 127.0.0.1:$port; its log:"
    cat "$scratch/sshd.log"
    exit 1
fi

# call <args...>: run ssh against the scratch sshd with no agent and no user config; sets out (stdout and
# stderr together) and rc.
call() {
    rc=0
    out=$(SSH_AUTH_SOCK='' ssh -F /dev/null -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        -o LogLevel=ERROR -o ConnectTimeout=10 -p "$port" "$@" 2>&1 </dev/null) || rc=$?
}

# 1. the holder of key A is served: ping answers.
call -i "$scratch/keyA" -o IdentitiesOnly=yes "$user@127.0.0.1" ping
if [[ "$rc" != 0 || "$out" != *"serve: ok"* ]]; then
    fail "key A ping" "exit $rc, expected the service's \"serve: ok\"; output: $out; sshd log: $(<"$scratch/sshd.log")"
fi

# 2. key A is not a shell: the forced command refuses `id`, which never runs.
call -i "$scratch/keyA" -o IdentitiesOnly=yes "$user@127.0.0.1" id
if [[ "$out" == *"uid="* ]]; then
    fail "key A shell command" "id ran and printed a uid: $out"
elif [[ "$out" != *"serve: refused:"* ]]; then
    fail "key A shell command" "exit $rc, expected a \"serve: refused:\" line; output: $out"
fi

# 3. key B is not in authorized_keys: refused at authentication.
call -i "$scratch/keyB" -o IdentitiesOnly=yes -o PreferredAuthentications=publickey "$user@127.0.0.1" ping
if [[ "$rc" != 255 || "$out" != *"Permission denied"* ]]; then
    fail "key B refused" "exit $rc, expected 255 and \"Permission denied\"; output: $out"
fi

# 4. no identity at all (no -i, no agent, no config, no default key): refused at authentication.
call -o IdentityFile=none -o IdentitiesOnly=yes -o PreferredAuthentications=publickey "$user@127.0.0.1" ping
if [[ "$rc" != 255 || "$out" != *"Permission denied"* ]]; then
    fail "no key refused" "exit $rc, expected 255 and \"Permission denied\"; output: $out"
fi

if [[ "$failures" -gt 0 ]]; then
    exit 1
fi
echo "all cases passed"
