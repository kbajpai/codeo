#!/usr/bin/env bash
# Exercises scripts/codeo-init.sh and lib/prompt.sh in scratch clones with a stub gh: the prerequisites
# (repository exists, origin, gh login; never created), an unattended run for a project that is not
# codeo's, answers from prompts, flag answers that are not asked again, suites and the plugin pin, and a
# rerun that keeps the config. Makes no network call (--skip-install, an explicit --version).
#
#   init.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
init="$plugin_root/scripts/codeo-init.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/home"
unset CLAUDE_CONFIG_DIR
# Isolate from any caller host-mode selection (CODEO_HOST_MODE=agy or ANTIGRAVITY_*):
# an_unattended_run_adopts_another_project checks doctor's exact fail set in default claude mode.
scrub_host_mode_env() {
    unset CODEO_HOST_MODE CODEO_CROSS_ENGINE CODEO_AGY_PLUGINS_DIR
    local _v
    while IFS= read -r _v; do
        case $_v in
            ANTIGRAVITY_*) unset "$_v" ;;
        esac
    done < <(compgen -e 2>/dev/null || true)
}
scrub_host_mode_env
mkdir -p "$HOME" "$work/bin"
export GH_LOG="$work/gh.log"

# gh stub: auth status and api succeed unless GH_MODE says otherwise; every call is logged.
cat >"$work/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >>"$GH_LOG"
case ${GH_MODE:-ok}:$1 in
    noauth:auth) exit 1 ;;
    norepo:api) exit 1 ;;
    private:api) echo "true private"; exit 0 ;;
    public:api) echo "false public"; exit 0 ;;
esac
exit 0
STUB
chmod +x "$work/bin/gh"
export SSH_CALLED_LOG="$work/ssh-called.log"
cat >"$work/bin/ssh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >>"$SSH_CALLED_LOG"
exit 99
STUB
chmod +x "$work/bin/ssh"
# A real agy may sit on this machine's PATH; no case may reach it (doctor's agy row runs `agy usage`).
# shellcheck source=fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"
export PATH="$work/bin:$(path_without "$work/realpath" agy)"
# Doctor prints its image row only inside a container, and compares the container's image with the scratch
# project's own Dockerfile, which never matches. Point the container markers at files that do not exist so
# no case reads the host's state; the row is covered by tests/doctor-2.test.sh and tests/image-check.test.sh.
export CODEO_DOCKERENV="$work/no-dockerenv" CODEO_CONTAINERENV="$work/no-containerenv" CODEO_SANDBOX_MARK="$work/no-sandbox-mark"

# Local bare plugin repo so no test makes a network call to GitHub when resolving plugin.ref / plugin.sha.
default_plugin_bare="$work/default-plugin.git"
git init -q --bare "$default_plugin_bare"
git init -q "$work/default-plugin-seed"
git -C "$work/default-plugin-seed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m release
git -C "$work/default-plugin-seed" tag v9.9.9
git -C "$work/default-plugin-seed" push -q "$default_plugin_bare" v9.9.9
default_plugin_sha=$(git -C "$work/default-plugin-seed" rev-parse v9.9.9)
export CODEO_PLUGIN_URL="$default_plugin_bare"

fail() { echo "FAIL: $1" >&2; exit 1; }

new_clone() { # <name> [origin]
    local d="$work/$1"
    git init -q "$d"
    # doctor's git-identity row reads the clone's identity; HOME is a scratch dir, so a CI runner has none.
    git -C "$d" config user.name "codeo test"
    git -C "$d" config user.email "test@example.invalid"
    [[ -z ${2:-} ]] || git -C "$d" remote add origin "$2"
    git -C "$d" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
    echo "$d"
}
run() { (cd "$1" && shift && "$@" ) ; }

refuses_without_an_origin() {
    local d; d=$(new_clone noorigin)
    if (cd "$d" && bash "$init" --yes --skip-install >"$work/out" 2>&1); then fail "ran without an origin"; fi
    grep -q 'init: fail preflight: this clone has no origin' "$work/out" || fail "reason not stated"
    [[ ! -e $d/.codeo ]] || fail "wrote files despite the failed prerequisite"
}

refuses_a_repository_gh_cannot_see_and_creates_nothing() {
    local d; d=$(new_clone norepo git@github.com:acme-co/shop.git)
    if (cd "$d" && GH_MODE=norepo bash "$init" --yes --skip-install >"$work/out" 2>&1); then fail "ran against a missing repository"; fi
    grep -q 'codeo does not create it' "$work/out" || fail "does not say it never creates"
    ! grep -Eq 'repo create|api -X POST|--method POST' "$GH_LOG" || fail "tried to create a repository"
    [[ ! -e $d/.codeo ]] || fail "wrote files"
}

refuses_when_gh_is_not_logged_in() {
    local d; d=$(new_clone noauth git@github.com:acme-co/shop.git)
    if (cd "$d" && GH_MODE=noauth bash "$init" --yes --skip-install >"$work/out" 2>&1); then fail "ran logged out"; fi
    grep -q 'gh auth login' "$work/out" || fail "no login hint"
}

an_unattended_run_adopts_another_project() {
    local d; d=$(new_clone shop git@github.com:acme-co/shop.git)
    # doctor looks for the suite's tool; a stub stands in for dotnet so the six ruleset rows (the stub gh's) and the plugin-pin check (the stand-in release is v9.9.9) are the failures.
    mkdir -p "$work/stubbin" && printf '#!/bin/sh\nexit 0\n' >"$work/stubbin/dotnet" && chmod +x "$work/stubbin/dotnet"
    (cd "$d" && PATH="$work/stubbin:$PATH" bash "$init" --yes --skip-install --codename acme --env containers --version v9.9.9 \
        --suite 'api:src/**,tests/**:dotnet build:dotnet test --no-build' >"$work/out" 2>&1) || true
    grep -q '^init: ok config' "$work/out" || fail "config step: $(cat "$work/out")"
    [[ $(jq -r '"\(.codename) \(.repo.owner)/\(.repo.name) \(.plugin.ref) \(.suites[0].name) \(.suites[0].test) \(.suites[0].paths|length)"' "$d/.codeo/config.json") == 'acme acme-co/shop v9.9.9 api dotnet test --no-build 2'* ]] || fail "config content: $(cat "$d/.codeo/config.json")"
    grep -q 'source=acme-gh' "$d/.devcontainer/devcontainer.json" || fail "containers not from the config"
    grep -rIq 'kbajpai' "$d/.devcontainer" "$d/.sbx" "$d/.codeo/overlays" && fail "codeo's repository named in the project's files" || true
    grep -rIEq 'codeo-([0-9]+|<N>|home)' "$d/.devcontainer" "$d/.sbx" "$d/.codeo/overlays" && fail "codeo's container names in the project's files: $(grep -rIEn 'codeo-([0-9]+|<N>|home)' "$d/.devcontainer" "$d/.sbx" "$d/.codeo/overlays" | head -3)"
    grep -q '^init: ok containers: [0-9][0-9]* written, 0 kept$' "$work/out" || fail "containers line: $(grep '^init: .*containers' "$work/out")"
    # The stand-in release is tagged v9.9.9, which is not the plugin running doctor, so plugin-pin fails; the scratch clone has no origin/main to read the allow-list from, so plugin-allow fails; five ruleset rows fail (the stub gh answers no rules); ruleset-tags is 'not checked' because plugin.repo is another repository; ruleset-claims is ok because no ruleset blocks the claim branches.
    local fails want; fails=$(grep '^fail ' "$work/out" | sed -E 's/^fail ([a-z-]+):.*/\1/' | sort)
    want=$(printf '%s\n' plugin-pin plugin-allow ruleset ruleset-base ruleset-review ruleset-bypass ruleset-branches | sort)
    [[ $fails == "$want" ]] || fail "doctor's fail rows are not exactly plugin-pin, plugin-allow and five ruleset rows: $(grep '^fail ' "$work/out")"
    grep -q '^ok ruleset-tags: not checked' "$work/out" || fail "ruleset-tags is not 'not checked': $(grep '^[a-z]* ruleset-tags' "$work/out")"
    grep -q '^ok ruleset-claims' "$work/out" || fail "ruleset-claims is not ok: $(grep '^[a-z]* ruleset-claims' "$work/out")"
    ! grep -Eq '^[a-z]+ image:' "$work/out" || fail "doctor printed an image row, so the case reads the host's container state: $(grep -E '^[a-z]+ image:' "$work/out")"
    ! grep -q '^init: fail' "$work/out" || fail "a wizard step failed: $(grep '^init: fail' "$work/out")"
    [[ $(jq -r .codename "$d/.codeo/config.json") == acme ]] || fail "the config lacks the project's codename"
}

a_rerun_keeps_the_config() {
    local d="$work/shop"
    jq '.touched = true' "$d/.codeo/config.json" >"$work/merged" && cp "$work/merged" "$d/.codeo/config.json"
    (cd "$d" && bash "$init" --yes --skip-install >"$work/out" 2>&1) || true
    grep -q '^init: skip config' "$work/out" || fail "did not keep the config"
    [[ $(jq -r .touched "$d/.codeo/config.json") == true ]] || fail "config was rewritten"
    ! grep -q '^init: skip codename' "$work/out" || fail "a rerun defaults to the kept codename, so nothing is ignored: $(cat "$work/out")"
    [[ $(jq -r .codename "$d/.codeo/config.json") == acme ]] || fail "the codename changed"
    # A rerun with containers over a seed the project edited keeps the edit.
    (cd "$d" && bash "$init" --yes --skip-install --env containers >/dev/null 2>&1) || true
    echo '# project edit' >>"$d/.devcontainer/Dockerfile"; echo 'project overlay line' >>"$d/.codeo/overlays/plan.md"
    (cd "$d" && bash "$init" --yes --skip-install --env containers >"$work/out" 2>&1) || true
    grep -q '^# project edit$' "$d/.devcontainer/Dockerfile" || fail "the Dockerfile edit was overwritten"
    grep -q '^project overlay line$' "$d/.codeo/overlays/plan.md" || fail "the overlay edit was overwritten"
    grep -q '^init: skip containers: [0-9][0-9]* kept, none written$' "$work/out" || fail "containers line on a rerun: $(grep '^init: .*containers' "$work/out")"
}

questions_are_asked_only_for_what_flags_left() {
    local d; d=$(new_clone asked git@github.com:acme-co/asked.git)
    (cd "$d" && CODEO_PROMPT_TTY=1 bash "$init" --skip-install --scope project <<<$'myproj\ncontainers\nn' >"$work/out" 2>"$work/err") || true
    grep -q 'Codename' "$work/err" || fail "codename not asked"
    ! grep -q 'user or just this project' "$work/err" || fail "asked scope that a flag answered"
    [[ $(jq -r .codename "$d/.codeo/config.json") == myproj ]] || fail "answer not used"
    [[ -f $d/.devcontainer/codeo-container.sh ]] || fail "env answer not used"
}

an_unattended_run_never_asks() {
    local d; d=$(new_clone quiet git@github.com:acme-co/quiet.git)
    (cd "$d" && bash "$init" --skip-install </dev/null >"$work/out" 2>"$work/err") || true
    [[ ! -s $work/err ]] || fail "prompted without a terminal: $(cat "$work/err")"
    [[ $(jq -r .codename "$d/.codeo/config.json") == quiet ]] || fail "default codename is not the repo name"
}

# A local stand-in for the plugin's repository: this checkout's files (working tree), committed and tagged v9.9.9.
release_repo() { # <name> -> bare repository path
    local src="$work/$1-src" bare="$work/$1.git"
    mkdir -p "$src"
    (cd "$plugin_root" && git ls-files -z | tar --null -T - -cf -) | tar -xf - -C "$src"
    git -C "$src" init -q -b main
    git -C "$src" add -A
    git -C "$src" -c user.name=t -c user.email=t@t commit -q -m release
    git -C "$src" tag v9.9.9
    git init -q --bare "$bare"
    git -C "$src" push -q "$bare" main v9.9.9
    echo "$bare"
}

a_lone_script_fetches_its_release() {
    local bare lone d; bare=$(release_repo rel); lone="$work/lone"
    mkdir -p "$lone"; cp "$init" "$lone/codeo-init.sh"
    d=$(new_clone fetched git@github.com:acme-co/fetched.git)
    (cd "$d" && CODEO_PLUGIN_URL="$bare" bash "$lone/codeo-init.sh" --yes --skip-install >"$work/out" 2>&1) || true
    grep -q '^init: ok preflight' "$work/out" || fail "no preflight: $(cat "$work/out")"
    grep -q '^init: ok config' "$work/out" || fail "no config: $(cat "$work/out")"
}

a_lone_script_uses_scoped_git_auth_for_private_repo() {
    local bare lone d gbin real_git
    bare=$(release_repo relauth)
    lone="$work/lone-auth"
    gbin="$work/git-log-bin"
    real_git=$(command -v git)
    mkdir -p "$lone" "$gbin"
    cp "$init" "$lone/codeo-init.sh"
    cat >"$gbin/git" <<EOF
#!/usr/bin/env bash
printf '%s|%s|%s|%s\n' "\$1" "\${GH_TOKEN-unset}" "\${GIT_CONFIG_COUNT-unset}" "\${GIT_CONFIG_KEY_1-unset}" >>"\$GIT_LOG_FILE"
exec "$real_git" "\$@"
EOF
    chmod +x "$gbin/git"
    d=$(new_clone fetched-auth git@github.com:acme-co/fetched-auth.git)
    : >"$work/git-auth.log"
    (cd "$d" && PATH="$gbin:$PATH" GIT_LOG_FILE="$work/git-auth.log" GH_TOKEN=tok_init123 CODEO_PLUGIN_URL="$bare" bash "$lone/codeo-init.sh" --yes --skip-install >"$work/out" 2>&1) || true
    grep -q '^init: ok config' "$work/out" || fail "auth fetch failed: $(cat "$work/out")"
    grep -q '^ls-remote|tok_init123|2|credential\.https://github\.com\.helper$' "$work/git-auth.log" || fail "ls-remote missing scoped auth: $(cat "$work/git-auth.log")"
    grep -q '^clone|tok_init123|2|credential\.https://github\.com\.helper$' "$work/git-auth.log" || fail "clone missing scoped auth: $(cat "$work/git-auth.log")"
    # CODEO_NO_GH_AUTH=1 opts out of git auth
    d=$(new_clone fetched-noauth git@github.com:acme-co/fetched-noauth.git)
    : >"$work/git-noauth.log"
    (cd "$d" && PATH="$gbin:$PATH" GIT_LOG_FILE="$work/git-noauth.log" GH_TOKEN=tok_init123 CODEO_NO_GH_AUTH=1 CODEO_PLUGIN_URL="$bare" bash "$lone/codeo-init.sh" --yes --skip-install >"$work/out" 2>&1) || true
    grep -q '^init: ok config' "$work/out" || fail "noauth fetch failed: $(cat "$work/out")"
    grep -q '^ls-remote|tok_init123|unset|unset$' "$work/git-noauth.log" || fail "CODEO_NO_GH_AUTH did not opt out on ls-remote: $(cat "$work/git-noauth.log")"
    grep -q '^clone|tok_init123|unset|unset$' "$work/git-noauth.log" || fail "CODEO_NO_GH_AUTH did not opt out on clone: $(cat "$work/git-noauth.log")"
}

a_lone_script_with_no_release_fails_in_one_line() {
    local empty="$work/empty.git" lone="$work/lone2" d
    git init -q --bare "$empty"
    mkdir -p "$lone"; cp "$init" "$lone/codeo-init.sh"
    d=$(new_clone norelease git@github.com:acme-co/norelease.git)
    if (cd "$d" && CODEO_PLUGIN_URL="$empty" bash "$lone/codeo-init.sh" --yes --skip-install >"$work/out" 2>&1); then fail "ran with no release"; fi
    [[ $(wc -l <"$work/out") -eq 1 ]] || fail "not one line: $(cat "$work/out")"
    grep -q '^init: fail fetch: ' "$work/out" || fail "wrong line: $(cat "$work/out")"
    [[ ! -e $d/.codeo ]] || fail "wrote into the project"
}

a_pipe_without_a_terminal_takes_the_defaults() {
    command -v setsid >/dev/null || { echo "SKIP a_pipe_without_a_terminal_takes_the_defaults: no setsid" >&2; return 0; }
    local bare d; bare=$(release_repo rel2)
    d=$(new_clone piped git@github.com:acme-co/piped.git)
    (cd "$d" && cat "$init" | CODEO_PLUGIN_URL="$bare" setsid bash -s -- --skip-install >"$work/out" 2>"$work/err") || true
    [[ ! -s $work/err ]] || fail "question text on a pipe: $(cat "$work/err")"
    grep -q '^init: ok config' "$work/out" || fail "no config: $(cat "$work/out")"
    [[ $(jq -r .codename "$d/.codeo/config.json") == piped ]] || fail "default codename is not the repo name"
}

a_closed_stdin_under_a_terminal_takes_the_defaults() {
    command -v script >/dev/null && script -qec true /dev/null >/dev/null 2>&1 || { echo "SKIP a_closed_stdin_under_a_terminal_takes_the_defaults: no util-linux script" >&2; return 0; }
    local d; d=$(new_clone devnull git@github.com:acme-co/devnull.git)
    (cd "$d" && timeout 20 script -qec "bash '$init' --skip-install </dev/null" /dev/null >"$work/out" 2>&1 </dev/null) || true
    grep -q '^init: ok config' "$work/out" || fail "hung or failed under a terminal: $(cat "$work/out")"
    ! grep -q 'Codename' "$work/out" || fail "asked on the terminal despite </dev/null"
    [[ $(jq -r .codename "$d/.codeo/config.json") == devnull ]] || fail "default codename is not the repo name"
}

a_suite_test_command_may_hold_colons() {
    local d; d=$(new_clone colontest git@github.com:acme-co/colontest.git)
    (cd "$d" && bash "$init" --yes --skip-install --suite 'api:src/**:true:echo a:b' >"$work/out" 2>&1) || true
    [[ $(jq -r '.suites[0].test' "$d/.codeo/config.json") == 'echo a:b' ]] || fail "test command with a colon not kept: $(cat "$d/.codeo/config.json")"
    [[ $(jq -r '.suites[0].build' "$d/.codeo/config.json") == true ]] || fail "build changed"
}

a_suite_build_command_cannot_hold_a_colon() {
    local d; d=$(new_clone colonbuild git@github.com:acme-co/colonbuild.git)
    (cd "$d" && bash "$init" --yes --skip-install --suite 'api:src/**:echo a:b:echo t' >"$work/out" 2>&1) || true
    [[ $(jq -r '.suites[0].build' "$d/.codeo/config.json") == 'echo a' ]] || fail "documented split changed: $(cat "$d/.codeo/config.json")"
    bash "$init" --bogus >"$work/usage" 2>&1 || true
    grep -q 'build command cannot contain a colon' "$work/usage" || fail "usage does not state the build limit"
    grep -q 'build command cannot contain a colon' "$plugin_root/docs/setting-up.md" || fail "docs/setting-up.md does not state the build limit"
    grep -q 'build command cannot contain a colon' "$init" || fail "header does not state the build limit"
}

a_mixed_case_repo_name_gets_a_derived_codename() {
    local d; d=$(new_clone mixed git@github.com:acme-co/Shop.Web_App.git)
    (cd "$d" && bash "$init" --yes --skip-install >"$work/out" 2>&1) || true
    grep -q '^init: ok config' "$work/out" || fail "config step: $(cat "$work/out")"
    [[ $(jq -r .codename "$d/.codeo/config.json") == shop-web-app ]] || fail "codename: $(cat "$d/.codeo/config.json")"
}

a_repo_name_that_cannot_yield_a_codename_fails_before_writing() {
    local d; d=$(new_clone nocodename git@github.com:acme-co/1.git)
    if (cd "$d" && bash "$init" --yes --skip-install >"$work/out" 2>&1); then fail "ran with no codename"; fi
    grep -qxF "init: fail answer: cannot derive a codename from '1'; pass --codename <name>" "$work/out" || fail "message: $(cat "$work/out")"
    [[ ! -e $d/.codeo ]] || fail "wrote files"
}

an_invalid_explicit_codename_states_the_rule() {
    local d; d=$(new_clone badname git@github.com:acme-co/badname.git)
    if (cd "$d" && bash "$init" --yes --skip-install --codename Bad_Name >"$work/out" 2>&1); then fail "accepted a bad codename"; fi
    grep -qxF "init: fail answer: codename 'Bad_Name' must be lower-case letters, digits and single hyphens, starting with a letter, 2-30 characters" "$work/out" || fail "message: $(cat "$work/out")"
    [[ ! -e $d/.codeo ]] || fail "wrote files"
}

a_flag_without_a_value_is_a_usage_error() {
    local d lone="$work/lone3" f rc; d=$(new_clone novalue git@github.com:acme-co/novalue.git)
    mkdir -p "$lone"; cp "$init" "$lone/codeo-init.sh"
    for f in --version --codename --scope --env --suite; do
        rc=0
        (cd "$d" && bash "$init" --yes --skip-install "$f" >"$work/out" 2>&1) || rc=$?
        [[ $rc == 2 ]] || fail "main parser: $f without a value exited $rc"
        rc=0
        (cd "$d" && CODEO_PLUGIN_URL="$work/none.git" bash "$lone/codeo-init.sh" --yes --skip-install "$f" >"$work/out" 2>&1) || rc=$?
        [[ $rc == 2 ]] || fail "lone script: $f without a value exited $rc: $(cat "$work/out")"
    done
}

a_setup_failure_names_its_reason() {
    local d; d=$(new_clone setupfail git@github.com:acme-co/setupfail.git)
    : >"$d/.codeo"   # a file where setup.sh needs a directory
    (cd "$d" && bash "$init" --yes --skip-install >"$work/out" 2>&1) || true
    grep -q '^init: fail config: scripts/setup.sh failed: .' "$work/out" || fail "no reason: $(cat "$work/out")"
}

a_clone_without_origin_head_does_not_say_ok_and_skips_the_containers() {
    local d; d=$(new_clone emptyrepo git@github.com:acme-co/emptyrepo.git)
    git -C "$d" symbolic-ref --delete refs/remotes/origin/HEAD
    (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out" 2>&1) || true
    grep -qxF 'init: fail config: baseBranch is TODO-set-me (the clone has no origin/HEAD: set baseBranch in .codeo/config.json)' "$work/out" || fail "config line: $(cat "$work/out")"
    ! grep -q '^init: ok config: .codeo/config.json written' "$work/out" || fail "config said ok"
    [[ ! -e $d/.devcontainer ]] || fail "containers rendered with baseBranch TODO-set-me"
    # The rerun keeps the config and stops until baseBranch is set; setting it is the documented remedy.
    if (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out2" 2>&1); then fail "the rerun accepted TODO-set-me"; fi
    grep -qxF "init: fail config: config.json: baseBranch is TODO-set-me; set baseBranch in .codeo/config.json to the repository's base branch" "$work/out2" || fail "rerun line: $(cat "$work/out2")"
    jq '.baseBranch = "main"' "$d/.codeo/config.json" >"$work/cfg.new" && mv "$work/cfg.new" "$d/.codeo/config.json"
    (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out3" 2>&1) || true
    grep -q '^init: ok containers:' "$work/out3" && [[ -e $d/.devcontainer/devcontainer.json ]] || fail "containers not written after setting baseBranch: $(cat "$work/out3")"
}

a_kept_config_without_a_codename_gets_the_answer_written_into_it() {
    local d; d=$(new_clone plainsetup git@github.com:acme-co/plainsetup.git)
    mkdir "$d/.codeo"; echo '{"schema":1,"repo":{"owner":"acme-co","name":"plainsetup"},"baseBranch":"main","suites":[],"keep":1}' >"$d/.codeo/config.json"
    (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out" 2>&1) || true
    grep -qxF "init: ok config: wrote codename 'plainsetup' into the kept .codeo/config.json" "$work/out" || fail "no codename line: $(cat "$work/out")"
    [[ $(jq -r .codename "$d/.codeo/config.json") == plainsetup && $(jq -r .keep "$d/.codeo/config.json") == 1 ]] || fail "config not as expected"
    [[ ! -e $d/.codeo/config.json.new ]] || fail "temp file left"
    grep -q '^init: ok containers' "$work/out" || fail "containers step: $(cat "$work/out")"
    ! grep -q '^init: fail containers' "$work/out" || fail "containers failed"
    grep -qxF "init: note: the home checkout is a clone whose folder is named plainsetup-home; this folder is 'plainsetup'" "$work/out" || fail "home line: $(cat "$work/out")"
    grep -qxF 'init: note: rename or re-clone it as plainsetup-home to run the home skills (/codeo:issue, /codeo:init, /codeo:triage, /codeo:cleanup) here' "$work/out" || fail "rename line"
    # A clone already in its home folder gets the first line only.
    mkdir "$work/homes"; git init -q "$work/homes/goodname-home"; d=$work/homes/goodname-home
    git -C "$d" remote add origin git@github.com:acme-co/goodname.git; git -C "$d" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
    (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out" 2>&1) || true
    grep -qxF "init: note: the home checkout is a clone whose folder is named goodname-home; this folder is 'goodname-home'" "$work/out" || fail "home line (home folder): $(cat "$work/out")"
    ! grep -q 'rename or re-clone' "$work/out" || fail "rename line in the home folder"
}

a_kept_config_without_a_codename_and_an_underivable_name_fails_before_writing() {
    local d; d=$(new_clone plainnoname git@github.com:acme-co/1.git)
    mkdir "$d/.codeo"; echo '{"schema":1,"repo":{"owner":"acme-co","name":"1"},"baseBranch":"main"}' >"$d/.codeo/config.json"
    if (cd "$d" && bash "$init" --yes --skip-install --env containers >"$work/out" 2>&1); then fail "ran with no codename"; fi
    grep -qxF "init: fail answer: cannot derive a codename from '1'; pass --codename <name>" "$work/out" || fail "message: $(cat "$work/out")"
    ! jq -e 'has("codename")' "$d/.codeo/config.json" >/dev/null || fail "a codename was written"
    [[ ! -e $d/.devcontainer ]] || fail "containers written"
}

a_failed_suite_write_is_reported_and_the_next_suite_is_tried() {
    local d; d=$(new_clone suitefail git@github.com:acme-co/shop.git)
    mkdir "$d/.codeo"; echo '{"schema":1,"codename":"shop","repo":{"owner":"acme-co","name":"shop"},"baseBranch":"main","suites":[]}' >"$d/.codeo/config.json"
    mkdir -p "$work/mvbin"; printf '#!/bin/sh\nexit 1\n' >"$work/mvbin/mv"; chmod +x "$work/mvbin/mv"
    if (cd "$d" && PATH="$work/mvbin:$PATH" bash "$init" --yes --skip-install --env none --suite 'one:a:true:true' --suite 'two:b:true:true' >"$work/out" 2>&1); then fail "exit 0 after failed writes"; fi
    grep -qxF 'init: fail suite: one: could not write .codeo/config.json' "$work/out" || fail "no failure line: $(cat "$work/out")"
    grep -qxF 'init: fail suite: two: could not write .codeo/config.json' "$work/out" || fail "the next suite was not tried: $(cat "$work/out")"
    ! grep -q 'init: ok suite' "$work/out" || fail "an ok line after a failed write"
    [[ ! -e $d/.codeo/config.json.new ]] || fail "temp file left"
}

the_wizard_fills_only_the_missing_plugin_key() {
    local d; d=$(new_clone wizpin git@github.com:acme-co/shop.git)
    mkdir "$d/.codeo"; echo '{"schema":1,"codename":"shop","repo":{"owner":"acme-co","name":"shop"},"baseBranch":"main","plugin":{"ref":"v1.0.0"}}' >"$d/.codeo/config.json"
    (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out" 2>&1) || true
    [[ $(jq -c .plugin "$d/.codeo/config.json") == '{"ref":"v1.0.0","repo":"kbajpai/codeo"}' ]] || fail "ref-only: $(jq -c .plugin "$d/.codeo/config.json")"
    d=$(new_clone wizfork git@github.com:acme-co/shop.git)
    mkdir "$d/.codeo"; echo '{"schema":1,"codename":"shop","repo":{"owner":"acme-co","name":"shop"},"baseBranch":"main","plugin":{"repo":"fork/codeo","ref":""}}' >"$d/.codeo/config.json"
    (cd "$d" && CODEO_PLUGIN_URL="$work/none.git" bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out" 2>&1) || true
    [[ $(jq -c .plugin "$d/.codeo/config.json") == '{"repo":"fork/codeo","ref":"v9.9.9"}' ]] || fail "fork: $(jq -c .plugin "$d/.codeo/config.json")"
    (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out" 2>&1) || true
    ! grep -q 'plugin pin' "$work/out" || fail "a pin line for a complete pin"
}

init_pins_plugin_sha_beside_the_ref() {
    local d bare="$work/shapin.git" sha
    git init -q --bare "$bare"
    git init -q "$work/shaseed"; git -C "$work/shaseed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m s
    git -C "$work/shaseed" tag v3.0.0; git -C "$work/shaseed" push -q "$bare" v3.0.0
    sha=$(git -C "$work/shaseed" rev-parse v3.0.0)
    d=$(new_clone shapin git@github.com:acme-co/shop.git)
    mkdir "$d/.codeo"; echo '{"schema":1,"codename":"shop","repo":{"owner":"acme-co","name":"shop"},"baseBranch":"main"}' >"$d/.codeo/config.json"
    (cd "$d" && CODEO_PLUGIN_URL="$bare" bash "$init" --yes --skip-install --env containers --version v3.0.0 >"$work/out" 2>&1) || true
    [[ $(jq -r .plugin.ref "$d/.codeo/config.json") == v3.0.0 ]] || fail "ref: $(cat "$work/out")"
    [[ $(jq -r .plugin.sha "$d/.codeo/config.json") == "$sha" ]] || fail "sha: $(jq -c .plugin "$d/.codeo/config.json")"
    ! grep -q 'could not resolve plugin.sha' "$work/out" || fail "a note for a resolved sha: $(cat "$work/out")"
    d=$(new_clone shafail git@github.com:acme-co/shop.git)
    mkdir "$d/.codeo"; echo '{"schema":1,"codename":"shop","repo":{"owner":"acme-co","name":"shop"},"baseBranch":"main"}' >"$d/.codeo/config.json"
    (cd "$d" && CODEO_PLUGIN_URL="$work/none.git" bash "$init" --yes --skip-install --env containers --version v3.0.0 >"$work/out" 2>&1) || true
    [[ $(jq -r .plugin.ref "$d/.codeo/config.json") == v3.0.0 ]] || fail "ref on a failed lookup: $(cat "$work/out")"
    [[ $(jq -r '.plugin | has("sha")' "$d/.codeo/config.json") == false ]] || fail "a sha on a failed lookup: $(jq -c .plugin "$d/.codeo/config.json")"
    [[ $(grep -c 'could not resolve plugin.sha for v3.0.0' "$work/out") == 1 ]] || fail "note count: $(cat "$work/out")"
}

the_wizard_notes_kept_seeds_once() {
    local d; d=$(new_clone wizseed git@github.com:acme-co/shop.git)
    (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out" 2>&1) || true
    ! grep -q 'kept files are yours' "$work/out" || fail "note on a fresh project"
    (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out" 2>&1) || true
    [[ $(grep -c 'kept files are yours' "$work/out") == 1 ]] || fail "note count: $(cat "$work/out")"
    grep -qxF 'init: note: kept files are yours and are not checked against the templates (a Dockerfile needs the dev user, gh and Claude Code; an overlay needs the sections its template has (role-guard in every overlay; host-workflow in init and close; removal-command in cleanup)): see the codeo plugin'"'"'s docs/container-templates.md, Managed and seed files' "$work/out" || fail "note text"
}

the_wizard_takes_the_ref_from_the_forks_repository_and_refuses_invalid_json() {
    local nbad=0
    local b="$work/wbase" d
    mkdir -p "$b/fork"; git init -q --bare "$b/fork/codeo.git"
    git init -q "$work/wseed"; git -C "$work/wseed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m s
    git -C "$work/wseed" tag v2.0.0; git -C "$work/wseed" push -q "$b/fork/codeo.git" v2.0.0
    d=$(new_clone wizfork2 git@github.com:acme-co/shop.git)
    mkdir "$d/.codeo"; echo '{"schema":1,"codename":"shop","repo":{"owner":"acme-co","name":"shop"},"baseBranch":"main","plugin":{"repo":"fork/codeo"}}' >"$d/.codeo/config.json"
    (cd "$d" && env -u CODEO_PLUGIN_URL CODEO_PLUGIN_BASE="$b" bash "$init" --yes --skip-install --env containers >"$work/out" 2>&1) || true
    [[ $(jq -c .plugin "$d/.codeo/config.json") == '{"repo":"fork/codeo","ref":"v2.0.0","sha":"'"$(git -C "$work/wseed" rev-parse v2.0.0)"'"}' ]] || fail "fork ref: $(jq -c .plugin "$d/.codeo/config.json")"
    local bad
    for bad in 'not json' 'null' '[]' '"str"'; do
        local want='is not a JSON object'; [[ $bad != "not json" ]] || want='is not valid JSON'
        nbad=$((nbad + 1)); d=$(new_clone "wizbad$nbad" git@github.com:acme-co/shop.git)
        mkdir "$d/.codeo"; printf '%s\n' "$bad" >"$d/.codeo/config.json"; cp "$d/.codeo/config.json" "$work/bad.orig"
        if (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 --suite 'x:a:true:true' >"$work/out" 2>&1); then fail "wizard accepted '$bad'"; fi
        [[ $(grep -c 'fail config' "$work/out") == 1 ]] || fail "'$bad': not exactly one fail config line: $(cat "$work/out")"
        grep -qxF "init: fail config: .codeo/config.json $want" "$work/out" || fail "'$bad' message: $(cat "$work/out")"
        ! grep -q 'jq:' "$work/out" || fail "'$bad': jq noise: $(cat "$work/out")"
        ! grep -q 'containers:' "$work/out" || fail "'$bad': containers ran"
        cmp -s "$work/bad.orig" "$d/.codeo/config.json" && [[ ! -e $d/.codeo/config.json.new && ! -e $d/.devcontainer ]] || fail "'$bad': something was written"
    done
    d=$(new_clone wizrepo git@github.com:acme-co/shop.git)
    mkdir "$d/.codeo"; echo '{"schema":1,"codename":"shop","repo":{"owner":"acme-co","name":"shop"},"baseBranch":"main","plugin":{"repo":"https://evil/x"}}' >"$d/.codeo/config.json"; cp "$d/.codeo/config.json" "$work/bad.orig"
    if (cd "$d" && bash "$init" --yes --skip-install --env containers --suite 'x:a:true:true' >"$work/out" 2>&1); then fail "wizard accepted a bad plugin.repo"; fi
    grep -qxF "init: fail config: config.json: plugin.repo 'https://evil/x' is not an owner/name" "$work/out" || fail "repo message: $(cat "$work/out")"
    cmp -s "$work/bad.orig" "$d/.codeo/config.json" && [[ ! -e $d/.devcontainer ]] || fail "wrote with a bad plugin.repo"
}

a_flag_codename_that_the_config_overrules_is_called_the_answer() {
    local d="$work/shop"
    (cd "$d" && bash "$init" --yes --skip-install --codename other >"$work/out" 2>&1) || true
    grep -qF "the answer 'other' is ignored" "$work/out" || fail "flag codename: $(cat "$work/out")"
}

a_version_that_is_not_a_release_tag_is_a_usage_error() {
    local d v
    d=$(new_clone badver git@github.com:acme-co/shop.git)
    for v in 1.2.3 v1.2 main v1.2.3-rc1 'v1.2.3 '; do
        (cd "$d" && bash "$init" --yes --skip-install --version "$v" >"$work/out" 2>&1) && fail "accepted --version '$v'"
        [[ $(cat "$work/out") == 'init: --version must look like v1.2.3' ]] || fail "'$v': $(cat "$work/out")"
        # the lone-script pre-parse: a copy outside the plugin has no lib/prompt.sh
        cp "$init" "$work/lone.sh"
        (cd "$d" && bash "$work/lone.sh" --yes --version "$v" >"$work/out" 2>&1) && fail "lone accepted '$v'"
        [[ $(cat "$work/out") == 'init: --version must look like v1.2.3' ]] || fail "lone '$v': $(cat "$work/out")"
    done
    (cd "$d" && bash "$init" --yes --skip-install --version 1.2.3 >/dev/null 2>&1) || [[ $? -eq 2 ]] || fail "exit is not 2"
    [[ ! -e $d/.codeo ]] || fail "wrote files"
}

a_private_repository_gets_a_note_and_the_wizard_goes_on() {
    local d
    d=$(new_clone privrepo git@github.com:acme-co/shop.git)
    (cd "$d" && GH_MODE=private bash "$init" --yes --skip-install >"$work/out" 2>&1) || true
    grep -qxF 'init: note: acme-co/shop is private; sign in with gh auth login (or set GH_TOKEN) so codeo and containers can fetch it' "$work/out" || fail "no accurate private note: $(cat "$work/out")"
    ! grep -q 'fail for a private repository' "$work/out" || fail "stale private failure warning still printed: $(cat "$work/out")"
    [[ $(grep -c 'init: note: acme-co/shop is private' "$work/out") == 1 && -e $d/.codeo/config.json ]] || fail "one note, and the wizard goes on"
    d=$(new_clone pubrepo git@github.com:acme-co/shop.git)
    (cd "$d" && GH_MODE=public bash "$init" --yes --skip-install >"$work/out" 2>&1) || true
    ! grep -q 'is private' "$work/out" || fail "note on a public repository"
    (cd "$d" && bash "$init" --yes --skip-install >"$work/out" 2>&1) || true
    ! grep -q 'is private' "$work/out" || fail "note when gh says nothing"
}

the_wizard_accepts_engine_and_handles_agy_scope() {
    local d stub_root rc
    d=$(new_clone engagy git@github.com:acme-co/shop.git)
    # --engine agy with --scope project is refused cleanly (exit 2) before writing anything
    rc=0
    (cd "$d" && bash "$init" --yes --skip-install --engine agy --scope project >"$work/out" 2>&1) || rc=$?
    [[ $rc -eq 2 ]] || fail "--engine agy --scope project exit $rc, want 2: $(cat "$work/out")"
    [[ ! -e $d/.codeo ]] || fail "wrote .codeo on --engine agy --scope project"
    # Invalid --engine is a usage error (exit 2)
    rc=0
    (cd "$d" && bash "$init" --yes --skip-install --engine bogus >"$work/out" 2>&1) || rc=$?
    [[ $rc -eq 2 ]] || fail "--engine bogus exit $rc, want 2"
    # --engine agy forwards --engine agy without --scope project to install.sh
    stub_root="$work/stub-init-root"
    mkdir -p "$stub_root/scripts" "$stub_root/lib"
    cp "$plugin_root/scripts/codeo-init.sh" "$plugin_root/scripts/setup.sh" "$plugin_root/scripts/doctor.sh" "$stub_root/scripts/"
    cp "$plugin_root/lib/prompt.sh" "$plugin_root/lib/codename.sh" "$plugin_root/lib/env.sh" "$plugin_root/lib/engine.sh" "$stub_root/lib/"
    cat >"$stub_root/install.sh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >"$STUB_INSTALL_ARGS"
exit 0
STUB
    chmod +x "$stub_root/install.sh"
    (cd "$d" && STUB_INSTALL_ARGS="$work/install-agy.args" bash "$stub_root/scripts/codeo-init.sh" --yes --engine agy >"$work/out" 2>&1) || true
    grep -q '^init: ok install: plugins (agy)$' "$work/out" || fail "agy install line: $(cat "$work/out")"
    [[ "$(cat "$work/install-agy.args")" == "--plugin-only --engine agy" ]] || fail "agy install args: $(cat "$work/install-agy.args")"
    # --engine both forwards both --scope and --engine both
    d=$(new_clone engboth git@github.com:acme-co/shop.git)
    (cd "$d" && STUB_INSTALL_ARGS="$work/install-both.args" bash "$stub_root/scripts/codeo-init.sh" --yes --scope project --engine both >"$work/out" 2>&1) || true
    grep -q '^init: ok install: plugins (project, engine both)$' "$work/out" || fail "both install line: $(cat "$work/out")"
    [[ "$(cat "$work/install-both.args")" == "--plugin-only --scope project --engine both" ]] || fail "both install args: $(cat "$work/install-both.args")"
}

the_wizard_stops_on_a_todo_base_branch_before_any_write() {
    local d
    d=$(new_clone wizbase git@github.com:acme-co/shop.git)
    mkdir "$d/.codeo"; echo '{"schema":1,"repo":{"owner":"acme-co","name":"shop"},"baseBranch":"TODO-set-me"}' >"$d/.codeo/config.json"; cp "$d/.codeo/config.json" "$work/bad.orig"
    if (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out" 2>&1); then fail "accepted a TODO baseBranch"; fi
    [[ $(grep -c 'fail config' "$work/out") == 1 ]] && grep -q 'baseBranch is TODO-set-me' "$work/out" || fail "message: $(cat "$work/out")"
    cmp -s "$work/bad.orig" "$d/.codeo/config.json" && [[ ! -e $d/.devcontainer ]] || fail "something was written"
}

the_wizard_stops_on_a_bad_base_branch_before_any_write() {
    local d b n=0
    for b in 'x;rm' '-bad'; do
        n=$((n + 1)); d=$(new_clone "wizbadb$n" git@github.com:acme-co/shop.git)
        mkdir "$d/.codeo"; jq -n --arg b "$b" '{schema:1,repo:{owner:"acme-co",name:"shop"},baseBranch:$b}' >"$d/.codeo/config.json"; cp "$d/.codeo/config.json" "$work/bad.orig"
        if (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out" 2>&1); then fail "accepted '$b'"; fi
        [[ $(grep -c 'fail config' "$work/out") == 1 ]] && grep -q "baseBranch '$b' is not a branch name" "$work/out" || fail "message '$b': $(cat "$work/out")"
        ! grep -q 'containers:' "$work/out" || fail "containers ran"
        cmp -s "$work/bad.orig" "$d/.codeo/config.json" && [[ ! -e $d/.codeo/config.json.new && ! -e $d/.devcontainer ]] || fail "something was written for '$b'"
    done
}

a_rerun_uses_the_kept_codename_when_the_repo_name_gives_none() {
    local d; d=$(new_clone keptcn git@github.com:acme-co/2048.git)
    mkdir "$d/.codeo"; echo '{"schema":1,"codename":"shop","repo":{"owner":"acme-co","name":"2048"},"baseBranch":"main"}' >"$d/.codeo/config.json"
    (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out" 2>&1) || true
    ! grep -q 'cannot derive' "$work/out" || fail "derived from the repo name: $(cat "$work/out")"
    [[ $(jq -r .codename "$d/.codeo/config.json") == shop && -f $d/.devcontainer/codeo-container.sh ]] || fail "the kept codename was not used"
}

an_interactive_rerun_defaults_to_the_kept_codename() {
    local d; d=$(new_clone keptask git@github.com:acme-co/other.git)
    mkdir "$d/.codeo"; echo '{"schema":1,"codename":"widget","repo":{"owner":"acme-co","name":"other"},"baseBranch":"main"}' >"$d/.codeo/config.json"
    (cd "$d" && CODEO_PROMPT_TTY=1 bash "$init" --skip-install --scope project <<<$'\nnone\nn' >"$work/out" 2>"$work/err") || true
    grep -qF 'Codename (names containers, images and volumes) [widget]' "$work/err" || fail "default not the kept codename: $(cat "$work/err")"
    ! grep -q 'skip codename' "$work/out" || fail "said the codename was ignored: $(cat "$work/out")"
    [[ $(jq -r .codename "$d/.codeo/config.json") == widget ]] || fail "the codename changed"
}

an_invalid_flag_codename_does_not_stop_a_rerun_with_a_kept_one() {
    local d; d=$(new_clone keptflag git@github.com:acme-co/shop.git)
    mkdir "$d/.codeo"; echo '{"schema":1,"codename":"widget","repo":{"owner":"acme-co","name":"shop"},"baseBranch":"main"}' >"$d/.codeo/config.json"
    (cd "$d" && bash "$init" --yes --skip-install --env none --codename Bad_X >"$work/out" 2>&1) || true
    grep -qF "init: skip codename: .codeo/config.json already names 'widget'" "$work/out" || fail "no skip line: $(cat "$work/out")"
    [[ $(jq -r .codename "$d/.codeo/config.json") == widget ]] || fail "the codename changed"
}

the_wizard_stops_on_a_bad_codename_before_any_write() {
    local d n=0 cfg want
    for cfg in '{"schema":1,"codename":"Bad_X","repo":{"owner":"acme-co","name":"shop"},"baseBranch":"main"}' \
        '{"schema":1,"codename":"shop","repo":"x","baseBranch":"main"}'; do
        n=$((n + 1)); d=$(new_clone "wizbadcn$n" git@github.com:acme-co/shop.git)
        mkdir "$d/.codeo"; echo "$cfg" >"$d/.codeo/config.json"; cp "$d/.codeo/config.json" "$work/bad.orig"
        if (cd "$d" && bash "$init" --yes --skip-install --env containers --version v9.9.9 >"$work/out" 2>&1); then fail "accepted config $n"; fi
        [[ $(grep -c 'fail config' "$work/out") == 1 ]] || fail "message $n: $(cat "$work/out")"
        ! grep -q 'bad filter\|plugin pin' "$work/out" || fail "went on $n: $(cat "$work/out")"
        cmp -s "$work/bad.orig" "$d/.codeo/config.json" && [[ ! -e $d/.codeo/config.json.new && ! -e $d/.devcontainer ]] || fail "something was written for $n"
    done
}

the_wizard_installs_the_plugins_only() {
    # install.sh without a mode flag also writes the host command, over a project's own launcher at ~/.local/bin/codeo.
    local root="$work/pluginroot" d e
    mkdir -p "$root"
    for e in "$plugin_root"/* "$plugin_root"/.[!.]*; do
        case ${e##*/} in install.sh | .git) ;; *) ln -s "$e" "$root/${e##*/}" ;; esac
    done
    printf '#!/bin/sh\necho "$*" >"$STUB_INSTALL"\n' >"$root/install.sh"
    d=$(new_clone pluginsonly git@github.com:acme-co/pluginsonly.git)
    (cd "$d" && STUB_INSTALL="$work/install-args" bash "$root/scripts/codeo-init.sh" --yes --env none --version v9.9.9 --scope project >"$work/out" 2>&1) || true
    [[ -f $work/install-args ]] || fail "the wizard never ran install.sh: $(cat "$work/out")"
    [[ $(cat "$work/install-args") == '--plugin-only --scope project --version v9.9.9' ]] || fail "install.sh arguments: $(cat "$work/install-args")"
    grep -q '^init: ok install: plugins (project)' "$work/out" || fail "no install line: $(grep '^init: .*install' "$work/out")"
}

the_wizard_github_flag_installs_portable_templates() {
    local d
    d=$(new_clone ghinit git@github.com:acme-co/ghinit.git)
    (cd "$d" && bash "$init" --yes --skip-install --github --version v9.9.9 >"$work/out" 2>&1) || true
    grep -q '^init: ok github: 10 written, 0 kept$' "$work/out" || fail "github step: $(cat "$work/out")"
    [[ -f $d/.github/workflows/ci.yml && -f $d/.github/workflows/qc-verdict.yml && -f $d/.github/CODEOWNERS && -f $d/.github/actions-policies/qc-verdict.json && -f $d/.github/rulesets/default-branch.json && -f $d/.github/ISSUE_TEMPLATE/bug.yml && -f $d/.github/ISSUE_TEMPLATE/feature.yml ]] || fail "github templates missing"
    [[ $(jq -r '.gate.mode + " " + (.qc.requireDossier | tostring)' "$d/.codeo/config.json") == "github true" ]] || fail "multi-dev defaults missing"
    # Rerunning keeps all 10 files without overwriting
    (cd "$d" && bash "$init" --yes --skip-install --github --version v9.9.9 >"$work/out2" 2>&1) || true
    grep -q '^init: skip github: 10 kept, none written$' "$work/out2" || fail "github rerun step: $(cat "$work/out2")"
}

the_wizard_pins_plugin_for_env_none() {
    local d; d=$(new_clone envnonepin git@github.com:acme-co/shop.git)
    (cd "$d" && bash "$init" --yes --skip-install --env none >"$work/out" 2>&1) || true
    [[ $(jq -r .plugin.repo "$d/.codeo/config.json") == kbajpai/codeo ]] || fail "env none plugin.repo: $(cat "$d/.codeo/config.json")"
    [[ $(jq -r .plugin.ref "$d/.codeo/config.json") == v9.9.9 ]] || fail "env none plugin.ref: $(cat "$d/.codeo/config.json")"
    [[ $(jq -r .plugin.sha "$d/.codeo/config.json") == "$default_plugin_sha" ]] || fail "env none plugin.sha: $(cat "$d/.codeo/config.json")"
    grep -q '^init: ok config: plugin pin v9\.9\.9$' "$work/out" || fail "env none pin line: $(cat "$work/out")"
    [[ ! -e $d/.devcontainer ]] || fail "env none should not create .devcontainer"
}

caller_agy_env_is_scrubbed_by_test_harness() {
    local mode
    mode=$(
        export CODEO_HOST_MODE=agy ANTIGRAVITY_AGENT=1 ANTIGRAVITY_CUSTOM=1
        scrub_host_mode_env
        # shellcheck source=../lib/engine.sh
        source "$plugin_root/lib/engine.sh"
        codeo_host_mode
    )
    [[ $mode == claude ]] || fail "expected claude mode after scrub_host_mode_env, got '$mode'"
}

for c in caller_agy_env_is_scrubbed_by_test_harness the_wizard_installs_the_plugins_only the_wizard_pins_plugin_for_env_none refuses_without_an_origin refuses_a_repository_gh_cannot_see_and_creates_nothing \
    refuses_when_gh_is_not_logged_in an_unattended_run_adopts_another_project a_rerun_keeps_the_config \
    questions_are_asked_only_for_what_flags_left an_unattended_run_never_asks \
    a_lone_script_fetches_its_release a_lone_script_uses_scoped_git_auth_for_private_repo a_lone_script_with_no_release_fails_in_one_line \
    a_pipe_without_a_terminal_takes_the_defaults a_closed_stdin_under_a_terminal_takes_the_defaults \
    a_suite_test_command_may_hold_colons a_suite_build_command_cannot_hold_a_colon \
    a_clone_without_origin_head_does_not_say_ok_and_skips_the_containers a_mixed_case_repo_name_gets_a_derived_codename a_repo_name_that_cannot_yield_a_codename_fails_before_writing \
    an_invalid_explicit_codename_states_the_rule a_flag_without_a_value_is_a_usage_error a_setup_failure_names_its_reason \
    a_kept_config_without_a_codename_gets_the_answer_written_into_it a_kept_config_without_a_codename_and_an_underivable_name_fails_before_writing \
    a_failed_suite_write_is_reported_and_the_next_suite_is_tried the_wizard_fills_only_the_missing_plugin_key init_pins_plugin_sha_beside_the_ref the_wizard_notes_kept_seeds_once the_wizard_takes_the_ref_from_the_forks_repository_and_refuses_invalid_json \
    a_flag_codename_that_the_config_overrules_is_called_the_answer a_version_that_is_not_a_release_tag_is_a_usage_error a_private_repository_gets_a_note_and_the_wizard_goes_on the_wizard_accepts_engine_and_handles_agy_scope the_wizard_stops_on_a_todo_base_branch_before_any_write the_wizard_stops_on_a_bad_base_branch_before_any_write \
    a_rerun_uses_the_kept_codename_when_the_repo_name_gives_none an_interactive_rerun_defaults_to_the_kept_codename an_invalid_flag_codename_does_not_stop_a_rerun_with_a_kept_one the_wizard_stops_on_a_bad_codename_before_any_write the_wizard_github_flag_installs_portable_templates; do
    "$c"
done
[[ ! -s "$SSH_CALLED_LOG" ]] || fail "init.test.sh invoked real ssh: $(cat "$SSH_CALLED_LOG")"
echo "all cases passed"
