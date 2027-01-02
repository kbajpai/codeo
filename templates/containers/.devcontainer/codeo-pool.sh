#!/usr/bin/env bash
# codeo-template: 58
# The pool of hosts the home container can start an issue's dev container on. pool.conf in the serve home holds one
# "<name> <user> <address> <port>" line per host; `add` enrols a host over the engineer's own SSH login (the home
# container's public key is authorized there, the host's key is read from the host itself), `remove` takes it back, and
# `sync` writes the pool and the known_hosts it is checked against to the volume the home container mounts. Key
# material and host data reach docker only on stdin, to a constant script; nothing from pool.conf reaches a shell
# unquoted (each field is checked against a strict rule on every read).
#
#   codeo-pool.sh add <name> <user>@<address>[:<port>] [--caps <c1,c2,...>] [--priority <1-999>] [--max-containers <N>] [--max-load <D>] [--fallback|--active] | set <name|local> [--caps <c1,c2,...|none>] [--priority <1-999|default>] [--max-containers <0-999>] [--max-load <0|D>] [--fallback|--active] | remove <name> | hosts [--plain] | sync | holder [--kind] <N> | run [--project <cn>] [--runtime container|worktree] <host> shell|rm|open-path <N> [--force] | start [--project <cn>] [--runtime container|worktree] [--engine claude|agy] [--rebuild] [--allow-privileged] [--allow-branch-container] [--verbose] <host> <N> <branch> | pick [--host <name>] [--caps <c1,c2,...>] [--linux-worker] [--format name|target] [--all] [--no-probe] | list [--verbose]
set -euo pipefail
_pool_orig_locale=${LC_ALL:-${LC_CTYPE:-${LANG:-}}}
export LC_ALL=C

# die <message> [exit-code]: print the message as one line on stderr and exit (1 by default).
die() {
    echo "pool: $1" >&2
    exit "${2:-1}"
}

# usage: print the usage on stderr and exit 2.
usage() {
    {
        echo 'usage: codeo-pool.sh add <name> <user>@<address>[:<port>] [--caps <c1,c2,...>] [--priority <1-999>] [--max-containers <N>] [--max-load <D>] [--fallback|--active] | set <name|local> [--caps <c1,c2,...|none>] [--priority <1-999|default>] [--max-containers <0-999>] [--max-load <0|D>] [--fallback|--active] | remove <name> | hosts [--plain] | sync | holder [--kind] <N> | run [--project <cn>] [--runtime container|worktree] <host> shell|rm|open-path <N> [--force] | start [--project <cn>] [--runtime container|worktree] [--engine claude|agy] [--rebuild] [--allow-privileged] [--allow-branch-container] [--verbose] <host> <N> <branch> | pick [--host <name>] [--caps <c1,c2,...>] [--linux-worker] [--format name|target] [--all] [--no-probe] | list [--verbose]'
        echo "Try 'codeo-pool.sh --help' for more information."
    } >&2
    exit 2
}

# help_text: print the help of the script on stdout.
help_text() {
    cat <<'HELP'
NAME
  codeo-pool.sh - the pool of hosts that start an issue's dev container

SYNOPSIS
  codeo-pool.sh add <name> <user>@<address>[:<port>] [--caps <c1,c2,...>] [--priority <1-999>] [--max-containers <N>] [--max-load <D>] [--fallback|--active]
  codeo-pool.sh set <name|local> [--caps <c1,c2,...|none>] [--priority <1-999|default>] [--max-containers <0-999>] [--max-load <0|D>] [--fallback|--active]
  codeo-pool.sh remove <name>
  codeo-pool.sh hosts [--plain]
  codeo-pool.sh sync
  codeo-pool.sh holder <N>
  codeo-pool.sh run <host> shell|rm <N> [--force]
  codeo-pool.sh pick [--host <name>] [--caps <c1,c2,...>] [--linux-worker] [--format name|target] [--all] [--no-probe]
  codeo-pool.sh list [--verbose]

DESCRIPTION
  add, set and remove run only on the controller (the host where codeo serve install ran); hosts also runs
  on an unconfigured host.
  The pool is pool.conf in the serve home, one "<name> <user> <address> <port> [key=value ...]" line per host;
  blank lines and lines starting with # are ignored. <name> is a lowercase letter, then lowercase letters,
  digits and -, at most 24 characters; "local" is reserved for this machine. Optional scheduling keys are
  caps=<c1,c2>, priority=<1..999> (lower is preferred; workers default to 10, local defaults to 100 fallback
  when workers exist), role=<active|fallback>, max_containers=<1..999>, and max_load=<dec> (1-minute load per core).

  add      authorize the home container's key on the host over the engineer's own ssh login
           (BatchMode, so the login must work without a prompt), record the host and its host key,
           and sync. The host must have codeo installed and answer "codeo serve authorize".
  set      update scheduling options (caps, priority, max_containers, max_load, active/fallback role)
           on a pool worker or on "local" (in serve.conf), then sync.
  remove   remove the key from the host (a host that does not answer is a warning with the line to
           run there), drop the entry and its host key, and sync.
  hosts    probe every configured host in parallel using the codeo-serve key (bounded by
           CODEO_POOL_TIMEOUT and CODEO_POOL_CONNECT_TIMEOUT) and print an aligned status table
           with TIER and LOAD, "local" first; with --plain, print "<name> <user>@<address>:<port>"
           per host without probing.
  sync     write the pool and known_hosts to the volume @CODENAME@-serve-<owner>, which the home
           container mounts read-only. "codeo-serve.sh install" runs it last.
  holder   print "local", or the name of the pool host that holds issue <N>'s container: "local" with
           no pool or when this machine's docker lists it, else the host the tracking comment names (asked
           to confirm), else the one host that answers "codeo serve holds <N>". None or several is an error:
           exit 3 when every host answered and none holds it, 4 when none does and this machine's docker
           did not answer, 5 when a host did not answer and none of the others holds it.
  run      run "codeo shell|rm <N> [--force] --container" on a pool host over the engineer's own ssh login
           and exit with ssh's status (shell gets a terminal).
  pick     select the least-loaded healthy matching pool host by priority tier (preferring primary workers
           over local controller fallback unless --host local is passed), breaking equal-priority,
           equal-load-score ties via a persisted round-robin cursor (pool-pick.cursor in the serve home),
           and spilling over to local with a stderr notice when all matching primary workers are unreachable
           or over threshold. With --all, print all eligible healthy hosts in ranked order, one per line.
  list     query every worker in pool.conf for its caller-owned issue containers over the engineer's own ssh
           login (bounded by CODEO_POOL_TIMEOUT), printing "<host>\t<row>" lines on stdout; unreachable hosts
           are reported on stderr and cause exit 1 while still printing rows from responding hosts.

OPTIONS
  -h, --help  print this help and exit

EXIT STATUS
  0  done
  1  failed, with one pool: line on stderr; nothing was changed unless said
  3  holder only: every host answered and none holds the issue's container
  4  holder only: no host holds it and this machine's docker did not answer
  5  holder only: no host answered that it holds the container, but a host did not answer
  2  a usage error

ENVIRONMENT
  CODEO_SERVE_HOME  where serve.conf, pool.conf and the known_hosts files live (default $CODEO_HOME, else ~/@CODENAME@ when that already exists and is not a git checkout, else ${XDG_DATA_HOME:-~/.local/share}/@CODENAME@)
  CODEO_SSH_DIR     the directory of authorized_keys (default ~/.ssh), checked when verifying a legacy serve volume
  CODEO_HOME        the codeo home when CODEO_SERVE_HOME is not set
  Who the containers belong to is your GitHub login, as gh api user answers it; CODEO_OWNER is not read.
  CODEO_POOL_TIMEOUT seconds a pool host gets to answer holder, list or hosts probes before it is abandoned (a positive number of seconds; default 20, 0 and anything else is 20)
  CODEO_POOL_CONNECT_TIMEOUT  SSH connect timeout in seconds when probing pool hosts (positive integer; default 3, clamped to CODEO_POOL_TIMEOUT)
  CODEO_PROGRESS    0 suppresses the stderr spinner while hosts probes; 1 prints plain progress on non-TTY stderr
  NO_COLOR          when non-empty, disables ANSI colour and cursor escapes in the stderr spinner
  CODEO_TRACK       the codeo-track.sh holder reads the tracking comment with (default: the one beside this script)
  CODEO_REPO_URL    the repository whose issue comments holder reads (default https://github.com/@REPO_SLUG@.git)
  CODEO_POOL_HOLDER_KIND  set to 1 by codeo so holder prints "<host> worktree" for remote worktree holders

EXAMPLES
  codeo-pool.sh add b eng@192.0.2.10
  codeo-pool.sh add mac eng@mac.example:2222 --priority 10 --max-containers 4 --max-load 0.85
  codeo-pool.sh set local --fallback
  codeo-pool.sh remove b
HELP
}

# valid_pool_name <name>: a host's name in the pool. Keep in step with codeo-serve.sh.
valid_pool_name() {
    [[ "$1" =~ ^[a-z][a-z0-9-]{0,23}$ ]]
}

# valid_caps <csv>: comma-separated capability tags matching ^[a-z][a-z0-9_-]{0,23}$ with no duplicates.
valid_caps() {
    local csv=$1 rest tag seen=","
    [[ -n "$csv" && "$csv" != ,* && "$csv" != *, && "$csv" != *,,* ]] || return 1
    rest=$csv
    while :; do
        tag=${rest%%,*}
        [[ "$tag" =~ ^[a-z][a-z0-9_-]{0,23}$ ]] || return 1
        case "$seen" in *",$tag,"*) return 1 ;; esac
        seen="$seen$tag,"
        [[ "$rest" == *,* ]] || break
        rest=${rest#*,}
    done
    return 0
}

# valid_user, valid_address, valid_port: the rules for the other fields of a pool entry.
valid_user() { [[ "$1" =~ ^[A-Za-z_][A-Za-z0-9_.-]*$ ]]; }
# valid_login: the engineer's GitHub login as `authorize` takes it. Keep in step with codeo-serve.sh and the codeo
# dispatcher (serve_valid_login).
valid_login() { [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,38}$ ]]; }
valid_address() { [[ "$1" =~ ^[A-Za-z0-9._:-]+$ && "$1" != -* ]]; }
valid_port() { [[ "$1" =~ ^[1-9][0-9]{0,4}$ ]] && (($1 <= 65535)); }
valid_priority() { [[ "$1" =~ ^[1-9][0-9]{0,2}$ ]]; }
valid_sched_role() { [[ "$1" == active || "$1" == fallback ]]; }
valid_max_containers() { [[ "$1" =~ ^[1-9][0-9]{0,2}$ ]]; }
valid_max_load() {
    [[ "$1" =~ ^[0-9]+(\.[0-9]{1,2})?$ ]] || return 1
    LC_ALL=C awk -v x="$1" 'BEGIN { exit !(x > 0 && x <= 99.99) }' 2>/dev/null
}
valid_codename() { [[ "$1" =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ && ${#1} -ge 2 && ${#1} -le 30 ]]; }
valid_repo_slug() {
    local name=${1#*/}
    [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*/[A-Za-z0-9._-]+$ && "$1" != *TODO-set-me* ]] || return 1
    [[ "$name" != . && "$name" != .. && "$1" != *..* ]]
}
valid_base_branch() { [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && "$1" != *..* && "$1" != TODO-set-me ]]; }

# register_projects_on <user> <address> <port> <name>: register all known projects (from serve-projects.conf and
# projects.json) on a newly enrolled pool worker; non-fatal warning on stderr if any registration fails.
register_projects_on() {
    local u=$1 a=$2 p=$3 wname=$4 pf xbase pjson line cn repo base extra seen=" "
    pf="$(serve_home)/serve-projects.conf"
    if [[ -r "$pf" && -f "$pf" ]]; then
        while IFS= read -r line || [[ -n "$line" ]]; do
            line=${line//$'\r'/}
            [[ -n "${line//[[:space:]]/}" && "$line" != '#'* ]] || continue
            cn="" repo="" base="" extra=""
            read -r cn repo base extra <<<"$line" || true
            [[ -z "$extra" ]] && valid_codename "$cn" && valid_repo_slug "$repo" && valid_base_branch "$base" || continue
            [[ "$seen" != *" $cn "* ]] || continue
            seen="$seen$cn "
            remote "$u" "$a" "$p" "register $cn $repo $base" >/dev/null 2>&1 ||
                echo "pool: warning: could not register project $cn on $wname" >&2
        done <"$pf"
    fi
    xbase=${XDG_CONFIG_HOME:-}
    [[ "$xbase" == /* ]] || xbase="${HOME:-}/.config"
    pjson="$xbase/codeo/projects.json"
    if [[ -r "$pjson" && -f "$pjson" ]] && command -v jq >/dev/null 2>&1; then
        while IFS=$'\t' read -r cn repo base; do
            valid_codename "$cn" && valid_repo_slug "$repo" && valid_base_branch "$base" || continue
            [[ "$seen" != *" $cn "* ]] || continue
            seen="$seen$cn "
            remote "$u" "$a" "$p" "register $cn $repo $base" >/dev/null 2>&1 ||
                echo "pool: warning: could not register project $cn on $wname" >&2
        done < <(jq -r '(.projects // {}) | to_entries[] | [.key, .value.repo, (.value.baseBranch // "main")] | @tsv' "$pjson" 2>/dev/null || true)
    fi
}

# default_home, serve_home: where serve.conf and the pool files live. Keep in step with codeo-serve.sh.
default_home() {
    local xdg
    if [[ -n "${HOME:-}" && -d "$HOME/@CODENAME@" && ! -e "$HOME/@CODENAME@/.git" ]]; then
        printf '%s\n' "$HOME/@CODENAME@"
        return 0
    fi
    if [[ "${XDG_DATA_HOME:-}" == /* ]]; then
        xdg=$XDG_DATA_HOME
        while [[ "$xdg" == */ && "$xdg" != / ]]; do xdg=${xdg%/}; done
        printf '%s\n' "${xdg%/}/@CODENAME@"
        return 0
    fi
    printf '%s\n' "${HOME:-}/.local/share/@CODENAME@"
}
serve_home() {
    if [[ -n "${CODEO_SERVE_HOME:-}" ]]; then printf '%s\n' "$CODEO_SERVE_HOME"
    elif [[ -n "${CODEO_HOME:-}" ]]; then printf '%s\n' "$CODEO_HOME"
    else default_home
    fi
}

# conf_value <key>: the value of <key> in serve.conf read with a line loop (never sourced); empty when there is none.
# Keep in step with codeo-serve.sh.
conf_value() {
    local conf key value
    conf="$(serve_home)/serve.conf"
    [[ -r "$conf" && -f "$conf" ]] || return 0
    while IFS='=' read -r key value || [[ -n "$key" ]]; do
        if [[ "$key" == "$1" ]]; then
            printf '%s\n' "$value"
            return 0
        fi
    done <"$conf"
}

# owner_raw, owner_slug, init_names, choose_image: the owner, the volume @CODENAME@-serve-<owner> and the home image. Keep in
# step with codeo-serve.sh.
# caller_login: the login owner_raw has already read, so the commands ask gh once (set by a command's first
# `caller_login=$(owner_raw)`, never taken from the environment).
caller_login=''

# owner_raw: print who the caller is: the GitHub login that gh api user answers; die when it cannot say. CODEO_OWNER is
# not read, so no one can name another owner by setting it.
owner_raw() {
    local o=$caller_login
    if [[ -z "$o" ]]; then o=$(gh api user -q .login 2>/dev/null </dev/null) || o=''; fi
    o=${o//$'\r'/}
    [[ -n "$o" && "$o" != *[[:space:]]* && "$o" != *[[:cntrl:]]* ]] || die 'cannot tell who you are: gh could not answer. Sign in with gh auth login; on a macOS host reached over ssh the token must not sit in the locked login keychain (gh auth login --insecure-storage)'
    printf '%s\n' "$o"
}

owner_slug() {
    local lower s sum
    lower=$(printf '%s' "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]') || lower=''
    s=$(printf '%s' "$lower" | LC_ALL=C tr -cs '[:lower:][:digit:]' '-') || s=''
    s=${s#-}
    s=${s%-}
    [[ -n "$s" ]] || die "the login '$1' has no letters or digits to name a container with"
    if command -v sha256sum >/dev/null 2>&1; then
        sum=$(printf '%s' "$lower" | sha256sum) || sum=''
    elif command -v shasum >/dev/null 2>&1; then
        sum=$(printf '%s' "$lower" | shasum -a 256) || sum=''
    else
        sum=''
    fi
    sum=${sum%% *}
    [[ -n "$sum" ]] || die "need sha256sum or shasum to name a container for '$1'"
    s=${s:0:15}
    s=${s%-}
    printf '%s-%s\n' "$s" "${sum:0:8}"
}
legacy_owner_slug() {
    local s
    s=$(printf '%s' "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C tr -cs '[:lower:][:digit:]' '-') || s=''
    s=${s#-}
    s=${s%-}
    s=${s:0:24}
    s=${s%-}
    [[ -n "$s" ]] || return 1
    printf '%s\n' "$s"
}
serve_volume=""
legacy_serve_volume=""
serve_owner=""
home_image=""
legacy_slug_home_image=""
legacy_home_image="@CODENAME@-dev:@CODENAME@-home"
serve_util_image="ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd"
ssh_dir() { echo "${CODEO_SSH_DIR:-$HOME/.ssh}"; }
# serve_suffix <serve home>: empty for a standard default home ($HOME/@CODENAME@ or $HOME/.local/share/@CODENAME@), else
# "-" and the first 8 hex characters of the SHA-256 of the home's path, so installs with different homes keep separate
# volumes. The same text is in codeo-serve.sh, codeo-pool.sh and codeo-container.sh (the home container's mount): they must agree.
serve_suffix() {
    local sum home=$1
    # Trailing slashes name the same directory (a lone / stays).
    while [[ "$home" == ?*/ ]]; do home=${home%/}; done
    [[ "$home" != "$HOME/@CODENAME@" && "$home" != "$HOME/.local/share/@CODENAME@" ]] || return 0
    if command -v shasum >/dev/null 2>&1; then
        sum=$(printf '%s' "$home" | shasum -a 256) || sum=''
    elif command -v sha256sum >/dev/null 2>&1; then
        sum=$(printf '%s' "$home" | sha256sum) || sum=''
    else
        sum=''
    fi
    # Callers run this in a command substitution and must test its status: an empty hash would share one volume.
    [[ -n "$sum" ]] || { echo 'need shasum or sha256sum to name the volume' >&2; return 1; }
    printf -- '-%s' "${sum:0:8}"
}
init_names() {
    local slug lslug="" raw sfx
    raw=$(owner_raw) || exit 1
    serve_owner=$raw
    slug=$(owner_slug "$raw") || exit 1
    lslug=$(legacy_owner_slug "$raw" 2>/dev/null) || lslug=""
    sfx=$(serve_suffix "$(serve_home)") || exit 1
    serve_volume="@CODENAME@-serve-$slug$sfx"
    home_image="@CODENAME@-dev:@CODENAME@-$slug-home"
    if [[ -n "$lslug" && "$lslug" != "$slug" ]]; then
        legacy_serve_volume="@CODENAME@-serve-$lslug$sfx"
        legacy_slug_home_image="@CODENAME@-dev:@CODENAME@-$lslug-home"
    else
        legacy_serve_volume=""
        legacy_slug_home_image=""
    fi
}
choose_image() {
    docker image inspect "$home_image" >/dev/null 2>&1 && return 0
    if [[ -n "$legacy_slug_home_image" ]] && docker image inspect "$legacy_slug_home_image" >/dev/null 2>&1; then
        home_image=$legacy_slug_home_image
        return 0
    fi
    if docker image inspect "$legacy_home_image" >/dev/null 2>&1; then home_image=$legacy_home_image; return 0; fi
    return 1
}

# has_serve_key_line <key-type> <key-blob>: succeed when the caller's authorized_keys holds a codeo-serve forced
# command line for this serve home and public key.
has_serve_key_line() {
    local ktype=$1 kblob=$2 f line shome
    f="$(ssh_dir)/authorized_keys"
    [[ -r "$f" ]] || return 1
    shome=$(serve_home)
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" == *' codeo-serve' && "$line" == *"command=\"CODEO_SERVE_HOME=$shome "*' request"'* && "$line" == *" $ktype $kblob codeo-serve" ]]; then
            return 0
        fi
    done <"$f"
    return 1
}

# legacy_volume_owned <vol> [<expected_owner>]: verify a legacy unhashed serve volume exists, has no conflicting
# codeo.owner label or serve.conf owner, and holds a key present on our forced-command line in authorized_keys.
legacy_volume_owned() {
    local vol=$1 expected=${2:-$serve_owner} vowner="" recorded="" exp_lc="" rec_lc="" vo_lc="" out="" kt="" kb="" _rest=""
    [[ -n "$vol" ]] || return 1
    docker volume inspect "$vol" >/dev/null 2>&1 </dev/null || return 1
    if [[ -n "$expected" ]]; then
        exp_lc=$(printf '%s' "$expected" | LC_ALL=C tr '[:upper:]' '[:lower:]')
        recorded=$(conf_value owner)
        recorded=${recorded//$'\r'/}
        if [[ -n "$recorded" ]]; then
            rec_lc=$(printf '%s' "$recorded" | LC_ALL=C tr '[:upper:]' '[:lower:]')
            [[ "$rec_lc" == "$exp_lc" ]] || return 1
        fi
        vowner=$(docker volume inspect --format '{{index .Labels "codeo.owner"}}' "$vol" 2>/dev/null </dev/null) || vowner=""
        vowner=${vowner//$'\r'/}
        if [[ -n "$vowner" && "$vowner" != "<no value>" ]]; then
            vo_lc=$(printf '%s' "$vowner" | LC_ALL=C tr '[:upper:]' '[:lower:]')
            [[ "$vo_lc" == "$exp_lc" ]] || return 1
        fi
    fi
    out=$(docker run --rm -v "$vol":/d:ro --entrypoint cat "$serve_util_image" /d/id_ed25519.pub </dev/null 2>/dev/null) || out=""
    read -r kt kb _rest <<<"$out" || true
    if [[ ! "$kt" =~ ^[a-z0-9@.-]+$ || ! "$kb" =~ ^[A-Za-z0-9+/=]+$ ]]; then
        kt="" kb=""
        if choose_image; then
            out=$(docker run --rm -v "$vol":/d:ro --entrypoint ssh-keygen "$home_image" -y -f /d/id_ed25519 </dev/null 2>/dev/null) || out=""
            read -r kt kb _rest <<<"$out" || true
        fi
    fi
    [[ "$kt" =~ ^[a-z0-9@.-]+$ && "$kb" =~ ^[A-Za-z0-9+/=]+$ ]] || return 1
    has_serve_key_line "$kt" "$kb"
}

# choose_serve_volume [<owner>]: keep $serve_volume when it exists; else fall back to a verified legacy unhashed
# serve volume ($legacy_serve_volume).
choose_serve_volume() {
    local expected=${1:-$serve_owner}
    docker volume inspect "$serve_volume" >/dev/null 2>&1 </dev/null && return 0
    if [[ -n "$legacy_serve_volume" ]] && legacy_volume_owned "$legacy_serve_volume" "$expected"; then
        serve_volume=$legacy_serve_volume
        return 0
    fi
    return 1
}

# need_docker: set the volume and image names, or die when docker is missing.
need_docker() {
    command -v docker >/dev/null 2>&1 || die "docker is missing; install it first"
    init_names
}

# The fixed script that writes the pool to the volume. A constant: the pool and the host keys reach it only on stdin.
# stdin holds the number of pool.conf lines, those lines, and then known_hosts to the end. With no lines, no pool.conf is
# left on the volume (an empty one would turn the single-host path off). The files go to the owner of
# the volume's key (what install chowned it to: the image user's id); with no key, or an owner that is not digits, 1000.
# shellcheck disable=SC2016 # the dollar signs are for the container's shell
sync_script='set -e; umask 077; IFS= read -r n; rm -f /d/pool.conf
if [ "$n" -gt 0 ]; then : >/d/pool.conf; fi
while [ "$n" -gt 0 ]; do IFS= read -r l; printf "%s\n" "$l" >>/d/pool.conf; n=$((n - 1)); done
cat >/d/known_hosts
f=/d/known_hosts
if [ -f /d/pool.conf ]; then f="/d/pool.conf $f"; fi
chmod 600 $f
u=$(ls -ln /d/id_ed25519 2>/dev/null | awk "{print \$3}")
case "$u" in "" | *[!0-9]*) u=1000 ;; esac
chown "$u:$u" /d $f'

pool_conf() { echo "$(serve_home)/pool.conf"; }
pool_known_hosts() { echo "$(serve_home)/pool.known_hosts"; }
serve_known_hosts() { echo "$(serve_home)/serve.known_hosts"; }

# parse_pool_opts <rest-string>: parse optional space-separated key=value tokens after <port> into
# opt_caps, opt_prio, opt_role, opt_maxc, opt_maxl. Returns 1 on any unknown, duplicate, or invalid token.
opt_caps="" opt_prio="" opt_role="" opt_maxc="" opt_maxl="" opt_err=""
parse_pool_opts() {
    local rem=$1 seen=" " tok k v
    opt_caps="" opt_prio="" opt_role="" opt_maxc="" opt_maxl="" opt_err=""
    while [[ -n "${rem//[[:space:]]/}" ]]; do
        tok=""
        # shellcheck disable=SC2162 # backslashes are rejected below
        read tok rem <<<"$rem" || true
        [[ -n "$tok" ]] || break
        case "$tok" in
            *=*)
                k=${tok%%=*}
                v=${tok#*=}
                ;;
            *)
                opt_err="unexpected field '$tok'"
                return 1
                ;;
        esac
        case "$seen" in *" $k "*) opt_err="duplicate option '$k'"; return 1 ;; esac
        seen="$seen$k "
        case "$k" in
            caps)
                valid_caps "$v" || { opt_err="bad capabilities '$v'"; return 1; }
                opt_caps=$v
                ;;
            priority)
                valid_priority "$v" || { opt_err="bad priority '$v'"; return 1; }
                opt_prio=$v
                ;;
            role)
                valid_sched_role "$v" || { opt_err="bad role '$v'"; return 1; }
                opt_role=$v
                ;;
            max_containers)
                valid_max_containers "$v" || { opt_err="bad max_containers '$v'"; return 1; }
                opt_maxc=$v
                ;;
            max_load)
                valid_max_load "$v" || { opt_err="bad max_load '$v'"; return 1; }
                opt_maxl=$v
                ;;
            *)
                opt_err="unknown option '$k'"
                return 1
                ;;
        esac
    done
    return 0
}

# format_pool_opts <caps> <prio> <role> <maxc> <maxl>: print canonical space-separated optional tokens (empty when all unset).
format_pool_opts() {
    local out=""
    [[ -z "${1:-}" ]] || out="${out:+$out }caps=$1"
    [[ -z "${2:-}" ]] || out="${out:+$out }priority=$2"
    [[ -z "${3:-}" ]] || out="${out:+$out }role=$3"
    [[ -z "${4:-}" ]] || out="${out:+$out }max_containers=$4"
    [[ -z "${5:-}" ]] || out="${out:+$out }max_load=$5"
    printf '%s' "$out"
}

# effective_priority <name> <prio> <role> <has_workers>: print effective scheduling priority (lower = preferred).
# Workers default to 10; local defaults to 100 (fallback) when workers exist unless role=active or priority= is set.
effective_priority() {
    local hname=$1 prio=$2 srole=$3 has_w=$4
    if [[ -n "$prio" ]]; then
        printf '%s' "$((10#$prio))"
    elif [[ "$srole" == fallback ]]; then
        printf '100'
    elif [[ "$srole" == active ]]; then
        printf '10'
    elif [[ "$hname" == local && "$has_w" == 1 ]]; then
        printf '100'
    else
        printf '10'
    fi
}

# tier_label <name> <prio> <role> <has_workers>: compact TIER label for `codeo serve hosts`.
tier_label() {
    local hname=$1 prio=$2 srole=$3 has_w=$4
    if [[ "$srole" == fallback ]] || [[ "$hname" == local && "$has_w" == 1 && -z "$prio" && "$srole" != active ]]; then
        if [[ -n "$prio" && "$((10#$prio))" -ne 100 ]]; then
            printf 'fallback(p%s)' "$((10#$prio))"
        else
            printf 'fallback'
        fi
    elif [[ "$hname" == local && "$srole" == active && -z "$prio" ]]; then
        printf 'active'
    elif [[ "$hname" == local && "$has_w" == 0 && -z "$prio" ]]; then
        printf 'local'
    elif [[ -n "$prio" ]]; then
        printf 'p%s' "$((10#$prio))"
    else
        printf 'primary'
    fi
}

# pool_lines: print the entries of pool.conf ("<name> <user> <address> <port>[ key=value ...]"), each field checked, or die. Comments
# and blank lines are skipped; a name repeated or "local" is refused.
pool_lines() {
    local f line name user address port rest opts seen=" "
    f=$(pool_conf)
    [[ -f "$f" ]] || return 0
    while IFS= read -r line || [[ -n "$line" ]]; do
        line=${line//$'\r'/}
        [[ -n "${line//[[:space:]]/}" && "$line" != '#'* ]] || continue
        name="" user="" address="" port="" rest=""
        # shellcheck disable=SC2162 # a backslash in a line is data, and is refused below
        read name user address port rest <<<"$line" || true
        [[ -n "$port" ]] || die "pool.conf: a line does not have four fields: $line"
        valid_pool_name "$name" || die "pool.conf: bad name '$name'"
        [[ "$name" != local ]] || die "pool.conf: the name local is reserved for this machine"
        valid_user "$user" || die "pool.conf: bad user for $name"
        valid_address "$address" || die "pool.conf: bad address for $name"
        valid_port "$port" || die "pool.conf: bad port for $name"
        parse_pool_opts "$rest" || die "pool.conf: $name: $opt_err"
        case "$seen" in *" $name "*) die "pool.conf: the name $name is listed twice" ;; esac
        seen="$seen$name "
        opts=$(format_pool_opts "$opt_caps" "$opt_prio" "$opt_role" "$opt_maxc" "$opt_maxl")
        if [[ -n "$opts" ]]; then
            printf '%s %s %s %s %s\n' "$name" "$user" "$address" "$port" "$opts"
        else
            printf '%s %s %s %s\n' "$name" "$user" "$address" "$port"
        fi
    done <"$f"
}

# machine_role: print this host's role in a pool: unconfigured, controller or worker; always succeeds. Read from serve.conf
# alone (authorized_keys is never read here). First match wins: no serve.conf is unconfigured; role=controller or
# role=worker is that role (any other role= value is ignored); kind=installed or a serve.known_hosts file is a controller;
# name=local is a controller; any other name= is a worker; with no name, unconfigured. A trailing CR is dropped and the file
# is never rewritten. Keep in step with codeo-serve.sh (which also reads authorized_keys when there is no name).
machine_role() {
    local home conf key value role="" kind="" name=""
    home=$(serve_home)
    conf="$home/serve.conf"
    if [[ ! -r "$conf" || ! -f "$conf" ]]; then echo unconfigured; return 0; fi
    while IFS='=' read -r key value || [[ -n "$key" ]]; do
        value=${value//$'\r'/}
        key=${key//$'\r'/}
        case "$key" in
            role) if [[ -z "$role" && ( "$value" == controller || "$value" == worker ) ]]; then role=$value; fi ;;
            kind) [[ -n "$kind" ]] || kind=$value ;;
            name) [[ -n "$name" ]] || name=$value ;;
        esac
    done <"$conf"
    if [[ -n "$role" ]]; then echo "$role"
    elif [[ "$kind" == installed ]]; then echo controller
    elif [[ "$name" == local ]]; then echo controller
    elif [[ -n "$name" ]]; then echo worker
    elif [[ -e "$home/serve.known_hosts" ]]; then echo controller
    else echo unconfigured
    fi
}

# machine_name: print the name= of serve.conf (CR dropped), or unnamed when there is none.
machine_name() {
    local n
    n=$(conf_value name)
    n=${n//$'\r'/}
    printf '%s\n' "${n:-unnamed}"
}

# need_controller <verb>: die unless this host is the controller; hosts also passes on an unconfigured host.
need_controller() {
    local role
    role=$(machine_role)
    case "$role" in
        controller) return 0 ;;
        worker) die "this host is a worker ($(machine_name)): run codeo serve $1 on the controller" ;;
        *)
            [[ "$1" == hosts ]] && return 0
            die "this host is not a controller: run codeo serve install here first"
            ;;
    esac
}

# local_entry: print "<user> <port>" of this machine's service, or nothing unless this host is the controller.
local_entry() {
    local u p
    [[ $(machine_role) == controller ]] || return 0
    u=$(conf_value user)
    p=$(conf_value port)
    valid_user "$u" && valid_port "$p" || die "serve.conf has no usable user and port"
    printf '%s %s\n' "$u" "$p"
}

# spec_of <address> <port>: the host spec known_hosts uses for the host.
spec_of() {
    if [[ "$2" == 22 ]]; then printf '%s\n' "$1"; else printf '[%s]:%s\n' "$1" "$2"; fi
}

# need_local_key: a machine with serve.conf is a pool member named local, and the volume's known_hosts is rewritten
# from serve.known_hosts and pool.known_hosts: without the former every request to local fails host-key verification.
# An install made before the pool has serve.conf and no serve.known_hosts: refuse until `install` records the key.
need_local_key() {
    [[ -f "$(serve_home)/serve.conf" && ! -f "$(serve_known_hosts)" ]] || return 0
    die "this machine's host key is not recorded (no serve.known_hosts): run codeo serve install here once, then try again"
}

# cmd_sync: write the pool and known_hosts to the volume on stdin.
cmd_sync() {
    local entries lines="" count=0 line name user address port lu lp lcaps lprio lrole lmaxc lmaxl lopts kh hosts_text="" hk
    entries=$(pool_lines) || exit 1
    need_local_key
    need_docker
    lu=$(local_entry) || exit 1
    lcaps=$(conf_value capabilities); lcaps=${lcaps//$'\r'/}
    lprio=$(conf_value priority); lprio=${lprio//$'\r'/}
    lrole=$(conf_value controller_role); lrole=${lrole//$'\r'/}
    lmaxc=$(conf_value max_containers); lmaxc=${lmaxc//$'\r'/}
    lmaxl=$(conf_value max_load); lmaxl=${lmaxl//$'\r'/}
    [[ -z "$lcaps" ]] || valid_caps "$lcaps" || die "serve.conf has invalid capabilities '$lcaps'"
    [[ -z "$lprio" ]] || valid_priority "$lprio" || die "serve.conf has invalid priority '$lprio'"
    [[ -z "$lrole" ]] || valid_sched_role "$lrole" || die "serve.conf has invalid controller_role '$lrole'"
    [[ -z "$lmaxc" ]] || valid_max_containers "$lmaxc" || die "serve.conf has invalid max_containers '$lmaxc'"
    [[ -z "$lmaxl" ]] || valid_max_load "$lmaxl" || die "serve.conf has invalid max_load '$lmaxl'"
    # A pool of this machine alone is the single-host path: local is written only beside another host.
    if [[ -n "$lu" && -n "$entries" ]]; then
        lp=${lu#* }
        lu=${lu% *}
        lopts=$(format_pool_opts "$lcaps" "$lprio" "$lrole" "$lmaxc" "$lmaxl")
        if [[ -n "$lopts" ]]; then
            lines="local $lu host.docker.internal $lp $lopts"$'\n'
        else
            lines="local $lu host.docker.internal $lp"$'\n'
        fi
        count=1
    fi
    if [[ -n "$entries" ]]; then
        lines="$lines$entries"$'\n'
        count=$((count + $(printf '%s\n' "$entries" | wc -l)))
    fi
    for kh in "$(serve_known_hosts)" "$(pool_known_hosts)"; do
        [[ -f "$kh" ]] || continue
        while IFS= read -r hk || [[ -n "$hk" ]]; do
            [[ -n "$hk" ]] && hosts_text="$hosts_text$hk"$'\n'
        done <"$kh"
    done
    choose_serve_volume "$serve_owner" || true
    if ! {
        printf '%s\n' "$count"
        printf '%s' "$lines"
        printf '%s' "$hosts_text"
    } | docker run --rm -i -u 0 -v "$serve_volume":/d --entrypoint bash "$serve_util_image" -c "$sync_script" >/dev/null; then
        die "could not write the pool to the volume $serve_volume"
    fi
    # Keep already-synced secondary project serve volumes in step whenever workers are added or removed.
    local pf pline pcn prepo pbase pextra praw pslug plslug psfx pvol plegacy pdir
    pf="$(serve_home)/serve-projects.conf"
    if [[ -r "$pf" && -f "$pf" ]]; then
        praw=$(owner_raw) || praw=""
        pslug=""
        plslug=""
        if [[ -n "$praw" ]]; then
            pslug=$(owner_slug "$praw") || pslug=""
            plslug=$(legacy_owner_slug "$praw" 2>/dev/null) || plslug=""
        fi
        while IFS= read -r pline || [[ -n "$pline" ]]; do
            pline=${pline//$'\r'/}
            [[ -n "${pline//[[:space:]]/}" && "$pline" != '#'* ]] || continue
            pcn="" prepo="" pbase="" pextra=""
            read -r pcn prepo pbase pextra <<<"$pline" || true
            [[ -z "$pextra" ]] && valid_codename "$pcn" && valid_repo_slug "$prepo" && valid_base_branch "$pbase" && [[ "$pcn" != "@CODENAME@" ]] || continue
            [[ -n "$pslug" ]] || continue
            pdir=""
            if [[ -n "${HOME:-}" && -d "$HOME/$pcn" && ! -e "$HOME/$pcn/.git" ]]; then
                pdir="$HOME/$pcn"
            elif [[ -n "${XDG_DATA_HOME:-}" && "$XDG_DATA_HOME" == /* ]]; then
                pdir="${XDG_DATA_HOME%/}/$pcn"
            elif [[ -n "${HOME:-}" ]]; then
                pdir="$HOME/.local/share/$pcn"
            fi
            psfx=""
            if [[ -n "$pdir" && "$pdir" != "$HOME/$pcn" && "$pdir" != "$HOME/.local/share/$pcn" ]]; then
                psfx=$(serve_suffix "$pdir" 2>/dev/null) || continue
            fi
            pvol="$pcn-serve-$pslug$psfx"
            if ! docker volume inspect "$pvol" >/dev/null 2>&1 </dev/null; then
                plegacy=""
                if [[ -n "$plslug" && "$plslug" != "$pslug" ]]; then
                    plegacy="$pcn-serve-$plslug$psfx"
                fi
                if [[ -n "$plegacy" ]] && legacy_volume_owned "$plegacy" "$praw"; then
                    pvol=$plegacy
                else
                    continue
                fi
            fi
            {
                printf '%s\n' "$count"
                printf '%s' "$lines"
                printf '%s' "$hosts_text"
            } | docker run --rm -i -u 0 -v "$pvol":/d --entrypoint bash "$serve_util_image" -c "$sync_script" >/dev/null ||
                echo "pool: warning: could not update pool on volume $pvol" >&2
        done <"$pf"
    fi
}

# public_key: set pk_type and pk_blob from /d/id_ed25519.pub via the digest-pinned utility image (falling back to
# ssh-keygen -y in $home_image only for older volumes that predate id_ed25519.pub); the private key never leaves the volume.
pk_type="" pk_blob=""
public_key() {
    local out="" _rest
    choose_serve_volume "$serve_owner" || true
    out=$(docker run --rm -v "$serve_volume":/d:ro --entrypoint cat "$serve_util_image" /d/id_ed25519.pub </dev/null 2>/dev/null) || out=""
    read -r pk_type pk_blob _rest <<<"$out" || true
    if [[ ! "$pk_type" =~ ^[a-z0-9@.-]+$ || ! "$pk_blob" =~ ^[A-Za-z0-9+/=]+$ ]]; then
        pk_type="" pk_blob=""
        if choose_image; then
            out=$(docker run --rm -v "$serve_volume":/d:ro --entrypoint ssh-keygen "$home_image" -y -f /d/id_ed25519 </dev/null 2>/dev/null) ||
                die "cannot read the key on the volume $serve_volume; run codeo-serve.sh install first"
            read -r pk_type pk_blob _rest <<<"$out" || true
        else
            die "cannot read the key on the volume $serve_volume; run codeo-serve.sh install first"
        fi
    fi
    [[ "$pk_type" =~ ^[a-z0-9@.-]+$ && "$pk_blob" =~ ^[A-Za-z0-9+/=]+$ ]] || die "the volume's key is not a public key"
}

# worker_conf_path_snippet: bash 3.2 snippet (no single quotes) that reads the first path= line from the worker's
# serve.conf (found as serve_home finds it for @CODENAME@) into $p, clearing $p unless it passes the valid_conf_path
# rules. Keep in step with serve_home, valid_conf_path and upd_conf_read in codeo.
# shellcheck disable=SC2016 # variables expand in the worker's login shell
worker_conf_path_snippet='h=${CODEO_SERVE_HOME:-${CODEO_HOME:-}}; if [ -z "$h" ]; then h=${HOME:-}/@CODENAME@; if [ -z "${HOME:-}" ] || [ ! -d "$h" ] || [ -e "$h/.git" ]; then case ${XDG_DATA_HOME:-} in /*) h=$XDG_DATA_HOME ;; *) h=${HOME:-}/.local/share ;; esac; h=$h/@CODENAME@; fi; fi; p=; if [ -r "$h/serve.conf" ] && [ -f "$h/serve.conf" ]; then while IFS="=" read -r _k _v || [ -n "$_k" ]; do if [ "$_k" = path ]; then p=$_v; break; fi; done <"$h/serve.conf"; fi; case $p in /*) case $p in *[!A-Za-z0-9._/+:-]* | *::* | *:- | *:/ | *:-*) p= ;; esac ;; *) p= ;; esac'

# worker_cmd <path_or_empty> <extra_exports> <codeo_args>: print the bash -lc command string that runs `codeo <args>`
# on a pool worker using the unified lookup order: serve.conf path=, login PATH, then the install directories
# ($HOME/.local/bin, /opt/homebrew/bin, /usr/local/bin). When <path_or_empty> is empty, reads path= from the worker's
# serve.conf directly. A shell function or alias named codeo in the worker's login profile still wins; otherwise the
# resolved file runs with path= and the install directories ahead of login PATH so #!/usr/bin/env bash finds a new
# enough bash. No single quote may appear in any argument.
worker_cmd() {
    local wpath=$1 extra=$2 args=$3 prefix
    if [[ -n "$wpath" ]]; then
        prefix="p=$wpath"
    else
        prefix=$worker_conf_path_snippet
    fi
    # shellcheck disable=SC2016 # variables expand in the worker's login shell
    printf 'bash -lc '\''d=$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin; %s; case $(type -t codeo 2>/dev/null || true) in function|alias) PATH=${p:+$p:}$PATH:$d; export PATH; %scodeo %s ;; *) c=$(PATH=${p:+$p:}$PATH:$d; type -P codeo || true); PATH=${p:+$p:}$d:$PATH; export PATH; %s"${c:-codeo}" %s ;; esac'\''' \
        "$prefix" "$extra" "$args" "$extra" "$args"
}

# parse_worker_env <envout>: parse `codeo serve env` output into wenv_path and wenv_extra (`export ...; `), ignoring
# unknown or banner lines; return 1 when a path, docker_host or docker_config value fails validation.
wenv_path=""
wenv_extra=""
parse_worker_env() {
    local k v p="" dh="" dc=""
    wenv_path=""
    wenv_extra=""
    while IFS='=' read -r k v || [[ -n "$k" ]]; do
        v=${v//$'\r'/}
        [[ -n "$k" ]] || continue
        case "$k" in
            path)
                if [[ -z "$v" ]]; then p=""; continue; fi
                valid_conf_path "$v" || return 1
                p=$v
                ;;
            docker_host)
                if [[ -z "$v" ]]; then dh=""; continue; fi
                valid_conf_setting "$v" || return 1
                dh=$v
                ;;
            docker_config)
                if [[ -z "$v" ]]; then dc=""; continue; fi
                valid_conf_setting "$v" || return 1
                dc=$v
                ;;
        esac
    done <<<"$1"
    wenv_path=$p
    [[ -z "$dh" ]] || wenv_extra="${wenv_extra}export DOCKER_HOST=$dh; "
    [[ -z "$dc" ]] || wenv_extra="${wenv_extra}export DOCKER_CONFIG=$dc; "
    return 0
}

# remote <user> <address> <port> <words>: run `codeo serve <words>` on the host with the engineer's own login, no
# prompt, no agent/port forwarding, and a ten second limit. The words are validated by the caller.
remote() {
    local rcmd
    rcmd=$(worker_cmd "" "" "serve $4")
    if [[ "$3" == 22 ]]; then
        ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -- "$1@$2" "$rcmd" </dev/null
    else
        ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -p "$3" -- "$1@$2" "$rcmd" </dev/null
    fi
}

# restore_pool <snapshot dir> <pool.conf> <pool.known_hosts>: put the two files back as the snapshot held them (absent
# when it holds none) and remove the snapshot.
restore_pool() {
    if [[ -f "$1/conf" ]]; then cp -p "$1/conf" "$2"; else rm -f "$2"; fi
    if [[ -f "$1/known" ]]; then cp -p "$1/known" "$3"; else rm -f "$3"; fi
    rm -rf "$1"
}

# end_newline <file>: a file that does not end in a newline gets one, so the next line is not glued to its last.
end_newline() {
    [[ -s "$1" && -n "$(tail -c1 "$1")" ]] || return 0
    printf '\n' >>"$1"
}

# cmd_add <name> <user>@<address>[:<port>] [--caps <c1,c2,...>] [--priority <1-999>] [--max-containers <N>] [--max-load <D>] [--fallback|--active]
cmd_add() {
    need_controller add
    local name="" target="" caps="" prio="" srole="" maxc="" maxl="" user address port=22 rest entries answer line platform="" hk_type="" hk_blob="" authorized="" opts=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --caps)
                [[ $# -ge 2 && -z "$caps" ]] || usage
                caps=$2
                shift 2
                ;;
            --priority)
                [[ $# -ge 2 && -z "$prio" ]] || usage
                prio=$2
                shift 2
                ;;
            --max-containers)
                [[ $# -ge 2 && -z "$maxc" ]] || usage
                maxc=$2
                shift 2
                ;;
            --max-load)
                [[ $# -ge 2 && -z "$maxl" ]] || usage
                maxl=$2
                shift 2
                ;;
            --fallback)
                [[ -z "$srole" ]] || usage
                srole=fallback
                shift
                ;;
            --active)
                [[ -z "$srole" ]] || usage
                srole=active
                shift
                ;;
            -*) usage ;;
            *)
                if [[ -z "$name" ]]; then
                    name=$1
                elif [[ -z "$target" ]]; then
                    target=$1
                else
                    usage
                fi
                shift
                ;;
        esac
    done
    [[ -n "$name" && -n "$target" ]] || usage
    valid_pool_name "$name" || die "bad name: a lowercase letter, then lowercase letters, digits and -, at most 24 characters"
    [[ "$name" != local ]] || die "the name local is reserved for this machine"
    if [[ -n "$caps" ]]; then
        valid_caps "$caps" || die "bad capabilities '$caps': comma-separated tags matching ^[a-z][a-z0-9_-]{0,23}$ with no duplicates"
    fi
    if [[ -n "$prio" ]]; then
        valid_priority "$prio" || die "bad priority '$prio': integer 1-999 (lower is preferred)"
    fi
    if [[ -n "$maxc" ]]; then
        valid_max_containers "$maxc" || die "bad max-containers '$maxc': integer 1-999"
    fi
    if [[ -n "$maxl" ]]; then
        valid_max_load "$maxl" || die "bad max-load '$maxl': positive decimal up to 99.99 (e.g. 0.85)"
    fi
    [[ "$target" == *@* ]] || die "the host is <user>@<address>[:<port>]"
    user=${target%%@*}
    rest=${target#*@}
    valid_user "$user" || die "bad user"
    # A port follows the last colon of an address that has only one colon; an address with more is a bare IPv6 one.
    case "$rest" in
        *:*:*)
            [[ "$rest" =~ ^[0-9A-Fa-f:]+$ ]] || die "bad address"
            address=$rest
            ;;
        *:*)
            address=${rest%%:*}
            port=${rest#*:}
            ;;
        *) address=$rest ;;
    esac
    valid_address "$address" || die "bad address"
    valid_port "$port" || die "bad port"
    entries=$(pool_lines) || exit 1
    need_local_key
    local en ea ep _ecaps
    while read -r en _ ea ep _ecaps; do
        [[ "$en" != "$name" ]] || die "the name $name is already in the pool"
        [[ -z "$en" || "$(printf '%s' "$ea" | tr 'A-Z' 'a-z')" != "$(printf '%s' "$address" | tr 'A-Z' 'a-z')" || "$ep" != "$port" ]] || die "$address:$port is already in the pool as $en"
    done <<<"$entries"
    local login
    login=$(owner_raw) || exit 1
    valid_login "$login" || die "the login $login cannot be sent to a pool host: letters, digits, . _ and - only, starting with a letter or digit"
    need_docker
    public_key
    answer=$(remote "$user" "$address" "$port" "authorize $pk_type $pk_blob $name $login") ||
        die "could not authorize the key on $user@$address (the engineer's ssh login must work without a prompt, and codeo, updated with codeo update, must be installed there)"
    while IFS= read -r line; do
        case "$line" in
            'serve: platform '*) platform=${line#serve: platform } ;;
            'serve: hostkey '*)
                read -r hk_type hk_blob _rest <<<"${line#serve: hostkey }" || true
                ;;
            'serve: authorized '*) authorized=${line#serve: authorized } ;;
        esac
    done <<<"$answer"
    # The key is authorized on the host by now: a check that fails from here on leaves it there, so say how to take it off.
    local manual="the key stays authorized on $user@$address; remove it there with: codeo serve deauthorize $pk_type $pk_blob (run it through ssh on that host)"
    [[ "$platform" != wsl1 ]] || die "$address is WSL1, which is not supported ($manual)"
    case "$platform" in linux | macos | wsl2) ;; *) die "$address did not answer with a platform ($manual)" ;; esac
    [[ "$hk_type" =~ ^[a-z0-9@.-]+$ && "$hk_blob" =~ ^[A-Za-z0-9+/=]+$ ]] || die "$address did not answer with a host key ($manual)"
    [[ "$authorized" == "$name" ]] || die "$address did not confirm the name $name ($manual)"
    (umask 077 && mkdir -p "$(serve_home)" && chmod 700 "$(serve_home)")
    # Snapshot both files; any failure after the append (the sync, or an interrupt) puts them back byte for byte.
    local snap pc pk
    pc=$(pool_conf)
    pk=$(pool_known_hosts)
    snap=$(umask 077 && mktemp -d "$(serve_home)/.pool-snap.XXXXXX")
    [[ ! -f "$pc" ]] || cp -p "$pc" "$snap/conf"
    [[ ! -f "$pk" ]] || cp -p "$pk" "$snap/known"
    trap 'restore_pool "$snap" "$pc" "$pk"; exit 1' INT TERM HUP
    end_newline "$pc"
    end_newline "$pk"
    opts=$(format_pool_opts "$caps" "$prio" "$srole" "$maxc" "$maxl")
    (
        umask 077
        if [[ -n "$opts" ]]; then
            printf '%s %s %s %s %s\n' "$name" "$user" "$address" "$port" "$opts" >>"$pc"
        else
            printf '%s %s %s %s\n' "$name" "$user" "$address" "$port" >>"$pc"
        fi
        printf '%s %s %s\n' "$(spec_of "$address" "$port")" "$hk_type" "$hk_blob" >>"$pk"
        chmod 600 "$pc" "$pk" 2>/dev/null || true
    )
    if ! (cmd_sync); then
        restore_pool "$snap" "$pc" "$pk"
        echo "pool: $name was not added, but its key is already authorized on $user@$address; remove it there with: codeo serve deauthorize $pk_type $pk_blob (run it through ssh on that host)" >&2
        exit 1
    fi
    trap - INT TERM HUP
    rm -rf "$snap"
    register_projects_on "$user" "$address" "$port" "$name"
    if [[ -n "$caps" ]]; then
        echo "pool: added $name ($platform) [$caps]"
    else
        echo "pool: added $name ($platform)"
    fi
}

# set_serve_conf_keys <caps_set> <caps> <prio_set> <prio> <role_set> <role> <maxc_set> <maxc> <maxl_set> <maxl>:
# atomically update scheduling keys in serve.conf preserving all other keys and mode 0600.
set_serve_conf_keys() {
    local c_set=$1 c_val=$2 p_set=$3 p_val=$4 r_set=$5 r_val=$6 mc_set=$7 mc_val=$8 ml_set=$9 ml_val=${10}
    local conf tmp line k
    conf="$(serve_home)/serve.conf"
    [[ -r "$conf" && -f "$conf" ]] || die "serve.conf is missing; run codeo serve install first"
    tmp=$(umask 077 && mktemp "$conf.XXXXXX")
    while IFS= read -r line || [[ -n "$line" ]]; do
        k=${line%%=*}
        k=${k//$'\r'/}
        case "$k" in
            capabilities) [[ "$c_set" == 1 ]] && continue ;;
            priority) [[ "$p_set" == 1 ]] && continue ;;
            controller_role) [[ "$r_set" == 1 ]] && continue ;;
            max_containers) [[ "$mc_set" == 1 ]] && continue ;;
            max_load) [[ "$ml_set" == 1 ]] && continue ;;
        esac
        printf '%s\n' "$line" >>"$tmp"
    done <"$conf"
    [[ "$c_set" == 1 && -n "$c_val" ]] && printf 'capabilities=%s\n' "$c_val" >>"$tmp"
    [[ "$p_set" == 1 && -n "$p_val" ]] && printf 'priority=%s\n' "$p_val" >>"$tmp"
    [[ "$r_set" == 1 && -n "$r_val" ]] && printf 'controller_role=%s\n' "$r_val" >>"$tmp"
    [[ "$mc_set" == 1 && -n "$mc_val" ]] && printf 'max_containers=%s\n' "$mc_val" >>"$tmp"
    [[ "$ml_set" == 1 && -n "$ml_val" ]] && printf 'max_load=%s\n' "$ml_val" >>"$tmp"
    chmod 600 "$tmp" 2>/dev/null || true
    mv -f "$tmp" "$conf"
}

# cmd_set <name|local> [--caps <c1,c2,...|none>] [--priority <1-999|default>] [--max-containers <0-999>] [--max-load <0|D>] [--fallback|--active]
cmd_set() {
    need_controller set
    local target="" c_set=0 c_val="" p_set=0 p_val="" r_set=0 r_val="" mc_set=0 mc_val="" ml_set=0 ml_val=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --caps)
                [[ $# -ge 2 && "$c_set" == 0 ]] || usage
                c_set=1
                if [[ "$2" == none ]]; then c_val=""; else valid_caps "$2" || die "bad capabilities '$2'"; c_val=$2; fi
                shift 2
                ;;
            --priority)
                [[ $# -ge 2 && "$p_set" == 0 ]] || usage
                p_set=1
                if [[ "$2" == default ]]; then p_val=""; else valid_priority "$2" || die "bad priority '$2': integer 1-999 or default"; p_val=$2; fi
                shift 2
                ;;
            --max-containers)
                [[ $# -ge 2 && "$mc_set" == 0 ]] || usage
                mc_set=1
                if [[ "$2" == 0 || "$2" == none ]]; then mc_val=""; else valid_max_containers "$2" || die "bad max-containers '$2': integer 0-999 or none"; mc_val=$2; fi
                shift 2
                ;;
            --max-load)
                [[ $# -ge 2 && "$ml_set" == 0 ]] || usage
                ml_set=1
                if [[ "$2" == 0 || "$2" == 0.0 || "$2" == 0.00 || "$2" == none ]]; then ml_val=""; else valid_max_load "$2" || die "bad max-load '$2': 0, none, or positive decimal up to 99.99"; ml_val=$2; fi
                shift 2
                ;;
            --fallback)
                [[ "$r_set" == 0 ]] || usage
                r_set=1 r_val=fallback
                shift
                ;;
            --active)
                [[ "$r_set" == 0 ]] || usage
                r_set=1 r_val=active
                shift
                ;;
            -*) usage ;;
            *)
                [[ -z "$target" ]] || usage
                target=$1
                shift
                ;;
        esac
    done
    [[ -n "$target" ]] || usage
    ((c_set + p_set + r_set + mc_set + ml_set > 0)) || usage
    [[ "$target" == local ]] || valid_pool_name "$target" || die "bad host name '$target'"
    need_local_key
    if [[ "$target" == local ]]; then
        set_serve_conf_keys "$c_set" "$c_val" "$p_set" "$p_val" "$r_set" "$r_val" "$mc_set" "$mc_val" "$ml_set" "$ml_val"
        cmd_sync
        echo "pool: updated local"
        return 0
    fi
    local entries found=0 pc new line n u a p rest nc np nr nmc nml nopts
    entries=$(pool_lines) || exit 1
    while read -r n u a p rest; do
        [[ "$n" == "$target" ]] && { found=1; break; }
    done <<<"$entries"
    [[ "$found" == 1 ]] || die "$target is not in the pool"
    pc=$(pool_conf)
    new=$(umask 077 && mktemp "$pc.XXXXXX")
    while IFS= read -r line || [[ -n "$line" ]]; do
        line=${line//$'\r'/}
        if [[ -z "${line//[[:space:]]/}" || "$line" == '#'* ]]; then
            printf '%s\n' "$line" >>"$new"
            continue
        fi
        n="" u="" a="" p="" rest=""
        # shellcheck disable=SC2162
        read n u a p rest <<<"$line" || true
        if [[ "$n" == "$target" ]]; then
            parse_pool_opts "$rest" || die "pool.conf: $n: $opt_err"
            nc=$opt_caps np=$opt_prio nr=$opt_role nmc=$opt_maxc nml=$opt_maxl
            [[ "$c_set" == 1 ]] && nc=$c_val
            [[ "$p_set" == 1 ]] && np=$p_val
            [[ "$r_set" == 1 ]] && nr=$r_val
            [[ "$mc_set" == 1 ]] && nmc=$mc_val
            [[ "$ml_set" == 1 ]] && nml=$ml_val
            nopts=$(format_pool_opts "$nc" "$np" "$nr" "$nmc" "$nml")
            if [[ -n "$nopts" ]]; then
                printf '%s %s %s %s %s\n' "$n" "$u" "$a" "$p" "$nopts" >>"$new"
            else
                printf '%s %s %s %s\n' "$n" "$u" "$a" "$p" >>"$new"
            fi
        else
            printf '%s\n' "$line" >>"$new"
        fi
    done <"$pc"
    chmod 600 "$new" 2>/dev/null || true
    mv -f "$new" "$pc"
    cmd_sync
    echo "pool: updated $target"
}

# cmd_remove <name>
cmd_remove() {
    need_controller remove
    local name=$1 entries line n u a p="" found=0 spec new line2 f
    valid_pool_name "$name" || die "bad name"
    entries=$(pool_lines) || exit 1
    while read -r n u a p _caps; do
        [[ "$n" == "$name" ]] && { found=1; break; }
    done <<<"$entries"
    [[ "$found" == 1 ]] || die "$name is not in the pool"
    need_local_key
    need_docker
    public_key
    # Another entry on the same address and port still needs the shared key there and the host key here.
    local shared=0 n2 a2 p2 _c2
    while read -r n2 _ a2 p2 _c2; do
        [[ "$n2" != "$name" && "$a2" == "$a" && "$p2" == "$p" ]] && shared=1
    done <<<"$entries"
    if [[ "$shared" == 0 ]] && ! remote "$u" "$a" "$p" "deauthorize $pk_type $pk_blob" >/dev/null; then
        echo "pool: warning: $u@$a did not take the removal (it did not answer, or refused it); the entry is removed here, so run this there: codeo serve deauthorize $pk_type $pk_blob" >&2
    fi
    spec=$(spec_of "$a" "$p")
    new=$(umask 077 && mktemp "$(pool_conf).XXXXXX")
    while IFS= read -r line || [[ -n "$line" ]]; do
        line2=${line#"${line%%[![:space:]]*}"}
        line2=${line2%%[[:space:]]*}
        [[ "$line2" != "$name" ]] && printf '%s\n' "$line" >>"$new"
    done <"$(pool_conf)"
    chmod 600 "$new" 2>/dev/null || true
    mv -f "$new" "$(pool_conf)"
    f=$(pool_known_hosts)
    if [[ "$shared" == 0 && -f "$f" ]]; then
        new=$(umask 077 && mktemp "$f.XXXXXX")
        while IFS= read -r line || [[ -n "$line" ]]; do
            line2=${line%% *}
            [[ "$line2" != "$spec" ]] && printf '%s\n' "$line" >>"$new"
        done <"$f"
        chmod 600 "$new" 2>/dev/null || true
        mv -f "$new" "$f"
    fi
    cmd_sync
    echo "pool: removed $name"
}

# Progress spinner helpers for `hosts` probing (stderr only; bash 3.2 safe; matches lib/ui.sh).
pool_spin_pid=""
pool_spin_owner=""
pool_cursor_hidden=0
pool_cursor_owner=""
pool_tick=""
pool_fmt_secs() {
    local s=${1:-0}
    case "$s" in '' | *[!0-9]*) s=0 ;; esac
    s=$((10#$s))
    if ((s >= 60)); then
        printf '%dm %02ds' "$((s / 60))" "$((s % 60))"
    else
        printf '%ds' "$s"
    fi
}
pool_is_tty() { [[ -t 2 && "${CODEO_PROGRESS:-}" != 0 ]]; }
pool_use_color() { pool_is_tty && [[ -z "${NO_COLOR:-}" ]]; }
pool_is_utf8() {
    local term=${TERM:-}
    [[ -n "$term" && "$term" != dumb ]] || return 1
    case "$_pool_orig_locale" in
        *[Uu][Tt][Ff]-8* | *[Uu][Tt][Ff]8*) return 0 ;;
        *) return 1 ;;
    esac
}
pool_tick_init() {
    [[ -z "$pool_tick" ]] || return 0
    if command -v sleep >/dev/null 2>&1 && sleep 0.05 >/dev/null 2>&1; then
        pool_tick=0.12
    else
        pool_tick=1
    fi
}
pool_cursor_hide() {
    if pool_use_color && [[ "$pool_cursor_hidden" == 0 ]]; then
        printf '\033[?25l' >&2 2>/dev/null || true
        pool_cursor_hidden=1
        pool_cursor_owner=${BASH_SUBSHELL:-0}
    fi
}
pool_cursor_show() {
    if [[ "$pool_cursor_hidden" == 1 && "${BASH_SUBSHELL:-0}" == "${pool_cursor_owner:-0}" ]]; then
        pool_cursor_hidden=0
        pool_cursor_owner=""
        if pool_use_color; then
            printf '\033[?25h' >&2 2>/dev/null || true
        fi
    fi
}
pool_spin_stop() {
    if [[ -n "$pool_spin_pid" ]]; then
        [[ "${BASH_SUBSHELL:-0}" == "${pool_spin_owner:-0}" ]] || return 0
        local child
        kill -STOP "$pool_spin_pid" 2>/dev/null || true
        if command -v pgrep >/dev/null 2>&1; then
            for child in $(pgrep -P "$pool_spin_pid" 2>/dev/null || true); do
                kill -KILL "$child" 2>/dev/null || true
            done
        fi
        kill -KILL "$pool_spin_pid" 2>/dev/null || true
        wait "$pool_spin_pid" 2>/dev/null || true
        pool_spin_pid=""
        pool_spin_owner=""
        if pool_is_tty; then
            if pool_use_color; then
                pool_cursor_show
                printf '\r\033[K' >&2 2>/dev/null || true
            else
                printf '\r%*s\r' 80 '' >&2 2>/dev/null || true
            fi
        fi
    fi
    pool_cursor_show
}
pool_spin_start() {
    local label=$1 tick use_utf8=0 use_color=0
    if [[ -n "$pool_spin_pid" && "${BASH_SUBSHELL:-0}" != "${pool_spin_owner:-0}" ]]; then
        return 0
    fi
    pool_spin_stop
    [[ "${CODEO_PROGRESS:-}" != 0 ]] || return 0
    if ! pool_is_tty; then
        if [[ "${CODEO_PROGRESS:-}" == 1 ]]; then
            printf '  %s\n' "$label" >&2 2>/dev/null || true
        fi
        return 0
    fi
    pool_tick_init
    tick=$pool_tick
    pool_is_utf8 && use_utf8=1
    pool_use_color && use_color=1
    pool_cursor_hide
    (
        sp=""
        trap '[ -z "$sp" ] || kill "$sp" 2>/dev/null || true; exit 0' INT TERM HUP
        local i=0 start_s=$SECONDS elapsed ef f rr
        while :; do
            elapsed=$((SECONDS - start_s))
            ef=$(pool_fmt_secs "$elapsed")
            if [[ "$use_utf8" == 1 ]]; then
                case $((i % 4)) in
                    0) f='◰' ;;
                    1) f='◳' ;;
                    2) f='◲' ;;
                    *) f='◱' ;;
                esac
            else
                case $((i % 4)) in
                    0) f='-' ;;
                    1) f='\' ;;
                    2) f='|' ;;
                    *) f='/' ;;
                esac
            fi
            if [[ "$use_color" == 1 ]]; then
                printf '\r  \033[36m%s\033[0m %s (%s)\033[K' "$f" "$label" "$ef" >&2 2>/dev/null || exit 0
            else
                printf '\r  %s %-58s (%s)   ' "$f" "$label" "$ef" >&2 2>/dev/null || exit 0
            fi
            rr=0
            if [[ ${BASH_VERSINFO[0]:-0} -ge 4 ]]; then
                read -r -t "$tick" _ 2>/dev/null <> <(:) || rr=$?
            fi
            if ((rr <= 128)); then
                command -v sleep >/dev/null 2>&1 || exit 0
                sleep "$tick" &
                sp=$!
                wait "$sp" || exit 0
                sp=""
            fi
            i=$((i + 1))
        done
    ) </dev/null &
    pool_spin_pid=$!
    pool_spin_owner=${BASH_SUBSHELL:-0}
}

# The fixed script run inside the controller's home image (with the serve volume mounted read-only at /d) to
# probe every configured host in parallel using the codeo-serve key. Stdin holds line 1 = "<timeout> <connect_timeout>",
# followed by "<name> <user> <address> <port>" lines. Emits "PROBE_ERR <reason>" when the key or known_hosts
# is absent, else "<name>\t<status>\t<docker>\t<containers>\t<platform>\t<codeo>\t<running_raw>\t<cores>\t<load1>\t<load_norm>" lines in input order.
# shellcheck disable=SC2016 # the dollar signs are for the container's shell
probe_script='set -u
export LC_ALL=C
if [ ! -r /d/id_ed25519 ] || [ ! -s /d/id_ed25519 ]; then printf "PROBE_ERR key missing or unreadable on serve volume\n"; exit 0; fi
if [ ! -r /d/known_hosts ] || [ ! -s /d/known_hosts ]; then printf "PROBE_ERR known_hosts missing or unreadable on serve volume\n"; exit 0; fi
IFS= read -r tmo_line || exit 0
tmo=${tmo_line%% *}
ctmo=${tmo_line#* }
[ "$ctmo" != "$tmo_line" ] || ctmo=3
case "$tmo" in "" | *[!0-9]* | 0) tmo=20 ;; esac
case "$ctmo" in "" | *[!0-9]* | 0) ctmo=3 ;; esac
if [ "$ctmo" -gt "$tmo" ]; then ctmo=$tmo; fi
td=$(mktemp -d) || { printf "PROBE_ERR cannot create temporary directory\n"; exit 0; }
trap "rm -rf \"$td\"" EXIT
tbin=""
if command -v timeout >/dev/null 2>&1; then tbin=timeout; elif command -v gtimeout >/dev/null 2>&1; then tbin=gtimeout; fi
run_ssh() {
    local u=$1 a=$2 p=$3 req=$4 outf=$5 errf=$6 rc=0 pid wd fired=""
    if [ -n "$tbin" ]; then
        if [ "$p" = 22 ]; then
            "$tbin" -k 2 "$tmo" ssh -F /dev/null -i /d/id_ed25519 -o UserKnownHostsFile=/d/known_hosts -o StrictHostKeyChecking=yes -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout="$ctmo" -o ConnectionAttempts=1 -o ForwardAgent=no -o ClearAllForwardings=yes -- "$u@$a" "$req" </dev/null >"$outf" 2>"$errf" || rc=$?
        else
            "$tbin" -k 2 "$tmo" ssh -F /dev/null -i /d/id_ed25519 -o UserKnownHostsFile=/d/known_hosts -o StrictHostKeyChecking=yes -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout="$ctmo" -o ConnectionAttempts=1 -o ForwardAgent=no -o ClearAllForwardings=yes -p "$p" -- "$u@$a" "$req" </dev/null >"$outf" 2>"$errf" || rc=$?
        fi
        return "$rc"
    fi
    if [ "$p" = 22 ]; then
        ssh -F /dev/null -i /d/id_ed25519 -o UserKnownHostsFile=/d/known_hosts -o StrictHostKeyChecking=yes -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout="$ctmo" -o ConnectionAttempts=1 -o ForwardAgent=no -o ClearAllForwardings=yes -- "$u@$a" "$req" </dev/null >"$outf" 2>"$errf" &
    else
        ssh -F /dev/null -i /d/id_ed25519 -o UserKnownHostsFile=/d/known_hosts -o StrictHostKeyChecking=yes -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout="$ctmo" -o ConnectionAttempts=1 -o ForwardAgent=no -o ClearAllForwardings=yes -p "$p" -- "$u@$a" "$req" </dev/null >"$outf" 2>"$errf" &
    fi
    pid=$!
    exec 9< <(bash -c '\''sleep "$1" & sp=$!; trap "kill \$sp 2>/dev/null; exit 1" TERM; echo "$$"; wait "$sp" || exit 1; echo fired; kill "$2" 2>/dev/null; exit 0'\'' watchdog "$tmo" "$pid" 2>/dev/null)
    read -r wd <&9 || true
    wait "$pid" 2>/dev/null || rc=$?
    [ -z "$wd" ] || kill "$wd" 2>/dev/null || true
    read -r fired <&9 || true
    exec 9<&-
    if [ "$fired" = fired ]; then return 124; fi
    return "$rc"
}
clean_field() {
    printf "%s" "$1" | tr -d "\r\n\t" | LC_ALL=C tr -d "[:cntrl:]"
}
classify_err() {
    local rc=$1 errf=$2 low=""
    if [ "$rc" -eq 124 ] || [ "$rc" -eq 137 ]; then
        printf "timeout\n"
        return 0
    fi
    if [ "$rc" -eq 2 ]; then
        printf "refused\n"
        return 0
    fi
    if [ -r "$errf" ]; then
        low=$(tr "[:upper:]" "[:lower:]" <"$errf" 2>/dev/null || true)
    fi
    case "$low" in
        *"timed out"*) printf "timeout\n" ;;
        *"permission denied"* | *"host key verification failed"* | *"serve: refused:"*) printf "refused\n" ;;
        *) printf "down\n" ;;
    esac
}
cr=$(printf "\r")
probe_one() {
    local idx=$1 name=$2 u=$3 a=$4 p=$5
    local outf="$td/$idx.out" errf="$td/$idx.err" rc=0 first="" k="" v=""
    local st="down" dck="-" run="-" stp="-" cont="-" plat="-" ver="-" cores="-" l1="-" lnorm="-"
    run_ssh "$u" "$a" "$p" info "$outf" "$errf" || rc=$?
    IFS= read -r first <"$outf" 2>/dev/null || first=""
    first=${first%"$cr"}
    if [ "$rc" -eq 0 ] && [ "$first" = "serve: info" ]; then
        st=up
        while IFS="=" read -r k v || [ -n "$k" ]; do
            v=$(clean_field "$v")
            case "$k" in
                docker) [ -n "$v" ] && dck=$v ;;
                running) [ -n "$v" ] && run=$v ;;
                stopped) [ -n "$v" ] && stp=$v ;;
                platform) [ -n "$v" ] && plat=$v ;;
                codeo) [ -n "$v" ] && ver=$v ;;
                cores) [ -n "$v" ] && cores=$v ;;
                load1) [ -n "$v" ] && l1=$v ;;
                load_norm) [ -n "$v" ] && lnorm=$v ;;
            esac
        done <"$outf"
        if [ "$dck" = ok ]; then
            case "$run:$stp" in
                *[!0-9:]*) cont="-" ;;
                0:0) cont="0" ;;
                0:*) cont="$stp stopped" ;;
                *:0) cont="$run running" ;;
                *) cont="$run running, $stp stopped" ;;
            esac
        fi
    elif [ "$rc" -eq 2 ] && grep -q "unknown request" "$errf" 2>/dev/null; then
        rc=0
        run_ssh "$u" "$a" "$p" ping "$outf" "$errf" || rc=$?
        IFS= read -r first <"$outf" 2>/dev/null || first=""
        first=${first%"$cr"}
        if [ "$rc" -eq 0 ] && [ "$first" = "serve: ok" ]; then
            st=up
        else
            st=$(classify_err "$rc" "$errf")
        fi
    else
        st=$(classify_err "$rc" "$errf")
    fi
    printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n" "$name" "$st" "$dck" "$cont" "$plat" "$ver" "$run" "$cores" "$l1" "$lnorm" >"$td/$idx.row"
}
n=0
pids=""
while read -r name u a p; do
    [ -n "$name" ] || continue
    n=$((n + 1))
    probe_one "$n" "$name" "$u" "$a" "$p" </dev/null &
    pids="$pids $!"
done
for pid in $pids; do wait "$pid" 2>/dev/null || true; done
i=1
while [ "$i" -le "$n" ]; do
    if [ -f "$td/$i.row" ]; then cat "$td/$i.row"; fi
    i=$((i + 1))
done'

# format_hosts_table: read tab-separated 10-column rows on stdin and print an aligned table in the style of codeo ls.
format_hosts_table() {
    awk -F'\t' '
        {
            nrows++
            for (c = 1; c <= 10; c++) {
                val = (c <= NF && $c != "" ? $c : "-")
                cell[nrows, c] = val
                if (length(val) > w[c]) w[c] = length(val)
            }
        }
        END {
            for (r = 1; r <= nrows; r++) {
                line = ""
                for (c = 1; c <= 10; c++) {
                    if (c < 10) {
                        line = line sprintf("%-*s  ", w[c], cell[r, c])
                    } else {
                        line = line cell[r, c]
                    }
                }
                print line
            }
        }
    '
}

# print_unprobed_hosts <host_rows_tsv> <reason>: print every configured host as unprobed and explain why on stderr.
print_unprobed_hosts() {
    local host_rows=$1 reason=$2 name target role tier
    {
        printf 'HOST\tTARGET\tROLE\tTIER\tSTATUS\tDOCKER\tCONTAINERS\tLOAD\tPLATFORM\tCODEO\n'
        while IFS=$'\t' read -r name target role tier; do
            [[ -n "$name" ]] || continue
            printf '%s\t%s\t%s\t%s\tunprobed\t-\t-\t-\t-\t-\n' "$name" "$target" "$role" "$tier"
        done <<<"$host_rows"
    } | format_hosts_table
    echo "pool: could not probe hosts: $reason" >&2
}

# probe_ready_check: set serve_volume and home_image and return 0 when live probing via the serve key is possible;
# otherwise set probe_ready_reason and return 1. Never calls gh.
probe_ready_reason=""
probe_ready_check() {
    local lu=$1 owner="" slug="" sfx="" lslug=""
    probe_ready_reason=""
    if [[ -z "$lu" ]]; then
        probe_ready_reason="host is not configured (no serve.conf)"
        return 1
    fi
    owner=$(conf_value owner)
    owner=${owner//$'\r'/}
    if [[ -z "$owner" || "$owner" == *[[:space:]]* || "$owner" == *[[:cntrl:]]* ]]; then
        probe_ready_reason="no usable owner recorded in serve.conf"
        return 1
    fi
    if ! command -v docker >/dev/null 2>&1; then
        probe_ready_reason="docker is not installed"
        return 1
    fi
    if ! docker info >/dev/null 2>&1 </dev/null; then
        probe_ready_reason="docker is not available"
        return 1
    fi
    slug=$(owner_slug "$owner" 2>/dev/null) || slug=""
    if [[ -z "$slug" ]]; then
        probe_ready_reason="owner '$owner' in serve.conf is not usable"
        return 1
    fi
    if ! sfx=$(serve_suffix "$(serve_home)" 2>/dev/null); then
        probe_ready_reason="cannot name serve volume (shasum/sha256sum missing)"
        return 1
    fi
    serve_owner=$owner
    lslug=$(legacy_owner_slug "$owner" 2>/dev/null) || lslug=""
    serve_volume="@CODENAME@-serve-$slug$sfx"
    home_image="@CODENAME@-dev:@CODENAME@-$slug-home"
    if [[ -n "$lslug" && "$lslug" != "$slug" ]]; then
        legacy_serve_volume="@CODENAME@-serve-$lslug$sfx"
        legacy_slug_home_image="@CODENAME@-dev:@CODENAME@-$lslug-home"
    else
        legacy_serve_volume=""
        legacy_slug_home_image=""
    fi
    if ! choose_serve_volume "$owner"; then
        probe_ready_reason="serve volume $serve_volume is missing"
        return 1
    fi
    if ! choose_image; then
        probe_ready_reason="home image $home_image is missing"
        return 1
    fi
    return 0
}

# run_probe_batch <probe_in>: run probe_script via docker on the given "<name> <user> <addr> <port>" lines.
run_probe_batch() {
    local pin=$1 tmo ctmo
    tmo=$(pool_timeout)
    ctmo=$(pool_connect_timeout)
    {
        printf '%s %s\n' "$tmo" "$ctmo"
        printf '%s' "$pin"
    } | docker run --rm -i --label codeo.owner= -v "$serve_volume":/d:ro --add-host=host.docker.internal:host-gateway \
        --entrypoint bash "$home_image" -c "$probe_script" 2>/dev/null
}

# cmd_hosts [--plain]: print aligned status table of pool hosts (local first), or plain lines with --plain.
# Refused on a worker; prints nothing on an unconfigured host with no entries; never calls gh; never mutates the pool.
cmd_hosts() {
    local plain=0
    if [[ $# -eq 1 ]]; then
        [[ "$1" == --plain ]] || usage
        plain=1
    elif [[ $# -gt 1 ]]; then
        usage
    fi
    need_controller hosts
    local entries lu lcaps lprio lrole lmaxc lmaxl has_workers=0 n u a p rest meta
    entries=$(pool_lines) || exit 1
    [[ -z "$entries" ]] || has_workers=1
    lu=$(local_entry) || exit 1
    lcaps=$(conf_value capabilities); lcaps=${lcaps//$'\r'/}
    lprio=$(conf_value priority); lprio=${lprio//$'\r'/}
    lrole=$(conf_value controller_role); lrole=${lrole//$'\r'/}
    lmaxc=$(conf_value max_containers); lmaxc=${lmaxc//$'\r'/}
    lmaxl=$(conf_value max_load); lmaxl=${lmaxl//$'\r'/}
    [[ -z "$lcaps" ]] || valid_caps "$lcaps" || die "serve.conf has invalid capabilities '$lcaps'"
    [[ -z "$lprio" ]] || valid_priority "$lprio" || die "serve.conf has invalid priority '$lprio'"
    [[ -z "$lrole" ]] || valid_sched_role "$lrole" || die "serve.conf has invalid controller_role '$lrole'"
    [[ -z "$lmaxc" ]] || valid_max_containers "$lmaxc" || die "serve.conf has invalid max_containers '$lmaxc'"
    [[ -z "$lmaxl" ]] || valid_max_load "$lmaxl" || die "serve.conf has invalid max_load '$lmaxl'"
    if ((plain == 1)); then
        if [[ -n "$lu" ]]; then
            meta=$(format_pool_opts "" "$lprio" "$lrole" "$lmaxc" "$lmaxl")
            printf 'local %s@host.docker.internal:%s%s%s\n' "${lu% *}" "${lu#* }" "${lcaps:+ [$lcaps]}" "${meta:+ $meta}"
        fi
        while read -r n u a p rest; do
            [[ -z "$n" ]] && continue
            parse_pool_opts "$rest" || die "pool.conf: $n: $opt_err"
            meta=$(format_pool_opts "" "$opt_prio" "$opt_role" "$opt_maxc" "$opt_maxl")
            printf '%s %s@%s:%s%s%s\n' "$n" "$u" "$a" "$p" "${opt_caps:+ [$opt_caps]}" "${meta:+ $meta}"
        done <<<"$entries"
        return 0
    fi
    local host_rows="" probe_in="" host_count=0 tlabel
    if [[ -n "$lu" ]]; then
        tlabel=$(tier_label local "$lprio" "$lrole" "$has_workers")
        host_rows="local"$'\t'"${lu% *}@host.docker.internal:${lu#* }"$'\t'"controller"$'\t'"$tlabel"$'\n'
        probe_in="local ${lu% *} host.docker.internal ${lu#* }"$'\n'
        host_count=1
    fi
    while read -r n u a p rest; do
        [[ -n "$n" ]] || continue
        parse_pool_opts "$rest" || die "pool.conf: $n: $opt_err"
        tlabel=$(tier_label "$n" "$opt_prio" "$opt_role" "$has_workers")
        host_rows="$host_rows$n"$'\t'"$u@$a:$p"$'\t'"worker"$'\t'"$tlabel"$'\n'
        probe_in="$probe_in$n $u $a $p"$'\n'
        host_count=$((host_count + 1))
    done <<<"$entries"
    [[ "$host_count" -gt 0 ]] || return 0

    if ! probe_ready_check "$lu"; then
        print_unprobed_hosts "$host_rows" "$probe_ready_reason"
        return 0
    fi

    local probe_out="" probe_rc=0 p_label="probing $host_count pool host"
    [[ "$host_count" -eq 1 ]] || p_label="${p_label}s"
    trap 'pool_spin_stop' EXIT
    trap 'pool_spin_stop; exit 130' INT
    trap 'pool_spin_stop; exit 143' TERM
    pool_spin_start "${p_label}..."
    probe_out=$(run_probe_batch "$probe_in") || probe_rc=$?
    pool_spin_stop
    trap - EXIT INT TERM

    if [[ "$probe_rc" -ne 0 ]]; then
        print_unprobed_hosts "$host_rows" "probe container failed (exit $probe_rc)"
        return 0
    fi
    if [[ -z "$probe_out" ]]; then
        print_unprobed_hosts "$host_rows" "probe container produced no output"
        return 0
    fi
    case "$probe_out" in
        'PROBE_ERR '*)
            print_unprobed_hosts "$host_rows" "${probe_out#PROBE_ERR }"
            return 0
            ;;
    esac

    local name target role tier rname rst rdck rcont rplat rver rrun rcores rl1 rlnorm st dck cont plat ver load_disp
    {
        printf 'HOST\tTARGET\tROLE\tTIER\tSTATUS\tDOCKER\tCONTAINERS\tLOAD\tPLATFORM\tCODEO\n'
        while IFS=$'\t' read -r name target role tier; do
            [[ -n "$name" ]] || continue
            st="down" dck="-" cont="-" load_disp="-" plat="-" ver="-"
            while IFS=$'\t' read -r rname rst rdck rcont rplat rver rrun rcores rl1 rlnorm; do
                if [[ "$rname" == "$name" ]]; then
                    st=${rst:-down}
                    dck=${rdck:--}
                    cont=${rcont:--}
                    plat=${rplat:--}
                    ver=${rver:--}
                    if [[ -n "${rlnorm:-}" && "${rlnorm:-}" != "-" && -n "${rcores:-}" && "${rcores:-}" != "-" ]]; then
                        load_disp="${rlnorm}/${rcores}c"
                    elif [[ -n "${rl1:-}" && "${rl1:-}" != "-" ]]; then
                        load_disp="$rl1"
                    else
                        load_disp="-"
                    fi
                    break
                fi
            done <<<"$probe_out"
            printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$target" "$role" "$tier" "$st" "$dck" "$cont" "$load_disp" "$plat" "$ver"
        done <<<"$host_rows"
    } | format_hosts_table
    return 0
}

# local_has <N> [<codename>]: succeed when this machine holds a worktree or docker container of the issue that is the
# caller's. Sets local_has_kind to worktree or container on success. A machine with no docker and no worktree returns 1;
# a docker that does not answer returns 2 when no local worktree holds the issue.
local_has_kind=container
local_has() {
    local cn=${2:-@CODENAME@} listing slug raw label a b wt_script
    local_has_kind=container
    wt_script="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/codeo-worktree.sh"
    if [[ -f "$wt_script" ]]; then
        if CODEO_PROJECT_CODENAME="$cn" CODEO_SERVE_HOME="$(serve_home)" bash "$wt_script" holds "$1" >/dev/null 2>&1 </dev/null; then
            local_has_kind=worktree
            return 0
        fi
    fi
    command -v docker >/dev/null 2>&1 || return 1
    raw=$(owner_raw) || exit 1
    slug=$(owner_slug "$raw") || exit 1
    local lslug="" cand
    lslug=$(legacy_owner_slug "$raw" 2>/dev/null) || lslug=""
    listing=$(docker ps -a --format '{{.Names}}' 2>/dev/null </dev/null) || return 2
    if grep -qxF -e "$cn-$slug-$1" <<<"$listing"; then return 0; fi
    for cand in ${lslug:+"$cn-$lslug-$1"} "$cn-$1"; do
        [[ -n "$cand" && "$cand" != "$cn-$slug-$1" ]] || continue
        grep -qxF -e "$cand" <<<"$listing" || continue
        # the legacy container exists: its owner label says whose it is
        label=$(docker inspect --type container --format '{{ index .Config.Labels "codeo.owner" }}' "$cand" 2>/dev/null </dev/null) || return 2
        label=${label//$'\r'/}
        label=${label//$'\n'/}
        if [[ "$label" == '<no value>' ]]; then label=''; fi
        [[ -n "$label" ]] || continue
        a=$(printf '%s' "$label" | tr '[:upper:]' '[:lower:]')
        b=$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]')
        if [[ "$a" == "$b" ]]; then return 0; fi
    done
    return 1
}

# tracked_holder <N>: print the Host the tracking comment records for the issue's container, or nothing. The tracker is
# the home directory's codeo-track.sh (CODEO_TRACK overrides), as `codeo` uses it.
tracked_holder() {
    local tracker out
    tracker=${CODEO_TRACK:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/codeo-track.sh}
    [[ -f "$tracker" ]] || return 0
    out=$(CODEO_REPO_URL="${CODEO_REPO_URL:-https://github.com/@REPO_SLUG@.git}" bash "$tracker" holder "$1" </dev/null 2>/dev/null) || return 0
    out=${out%%$'\n'*}
    if [[ "$out" == local ]] || valid_pool_name "$out"; then printf '%s\n' "$out"; fi
}

# bounded <seconds> <command...>: run the command, and stop it after that many seconds (status 124). A background
# watchdog does the waiting (macOS has no timeout); it is stopped, with its sleep, when the command ends first.
bounded() {
    local secs=$1 pid wd rc=0 fired=""
    shift
    "$@" &
    pid=$!
    # The watchdog is a fresh bash, not a fork of this script (a fork carries the caller's EXIT trap and runs it when it is
    # stopped early), and it is signalled only once it has said it is up (its pid, on fd 9); it says "fired" before it kills.
    exec 9< <("${BASH:-bash}" -c '
        sleep "$1" &
        sp=$!
        trap "kill \$sp 2>/dev/null; exit 1" TERM
        echo "$$"
        wait "$sp" || exit 1
        echo fired
        kill "$2" 2>/dev/null
        exit 0
    ' watchdog "$secs" "$pid" 2>/dev/null)
    read -r wd <&9 || true
    wait "$pid" 2>/dev/null || rc=$?
    if [[ -n "$wd" ]]; then kill "$wd" 2>/dev/null || true; fi
    read -r fired <&9 || true
    exec 9<&-
    if [[ "$fired" == fired ]]; then return 124; fi
    return "$rc"
}
# pool_timeout: CODEO_POOL_TIMEOUT when it is a positive number, else 20 (seconds).
pool_timeout() {
    local t=${CODEO_POOL_TIMEOUT:-20}
    [[ "$t" =~ ^[0-9]+$ ]] && ((10#$t > 0)) || t=20
    printf '%s' "$((10#$t))"
}
# pool_connect_timeout: CODEO_POOL_CONNECT_TIMEOUT when it is a positive number, else 3 (seconds), clamped to pool_timeout.
pool_connect_timeout() {
    local c=${CODEO_POOL_CONNECT_TIMEOUT:-3} t
    [[ "$c" =~ ^[0-9]+$ ]] && ((10#$c > 0)) || c=3
    c=$((10#$c))
    t=$(pool_timeout)
    ((c <= t)) || c=$t
    printf '%s' "$c"
}
# holds_on <user> <address> <port> <N> [<codename>]: succeed when that host says it holds the container or worktree
# (setting holds_kind to worktree or container); 2 when it did not answer, 6 when timed out.
holds_kind=container
holds_on() {
    local ans brc=0 hargs="serve holds $4" rcmd
    holds_kind=container
    [[ -z "${5:-}" ]] || hargs="serve holds $4 $5"
    rcmd=$(worker_cmd "" "" "$hargs")
    # ssh itself is the backgrounded command (not the remote function around it), so the bound kills it and nothing keeps
    # the output open; no pkill is needed.
    if [[ "$3" == 22 ]]; then
        ans=$(bounded "$(pool_timeout)" ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -- "$1@$2" "$rcmd" </dev/null 2>/dev/null) || brc=$?
    else
        ans=$(bounded "$(pool_timeout)" ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -p "$3" -- "$1@$2" "$rcmd" </dev/null 2>/dev/null) || brc=$?
    fi
    if [[ "$brc" == 124 ]]; then return 6; fi
    if [[ "$brc" != 0 ]]; then return 2; fi
    case "$ans" in
        *'serve: holds '*' worktree'*) holds_kind=worktree; return 0 ;;
        *'serve: holds '*) holds_kind=container; return 0 ;;
        *) return 1 ;;
    esac
}

# cmd_holder [--kind] <N> [<codename>]: print local or the pool name of the host that holds the issue's container or worktree.
cmd_holder() {
    local show_kind=0
    if [[ "${1:-}" == --kind ]]; then
        show_kind=1
        shift
    fi
    [[ $# -eq 1 || $# -eq 2 ]] || usage
    local n=$1 proj=${2:-} entries tracked name user address port _caps rc held="" held_kind=container down="" count=0 lrc=0 trc=""
    valid_issue "$n" || die "bad issue number"
    [[ -z "$proj" ]] || valid_codename "$proj" || die "bad project codename"
    if [[ ! -f "$(pool_conf)" ]]; then
        if ((show_kind)); then
            local_has "$n" "$proj" >/dev/null 2>&1 || local_has_kind=container
            echo "local $local_has_kind"
        else
            echo local
        fi
        return 0
    fi
    entries=$(pool_lines) || exit 1
    if [[ -z "$entries" ]]; then
        if ((show_kind)); then
            local_has "$n" "$proj" >/dev/null 2>&1 || local_has_kind=container
            echo "local $local_has_kind"
        else
            echo local
        fi
        return 0
    fi
    local_has "$n" "$proj" || lrc=$?
    if [[ "$lrc" == 0 ]]; then
        if ((show_kind)); then
            echo "local $local_has_kind"
        elif [[ "${CODEO_POOL_HOLDER_KIND:-}" == 1 && "$local_has_kind" == worktree ]]; then
            echo "local worktree"
        else
            echo local
        fi
        return 0
    fi
    tracked=$(tracked_holder "$n")
    # A tracked local is not believed here: local_has said no above, and every installed machine can be recorded as local.
    if [[ "$tracked" == local ]]; then tracked=""; fi
    if [[ -n "$tracked" ]]; then
        while read -r name user address port _caps; do
            [[ "$name" == "$tracked" ]] || continue
            rc=0
            holds_on "$user" "$address" "$port" "$n" "$proj" || rc=$?
            if [[ "$rc" == 0 ]]; then
                if ((show_kind)); then
                    echo "$name $holds_kind"
                elif [[ "${CODEO_POOL_HOLDER_KIND:-}" == 1 && "$holds_kind" == worktree ]]; then
                    echo "$name worktree"
                else
                    echo "$name"
                fi
                return 0
            fi
            trc=$rc # (its answer stands: the loop below does not ask this host again)
        done <<<"$entries"
    fi
    while read -r name user address port _caps; do
        [[ -n "$name" ]] || continue
        rc=0
        if [[ -n "$tracked" && "$name" == "$tracked" && -n "$trc" ]]; then
            rc=$trc
        else
            holds_on "$user" "$address" "$port" "$n" "$proj" || rc=$?
        fi
        case "$rc" in
            0) held="$held $name"; held_kind=$holds_kind; count=$((count + 1)) ;;
            2)
                echo "codeo: skipped $name: did not answer" >&2
                down="$down $name"
                ;;
            6)
                echo "codeo: skipped $name: docker did not answer" >&2
                down="$down $name"
                ;;
        esac
    done <<<"$entries"
    case "$count" in
        1)
            if ((show_kind)); then
                echo "${held# } $held_kind"
            elif [[ "${CODEO_POOL_HOLDER_KIND:-}" == 1 && "$held_kind" == worktree ]]; then
                echo "${held# } worktree"
            else
                echo "${held# }"
            fi
            ;;
        0)
            if [[ -n "$down" ]]; then die "no pool host holds #$n (it may be on a host that did not answer:$down); codeo shell|rm|done $n --sandbox acts on a local sandbox" 5; fi
            if [[ "$lrc" == 2 ]]; then die "this machine's docker did not answer" 4; fi
            die "no pool host holds #$n" 3
            ;;
        *) die "more than one pool host holds #$n:$held; remove it from all but one" ;;
    esac
}

# valid_issue <N>: an issue number as codeo accepts it.
valid_issue() { [[ "$1" =~ ^[1-9][0-9]{0,8}$ ]]; }

# valid_conf_path, valid_conf_setting: the checks codeo-serve.sh's apply_host_env makes (keep in step).
valid_conf_path() {
    [[ "$1" =~ ^/[A-Za-z0-9._/+:-]*$ && "$1" != *::* && "$1" != *:- && "$1" != *:/ && "$1" != *:-* ]] || return 1
}
valid_conf_setting() {
    [[ "$1" =~ ^[A-Za-z0-9._/+:][A-Za-z0-9._/+:-]*$ ]]
}

# cmd_run [--project <codename>] [--runtime container|worktree] <host> shell|rm|open-path <N> [--force]:
# run codeo on the pool host over the engineer's own ssh login and return ssh's status.
cmd_run() {
    local proj="" pflag="" runtime=container
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --project)
                [[ $# -ge 2 ]] || usage
                valid_codename "$2" || die "bad project codename"
                proj=$2
                pflag="--project $proj "
                shift 2
                ;;
            --runtime)
                [[ $# -ge 2 && ( "$2" == container || "$2" == worktree ) ]] || usage
                runtime=$2
                shift 2
                ;;
            *) break ;;
        esac
    done
    [[ $# -eq 3 || $# -eq 4 ]] || usage
    local host=$1 verb=$2 n=$3 flag="" entries name user address port _caps found=0 rflag="--$runtime"
    valid_pool_name "$host" || die "bad host name"
    valid_issue "$n" || die "bad issue number"
    case "$verb" in shell | rm | open-path) ;; *) die "run can only shell, rm or open-path" ;; esac
    if [[ $# -eq 4 ]]; then
        [[ "$4" == --force && "$verb" == rm ]] || die "run takes only --force, and only with rm"
        flag=" --force"
    fi
    entries=$(pool_lines) || exit 1
    while read -r name user address port _caps; do
        [[ "$name" == "$host" ]] && { found=1; break; }
    done <<<"$entries"
    [[ "$found" == 1 ]] || die "$host is not in the pool"
    # The host's own docker settings (what its login shell may lack), read once with `codeo serve env` and checked again here; any other line (a login banner, a key a later version adds) is ignored.
    local envout="" rcmd
    envout=$(remote "$user" "$address" "$port" env 2>/dev/null) || envout=""
    parse_worker_env "$envout" || die "the host's docker setting is not valid"
    # Positional parameters hold the ssh options (bash 3.2 has no portable array append): -t for shell, -p unless 22.
    set -- -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes
    [[ "$port" == 22 ]] || set -- "$@" -p "$port"
    if [[ "$verb" == shell ]]; then
        rcmd=$(worker_cmd "$wenv_path" "$wenv_extra" "${pflag}shell $n $rflag")
        ssh -t "$@" -- "$user@$address" "$rcmd"
    elif [[ "$verb" == open-path ]]; then
        local rpath
        rcmd=$(worker_cmd "$wenv_path" "$wenv_extra" "${pflag}open $n --worktree --print-path")
        rpath=$(ssh "$@" -- "$user@$address" "$rcmd" </dev/null) || return $?
        rpath=${rpath%%$'\n'*}
        rpath=${rpath//$'\r'/}
        [[ "$rpath" == /* && "$rpath" != *[[:cntrl:]]* ]] || die "$host did not return a valid worktree path"
        printf '%s@%s\t%s\t%s\n' "$user" "$address" "$port" "$rpath"
    else
        rcmd=$(worker_cmd "$wenv_path" "$wenv_extra" "${pflag}rm $n$flag $rflag")
        ssh "$@" -- "$user@$address" "$rcmd" </dev/null
    fi
}

# caps_match <host-caps-csv> <req-caps-csv>: return 0 when every required capability tag appears in host-caps-csv.
caps_match() {
    local have=",$1," rest=$2 tag
    [[ -n "$rest" ]] || return 0
    while :; do
        tag=${rest%%,*}
        case "$have" in *",$tag,"*) ;; *) return 1 ;; esac
        [[ "$rest" == *,* ]] || break
        rest=${rest#*,}
    done
    return 0
}

# cmd_pick [--host <name>] [--caps <c1,c2,...>] [--linux-worker] [--format name|target] [--all] [--no-probe]:
# select the least-loaded healthy matching pool host by priority tier (preferring primary workers over local
# controller fallback unless --host local is passed), breaking equal-priority, equal-load-score ties via a
# persisted round-robin cursor (pool-pick.cursor in serve_home), and spilling over to local with a clear stderr
# notice when all matching primary workers are unreachable or over threshold. With --all, emit every eligible
# healthy host in ranked (under-threshold, priority, load-score, round-robin) order, one per line.
cmd_pick() {
    local want_host="" want_caps="" linux_worker=0 out_fmt=name all_matches=0 no_probe=0
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --host)
                [[ $# -ge 2 ]] || usage
                want_host=$2
                shift 2
                ;;
            --caps)
                [[ $# -ge 2 ]] || usage
                want_caps=$2
                shift 2
                ;;
            --linux-worker)
                linux_worker=1
                shift
                ;;
            --format)
                [[ $# -ge 2 && ( "$2" == name || "$2" == target ) ]] || usage
                out_fmt=$2
                shift 2
                ;;
            --all)
                all_matches=1
                shift
                ;;
            --no-probe)
                no_probe=1
                shift
                ;;
            *) usage ;;
        esac
    done
    [[ -z "$want_host" || "$want_host" == local ]] || valid_pool_name "$want_host" || die "bad host name '$want_host'"
    [[ -z "$want_caps" ]] || valid_caps "$want_caps" || die "bad capabilities '$want_caps'"
    local entries lu lcaps lprio lrole lmaxc lmaxl has_workers=0 n u a p rest
    local cname cuser caddr cport cprio cmaxc cmaxl cstat cdck cplat crun clnorm cover creason cscore
    local ccount=0
    entries=$(pool_lines) || exit 1
    [[ -z "$entries" ]] || has_workers=1
    lu=$(local_entry) || exit 1
    lcaps=$(conf_value capabilities); lcaps=${lcaps//$'\r'/}
    lprio=$(conf_value priority); lprio=${lprio//$'\r'/}
    lrole=$(conf_value controller_role); lrole=${lrole//$'\r'/}
    lmaxc=$(conf_value max_containers); lmaxc=${lmaxc//$'\r'/}
    lmaxl=$(conf_value max_load); lmaxl=${lmaxl//$'\r'/}
    [[ -z "$lcaps" ]] || valid_caps "$lcaps" || die "serve.conf has invalid capabilities '$lcaps'"
    [[ -z "$lprio" ]] || valid_priority "$lprio" || die "serve.conf has invalid priority '$lprio'"
    [[ -z "$lrole" ]] || valid_sched_role "$lrole" || die "serve.conf has invalid controller_role '$lrole'"
    [[ -z "$lmaxc" ]] || valid_max_containers "$lmaxc" || die "serve.conf has invalid max_containers '$lmaxc'"
    [[ -z "$lmaxl" ]] || valid_max_load "$lmaxl" || die "serve.conf has invalid max_load '$lmaxl'"

    if [[ "$linux_worker" == 0 ]] && [[ -z "$want_host" || "$want_host" == local ]]; then
        if caps_match "$lcaps" "$want_caps"; then
            if [[ "$want_host" == local || -n "$lu" || -n "$lcaps" || -z "$want_caps" ]]; then
                cname[ccount]=local
                cuser[ccount]=${lu% *}
                caddr[ccount]=host.docker.internal
                cport[ccount]=${lu#* }
                cprio[ccount]=$(effective_priority local "$lprio" "$lrole" "$has_workers")
                cmaxc[ccount]=$lmaxc
                cmaxl[ccount]=$lmaxl
                ccount=$((ccount + 1))
            fi
        fi
    fi
    while read -r n u a p rest; do
        [[ -n "$n" ]] || continue
        [[ -z "$want_host" || "$n" == "$want_host" ]] || continue
        parse_pool_opts "$rest" || die "pool.conf: $n: $opt_err"
        if ! caps_match "$opt_caps" "$want_caps"; then continue; fi
        if [[ "$linux_worker" == 1 ]] && [[ ",$opt_caps," == *",macos,"* && ",$opt_caps," != *",linux,"* ]]; then
            continue
        fi
        cname[ccount]=$n
        cuser[ccount]=$u
        caddr[ccount]=$a
        cport[ccount]=$p
        cprio[ccount]=$(effective_priority "$n" "$opt_prio" "$opt_role" "$has_workers")
        cmaxc[ccount]=$opt_maxc
        cmaxl[ccount]=$opt_maxl
        ccount=$((ccount + 1))
    done <<<"$entries"
    if ((ccount == 0)); then
        die "no pool host matches${want_host:+ host '$want_host'}${want_caps:+ capabilities [$want_caps]}"
    fi

    # Explicit --host <name>: always honor override directly unless live probing is requested and confirms unreachable.
    local i probe_in="" probed=0 probe_out="" probe_rc=0
    if [[ -n "$want_host" ]]; then
        if [[ "$out_fmt" == target ]]; then
            printf '%s\t%s@%s\t%s\n' "${cname[0]}" "${cuser[0]}" "${caddr[0]}" "${cport[0]}"
        else
            echo "${cname[0]}"
        fi
        return 0
    fi

    # Probe live load/health in parallel when the controller can use the serve key (and --no-probe is not set).
    if [[ "$no_probe" == 0 ]] && probe_ready_check "$lu"; then
        for ((i = 0; i < ccount; i++)); do
            [[ -n "${cuser[i]}" && -n "${caddr[i]}" && -n "${cport[i]}" ]] || continue
            probe_in="$probe_in${cname[i]} ${cuser[i]} ${caddr[i]} ${cport[i]}"$'\n'
        done
        if [[ -n "$probe_in" ]]; then
            probe_out=$(run_probe_batch "$probe_in") || probe_rc=$?
            if [[ "$probe_rc" -eq 0 && -n "$probe_out" && "$probe_out" != 'PROBE_ERR '* ]]; then
                probed=1
            fi
        fi
    fi

    local rname rst rdck rcont rplat rver rrun rcores rl1 rlnorm score over reason
    for ((i = 0; i < ccount; i++)); do
        cstat[i]="unknown" cdck[i]="-" cplat[i]="-" crun[i]="-" clnorm[i]="-" cover[i]=0 creason[i]="" cscore[i]=50
        if ((probed == 1)); then
            cstat[i]="down"
            while IFS=$'\t' read -r rname rst rdck rcont rplat rver rrun rcores rl1 rlnorm; do
                if [[ "$rname" == "${cname[i]}" ]]; then
                    cstat[i]=${rst:-down}
                    cdck[i]=${rdck:--}
                    cplat[i]=${rplat:--}
                    crun[i]=${rrun:--}
                    clnorm[i]=${rlnorm:--}
                    break
                fi
            done <<<"$probe_out"
            if [[ "${cstat[i]}" != up ]]; then
                creason[i]="${cname[i]} ${cstat[i]}"
                continue
            fi
            if [[ "$linux_worker" == 1 && "${cplat[i]}" != "-" && "${cplat[i]}" != linux/* ]]; then
                cstat[i]="wrong-platform"
                creason[i]="${cname[i]} platform ${cplat[i]}"
                continue
            fi
            if [[ "$linux_worker" == 0 && "${cdck[i]}" != ok && "${cdck[i]}" != "-" ]]; then
                cstat[i]="docker-${cdck[i]}"
                creason[i]="${cname[i]} docker ${cdck[i]}"
                continue
            fi
            over=0
            reason=""
            if [[ -n "${cmaxc[i]}" && "${crun[i]}" =~ ^[0-9]+$ ]]; then
                if ((10#${crun[i]} >= 10#${cmaxc[i]})); then
                    over=1
                    reason="${cname[i]} ${crun[i]}/${cmaxc[i]} containers"
                fi
            fi
            if [[ -n "${cmaxl[i]}" && "${clnorm[i]}" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
                if LC_ALL=C awk -v l="${clnorm[i]}" -v m="${cmaxl[i]}" 'BEGIN { exit !(l >= m) }' 2>/dev/null; then
                    over=1
                    reason="${reason:+$reason, }${cname[i]} load ${clnorm[i]}>=${cmaxl[i]}"
                fi
            fi
            cover[i]=$over
            creason[i]=$reason
            score=$(LC_ALL=C awk -v ln="${clnorm[i]}" -v r="${crun[i]}" '
                BEGIN {
                    has_ln = (ln ~ /^[0-9]+(\.[0-9]+)?$/)
                    has_r  = (r ~ /^[0-9]+$/)
                    s = (has_ln ? int(ln * 100 + 0.5) : 50)
                    if (has_r) s += (r + 0) * 25
                    print s
                }')
            cscore[i]=${score:-50}
        fi
    done

    # Pick the best eligible host: lowest priority tier with an under-threshold healthy host, then lowest load score,
    # breaking equal-priority/equal-load-score ties via a persisted round-robin cursor (pool-pick.cursor in serve_home).
    # If all healthy hosts are over-threshold, fall back to the lowest priority tier then lowest load score among healthy hosts.
    local shome_dir cursor_file last_pick="" first=0 k rot
    shome_dir=$(serve_home)
    cursor_file="$shome_dir/pool-pick.cursor"
    if [[ -r "$cursor_file" ]]; then
        IFS= read -r last_pick <"$cursor_file" || true
        last_pick=${last_pick//$'\r'/}
    fi
    for ((i = 0; i < ccount; i++)); do
        if [[ "${cname[i]}" == "$last_pick" ]]; then
            first=$(((i + 1) % ccount))
            break
        fi
    done

    local best=-1 best_over=2 best_prio=99999 best_score=999999999
    for ((k = 0; k < ccount; k++)); do
        i=$(((first + k) % ccount))
        if ((probed == 1)) && [[ "${cstat[i]}" != up ]]; then continue; fi
        local ov=${cover[i]} pr=${cprio[i]} sc=${cscore[i]}
        if ((ov < best_over)) ||
           ((ov == best_over && pr < best_prio)) ||
           ((ov == best_over && pr == best_prio && sc < best_score)); then
            best=$i
            best_over=$ov
            best_prio=$pr
            best_score=$sc
        fi
    done

    if ((best < 0)); then
        local reasons=""
        for ((i = 0; i < ccount; i++)); do
            [[ -z "${creason[i]}" ]] || reasons="${reasons:+$reasons, }${creason[i]}"
        done
        die "no healthy pool host available${reasons:+ ($reasons)}"
    fi

    # Persist the top-ranked pick atomically so consecutive single-host and --all picks rotate equal-load ties.
    if [[ -d "$shome_dir" ]] || mkdir -p "$shome_dir" 2>/dev/null; then
        local cursor_tmp="$cursor_file.tmp.$$"
        if printf '%s\n' "${cname[best]}" >"$cursor_tmp" 2>/dev/null; then
            mv -f "$cursor_tmp" "$cursor_file" 2>/dev/null || rm -f "$cursor_tmp"
        else
            rm -f "$cursor_tmp"
        fi
    fi

    if ((all_matches == 1)); then
        local ranked_lines="" idx
        for ((i = 0; i < ccount; i++)); do
            if ((probed == 1)) && [[ "${cstat[i]}" != up ]]; then continue; fi
            rot=$(((i - first + ccount) % ccount))
            ranked_lines="${ranked_lines}${cover[i]} ${cprio[i]} ${cscore[i]} ${rot} ${i}"$'\n'
        done
        while read -r _ _ _ _ idx; do
            [[ -n "$idx" ]] || continue
            if [[ "$out_fmt" == target ]]; then
                printf '%s\t%s@%s\t%s\n' "${cname[idx]}" "${cuser[idx]}" "${caddr[idx]}" "${cport[idx]}"
            else
                echo "${cname[idx]}"
            fi
        done < <(printf '%s' "$ranked_lines" | LC_ALL=C sort -k1,1n -k2,2n -k3,3n -k4,4n)
        return 0
    fi

    # If local was selected while higher-priority matching workers existed, emit a clear spillover notice on stderr.
    if [[ "${cname[best]}" == local ]]; then
        local skipped_reasons="" had_primary=0
        for ((i = 0; i < ccount; i++)); do
            [[ "$i" != "$best" ]] || continue
            if ((${cprio[i]} < ${cprio[best]})); then
                had_primary=1
                [[ -z "${creason[i]}" ]] || skipped_reasons="${skipped_reasons:+$skipped_reasons, }${creason[i]}"
            fi
        done
        if ((had_primary == 1)); then
            echo "pool: spilling over to local (primary workers unavailable: ${skipped_reasons:-over threshold})" >&2
        fi
    fi

    if [[ "$out_fmt" == target ]]; then
        printf '%s\t%s@%s\t%s\n' "${cname[best]}" "${cuser[best]}" "${caddr[best]}" "${cport[best]}"
    else
        echo "${cname[best]}"
    fi
}

# cmd_start [--project <codename>] [--runtime container|worktree] [--engine claude|agy] [--rebuild]
# [--allow-privileged] [--allow-branch-container] [--verbose] <host> <N> <branch>: start an issue workspace directly on a pool worker
# over the engineer's SSH login.
cmd_start() {
    local proj="" pflag="" runtime=container runtime_set="" engine_val="" rebuild="" allow_priv="" allow_branch="" verbose=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --) shift; break ;;
            --project)
                [[ $# -ge 2 && -z "$proj" ]] || usage
                valid_codename "$2" || die "bad project codename"
                proj=$2
                pflag="--project $proj "
                shift 2
                ;;
            --runtime)
                [[ $# -ge 2 && -z "$runtime_set" && ( "$2" == container || "$2" == worktree ) ]] || usage
                runtime=$2
                runtime_set=1
                shift 2
                ;;
            --engine)
                [[ $# -ge 2 && -z "$engine_val" && ( "$2" == claude || "$2" == agy ) ]] || usage
                engine_val=$2
                shift 2
                ;;
            --rebuild)
                [[ -z "$rebuild" ]] || usage
                rebuild=1
                shift
                ;;
            --allow-privileged)
                [[ -z "$allow_priv" ]] || usage
                allow_priv=1
                shift
                ;;
            --allow-branch-container)
                [[ -z "$allow_branch" ]] || usage
                allow_branch=1
                shift
                ;;
            --verbose)
                [[ -z "$verbose" ]] || usage
                verbose=1
                shift
                ;;
            -*) usage ;;
            *) break ;;
        esac
    done
    [[ $# -eq 3 ]] || usage
    [[ "$runtime" == container || -z "$rebuild" ]] || die "--rebuild applies only to a container" 2
    [[ "$runtime" == container || -z "$allow_priv" ]] || die "--allow-privileged applies only to a container" 2
    [[ "$runtime" == container || -z "$allow_branch" ]] || die "--allow-branch-container applies only to a container" 2
    local host=$1 n=$2 branch=$3 entries name user address port _caps found=0
    valid_pool_name "$host" || die "bad host name"
    valid_issue "$n" || die "bad issue number"
    valid_base_branch "$branch" || die "bad branch name"
    entries=$(pool_lines) || exit 1
    while read -r name user address port _caps; do
        [[ "$name" == "$host" ]] && { found=1; break; }
    done <<<"$entries"
    [[ "$found" == 1 ]] || die "$host is not in the pool"
    local envout="" rcmd
    envout=$(remote "$user" "$address" "$port" env 2>/dev/null) || envout=""
    parse_worker_env "$envout" || die "the host's docker setting is not valid"
    local extra_flags="" forwarded=""
    if [[ -n "$engine_val" ]]; then
        extra_flags="${extra_flags} --engine $engine_val"
        forwarded="${forwarded:+$forwarded, }--engine"
    fi
    if [[ -n "$rebuild" ]]; then
        extra_flags="${extra_flags} --rebuild"
        forwarded="${forwarded:+$forwarded, }--rebuild"
    fi
    if [[ -n "$allow_priv" ]]; then
        extra_flags="${extra_flags} --allow-privileged"
        forwarded="${forwarded:+$forwarded, }--allow-privileged"
    fi
    if [[ -n "$allow_branch" ]]; then
        extra_flags="${extra_flags} --allow-branch-container"
        forwarded="${forwarded:+$forwarded, }--allow-branch-container"
    fi
    if [[ -n "$verbose" ]]; then
        extra_flags="${extra_flags} --verbose"
        forwarded="${forwarded:+$forwarded, }--verbose"
    fi
    set -- -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes
    [[ "$port" == 22 ]] || set -- "$@" -p "$port"
    local rc=0
    rcmd=$(worker_cmd "$wenv_path" "$wenv_extra" "${pflag}issue $n $branch --$runtime --yes${extra_flags}")
    ssh "$@" -- "$user@$address" "$rcmd" </dev/null || rc=$?
    if ((rc == 2)); then
        if [[ -n "$forwarded" ]]; then
            die "$host rejected the start command ($forwarded); $host may be running an older codeo — run codeo update on $host"
        else
            die "$host rejected the start command; $host may be running an older codeo — run codeo update on $host"
        fi
    fi
    return "$rc"
}

# cmd_list [--verbose] [--project <codename>]: query every worker in pool.conf for its caller-owned issue containers
# over the engineer's own ssh login (bounded by CODEO_POOL_TIMEOUT), printing "<host>\t<row>" lines on stdout. A worker
# that does not answer or times out is reported on stderr and causes exit 1 while still printing rows from responding hosts.
cmd_list() {
    local entries name user address port tmo failed=0 vflag="" pflag="" proj=""
    local envout erc env_rcmd list_rcmd lrc out errf first line row_re
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --verbose) vflag=" --verbose"; shift ;;
            --project)
                [[ $# -ge 2 ]] && valid_codename "$2" || usage
                proj=$2
                shift 2
                ;;
            *) usage ;;
        esac
    done
    [[ -z "$proj" || "$proj" == "@CODENAME@" ]] || pflag="--project $proj "
    [[ -f "$(pool_conf)" ]] || return 0
    entries=$(pool_lines) || exit 1
    [[ -n "$entries" ]] || return 0
    tmo=$(pool_timeout)
    row_re=$'^[124]\t[0-9]+\t'
    env_rcmd=$(worker_cmd "" "" "serve env")
    while read -r name user address port _caps; do
        [[ -n "$name" ]] || continue
        erc=0
        if [[ "$port" == 22 ]]; then
            envout=$(bounded "$tmo" ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -- "$user@$address" "$env_rcmd" </dev/null 2>/dev/null) || erc=$?
        else
            envout=$(bounded "$tmo" ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -p "$port" -- "$user@$address" "$env_rcmd" </dev/null 2>/dev/null) || erc=$?
        fi
        if [[ "$erc" == 124 ]]; then
            echo "codeo: skipped $name: docker did not answer" >&2
            failed=1
            continue
        elif [[ "$erc" == 255 ]]; then
            echo "codeo: skipped $name: did not answer" >&2
            failed=1
            continue
        elif [[ "$erc" != 0 ]]; then
            envout=""
        fi
        if ! parse_worker_env "$envout"; then
            echo "codeo: skipped $name: the host's docker setting is not valid" >&2
            failed=1
            continue
        fi
        list_rcmd=$(worker_cmd "$wenv_path" "$wenv_extra" "${pflag}list --pool-rows${vflag}")
        errf=$(mktemp) || die "could not create a temporary file"
        lrc=0
        if [[ "$port" == 22 ]]; then
            out=$(bounded "$tmo" ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -- "$user@$address" "$list_rcmd" </dev/null 2>"$errf") || lrc=$?
        else
            out=$(bounded "$tmo" ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -p "$port" -- "$user@$address" "$list_rcmd" </dev/null 2>"$errf") || lrc=$?
        fi
        if [[ "$lrc" == 124 ]]; then
            rm -f "$errf"
            echo "codeo: skipped $name: docker did not answer" >&2
            failed=1
            continue
        elif [[ "$lrc" == 255 ]]; then
            rm -f "$errf"
            echo "codeo: skipped $name: did not answer" >&2
            failed=1
            continue
        elif [[ "$lrc" != 0 ]]; then
            first=$(head -n 1 "$errf" 2>/dev/null || true)
            rm -f "$errf"
            if [[ "$first" == *"docker"* ]]; then
                echo "codeo: skipped $name: docker did not answer" >&2
            else
                echo "codeo: skipped $name: did not answer" >&2
            fi
            failed=1
            continue
        fi
        rm -f "$errf"
        while IFS= read -r line; do
            [[ -n "$line" ]] || continue
            [[ "$line" =~ $row_re ]] || continue
            printf '%s\t%s\n' "$name" "$line"
        done <<<"$out"
    done <<<"$entries"
    return "$failed"
}

# wants_help <args...>: succeed when -h or --help appears before any --.
wants_help() {
    local a
    for a in "$@"; do
        case "$a" in
            --) return 1 ;;
            -h | --help) return 0 ;;
        esac
    done
    return 1
}

main() {
    [[ $# -ge 1 ]] || usage
    case "$1" in
        -h | --help)
            [[ $# -eq 1 ]] || usage
            help_text
            exit 0
            ;;
        add | set | remove | hosts | sync | holder | run | start | pick | list) ;;
        *) usage ;;
    esac
    local verb=$1 a seen=0
    shift
    if wants_help "$@"; then
        help_text
        exit 0
    fi
    # After --, no word may look like an option.
    for a in "$@"; do
        if [[ "$seen" == 1 && "$a" == -* ]]; then usage; fi
        [[ "$a" != -- ]] || seen=1
    done
    [[ "${1:-}" != -- ]] || shift
    case "$verb" in
        add)
            [[ $# -ge 2 && $# -le 11 ]] || usage
            cmd_add "$@"
            ;;
        set)
            [[ $# -ge 2 && $# -le 10 ]] || usage
            cmd_set "$@"
            ;;
        remove)
            [[ $# -eq 1 ]] || usage
            cmd_remove "$1"
            ;;
        holder)
            [[ $# -ge 1 && $# -le 3 ]] || usage
            cmd_holder "$@"
            ;;
        run)
            [[ $# -ge 3 && $# -le 8 ]] || usage
            cmd_run "$@"
            ;;
        start)
            [[ $# -ge 3 && $# -le 12 ]] || usage
            cmd_start "$@"
            ;;
        pick)
            [[ $# -le 8 ]] || usage
            cmd_pick "$@"
            ;;
        list)
            [[ $# -le 3 ]] || usage
            cmd_list "$@"
            ;;
        hosts)
            [[ $# -le 1 ]] || usage
            cmd_hosts "$@"
            ;;
        sync)
            [[ $# -eq 0 ]] || usage
            cmd_sync
            ;;
    esac
}

main "$@"
