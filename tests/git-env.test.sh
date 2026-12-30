#!/usr/bin/env bash
# Guards git environment isolation across the entire test suite (issue #624):
# - tests/git-env.sh scrubs caller GIT_CONFIG / GIT_CONFIG_* and git repo/override/identity variables
#   and sets GIT_CONFIG_GLOBAL=/dev/null and GIT_CONFIG_NOSYSTEM=1.
# - Ambient $HOME/.gitconfig is ignored unless a test opts in via explicit GIT_CONFIG_GLOBAL, so any
#   test that relies on GIT_CONFIG_GLOBAL being unset fails immediately on every machine.
# - tests/run.sh enforces the same git environment isolation before dispatching any *.test.sh.
# - Every tests/*.test.sh file sources tests/git-env.sh immediately after its top-level `set` line,
#   so direct invocation (`bash tests/<name>.test.sh`) is equally isolated.
# - tests/mac-check.sh and tests/gnu-free.test.sh cover this guard on macOS as well.
#
#   bash tests/git-env.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d "${TMPDIR:-/tmp}/codeo-git-env.XXXXXX")
trap 'rm -rf "$scratch"' EXIT

failures=0
current=""

fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

# make_hostile_configs <dir>: creates hostile global and system gitconfig files and a failing hook dir.
make_hostile_configs() {
    local d=$1
    mkdir -p "$d/hooks" "$d/template/hooks"
    cat >"$d/hooks/pre-commit" <<'HOOK'
#!/bin/sh
echo "hostile pre-commit hook ran" >&2
exit 1
HOOK
    chmod +x "$d/hooks/pre-commit"
    cp "$d/hooks/pre-commit" "$d/template/hooks/pre-commit"
    cat >"$d/hostile-global.gitconfig" <<CFG
[user]
	name = Hostile Global
	email = hostile-global@invalid.test
[commit]
	gpgsign = true
[core]
	autocrlf = true
	hooksPath = $d/hooks
[init]
	defaultBranch = hostile-branch
[url "file://$d/wrong.git"]
	insteadOf = https://github.com/acme/demo.wiki.git
CFG
    cat >"$d/hostile-system.gitconfig" <<'CFG'
[user]
	name = Hostile System
	email = hostile-sys@invalid.test
[core]
	autocrlf = true
CFG
}

t_helper_scrubs_caller_git_config_env() {
    local d="$scratch/helper"
    rm -rf "$d"
    mkdir -p "$d"
    make_hostile_configs "$d"
    local ceiling
    ceiling=$(cd "$scratch" && pwd -P)

    # Negative control: without tests/git-env.sh, hostile GIT_CONFIG_GLOBAL / COUNT / PARAMETERS leak into git.
    # Run from $d with GIT_CEILING_DIRECTORIES so repo-local .git/config in the caller's cwd cannot shadow GIT_CONFIG_GLOBAL.
    local ctrl_global ctrl_count ctrl_param
    ctrl_global=$(
        cd "$d" && GIT_CEILING_DIRECTORIES="$ceiling" \
            env -u GIT_CONFIG_COUNT -u GIT_CONFIG_PARAMETERS \
            GIT_CONFIG_GLOBAL="$d/hostile-global.gitconfig" GIT_CONFIG_NOSYSTEM=1 \
            git config --get user.name 2>/dev/null || true
    )
    [[ "$ctrl_global" == "Hostile Global" ]] || fail "control failed: hostile GIT_CONFIG_GLOBAL did not take effect (got '$ctrl_global')"

    ctrl_count=$(
        cd "$d" && GIT_CEILING_DIRECTORIES="$ceiling" \
            GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
            GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=user.name GIT_CONFIG_VALUE_0="Count Hostile" \
            git config --get user.name 2>/dev/null || true
    )
    [[ "$ctrl_count" == "Count Hostile" ]] || fail "control failed: GIT_CONFIG_COUNT did not take effect (got '$ctrl_count')"

    ctrl_param=$(
        cd "$d" && GIT_CEILING_DIRECTORIES="$ceiling" \
            GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
            GIT_CONFIG_PARAMETERS="'init.defaultBranch=param-branch'" \
            git config --get init.defaultBranch 2>/dev/null || true
    )
    [[ "$ctrl_param" == "param-branch" ]] || fail "control failed: GIT_CONFIG_PARAMETERS did not take effect (got '$ctrl_param')"

    # Positive check: sourcing tests/git-env.sh scrubs every hostile variable and isolates git.
    local out rc=0
    out=$(
        export GIT_CONFIG="$d/hostile-global.gitconfig"
        export GIT_CONFIG_GLOBAL="$d/hostile-global.gitconfig"
        export GIT_CONFIG_SYSTEM="$d/hostile-system.gitconfig"
        export GIT_CONFIG_NOSYSTEM=0
        export GIT_CONFIG_PARAMETERS="'commit.gpgsign=true' 'init.defaultBranch=param-branch'"
        export GIT_CONFIG_COUNT=2
        export GIT_CONFIG_KEY_0=user.name GIT_CONFIG_VALUE_0="Count Hostile"
        export GIT_CONFIG_KEY_1=core.autocrlf GIT_CONFIG_VALUE_1=true
        export GIT_DIR="$d/bogus-git-dir"
        export GIT_WORK_TREE="$d/bogus-work-tree"
        export GIT_COMMON_DIR="$d/bogus-common-dir"
        export GIT_INDEX_FILE="$d/bogus-index"
        export GIT_TEMPLATE_DIR="$d/template"
        export GIT_AUTHOR_NAME="Caller Author" GIT_AUTHOR_EMAIL="caller@invalid.test"
        export GIT_COMMITTER_NAME="Caller Committer" GIT_COMMITTER_EMAIL="caller@invalid.test"
        # shellcheck source=git-env.sh
        source "$repo/tests/git-env.sh"

        [[ "${GIT_CONFIG_GLOBAL:-}" == /dev/null ]] || { echo "GIT_CONFIG_GLOBAL=${GIT_CONFIG_GLOBAL:-unset}"; exit 1; }
        [[ "${GIT_CONFIG_NOSYSTEM:-}" == 1 ]] || { echo "GIT_CONFIG_NOSYSTEM=${GIT_CONFIG_NOSYSTEM:-unset}"; exit 1; }
        local v
        for v in GIT_CONFIG GIT_CONFIG_SYSTEM GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT \
            GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0 GIT_CONFIG_KEY_1 GIT_CONFIG_VALUE_1 \
            GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE GIT_TEMPLATE_DIR \
            GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL; do
            if [[ -n "${!v+set}" ]]; then
                echo "leaked:$v=${!v}"
                exit 1
            fi
        done

        git init -q -b main "$d/repo"
        local cfg
        cfg=$(git -C "$d/repo" config --list)
        case "$cfg" in
            *"Hostile"* | *"gpgsign=true"* | *"autocrlf=true"* | *"hostile-branch"* | *"param-branch"* | *"wrong.git"* | *"hostile-sys"*)
                echo "hostile config leaked: $cfg"
                exit 1
                ;;
        esac
        printf 'ok\n' >"$d/repo/file.txt"
        git -C "$d/repo" add file.txt
        GIT_AUTHOR_NAME="Test" GIT_AUTHOR_EMAIL="test@example.com" \
            GIT_COMMITTER_NAME="Test" GIT_COMMITTER_EMAIL="test@example.com" \
            git -C "$d/repo" commit -q -m "clean commit"
        echo "clean-ok"
    ) 2>&1 || rc=$?

    [[ "$rc" -eq 0 && "$out" == *"clean-ok"* ]] || fail "git-env.sh did not isolate git (rc=$rc): $out"
}

t_home_gitconfig_ignored_unless_opted_in() {
    local d="$scratch/home-cfg"
    mkdir -p "$d/home"
    make_hostile_configs "$d"
    cat >"$d/home/.gitconfig" <<CFG
[url "file://$d/local-wiki.git"]
	insteadOf = https://github.com/acme/demo.wiki.git
CFG

    # Without explicit GIT_CONFIG_GLOBAL, ambient $HOME/.gitconfig is ignored (catches #624 regressions immediately).
    local ambient rc=0
    ambient=$(
        export HOME="$d/home"
        unset GIT_CONFIG_GLOBAL
        # shellcheck source=git-env.sh
        source "$repo/tests/git-env.sh"
        git config --get-all "url.file://$d/local-wiki.git.insteadOf" || true
    ) || rc=$?
    [[ "$rc" -eq 0 && -z "$ambient" ]] || fail "ambient HOME/.gitconfig leaked into git (rc=$rc, got '$ambient')"

    # With explicit GIT_CONFIG_GLOBAL="$d/home/.gitconfig", the test's own rewrite works even when caller set a hostile GIT_CONFIG_GLOBAL.
    local opted
    opted=$(
        export HOME="$d/home"
        export GIT_CONFIG_GLOBAL="$d/hostile-global.gitconfig"
        # shellcheck source=git-env.sh
        source "$repo/tests/git-env.sh"
        GIT_CONFIG_GLOBAL="$d/home/.gitconfig" git config --get-all "url.file://$d/local-wiki.git.insteadOf" || true
    )
    [[ "$opted" == "https://github.com/acme/demo.wiki.git" ]] || fail "explicit GIT_CONFIG_GLOBAL did not apply rewrite (got '$opted')"
}

t_run_sh_isolates_caller_git_config_env() {
    local d="$scratch/runner"
    mkdir -p "$d/tests"
    make_hostile_configs "$d"
    cp "$repo/tests/run.sh" "$d/tests/run.sh"

    # A stub test that does NOT source git-env.sh must still be isolated by tests/run.sh alone.
    cat >"$d/tests/probe.test.sh" <<'PROBE'
#!/usr/bin/env bash
set -euo pipefail
[[ "${GIT_CONFIG_GLOBAL:-}" == /dev/null ]] || { echo "GIT_CONFIG_GLOBAL=${GIT_CONFIG_GLOBAL:-unset}"; exit 1; }
[[ "${GIT_CONFIG_NOSYSTEM:-}" == 1 ]] || { echo "GIT_CONFIG_NOSYSTEM=${GIT_CONFIG_NOSYSTEM:-unset}"; exit 1; }
for v in GIT_CONFIG GIT_CONFIG_SYSTEM GIT_CONFIG_PARAMETERS GIT_CONFIG_COUNT \
    GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0 GIT_DIR GIT_WORK_TREE GIT_TEMPLATE_DIR \
    GIT_AUTHOR_NAME GIT_COMMITTER_NAME; do
    if [[ -n "${!v+set}" ]]; then
        echo "runner leaked:$v=${!v}"
        exit 1
    fi
done
cfg=$(git config --list || true)
case "$cfg" in
    *"Hostile"* | *"gpgsign=true"* | *"autocrlf=true"* | *"hostile-branch"* | *"param-branch"* | *"wrong.git"*)
        echo "runner leaked config: $cfg"
        exit 1
        ;;
esac
echo "probe ok"
PROBE

    local out rc=0
    out=$(
        GIT_CONFIG="$d/hostile-global.gitconfig" \
        GIT_CONFIG_GLOBAL="$d/hostile-global.gitconfig" \
        GIT_CONFIG_SYSTEM="$d/hostile-system.gitconfig" \
        GIT_CONFIG_NOSYSTEM=0 \
        GIT_CONFIG_PARAMETERS="'commit.gpgsign=true' 'init.defaultBranch=param-branch'" \
        GIT_CONFIG_COUNT=1 \
        GIT_CONFIG_KEY_0=user.name \
        GIT_CONFIG_VALUE_0="Count Hostile" \
        GIT_DIR="$d/bogus-git-dir" \
        GIT_WORK_TREE="$d/bogus-work-tree" \
        GIT_TEMPLATE_DIR="$d/template" \
        GIT_AUTHOR_NAME="Caller Author" \
        GIT_COMMITTER_NAME="Caller Committer" \
        bash "$d/tests/run.sh" probe 2>&1
    ) || rc=$?
    [[ "$rc" -eq 0 && "$out" == *"all cases passed"* ]] || fail "tests/run.sh did not isolate caller git env (rc=$rc): $out"
}

# check_sources_git_env <file>: returns 0 iff the first executable line after the top-level `set` line
# sources git-env.sh.
check_sources_git_env() {
    local f=$1 line seen_set=0
    while IFS= read -r line; do
        # Strip leading whitespace.
        line="${line#"${line%%[![:space:]]*}"}"
        [[ -z "$line" || "$line" == '#'* ]] && continue
        if [[ "$seen_set" -eq 0 ]]; then
            case "$line" in
                'set '*) seen_set=1; continue ;;
                *) return 1 ;;
            esac
        fi
        case "$line" in
            'source "'*'/git-env.sh"' | '. "'*'/git-env.sh"')
                return 0
                ;;
            *)
                return 1
                ;;
        esac
    done <"$f"
    return 1
}

t_every_test_file_sources_git_env() {
    # Self-test: missing or late sourcing must be caught.
    local d="$scratch/selftest"
    mkdir -p "$d"
    printf '#!/usr/bin/env bash\nset -euo pipefail\necho hi\n' >"$d/missing.test.sh"
    if check_sources_git_env "$d/missing.test.sh"; then
        fail "self-test: check_sources_git_env accepted a file missing git-env.sh"
    fi
    printf '#!/usr/bin/env bash\nset -euo pipefail\ngit status\nsource "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"\n' >"$d/late.test.sh"
    if check_sources_git_env "$d/late.test.sh"; then
        fail "self-test: check_sources_git_env accepted a file sourcing git-env.sh after a command"
    fi
    printf '#!/usr/bin/env bash\nset -euo pipefail\n# shellcheck source=git-env.sh\nsource "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"\n' >"$d/good.test.sh"
    if ! check_sources_git_env "$d/good.test.sh"; then
        fail "self-test: check_sources_git_env rejected a valid file"
    fi

    local f count=0
    for f in "$repo"/tests/*.test.sh; do
        [[ -e "$f" ]] || continue
        count=$((count + 1))
        if ! check_sources_git_env "$f"; then
            fail "tests/$(basename "$f") does not source tests/git-env.sh immediately after its top-level set line"
        fi
    done
    ((count > 100)) || fail "expected > 100 tests/*.test.sh files, found $count"
}

t_mac_check_and_gnu_free_cover_git_env() {
    grep -Fq '^git-env.test' "$repo/tests/mac-check.sh" || fail "tests/mac-check.sh does not include ^git-env.test"
    grep -Eq '^macos_tests=\(.*([[:space:]]|\()git-env([[:space:]]|\))' "$repo/tests/gnu-free.test.sh" || fail "tests/gnu-free.test.sh macos_tests does not include git-env"
}

t_helper_passes_from_repo_with_local_config() {
    local d="$scratch/local-cfg-repo"
    mkdir -p "$d/repo" "$d/sub-scratch"
    git init -q -b main "$d/repo"
    git -C "$d/repo" config --local user.name "Local Repo User"
    git -C "$d/repo" config --local init.defaultBranch "local-repo-branch"

    local before=$failures out rc=0
    out=$(
        cd "$d/repo"
        scratch="$d/sub-scratch"
        t_helper_scrubs_caller_git_config_env
        exit $((failures - before))
    ) 2>&1 || rc=$?
    [[ "$rc" -eq 0 ]] || fail "t_helper_scrubs_caller_git_config_env failed when run inside a repo with local config (rc=$rc): $out"
}

cases=(
    t_helper_scrubs_caller_git_config_env
    t_helper_passes_from_repo_with_local_config
    t_home_gitconfig_ignored_unless_opted_in
    t_run_sh_isolates_caller_git_config_env
    t_every_test_file_sources_git_env
    t_mac_check_and_gnu_free_cover_git_env
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
