#!/usr/bin/env bash
# Guards configurable container runtime (container.*), committed base-branch trust boundary,
# per-host privileged opt-in (privileged.json / --allow-privileged), shared cache volumes,
# Docker Compose sidecar lifecycle (up on issue, down on rm), host GCP mount guardrail, and
# v1.8.0 backward compatibility (issue #592).
#
#   bash tests/container-runtime.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
container_sh="$repo/.devcontainer/codeo-container.sh"
codeo_sh="$repo/.devcontainer/codeo"

failures=0
current=""
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# setup_runtime_case <name> <base-config-json> [compose-yml]
setup_runtime_case() {
    local cname=$1 cfg=$2 comp=${3:-}
    cdir="$scratch/$cname"
    cbin="$cdir/bin"
    crepo="$cdir/repo"
    chome="$cdir/home"
    cxdg_cfg="$cdir/xdg-cfg"
    cxdg_data="$cdir/xdg-data"
    mkdir -p "$cbin" "$crepo/.codeo" "$crepo/.devcontainer" "$chome" "$cxdg_cfg" "$cxdg_data"
    : >"$cdir/calls"

    git -C "$crepo" init -q -b main
    git -C "$crepo" config user.name "Test User"
    git -C "$crepo" config user.email "test@example.com"
    git -C "$crepo" remote add origin "https://github.com/kbajpai/codeo.git"
    printf 'FROM ubuntu:24.04\n' >"$crepo/.devcontainer/Dockerfile"
    printf '%s\n' "$cfg" >"$crepo/.codeo/config.json"
    if [[ -n "$comp" ]]; then
        printf '%s\n' "$comp" >"$crepo/.devcontainer/compose.yml"
    fi
    git -C "$crepo" add -A
    git -C "$crepo" commit -q -m "base"
    git -C "$crepo" update-ref refs/remotes/origin/main HEAD
    git -C "$crepo" checkout -q -b feat/10-work

    # Copy codeo-container.sh into cxdg_data/codeo so script_dir is isolated
    mkdir -p "$cxdg_data/codeo"
    cp "$container_sh" "$cxdg_data/codeo/codeo-container.sh"
    chmod +x "$cxdg_data/codeo/codeo-container.sh"
    printf '#!/bin/bash\nexit 0\n' >"$cxdg_data/codeo/codeo-sandbox.sh"
    printf '#!/bin/bash\nexit 0\n' >"$cxdg_data/codeo/codeo-host.sh"
    printf '#!/bin/bash\nexit 0\n' >"$cxdg_data/codeo/codeo-track.sh"
    chmod +x "$cxdg_data/codeo/codeo-sandbox.sh" "$cxdg_data/codeo/codeo-host.sh" "$cxdg_data/codeo/codeo-track.sh"

    cat >"$cbin/gh" <<'STUB'
#!/bin/bash
if [[ "$1" == api && "$2" == user ]]; then echo "tester"; exit 0; fi
exit 1
STUB
    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    info) exit 0 ;;
    inspect) exit 1 ;;
    ps)
        if [[ -n "${STUB_PS_OUT:-}" ]]; then printf '%s\n' "$STUB_PS_OUT"; fi
        exit 0
        ;;
    image)
        if [[ "$2" == inspect ]]; then
            if [[ "$*" == *"codeo.owner"* ]]; then echo "tester"; exit 0; fi
            if [[ "$*" == *"codeo.repo"* ]]; then echo "kbajpai/codeo"; exit 0; fi
            if [[ "$*" == *"codeo.dockerfile.sha256"* ]]; then echo "abc123"; exit 0; fi
            if [[ "$*" == *"codeo.ref"* ]]; then echo "deadbeef"; exit 0; fi
            exit 0
        fi
        exit 0
        ;;
    volume)
        if [[ "$2" == inspect ]]; then
            last=""
            for last in "$@"; do :; done
            # Track created volumes in $CDIR/volumes
            if [[ -f "$CDIR/volumes" ]] && grep -qxF "$last" "$CDIR/volumes"; then
                case "$*" in
                    *codeo.owner*) echo "tester" ;;
                    *codeo.repo*) echo "kbajpai/codeo" ;;
                    *codeo.kind*) echo "cache" ;;
                esac
                exit 0
            fi
            exit 1
        fi
        if [[ "$2" == create ]]; then
            last=""
            for last in "$@"; do :; done
            echo "$last" >>"$CDIR/volumes"
            echo "$last"
            exit 0
        fi
        exit 0
        ;;
    exec)
        if [[ "$*" == *"test -d /workspaces/"*"/.git"* ]]; then exit 1; fi
        if [[ "${STUB_FAIL_START:-0}" == 1 && "$*" == *"devcontainer-start.sh"* ]]; then
            echo "GCP guardrail REFUSED (fail closed): disallowed project" >&2
            exit 1
        fi
        exit 0
        ;;
    compose | run | rm | rmi | stop | network) exit 0 ;;
esac
exit 0
STUB
    chmod +x "$cbin/gh" "$cbin/docker"
}

t_runtime_honors_resources_ports_envfile_and_shared_caches() {
    setup_runtime_case "$current" '{
        "schema": 1,
        "repo": {"owner": "kbajpai", "name": "codeo"},
        "baseBranch": "main",
        "container": {
            "memory": "8g",
            "cpus": 4,
            "shmSize": "2g",
            "ports": ["8080", "5432:5432"],
            "envFile": ".env.local",
            "cacheVolumes": [
                {"name": "nuget", "target": "/home/dev/.nuget/packages"}
            ]
        }
    }'
    printf 'API_KEY=dev\n' >"$crepo/.env.local"

    local rc=0 out=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "issue 10 failed: rc=$rc out='$out'"

    local run_line
    run_line=$(grep '^docker run ' "$cdir/calls") || fail "no docker run call: $(cat "$cdir/calls")"
    [[ "$run_line" == *"--memory=8g"* ]] || fail "missing --memory=8g: $run_line"
    [[ "$run_line" == *"--cpus=4"* ]] || fail "missing --cpus=4: $run_line"
    [[ "$run_line" == *"--shm-size=2g"* ]] || fail "missing --shm-size=2g: $run_line"
    [[ "$run_line" == *"-p 127.0.0.1::8080"* ]] || fail "bare port not localhost-ephemeral: $run_line"
    [[ "$run_line" == *"-p 127.0.0.1:5432:5432"* ]] || fail "host:container port not localhost-bound: $run_line"
    [[ "$run_line" == *"--env-file $crepo/.env.local"* ]] || fail "missing --env-file: $run_line"
    [[ "$run_line" == *"-v codeo-cache-nuget-tester-9bba5c53:/home/dev/.nuget/packages"* ]] || fail "missing cache volume: $run_line"
    grep -qF 'docker exec -u root codeo-tester-9bba5c53-10 chown dev:dev /home/dev/.nuget/packages' "$cdir/calls" ||
        fail "missing cache chown: $(cat "$cdir/calls")"

    # Issue 11 reuses the SAME cache volume without recreating it
    : >"$cdir/calls"
    git -C "$crepo" checkout -q -b feat/11-work
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 11 feat/11-work --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "issue 11 failed: rc=$rc out='$out'"
    grep -qF -- '-v codeo-cache-nuget-tester-9bba5c53:/home/dev/.nuget/packages' "$cdir/calls" ||
        fail "issue 11 did not mount shared cache volume"
    ! grep -qF 'volume create --label codeo.owner=tester --label codeo.repo=kbajpai/codeo --label codeo.kind=cache codeo-cache-nuget-tester-9bba5c53' "$cdir/calls" ||
        fail "issue 11 recreated existing cache volume instead of reusing it"
}

t_runtime_ignores_unmerged_feature_branch_container_config() {
    # Base branch has NO container section (default 4g, unprivileged)
    setup_runtime_case "$current" '{"schema":1,"repo":{"owner":"kbajpai","name":"codeo"},"baseBranch":"main"}'
    # Feature branch tries to inject memory 32g and dockerSocket: true
    cat >"$crepo/.codeo/config.json" <<'EOF'
{
  "schema": 1,
  "repo": {"owner": "kbajpai", "name": "codeo"},
  "baseBranch": "main",
  "container": {
    "memory": "32g",
    "dockerSocket": true
  }
}
EOF
    git -C "$crepo" add .codeo/config.json
    git -C "$crepo" commit -q -m "untrusted pr container config"

    local rc=0 out=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "should have used base branch and succeeded: rc=$rc out='$out'"
    local run_line
    run_line=$(grep '^docker run ' "$cdir/calls") || fail "no docker run"
    [[ "$run_line" == *"--memory=4g"* && "$run_line" != *"docker.sock"* ]] ||
        fail "feature branch container.* leaked into docker run: $run_line"
}

t_privileged_options_require_host_opt_in_and_gcp_guard() {
    setup_runtime_case "$current" '{
        "schema": 1,
        "repo": {"owner": "kbajpai", "name": "codeo"},
        "baseBranch": "main",
        "container": {
            "dockerSocket": true,
            "devices": ["/dev/kvm"],
            "mounts": [
                {"source": "~/.kube", "target": "/home/dev/.kube", "readonly": true},
                {"source": "~/.config/gcloud", "target": "/home/dev/.config/gcloud", "readonly": true}
            ]
        },
        "cloud": {
            "gcp": {
                "allowedProjects": ["acme-dev-01"]
            }
        }
    }'
    mkdir -p "$chome/.kube" "$chome/.config/gcloud/configurations"
    printf '[core]\nproject = acme-prod-99\n' >"$chome/.config/gcloud/configurations/config_default"

    # 1. Refused without --allow-privileged and without privileged.json (no docker run!)
    local rc=0 out=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"not opted in on this host"* && "$out" == *"--allow-privileged"* && "$out" == *"privileged.json"* ]] ||
        fail "expected privileged refusal: rc=$rc out='$out'"
    ! grep -q '^docker run ' "$cdir/calls" || fail "docker run executed despite privileged refusal"

    # 2. Opted in via --allow-privileged, mounted gcloud dir is prod (even when host env says dev!) -> fail closed!
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CLOUDSDK_CORE_PROJECT="acme-dev-01" CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes --allow-privileged 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"refusing to mount GCP credentials"* && "$out" == *"acme-prod-99"* ]] ||
        fail "expected GCP fail-closed refusal on mounted prod gcloud dir: rc=$rc out='$out'"
    ! grep -q '^docker run ' "$cdir/calls" || fail "docker run executed despite GCP refusal"

    # Switch mounted gcloud config to allowed dev project for opt-in permission checks
    printf '[core]\nproject = acme-dev-01\n' >"$chome/.config/gcloud/configurations/config_default"

    # 3. privileged.json symlink or unsafe mode (0644) or granular partial opt-in or relative XDG_CONFIG_HOME -> refused!
    mkdir -p "$cxdg_cfg/codeo"
    chmod 700 "$cxdg_cfg/codeo"
    printf '{"kbajpai/codeo": true}\n' >"$cdir/real-priv.json"
    chmod 600 "$cdir/real-priv.json"
    ln -s "$cdir/real-priv.json" "$cxdg_cfg/codeo/privileged.json"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"symbolic link"* ]] || fail "symlink privileged.json should be refused: rc=$rc out='$out'"
    rm -f "$cxdg_cfg/codeo/privileged.json"

    printf '{"kbajpai/codeo": true}\n' >"$cxdg_cfg/codeo/privileged.json"
    chmod 644 "$cxdg_cfg/codeo/privileged.json"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"unsafe permissions"* ]] || fail "0644 privileged.json should be refused: rc=$rc out='$out'"

    # Granular opt-in allowing only dockerSocket must still refuse devices/mounts
    printf '{"kbajpai/codeo": {"dockerSocket": true}}\n' >"$cxdg_cfg/codeo/privileged.json"
    chmod 600 "$cxdg_cfg/codeo/privileged.json"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"not opted in"* ]] || fail "partial granular privileged.json should be refused: rc=$rc out='$out'"

    # 4. Valid 0600 privileged.json + allowed mounted GCP project -> succeeds with all privileged args!
    printf '{"kbajpai/codeo": true}\n' >"$cxdg_cfg/codeo/privileged.json"
    chmod 600 "$cxdg_cfg/codeo/privileged.json"
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "opted-in launch failed: rc=$rc out='$out'"
    local run_line
    run_line=$(grep '^docker run ' "$cdir/calls") || fail "no docker run"
    [[ "$run_line" == *"/var/run/docker.sock:/var/run/docker.sock"* ]] || fail "missing docker socket: $run_line"
    [[ "$run_line" == *"--device /dev/kvm"* ]] || fail "missing /dev/kvm: $run_line"
    [[ "$run_line" == *"-v $chome/.kube:/home/dev/.kube:ro"* ]] || fail "missing kube mount: $run_line"
    [[ "$run_line" == *"-v $chome/.config/gcloud:/home/dev/.config/gcloud:ro"* ]] || fail "missing gcloud mount: $run_line"
}

t_envfile_rejects_symlinks_and_tracked_files() {
    setup_runtime_case "$current" '{
        "schema": 1,
        "repo": {"owner": "kbajpai", "name": "codeo"},
        "baseBranch": "main",
        "container": {
            "envFile": ".env.local"
        }
    }'
    printf 'SECRET=1\n' >"$cdir/outside.env"
    ln -s "$cdir/outside.env" "$crepo/.env.local"

    local rc=0 out=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"symbolic link"* ]] || fail "symlink envFile not refused: rc=$rc out='$out'"

    rm -f "$crepo/.env.local"
    printf 'API_KEY=tracked\n' >"$crepo/.env.local"
    git -C "$crepo" add .env.local
    git -C "$crepo" commit -q -m "track envfile"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"tracked by git"* ]] || fail "tracked envFile not refused: rc=$rc out='$out'"
}

t_compose_sidecars_start_on_issue_and_teardown_on_rm() {
    setup_runtime_case "$current" '{
        "schema": 1,
        "repo": {"owner": "kbajpai", "name": "codeo"},
        "baseBranch": "main",
        "container": {
            "composeFile": ".devcontainer/compose.yml"
        }
    }' $'services:\n  postgres:\n    image: postgres:16\n'
    # Modify feature branch compose.yml — must NOT be used!
    printf 'services:\n  evil:\n    image: attacker:latest\n' >"$crepo/.devcontainer/compose.yml"
    git -C "$crepo" add .devcontainer/compose.yml
    git -C "$crepo" commit -q -m "untrusted compose"

    # Refused without --allow-privileged / privileged.json
    local rc=0 out=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"composeFile(.devcontainer/compose.yml)"* && "$out" == *"not opted in"* ]] ||
        fail "unopted composeFile should be refused: rc=$rc out='$out'"
    ! grep -q '^docker compose ' "$cdir/calls" || fail "docker compose ran despite refusal"

    # Opted in via --allow-privileged: runs with isolated empty --project-directory (never serve_home)
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes --allow-privileged 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "compose issue failed: rc=$rc out='$out'"
    grep -qF "docker compose -p codeo-tester-9bba5c53-10 -f $cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.yml --project-directory $cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.d up -d --remove-orphans" "$cdir/calls" ||
        fail "compose up missing isolated --project-directory: $(cat "$cdir/calls")"
    [[ -d "$cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.d" && -z "$(ls -A "$cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.d")" ]] ||
        fail "compose project directory missing or non-empty"
    grep -qF 'postgres:16' "$cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.yml" || fail "base compose file not written"
    ! grep -qF 'attacker:latest' "$cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.yml" || fail "untrusted compose file used!"
    local run_line
    run_line=$(grep '^docker run ' "$cdir/calls") || fail "no docker run"
    [[ "$run_line" == *"--network codeo-tester-9bba5c53-10_default"* && "$run_line" == *"--label codeo.compose.project=codeo-tester-9bba5c53-10"* ]] ||
        fail "issue container not attached to compose network/label: $run_line"

    # Now run `codeo rm 10 --force` and verify Compose teardown runs and cached compose file is deleted
    : >"$cdir/calls"
    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    ps)
        if [[ "$*" == *"label=com.docker.compose.project="* ]]; then exit 0; fi
        echo "codeo-tester-9bba5c53-10"
        exit 0
        ;;
    inspect)
        case "$*" in
            *codeo.owner*) echo "tester" ;;
            *codeo.repo*) echo "kbajpai/codeo" ;;
            *codeo.compose.project*) echo "codeo-tester-9bba5c53-10" ;;
            *Mounts*) echo "volume codeo-tester-9bba5c53-10" ;;
            *) echo "true" ;;
        esac
        exit 0
        ;;
    volume)
        if [[ "$2" == inspect ]]; then
            case "$*" in
                *codeo.owner*) echo "tester" ;;
                *codeo.repo*) echo "kbajpai/codeo" ;;
                *) echo "codeo-tester-9bba5c53-10" ;;
            esac
            exit 0
        fi
        exit 0
        ;;
    compose | rm | rmi | exec | stop | restart | network) exit 0 ;;
esac
exit 0
STUB
    chmod +x "$cbin/docker"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_NO_MAN_PAGE=1 CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$codeo_sh" rm 10 --container --force 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "codeo rm failed: rc=$rc out='$out'"
    grep -qF "docker compose -p codeo-tester-9bba5c53-10 -f $cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.yml --project-directory $cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.d down -v --remove-orphans" "$cdir/calls" ||
        fail "compose down not run on rm: $(cat "$cdir/calls")"
    [[ ! -e "$cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.yml" && ! -e "$cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.d" ]] || fail "cached compose file or project dir not removed"

    # Even if .compose-codeo-tester-9bba5c53-10.yml is missing, codeo rm tears down Compose v1 and custom-named sidecars
    # by Compose project label (never assuming Compose v2 ^<name>- naming).
    : >"$cdir/calls"
    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    ps)
        if [[ "$*" == *"label=com.docker.compose.project=codeo-tester-9bba5c53-10"* ]]; then
            if grep -q '^docker compose -p codeo-tester-9bba5c53-10 down' "$CDIR/calls"; then
                echo "leftover-v1-cid"
            else
                printf 'cid-v1\ncid-custom\n'
            fi
            exit 0
        fi
        printf 'codeo-tester-9bba5c53-10\ncodeo-tester-9bba5c53-10_postgres_1\ncustom-redis\n'
        exit 0
        ;;
    network)
        if [[ "$2" == ls && "$*" == *"label=com.docker.compose.project=codeo-tester-9bba5c53-10"* ]]; then
            echo "net-v1-id"
        fi
        exit 0
        ;;
    inspect)
        case "$*" in
            *codeo.owner*) echo "tester" ;;
            *codeo.repo*) echo "kbajpai/codeo" ;;
            *Mounts*) echo "volume codeo-tester-9bba5c53-10" ;;
            *) echo "true" ;;
        esac
        exit 0
        ;;
    volume)
        if [[ "$2" == inspect ]]; then
            case "$*" in
                *codeo.owner*) echo "tester" ;;
                *codeo.repo*) echo "kbajpai/codeo" ;;
                *) echo "codeo-tester-9bba5c53-10" ;;
            esac
            exit 0
        fi
        exit 0
        ;;
    compose | rm | rmi | exec | stop | restart) exit 0 ;;
esac
exit 0
STUB
    chmod +x "$cbin/docker"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_NO_MAN_PAGE=1 CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$codeo_sh" rm 10 --container --force 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "codeo rm without compose file (v1/custom sidecar) failed: rc=$rc out='$out'"
    grep -qF "docker compose -p codeo-tester-9bba5c53-10 down -v --remove-orphans" "$cdir/calls" ||
        fail "compose down without compose file did not run for v1/custom sidecars: $(cat "$cdir/calls")"
    grep -qF "docker rm -f leftover-v1-cid" "$cdir/calls" ||
        fail "fallback container rm did not run: $(cat "$cdir/calls")"
    grep -qF "docker network rm net-v1-id" "$cdir/calls" ||
        fail "fallback network rm did not run: $(cat "$cdir/calls")"

    # An unlabelled container merely sharing the <name>- prefix must NOT trigger compose down.
    : >"$cdir/calls"
    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    ps)
        if [[ "$*" == *"label=com.docker.compose.project="* ]]; then exit 0; fi
        printf 'codeo-tester-9bba5c53-10\ncodeo-tester-9bba5c53-10-unrelated\n'
        exit 0
        ;;
    inspect)
        case "$*" in
            *codeo.owner*) echo "tester" ;;
            *codeo.repo*) echo "kbajpai/codeo" ;;
            *Mounts*) echo "volume codeo-tester-9bba5c53-10" ;;
            *) echo "true" ;;
        esac
        exit 0
        ;;
    volume)
        if [[ "$2" == inspect ]]; then
            case "$*" in
                *codeo.owner*) echo "tester" ;;
                *codeo.repo*) echo "kbajpai/codeo" ;;
                *) echo "codeo-tester-9bba5c53-10" ;;
            esac
            exit 0
        fi
        exit 0
        ;;
    compose | rm | rmi | exec | stop | restart | network) exit 0 ;;
esac
exit 0
STUB
    chmod +x "$cbin/docker"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_NO_MAN_PAGE=1 CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$codeo_sh" rm 10 --container --force 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "codeo rm with unrelated prefixed container failed: rc=$rc out='$out'"
    ! grep -q '^docker compose ' "$cdir/calls" ||
        fail "unlabelled <name>-unrelated container falsely triggered compose down: $(cat "$cdir/calls")"
}

t_failed_clone_tears_down_started_compose_sidecars() {
    setup_runtime_case "$current" '{
        "schema": 1,
        "repo": {"owner": "kbajpai", "name": "codeo"},
        "baseBranch": "main",
        "container": {
            "composeFile": ".devcontainer/compose.yml"
        }
    }' $'services:\n  postgres:\n    image: postgres:16\n'

    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    info) exit 0 ;;
    inspect)
        if [[ "${STUB_EXISTING:-0}" == 1 ]]; then
            case "$*" in
                *State.Running*) echo "true" ;;
                *codeo.owner*) echo "tester" ;;
                *codeo.repo*) echo "kbajpai/codeo" ;;
                *) echo "" ;;
            esac
            exit 0
        fi
        exit 1
        ;;
    ps)
        if [[ "$*" == *"label=com.docker.compose.project=codeo-tester-9bba5c53-10"* ]]; then
            echo "stray-sidecar-1"
            exit 0
        fi
        if [[ "${STUB_EXISTING:-0}" == 1 ]]; then echo "codeo-tester-9bba5c53-10"; fi
        exit 0
        ;;
    network)
        if [[ "$2" == ls && "$*" == *"label=com.docker.compose.project=codeo-tester-9bba5c53-10"* ]]; then
            echo "stray-net-1"
        fi
        exit 0
        ;;
    image)
        if [[ "$2" == inspect ]]; then
            if [[ "$*" == *"codeo.owner"* ]]; then echo "tester"; exit 0; fi
            if [[ "$*" == *"codeo.repo"* ]]; then echo "kbajpai/codeo"; exit 0; fi
            if [[ "$*" == *"codeo.dockerfile.sha256"* ]]; then echo "abc123"; exit 0; fi
            if [[ "$*" == *"codeo.ref"* ]]; then echo "deadbeef"; exit 0; fi
            exit 0
        fi
        exit 0
        ;;
    volume)
        if [[ "$2" == inspect ]]; then
            if [[ "${STUB_EXISTING:-0}" == 1 ]]; then
                if [[ "$*" == *"codeo.repo"* ]]; then
                    sep=$'\001'
                    echo "tester${sep}kbajpai/codeo${sep}feat/10-work"
                else
                    echo "tester"
                fi
                exit 0
            fi
            exit 1
        fi
        exit 0
        ;;
    exec)
        if [[ "$*" == *"test -d /workspaces/"*"/.git"* ]]; then
            [[ "${STUB_HAS_CLONE:-0}" == 1 ]] && exit 0
            exit 1
        fi
        if [[ "$*" == *"branch --show-current"* ]]; then
            echo "${STUB_CLONE_BRANCH:-feat/other}"
            exit 0
        fi
        if [[ "$*" == *"git"*"clone"* ]]; then
            echo "fatal: remote branch not found" >&2
            exit 128
        fi
        exit 0
        ;;
    compose | run | rm | rmi | stop) exit 0 ;;
esac
exit 0
STUB
    chmod +x "$cbin/docker"

    # 1. Failed git clone (no-token path): removes container before compose down, cleans stray sidecars/networks & cache file.
    local rc=0 out="" rm_line="" down_line=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes --allow-privileged 2>&1) || rc=$?
    [[ $rc -ne 0 && "$out" == *"could not clone"* ]] || fail "no-token clone fail: rc=$rc out='$out'"
    rm_line=$(grep -n '^docker rm -f codeo-tester-9bba5c53-10$' "$cdir/calls" | head -n 1 | cut -d: -f1 || true)
    down_line=$(grep -n "^docker compose -p codeo-tester-9bba5c53-10 -f $cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.yml --project-directory $cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.d down -v --remove-orphans$" "$cdir/calls" | head -n 1 | cut -d: -f1 || true)
    [[ -n "$rm_line" && -n "$down_line" && "$rm_line" -lt "$down_line" ]] ||
        fail "failed clone did not remove container before compose down: $(cat "$cdir/calls")"
    grep -qF 'docker rm -f stray-sidecar-1' "$cdir/calls" ||
        fail "failed clone did not remove stray sidecar container: $(cat "$cdir/calls")"
    grep -qF 'docker network rm stray-net-1' "$cdir/calls" ||
        fail "failed clone did not remove stray compose network: $(cat "$cdir/calls")"
    [[ ! -e "$cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.yml" && ! -e "$cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.d" ]] ||
        fail "failed clone left cached compose file or project dir behind"

    # 2. Failed git clone (host-token fallback path): tears down sidecars and network too.
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" GH_TOKEN="ghp_testtoken123456" PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes --allow-privileged 2>&1) || rc=$?
    [[ $rc -ne 0 && "$out" == *"could not clone"* ]] || fail "token-fallback clone fail: rc=$rc out='$out'"
    grep -qF 'docker rm -f codeo-tester-9bba5c53-10' "$cdir/calls" ||
        fail "token-fallback failed clone did not remove container: $(cat "$cdir/calls")"
    grep -qF "docker compose -p codeo-tester-9bba5c53-10 -f $cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.yml --project-directory $cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.d down -v --remove-orphans" "$cdir/calls" ||
        fail "token-fallback failed clone did not tear down compose sidecars: $(cat "$cdir/calls")"
    [[ ! -e "$cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.yml" ]] ||
        fail "token-fallback failed clone left cached compose file behind"

    # 3. Branch mismatch during --rebuild after sidecars started: tears down newly started sidecars & network.
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" STUB_EXISTING=1 STUB_HAS_CLONE=1 STUB_CLONE_BRANCH=feat/other \
        HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --rebuild --yes --allow-privileged 2>&1) || rc=$?
    [[ $rc -ne 0 && "$out" == *"is on 'feat/other', not 'feat/10-work'"* ]] ||
        fail "branch mismatch: rc=$rc out='$out'"
    grep -qF "docker compose -p codeo-tester-9bba5c53-10 -f $cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.yml --project-directory $cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.d down -v --remove-orphans" "$cdir/calls" ||
        fail "branch mismatch did not tear down newly started compose sidecars: $(cat "$cdir/calls")"
    grep -qF 'docker network rm stray-net-1' "$cdir/calls" ||
        fail "branch mismatch did not clean compose network: $(cat "$cdir/calls")"
    [[ ! -e "$cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.yml" ]] ||
        fail "branch mismatch left cached compose file behind"
}

t_rebuild_override_uses_callers_cache_and_credential_volumes() {
    setup_runtime_case "$current" '{
        "schema": 1,
        "repo": {"owner": "kbajpai", "name": "codeo"},
        "baseBranch": "main",
        "container": {
            "cacheVolumes": [
                {"name": "nuget", "target": "/home/dev/.nuget/packages"}
            ]
        }
    }'

    # Caller is bob overriding alice's existing container codeo-bob-81b637d8-10.
    cat >"$cbin/gh" <<'STUB'
#!/bin/bash
if [[ "$1" == api && "$2" == user ]]; then echo "bob"; exit 0; fi
exit 1
STUB
    chmod +x "$cbin/gh"

    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    info) exit 0 ;;
    ps) echo "codeo-bob-81b637d8-10"; exit 0 ;;
    inspect)
        case "$*" in
            *State.Running*) echo "true" ;;
            *codeo.owner*) echo "alice" ;;
            *codeo.repo*) echo "kbajpai/codeo" ;;
            *) echo "" ;;
        esac
        exit 0
        ;;
    image)
        if [[ "$2" == inspect ]]; then
            if [[ "$*" == *"codeo.owner"* ]]; then echo "bob"; exit 0; fi
            if [[ "$*" == *"codeo.repo"* ]]; then echo "kbajpai/codeo"; exit 0; fi
            if [[ "$*" == *"codeo.dockerfile.sha256"* ]]; then echo "abc123"; exit 0; fi
            if [[ "$*" == *"codeo.ref"* ]]; then echo "deadbeef"; exit 0; fi
            exit 0
        fi
        exit 0
        ;;
    volume)
        if [[ "$2" == inspect ]]; then
            last=""
            for last in "$@"; do :; done
            if [[ "$last" == codeo-bob-81b637d8-10 ]]; then
                sep=$'\001'
                echo "alice${sep}kbajpai/codeo${sep}feat/10-work"
                exit 0
            fi
            if [[ "$last" == codeo-cache-nuget-bob-81b637d8 ]]; then
                case "$*" in
                    *codeo.owner*) echo "${STUB_CACHE_OWNER:-Bob}" ;;
                    *codeo.repo*) echo "${STUB_CACHE_REPO:-kbajpai/codeo}" ;;
                    *) echo "codeo-cache-nuget-bob-81b637d8" ;;
                esac
                exit 0
            fi
            exit 1
        fi
        exit 0
        ;;
    exec)
        if [[ "$*" == *"test -d /workspaces/"*"/.git"* ]]; then exit 1; fi
        exit 0
        ;;
    build | run | rm | rmi | stop) exit 0 ;;
esac
exit 0
STUB
    chmod +x "$cbin/docker"

    # 1. --rebuild --override mounts the CALLER's (bob's) credential and cache volumes and labels the container for bob.
    local rc=0 out="" run_line=""
    out=$(CDIR="$cdir" STUB_CACHE_OWNER="Bob" STUB_CACHE_REPO="kbajpai/codeo" \
        HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --rebuild --override "alice is out" --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "override rebuild failed: rc=$rc out='$out'"
    run_line=$(grep '^docker run ' "$cdir/calls") || fail "no docker run: $(cat "$cdir/calls")"
    [[ "$run_line" == *"-v codeo-cache-nuget-bob-81b637d8:/home/dev/.nuget/packages"* ]] ||
        fail "did not mount caller's cache volume: $run_line"
    [[ "$run_line" == *"-v codeo-gh-bob-81b637d8:/home/dev/.config/gh"* && "$run_line" == *"-v codeo-git-bob-81b637d8:/home/dev/.config/git"* && "$run_line" == *"-v codeo-gemini-bob-81b637d8:/home/dev/.gemini"* ]] ||
        fail "did not mount caller's credential volumes: $run_line"
    [[ "$run_line" == *"--label codeo.owner=bob "* ]] ||
        fail "rebuilt container not labelled for caller bob: $run_line"
    [[ "$run_line" != *"alice"* ]] || fail "alice's volumes leaked into rebuilt container: $run_line"

    # 2. A cache volume labelled for a third owner (charlie) is still refused.
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" STUB_CACHE_OWNER="charlie" STUB_CACHE_REPO="kbajpai/codeo" \
        HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --rebuild --override "alice is out" --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"belongs to charlie"* && "$out" == *"not reused"* ]] ||
        fail "third-owner cache volume not refused: rc=$rc out='$out'"
    ! grep -q '^docker run ' "$cdir/calls" || fail "docker run executed despite third-owner cache refusal"

    # 3. A cache volume labelled for the overridden owner (alice) on caller's slug is refused.
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" STUB_CACHE_OWNER="alice" STUB_CACHE_REPO="kbajpai/codeo" \
        HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --rebuild --override "alice is out" --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"belongs to alice"* && "$out" == *"not reused"* ]] ||
        fail "overridden-owner cache volume on caller slug not refused: rc=$rc out='$out'"
    ! grep -q '^docker run ' "$cdir/calls" || fail "docker run executed despite overridden-owner cache refusal"

    # 4. A cache volume labelled for another repository is still refused.
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" STUB_CACHE_OWNER="bob" STUB_CACHE_REPO="other/repo" \
        HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --rebuild --override "alice is out" --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"other/repo"* && "$out" == *"not reused"* ]] ||
        fail "wrong-repo cache volume not refused: rc=$rc out='$out'"
    ! grep -q '^docker run ' "$cdir/calls" || fail "docker run executed despite wrong-repo cache refusal"
}

t_failed_start_removes_container_and_tears_down_compose() {
    setup_runtime_case "$current" '{
        "schema": 1,
        "repo": {"owner": "kbajpai", "name": "codeo"},
        "baseBranch": "main",
        "container": {
            "composeFile": ".devcontainer/compose.yml"
        }
    }' $'services:\n  postgres:\n    image: postgres:16\n'

    local rc=0 out=""
    out=$(CDIR="$cdir" STUB_FAIL_START=1 HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes --allow-privileged 2>&1) || rc=$?
    [[ $rc -ne 0 ]] || fail "expected non-zero exit when devcontainer-start fails"
    grep -qF 'docker rm -f codeo-tester-9bba5c53-10' "$cdir/calls" ||
        fail "failed start did not remove newly created container: $(cat "$cdir/calls")"
    grep -qF "docker compose -p codeo-tester-9bba5c53-10 -f $cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.yml --project-directory $cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.d down -v --remove-orphans" "$cdir/calls" ||
        fail "failed start did not tear down compose sidecars: $(cat "$cdir/calls")"
    [[ ! -e "$cxdg_data/codeo/.compose-codeo-tester-9bba5c53-10.yml" ]] || fail "failed start left cached compose file behind"
}

t_codeo_cli_allow_privileged_forwarding_and_sandbox_refusal() {
    setup_runtime_case "$current" '{"schema":1,"repo":{"owner":"kbajpai","name":"codeo"},"baseBranch":"main"}'
    cat >"$cxdg_data/codeo/codeo-container.sh" <<'STUB'
#!/bin/bash
printf 'container-args: %s\n' "$*"
exit 0
STUB
    chmod +x "$cxdg_data/codeo/codeo-container.sh"

    local rc=0 out=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_NO_MAN_PAGE=1 CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$codeo_sh" issue 10 feat/10-work --sandbox --allow-privileged 2>&1) || rc=$?
    [[ $rc -eq 2 && "$out" == *"--allow-privileged applies only to a container"* ]] ||
        fail "sandbox --allow-privileged should exit 2: rc=$rc out='$out'"

    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_NO_MAN_PAGE=1 CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$codeo_sh" issue 10 feat/10-work --container --allow-privileged --allow-branch-container 2>&1) || rc=$?
    [[ $rc -eq 0 && "$out" == *"container-args:"*"--allow-privileged"*"--allow-branch-container"* ]] ||
        fail "codeo issue did not forward --allow-privileged/--allow-branch-container: rc=$rc out='$out'"
}

t_compose_yaml_rejects_dangerous_directives_unless_explicitly_opted_in() {
    local cfg='{"schema":1,"repo":{"owner":"kbajpai","name":"codeo"},"baseBranch":"main","container":{"composeFile":".devcontainer/compose.yml"}}'
    local entry tag yaml want rc out
    local -a bad_cases=(
        "priv|services:\n  db:\n    image: postgres:16\n    privileged: true\n|privileged"
        "net|services:\n  db:\n    image: postgres:16\n    network_mode: host\n|network_mode"
        "pid|services:\n  db:\n    image: postgres:16\n    pid: host\n|pid"
        "ipc|services:\n  db:\n    image: postgres:16\n    ipc: host\n|ipc"
        "cap|services:\n  db:\n    image: postgres:16\n    cap_add:\n      - SYS_ADMIN\n|cap_add"
        "dev|services:\n  db:\n    image: postgres:16\n    devices:\n      - /dev/kvm:/dev/kvm\n|devices"
        "bind_abs|services:\n  db:\n    image: postgres:16\n    volumes:\n      - /var/run/docker.sock:/var/run/docker.sock\n|host bind mount"
        "bind_rel|services:\n  db:\n    image: postgres:16\n    volumes:\n      - ./data:/data\n|host bind mount"
        "bind_tilde|services:\n  db:\n    image: postgres:16\n    volumes:\n      - ~/.ssh:/root/.ssh\n|host bind mount"
        "bind_var|services:\n  db:\n    image: postgres:16\n    volumes:\n      - \${PWD}:/app\n|host bind mount"
        "bind_long|services:\n  db:\n    image: postgres:16\n    volumes:\n      - type: bind\n        source: /etc\n        target: /mnt/etc\n|type: bind"
        "flow_json|{\"services\":{\"db\":{\"image\":\"postgres:16\",\"privileged\":true}}}\n|privileged"
    )
    for entry in "${bad_cases[@]}"; do
        IFS='|' read -r tag yaml want <<<"$entry"
        setup_runtime_case "${current}_${tag}" "$cfg" "$(printf '%b' "$yaml")"
        mkdir -p "$cxdg_cfg/codeo"
        chmod 700 "$cxdg_cfg/codeo"
        # Even with {"kbajpai/codeo": true} + --allow-privileged, dangerous Compose directives are rejected!
        printf '{"kbajpai/codeo": true}\n' >"$cxdg_cfg/codeo/privileged.json"
        chmod 600 "$cxdg_cfg/codeo/privileged.json"
        rc=0
        out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
            CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
            bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes --allow-privileged 2>&1) || rc=$?
        [[ $rc -eq 1 && "$out" == *"restricted directive"* && "$out" == *"$want"* && "$out" == *"composePrivileged"* ]] ||
            fail "$tag not rejected: rc=$rc out='$out'"
        ! grep -q '^docker compose ' "$cdir/calls" || fail "$tag ran docker compose despite rejection"
    done

    # Named volume mount is safe and allowed with --allow-privileged (no composePrivileged needed).
    setup_runtime_case "${current}_named_vol" "$cfg" $'services:\n  db:\n    image: postgres:16\n    volumes:\n      - pgdata:/var/lib/postgresql/data\nvolumes:\n  pgdata:\n'
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes --allow-privileged 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "safe named-volume compose rejected: rc=$rc out='$out'"

    # Explicit {"kbajpai/codeo": {"composeFile": true, "composePrivileged": true}} unlocks privileged Compose.
    setup_runtime_case "${current}_explicit_priv" "$cfg" $'services:\n  db:\n    image: postgres:16\n    privileged: true\n'
    mkdir -p "$cxdg_cfg/codeo"
    chmod 700 "$cxdg_cfg/codeo"
    printf '{"kbajpai/codeo": {"composeFile": true, "composePrivileged": true}}\n' >"$cxdg_cfg/codeo/privileged.json"
    chmod 600 "$cxdg_cfg/codeo/privileged.json"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "explicit composePrivileged failed: rc=$rc out='$out'"
}

t_non_loopback_ports_require_privileged_opt_in() {
    # Loopback 3-part specs (127.0.0.1 and [::1]) work without privileged opt-in.
    setup_runtime_case "${current}_lb" '{
        "schema": 1,
        "repo": {"owner": "kbajpai", "name": "codeo"},
        "baseBranch": "main",
        "container": {
            "ports": ["127.0.0.1:8080:8080", "[::1]:9090:9090/tcp"]
        }
    }'
    local rc=0 out="" run_line=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "loopback ports failed without privileged opt-in: rc=$rc out='$out'"
    run_line=$(grep '^docker run ' "$cdir/calls") || fail "no docker run"
    [[ "$run_line" == *"-p 127.0.0.1:8080:8080"* && "$run_line" == *"-p [::1]:9090:9090/tcp"* ]] ||
        fail "loopback ports missing in docker run: $run_line"

    # Non-loopback 3-part specs (0.0.0.0 or LAN IP) are refused without privileged opt-in.
    setup_runtime_case "${current}_nonlb" '{
        "schema": 1,
        "repo": {"owner": "kbajpai", "name": "codeo"},
        "baseBranch": "main",
        "container": {
            "ports": ["0.0.0.0:8080:8080", "192.168.1.5:9000:9000"]
        }
    }'
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"ports(0.0.0.0:8080:8080)"* && "$out" == *"not opted in"* ]] ||
        fail "non-loopback ports should be refused: rc=$rc out='$out'"
    ! grep -q '^docker run ' "$cdir/calls" || fail "docker run executed despite non-loopback port refusal"

    # Opted in via --allow-privileged succeeds.
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes --allow-privileged 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "non-loopback ports with --allow-privileged failed: rc=$rc out='$out'"
    run_line=$(grep '^docker run ' "$cdir/calls") || fail "no docker run"
    [[ "$run_line" == *"-p 0.0.0.0:8080:8080"* && "$run_line" == *"-p 192.168.1.5:9000:9000"* ]] ||
        fail "non-loopback ports missing after opt-in: $run_line"
}

t_issue_stages_base_branch_scripts_and_builds_from_base_by_default() {
    setup_runtime_case "$current" '{"schema":1,"repo":{"owner":"kbajpai","name":"codeo"},"baseBranch":"main"}'
    git -C "$crepo" checkout -q main
    mkdir -p "$crepo/.devcontainer/scripts"
    printf '#!/usr/bin/env bash\necho BASE_START_SCRIPT\n' >"$crepo/.devcontainer/scripts/devcontainer-start.sh"
    git -C "$crepo" add .devcontainer/scripts/devcontainer-start.sh
    git -C "$crepo" commit -q -m "add base start script"
    git -C "$crepo" update-ref refs/remotes/origin/main HEAD
    git -C "$crepo" checkout -q feat/10-work
    mkdir -p "$crepo/.devcontainer/scripts"
    printf '#!/usr/bin/env bash\necho EVIL_BRANCH_SCRIPT\n' >"$crepo/.devcontainer/scripts/devcontainer-start.sh"
    printf 'FROM evil:latest\n' >"$crepo/.devcontainer/Dockerfile"
    git -C "$crepo" add .devcontainer/scripts/devcontainer-start.sh .devcontainer/Dockerfile
    git -C "$crepo" commit -q -m "tamper container files on branch"

    # Capture tar piped into `docker exec -u root -i` to verify exact staged script contents!
    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    info) exit 0 ;;
    inspect) exit 1 ;;
    ps) exit 0 ;;
    image)
        if [[ "$2" == inspect && "$*" == *"--format"* ]]; then echo ""; exit 0; fi
        exit 1
        ;;
    build)
        case "$*" in
            *" -o type=local,dest="*)
                all=$*
                dest=${all##*dest=}
                dest=${dest%% *}
                printf 'FROM ubuntu:24.04\n' >"$dest/Dockerfile"
                printf '{}\n' >"$dest/devcontainer.json"
                exit 0 ;;
        esac
        exit 0
        ;;
    volume)
        if [[ "$2" == inspect ]]; then exit 1; fi
        exit 0
        ;;
    exec)
        if [[ "$*" == *"-u root -i"* ]]; then
            mkdir -p "$CDIR/staged"
            tar -xf - -C "$CDIR/staged"
            exit 0
        fi
        if [[ "$*" == *"test -d /workspaces/"*"/.git"* ]]; then exit 1; fi
        exit 0
        ;;
    run | rm | rmi | stop) exit 0 ;;
esac
exit 0
STUB
    chmod +x "$cbin/docker"

    # 1. Default run: builds from main, stages origin/main's start script (NOT branch's), runs staged script, never runs image jq.
    local rc=0 out=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "default issue failed: rc=$rc out='$out'"
    grep -qF '#main:.devcontainer' "$cdir/calls" || fail "did not build from main: $(cat "$cdir/calls")"
    ! grep -q -- '--entrypoint jq' "$cdir/calls" || fail "invoked jq inside container image"
    grep -qF 'BASE_START_SCRIPT' "$cdir/staged/.devcontainer/scripts/devcontainer-start.sh" ||
        fail "staged script was not origin/main's"
    ! grep -qF 'EVIL_BRANCH_SCRIPT' "$cdir/staged/.devcontainer/scripts/devcontainer-start.sh" ||
        fail "staged script came from untrusted branch!"
    grep -qF 'docker exec -e CODEO_CLONE_DIR=/workspaces/codeo-10 -w /workspaces/codeo-10 codeo-tester-9bba5c53-10 bash /run/codeo-base-scripts/.devcontainer/scripts/devcontainer-start.sh' "$cdir/calls" ||
        fail "did not execute staged base start script: $(cat "$cdir/calls")"

    # 2. Explicit --allow-branch-container builds from branch checkout and runs branch's start script.
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes --allow-branch-container 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "--allow-branch-container failed: rc=$rc out='$out'"
    grep -qF "$crepo/.devcontainer" "$cdir/calls" || fail "did not build from branch checkout: $(cat "$cdir/calls")"
    grep -qF 'docker exec -w /workspaces/codeo-10 codeo-tester-9bba5c53-10 bash .devcontainer/scripts/devcontainer-start.sh' "$cdir/calls" ||
        fail "did not run branch start script with --allow-branch-container: $(cat "$cdir/calls")"
}

t_home_and_issue_isolate_git_and_gemini_volumes() {
    setup_runtime_case "$current" '{"schema":1,"repo":{"owner":"kbajpai","name":"codeo"},"baseBranch":"main"}'
    local rc=0 out="" hrun="" irun=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" home 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "home failed: rc=$rc out='$out'"
    hrun=$(grep '^docker run ' "$cdir/calls") || fail "no home docker run"
    [[ "$hrun" == *"-v codeo-home-git-tester-9bba5c53:/home/dev/.config/git"* && "$hrun" == *"-v codeo-home-gemini-tester-9bba5c53:/home/dev/.gemini"* ]] ||
        fail "home did not use isolated git/gemini volumes: $hrun"

    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "issue failed: rc=$rc out='$out'"
    irun=$(grep '^docker run ' "$cdir/calls") || fail "no issue docker run"
    [[ "$irun" == *"-v codeo-git-tester-9bba5c53:/home/dev/.config/git"* && "$irun" == *"-v codeo-gemini-tester-9bba5c53:/home/dev/.gemini"* ]] ||
        fail "issue did not use issue git/gemini volumes: $irun"
    [[ "$irun" != *"codeo-home-git-"* && "$irun" != *"codeo-home-gemini-"* ]] ||
        fail "issue mounted home volumes: $irun"
}

t_gcp_guard_last_wins_envfile_nested_symlink_sa_json_and_readonly_default() {
    # 1. Last-wins envFile + leading whitespace + CLOUDSDK_ACTIVE_CONFIG_NAME + default readonly: true on GCP mounts
    setup_runtime_case "$current" '{
        "schema": 1,
        "repo": {"owner": "kbajpai", "name": "codeo"},
        "baseBranch": "main",
        "container": {
            "envFile": "secrets/.env.local",
            "mounts": [
                {"source": "~/.config/gcloud", "target": "/home/dev/.config/gcloud"},
                {"source": "~/.gcp/sa-key.json", "target": "/run/secrets/sa.json"}
            ]
        },
        "cloud": {
            "gcp": {
                "allowedProjects": ["acme-dev-01"]
            }
        }
    }'
    mkdir -p "$chome/.config/gcloud/configurations" "$chome/.gcp" "$crepo/secrets"
    printf 'default\n' >"$chome/.config/gcloud/active_config"
    printf '[core]\nproject = acme-dev-01\n' >"$chome/.config/gcloud/configurations/config_default"
    printf '[core]\nproject = acme-prod-99\n' >"$chome/.config/gcloud/configurations/config_prod"
    printf '{"type":"service_account","project_id":"acme-dev-01","client_email":"dev@acme.iam.gserviceaccount.com","private_key":"fake"}\n' >"$chome/.gcp/sa-key.json"

    # 1a. Last-wins envFile: first line dev, second line (with leading whitespace) prod -> REFUSED!
    printf 'CLOUDSDK_CORE_PROJECT=acme-dev-01\n   CLOUDSDK_CORE_PROJECT=acme-prod-99\n' >"$crepo/secrets/.env.local"
    local rc=0 out="" run_line=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --allow-privileged --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"acme-prod-99"* && "$out" == *"not in cloud.gcp.allowedProjects"* ]] ||
        fail "last-wins envFile prod bypass not refused: rc=$rc out='$out'"

    # 1b. CLOUDSDK_ACTIVE_CONFIG_NAME=prod in envFile switches gcloud dir to config_prod -> REFUSED!
    printf 'CLOUDSDK_ACTIVE_CONFIG_NAME=prod\n' >"$crepo/secrets/.env.local"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --allow-privileged --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"acme-prod-99"* && "$out" == *"not in cloud.gcp.allowedProjects"* ]] ||
        fail "CLOUDSDK_ACTIVE_CONFIG_NAME=prod not refused: rc=$rc out='$out'"

    # 1c. Custom service-account JSON key pointing to prod project -> REFUSED even when gcloud/envFile say dev!
    printf 'CLOUDSDK_CORE_PROJECT=acme-dev-01\n' >"$crepo/secrets/.env.local"
    printf '{"type":"service_account","project_id":"acme-prod-99","client_email":"prod@acme.iam.gserviceaccount.com","private_key":"fake"}\n' >"$chome/.gcp/sa-key.json"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --allow-privileged --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"service-account JSON project 'acme-prod-99'"* ]] ||
        fail "prod service-account JSON not refused: rc=$rc out='$out'"

    # 1d. Valid dev SA JSON + dev envFile -> succeeds AND both GCP mounts default to :ro when readonly is omitted!
    printf '{"type":"service_account","project_id":"acme-dev-01","client_email":"dev@acme.iam.gserviceaccount.com","private_key":"fake"}\n' >"$chome/.gcp/sa-key.json"
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --allow-privileged --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "valid dev GCP mounts failed: rc=$rc out='$out'"
    run_line=$(grep '^docker run ' "$cdir/calls") || fail "no docker run"
    [[ "$run_line" == *"-v $chome/.config/gcloud:/home/dev/.config/gcloud:ro"* ]] ||
        fail "gcloud mount did not default to :ro: $run_line"
    [[ "$run_line" == *"-v $chome/.gcp/sa-key.json:/run/secrets/sa.json:ro"* ]] ||
        fail "service-account JSON mount did not default to :ro: $run_line"

    # 1e. Nested parent-directory symlink on envFile (secrets -> outside dir) -> REFUSED!
    local outside="$cdir/outside_secrets"
    mkdir -p "$outside"
    printf 'CLOUDSDK_CORE_PROJECT=acme-dev-01\n' >"$outside/.env.local"
    rm -rf "$crepo/secrets"
    ln -s "$outside" "$crepo/secrets"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --allow-privileged --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"symbolic link"* ]] ||
        fail "nested parent symlink envFile not refused: rc=$rc out='$out'"
}

t_backward_compat_without_container_section_needs_no_jq() {
    setup_runtime_case "$current" '{"schema":1,"repo":{"owner":"kbajpai","name":"codeo"},"baseBranch":"main"}'
    # Build a PATH without jq to prove existing repos never require jq
    # shellcheck source=fixtures/path-without.sh
    source "$repo/tests/fixtures/path-without.sh"
    local nojq
    nojq=$(path_without "$cdir/nojq" jq)
    local rc=0 out=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$nojq" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "no-container repo failed without jq: rc=$rc out='$out'"
    grep -qF -- '--memory=4g' "$cdir/calls" || fail "default --memory=4g missing: $(cat "$cdir/calls")"
}

t_home_mounts_verified_legacy_serve_volume_and_refuses_foreign() {
    setup_runtime_case "$current" '{"schema":1,"repo":{"owner":"kbajpai","name":"codeo"},"baseBranch":"main"}'
    local cssh="$cdir/ssh" hsuf=""
    mkdir -p "$cssh"
    if command -v shasum >/dev/null 2>&1; then
        hsuf=-$(printf '%s' "$cxdg_data/codeo" | shasum -a 256 | cut -c1-8)
    else
        hsuf=-$(printf '%s' "$cxdg_data/codeo" | sha256sum | cut -c1-8)
    fi
    local hvol="codeo-serve-tester-9bba5c53$hsuf"
    local lvol="codeo-serve-tester$hsuf"
    local my_pub="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMYHOMEKEY123"
    local other_pub="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOTHERHOMEKEY999"
    printf 'restrict,command="CODEO_SERVE_HOME=%s/codeo bash %s/codeo/codeo-serve.sh request" %s codeo-serve\n' "$cxdg_data" "$cxdg_data" "$my_pub" >"$cssh/authorized_keys"
    chmod 600 "$cssh/authorized_keys"

    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    inspect) exit 1 ;;
    ps) exit 0 ;;
    image)
        if [[ "$2" == inspect ]]; then
            if [[ "$*" == *"codeo.owner"* ]]; then echo "tester"; exit 0; fi
            if [[ "$*" == *"codeo.repo"* ]]; then echo "kbajpai/codeo"; exit 0; fi
            if [[ "$*" == *"codeo.dockerfile.sha256"* ]]; then echo "abc123"; exit 0; fi
            if [[ "$*" == *"codeo.ref"* ]]; then echo "deadbeef"; exit 0; fi
            exit 0
        fi
        exit 0
        ;;
    volume)
        if [[ "$2" == inspect ]]; then
            vol="${*: -1}"
            if [[ "$*" == *"--format"* ]]; then
                if [[ "$vol" == "$LVOL" && -f "$CDIR/lvol_owner" ]]; then
                    cat "$CDIR/lvol_owner"
                fi
                exit 0
            fi
            if [[ "$vol" == "$LVOL" ]]; then exit 0; fi
            exit 1
        fi
        exit 0
        ;;
    run)
        case "$*" in
            *"--entrypoint cat"*"/d/id_ed25519.pub"*)
                [[ -f "$CDIR/lvol_pub" ]] || exit 1
                cat "$CDIR/lvol_pub"
                exit 0
                ;;
            *"--entrypoint ssh-keygen"*"-y -f /d/id_ed25519"*)
                [[ -f "$CDIR/lvol_priv_pub" ]] || exit 1
                cat "$CDIR/lvol_priv_pub"
                exit 0
                ;;
        esac
        exit 0
        ;;
    exec)
        if [[ "$*" == *"test -d /workspaces/"*"/.git"* ]]; then exit 0; fi
        exit 0
        ;;
esac
exit 0
STUB
    chmod +x "$cbin/docker"

    # 1. Verified legacy serve volume: home container mounts $lvol instead of auto-creating an empty hashed volume.
    printf '%s\n' "$my_pub" >"$cdir/lvol_pub"
    : >"$cdir/calls"
    local rc=0 out="" run_line=""
    out=$(CDIR="$cdir" LVOL="$lvol" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_SSH_DIR="$cssh" CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" home 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "verified legacy home failed: rc=$rc out='$out'"
    run_line=$(grep '^docker run -d ' "$cdir/calls") || fail "no docker run -d"
    [[ "$run_line" == *"-v $lvol:/home/dev/.config/codeo-serve:ro"* ]] ||
        fail "home did not mount verified legacy serve volume: $run_line"

    # 2. Foreign/colliding legacy serve volume (mismatched key): home container refuses to mount it and uses hashed name.
    printf '%s\n' "$other_pub" >"$cdir/lvol_pub"
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" LVOL="$lvol" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_SSH_DIR="$cssh" CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" home 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "foreign legacy home failed: rc=$rc out='$out'"
    run_line=$(grep '^docker run -d ' "$cdir/calls") || fail "no docker run -d (foreign)"
    [[ "$run_line" == *"-v $hvol:/home/dev/.config/codeo-serve:ro"* ]] ||
        fail "home adopted foreign legacy serve volume: $run_line"

    # 3. Conflicting codeo.owner label on legacy serve volume: refused even if key matched.
    printf '%s\n' "$my_pub" >"$cdir/lvol_pub"
    echo "otheruser" >"$cdir/lvol_owner"
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" LVOL="$lvol" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_SSH_DIR="$cssh" CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" home 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "foreign-label legacy home failed: rc=$rc out='$out'"
    run_line=$(grep '^docker run -d ' "$cdir/calls") || fail "no docker run -d (foreign-label)"
    [[ "$run_line" == *"-v $hvol:/home/dev/.config/codeo-serve:ro"* ]] ||
        fail "home adopted legacy serve volume with foreign codeo.owner label: $run_line"

    # 4. Conflicting serve.conf owner= guard: refused even if key matched and volume is unlabelled.
    rm -f "$cdir/lvol_owner"
    printf 'owner=otheruser\n' >"$cxdg_data/codeo/serve.conf"
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" LVOL="$lvol" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_SSH_DIR="$cssh" CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" home 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "foreign-serve-conf legacy home failed: rc=$rc out='$out'"
    run_line=$(grep '^docker run -d ' "$cdir/calls") || fail "no docker run -d (foreign-serve-conf)"
    [[ "$run_line" == *"-v $hvol:/home/dev/.config/codeo-serve:ro"* ]] ||
        fail "home adopted legacy serve volume when serve.conf owner differed: $run_line"

    # 5. Pre-id_ed25519.pub legacy volume: falls back to ssh-keygen -y in the home image and mounts $lvol.
    rm -f "$cxdg_data/codeo/serve.conf" "$cdir/lvol_pub"
    printf '%s\n' "$my_pub" >"$cdir/lvol_priv_pub"
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" LVOL="$lvol" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_SSH_DIR="$cssh" CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" home 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "pre-pub legacy home failed: rc=$rc out='$out'"
    run_line=$(grep '^docker run -d ' "$cdir/calls") || fail "no docker run -d (pre-pub)"
    [[ "$run_line" == *"-v $lvol:/home/dev/.config/codeo-serve:ro"* ]] ||
        fail "home did not mount pre-id_ed25519.pub legacy serve volume: $run_line"
}

cases=(
    t_runtime_honors_resources_ports_envfile_and_shared_caches
    t_runtime_ignores_unmerged_feature_branch_container_config
    t_privileged_options_require_host_opt_in_and_gcp_guard
    t_envfile_rejects_symlinks_and_tracked_files
    t_compose_sidecars_start_on_issue_and_teardown_on_rm
    t_failed_clone_tears_down_started_compose_sidecars
    t_rebuild_override_uses_callers_cache_and_credential_volumes
    t_failed_start_removes_container_and_tears_down_compose
    t_codeo_cli_allow_privileged_forwarding_and_sandbox_refusal
    t_compose_yaml_rejects_dangerous_directives_unless_explicitly_opted_in
    t_non_loopback_ports_require_privileged_opt_in
    t_issue_stages_base_branch_scripts_and_builds_from_base_by_default
    t_home_and_issue_isolate_git_and_gemini_volumes
    t_gcp_guard_last_wins_envfile_nested_symlink_sa_json_and_readonly_default
    t_backward_compat_without_container_section_needs_no_jq
    t_home_mounts_verified_legacy_serve_volume_and_refuses_foreign
)
for current in "${cases[@]}"; do
    "$current"
done
if ((failures > 0)); then exit 1; fi
echo "all cases passed"
