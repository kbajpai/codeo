#!/usr/bin/env bash
# Exercises scripts/live.sh against scratch git repos: the signal it publishes as a parentless
# commit under refs/codeo/live/, how it is throttled, replaced, cleared, fetched and listed, and
# that it never fails its caller. Touches no real git config, makes no network call and calls no
# real `gh`: "origin" is a bare scratch repo reached by a local path, and github.sh is a stub that
# logs its `ref put|delete` calls to $scratch/gh.log.
#
#   live.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_src=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

export GIT_AUTHOR_NAME="Live Test" GIT_AUTHOR_EMAIL="live-test@example.com"
export GIT_COMMITTER_NAME="Live Test" GIT_COMMITTER_EMAIL="live-test@example.com"
unset CODEO_MACHINE CODEO_LIVE_REFRESH_SECONDS CODEO_LIVE_TTL_SECONDS CODEO_LIVE_PUSH_TIMEOUT
# Generous, so a push on a loaded machine is never cut short; the cases that need a short bound set
# their own.
export CODEO_LIVE_PUSH_TIMEOUT=60

scratch_root=$(mktemp -d)
cleanup() { rm -rf "$scratch_root"; }
trap cleanup EXIT

export HOME="$scratch_root/home"
mkdir -p "$HOME"
export GIT_CONFIG_NOSYSTEM=1

# shellcheck disable=SC1091  # a path built from a variable
source "$plugin_src/tests/fixtures/path-without.sh"

# isolate_git_config: git reads no config of the machine's (global, system or XDG), only empty ones in scratch.
isolate_git_config() {
    : >"$scratch_root/gitconfig-global"
    mkdir -p "$scratch_root/xdg"
    export GIT_CONFIG_GLOBAL="$scratch_root/gitconfig-global" GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch_root/xdg"
}
isolate_git_config

# The plugin as installed, with github.sh stubbed: `user login` answers alice (or fails when
# STUB_USER_FAIL is set); `ref put|delete` log their arguments and FAIL, unless the case opts in with
# STUB_PUT_OK / STUB_DELETE_OK, so a silent fallback to REST cannot mask a failed push.
plugin="$scratch_root/plugin"
mkdir -p "$plugin"
cp -R "$plugin_src/scripts" "$plugin/scripts"
cp -R "$plugin_src/lib" "$plugin/lib"
unset CLAUDE_CODE_REMOTE CLAUDE_CODE_REMOTE_SESSION_ID CODEO_GITHUB_LOGIN
export STUB_LOG="$scratch_root/gh.log"
: > "$STUB_LOG"
cat > "$plugin/scripts/github.sh" <<'GHSTUB'
#!/usr/bin/env bash
case "$1 $2" in
    "user login")
        echo "user login" >> "$STUB_LOG.user"
        [[ -z ${STUB_USER_FAIL:-} ]] || exit 1
        if [[ -n ${STUB_USER_HANG:-} ]]; then for _ in $(seq 150); do echo tick >> "$STUB_LOG.hang"; sleep 0.2; done; exit 1; fi
        echo "${STUB_LOGIN:-alice}" ;;
    "issue view")
        if [[ -n ${STUB_ASSIGNEE:-} ]]; then echo "{\"assignees\":[\"$STUB_ASSIGNEE\"]}"; else echo '{"assignees":[]}'; fi ;;
    "ref put")
        echo "ref put $3" >> "$STUB_LOG"
        [[ -n ${STUB_PUT_OK:-} ]] || { echo "github: ref put refused" >&2; exit 1; }
        echo 0123456789abcdef0123456789abcdef01234567 ;;
    "ref delete")
        echo "ref delete $3" >> "$STUB_LOG"
        [[ -n ${STUB_DELETE_OK:-} ]] || { echo "github: ref delete refused" >&2; exit 1; }
        ;;
    *) echo "github.sh stub: unsupported: $*" >&2; exit 1 ;;
esac
GHSTUB

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}
assert_contains() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack != *"$needle"* ]]; then
        echo "FAIL: $case_desc — $label: want substring [$needle] in [$haystack]"
        failures=$((failures + 1))
    fi
}
assert_not_contains() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack == *"$needle"* ]]; then
        echo "FAIL: $case_desc — $label: unwanted substring [$needle] in [$haystack]"
        failures=$((failures + 1))
    fi
}

# A bare origin with main and feat/x, and a clone of it on feat/x with a config; sets $origin and
# $clone.
new_world() {
    local seed
    origin=$(mktemp -d "$scratch_root/origin.XXXXXX")
    : > "$STUB_LOG"
    : > "$STUB_LOG.user"
    seed=$(mktemp -d "$scratch_root/seed.XXXXXX")
    git init -q --bare -b main "$origin"
    # Every push into this origin makes receive-pack start a detached `git maintenance run --auto`
    # that can race the next git operation. It is the origin's own config that counts: receive-pack
    # drops the caller's GIT_CONFIG_* environment.
    git -C "$origin" config gc.auto 0
    git -C "$origin" config maintenance.auto false
    git -C "$origin" config receive.autogc false
    git -C "$seed" init -q -b main
    git -C "$seed" config gc.auto 0
    echo placeholder > "$seed/README.md"
    git -C "$seed" add README.md
    git -C "$seed" commit -q -m init
    git -C "$seed" branch feat/x
    git -C "$seed" push -q "$origin" main feat/x
    clone=$(clone_of "$origin")
    git -C "$clone" checkout -q feat/x
}

clone_of() {
    local dir
    dir=$(mktemp -d "$scratch_root/clone.XXXXXX")
    git clone -q "$1" "$dir" 2>/dev/null
    git -C "$dir" config gc.auto 0
    mkdir -p "$dir/.codeo"
    printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}\n' > "$dir/.codeo/config.json"
    printf '%s' "$dir"
}

# clone_with_lock <issue> <host> [volume|session]: the lock lock.sh writes, in the current $clone.
clone_with_lock() {
    local issue=$1 host=$2 extra=${3:-}
    {
        printf 'issue:   %s\nbranch:  feat/x\nstarted: 2026-11-15\nhost:    %s\n' "$issue" "$host"
        case $host in
            container) printf 'volume:  %s\n' "$extra" ;;
            web) printf 'session: %s\n' "$extra" ;;
        esac
    } > "$clone/.codeo/active"
}

# Every invocation gets its own commit dates (a counter file, so it survives the $(...) subshells), so two
# beats never write byte-identical commits whatever the wall clock does; the wall clock is not monotonic
# on every host.
#
# next_n allocates the counter and is called only in the parent shell (never inside a backgrounded beat):
# two beats reading and rewriting the file at once would share a value, or read it half-written.
next_n() {
    local n=$(( $(cat "$scratch_root/seq" 2> /dev/null || echo 0) + 1 ))
    echo "$n" > "$scratch_root/seq"
    echo "$n"
}
# live_as <n> <where> <args...>: live with commit dates 1700000000 + n; n is logged in dates.log.
live_as() {
    local n=$1 where=$2
    shift 2
    echo "$n" >> "$scratch_root/dates.log"
    (cd "$where" && GIT_AUTHOR_DATE="@$((1700000000 + n)) +0000" GIT_COMMITTER_DATE="@$((1700000000 + n)) +0000" bash "$plugin/scripts/live.sh" "$@")
}
live() { live_as "$(next_n)" "$@"; }

# Run live in $clone with stdout in $out, stderr in $err, status in $rc.
out= err= rc=0
run() {
    live "$clone" "$@" > "$scratch_root/out" 2> "$scratch_root/err" && rc=0 || rc=$?
    out=$(cat "$scratch_root/out")
    err=$(cat "$scratch_root/err")
}

# The last run published by git push alone: nothing on stderr, no REST fallback logged.
assert_pushed_quietly() {
    assert_eq "$1: stderr" "" "$err"
    assert_eq "$1: no REST call" "" "$(cat "$STUB_LOG")"
}

refs() { git -C "$origin" for-each-ref --format='%(refname)' refs/codeo/live/; }
signals() { git -C "$origin" for-each-ref refs/codeo refs/heads/codeo-live; }
only_ref() { refs | head -n 1; }
ref_sha() { git -C "$origin" rev-parse -q --verify "$1" 2>/dev/null || true; }

# A signal planted straight in origin: plant <ref> <message>.
plant() {
    local tree
    tree=$(git -C "$origin" hash-object -t tree -w /dev/null)
    git -C "$origin" update-ref "$1" "$(git -C "$origin" commit-tree "$tree" -m "$2")"
}
signal() { # signal <issue> <user> <machine> <host> <beat>
    printf 'codeo live signal\n\nissue: %s\nuser: %s\nmachine: %s\nhost: %s\nbeat: %s' "$1" "$2" "$3" "$4" "$5"
}

# --- publish -----------------------------------------------------------------------------------

case_desc=beat_publishes_one_parentless_commit_naming_issue_user_machine
new_world; clone_with_lock 104 container codeo-104
run beat --force
ref=refs/codeo/live/104/alice/codeo-104
msg=$(git -C "$origin" log -1 --format=%B "$ref" 2>/dev/null || true)
assert_eq "exit" 0 "$rc"
assert_pushed_quietly publish
assert_contains "issue" "issue: 104" "$msg"
assert_contains "user" "user: alice" "$msg"
assert_contains "machine" "machine: codeo-104" "$msg"
assert_contains "host" "host: container" "$msg"
beat=$(sed -n 's/^beat: //p' <<< "$msg")
delta=$(( $(date +%s) - ${beat:-0} ))
assert_eq "beat within 60s" 1 "$(( delta >= -1 && delta <= 60 ? 1 : 0 ))"
parents=$(git -C "$origin" rev-list --parents -1 "$ref" 2>/dev/null || true)
assert_eq "parentless" 1 "$(wc -w <<< "$parents" | tr -d ' ')"
assert_eq "author email" codeo-live@invalid "$(git -C "$origin" log -1 --format=%ae "$ref" 2>/dev/null || true)"

case_desc=beat_adds_nothing_to_the_branch_or_the_pull_request
new_world; clone_with_lock 104 container codeo-104
heads_before=$(git -C "$origin" for-each-ref refs/heads)
head_before=$(git -C "$clone" rev-parse HEAD)
status_before=$(git -C "$clone" status --porcelain)
run beat --force
assert_eq "heads" "$heads_before" "$(git -C "$origin" for-each-ref refs/heads)"
assert_eq "HEAD" "$head_before" "$(git -C "$clone" rev-parse HEAD)"
assert_eq "status" "$status_before" "$(git -C "$clone" status --porcelain)"
assert_eq "commits off every branch" 1 "$(git -C "$origin" rev-list --all --not --branches | wc -l | tr -d ' ')"

case_desc=beat_is_throttled_and_force_is_not
new_world; clone_with_lock 104 container codeo-104
run beat
first=$(ref_sha refs/codeo/live/104/alice/codeo-104)
assert_eq "first beat published" 1 "$([[ -n $first ]] && echo 1 || echo 0)"
assert_pushed_quietly first
run beat
assert_eq "second beat throttled" "$first" "$(ref_sha refs/codeo/live/104/alice/codeo-104)"
assert_pushed_quietly second
run beat --force
second=$(ref_sha refs/codeo/live/104/alice/codeo-104)
assert_eq "force republishes" 1 "$([[ $second != "$first" ]] && echo 1 || echo 0)"
assert_pushed_quietly force
CODEO_LIVE_REFRESH_SECONDS=-100 run beat # negative: a small clock step back must not throttle
third=$(ref_sha refs/codeo/live/104/alice/codeo-104)
assert_eq "a negative refresh interval republishes" 1 \
    "$([[ $third != "$second" ]] && echo 1 || echo 0)"
assert_pushed_quietly negative

case_desc=beat_replaces_the_signal_it_does_not_accumulate
new_world; clone_with_lock 104 container codeo-104
run beat --force; assert_pushed_quietly one
run beat --force; assert_pushed_quietly two
run beat --force; assert_pushed_quietly three
assert_eq "history length" 1 "$(git -C "$origin" rev-list --count refs/codeo/live/104/alice/codeo-104 2>/dev/null || true)"

case_desc=beat_without_a_lock_or_on_the_base_branch_does_nothing
new_world
run beat --force
assert_eq "no lock: exit" 0 "$rc"
assert_eq "no lock: refs" "" "$(refs)"
assert_eq "no lock: stderr" "" "$err"
assert_eq "no lock: stamp" no "$([[ -e $(git -C "$clone" rev-parse --path-format=absolute --git-path codeo-live-beat) ]] && echo yes || echo no)"
clone_with_lock 104 local
git -C "$clone" checkout -q main
run beat --force
assert_eq "base: exit" 0 "$rc"
assert_eq "base: refs" "" "$(refs)"
assert_eq "base: stderr" "" "$err"
assert_eq "base: stamp" no "$([[ -e $(git -C "$clone" rev-parse --path-format=absolute --git-path codeo-live-beat) ]] && echo yes || echo no)"

case_desc=beat_publishes_nothing_for_a_lock_issue_list_would_drop
for bad_issue in 0 0104 1234567890; do
    new_world; clone_with_lock "$bad_issue" container codeo-x
    run beat --force
    assert_eq "$bad_issue: exit" 0 "$rc"
    assert_eq "$bad_issue: refs" "" "$(refs)"
    assert_eq "$bad_issue: stderr" "" "$err"
done

# --- identity ----------------------------------------------------------------------------------

case_desc=machine_by_host
new_world; clone_with_lock 104 container codeo-104
CODEO_MACHINE=laptop run beat --force
assert_eq "CODEO_MACHINE wins" refs/codeo/live/104/alice/laptop "$(refs)"
new_world; clone_with_lock 104 web abcdef0123456789
run beat --force
assert_eq "web" refs/heads/codeo-live/104/alice/web-abcdef01 "$(git -C "$origin" for-each-ref --format='%(refname)' refs/heads/codeo-live/)"
host_label=$({ hostname || uname -n; } 2>/dev/null | sed 's/[^A-Za-z0-9._-]/-/g')
new_world; clone_with_lock 104 local
run beat --force
local_ref=$(refs)
if [[ ! $local_ref =~ ^refs/codeo/live/104/alice/${host_label:0:55}-[0-9a-f]{8}$ ]]; then
    echo "FAIL: $case_desc — local ref missing physical-path hash: got [$local_ref]"
    failures=$((failures + 1))
fi
other_local=$(clone_of "$origin")
mkdir -p "$other_local/.codeo"
printf 'issue:   104\nbranch:  feat/x\nstarted: 2026-11-15\nhost:    local\n' > "$other_local/.codeo/active"
label1=$(cd "$clone" && CODEO_STATE_DIR="$clone/.codeo" bash -c 'source "$1/lib/machine.sh"; codeo_machine_label local' _ "$plugin")
label2=$(cd "$other_local" && CODEO_STATE_DIR="$other_local/.codeo" bash -c 'source "$1/lib/machine.sh"; codeo_machine_label local' _ "$plugin")
if [[ $label1 == "$label2" ]]; then
    echo "FAIL: $case_desc — two local checkouts produced identical labels: [$label1]"
    failures=$((failures + 1))
fi
ln -s "$clone" "$scratch_root/clone-link"
label_link=$(cd "$scratch_root/clone-link" && CODEO_STATE_DIR="$scratch_root/clone-link/.codeo" bash -c 'source "$1/lib/machine.sh"; codeo_machine_label local' _ "$plugin")
assert_eq "symlink to same checkout gets same physical-path label" "$label1" "$label_link"
rm -f "$scratch_root/clone-link"
new_world; clone_with_lock 104 container unknown
run beat --force
assert_eq "container, volume unknown" "refs/codeo/live/104/alice/$host_label" "$(refs)"
new_world; clone_with_lock 104 local
printf 'issue:   104\nbranch:  feat/x\nstarted: 2026-11-15\nhost:    container\nsandbox: codeo-104\n' > "$clone/.codeo/active"
run beat --force
assert_eq "container, sandbox line" refs/codeo/live/104/alice/codeo-104 "$(refs)"

case_desc=machine_label_is_shared
new_world; clone_with_lock 104 container codeo-9
assert_eq "container volume" codeo-9 "$(cd "$clone" && CODEO_STATE_DIR="$clone/.codeo" bash -c 'source "$1/lib/machine.sh"; codeo_machine_label container' _ "$plugin" 2>&1)"
new_world; clone_with_lock 104 web cse_abcdef123456
assert_eq "web session" web-abcdef12 "$(cd "$clone" && CODEO_STATE_DIR="$clone/.codeo" bash -c 'source "$1/lib/machine.sh"; codeo_machine_label web' _ "$plugin" 2>&1)"

case_desc=a_failed_login_lookup_publishes_nothing_and_git_user_name_never_names_a_ref
new_world; clone_with_lock 104 container codeo-104
git -C "$clone" config user.name "Bob Builder"
STUB_USER_FAIL=1 run beat --force
assert_eq "exit" 0 "$rc"
assert_eq "silent" "" "$err"
assert_eq "no ref at all" "" "$(refs)"
assert_eq "no ref named for git user.name" "" "$(signals | grep -i 'bob\|unknown' || true)"
assert_eq "no REST put" "" "$(cat "$STUB_LOG")"
new_world; clone_with_lock 104 container codeo-104
(cd "$clone" && GIT_CONFIG_GLOBAL=/dev/null git config --unset user.name) 2>/dev/null || true
STUB_USER_FAIL=1 GIT_CONFIG_GLOBAL=/dev/null run beat --force
assert_eq "no unknown ref" "" "$(signals)"

case_desc=a_failed_login_lookup_publishes_under_the_cached_login
new_world; clone_with_lock 104 container codeo-104
run beat --force
assert_eq "cache written" alice "$(cat "$(git -C "$clone" rev-parse --path-format=absolute --git-path codeo-live-login)")"
git -C "$clone" config user.name "Bob Builder"
STUB_USER_FAIL=1 run beat --force
assert_eq "still alice's ref only" refs/codeo/live/104/alice/codeo-104 "$(refs)"
assert_contains "user line" "user: alice" "$(git -C "$origin" log -1 --format=%B refs/codeo/live/104/alice/codeo-104)"
assert_eq "no second ref" 1 "$(signals | grep -c . || true)"

case_desc=throttled_beats_ask_for_the_login_once
new_world; clone_with_lock 104 container codeo-104
run beat
run beat
run beat
assert_eq "one publish" 1 "$(signals | grep -c . || true)"
assert_eq "one login call" 1 "$(grep -c . "$STUB_LOG.user" || true)"
run beat --force
assert_eq "a forced beat asks again" 2 "$(grep -c . "$STUB_LOG.user" || true)"

case_desc=clear_with_a_cached_login_never_asks_for_it
new_world; clone_with_lock 104 container codeo-104
run beat --force
: > "$STUB_LOG.user"
run clear
assert_eq "no login call" 0 "$(grep -c . "$STUB_LOG.user" || true)"
assert_eq "ref deleted" "" "$(refs)"
new_world; clone_with_lock 104 container codeo-104
run beat --force
: > "$STUB_LOG.user"
STUB_USER_FAIL=1 STUB_DELETE_OK=1 run clear
assert_eq "no login call, REST delete included" 0 "$(grep -c . "$STUB_LOG.user" || true)"

case_desc=clear_and_others_without_a_login_do_nothing_and_stay_silent
new_world; clone_with_lock 104 container codeo-104
git -C "$origin" update-ref refs/codeo/live/104/alice/codeo-104 "$(git -C "$origin" rev-parse main)"
STUB_USER_FAIL=1 run clear
assert_eq "clear exit" 0 "$rc"
assert_eq "clear silent" "" "$err"
assert_eq "clear deleted nothing" refs/codeo/live/104/alice/codeo-104 "$(refs)"
assert_eq "clear made no REST call" "" "$(cat "$STUB_LOG")"
STUB_USER_FAIL=1 run others
assert_eq "others exit" 0 "$rc"
assert_eq "others lists nothing" "" "$out"
assert_eq "others silent" "" "$err"
STUB_USER_FAIL=1 run sweep
assert_eq "sweep exit" 0 "$rc"
assert_eq "sweep silent" "" "$err"

case_desc=fields_are_cut_and_the_machine_stays_in_its_namespace
new_world; clone_with_lock 104 container codeo-104
STUB_LOGIN="$(printf 'Al\nmachine: evil/../x%0200d' 0)" run beat --force
msg=$(git -C "$origin" log -1 --format=%B "$(only_ref)" 2>/dev/null || true)
user_lines=$(grep -c '^user:' <<< "$msg" || true)
user_value=$(sed -n 's/^user: //p' <<< "$msg")
assert_eq "one user line" 1 "$user_lines"
assert_eq "user at most 64 chars" 1 "$(( ${#user_value} <= 64 && ${#user_value} > 0 ? 1 : 0 ))"
assert_eq "user printable" "" "$(tr -d '[:print:]' <<< "$user_value")"
assert_eq "one machine line" 1 "$(grep -c '^machine:' <<< "$msg" || true)"
new_world; clone_with_lock 104 container codeo-104
CODEO_MACHINE='a/b/../c' run beat --force
# git refuses ".." in a ref name, so the label is collapsed (and each dot run replaced) to a name it accepts.
assert_eq "machine slashes" refs/codeo/live/104/alice/a-b---c "$(refs)"

case_desc=machine_label_never_forms_an_unsafe_ref_name
for label in .. .hidden x.lock; do
    new_world; clone_with_lock 104 container codeo-104
    CODEO_MACHINE=$label run beat --force
    assert_eq "label $label: exit" 0 "$rc"
    assert_eq "label $label: stderr" "" "$err"
    published=$(refs)
    assert_eq "label $label: one ref" 1 "$(grep -c . <<< "$published" || true)"
    assert_eq "label $label: valid ref" 0 "$(git check-ref-format "$published" >/dev/null 2>&1; echo $?)"
done

case_desc=machine_label_with_a_dot_at_the_64th_character_is_a_valid_ref
new_world; clone_with_lock 104 container codeo-104
long=$(printf 'a%.0s' $(seq 1 63))
CODEO_MACHINE="$long.x" run beat --force
assert_eq "exit" 0 "$rc"
assert_eq "stderr" "" "$err"
published=$(refs)
assert_eq "one ref" 1 "$(grep -c . <<< "$published" || true)"
assert_eq "valid ref" 0 "$(git check-ref-format "$published" >/dev/null 2>&1; echo $?)"

# --- failure handling --------------------------------------------------------------------------

case_desc=beat_falls_back_to_rest_when_the_push_is_refused
new_world; clone_with_lock 104 container codeo-104
printf '#!/bin/sh\nwhile read old new ref; do case "$ref" in refs/codeo/*) echo refused >&2; exit 1;; esac; done\n' > "$origin/hooks/pre-receive"
chmod +x "$origin/hooks/pre-receive"
: > "$STUB_LOG"
STUB_PUT_OK=1 run beat --force
assert_eq "exit" 0 "$rc"
assert_contains "REST put" "ref put refs/codeo/live/104/alice/codeo-104" "$(cat "$STUB_LOG")"
assert_eq "stderr" "" "$err"
: > "$STUB_LOG"
run beat --force
assert_eq "exit when both fail" 0 "$rc"
assert_eq "one stderr line" 1 "$(grep -c . <<< "$err" || true)"
assert_eq "line prefix" "live: could not publish" "${err:0:23}"

case_desc=beat_with_an_unreachable_origin_exits_0_once
new_world; clone_with_lock 104 container codeo-104
git -C "$clone" remote set-url origin /nonexistent
start=$(date +%s)
CODEO_LIVE_PUSH_TIMEOUT=2 run beat --force
elapsed=$(( $(date +%s) - start ))
assert_eq "exit" 0 "$rc"
assert_eq "one stderr line" 1 "$(grep -c . <<< "$err" || true)"
assert_eq "within timeout + 8s" 1 "$(( elapsed <= 10 ? 1 : 0 ))"

# timeout_stubs <name>...: a directory with the logging stand-in under each name, a PATH of it ahead of the
# system's without timeout and gtimeout, and an empty log; sets stub_path and timeout_log.
timeout_stubs() {
    local d="$scratch_root/stubs.$RANDOM" n
    mkdir -p "$d"
    for n in "$@"; do ln -s "$plugin_src/tests/fixtures/stub-timeout.sh" "$d/$n"; done
    stub_path="$d:$(path_without "$d.mirror" timeout gtimeout)"
    timeout_log="$d.log"
    : > "$timeout_log"
}

case_desc=beat_bounds_with_gtimeout_when_timeout_is_absent
new_world; clone_with_lock 104 container codeo-104
timeout_stubs gtimeout
PATH=$stub_path TIMEOUT_STUB_LOG=$timeout_log CODEO_LIVE_PUSH_TIMEOUT=7 run beat --force
assert_eq "exit" 0 "$rc"
assert_eq "bounded by gtimeout" 1 "$([[ $(grep -c '^gtimeout 7 ' "$timeout_log" || true) -ge 1 ]] && echo 1 || echo 0)"
assert_eq "timeout never called" 0 "$(grep -c '^timeout ' "$timeout_log" || true)"

case_desc=beat_publishes_without_a_timeout_binary
new_world; clone_with_lock 104 container codeo-104
timeout_stubs
PATH=$stub_path run beat --force
assert_eq "exit" 0 "$rc"
assert_eq "stderr" "" "$err"
assert_eq "published" 1 "$([[ -n $(signals) ]] && echo 1 || echo 0)"

case_desc=beat_prefers_timeout
new_world; clone_with_lock 104 container codeo-104
timeout_stubs timeout gtimeout
PATH=$stub_path TIMEOUT_STUB_LOG=$timeout_log CODEO_LIVE_PUSH_TIMEOUT=7 run beat --force
assert_eq "exit" 0 "$rc"
assert_eq "bounded by timeout" 1 "$([[ $(grep -c '^timeout 7 ' "$timeout_log" || true) -ge 1 ]] && echo 1 || echo 0)"
assert_eq "gtimeout never called" 0 "$(grep -c '^gtimeout ' "$timeout_log" || true)"

case_desc=beat_does_not_stall_on_a_hung_login_lookup
new_world; clone_with_lock 104 container codeo-104
git -C "$clone" config user.name "Bob Builder"
start=$(date +%s)
rm -f "$STUB_LOG.hang"
STUB_USER_HANG=1 CODEO_LIVE_PUSH_TIMEOUT=1 run beat --force
elapsed=$(( $(date +%s) - start ))
ticks=$(grep -c tick "$STUB_LOG.hang" || true)
assert_eq "exit" 0 "$rc"
# The hung stub ticks five times a second until killed: the one-second timeout allows about 5, a fall-back to the default 8 s allows 40.
assert_eq "the lookup stopped at the timeout, not the default ($ticks ticks)" 1 "$(( ticks >= 1 && ticks < 20 ? 1 : 0 ))"
assert_eq "within 10s" 1 "$(( elapsed <= 10 ? 1 : 0 ))"
assert_eq "nothing published without a login" "" "$(signals)"

case_desc=beat_and_clear_skip_the_pre_push_hook
new_world; clone_with_lock 104 container codeo-104
printf '#!/bin/sh\ntouch "%s/pre-push-ran"\nexit 1\n' "$scratch_root" > "$clone/.git/hooks/pre-push"
chmod +x "$clone/.git/hooks/pre-push"
rm -f "$scratch_root/pre-push-ran"
: > "$STUB_LOG"
run beat --force
assert_eq "ref published by push" 1 "$([[ -n $(ref_sha refs/codeo/live/104/alice/codeo-104) ]] && echo 1 || echo 0)"
assert_eq "no REST fallback" "" "$(cat "$STUB_LOG")"
run clear
assert_eq "ref cleared by push" "" "$(refs)"
assert_eq "hook never ran" no "$([[ -e $scratch_root/pre-push-ran ]] && echo yes || echo no)"

# --- clear -------------------------------------------------------------------------------------

case_desc=clear_deletes_the_ref_and_the_stamp
new_world; clone_with_lock 104 container codeo-104
run beat --force
stamp=$(git -C "$clone" rev-parse --path-format=absolute --git-path codeo-live-beat)
assert_eq "stamp written" yes "$([[ -e $stamp ]] && echo yes || echo no)"
run clear
assert_eq "exit" 0 "$rc"
assert_eq "ref gone" "" "$(refs)"
assert_eq "stamp gone" no "$([[ -e $stamp ]] && echo yes || echo no)"

case_desc=clear_of_a_missing_ref_exits_0
new_world; clone_with_lock 104 container codeo-104
STUB_DELETE_OK=1 run clear
assert_eq "exit" 0 "$rc"
assert_eq "silent" "" "$err"
printf '#!/bin/sh\nwhile read old new ref; do case "$ref" in refs/codeo/*) exit 1;; esac; done\n' > "$origin/hooks/pre-receive"
chmod +x "$origin/hooks/pre-receive"
run clear
assert_eq "exit when the fallback fails too" 0 "$rc"
assert_eq "one stderr line" 1 "$(grep -c . <<< "$err" || true)"

# --- fetch and list ----------------------------------------------------------------------------

case_desc=fetch_then_list_shows_a_live_session_from_another_clone
new_world; clone_with_lock 104 container codeo-104
run beat --force
other=$(clone_of "$origin")
live "$other" fetch
tsv=$(live "$other" list --tsv)
assert_contains "row" "$(printf '104\talice\tcodeo-104\tcontainer\t')" "$tsv"
age=${tsv##*$'\t'}
assert_eq "age <= 60" 1 "$(( age >= 0 && age <= 60 ? 1 : 0 ))"
assert_contains "human" "#104  alice on codeo-104 (container), " "$(live "$other" list)"

case_desc=list_hides_an_expired_signal_and_shows_it_again_inside_the_ttl
new_world
other=$(clone_of "$origin")
now=$(date +%s)
plant refs/codeo/live/1/alice/old "$(signal 1 alice old container $((now - 1000)))"
plant refs/codeo/live/2/alice/young "$(signal 2 alice young container $((now - 800)))"
live "$other" fetch
tsv=$(live "$other" list --tsv)
assert_not_contains "1000 s hidden" "1"$'\t'alice "$tsv"
assert_contains "800 s shown" "2"$'\t'alice$'\t'young "$tsv"
plant refs/codeo/live/3/alice/short "$(signal 3 alice short container $((now - 70)))"
plant refs/codeo/live/4/alice/fresh "$(signal 4 alice fresh container $((now - 30)))"
live "$other" fetch
tsv=$(CODEO_LIVE_TTL_SECONDS=60 live "$other" list --tsv)
assert_not_contains "ttl 60 hides 70 s" "3"$'\t'alice "$tsv"
assert_contains "ttl 60 shows 30 s" "4"$'\t'alice$'\t'fresh "$tsv"

case_desc=list_treats_a_future_beat_within_60s_as_age_0_and_skips_over_60s
new_world
other=$(clone_of "$origin")
now=$(date +%s)
plant refs/codeo/live/5/alice/ahead "$(signal 5 alice ahead local $((now + 45)))"
plant refs/codeo/live/6/alice/too-far "$(signal 6 alice too-far local $((now + 65)))"
live "$other" fetch
assert_eq "only <=60s future beat listed at age 0" "$(printf '5\talice\tahead\tlocal\t0')" "$(live "$other" list --tsv)"

case_desc=list_skips_a_beat_further_ahead_than_60s_or_ttl
new_world
other=$(clone_of "$origin")
now=$(date +%s)
plant refs/codeo/live/5/alice/far "$(signal 5 alice far local $((now + 1000)))"
plant refs/codeo/live/6/alice/near "$(signal 6 alice near local $((now + 50)))"
live "$other" fetch
assert_eq "only the near one, age 0" "$(printf '6\talice\tnear\tlocal\t0')" "$(live "$other" list --tsv)"
plant refs/codeo/live/7/alice/over "$(signal 7 alice over local $((now + 50)))"
plant refs/codeo/live/8/alice/under "$(signal 8 alice under local $((now + 20)))"
live "$other" fetch
tsv=$(CODEO_LIVE_TTL_SECONDS=30 live "$other" list --tsv)
assert_not_contains "ttl 30 hides +50 s" "7"$'\t'alice "$tsv"
assert_contains "ttl 30 shows +20 s" "8"$'\t'alice$'\t'under "$tsv"

case_desc=list_cleans_hostile_fields_and_skips_unknown_hosts
new_world
other=$(clone_of "$origin")
now=$(date +%s)
plant refs/codeo/live/8/ev-il--31m-x/m-ach "$(signal 8 "$(printf 'ev\til\033[31m@x')" "$(printf 'm\tach')" local "$now")"
plant refs/codeo/live/9/alice/evil "$(signal 9 alice evil evil "$now")"
plant refs/codeo/live/10/alice/bad "$(signal 12x alice bad local "$now")"
plant refs/codeo/live/11/alice/good "$(signal 11 alice good web "$now")"
live "$other" fetch
tsv=$(live "$other" list --tsv)
assert_eq "two signals survive" 1 "$(( $(grep -c . <<< "$tsv") == 2 ? 1 : 0 ))"
assert_eq "every line has 5 columns" "" "$(awk -F'\t' 'NF != 5' <<< "$tsv")"
assert_eq "no ESC byte" 0 "$(printf '%s' "$tsv" | grep -c $'\033' || true)"
assert_not_contains "evil host omitted" "evil"$'\t'evil "$tsv"
assert_not_contains "bad issue omitted" "12x" "$tsv"
assert_contains "hostile signal kept, cleaned" "8"$'\t'"ev il [31m-x"$'\t'"m ach"$'\t'local "$tsv"
assert_contains "good signal kept" "11"$'\t'alice$'\t'good$'\t'web "$tsv"

case_desc=list_skips_a_malformed_signal
new_world
other=$(clone_of "$origin")
plant refs/codeo/live/6/alice/nobeat "$(printf 'codeo live signal\n\nissue: 6\nuser: alice\nmachine: nobeat\nhost: local')"
plant refs/codeo/live/7/alice/soon "$(signal 7 alice soon local soon)"
live "$other" fetch
assert_eq "nothing listed" "" "$(live "$other" list --tsv)"
live "$other" list > /dev/null
assert_eq "human exit" 0 "$?"

case_desc=list_skips_zero_padded_beat_and_issue_and_keeps_the_rest
new_world
other=$(clone_of "$origin")
now=$(date +%s)
plant refs/codeo/live/1/alice/first "$(signal 1 alice first local "$now")"
plant refs/codeo/live/2/alice/badbeat "$(signal 2 alice badbeat local "0$now")"
plant refs/codeo/live/2/alice/badissue "$(signal 0104 alice badissue local "$now")"
plant refs/codeo/live/3/alice/last "$(signal 3 alice last local "$now")"
live "$other" fetch
rc=0
tsv=$(live "$other" list --tsv) || rc=$?
assert_eq "list exit" 0 "$rc"
assert_eq "only issues 1 and 3" "$(printf '1\talice\tfirst\tlocal\n3\talice\tlast\tlocal')" "$(cut -f1-4 <<< "$tsv")"
assert_eq "ages are small" "" "$(cut -f5 <<< "$tsv" | grep -vE '^([0-9]|[1-5][0-9]|60)$' || true)"

case_desc=concurrent_forced_beats_do_not_share_a_message_file
new_world; clone_with_lock 104 container codeo-104
for round in 1 2 3 4 5 6 7 8 9 10; do
    n1=$(next_n) n2=$(next_n)
    CODEO_MACHINE=m1 live_as "$n1" "$clone" beat --force 2> "$scratch_root/err1" > /dev/null & pid1=$!
    CODEO_MACHINE=m2 live_as "$n2" "$clone" beat --force 2> "$scratch_root/err2" > /dev/null & pid2=$!
    rc1=0 rc2=0
    wait "$pid1" || rc1=$?
    wait "$pid2" || rc2=$?
    assert_eq "round $round exits" "0 0" "$rc1 $rc2"
    assert_eq "round $round stderr" "" "$(cat "$scratch_root/err1" "$scratch_root/err2")"
done
assert_eq "both refs exist" 2 "$(refs | grep -c .)"
assert_eq "no message file left" "" "$(ls "$clone/.git" | grep '^codeo-live-message' || true)"

# The bound: at most one of two simultaneous beats may be refused (scripts/live.sh header, "Limits worth
# knowing"), so a round passes when the ref changed. Each beat gets its own commit date, allocated here in the
# parent shell, so the two commits are never byte-identical.
case_desc=two_simultaneous_beats_from_one_checkout_leave_a_fresh_signal
new_world; clone_with_lock 104 container codeo-104
for round in 1 2 3 4 5 6 7 8 9 10; do
    before=$(ref_sha refs/codeo/live/104/alice/codeo-104) # empty before round 1
    n1=$(next_n) n2=$(next_n)
    live_as "$n1" "$clone" beat --force 2> "$scratch_root/err1" > /dev/null & pid1=$!
    live_as "$n2" "$clone" beat --force 2> "$scratch_root/err2" > /dev/null & pid2=$!
    rc1=0 rc2=0
    wait "$pid1" || rc1=$?
    wait "$pid2" || rc2=$?
    assert_eq "round $round exits" "0 0" "$rc1 $rc2"
    assert_eq "round $round: distinct dates" 2 "$(tail -n 2 "$scratch_root/dates.log" | sort -u | grep -c .)"
    after=$(ref_sha refs/codeo/live/104/alice/codeo-104)
    published=$([[ -n $after && $after != "$before" ]] && echo 1 || echo 0)
    if [[ $published != 1 ]]; then
        commit=$(git -C "$origin" log -1 --format='%ct %B' refs/codeo/live/104/alice/codeo-104 2>&1 | tr '\n' ' ' || true)
        echo "FAIL $case_desc — round $round diagnostics: n1=$n1 n2=$n2 before=$before after=$after" \
            "err1=[$(cat "$scratch_root/err1")] err2=[$(cat "$scratch_root/err2")] commit=$commit"
    fi
    assert_eq "round $round published" 1 "$published"
    for f in err1 err2; do
        e=$(cat "$scratch_root/$f")
        [[ -z $e || $e == "live: could not publish"* ]] || {
            echo "FAIL $case_desc: round $round $f: [$e]"
            failures=$((failures + 1))
        }
    done
done
assert_eq "one ref" "refs/codeo/live/104/alice/codeo-104" "$(refs)"
run fetch
run list --tsv
assert_eq "one line" 1 "$(grep -c . <<< "$out")"
age=$(cut -f5 <<< "$out")
[[ $age =~ ^([0-9]|[1-5][0-9]|60)$ ]] || {
    echo "FAIL $case_desc: age [$age] is not fresh"
    failures=$((failures + 1))
}

case_desc=fetch_prunes_a_cleared_signal
new_world; clone_with_lock 104 container codeo-104
run beat --force
other=$(clone_of "$origin")
live "$other" fetch
assert_contains "visible before" "104" "$(live "$other" list --tsv)"
run clear
live "$other" fetch
assert_eq "empty after" "" "$(live "$other" list --tsv)"

# --- one signal per login and machine ----------------------------------------------------------

# Two clones of one origin, one lock each, the stub login alice then bob, one machine label.
two_logins() {
    new_world
    clone_with_lock 12 container shared-vol
    clone2=$(clone_of "$origin")
    git -C "$clone2" checkout -q feat/x
    printf 'issue:   12\nbranch:  feat/x\nstarted: 2026-11-15\nhost:    container\nvolume:  shared-vol\n' > "$clone2/.codeo/active"
    run beat --force
    STUB_LOGIN=bob live "$clone2" beat --force
}

case_desc=two_logins_two_signals
two_logins
assert_eq "two refs" "$(printf 'refs/codeo/live/12/alice/shared-vol\nrefs/codeo/live/12/bob/shared-vol')" "$(refs)"
other=$(clone_of "$origin")
live "$other" fetch
assert_eq "two rows" "$(printf '12\talice\tshared-vol\n12\tbob\tshared-vol')" "$(live "$other" list --tsv | cut -f1-3 | sort)"
alice_sha=$(ref_sha refs/codeo/live/12/alice/shared-vol)
STUB_LOGIN=bob live "$clone2" beat --force
assert_eq "bob's beat leaves alice's sha" "$alice_sha" "$(ref_sha refs/codeo/live/12/alice/shared-vol)"

case_desc=clear_leaves_other_login
two_logins
run clear
assert_eq "only bob remains" refs/codeo/live/12/bob/shared-vol "$(refs)"
other=$(clone_of "$origin")
live "$other" fetch
assert_eq "bob's row remains" "$(printf '12\tbob\tshared-vol')" "$(live "$other" list --tsv | cut -f1-3)"

case_desc=list_ignores_mismatched_ref_paths_and_legacy_two_segment_refs
new_world; clone_with_lock 12 container codeo-12
now=$(date +%s)
plant refs/codeo/live/12/codeo-12 "$(signal 12 carol codeo-12 container "$now")"
plant refs/codeo/live/99/alice/box-a "$(signal 12 alice box-a container "$now")"
plant refs/codeo/live/12/mallory/box-a "$(signal 12 alice box-a container "$now")"
plant refs/codeo/live/12/alice/box-b "$(signal 12 alice box-a container "$now")"
plant refs/codeo/live/12/Alice/box-a "$(signal 12 alice box-a container "$now")"
other=$(clone_of "$origin")
live "$other" fetch
assert_eq "only exact ref-bound signal listed (case-insensitive login)" "$(printf '12\talice\tbox-a')" "$(live "$other" list --tsv | cut -f1-3)"

case_desc=clear_leaves_old_layout_ref
new_world; clone_with_lock 12 container codeo-12
plant refs/codeo/live/12/codeo-12 "$(signal 12 carol codeo-12 container "$(date +%s)")"
run beat --force
run clear
assert_eq "old ref stays" refs/codeo/live/12/codeo-12 "$(refs)"

case_desc=login_with_odd_characters_is_a_valid_ref
new_world; clone_with_lock 12 container codeo-12
STUB_LOGIN='a b@c' run beat --force
assert_eq "label a-b-c" refs/codeo/live/12/a-b-c/codeo-12 "$(refs)"
assert_eq "stderr" "" "$err"

# --- web session -------------------------------------------------------------------------------

heads() { git -C "$origin" for-each-ref --format='%(refname)' refs/heads/codeo-live/; }

case_desc=web_beat_publishes_a_branch_not_a_live_ref
new_world; clone_with_lock 104 web abcdef0123456789
feat_before=$(git -C "$origin" rev-parse refs/heads/feat/x)
run beat --force
assert_eq "exit" 0 "$rc"
assert_eq "no live ref" "" "$(refs)"
assert_eq "branch" refs/heads/codeo-live/104/alice/web-abcdef01 "$(heads)"
assert_eq "feature branch untouched" "$feat_before" "$(git -C "$origin" rev-parse refs/heads/feat/x)"
assert_not_contains "no ref put" "ref put" "$(cat "$STUB_LOG")"

case_desc=web_beat_replaces_its_branch_by_force
new_world; clone_with_lock 104 web abcdef0123456789
run beat --force
run beat --force
assert_eq "history length" 1 "$(git -C "$origin" rev-list --count refs/heads/codeo-live/104/alice/web-abcdef01 2>/dev/null || true)"

case_desc=web_clear_deletes_nothing
new_world; clone_with_lock 104 web abcdef0123456789
run beat --force
run clear
assert_eq "exit" 0 "$rc"
assert_eq "branch stays" refs/heads/codeo-live/104/alice/web-abcdef01 "$(heads)"
assert_eq "stamp" no "$([[ -e $(git -C "$clone" rev-parse --path-format=absolute --git-path codeo-live-beat) ]] && echo yes || echo no)"
assert_not_contains "no ref delete" "ref delete" "$(cat "$STUB_LOG")"

case_desc=fetch_maps_web_branches_to_signals
new_world; clone_with_lock 105 container codeo-105
run beat --force
clone_with_lock 104 web abcdef0123456789
run beat --force
other=$(clone_of "$origin")
live "$other" fetch
assert_eq "both listed" "$(printf '104\talice\tweb-abcdef01\tweb\n105\talice\tcodeo-105\tcontainer')" "$(live "$other" list --tsv | cut -f1-4)"
git -C "$origin" update-ref -d refs/codeo/live/105/alice/codeo-105
live "$other" fetch
assert_eq "only web remains" "$(printf '104\talice\tweb-abcdef01\tweb')" "$(live "$other" list --tsv | cut -f1-4)"

case_desc=web_signal_subject_says_skip_ci_and_others_do_not
new_world; clone_with_lock 105 container codeo-105
run beat --force
clone_with_lock 104 web abcdef0123456789
run beat --force
assert_eq "web subject" "codeo live signal [skip ci]" "$(git -C "$origin" log -1 --format=%s refs/heads/codeo-live/104/alice/web-abcdef01)"
assert_eq "container subject" "codeo live signal" "$(git -C "$origin" log -1 --format=%s refs/codeo/live/105/alice/codeo-105)"
other=$(clone_of "$origin")
live "$other" fetch
assert_eq "both listed" "$(printf '104\talice\tweb-abcdef01\tweb\n105\talice\tcodeo-105\tcontainer')" "$(live "$other" list --tsv | cut -f1-4)"

case_desc=fetch_survives_a_web_and_a_container_signal_with_equal_labels
new_world
now=$(date +%s)
plant refs/codeo/live/104/alice/same "$(signal 104 alice same container "$now")"
plant refs/heads/codeo-live/104/bob/same "$(signal 104 bob same web "$now")"
other=$(clone_of "$origin")
rc=0; live "$other" fetch 2> /dev/null || rc=$?
assert_eq "fetch exit" 0 "$rc"
tsv=$(live "$other" list --tsv | cut -f1-4)
assert_contains "container row" "$(printf '104\talice\tsame\tcontainer')" "$tsv"
assert_contains "web row" "$(printf '104\tbob\tsame\tweb')" "$tsv"

case_desc=fetch_prunes_a_web_copy_the_old_refspec_left_in_refs_codeo_live
new_world
plant refs/heads/codeo-live/104/bob/web-old "$(signal 104 bob web-old web "$(date +%s)")"
other=$(clone_of "$origin")
git -C "$other" fetch -q origin '+refs/heads/codeo-live/*:refs/codeo/live/*'
live "$other" fetch
assert_eq "no web copy in the container namespace" "" "$(git -C "$other" for-each-ref refs/codeo/live/)"
assert_contains "row still listed" "$(printf '104\tbob\tweb-old\tweb')" "$(live "$other" list --tsv | cut -f1-4)"

case_desc=web_push_refused_warns_once_and_does_not_fall_back
new_world; clone_with_lock 104 web abcdef0123456789
mkdir -p "$origin/hooks"
printf '#!/bin/sh\nwhile read old new ref; do case $ref in refs/heads/codeo-live/*) echo refused >&2; exit 1;; esac; done\n' > "$origin/hooks/pre-receive"
chmod +x "$origin/hooks/pre-receive"
run beat --force
assert_eq "exit" 0 "$rc"
assert_eq "one line" 1 "$(grep -c . <<< "$err")"
assert_contains "warning" "live: could not publish" "$err"
assert_not_contains "no ref put" "ref put" "$(cat "$STUB_LOG")"

# --- web machine label and user ----------------------------------------------------------------

web_msg() { git -C "$origin" log -1 --format=%B "$1" 2>/dev/null || true; }

case_desc=web_machine_from_the_lock_session_strips_a_cse_prefix
new_world; clone_with_lock 104 web cse_abcdef0123456789
run beat --force
assert_eq "branch" refs/heads/codeo-live/104/alice/web-abcdef01 "$(heads)"
assert_contains "machine" "machine: web-abcdef01" "$(web_msg refs/heads/codeo-live/104/alice/web-abcdef01)"
new_world; clone_with_lock 104 web session_abcdef0123456789
run beat --force
assert_eq "session_ prefix" refs/heads/codeo-live/104/alice/web-abcdef01 "$(heads)"

case_desc=web_machine_from_the_environment_when_the_lock_has_none
new_world; clone_with_lock 104 web unknown
CLAUDE_CODE_REMOTE_SESSION_ID=cse_0123456789abcdef run beat --force
assert_eq "branch" refs/heads/codeo-live/104/alice/web-01234567 "$(heads)"

case_desc=lock_session_wins_over_the_environment
new_world; clone_with_lock 104 web abcdef0123456789
CLAUDE_CODE_REMOTE_SESSION_ID=cse_ffffffffffff run beat --force
assert_eq "branch" refs/heads/codeo-live/104/alice/web-abcdef01 "$(heads)"

case_desc=web_machine_short_id_and_none
new_world; clone_with_lock 104 web unknown
CLAUDE_CODE_REMOTE_SESSION_ID=cse_ab run beat --force
assert_eq "short" refs/heads/codeo-live/104/alice/web-ab "$(heads)"
new_world; clone_with_lock 104 web unknown
run beat --force
assert_eq "hostname" "refs/heads/codeo-live/104/alice/$host_label" "$(heads)"

case_desc=two_web_sessions_on_one_issue_publish_two_branches
new_world; clone_with_lock 104 web abcdef0123456789
run beat --force
rm -f "$(git -C "$clone" rev-parse --path-format=absolute --git-path codeo-live-machine)"  # a second checkout has no saved label
clone_with_lock 104 web 1234567890abcdef
run beat --force
assert_eq "two branches" 2 "$(heads | grep -c .)"

case_desc=web_label_stays_when_the_session_id_changes
new_world; clone_with_lock 104 web abcdef0123456789
run beat --force
clone_with_lock 104 web 99999999aaaaaaaa
run beat --force
assert_eq "one branch" refs/heads/codeo-live/104/alice/web-abcdef01 "$(heads)"

case_desc=web_clear_keeps_the_label
new_world; clone_with_lock 104 web abcdef0123456789
run beat --force
run clear
[[ -f "$(git -C "$clone" rev-parse --path-format=absolute --git-path codeo-live-machine)" ]] && label_kept=yes || label_kept=no
assert_eq "label file kept" yes "$label_kept"
clone_with_lock 104 web 99999999aaaaaaaa
run beat --force
assert_eq "one branch" refs/heads/codeo-live/104/alice/web-abcdef01 "$(heads)"

case_desc=codeo_machine_is_not_saved_as_the_web_label
new_world; clone_with_lock 104 web abcdef0123456789
CODEO_MACHINE=boxA run beat --force
run beat --force
assert_contains "env label" "104/alice/boxA" "$(heads)"
assert_contains "web label" "104/alice/web-abcdef01" "$(heads)"

case_desc=a_saved_label_with_unsafe_text_is_ignored
new_world; clone_with_lock 104 web abcdef0123456789
printf 'a b;c\n' > "$(git -C "$clone" rev-parse --path-format=absolute --git-path codeo-live-machine)"
run beat --force
assert_eq "branch" refs/heads/codeo-live/104/alice/web-abcdef01 "$(heads)"

case_desc=user_env_login_is_ignored_outside_a_web_session
new_world; clone_with_lock 104 container codeo-104
CODEO_GITHUB_LOGIN=bob run beat --force
msg=$(web_msg refs/codeo/live/104/alice/codeo-104)
assert_contains "resolver login" "user: alice" "$msg"
[[ $msg != *"user: bob"* ]] || { echo "FAIL: $case_desc — the variable named the user"; failures=$((failures + 1)); }

case_desc=web_user_without_a_login_publishes_nothing_whatever_the_assignee_or_git_user
new_world; clone_with_lock 104 web abcdef0123456789
git -C "$clone" config user.name "Bob Builder"
STUB_USER_FAIL=1 STUB_ASSIGNEE=carol run beat --force
assert_eq "exit" 0 "$rc"
assert_eq "silent" "" "$err"
assert_eq "no branch" "" "$(heads)"
new_world; clone_with_lock 104 web abcdef0123456789
git -C "$clone" config user.name "Claude"
STUB_USER_FAIL=1 run beat --force
assert_eq "no unknown branch" "" "$(heads)"
assert_eq "nothing under refs/codeo/live" "" "$(refs)"

case_desc=local_lock_in_a_web_session_publishes_as_web
new_world; clone_with_lock 104 local
CLAUDE_CODE_REMOTE=true CLAUDE_CODE_REMOTE_SESSION_ID=cse_abcdef0123456789 run beat --force
assert_contains "web signal" "host: web" "$(web_msg refs/heads/codeo-live/104/alice/web-abcdef01)"
assert_eq "nothing under refs/codeo/live" "" "$(refs)"
assert_not_contains "no REST put" "ref put" "$(cat "$STUB_LOG")"

case_desc=container_lock_in_a_web_session_publishes_as_web
new_world; clone_with_lock 104 container codeo-104
CLAUDE_CODE_REMOTE=true CLAUDE_CODE_REMOTE_SESSION_ID=cse_abcdef0123456789 run beat --force
assert_contains "web signal" "host: web" "$(web_msg refs/heads/codeo-live/104/alice/web-abcdef01)"
assert_eq "nothing under refs/codeo/live" "" "$(refs)"
assert_not_contains "no REST put" "ref put" "$(cat "$STUB_LOG")"

case_desc=local_lock_outside_a_web_session_stays_local
new_world; clone_with_lock 104 local
run beat --force
assert_contains "local signal" "host: local" "$(web_msg "$(git -C "$origin" for-each-ref --format='%(refname)' refs/codeo/live/ | head -n 1)")"
assert_eq "no web branch" "" "$(git -C "$origin" for-each-ref refs/heads/codeo-live/)"

# --- sweep -------------------------------------------------------------------------------------

case_desc=sweep_deletes_this_issues_web_branches_only
new_world; clone_with_lock 10 container codeo-10
for r in refs/heads/codeo-live/10/alice/web-a refs/heads/codeo-live/10/alice/web-b refs/heads/codeo-live/104/alice/web-c refs/heads/codeo-live/11/alice/web-d refs/codeo/live/10/codeo-10; do
    plant "$r" "x"
done
run sweep
assert_eq "exit" 0 "$rc"
assert_eq "stderr" "" "$err"
assert_eq "heads left" "$(printf 'refs/heads/codeo-live/104/alice/web-c\nrefs/heads/codeo-live/11/alice/web-d')" "$(heads)"
assert_eq "container signal kept" refs/codeo/live/10/codeo-10 "$(refs)"

case_desc=sweep_from_a_web_session_deletes_nothing
new_world; clone_with_lock 104 web abcdef0123456789
plant refs/heads/codeo-live/104/alice/web-a "x"
run sweep
assert_eq "exit" 0 "$rc"
assert_eq "branch stays" refs/heads/codeo-live/104/alice/web-a "$(heads)"
assert_eq "stderr" "" "$err"

case_desc=sweep_without_a_lock_deletes_nothing
new_world
plant refs/heads/codeo-live/104/alice/web-a "x"
run sweep
assert_eq "exit" 0 "$rc"
assert_eq "branch stays" refs/heads/codeo-live/104/alice/web-a "$(heads)"
assert_eq "stderr" "" "$err"

case_desc=sweep_with_a_refused_delete_warns_once_and_exits_0
new_world; clone_with_lock 104 container codeo-104
plant refs/heads/codeo-live/104/alice/web-a "x"
mkdir -p "$origin/hooks"
printf '#!/bin/sh\nwhile read old new ref; do case $new in 0*) echo refused >&2; exit 1;; esac; done\n' > "$origin/hooks/pre-receive"
chmod +x "$origin/hooks/pre-receive"
run sweep
assert_eq "exit" 0 "$rc"
assert_eq "one line" 1 "$(grep -c . <<< "$err")"
assert_contains "warning" "live: could not sweep" "$err"
assert_eq "branch stays" refs/heads/codeo-live/104/alice/web-a "$(heads)"

case_desc=sweep_with_nothing_to_delete_is_quiet
new_world; clone_with_lock 104 container codeo-104
plant refs/heads/codeo-live/11/alice/web-d "x"
run sweep
assert_eq "exit" 0 "$rc"
assert_eq "stderr" "" "$err"
assert_eq "stdout" "" "$out"
assert_eq "branch stays" refs/heads/codeo-live/11/alice/web-d "$(heads)"

case_desc=sweep_leaves_other_login
new_world; clone_with_lock 104 container codeo-104
plant refs/heads/codeo-live/104/alice/web-a "$(signal 104 alice web-a web 1)"
plant refs/heads/codeo-live/104/bob/web-b "$(signal 104 bob web-b web 1)"
run sweep
assert_eq "exit" 0 "$rc"
assert_eq "stderr" "" "$err"
assert_eq "only bob's left" refs/heads/codeo-live/104/bob/web-b "$(heads)"

case_desc=sweep_leaves_an_old_layout_branch_alone
new_world; clone_with_lock 104 container codeo-104
plant refs/heads/codeo-live/104/web-old "$(signal 104 alice web-old web 1)"
run sweep
assert_eq "exit" 0 "$rc"
assert_eq "stderr" "" "$err"
assert_eq "stays" refs/heads/codeo-live/104/web-old "$(heads)"

case_desc=sweep_leaves_other_issue
new_world; clone_with_lock 104 container codeo-104
plant refs/heads/codeo-live/11/alice/web-a "$(signal 11 alice web-a web 1)"
plant refs/heads/codeo-live/11/web-old "$(signal 11 alice web-old web 1)"
run sweep
assert_eq "exit" 0 "$rc"
assert_eq "both stay" "$(printf 'refs/heads/codeo-live/11/alice/web-a\nrefs/heads/codeo-live/11/web-old')" "$(heads)"

# --- others ------------------------------------------------------------------------------------

case_desc=others_excludes_self
new_world; clone_with_lock 104 container codeo-104
run beat --force
now=$(date +%s)
plant refs/codeo/live/104/bob/m-bob "$(signal 104 bob m-bob container $((now - 30)))"
plant refs/codeo/live/105/carol/m-c "$(signal 105 carol m-c container $((now - 30)))"
run others
assert_eq "exit" 0 "$rc"
assert_eq "stderr" "" "$err"
assert_eq "one row" 1 "$(grep -c . <<< "$out")"
assert_contains "bob" "$(printf 'bob\tm-bob\tcontainer\t')" "$out"
assert_not_contains "not self" alice "$out"
assert_not_contains "not another issue" carol "$out"

case_desc=others_includes_same_login_other_machine
new_world; clone_with_lock 104 container codeo-104
run beat --force
now=$(date +%s)
plant refs/codeo/live/104/alice/laptop "$(signal 104 alice laptop local $((now - 30)))"
run others
assert_eq "exit" 0 "$rc"
assert_contains "row" "$(printf 'alice\tlaptop\tlocal\t')" "$out"
assert_not_contains "not own machine" codeo-104 "$out"

case_desc=others_empty_exit_0
new_world; clone_with_lock 104 container codeo-104
run beat --force
run others
assert_eq "exit" 0 "$rc"
assert_eq "stdout" "" "$out"
assert_eq "stderr" "" "$err"

case_desc=others_fetch_failure_exit_1
new_world; clone_with_lock 104 container codeo-104
git -C "$clone" remote set-url origin "$scratch_root/no-such-origin"
run others
assert_eq "exit" 1 "$rc"
assert_eq "stdout" "" "$out"
assert_eq "one live line" 1 "$(grep -c '^live: ' <<< "$err")"


# --- the lease's checkout label is the signal's machine label ---------------------------------------

# The machine a beat published, whichever namespace it went to, and the label a lease taken in the
# same checkout records: intake.sh lease_who is codeo_machine_label of codeo_effective_host.
signal_machine() {
    local ref
    ref=$(git -C "$origin" for-each-ref --format='%(refname)' refs/codeo/live/ refs/heads/codeo-live/ | head -n 1)
    [[ -z $ref ]] || git -C "$origin" log -1 --format=%B "$ref" | sed -n 's/^machine: //p'
}
label_case() { # <name> <lock host> <lock extra> <env assignments...>
    local name=$1 host=$2 extra=$3 want
    shift 3
    case_desc=lease_label_equals_signal_label_$name
    new_world; clone_with_lock 104 "$host" "$extra"
    case $name in
        sandbox_lock) printf 'sandbox: my-sbx\n' >> "$clone/.codeo/active" ;;
        saved_web_label) printf 'saved-label\n' > "$clone/.git/codeo-live-machine" ;;
    esac
    env "$@" bash -c 'cd "$1" && bash "$2/scripts/live.sh" beat --force' _ "$clone" "$plugin"
    want=$(signal_machine)
    [[ -n $want ]] || { echo "FAIL: $case_desc — no signal published"; failures=$((failures + 1)); }
    assert_eq "labels agree" "$want" "$(env "$@" bash -c 'cd "$1" && source "$2/lib/env.sh"; source "$2/lib/machine.sh"; codeo_machine_label "$(codeo_effective_host)"' _ "$clone" "$plugin")"
}
label_case container_volume container codeo-104 X=1
label_case sandbox_lock container "" X=1
label_case web_lock web abcdef0123456789 X=1
label_case local_lock_in_web_session local "" CLAUDE_CODE_REMOTE=true CLAUDE_CODE_REMOTE_SESSION_ID=cse_abcdef0123456789
label_case container_lock_in_web_session container codeo-104 CLAUDE_CODE_REMOTE=true CLAUDE_CODE_REMOTE_SESSION_ID=cse_abcdef0123456789
label_case codeo_machine_set container codeo-104 CODEO_MACHINE=my-box
label_case saved_web_label web abcdef0123456789 X=1
label_case plain_local local "" X=1

if ((failures)); then
    echo "$failures assertion(s) failed"
    exit 1
fi
echo "all cases passed"
