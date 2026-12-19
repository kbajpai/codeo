#!/usr/bin/env bash
# Exercises the per-user settings layer (lib/gate-user.sh) and `gate.sh config`: the file's path and key, the
# validation, corrupt files, the umask, and values that are data. Uses scratch repositories and stubs; makes no
# network call.
#
#   gate-user.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
# shellcheck disable=SC2154  # out, err, rc, work and stubs are set by fixtures/gate-lib.sh
set -euo pipefail

scratch=$(mktemp -d)
cleanup() { rm -rf "$scratch"; }
trap cleanup EXIT

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=fixtures/gate-lib.sh
source "$plugin_root/tests/fixtures/gate-lib.sh"

# user_run <who> <args...>: gate_run with the user file under $scratch/xdg-<who>
user_run() {
    local who=$1
    shift
    XDG_CONFIG_HOME=$scratch/xdg-$who gate_run "$@"
}
ufile() { echo "$scratch/xdg-$1/codeo/gate.json"; }

# acme_shop: the repository is Acme/Shop (mixed case) in the config
acme_shop() {
    jq '.repo={"owner":"Acme","name":"Shop"}' "$work/.codeo/config.json" >"$scratch/cfg.tmp"
    mv "$scratch/cfg.tmp" "$work/.codeo/config.json"
}

t_config_set_show_unset_round_trip() {
    gate_setup '{"mode":"github"}'
    user_run a config set mode local
    assert_eq "set rc" 0 "$rc"
    user_run a config show
    assert_eq "show rc" 0 "$rc"
    assert_contains "show file" "file=$(ufile a)" "$out"
    assert_contains "show mode" "mode=local" "$out"
    user_run a config get mode
    assert_eq "get" local "$out"
    user_run a config unset mode
    assert_eq "unset rc" 0 "$rc"
    user_run a config get mode
    assert_eq "get after unset rc" 1 "$rc"
    user_run a config show
    assert_contains "none" none "$out"
}

t_config_set_refuses_bad_values_and_unknown_keys() {
    gate_setup '{"mode":"github"}'
    user_run b config set mode remote
    assert_eq "mode rc" 2 "$rc"
    assert_contains "mode msg" 'gate.mode must be "github" or "local", not "remote"' "$err"
    user_run b config set macMode maybe
    assert_eq "macMode rc" 2 "$rc"
    user_run b config set prReview x
    assert_eq "prReview rc" 2 "$rc"
    user_run b config set macHost -oProxyCommand=x
    assert_eq "macHost rc" 2 "$rc"
    user_run b config set queueLabel q
    assert_eq "queueLabel rc" 2 "$rc"
    assert_contains "queueLabel msg" 'queueLabel is repository-wide; set it in .codeo/config.json' "$err"
    user_run b config set colour red
    assert_eq "colour rc" 2 "$rc"
    assert_contains "colour msg" "per-user: mode, macHost, macMode, prReview" "$err"
    user_run b config set mode ""
    assert_eq "empty rc" 2 "$rc"
    [[ ! -e $(ufile b) ]] || { echo "FAIL: $case_desc — a refusal created the file"; failures=$((failures + 1)); }
}

t_config_key_is_lowercase_and_other_repositories_are_untouched() {
    gate_setup '{"mode":"github"}'
    acme_shop
    mkdir -p "$(dirname "$(ufile c)")"
    echo '{"other/repo":{"mode":"local","macHost":"h"}}' >"$(ufile c)"
    jq -S '.["other/repo"]' "$(ufile c)" >"$scratch/before"
    user_run c config set mode local
    assert_eq "set rc" 0 "$rc"
    assert_eq "key" local "$(jq -r '.["acme/shop"].mode' "$(ufile c)")"
    assert_eq "no mixed-case key" null "$(jq -r '.["Acme/Shop"]' "$(ufile c)")"
    jq -S '.["other/repo"]' "$(ufile c)" >"$scratch/after"
    cmp -s "$scratch/before" "$scratch/after" || { echo "FAIL: $case_desc — other repo changed by set"; failures=$((failures + 1)); }
    user_run c config unset mode
    assert_eq "unset rc" 0 "$rc"
    jq -S '.["other/repo"]' "$(ufile c)" >"$scratch/after"
    cmp -s "$scratch/before" "$scratch/after" || { echo "FAIL: $case_desc — other repo changed by unset"; failures=$((failures + 1)); }
}

t_config_unset_of_the_last_key_leaves_valid_json() {
    gate_setup '{"mode":"github"}'
    acme_shop
    user_run d config set mode local
    user_run d config unset mode
    assert_eq "unset rc" 0 "$rc"
    jq empty "$(ufile d)" || { echo "FAIL: $case_desc — not valid JSON"; failures=$((failures + 1)); }
    assert_eq "no object" false "$(jq 'has("acme/shop")' "$(ufile d)")"
}

t_config_works_when_a_repository_setting_is_invalid() {
    gate_setup '{"mode":"bogus"}'
    user_run e config set mode github
    assert_eq "set rc" 0 "$rc"
    user_run e config unset mode
    assert_eq "unset rc" 0 "$rc"
}

t_config_refuses_without_home_or_xdg() {
    gate_setup '{"mode":"github"}'
    out=$(cd "$work" && env -u XDG_CONFIG_HOME -u HOME PATH="$gate_path" bash "$gate_bin" config set mode local 2>"$scratch/err") && rc=0 || rc=$?
    err=$(<"$scratch/err")
    assert_eq "set rc" 2 "$rc"
    assert_contains "XDG" XDG_CONFIG_HOME "$err"
    assert_contains "HOME" HOME "$err"
    out=$(cd "$work" && env -u XDG_CONFIG_HOME -u HOME PATH="$gate_path" bash "$gate_bin" config get mode 2>/dev/null) && rc=0 || rc=$?
    assert_eq "get rc" 1 "$rc"
}

t_config_names_an_invalid_user_file() {
    gate_setup '{"mode":"github"}'
    mkdir -p "$(dirname "$(ufile f)")"
    echo '{not json' >"$(ufile f)"
    cp "$(ufile f)" "$scratch/f.orig"
    local args
    for args in "show" "get mode" "set mode local" "unset mode"; do
        # shellcheck disable=SC2086
        user_run f config $args
        assert_eq "$args rc" 2 "$rc"
        assert_contains "$args path" "$(ufile f)" "$err"
        assert_contains "$args msg" "invalid JSON" "$err"
        cmp -s "$scratch/f.orig" "$(ufile f)" || { echo "FAIL: $case_desc — $args changed the file"; failures=$((failures + 1)); }
    done
    rm -f "$(ufile f)"
    user_run f config set mode local
    assert_eq "set after rm rc" 0 "$rc"
}

t_config_refuses_a_user_file_of_the_wrong_shape() {
    gate_setup '{"mode":"github"}'
    acme_shop
    mkdir -p "$(dirname "$(ufile g)")"
    local content args
    for content in '[]' '"x"' '{"acme/shop":"local"}'; do
        printf '%s\n' "$content" >"$(ufile g)"
        cp "$(ufile g)" "$scratch/g.orig"
        for args in "get mode" "show" "set mode local" "unset mode"; do
            # shellcheck disable=SC2086
            user_run g config $args
            assert_eq "$content $args rc" 2 "$rc"
            assert_contains "$content $args msg" "expected an object" "$err"
            cmp -s "$scratch/g.orig" "$(ufile g)" || { echo "FAIL: $case_desc — $content $args changed the file"; failures=$((failures + 1)); }
        done
    done
    echo '{"other/repo":"x"}' >"$(ufile g)"
    user_run g config set mode local
    assert_eq "other entry rc" 0 "$rc"
}

t_config_unset_repairs_a_bad_value() {
    gate_setup '{"mode":"github"}'
    acme_shop
    mkdir -p "$(dirname "$(ufile h)")"
    local bad
    for bad in '""' '123' 'null'; do
        printf '{"acme/shop":{"mode":%s}}\n' "$bad" >"$(ufile h)"
        user_run h config get mode
        assert_eq "$bad get rc" 2 "$rc"
        assert_contains "$bad get msg" "mode must be a non-empty string" "$err"
        user_run h config unset mode
        assert_eq "$bad unset rc" 0 "$rc"
        user_run h config get mode
        assert_eq "$bad get after unset rc" 1 "$rc"
        printf '{"acme/shop":{"mode":%s}}\n' "$bad" >"$(ufile h)"
        user_run h config set mode github
        assert_eq "$bad set rc" 0 "$rc"
        user_run h config get mode
        assert_eq "$bad get after set" github "$out"
    done
    echo '{"acme/shop":{"mode":"bogus"}}' >"$(ufile h)"
    user_run h config get mode
    assert_eq "bogus rc" 0 "$rc"
    assert_eq "bogus" bogus "$out"
}

t_sourcing_the_library_keeps_the_callers_umask() {
    gate_setup '{"mode":"github"}'
    local got
    got=$(
        cd "$work"
        export XDG_CONFIG_HOME=$scratch/xdg-i
        umask 022
        # shellcheck source=../lib/env.sh
        source "$plugin_root/lib/env.sh"
        # shellcheck source=../lib/gate-user.sh
        source "$plugin_root/lib/gate-user.sh"
        gate_user_set mode local
        umask
        stat -c %a "$XDG_CONFIG_HOME/codeo/gate.json"
    )
    assert_eq "umask and file mode" $'0022\n600' "$got"
}

t_config_values_are_data_not_shell() {
    gate_setup '{"mode":"github"}'
    local v='h"$(touch pwned)'
    user_run j config set macHost "$v"
    assert_eq "set rc" 0 "$rc"
    user_run j config get macHost
    assert_eq "get" "$v" "$out"
    [[ ! -e $work/pwned && ! -e pwned ]] || { echo "FAIL: $case_desc — the value was executed"; failures=$((failures + 1)); }
}

cases=(
    t_config_set_show_unset_round_trip
    t_config_set_refuses_bad_values_and_unknown_keys
    t_config_key_is_lowercase_and_other_repositories_are_untouched
    t_config_unset_of_the_last_key_leaves_valid_json
    t_config_works_when_a_repository_setting_is_invalid
    t_config_refuses_without_home_or_xdg
    t_config_names_an_invalid_user_file
    t_config_refuses_a_user_file_of_the_wrong_shape
    t_config_unset_repairs_a_bad_value
    t_sourcing_the_library_keeps_the_callers_umask
    t_config_values_are_data_not_shell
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
