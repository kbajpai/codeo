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
    printf '#!/bin/bash\nexit 0\n' >"$cxdg_data/codeo/codeo-host.sh"
    printf '#!/bin/bash\nexit 0\n' >"$cxdg_data/codeo/codeo-track.sh"
    chmod +x "$cxdg_data/codeo/codeo-host.sh" "$cxdg_data/codeo/codeo-track.sh"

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
            # Track created volumes in $CDIR/volumes
            if [[ -f "$CDIR/volumes" ]] && grep -qxF "$3" "$CDIR/volumes"; then exit 0; fi
            exit 1
        fi
        if [[ "$2" == create ]]; then
            last="${@: -1}"
            echo "$last" >>"$CDIR/volumes"
            echo "$last"
            exit 0
        fi
        exit 0
        ;;
    exec)
        if [[ "$*" == *"test -d /workspaces/"*"/.git"* ]]; then exit 1; fi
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
    [[ "$run_line" == *"-v codeo-cache-nuget-tester:/home/dev/.nuget/packages"* ]] || fail "missing cache volume: $run_line"
    grep -qF 'docker exec -u root codeo-tester-10 chown dev:dev /home/dev/.nuget/packages' "$cdir/calls" ||
        fail "missing cache chown: $(cat "$cdir/calls")"

    # Issue 11 reuses the SAME cache volume without recreating it
    : >"$cdir/calls"
    git -C "$crepo" checkout -q -b feat/11-work
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 11 feat/11-work --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "issue 11 failed: rc=$rc out='$out'"
    grep -qF -- '-v codeo-cache-nuget-tester:/home/dev/.nuget/packages' "$cdir/calls" ||
        fail "issue 11 did not mount shared cache volume"
    ! grep -qF 'volume create --label codeo.owner=tester --label codeo.repo=kbajpai/codeo --label codeo.kind=cache codeo-cache-nuget-tester' "$cdir/calls" ||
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
    mkdir -p "$chome/.kube" "$chome/.config/gcloud"

    # 1. Refused without --allow-privileged and without privileged.json (no docker run!)
    local rc=0 out=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"not opted in on this host"* && "$out" == *"--allow-privileged"* && "$out" == *"privileged.json"* ]] ||
        fail "expected privileged refusal: rc=$rc out='$out'"
    ! grep -q '^docker run ' "$cdir/calls" || fail "docker run executed despite privileged refusal"

    # 2. Opted in via --allow-privileged, but host GCP project is prod -> fail closed before docker run!
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CLOUDSDK_CORE_PROJECT="acme-prod-99" CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes --allow-privileged 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"refusing to mount GCP credentials"* && "$out" == *"acme-prod-99"* ]] ||
        fail "expected GCP fail-closed refusal: rc=$rc out='$out'"
    ! grep -q '^docker run ' "$cdir/calls" || fail "docker run executed despite GCP refusal"

    # 3. Opted in via privileged.json + allowed GCP project -> succeeds with all privileged args!
    mkdir -p "$cxdg_cfg/codeo"
    printf '{"kbajpai/codeo": true}\n' >"$cxdg_cfg/codeo/privileged.json"
    : >"$cdir/calls"
    rc=0
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CLOUDSDK_CORE_PROJECT="acme-dev-01" CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "opted-in launch failed: rc=$rc out='$out'"
    local run_line
    run_line=$(grep '^docker run ' "$cdir/calls") || fail "no docker run"
    [[ "$run_line" == *"/var/run/docker.sock:/var/run/docker.sock"* ]] || fail "missing docker socket: $run_line"
    [[ "$run_line" == *"--device /dev/kvm"* ]] || fail "missing /dev/kvm: $run_line"
    [[ "$run_line" == *"-v $chome/.kube:/home/dev/.kube:ro"* ]] || fail "missing kube mount: $run_line"
    [[ "$run_line" == *"-v $chome/.config/gcloud:/home/dev/.config/gcloud:ro"* ]] || fail "missing gcloud mount: $run_line"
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

    local rc=0 out=""
    out=$(CDIR="$cdir" HOME="$chome" XDG_CONFIG_HOME="$cxdg_cfg" XDG_DATA_HOME="$cxdg_data" \
        CODEO_CHECKOUT="$crepo" CODEO_NO_GH_AUTH=1 PATH="$cbin:$PATH" \
        bash "$cxdg_data/codeo/codeo-container.sh" issue 10 feat/10-work --yes 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "compose issue failed: rc=$rc out='$out'"
    grep -qF "docker compose -p codeo-tester-10 -f $cxdg_data/codeo/.compose-codeo-tester-10.yml up -d" "$cdir/calls" ||
        fail "compose up missing: $(cat "$cdir/calls")"
    grep -qF 'postgres:16' "$cxdg_data/codeo/.compose-codeo-tester-10.yml" || fail "base compose file not written"
    ! grep -qF 'attacker:latest' "$cxdg_data/codeo/.compose-codeo-tester-10.yml" || fail "untrusted compose file used!"
    local run_line
    run_line=$(grep '^docker run ' "$cdir/calls") || fail "no docker run"
    [[ "$run_line" == *"--network codeo-tester-10_default"* && "$run_line" == *"--label codeo.compose.project=codeo-tester-10"* ]] ||
        fail "issue container not attached to compose network/label: $run_line"

    # Now run `codeo rm 10 --force` and verify Compose teardown runs and cached compose file is deleted
    : >"$cdir/calls"
    cat >"$cbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$CDIR/calls"
case "$1" in
    ps)
        if [[ "$*" == *"label=com.docker.compose.project="* ]]; then exit 0; fi
        echo "codeo-tester-10"
        exit 0
        ;;
    inspect)
        case "$*" in
            *codeo.owner*) echo "tester" ;;
            *codeo.repo*) echo "kbajpai/codeo" ;;
            *codeo.compose.project*) echo "codeo-tester-10" ;;
            *Mounts*) echo "volume codeo-tester-10" ;;
            *) echo "true" ;;
        esac
        exit 0
        ;;
    volume)
        if [[ "$2" == inspect ]]; then
            case "$*" in
                *codeo.owner*) echo "tester" ;;
                *codeo.repo*) echo "kbajpai/codeo" ;;
                *) echo "codeo-tester-10" ;;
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
    grep -qF "docker compose -p codeo-tester-10 -f $cxdg_data/codeo/.compose-codeo-tester-10.yml down -v --remove-orphans" "$cdir/calls" ||
        fail "compose down not run on rm: $(cat "$cdir/calls")"
    [[ ! -e "$cxdg_data/codeo/.compose-codeo-tester-10.yml" ]] || fail "cached compose file not removed"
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

cases=(
    t_runtime_honors_resources_ports_envfile_and_shared_caches
    t_runtime_ignores_unmerged_feature_branch_container_config
    t_privileged_options_require_host_opt_in_and_gcp_guard
    t_compose_sidecars_start_on_issue_and_teardown_on_rm
    t_backward_compat_without_container_section_needs_no_jq
)
for current in "${cases[@]}"; do
    "$current"
done
if ((failures > 0)); then exit 1; fi
echo "all cases passed"
