#!/usr/bin/env bash
# codeo-template: 1
# Fail-closed GCP dev-project guardrail for dev containers (issue #592).
# Reads cloud.gcp.allowedProjects from .codeo/config.json and checks the active GCP project when
# GCP credentials or project env vars are mounted/active. Exits 0 on ok/none, 1 on fail.
#
#   bash .devcontainer/scripts/gcp-guard.sh [<project-root>]
set -euo pipefail

root=${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)}
cfg="$root/.codeo/config.json"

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
        active_cfg="default"
        if [[ -r "$cfg_dir/active_config" ]]; then
            IFS= read -r active_cfg <"$cfg_dir/active_config" || active_cfg="default"
            active_cfg=${active_cfg//$'\r'/}
            [[ -n "$active_cfg" ]] || active_cfg="default"
        fi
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
    if [[ -n "${GOOGLE_APPLICATION_CREDENTIALS:-}" ]]; then return 0; fi
    if [[ -n "${CLOUDSDK_CORE_PROJECT:-}" || -n "${GOOGLE_CLOUD_PROJECT:-}" || -n "${GCLOUD_PROJECT:-}" ]]; then return 0; fi
    if [[ -d "$cfg_dir" ]]; then
        if [[ -f "$cfg_dir/application_default_credentials.json" || -f "$cfg_dir/credentials.db" || -f "$cfg_dir/active_config" || -d "$cfg_dir/configurations" ]]; then
            return 0
        fi
    fi
    return 1
}

creds=0
if gcp_creds_present; then creds=1; fi

has_cloud=0
if [[ -f "$cfg" ]] && command -v jq >/dev/null 2>&1 && jq -e 'has("cloud") and .cloud != null' "$cfg" >/dev/null 2>&1; then
    has_cloud=1
fi

if ((has_cloud == 0)); then
    if ((creds == 1)); then
        echo "fail: GCP credentials or project env are active in this container but cloud.gcp.allowedProjects is not configured in .codeo/config.json (fail closed)"
        exit 1
    fi
    echo "none: no GCP configuration or credentials detected"
    exit 0
fi

command -v jq >/dev/null 2>&1 || {
    echo "fail: jq is required to validate cloud.gcp.allowedProjects (fail closed)"
    exit 1
}

ctype=$(jq -r '.cloud | type' "$cfg" 2>/dev/null) || ctype=""
[[ "$ctype" == object ]] || { echo "fail: cloud must be a JSON object (got ${ctype:-unknown})"; exit 1; }

gtype=$(jq -r 'if .cloud | has("gcp") then (.cloud.gcp | type) else "absent" end' "$cfg" 2>/dev/null) || gtype=""
if [[ "$gtype" == absent ]]; then
    if ((creds == 1)); then
        echo "fail: GCP credentials are active in this container but cloud.gcp.allowedProjects is not configured (fail closed)"
        exit 1
    fi
    echo "none: cloud.gcp is not set"
    exit 0
fi
[[ "$gtype" == object ]] || { echo "fail: cloud.gcp must be a JSON object (got $gtype)"; exit 1; }

atype=$(jq -r 'if .cloud.gcp | has("allowedProjects") then (.cloud.gcp.allowedProjects | type) else "absent" end' "$cfg" 2>/dev/null) || atype=""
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
done < <(jq -c '.cloud.gcp.allowedProjects[]' "$cfg" 2>/dev/null)

if ((count == 0)); then
    echo "fail: cloud.gcp.allowedProjects is empty (fail closed)"
    exit 1
fi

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
done < <(jq -r '.cloud.gcp.allowedProjects[]' "$cfg" 2>/dev/null)

echo "fail: active GCP project $active is not in cloud.gcp.allowedProjects ($allowed_list)"
exit 1
