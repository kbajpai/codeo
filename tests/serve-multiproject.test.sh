#!/usr/bin/env bash
# Guards multi-project shared host service and pool support (issue #591):
# - codeo-serve.sh register / sync / project-scoped status, start, and holds
# - codeo-pool.sh add auto-registering projects and holder/run forwarding project codename
# - home-launch.sh reading $CODEO_SERVE_DIR/project and forwarding it in single-host and pool requests
#
#   bash tests/serve-multiproject.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
serve="$repo/.devcontainer/codeo-serve.sh"
pool="$repo/.devcontainer/codeo-pool.sh"
launch="$repo/.devcontainer/scripts/home-launch.sh"

failures=0
current=""
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

setup_case() {
    cdir="$scratch/$1"
    chome="$cdir/serve-home"
    cbin="$cdir/bin"
    cxdg_data="$cdir/xdg-data"
    cxdg_cfg="$cdir/xdg-cfg"
    mkdir -p "$chome" "$cbin" "$cxdg_data" "$cxdg_cfg" "$cdir/h"
    : >"$cdir/calls"

    cat >"$chome/serve.conf" <<EOF
repo_url=https://github.com/kbajpai/codeo.git
container_script=$chome/codeo-container.sh
user=dev
port=22
name=local
owner=tester
role=controller
EOF
    printf '#!/bin/bash\necho "codeo-container: $*" >>"%s/calls"\nexit 0\n' "$cdir" >"$chome/codeo-container.sh"
    chmod +x "$chome/codeo-container.sh"
    printf '#!/bin/bash\n[[ -n "${STUB_LOGIN:-}" ]] || exit 1\necho "$STUB_LOGIN"\n' >"$cbin/gh"
    chmod +x "$cbin/gh"
}

t_serve_register_and_project_scoped_status() {
    setup_case "$current"
    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
if [[ "$1" == inspect && "$*" == *"backend-tester-9bba5c53-12"* ]]; then
    echo "true"
    exit 0
fi
if [[ "$1" == exec && "$2" == "backend-tester-9bba5c53-12" ]]; then
    exit 0
fi
echo "Error: No such container: $*" >&2
exit 1
STUB
    chmod +x "$cbin/docker"

    # Unknown project is refused (exit 2) without calling docker
    local rc=0 out=""
    out=$(CDIR="$cdir" HOME="$cdir/h" XDG_DATA_HOME="$cxdg_data" CODEO_SERVE_HOME="$chome" \
        PATH="$cbin:$PATH" SSH_ORIGINAL_COMMAND="status 12 unknownproj" \
        bash "$serve" request 2>&1) || rc=$?
    [[ $rc -eq 2 && "$out" == *"serve: refused: unknown project unknownproj"* ]] ||
        fail "unknown project status: rc=$rc out='$out'"
    [[ ! -s "$cdir/calls" ]] || fail "unknown project ran docker: $(cat "$cdir/calls")"

    # Register backend
    out=$(HOME="$cdir/h" CODEO_SERVE_HOME="$chome" bash "$serve" register backend acme/backend develop 2>&1) ||
        fail "register failed: $out"
    [[ "$out" == "serve: registered backend" ]] || fail "register out: $out"

    # Re-registering updates in place (no duplicate line)
    HOME="$cdir/h" CODEO_SERVE_HOME="$chome" bash "$serve" register backend acme/backend main >/dev/null
    [[ "$(grep -c '^backend ' "$chome/serve-projects.conf")" -eq 1 ]] || fail "duplicate register entry"
    grep -qxF 'backend acme/backend main' "$chome/serve-projects.conf" || fail "register not updated"

    # Project-scoped status checks backend-tester-9bba5c53-12 and its /workspaces/backend-12 lock
    rc=0
    out=$(CDIR="$cdir" HOME="$cdir/h" XDG_DATA_HOME="$cxdg_data" CODEO_SERVE_HOME="$chome" \
        PATH="$cbin:$PATH" SSH_ORIGINAL_COMMAND="status 12 backend" \
        bash "$serve" request 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == "serve: backend-tester-9bba5c53-12 running lock taken" ]] ||
        fail "backend status: rc=$rc out='$out'"
    grep -qF '/workspaces/backend-12/.codeo/active' "$cdir/calls" ||
        fail "wrong lock path: $(cat "$cdir/calls")"
}

t_serve_project_scoped_start_and_holds() {
    setup_case "$current"
    # Verify codeo-serve.sh runs the host's own bundled codeo-container.sh parameterized by project config
    # (never downloading per-project scripts from the external project repository).
    cat >"$chome/codeo-container.sh" <<'STUB'
#!/bin/bash
echo "bundled-container codename=${CODEO_PROJECT_CODENAME-unset} base=${CODEO_BASE_BRANCH-unset} repo=$CODEO_REPO_URL mode=${CODEO_HOST_MODE-unset} verbose=${CODEO_VERBOSE-unset} args=$*" >>"$CDIR/calls"
exit 0
STUB
    chmod +x "$chome/codeo-container.sh"
    cat >"$cbin/curl" <<'STUB'
#!/bin/bash
echo "UNEXPECTED-CURL $*" >>"$CDIR/calls"
exit 99
STUB
    chmod +x "$cbin/curl"

    # Create a real local git bare repo so origin_has_branch passes cleanly, or stub git
    cat >"$cbin/git" <<'STUB'
#!/bin/bash
echo "git $*" >>"$CDIR/calls"
case "$*" in
    *ls-remote*) echo "1111111111111111111111111111111111111111	refs/heads/feat/12-api"; exit 0 ;;
    *rev-parse*) echo "1111111111111111111111111111111111111111"; exit 0 ;;
    *) exit 0 ;;
esac
STUB
    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    exec) exit 0 ;;
    ps)
        if [[ "$*" == *"backend-tester-9bba5c53-12"* ]]; then echo "backend-tester-9bba5c53-12"; fi
        exit 0
        ;;
esac
exit 0
STUB
    chmod +x "$cbin/git" "$cbin/docker"

    HOME="$cdir/h" CODEO_SERVE_HOME="$chome" bash "$serve" register backend acme/backend main >/dev/null

    # Start for backend uses host's bundled container script parameterized with backend config and zero curl calls
    local rc=0 out=""
    out=$(CDIR="$cdir" HOME="$cdir/h" XDG_DATA_HOME="$cxdg_data" CODEO_SERVE_HOME="$chome" \
        CODEO_SERVE_LOCK_TRIES=1 CODEO_SERVE_LOCK_SLEEP=0 \
        PATH="$cbin:$PATH" SSH_ORIGINAL_COMMAND="start 12 feat/12-api backend" \
        bash "$serve" request 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"serve: started backend-tester-9bba5c53-12"* ]] ||
        fail "backend start: rc=$rc out='$out' calls=$(cat "$cdir/calls")"
    grep -qF 'bundled-container codename=backend base=main repo=https://github.com/acme/backend.git mode=unset verbose=unset args=issue 12 feat/12-api --login-from-serve' "$cdir/calls" ||
        fail "wrong container call: $(cat "$cdir/calls")"
    ! grep -q 'UNEXPECTED-CURL' "$cdir/calls" || fail "serve attempted to download per-project scripts: $(cat "$cdir/calls")"
    [[ ! -e "$cxdg_data/backend/codeo-container.sh" ]] || fail "serve created per-project container script"

    # Start for backend with --engine agy --verbose forwards CODEO_HOST_MODE=agy and CODEO_VERBOSE=1
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" HOME="$cdir/h" XDG_DATA_HOME="$cxdg_data" CODEO_SERVE_HOME="$chome" \
        CODEO_SERVE_LOCK_TRIES=1 CODEO_SERVE_LOCK_SLEEP=0 \
        PATH="$cbin:$PATH" SSH_ORIGINAL_COMMAND="start 12 feat/12-api backend --engine agy --verbose" \
        bash "$serve" request 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"serve: started backend-tester-9bba5c53-12"* ]] ||
        fail "backend start engine+verbose: rc=$rc out='$out' calls=$(cat "$cdir/calls")"
    grep -qF 'bundled-container codename=backend base=main repo=https://github.com/acme/backend.git mode=agy verbose=1 args=issue 12 feat/12-api --login-from-serve' "$cdir/calls" ||
        fail "wrong container call with engine+verbose: $(cat "$cdir/calls")"

    # holds 12 backend finds backend-tester-9bba5c53-12; holds 12 (codeo) prints none
    out=$(CDIR="$cdir" HOME="$cdir/h" CODEO_SERVE_HOME="$chome" PATH="$cbin:$PATH" bash "$serve" holds 12 backend 2>&1)
    [[ "$out" == "serve: holds backend-tester-9bba5c53-12" ]] || fail "holds backend: $out"
    out=$(CDIR="$cdir" HOME="$cdir/h" CODEO_SERVE_HOME="$chome" PATH="$cbin:$PATH" bash "$serve" holds 12 2>&1)
    [[ "$out" == "serve: none" ]] || fail "holds default: $out"
}

t_serve_sync_populates_volume_and_registers_workers() {
    setup_case "$current"
    printf 'spark me spark.lan 22\nstudio me studio.lan 2222\n' >"$chome/pool.conf"
    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    image | volume) exit 0 ;;
    run)
        if [[ "$*" == *"--entrypoint id"* ]]; then echo "1000"; fi
        exit 0
        ;;
esac
exit 0
STUB
    cat >"$cbin/ssh" <<'STUB'
#!/bin/bash
echo "ssh $*" >>"$CDIR/calls"
echo "serve: registered backend"
exit 0
STUB
    chmod +x "$cbin/docker" "$cbin/ssh"

    # With default XDG_DATA_HOME (unset), target volume is unsuffixed backend-serve-tester-9bba5c53
    local rc=0 out=""
    out=$(CDIR="$cdir" STUB_LOGIN=tester HOME="$cdir/h" CODEO_SERVE_HOME="$chome" \
        PATH="$cbin:$PATH" bash "$serve" sync backend acme/backend develop 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == "serve: synced backend" ]] ||
        fail "sync: rc=$rc out='$out' calls=$(cat "$cdir/calls")"
    grep -qxF 'backend acme/backend develop' "$chome/serve-projects.conf" || fail "not registered locally"
    grep -qF -- '-v backend-serve-tester-9bba5c53:/dst' "$cdir/calls" || fail "target volume not populated: $(cat "$cdir/calls")"
    grep -qF -- 'ubuntu:26.04@sha256:' "$cdir/calls" || fail "sync did not use digest-pinned utility image: $(cat "$cdir/calls")"
    grep -qF -- "ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -- me@spark.lan bash -lc '" "$cdir/calls" &&
        grep -qF -- 'me@spark.lan' <(grep -F 'codeo serve register backend acme/backend develop' "$cdir/calls") ||
        fail "spark not registered: $(cat "$cdir/calls")"
    grep -qF -- "-p 2222 -- me@studio.lan bash -lc '" "$cdir/calls" &&
        grep -qF -- 'me@studio.lan' <(grep -F 'codeo serve register backend acme/backend develop' "$cdir/calls") ||
        fail "studio not registered: $(cat "$cdir/calls")"

    # With custom XDG_DATA_HOME, target volume gets matching 8-hex suffix
    : >"$cdir/calls"
    out=$(CDIR="$cdir" STUB_LOGIN=tester HOME="$cdir/h" XDG_DATA_HOME="$cxdg_data" CODEO_SERVE_HOME="$chome" \
        PATH="$cbin:$PATH" bash "$serve" sync backend acme/backend develop 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "sync custom xdg: rc=$rc out='$out'"
    grep -qE -- '-v backend-serve-tester-9bba5c53-[0-9a-f]{8}:/dst' "$cdir/calls" ||
        fail "custom xdg target volume missing hash suffix: $(cat "$cdir/calls")"
}

t_pool_add_auto_registers_projects_and_holder_forwards_codename() {
    setup_case "$current"
    printf 'backend acme/backend develop\n' >"$chome/serve-projects.conf"
    mkdir -p "$cxdg_cfg/codeo"
    printf '{"projects":{"frontend":{"repo":"acme/frontend","baseBranch":"main"}}}\n' >"$cxdg_cfg/codeo/projects.json"
    printf 'host.docker.internal ssh-ed25519 AAAAHOST\n' >"$chome/serve.known_hosts"

    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    image) exit 0 ;;
    ps) exit 0 ;;
    run)
        if [[ "$*" == *":/d:ro"* ]]; then echo "ssh-ed25519 AAAAPUBKEY"; else cat >/dev/null; fi
        exit 0
        ;;
esac
exit 0
STUB
    cat >"$cbin/ssh" <<'STUB'
#!/bin/bash
echo "ssh $*" >>"$CDIR/calls"
case "$*" in
    *authorize*)
        printf 'serve: platform linux\nserve: hostkey ssh-ed25519 AAAAWKHOST\nserve: authorized spark\n'
        ;;
    *'holds 12 backend'*)
        echo "serve: holds backend-tester-12"
        ;;
    *register*)
        echo "serve: registered"
        ;;
esac
exit 0
STUB
    chmod +x "$cbin/docker" "$cbin/ssh"

    local rc=0 out=""
    out=$(CDIR="$cdir" STUB_LOGIN=tester HOME="$cdir/h" XDG_CONFIG_HOME="$cxdg_cfg" CODEO_SERVE_HOME="$chome" \
        PATH="$cbin:$PATH" bash "$pool" add spark me@spark.lan 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == "pool: added spark (linux)" ]] || fail "pool add: rc=$rc out='$out'"
    grep -qF "codeo serve register backend acme/backend develop" "$cdir/calls" ||
        fail "backend not auto-registered on add: $(cat "$cdir/calls")"
    grep -qF "codeo serve register frontend acme/frontend main" "$cdir/calls" ||
        fail "frontend not auto-registered on add: $(cat "$cdir/calls")"

    # holder 12 backend forwards `holds 12 backend` and returns spark
    out=$(CDIR="$cdir" STUB_LOGIN=tester HOME="$cdir/h" CODEO_SERVE_HOME="$chome" \
        PATH="$cbin:$PATH" bash "$pool" holder 12 backend 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == "spark" ]] || fail "holder backend: rc=$rc out='$out'"
    grep -qF "codeo serve holds 12 backend" "$cdir/calls" || fail "holds lacked codename: $(cat "$cdir/calls")"
}

t_home_launch_forwards_project_marker() {
    setup_case "$current"
    local sdir="$cdir/serve-dir"
    mkdir -p "$sdir"
    printf 'user=me\nhost=host.docker.internal\nport=22\n' >"$sdir/client.conf"
    : >"$sdir/id_ed25519"
    : >"$sdir/known_hosts"
    printf 'backend\n' >"$sdir/project"

    cat >"$cbin/ssh" <<'STUB'
#!/bin/bash
echo "ssh $*" >>"$CDIR/calls"
case "$*" in
    *'status 12 backend'*) echo "serve: backend-tester-12 missing" ;;
    *'start 12 feat/12-api backend'*) echo "serve: started backend-tester-12" ;;
    *) echo "serve: unexpected: $*" >&2; exit 1 ;;
esac
exit 0
STUB
    chmod +x "$cbin/ssh"

    # Single-host mode forwards backend
    local rc=0 out=""
    out=$(CDIR="$cdir" CODEO_SERVE_DIR="$sdir" PATH="$cbin:$PATH" bash "$launch" start 12 feat/12-api 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"home-launch: started on host.docker.internal"* ]] ||
        fail "single-host start: rc=$rc out='$out'"
    grep -qF 'start 12 feat/12-api backend' "$cdir/calls" || fail "single-host lacked project: $(cat "$cdir/calls")"

    # Pool mode forwards backend on both status probe and start
    : >"$cdir/calls"
    printf 'spark me spark.lan 22\n' >"$sdir/pool.conf"
    out=$(CDIR="$cdir" CODEO_SERVE_DIR="$sdir" CODEO_POOL_STATE="$cdir/pool-state" \
        PATH="$cbin:$PATH" bash "$launch" start 12 feat/12-api 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"home-launch: started on spark"* ]] ||
        fail "pool start: rc=$rc out='$out'"
    grep -qF 'status 12 backend' "$cdir/calls" || fail "pool status lacked project: $(cat "$cdir/calls")"
    grep -qF 'start 12 feat/12-api backend' "$cdir/calls" || fail "pool start lacked project: $(cat "$cdir/calls")"

    # Pool mode forwards project + --engine agy + --verbose together
    : >"$cdir/calls"
    out=$(CDIR="$cdir" CODEO_SERVE_DIR="$sdir" CODEO_POOL_STATE="$cdir/pool-state" \
        PATH="$cbin:$PATH" bash "$launch" start 12 feat/12-api --engine agy --verbose 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"home-launch: started on spark"* ]] ||
        fail "pool start engine+verbose: rc=$rc out='$out'"
    grep -qF 'start 12 feat/12-api backend --engine agy --verbose' "$cdir/calls" ||
        fail "pool start lacked project+engine+verbose: $(cat "$cdir/calls")"
}

t_pool_list_forwards_project_and_sync_updates_secondary_volumes() {
    setup_case "$current"
    printf 'spark me spark.lan 22\n' >"$chome/pool.conf"
    printf 'backend acme/backend develop\n' >"$chome/serve-projects.conf"
    printf 'host.docker.internal ssh-ed25519 AAAAHOST\n' >"$chome/serve.known_hosts"

    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    image | volume) exit 0 ;;
    run) cat >/dev/null; exit 0 ;;
esac
exit 0
STUB
    cat >"$cbin/ssh" <<'STUB'
#!/bin/bash
echo "ssh $*" >>"$CDIR/calls"
case "$*" in
    *'codeo serve env'*) exit 0 ;;
    *'codeo --project backend list --pool-rows'*)
        printf '1\t12\t#12\tcontainer\tbackend-tester-12\tbackend-tester-12\trunning\t1h\tclean\tfeat/12\n'
        exit 0
        ;;
esac
exit 0
STUB
    chmod +x "$cbin/docker" "$cbin/ssh"

    # pool list --project backend forwards --project backend to workers
    local rc=0 out=""
    out=$(CDIR="$cdir" STUB_LOGIN=tester HOME="$cdir/h" CODEO_SERVE_HOME="$chome" \
        PATH="$cbin:$PATH" bash "$pool" list --project backend 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"spark"$'\t'*"backend-tester-12"* ]] ||
        fail "pool list --project: rc=$rc out='$out' calls=$(cat "$cdir/calls")"
    grep -qF "codeo --project backend list --pool-rows" "$cdir/calls" ||
        fail "pool list omitted --project: $(cat "$cdir/calls")"

    # pool sync updates existing backend-serve-tester-9bba5c53 volume alongside primary volume
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" STUB_LOGIN=tester HOME="$cdir/h" CODEO_SERVE_HOME="$chome" \
        PATH="$cbin:$PATH" bash "$pool" sync 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "pool sync secondary: rc=$rc out='$out'"
    grep -qF -- '-v backend-serve-tester-9bba5c53:/d' "$cdir/calls" ||
        fail "pool sync did not update backend-serve-tester-9bba5c53: $(cat "$cdir/calls")"
}

t_serve_uninstall_cleans_secondary_volumes_and_deauthorizes_workers() {
    setup_case "$current"
    local cssh="$cdir/ssh"
    mkdir -p "$cssh"
    printf 'backend acme/backend main\nfrontend acme/frontend develop\n' >"$chome/serve-projects.conf"
    printf 'spark me 10.0.0.2 22\nstudio me 10.0.0.3 2222\n' >"$chome/pool.conf"
    printf 'restrict,command="CODEO_SERVE_HOME=%s bash %s request" ssh-ed25519 AAAACTRLKEY codeo-serve\n' "$chome" "$serve" >"$cssh/authorized_keys"
    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    volume)
        if [[ "$2" == rm && "$3" == "frontend-serve-tester-9bba5c53" ]]; then exit 1; fi
        exit 0
        ;;
esac
exit 0
STUB
    cat >"$cbin/ssh" <<'STUB'
#!/bin/bash
echo "ssh $*" >>"$CDIR/calls"
case "$*" in
    *'10.0.0.3'*) exit 255 ;;
esac
exit 0
STUB
    chmod +x "$cbin/docker" "$cbin/ssh"

    local rc=0 out=""
    out=$(CDIR="$cdir" STUB_LOGIN=tester HOME="$cdir/h" CODEO_SERVE_HOME="$chome" CODEO_SSH_DIR="$cssh" \
        PATH="$cbin:$PATH" bash "$serve" uninstall 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"serve: uninstalled"* ]] || fail "uninstall failed: rc=$rc out='$out'"
    grep -qF -- 'docker volume rm backend-serve-tester-9bba5c53' "$cdir/calls" || fail "secondary backend volume not removed: $(cat "$cdir/calls")"
    grep -qF -- '-v frontend-serve-tester-9bba5c53:/d --entrypoint bash ubuntu:26.04@sha256:' "$cdir/calls" || fail "in-use frontend volume not wiped via util image: $(cat "$cdir/calls")"
    grep -qF -- "ssh -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -- me@10.0.0.2 bash -lc '" "$cdir/calls" &&
        grep -qF -- 'me@10.0.0.2' <(grep -F 'codeo serve deauthorize ssh-ed25519 AAAACTRLKEY' "$cdir/calls") ||
        fail "spark worker not deauthorized: $(cat "$cdir/calls")"
    [[ "$out" == *"deauthorized controller key on pool worker spark"* ]] || fail "missing spark deauth message: $out"
    [[ "$out" == *"warning: pool worker studio"* && "$out" == *"codeo serve deauthorize ssh-ed25519 AAAACTRLKEY"* ]] ||
        fail "missing unreachable studio warning: $out"
    [[ ! -e "$chome/serve-projects.conf" && ! -e "$chome/pool.conf" ]] || fail "serve-projects.conf or pool.conf left behind"
}

t_pool_sync_updates_verified_legacy_secondary_volume_and_skips_foreign() {
    setup_case "$current"
    local cssh="$cdir/ssh"
    mkdir -p "$cssh"
    local my_pub="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMYSECKEY123"
    local other_pub="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOTHERSECKEY999"
    printf 'backend acme/backend main\n' >"$chome/serve-projects.conf"
    printf 'spark me 10.0.0.2 22\n' >"$chome/pool.conf"
    printf 'host.docker.internal ssh-ed25519 LOCALHOSTKEY\n' >"$chome/serve.known_hosts"
    printf '10.0.0.2 ssh-ed25519 SPARKHOSTKEY\n' >"$chome/pool.known_hosts"
    printf 'restrict,command="CODEO_SERVE_HOME=%s bash %s request" %s codeo-serve\n' "$chome" "$serve" "$my_pub" >"$cssh/authorized_keys"
    chmod 600 "$cssh/authorized_keys"

    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    volume)
        case "$2" in
            inspect)
                vol="${*: -1}"
                if [[ "$*" == *"--format"* ]]; then exit 0; fi
                # Primary hashed volume exists; secondary hashed volume does NOT exist; secondary legacy volume DOES exist.
                if [[ "$vol" == "backend-serve-tester-9bba5c53" ]]; then exit 1; fi
                exit 0
                ;;
        esac
        ;;
    run)
        case "$*" in
            *"--entrypoint cat"*"/d/id_ed25519.pub"*)
                cat "$CDIR/sec_pub"
                exit 0
                ;;
            *)
                cat >/dev/null
                exit 0
                ;;
        esac
        ;;
esac
exit 0
STUB
    chmod +x "$cbin/docker"

    # 1. Verified legacy secondary project volume: synced.
    printf '%s\n' "$my_pub" >"$cdir/sec_pub"
    : >"$cdir/calls"
    local rc=0 out=""
    out=$(env -u XDG_DATA_HOME CDIR="$cdir" STUB_LOGIN=tester HOME="$cdir/h" CODEO_SERVE_HOME="$chome" CODEO_SSH_DIR="$cssh" \
        PATH="$cbin:$PATH" bash "$pool" sync 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "legacy secondary sync failed: rc=$rc out='$out'"
    grep -qF -- '-v backend-serve-tester:/d ' "$cdir/calls" ||
        fail "legacy secondary volume not synced: $(cat "$cdir/calls")"

    # 2. Foreign/colliding legacy secondary project volume: skipped (not written).
    printf '%s\n' "$other_pub" >"$cdir/sec_pub"
    : >"$cdir/calls"
    rc=0
    out=$(env -u XDG_DATA_HOME CDIR="$cdir" STUB_LOGIN=tester HOME="$cdir/h" CODEO_SERVE_HOME="$chome" CODEO_SSH_DIR="$cssh" \
        PATH="$cbin:$PATH" bash "$pool" sync 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "foreign secondary sync rc=$rc out='$out'"
    if grep -qF -- '-v backend-serve-tester:/d ' "$cdir/calls"; then
        fail "foreign legacy secondary volume was written: $(cat "$cdir/calls")"
    fi
}

t_serve_worker_calls_find_codeo_in_install_dir_outside_login_path() {
    setup_case "$current"
    local whome="$cdir/worker_home" cssh="$cdir/ssh" wsys
    # shellcheck source=fixtures/system-mirror.sh
    source "$repo/tests/fixtures/system-mirror.sh"
    wsys="$cdir/wsys"; system_mirror "$wsys"
    ln -sf "$(command -v bash)" "$wsys/bash"
    mkdir -p "$whome/login" "$whome/.local/bin" "$cssh"
    printf 'PATH="%s/login:%s"\n' "$whome" "$wsys" >"$whome/.profile"
    cat >"$whome/.local/bin/codeo" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$cdir/worker_codeo_calls"
STUB
    chmod +x "$whome/.local/bin/codeo"
    printf 'role=controller\nname=local\nowner=tester\nuser=me\nport=22\n' >"$chome/serve.conf"
    printf 'host.docker.internal ssh-ed25519 LOCALKEY\n' >"$chome/serve.known_hosts"
    printf 'spark me 10.0.0.2 22\n' >"$chome/pool.conf"
    printf '10.0.0.2 ssh-ed25519 SPARKKEY\n' >"$chome/pool.known_hosts"
    printf 'restrict,command="CODEO_SERVE_HOME=%s bash %s request" ssh-ed25519 AAAACTRLKEY codeo-serve\n' "$chome" "$serve" >"$cssh/authorized_keys"
    printf 'ssh-ed25519 AAAACTRLKEY codeo-serve\n' >"$cdir/ctrl_pub"
    cat >"$cbin/ssh" <<STUB
#!/usr/bin/env bash
args=("\$@")
cmd="\${args[\${#args[@]}-1]}"
unset CODEO_HOME CODEO_SERVE_HOME
HOME="$whome" exec bash -c "\$cmd"
STUB
    chmod +x "$cbin/ssh"
    cat >"$cbin/docker" <<'STUB'
#!/usr/bin/env bash
case "$1" in
    run)
        if [[ "$*" == *"/d/id_ed25519.pub"* ]]; then
            cat "$CDIR/ctrl_pub"
            exit 0
        fi
        cat >/dev/null
        exit 0
        ;;
esac
exit 0
STUB
    chmod +x "$cbin/docker"

    local rc=0 out=""
    out=$(CDIR="$cdir" STUB_LOGIN=tester HOME="$cdir/h" CODEO_SERVE_HOME="$chome" \
        PATH="$cbin:$PATH" bash "$serve" sync backend acme/backend develop 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == "serve: synced backend" ]] || fail "sync: rc=$rc out='$out'"
    grep -qxF 'serve register backend acme/backend develop' "$cdir/worker_codeo_calls" ||
        fail "register did not reach ~/.local/bin/codeo: $(cat "$cdir/worker_codeo_calls" 2>&1 || true)"

    : >"$cdir/worker_codeo_calls"
    rc=0
    out=$(CDIR="$cdir" STUB_LOGIN=tester HOME="$cdir/h" CODEO_SERVE_HOME="$chome" CODEO_SSH_DIR="$cssh" \
        PATH="$cbin:$PATH" bash "$serve" uninstall 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"deauthorized controller key on pool worker spark"* ]] || fail "uninstall: rc=$rc out='$out'"
    grep -qxF 'serve deauthorize ssh-ed25519 AAAACTRLKEY' "$cdir/worker_codeo_calls" ||
        fail "deauthorize did not reach ~/.local/bin/codeo: $(cat "$cdir/worker_codeo_calls" 2>&1 || true)"
}

cases=(
    t_serve_worker_calls_find_codeo_in_install_dir_outside_login_path
    t_serve_register_and_project_scoped_status
    t_serve_project_scoped_start_and_holds
    t_serve_sync_populates_volume_and_registers_workers
    t_pool_add_auto_registers_projects_and_holder_forwards_codename
    t_home_launch_forwards_project_marker
    t_pool_list_forwards_project_and_sync_updates_secondary_volumes
    t_serve_uninstall_cleans_secondary_volumes_and_deauthorizes_workers
    t_pool_sync_updates_verified_legacy_secondary_volume_and_skips_foreign
)
for current in "${cases[@]}"; do
    "$current"
done
if ((failures > 0)); then exit 1; fi
echo "all cases passed"
