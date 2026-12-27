#!/usr/bin/env bash
# GitHub App authentication and commit-status posting for `codeo/gate` (issue #689).
# Sourced by scripts/gate.sh and scripts/release.sh (after lib/env.sh and lib/time.sh, and optionally
# lib/gate-user.sh). Defines functions and state variables only; does nothing at source time.
# Portable to Bash 3.2+, GNU Linux, and BSD/macOS.
#
#   gate_app_reset
#       Clears all cached App ID, key path, installation ID, token, and expiry state.
#   gate_app_init <app_id> <owner/repo> [repo_root]
#       When <app_id> is empty, resets state and returns 0 without reading any key.
#       When <app_id> is set, resolves the private key (CODEO_GATE_APP_KEY_FILE -> per-user gate.json
#       appKeyFile -> ${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate-app-<app_id>.pem), validates that it
#       is a regular non-symlink file outside the repository with no group/other permission bits
#       (mode & 077 == 0), readable, and a valid signing key for openssl, then mints and verifies a
#       repo-scoped installation access token with statuses:write. Fails closed (return 1, cause in
#       GATE_APP_ERR) without leaking the key, resolved key path, JWT, or token.
#   gate_app_post_status <owner/repo> <sha> <state> <context> <description>
#       When an App is active (_GATE_APP_ID non-empty), refreshes the installation token proactively
#       within 300s of expiry (and reactively once on HTTP 401) and posts the commit status with
#       per-command GH_TOKEN="$_GATE_APP_TOKEN" (never exported, never falling back to operator login).
#       When no App is active, posts with plain `gh api` (operator login).

GATE_APP_ERR=
_GATE_APP_ID=
_GATE_APP_REPO=
_GATE_APP_KEY_FILE=
_GATE_APP_INST_ID=
_GATE_APP_TOKEN=
_GATE_APP_EXPIRES=0
_GATE_APP_REPO_ROOT=

gate_app_reset() {
    GATE_APP_ERR=
    _GATE_APP_ID=
    _GATE_APP_REPO=
    _GATE_APP_KEY_FILE=
    _GATE_APP_INST_ID=
    _GATE_APP_TOKEN=
    _GATE_APP_EXPIRES=0
    _GATE_APP_REPO_ROOT=
}

# _gate_app_fail <message>: records cause in GATE_APP_ERR and returns 1.
_gate_app_fail() {
    GATE_APP_ERR=$1
    return 1
}

# _gate_app_sanitize_err <raw>: single-line sanitized error text (strips tokens, JWTs, Bearer, PEM).
_gate_app_sanitize_err() {
    local raw=$1
    printf '%s\n' "$raw" | sed -E '
        s/(ghp_|gho_|ghu_|ghs_|ghr_|github_pat_)[A-Za-z0-9_]*/<redacted>/g
        s/eyJ[A-Za-z0-9_-]{6,}\.eyJ[A-Za-z0-9_-]{6,}\.[A-Za-z0-9_=-]{6,}/<redacted>/g
        s/([Bb][Ee][Aa][Rr][Ee][Rr])[[:space:]]+[^[:space:]]+/\1 <redacted>/g
        s/-----BEGIN ([A-Za-z0-9 ]+ )?PRIVATE KEY-----.*/<redacted>/g
    ' | head -n 1
}

# _gate_app_lower <str>: Bash 3.2 portable ASCII lowercase.
_gate_app_lower() {
    printf '%s' "$1" | tr '[:upper:]' '[:lower:]'
}

# _gate_app_b64url: stdin -> base64url on stdout (portable OpenSSL/LibreSSL, no GNU base64 -w0).
# Uses '/+' -> '_-' (neither arg starts with '-') for GNU, BSD, and Rust uutils tr portability.
_gate_app_b64url() {
    openssl base64 -A | tr '/+' '_-' | tr -d '=\r\n'
}

# _gate_app_file_mode <path>: octal permission bits (GNU stat -c first: GNU stat -f queries filesystem).
_gate_app_file_mode() {
    local p=$1 m=""
    m=$(stat -c %a "$p" 2>/dev/null || stat -f %Lp "$p" 2>/dev/null) || return 1
    [[ $m =~ ^[0-7]{1,4}$ ]] || return 1
    printf '%s\n' "$m"
}

# _gate_app_real_dir <dir>: prints physical path via pwd -P (portable across Linux and macOS).
_gate_app_real_dir() {
    local d=$1
    [[ -n $d && -d $d ]] || return 1
    (cd "$d" 2>/dev/null && pwd -P)
}

# _gate_app_resolve_key_path <app_id>: sets _GATE_APP_RESOLVED_KEY or fails with GATE_APP_ERR.
# Precedence: CODEO_GATE_APP_KEY_FILE -> per-user gate.json appKeyFile -> XDG default gate-app-<id>.pem.
_GATE_APP_RESOLVED_KEY=
_gate_app_resolve_key_path() {
    local app_id=$1 uval="" urc=0 base=""
    _GATE_APP_RESOLVED_KEY=
    if [[ -n ${CODEO_GATE_APP_KEY_FILE:-} ]]; then
        case $CODEO_GATE_APP_KEY_FILE in
            *$'\n'*) _gate_app_fail "GitHub App $app_id: CODEO_GATE_APP_KEY_FILE must not contain newlines"; return 1 ;;
            /*) _GATE_APP_RESOLVED_KEY=$CODEO_GATE_APP_KEY_FILE; return 0 ;;
            *) _gate_app_fail "GitHub App $app_id: CODEO_GATE_APP_KEY_FILE must be an absolute path"; return 1 ;;
        esac
    fi
    if declare -F gate_user_get >/dev/null 2>&1; then
        uval=$(gate_user_get appKeyFile 2>&1) || urc=$?
        if ((urc == 0)) && [[ -n $uval ]]; then
            _GATE_APP_RESOLVED_KEY=$uval
            return 0
        elif ((urc == 2)); then
            _gate_app_fail "GitHub App $app_id: invalid per-user appKeyFile setting ($(_gate_app_sanitize_err "${uval#codeo gate: }"))"
            return 1
        fi
    fi
    base=${XDG_CONFIG_HOME:-}
    [[ $base == /* ]] || base=
    if [[ -z $base ]]; then
        if [[ -z ${HOME:-} ]]; then
            _gate_app_fail "GitHub App $app_id: cannot locate private key (XDG_CONFIG_HOME and HOME are unset; set CODEO_GATE_APP_KEY_FILE)"
            return 1
        fi
        base=$HOME/.config
    fi
    _GATE_APP_RESOLVED_KEY="$base/codeo/gate-app-${app_id}.pem"
    return 0
}

# _gate_app_validate_key <app_id> <key_path> [repo_root]: validates location, type, permissions,
# readability, and openssl signing readiness without printing the key path or key material.
_gate_app_validate_key() {
    local app_id=$1 key_path=$2 repo_root=${3:-}
    local key_dir="" key_dir_real="" cand="" cand_real="" mode="" octal=0
    local git_top="" git_common=""

    case $key_path in
        *$'\n'*) _gate_app_fail "GitHub App $app_id: private key path must not contain newlines"; return 1 ;;
        /*) ;;
        *) _gate_app_fail "GitHub App $app_id: private key path must be absolute"; return 1 ;;
    esac

    if [[ -L $key_path ]]; then
        _gate_app_fail "GitHub App $app_id: private key must be a regular file, not a symbolic link"
        return 1
    fi
    if [[ ! -e $key_path ]]; then
        _gate_app_fail "GitHub App $app_id: private key file not found (place mode-0600 PEM at \${XDG_CONFIG_HOME:-\$HOME/.config}/codeo/gate-app-$app_id.pem, or configure appKeyFile / CODEO_GATE_APP_KEY_FILE)"
        return 1
    fi
    if [[ ! -f $key_path ]]; then
        _gate_app_fail "GitHub App $app_id: private key must be a regular file"
        return 1
    fi

    key_dir=$(dirname "$key_path")
    key_dir_real=$(_gate_app_real_dir "$key_dir") || {
        _gate_app_fail "GitHub App $app_id: cannot access private key directory"
        return 1
    }

    # Refuse any key located inside the repository working tree, worktree, or git common directory.
    if [[ -n $repo_root && -d $repo_root ]]; then
        git_top=$(git -C "$repo_root" rev-parse --show-toplevel 2>/dev/null || true)
        git_common=$(git -C "$repo_root" rev-parse --git-common-dir 2>/dev/null || true)
        if [[ -n $git_common && $git_common != /* ]]; then
            git_common="$repo_root/$git_common"
        fi
    else
        git_top=$(git rev-parse --show-toplevel 2>/dev/null || true)
        git_common=$(git rev-parse --git-common-dir 2>/dev/null || true)
    fi
    for cand in "$repo_root" "${CODEO_PROJECT_ROOT:-}" "$git_top" "$git_common"; do
        [[ -n $cand ]] || continue
        cand_real=$(_gate_app_real_dir "$cand") || continue
        if [[ $key_dir_real == "$cand_real" || $key_dir_real == "$cand_real"/* ]]; then
            _gate_app_fail "GitHub App $app_id: private key must live outside the repository"
            return 1
        fi
    done

    mode=$(_gate_app_file_mode "$key_path") || {
        _gate_app_fail "GitHub App $app_id: cannot read permissions of private key file"
        return 1
    }
    octal=$((8#$mode))
    if (((octal & 077) != 0)); then
        _gate_app_fail "GitHub App $app_id: private key file has group or other permissions (mode $mode; run chmod 600 on the key file)"
        return 1
    fi
    if (((octal & 0400) == 0)) || [[ ! -r $key_path ]]; then
        _gate_app_fail "GitHub App $app_id: private key file is not readable (mode $mode)"
        return 1
    fi
    if [[ ! -s $key_path ]]; then
        _gate_app_fail "GitHub App $app_id: private key file is empty"
        return 1
    fi

    if ! command -v openssl >/dev/null 2>&1; then
        _gate_app_fail "GitHub App $app_id: openssl is required to sign GitHub App tokens but not on PATH"
        return 1
    fi
    if ! openssl pkey -in "$key_path" -noout -passin pass: >/dev/null 2>&1 </dev/null \
        || ! printf 'codeo-gate-key-probe' | openssl dgst -sha256 -sign "$key_path" -passin pass: >/dev/null 2>&1; then
        _gate_app_fail "GitHub App $app_id: private key file is not a valid unencrypted RSA private key"
        return 1
    fi
    return 0
}

# _gate_app_mint_jwt <app_id> <key_path>: prints an RS256 JWT (iat=now-60, exp=now+540, iss=app_id).
_gate_app_mint_jwt() {
    local app_id=$1 key_path=$2 now iat exp hdr pay sig
    now=$(date +%s)
    iat=$((now - 60))
    exp=$((now + 540))
    hdr=$(printf '{"alg":"RS256","typ":"JWT"}' | _gate_app_b64url) || return 1
    pay=$(jq -cn --argjson iat "$iat" --argjson exp "$exp" --arg iss "$app_id" \
        '{iat: $iat, exp: $exp, iss: $iss}' | tr -d '\n' | _gate_app_b64url) || return 1
    sig=$(printf '%s' "$hdr.$pay" | openssl dgst -sha256 -sign "$key_path" -passin pass: 2>/dev/null | _gate_app_b64url) || return 1
    [[ -n $hdr && -n $pay && -n $sig ]] || return 1
    printf '%s.%s.%s\n' "$hdr" "$pay" "$sig"
}

# _gate_app_mint_token: resolves installation ID (if needed) and mints a repo-scoped statuses:write
# installation access token using the App JWT. Sets _GATE_APP_INST_ID, _GATE_APP_TOKEN, _GATE_APP_EXPIRES.
_gate_app_mint_token() {
    local app_id=$_GATE_APP_ID repo=$_GATE_APP_REPO key_path=$_GATE_APP_KEY_FILE
    local jwt="" resp="" err_low="" inst_id="" got_app="" inst_perm="" repo_name="" req_body=""
    local tok="" exp_iso="" exp_norm="" exp_epoch="" perm="" now=0

    jwt=$(_gate_app_mint_jwt "$app_id" "$key_path") || {
        _gate_app_fail "GitHub App $app_id: failed to sign JWT with private key"
        return 1
    }

    if [[ -z $_GATE_APP_INST_ID ]]; then
        if ! resp=$(GH_TOKEN="$jwt" gh api -X GET "repos/$repo/installation" \
            -H "Accept: application/vnd.github+json" \
            -H "Authorization: Bearer $jwt" \
            -H "X-GitHub-Api-Version: 2022-11-28" 2>&1 9>&-); then
            jwt=
            err_low=$(_gate_app_lower "$resp")
            if [[ $err_low == *"404"* || $err_low == *"not found"* ]]; then
                _gate_app_fail "GitHub App $app_id is not installed on $repo (HTTP 404)"
            elif [[ $err_low == *"401"* || $err_low == *"unauthorized"* || $err_low == *"bad credentials"* ]]; then
                _gate_app_fail "GitHub App $app_id authentication failed (HTTP 401; check that the private key matches gate.appId $app_id and the system clock is accurate)"
            else
                _gate_app_fail "GitHub App $app_id: could not look up installation on $repo: $(_gate_app_sanitize_err "$resp")"
            fi
            return 1
        fi
        inst_id=$(jq -r 'if (.id | type) == "number" and (.id | floor) == .id and .id >= 1 then (.id | tostring) else "" end' <<<"$resp" 2>/dev/null) || inst_id=
        if [[ -z $inst_id ]]; then
            jwt=
            _gate_app_fail "GitHub App $app_id: installation response for $repo is missing a valid installation id"
            return 1
        fi
        got_app=$(jq -r 'if has("app_id") and .app_id != null then (.app_id | tostring) else "" end' <<<"$resp" 2>/dev/null) || got_app=
        if [[ -n $got_app && $got_app != "$app_id" ]]; then
            jwt=
            _gate_app_fail "GitHub App $app_id: installation on $repo belongs to app_id $got_app, not $app_id"
            return 1
        fi
        inst_perm=$(jq -r 'if (.permissions | type) == "object" and (.permissions | has("statuses")) then (.permissions.statuses // "") else "__absent__" end' <<<"$resp" 2>/dev/null) || inst_perm=__absent__
        if [[ $inst_perm != __absent__ && $inst_perm != write ]]; then
            jwt=
            _gate_app_fail "GitHub App $app_id installation on $repo lacks statuses:write permission (got: ${inst_perm:-none})"
            return 1
        fi
        _GATE_APP_INST_ID=$inst_id
    fi

    repo_name=${repo#*/}
    req_body=$(jq -cn --arg r "$repo_name" '{repositories: [$r], permissions: {statuses: "write"}}')
    if ! resp=$(printf '%s' "$req_body" | GH_TOKEN="$jwt" gh api -X POST "app/installations/$_GATE_APP_INST_ID/access_tokens" \
        -H "Accept: application/vnd.github+json" \
        -H "Authorization: Bearer $jwt" \
        -H "X-GitHub-Api-Version: 2022-11-28" \
        --input - 2>&1 9>&-); then
        jwt=
        err_low=$(_gate_app_lower "$resp")
        if [[ $err_low == *"422"* || $err_low == *"permissions requested"* || $err_low == *"statuses"* ]]; then
            _gate_app_fail "GitHub App $app_id lacks statuses:write permission on $repo"
        elif [[ $err_low == *"404"* || $err_low == *"not found"* ]]; then
            _GATE_APP_INST_ID=
            _gate_app_fail "GitHub App $app_id installation not found on $repo (HTTP 404)"
        elif [[ $err_low == *"401"* || $err_low == *"403"* || $err_low == *"unauthorized"* || $err_low == *"forbidden"* ]]; then
            _gate_app_fail "GitHub App $app_id cannot mint installation token on $repo: $(_gate_app_sanitize_err "$resp")"
        else
            _gate_app_fail "GitHub App $app_id: failed to mint installation token on $repo: $(_gate_app_sanitize_err "$resp")"
        fi
        return 1
    fi
    jwt=

    tok=$(jq -r 'if (.token | type) == "string" and (.token | length) > 0 then .token else "" end' <<<"$resp" 2>/dev/null) || tok=
    if [[ -z $tok ]]; then
        _gate_app_fail "GitHub App $app_id: access_tokens response did not contain a token"
        return 1
    fi
    perm=$(jq -r 'if (.permissions | type) == "object" then (.permissions.statuses // "") else "" end' <<<"$resp" 2>/dev/null) || perm=
    if [[ $perm != write ]]; then
        _gate_app_fail "GitHub App $app_id lacks statuses:write permission on $repo (granted: ${perm:-none})"
        return 1
    fi
    exp_iso=$(jq -r 'if (.expires_at | type) == "string" then .expires_at else "" end' <<<"$resp" 2>/dev/null) || exp_iso=
    exp_norm=$(printf '%s' "$exp_iso" | sed -E 's/\.[0-9]+Z$/Z/')
    exp_epoch=$(time_epoch_of_iso "$exp_norm" 2>/dev/null) || exp_epoch=
    if [[ -z $exp_epoch ]]; then
        _gate_app_fail "GitHub App $app_id: access_tokens response is missing a valid expires_at timestamp"
        return 1
    fi
    now=$(date +%s)
    if ((exp_epoch <= now)); then
        _gate_app_fail "GitHub App $app_id: minted installation token is already expired (check system clock)"
        return 1
    fi
    _GATE_APP_TOKEN=$tok
    _GATE_APP_EXPIRES=$exp_epoch
    return 0
}

gate_app_init() {
    local app_id=${1:-} repo=${2:-} repo_root=${3:-} now=0
    if [[ -z $app_id ]]; then
        gate_app_reset
        return 0
    fi
    GATE_APP_ERR=
    if [[ ! $app_id =~ ^[1-9][0-9]*$ ]]; then
        gate_app_reset
        _gate_app_fail "gate.appId must be a positive integer"
        return 1
    fi
    if [[ -z $repo || $repo != */* ]]; then
        gate_app_reset
        _gate_app_fail "GitHub App $app_id: repository owner/name is missing"
        return 1
    fi

    if ! _gate_app_resolve_key_path "$app_id"; then
        local err=$GATE_APP_ERR
        gate_app_reset
        GATE_APP_ERR=$err
        return 1
    fi
    local key_path=$_GATE_APP_RESOLVED_KEY
    if ! _gate_app_validate_key "$app_id" "$key_path" "$repo_root"; then
        local err=$GATE_APP_ERR
        gate_app_reset
        GATE_APP_ERR=$err
        return 1
    fi

    # Reuse an already-minted valid token if app, repo, and key path are unchanged and outside refresh buffer.
    now=$(date +%s)
    if [[ $_GATE_APP_ID == "$app_id" && $_GATE_APP_REPO == "$repo" && $_GATE_APP_KEY_FILE == "$key_path" \
        && -n $_GATE_APP_TOKEN ]] && ((now + 300 < _GATE_APP_EXPIRES)); then
        _GATE_APP_REPO_ROOT=$repo_root
        return 0
    fi

    _GATE_APP_ID=$app_id
    _GATE_APP_REPO=$repo
    _GATE_APP_KEY_FILE=$key_path
    _GATE_APP_REPO_ROOT=$repo_root
    _GATE_APP_INST_ID=
    _GATE_APP_TOKEN=
    _GATE_APP_EXPIRES=0

    if ! _gate_app_mint_token; then
        local err=$GATE_APP_ERR
        gate_app_reset
        GATE_APP_ERR=$err
        return 1
    fi
    return 0
}

# _gate_app_ensure_token: ensures an unexpired token is cached, re-validating key & refreshing if within 300s.
_gate_app_ensure_token() {
    local now=0
    if [[ -z $_GATE_APP_ID || -z $_GATE_APP_KEY_FILE ]]; then
        _gate_app_fail "GitHub App token is not initialized"
        return 1
    fi
    now=$(date +%s)
    if [[ -n $_GATE_APP_TOKEN ]] && ((now + 300 < _GATE_APP_EXPIRES)); then
        return 0
    fi
    _GATE_APP_TOKEN=
    _GATE_APP_EXPIRES=0
    _gate_app_validate_key "$_GATE_APP_ID" "$_GATE_APP_KEY_FILE" "$_GATE_APP_REPO_ROOT" || return 1
    _gate_app_mint_token || return 1
    return 0
}

gate_app_post_status() {
    local repo=$1 sha=$2 state=$3 ctx=$4 desc=${5:0:140}
    local msg="" msg_low=""
    GATE_APP_ERR=
    if [[ -z $_GATE_APP_ID ]]; then
        if ! msg=$(gh api -X POST "repos/$repo/statuses/$sha" -f "state=$state" \
            -f "context=$ctx" -f "description=$desc" 2>&1 >/dev/null 9>&-); then
            GATE_APP_ERR=$(_gate_app_sanitize_err "$msg")
            return 1
        fi
        return 0
    fi

    _gate_app_ensure_token || return 1
    if msg=$(GH_TOKEN="$_GATE_APP_TOKEN" gh api -X POST "repos/$repo/statuses/$sha" \
        -f "state=$state" -f "context=$ctx" -f "description=$desc" 2>&1 >/dev/null 9>&-); then
        return 0
    fi

    msg_low=$(_gate_app_lower "$msg")
    if [[ $msg_low == *"401"* || $msg_low == *"unauthorized"* || $msg_low == *"bad credentials"* ]]; then
        _GATE_APP_TOKEN=
        _GATE_APP_EXPIRES=0
        _gate_app_validate_key "$_GATE_APP_ID" "$_GATE_APP_KEY_FILE" "$_GATE_APP_REPO_ROOT" || return 1
        _gate_app_mint_token || return 1
        if msg=$(GH_TOKEN="$_GATE_APP_TOKEN" gh api -X POST "repos/$repo/statuses/$sha" \
            -f "state=$state" -f "context=$ctx" -f "description=$desc" 2>&1 >/dev/null 9>&-); then
            return 0
        fi
    fi

    GATE_APP_ERR=$(_gate_app_sanitize_err "$msg")
    return 1
}
