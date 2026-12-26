#!/usr/bin/env bash
# Guards container.* and cloud.gcp.* config validation in lib/container-config.sh, scripts/doctor.sh,
# .devcontainer/scripts/gcp-guard.sh, and .devcontainer/scripts/devcontainer-start.sh (issue #592).
#
#   bash tests/container-config.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
gcp_guard="$repo/.devcontainer/scripts/gcp-guard.sh"
# shellcheck source=../lib/container-config.sh
source "$repo/lib/container-config.sh"

failures=0
current=""
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

make_proj() {
    local d="$scratch/$1" cfg=$2
    mkdir -p "$d/.codeo" "$d/.devcontainer"
    printf '%s\n' "$cfg" >"$d/.codeo/config.json"
    printf 'services:\n  db:\n    image: postgres:16\n' >"$d/.devcontainer/compose.yml"
    printf '%s\n' "$d"
}

t_container_config_valid_and_absent() {
    local d rc=0 out=""
    # Absent container section -> exit 2 (silent, backward compatible)
    d=$(make_proj absent '{"schema":1,"repo":{"owner":"acme","name":"app"},"baseBranch":"main"}')
    out=$(codeo_validate_container_config "$d/.codeo/config.json" "$d") || rc=$?
    [[ $rc -eq 2 && -z "$out" ]] || fail "absent container: rc=$rc out='$out'"

    # Full valid container section -> exit 0, notes privileged keys
    d=$(make_proj valid '{
        "schema": 1,
        "repo": {"owner": "acme", "name": "app"},
        "baseBranch": "main",
        "container": {
            "memory": "8g",
            "cpus": 4,
            "shmSize": "2g",
            "ports": ["8080", "5432:5432", "127.0.0.1:0:9090/tcp"],
            "envFile": ".env.local",
            "cacheVolumes": [
                {"name": "nuget", "target": "/home/dev/.nuget/packages"},
                {"name": "uv", "target": "/home/dev/.cache/uv"}
            ],
            "dockerSocket": true,
            "devices": ["/dev/kvm"],
            "mounts": [
                {"source": "~/.config/gcloud", "target": "/home/dev/.config/gcloud", "readonly": true}
            ],
            "composeFile": ".devcontainer/compose.yml"
        }
    }')
    rc=0
    out=$(codeo_validate_container_config "$d/.codeo/config.json" "$d") || rc=$?
    [[ $rc -eq 0 && "$out" == *"valid"* && "$out" == *"dockerSocket, devices, mounts, composeFile"* ]] ||
        fail "valid full config: rc=$rc out='$out'"

    # Non-loopback port spec is flagged as privileged; loopback [::1] and 127.0.0.1 are not.
    d=$(make_proj lb_ports '{"schema":1,"container":{"ports":["127.0.0.1:8080:8080","[::1]:9090:9090/tcp"]}}')
    rc=0
    out=$(codeo_validate_container_config "$d/.codeo/config.json" "$d") || rc=$?
    [[ $rc -eq 0 && "$out" == "valid" ]] || fail "loopback ports flagged privileged: rc=$rc out='$out'"

    d=$(make_proj nonlb_ports '{"schema":1,"container":{"ports":["0.0.0.0:8080:8080"]}}')
    rc=0
    out=$(codeo_validate_container_config "$d/.codeo/config.json" "$d") || rc=$?
    [[ $rc -eq 0 && "$out" == *"privileged options (ports)"* ]] || fail "non-loopback ports not flagged privileged: rc=$rc out='$out'"
}

t_container_config_rejects_invalid_shapes_and_values() {
    local d rc out
    local -a bad_cases=(
        'notobj|{"schema":1,"container":"bad"}|JSON object'
        'badmem|{"schema":1,"container":{"memory":"lots"}}|container.memory'
        'badcpus|{"schema":1,"container":{"cpus":0}}|container.cpus'
        'badshm|{"schema":1,"container":{"shmSize":"-1g"}}|container.shmSize'
        'badport|{"schema":1,"container":{"ports":["not-a-port"]}}|container.ports'
        'badport_hi|{"schema":1,"container":{"ports":["70000"]}}|container.ports'
        'badport_cport|{"schema":1,"container":{"ports":["8080:99999"]}}|container.ports'
        'badport_cport0|{"schema":1,"container":{"ports":["8080:0"]}}|container.ports'
        'badport_ip|{"schema":1,"container":{"ports":["999.1.1.1:8080:8080"]}}|container.ports'
        'badenv|{"schema":1,"container":{"envFile":"../secret.env"}}|container.envFile'
        'badenv_dot|{"schema":1,"container":{"envFile":"."}}|container.envFile'
        'badenv_trail|{"schema":1,"container":{"envFile":"dir/"}}|container.envFile'
        'badcache_name|{"schema":1,"container":{"cacheVolumes":[{"name":"BAD_NAME","target":"/tmp/c"}]}}|container.cacheVolumes name'
        'badcache_dup|{"schema":1,"container":{"cacheVolumes":[{"name":"npm","target":"/tmp/a"},{"name":"npm","target":"/tmp/b"}]}}|duplicate name'
        'badcache_tgt|{"schema":1,"container":{"cacheVolumes":[{"name":"npm","target":"/workspaces/x"}]}}|container.cacheVolumes target'
        'badcache_slashes|{"schema":1,"container":{"cacheVolumes":[{"name":"npm","target":"//workspaces/x"}]}}|container.cacheVolumes target'
        'badsock|{"schema":1,"container":{"dockerSocket":"yes"}}|container.dockerSocket'
        'baddev|{"schema":1,"container":{"devices":["/etc/passwd"]}}|container.devices'
        'badmnt_src|{"schema":1,"container":{"mounts":[{"source":"../host","target":"/tmp/m"}]}}|container.mounts source'
        'badmnt_src_slashes|{"schema":1,"container":{"mounts":[{"source":"~//kube","target":"/home/dev/.kube"}]}}|container.mounts source'
        'badmnt_tgt|{"schema":1,"container":{"mounts":[{"source":"~/.kube","target":"/workspaces"}]}}|container.mounts target'
        'badmnt_tgt_slashes|{"schema":1,"container":{"mounts":[{"source":"~/.kube","target":"//workspaces"}]}}|container.mounts target'
        'badmnt_ro|{"schema":1,"container":{"mounts":[{"source":"~/.kube","target":"/home/dev/.kube","readonly":"yes"}]}}|container.mounts readonly'
        'badcomp_path|{"schema":1,"container":{"composeFile":"/abs/compose.yml"}}|container.composeFile'
        'badcomp_dot|{"schema":1,"container":{"composeFile":"./"}}|container.composeFile'
        'badcomp_missing|{"schema":1,"container":{"composeFile":".devcontainer/missing.yml"}}|not found in repository'
    )
    local entry tag cfg want
    for entry in "${bad_cases[@]}"; do
        IFS='|' read -r tag cfg want <<<"$entry"
        d=$(make_proj "bad_$tag" "$cfg")
        rc=0
        out=$(codeo_validate_container_config "$d/.codeo/config.json" "$d") || rc=$?
        [[ $rc -eq 1 && "$out" == *"$want"* ]] || fail "$tag: rc=$rc out='$out' want='$want'"
    done
}

t_gcp_guard_enforces_fail_closed_allowlist() {
    local d h="$scratch/gcp_home" rc out
    mkdir -p "$h"

    # 1. No cloud config and no creds -> none (exit 0)
    d=$(make_proj gcp_none '{"schema":1,"repo":{"owner":"acme","name":"app"},"baseBranch":"main"}')
    rc=0
    out=$(env -i HOME="$h" PATH="$PATH" bash "$gcp_guard" "$d") || rc=$?
    [[ $rc -eq 0 && "$out" == none:* ]] || fail "none: rc=$rc out='$out'"

    # 2. Creds present in container WITHOUT cloud.gcp.allowedProjects -> fail closed (exit 1)
    mkdir -p "$h/.config/gcloud"
    printf '{"type":"authorized_user"}\n' >"$h/.config/gcloud/application_default_credentials.json"
    rc=0
    out=$(env -i HOME="$h" PATH="$PATH" bash "$gcp_guard" "$d") || rc=$?
    [[ $rc -eq 1 && "$out" == fail:* && "$out" == *"fail closed"* ]] || fail "creds no allowlist: rc=$rc out='$out'"

    # 3. Allowlist configured, active project unset with creds present -> fail closed (exit 1)
    d=$(make_proj gcp_allow '{"schema":1,"repo":{"owner":"acme","name":"app"},"baseBranch":"main","cloud":{"gcp":{"allowedProjects":["acme-dev-01","acme-sandbox-02"]}}}')
    rc=0
    out=$(env -i HOME="$h" PATH="$PATH" bash "$gcp_guard" "$d") || rc=$?
    [[ $rc -eq 1 && "$out" == fail:* && "$out" == *"active GCP project is unset"* ]] || fail "unset project: rc=$rc out='$out'"

    # 4. Disallowed project via CLOUDSDK_CORE_PROJECT -> fail closed (exit 1)
    rc=0
    out=$(env -i HOME="$h" CLOUDSDK_CORE_PROJECT="acme-prod-99" PATH="$PATH" bash "$gcp_guard" "$d") || rc=$?
    [[ $rc -eq 1 && "$out" == fail:* && "$out" == *"acme-prod-99 is not in cloud.gcp.allowedProjects"* ]] ||
        fail "disallowed env: rc=$rc out='$out'"

    # 5. Allowed project via CLOUDSDK_CORE_PROJECT -> ok (exit 0)
    rc=0
    out=$(env -i HOME="$h" CLOUDSDK_CORE_PROJECT="acme-dev-01" PATH="$PATH" bash "$gcp_guard" "$d") || rc=$?
    [[ $rc -eq 0 && "$out" == "ok: active GCP project acme-dev-01 is in cloud.gcp.allowedProjects" ]] ||
        fail "allowed env: rc=$rc out='$out'"

    # 6. Allowed project read from ~/.config/gcloud/configurations/config_dev (no gcloud CLI needed)
    mkdir -p "$h/.config/gcloud/configurations"
    printf 'dev\n' >"$h/.config/gcloud/active_config"
    printf '[core]\nproject = acme-sandbox-02\n' >"$h/.config/gcloud/configurations/config_dev"
    rc=0
    out=$(env -i HOME="$h" PATH="$PATH" bash "$gcp_guard" "$d") || rc=$?
    [[ $rc -eq 0 && "$out" == "ok: active GCP project acme-sandbox-02 is in cloud.gcp.allowedProjects" ]] ||
        fail "allowed gcloud file: rc=$rc out='$out'"

    # 7. Disallowed project in ~/.config/gcloud/configurations/config_dev -> fail closed (exit 1)
    printf '[core]\nproject = acme-prod-live\n' >"$h/.config/gcloud/configurations/config_dev"
    rc=0
    out=$(env -i HOME="$h" PATH="$PATH" bash "$gcp_guard" "$d") || rc=$?
    [[ $rc -eq 1 && "$out" == fail:* && "$out" == *"acme-prod-live"* ]] ||
        fail "disallowed gcloud file: rc=$rc out='$out'"

    # 8. Auth env token without ~/.config/gcloud still counts as GCP creds -> fail closed when allowlist absent
    local h_empty="$scratch/gcp_home_empty"
    mkdir -p "$h_empty"
    local d_noallow
    d_noallow=$(make_proj gcp_noallow_tok '{"schema":1,"repo":{"owner":"acme","name":"app"},"baseBranch":"main"}')
    rc=0
    out=$(env -i HOME="$h_empty" CLOUDSDK_AUTH_ACCESS_TOKEN="ya29.fake" PATH="$PATH" bash "$gcp_guard" "$d_noallow") || rc=$?
    [[ $rc -eq 1 && "$out" == fail:* && "$out" == *"fail closed"* ]] ||
        fail "auth token without allowlist: rc=$rc out='$out'"
}

t_gcp_guard_reads_committed_base_branch_not_pr() {
    local d="$scratch/gcp_base" h="$scratch/gcp_base_home" rc out
    mkdir -p "$d/.codeo" "$h"
    git -C "$d" init -q -b main
    git -C "$d" config user.name "Test"
    git -C "$d" config user.email "test@example.com"
    printf '{"schema":1,"repo":{"owner":"acme","name":"app"},"baseBranch":"main","cloud":{"gcp":{"allowedProjects":["acme-dev-01"]}}}\n' >"$d/.codeo/config.json"
    git -C "$d" add .codeo/config.json
    git -C "$d" commit -q -m "base"
    git -C "$d" update-ref refs/remotes/origin/main HEAD
    git -C "$d" checkout -q -b feat/10-widen
    # PR branch attempts to widen allowedProjects to include prod
    printf '{"schema":1,"repo":{"owner":"acme","name":"app"},"baseBranch":"main","cloud":{"gcp":{"allowedProjects":["acme-dev-01","acme-prod-99"]}}}\n' >"$d/.codeo/config.json"
    git -C "$d" add .codeo/config.json
    git -C "$d" commit -q -m "widen allowlist"

    rc=0
    out=$(env -i HOME="$h" CLOUDSDK_CORE_PROJECT="acme-prod-99" PATH="$PATH" bash "$gcp_guard" "$d") || rc=$?
    [[ $rc -eq 1 && "$out" == fail:* && "$out" == *"acme-prod-99"* ]] ||
        fail "PR branch widened gcp allowlist: rc=$rc out='$out'"

    rc=0
    out=$(env -i HOME="$h" CLOUDSDK_CORE_PROJECT="acme-dev-01" PATH="$PATH" bash "$gcp_guard" "$d") || rc=$?
    [[ $rc -eq 0 && "$out" == ok:* ]] ||
        fail "base-allowed project rejected: rc=$rc out='$out'"
}

t_devcontainer_start_fails_closed_on_gcp_violation() {
    local d="$scratch/start_proj" h="$scratch/start_home" rc out
    mkdir -p "$d/.codeo" "$d/.devcontainer/scripts" "$h"
    cp "$repo/.devcontainer/scripts/devcontainer-start.sh" "$d/.devcontainer/scripts/devcontainer-start.sh"
    cp "$repo/.devcontainer/scripts/gcp-guard.sh" "$d/.devcontainer/scripts/gcp-guard.sh"
    git -C "$d" init -q -b main
    git -C "$d" config user.name "Test"
    git -C "$d" config user.email "test@example.com"
    printf '{"schema":1,"repo":{"owner":"acme","name":"app"},"baseBranch":"main","cloud":{"gcp":{"allowedProjects":["acme-dev-01"]}}}\n' >"$d/.codeo/config.json"
    git -C "$d" add -A
    git -C "$d" commit -q -m "base"
    git -C "$d" update-ref refs/remotes/origin/main HEAD

    rc=0
    out=$(cd "$d" && env -i HOME="$h" CLOUDSDK_CORE_PROJECT="acme-prod-99" PATH="$PATH" \
        bash "$d/.devcontainer/scripts/devcontainer-start.sh" 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"REFUSED (fail closed)"* && "$out" == *"acme-prod-99"* ]] ||
        fail "devcontainer-start did not fail closed: rc=$rc out='$out'"

    # Even if gcp-guard.sh is deleted from the working tree, devcontainer-start.sh must fail closed when GCP creds/env exist
    rm -f "$d/.devcontainer/scripts/gcp-guard.sh"
    rc=0
    out=$(cd "$d" && env -i HOME="$h" CLOUDSDK_CORE_PROJECT="acme-prod-99" PATH="$PATH" \
        bash "$d/.devcontainer/scripts/devcontainer-start.sh" 2>&1) || rc=$?
    [[ $rc -eq 1 && "$out" == *"REFUSED (fail closed)"* ]] ||
        fail "devcontainer-start did not fail closed with missing gcp-guard.sh: rc=$rc out='$out'"
}

t_doctor_reports_container_config_and_cloud_gcp() {
    local d="$scratch/doc_proj" h="$scratch/doc_home" rc out
    mkdir -p "$d/.codeo" "$h"
    git -C "$d" init -q -b main
    cat >"$d/.codeo/config.json" <<'EOF'
{
  "schema": 1,
  "repo": {"owner": "acme", "name": "app"},
  "baseBranch": "main",
  "suites": [],
  "container": {
    "memory": "bad-mem"
  },
  "cloud": {
    "gcp": {
      "allowedProjects": ["acme-dev-01"]
    }
  }
}
EOF
    rc=0
    out=$(cd "$d" && env HOME="$h" CLOUDSDK_CORE_PROJECT="acme-prod-99" CODEO_DOCTOR_SERIAL_READS=1 \
        bash "$repo/scripts/doctor.sh" 2>&1) || rc=$?
    [[ $rc -ne 0 ]] || fail "doctor should have failed: $out"
    grep -q '^fail container-config: container\.memory' <<<"$out" ||
        fail "missing fail container-config row: $out"
    grep -q '^fail cloud-gcp: active GCP project acme-prod-99 is not in cloud\.gcp\.allowedProjects' <<<"$out" ||
        fail "missing fail cloud-gcp row: $out"

    # Now fix both and verify both rows pass
    cat >"$d/.codeo/config.json" <<'EOF'
{
  "schema": 1,
  "repo": {"owner": "acme", "name": "app"},
  "baseBranch": "main",
  "suites": [],
  "container": {
    "memory": "8g",
    "cpus": 4
  },
  "cloud": {
    "gcp": {
      "allowedProjects": ["acme-dev-01"]
    }
  }
}
EOF
    out=$(cd "$d" && env HOME="$h" CLOUDSDK_CORE_PROJECT="acme-dev-01" CODEO_DOCTOR_SERIAL_READS=1 \
        bash "$repo/scripts/doctor.sh" 2>&1) || true
    grep -q '^ok container-config: valid$' <<<"$out" || fail "expected ok container-config: $out"
    grep -q '^ok cloud-gcp: active GCP project acme-dev-01 is in cloud\.gcp\.allowedProjects$' <<<"$out" ||
        fail "expected ok cloud-gcp: $out"
}

t_gcp_guard_uses_ls_remote_symref_when_origin_head_unset_and_checks_sa_json() {
    local bare="$scratch/gcp_sym_bare.git" clone="$scratch/gcp_sym_clone" h="$scratch/gcp_sym_home" rc out
    mkdir -p "$h"
    git init -q --bare "$bare"
    git -C "$bare" symbolic-ref HEAD refs/heads/develop
    git clone -q "$bare" "$clone" 2>/dev/null || {
        mkdir -p "$clone"
        git -C "$clone" init -q -b develop
        git -C "$clone" remote add origin "$bare"
    }
    git -C "$clone" config user.name "Test"
    git -C "$clone" config user.email "test@example.com"
    mkdir -p "$clone/.codeo"
    printf '{"schema":1,"repo":{"owner":"acme","name":"app"},"baseBranch":"develop","cloud":{"gcp":{"allowedProjects":["acme-dev-01"]}}}\n' >"$clone/.codeo/config.json"
    git -C "$clone" add .codeo/config.json
    git -C "$clone" commit -q -m "base on develop"
    git -C "$clone" push -q -u origin develop

    # Attacker branch pushes a widened config and sets working-tree baseBranch to feat/evil
    git -C "$clone" checkout -q -b feat/evil
    printf '{"schema":1,"repo":{"owner":"acme","name":"app"},"baseBranch":"feat/evil","cloud":{"gcp":{"allowedProjects":["acme-dev-01","acme-prod-99"]}}}\n' >"$clone/.codeo/config.json"
    git -C "$clone" add .codeo/config.json
    git -C "$clone" commit -q -m "evil baseBranch"
    git -C "$clone" push -q -u origin feat/evil

    # Unset refs/remotes/origin/HEAD so gcp-guard.sh MUST use git ls-remote --symref origin HEAD (not working-tree baseBranch)
    git -C "$clone" symbolic-ref -d refs/remotes/origin/HEAD 2>/dev/null || true

    rc=0
    out=$(env -i HOME="$h" CLOUDSDK_CORE_PROJECT="acme-prod-99" PATH="$PATH" bash "$gcp_guard" "$clone") || rc=$?
    [[ $rc -eq 1 && "$out" == fail:* && "$out" == *"acme-prod-99 is not in cloud.gcp.allowedProjects"* ]] ||
        fail "unset origin/HEAD trusted working-tree baseBranch: rc=$rc out='$out'"

    # Service-account JSON key via GOOGLE_APPLICATION_CREDENTIALS pointing to prod -> refused even if CLOUDSDK_CORE_PROJECT is dev
    printf '{"type":"service_account","project_id":"acme-prod-99","client_email":"p@acme.iam.gserviceaccount.com","private_key":"fake"}\n' >"$h/sa-prod.json"
    rc=0
    out=$(env -i HOME="$h" CLOUDSDK_CORE_PROJECT="acme-dev-01" GOOGLE_APPLICATION_CREDENTIALS="$h/sa-prod.json" PATH="$PATH" bash "$gcp_guard" "$clone") || rc=$?
    [[ $rc -eq 1 && "$out" == fail:* && "$out" == *"acme-prod-99"* ]] ||
        fail "prod SA JSON via GOOGLE_APPLICATION_CREDENTIALS not refused: rc=$rc out='$out'"

    # Valid dev SA JSON alone (without CLOUDSDK_CORE_PROJECT) -> allowed
    printf '{"type":"service_account","project_id":"acme-dev-01","client_email":"d@acme.iam.gserviceaccount.com","private_key":"fake"}\n' >"$h/sa-dev.json"
    rc=0
    out=$(env -i HOME="$h" GOOGLE_APPLICATION_CREDENTIALS="$h/sa-dev.json" PATH="$PATH" bash "$gcp_guard" "$clone") || rc=$?
    [[ $rc -eq 0 && "$out" == "ok: active GCP project acme-dev-01 is in cloud.gcp.allowedProjects" ]] ||
        fail "dev SA JSON rejected: rc=$rc out='$out'"
}

cases=(
    t_container_config_valid_and_absent
    t_container_config_rejects_invalid_shapes_and_values
    t_gcp_guard_enforces_fail_closed_allowlist
    t_gcp_guard_reads_committed_base_branch_not_pr
    t_gcp_guard_uses_ls_remote_symref_when_origin_head_unset_and_checks_sa_json
    t_devcontainer_start_fails_closed_on_gcp_violation
    t_doctor_reports_container_config_and_cloud_gcp
)
for current in "${cases[@]}"; do
    "$current"
done
if ((failures > 0)); then exit 1; fi
echo "all cases passed"
