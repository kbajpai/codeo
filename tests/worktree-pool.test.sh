#!/usr/bin/env bash
# Tests for Phase 4 (#594): pool host capability tags, capability/--host routing, workspace.* config validation,
# and OS-neutral native git-worktree issue workspaces (Linux and macOS portable).
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/codeo-wt-pool.XXXXXX")
trap 'rm -rf "$work"' EXIT

export LC_ALL=C
unset CLAUDE_CODE_REMOTE
export CODEO_DOCKERENV="$work/no-dockerenv"
export CODEO_CONTAINERENV="$work/no-containerenv"
export CODEO_SANDBOX_MARK="$work/no-sandbox-mark"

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
printf 'FLAGS %s\n' "\$*" >>"$calls.raw"
target=""
args=()
while [[ \$# -gt 0 ]]; do
    case "\$1" in
        -i|-o|-p|-F) shift 2 ;;
        --) shift; while [[ \$# -gt 0 ]]; do args+=("\$1"); shift; done ;;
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
    grep -qF -- "-F /dev/null" "$calls.raw" || fail "home-launch ssh lacked -F /dev/null: $(cat "$calls.raw")"
    grep -qF -- "-o ForwardAgent=no" "$calls.raw" || fail "home-launch ssh lacked ForwardAgent=no: $(cat "$calls.raw")"
    grep -qF -- "-o ClearAllForwardings=yes" "$calls.raw" || fail "home-launch ssh lacked ClearAllForwardings=yes: $(cat "$calls.raw")"
    grep -qF -- " -- eng@10.0.0.2 " "$calls.raw" || fail "home-launch ssh lacked -- separator: $(cat "$calls.raw")"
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
    local git_log="$work/wt/git.log" real_git
    real_git=$(command -v git)
    mkdir -p "$d"
    make_origin_repo "$d"
    make_stub_bin "$bin"
    make_stub_tracker "$trk" "$trk_log"
    cat >"$bin/git" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$git_log"
exec "$real_git" "\$@"
STUB
    chmod +x "$bin/git"

    local env_cmd=(env PATH="$bin:$PATH" STUB_GH_LOGIN=alice CODEO_HOME="$d/home" CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1)
    local out rc=0
    local a42="codeo-alice-2bd806c9-42" a43="codeo-alice-2bd806c9-43" b42="codeo-bob-81b637d8-42"

    # Create worktree #42 (let codeo-worktree.sh create wt_root so we verify 0700 on root, mirror, and worktree)
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" issue 42 feat/42-ios --yes 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"worktree: ready $wt_root/$a42"* ]] || fail "issue 42 failed: rc=$rc out=$out"
    [[ -d "$wt_root/$a42" && -f "$wt_root/$a42/.codeo/active" ]] || fail "worktree or active lock missing"
    [[ -f "$wt_root/.meta-$a42" ]] || fail "out-of-tree metadata missing"
    # Verify root, mirror, worktree are 0700 and metadata is 0600 (portable ls -ld check)
    local perm p
    for p in "$wt_root" "$wt_root/$a42" "$wt_root/.mirror-codeo-alice-2bd806c9.git"; do
        perm=$(ls -ld "$p" | awk '{print $1}')
        [[ "${perm:0:10}" == "drwx------" ]] || fail "$p mode not 0700: $perm"
    done
    perm=$(ls -ld "$wt_root/.meta-$a42" | awk '{print $1}')
    [[ "${perm:0:10}" == "-rw-------" ]] || fail "metadata mode not 0600: $perm"
    # Verify sanitized git_run_auth flags were passed on git network/repo calls
    grep -qF -- "-c core.hooksPath=/dev/null -c core.fsmonitor=false -c http.proxy= -c http.sslVerify=true" "$git_log" ||
        fail "git_run_auth lacked hardened flags: $(cat "$git_log")"
    # git status must be clean (metadata out-of-tree, .codeo/active ignored)
    [[ -z "$(git -C "$wt_root/$a42" status --porcelain)" ]] || fail "worktree dirty right after create: $(git -C "$wt_root/$a42" status --porcelain)"
    # role.sh compatibility: issue:42 on the host (container markers isolated by harness);
    # with a container marker present, the host worktree folder name reads as stray.
    local role_out
    role_out=$(bash "$repo/.devcontainer/scripts/role.sh" "$wt_root/$a42")
    [[ "$role_out" == "issue:42" ]] || fail "role.sh returned '$role_out', want 'issue:42'"
    bash "$repo/.devcontainer/scripts/role.sh" --check plan "$wt_root/$a42" || fail "role.sh --check plan failed"
    : >"$work/fake-dockerenv"
    role_out=$(CODEO_DOCKERENV="$work/fake-dockerenv" bash "$repo/.devcontainer/scripts/role.sh" "$wt_root/$a42")
    [[ "$role_out" == "stray" ]] || fail "role.sh with container marker returned '$role_out', want 'stray'"
    rm -f "$work/fake-dockerenv"
    grep -qF "add 42 worktree $a42" "$trk_log" || fail "tracker add not called: $(cat "$trk_log")"

    # Multi-user isolation: bob creates his own #42 without colliding with alice's
    out=$(env PATH="$bin:$PATH" STUB_GH_LOGIN=bob CODEO_HOME="$d/home" CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 \
        bash "$repo/.devcontainer/codeo-worktree.sh" issue 42 feat/42-ios --yes 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"worktree: ready $wt_root/$b42"* ]] || fail "bob issue 42 failed: rc=$rc out=$out"
    [[ -d "$wt_root/$a42" && -d "$wt_root/$b42" ]] || fail "alice and bob worktrees did not coexist"
    env PATH="$bin:$PATH" STUB_GH_LOGIN=bob CODEO_HOME="$d/home" CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 \
        bash "$repo/.devcontainer/codeo-worktree.sh" rm 42 >/dev/null || fail "bob rm 42 failed"
    [[ ! -e "$wt_root/$b42" && -d "$wt_root/$a42" ]] || fail "bob rm damaged alice's worktree"

    # holds, status, path, list
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" holds 42) || fail "holds 42 failed"
    [[ "$out" == "$a42" ]] || fail "holds output: $out"
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" status 42) || fail "status 42 failed"
    [[ "$out" == "serve: $a42 running lock taken" ]] || fail "status output: $out"
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" list --pool-rows) || fail "list failed"
    [[ "$out" == *"worktree"*"$a42"*"clean"*"feat/42-ios"* ]] || fail "list output: $out"

    # Create sibling worktree #43 and make an unpushed commit in #43
    "${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" issue 43 feat/43-sibling --yes >/dev/null || fail "issue 43 failed"
    printf 'sibling change\n' >"$wt_root/$a43/sibling.txt"
    git -C "$wt_root/$a43" config user.name "Test"
    git -C "$wt_root/$a43" config user.email "test@example.com"
    git -C "$wt_root/$a43" add sibling.txt
    git -C "$wt_root/$a43" commit -q -m "unpushed in 43"

    # Dirty #42 must block rm 42
    printf 'wip\n' >"$wt_root/$a42/wip.txt"
    rc=0; out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" rm 42 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"holds work that exists only there"* ]] || fail "dirty rm 42 should fail: rc=$rc out=$out"
    rm -f "$wt_root/$a42/wip.txt"

    # Legacy-named worktree ownership gate: bob refused even with --force; --override records on tracker and succeeds
    mkdir -p "$wt_root/codeo-99"
    local meta_repo
    meta_repo=$(sed -n 's/^repo=//p' "$wt_root/.meta-$a42")
    printf 'owner=alice\nrepo=%s\nissue=99\nbranch=feat/99\n' "$meta_repo" >"$wt_root/.meta-codeo-99"
    rc=0; out=$(env PATH="$bin:$PATH" STUB_GH_LOGIN=bob CODEO_HOME="$d/home" CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 \
        bash "$repo/.devcontainer/codeo-worktree.sh" rm 99 --force 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"belongs to alice"* ]] || fail "ownership gate failed: rc=$rc out=$out"
    [[ -d "$wt_root/codeo-99" ]] || fail "bob removed alice's worktree!"
    # Failed override recording must fail closed and touch nothing
    rc=0; out=$(env PATH="$bin:$PATH" STUB_GH_LOGIN=bob STUB_OVERRIDE_FAIL=1 CODEO_HOME="$d/home" CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 \
        bash "$repo/.devcontainer/codeo-worktree.sh" rm 99 --override "alice is OOO" 2>&1) || rc=$?
    [[ $rc -eq 1 && -d "$wt_root/codeo-99" ]] || fail "failed override should touch nothing: rc=$rc out=$out"
    # Valid --override removes legacy worktree and records on tracker
    out=$(env PATH="$bin:$PATH" STUB_GH_LOGIN=bob CODEO_HOME="$d/home" CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 \
        bash "$repo/.devcontainer/codeo-worktree.sh" rm 99 --force --override "cleanup after alice" 2>&1) || fail "override rm 99 failed: $out"
    grep -qF "override 99 alice cleanup after alice" "$trk_log" || fail "override not recorded: $(cat "$trk_log")"
    [[ ! -e "$wt_root/codeo-99" ]] || fail "worktree 99 still exists"

    # Cross-repo refusal: another repository cannot touch #42 even with --override and --force!
    rc=0; out=$(env PATH="$bin:$PATH" STUB_GH_LOGIN=alice CODEO_HOME="$d/home" CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="https://github.com/other/repo.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 \
        bash "$repo/.devcontainer/codeo-worktree.sh" rm 42 --force --override "cross repo" 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"belongs to repository"* ]] || fail "cross-repo gate failed: rc=$rc out=$out"
    [[ -d "$wt_root/$a42" ]] || fail "cross-repo removed worktree!"

    # Symlink attack: if .codeo/active is a symlink, issue refuses to follow/clobber target
    local canary="$d/canary.txt"
    printf 'untouched\n' >"$canary"
    rm -f "$wt_root/$a42/.codeo/active"
    ln -s "$canary" "$wt_root/$a42/.codeo/active"
    rc=0; out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" issue 42 feat/42-ios --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"symbolic link"* ]] || fail "symlink lock should fail: rc=$rc out=$out"
    [[ "$(cat "$canary")" == "untouched" ]] || fail "symlink target was clobbered!"
    rm -f "$wt_root/$a42/.codeo/active"
    "${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" issue 42 feat/42-ios --yes >/dev/null || fail "recreate lock failed"

    # Clean rm 42 as alice must succeed even while sibling #43 has unpushed commits, leaving #43 intact!
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" rm 42 2>&1) || fail "clean rm 42 failed: $out"
    [[ ! -e "$wt_root/$a42" && ! -e "$wt_root/.meta-$a42" ]] || fail "worktree 42 or meta still exists"
    [[ -d "$wt_root/$a43" && -f "$wt_root/$a43/sibling.txt" ]] || fail "sibling worktree 43 was damaged!"
    grep -qF "mark 42 worktree $a42 removed" "$trk_log" || fail "tracker mark not called: $(cat "$trk_log")"

    # Clean up #43 with --force as alice
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo-worktree.sh" rm 43 --force 2>&1) || fail "force rm 43 failed: $out"
    [[ ! -e "$wt_root/$a43" ]] || fail "worktree 43 still exists"
}

t_serve_start_worktree_without_docker() {
    local d="$work/srv" bin="$work/srv/bin" shome="$work/srv/serve" wt_root="$work/srv/worktrees"
    mkdir -p "$d" "$bin" "$shome" "$wt_root"
    make_origin_repo "$d"
    # Build a PATH that has git/bash/coreutils/gh but NO docker!
    make_stub_bin "$bin"
    for tool in bash git sed awk grep tr head tail cut wc sort cat mkdir rm mv cp mktemp dirname basename date uname hostname ls chmod env sha256sum shasum; do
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
    local a42="codeo-alice-2bd806c9-42"
    # Refused by default when allow_start_worktree=1 is not set in serve.conf.
    out=$(PATH="$bin" CODEO_SERVE_HOME="$shome" CODEO_HOME="$shome" CODEO_WORKTREE_ROOT="$wt_root" CODEO_NO_GH_AUTH=1 \
        SSH_ORIGINAL_COMMAND="start-worktree 42 feat/42-ios --engine agy --verbose" bash "$shome/codeo-serve.sh" request 2>&1) || rc=$?
    [[ $rc -eq 2 && "$out" == *"serve: refused: start-worktree is disabled"* ]] || fail "start-worktree should be disabled by default: rc=$rc out=$out"

    # Enable start-worktree explicitly in serve.conf and verify it runs without Docker.
    printf 'allow_start_worktree=1\n' >>"$shome/serve.conf"
    rc=0
    out=$(PATH="$bin" CODEO_SERVE_HOME="$shome" CODEO_HOME="$shome" CODEO_WORKTREE_ROOT="$wt_root" CODEO_NO_GH_AUTH=1 \
        SSH_ORIGINAL_COMMAND="start-worktree 42 feat/42-ios --engine agy --verbose" bash "$shome/codeo-serve.sh" request 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"serve: started $a42"* ]] || fail "start-worktree failed: rc=$rc out=$out"

    # Disallowed flag on start-worktree is refused with exit 2.
    rc=0
    out=$(PATH="$bin" CODEO_SERVE_HOME="$shome" CODEO_HOME="$shome" CODEO_WORKTREE_ROOT="$wt_root" CODEO_NO_GH_AUTH=1 \
        SSH_ORIGINAL_COMMAND="start-worktree 43 feat/43-sibling --allow-privileged" bash "$shome/codeo-serve.sh" request 2>&1) || rc=$?
    [[ $rc -eq 2 && "$out" == *"serve: refused:"* ]] || fail "start-worktree --allow-privileged not refused: rc=$rc out=$out"

    rc=0
    out=$(PATH="$bin" CODEO_SERVE_HOME="$shome" CODEO_HOME="$shome" CODEO_WORKTREE_ROOT="$wt_root" \
        SSH_ORIGINAL_COMMAND="status 42" bash "$shome/codeo-serve.sh" request 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == "serve: $a42 running lock taken" ]] || fail "status 42 failed: rc=$rc out=$out"

    rc=0
    out=$(PATH="$bin" CODEO_SERVE_HOME="$shome" CODEO_HOME="$shome" CODEO_WORKTREE_ROOT="$wt_root" \
        bash "$shome/codeo-serve.sh" holds 42 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == "serve: holds $a42 worktree" ]] || fail "holds 42 failed: rc=$rc out=$out"

    # holds for an absent issue on a Docker-less worker must print "serve: none" (exit 0), not fail the pool!
    rc=0
    out=$(PATH="$bin" CODEO_SERVE_HOME="$shome" CODEO_HOME="$shome" CODEO_WORKTREE_ROOT="$wt_root" \
        bash "$shome/codeo-serve.sh" holds 99 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == "serve: none" ]] || fail "holds 99 without docker failed: rc=$rc out=$out"

    # codeo ls must list the worktree even with NO docker and NO sbx on PATH!
    rc=0
    out=$(PATH="$bin" STUB_GH_LOGIN=alice CODEO_HOME="$shome" CODEO_SERVE_HOME="$shome" CODEO_REPO_URL="$d/origin.git" CODEO_WORKTREE_ROOT="$wt_root" CODEO_NO_MAN_PAGE=1 \
        bash "$repo/.devcontainer/codeo" ls 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"worktree"*"$a42"*"feat/42-ios"* ]] || fail "codeo ls without docker failed: rc=$rc out=$out"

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
    grep -qF "$wt_root/$a42" "$code_log" || fail "code not invoked with worktree dir: $(cat "$code_log" 2>&1 || true)"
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

t_pool_explicit_container_flag_honored_over_worktree_holder() {
    local d="$work/pkind" bin="$work/pkind/bin" chome="$work/pkind/home"
    local pool_log="$work/pkind/pool.calls" code_log="$work/pkind/code.calls"
    mkdir -p "$d" "$bin" "$chome"
    make_stub_bin "$bin"
    cat >"$bin/code" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$code_log"
STUB
    chmod +x "$bin/code"
    cat >"$chome/codeo-pool.sh" <<STUB
#!/usr/bin/env bash
if [[ "\$1" == holder ]]; then
    echo "spark worktree"
    exit 0
fi
if [[ "\$1" == run ]]; then
    printf '%s\n' "\$*" >>"$pool_log"
    case "\$*" in
        *' open-path '*)
            printf 'eng@spark.lan\t22\t/home/eng/.local/share/codeo/worktrees/codeo-5\n'
            ;;
    esac
    exit 0
fi
exit 1
STUB
    chmod +x "$chome/codeo-pool.sh"
    for s in codeo-container.sh codeo-sandbox.sh codeo-host.sh codeo-track.sh; do
        printf '#!/usr/bin/env bash\nexit 0\n' >"$chome/$s"
        chmod +x "$chome/$s"
    done

    local env_cmd=(env PATH="$bin:$PATH" STUB_GH_LOGIN=alice CODEO_HOME="$chome" CODEO_SERVE_HOME="$chome" CODEO_NO_MAN_PAGE=1)
    local out rc=0

    # Explicit --container / --runtime container must NOT send --runtime worktree on rm or shell.
    : >"$pool_log"
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo" rm 5 --container 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "rm 5 --container: rc=$rc out=$out"
    [[ "$(cat "$pool_log")" == "run spark rm 5" ]] || fail "rm 5 --container sent: $(cat "$pool_log")"

    : >"$pool_log"; rc=0
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo" rm 5 --runtime container 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "rm 5 --runtime container: rc=$rc out=$out"
    [[ "$(cat "$pool_log")" == "run spark rm 5" ]] || fail "rm 5 --runtime container sent: $(cat "$pool_log")"

    : >"$pool_log"; rc=0
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo" rm 5 --container --force 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "rm 5 --container --force: rc=$rc out=$out"
    [[ "$(cat "$pool_log")" == "run spark rm 5 --force" ]] || fail "rm 5 --container --force sent: $(cat "$pool_log")"

    : >"$pool_log"; rc=0
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo" shell 5 --container 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "shell 5 --container: rc=$rc out=$out"
    [[ "$(cat "$pool_log")" == "run spark shell 5" ]] || fail "shell 5 --container sent: $(cat "$pool_log")"

    : >"$pool_log"; rc=0
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo" shell 5 --runtime container 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "shell 5 --runtime container: rc=$rc out=$out"
    [[ "$(cat "$pool_log")" == "run spark shell 5" ]] || fail "shell 5 --runtime container sent: $(cat "$pool_log")"

    # open --container / --runtime container must NOT open the pool worktree; it exits 1 naming pool hosts.
    : >"$pool_log"; : >"$code_log"; rc=0
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo" open 5 --container 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"on pool host spark; open does not support pool hosts"* ]] || fail "open 5 --container: rc=$rc out=$out"
    [[ ! -s "$pool_log" && ! -s "$code_log" ]] || fail "open 5 --container invoked pool/code: pool=$(cat "$pool_log") code=$(cat "$code_log")"

    : >"$pool_log"; : >"$code_log"; rc=0
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo" open 5 --runtime container 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"on pool host spark; open does not support pool hosts"* ]] || fail "open 5 --runtime container: rc=$rc out=$out"
    [[ ! -s "$pool_log" && ! -s "$code_log" ]] || fail "open 5 --runtime container invoked pool/code"

    # No flag and --worktree continue acting on the worktree as before.
    : >"$pool_log"; rc=0
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo" rm 5 2>&1) || rc=$?
    [[ $rc -eq 0 && "$(cat "$pool_log")" == "run --runtime worktree spark rm 5" ]] || fail "unflagged rm 5: rc=$rc log=$(cat "$pool_log")"

    : >"$pool_log"; rc=0
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo" rm 5 --worktree 2>&1) || rc=$?
    [[ $rc -eq 0 && "$(cat "$pool_log")" == "run --runtime worktree spark rm 5" ]] || fail "rm 5 --worktree: rc=$rc log=$(cat "$pool_log")"

    : >"$pool_log"; rc=0
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo" shell 5 2>&1) || rc=$?
    [[ $rc -eq 0 && "$(cat "$pool_log")" == "run --runtime worktree spark shell 5" ]] || fail "unflagged shell 5: rc=$rc log=$(cat "$pool_log")"

    : >"$pool_log"; rc=0
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo" shell 5 --worktree 2>&1) || rc=$?
    [[ $rc -eq 0 && "$(cat "$pool_log")" == "run --runtime worktree spark shell 5" ]] || fail "shell 5 --worktree: rc=$rc log=$(cat "$pool_log")"

    : >"$pool_log"; : >"$code_log"; rc=0
    out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo" open 5 --worktree 2>&1) || rc=$?
    [[ $rc -eq 0 && "$(cat "$pool_log")" == "run --runtime worktree spark open-path 5" ]] || fail "open 5 --worktree: rc=$rc log=$(cat "$pool_log")"
    grep -qF -- "--remote ssh-remote+eng@spark.lan /home/eng/.local/share/codeo/worktrees/codeo-5" "$code_log" || fail "open 5 --worktree did not call code"

    # Help and man page must no longer say that --container does not restrict pool commands.
    local sub
    for sub in shell open rm 'done'; do
        out=$("${env_cmd[@]}" bash "$repo/.devcontainer/codeo" "$sub" --help 2>&1)
        [[ "$out" != *"--container does not restrict"* ]] || fail "$sub --help still has old --container pool text"
    done
    ! grep -qF 'does not restrict' "$repo/.devcontainer/codeo.1" || fail "codeo.1 still has old --container pool text"

    # done --container must also forward without --runtime worktree when holder reports a worktree.
    local hclone="$d/home-clone"
    mkdir -p "$hclone/scripts" "$hclone/.devcontainer/scripts"
    printf '#!/usr/bin/env bash\necho home\n' >"$hclone/.devcontainer/scripts/role.sh"
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "%s"\n' "$hclone" >"$hclone/.devcontainer/scripts/codeo-root.sh"
    printf '#!/usr/bin/env bash\nexit 0\n' >"$hclone/.devcontainer/scripts/home-sync.sh"
    cat >"$hclone/scripts/cleanup.sh" <<'STUB'
#!/usr/bin/env bash
if [[ "$1" == prove ]]; then printf '%s\tproven\n' "$2"; fi
exit 0
STUB
    printf '#!/usr/bin/env bash\nexit 0\n' >"$hclone/scripts/intake.sh"
    chmod +x "$hclone/.devcontainer/scripts/role.sh" "$hclone/.devcontainer/scripts/codeo-root.sh" "$hclone/.devcontainer/scripts/home-sync.sh" "$hclone/scripts/cleanup.sh" "$hclone/scripts/intake.sh"
    git -C "$hclone" init -q && git -C "$hclone" config user.name test && git -C "$hclone" config user.email test@example.com
    git -C "$hclone" commit --allow-empty -qm init
    git -C "$hclone" remote add origin "$hclone"
    : >"$pool_log"; rc=0
    out=$("${env_cmd[@]}" CODEO_HOME_CLONE="$hclone" CODEO_HOME_SYNC=off \
        bash "$repo/.devcontainer/codeo" 'done' 5 --container 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "done 5 --container: rc=$rc out=$out"
    [[ "$(cat "$pool_log")" == "run spark rm 5" ]] || fail "done 5 --container sent: $(cat "$pool_log")"
}

t_pool_end_to_end_rm_container_vs_worktree_on_worker() {
    local d="$work/pe2e" cbin="$work/pe2e/cbin" wbin="$work/pe2e/wbin" chome="$work/pe2e/ctrl" whome="$work/pe2e/worker"
    local wt_root="$work/pe2e/worktrees" trk="$work/pe2e/track.sh" trk_log="$work/pe2e/track.log"
    local dlog="$work/pe2e/docker.calls" ssh_log="$work/pe2e/ssh.calls"
    local cstate="$work/pe2e/container.exists" vstate="$work/pe2e/volume.exists"
    mkdir -p "$d" "$cbin" "$wbin" "$chome" "$whome" "$wt_root"
    make_origin_repo "$d"
    make_stub_bin "$cbin"
    make_stub_bin "$wbin"
    make_stub_tracker "$trk" "$trk_log"

    # Install real codeo scripts for controller and simulated remote worker.
    cp "$repo/.devcontainer/codeo-pool.sh" "$chome/codeo-pool.sh"
    cp "$repo/.devcontainer/codeo-worktree.sh" "$whome/codeo-worktree.sh"
    chmod +x "$chome/codeo-pool.sh" "$whome/codeo-worktree.sh"
    printf 'spark eng 10.0.0.5 22\n' >"$chome/pool.conf"
    for s in codeo-container.sh codeo-sandbox.sh codeo-host.sh codeo-track.sh; do
        printf '#!/usr/bin/env bash\nexit 0\n' >"$chome/$s"
        printf '#!/usr/bin/env bash\nexit 0\n' >"$whome/$s"
        chmod +x "$chome/$s" "$whome/$s"
    done

    # Create a real worktree #42 on the simulated worker with unsaved dirty work.
    local out rc=0 a42="codeo-alice-2bd806c9-42"
    out=$(PATH="$wbin:$PATH" STUB_GH_LOGIN=alice CODEO_HOME="$whome" CODEO_SERVE_HOME="$whome" \
        CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 \
        bash "$whome/codeo-worktree.sh" issue 42 feat/42-ios --yes 2>&1) || rc=$?
    [[ $rc -eq 0 && -d "$wt_root/$a42" ]] || fail "worker worktree setup failed: rc=$rc out=$out"
    printf 'unsaved work\n' >"$wt_root/$a42/dirty.txt"

    # Controller docker stub: reports zero local containers/volumes so local_has always returns 1
    # and all operations must traverse codeo-pool.sh -> ssh -> worker.
    cat >"$cbin/docker" <<'STUB'
#!/usr/bin/env bash
case "$1" in
    ps) exit 0 ;;
    volume)
        [[ "$2" == ls ]] && exit 0
        exit 1
        ;;
esac
exit 1
STUB
    chmod +x "$cbin/docker"

    # Worker docker stub: tracks container ($cstate) and volume ($vstate) independently.
    local repo_id_val
    repo_id_val=$(printf '%s' "$d/origin" | tr '[:upper:]' '[:lower:]')
    cat >"$wbin/docker" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$dlog"
case "\$1" in
    ps)
        if [[ -f "$cstate" ]]; then
            case "\$*" in
                *State*) echo "$a42 exited" ;;
                *) echo "$a42" ;;
            esac
        fi
        exit 0
        ;;
    inspect)
        if [[ -f "$cstate" ]]; then
            case "\$*" in
                *codeo.owner*) echo "alice" ;;
                *codeo.repo*) echo "$repo_id_val" ;;
                *Mounts*) echo "volume $a42" ;;
                *State.Running*) echo "false" ;;
                *Config.Image*) echo "codeo-img:test" ;;
                *) echo "alice" ;;
            esac
            exit 0
        fi
        exit 1
        ;;
    volume)
        case "\$2" in
            ls)
                if [[ -f "$vstate" ]]; then echo "$a42"; fi
                exit 0
                ;;
            inspect)
                if [[ -f "$vstate" ]]; then
                    case "\$*" in
                        *codeo.repo*) echo "$repo_id_val" ;;
                        *) echo "alice" ;;
                    esac
                    exit 0
                fi
                exit 1
                ;;
            rm)
                if [[ -f "$vstate" ]]; then
                    rm -f "$vstate"
                    exit 0
                fi
                exit 1
                ;;
        esac
        exit 1
        ;;
    image|rmi)
        exit 1
        ;;
    start)
        [[ -f "$cstate" ]] && exit 0
        exit 1
        ;;
    rm)
        [[ -f "$cstate" ]] || exit 1
        rm -f "$cstate"
        exit 0
        ;;
    exec)
        case "\$*" in
            *'branch --show-current'*) echo "feat/42-ios" ;;
        esac
        exit 0
        ;;
    stop|restart|network)
        exit 0
        ;;
esac
exit 1
STUB
    chmod +x "$wbin/docker"

    # Controller ssh stub: logs every call, answers 'codeo serve holds 42' as worktree
    # (matching cmd_holds worktree-first), answers 'codeo serve env' empty, and runs real
    # codeo in the worker environment ($wbin + $whome).
    cat >"$cbin/ssh" <<STUB
#!/usr/bin/env bash
remote_cmd=""
for a in "\$@"; do remote_cmd=\$a; done
printf '%s\n' "\$remote_cmd" >>"$ssh_log"
case "\$remote_cmd" in
    *'codeo serve holds 42'*)
        echo "serve: holds $a42 worktree"
        exit 0
        ;;
    *'codeo serve env'*)
        exit 0
        ;;
    *'codeo rm 42'*)
        inner=\${remote_cmd#*export PATH; codeo }
        inner=\${inner%% ;; *}
        inner=\${inner%\'}
        # shellcheck disable=SC2086
        set -- \$inner
        PATH="$wbin:\$PATH" STUB_GH_LOGIN=alice CODEO_HOME="$whome" CODEO_SERVE_HOME="$whome" \
            CODEO_WORKTREE_ROOT="$wt_root" CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" \
            CODEO_NO_GH_AUTH=1 CODEO_NO_MAN_PAGE=1 bash "$repo/.devcontainer/codeo" "\$@"
        exit \$?
        ;;
esac
exit 1
STUB
    chmod +x "$cbin/ssh"

    local ctrl_env=(env PATH="$cbin:$PATH" STUB_GH_LOGIN=alice CODEO_HOME="$chome" CODEO_SERVE_HOME="$chome"
        CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 CODEO_NO_MAN_PAGE=1)

    # Case A: only a worktree exists on spark — rm --container --force must traverse ssh with
    # --container (never --worktree), reach "nothing named codeo-alice-2bd806c9-42 to remove", exit non-zero,
    # and preserve the worktree + dirty file.
    rm -f "$cstate" "$vstate"
    : >"$ssh_log"
    rc=0
    out=$("${ctrl_env[@]}" bash "$repo/.devcontainer/codeo" rm 42 --container --force 2>&1) || rc=$?
    [[ $rc -ne 0 ]] || fail "only-worktree rm --container --force unexpectedly succeeded: $out"
    grep -qF "codeo rm 42 --force --container" "$ssh_log" || fail "Case A did not send --container over ssh: $(cat "$ssh_log")"
    ! grep -qF -- "--worktree" "$ssh_log" || fail "Case A sent --worktree over ssh: $(cat "$ssh_log")"
    [[ "$out" == *"nothing named $a42 to remove"* ]] || fail "Case A failed for wrong reason: $out"
    [[ -d "$wt_root/$a42" && -f "$wt_root/$a42/dirty.txt" && -f "$wt_root/.meta-$a42" ]] ||
        fail "only-worktree rm --container --force deleted worktree!"

    # Case B: both container codeo-alice-2bd806c9-42 (+ volume) and worktree codeo-alice-2bd806c9-42 exist on spark —
    # rm --container must traverse ssh with --container, remove the container + volume on spark,
    # and leave the worktree intact.
    : >"$cstate"
    : >"$vstate"
    : >"$dlog"
    : >"$ssh_log"
    rc=0
    out=$("${ctrl_env[@]}" bash "$repo/.devcontainer/codeo" rm 42 --container 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "both-present rm --container failed: rc=$rc out=$out"
    grep -qF "codeo rm 42 --container" "$ssh_log" || fail "Case B did not traverse ssh with --container: $(cat "$ssh_log")"
    ! grep -qF -- "--worktree" "$ssh_log" || fail "Case B sent --worktree over ssh: $(cat "$ssh_log")"
    [[ ! -f "$cstate" && ! -f "$vstate" ]] || fail "both-present rm --container did not remove container and volume"
    grep -qE "^rm .*$a42" "$dlog" || fail "docker rm not called for $a42: $(cat "$dlog")"
    grep -qE "^volume rm .*$a42" "$dlog" || fail "docker volume rm not called for $a42: $(cat "$dlog")"
    [[ -d "$wt_root/$a42" && -f "$wt_root/$a42/dirty.txt" && -f "$wt_root/.meta-$a42" ]] ||
        fail "both-present rm --container deleted the worktree!"
}

t_pool_issue_start_forwards_all_four_flags_and_handles_older_host() {
    local d="$work/pool-flags" cbin="$work/pool-flags/cbin" chome="$work/pool-flags/chome"
    local ssh_log="$work/pool-flags/ssh.log" trk="$work/pool-flags/track.sh" trk_log="$work/pool-flags/track.log"
    mkdir -p "$d" "$cbin" "$chome"
    make_origin_repo "$d"
    make_stub_bin "$cbin"
    make_stub_tracker "$trk" "$trk_log"

    cp "$repo/.devcontainer/codeo-pool.sh" "$chome/codeo-pool.sh"
    cp "$repo/.devcontainer/codeo-container.sh" "$chome/codeo-container.sh"
    cp "$repo/.devcontainer/codeo-worktree.sh" "$chome/codeo-worktree.sh"
    cp "$repo/.devcontainer/codeo-host.sh" "$chome/codeo-host.sh"
    cp "$repo/.devcontainer/codeo-track.sh" "$chome/codeo-track.sh"
    cp "$repo/.sbx/codeo-sandbox.sh" "$chome/codeo-sandbox.sh"
    printf 'role=controller\nuser=alice\nport=22\nowner=alice\n' >"$chome/serve.conf"
    printf 'spark alice spark.lan 22 caps=linux,docker\n' >"$chome/pool.conf"

    cat >"$cbin/docker" <<'STUB'
#!/usr/bin/env bash
case "$1" in
    ps) exit 0 ;;
esac
exit 0
STUB
    cat >"$cbin/ssh" <<STUB
#!/usr/bin/env bash
remote_cmd=""
for a in "\$@"; do remote_cmd=\$a; done
printf '%s\n' "\$remote_cmd" >>"$ssh_log"
case "\$remote_cmd" in
    *'codeo serve holds'*) echo "serve: none"; exit 0 ;;
    *'codeo serve env'*) exit 0 ;;
    *'codeo issue'*)
        if [[ "\${STUB_OLDER_HOST:-0}" == 1 ]]; then
            echo "usage: codeo issue <N> [<branch>]" >&2
            exit 2
        fi
        exit 0
        ;;
esac
exit 1
STUB
    chmod +x "$cbin/docker" "$cbin/ssh"

    local ctrl_env=(env PATH="$cbin:$PATH" STUB_GH_LOGIN=alice CODEO_HOME="$chome" CODEO_SERVE_HOME="$chome"
        CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 CODEO_NO_MAN_PAGE=1)
    local out rc=0

    # 1. Explicit --engine, --rebuild, --allow-privileged, and --verbose all reach spark over SSH.
    : >"$ssh_log"
    out=$("${ctrl_env[@]}" bash "$repo/.devcontainer/codeo" issue 42 feat/42-ios --host spark --container --engine agy --rebuild --allow-privileged --verbose 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "issue with all 4 flags failed: rc=$rc out=$out"
    grep -qF "codeo issue 42 feat/42-ios --container --yes --engine agy --rebuild --allow-privileged --verbose" "$ssh_log" ||
        fail "remote ssh command lacked flags: $(cat "$ssh_log")"

    # 2. Effective engine (saved in $CODEO_HOME/engine) and CODEO_VERBOSE=1 reach spark via --caps too.
    printf 'agy\n' >"$chome/engine"
    : >"$ssh_log"
    rc=0
    out=$("${ctrl_env[@]}" CODEO_VERBOSE=1 bash "$repo/.devcontainer/codeo" issue 42 feat/42-ios --caps linux,docker --container 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "issue with saved engine + CODEO_VERBOSE failed: rc=$rc out=$out"
    grep -qF "codeo issue 42 feat/42-ios --container --yes --engine agy --verbose" "$ssh_log" ||
        fail "effective engine/CODEO_VERBOSE not forwarded: $(cat "$ssh_log")"
    rm -f "$chome/engine"

    # 3. Older pool host rejecting flags (exit 2) fails clearly naming spark.
    : >"$ssh_log"
    rc=0
    out=$("${ctrl_env[@]}" STUB_OLDER_HOST=1 bash "$repo/.devcontainer/codeo" issue 42 feat/42-ios --host spark --container --engine agy --rebuild 2>&1) || rc=$?
    [[ $rc -eq 1 ]] || fail "older host expected exit 1: rc=$rc out=$out"
    [[ "$out" == *"pool: spark rejected the start command"* && "$out" == *"older codeo"* && "$out" == *"codeo update on spark"* ]] ||
        fail "older host message unclear: $out"
}

t_list_real_worktree_script_failure() {
    local d="$work/list-wt-fail" bin="$work/list-wt-fail/bin" wt_root="$work/list-wt-fail/worktrees"
    local home_d="$work/list-wt-fail/home" trk="$work/list-wt-fail/track.sh" trk_log="$work/list-wt-fail/track.log"
    mkdir -p "$d" "$bin" "$wt_root" "$home_d"
    make_origin_repo "$d"
    make_stub_bin "$bin"
    make_stub_tracker "$trk" "$trk_log"

    # Create a real worktree #42 so real codeo-worktree.sh has a worktree to inspect.
    env PATH="$bin:$PATH" STUB_GH_LOGIN=alice CODEO_HOME="$home_d" CODEO_WORKTREE_ROOT="$wt_root" \
        CODEO_REPO_URL="$d/origin.git" CODEO_TRACK="$trk" CODEO_NO_GH_AUTH=1 \
        bash "$repo/.devcontainer/codeo-worktree.sh" issue 42 feat/42-ios --yes >/dev/null ||
        fail "failed to create worktree 42"

    # Stub docker (1 container #4) and sbx (1 sandbox #133).
    cat >"$bin/docker" <<'STUB'
#!/usr/bin/env bash
case "${1:-}" in
    ps) printf 'codeo-alice-2bd806c9-4\trunning\tUp 1 hour\n' ;;
    inspect) printf '/codeo-alice-2bd806c9-4\timg:1\tvol-4\talice\tacme/app\tissue\t/workspaces=volume:vol-4\n' ;;
    exec) exit 0 ;;
esac
exit 0
STUB
    cat >"$bin/sbx" <<'STUB'
#!/usr/bin/env bash
if [[ "${1:-}" == ls ]]; then
    printf 'NAME AGENT STATUS\ncodeo-133 claude running\n'
fi
exit 0
STUB
    chmod +x "$bin/docker" "$bin/sbx"

    local outf="$d/out" errf="$d/err" out err rc

    # Case 1: Invalid CODEO_WORKTREE_ROOT makes real codeo-worktree.sh exit 1 with its own reason.
    # Container #4 and sandbox #133 rows must still print, stderr must warn, exit status must be 1.
    rc=0
    env PATH="$bin:$PATH" STUB_GH_LOGIN=alice CODEO_HOME="$home_d" CODEO_WORKTREE_ROOT="relative/bad/path" \
        CODEO_REPO_URL="$d/origin.git" CODEO_NO_GH_AUTH=1 CODEO_NO_MAN_PAGE=1 \
        bash "$repo/.devcontainer/codeo" list >"$outf" 2>"$errf" || rc=$?
    out=$(cat "$outf"); err=$(cat "$errf")
    [[ $rc -eq 1 ]] || fail "invalid root: rc=$rc want 1 (err: $err)"
    [[ "$out" == *"#4"*"container"*"codeo-alice-2bd806c9-4"* && "$out" == *"#133"*"sandbox"*"codeo-133"* ]] ||
        fail "invalid root: missing container/sandbox rows: $out"
    [[ "$err" == $'codeo: could not list worktrees\n  worktree: CODEO_WORKTREE_ROOT must be an absolute path' ]] ||
        fail "invalid root: unexpected stderr: $err"

    # Case 2: Valid worktree dir exists, docker down and gh fails, sbx present:
    # real codeo-worktree.sh dies in owner_raw; codeo list reports both docker and worktree failures,
    # still prints the sandbox row, and exits 1.
    printf '#!/usr/bin/env bash\necho "daemon unavailable" >&2\nexit 1\n' >"$bin/docker"
    printf '#!/usr/bin/env bash\nexit 1\n' >"$bin/gh"
    chmod +x "$bin/docker" "$bin/gh"
    rc=0
    env PATH="$bin:$PATH" CODEO_HOME="$home_d" CODEO_WORKTREE_ROOT="$wt_root" \
        CODEO_REPO_URL="$d/origin.git" CODEO_NO_GH_AUTH=1 CODEO_NO_MAN_PAGE=1 \
        bash "$repo/.devcontainer/codeo" list >"$outf" 2>"$errf" || rc=$?
    out=$(cat "$outf"); err=$(cat "$errf")
    [[ $rc -eq 1 ]] || fail "gh fail: rc=$rc want 1 (err: $err)"
    [[ "$out" == *"#133"*"sandbox"*"codeo-133"* ]] || fail "gh fail: missing sandbox row: $out"
    grep -qF "codeo: could not list docker containers" <<<"$err" || fail "gh fail: missing docker warning: $err"
    grep -qF "codeo: could not list worktrees" <<<"$err" || fail "gh fail: missing worktree warning: $err"
    grep -qF "  worktree: cannot tell who you are:" <<<"$err" || fail "gh fail: missing worktree reason: $err"

    # Case 3: Valid worktree dir + working gh + working docker + working sbx:
    # succeeds (exit 0), empty stderr, lists container #4, worktree #42 and sandbox #133.
    make_stub_bin "$bin"
    cat >"$bin/docker" <<'STUB'
#!/usr/bin/env bash
case "${1:-}" in
    ps) printf 'codeo-alice-2bd806c9-4\trunning\tUp 1 hour\n' ;;
    inspect) printf '/codeo-alice-2bd806c9-4\timg:1\tvol-4\talice\tacme/app\tissue\t/workspaces=volume:vol-4\n' ;;
    exec) exit 0 ;;
esac
exit 0
STUB
    chmod +x "$bin/docker"
    rc=0
    env PATH="$bin:$PATH" STUB_GH_LOGIN=alice CODEO_HOME="$home_d" CODEO_WORKTREE_ROOT="$wt_root" \
        CODEO_REPO_URL="$d/origin.git" CODEO_NO_GH_AUTH=1 CODEO_NO_MAN_PAGE=1 \
        bash "$repo/.devcontainer/codeo" list >"$outf" 2>"$errf" || rc=$?
    out=$(cat "$outf"); err=$(cat "$errf")
    [[ $rc -eq 0 && -z "$err" ]] || fail "success: rc=$rc err=$err"
    [[ "$out" == *"#4"*"container"*"codeo-alice-2bd806c9-4"* && "$out" == *"#42"*"worktree"*"codeo-alice-2bd806c9-42"*"feat/42-ios"* && "$out" == *"#133"*"sandbox"*"codeo-133"* ]] ||
        fail "success: missing rows: $out"

    # Case 4: Help text and man page no longer claim worktree listing failures are silent.
    out=$(CODEO_NO_MAN_PAGE=1 bash "$repo/.devcontainer/codeo" list --help | tr '\n' ' ')
    ! grep -qF "failure to list worktrees is" <<<"$out" || fail "list --help still says silent"
    grep -qF "worktrees failing to list is reported on stderr" <<<"$out" || fail "list --help lacks worktree warning text"
    ! grep -qF "a failure to list worktrees is silent" "$repo/.devcontainer/codeo.1" || fail "codeo.1 still says silent"
    grep -qF "worktrees failing to list is reported on stderr" "$repo/.devcontainer/codeo.1" || fail "codeo.1 lacks worktree warning text"
}

run_case t_workspace_config_validation
run_case t_pool_caps_hosts_and_pick
run_case t_home_launch_capability_and_host_routing
run_case t_worktree_lifecycle_and_isolation
run_case t_serve_start_worktree_without_docker
run_case t_remote_worktree_open_ssh
run_case t_pool_explicit_container_flag_honored_over_worktree_holder
run_case t_pool_end_to_end_rm_container_vs_worktree_on_worker
run_case t_pool_issue_start_forwards_all_four_flags_and_handles_older_host
run_case t_list_real_worktree_script_failure

if [[ $failed -ne 0 ]]; then
    exit 1
fi
echo "worktree-pool: $pass_count cases passed"
