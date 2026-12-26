# shellcheck shell=bash
# Validation for .codeo/config.json `container.*` and `cloud.gcp.*` sections, plus GCP dev-project guardrail checks.
# Sourced by scripts/doctor.sh (safe under set -uo pipefail).

# codeo_valid_port_spec <spec>: validate [ip:][hostPort:]containerPort[/tcp|udp] with strict 0..255 IPv4 (or [::1])
# and 0..65535 / 1..65535 port bounds.
codeo_valid_port_spec() {
    local spec=$1 ip="" hport="" cport="" rest="" o1="" o2="" o3="" o4=""
    case "$spec" in
        */tcp) spec=${spec%/tcp} ;;
        */udp) spec=${spec%/udp} ;;
        */*) return 1 ;;
    esac
    case "$spec" in
        \[::1\]:*)
            ip="[::1]"
            rest=${spec#\[::1\]:}
            case "$rest" in
                *:*:*) return 1 ;;
                *:*)
                    hport=${rest%%:*}
                    cport=${rest#*:}
                    ;;
                *) return 1 ;;
            esac
            ;;
        *:*:*:*) return 1 ;;
        *:*:*)
            ip=${spec%%:*}
            rest=${spec#*:}
            hport=${rest%%:*}
            cport=${rest#*:}
            ;;
        *:*)
            hport=${spec%%:*}
            cport=${spec#*:}
            ;;
        *)
            cport=$spec
            ;;
    esac
    if [[ -n "$ip" && "$ip" != "[::1]" ]]; then
        [[ "$ip" =~ ^(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})$ ]] || return 1
        IFS='.' read -r o1 o2 o3 o4 <<<"$ip"
        ((o1 <= 255 && o2 <= 255 && o3 <= 255 && o4 <= 255)) || return 1
    fi
    if [[ -n "$hport" ]]; then
        [[ "$hport" =~ ^(0|[1-9][0-9]{0,4})$ ]] || return 1
        ((hport <= 65535)) || return 1
    fi
    [[ "$cport" =~ ^[1-9][0-9]{0,4}$ ]] || return 1
    ((cport <= 65535)) || return 1
    return 0
}

# codeo_port_spec_is_non_loopback <spec>: succeed when a valid 3-part port spec binds a non-loopback address.
codeo_port_spec_is_non_loopback() {
    local spec=$1 ip=""
    case "$spec" in
        */tcp) spec=${spec%/tcp} ;;
        */udp) spec=${spec%/udp} ;;
    esac
    case "$spec" in
        \[::1\]:*) return 1 ;;
        *:*:*)
            ip=${spec%%:*}
            [[ "$ip" != 127.0.0.1 ]]
            ;;
        *) return 1 ;;
    esac
}

# codeo_valid_rel_file <path>: safe repo-relative file path (no leading / or -, no //, no trailing /, no . or .. segment).
codeo_valid_rel_file() {
    local p=$1 seg=""
    [[ -n "$p" && "$p" != /* && "$p" != -* && "$p" != */ && "$p" != *//* && "$p" =~ ^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$ ]] || return 1
    local IFS='/'
    for seg in $p; do
        [[ "$seg" != . && "$seg" != .. ]] || return 1
    done
    return 0
}

# codeo_validate_container_config <config-file> <project-root>:
# Validates `.container` in <config-file>. Prints a concise summary on stdout (exit 0) or an error list on stdout (exit 1).
# Returns 2 (prints nothing) when `.container` is absent/null.
codeo_validate_container_config() {
    local cfg=$1 root=$2
    local has_c ctype errs="" notes=""
    has_c=$(jq -r 'if has("container") and .container != null then "1" else "0" end' "$cfg" 2>/dev/null) || return 2
    [[ "$has_c" == 1 ]] || return 2

    ctype=$(jq -r '.container | type' "$cfg" 2>/dev/null) || ctype=""
    if [[ "$ctype" != object ]]; then
        printf 'container must be a JSON object (got %s)\n' "${ctype:-unknown}"
        return 1
    fi

    add_err() { errs="${errs:+$errs; }$1"; }
    add_note() { notes="${notes:+$notes; }$1"; }

    local v t item name target source ro priv_list=""

    # memory
    t=$(jq -r 'if .container | has("memory") then (.container.memory | type) else "absent" end' "$cfg")
    if [[ "$t" != absent ]]; then
        v=$(jq -r '.container.memory // ""' "$cfg")
        if [[ "$t" != string || ! "$v" =~ ^[1-9][0-9]*[bBkKmMgG]?$ ]]; then
            add_err "container.memory must be a positive size string like \"8g\" or \"4096m\""
        fi
    fi

    # cpus
    t=$(jq -r 'if .container | has("cpus") then (.container.cpus | type) else "absent" end' "$cfg")
    if [[ "$t" != absent ]]; then
        v=$(jq -r '.container.cpus | tostring' "$cfg")
        if [[ ( "$t" != number && "$t" != string ) || ! "$v" =~ ^([1-9][0-9]*(\.[0-9]+)?|0\.[0-9]*[1-9][0-9]*)$ ]]; then
            add_err "container.cpus must be a positive number (e.g. 4 or 2.5)"
        fi
    fi

    # shmSize
    t=$(jq -r 'if .container | has("shmSize") then (.container.shmSize | type) else "absent" end' "$cfg")
    if [[ "$t" != absent ]]; then
        v=$(jq -r '.container.shmSize // ""' "$cfg")
        if [[ "$t" != string || ! "$v" =~ ^[1-9][0-9]*[bBkKmMgG]?$ ]]; then
            add_err "container.shmSize must be a positive size string like \"2g\" or \"512m\""
        fi
    fi

    # ports
    t=$(jq -r 'if .container | has("ports") then (.container.ports | type) else "absent" end' "$cfg")
    if [[ "$t" != absent ]]; then
        if [[ "$t" != array ]]; then
            add_err "container.ports must be an array of port mappings"
        else
            local non_lb_ports=0
            while IFS= read -r item; do
                local pt pv
                pt=$(jq -r 'type' <<<"$item")
                pv=$(jq -r 'if type == "string" then . else "" end' <<<"$item")
                if [[ "$pt" != string || -z "$pv" ]] || ! codeo_valid_port_spec "$pv"; then
                    add_err "container.ports entry $item is invalid (expected \"[ipv4:][hostPort:]containerPort[/tcp|udp]\" with ports 1-65535)"
                    break
                fi
                if codeo_port_spec_is_non_loopback "$pv"; then
                    non_lb_ports=1
                fi
            done < <(jq -c '.container.ports[]' "$cfg" 2>/dev/null)
            ((non_lb_ports == 0)) || priv_list="${priv_list:+$priv_list, }ports"
        fi
    fi

    # envFile
    t=$(jq -r 'if .container | has("envFile") then (.container.envFile | type) else "absent" end' "$cfg")
    if [[ "$t" != absent ]]; then
        v=$(jq -r '.container.envFile // ""' "$cfg")
        if [[ "$t" != string ]] || ! codeo_valid_rel_file "$v"; then
            add_err "container.envFile must be a safe repo-relative path (no leading / or -, no .. or trailing /)"
        fi
    fi

    # cacheVolumes
    t=$(jq -r 'if .container | has("cacheVolumes") then (.container.cacheVolumes | type) else "absent" end' "$cfg")
    if [[ "$t" != absent ]]; then
        if [[ "$t" != array ]]; then
            add_err "container.cacheVolumes must be an array of {name, target} objects"
        else
            local seen_names=" "
            while IFS= read -r item; do
                if [[ "$(jq -r 'type' <<<"$item")" != object ]]; then
                    add_err "container.cacheVolumes entries must be objects with name and target"
                    break
                fi
                name=$(jq -r 'if (.name | type) == "string" then .name else "" end' <<<"$item")
                target=$(jq -r 'if (.target | type) == "string" then .target else "" end' <<<"$item")
                if [[ ! "$name" =~ ^[a-z][a-z0-9-]{0,30}$ ]]; then
                    add_err "container.cacheVolumes name '$name' must match ^[a-z][a-z0-9-]{0,30}$"
                    break
                fi
                if [[ "$seen_names" == *" $name "* ]]; then
                    add_err "container.cacheVolumes has duplicate name '$name'"
                    break
                fi
                seen_names="$seen_names$name "
                if [[ -z "$target" || "$target" == / || "$target" == /workspaces || "$target" == /workspaces/* || "$target" == *..* || "$target" == *:* || ! "$target" =~ ^/[A-Za-z0-9._@+-]+(/[A-Za-z0-9._@+-]+)*$ ]]; then
                    add_err "container.cacheVolumes target '$target' must be an absolute container path (not / or /workspaces)"
                    break
                fi
            done < <(jq -c '.container.cacheVolumes[]' "$cfg" 2>/dev/null)
        fi
    fi

    # dockerSocket (privileged)
    t=$(jq -r 'if .container | has("dockerSocket") then (.container.dockerSocket | type) else "absent" end' "$cfg")
    if [[ "$t" != absent ]]; then
        if [[ "$t" != boolean ]]; then
            add_err "container.dockerSocket must be a boolean"
        elif [[ "$(jq -r '.container.dockerSocket' "$cfg")" == true ]]; then
            priv_list="${priv_list:+$priv_list, }dockerSocket"
        fi
    fi

    # devices (privileged)
    t=$(jq -r 'if .container | has("devices") then (.container.devices | type) else "absent" end' "$cfg")
    if [[ "$t" != absent ]]; then
        if [[ "$t" != array ]]; then
            add_err "container.devices must be an array of /dev/... strings"
        else
            local dev_count=0
            while IFS= read -r item; do
                local dt dv
                dt=$(jq -r 'type' <<<"$item")
                dv=$(jq -r 'if type == "string" then . else "" end' <<<"$item")
                if [[ "$dt" != string || -z "$dv" || "$dv" == *..* || ! "$dv" =~ ^/dev/[A-Za-z0-9._/-]+(:/dev/[A-Za-z0-9._/-]+(:[rwm]{1,3})?)?$ ]]; then
                    add_err "container.devices entry $item must start with /dev/ (no .. or whitespace)"
                    break
                fi
                dev_count=$((dev_count + 1))
            done < <(jq -c '.container.devices[]' "$cfg" 2>/dev/null)
            ((dev_count == 0)) || priv_list="${priv_list:+$priv_list, }devices"
        fi
    fi

    # mounts (privileged)
    t=$(jq -r 'if .container | has("mounts") then (.container.mounts | type) else "absent" end' "$cfg")
    if [[ "$t" != absent ]]; then
        if [[ "$t" != array ]]; then
            add_err "container.mounts must be an array of {source, target, readonly?} objects"
        else
            local mnt_count=0
            while IFS= read -r item; do
                if [[ "$(jq -r 'type' <<<"$item")" != object ]]; then
                    add_err "container.mounts entries must be objects with source and target"
                    break
                fi
                source=$(jq -r 'if (.source | type) == "string" then .source else "" end' <<<"$item")
                target=$(jq -r 'if (.target | type) == "string" then .target else "" end' <<<"$item")
                ro=$(jq -r 'if has("readonly") then (.readonly | type) else "absent" end' <<<"$item")
                if [[ -z "$source" || ( "$source" != \~/* && "$source" != /* ) || "$source" == / || "$source" == *..* || "$source" == *:* || ! "$source" =~ ^[~]?/[A-Za-z0-9._@+-]+(/[A-Za-z0-9._@+-]+)*$ ]]; then
                    add_err "container.mounts source '$source' must start with ~/ or / (no .., //, :, or whitespace)"
                    break
                fi
                if [[ -z "$target" || "$target" == / || "$target" == /workspaces || "$target" == /workspaces/* || "$target" == *..* || "$target" == *:* || ! "$target" =~ ^/[A-Za-z0-9._@+-]+(/[A-Za-z0-9._@+-]+)*$ ]]; then
                    add_err "container.mounts target '$target' must be an absolute container path (not / or /workspaces)"
                    break
                fi
                if [[ "$ro" != absent && "$ro" != boolean ]]; then
                    add_err "container.mounts readonly must be a boolean"
                    break
                fi
                mnt_count=$((mnt_count + 1))
            done < <(jq -c '.container.mounts[]' "$cfg" 2>/dev/null)
            ((mnt_count == 0)) || priv_list="${priv_list:+$priv_list, }mounts"
        fi
    fi

    # composeFile (privileged)
    t=$(jq -r 'if .container | has("composeFile") then (.container.composeFile | type) else "absent" end' "$cfg")
    if [[ "$t" != absent ]]; then
        v=$(jq -r '.container.composeFile // ""' "$cfg")
        if [[ "$t" != string ]] || ! codeo_valid_rel_file "$v"; then
            add_err "container.composeFile must be a safe repo-relative path (no leading / or -, no .. or trailing /)"
        elif [[ -n "$root" && ! -f "$root/$v" ]]; then
            add_err "container.composeFile '$v' not found in repository"
        else
            priv_list="${priv_list:+$priv_list, }composeFile"
        fi
    fi

    if [[ -n "$errs" ]]; then
        printf '%s\n' "$errs"
        return 1
    fi
    [[ -z "$priv_list" ]] || add_note "privileged options ($priv_list) require host opt-in (privileged.json or --allow-privileged)"
    if [[ -n "$notes" ]]; then
        printf 'valid (%s)\n' "$notes"
    else
        printf 'valid\n'
    fi
    return 0
}

# codeo_valid_capability_tag <tag>: lowercase host capability tag (^[a-z][a-z0-9_-]{0,23}$).
codeo_valid_capability_tag() {
    [[ "$1" =~ ^[a-z][a-z0-9_-]{0,23}$ ]]
}

# codeo_validate_workspace_config <config-file>:
# Validates `.workspace` in <config-file>. Prints a concise summary on stdout (exit 0) or an error list (exit 1).
# Returns 2 (prints nothing) when `.workspace` is absent/null.
codeo_validate_workspace_config() {
    local cfg=$1
    local has_w wtype errs="" rt="container" caps_summary="" t v item seen=" "
    has_w=$(jq -r 'if has("workspace") and .workspace != null then "1" else "0" end' "$cfg" 2>/dev/null) || return 2
    [[ "$has_w" == 1 ]] || return 2

    wtype=$(jq -r '.workspace | type' "$cfg" 2>/dev/null) || wtype=""
    if [[ "$wtype" != object ]]; then
        printf 'workspace must be a JSON object (got %s)\n' "${wtype:-unknown}"
        return 1
    fi

    add_werr() { errs="${errs:+$errs; }$1"; }

    # runtime
    t=$(jq -r 'if .workspace | has("runtime") then (.workspace.runtime | type) else "absent" end' "$cfg")
    if [[ "$t" != absent ]]; then
        v=$(jq -r '.workspace.runtime // ""' "$cfg")
        if [[ "$t" != string || ( "$v" != container && "$v" != worktree ) ]]; then
            add_werr "workspace.runtime must be \"container\" or \"worktree\""
        else
            rt=$v
        fi
    fi

    # capabilities
    t=$(jq -r 'if .workspace | has("capabilities") then (.workspace.capabilities | type) else "absent" end' "$cfg")
    if [[ "$t" != absent ]]; then
        if [[ "$t" != array ]]; then
            add_werr "workspace.capabilities must be an array of capability tag strings"
        else
            while IFS= read -r item; do
                local ct cv
                ct=$(jq -r 'type' <<<"$item")
                cv=$(jq -r 'if type == "string" then . else "" end' <<<"$item")
                if [[ "$ct" != string || -z "$cv" ]] || ! codeo_valid_capability_tag "$cv"; then
                    add_werr "workspace.capabilities entry $item must match ^[a-z][a-z0-9_-]{0,23}$"
                    break
                fi
                if [[ "$seen" == *" $cv "* ]]; then
                    add_werr "workspace.capabilities has duplicate tag '$cv'"
                    break
                fi
                seen="$seen$cv "
                caps_summary="${caps_summary:+$caps_summary,}$cv"
            done < <(jq -c '.workspace.capabilities[]' "$cfg" 2>/dev/null)
        fi
    fi

    if [[ -n "$errs" ]]; then
        printf '%s\n' "$errs"
        return 1
    fi
    if [[ -n "$caps_summary" ]]; then
        printf 'runtime=%s; capabilities=%s\n' "$rt" "$caps_summary"
    else
        printf 'runtime=%s\n' "$rt"
    fi
    return 0
}

# codeo_gcp_active_project: print the active GCP project ID from env, gcloud, or ~/.config/gcloud, or empty if none.
codeo_gcp_active_project() {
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

# codeo_gcp_creds_present: return 0 when GCP credentials or gcloud configuration are mounted/active.
codeo_gcp_creds_present() {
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

# codeo_check_cloud_gcp <config-file> <in-container:0|1>:
# Prints "none: ..." (exit 0), "ok: ..." (exit 0), or "fail: ..." (exit 1).
codeo_check_cloud_gcp() {
    local cfg=$1 in_cont=${2:-0}
    local has_cloud=0 ctype gtype atype active="" creds=0 allowed_list="" allowed_hit=0 p
    if [[ -f "$cfg" ]] && jq -e 'has("cloud") and .cloud != null' "$cfg" >/dev/null 2>&1; then
        has_cloud=1
    fi
    if codeo_gcp_creds_present; then creds=1; fi
    if ((has_cloud == 0)); then
        if ((in_cont == 1 && creds == 1)); then
            printf 'fail: GCP credentials or project env are active in this container but cloud.gcp.allowedProjects is not configured in .codeo/config.json (fail closed)\n'
            return 1
        fi
        printf 'none: no GCP configuration or container credentials\n'
        return 0
    fi
    ctype=$(jq -r '.cloud | type' "$cfg" 2>/dev/null) || ctype=""
    if [[ "$ctype" != object ]]; then
        printf 'fail: cloud must be a JSON object (got %s)\n' "${ctype:-unknown}"
        return 1
    fi
    gtype=$(jq -r 'if .cloud | has("gcp") then (.cloud.gcp | type) else "absent" end' "$cfg" 2>/dev/null) || gtype=""
    if [[ "$gtype" == absent ]]; then
        if ((in_cont == 1 && creds == 1)); then
            printf 'fail: GCP credentials are active in this container but cloud.gcp.allowedProjects is not configured (fail closed)\n'
            return 1
        fi
        printf 'none: cloud.gcp is not set\n'
        return 0
    fi
    if [[ "$gtype" != object ]]; then
        printf 'fail: cloud.gcp must be a JSON object (got %s)\n' "$gtype"
        return 1
    fi
    atype=$(jq -r 'if .cloud.gcp | has("allowedProjects") then (.cloud.gcp.allowedProjects | type) else "absent" end' "$cfg" 2>/dev/null) || atype=""
    if [[ "$atype" == absent ]]; then
        if ((in_cont == 1 && creds == 1)); then
            printf 'fail: GCP credentials are active in this container but cloud.gcp.allowedProjects is unset (fail closed)\n'
            return 1
        fi
        printf 'ok: cloud.gcp present without allowedProjects; no container GCP credentials active\n'
        return 0
    fi
    if [[ "$atype" != array ]]; then
        printf 'fail: cloud.gcp.allowedProjects must be an array of GCP project IDs\n'
        return 1
    fi
    local count=0
    while IFS= read -r item; do
        local pt pv
        pt=$(jq -r 'type' <<<"$item")
        pv=$(jq -r 'if type == "string" then . else "" end' <<<"$item")
        if [[ "$pt" != string || ! "$pv" =~ ^[a-z][a-z0-9-]{4,28}[a-z0-9]$ ]]; then
            printf 'fail: cloud.gcp.allowedProjects entry %s is not a valid GCP project ID (6-30 lowercase letters, digits, hyphens)\n' "$item"
            return 1
        fi
        allowed_list="${allowed_list:+$allowed_list, }$pv"
        count=$((count + 1))
    done < <(jq -c '.cloud.gcp.allowedProjects[]' "$cfg" 2>/dev/null)
    if ((count == 0)); then
        if ((creds == 1)); then
            printf 'fail: cloud.gcp.allowedProjects is empty while GCP credentials or project env are active (fail closed)\n'
            return 1
        fi
        printf 'fail: cloud.gcp.allowedProjects must list at least one allowed dev/sandbox project ID\n'
        return 1
    fi
    active=$(codeo_gcp_active_project)
    if [[ -z "$active" ]]; then
        if ((creds == 1)); then
            printf 'fail: active GCP project is unset while GCP credentials are present; set CLOUDSDK_CORE_PROJECT to an allowed dev project (%s)\n' "$allowed_list"
            return 1
        fi
        printf 'ok: allowedProjects (%s); no active GCP credentials detected\n' "$allowed_list"
        return 0
    fi
    while IFS= read -r p; do
        if [[ "$p" == "$active" ]]; then
            allowed_hit=1
            break
        fi
    done < <(jq -r '.cloud.gcp.allowedProjects[]' "$cfg" 2>/dev/null)
    if ((allowed_hit == 1)); then
        printf 'ok: active GCP project %s is in cloud.gcp.allowedProjects\n' "$active"
        return 0
    fi
    printf 'fail: active GCP project %s is not in cloud.gcp.allowedProjects (%s)\n' "$active" "$allowed_list"
    return 1
}
