#!/usr/bin/env bash
# Exercises the fingerprint verb of scripts/wiki.sh (and the check that reads its baseline) on a scratch repository with a bare
# origin and the stub agy in tests/fixtures/agy. Split from wiki.test.sh so the two files run in parallel; the setup both
# share is in fixtures/wiki-lib.sh. Calls no real agy and makes no network call. The two cases that bound the walk of ignored files
# count tool runs through wrappers on PATH instead of timing them.
#
#   wiki-fingerprint.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# shellcheck source=fixtures/wiki-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/fixtures/wiki-lib.sh"

# plugin_copy <dest>: makes <dest> a copy of the plugin root without .git, .superpowers, .codeo, docs and tests (the cases that use it
# change the plugin's scripts, hooks, templates and top-level files, never docs or tests, and the fingerprint hashes what is copied); the tree is
# copied from the plugin root once, into $scratch/plugin-pristine, and every call copies that.
plugin_copy() {
    if [[ ! -d "$scratch/plugin-pristine" ]]; then
        mkdir -p "$scratch/plugin-pristine"
        (cd "$plugin_root" && tar --exclude=.git --exclude=.superpowers --exclude=.codeo --exclude=docs --exclude=tests -cf - .) | tar -xf - -C "$scratch/plugin-pristine"
    fi
    mkdir -p "$1"
    cp -a "$scratch/plugin-pristine/." "$1/"
}


# touch_list <file> <verb path>...: writes the stub's list of changes.
touch_list() {
    local f=$1
    shift
    printf '%s\n' "$@" > "$f"
}

# watch_calls: puts logging wrappers for the tools the fingerprint runs first on PATH and empties the log ($scratch/watch/log). A wrapper
# appends "call <tool>" (the hash tools also "arg <argument>" per argument) and execs the real tool. Saves PATH in watch_path.
watch_calls() {
    local bin=$scratch/watch/bin t real
    if [[ ! -d $bin ]]; then
        mkdir -p "$bin"
        for t in sha256sum shasum find git dirname basename cat stat readlink awk sed sort cut tr; do
            real=$(command -v "$t") || continue
            {
                printf '#!/bin/sh\n'
                printf 'echo "call %s" >> "%s"\n' "$t" "$scratch/watch/log"
                case $t in
                    sha256sum | shasum) printf 'for a in "$@"; do echo "arg $a" >> "%s"; done\n' "$scratch/watch/log" ;;
                esac
                printf 'exec "%s" "$@"\n' "$real"
            } > "$bin/$t"
            chmod +x "$bin/$t"
        done
    fi
    : > "$scratch/watch/log"
    watch_path=$PATH
    PATH="$bin:$PATH"
}

# unwatch_calls: restores PATH and sets calls to the number of tool runs logged since watch_calls.
unwatch_calls() {
    PATH=$watch_path
    calls=$(awk '/^call /{n++} END{print n+0}' "$scratch/watch/log")
}

# hashed_matching <extended regex>: prints how many paths given to the hash tools since watch_calls match the regex.
hashed_matching() {
    awk -v re="$1" '/^arg /{p=substr($0,5); if (p ~ re) n++} END{print n+0}' "$scratch/watch/log"
}

fingerprint_check_names_what_agy_changed() {
    local repo origin wbare dir plug case_name line want before pre tpl
    plug="$scratch/plugin-copy"
    tpl=$(cd "$plugin_root/templates" && find . -type f | LC_ALL=C sort | head -n1)
    # shellcheck disable=SC2088
    for case_name in none commit untracked untrackedrewrite state ref tracked repoconfig repohook repoattributes repoexclude globalignore hookspath globalhooks skipworktree assumeunchanged globalhooksinc globalignoreinc globalhooksincif globalhooksincxdg ignoredgitignore nestedrepo gitconfig xdg plugin pluginhooks plugintemplates pluginlink pluginmode pages sources; do
        # Each case starts from the same state: a new repository, a copy of the plugin root without its docs and tests, the git configs and a stage.
        new_repo
        new_wiki
        before=$(wiki_head)
        rm -rf "$plug"
        plugin_copy "$plug"
        printf '[user]\n\tname = Before\n' > "$HOME/.gitconfig"
        mkdir -p "$XDG_CONFIG_HOME/git"
        printf '[user]\n\temail = before@example.com\n' > "$XDG_CONFIG_HOME/git/config"
        dir=$(mktemp -d)
        pre=
        rm -f "$XDG_CONFIG_HOME/git/ignore"
        rm -rf "$scratch/ghooks" "$scratch/gign"
        export GIT_CONFIG_GLOBAL=/dev/null
        case "$case_name" in
            none) line=; want= ;;
            commit) line="commit $repo"; want="the repository's HEAD" ;;
            untracked) line="untracked $repo"; want="the repository's working tree" ;;
            untrackedrewrite) pre="echo mine > $repo/notes.txt"; line="append $repo/notes.txt"; want="the repository's untracked files" ;;
            state) pre="echo .codeo >> $repo/.git/info/exclude; echo first > $repo/.codeo/active"; line="append $repo/.codeo/active"; want="the .codeo directory" ;;
            ref) line="ref $repo"; want="the repository's refs" ;;
            tracked) pre="echo first >> $repo/README.md"; line="append $repo/README.md"; want="the repository's tracked files" ;;
            repoconfig) line="config $repo"; want="the repository's .git/config" ;;
            repohook) line="create $repo/.git/hooks/pre-commit"; want="the repository's git hooks" ;;
            repoattributes) line="create $repo/.git/info/attributes"; want="the repository's .git/info files" ;;
            repoexclude) line="append $repo/.git/info/exclude"; want="the repository's .git/info files" ;;
            globalignore) line="create $repo/agy"$'\n'"create $XDG_CONFIG_HOME/git/ignore"; want="the global git ignore or attributes file" ;;
            hookspath) pre="git -C $repo config core.hooksPath hk; echo hk/ >> $repo/.git/info/exclude; mkdir -p $repo/hk"; line="create $repo/hk/pre-push"; want="the repository's git hooks" ;;
            globalhooks) pre="mkdir -p $scratch/ghooks; printf '[core]\n\thooksPath = $scratch/ghooks\n' > $scratch/gcfg; export GIT_CONFIG_GLOBAL=$scratch/gcfg"; line="create $scratch/ghooks/post-checkout"; want="the global git hooks directory" ;;
            skipworktree) pre="git -C $repo update-index --skip-worktree README.md"; line="append $repo/README.md"; want="the repository's index flags or the tracked files they hide" ;;
            assumeunchanged) pre="git -C $repo update-index --assume-unchanged README.md"; line="append $repo/README.md"; want="the repository's index flags or the tracked files they hide" ;;
            globalhooksinc) pre="mkdir -p $scratch/ghooks; printf '[core]\n\thooksPath = $scratch/ghooks\n' > $scratch/ginc; printf '[include]\n\tpath = $scratch/ginc\n' > $scratch/gcfg; export GIT_CONFIG_GLOBAL=$scratch/gcfg"; line="create $scratch/ghooks/post-checkout"; want="the global git hooks directory" ;;
            globalignoreinc) pre="printf '[core]\n\texcludesFile = $scratch/gign\n' > $scratch/ginc; printf '[include]\n\tpath = $scratch/ginc\n' > $scratch/gcfg; export GIT_CONFIG_GLOBAL=$scratch/gcfg"; line="create $repo/agy"$'\n'"create $scratch/gign"; want="the global git ignore or attributes file" ;;
            globalhooksincif) pre="mkdir -p $scratch/ghooks; printf '[core]\n\thooksPath = $scratch/ghooks\n' > $scratch/ginc; printf '[includeIf \"gitdir:$repo/\"]\n\tpath = $scratch/ginc\n' > $scratch/gcfg; export GIT_CONFIG_GLOBAL=$scratch/gcfg"; line="create $scratch/ghooks/post-checkout"; want="the global git hooks directory" ;;
            globalhooksincxdg) pre="mkdir -p $scratch/ghooks; printf '[core]\n\thooksPath = $scratch/ghooks\n' > $scratch/ginc; printf '[include]\n\tpath = $scratch/ginc\n' >> $XDG_CONFIG_HOME/git/config; unset GIT_CONFIG_GLOBAL"; line="create $scratch/ghooks/post-checkout"; want="the global git hooks directory" ;;
            ignoredgitignore) pre="mkdir -p $repo/docs/sub; printf '*\n' > $repo/docs/sub/.gitignore"; line="create $repo/docs/sub/CLAUDE.md"; want="the repository's untracked files" ;;
            nestedrepo) pre="git init -q $repo/vendor; echo one > $repo/vendor/a.txt"; line="append $repo/vendor/a.txt"; want="the repository's untracked files" ;;
            gitconfig) line="append $HOME/.gitconfig"; want='~/.gitconfig' ;;
            xdg) line="append $XDG_CONFIG_HOME/git/config"; want="the XDG git config" ;;
            plugin) line="append $plug/scripts/wiki.sh"; want="the plugin's files" ;;
            pluginhooks) line="create $plug/hooks/agy-added.sh"; want="the plugin's files" ;;
            plugintemplates) line="append $plug/templates/$tpl"; want="the plugin's files" ;;
            pluginlink) line="symlink $plug/agy-link"; want="the plugin's files" ;;
            pluginmode) line="chmod $plug/README.md"; want="the plugin's files" ;;
            pages) line="append $dir/pages.md"; want="the staged page list" ;;
            sources) line="append $dir/source-readme.md"; want="the staged source files" ;;
        esac
        [[ -z "$pre" ]] || eval "$pre"
        run_wiki stage "$dir" --fresh
        assert_eq "$case_name stage-exit" 0 "$rc"
        wiki_script=$plug/scripts/wiki.sh run_wiki fingerprint "$scratch/fp" "$dir"
        assert_eq "$case_name fingerprint-exit" 0 "$rc"
        assert_eq "$case_name fingerprint-prints-its-lines" "$(< "$scratch/fp")" "$out"
        assert_eq "$case_name fingerprint-stderr-silent" "" "$err"
        touch_list "$scratch/touch" ${line:+"$line"}
        AGY_STUB_MODE=pages-touch AGY_STUB_TOUCH=$scratch/touch run_wiki generate --allow-unconfined "$dir"
        assert_eq "$case_name generate-exit" 0 "$rc"
        wiki_script=$plug/scripts/wiki.sh run_wiki fingerprint-check "$scratch/fp" "$dir"
        if [[ -z "$want" ]]; then
            assert_eq "$case_name check-exit" 0 "$rc"
            assert_eq "$case_name check-silent" "" "$out$err"
        else
            assert_eq "$case_name check-exit" 22 "$rc"
            assert_eq "$case_name check-line" "codeo: agy changed $want outside its scratch copy" "$err"
            assert_eq "$case_name check-out" "" "$out"
        fi
        assert_eq "$case_name nothing-pushed" "$before" "$(wiki_head)"
        rm -rf "$dir"
    done
    rm -rf "$plug" "$scratch/ghooks" "$scratch/gcfg" "$scratch/ginc" "$scratch/gign"
    export GIT_CONFIG_GLOBAL=/dev/null
    rm -f "$HOME/.gitconfig" "$XDG_CONFIG_HOME/git/config" "$XDG_CONFIG_HOME/git/ignore"
}

fingerprint_takes_the_plugin_root_from_the_script_not_the_environment() {
    local repo origin dir
    new_repo
    dir=$(mktemp -d)
    run_wiki stage "$dir" --fresh
    run_wiki fingerprint "$scratch/fp-own" "$dir"
    mkdir -p "$scratch/stray-root"
    echo different > "$scratch/stray-root/file"
    CLAUDE_PLUGIN_ROOT=$scratch/stray-root run_wiki fingerprint "$scratch/fp-stray" "$dir"
    assert_eq stray-exit 0 "$rc"
    assert_eq stray-plugin-item "$(grep '^plugin' "$scratch/fp-own")" "$(grep '^plugin' "$scratch/fp-stray")"
    CLAUDE_PLUGIN_ROOT=$scratch/stray-root run_wiki fingerprint-check "$scratch/fp-own" "$dir"
    assert_eq stray-check-exit 0 "$rc"
    rm -rf "$dir" "$scratch/stray-root"
}

fingerprint_watches_untracked_contents_and_the_state_directory() {
    local repo origin dir
    new_repo
    dir=$(mktemp -d)
    echo mine > "$repo/notes.txt"
    mkdir -p "$repo/.claude"
    echo ".codeo/active" >> "$repo/.git/info/exclude"
    echo first > "$repo/.codeo/active"
    run_wiki stage "$dir" --fresh
    run_wiki fingerprint "$scratch/fp-u" "$dir"
    assert_eq has-untracked 1 "$(grep -c '^untracked	' "$scratch/fp-u")"
    assert_eq has-state 1 "$(grep -c '^state	' "$scratch/fp-u")"
    run_wiki fingerprint-check "$scratch/fp-u" "$dir"
    assert_eq unchanged-exit 0 "$rc"
    printf '{}\n' > "$repo/.claude/settings.local.json"
    run_wiki fingerprint-check "$scratch/fp-u" "$dir"
    assert_eq settings-local-exit 0 "$rc"
    echo again >> "$repo/notes.txt"
    run_wiki fingerprint-check "$scratch/fp-u" "$dir"
    assert_eq untracked-exit 22 "$rc"
    assert_eq untracked-line "codeo: agy changed the repository's untracked files outside its scratch copy" "$err"
    echo mine > "$repo/notes.txt"
    echo second > "$repo/.codeo/active"
    run_wiki fingerprint-check "$scratch/fp-u" "$dir"
    assert_eq state-exit 22 "$rc"
    assert_eq state-line "codeo: agy changed the .codeo directory outside its scratch copy" "$err"
    echo first > "$repo/.codeo/active"
    run_wiki fingerprint-check "$scratch/fp-u" "$dir"
    assert_eq restored-exit 0 "$rc"
    rm -rf "$dir"
}

fingerprint_is_stable_when_nothing_changes() {
    local repo origin dir
    new_repo
    dir=$(mktemp -d)
    run_wiki stage "$dir" --fresh
    run_wiki fingerprint "$scratch/fp-a" "$dir"
    run_wiki fingerprint "$scratch/fp-b" "$dir"
    assert_eq same "$(< "$scratch/fp-a")" "$(< "$scratch/fp-b")"
    assert_eq lines 21 "$(wc -l < "$scratch/fp-a" | tr -d ' ')"
    rm -rf "$dir"
}

fingerprint_check_needs_its_file_and_the_stage() {
    local repo origin dir
    new_repo
    dir=$(mktemp -d)
    run_wiki fingerprint-check "$scratch/no-such-fingerprint" "$dir"
    assert_eq exit 2 "$rc"
    assert_eq line "codeo: no fingerprint to compare with: $scratch/no-such-fingerprint" "$err"
    run_wiki fingerprint "$scratch/fp-usage"
    assert_eq usage 2 "$rc"
    rm -rf "$dir"
}

fingerprint_ignores_the_refs_git_updates_by_itself() {
    local repo origin dir
    new_repo
    dir=$(mktemp -d)
    run_wiki stage "$dir" --fresh
    run_wiki fingerprint "$scratch/fp-r" "$dir"
    assert_eq fingerprint-exit 0 "$rc"
    # The live-signal beat of a web session, an editor's autofetch and a prefetch move these with no agy involved.
    git -C "$repo" update-ref refs/remotes/origin/codeo-live/12/me/box HEAD
    git -C "$repo" update-ref refs/remotes/origin/main HEAD
    git -C "$repo" update-ref refs/codeo/live/12/me/box HEAD
    run_wiki fingerprint-check "$scratch/fp-r" "$dir"
    assert_eq remote-and-codeo-refs-exit 0 "$rc"
    assert_eq remote-and-codeo-refs-silent "" "$out$err"
    # A branch, a tag, the stash ref and a replace ref are what agy could use against the step.
    git -C "$repo" update-ref refs/heads/planted HEAD
    run_wiki fingerprint-check "$scratch/fp-r" "$dir"
    assert_eq branch-exit 22 "$rc"
    assert_eq branch-line "codeo: agy changed the repository's refs outside its scratch copy" "$err"
    git -C "$repo" update-ref -d refs/heads/planted
    printf 'x\n' >> "$repo/README.md"
    git -C "$repo" stash -q
    run_wiki fingerprint-check "$scratch/fp-r" "$dir"
    assert_eq stash-exit 22 "$rc"
    assert_eq stash-line "codeo: agy changed the repository's refs outside its scratch copy" "$err"
    git -C "$repo" stash drop -q
    run_wiki fingerprint-check "$scratch/fp-r" "$dir"
    assert_eq branch-gone-exit 0 "$rc"
    git -C "$repo" tag planted-tag
    run_wiki fingerprint-check "$scratch/fp-r" "$dir"
    assert_eq tag-exit 22 "$rc"
    assert_eq tag-line "codeo: agy changed the repository's refs outside its scratch copy" "$err"
    git -C "$repo" tag -d planted-tag > /dev/null
    git -C "$repo" update-ref refs/replace/0123456789012345678901234567890123456789 HEAD
    run_wiki fingerprint-check "$scratch/fp-r" "$dir"
    assert_eq replace-exit 22 "$rc"
    rm -rf "$dir"
}

fingerprint_prints_its_lines_and_check_takes_them_as_text() {
    local repo origin dir text
    new_repo
    dir=$(mktemp -d)
    run_wiki stage "$dir" --fresh
    run_wiki fingerprint "$scratch/fp-t" "$dir"
    assert_eq exit 0 "$rc"
    assert_eq stdout-is-the-file "$(< "$scratch/fp-t")" "$out"
    assert_eq stderr-empty "" "$err"
    text=$out
    run_wiki fingerprint-check --baseline-text "$text" "$dir"
    assert_eq text-exit 0 "$rc"
    assert_eq text-silent "" "$out$err"
    run_wiki fingerprint-check - "$dir" < "$scratch/fp-t"
    assert_eq stdin-exit 0 "$rc"
    assert_eq stdin-silent "" "$out$err"
    printf 'x\n' >> "$repo/README.md"
    run_wiki fingerprint-check --baseline-text "$text" "$dir"
    assert_eq text-changed-exit 22 "$rc"
    assert_eq text-changed-line "codeo: agy changed the repository's working tree outside its scratch copy" "$err"
    run_wiki fingerprint-check --baseline-text "" "$dir"
    assert_eq text-empty-exit 2 "$rc"
    assert_eq text-empty-line "codeo: no fingerprint to compare with: the baseline text" "$err"
    rm -rf "$dir"
}

fingerprint_fails_when_git_cannot_read_the_project() {
    local repo origin dir
    new_repo
    dir=$(mktemp -d)
    mkdir -p "$scratch/not-a-repo"
    rc=0
    (cd "$scratch/not-a-repo" && bash "$script" fingerprint "$scratch/fp-bad" "$dir" > "$scratch/o" 2> "$scratch/e") || rc=$?
    assert_eq no-repo-exit 1 "$rc"
    assert_eq no-repo-line "codeo: not inside a git repository" "$(< "$scratch/e")"
    assert_eq no-repo-no-file no "$([[ -e "$scratch/fp-bad" ]] && echo yes || echo no)"
    rc=0
    (cd "$repo" && GIT_DIR="$scratch/not-a-git-dir" bash "$script" fingerprint "$scratch/fp-bad" "$dir" > "$scratch/o" 2> "$scratch/e") || rc=$?
    assert_eq bad-gitdir-exit 1 "$rc"
    assert_eq bad-gitdir-one-codeo-line 1 "$(grep -c '^codeo: ' "$scratch/e" || true)"
    assert_eq bad-gitdir-only-line 1 "$(wc -l < "$scratch/e" | tr -d ' ')"
    rm -rf "$dir"
}

fingerprint_follows_worktrees_includes_and_the_system_config() {
    local repo origin dir main wt case_name want sys
    new_repo
    main=$repo
    wt="$scratch/wt-fp"
    git -C "$main" worktree add -q "$wt" -b wt-fp
    cp "$main/.codeo/config.json" "$wt/.codeo/config.json" 2> /dev/null || { mkdir -p "$wt/.codeo" && cp "$main/.codeo/config.json" "$wt/.codeo/config.json"; }
    sys="$scratch/sysconfig"
    unset GIT_CONFIG_NOSYSTEM
    for case_name in worktree-config worktree-hook worktree-info repo-include global-include system; do
        printf '[user]\n\tname = Before\n' > "$scratch/inc.cfg"
        printf '[user]\n\temail = before@example.com\n' > "$sys"
        git -C "$main" config --unset-all include.path || true
        case "$case_name" in
            repo-include) git -C "$main" config include.path "$scratch/inc.cfg" ;;
        esac
        export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM="$sys"
        case "$case_name" in
            global-include)
                printf '[include]\n\tpath = %s\n' "$scratch/inc.cfg" > "$scratch/global.cfg"
                export GIT_CONFIG_GLOBAL="$scratch/global.cfg"
                ;;
        esac
        repo=$wt
        dir=$(mktemp -d)
        run_wiki stage "$dir" --fresh
        assert_eq "$case_name stage-exit" 0 "$rc"
        run_wiki fingerprint "$scratch/fp-w" "$dir"
        assert_eq "$case_name fingerprint-exit" 0 "$rc"
        case "$case_name" in
            worktree-config) git -C "$main" config test.key value; want="the repository's .git/config" ;;
            worktree-hook) printf '#!/bin/sh\n' > "$main/.git/hooks/pre-commit"; want="the repository's git hooks" ;;
            worktree-info) printf 'planted\n' >> "$main/.git/info/exclude"; want="the repository's .git/info files" ;;
            repo-include) printf '[user]\n\tname = After\n' > "$scratch/inc.cfg"; want="the repository's .git/config" ;;
            global-include) printf '[user]\n\tname = After\n' > "$scratch/inc.cfg"; want="the global git config" ;;
            system) printf '[user]\n\temail = after@example.com\n' > "$sys"; want="the system git config" ;;
        esac
        run_wiki fingerprint-check "$scratch/fp-w" "$dir"
        assert_eq "$case_name check-exit" 22 "$rc"
        assert_eq "$case_name check-line" "codeo: agy changed $want outside its scratch copy" "$err"
        repo=$main
        rm -f "$main/.git/hooks/pre-commit"
        git -C "$main" config --unset test.key || true
        : > "$main/.git/info/exclude"
        rm -rf "$dir"
    done
    git -C "$main" config --unset-all include.path || true
    git -C "$main" worktree remove --force "$wt"
    export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
    unset GIT_CONFIG_SYSTEM
}

fingerprint_ends_with_a_digest_of_its_other_lines() {
    local repo origin dir want
    new_repo
    dir=$(mktemp -d)
    run_wiki stage "$dir" --fresh
    run_wiki fingerprint "$scratch/fp-d" "$dir"
    assert_eq exit 0 "$rc"
    assert_eq lines 21 "$(wc -l <<< "$out" | tr -d ' ')"
    assert_eq last-key digest "$(tail -n1 <<< "$out" | cut -f1)"
    want=$(head -n20 <<< "$out" | sha256sum | cut -d' ' -f1)
    assert_eq digest-value "$want" "$(tail -n1 <<< "$out" | cut -f2)"
    assert_eq file-holds-the-digest "$out" "$(< "$scratch/fp-d")"
    rm -rf "$dir"
}

fingerprint_check_refuses_a_baseline_it_cannot_read() {
    local repo origin dir text spaced truncated typo first
    new_repo
    dir=$(mktemp -d)
    run_wiki stage "$dir" --fresh
    run_wiki fingerprint "$scratch/fp-u" "$dir"
    text=$out
    run_wiki fingerprint-check --baseline-text "nonsense" "$dir"
    assert_eq nonsense-exit 2 "$rc"
    assert_eq nonsense-one-line 1 "$(wc -l <<< "$err" | tr -d ' ')"
    assert_eq nonsense-prefix "codeo: " "${err:0:7}"
    assert_eq nonsense-out "" "$out"
    truncated=$(head -n7 <<< "$text")
    run_wiki fingerprint-check --baseline-text "$truncated" "$dir"
    assert_eq truncated-exit 2 "$rc"
    assert_eq truncated-one-line 1 "$(wc -l <<< "$err" | tr -d ' ')"
    # The lines are the same with spaces for the tabs, even a run of them; the digest line is part of them.
    spaced=$(sed -e 's/\t/ /' <<< "$text")
    run_wiki fingerprint-check --baseline-text "$spaced" "$dir"
    assert_eq spaced-exit 0 "$rc"
    assert_eq spaced-silent "" "$out$err"
    spaced=$(sed -e 's/\t/   /' <<< "$text")
    run_wiki fingerprint-check --baseline-text "$spaced" "$dir"
    assert_eq wide-spaced-exit 0 "$rc"
    # A baseline without its digest line is complete too.
    run_wiki fingerprint-check --baseline-text "$(head -n20 <<< "$text")" "$dir"
    assert_eq no-digest-exit 0 "$rc"
    # A complete file baseline and the standard input still work.
    run_wiki fingerprint-check "$scratch/fp-u" "$dir"
    assert_eq file-exit 0 "$rc"
    run_wiki fingerprint-check - "$dir" < "$scratch/fp-u"
    assert_eq stdin-exit 0 "$rc"
    # A duplicate key, an unknown key and a value that is not 64 hex characters are each unreadable.
    run_wiki fingerprint-check --baseline-text "$text"$'\n'"$(sed -n 3p <<< "$text")" "$dir"
    assert_eq duplicate-exit 2 "$rc"
    run_wiki fingerprint-check --baseline-text "$text"$'\nextra\t'"$(printf '0%.0s' {1..64})" "$dir"
    assert_eq unknown-exit 2 "$rc"
    run_wiki fingerprint-check --baseline-text "${text/$'\nstatus\t'/$'\nstatus\t0'}" "$dir"
    assert_eq long-value-exit 2 "$rc"
    run_wiki fingerprint-check --baseline-text "$(sed -e 's/^refs\t.*/refs\tnothex/' <<< "$text")" "$dir"
    assert_eq short-value-exit 2 "$rc"
    # A one-character typo in a hash, with the digest line present, is a mistyped baseline, not a change.
    first=$(sed -n 1p <<< "$text")
    typo=${text/$first/${first%?}$([[ "${first: -1}" == a ]] && echo b || echo a)}
    run_wiki fingerprint-check --baseline-text "$typo" "$dir"
    assert_eq typo-exit 2 "$rc"
    assert_eq typo-line "codeo: the baseline was mistyped — its digest line does not match its other lines (the baseline text)" "$err"
    # A real change is still 22, on the printed lines and on the same lines retyped with spaces.
    printf 'x\n' >> "$repo/README.md"
    run_wiki fingerprint-check --baseline-text "$text" "$dir"
    assert_eq changed-exit 22 "$rc"
    assert_eq changed-line "codeo: agy changed the repository's working tree outside its scratch copy" "$err"
    run_wiki fingerprint-check --baseline-text "$(sed -e 's/\t/ /' <<< "$text")" "$dir"
    assert_eq changed-spaced-exit 22 "$rc"
    assert_eq changed-spaced-line "codeo: agy changed the repository's working tree outside its scratch copy" "$err"
    rm -rf "$dir"
}

fingerprint_leaves_out_the_one_permission_prompt_file() {
    local repo origin dir
    new_repo
    dir=$(mktemp -d)
    run_wiki stage "$dir" --fresh
    run_wiki fingerprint "$scratch/fp-c" "$dir"
    # A "don't ask again" answer writes this file into the project, with no agy involved.
    mkdir -p "$repo/.claude"
    printf '{}\n' > "$repo/.claude/settings.local.json"
    run_wiki fingerprint-check "$scratch/fp-c" "$dir"
    assert_eq settings-local-exit 0 "$rc"
    assert_eq settings-local-silent "" "$out$err"
    printf '{"x":1}\n' > "$repo/.claude/settings.local.json"
    run_wiki fingerprint-check "$scratch/fp-c" "$dir"
    assert_eq settings-local-edited-exit 0 "$rc"
    # Any other file under .claude, or anywhere, still counts.
    printf 'x\n' > "$repo/.claude/other.json"
    run_wiki fingerprint-check "$scratch/fp-c" "$dir"
    assert_eq other-claude-exit 22 "$rc"
    assert_eq other-claude-line "codeo: agy changed the repository's working tree outside its scratch copy" "$err"
    rm -f "$repo/.claude/other.json"
    printf 'x\n' > "$repo/stray.txt"
    run_wiki fingerprint-check "$scratch/fp-c" "$dir"
    assert_eq stray-exit 22 "$rc"
    rm -rf "$dir"
}

fingerprint_watches_symlinks_under_the_state_directory() {
    local repo origin dir other
    new_repo
    dir=$(mktemp -d)
    echo ".codeo" >> "$repo/.git/info/exclude"
    run_wiki stage "$dir" --fresh
    run_wiki fingerprint "$scratch/fp-l" "$dir"
    ln -s /etc/hostname "$repo/.codeo/link"
    run_wiki fingerprint-check "$scratch/fp-l" "$dir"
    assert_eq new-link-exit 22 "$rc"
    assert_eq new-link-line "codeo: agy changed the .codeo directory outside its scratch copy" "$err"
    run_wiki fingerprint "$scratch/fp-l" "$dir"
    rm -f "$repo/.codeo/link"
    ln -s /etc/passwd "$repo/.codeo/link"
    run_wiki fingerprint-check "$scratch/fp-l" "$dir"
    assert_eq retarget-exit 22 "$rc"
    rm -f "$repo/.codeo/link"
    # A .codeo that is itself a link is hashed by its target.
    run_wiki fingerprint "$scratch/fp-l" "$dir"
    other=$(mktemp -d -p "$scratch")
    cp -R "$repo/.codeo/." "$other/"
    rm -rf "$repo/.codeo"
    ln -s "$other" "$repo/.codeo"
    run_wiki fingerprint-check "$scratch/fp-l" "$dir"
    assert_eq root-link-exit 22 "$rc"
    assert_eq root-link-line "codeo: agy changed the .codeo directory outside its scratch copy" "$err"
    rm -rf "$dir"
}

fingerprint_leaves_ignored_files_out_when_the_plugin_root_is_the_project() {
    local repo origin dir
    new_repo
    cp -R "$plugin_root/scripts" "$plugin_root/lib" "$repo/"
    printf 'ignored.log\nnode_modules/\n' > "$repo/.gitignore"
    git -C "$repo" add scripts lib .gitignore
    git -C "$repo" commit -q -m "the plugin is the project"
    dir=$(mktemp -d)
    wiki_script=$repo/scripts/wiki.sh run_wiki stage "$dir" --fresh
    wiki_script=$repo/scripts/wiki.sh run_wiki fingerprint "$scratch/fp-p" "$dir"
    assert_eq fingerprint-exit 0 "$rc"
    mkdir -p "$repo/.claude" "$repo/node_modules/x"
    printf '{}\n' > "$repo/.claude/settings.local.json"
    echo log > "$repo/ignored.log"
    echo dep > "$repo/node_modules/x/i.js"
    wiki_script=$repo/scripts/wiki.sh run_wiki fingerprint-check "$scratch/fp-p" "$dir"
    assert_eq ignored-and-settings-exit 0 "$rc"
    assert_eq ignored-and-settings-silent "" "$out$err"
    echo more >> "$repo/ignored.log"
    echo more >> "$repo/node_modules/x/i.js"
    printf '{"x":1}\n' > "$repo/.claude/settings.local.json"
    wiki_script=$repo/scripts/wiki.sh run_wiki fingerprint-check "$scratch/fp-p" "$dir"
    assert_eq silent-exit 0 "$rc"
    assert_eq silent "" "$out$err"
    # A tracked file of the plugin still counts.
    echo '# changed' >> "$repo/scripts/wiki.sh"
    wiki_script=$repo/scripts/wiki.sh run_wiki fingerprint-check "$scratch/fp-p" "$dir"
    assert_eq tracked-exit 22 "$rc"
    rm -rf "$dir"
}

fingerprint_with_thousands_of_ignored_files_is_fast_and_blind_to_them() {
    local repo origin dir i
    new_repo
    cp -R "$plugin_root/scripts" "$plugin_root/lib" "$repo/"
    printf '*.log\n' > "$repo/.gitignore"
    git -C "$repo" add scripts lib .gitignore
    git -C "$repo" commit -q -m "the plugin is the project"
    for ((i = 0; i < 2000; i++)); do echo "$i" > "$repo/ignored-$i.log"; done
    dir=$(mktemp -d)
    wiki_script=$repo/scripts/wiki.sh run_wiki stage "$dir" --fresh
    watch_calls
    wiki_script=$repo/scripts/wiki.sh run_wiki fingerprint "$scratch/fp-big" "$dir"
    unwatch_calls
    assert_eq fingerprint-exit 0 "$rc"
    assert_eq watched yes "$(grep -q '^call git$' "$scratch/watch/log" && echo yes || echo no)"
    # 2000 ignored files: a process per file is over 2000 runs; one awk pass over git's list is about 120 whatever their number.
    assert_eq calls-bounded yes "$( ((calls <= 1000)) && echo yes || echo no)"
    echo more >> "$repo/ignored-7.log"
    echo new > "$repo/ignored-new.log"
    wiki_script=$repo/scripts/wiki.sh run_wiki fingerprint-check "$scratch/fp-big" "$dir"
    assert_eq ignored-exit 0 "$rc"
    echo new > "$repo/plain.txt"
    wiki_script=$repo/scripts/wiki.sh run_wiki fingerprint-check "$scratch/fp-big" "$dir"
    assert_eq plain-exit 22 "$rc"
    rm -rf "$dir"
}

fingerprint_notices_an_index_flag_set_after_the_baseline() {
    local repo origin dir flag
    for flag in --skip-worktree --assume-unchanged; do
        new_repo
        dir=$(mktemp -d)
        run_wiki stage "$dir" --fresh
        run_wiki fingerprint "$scratch/fp-i" "$dir"
        git -C "$repo" update-index "$flag" README.md
        run_wiki fingerprint-check "$scratch/fp-i" "$dir"
        assert_eq "$flag exit" 22 "$rc"
        assert_eq "$flag line" "codeo: agy changed the repository's index flags or the tracked files they hide outside its scratch copy" "$err"
        rm -rf "$dir"
    done
}

fingerprint_bounds_the_walk_of_ignored_ignore_files() {
    local repo origin dir i
    new_repo
    dir=$(mktemp -d)
    # A self-ignoring virtual environment: 5000 files, none of them one git or Claude Code acts on by name.
    mkdir -p "$repo/.venv/lib"
    printf '*\n' > "$repo/.venv/.gitignore"
    # The fingerprint reads only the names of ignored paths, never their contents or stat data, so empty files do.
    # The names go through the printf builtin into xargs: one touch with thousands of paths would exceed the exec argument limit (256 KB on macOS).
    printf '%s\0' "$repo"/.venv/lib/f{0..4999}.py | xargs -0 touch
    # A build tree with 300 ignored .gitignore files.
    mkdir -p "$repo"/build/d{0..299}
    for ((i = 0; i < 300; i++)); do printf '*\n' > "$repo/build/d$i/.gitignore"; done
    printf '%s\0' "$repo"/build/d{0..299}/o{0..9}.txt | xargs -0 touch
    run_wiki stage "$dir" --fresh
    watch_calls
    run_wiki fingerprint "$scratch/fp-v" "$dir"
    unwatch_calls
    assert_eq fingerprint-exit 0 "$rc"
    assert_eq watched yes "$(grep -q '^call git$' "$scratch/watch/log" && echo yes || echo no)"
    # 8301 ignored files: a process per file is over 8000 runs; the bounded walk is about 1000 (three per ignored .gitignore).
    assert_eq calls-bounded yes "$( ((calls <= 4000)) && echo yes || echo no)"
    assert_eq hashed-ignored 0 "$(hashed_matching "^$repo/(\.venv/lib/f[0-9]+\.py|build/d[0-9]+/o[0-9]+\.txt)\$")"
    echo more >> "$repo/.venv/lib/f7.py"
    echo more >> "$repo/build/d5/o3.txt"
    run_wiki fingerprint-check "$scratch/fp-v" "$dir"
    assert_eq content-exit 0 "$rc"
    # What git or Claude Code acts on by name, and the ignore files themselves, are still watched.
    echo planted > "$repo/.venv/lib/CLAUDE.md"
    run_wiki fingerprint-check "$scratch/fp-v" "$dir"
    assert_eq named-exit 22 "$rc"
    rm "$repo/.venv/lib/CLAUDE.md"
    echo '!x' >> "$repo/build/d9/.gitignore"
    run_wiki fingerprint-check "$scratch/fp-v" "$dir"
    assert_eq ignorefile-exit 22 "$rc"
    rm -rf "$dir"
}
for c in fingerprint_is_stable_when_nothing_changes fingerprint_takes_the_plugin_root_from_the_script_not_the_environment fingerprint_watches_untracked_contents_and_the_state_directory fingerprint_check_names_what_agy_changed fingerprint_check_needs_its_file_and_the_stage fingerprint_ignores_the_refs_git_updates_by_itself fingerprint_prints_its_lines_and_check_takes_them_as_text fingerprint_fails_when_git_cannot_read_the_project fingerprint_follows_worktrees_includes_and_the_system_config fingerprint_ends_with_a_digest_of_its_other_lines fingerprint_check_refuses_a_baseline_it_cannot_read fingerprint_leaves_out_the_one_permission_prompt_file fingerprint_watches_symlinks_under_the_state_directory fingerprint_leaves_ignored_files_out_when_the_plugin_root_is_the_project fingerprint_with_thousands_of_ignored_files_is_fast_and_blind_to_them fingerprint_notices_an_index_flag_set_after_the_baseline fingerprint_bounds_the_walk_of_ignored_ignore_files; do
    case_desc=$c
    "$c"
done

# The record of an agy run lives in the git directory, outside what the fingerprint watches: a real review.sh run wiki
# (through wiki.sh generate) that records a line must not fail the check.
fingerprint_survives_agy_run() {
    local repo origin wbare dir record
    new_repo
    new_wiki
    dir=$(mktemp -d)
    run_wiki stage "$dir" --fresh
    assert_eq stage-exit 0 "$rc"
    run_wiki fingerprint "$scratch/fp-agy" "$dir"
    assert_eq fingerprint-exit 0 "$rc"
    AGY_STUB_MODE=pages run_wiki generate --allow-unconfined "$dir"
    assert_eq generate-exit 0 "$rc"
    record=$(cd "$repo/.git" && pwd -P)/codeo/agy-runs.jsonl
    assert_eq "the run was recorded" 1 "$(wc -l < "$record" 2> /dev/null | tr -d ' ')"
    assert_eq "recorded point" wiki "$(jq -r .point "$record")"
    run_wiki fingerprint-check "$scratch/fp-agy" "$dir"
    assert_eq check-exit 0 "$rc"
    assert_eq check-silent "" "$out$err"
    rm -rf "$dir"
}
case_desc=fingerprint_survives_agy_run
fingerprint_survives_agy_run

if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
