#!/usr/bin/env bash
# codeo-template: 3
# Fail-closed GCP dev-project guardrail for dev containers (issue #592).
# Reads cloud.gcp.allowedProjects from the committed base branch (refs/remotes/origin/<base>:.codeo/config.json)
# when available — never trusting an unmerged PR branch to widen the allowlist — falling back to .codeo/config.json
# only outside a git repo with origin/<base>. Exits 0 on ok/none, 1 on fail.
#
#   bash .devcontainer/scripts/gcp-guard.sh [<project-root>]
set -euo pipefail

root=${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)}

# gcp_json_project_id <file>: if <file> is a readable GCP credential JSON key, print its project_id / quota_project_id.
gcp_json_project_id() {
    local f=$1 out=""
    [[ -n "$f" && -f "$f" && -r "$f" ]] || return 0
    command -v jq >/dev/null 2>&1 || return 0
    out=$(jq -r '
        if type == "object" and (
            .type == "service_account" or
            .type == "authorized_user" or
            .type == "external_account" or
            .type == "impersonated_service_account" or
            ((.private_key | type) == "string" and (.client_email | type) == "string")
        ) then
            (.project_id // .quota_project_id // "") | tostring
        else
            ""
        end
    ' "$f" 2>/dev/null || true)
    out=${out//$'\r'/}
    out=${out//$'\n'/}
    [[ -z "$out" ]] || printf '%s\n' "$out"
}

gcp_active_project() {
    local p="" cfg_dir active_cfg cfg_file
    for p in "${CLOUDSDK_CORE_PROJECT:-}" "${GOOGLE_CLOUD_PROJECT:-}" "${GCLOUD_PROJECT:-}"; do
        p=${p//$'\r'/}
        p=${p//$'\n'/}
        if [[ -n "$p" ]]; then
            printf '%s\n' "$p"
            return 0
        fi
    done
    cfg_dir=${CLOUDSDK_CONFIG:-${HOME:-}/.config/gcloud}
    if [[ -d "$cfg_dir" ]]; then
        active_cfg=${CLOUDSDK_ACTIVE_CONFIG_NAME:-}
        if [[ -z "$active_cfg" && -r "$cfg_dir/active_config" ]]; then
            IFS= read -r active_cfg <"$cfg_dir/active_config" || active_cfg="default"
        fi
        active_cfg=${active_cfg//$'\r'/}
        [[ -n "$active_cfg" ]] || active_cfg="default"
        cfg_file="$cfg_dir/configurations/config_$active_cfg"
        if [[ -r "$cfg_file" ]]; then
            p=$(awk '
                /^[[:space:]]*\[/ { in_core = ($0 ~ /^[[:space:]]*\[core\][[:space:]]*$/) ; next }
                in_core && /^[[:space:]]*project[[:space:]]*=/ {
                    sub(/^[^=]*=[[:space:]]*/, ""); sub(/[[:space:]]*$/, ""); print; exit
                }
            ' "$cfg_file" 2>/dev/null || true)
            p=${p//$'\r'/}
            if [[ -n "$p" ]]; then
                printf '%s\n' "$p"
                return 0
            fi
        fi
    fi
    for cfg_file in "${GOOGLE_APPLICATION_CREDENTIALS:-}" "${CLOUDSDK_AUTH_CREDENTIAL_FILE_OVERRIDE:-}" "$cfg_dir/application_default_credentials.json"; do
        p=$(gcp_json_project_id "$cfg_file")
        if [[ -n "$p" ]]; then
            printf '%s\n' "$p"
            return 0
        fi
    done
    if command -v gcloud >/dev/null 2>&1; then
        p=$(gcloud config get-value core/project 2>/dev/null </dev/null || true)
        p=${p//$'\r'/}
        p=${p//$'\n'/}
        if [[ -n "$p" && "$p" != "(unset)" ]]; then
            printf '%s\n' "$p"
            return 0
        fi
    fi
    return 0
}

gcp_creds_present() {
    local cfg_dir=${CLOUDSDK_CONFIG:-${HOME:-}/.config/gcloud}
    if [[ -n "${GOOGLE_APPLICATION_CREDENTIALS:-}" || -n "${CLOUDSDK_AUTH_ACCESS_TOKEN:-}" || -n "${CLOUDSDK_AUTH_CREDENTIAL_FILE_OVERRIDE:-}" || -n "${CLOUDSDK_ACTIVE_CONFIG_NAME:-}" ]]; then return 0; fi
    if [[ -n "${CLOUDSDK_CORE_PROJECT:-}" || -n "${GOOGLE_CLOUD_PROJECT:-}" || -n "${GCLOUD_PROJECT:-}" ]]; then return 0; fi
    if [[ -d "$cfg_dir" ]]; then
        if [[ -f "$cfg_dir/application_default_credentials.json" || -f "$cfg_dir/credentials.db" || -f "$cfg_dir/active_config" || -d "$cfg_dir/configurations" || -d "$cfg_dir/legacy_credentials" ]]; then
            return 0
        fi
    fi
    return 1
}

# Read committed base-branch .codeo/config.json whenever origin exists so an unmerged PR cannot widen
# cloud.gcp.allowedProjects or redirect baseBranch via the working tree. When refs/remotes/origin/HEAD is unset,
# query `git ls-remote --symref origin HEAD` instead of trusting working-tree baseBranch. Fall back to working tree
# .codeo/config.json only outside a git repo or when no origin remote and no refs/remotes/origin/* exist.
read_trusted_config() {
    local base="" sym="" ls_out="" out="" has_origin=0
    if command -v git >/dev/null 2>&1 && git -C "$root" rev-parse --git-dir >/dev/null 2>&1; then
        if git -C "$root" remote get-url origin >/dev/null 2>&1; then
            has_origin=1
        fi
        sym=$(git -C "$root" symbolic-ref -q refs/remotes/origin/HEAD 2>/dev/null || true)
        if [[ "$sym" == refs/remotes/origin/* ]]; then
            base=${sym#refs/remotes/origin/}
        elif ((has_origin == 1)); then
            ls_out=$(GIT_TERMINAL_PROMPT=0 git -C "$root" ls-remote --symref origin HEAD 2>/dev/null || true)
            base=$(awk '/^ref: refs\/heads\/[^[:space:]]+[[:space:]]+HEAD$/ { sub(/^ref: refs\/heads\//, ""); sub(/[[:space:]]+HEAD$/, ""); print; exit }' <<<"$ls_out")
            base=${base//$'\r'/}
            if [[ -n "$base" ]] && [[ ! "$base" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ || "$base" == *..* ]]; then
                base=""
            fi
        fi
        [[ -n "$base" ]] || base=main
        if git -C "$root" rev-parse --verify -q "refs/remotes/origin/$base" >/dev/null 2>&1; then
            if out=$(git -C "$root" show "refs/remotes/origin/$base:.codeo/config.json" 2>/dev/null); then
                printf '%s\n' "$out"
                return 0
            fi
            return 1
        fi
        # When an origin remote is configured (or any origin remote-tracking ref exists), never trust the
        # working tree's .codeo/config.json as a fallback.
        if ((has_origin == 1)) || [[ -n "$(git -C "$root" for-each-ref --count=1 refs/remotes/origin/ 2>/dev/null || true)" ]]; then
            return 1
        fi
    fi
    if [[ -f "$root/.codeo/config.json" ]]; then
        cat "$root/.codeo/config.json"
        return 0
    fi
    return 1
}

creds=0
if gcp_creds_present; then creds=1; fi

cfg_json=""
cfg_found=0
if cfg_json=$(read_trusted_config); then
    cfg_found=1
fi

if ((cfg_found == 0)); then
    if ((creds == 1)); then
        echo "fail: GCP credentials or project env are active in this container but trusted .codeo/config.json could not be read (fail closed)"
        exit 1
    fi
    echo "none: no GCP configuration or credentials detected"
    exit 0
fi

# Check for a "cloud" key or bad JSON BEFORE relying on jq silently failing.
if ! command -v jq >/dev/null 2>&1; then
    if ((creds == 1)) || printf '%s\n' "$cfg_json" | grep -q '"cloud"'; then
        echo "fail: jq is required to validate cloud.gcp.allowedProjects (fail closed)"
        exit 1
    fi
    echo "none: no GCP configuration or credentials detected"
    exit 0
fi

if ! printf '%s\n' "$cfg_json" | jq -e 'type == "object"' >/dev/null 2>&1; then
    if ((creds == 1)) || printf '%s\n' "$cfg_json" | grep -q '"cloud"'; then
        echo "fail: trusted .codeo/config.json is invalid JSON (fail closed)"
        exit 1
    fi
    echo "none: no GCP configuration or credentials detected"
    exit 0
fi

has_cloud=0
if printf '%s\n' "$cfg_json" | jq -e 'has("cloud") and .cloud != null' >/dev/null 2>&1; then
    has_cloud=1
fi

if ((has_cloud == 0)); then
    if ((creds == 1)); then
        echo "fail: GCP credentials or project env are active in this container but cloud.gcp.allowedProjects is not configured in base-branch .codeo/config.json (fail closed)"
        exit 1
    fi
    echo "none: no GCP configuration or credentials detected"
    exit 0
fi

ctype=$(printf '%s\n' "$cfg_json" | jq -r '.cloud | type' 2>/dev/null) || ctype=""
[[ "$ctype" == object ]] || { echo "fail: cloud must be a JSON object (got ${ctype:-unknown})"; exit 1; }

gtype=$(printf '%s\n' "$cfg_json" | jq -r 'if .cloud | has("gcp") then (.cloud.gcp | type) else "absent" end' 2>/dev/null) || gtype=""
if [[ "$gtype" == absent ]]; then
    if ((creds == 1)); then
        echo "fail: GCP credentials are active in this container but cloud.gcp.allowedProjects is not configured (fail closed)"
        exit 1
    fi
    echo "none: cloud.gcp is not set"
    exit 0
fi
[[ "$gtype" == object ]] || { echo "fail: cloud.gcp must be a JSON object (got $gtype)"; exit 1; }

atype=$(printf '%s\n' "$cfg_json" | jq -r 'if .cloud.gcp | has("allowedProjects") then (.cloud.gcp.allowedProjects | type) else "absent" end' 2>/dev/null) || atype=""
if [[ "$atype" == absent ]]; then
    if ((creds == 1)); then
        echo "fail: GCP credentials are active in this container but cloud.gcp.allowedProjects is unset (fail closed)"
        exit 1
    fi
    echo "ok: cloud.gcp present without allowedProjects; no GCP credentials active"
    exit 0
fi
[[ "$atype" == array ]] || { echo "fail: cloud.gcp.allowedProjects must be an array of GCP project IDs"; exit 1; }

allowed_list=""
count=0
while IFS= read -r item; do
    pt=$(jq -r 'type' <<<"$item")
    pv=$(jq -r 'if type == "string" then . else "" end' <<<"$item")
    if [[ "$pt" != string || ! "$pv" =~ ^[a-z][a-z0-9-]{4,28}[a-z0-9]$ ]]; then
        echo "fail: cloud.gcp.allowedProjects entry $item is not a valid GCP project ID"
        exit 1
    fi
    allowed_list="${allowed_list:+$allowed_list, }$pv"
    count=$((count + 1))
done < <(printf '%s\n' "$cfg_json" | jq -c '.cloud.gcp.allowedProjects[]' 2>/dev/null)

if ((count == 0)); then
    echo "fail: cloud.gcp.allowedProjects is empty (fail closed)"
    exit 1
fi

# Also verify any project_id embedded in explicit credential JSON files (fail closed if any points outside allowlist).
cfg_dir_check=${CLOUDSDK_CONFIG:-${HOME:-}/.config/gcloud}
for cred_f in "${GOOGLE_APPLICATION_CREDENTIALS:-}" "${CLOUDSDK_AUTH_CREDENTIAL_FILE_OVERRIDE:-}" "$cfg_dir_check/application_default_credentials.json"; do
    cred_pid=$(gcp_json_project_id "$cred_f")
    [[ -n "$cred_pid" ]] || continue
    cred_hit=0
    while IFS= read -r p; do
        if [[ "$p" == "$cred_pid" ]]; then cred_hit=1; break; fi
    done < <(printf '%s\n' "$cfg_json" | jq -r '.cloud.gcp.allowedProjects[]' 2>/dev/null)
    if ((cred_hit == 0)); then
        echo "fail: credential file GCP project $cred_pid is not in cloud.gcp.allowedProjects ($allowed_list)"
        exit 1
    fi
done

active=$(gcp_active_project)
if [[ -z "$active" ]]; then
    if ((creds == 1)); then
        echo "fail: active GCP project is unset while GCP credentials are present; set CLOUDSDK_CORE_PROJECT to an allowed dev project ($allowed_list)"
        exit 1
    fi
    echo "ok: allowedProjects ($allowed_list); no active GCP credentials detected"
    exit 0
fi

while IFS= read -r p; do
    if [[ "$p" == "$active" ]]; then
        echo "ok: active GCP project $active is in cloud.gcp.allowedProjects"
        exit 0
    fi
done < <(printf '%s\n' "$cfg_json" | jq -r '.cloud.gcp.allowedProjects[]' 2>/dev/null)

echo "fail: active GCP project $active is not in cloud.gcp.allowedProjects ($allowed_list)"
exit 1
