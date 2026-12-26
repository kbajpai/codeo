#!/usr/bin/env bash
# Exercises scripts/containers.sh in scratch projects: codeo's own checked-in container files are
# exactly what its templates render to, a project with another owner and codename gets its own names
# and none of codeo's, seed files are never overwritten, --force refreshes the managed scripts,
# --check reports a drifted one, and a bad codename is refused. Makes no network call.
#
#   containers.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/containers.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# A real agy may sit on this machine's PATH; no case may reach it.
# shellcheck source=fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"
PATH="$(path_without "$work/.realpath" agy)"
export PATH
export HOME="$work/home"
mkdir -p "$HOME"

fail() { echo "FAIL: $1" >&2; exit 1; }

# A scratch project with the given config JSON.
new_project() {
    local dir="$work/$1"
    git init -q "$dir"
    mkdir "$dir/.codeo"
    printf '%s\n' "$2" >"$dir/.codeo/config.json"
    echo "$dir"
}

acme='{"schema":1,"codename":"acme","repo":{"owner":"acme-co","name":"shop"},"baseBranch":"main"}'

# A local stand-in for the codeo repository: one with a v9.9.9 release, one with none. No test reaches the network.
mkdir -p "$work/rel"
git init -q --bare "$work/rel/released.git"
git init -q --bare "$work/rel/empty.git"
git init -q "$work/rel/seed"
git -C "$work/rel/seed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m seed
git -C "$work/rel/seed" tag v9.9.9
git -C "$work/rel/seed" push -q "$work/rel/released.git" HEAD:refs/heads/main v9.9.9
export CODEO_PLUGIN_URL="$work/rel/released.git"

codeos_own_files_match_their_templates() {
    (cd "$plugin_root" && bash "$script" --check >"$work/out") || { cat "$work/out" >&2; fail "codeo's checked-in files drifted from the templates"; }
}

another_project_gets_its_own_names() {
    local d; d=$(new_project acme "$acme")
    (cd "$d" && bash "$script" >/dev/null) || fail "render failed"
    grep -q 'source=acme-gh' "$d/.devcontainer/devcontainer.json" || fail "volume name not the codename's"
    grep -q 'acme-co/shop' "$d/.devcontainer/codeo-container.sh" || fail "repository not the project's"
    [[ -x $d/.devcontainer/codeo && -x $d/.sbx/codeo-sandbox.sh ]] || fail "scripts not executable"
}

no_shipped_file_names_codeo_where_the_project_belongs() {
    # Renders its own project, so the scan does not depend on which cases ran before it.
    local d hits files
    d=$(new_project leakscan '{"schema":1,"codename":"shop","repo":{"owner":"acme-co","name":"shop"},"baseBranch":"main"}')
    (cd "$d" && bash "$script" >/dev/null) || fail "render failed"
    files=$(find "$d" -type f -not -path '*/.git/*' -not -name config.json)
    [[ $(printf '%s\n' "$files" | grep -c .) -ge 10 ]] || fail "the scan found too few files to mean anything: $files"
    [[ -d $d/.codeo/overlays && -d $d/.devcontainer && -d $d/.sbx ]] || fail "the render lacks overlays, .devcontainer or .sbx"
    # The `codeo` command name and the codeo-track.sh style file names are codeo's on purpose; what must not leak
    # is the repository, the container, volume and sandbox names, a ~/codeo home directory and the window titles.
    # One allowed exception: the header comment of .devcontainer/scripts/session-title.sh, a script codeo ships as it is,
    # quotes the window titles of codeo's own window-title.sh. It is a comment, not a name the project sees run.
    grep -q '/.local/share/shop"' "$d/.devcontainer/codeo-host.sh" || fail "codeo-host.sh does not read the project's XDG serve home"
    grep -q '/shop"' "$d/.devcontainer/codeo-host.sh" || fail "codeo-host.sh does not read the project's legacy serve home"
    ! grep -q '/codeo"' "$d/.devcontainer/codeo-host.sh" || fail "codeo-host.sh hardcodes the codeo serve home"
    hits=$(grep -rInE 'kbajpai|codeo-(home|gh|git|gemini|dev|live|serve-|[0-9]|<N>)|codeo-\$(\{?[1nN]|num|target)|~/(\.local/share/)?codeo([^-.a-zA-Z]|$)|codeo \[(home|#)' "$d" --exclude-dir=.git --exclude=config.json || true)
    hits=$(grep -v "/[.]devcontainer/scripts/session-title[.]sh:[0-9]*:#" <<<"$hits" || true)
    [[ -z $hits ]] || fail "codeo's names remain: $hits"
}

a_base_branch_other_than_main_is_followed() {
    local d; d=$(new_project dev '{"schema":1,"codename":"shop","repo":{"owner":"acme-co","name":"shop"},"baseBranch":"develop"}')
    (cd "$d" && bash "$script" >/dev/null) || fail "render failed"
    grep -q 'raw.githubusercontent.com/acme-co/shop/develop' "$d/.devcontainer/codeo" || fail "raw URL not on the base branch"
    grep -q '^base_ref=\${CODEO_BASE_BRANCH:-develop}$' "$d/.devcontainer/codeo-container.sh" || fail "base_ref not the base branch"
    ! grep -q '/main' "$d/.devcontainer/codeo" "$d/.devcontainer/codeo-container.sh" || fail "main remains"
    ! grep -rq '@BASE_BRANCH@' "$d/.devcontainer" "$d/.sbx" || fail "placeholder left unfilled"
}

overlays_name_the_base_branch() {
    local d; d=$(new_project ovdev '{"schema":1,"codename":"shop","repo":{"owner":"acme-co","name":"shop"},"baseBranch":"develop"}')
    (cd "$d" && bash "$script" >/dev/null) || fail "render failed"
    grep -q 'the clone on `develop`' "$d/.codeo/overlays/init.md" || fail "the init overlay does not name the base branch"
    ! grep -rwn 'main' "$d/.codeo/overlays" >"$work/mainhits" || fail "an overlay names main as a branch: $(cat "$work/mainhits")"
}

a_bad_base_branch_is_refused() {
    local d; d=$(new_project badbase '{"schema":1,"codename":"acme","repo":{"owner":"o","name":"r"},"baseBranch":"x;rm -rf"}')
    if (cd "$d" && bash "$script" >/dev/null 2>"$work/err"); then fail "bad base branch accepted"; fi
    [[ ! -e $d/.devcontainer ]] || fail "files written despite refusal"
    grep -q baseBranch "$work/err" || fail "refusal does not name baseBranch"
}

a_prefix_codename_does_not_leak() {
    local d; d=$(new_project prefix '{"schema":1,"codename":"shop","repo":{"owner":"acme-co","name":"shop-api"},"baseBranch":"main"}')
    (cd "$d" && bash "$script" >/dev/null) || fail "render failed"
    grep -q 'acme-co/shop-api' "$d/.devcontainer/codeo-container.sh" || fail "slug not intact"
    ! grep -rq 'shop-api-api' "$d/.devcontainer" "$d/.sbx" || fail "codename leaked into the repo name"
}

dots_in_owner_and_repo_survive() {
    local d; d=$(new_project dots '{"schema":1,"codename":"cd","repo":{"owner":"a.b","name":"c_d"},"baseBranch":"main"}')
    (cd "$d" && bash "$script" >/dev/null) || fail "render failed"
    grep -q 'a\.b/c_d' "$d/.devcontainer/codeo-container.sh" || fail "owner/repo mangled"
}

the_toolchain_section_is_the_one_place_to_extend() {
    grep -q 'Project toolchain' "$work/acme/.devcontainer/Dockerfile" || fail "no toolchain section"
    ! grep -q shellcheck "$work/acme/.devcontainer/Dockerfile" || fail "codeo's own tools leaked into the base image"
}

a_second_run_skips_and_never_overwrites_seeds() {
    local d="$work/acme"
    echo '# mine' >>"$d/.devcontainer/Dockerfile"
    (cd "$d" && bash "$script" --force >"$work/out")
    grep -q '^# mine' "$d/.devcontainer/Dockerfile" || fail "a seed was overwritten"
    grep -q 'skip .devcontainer/Dockerfile' "$work/out" || fail "seed not reported as skipped"
    (cd "$d" && bash "$script" >"$work/out")
    ! grep -q wrote "$work/out" || fail "a plain rerun wrote files"
}

check_reports_a_drifted_script() {
    local d="$work/acme"
    (cd "$d" && bash "$script" --check >/dev/null) || fail "clean project failed --check"
    echo '# edit' >>"$d/.devcontainer/codeo-track.sh"
    if (cd "$d" && bash "$script" --check >"$work/out"); then fail "drift not reported"; fi
    grep -q 'edited .devcontainer/codeo-track.sh' "$work/out" || fail "drifted file not named"
    (cd "$d" && bash "$script" --force >/dev/null)
    (cd "$d" && bash "$script" --check >/dev/null) || fail "--force did not refresh"
}

check_classifies_older_newer_edited_missing() {
    local d; d=$(new_project classes "$acme")
    (cd "$d" && bash "$script" >/dev/null) || fail "render failed"
    local out="$work/out" rc=0
    (cd "$d" && bash "$script" --check >"$out") || fail "clean project failed --check"
    local n; n=$(grep -c '^containers: ok ' "$out" || true)
    [[ $n -ge 10 ]] || fail "a clean project printed $n ok lines: $(cat "$out")"
    ! grep -qv '^containers: ok ' "$out" || fail "a clean project printed a non-ok line: $(cat "$out")"
    sed -i 2d "$d/.devcontainer/codeo-track.sh"
    sed -i '2s/.*/# codeo-template: 9/' "$d/.devcontainer/codeo-host.sh"
    echo '# edit' >>"$d/.devcontainer/codeo-container.sh"
    rm "$d/.sbx/codeo-sandbox.sh"
    (cd "$d" && bash "$script" --check >"$out") && rc=0 || rc=$?
    [[ $rc == 1 ]] || fail "--check exited $rc, want 1"
    grep -qx 'containers: older .devcontainer/codeo-track.sh' "$out" || fail "no older line: $(cat "$out")"
    grep -qx 'containers: newer .devcontainer/codeo-host.sh' "$out" || fail "no newer line: $(cat "$out")"
    grep -qx 'containers: edited .devcontainer/codeo-container.sh' "$out" || fail "no edited line: $(cat "$out")"
    grep -qx 'containers: missing .sbx/codeo-sandbox.sh' "$out" || fail "no missing line: $(cat "$out")"
    ! grep -q 'differs' "$out" || fail "differs still printed"
    # Only newer files left: exit 0.
    (cd "$d" && bash "$script" --force --allow-downgrade >/dev/null) || fail "refresh failed"
    sed -i '2s/.*/# codeo-template: 9/' "$d/.devcontainer/codeo-host.sh"
    (cd "$d" && bash "$script" --check >"$out") || fail "--check failed with only a newer file: $(cat "$out")"
    grep -qx 'containers: newer .devcontainer/codeo-host.sh' "$out" || fail "no newer line when only newer: $(cat "$out")"
}

force_refuses_to_downgrade() {
    local d; d=$(new_project refuse "$acme")
    (cd "$d" && bash "$script" >/dev/null) || fail "render failed"
    sed -i '2s/.*/# codeo-template: 9/' "$d/.devcontainer/codeo-host.sh"
    sed -i 2d "$d/.devcontainer/codeo-track.sh"
    rm "$d/.sbx/codeo-sandbox.sh"
    local before after rc=0
    before=$(cd "$d" && find . -path ./.git -prune -o -type f -print | sort | xargs sha256sum)
    (cd "$d" && bash "$script" --force >"$work/out" 2>"$work/err") || rc=$?
    [[ $rc == 1 ]] || fail "--force exited $rc, want 1"
    grep -qx 'containers: newer .devcontainer/codeo-host.sh' "$work/out" || fail "newer file not named: $(cat "$work/out")"
    ! grep -q 'wrote' "$work/out" || fail "--force wrote despite refusing"
    grep -q 'plugin.ref' "$work/err" && grep -q -- '--allow-downgrade' "$work/err" || fail "stderr: $(cat "$work/err")"
    after=$(cd "$d" && find . -path ./.git -prune -o -type f -print | sort | xargs sha256sum)
    [[ $before == "$after" ]] || fail "a file changed during a refused --force"
}

allow_downgrade_writes() {
    local d; d=$(new_project allow "$acme")
    (cd "$d" && bash "$script" >/dev/null) || fail "render failed"
    sed -i '2s/.*/# codeo-template: 9/' "$d/.devcontainer/codeo-host.sh"
    (cd "$d" && bash "$script" --force --allow-downgrade >"$work/out") || fail "--force --allow-downgrade failed"
    grep -qx 'containers: wrote .devcontainer/codeo-host.sh' "$work/out" || fail "newer file not written: $(cat "$work/out")"
    (cd "$d" && bash "$script" --check >/dev/null) || fail "--check not clean after the downgrade"
}

allow_downgrade_alone_is_a_usage_error() {
    local d rc a; d=$(new_project allowalone "$acme")
    for a in "--allow-downgrade" "--check --allow-downgrade"; do
        rc=0
        # shellcheck disable=SC2086
        (cd "$d" && bash "$script" $a >/dev/null 2>&1) || rc=$?
        [[ $rc == 2 ]] || fail "$a exited $rc, want 2"
    done
}

the_codename_is_required() {
    local d; d=$(new_project plain '{"schema":1,"repo":{"owner":"o","name":"widgets"},"baseBranch":"main"}')
    if (cd "$d" && bash "$script" >/dev/null 2>"$work/err"); then fail "rendered without a codename"; fi
    grep -qxF 'codeo: config.json has no codename: run /codeo:setup --containers (it adds one), or set codename in .codeo/config.json' "$work/err" || fail "hint: $(cat "$work/err")"
    [[ ! -e $d/.devcontainer ]] || fail "files written despite refusal"
}

a_todo_marker_is_refused() {
    local d k
    d=$(new_project todobase '{"schema":1,"codename":"acme","repo":{"owner":"o","name":"r"},"baseBranch":"TODO-set-me"}')
    if (cd "$d" && bash "$script" >/dev/null 2>"$work/err"); then fail "rendered with baseBranch TODO-set-me"; fi
    grep -q 'baseBranch' "$work/err" || fail "refusal does not name baseBranch: $(cat "$work/err")"
    [[ ! -e $d/.devcontainer ]] || fail "files written despite refusal"
    d=$(new_project todorepo '{"schema":1,"codename":"acme","repo":{"owner":"TODO-set-me","name":"TODO-set-me"},"baseBranch":"main"}')
    if (cd "$d" && bash "$script" >/dev/null 2>"$work/err"); then fail "rendered with repo TODO-set-me"; fi
    grep -q 'repo.owner' "$work/err" || fail "refusal does not name repo.owner"
}

# A clone of owner/<repo> with origin/HEAD set.
new_clone() {
    local d="$work/$1"
    git init -q "$d"; git -C "$d" remote add origin "git@github.com:acme-co/$2.git"
    git -C "$d" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
}

setup_containers_writes_the_normalised_codename() {
    new_clone normname My_Shop.App >/dev/null; local d="$work/normname"
    (cd "$d" && bash "$plugin_root/scripts/setup.sh" --containers >/dev/null 2>&1) || fail "setup --containers failed"
    [[ $(jq -r .codename "$d/.codeo/config.json") == my-shop-app ]] || fail "codename not the normalised repository name"
    grep -q 'source=my-shop-app-gh' "$d/.devcontainer/devcontainer.json" || fail "files not rendered with the config's codename"
    [[ $(cd "$d" && bash .devcontainer/scripts/container-name.sh --docker 2>/dev/null) == my-shop-app-home ]] || fail "container-name.sh disagrees with the config"
}

setup_containers_alone_adds_the_codename_to_an_existing_config() {
    local d; d=$(new_project nocn '{"schema":1,"repo":{"owner":"acme-co","name":"Shop"},"baseBranch":"main","suites":[]}')
    (cd "$d" && bash "$plugin_root/scripts/setup.sh" --containers >"$work/out" 2>&1) || fail "setup --containers failed"
    [[ $(jq -r .codename "$d/.codeo/config.json") == shop ]] || fail "codename not written into the existing config"
    grep -q 'wrote codename shop' "$work/out" || fail "no line saying the codename was written"
    [[ $(jq -c .suites "$d/.codeo/config.json") == '[]' ]] || fail "config changed beyond the codename and the pin"
    [[ ! -e $d/.codeo/config.json.new ]] || fail "temp file left behind"
}

an_underivable_repo_name_fails_before_any_write() {
    new_clone nocodename __ >/dev/null; local d="$work/nocodename"
    if (cd "$d" && bash "$plugin_root/scripts/setup.sh" --containers >/dev/null 2>"$work/err"); then fail "setup derived a codename from '__'"; fi
    grep -qx "codeo: cannot derive a codename from '__'; pass --codename <name>" "$work/err" || fail "unexpected message: $(cat "$work/err")"
    [[ ! -e $d/.codeo && ! -e $d/.devcontainer ]] || fail "something was written before the failure"
}

setup_containers_writes_the_plugin_pin() {
    new_clone pinned shop >/dev/null; local d="$work/pinned"
    (cd "$d" && bash "$plugin_root/scripts/setup.sh" --containers >/dev/null 2>&1) || fail "setup --containers failed"
    [[ $(jq -r .plugin.ref "$d/.codeo/config.json") == v9.9.9 && $(jq -r .plugin.repo "$d/.codeo/config.json") == kbajpai/codeo ]] || fail "pin not written"
    local doc; doc=$(cd "$d" && bash "$plugin_root/scripts/doctor.sh" 2>/dev/null || true)
    grep -q '^ok containers' <<<"$doc" || fail "doctor does not pass a project with the pin: $doc"
}

the_plugin_pin_fails_soft_without_a_release() {
    new_clone nopin shop >/dev/null; local d="$work/nopin"
    (cd "$d" && CODEO_PLUGIN_URL="$work/rel/empty.git" bash "$plugin_root/scripts/setup.sh" --containers >"$work/out" 2>&1) || fail "setup --containers failed without a release"
    grep -qx 'codeo: no codeo release found to pin; set plugin.repo and plugin.ref in .codeo/config.json' "$work/out" || fail "soft failure line missing: $(cat "$work/out")"
    [[ -f $d/.devcontainer/codeo-container.sh ]] || fail "files not written after the soft failure"
    jq -e '.plugin' "$d/.codeo/config.json" >/dev/null 2>&1 && fail "a pin was written"
    local doc; doc=$(cd "$d" && bash "$plugin_root/scripts/doctor.sh" 2>/dev/null || true)
    grep -q '^fail containers: .*plugin.repo and plugin.ref' <<<"$doc" || fail "doctor does not report the missing pin"
}

pin_project() { # <name> <plugin json>: a clone with a codename config and the given .plugin
    new_clone "$1" shop >/dev/null; local d="$work/$1"; mkdir -p "$d/.codeo"
    jq -n --argjson p "${2:-null}" '{schema:1,codename:"shop",repo:{owner:"acme-co",name:"shop"},baseBranch:"main"} + (if $p == null then {} else {plugin:$p} end)' >"$d/.codeo/config.json"
}
run_setup() { (cd "$work/$1" && bash "$plugin_root/scripts/setup.sh" --containers >"$work/out" 2>&1); }
plugin_of() { jq -c .plugin "$work/$1/.codeo/config.json"; }

setup_fills_only_the_missing_plugin_key() {
    local seedsha; seedsha=$(git -C "$work/rel/seed" rev-parse 'v9.9.9^{commit}')
    pin_project pinref '{"ref":"v1.0.0"}'; run_setup pinref || fail "setup failed"
    [[ $(plugin_of pinref) == '{"ref":"v1.0.0","repo":"kbajpai/codeo"}' ]] || fail "ref-only: $(plugin_of pinref)"
    pin_project pinrepo '{"repo":"fork/codeo"}'; run_setup pinrepo || fail "setup failed"
    [[ $(plugin_of pinrepo) == "{\"repo\":\"fork/codeo\",\"ref\":\"v9.9.9\",\"sha\":\"$seedsha\"}" ]] || fail "repo-only: $(plugin_of pinrepo)"
    pin_project pinfull '{"repo":"fork/codeo","ref":"v1.2.3"}'; run_setup pinfull || fail "setup failed"
    [[ $(plugin_of pinfull) == '{"repo":"fork/codeo","ref":"v1.2.3"}' ]] || fail "complete pin changed"
    ! grep -q 'pinned the plugin\|wrote plugin.repo' "$work/out" || fail "a pin line for a complete pin: $(cat "$work/out")"
    pin_project pinempty '{"repo":"","ref":""}'; run_setup pinempty || fail "setup failed"
    [[ $(plugin_of pinempty) == "{\"repo\":\"kbajpai/codeo\",\"ref\":\"v9.9.9\",\"sha\":\"$seedsha\"}" ]] || fail "empty strings: $(plugin_of pinempty)"
    local doc; doc=$(cd "$work/pinempty" && bash "$plugin_root/scripts/doctor.sh" 2>/dev/null || true)
    grep -q '^ok containers' <<<"$doc" || fail "doctor disagrees: $doc"
}

setup_writes_plugin_sha_with_the_ref_it_writes() {
    local want; want=$(git -C "$work/rel/seed" rev-parse 'v9.9.9^{commit}')
    pin_project shaboth '{}'; run_setup shaboth || fail "setup failed"
    [[ $(plugin_of shaboth) == "{\"repo\":\"kbajpai/codeo\",\"ref\":\"v9.9.9\",\"sha\":\"$want\"}" ]] || fail "sha not written beside the ref: $(plugin_of shaboth)"
    # An annotated tag lists the tag object first; the sha is the commit it peels to.
    local b="$work/annbase"; mkdir -p "$b/ann"
    git init -q --bare "$b/ann/codeo.git"
    git -C "$work/rel/seed" -c user.name=t -c user.email=t@t tag -a -m rel v7.7.7
    git -C "$work/rel/seed" push -q "$b/ann/codeo.git" v7.7.7
    git -C "$work/rel/seed" tag -d v7.7.7 >/dev/null
    [[ $(git --git-dir="$b/ann/codeo.git" rev-parse v7.7.7) != "$want" ]] || fail "the annotated tag is not an object of its own"
    pin_project shaann '{"repo":"ann/codeo"}'
    (cd "$work/shaann" && env -u CODEO_PLUGIN_URL CODEO_PLUGIN_BASE="$b" bash "$plugin_root/scripts/setup.sh" --containers >"$work/out" 2>&1) || fail "setup failed: $(cat "$work/out")"
    [[ $(jq -r .plugin.sha "$work/shaann/.codeo/config.json") == "$want" ]] || fail "annotated tag not peeled: $(plugin_of shaann)"
    # The sha cannot be resolved: the ref is written alone and one line says so.
    mkdir -p "$work/nosha-bin"
    printf '#!/bin/sh\nfor a in "$@"; do case "$a" in refs/tags/*) exit 2;; esac; done\nexec %s "$@"\n' "$(command -v git)" >"$work/nosha-bin/git"
    chmod +x "$work/nosha-bin/git"
    pin_project nosha '{}'
    (cd "$work/nosha" && PATH="$work/nosha-bin:$PATH" bash "$plugin_root/scripts/setup.sh" --containers >"$work/out" 2>&1) || fail "setup failed without a sha: $(cat "$work/out")"
    [[ $(plugin_of nosha) == '{"repo":"kbajpai/codeo","ref":"v9.9.9"}' ]] || fail "ref not written alone: $(plugin_of nosha)"
    [[ $(grep -c 'plugin.sha' "$work/out") == 1 ]] || fail "no one-line note about the sha: $(cat "$work/out")"
}

setup_leaves_an_existing_plugin_ref_and_sha_alone() {
    pin_project keepref '{"repo":"fork/codeo","ref":"v1.2.3"}'; run_setup keepref || fail "setup failed"
    [[ $(plugin_of keepref) == '{"repo":"fork/codeo","ref":"v1.2.3"}' ]] || fail "sha written for a ref setup did not write: $(plugin_of keepref)"
    pin_project keepboth '{"repo":"fork/codeo","ref":"v1.2.3","sha":"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}'; run_setup keepboth || fail "setup failed"
    [[ $(plugin_of keepboth) == '{"repo":"fork/codeo","ref":"v1.2.3","sha":"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}' ]] || fail "pin changed: $(plugin_of keepboth)"
    pin_project keepsha '{"repo":"fork/codeo","sha":"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}'; run_setup keepsha || fail "setup failed"
    [[ $(jq -r .plugin.sha "$work/keepsha/.codeo/config.json") == bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb ]] || fail "an existing sha was replaced: $(plugin_of keepsha)"
}

setup_reports_a_failed_pin_write() {
    pin_project pinfail '{"repo":"fork/codeo"}'
    mkdir -p "$work/mvbin"; printf '#!/bin/sh\nexit 1\n' >"$work/mvbin/mv"; chmod +x "$work/mvbin/mv"
    if (cd "$work/pinfail" && PATH="$work/mvbin:$PATH" bash "$plugin_root/scripts/setup.sh" --containers >"$work/out" 2>&1); then fail "setup succeeded with a failing write"; fi
    ! grep -q 'pinned the plugin' "$work/out" || fail "success line after a failed write"
    [[ ! -e $work/pinfail/.codeo/config.json.new ]] || fail "temp file left"
    [[ $(plugin_of pinfail) == '{"repo":"fork/codeo"}' ]] || fail "config changed"
}

setup_notes_kept_seeds_once() {
    local note='codeo: note: kept files are yours and are not checked against the templates (a Dockerfile needs the dev user, gh and Claude Code; an overlay needs the sections its template has (role-guard in every overlay; host-workflow in init and close; removal-command in cleanup)): see the codeo plugin'"'"'s docs/container-templates.md, Managed and seed files'
    pin_project seedfresh '{"repo":"a/b","ref":"v1"}'; run_setup seedfresh || fail "setup failed"
    ! grep -q 'kept files are yours' "$work/out" || fail "note on a fresh project"
    run_setup seedfresh || fail "rerun failed"
    [[ $(grep -c 'kept files are yours' "$work/out") == 1 ]] || fail "note count: $(cat "$work/out")"
    grep -qxF "$note" "$work/out" || fail "note text: $(cat "$work/out")"
    pin_project seedmgd '{"repo":"a/b","ref":"v1"}'; mkdir -p "$work/seedmgd/.devcontainer"; echo x >"$work/seedmgd/.devcontainer/codeo-container.sh"
    run_setup seedmgd || fail "setup failed"
    ! grep -q 'kept files are yours' "$work/out" || fail "note for a kept managed script"
}

the_ref_comes_from_the_repository_the_config_names() {
    local b="$work/base"
    mkdir -p "$b/fork" "$b/kbajpai"
    local r t
    for r in fork/codeo:v2.0.0 kbajpai/codeo:v9.0.0; do
        git init -q --bare "$b/${r%%:*}.git"
        git -C "$work/rel/seed" tag -f "${r##*:}" >/dev/null
        git -C "$work/rel/seed" push -q "$b/${r%%:*}.git" "${r##*:}"
    done
    pin_project forkref '{"repo":"fork/codeo"}'
    (cd "$work/forkref" && env -u CODEO_PLUGIN_URL CODEO_PLUGIN_BASE="$b" bash "$plugin_root/scripts/setup.sh" --containers >"$work/out" 2>&1) || fail "setup failed: $(cat "$work/out")"
    [[ $(jq -c "del(.sha)" <<<"$(plugin_of forkref)") == '{"repo":"fork/codeo","ref":"v2.0.0"}' ]] || fail "ref not from the fork: $(plugin_of forkref)"
    pin_project noforkref '{}'
    (cd "$work/noforkref" && env -u CODEO_PLUGIN_URL CODEO_PLUGIN_BASE="$b" bash "$plugin_root/scripts/setup.sh" --containers >"$work/out" 2>&1) || fail "setup failed"
    [[ $(jq -c "del(.sha)" <<<"$(plugin_of noforkref)") == '{"repo":"kbajpai/codeo","ref":"v9.0.0"}' ]] || fail "default lookup: $(plugin_of noforkref)"
    git -C "$work/rel/seed" tag -d v2.0.0 v9.0.0 >/dev/null
}

setup_refuses_an_invalid_config_before_the_pin() {
    local d
    for c in 'not json' '[]' '"str"' null; do
        local want='is not a JSON object'; [[ $c != "not json" ]] || want='is not valid JSON'
        pin_project badcfg '{}'; d="$work/badcfg"; printf '%s\n' "$c" >"$d/.codeo/config.json"
        if run_setup badcfg; then fail "setup accepted '$c'"; fi
        [[ $(grep -c . "$work/out") == 1 ]] && grep -qxF "codeo: config.json $want" "$work/out" || fail "message for '$c': $(cat "$work/out")"
        [[ $(cat "$d/.codeo/config.json") == "$c" && ! -e $d/.codeo/config.json.new && ! -e $d/.devcontainer ]] || fail "wrote something for '$c'"
        rm -rf "$d"
    done
}

setup_refuses_a_todo_base_branch_before_any_write() {
    local d
    pin_project todobase null; d="$work/todobase"
    jq 'del(.codename) | .baseBranch = "TODO-set-me"' "$d/.codeo/config.json" >"$d/c.new" && mv "$d/c.new" "$d/.codeo/config.json"
    cp "$d/.codeo/config.json" "$work/orig.json"
    if run_setup todobase; then fail "setup accepted a TODO baseBranch"; fi
    [[ $(cat "$work/out") == "codeo: config.json: baseBranch is TODO-set-me; set baseBranch in .codeo/config.json to the repository's base branch" ]] || fail "message: $(cat "$work/out")"
    cmp -s "$work/orig.json" "$d/.codeo/config.json" && [[ ! -e $d/.devcontainer ]] || fail "something was written"
}

pin_fill_says_when_it_replaces_a_plugin_that_is_not_an_object() {
    local d
    pin_project pinstr '"x"'; d="$work/pinstr"
    (source "$plugin_root/lib/codename.sh"; codeo_pin_fill "$d/.codeo/config.json" a/b v1.0.0) 2>"$work/err" || fail "fill failed"
    [[ $(cat "$work/err") == 'codeo: .codeo/config.json plugin was not an object; replaced' ]] || fail "stderr: $(cat "$work/err")"
    [[ $(plugin_of pinstr) == '{"repo":"a/b","ref":"v1.0.0"}' ]] || fail "not replaced: $(plugin_of pinstr)"
    pin_project pinabs null
    (source "$plugin_root/lib/codename.sh"; codeo_pin_fill "$work/pinabs/.codeo/config.json" a/b v1.0.0) 2>"$work/err" || fail "fill failed"
    [[ ! -s $work/err ]] || fail "said something for an absent plugin: $(cat "$work/err")"
}

setup_refuses_a_bad_base_branch_before_any_write() {
    local d b a want
    for b in 'x;rm' '-bad'; do
        for a in "" "--codename b2"; do
            rm -rf "$work/badb"; pin_project badb null; d="$work/badb"
            jq --arg b "$b" 'del(.codename) | .baseBranch = $b' "$d/.codeo/config.json" >"$d/c.new" && mv "$d/c.new" "$d/.codeo/config.json"
            cp "$d/.codeo/config.json" "$work/orig.json"
            want="codeo: config.json: baseBranch '$b' is not a branch name (letters, digits, dot, underscore, slash and hyphen, starting with a letter or digit)"
            if (cd "$d" && bash "$plugin_root/scripts/setup.sh" --containers $a >"$work/out" 2>&1); then fail "accepted '$b' $a"; fi
            [[ $(cat "$work/out") == "$want" ]] || fail "message '$b' $a: $(cat "$work/out")"
            cmp -s "$work/orig.json" "$d/.codeo/config.json" && [[ ! -e $d/.codeo/config.json.new && ! -e $d/.devcontainer ]] || fail "wrote something for '$b' $a"
        done
    done
}

setup_follows_a_slash_base_branch_and_defaults_an_absent_one() {
    local d b
    for b in 'release/1.x' ''; do
        rm -rf "$work/okb"; pin_project okb '{"repo":"a/b","ref":"v1"}'; d="$work/okb"
        if [[ -n $b ]]; then jq --arg b "$b" 'del(.codename) | .baseBranch = $b' "$d/.codeo/config.json" >"$d/c.new"
        else jq 'del(.codename, .baseBranch)' "$d/.codeo/config.json" >"$d/c.new"; fi
        mv "$d/c.new" "$d/.codeo/config.json"
        (cd "$d" && bash "$plugin_root/scripts/setup.sh" --containers --codename b2 >"$work/out" 2>&1) || fail "refused base '$b': $(cat "$work/out")"
        [[ $(jq -r .codename "$d/.codeo/config.json") == b2 ]] || fail "codename not written for '$b'"
    done
}

setup_refuses_a_plugin_repo_that_is_not_an_owner_and_name() {
    local r d
    for r in 'https://evil/x' 'a/b/c' '../x' 'noslash' '-a/b'; do
        pin_project badrepo "$(jq -n --arg r "$r" '{repo:$r}')"; d="$work/badrepo"; cp "$d/.codeo/config.json" "$work/orig"
        if run_setup badrepo; then fail "setup accepted plugin.repo '$r'"; fi
        [[ $(grep -c . "$work/out") == 1 ]] && grep -qF "config.json: plugin.repo '$r' is not an owner/name" "$work/out" || fail "message for '$r': $(cat "$work/out")"
        cmp -s "$work/orig" "$d/.codeo/config.json" && [[ ! -e $d/.devcontainer ]] || fail "wrote for '$r'"
        rm -rf "$d"
    done
}

a_bad_codename_is_refused() {
    local d; d=$(new_project bad '{"schema":1,"codename":"Bad Name;","repo":{"owner":"o","name":"r"},"baseBranch":"main"}')
    if (cd "$d" && bash "$script" >/dev/null 2>"$work/err"); then fail "bad codename accepted"; fi
    [[ ! -e $d/.devcontainer ]] || fail "files written despite refusal"
    grep -q codename "$work/err" || fail "refusal does not name codename"
}

setup_writes_codename_and_containers_in_one_go() {
    local d="$work/viasetup" doc
    git init -q "$d"; git -C "$d" remote add origin git@github.com:acme-co/shop.git
    git -C "$d" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
    (cd "$d" && bash "$plugin_root/scripts/setup.sh" --codename acme --containers >/dev/null) || fail "setup --containers failed"
    [[ $(jq -r .codename "$d/.codeo/config.json") == acme ]] || fail "codename not written"
    grep -q acme-gh "$d/.devcontainer/devcontainer.json" || fail "containers not written from config"
    (cd "$d" && bash "$plugin_root/scripts/setup.sh" --codename "Bad Name" >/dev/null 2>&1) && fail "bad codename accepted" || true
}

doctor_reports_a_drifted_container_script() {
    local d="$work/viasetup" doc
    doc=$(cd "$d" && bash "$plugin_root/scripts/doctor.sh" 2>/dev/null || true)
    grep -q "^ok containers" <<<"$doc" || fail "clean project not ok"
    echo "# x" >>"$d/.devcontainer/codeo"
    doc=$(cd "$d" && bash "$plugin_root/scripts/doctor.sh" 2>/dev/null || true)
    grep -q "^fail containers: locally edited: .*[.]devcontainer/codeo" <<<"$doc" || fail "drift not reported"
    local p="$work/nocontainers"; git init -q "$p"; mkdir "$p/.codeo"; echo '{"schema":1,"repo":{"owner":"o","name":"r"},"baseBranch":"main"}' >"$p/.codeo/config.json"
    doc=$(cd "$p" && bash "$plugin_root/scripts/doctor.sh" 2>/dev/null || true)
    ! grep -q containers <<<"$doc" || fail "doctor checked containers in a project without them"
}

overlays_are_written_with_the_projects_names() {
    local d f; d=$(new_project acmeov "$acme")
    (cd "$d" && bash "$script" >/dev/null) || fail "render failed"
    for f in issue init triage cleanup plan implement qc close; do
        [[ -f $d/.codeo/overlays/$f.md ]] || fail "overlay $f.md not written"
    done
    grep -q 'acme-<N>' "$d/.codeo/overlays/init.md" || fail "init.md lacks acme-<N>"
    grep -q 'https://github.com/acme-co/shop/tree/<branch>' "$d/.codeo/overlays/init.md" || fail "init.md lacks the project's repository"
    grep -q 'acme-home' "$d/.codeo/overlays/init.md" || fail "init.md lacks acme-home"
    grep -q 'name: acme-{N}' "$d/.codeo/overlays/cleanup.md" || fail "cleanup.md name"
    grep -qF 'pattern: ^acme-[0-9]+$' "$d/.codeo/overlays/cleanup.md" || fail "cleanup.md pattern"
    grep -q 'acme-dev:NAME' "$d/.codeo/overlays/cleanup.md" || fail "cleanup.md image"
}

codeos_own_overlays_equal_the_render() {
    local f
    for f in issue init triage cleanup plan implement qc close; do
        perl -pe 's/\@CODENAME\@/codeo/g; s/\@REPO_SLUG\@/kbajpai\/codeo/g; s/\@BASE_BRANCH\@/main/g' "$plugin_root/templates/containers/.codeo/overlays/$f.md" |
            cmp -s - "$plugin_root/.codeo/overlays/$f.md" || fail "codeo's overlay $f.md differs from its template"
    done
}

codeos_dockerfile_equals_the_template_outside_the_toolchain_section() {
    local strip='/^# ---- Project toolchain/,/^# ---- End project toolchain/d'
    diff <(sed "$strip" "$plugin_root/templates/containers/.devcontainer/Dockerfile") <(sed "$strip" "$plugin_root/.devcontainer/Dockerfile") >"$work/dfdiff" ||
        fail "codeo's Dockerfile differs from the template outside the toolchain section: $(cat "$work/dfdiff")"
}

codeos_toolchain_installs_python3_and_the_template_names_no_python() {
    local t="$plugin_root/templates/containers"
    grep -qE '^[[:space:]]+python3[[:space:]\\]*$' <(sed -n '/^# ---- Project toolchain/,/^# ---- End project toolchain/p' "$plugin_root/.devcontainer/Dockerfile" | grep -v '^[[:space:]]*#') ||
        fail "codeo's toolchain section does not install python3"
    [ -f "$t/.devcontainer/Dockerfile" ] || fail "the template Dockerfile moved: $t/.devcontainer/Dockerfile"
    [ -d "$t/.sbx" ] || fail "the template .sbx directory moved: $t/.sbx"
    if grep -rqi python "$t/.devcontainer/Dockerfile" "$t/.sbx"; then
        fail "the shipped template names Python"
    fi
}

codeos_devcontainer_json_equals_the_template_but_the_extensions() {
    local t="$plugin_root/templates/containers/.devcontainer/devcontainer.json" o="$plugin_root/.devcontainer/devcontainer.json"
    local tj oj
    tj=$(perl -pe 's/\@CODENAME\@/codeo/g' "$t" | jq -S 'del(.customizations.vscode.extensions)')
    oj=$(jq -S 'del(.customizations.vscode.extensions)' "$o")
    [ "$tj" = "$oj" ] || fail "codeo's devcontainer.json differs from the template beyond its extensions"
    [ "$(perl -pe 's/\@CODENAME\@/codeo/g' "$t" | jq -c '(.customizations.vscode.extensions + ["timonwong.shellcheck"]) | sort')" = \
        "$(jq -c '.customizations.vscode.extensions | sort' "$o")" ] || fail "codeo's extensions are not the template's plus timonwong.shellcheck"
}

a_seed_overlay_is_never_overwritten() {
    local d="$work/acmeov"
    echo '# mine' >>"$d/.codeo/overlays/plan.md"
    (cd "$d" && bash "$script" --force >"$work/out")
    grep -q '^# mine' "$d/.codeo/overlays/plan.md" || fail "a seed overlay was overwritten"
    grep -q 'skip .codeo/overlays/plan.md' "$work/out" || fail "seed overlay not reported as skipped"
}

setup_codename_with_containers_writes_it_into_a_codenameless_config() {
    local d; d=$(new_project cnless '{"schema":1,"repo":{"owner":"acme-co","name":"Shop"},"baseBranch":"main","suites":[]}')
    (cd "$d" && bash "$plugin_root/scripts/setup.sh" --codename foo --containers >"$work/out" 2>&1) || fail "setup --codename --containers failed: $(cat "$work/out")"
    [[ $(jq -r .codename "$d/.codeo/config.json") == foo ]] || fail "the given codename was not written"
    grep -q 'wrote codename foo' "$work/out" || fail "no line saying so: $(cat "$work/out")"
    grep -q 'foo-gh' "$d/.devcontainer/devcontainer.json" || fail "files not rendered with foo"
    d=$(new_project cnbad '{"schema":1,"repo":{"owner":"acme-co","name":"Shop"},"baseBranch":"main"}')
    if (cd "$d" && bash "$plugin_root/scripts/setup.sh" --codename 'Bad Name' --containers >/dev/null 2>&1); then fail "bad codename accepted on an existing config"; fi
    ! jq -e 'has("codename")' "$d/.codeo/config.json" >/dev/null || fail "a bad codename was written"
}

setup_refuses_another_codename_on_a_config_that_has_one() {
    local d; d=$(new_project cnhas "$acme")
    if (cd "$d" && bash "$plugin_root/scripts/setup.sh" --codename other --containers >/dev/null 2>"$work/err"); then fail "overrode the config's codename"; fi
    grep -q "config.json already names 'acme'" "$work/err" || fail "message: $(cat "$work/err")"
    [[ $(jq -r .codename "$d/.codeo/config.json") == acme ]] || fail "the codename changed"
    [[ ! -e $d/.devcontainer ]] || fail "files written despite the refusal"
}

setup_refuses_a_todo_repository_before_deriving_a_codename() {
    local d; d=$(new_project todocn '{"schema":1,"repo":{"owner":"TODO-set-me","name":"TODO-set-me"},"baseBranch":"main"}')
    if (cd "$d" && bash "$plugin_root/scripts/setup.sh" --containers >/dev/null 2>"$work/err"); then fail "accepted a TODO repository"; fi
    grep -qxF 'codeo: repo.owner/repo.name is TODO-set-me in .codeo/config.json: set them, then run setup.sh --containers' "$work/err" || fail "message: $(cat "$work/err")"
    ! jq -e 'has("codename")' "$d/.codeo/config.json" >/dev/null || fail "a codename was written"
    [[ ! -e $d/.devcontainer && ! -e $d/.codeo/config.json.new ]] || fail "something was written"
}

setup_says_where_the_home_checkout_lives() {
    local d="$work/homechk" out
    mkdir -p "$d"; git init -q "$d/shop"; d=$d/shop
    git -C "$d" remote add origin git@github.com:acme-co/shop.git; git -C "$d" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
    (cd "$d" && bash "$plugin_root/scripts/setup.sh" --containers >"$work/out" 2>&1) || fail "setup --containers failed"
    grep -qxF "codeo: the home checkout is a clone whose folder is named shop-home; this folder is 'shop'" "$work/out" || fail "home line: $(cat "$work/out")"
    grep -qxF 'codeo: rename or re-clone it as shop-home to run the home skills (/codeo:issue, /codeo:init, /codeo:triage, /codeo:cleanup) here' "$work/out" || fail "rename line missing"
    mkdir -p "$work/homeok"; git init -q "$work/homeok/shop-home"; d=$work/homeok/shop-home
    git -C "$d" remote add origin git@github.com:acme-co/shop.git; git -C "$d" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
    (cd "$d" && bash "$plugin_root/scripts/setup.sh" --containers >"$work/out" 2>&1) || fail "setup --containers failed"
    grep -qxF "codeo: the home checkout is a clone whose folder is named shop-home; this folder is 'shop-home'" "$work/out" || fail "home line: $(cat "$work/out")"
    ! grep -q 'rename or re-clone' "$work/out" || fail "rename line on the home folder"
    (cd "$d" && bash "$plugin_root/scripts/setup.sh" --containers >"$work/out" 2>&1) || fail "rerun failed"
    grep -q 'the home checkout is' "$work/out" || fail "no home line on a rerun over an existing config"
}

doctor_passes_overlays_in_the_rendered_project() {
    local d="$work/acmeov" doc
    doc=$(cd "$d" && bash "$plugin_root/scripts/doctor.sh" 2>/dev/null || true)
    grep -q "^ok overlays" <<<"$doc" || fail "overlays not ok: $(grep overlays <<<"$doc")"
}

setup_refuses_a_bad_codename_before_the_pin_is_written() {
    local d
    pin_project badcn null; d="$work/badcn"
    jq '.codename = "Bad_X"' "$d/.codeo/config.json" >"$d/c.new" && mv "$d/c.new" "$d/.codeo/config.json"
    cp "$d/.codeo/config.json" "$work/orig.json"
    if run_setup badcn; then fail "setup accepted a bad codename"; fi
    grep -qF "codename 'Bad_X' must be" "$work/out" || fail "message: $(cat "$work/out")"
    ! grep -q 'pinned' "$work/out" || fail "pinned before refusing: $(cat "$work/out")"
    cmp -s "$work/orig.json" "$d/.codeo/config.json" && [[ ! -e $d/.devcontainer ]] || fail "something was written"
}

setup_refuses_a_non_object_repo_before_any_write() {
    local d
    pin_project badrepo null; d="$work/badrepo"
    jq '.repo = "x"' "$d/.codeo/config.json" >"$d/c.new" && mv "$d/c.new" "$d/.codeo/config.json"
    cp "$d/.codeo/config.json" "$work/orig.json"
    if run_setup badrepo; then fail "setup accepted a repo that is not an object"; fi
    grep -qF 'repo is not an object' "$work/out" && ! grep -q 'bad filter' "$work/out" || fail "message: $(cat "$work/out")"
    cmp -s "$work/orig.json" "$d/.codeo/config.json" && [[ ! -e $d/.devcontainer ]] || fail "something was written"
    if (cd "$d" && bash "$script" >"$work/out" 2>&1); then fail "containers.sh accepted it"; fi
    ! grep -q 'bad filter' "$work/out" || fail "containers.sh message: $(cat "$work/out")"
}

setup_without_origin_head_writes_nothing_with_containers() {
    local d="$work/nohead"
    git init -q "$d"; git -C "$d" remote add origin git@github.com:acme-co/shop.git
    if (cd "$d" && bash "$plugin_root/scripts/setup.sh" --containers >"$work/out" 2>&1); then fail "setup --containers ran without origin/HEAD"; fi
    grep -qF 'baseBranch is TODO-set-me' "$work/out" || fail "message: $(cat "$work/out")"
    grep -qF "git remote set-head origin -a" "$work/out" && ! grep -qF "set baseBranch in .codeo/config.json to" "$work/out" || fail "remedy: $(cat "$work/out")"
    [[ ! -e $d/.codeo/config.json && ! -e $d/.devcontainer ]] || fail "something was written"
    (cd "$d" && bash "$plugin_root/scripts/setup.sh" >/dev/null 2>&1) || fail "plain setup refused"
    [[ $(jq -r .baseBranch "$d/.codeo/config.json") == TODO-set-me ]] || fail "plain setup stopped writing the marker"
}

force_does_not_write_through_a_symlink() {
    local d
    d=$(new_project symlk "$acme")
    (cd "$d" && bash "$script" >/dev/null) || fail "render failed"
    echo precious >"$work/symtarget"
    rm "$d/.devcontainer/codeo"; ln -s "$work/symtarget" "$d/.devcontainer/codeo"
    (cd "$d" && bash "$script" --force >/dev/null) || fail "--force failed"
    [[ $(cat "$work/symtarget") == precious ]] || fail "the target was overwritten"
    [[ ! -L $d/.devcontainer/codeo && -f $d/.devcontainer/codeo ]] || fail "the link was not replaced by the file"
    (cd "$d" && bash "$script" --check >/dev/null) || fail "check differs after --force"
}

containers_render_needs_no_perl() {
    local nop="$work/noperl" t d
    mkdir -p "$nop"
    for t in bash jq git sed cmp find sort mktemp cat chmod dirname mkdir rm tr cut grep awk basename readlink uname head tail cp mv env; do
        ln -sf "$(command -v "$t")" "$nop/$t" 2>/dev/null || true
    done
    ! PATH="$nop" command -v perl >/dev/null || fail "perl is on the stripped PATH"
    (cd "$plugin_root" && PATH="$nop" bash "$script" --check >"$work/out" 2>&1) || fail "--check without perl: $(cat "$work/out")"
    ! grep -qv '^containers: ok ' "$work/out" || fail "not all ok: $(grep -v '^containers: ok ' "$work/out")"
    d=$(new_project noperl "$acme")
    (cd "$d" && PATH="$nop" bash "$script" >/dev/null 2>&1) || fail "render without perl failed"
    grep -q 'acme-gh' "$d/.devcontainer/devcontainer.json" || fail "not rendered"
}

stamp_bumps_only_what_changed() {
    local r="$work/stamproot" t="templates/containers/.devcontainer/codeo-track.sh" f rev rc
    mkdir -p "$r/.devcontainer"
    cp -R "$plugin_root/lib" "$plugin_root/scripts" "$plugin_root/templates" "$plugin_root/.claude-plugin" "$r/"
    cp -R "$plugin_root/.devcontainer/scripts" "$r/.devcontainer/"
    rm -f "$r/templates/containers.manifest"
    # Start from unstamped sources, whatever the real ones carry.
    for f in $(cd "$r" && grep -rlE '^(# |\.\\" )codeo-template: ' templates/containers .devcontainer/scripts || true); do
        sed -i -E '1,3{/^(# |\.\\" )codeo-template: [0-9]+$/d}' "$r/$f"
    done
    mrev() { awk -v p="$1" '$3 == p { print $1 }' "$r/templates/containers.manifest"; }
    (cd "$work" && bash "$r/scripts/containers.sh" --stamp >"$work/out" 2>&1) || { cat "$work/out" >&2; fail "first --stamp failed"; }
    [[ $(wc -l <"$r/templates/containers.manifest") -eq 22 ]] || fail "the manifest does not list 22 files"
    [[ $(sed -n 2p "$r/$t") == "# codeo-template: 1" ]] || fail "the stamp is not on line 2"
    [[ $(head -n 1 "$r/templates/containers/.devcontainer/codeo.1") == '.\" codeo-template: 1' ]] || fail "the man page stamp is not on line 1"
    while read -r rev _ f; do [[ $rev == 1 ]] || fail "$f starts at revision $rev"; done <"$r/templates/containers.manifest"
    echo "# changed" >>"$r/$t"
    (cd "$work" && bash "$r/scripts/containers.sh" --stamp >"$work/out" 2>&1) || fail "second --stamp failed"
    grep -qx 'containers: stamped .devcontainer/codeo-track.sh 2' "$work/out" || fail "no stamped line: $(cat "$work/out")"
    [[ $(sed -n 2p "$r/$t") == "# codeo-template: 2" ]] || fail "the changed file is not at 2"
    while read -r rev _ f; do
        if [[ $f == .devcontainer/codeo-track.sh ]]; then [[ $rev == 2 ]] || fail "manifest rev of $f is $rev"; else [[ $rev == 1 ]] || fail "$f moved to $rev"; fi
    done <"$r/templates/containers.manifest"
    cp -R "$r/templates" "$work/before"
    (cd "$work" && bash "$r/scripts/containers.sh" --stamp >"$work/out" 2>&1) || fail "third --stamp failed"
    grep -qx 'containers: stamp ok' "$work/out" || fail "third run was not a no-op: $(cat "$work/out")"
    diff -r "$work/before" "$r/templates" >/dev/null || fail "the third run changed files"
    rm -rf "$work/before"
    # A stamp bumped by hand along with an edit is kept.
    sed -i '2s/.*/# codeo-template: 5/' "$r/$t"
    echo "# again" >>"$r/$t"
    (cd "$work" && bash "$r/scripts/containers.sh" --stamp >/dev/null 2>&1) || fail "fourth --stamp failed"
    [[ $(sed -n 2p "$r/$t") == "# codeo-template: 5" && $(mrev .devcontainer/codeo-track.sh) == 5 ]] || fail "a hand-set stamp was not kept"
    # A deleted source leaves the manifest.
    rm "$r/templates/containers/.sbx/codeo-sandbox.sh"
    (cd "$work" && bash "$r/scripts/containers.sh" --stamp >/dev/null 2>&1) || fail "fifth --stamp failed"
    ! grep -q 'codeo-sandbox.sh' "$r/templates/containers.manifest" || fail "the manifest still names a deleted file"
    # --stamp stands alone.
    for f in --check --force --allow-downgrade; do
        rc=0
        (cd "$work" && bash "$r/scripts/containers.sh" --stamp "$f" >/dev/null 2>&1) || rc=$?
        [[ $rc == 2 ]] || fail "--stamp $f exited $rc, want 2"
    done
    rm -rf "$r"
}

check_fails_on_a_newer_copy_in_the_plugins_own_checkout() {
    local r="$work/ownco" out="$work/out" err="$work/err" rc=0 h
    rm -rf "$r"; mkdir -p "$r/.codeo" "$r/.devcontainer"
    git init -q "$r"
    cp -R "$plugin_root/scripts" "$plugin_root/lib" "$plugin_root/templates" "$r/"
    cp -R "$plugin_root/.devcontainer/scripts" "$r/.devcontainer/scripts"
    printf '%s\n' "$acme" >"$r/.codeo/config.json"
    (cd "$r" && bash scripts/containers.sh >/dev/null) || fail "render failed"
    (cd "$r" && bash scripts/containers.sh --check >"$out" 2>"$err") || fail "a clean own checkout failed --check: $(cat "$out" "$err")"
    ! grep -qv '^containers: ok ' "$out" || fail "a clean own checkout printed a non-ok line: $(cat "$out")"
    sed -i '2s/.*/# codeo-template: 9/' "$r/.devcontainer/codeo-host.sh"
    echo 'echo injected' >>"$r/.devcontainer/codeo-host.sh"
    (cd "$r" && bash scripts/containers.sh --check >"$out" 2>"$err") && rc=0 || rc=$?
    [[ $rc == 1 ]] || fail "--check exited $rc on a newer copy in the plugin's own checkout, want 1"
    grep -qx 'containers: newer .devcontainer/codeo-host.sh' "$out" || fail "no newer line: $(cat "$out")"
    grep -q -- '--stamp' "$err" || fail "no hint on stderr: $(cat "$err")"
    h=$(cksum <"$r/.devcontainer/codeo-host.sh")
    (cd "$r" && bash scripts/containers.sh --force >/dev/null 2>&1) && rc=0 || rc=$?
    [[ $rc == 1 && $(cksum <"$r/.devcontainer/codeo-host.sh") == "$h" ]] || fail "--force did not refuse (exit $rc)"
    (cd "$r" && bash scripts/containers.sh --force --allow-downgrade >/dev/null) || fail "restore failed"
    (cd "$r" && bash scripts/containers.sh --check >"$out" 2>"$err") || fail "--check failed after the restore: $(cat "$out" "$err")"
    rm -rf "$r"
}

for c in stamp_bumps_only_what_changed codeos_dockerfile_equals_the_template_outside_the_toolchain_section codeos_toolchain_installs_python3_and_the_template_names_no_python codeos_devcontainer_json_equals_the_template_but_the_extensions overlays_are_written_with_the_projects_names codeos_own_overlays_equal_the_render a_seed_overlay_is_never_overwritten doctor_passes_overlays_in_the_rendered_project \
    setup_writes_codename_and_containers_in_one_go doctor_reports_a_drifted_container_script codeos_own_files_match_their_templates another_project_gets_its_own_names \
    no_shipped_file_names_codeo_where_the_project_belongs the_toolchain_section_is_the_one_place_to_extend \
    a_second_run_skips_and_never_overwrites_seeds check_reports_a_drifted_script check_classifies_older_newer_edited_missing check_fails_on_a_newer_copy_in_the_plugins_own_checkout force_refuses_to_downgrade allow_downgrade_writes allow_downgrade_alone_is_a_usage_error \
    the_codename_is_required a_todo_marker_is_refused a_bad_codename_is_refused \
    setup_containers_writes_the_normalised_codename setup_containers_alone_adds_the_codename_to_an_existing_config \
    setup_codename_with_containers_writes_it_into_a_codenameless_config setup_refuses_another_codename_on_a_config_that_has_one setup_refuses_a_todo_repository_before_deriving_a_codename setup_says_where_the_home_checkout_lives \
    an_underivable_repo_name_fails_before_any_write setup_containers_writes_the_plugin_pin the_plugin_pin_fails_soft_without_a_release \
    a_base_branch_other_than_main_is_followed overlays_name_the_base_branch a_bad_base_branch_is_refused a_prefix_codename_does_not_leak dots_in_owner_and_repo_survive \
    setup_fills_only_the_missing_plugin_key setup_writes_plugin_sha_with_the_ref_it_writes setup_leaves_an_existing_plugin_ref_and_sha_alone setup_reports_a_failed_pin_write setup_notes_kept_seeds_once the_ref_comes_from_the_repository_the_config_names setup_refuses_an_invalid_config_before_the_pin setup_refuses_a_plugin_repo_that_is_not_an_owner_and_name setup_refuses_a_todo_base_branch_before_any_write setup_refuses_a_bad_base_branch_before_any_write setup_follows_a_slash_base_branch_and_defaults_an_absent_one pin_fill_says_when_it_replaces_a_plugin_that_is_not_an_object \
    setup_refuses_a_bad_codename_before_the_pin_is_written setup_refuses_a_non_object_repo_before_any_write setup_without_origin_head_writes_nothing_with_containers force_does_not_write_through_a_symlink containers_render_needs_no_perl; do
    "$c"
done
echo "all cases passed"
