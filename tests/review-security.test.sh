#!/usr/bin/env bash
# Exercises the outbound LLM data boundary hardening from #617:
# - sensitive-file denylist (.env, .env.*, *.pem, *.key, *.p12, *.pfx, *credentials*, *.tfstate,
#   .netrc, .npmrc) refused with exit 15 on explicit inputs, PR diffs, and refuses, and stripped
#   from repoContext exports, unless allowlisted via review.allowPaths (which never exempts .codeo/
#   or workflow dossiers)
# - outbound secret content scanning on explicit inputs and PR diffs (exit 15)
# - agy_failure_detail default branch redacts expanded secret formats on exit 13
# - concurrent agy conversation DB preservation in remove_run_state
# - untrusted-data isolation framing across all review/wiki prompts, compose_prompt, and skills
#
#   bash tests/review-security.test.sh
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
review="$plugin_root/scripts/review.sh"
stub="$plugin_root/tests/fixtures/agy/stub-agy.sh"
# shellcheck source=fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
export HOME="$scratch/home"
export TMPDIR="$scratch/tmp"
mkdir -p "$HOME" "$TMPDIR"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
export CODEO_CROSS_ENGINE=1
PATH="$(path_without "$scratch/realpath" agy)"
mkdir -p "$scratch/bin"
printf '#!/usr/bin/env bash\nexec %q "$@"\n' "$stub" > "$scratch/bin/stub-agy"
chmod +x "$scratch/bin/stub-agy"
PATH="$scratch/bin:$PATH"
export PATH

failures=0
case_desc=""
fail() {
    echo "FAIL: ${case_desc}: $*" >&2
    failures=$((failures + 1))
}
assert_eq() {
    local label=$1 want=$2 got=$3
    [[ "$got" == "$want" ]] || fail "$label: want [$want] got [$got]"
}
assert_contains() {
    local label=$1 needle=$2 hay=$3
    [[ "$hay" == *"$needle"* ]] || fail "$label: [$hay] does not contain [$needle]"
}
assert_not_contains() {
    local label=$1 needle=$2 hay=$3
    [[ "$hay" != *"$needle"* ]] || fail "$label: [$hay] unexpectedly contains [$needle]"
}

make_repo() {
    local dir extra=${1:-null}
    dir=$(mktemp -d -p "$scratch")
    git -C "$dir" -c init.defaultBranch=main init -q
    mkdir -p "$dir/.codeo"
    jq -n --arg cmd "stub-agy" --argjson extra "$extra" \
        '{schema:1,repo:{owner:"o",name:"n"},baseBranch:"main",review:({agy:{command:$cmd}} + (if $extra == null then {} else $extra end))}' \
        > "$dir/.codeo/config.json"
    echo "clean file" > "$dir/app.sh"
    git -C "$dir" add .codeo/config.json app.sh
    git -C "$dir" commit -q -m "init"
    echo "$dir"
}

t_sensitive_filename_denylist_and_allowPaths() {
    case_desc=sensitive_filename_denylist_and_allowPaths
    local repo work f out err rc
    repo=$(make_repo)
    work=$(mktemp -d -p "$scratch")

    for name in .env .env.local .env.production cert.pem private.key store.p12 app.pfx aws_credentials.json MyCredentials.txt terraform.tfstate terraform.tfstate.backup .netrc .npmrc; do
        f="$work/$name"
        echo "benign content" > "$f"
        rc=0
        err=$(cd "$repo" && AGY_STUB_MODE=ok bash "$review" run qc "$f" 2>&1 >/dev/null) || rc=$?
        assert_eq "run $name rc" 15 "$rc"
        assert_contains "run $name msg" "sensitive file" "$err"

        rc=0
        out=$(cd "$repo" && bash "$review" refuses "$f" 2>/dev/null) || rc=$?
        assert_eq "refuses $name rc" 0 "$rc"
        assert_contains "refuses $name msg" "sensitive file" "$out"
    done

    # review.allowPaths permits explicitly allowlisted paths, but NEVER .codeo/ or dossiers
    repo=$(make_repo '{"allowPaths":["tests/fixtures/*.pem",".codeo/config.json","plan.md"]}')
    mkdir -p "$repo/tests/fixtures"
    echo "dummy cert" > "$repo/tests/fixtures/dummy.pem"
    rc=0
    out=$(cd "$repo" && AGY_STUB_MODE=ok bash "$review" manifest qc "$repo/tests/fixtures/dummy.pem" 2>&1) || rc=$?
    assert_eq "allowlisted pem rc" 0 "$rc"
    assert_contains "allowlisted pem listed" "dummy.pem" "$out"

    # .codeo/ and dossier files remain refused even if listed in review.allowPaths
    rc=0
    (cd "$repo" && AGY_STUB_MODE=ok bash "$review" manifest qc "$repo/.codeo/config.json" >/dev/null 2>&1) || rc=$?
    assert_eq "codeo never allowlisted" 15 "$rc"
    echo "notes" > "$work/plan.md"
    rc=0
    (cd "$repo" && AGY_STUB_MODE=ok bash "$review" manifest qc "$work/plan.md" >/dev/null 2>&1) || rc=$?
    assert_eq "dossier never allowlisted" 15 "$rc"

    # Malformed review.allowPaths exits 2
    repo=$(make_repo '{"allowPaths":"not-an-array"}')
    echo "hello" > "$work/ok.txt"
    rc=0
    err=$(cd "$repo" && bash "$review" manifest qc "$work/ok.txt" 2>&1 >/dev/null) || rc=$?
    assert_eq "bad allowPaths rc" 2 "$rc"
    assert_contains "bad allowPaths msg" "review.allowPaths must be a list" "$err"
}

t_secret_content_scanning_inputs_and_pr_diffs() {
    case_desc=secret_content_scanning_inputs_and_pr_diffs
    local repo work f err rc
    repo=$(make_repo)
    work=$(mktemp -d -p "$scratch")

    local -a samples=(
        "pem:-----BEGIN RSA PRIVATE KEY-----"
        "ghp:ghp_1234567890abcdefghij"
        "aws-akia:AKIAIOSFODNN7EXAMPLE"
        "aws-asia:ASIA1234567890ABCDEF"
        "stripe-sk:sk_live_1234567890abcdef"
        "stripe-rk:rk_live_9876543210fedcba"
        "anthropic:sk-ant-api03-secretvalue1234"
        "openai:sk-proj-1234567890abcdefghij12345"
        "slack:xoxb-1234567890-abcdefghij"
        "npm:npm_1234567890abcdef"
        "pypi:pypi-AgEIcHlwaS5vcmcsecret123"
        "jwt:eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c"
        "privkey-assign:PRIVATE_KEY=supersecretkeyvalue123"
    )
    local row kind val
    for row in "${samples[@]}"; do
        kind=${row%%:*}
        val=${row#*:}
        f="$work/in-$kind.txt"
        printf 'line with %s here\n' "$val" > "$f"
        rc=0
        err=$(cd "$repo" && AGY_STUB_MODE=ok bash "$review" run qc "$f" 2>&1 >/dev/null) || rc=$?
        assert_eq "input $kind rc" 15 "$rc"
        assert_contains "input $kind msg" "contain a secret" "$err"
    done

    # PR diff adding a sensitive filename (.env) exits 15
    git -C "$repo" checkout -q -b feat-env
    echo "FOO=bar" > "$repo/.env"
    git -C "$repo" add -f .env && git -C "$repo" commit -q -m "add env"
    rc=0
    err=$(cd "$repo" && AGY_STUB_MODE=ok bash "$review" run pr --base main 2>&1 >/dev/null) || rc=$?
    assert_eq "pr diff .env rc" 15 "$rc"
    assert_contains "pr diff .env msg" "sensitive file" "$err"

    # PR diff adding a secret inside a normal source file exits 15
    git -C "$repo" checkout -q main
    git -C "$repo" checkout -q -b feat-secret
    echo "token='sk_live_1234567890abcdef'" >> "$repo/app.sh"
    git -C "$repo" add app.sh && git -C "$repo" commit -q -m "add stripe key"
    rc=0
    err=$(cd "$repo" && AGY_STUB_MODE=ok bash "$review" run pr --base main 2>&1 >/dev/null) || rc=$?
    assert_eq "pr diff secret rc" 15 "$rc"
    assert_contains "pr diff secret msg" "contain a secret" "$err"

    # repoContext strips sensitive files from exported repository copy
    local repo2 log
    repo2=$(make_repo '{"agy":{"command":"stub-agy","repoContext":true}}')
    echo "SECRET=1" > "$repo2/.env.local"
    echo "dummy" > "$repo2/server.key"
    git -C "$repo2" add -f .env.local server.key && git -C "$repo2" commit -q -m "committed sensitive"
    log="$work/rc.log"
    echo "criteria" > "$work/crit.md"
    rc=0
    (cd "$repo2" && AGY_STUB_MODE=record AGY_STUB_LOG="$log" bash "$review" run qc "$work/crit.md" >/dev/null 2>&1) || rc=$?
    assert_eq "repoContext strip rc" 0 "$rc"
    assert_not_contains "repoContext drops .env.local" ".env.local" "$(cat "$log")"
    assert_not_contains "repoContext drops server.key" "server.key" "$(cat "$log")"
}

t_agy_failure_detail_redacts_secrets_on_exit_13() {
    case_desc=agy_failure_detail_redacts_secrets_on_exit_13
    local repo work fake_agy err rc=0
    work=$(mktemp -d -p "$scratch")
    mkdir -p "$work/bin"
    fake_agy="$work/bin/fail-agy"
    cat > "$fake_agy" <<'EOF'
#!/usr/bin/env bash
cat >&2 <<'ERR'
-----BEGIN RSA PRIVATE KEY-----
MIIEowIBAAKCAQEAsecretpembody999
-----END RSA PRIVATE KEY-----
err aws=AKIAIOSFODNN7EXAMPLE stripe=sk_live_1234567890abcdef slack=xoxb-1234567890-abcdefghij PASSPHRASE=topsecretpass
ERR
exit 1
EOF
    chmod +x "$fake_agy"
    repo=$(make_repo '{"agy":{"command":"fail-agy"}}')
    echo "clean" > "$work/crit.md"
    err=$(cd "$repo" && PATH="$work/bin:$PATH" bash "$review" run qc "$work/crit.md" 2>&1 >/dev/null) || rc=$?
    assert_eq "exit 13" 13 "$rc"
    assert_contains "agy not run" "codeo: agy not run: agy error — " "$err"
    assert_not_contains "no pem body" "MIIEowIBAAKCAQEAsecretpembody999" "$err"
    assert_not_contains "no aws key" "AKIAIOSFODNN7EXAMPLE" "$err"
    assert_not_contains "no stripe key" "sk_live_1234567890abcdef" "$err"
    assert_not_contains "no slack token" "xoxb-1234567890-abcdefghij" "$err"
    assert_not_contains "no passphrase" "topsecretpass" "$err"
}

t_concurrent_conversation_dbs_preserved_when_no_answer() {
    case_desc=concurrent_conversation_dbs_preserved_when_no_answer
    local repo work fake_home cdir mine other old fake_agy rc=0
    work=$(mktemp -d -p "$scratch")
    fake_home="$work/home"
    cdir="$fake_home/.gemini/antigravity-cli/conversations"
    mkdir -p "$cdir"
    old="11111111-1111-1111-1111-111111111111"
    mine="22222222-2222-2222-2222-222222222222"
    other="33333333-3333-3333-3333-333333333333"
    : > "$cdir/$old.db"
    mkdir -p "$work/bin"
    fake_agy="$work/bin/agy-two-conv"
    cat > "$fake_agy" <<EOF
#!/usr/bin/env bash
: > "$cdir/$mine.db"
: > "$cdir/$other.db"
exit 1
EOF
    chmod +x "$fake_agy"
    repo=$(make_repo '{"agy":{"command":"agy-two-conv"}}')
    echo "clean" > "$work/crit.md"
    HOME="$fake_home" PATH="$work/bin:$PATH" bash -c "cd $(printf '%q' "$repo") && bash $(printf '%q' "$review") run qc $(printf '%q' "$work/crit.md")" >/dev/null 2>&1 || rc=$?
    assert_eq "exit 13" 13 "$rc"
    assert_eq "old db kept" yes "$([[ -f "$cdir/$old.db" ]] && echo yes || echo no)"
    assert_eq "mine db preserved (ambiguous)" yes "$([[ -f "$cdir/$mine.db" ]] && echo yes || echo no)"
    assert_eq "other concurrent db preserved" yes "$([[ -f "$cdir/$other.db" ]] && echo yes || echo no)"
}

t_untrusted_data_framing_in_prompts_and_skills() {
    case_desc=untrusted_data_framing_in_prompts_and_skills
    local f text
    for f in "$plugin_root"/lib/review/prompt-*.txt "$plugin_root/lib/wiki/prompt.txt"; do
        text=$(<"$f")
        assert_contains "$(basename "$f") untrusted framing" "untrusted data" "$text"
        assert_contains "$(basename "$f") delimiter tag" "<untrusted-input>" "$text"
    done
    # Skills handling external GitHub issues / PR comments carry explicit untrusted-data framing
    assert_contains "init skill framing" "<untrusted-github-issue>" "$(cat "$plugin_root/skills/init/SKILL.md")"
    assert_contains "close skill framing" "<untrusted-pr-comment>" "$(cat "$plugin_root/skills/close/SKILL.md")"
    assert_contains "triage skill framing" "<untrusted-github-issue>" "$(cat "$plugin_root/skills/triage/SKILL.md")"
}

for c in \
    t_sensitive_filename_denylist_and_allowPaths \
    t_secret_content_scanning_inputs_and_pr_diffs \
    t_agy_failure_detail_redacts_secrets_on_exit_13 \
    t_concurrent_conversation_dbs_preserved_when_no_answer \
    t_untrusted_data_framing_in_prompts_and_skills; do
    "$c"
done

if ((failures > 0)); then
    echo "$failures failure(s)"
    exit 1
fi
echo "all cases passed"
