#!/usr/bin/env bash
# Exercises the per-user settings layer (lib/gate-user.sh) and `gate.sh config`: the file's path and key, the
# validation, corrupt files, the umask, and values that are data. Uses scratch repositories and stubs; makes no
# network call.
#
#   gate-user.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
# shellcheck disable=SC2154  # out, err, rc, work and stubs are set by fixtures/gate-lib.sh
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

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
    assert_contains "colour msg" "per-user: mode, macHost, macMode, linuxHost, linuxMode, prReview, appKeyFile" "$err"
    user_run b config set linuxMode maybe
    assert_eq "linuxMode rc" 2 "$rc"
    user_run b config set linuxHost -oProxyCommand=x
    assert_eq "linuxHost rc" 2 "$rc"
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

t_a_relative_xdg_config_home_is_ignored() {
    gate_setup '{"mode":"github"}'
    local x home=$scratch/home
    for x in rel "" ./x; do
        rm -rf "$home" "$work/rel" "$work/x"
        HOME=$home XDG_CONFIG_HOME=$x gate_run config set mode local
        assert_eq "set rc for '$x'" 0 "$rc"
        assert_eq "nothing created in the checkout for '$x'" absent "$([[ -e $work/rel || -e $work/x ]] && echo present || echo absent)"
        assert_eq "home file written for '$x'" present "$([[ -f $home/.config/codeo/gate.json ]] && echo present || echo absent)"
        HOME=$home XDG_CONFIG_HOME=$x gate_run config get mode
        assert_eq "get for '$x'" local "$out"
    done
    out=$(cd "$work" && env -u HOME XDG_CONFIG_HOME=rel PATH="$gate_path" bash "$gate_bin" config set mode local 2>"$scratch/err") && rc=0 || rc=$?
    err=$(<"$scratch/err")
    assert_eq "no HOME rc" 2 "$rc"
    assert_contains "both unset" "XDG_CONFIG_HOME and HOME are both unset" "$err"
    assert_eq "no rel without HOME" absent "$([[ -e $work/rel ]] && echo present || echo absent)"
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
    assert_eq "bogus rc" 2 "$rc"
    assert_contains "bogus names the file" "user settings $(ufile h):" "$err"
    assert_contains "bogus msg" 'gate.mode must be "github" or "local", not "bogus"' "$err"
    user_run h config unset mode
    assert_eq "bogus unset rc" 0 "$rc"
    jq -e . "$(ufile h)" >/dev/null || { echo "FAIL: $case_desc — not valid JSON after unset"; failures=$((failures + 1)); }
    echo '{"acme/shop":{"mode":"bogus"}}' >"$(ufile h)"
    user_run h config set mode local
    assert_eq "bogus set rc" 0 "$rc"
    jq -e . "$(ufile h)" >/dev/null || { echo "FAIL: $case_desc — not valid JSON after set"; failures=$((failures + 1)); }
    user_run h config get mode
    assert_eq "bogus set get" local "$out"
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
        ls -ld "$XDG_CONFIG_HOME/codeo/gate.json" | awk '{print substr($1, 1, 10)}'
    )
    assert_eq "umask and file mode" $'0022\n-rw-------' "$got"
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

t_no_user_file_changes_nothing() {
    gate_setup '{"mode":"local","macHost":"studio","macMode":"advisory"}'
    user_run n settings
    assert_eq "rc" 0 "$rc"
    assert_eq "settings" $'mode=local\nmacHost=studio\nmacMode=advisory\nlinuxHost=\nlinuxMode=off\nprReview=off\nlabel=ready-to-merge' "$out"
    gate_setup
    user_run n settings
    assert_eq "defaults" $'mode=github\nmacHost=\nmacMode=off\nlinuxHost=\nlinuxMode=off\nprReview=off\nlabel=ready-to-merge' "$out"
}

t_user_layer_beats_the_repository_per_key() {
    gate_setup '{"mode":"github","macMode":"off","linuxMode":"off","prReview":"off","queueLabel":"shipit"}'
    user_run o config set mode local
    user_run o config set macHost studio
    user_run o config set macMode advisory
    user_run o config set linuxHost pool
    user_run o config set linuxMode required
    user_run o config set prReview advisory
    user_run o settings
    assert_eq "rc" 0 "$rc"
    assert_eq "settings" $'mode=local\nmacHost=studio\nmacMode=advisory\nlinuxHost=pool\nlinuxMode=required\nprReview=advisory\nlabel=shipit' "$out"
}

t_switching_back_restores_the_repository_default() {
    gate_setup '{"mode":"local"}'
    user_run p config set mode github
    user_run p run 7
    assert_eq "run rc" 2 "$rc"
    assert_contains "run msg" 'gate.mode is "github"' "$err"
    user_run p watch --once
    assert_eq "watch rc" 2 "$rc"
    assert_contains "watch msg" 'gate.mode is "github"' "$err"
    user_run p config unset mode
    user_run p settings
    assert_contains "repo mode again" "mode=local" "$out"
}

t_the_environment_still_beats_the_user_macHost() {
    gate_setup '{"mode":"local"}'
    user_run q config set macHost user-mac
    CODEO_GATE_MAC_HOST=env-mac user_run q settings
    assert_contains "env wins" "macHost=env-mac" "$out"
    CODEO_GATE_MAC_HOST=env-mac user_run q settings --sources
    assert_contains "env source" "macHost=env-mac (env)" "$out"
}

t_sources_flag_names_where_each_value_came_from() {
    gate_setup '{"mode":"github","macHost":"studio","queueLabel":"shipit"}'
    user_run r config set mode local
    user_run r settings --sources
    assert_eq "rc" 0 "$rc"
    assert_eq "sources" $'mode=local (user)\nmacHost=studio (repo)\nmacMode=required (default)\nlinuxHost= (default)\nlinuxMode=off (default)\nprReview=off (default)\nlabel=shipit (repo)' "$out"
    gate_setup '{"mode":"local"}'
    user_run r2 settings --sources
    assert_eq "defaults" $'mode=local (repo)\nmacHost= (default)\nmacMode=off (default)\nlinuxHost= (default)\nlinuxMode=off (default)\nprReview=off (default)\nlabel=ready-to-merge (default)' "$out"
}

t_settings_refuses_other_arguments() {
    gate_setup '{"mode":"local"}'
    user_run s settings --bogus
    assert_eq "rc" 2 "$rc"
    assert_contains "msg" "settings takes only --sources" "$err"
}

t_status_shows_the_source_beside_each_value() {
    gate_setup '{"mode":"github"}'
    gh_queue
    user_run t config set mode local
    user_run t status
    assert_eq "rc" 0 "$rc"
    assert_contains "mode" "codeo gate: mode=local (user)" "$out"
    assert_contains "label" "codeo gate: label=ready-to-merge (default)" "$out"
}

t_a_user_local_checkout_can_merge_where_the_repository_says_github() {
    gate_setup '{"mode":"github"}'
    gh_queue
    user_run u config set mode local
    user_run u next
    assert_eq "rc" 0 "$rc"
    assert_lacks "no refusal" "gate.mode is" "$err"
}

t_two_users_coexist_on_one_repository() {
    gate_setup '{"mode":"github"}'
    gate_pr 7
    git -C "$work" add -A >/dev/null 2>&1 || true
    git -C "$work" commit -qm cfg >/dev/null 2>&1 || true
    cp -R "$work/.codeo" "$scratch/codeo.before"
    user_run alice config set mode local
    user_run alice config set macHost studio
    user_run bob config set mode github
    user_run alice settings
    assert_contains "alice mode" "mode=local" "$out"
    assert_contains "alice host" "macHost=studio" "$out"
    user_run bob settings
    assert_contains "bob mode" "mode=github" "$out"
    user_run bob run 7
    assert_eq "bob rc" 2 "$rc"
    assert_contains "bob msg" 'gate.mode is "github"' "$err"
    user_run alice run 7 --dry-run
    assert_lacks "alice not refused" "gate.mode is" "$err"
    [[ $rc -ne 2 ]] || { echo "FAIL: $case_desc — alice dry-run exited 2 ($err)"; failures=$((failures + 1)); }
    assert_eq "tree clean" "" "$(git -C "$work" status --porcelain)"
    diff -r "$scratch/codeo.before" "$work/.codeo" >/dev/null || { echo "FAIL: $case_desc — .codeo changed"; failures=$((failures + 1)); }
    rm -rf "$scratch/codeo.before"
}

t_an_invalid_user_file_stops_every_gate_command() {
    gate_setup '{"mode":"local"}'
    mkdir -p "$(dirname "$(ufile v)")"
    echo '{not json' >"$(ufile v)"
    local c
    for c in settings status next; do
        user_run v "$c"
        assert_eq "$c rc" 2 "$rc"
        assert_contains "$c path" "$(ufile v)" "$err"
    done
    rm -f "$(ufile v)"
    user_run v settings
    assert_eq "after rm rc" 0 "$rc"
}

t_settings_resolve_from_a_subdirectory_and_a_worktree() {
    gate_setup '{"mode":"github"}'
    git -C "$work" add -A >/dev/null 2>&1 || true
    git -C "$work" commit -qm cfg >/dev/null 2>&1 || true
    user_run w config set mode local
    out=$(cd "$work/.codeo" && XDG_CONFIG_HOME=$scratch/xdg-w PATH="$gate_path" bash "$gate_bin" settings 2>&1) || true
    assert_contains "subdirectory" "mode=local" "$out"
    git -C "$work" worktree add -q "$scratch/wt" -b wtb >/dev/null 2>&1
    out=$(cd "$scratch/wt" && XDG_CONFIG_HOME=$scratch/xdg-w PATH="$gate_path" bash "$gate_bin" settings 2>&1) || true
    assert_contains "worktree" "mode=local" "$out"
    git -C "$work" worktree remove --force "$scratch/wt" >/dev/null 2>&1 || true
}

t_an_invalid_user_value_is_reported_like_a_repository_one() {
    gate_setup '{"mode":"local"}'
    mkdir -p "$(dirname "$(ufile x)")"
    echo '{"o/r":{"mode":"bogus"}}' >"$(ufile x)"
    user_run x settings
    assert_eq "rc" 2 "$rc"
    assert_contains "names the file" "user settings $(ufile x):" "$err"
    assert_contains "msg" 'gate.mode must be "github" or "local", not "bogus"' "$err"
    user_run x config unset mode
    assert_eq "unset rc" 0 "$rc"
    user_run x settings
    assert_eq "settings rc" 0 "$rc"
}

t_every_per_user_key_is_checked_on_read_and_names_the_file() {
    gate_setup '{"mode":"local"}'
    mkdir -p "$(dirname "$(ufile k)")"
    local pair key bad good c
    for pair in 'macMode|maybe|off' 'prReview|x|advisory' 'macHost|-oProxyCommand=x|studio' 'mode|remote|local'; do
        IFS='|' read -r key bad good <<<"$pair"
        jq -n --arg k "$key" --arg v "$bad" '{"o/r": {($k): $v}}' >"$(ufile k)"
        for c in "config get $key" "config show" "settings"; do
            # shellcheck disable=SC2086
            user_run k $c
            assert_eq "$key $c rc" 2 "$rc"
            assert_contains "$key $c names the file" "user settings $(ufile k):" "$err"
        done
        user_run k config set "$key" "$good"
        assert_eq "$key repair rc" 0 "$rc"
        user_run k config get "$key"
        assert_eq "$key repaired" "$good" "$out"
    done
}

t_config_set_refuses_a_symlinked_user_file() {
    gate_setup '{"mode":"local"}'
    local target=$scratch/target.json link before sum
    link=$(ufile l)
    mkdir -p "$(dirname "$link")"
    echo '{"o/r":{"mode":"github"}}' >"$target"
    ln -s "$target" "$link"
    before=$(readlink "$link")
    sum=$(cksum <"$target")
    user_run l config set mode local
    assert_eq "rc" 2 "$rc"
    assert_contains "link path" "$link" "$err"
    assert_contains "reason" "is a symbolic link" "$err"
    assert_contains "target path" "$target" "$err"
    assert_eq "still a link" yes "$([[ -L $link ]] && echo yes || echo no)"
    assert_eq "link unchanged" "$before" "$(readlink "$link")"
    assert_eq "target unchanged" "$sum" "$(cksum <"$target")"
}

t_config_unset_refuses_a_symlinked_user_file() {
    gate_setup '{"mode":"local"}'
    local target=$scratch/target.json link before sum
    link=$(ufile m)
    mkdir -p "$(dirname "$link")"
    echo '{"o/r":{"mode":"github"}}' >"$target"
    ln -s "$target" "$link"
    before=$(readlink "$link")
    sum=$(cksum <"$target")
    user_run m config unset mode
    assert_eq "rc" 2 "$rc"
    assert_contains "link path" "$link" "$err"
    assert_contains "reason" "is a symbolic link" "$err"
    assert_contains "target path" "$target" "$err"
    assert_eq "still a link" yes "$([[ -L $link ]] && echo yes || echo no)"
    assert_eq "link unchanged" "$before" "$(readlink "$link")"
    assert_eq "target unchanged" "$sum" "$(cksum <"$target")"
}

t_a_dangling_symlink_is_refused_not_ignored() {
    gate_setup '{"mode":"local"}'
    local target=$scratch/missing.json link
    link=$(ufile dangling)
    mkdir -p "$(dirname "$link")"
    ln -s "$target" "$link"
    user_run dangling config unset mode
    assert_eq "unset rc" 2 "$rc"
    assert_contains "unset reason" "is a symbolic link" "$err"
    user_run dangling config set mode local
    assert_eq "set rc" 2 "$rc"
    assert_contains "set reason" "is a symbolic link" "$err"
    assert_eq "no target created" absent "$([[ -e $target ]] && echo present || echo absent)"
    assert_eq "still a link" yes "$([[ -L $link ]] && echo yes || echo no)"
}

t_reads_follow_a_symlinked_user_file() {
    gate_setup '{"mode":"local"}'
    local target=$scratch/target.json link
    link=$(ufile reader)
    mkdir -p "$(dirname "$link")"
    echo '{"o/r":{"mode":"github"}}' >"$target"
    ln -s "$target" "$link"
    user_run reader config get mode
    assert_eq "get rc" 0 "$rc"
    assert_eq "get" github "$out"
    user_run reader config show
    assert_eq "show rc" 0 "$rc"
    assert_contains "show" "mode=github" "$out"
}

t_the_refusal_names_the_switch() {
    gate_setup '{"mode":"github"}'
    user_run y run 7
    assert_eq "rc" 2 "$rc"
    assert_contains "prefix" 'gate.mode is "github"; set it to "local"' "$err"
    assert_contains "hint" "codeo gate config set mode local" "$err"
}

t_gate_layer_leaves_no_temp_files() {
    gate_setup '{"mode":"local"}'
    local tdir=$scratch/tmpdir
    rm -rf "$tdir"
    mkdir -p "$tdir" "$(dirname "$(ufile z)")"
    echo '{not json' >"$(ufile z)"
    TMPDIR=$tdir user_run z settings
    assert_eq "corrupt rc" 2 "$rc"
    assert_eq "corrupt leaves TMPDIR empty" "" "$(ls -A "$tdir")"
    echo '{"o/r":{"mode":"local"}}' >"$(ufile z)"
    TMPDIR=$tdir user_run z settings
    assert_eq "valid rc" 0 "$rc"
    assert_eq "valid leaves TMPDIR empty" "" "$(ls -A "$tdir")"
}

t_config_unset_rejects_unknown_key() {
    gate_setup '{"mode":"github"}'
    user_run unk config unset colour
    assert_eq "unset colour rc" 2 "$rc"
    assert_contains "unset colour msg" "colour is not a per-user setting" "$err"
}

t_null_false_and_empty_user_file_report_expected_object() {
    gate_setup '{"mode":"github"}'
    local f content
    f=$(ufile nf)
    mkdir -p "$(dirname "$f")"
    for content in 'null' 'false' ''; do
        printf '%s' "$content" >"$f"
        user_run nf config get mode
        assert_eq "[$content] rc" 2 "$rc"
        assert_contains "[$content] msg" "expected an object" "$err"
    done
}

t_config_app_key_file_validation_and_round_trip() {
    gate_setup '{"mode":"github"}'
    user_run ak config set appKeyFile relative/key.pem
    assert_eq "relative rc" 2 "$rc"
    assert_contains "relative msg" "must be an absolute path" "$err"
    user_run ak config set appKeyFile /tmp/../etc/key.pem
    assert_eq "dotdot rc" 2 "$rc"
    assert_contains "dotdot msg" 'must not contain ".." segments' "$err"
    user_run ak config set appKeyFile /home/gatekeeper/.config/codeo/app.pem
    assert_eq "valid set rc" 0 "$rc"
    user_run ak config get appKeyFile
    assert_eq "get rc" 0 "$rc"
    assert_eq "get val" /home/gatekeeper/.config/codeo/app.pem "$out"
    user_run ak config show
    assert_contains "show val" "appKeyFile=/home/gatekeeper/.config/codeo/app.pem" "$out"
    user_run ak settings
    assert_lacks "settings omits appKeyFile" "appKeyFile" "$out"
    assert_lacks "settings omits key path" "/home/gatekeeper/.config/codeo/app.pem" "$out"
    user_run ak config unset appKeyFile
    assert_eq "unset rc" 0 "$rc"
    user_run ak config get appKeyFile
    assert_eq "get after unset rc" 1 "$rc"
}

cases=(
    t_config_set_show_unset_round_trip
    t_config_app_key_file_validation_and_round_trip
    t_config_set_refuses_bad_values_and_unknown_keys
    t_config_key_is_lowercase_and_other_repositories_are_untouched
    t_config_unset_of_the_last_key_leaves_valid_json
    t_config_works_when_a_repository_setting_is_invalid
    t_config_refuses_without_home_or_xdg
    t_a_relative_xdg_config_home_is_ignored
    t_config_names_an_invalid_user_file
    t_config_refuses_a_user_file_of_the_wrong_shape
    t_config_unset_repairs_a_bad_value
    t_sourcing_the_library_keeps_the_callers_umask
    t_config_values_are_data_not_shell
    t_no_user_file_changes_nothing
    t_user_layer_beats_the_repository_per_key
    t_switching_back_restores_the_repository_default
    t_the_environment_still_beats_the_user_macHost
    t_sources_flag_names_where_each_value_came_from
    t_settings_refuses_other_arguments
    t_status_shows_the_source_beside_each_value
    t_a_user_local_checkout_can_merge_where_the_repository_says_github
    t_two_users_coexist_on_one_repository
    t_an_invalid_user_file_stops_every_gate_command
    t_settings_resolve_from_a_subdirectory_and_a_worktree
    t_an_invalid_user_value_is_reported_like_a_repository_one
    t_every_per_user_key_is_checked_on_read_and_names_the_file
    t_config_set_refuses_a_symlinked_user_file
    t_config_unset_refuses_a_symlinked_user_file
    t_config_unset_rejects_unknown_key
    t_null_false_and_empty_user_file_report_expected_object
    t_a_dangling_symlink_is_refused_not_ignored
    t_reads_follow_a_symlinked_user_file
    t_the_refusal_names_the_switch
    t_gate_layer_leaves_no_temp_files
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
