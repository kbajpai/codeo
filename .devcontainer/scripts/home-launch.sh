#!/usr/bin/env bash
# codeo-template: 2
# The home container's client for the host service (codeo-serve.sh on the host). It asks the host over
# ssh to start or report an issue's dev container, with the key, known_hosts and client.conf that the
# host's `codeo-serve.sh install` put on the volume mounted at ~/.config/codeo-serve. It needs only ssh
# and bash, and runs no container-engine command. The request is checked here with the same rules as
# the service before any ssh call, and the remote command is only the fixed verb and the checked words.
set -euo pipefail
export LC_ALL=C

# help_text: print the help of the script on stdout.
help_text() {
    cat <<'HELP'
NAME
  home-launch.sh - ask the host service to start an issue's dev container

SYNOPSIS
  home-launch.sh start <N> <branch>
  home-launch.sh status <N>
  home-launch.sh ping

DESCRIPTION
  Send one request to the host service over ssh and pass its output through. <N> is a positive
  integer without a leading zero; <branch> starts with a letter or digit, holds only A-Z a-z 0-9 . _ / -
  and has no "..". An invalid word is refused here, with no ssh call. The connection settings are read
  from client.conf (user, host, port) in the serve directory, next to id_ed25519 and known_hosts; the
  host key must match known_hosts. When there is no serve directory, no client.conf or no key, or the
  host does not answer, the caller falls back to the manual way (exit status 3). A client.conf with an
  invalid user, host or port is refused (exit status 1), not a fallback.

OPTIONS
  -h, --help  print this help and exit

EXIT STATUS
  0  the service answered: serve: started (start), or a serve: line (status, ping)
  1  the request was refused here (a malformed client.conf included) or by the service, or the service
     failed; the reason is on stderr
  2  a usage error
  3  no service: nothing is configured, ssh is not installed, or the host did not answer

ENVIRONMENT
  CODEO_SERVE_DIR  the directory holding client.conf, id_ed25519 and known_hosts (default ~/.config/codeo-serve)

EXAMPLES
  home-launch.sh ping
  home-launch.sh start 42 feat/42-help
HELP
}

# usage: print the usage on stderr and exit 2.
usage() {
    {
        echo 'usage: home-launch.sh start <N> <branch> | status <N> | ping'
        echo "Try 'home-launch.sh --help' for more information."
    } >&2
    exit 2
}

# refuse <reason>: print the one refusal line on stderr and exit 1.
refuse() {
    echo "home-launch: refused: $1" >&2
    exit 1
}

# valid_number <N>, valid_branch <branch>: the service's rules. Keep in step with codeo-serve.sh.
valid_number() { [[ "$1" =~ ^[1-9][0-9]*$ ]]; }
valid_branch() { [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && "$1" != *..* ]]; }

# valid_name <word>: only A-Za-z0-9._- and no leading dash (a user or host name).
valid_name() { [[ "$1" =~ ^[A-Za-z0-9._][A-Za-z0-9._-]*$ ]]; }

# Arguments: help wins anywhere before a lone --.
for a in "$@"; do
    [[ "$a" == -- ]] && break
    if [[ "$a" == -h || "$a" == --help ]]; then
        help_text
        exit 0
    fi
done
if [[ "${1:-}" == -- ]]; then shift; fi

verb=${1:-}
case "$verb" in
    start)
        [[ $# -eq 3 ]] || usage
        valid_number "$2" || refuse "the issue number must be a positive integer"
        valid_branch "$3" || refuse "the branch name is not valid"
        words[0]=$verb words[1]=$2 words[2]=$3
        ;;
    status)
        [[ $# -eq 2 ]] || usage
        valid_number "$2" || refuse "the issue number must be a positive integer"
        words[0]=$verb words[1]=$2
        ;;
    ping)
        [[ $# -eq 1 ]] || usage
        words[0]=$verb
        ;;
    *) usage ;;
esac

dir=${CODEO_SERVE_DIR:-$HOME/.config/codeo-serve}
key="$dir/id_ed25519"
known="$dir/known_hosts"
conf="$dir/client.conf"
if [[ ! -d "$dir" || ! -f "$conf" || ! -f "$key" || ! -f "$known" ]]; then
    echo "home-launch: no host service configured" >&2
    exit 3
fi
if ! command -v ssh >/dev/null 2>&1; then
    echo "home-launch: ssh is not installed" >&2
    exit 3
fi

# client.conf is read with a line loop, never sourced.
user="" host="" port=""
while IFS='=' read -r k v || [[ -n "$k" ]]; do
    case "$k" in
        user) user=$v ;;
        host) host=$v ;;
        port) port=$v ;;
    esac
done <"$conf"
valid_name "$user" || refuse "client.conf has an invalid user"
valid_name "$host" || refuse "client.conf has an invalid host"
[[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] || refuse "client.conf has an invalid port"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
err="$tmp/err"
set +e
ssh -i "$key" -o BatchMode=yes -o IdentitiesOnly=yes -o ConnectTimeout=5 \
    -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$known" -p "$port" "$user@$host" \
    "${words[@]}" </dev/null 2>"$err" | tee "$tmp/out"
rc=${PIPESTATUS[0]}
set -e
out=$(cat "$tmp/out")
if ((rc == 255)); then
    grep -v '^[[:space:]]*$' "$err" | tail -n 1 >&2 || true
    echo "home-launch: the host service did not answer" >&2
    exit 3
fi
cat "$err" >&2
if ((rc != 0)); then exit 1; fi
if [[ "$verb" == start ]]; then
    grep -q '^serve: started ' <<<"$out" || { echo "home-launch: the host service did not report a start" >&2; exit 1; }
else
    grep -q '^serve: ' <<<"$out" || { echo "home-launch: the host service gave no answer" >&2; exit 1; }
fi
exit 0
