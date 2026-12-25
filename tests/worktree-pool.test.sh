#!/usr/bin/env bash
# Tests for Phase 4 (#594): pool host capability tags, capability/--host routing, workspace.* config validation,
# and OS-neutral native git-worktree issue workspaces (Linux and macOS portable).
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/codeo-wt-pool.XXXXXX")
trap 'rm -rf "$work"' EXIT

export LC_ALL=C

failed=0
pass_count=0
fail() {
    echo "FAIL ($cur_test): $*" >&2
    failed=1
}
run_case() {
    cur_test=$1
    local before=$failed
    "$1"
    if [[ $failed -eq $before ]]; then
        pass_count=$((pass_count + 1))
    fi
}

# Build a stub bin directory with gh returning a controllable login and tracking comment log.
make_stub_bin() {
    local d=$1
    mkdir -p "$d"
    cat >"$d/gh" <<'STUB'
#!/usr/bin/env bash
if [[ "${1:-}" == api && "${2:-}" == user ]]; then
    echo "${STUB_GH_LOGIN:-alice}"
    exit 0
fi
if [[ "${1:-}" == auth && "${2:-}" == token ]]; then
    exit 1
fi
exit 1
STUB
    chmod +x "$d/gh"
}

make_stub_tracker() {
    local f=$1 log=$2
    cat >"$f" <<STUB
#!/usr/bin/env bash
echo "\$*" >>"$log"
if [[ "\${1:-}" == override && "\${STUB_OVERRIDE_FAIL:-0}" == 1 ]]; then
    echo "track: failed to record override"
    exit 3
fi
exit 0
STUB
    chmod +x "$f"
}

# Create a local bare origin repository with branches feat/42-ios and feat/43-sibling holding .codeo/<N>/init.md.
make_origin_repo() {
    local base=$1 origin="$1/origin.git" seed="$1/seed"
    git init --bare -q "$origin"
    git init -q "$seed"
    git -C "$seed" config user.name "Test"
    git -C "$seed" config user.email "test@example.com"
    mkdir -p "$seed/.codeo"
    printf '{"schema":1,"codename":"codeo","repo":{"owner":"acme","name":"app"},"baseBranch":"main"}\n' >"$seed/.codeo/config.json"
    printf 'active\n' >"$seed/.codeo/.gitignore"
    git -C "$seed" add .
    git -C "$seed" commit -q -m "init"
    git -C "$seed" branch -M main
    git -C "$seed" remote add origin "$origin"
    git -C "$seed" push -q origin main

    git -C "$seed" checkout -q -b feat/42-ios
    mkdir -p "$seed/.codeo/42"
    printf '# init 42\n' >"$seed/.codeo/42/init.md"
    git -C "$seed" add .
    git -C "$seed" commit -q -m "init 42"
    git -C "$seed" push -q origin feat/42-ios

    git -C "$seed" checkout -q main
    git -C "$seed" checkout -q -b feat/43-sibling
    mkdir -p "$seed/.codeo/43"
    printf '# init 43\n' >"$seed/.codeo/43/init.md"
    git -C "$seed" add .
    git -C "$seed" commit -q -m "init 43"
    git -C "$seed" push -q origin feat/43-sibling
}

t_workspace_config_validation() {
    # shellcheck source=/dev/null
    source "$repo/lib/container-config.sh"
    local cfg="$work/ws-cfg.json" out rc=0

    printf '{"schema":1}\n' >"$cfg"
    out=$(codeo_validate_workspace_config "$cfg") || rc=$?
    [[ $rc -eq 2 && -z "$out" ]] || fail "absent workspace: rc=$rc out=$out"

    printf '{"schema":1,"workspace":{"runtime":"worktree","capabilities":["macos","xcode","ios_sim"]}}\n' >"$cfg"
    rc=0; out=$(codeo_validate_workspace_config "$cfg") || rc=$?
    [[ $rc -eq 0 && "$out" == "runtime=worktree; capabilities=macos,xcode,ios_sim" ]] || fail "valid workspace: rc=$rc out=$out"

    printf '{"schema":1,"workspace":{"runtime":"vm"}}\n' >"$cfg"
    rc=0; out=$(codeo_validate_workspace_config "$cfg") || rc=$?
    [[ $rc -eq 1 && "$out" == *"workspace.runtime"* ]] || fail "bad runtime: rc=$rc out=$out"

    printf '{"schema":1,"workspace":{"capabilities":["MacOS"]}}\n' >"$cfg"
    rc=0; out=$(codeo_validate_workspace_config "$cfg") || rc=$?
    [[ $rc -eq 1 && "$out" == *"workspace.capabilities"* ]] || fail "uppercase cap: rc=$rc out=$out"

    printf '{"schema":1,"workspace":{"capabilities":["macos","macos"]}}\n' >"$cfg"
    rc=0; out=$(codeo_validate_workspace_config "$cfg") || rc=$?
    [[ $rc -eq 1 && "$out" == *"duplicate"* ]] || fail "dup cap: rc=$rc out=$out"
}

t_pool_caps_hosts_and_pick() {
    local d="$work/pool" shome="$work/pool/serve" out rc=0
    mkdir -p "$d" "$shome"
    cat >"$shome/serve.conf" <<'CONF'
user=eng
port=22
owner=alice
name=local
role=controller
kind=installed
capabilities=linux,docker
CONF
    cat >"$shome/pool.conf" <<'CONF'
linux2 eng 10.0.0.2 22
studio eng 10.0.0.3 2222 caps=macos,xcode,ios
CONF
    out=$(CODEO_SERVE_HOME="$shome" bash "$repo/.devcontainer/codeo-pool.sh" hosts --plain 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "hosts failed: rc=$rc out=$out"
    [[ "$out" == *"local eng@host.docker.internal:22 [linux,docker]"* ]] || fail "missing local caps: $out"
    [[ "$out" == *"linux2 eng@10.0.0.2:22"* ]] || fail "missing untagged linux2: $out"
    [[ "$out" == *"studio eng@10.0.0.3:2222 [macos,xcode,ios]"* ]] || fail "missing studio caps: $out"

    out=$(CODEO_SERVE_HOME="$shome" bash "$repo/.devcontainer/codeo-pool.sh" pick --caps macos,xcode 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == "studio" ]] || fail "pick macos,xcode: rc=$rc out=$out"

    out=$(CODEO_SERVE_HOME="$shome" bash "$repo/.devcontainer/codeo-pool.sh" pick --caps linux 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == "local" ]] || fail "pick linux: rc=$rc out=$out"

    rc=0; out=$(CODEO_SERVE_HOME="$shome" bash "$repo/.devcontainer/codeo-pool.sh" pick --caps gpu 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"no pool host matches"* ]] || fail "pick gpu should fail: rc=$rc out=$out"

    # Malformed 5th field (not caps=...) must still be refused.
    printf 'bad eng 10.0.0.9 22 extra\n' >"$shome/pool.conf"
    rc=0; out=$(CODEO_SERVE_HOME="$shome" bash "$repo/.devcontainer/codeo-pool.sh" hosts 2>&1) || rc=$?
    [[ $rc -eq 1 ]] || fail "bare extra 5th field should fail: rc=$rc out=$out"
}

t_home_launch_capability_and_host_routing() {
    local d="$work/hl" sdir="$work/hl/serve" bin="$work/hl/bin" calls="$work/hl/ssh.calls" state="$work/hl/state"
    mkdir -p "$d" "$sdir" "$bin"
    : >"$sdir/id_ed25519"
    : >"$sdir/known_hosts"
    cat >"$sdir/pool.conf" <<'CONF'
linux1 eng 10.0.0.1 22 caps=linux,docker
studio eng 10.0.0.2 22 caps=macos,xcode,ios
CONF
    cat >"$bin/ssh" <<STUB
#!/usr/bin/env bash
target=""
args=()
while [[ \$# -gt 0 ]]; do
    case "\$1" in
        -i|-o|-p) shift 2 ;;
        *) args+=("\$1"); shift ;;
    esac
done
target=\${args[0]}
cmd="\${args[*]:1}"
printf '%s %s\n' "\$target" "\$cmd" >>"$calls"
if [[ "\$target" == "eng@10.0.0.1" ]]; then
    if [[ "\$cmd" == status* ]]; then echo "serve: codeo-42 missing"; exit 0; fi
    if [[ "\$cmd" == start* ]]; then echo "serve: started codeo-42"; exit 0; fi
fi
if [[ "\$target" == "eng@10.0.0.2" ]]; then
    if [[ "\$cmd" == status* ]]; then
        if [[ "\${STUB_STUDIO_DOWN:-0}" == 1 ]]; then exit 255; fi
        # Worktree-only Mac worker with no Docker daemon running:
        echo "serve: codeo-42 docker unavailable"
        exit 0
    fi
    if [[ "\$cmd" == start-worktree* ]]; then echo "serve: started codeo-42"; exit 0; fi
fi
exit 1
STUB
    chmod +x "$bin/ssh"

    local out rc=0
    out=$(PATH="$bin:$PATH" CODEO_SERVE_DIR="$sdir" CODEO_POOL_STATE="$state" \
        bash "$repo/.devcontainer/scripts/home-launch.sh" start 42 feat/42-ios --runtime worktree --caps macos,xcode 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "worktree macos start failed: rc=$rc out=$out"
    [[ "$out" == *"home-launch: started on studio"* ]] || fail "wrong host selected: $out"
    grep -qF "eng@10.0.0.2 start-worktree 42 feat/42-ios" "$calls" || fail "did not send start-worktree to studio: $(cat "$calls")"
    ! grep -qF "eng@10.0.0.1 start" "$calls" || fail "incorrectly started on linux1: $(cat "$calls")"

    # Requesting a capability no host has must fail clearly with zero ssh calls.
    : >"$calls"
    rc=0
    out=$(PATH="$bin:$PATH" CODEO_SERVE_DIR="$sdir" CODEO_POOL_STATE="$state" \
        bash "$repo/.devcontainer/scripts/home-launch.sh" start 42 feat/42-ios --caps gpu 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"no pool host matches"* ]] || fail "unmatched caps: rc=$rc out=$out"
    [[ ! -s "$calls" ]] || fail "ssh called when no host matched: $(cat "$calls")"

    # Matching host unreachable must fail with exit 1 (not silently fall back to non-matching host).
    : >"$calls"
    rc=0
    out=$(PATH="$bin:$PATH" STUB_STUDIO_DOWN=1 CODEO_SERVE_DIR="$sdir" CODEO_POOL_STATE="$state" \
        bash "$repo/.devcontainer/scripts/home-launch.sh" start 42 feat/42-ios --runtime worktree --caps macos,xcode 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"no matching pool host answered"* ]] || fail "down matching host: rc=$rc out=$out"
    ! grep -qF "eng@10.0.0.1 start" "$calls" || fail "fell back to linux1 when studio down"

    # When ALL hosts in pool are down and --caps is set, must still exit 1 (refuse), not exit 3.
    printf 'studio eng 10.0.0.2 22 caps=macos,xcode,ios\n' >"$sdir/pool.conf"
    rc=0
    out=$(PATH="$bin:$PATH" STUB_STUDIO_DOWN=1 CODEO_SERVE_DIR="$sdir" CODEO_POOL_STATE="$state" \
        bash "$repo/.devcontainer/scripts/home-launch.sh" start 42 feat/42-ios --runtime worktree --caps macos,xcode 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"no matching pool host answered"* ]] || fail "all-down filtered host: rc=$rc out=$out"
    cat >"$sdir/pool.conf" <<'CONF'
linux1 eng 10.0.0.1 22 caps=linux,docker
studio eng 10.0.0.2 22 caps=macos,xcode,ios
CONF

    # Explicit --host routes only to that host.
    : >"$calls"
    rc=0
    out=$(PATH="$bin:$PATH" CODEO_SERVE_DIR="$sdir" CODEO_POOL_STATE="$state" \
        bash "$repo/.devcontainer/scripts/home-launch.sh" start 42 feat/42-ios --host linux1 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"home-launch: started on linux1"* ]] || fail "explicit --host linux1: rc=$rc out=$out"
}

t_worktree_lifecycle_and_isolation() {
    local d="$work/wt" bin="$work/wt/bin" wt_root="$work/wt/worktrees" trk="$work/wt/track.sh" trk_log="$work/wt/track.log"
    mkdir -p "$d" "$wt_root"
    make_origin_repo "$d"
    make_stub_bin "$bin"
    make_stub_tracker "$trk" "$trk_log"

    local env_cmd=(env PATH="$bin:$PATH" STUB_GH_LOGIN=alice CODEO_HOME="$d/home" CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1)
    local out rc=0

    # Create worktree #42
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" issue 42 feat/42-ios --yes 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"worktree: ready $wt_root/codeo-42"* ]] || fail "issue 42 failed: rc=$rc out=$out"
    [[ -d "$wt_root/codeo-42" && -f "$wt_root/codeo-42/.codeo/active" ]] || fail "worktree or active lock missing"
    [[ -f "$wt_root/.meta-codeo-42" ]] || fail "out-of-tree metadata missing"
    # Verify metadata permissions are 0600 (portable ls -ld check)
    local perm
    perm=$(ls -ld "$wt_root/.meta-codeo-42" | awk '{print $1}')
    [[ "${perm:0:10}" == "-rw-------" ]] || fail "metadata mode not 0600: $perm"
    # git status must be clean (metadata out-of-tree, .codeo/active ignored)
    [[ -z "$(git -C "$wt_root/codeo-42" status --porcelain)" ]] || fail "worktree dirty right after create: $(git -C "$wt_root/codeo-42" status --porcelain)"
    # role.sh compatibility: issue:42
    local role_out
    role_out=$(bash "$repo/.devcontainer/scripts/role.sh" "$wt_root/codeo-42")
    [[ "$role_out" == "issue:42" ]] || fail "role.sh returned '$role_out', want 'issue:42'"
    bash "$repo/.devcontainer/scripts/role.sh" --check plan "$wt_root/codeo-42" || fail "role.sh --check plan failed"
    grep -qF "add 42 worktree codeo-42" "$trk_log" || fail "tracker add not called: $(cat "$trk_log")"

    # holds, status, path, list
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" holds 42) || fail "holds 42 failed"
    [[ "$out" == "codeo-42" ]] || fail "holds output: $out"
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" status 42) || fail "status 42 failed"
    [[ "$out" == "serve: codeo-42 running lock taken" ]] || fail "status output: $out"
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" list --pool-rows) || fail "list failed"
    [[ "$out" == *"worktree"*"codeo-42"*"clean"*"feat/42-ios"* ]] || fail "list output: $out"

    # Create sibling worktree #43 and make an unpushed commit in #43
    "${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" issue 43 feat/43-sibling --yes >/dev/null || fail "issue 43 failed"
    printf 'sibling change\n' >"$wt_root/codeo-43/sibling.txt"
    git -C "$wt_root/codeo-43" config user.name "Test"
    git -C "$wt_root/codeo-43" config user.email "test@example.com"
    git -C "$wt_root/codeo-43" add sibling.txt
    git -C "$wt_root/codeo-43" commit -q -m "unpushed in 43"

    # Dirty #42 must block rm 42
    printf 'wip\n' >"$wt_root/codeo-42/wip.txt"
    rc=0; out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" rm 42 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"holds work that exists only there"* ]] || fail "dirty rm 42 should fail: rc=$rc out=$out"
    rm -f "$wt_root/codeo-42/wip.txt"

    # Ownership gate: bob refused even with --force; --override records on tracker and succeeds
    rc=0; out=$(env PATH="$bin:$PATH" STUB_GH_LOGIN=bob CODEO_HOME="$d/home" CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 \
        bash "$repo/.devcontainer/codeo-worktree.sh" rm 42 --force 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"belongs to alice"* ]] || fail "ownership gate failed: rc=$rc out=$out"
    [[ -d "$wt_root/codeo-42" ]] || fail "bob removed alice's worktree!"

    # Cross-repo refusal: another repository cannot touch #42 even with --override and --force!
    rc=0; out=$(env PATH="$bin:$PATH" STUB_GH_LOGIN=alice CODEO_HOME="$d/home" CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="https://github.com/other/repo.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 \
        bash "$repo/.devcontainer/codeo-worktree.sh" rm 42 --force --override "cross repo" 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"belongs to repository"* ]] || fail "cross-repo gate failed: rc=$rc out=$out"
    [[ -d "$wt_root/codeo-42" ]] || fail "cross-repo removed worktree!"

    # Symlink attack: if .codeo/active is a symlink, issue refuses to follow/clobber target
    local canary="$d/canary.txt"
    printf 'untouched\n' >"$canary"
    rm -f "$wt_root/codeo-42/.codeo/active"
    ln -s "$canary" "$wt_root/codeo-42/.codeo/active"
    rc=0; out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" issue 42 feat/42-ios --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"symbolic link"* ]] || fail "symlink lock should fail: rc=$rc out=$out"
    [[ "$(cat "$canary")" == "untouched" ]] || fail "symlink target was clobbered!"
    rm -f "$wt_root/codeo-42/.codeo/active"
    "${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" issue 42 feat/42-ios --yes >/dev/null || fail "recreate lock failed"

    # Failed override recording must fail closed and touch nothing
    rc=0; out=$(env PATH="$bin:$PATH" STUB_GH_LOGIN=bob STUB_OVERRIDE_FAIL=1 CODEO_HOME="$d/home" CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 \
        bash "$repo/.devcontainer/codeo-worktree.sh" rm 42 --override "alice is OOO" 2>&1) || rc=$?
    [[ $rc -eq 1 && -d "$wt_root/codeo-42" ]] || fail "failed override should touch nothing: rc=$rc out=$out"

    # Clean rm 42 as alice must succeed even while sibling #43 has unpushed commits, leaving #43 intact!
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" rm 42 2>&1) || fail "clean rm 42 failed: $out"
    [[ ! -e "$wt_root/codeo-42" && ! -e "$wt_root/.meta-codeo-42" ]] || fail "worktree 42 or meta still exists"
    [[ -d "$wt_root/codeo-43" && -f "$wt_root/codeo-43/sibling.txt" ]] || fail "sibling worktree 43 was damaged!"
    grep -qF "mark 42 worktree codeo-42 removed" "$trk_log" || fail "tracker mark not called: $(cat "$trk_log")"

    # Clean up #43 with --force as bob with --override
    out=$(env PATH="$bin:$PATH" STUB_GH_LOGIN=bob CODEO_HOME="$d/home" CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 \
        bash "$repo/.devcontainer/codeo-worktree.sh" rm 43 --force --override "cleanup after alice" 2>&1) || fail "override rm 43 failed: $out"
    grep -qF "override 43 alice cleanup after alice" "$trk_log" || fail "override not recorded: $(cat "$trk_log")"
    [[ ! -e "$wt_root/codeo-43" ]] || fail "worktree 43 still exists"
}

t_serve_start_worktree_without_docker() {
    local d="$work/srv" bin="$work/srv/bin" shome="$work/srv/serve" wt_root="$work/srv/worktrees"
    mkdir -p "$d" "$bin" "$shome" "$wt_root"
    make_origin_repo "$d"
    # Build a PATH that has git/bash/coreutils/gh but NO docker!
    make_stub_bin "$bin"
    for tool in bash git sed awk grep tr head tail cut wc sort cat mkdir rm mv cp mktemp dirname basename date uname hostname ls chmod env; do
        local p
        p=$(command -v "$tool" 2>/dev/null) || continue
        ln -sf "$p" "$bin/$tool"
    done
    cp "$repo/.devcontainer/codeo-serve.sh" "$shome/codeo-serve.sh"
    cp "$repo/.devcontainer/codeo-worktree.sh" "$shome/codeo-worktree.sh"
    cp "$repo/.devcontainer/codeo-container.sh" "$shome/codeo-container.sh"
    cp "$repo/.devcontainer/codeo-host.sh" "$shome/codeo-host.sh"
    cp "$repo/.devcontainer/codeo-track.sh" "$shome/codeo-track.sh"
    cp "$repo/.sbx/codeo-sandbox.sh" "$shome/codeo-sandbox.sh"
    chmod +x "$shome/"*.sh
    cat >"$shome/serve.conf" <<CONF
repo_url=$d/origin.git
container_script=$shome/codeo-container.sh
user=eng
port=22
owner=alice
name=studio
role=worker
CONF

    local out rc=0
    out=$(PATH="$bin" CODEO_SERVE_HOME="$shome" CODEO_HOME="$shome" CODEO_WORKTREE_ROOT="$wt_root" CODEO_NO_GH_AUTH=1 \
        SSH_ORIGINAL_COMMAND="start-worktree 42 feat/42-ios" bash "$shome/codeo-serve.sh" request 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"serve: started codeo-42"* ]] || fail "start-worktree failed: rc=$rc out=$out"

    rc=0
    out=$(PATH="$bin" CODEO_SERVE_HOME="$shome" CODEO_HOME="$shome" CODEO_WORKTREE_ROOT="$wt_root" \
        SSH_ORIGINAL_COMMAND="status 42" bash "$shome/codeo-serve.sh" request 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == "serve: codeo-42 running lock taken" ]] || fail "status 42 failed: rc=$rc out=$out"

    rc=0
    out=$(PATH="$bin" CODEO_SERVE_HOME="$shome" CODEO_HOME="$shome" CODEO_WORKTREE_ROOT="$wt_root" \
        bash "$shome/codeo-serve.sh" holds 42 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == "serve: holds codeo-42 worktree" ]] || fail "holds 42 failed: rc=$rc out=$out"

    # holds for an absent issue on a Docker-less worker must print "serve: none" (exit 0), not fail the pool!
    rc=0
    out=$(PATH="$bin" CODEO_SERVE_HOME="$shome" CODEO_HOME="$shome" CODEO_WORKTREE_ROOT="$wt_root" \
        bash "$shome/codeo-serve.sh" holds 99 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == "serve: none" ]] || fail "holds 99 without docker failed: rc=$rc out=$out"

    # codeo ls must list the worktree even with NO docker and NO sbx on PATH!
    rc=0
    out=$(PATH="$bin" STUB_GH_LOGIN=alice CODEO_HOME="$shome" CODEO_SERVE_HOME="$shome" CODEO_REPO_URL="$d/origin.git" CODEO_WORKTREE_ROOT="$wt_root" CODEO_NO_MAN_PAGE=1 \
        bash "$repo/.devcontainer/codeo" ls 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"worktree"*"codeo-42"*"feat/42-ios"* ]] || fail "codeo ls without docker failed: rc=$rc out=$out"

    # codeo ls on a Docker-less host with 0 worktrees must succeed (exit 0) instead of dying.
    local empty_wt="$d/empty-wt"
    mkdir -p "$empty_wt"
    rc=0
    out=$(PATH="$bin" STUB_GH_LOGIN=alice CODEO_HOME="$shome" CODEO_SERVE_HOME="$shome" CODEO_REPO_URL="$d/origin.git" CODEO_WORKTREE_ROOT="$empty_wt" CODEO_NO_MAN_PAGE=1 \
        bash "$repo/.devcontainer/codeo" ls 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "codeo ls with 0 worktrees without docker failed: rc=$rc out=$out"

    # Local codeo open 42 --worktree invokes code <wt_dir>
    local code_log="$d/code.calls"
    cat >"$bin/code" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$code_log"
STUB
    chmod +x "$bin/code"
    rc=0
    out=$(PATH="$bin" STUB_GH_LOGIN=alice CODEO_HOME="$shome" CODEO_SERVE_HOME="$shome" CODEO_REPO_URL="$d/origin.git" CODEO_WORKTREE_ROOT="$wt_root" CODEO_NO_MAN_PAGE=1 \
        bash "$repo/.devcontainer/codeo" open 42 --worktree 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "codeo open 42 --worktree failed: rc=$rc out=$out"
    grep -qF "$wt_root/codeo-42" "$code_log" || fail "code not invoked with worktree dir: $(cat "$code_log" 2>&1 || true)"
}

t_remote_worktree_open_ssh() {
    local d="$work/ropen" bin="$work/ropen/bin" chome="$work/ropen/home" code_log="$work/ropen/code.calls"
    mkdir -p "$d" "$bin" "$chome"
    make_stub_bin "$bin"
    cat >"$bin/code" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$code_log"
STUB
    chmod +x "$bin/code"
    cat >"$chome/codeo-pool.sh" <<'STUB'
#!/usr/bin/env bash
if [[ "$1" == holder ]]; then
    echo "studio worktree"
    exit 0
fi
if [[ "$1" == run ]]; then
    printf 'eng@studio.lan\t22\t/Users/eng/.local/share/codeo/worktrees/codeo-42\n'
    exit 0
fi
exit 1
STUB
    chmod +x "$chome/codeo-pool.sh"
    for s in codeo-container.sh codeo-sandbox.sh codeo-host.sh codeo-track.sh; do
        printf '#!/usr/bin/env bash\nexit 0\n' >"$chome/$s"
        chmod +x "$chome/$s"
    done
    local out rc=0
    out=$(PATH="$bin:$PATH" STUB_GH_LOGIN=alice CODEO_HOME="$chome" CODEO_SERVE_HOME="$chome" CODEO_NO_MAN_PAGE=1 \
        bash "$repo/.devcontainer/codeo" open 42 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "remote worktree open failed: rc=$rc out=$out"
    grep -qF -- "--remote ssh-remote+eng@studio.lan /Users/eng/.local/share/codeo/worktrees/codeo-42" "$code_log" ||
        fail "code --remote not invoked as expected: $(cat "$code_log" 2>&1 || true)"
}

run_case t_workspace_config_validation
run_case t_pool_caps_hosts_and_pick
run_case t_home_launch_capability_and_host_routing
run_case t_worktree_lifecycle_and_isolation
run_case t_serve_start_worktree_without_docker
run_case t_remote_worktree_open_ssh

if [[ $failed -ne 0 ]]; then
    exit 1
fi
echo "worktree-pool: $pass_count cases passed"
