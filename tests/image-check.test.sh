#!/usr/bin/env bash
# Guards .devcontainer/scripts/image-check.sh, which compares the Dockerfile hash recorded in the
# image (CODEO_IMAGE_DOCKERFILE_SHA256, CODEO_IMAGE_REF) with the hash of the clone's
# .devcontainer/Dockerfile and prints one "<state>: <text>" line. Each case builds a scratch clone
# folder, runs the real script with an explicit environment (the caller's own CODEO_* variables are
# unset first) and checks the state, the text and the exit status.
#
#   bash tests/image-check.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo_root() { cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd; }
repo=$(repo_root)
script="$repo/.devcontainer/scripts/image-check.sh"

failures=0
current=""
root=""
ic_dir=""
ic_rc=0
ic_out=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

# ic_setup <folder> [content]: a scratch clone folder holding .devcontainer/Dockerfile (no Dockerfile
# when content is "-"). Sets ic_dir.
ic_setup() {
    local folder=$1 content=${2-FROM debian}
    [[ -n $root ]] || root=$(mktemp -d)
    ic_dir="$root/$current/$folder"
    mkdir -p "$ic_dir/.devcontainer"
    [[ $content == - ]] || printf '%s\n' "$content" >"$ic_dir/.devcontainer/Dockerfile"
}

# ic_run [VAR=value ...]: runs the script on the clone with only the given variables set. The sandbox
# marker defaults to a path that does not exist, so the real $HOME/.codeo-sandbox never leaks in.
# Sets ic_rc and ic_out.
ic_run() {
    ic_rc=0
    ic_out=$(env -u CODEO_CMD_MODE -u CODEO_IMAGE_DOCKERFILE_SHA256 -u CODEO_IMAGE_REF \
        CODEO_SANDBOX_MARK="$root/no-such-mark" "$@" bash "$script" "$ic_dir" 2>&1) || ic_rc=$?
}

# one_line <state>: exit 0, one line, starting "<state>: ".
one_line() {
    ((ic_rc == 0)) || fail "wanted exit 0, got $ic_rc: $ic_out"
    [[ $ic_out != *$'\n'* ]] || fail "wanted one line, got '$ic_out'"
    [[ $ic_out == "$1: "* ]] || fail "wanted state $1, got '$ic_out'"
}

# has <fragment>: the output contains it.
has() { [[ $ic_out == *"$1"* ]] || fail "wanted '$1' in '$ic_out'"; }

# lacks <fragment>: the output does not contain it.
lacks() { [[ $ic_out != *"$1"* ]] || fail "did not want '$1' in '$ic_out'"; }

sha_of() { tr -d '\r' <"$1" | sha256sum | cut -d' ' -f1; }

match() {
    ic_setup codeo-home
    local h
    h=$(sha_of "$ic_dir/.devcontainer/Dockerfile")
    ic_run CODEO_CMD_MODE=1 CODEO_IMAGE_DOCKERFILE_SHA256="$h" CODEO_IMAGE_REF=abc123
    one_line match
    has "${h:0:12}"
}

match_ignores_line_endings() {
    ic_setup codeo-home
    local h
    h=$(sha_of "$ic_dir/.devcontainer/Dockerfile")
    printf 'FROM debian\r\n' >"$ic_dir/.devcontainer/Dockerfile"
    ic_run CODEO_CMD_MODE=1 CODEO_IMAGE_DOCKERFILE_SHA256="$h" CODEO_IMAGE_REF=abc123
    one_line match
}

mismatch_names_both_hashes_and_the_home_fix() {
    ic_setup codeo-home
    local clone old=aaaaaaaaaaaaffffffff
    clone=$(sha_of "$ic_dir/.devcontainer/Dockerfile")
    ic_run CODEO_CMD_MODE=1 CODEO_IMAGE_DOCKERFILE_SHA256="$old" CODEO_IMAGE_REF=deadbeef
    one_line mismatch
    has "image aaaaaaaaaaaa, built from deadbeef; clone ${clone:0:12}"
    has "rebuild it with codeo home --rebuild"
    lacks "codeo issue"
}

mismatch_in_an_issue_folder_names_the_issue_form() {
    ic_setup codeo-42
    ic_run CODEO_CMD_MODE=1 CODEO_IMAGE_DOCKERFILE_SHA256=bbbbbbbbbbbbbbbb
    one_line mismatch
    has "built from unknown;"
    has "rebuild it with codeo issue 42 --container --rebuild"
    lacks "codeo home"
}

mismatch_in_another_folder_names_both() {
    ic_setup scratch
    ic_run CODEO_CMD_MODE=1 CODEO_IMAGE_DOCKERFILE_SHA256=bbbbbbbbbbbbbbbb
    one_line mismatch
    has "codeo home --rebuild, or codeo issue <N> --container --rebuild in an issue container"
}

unrecorded_image_in_cmd_mode_is_unverifiable_and_says_a_rebuild_adds_it() {
    ic_setup codeo-home
    ic_run CODEO_CMD_MODE=1
    one_line unverifiable
    [[ $ic_out == "unverifiable: the image records no Dockerfile hash: a rebuild adds the record (codeo home --rebuild)" ]] || fail "wrong text: '$ic_out'"
}

no_cmd_mode_is_other_route() {
    ic_setup codeo-home
    ic_run CODEO_IMAGE_DOCKERFILE_SHA256=bbbbbbbbbbbbbbbb
    one_line other-route
    [[ $ic_out == "other-route: this image was not built by codeo-container.sh" ]] || fail "wrong text: '$ic_out'"
}

sandbox_marker_is_other_route() {
    ic_setup codeo-home
    : >"$root/mark"
    ic_run CODEO_CMD_MODE=1 CODEO_IMAGE_DOCKERFILE_SHA256=bbbbbbbbbbbbbbbb CODEO_SANDBOX_MARK="$root/mark"
    one_line other-route
}

no_dockerfile_prints_no_dockerfile() {
    ic_setup codeo-home -
    ic_run CODEO_CMD_MODE=1 CODEO_IMAGE_DOCKERFILE_SHA256=bbbbbbbbbbbbbbbb
    one_line no-dockerfile
}

a_worktree_names_the_containers_own_command() {
    ic_setup codeo-42
    local main=$ic_dir g
    g() {
        GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$root/xdg" \
            git -c user.name=t -c user.email=t@example.com "$@"
    }
    g -C "$main" init -q
    g -C "$main" add .devcontainer/Dockerfile
    g -C "$main" commit -q -m init
    g -C "$main" worktree add -q ../side
    ic_dir="$root/$current/side"
    ic_run CODEO_CMD_MODE=1 CODEO_IMAGE_DOCKERFILE_SHA256=bbbbbbbbbbbbbbbb
    one_line mismatch
    has "rebuild it with codeo issue 42 --container --rebuild"
    lacks "codeo home"
}

a_folder_git_cannot_read_falls_back_to_its_own_name() {
    ic_setup codeo-7
    local bin="$root/$current/bin"
    mkdir -p "$bin"
    ln -s "$(command -v bash)" "$bin/bash"
    for t in basename cut sha256sum tr dirname cat; do
        ln -s "$(command -v $t)" "$bin/$t"
    done
    ic_run CODEO_CMD_MODE=1 CODEO_IMAGE_DOCKERFILE_SHA256=bbbbbbbbbbbbbbbb PATH="$bin"
    one_line mismatch
    has "codeo issue 7 --container --rebuild"
}

always_exits_zero() {
    ic_setup codeo-home
    ic_run CODEO_CMD_MODE=1 CODEO_IMAGE_DOCKERFILE_SHA256=bbbbbbbbbbbbbbbb
    ((ic_rc == 0)) || fail "mismatch: exit $ic_rc"
    ic_dir="$root/not-there"
    ic_run CODEO_CMD_MODE=1
    ((ic_rc == 0)) || fail "missing dir: exit $ic_rc: $ic_out"
    [[ $ic_out == "no-dockerfile: "* ]] || fail "missing dir: got '$ic_out'"
}

cases=(
    match
    match_ignores_line_endings
    mismatch_names_both_hashes_and_the_home_fix
    mismatch_in_an_issue_folder_names_the_issue_form
    mismatch_in_another_folder_names_both
    unrecorded_image_in_cmd_mode_is_unverifiable_and_says_a_rebuild_adds_it
    no_cmd_mode_is_other_route
    sandbox_marker_is_other_route
    no_dockerfile_prints_no_dockerfile
    a_worktree_names_the_containers_own_command
    a_folder_git_cannot_read_falls_back_to_its_own_name
    always_exits_zero
)

for current in "${cases[@]}"; do
    "$current"
done

[[ -z $root ]] || rm -rf "$root"

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
