#!/usr/bin/env bash
# Sourced by tests/*.test.sh (not run by tests/run.sh: the name is not *.test.sh). Scrubs caller git
# configuration and repo/override/identity environment variables and isolates git from the host's
# global and system config files (issue #624), so every test file gives the same result whether run
# via tests/run.sh, tests/mac-check.sh, or directly.
#
#   # shellcheck source=git-env.sh
#   source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"
#
# Call codeo_isolate_git_env again if a test case temporarily overrides any GIT_CONFIG_* variable.

codeo_isolate_git_env() {
    local _v
    while IFS= read -r _v; do
        case "$_v" in
            GIT_CONFIG | GIT_CONFIG_* | \
            GIT_DIR | GIT_WORK_TREE | GIT_COMMON_DIR | GIT_INDEX_FILE | \
            GIT_OBJECT_DIRECTORY | GIT_ALTERNATE_OBJECT_DIRECTORIES | \
            GIT_NAMESPACE | GIT_PREFIX | GIT_SUPER_PREFIX | \
            GIT_TEMPLATE_DIR | GIT_CEILING_DIRECTORIES | \
            GIT_DEFAULT_HASH | GIT_DEFAULT_REF_FORMAT | \
            GIT_EXTERNAL_DIFF | GIT_DIFF_OPTS | GIT_ATTR_SOURCE | \
            GIT_SSH | GIT_SSH_COMMAND | GIT_TERMINAL_PROMPT | \
            GIT_AUTHOR_NAME | GIT_AUTHOR_EMAIL | GIT_AUTHOR_DATE | \
            GIT_COMMITTER_NAME | GIT_COMMITTER_EMAIL | GIT_COMMITTER_DATE)
                unset "$_v"
                ;;
        esac
    done < <(compgen -e)
    export GIT_CONFIG_GLOBAL=/dev/null
    export GIT_CONFIG_NOSYSTEM=1
    export GIT_SSH_COMMAND=false
    export GIT_TERMINAL_PROMPT=0
}

codeo_isolate_git_env
