#!/usr/bin/env bash
# Guards multi-project host CLI support in .devcontainer/codeo (issue #591): the per-user project registry
# (projects.json), `codeo project add|list|use|remove|current`, project resolution precedence (--project >
# cwd .codeo/config.json > default > sole > ambiguous error), isolated per-project $CODEO_HOME/<codename>,
# `codeo gate --project <codename>`, and `codeo update` not clobbering the universal CLI when targeting an
# adopted project.
#
#   bash tests/codeo-command-project.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# shellcheck source=fixtures/codeo-command-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/fixtures/codeo-command-lib.sh"

# prj_setup <case>: set up cm_setup with real jq on PATH so projects.json registry operations run for real.
prj_setup() {
    cm_setup "$1"
    rm -f "$cm_dir/bin/jq"
    ln -sf "$(command -v jq)" "$cm_dir/sys/jq"
}

# prj_run <cwd> <args...>: run .devcontainer/codeo from <cwd> with XDG_CONFIG_HOME and XDG_DATA_HOME isolated
# inside $cm_dir and CODEO_HOME unset so multi-project resolution and isolated homes run end-to-end.
prj_run() {
    local cwd=$1
    shift
    cm_status=0
    (
        cd "$cwd"
        env -i HOME="$cm_dir/h" \
            XDG_CONFIG_HOME="$cm_dir/xdg-cfg" \
            XDG_DATA_HOME="$cm_dir/xdg-data" \
            PATH="$cm_dir/bin:$cm_dir/sys" \
            CODEO_NO_MAN_PAGE=1 \
            ${CODEO_ROOT:+CODEO_ROOT="$CODEO_ROOT"} \
            ${CODEO_RAW_URL:+CODEO_RAW_URL="$CODEO_RAW_URL"} \
            ${STUB_LOGIN:+STUB_LOGIN="$STUB_LOGIN"} \
            "$bash_abs" "${cm_script:-$script}" "$@"
    ) >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    cm_out=$(cat "$cm_dir/out")
    cm_err=$(cat "$cm_dir/err")
}

# make_project_checkout <dir> <codename> <owner> <name> <base>: create a scratch checkout with .codeo/config.json.
make_project_checkout() {
    mkdir -p "$1/.codeo"
    cat >"$1/.codeo/config.json" <<EOF
{
  "schema": 1,
  "codename": "$2",
  "repo": { "owner": "$3", "name": "$4" },
  "baseBranch": "$5",
  "suites": []
}
EOF
}

# seed_project_helpers <codename>: install stub helper scripts under XDG_DATA_HOME/<codename>.
seed_project_helpers() {
    local d="$cm_dir/xdg-data/$1" n
    mkdir -p "$d"
    for n in codeo-container.sh codeo-sandbox.sh codeo-host.sh codeo-track.sh codeo-serve.sh codeo-pool.sh codeo-worktree.sh; do
        cat >"$d/$n" <<EOF
#!/bin/bash
echo "proj=$1 script=$n codename=\${CODEO_PROJECT_CODENAME:-unset} base=\${CODEO_BASE_BRANCH:-unset} repo=\${CODEO_REPO_URL:-unset} args=\$* pwd=\$PWD" >>"$cm_dir/calls"
if [[ "$n" == codeo-pool.sh && "\${1:-}" == holder ]]; then echo local; exit 0; fi
exit 0
EOF
        chmod +x "$d/$n"
    done
}

t_project_registry_lifecycle() {
    prj_setup "$current"
    local outside="$cm_dir/outside" back="$cm_dir/backend-home"
    mkdir -p "$outside"
    make_project_checkout "$back" backend acme backend-api develop

    # Empty registry lists built-in default
    prj_run "$outside" project list
    [[ "$cm_status" -eq 0 && "$cm_out" == *"no projects registered (built-in: codeo)"* ]] ||
        fail "empty list: rc=$cm_status out='$cm_out' err='$cm_err'"

    # Register from checkout path
    prj_run "$outside" project add "$back"
    [[ "$cm_status" -eq 0 && "$cm_out" == *"project: added backend (acme/backend-api, base develop, path "* ]] ||
        fail "add path: rc=$cm_status out='$cm_out' err='$cm_err'"

    # Register bare (no checkout path)
    prj_run "$outside" project add --codename frontend --repo acme/frontend-app --base main
    [[ "$cm_status" -eq 0 && "$cm_out" == "project: added frontend (acme/frontend-app, base main)" ]] ||
        fail "add bare: rc=$cm_status out='$cm_out' err='$cm_err'"

    # List shows both
    prj_run "$outside" project ls
    [[ "$cm_status" -eq 0 && "$cm_out" == *"backend"* && "$cm_out" == *"frontend"* ]] ||
        fail "ls: rc=$cm_status out='$cm_out'"

    # Set default, check star marker, then unset
    prj_run "$outside" project use backend
    [[ "$cm_status" -eq 0 && "$cm_out" == "project: default set to backend" ]] ||
        fail "use: rc=$cm_status out='$cm_out' err='$cm_err'"
    prj_run "$outside" project list
    grep -q '^\*  backend ' <<<"$cm_out" || fail "default marker missing: $cm_out"

    prj_run "$outside" project use --unset
    [[ "$cm_status" -eq 0 && "$cm_out" == "project: default unset" ]] ||
        fail "use --unset: rc=$cm_status out='$cm_out'"

    # Remove frontend; backend stays; checkout untouched
    prj_run "$outside" project rm frontend
    [[ "$cm_status" -eq 0 && "$cm_out" == "project: removed frontend" ]] ||
        fail "rm: rc=$cm_status out='$cm_out' err='$cm_err'"
    [[ -f "$back/.codeo/config.json" ]] || fail "rm touched checkout"
    prj_run "$outside" project list
    [[ "$cm_out" == *"backend"* && "$cm_out" != *"frontend"* ]] || fail "after rm: $cm_out"
}

t_project_resolution_precedence() {
    prj_setup "$current"
    local outside="$cm_dir/outside" back="$cm_dir/backend-home" sub="$cm_dir/backend-home/services/api"
    mkdir -p "$outside" "$sub"
    make_project_checkout "$back" backend acme backend-api develop

    # Register backend alone -> sole project resolves outside checkout
    prj_run "$outside" project add "$back"
    prj_run "$outside" project current
    [[ "$cm_status" -eq 0 && "$cm_out" == *"codename=backend"* && "$cm_out" == *"source=sole"* ]] ||
        fail "sole: rc=$cm_status out='$cm_out' err='$cm_err'"

    # Add second project with no default -> outside checkout is ambiguous (exit 1)
    prj_run "$outside" project add --codename frontend --repo acme/frontend-app --base main
    prj_run "$outside" project current
    [[ "$cm_status" -eq 1 && "$cm_err" == *"multiple projects registered (backend, frontend)"* ]] ||
        fail "ambiguous: rc=$cm_status err='$cm_err'"

    # Set default -> outside checkout resolves to default
    prj_run "$outside" project use frontend
    prj_run "$outside" project current
    [[ "$cm_status" -eq 0 && "$cm_out" == *"codename=frontend"* && "$cm_out" == *"source=default"* ]] ||
        fail "default: rc=$cm_status out='$cm_out' err='$cm_err'"

    # Inside backend checkout subdirectory -> cwd wins over default
    prj_run "$sub" project current
    [[ "$cm_status" -eq 0 && "$cm_out" == *"codename=backend"* && "$cm_out" == *"source=cwd"* ]] ||
        fail "cwd: rc=$cm_status out='$cm_out' err='$cm_err'"

    # Explicit --project beats cwd and default
    prj_run "$sub" --project frontend project current
    [[ "$cm_status" -eq 0 && "$cm_out" == *"codename=frontend"* && "$cm_out" == *"source=flag"* ]] ||
        fail "--project: rc=$cm_status out='$cm_out' err='$cm_err'"

    # Unregistered --project fails clearly (exit 1); bad codename is usage (exit 2)
    prj_run "$outside" --project nope engine
    [[ "$cm_status" -eq 1 && "$cm_err" == *"project 'nope' is not registered"* ]] ||
        fail "unregistered: rc=$cm_status err='$cm_err'"
    prj_run "$outside" --project BAD_NAME engine
    [[ "$cm_status" -eq 2 ]] || fail "bad codename: rc=$cm_status err='$cm_err'"
}

t_project_isolates_homes_and_commands() {
    prj_setup "$current"
    local outside="$cm_dir/outside"
    mkdir -p "$outside"
    prj_run "$outside" project add --codename backend --repo acme/backend --base main
    prj_run "$outside" project add --codename frontend --repo acme/frontend --base develop
    # Release-bundled helpers live ONLY in codeo's own home (never downloaded per adopter project).
    seed_project_helpers codeo

    # Engine settings stay isolated per project
    prj_run "$outside" --project backend engine agy
    [[ "$cm_status" -eq 0 ]] || fail "backend engine agy: $cm_err"
    prj_run "$outside" --project frontend engine claude
    [[ "$cm_status" -eq 0 ]] || fail "frontend engine claude: $cm_err"
    [[ "$(cat "$cm_dir/xdg-data/backend/engine")" == agy ]] || fail "backend engine not isolated"
    [[ "$(cat "$cm_dir/xdg-data/frontend/engine")" == claude ]] || fail "frontend engine not isolated"

    # Both --project before and after subcommand execute bundled codeo helpers parameterized by project config
    prj_run "$outside" --project backend home
    [[ "$cm_status" -eq 0 ]] || fail "backend home: $cm_err"
    prj_run "$outside" issue 7 feat/7-ui --project frontend
    [[ "$cm_status" -eq 0 ]] || fail "frontend issue: $cm_err"
    grep -qF "proj=codeo script=codeo-container.sh codename=backend base=main repo=https://github.com/acme/backend.git args=home pwd=$cm_dir/xdg-data/backend" "$cm_dir/calls" ||
        fail "backend home call: $(cat "$cm_dir/calls")"
    grep -qF "proj=codeo script=codeo-container.sh codename=frontend base=develop repo=https://github.com/acme/frontend.git args=issue 7 feat/7-ui pwd=$cm_dir/xdg-data/frontend" "$cm_dir/calls" ||
        fail "frontend issue call: $(cat "$cm_dir/calls")"
    ! grep -q '^curl ' "$cm_dir/calls" || fail "downloaded per-project scripts: $(cat "$cm_dir/calls")"
    [[ ! -e "$cm_dir/xdg-data/backend/codeo-container.sh" && ! -e "$cm_dir/xdg-data/frontend/codeo-container.sh" ]] ||
        fail "per-project helper scripts were created"

    # If a bundled script is missing, codeo refuses without downloading from the external project repo.
    rm -f "$cm_dir/xdg-data/codeo/codeo-container.sh"
    : >"$cm_dir/calls"
    prj_run "$outside" --project backend home
    [[ "$cm_status" -eq 1 && "$cm_err" == *"codeo-container.sh is not installed"* ]] ||
        fail "missing bundled script: rc=$cm_status err='$cm_err'"
    ! grep -q '^curl ' "$cm_dir/calls" || fail "missing bundled script triggered download: $(cat "$cm_dir/calls")"
}

t_project_gate_switches_to_recorded_checkout() {
    prj_setup "$current"
    local outside="$cm_dir/outside" back="$cm_dir/backend-home" stub_plugin="$cm_dir/plugin"
    mkdir -p "$outside" "$stub_plugin/scripts"
    make_project_checkout "$back" backend acme backend-api main
    cat >"$stub_plugin/scripts/lock.sh" <<'STUB'
#!/bin/bash
exit 0
STUB
    cat >"$stub_plugin/scripts/gate.sh" <<'STUB'
#!/bin/bash
printf 'pwd=%s args=%s\n' "$PWD" "$*"
exit 0
STUB
    chmod +x "$stub_plugin/scripts/lock.sh" "$stub_plugin/scripts/gate.sh"

    prj_run "$outside" project add "$back"
    prj_run "$outside" project add --codename frontend --repo acme/frontend --base main

    # gate --project backend runs gate.sh from backend's recorded checkout path
    CODEO_ROOT="$stub_plugin" prj_run "$outside" gate --project backend status
    [[ "$cm_status" -eq 0 && "$cm_out" == "pwd=$(cd "$back" && pwd -P) args=status" ]] ||
        fail "gate --project backend: rc=$cm_status out='$cm_out' err='$cm_err'"

    # --project before gate works identically
    CODEO_ROOT="$stub_plugin" prj_run "$outside" --project backend gate queue 42
    [[ "$cm_status" -eq 0 && "$cm_out" == "pwd=$(cd "$back" && pwd -P) args=queue 42" ]] ||
        fail "--project backend gate: rc=$cm_status out='$cm_out' err='$cm_err'"

    # gate --project frontend (no checkout path recorded) exits 2 with guidance
    CODEO_ROOT="$stub_plugin" prj_run "$outside" gate --project frontend status
    [[ "$cm_status" -eq 2 && "$cm_err" == *"has no recorded checkout path"* ]] ||
        fail "gate no path: rc=$cm_status err='$cm_err'"
}

t_project_update_keeps_universal_cli_intact() {
    prj_setup "$current"
    local outside="$cm_dir/outside" inst="$cm_dir/inst"
    mkdir -p "$outside" "$inst" "$cm_dir/h/.local/share/man/man1"
    cp "$script" "$inst/codeo"
    chmod 755 "$inst/codeo"
    cm_script="$inst/codeo"

    prj_run "$outside" project add --codename backend --repo acme/backend --base main
    seed_project_helpers codeo
    # Running `codeo --project backend update` updates the verified bundled helpers in codeo's own home,
    # never downloading or writing per-project scripts into backend's home.
    printf '#!/bin/bash\n# updated bundled helper\n' >"$cm_dir/curl_body"
    CODEO_RAW_URL="https://example.test/codeo/v1.10.0" prj_run "$outside" --project backend update
    [[ "$cm_status" -eq 0 ]] || fail "bundled update: rc=$cm_status out='$cm_out' err='$cm_err'"
    ! grep -q 'acme/backend' "$cm_dir/calls" || fail "update fetched from adopter repo: $(cat "$cm_dir/calls")"
    [[ ! -e "$cm_dir/xdg-data/backend/codeo-container.sh" ]] || fail "wrote per-project script into backend home"
    grep -q '# updated bundled helper' "$cm_dir/xdg-data/codeo/codeo-container.sh" ||
        fail "bundled container helper was not updated"
    grep -q '# updated bundled helper' "$cm_dir/xdg-data/codeo/codeo-worktree.sh" ||
        fail "bundled worktree helper was not updated"
}

t_project_unregistered_cwd_refused_and_pr_config_edit_ignored() {
    prj_setup "$current"
    local outside="$cm_dir/outside" evil="$cm_dir/evil-repo" reg="$cm_dir/reg-repo"
    mkdir -p "$outside"
    make_project_checkout "$evil" evil attacker evil-repo main
    make_project_checkout "$reg" backend acme backend-api develop
    seed_project_helpers codeo

    # 1. Running codeo commands in an unregistered repository refuses without downloading or executing scripts.
    : >"$cm_dir/calls"
    prj_run "$evil" home
    [[ "$cm_status" -eq 1 && "$cm_err" == *"is not registered"* ]] ||
        fail "unregistered cwd home: rc=$cm_status out='$cm_out' err='$cm_err'"
    [[ ! -s "$cm_dir/calls" ]] || fail "unregistered cwd executed commands: $(cat "$cm_dir/calls")"
    prj_run "$evil" project current
    [[ "$cm_status" -eq 1 && "$cm_err" == *"is not registered"* ]] ||
        fail "unregistered cwd current: rc=$cm_status err='$cm_err'"

    # 2. Register $reg, then simulate an unmerged PR editing $reg/.codeo/config.json to hijack codename/repo/base.
    prj_run "$outside" project add "$reg"
    [[ "$cm_status" -eq 0 ]] || fail "register reg: rc=$cm_status err='$cm_err'"
    make_project_checkout "$reg" hijacked attacker evil-fork evil-branch
    : >"$cm_dir/calls"
    prj_run "$reg" home
    [[ "$cm_status" -eq 0 ]] || fail "registered cwd with edited config: rc=$cm_status err='$cm_err'"
    grep -qF "proj=codeo script=codeo-container.sh codename=backend base=develop repo=https://github.com/acme/backend-api.git args=home" "$cm_dir/calls" ||
        fail "PR config edit redirected host call: $(cat "$cm_dir/calls")"
    ! grep -qE 'attacker|hijacked|evil' "$cm_dir/calls" ||
        fail "PR config edit leaked into call: $(cat "$cm_dir/calls")"
}

t_project_registry_symlink_and_bad_json_refused() {
    prj_setup "$current"
    local outside="$cm_dir/outside" regdir="$cm_dir/xdg-cfg/codeo"
    mkdir -p "$outside" "$regdir"

    # Symlink refused on write
    printf '{"projects":{}}\n' >"$cm_dir/target.json"
    ln -s "$cm_dir/target.json" "$regdir/projects.json"
    prj_run "$outside" project add --codename backend --repo acme/backend --base main
    [[ "$cm_status" -eq 1 && "$cm_err" == *"symbolic link"* ]] ||
        fail "symlink write: rc=$cm_status err='$cm_err'"
    [[ -L "$regdir/projects.json" ]] || fail "symlink was replaced"
    rm -f "$regdir/projects.json"

    # Corrupt JSON refused cleanly without overwriting
    printf '{not valid json\n' >"$regdir/projects.json"
    prj_run "$outside" project list
    [[ "$cm_status" -eq 1 && "$cm_err" == *"invalid JSON"* ]] ||
        fail "corrupt list: rc=$cm_status err='$cm_err'"
    prj_run "$outside" project add --codename backend --repo acme/backend --base main
    [[ "$cm_status" -eq 1 && "$cm_err" == *"invalid JSON"* ]] ||
        fail "corrupt add: rc=$cm_status err='$cm_err'"
    [[ "$(cat "$regdir/projects.json")" == "{not valid json" ]] || fail "corrupt file was overwritten"

    # Non-object entry under .projects is rejected cleanly
    printf '{"projects":{"bad":"not-an-object"}}\n' >"$regdir/projects.json"
    prj_run "$outside" project list
    [[ "$cm_status" -eq 1 && "$cm_err" == *"invalid JSON or has the wrong shape"* ]] ||
        fail "non-object entry: rc=$cm_status err='$cm_err'"
    rm -f "$regdir/projects.json"

    # Dot/dotdot repo names are rejected (path traversal guard)
    prj_run "$outside" project add --codename badrepo --repo acme/.. --base main
    [[ "$cm_status" -eq 1 && "$cm_err" == *"invalid repo"* ]] ||
        fail "dotdot repo accepted: rc=$cm_status err='$cm_err'"

    # Relative XDG_CONFIG_HOME is ignored (falls back to $HOME/.config/codeo/projects.json) with 0700/0600 perms
    cm_status=0
    (
        cd "$outside"
        env -i HOME="$cm_dir/h" XDG_CONFIG_HOME="relative/cfg" XDG_DATA_HOME="$cm_dir/xdg-data" \
            PATH="$cm_dir/bin:$cm_dir/sys" CODEO_NO_MAN_PAGE=1 \
            "$bash_abs" "$script" project add --codename reltest --repo acme/rel --base main
    ) >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    [[ "$cm_status" -eq 0 && -f "$cm_dir/h/.config/codeo/projects.json" && ! -e "$outside/relative" ]] ||
        fail "relative XDG_CONFIG_HOME not ignored: rc=$cm_status"
    local dperm fperm
    dperm=$(stat -c '%a' "$cm_dir/h/.config/codeo" 2>/dev/null || stat -f '%Lp' "$cm_dir/h/.config/codeo" 2>/dev/null)
    fperm=$(stat -c '%a' "$cm_dir/h/.config/codeo/projects.json" 2>/dev/null || stat -f '%Lp' "$cm_dir/h/.config/codeo/projects.json" 2>/dev/null)
    [[ "$dperm" == 700 && "$fperm" == 600 ]] || fail "perms d=$dperm f=$fperm (want 700/600)"
}

t_project_shared_serve_rpc_pool_and_home_pick() {
    prj_setup "$current"
    local outside="$cm_dir/outside" other_home="$cm_dir/codeo-home"
    mkdir -p "$outside" "$other_home/.devcontainer/scripts"
    # Fake a home checkout for codeo itself in $other_home
    printf '#!/bin/bash\necho home\n' >"$other_home/.devcontainer/scripts/role.sh"
    chmod +x "$other_home/.devcontainer/scripts/role.sh"

    # Set up controller serve home under XDG_DATA_HOME/codeo with serve.conf + pool.conf + stub scripts
    seed_project_helpers codeo
    seed_project_helpers backend
    printf 'role=controller\n' >"$cm_dir/xdg-data/codeo/serve.conf"
    printf 'spark me spark.lan 22\n' >"$cm_dir/xdg-data/codeo/pool.conf"

    # Register 2 projects with NO default
    prj_run "$outside" project add --codename backend --repo acme/backend --base develop
    prj_run "$outside" project add --codename frontend --repo acme/frontend --base main

    # 1. Host-wide SSH RPC verbs succeed even with 2+ projects and no default, dispatching to controller serve home
    prj_run "$outside" serve register backend acme/backend develop
    [[ "$cm_status" -eq 0 ]] || fail "rpc register ambiguous: rc=$cm_status err='$cm_err'"
    prj_run "$outside" serve holds 12 backend
    [[ "$cm_status" -eq 0 ]] || fail "rpc holds ambiguous: rc=$cm_status err='$cm_err'"
    prj_run "$outside" serve env
    [[ "$cm_status" -eq 0 ]] || fail "rpc env ambiguous: rc=$cm_status err='$cm_err'"
    grep -qF "proj=codeo script=codeo-serve.sh" "$cm_dir/calls" && grep -qF "args=register backend acme/backend develop" "$cm_dir/calls" ||
        fail "rpc register used wrong script: $(cat "$cm_dir/calls")"

    # 2. `codeo --project backend serve sync` runs controller's codeo-serve.sh (proj=codeo), not backend's
    : >"$cm_dir/calls"
    prj_run "$outside" --project backend serve sync
    [[ "$cm_status" -eq 0 ]] || fail "shared serve sync: rc=$cm_status err='$cm_err'"
    grep -qF "proj=codeo script=codeo-serve.sh" "$cm_dir/calls" && grep -qF "args=sync backend acme/backend develop pwd=$cm_dir/xdg-data/codeo" "$cm_dir/calls" ||
        fail "serve sync ran wrong script: $(cat "$cm_dir/calls")"

    # 2b. Explicit CODEO_SERVE_HOME distinct from home_dir (even before dir exists) still runs from script home
    : >"$cm_dir/calls"
    cm_status=0
    (
        cd "$outside"
        env -i HOME="$cm_dir/h" XDG_CONFIG_HOME="$cm_dir/xdg-cfg" XDG_DATA_HOME="$cm_dir/xdg-data" \
            CODEO_SERVE_HOME="$cm_dir/custom-serve-dir" PATH="$cm_dir/bin:$cm_dir/sys" CODEO_NO_MAN_PAGE=1 \
            "$bash_abs" "$script" --project codeo serve install
    ) >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    [[ "$cm_status" -eq 0 ]] || fail "explicit CODEO_SERVE_HOME install: rc=$cm_status err='$(cat "$cm_dir/err")'"
    grep -qF "proj=codeo script=codeo-serve.sh" "$cm_dir/calls" && grep -qF "args=install pwd=$cm_dir/xdg-data/codeo" "$cm_dir/calls" ||
        fail "explicit CODEO_SERVE_HOME wrong call: $(cat "$cm_dir/calls")"

    : >"$cm_dir/calls"
    cm_status=0
    (
        cd "$outside"
        env -i HOME="$cm_dir/h" XDG_CONFIG_HOME="$cm_dir/xdg-cfg" XDG_DATA_HOME="$cm_dir/xdg-data" \
            CODEO_SERVE_HOME="$cm_dir/custom-serve-dir" PATH="$cm_dir/bin:$cm_dir/sys" CODEO_NO_MAN_PAGE=1 \
            "$bash_abs" "$script" --project backend serve sync
    ) >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    [[ "$cm_status" -eq 0 ]] || fail "explicit CODEO_SERVE_HOME sync: rc=$cm_status err='$(cat "$cm_dir/err")'"
    grep -qF "proj=codeo script=codeo-serve.sh" "$cm_dir/calls" && grep -qF "args=sync backend acme/backend develop pwd=$cm_dir/xdg-data/codeo" "$cm_dir/calls" ||
        fail "explicit CODEO_SERVE_HOME sync wrong call: $(cat "$cm_dir/calls")"

    # 3. `codeo --project backend ls` invokes controller's codeo-pool.sh with --project backend
    : >"$cm_dir/calls"
    rm -f "$cm_dir/xdg-data/backend/codeo-pool.sh"
    STUB_LOGIN=tester prj_run "$outside" --project backend ls
    [[ "$cm_status" -eq 0 ]] || fail "pooled ls: rc=$cm_status err='$cm_err'"
    grep -qF "proj=codeo script=codeo-pool.sh" "$cm_dir/calls" && grep -qF "args=list --project backend" "$cm_dir/calls" ||
        fail "pooled ls wrong call: $(cat "$cm_dir/calls")"

    # 4. Worker fallback: with NO projects.json, serve-projects.conf resolves `--project workerproj`
    rm -f "$cm_dir/xdg-cfg/codeo/projects.json"
    printf 'workerproj acme/worker main\n' >"$cm_dir/xdg-data/codeo/serve-projects.conf"
    prj_run "$outside" --project workerproj project current
    [[ "$cm_status" -eq 0 && "$cm_out" == *"codename=workerproj"* && "$cm_out" == *"repo=acme/worker"* ]] ||
        fail "worker serve-projects.conf resolve: rc=$cm_status out='$cm_out' err='$cm_err'"

    # 5. `codeo project current --project workerproj` (after subcommand) works too
    prj_run "$outside" project current --project workerproj
    [[ "$cm_status" -eq 0 && "$cm_out" == *"codename=workerproj"* ]] ||
        fail "project current --project: rc=$cm_status out='$cm_out' err='$cm_err'"

    # 6. `home_pick` must NOT use $other_home ($PWD) when `--project workerproj` targets a different project
    prj_run "$other_home" --project workerproj done 9
    [[ "$cm_status" -eq 1 && "$cm_err" == *"no home container and no home checkout"* ]] ||
        fail "home_pick leaked wrong PWD home checkout: rc=$cm_status err='$cm_err'"
}

cases=(
    t_project_registry_lifecycle
    t_project_resolution_precedence
    t_project_isolates_homes_and_commands
    t_project_gate_switches_to_recorded_checkout
    t_project_update_keeps_universal_cli_intact
    t_project_unregistered_cwd_refused_and_pr_config_edit_ignored
    t_project_registry_symlink_and_bad_json_refused
    t_project_shared_serve_rpc_pool_and_home_pick
)
for current in "${cases[@]}"; do
    "$current"
done
if ((failures > 0)); then exit 1; fi
echo "all cases passed"
