#!/usr/bin/env bash
# Exercises GitHub App commit-status authentication for `codeo gate` (lib/gate-app.sh, scripts/gate.sh,
# issue #689):
#   - With gate.appId set and a valid key, every codeo/gate status is posted with the App's installation
#     token (verified RS256 JWT + scoped statuses:write mint), while all other gh calls keep the operator's login
#   - Per-user gate.json appKeyFile and CODEO_GATE_APP_KEY_FILE override default path without leaking it
#   - With gate.appId unset, no key is read and statuses post with the operator's login
#   - Long runs exceeding token lifetime refresh proactively (within 300s of expires_at) and reactively (HTTP 401)
#   - Every unusable-token case (missing, unreadable, 0644/0640/0604, symlink, inside repo, invalid PEM,
#     App not installed 404, missing statuses:write, missing openssl) stops before any suite or merge,
#     names the cause, never leaks key/path/token, and posts nothing with the operator's login
#   - Host (env -i), container (docker run), Linux SSH (gate-linux.sh), and Mac SSH (gate-mac.sh) suites
#     receive no key, key location, or token, and none appear in logs, comments, or status text
#   - codeo gate warns when gate.appId is combined with a local runner "host" suite, and not without one
#
#   bash tests/gate-app.test.sh
#
# Exits 0 and prints "all cases passed"; prints FAIL lines and exits 1 otherwise.
# shellcheck disable=SC2154  # out, err, rc, work, stubs, GH_STATE, GATE_LOG are set by fixtures/gate-lib.sh
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

scratch=$(mktemp -d)
cleanup() { rm -rf "$scratch"; }
trap cleanup EXIT

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=fixtures/gate-lib.sh
source "$plugin_root/tests/fixtures/gate-lib.sh"
# shellcheck source=../lib/time.sh
source "$plugin_root/lib/time.sh"

# Generate one ephemeral RSA test key pair outside any git repo (reused across cases for speed).
KEY_VAULT="$scratch/secret-key-vault-xyz"
mkdir -p "$KEY_VAULT"
chmod 700 "$KEY_VAULT"
TEST_KEY="$KEY_VAULT/app-42424.pem"
TEST_PUB="$KEY_VAULT/app-42424.pub"
openssl genrsa 2048 >"$TEST_KEY" 2>/dev/null
chmod 600 "$TEST_KEY"
openssl pkey -in "$TEST_KEY" -pubout >"$TEST_PUB" 2>/dev/null

# install_app_gh_stub: wraps gate-lib's gh stub to log GH_TOKEN per call and serve GitHub App endpoints:
#   GET  repos/<owner>/<repo>/installation
#   POST app/installations/<id>/access_tokens
#   POST repos/<owner>/<repo>/statuses/<sha>
# State knobs under $GH_STATE:
#   app-inst-404         -> installation lookup returns HTTP 404
#   app-inst-401         -> installation lookup returns HTTP 401
#   app-inst-bad-id      -> installation lookup returns app_id 99999
#   app-perm-422         -> access_tokens returns HTTP 422 (permissions requested are not granted)
#   app-perm-read        -> access_tokens returns permissions.statuses = "read"
#   app-tok-ttl          -> integer seconds for mint #1 expires_at (default 3600; mint #2+ uses 3600)
#   app-status-401-once  -> first POST statuses with state=success returns HTTP 401 (triggers reactive refresh)
install_app_gh_stub() {
    mv "$stubs/gh" "$stubs/gh-base"
    cat >"$stubs/gh" <<'APPGH'
#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tok_val="${GH_TOKEN:-<none>}"
printf 'TOKEN=%s ARGS=%s\n' "$tok_val" "$*" >>"$GH_STATE/gh-auth.log"

if [[ ${1:-} == api ]]; then
    shift
    method="GET"
    endpoint=""
    auth_hdr=""
    has_input=0
    args=("$@")
    i=0
    while ((i < ${#args[@]})); do
        case ${args[$i]} in
            -X|--method) method=${args[$((i + 1))]}; i=$((i + 2)) ;;
            -H|--header)
                h=${args[$((i + 1))]}
                case $h in
                    Authorization:*) auth_hdr=${h#Authorization: } ;;
                esac
                i=$((i + 2))
                ;;
            --input) has_input=1; i=$((i + 2)) ;;
            -f|-F|--jq) i=$((i + 2)) ;;
            -*) i=$((i + 1)) ;;
            *) [[ -z $endpoint ]] && endpoint=${args[$i]}; i=$((i + 1)) ;;
        esac
    done

    if [[ $method == GET && $endpoint == repos/*/installation ]]; then
        printf '%s\n' "$auth_hdr" >>"$GH_STATE/app-jwts.log"
        printf '%s\n' "GH_TOKEN=$tok_val" >>"$GH_STATE/app-inst-tok.log"
        if [[ -f $GH_STATE/app-inst-404 ]]; then
            echo "gh: Not Found (HTTP 404)" >&2
            exit 1
        fi
        if [[ -f $GH_STATE/app-inst-401 ]]; then
            echo "gh: Bad credentials (HTTP 401)" >&2
            exit 1
        fi
        aid=42424
        [[ ! -f $GH_STATE/app-inst-bad-id ]] || aid=99999
        printf '{"id":9001,"app_id":%s,"permissions":{"statuses":"write"}}\n' "$aid"
        exit 0
    fi

    if [[ $method == POST && $endpoint == app/installations/*/access_tokens ]]; then
        body=""
        ((!has_input)) || body=$(cat)
        printf '%s\n' "$body" >>"$GH_STATE/app-token-reqs.log"
        printf '%s\n' "$auth_hdr" >>"$GH_STATE/app-jwts.log"
        if [[ -f $GH_STATE/app-perm-422 ]]; then
            echo "gh: The permissions requested are not granted to this installation. (HTTP 422)" >&2
            exit 1
        fi
        n=0
        [[ ! -f $GH_STATE/app-mint-count ]] || n=$(cat "$GH_STATE/app-mint-count")
        n=$((n + 1))
        printf '%s\n' "$n" >"$GH_STATE/app-mint-count"
        ttl=3600
        if ((n == 1)) && [[ -f $GH_STATE/app-tok-ttl ]]; then
            ttl=$(cat "$GH_STATE/app-tok-ttl")
        fi
        exp_epoch=$(($(date +%s) + ttl))
        exp_iso=$(jq -nr --argjson e "$exp_epoch" '$e | todateiso8601')
        perm="write"
        [[ ! -f $GH_STATE/app-perm-read ]] || perm="read"
        printf '{"token":"ghs_secret_app_token_%s","expires_at":"%s","permissions":{"statuses":"%s"}}\n' "$n" "$exp_iso" "$perm"
        exit 0
    fi

    if [[ $method == POST && $endpoint == repos/*/statuses/* ]]; then
        state=""
        for ((i = 0; i < ${#args[@]}; i++)); do
            if [[ ${args[$i]} == -f && ${args[$((i + 1))]} == state=* ]]; then
                state=${args[$((i + 1))]#state=}
            fi
        done
        if [[ $state == success && -f $GH_STATE/app-status-401-once && ! -f $GH_STATE/app-status-401-fired ]]; then
            : >"$GH_STATE/app-status-401-fired"
            echo "gh: Bad credentials (HTTP 401)" >&2
            exit 1
        fi
        printf 'TOKEN=%s STATE=%s\n' "$tok_val" "$state" >>"$GH_STATE/status-tokens.log"
    fi

    exec "$here/gh-base" api "${args[@]}"
fi

exec "$here/gh-base" "$@"
APPGH
    chmod +x "$stubs/gh"
}

# verify_jwt_signature <jwt> <pubkey> <want_iss>: cryptographically verifies RS256 signature and claims.
verify_jwt_signature() {
    local jwt=$1 pub=$2 want_iss=$3
    local hdr_b64 pay_b64 sig_b64 hdr_json pay_json alg iss iat exp
    IFS=. read -r hdr_b64 pay_b64 sig_b64 <<<"$jwt"
    [[ -n $hdr_b64 && -n $pay_b64 && -n $sig_b64 ]] || { echo "malformed JWT"; return 1; }
    b64url_dec() {
        local s=$1 pad
        s=$(printf '%s' "$s" | tr '_-' '/+')
        pad=$(( (4 - ${#s} % 4) % 4 ))
        while ((pad > 0)); do s+="="; pad=$((pad - 1)); done
        printf '%s' "$s" | openssl base64 -d -A
    }
    hdr_json=$(b64url_dec "$hdr_b64")
    pay_json=$(b64url_dec "$pay_b64")
    alg=$(jq -r '.alg // ""' <<<"$hdr_json")
    iss=$(jq -r '.iss // ""' <<<"$pay_json")
    iat=$(jq -r '.iat // 0' <<<"$pay_json")
    exp=$(jq -r '.exp // 0' <<<"$pay_json")
    [[ $alg == RS256 ]] || { echo "alg=$alg"; return 1; }
    [[ $iss == "$want_iss" ]] || { echo "iss=$iss want=$want_iss"; return 1; }
    ((exp > iat && exp - iat <= 600)) || { echo "bad lifetime iat=$iat exp=$exp"; return 1; }
    b64url_dec "$sig_b64" >"$scratch/jwt.sig"
    printf '%s.%s' "$hdr_b64" "$pay_b64" | openssl dgst -sha256 -verify "$pub" -signature "$scratch/jwt.sig" >/dev/null 2>&1
}

t_gate_posts_every_status_with_app_token_and_other_calls_keep_operator_login() {
    gate_setup '{"mode":"local","appId":42424}'
    install_app_gh_stub
    mkdir -p "$XDG_CONFIG_HOME/codeo"
    cp "$TEST_KEY" "$XDG_CONFIG_HOME/codeo/gate-app-42424.pem"
    chmod 600 "$XDG_CONFIG_HOME/codeo/gate-app-42424.pem"
    gate_pr 10 "a.txt=hello"

    GH_TOKEN="ghp_operator_login_tok" gate_run run 10
    assert_eq "gate rc" 0 "$rc"
    assert_contains "merged" "merged PR #10" "$out"

    # Cryptographically verify the minted JWT against our test public key
    local jwt_line jwt
    jwt_line=$(head -n 1 "$GH_STATE/app-jwts.log")
    assert_contains "Bearer prefix" "Bearer eyJ" "$jwt_line"
    jwt=${jwt_line#Bearer }
    if ! verify_jwt_signature "$jwt" "$TEST_PUB" "42424"; then
        echo "FAIL: $case_desc — RS256 JWT cryptographic verification failed"
        failures=$((failures + 1))
    fi

    # Verify access_tokens request scoped strictly to repo r + statuses:write
    local req
    req=$(head -n 1 "$GH_STATE/app-token-reqs.log")
    assert_eq "scoped repo" '["r"]' "$(jq -c '.repositories' <<<"$req")"
    assert_eq "scoped perm" 'write' "$(jq -r '.permissions.statuses' <<<"$req")"

    # Every status POST used ghs_secret_app_token_1 (never operator token)
    local st_log
    st_log=$(cat "$GH_STATE/status-tokens.log")
    assert_contains "pending with app tok" "TOKEN=ghs_secret_app_token_1 STATE=pending" "$st_log"
    assert_contains "success with app tok" "TOKEN=ghs_secret_app_token_1 STATE=success" "$st_log"
    assert_lacks "no operator tok on status" "ghp_operator_login_tok" "$st_log"

    # Every non-status / non-app gh call kept the operator's token (never the App token!)
    local other_calls
    other_calls=$(grep -v -E 'repos/o/r/statuses/|repos/o/r/installation|app/installations/' "$GH_STATE/gh-auth.log" || true)
    assert_contains "pr view used operator tok" "TOKEN=ghp_operator_login_tok ARGS=pr view" "$other_calls"
    assert_contains "pr merge used operator tok" "TOKEN=ghp_operator_login_tok ARGS=pr merge" "$other_calls"
    assert_contains "pr comment used operator tok" "TOKEN=ghp_operator_login_tok ARGS=pr comment" "$other_calls"
    assert_lacks "other calls never saw app tok" "ghs_secret_app_token_" "$other_calls"
}

t_gate_app_key_from_per_user_gate_json_and_env_override() {
    gate_setup '{"mode":"local","appId":42424}'
    install_app_gh_stub
    local custom_key="$KEY_VAULT/custom-user-key.pem"
    cp "$TEST_KEY" "$custom_key"
    chmod 600 "$custom_key"

    # Configure per-user appKeyFile via `gate.sh config set`
    gate_run config set appKeyFile "$custom_key"
    assert_eq "config set rc" 0 "$rc"

    # Neither settings nor status may reveal the key path
    gate_run settings --sources
    assert_eq "settings rc" 0 "$rc"
    assert_lacks "settings hides key path" "custom-user-key.pem" "$out"
    assert_lacks "settings hides vault" "secret-key-vault-xyz" "$out"

    gh_queue
    gate_run status
    assert_eq "status rc" 0 "$rc"
    assert_lacks "status hides key path" "custom-user-key.pem" "$out"
    assert_lacks "status hides vault" "secret-key-vault-xyz" "$out"

    # gate run uses the per-user appKeyFile
    gate_pr 11 "b.txt=ok"
    gate_run run 11
    assert_eq "run with user appKeyFile rc" 0 "$rc"
    assert_contains "posted with app tok" "TOKEN=ghs_secret_app_token_1 STATE=success" "$(cat "$GH_STATE/status-tokens.log")"

    # CODEO_GATE_APP_KEY_FILE overrides per-user appKeyFile (even if user appKeyFile is broken)
    gate_run config set appKeyFile "$KEY_VAULT/does-not-exist.pem"
    assert_eq "config set broken rc" 0 "$rc"
    gate_pr 12 "c.txt=ok"
    CODEO_GATE_APP_KEY_FILE="$TEST_KEY" gate_run run 12
    assert_eq "run with env override rc" 0 "$rc"
    assert_lacks "out hides env key path" "secret-key-vault-xyz" "$out"
    assert_lacks "err hides env key path" "secret-key-vault-xyz" "$err"
}

t_gate_unset_appid_reads_no_key_and_uses_operator_login() {
    gate_setup '{"mode":"local"}'
    install_app_gh_stub
    gate_pr 13 "d.txt=ok"

    # Point CODEO_GATE_APP_KEY_FILE at a non-existent path; unset appId must ignore it completely
    CODEO_GATE_APP_KEY_FILE="/nonexistent/must-not-be-read.pem" GH_TOKEN="ghp_operator_only" gate_run run 13
    assert_eq "unset appId rc" 0 "$rc"
    [[ ! -e $GH_STATE/app-mint-count ]] || { echo "FAIL: $case_desc — minted token when appId unset"; failures=$((failures + 1)); }
    assert_contains "status used operator tok" "TOKEN=ghp_operator_only STATE=success" "$(cat "$GH_STATE/status-tokens.log")"
    assert_lacks "no app tok used" "ghs_secret_app_token" "$(cat "$GH_STATE/status-tokens.log")"
}

t_gate_long_run_proactive_token_refresh() {
    gate_setup '{"mode":"local","appId":42424}'
    install_app_gh_stub
    # Suite sleeps 3s (real wall clock via perl, bypassing stubbed sleep) while token #1 expires at now+302
    # (so pending uses tok_1 while now+300 < exp, and after 3s success triggers proactive refresh -> tok_2!).
    local suites='[{"name":"slow","paths":["**"],"build":"true","test":"perl -e '\''select(undef,undef,undef,3)'\''","runner":"host","parallel":false}]'
    gate_config '{"mode":"local","appId":42424}' "$suites"
    git -C "$work" commit -qam "slow suite" && git -C "$work" push -q origin main
    printf '302\n' >"$GH_STATE/app-tok-ttl"
    gate_pr 14 "e.txt=ok"

    CODEO_GATE_APP_KEY_FILE="$TEST_KEY" gate_run run 14
    assert_eq "long run rc" 0 "$rc"
    local st_log mint_count
    st_log=$(cat "$GH_STATE/status-tokens.log")
    mint_count=$(cat "$GH_STATE/app-mint-count")
    assert_contains "pending used token 1" "TOKEN=ghs_secret_app_token_1 STATE=pending" "$st_log"
    assert_contains "success used refreshed token 2" "TOKEN=ghs_secret_app_token_2 STATE=success" "$st_log"
    [[ $mint_count -ge 2 ]] || { echo "FAIL: $case_desc — expected >=2 mints, got $mint_count"; failures=$((failures + 1)); }
}

t_gate_reactive_401_token_refresh() {
    gate_setup '{"mode":"local","appId":42424}'
    install_app_gh_stub
    : >"$GH_STATE/app-status-401-once"
    gate_pr 15 "f.txt=ok"

    CODEO_GATE_APP_KEY_FILE="$TEST_KEY" gate_run run 15
    assert_eq "reactive 401 rc" 0 "$rc"
    local st_log
    st_log=$(cat "$GH_STATE/status-tokens.log")
    assert_contains "pending used token 1" "TOKEN=ghs_secret_app_token_1 STATE=pending" "$st_log"
    assert_contains "success retried with token 2" "TOKEN=ghs_secret_app_token_2 STATE=success" "$st_log"
}

t_gate_unusable_token_cases_fail_closed_before_suites_or_merge() {
    local subcase key_arg want_err
    local bad_dir="$scratch/bad-keys-vault"
    mkdir -p "$bad_dir"

    local k_unreadable="$bad_dir/unreadable.pem"
    cp "$TEST_KEY" "$k_unreadable"; chmod 000 "$k_unreadable"

    local k_0644="$bad_dir/mode644.pem"
    cp "$TEST_KEY" "$k_0644"; chmod 644 "$k_0644"

    local k_0640="$bad_dir/mode640.pem"
    cp "$TEST_KEY" "$k_0640"; chmod 640 "$k_0640"

    local k_0604="$bad_dir/mode604.pem"
    cp "$TEST_KEY" "$k_0604"; chmod 604 "$k_0604"

    local k_link="$bad_dir/link.pem"
    ln -sf "$TEST_KEY" "$k_link"

    local k_corrupt="$bad_dir/corrupt.pem"
    printf 'not a private key\n' >"$k_corrupt"; chmod 600 "$k_corrupt"

    local spec
    for spec in \
        "missing|$bad_dir/missing.pem|private key file not found" \
        "unreadable|$k_unreadable|not readable" \
        "mode_0644|$k_0644|group or other permissions" \
        "mode_0640|$k_0640|group or other permissions" \
        "mode_0604|$k_0604|group or other permissions" \
        "symlink|$k_link|symbolic link" \
        "corrupt|$k_corrupt|not a valid unencrypted RSA private key" \
        "not_installed|$TEST_KEY|not installed" \
        "perm_422|$TEST_KEY|lacks statuses:write permission" \
        "perm_read|$TEST_KEY|lacks statuses:write permission"; do
        IFS='|' read -r subcase key_arg want_err <<<"$spec"
        gate_setup '{"mode":"local","appId":42424}'
        install_app_gh_stub
        case $subcase in
            not_installed) : >"$GH_STATE/app-inst-404" ;;
            perm_422) : >"$GH_STATE/app-perm-422" ;;
            perm_read) : >"$GH_STATE/app-perm-read" ;;
        esac
        gate_pr 20 "g.txt=ok"
        CODEO_GATE_APP_KEY_FILE="$key_arg" GH_TOKEN="ghp_operator_should_never_post" gate_run run 20
        assert_eq "$subcase rc" 4 "$rc"
        assert_contains "$subcase cause" "$want_err" "$err"
        assert_lacks "$subcase hides key path" "$bad_dir" "$err"
        assert_lacks "$subcase hides vault path" "$KEY_VAULT" "$err"
        assert_lacks "$subcase hides token" "ghs_secret_app_token" "$err"
        assert_eq "$subcase zero suites ran" "" "$(cat "$GATE_LOG" 2>/dev/null || true)"
        assert_eq "$subcase zero statuses posted" "" "$(cat "$GH_STATE/status-tokens.log" 2>/dev/null || true)"
        assert_eq "$subcase zero writes" "" "$(gh_writes)"
    done

    # Key placed inside the repository working tree is refused
    gate_setup '{"mode":"local","appId":42424}'
    install_app_gh_stub
    gate_pr 21 "h.txt=ok"
    cp "$TEST_KEY" "$work/in-repo-key.pem"
    chmod 600 "$work/in-repo-key.pem"
    CODEO_GATE_APP_KEY_FILE="$work/in-repo-key.pem" gate_run run 21
    assert_eq "in-repo key rc" 4 "$rc"
    assert_contains "in-repo cause" "outside the repository" "$err"
    assert_eq "in-repo zero suites" "" "$(cat "$GATE_LOG" 2>/dev/null || true)"
    assert_eq "in-repo zero statuses" "" "$(cat "$GH_STATE/status-tokens.log" 2>/dev/null || true)"
    rm -f "$work/in-repo-key.pem"

    # Key placed inside .git/ is refused too
    cp "$TEST_KEY" "$work/.git/in-git-key.pem"
    chmod 600 "$work/.git/in-git-key.pem"
    CODEO_GATE_APP_KEY_FILE="$work/.git/in-git-key.pem" gate_run run 21
    assert_eq "in-git key rc" 4 "$rc"
    assert_contains "in-git cause" "outside the repository" "$err"
    assert_eq "in-git zero statuses" "" "$(cat "$GH_STATE/status-tokens.log" 2>/dev/null || true)"
    rm -f "$work/.git/in-git-key.pem"

    # Missing openssl on PATH stops cleanly before suites or merge
    gate_setup '{"mode":"local","appId":42424}'
    install_app_gh_stub
    gate_pr 22 "i.txt=ok"
    local no_ssl_path
    no_ssl_path="$stubs:$(path_without "$scratch/no-openssl" openssl)"
    out=$(cd "$work" && PATH="$no_ssl_path" CODEO_GATE_APP_KEY_FILE="$TEST_KEY" bash "$gate_bin" run 22 2>"$scratch/err") && rc=0 || rc=$?
    err=$(<"$scratch/err")
    assert_eq "no-openssl rc" 4 "$rc"
    assert_contains "no-openssl cause" "openssl is required" "$err"
    assert_eq "no-openssl zero suites" "" "$(cat "$GATE_LOG" 2>/dev/null || true)"
    assert_eq "no-openssl zero statuses" "" "$(cat "$GH_STATE/status-tokens.log" 2>/dev/null || true)"

    chmod 600 "$k_unreadable" 2>/dev/null || true
}

t_gate_zero_leakage_across_host_container_linux_ssh_mac_ssh_and_logs() {
    local leak_dir="$scratch/leak-dumps"
    mkdir -p "$leak_dir"
    local key_body_frag
    key_body_frag=$(sed -n '3p' "$TEST_KEY")

    # 1. Host + container + Mac SSH run
    local suites_hc_mac
    suites_hc_mac=$(jq -cn --arg d "$leak_dir" '[
        {"name":"hostcheck","paths":["**"],"build":"true","test":("env > " + $d + "/host.env"),"runner":"host","parallel":false},
        {"name":"ctcheck","paths":["**"],"build":"true","test":"echo container-ok","runner":"container","parallel":false},
        {"name":"maccheck","paths":["**"],"build":"true","test":("env > " + $d + "/mac.env"),"runner":"macos","parallel":false}
    ]')
    gate_setup '{"mode":"local","appId":42424,"macHost":"mini","macMode":"required"}'
    install_app_gh_stub
    gate_config '{"mode":"local","appId":42424,"macHost":"mini","macMode":"required"}' "$suites_hc_mac"
    mkdir -p "$work/.devcontainer"
    printf 'FROM scratch\n' >"$work/.devcontainer/Dockerfile"
    git -C "$work" add .devcontainer/Dockerfile .codeo/config.json
    git -C "$work" commit -qm "add host+container+mac suites"
    git -C "$work" push -q origin main

    # Stub docker to record its full argv and environment without needing a real daemon
    cat >"$stubs/docker" <<DOCSTUB
#!/usr/bin/env bash
case "\${1:-}" in
    info) exit 0 ;;
    image) [[ \${2:-} == inspect ]] && exit 0 ;;
    images) exit 0 ;;
    rm|rmi) exit 0 ;;
    run)
        printf 'ARGV=%s\n' "\$*" >>"$leak_dir/docker.log"
        env >>"$leak_dir/docker.env"
        exit 0
        ;;
esac
exit 0
DOCSTUB
    chmod +x "$stubs/docker"

    gate_pr 30 "j.txt=ok"
    SSH_STREAM_COPY="$leak_dir/mac.stream" \
        CODEO_GATE_APP_KEY_FILE="$TEST_KEY" \
        GH_TOKEN="ghp_op_leak_sentinel" \
        gate_run run 30
    assert_eq "host+container+mac rc" 0 "$rc"

    # 2. Remote Linux SSH run (offloading host suite over SSH)
    local suites_linux
    suites_linux=$(jq -cn --arg d "$leak_dir" '[
        {"name":"rlinux","paths":["**"],"build":"true","test":("env > " + $d + "/linux.env"),"runner":"host","parallel":false}
    ]')
    gate_setup '{"mode":"local","appId":42424,"linuxHost":"eng@fast.lan","linuxMode":"required"}'
    install_app_gh_stub
    gate_config '{"mode":"local","appId":42424,"linuxHost":"eng@fast.lan","linuxMode":"required"}' "$suites_linux"
    git -C "$work" commit -qam "linux remote suite"
    git -C "$work" push -q origin main
    gate_pr 31 "k.txt=ok"
    SSH_STREAM_COPY="$leak_dir/linux.stream" \
        CODEO_GATE_APP_KEY_FILE="$TEST_KEY" \
        GH_TOKEN="ghp_op_leak_sentinel" \
        gate_run run 31
    assert_eq "linux ssh rc" 0 "$rc"

    # Collect comments + status descriptions + gate out/err
    printf '%s\n%s\n' "$out" "$err" >"$leak_dir/gate-stdio.log"
    gh_comments 31 >"$leak_dir/comments.log" || true
    gh_statuses >"$leak_dir/statuses.log" || true

    # Verify every dump exists and contains NONE of the sensitive markers
    # Note: docker.env captures the host docker CLI's own env (which inherits the caller's operator GH_TOKEN,
    # never forwarded into the container unless -e is passed in docker.log); docker.log captures the full
    # `docker run` argv (all -v mounts and -e vars passed into the container).
    local f secret
    for f in "$leak_dir/host.env" "$leak_dir/docker.log" \
        "$leak_dir/mac.env" "$leak_dir/mac.stream" "$leak_dir/linux.env" "$leak_dir/linux.stream" \
        "$leak_dir/gate-stdio.log" "$leak_dir/comments.log" "$leak_dir/statuses.log"; do
        [[ -f $f ]] || { echo "FAIL: $case_desc — missing expected capture $f"; failures=$((failures + 1)); continue; }
        for secret in "secret-key-vault-xyz" "CODEO_GATE_APP_KEY_FILE" "ghs_secret_app_token" \
            "ghp_op_leak_sentinel" "PRIVATE KEY" "$key_body_frag"; do
            if grep -aFq -- "$secret" "$f"; then
                echo "FAIL: $case_desc — leaked [$secret] into $f"
                failures=$((failures + 1))
            fi
        done
    done
    [[ -f "$leak_dir/docker.env" ]] || { echo "FAIL: $case_desc — missing docker.env"; failures=$((failures + 1)); }
    for secret in "secret-key-vault-xyz" "CODEO_GATE_APP_KEY_FILE" "ghs_secret_app_token" "PRIVATE KEY" "$key_body_frag"; do
        if grep -aFq -- "$secret" "$leak_dir/docker.env"; then
            echo "FAIL: $case_desc — leaked [$secret] into $leak_dir/docker.env"
            failures=$((failures + 1))
        fi
    done
}

t_gate_warns_for_appid_with_local_host_suite_and_not_without() {
    # 1. gate.appId + local runner: "host" (linuxMode off) -> WARNS
    gate_setup '{"mode":"local","appId":42424}'
    install_app_gh_stub
    gate_pr 40 "w1.txt=ok"
    CODEO_GATE_APP_KEY_FILE="$TEST_KEY" gate_run run 40
    assert_eq "local host rc" 0 "$rc"
    assert_contains "warns for local host suite" 'warning: gate.appId (42424) is combined with local runner "host" suite(s)' "$err"

    # 2. gate.appId + runner: "host" + linuxMode: "optional" (can fall back locally) -> WARNS
    gate_setup '{"mode":"local","appId":42424,"linuxHost":"eng@fast.lan","linuxMode":"optional"}'
    install_app_gh_stub
    gate_pr 41 "w2.txt=ok"
    CODEO_GATE_APP_KEY_FILE="$TEST_KEY" gate_run run 41
    assert_eq "optional linux rc" 0 "$rc"
    assert_contains "warns under optional linuxMode" 'warning: gate.appId (42424) is combined with local runner "host" suite(s)' "$err"

    # 3. gate.appId + runner: "host" + linuxMode: "required" (never runs locally) -> NO warning
    local suites_r='[{"name":"rlinux","paths":["**"],"build":"true","test":"echo ok","runner":"host","parallel":false}]'
    gate_setup '{"mode":"local","appId":42424,"linuxHost":"eng@fast.lan","linuxMode":"required"}'
    install_app_gh_stub
    gate_config '{"mode":"local","appId":42424,"linuxHost":"eng@fast.lan","linuxMode":"required"}' "$suites_r"
    git -C "$work" commit -qam "remote required" && git -C "$work" push -q origin main
    gate_pr 42 "w3.txt=ok"
    CODEO_GATE_APP_KEY_FILE="$TEST_KEY" gate_run run 42
    assert_eq "required linux rc" 0 "$rc"
    assert_lacks "no warning under required linuxMode" 'local runner "host"' "$err"

    # 4. gate.appId + only container/macos suites (no host suite) -> NO warning
    local suites_ct='[{"name":"ct","paths":["**"],"build":"true","test":"echo ok","runner":"container","parallel":false}]'
    gate_setup '{"mode":"local","appId":42424}'
    install_app_gh_stub
    gate_config '{"mode":"local","appId":42424}' "$suites_ct"
    mkdir -p "$work/.devcontainer"
    printf 'FROM scratch\n' >"$work/.devcontainer/Dockerfile"
    git -C "$work" add .devcontainer/Dockerfile .codeo/config.json
    git -C "$work" commit -qam "container only" && git -C "$work" push -q origin main
    cat >"$stubs/docker" <<'DOCOK'
#!/usr/bin/env bash
exit 0
DOCOK
    chmod +x "$stubs/docker"
    gate_pr 43 "w4.txt=ok"
    CODEO_GATE_APP_KEY_FILE="$TEST_KEY" gate_run run 43
    assert_eq "container-only rc" 0 "$rc"
    assert_lacks "no warning without host suite" 'local runner "host"' "$err"

    # 5. gate.appId unset + runner: "host" -> NO warning
    gate_setup '{"mode":"local"}'
    install_app_gh_stub
    gate_pr 44 "w5.txt=ok"
    gate_run run 44
    assert_eq "unset appId rc" 0 "$rc"
    assert_lacks "no warning without appId" 'local runner "host"' "$err"
}

cases=(
    t_gate_posts_every_status_with_app_token_and_other_calls_keep_operator_login
    t_gate_app_key_from_per_user_gate_json_and_env_override
    t_gate_unset_appid_reads_no_key_and_uses_operator_login
    t_gate_long_run_proactive_token_refresh
    t_gate_reactive_401_token_refresh
    t_gate_unusable_token_cases_fail_closed_before_suites_or_merge
    t_gate_zero_leakage_across_host_container_linux_ssh_mac_ssh_and_logs
    t_gate_warns_for_appid_with_local_host_suite_and_not_without
)

for c in "${cases[@]}"; do
    case_desc=$c
    [[ -z ${GATE_TRACE:-} ]] || echo "case $c" >&2
    "$c"
done

if ((failures > 0)); then
    echo "$failures failure(s)"
    exit 1
fi
echo "all cases passed"
