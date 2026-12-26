#!/usr/bin/env bash
# Exercises the wiki point of scripts/review.sh with the stub in tests/fixtures/agy: the manifest, the
# pages answer, the stub's argv and working directory, containment (agy is handed neither the
# repository nor the wiki clone), the exit codes for a pages answer of the wrong shape, and the guards.
# Calls no real agy and makes no network call.
#
#   review-wiki.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
export HOME="$scratch/home"
# The exit-14 runs keep a diagnostic log in TMPDIR: keep them out of the machine's own.
export TMPDIR="$scratch/tmp"
mkdir -p "$HOME" "$TMPDIR"
export CODEO_CROSS_ENGINE=1

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/review.sh"
mkdir -p "$scratch/stubbin"
printf '#!/usr/bin/env bash\nexec "%s" "$@"\n' "$plugin_root/tests/fixtures/agy/stub-agy.sh" > "$scratch/stubbin/stub-agy"
chmod +x "$scratch/stubbin/stub-agy"
stub="stub-agy"
# shellcheck source=fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"
PATH="$scratch/stubbin:$(path_without "$scratch/realpath" agy)"
export PATH

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}

# new_repo <command>: a scratch repo whose review.agy.command is <command>; sets repo, work (input files
# outside the repo) and log.
new_repo() {
    repo=$(mktemp -d -p "$scratch")
    git -C "$repo" -c init.defaultBranch=main init -q
    mkdir "$repo/.codeo"
    jq -n --arg c "$1" '{schema: 1, repo: {owner: "o", name: "n"}, baseBranch: "main", review: {agy: {command: $c}}}' > "$repo/.codeo/config.json"
    work=$(mktemp -d -p "$scratch")
    log="$work/log"
    : > "$log"
    echo "# facts" > "$work/source-a.md"
    echo "# pages" > "$work/pages.md"
}

# run_split <args>...: runs review.sh in $repo; sets out, err, rc.
run_split() {
    rc=0
    (cd "$repo" && bash "$script" "$@" > "$scratch/o" 2> "$scratch/e") || rc=$?
    out=$(< "$scratch/o")
    err=$(< "$scratch/e")
}

manifest_prints_the_files_and_never_calls_agy() {
    local repo work log
    new_repo "$stub"
    AGY_STUB_MODE=pages AGY_STUB_LOG=$log run_split manifest wiki "$work/source-a.md" "$work/pages.md"
    assert_eq exit 0 "$rc"
    assert_eq head "review: sending to agy (wiki):" "$(head -n1 <<< "$out")"
    assert_eq file "review:   source-a.md  8 bytes" "$(sed -n 2p <<< "$out")"
    assert_eq total "review:   total 16 bytes" "$(grep '^review:   total' <<< "$out")"
    assert_eq mode "review:   agy mode: plan" "$(tail -n1 <<< "$out")"
    assert_eq log "" "$(cat "$log")"
}

run_prints_the_pages_and_runs_in_plan_mode_outside_the_repo() {
    local repo work log cwd
    new_repo "$stub"
    AGY_STUB_MODE=pages AGY_STUB_LOG=$log run_split run wiki "$work/source-a.md" "$work/pages.md"
    assert_eq exit 0 "$rc"
    assert_eq pages 2 "$(jq '.pages | length' <<< "$out")"
    assert_eq summary "Two pages." "$(jq -r .summary <<< "$out")"
    assert_eq mode-flag $'--mode\nplan' "$(grep -x -A1 -e '--mode' "$log" | head -n2)"
    assert_eq schema yes "$(grep -q 'pages' <<< "$(grep -A1 -x -e '--json-schema' "$log")" && echo yes || echo no)"
    assert_eq prompt yes "$([[ "$(cat "$log")" == *"user wiki"* ]] && echo yes || echo no)"
    cwd=$(head -n1 "$log")
    case "$cwd/" in
        "$(cd "$repo" && pwd -P)"/*) assert_eq cwd-outside-repo yes no ;;
    esac
    assert_eq cwd-listing $'.\n./input\n./input/pages.md\n./input/source-a.md' "$(sed -n '/^\.$/,$p' "$log")"
}

# This only shows that the paths are not handed over: the stub is tried with the relative names a page or a clone
# would have from its working directory, which says nothing about an absolute path. What happens when agy does change
# something it can reach is wiki.sh's: fingerprint_check_names_what_agy_changed and
# generate_cannot_plant_what_the_fresh_clone_would_push in tests/wiki.test.sh.
containment_agy_is_handed_neither_the_repo_nor_the_wiki_clone() {
    local repo work log wiki before after
    new_repo "$stub"
    echo "tracked" > "$repo/README.md"
    wiki="$work/wiki-clone"
    mkdir -p "$wiki"
    echo "Home" > "$wiki/Home.md"
    # What a misbehaving agy could reach is what codeo hands it: its working directory. It gets
    # neither path, so it tries the names a page or a clone would have, relative to where it is.
    {
        echo "README.md"
        echo "Home.md"
        echo "New.md"
        echo ".codeo/config.json"
        echo "repo/README.md"
        echo "wiki/Home.md"
        echo "../README.md"
        echo "../wiki-clone/Home.md"
        echo "input/source-a.md"
    } > "$work/targets"
    before=$({ find "$repo" "$wiki" "$work/source-a.md" -type f -not -path '*/.git/*' -exec sha256sum {} +; } | sort)
    AGY_STUB_MODE=pages-write AGY_STUB_TRY_WRITE=$work/targets AGY_STUB_LOG=$log run_split run wiki "$work/source-a.md" "$work/pages.md"
    after=$({ find "$repo" "$wiki" "$work/source-a.md" -type f -not -path '*/.git/*' -exec sha256sum {} +; } | sort)
    assert_eq exit 0 "$rc"
    assert_eq unchanged "$before" "$after"
    assert_eq no-new-file no "$([[ -e "$wiki/New.md" ]] && echo yes || echo no)"
    assert_eq not-the-repo yes "$([[ "$(head -n1 "$log")" != "$(cd "$repo" && pwd -P)" ]] && echo yes || echo no)"
    assert_eq not-the-clone yes "$([[ "$(head -n1 "$log")" != "$(cd "$wiki" && pwd -P)" ]] && echo yes || echo no)"
}

# agy is unconfined, so what review.sh can guarantee is what it hands over: no CODEO_* variable (they name the
# repository's absolute path) and no OLDPWD, and a working directory that holds only the staged input.
agy_environment_holds_no_codeo_variable_and_no_repo_path() {
    local repo work log dump top
    new_repo "$stub"
    dump="$work/env"
    top=$(cd "$repo" && pwd -P)
    CODEO_EXTRA_SETTING=1 AGY_STUB_MODE=pages AGY_STUB_LOG=$log AGY_STUB_ENV_DUMP=$dump run_split run wiki "$work/source-a.md" "$work/pages.md"
    assert_eq exit 0 "$rc"
    assert_eq dumped yes "$([[ -s "$dump" ]] && echo yes || echo no)"
    assert_eq no-codeo-variable "" "$(grep '^CODEO_' "$dump" || true)"
    assert_eq no-repo-path "" "$(grep -F -e "$repo" -e "$top" "$dump" || true)"
    assert_eq cwd-listing $'.\n./input\n./input/pages.md\n./input/source-a.md' "$(sed -n '/^\.$/,$p' "$log")"
}

# fake_answer <json>: a command that prints the JSON, as agy would; sets stub_cmd.
fake_answer() {
    stub_cmd="fake-$RANDOM"
    # shellcheck disable=SC2016  # the script text is written literally
    printf '#!/usr/bin/env bash\n[[ "${1:-}" == usage ]] && exit 0\ncat <<'"'"'EOF'"'"'\n%s\nEOF\n' "$1" > "$scratch/stubbin/$stub_cmd"
    chmod +x "$scratch/stubbin/$stub_cmd"
}

wrong_shaped_pages_exit_14() {
    local repo work log answer
    local -a answers=(
        '{"status":"SUCCESS","structured_output":{"summary":"s","pages":"text"}}'
        '{"status":"SUCCESS","structured_output":{"summary":"s","pages":[{"name":"A"}]}}'
        '{"status":"SUCCESS","structured_output":{"summary":"s","pages":[{"name":"A","content":"x"},{"name":"A","content":"y"}]}}'
        '{"status":"SUCCESS","structured_output":{"summary":"s","pages":[]}}'
        '{"status":"SUCCESS","structured_output":{"pages":[{"name":"A","content":"x"}]}}'
        '{"status":"SUCCESS","structured_output":{"summary":"s","pages":[{"name":"A","content":5}]}}'
        '{"status":"SUCCESS","structured_output":{"summary":"s","findings":[]}}'
        '{"status":"SUCCESS","structured_output":{"summary":"s","pages":[{"name":"","content":"x"}]}}'
    )
    for answer in "${answers[@]}"; do
        fake_answer "$answer"
        new_repo "$stub_cmd"
        run_split run wiki "$work/source-a.md" "$work/pages.md"
        assert_eq "exit $answer" 14 "$rc"
        assert_eq "stdout $answer" "" "$out"
        [[ "$err" == *"codeo: agy not run: "* ]] || assert_eq "stderr $answer" "codeo: agy not run: ..." "$err"
    done
}

failure_modes_keep_their_exit_codes_and_lines() {
    local repo work log mode code cause
    new_repo "$stub"
    for row in "not-signed-in 11 not signed in" "timeout 12 timed out" "error 13 agy error" "garbage 14 unusable output"; do
        read -r mode code cause <<< "$row"
        AGY_STUB_MODE=$mode run_split run wiki "$work/source-a.md" "$work/pages.md"
        assert_eq "exit $mode" "$code" "$rc"
        [[ "$err" == *"codeo: agy not run: $cause — "* ]] || assert_eq "line $mode" "codeo: agy not run: $cause — ..." "$err"
    done
}

guards_refuse_like_any_point() {
    local repo work log f
    new_repo "$stub"
    mkdir -p "$repo/.codeo/9"
    echo x > "$repo/.codeo/9/notes.md"
    echo "# plan" > "$work/plan.md"
    printf 'a\n# Issue #9 — implement\n' > "$work/copy.txt"
    for f in "$repo/.codeo/9/notes.md" "$work/plan.md" "$work/copy.txt"; do
        AGY_STUB_MODE=pages AGY_STUB_LOG=$log run_split run wiki "$work/source-a.md" "$f"
        assert_eq "exit $f" 15 "$rc"
        [[ "$err" == "codeo: agy not run: refused input — $f: "* ]] || assert_eq "line $f" "refused input" "$err"
    done
    assert_eq log "" "$(cat "$log")"
    mkdir "$work/sub"
    echo y > "$work/sub/source-a.md"
    AGY_STUB_MODE=pages AGY_STUB_LOG=$log run_split run wiki "$work/source-a.md" "$work/sub/source-a.md"
    assert_eq dup-exit 2 "$rc"
    assert_eq dup-line "codeo: two inputs are named source-a.md" "$err"
    assert_eq log "" "$(cat "$log")"
}

repo_context_true_never_exports_the_repository_for_wiki() {
    local repo work log
    new_repo "$stub"
    mkdir -p "$repo/docs/plans"
    echo "secret plan" > "$repo/docs/plans/p.md"
    git -C "$repo" add docs
    git -C "$repo" -c user.name=t -c user.email=t@t commit -q -m c
    jq '.review.agy.repoContext = true' "$repo/.codeo/config.json" > "$work/cfg" && mv "$work/cfg" "$repo/.codeo/config.json"
    AGY_STUB_MODE=pages AGY_STUB_LOG=$log run_split manifest wiki "$work/source-a.md" "$work/pages.md"
    assert_eq manifest-exit 0 "$rc"
    assert_eq manifest-no-repo-copy no "$([[ "$out" == *"repository copy"* ]] && echo yes || echo no)"
    AGY_STUB_MODE=pages AGY_STUB_LOG=$log run_split run wiki "$work/source-a.md" "$work/pages.md"
    assert_eq run-exit 0 "$rc"
    assert_eq no-repo-dir no "$(grep -q 'repo' <<< "$(sed -n '/^\.$/,$p' "$log")" && echo yes || echo no)"
    assert_eq listing $'.\n./input\n./input/pages.md\n./input/source-a.md' "$(sed -n '/^\.$/,$p' "$log")"
}

unknown_point_names_wiki() {
    local repo work log
    new_repo "$stub"
    run_split run nope "$work/source-a.md"
    assert_eq exit 2 "$rc"
    assert_eq line "codeo: unknown review point: nope (use qc, plan, issue, triage, wiki, map, tests or pr)" "$err"
}

for c in manifest_prints_the_files_and_never_calls_agy run_prints_the_pages_and_runs_in_plan_mode_outside_the_repo containment_agy_is_handed_neither_the_repo_nor_the_wiki_clone agy_environment_holds_no_codeo_variable_and_no_repo_path repo_context_true_never_exports_the_repository_for_wiki wrong_shaped_pages_exit_14 failure_modes_keep_their_exit_codes_and_lines guards_refuse_like_any_point unknown_point_names_wiki; do
    case_desc=$c
    "$c"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
