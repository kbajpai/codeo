#!/usr/bin/env bash
# Exercises scripts/spec-tests.sh stage and land against scratch git repos, each with its own
# .codeo/config.json. Calls no agy and makes no network call.
#
#   spec-tests.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

scratch=$(mktemp -d)
trap 'chmod -R u+rwx "$scratch" 2> /dev/null || true; rm -rf "$scratch"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
export HOME="$scratch/home"
mkdir -p "$HOME"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/spec-tests.sh"

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}

# new_repo [<suites-json>]: a scratch repo with one commit; suites default to one with tests/**.
new_repo() {
    local dir default='[{"name":"s","paths":["tests/**"]}]'
    dir=$(mktemp -d -p "$scratch")
    git -C "$dir" -c init.defaultBranch=main init -q
    mkdir "$dir/.codeo" "$dir/src"
    jq -n --argjson suites "${1:-$default}" \
        '{schema: 1, repo: {owner: "o", name: "n"}, baseBranch: "main", suites: $suites}' \
        > "$dir/.codeo/config.json"
    echo keep > "$dir/src/keep.sh"
    git -C "$dir" add -A
    git -C "$dir" commit -q -m init
    echo "$dir"
}

# answer <file> <path> <content> ...: writes an answer.json with the given path/content pairs.
answer() {
    local out=$1 args=()
    shift
    while [[ $# -ge 2 ]]; do
        args+=(--arg "p${#args[@]}" "$1" --arg "c${#args[@]}" "$2")
        shift 2
    done
    jq -n "${args[@]}" '{summary: "s", files: ([$ARGS.named | to_entries[] | select(.key | startswith("p")) | .key as $k | {path: .value, content: $ARGS.named["c" + ($k | ltrimstr("p"))]}])}' > "$out"
}

# run_in <repo> <args>...: sets out, err and rc.
run_in() {
    local repo=$1
    shift
    rc=0
    (cd "$repo" && bash "$script" "$@") > "$scratch/out" 2> "$scratch/err" || rc=$?
    out=$(cat "$scratch/out")
    err=$(cat "$scratch/err")
}

status_of() { git -C "$1" status --porcelain; }
# tree_of <repo>: every entry outside .git, so empty directories and ignored files show too.
tree_of() { find "$1" -not -path "*/.git/*" -not -name .git | sort; }

stage_prints_a_diff_and_leaves_the_repository_untouched() {
    local repo
    repo=$(new_repo)
    local tree_before
    tree_before=$(tree_of "$repo")
    answer "$scratch/a.json" tests/a.sh $'echo a\n' tests/sub/b.sh $'echo b\n'
    run_in "$repo" stage "$scratch/a.json" "$scratch/st1"
    assert_eq rc 0 "$rc"
    assert_eq status "" "$(status_of "$repo")"
    assert_eq tree "$tree_before" "$(tree_of "$repo")"
    assert_eq paths $'tests/a.sh\ntests/sub/b.sh' "$(cat "$scratch/st1/paths.txt")"
    assert_eq staged-content "echo b" "$(cat "$scratch/st1/files/tests/sub/b.sh")"
    assert_eq diff-header yes "$([[ "$out" == *"+++ b/tests/a.sh"* ]] && echo yes || echo no)"
    assert_eq diff-line yes "$([[ "$out" == *"+echo b"* ]] && echo yes || echo no)"
}

land_copies_after_stage_and_leaves_files_unstaged() {
    local repo head_before
    repo=$(new_repo)
    head_before=$(git -C "$repo" rev-parse HEAD)
    answer "$scratch/a.json" tests/a.sh $'echo a\n' tests/sub/b.sh $'echo b\n'
    run_in "$repo" stage "$scratch/a.json" "$scratch/st2"
    run_in "$repo" land "$scratch/st2"
    assert_eq rc 0 "$rc"
    assert_eq out $'landed: tests/a.sh\nlanded: tests/sub/b.sh' "$out"
    assert_eq cached "" "$(git -C "$repo" diff --cached)"
    assert_eq content "echo b" "$(cat "$repo/tests/sub/b.sh")"
    assert_eq untracked $'?? tests/' "$(status_of "$repo")"
    assert_eq head "$head_before" "$(git -C "$repo" rev-parse HEAD)"
}

land_without_stage_is_refused() {
    local repo
    repo=$(new_repo)
    mkdir "$scratch/empty3"
    run_in "$repo" land "$scratch/empty3"
    assert_eq rc 1 "$rc"
    assert_eq msg yes "$([[ "$err" == "codeo: spec tests refused — "* ]] && echo yes || echo no)"
    run_in "$repo" land "$scratch/nonexistent3"
    assert_eq rc-missing 1 "$rc"
    assert_eq status "" "$(status_of "$repo")"
}

# expect_refusal <repo> <name> <path> <content>: stage of one file is refused with the path named.
expect_refusal() {
    local repo=$1 name=$2 path=$3 content=${4-x}
    local shown before tree_before
    shown=$(printf '%s' "$path" | tr '[:cntrl:]' '?')
    before=$(status_of "$repo")
    tree_before=$(tree_of "$repo")
    answer "$scratch/r-$name.json" "$path" "$content"
    run_in "$repo" stage "$scratch/r-$name.json" "$scratch/st-$name"
    assert_eq "rc $name" 1 "$rc"
    assert_eq "msg $name" yes "$([[ "$err" == "codeo: spec tests refused — $shown: "* ]] && echo yes || echo no)"
    assert_eq "no stage $name" no "$([[ -e "$scratch/st-$name/paths.txt" ]] && echo yes || echo no)"
    assert_eq "status $name" "$before" "$(status_of "$repo")"
    assert_eq "tree $name" "$tree_before" "$(tree_of "$repo")"
}

refuses_absolute_dotdot_and_backslash_paths() {
    local repo
    repo=$(new_repo)
    expect_refusal "$repo" abs /tmp/tests/x.sh
    expect_refusal "$repo" dotdot tests/../src/x.sh
    expect_refusal "$repo" dotdot2 ../tests/x.sh
    expect_refusal "$repo" bs 'tests\x.sh'
    expect_refusal "$repo" dash -tests/x.sh
    expect_refusal "$repo" ctl $'tests/x\ty.sh'
    expect_refusal "$repo" dot tests/./x.sh
}

refuses_a_path_outside_every_suite_path() {
    local repo
    repo=$(new_repo)
    expect_refusal "$repo" outside src/x.sh
}

refuses_dot_git_and_dot_codeo_paths() {
    local repo
    repo=$(new_repo '[{"name":"s","paths":["**"]}]')
    expect_refusal "$repo" git .git/hooks/pre-commit
    expect_refusal "$repo" codeo .codeo/x.json
    expect_refusal "$repo" gitcase .GIT/x
}

refuses_an_existing_file_at_stage_and_again_at_land() {
    local repo
    repo=$(new_repo)
    mkdir "$repo/tests"
    echo old > "$repo/tests/there.sh"
    expect_refusal "$repo" exists tests/there.sh
    answer "$scratch/a.json" tests/a.sh $'echo a\n' tests/b.sh $'echo b\n'
    run_in "$repo" stage "$scratch/a.json" "$scratch/st4"
    assert_eq rc-stage 0 "$rc"
    echo mine > "$repo/tests/b.sh"
    run_in "$repo" land "$scratch/st4"
    assert_eq rc-land 1 "$rc"
    assert_eq msg yes "$([[ "$err" == "codeo: spec tests refused — tests/b.sh: "* ]] && echo yes || echo no)"
    assert_eq b-kept mine "$(cat "$repo/tests/b.sh")"
    assert_eq a-not-landed no "$([[ -e "$repo/tests/a.sh" ]] && echo yes || echo no)"
}

refuses_a_path_through_a_symlinked_directory() {
    local repo
    repo=$(new_repo)
    mkdir "$scratch/elsewhere"
    ln -s "$scratch/elsewhere" "$repo/tests"
    expect_refusal "$repo" link tests/x.sh
    assert_eq outside-empty "" "$(ls -A "$scratch/elsewhere")"
    # a link made between stage and land
    local repo2
    repo2=$(new_repo)
    answer "$scratch/a.json" tests/sub/a.sh $'echo a\n'
    run_in "$repo2" stage "$scratch/a.json" "$scratch/st5"
    assert_eq rc-stage 0 "$rc"
    mkdir "$repo2/tests"
    ln -s "$scratch/elsewhere" "$repo2/tests/sub"
    run_in "$repo2" land "$scratch/st5"
    assert_eq rc-land 1 "$rc"
    assert_eq outside-empty2 "" "$(ls -A "$scratch/elsewhere")"
}

refuses_duplicate_paths_and_empty_content() {
    local repo
    repo=$(new_repo)
    answer "$scratch/d.json" tests/a.sh one tests/a.sh two
    run_in "$repo" stage "$scratch/d.json" "$scratch/st6"
    assert_eq rc-dup 1 "$rc"
    assert_eq msg-dup yes "$([[ "$err" == "codeo: spec tests refused — tests/a.sh: "* ]] && echo yes || echo no)"
    expect_refusal "$repo" empty tests/e.sh ""
    jq -n '{summary: "s", files: [{path: "tests/a.sh"}]}' > "$scratch/m.json"
    run_in "$repo" stage "$scratch/m.json" "$scratch/st6b"
    assert_eq rc-shape 1 "$rc"
}

refuses_when_no_suite_is_configured() {
    local repo
    repo=$(new_repo '[]')
    answer "$scratch/ns.json" tests/a.sh x
    run_in "$repo" stage "$scratch/ns.json" "$scratch/st-ns"
    assert_eq rc-nosuite 1 "$rc"
    assert_eq msg-nosuite "codeo: spec tests refused — (none): no suite with paths is configured in .codeo/config.json" "$err"
    repo=$(new_repo '[{"name":"s"}]')
    run_in "$repo" stage "$scratch/ns.json" "$scratch/st-np"
    assert_eq rc-nopaths 1 "$rc"
    assert_eq msg-nopaths yes "$([[ "$err" == *"no suite with paths"* ]] && echo yes || echo no)"
}

refuses_more_than_20_files() {
    local repo args=() i
    repo=$(new_repo)
    for i in $(seq 1 21); do args+=("tests/f$i.sh" "echo $i"); done
    answer "$scratch/many.json" "${args[@]}"
    run_in "$repo" stage "$scratch/many.json" "$scratch/st7"
    assert_eq rc-21 1 "$rc"
    assert_eq status "" "$(status_of "$repo")"
    args=()
    for i in $(seq 1 20); do args+=("tests/f$i.sh" "echo $i"); done
    answer "$scratch/twenty.json" "${args[@]}"
    run_in "$repo" stage "$scratch/twenty.json" "$scratch/st7b"
    assert_eq rc-20 0 "$rc"
}

stage_refusal_names_the_first_bad_path() {
    local repo
    repo=$(new_repo)
    answer "$scratch/f.json" tests/ok.sh ok src/bad1.sh bad tests/../bad2.sh bad
    run_in "$repo" stage "$scratch/f.json" "$scratch/st8"
    assert_eq rc 1 "$rc"
    assert_eq msg "codeo: spec tests refused — src/bad1.sh: outside every suite path" "$err"
    assert_eq no-stage no "$([[ -e "$scratch/st8/paths.txt" ]] && echo yes || echo no)"
}

land_is_all_or_nothing() {
    local repo
    if [[ "$(id -u)" == 0 ]]; then return 0; fi
    repo=$(new_repo)
    mkdir -p "$repo/tests/ro"
    answer "$scratch/a.json" tests/a.sh one tests/ro/b.sh two tests/z/c.sh three
    run_in "$repo" stage "$scratch/a.json" "$scratch/st9"
    assert_eq rc-stage 0 "$rc"
    chmod a-w "$repo/tests/ro"
    run_in "$repo" land "$scratch/st9"
    chmod u+w "$repo/tests/ro"
    assert_eq rc-land 1 "$rc"
    assert_eq out "" "$out"
    assert_eq nothing "" "$(find "$repo/tests" -type f)"
    assert_eq no-dir no "$([[ -e "$repo/tests/z" ]] && echo yes || echo no)"
}

refuses_more_than_100000_bytes_in_all_and_accepts_exactly_100000() {
    local repo big half
    repo=$(new_repo)
    half=$(head -c 50000 /dev/zero | tr '\0' a)
    answer "$scratch/ok.json" tests/a.sh "$half" tests/b.sh "$half"
    run_in "$repo" stage "$scratch/ok.json" "$scratch/st-ok"
    assert_eq rc-exact 0 "$rc"
    assert_eq bytes 100000 "$(cat "$scratch/st-ok/files/tests/a.sh" "$scratch/st-ok/files/tests/b.sh" | wc -c | tr -d ' ')"
    big="${half}b"
    answer "$scratch/big.json" tests/a.sh "$half" tests/b.sh "$big"
    run_in "$repo" stage "$scratch/big.json" "$scratch/st-big"
    assert_eq rc-over 1 "$rc"
    assert_eq msg-over yes "$([[ "$err" == "codeo: spec tests refused — tests/b.sh: "* ]] && echo yes || echo no)"
    assert_eq no-stage no "$([[ -e "$scratch/st-big/paths.txt" ]] && echo yes || echo no)"
    # land re-checks the staged files
    printf 'b' >> "$scratch/st-ok/files/tests/b.sh"
    run_in "$repo" land "$scratch/st-ok"
    assert_eq rc-land-over 1 "$rc"
    assert_eq status "" "$(status_of "$repo")"
}

refuses_a_dangling_symlink_at_the_final_component() {
    local repo
    repo=$(new_repo)
    mkdir "$repo/tests"
    ln -s "$scratch/nowhere" "$repo/tests/a.sh"
    expect_refusal "$repo" dangling tests/a.sh
    rm "$repo/tests/a.sh"
    answer "$scratch/a.json" tests/a.sh one tests/b.sh two
    run_in "$repo" stage "$scratch/a.json" "$scratch/st10"
    assert_eq rc-stage 0 "$rc"
    ln -s "$scratch/nowhere" "$repo/tests/b.sh"
    run_in "$repo" land "$scratch/st10"
    assert_eq rc-land 1 "$rc"
    assert_eq not-written-through no "$([[ -e "$scratch/nowhere" ]] && echo yes || echo no)"
    assert_eq a-not-landed no "$([[ -e "$repo/tests/a.sh" ]] && echo yes || echo no)"
    assert_eq link-kept yes "$([[ -L "$repo/tests/b.sh" ]] && echo yes || echo no)"
}

refuses_git_and_codeo_parts_anywhere_and_git_control_files() {
    local repo
    repo=$(new_repo '[{"name":"s","paths":["**"]}]')
    expect_refusal "$repo" nested tests/.git/config
    expect_refusal "$repo" nested2 tests/.CODEO/x
    expect_refusal "$repo" attrs .gitattributes
    expect_refusal "$repo" modules .GITMODULES
    expect_refusal "$repo" ignore .gitignore
    expect_refusal "$repo" nested-ignore tests/.gitignore '*'
    expect_refusal "$repo" nested-attrs tests/.gitattributes
    expect_refusal "$repo" nested-modules tests/sub/.GitModules
}

land_revalidates_nested_git_control_files() {
    local repo p n=0
    repo=$(new_repo)
    for p in tests/.gitignore tests/.gitattributes tests/sub/.GitModules; do
        n=$((n + 1))
        mkdir -p "$scratch/hs$n/files/$(dirname -- "$p")"
        printf 'x\n' > "$scratch/hs$n/files/$p"
        printf '%s\n' "$p" > "$scratch/hs$n/paths.txt"
        run_in "$repo" land "$scratch/hs$n"
        assert_eq "rc land $p" 1 "$rc"
        assert_eq "msg land $p" yes "$([[ "$err" == "codeo: spec tests refused — $p: "* ]] && echo yes || echo no)"
        assert_eq "not landed $p" no "$([[ -e "$repo/$p" ]] && echo yes || echo no)"
    done
}

refuses_a_path_that_nests_inside_another_in_the_answer() {
    local repo
    repo=$(new_repo)
    answer "$scratch/n.json" tests/a one tests/a/b.sh two
    run_in "$repo" stage "$scratch/n.json" "$scratch/st11"
    assert_eq rc 1 "$rc"
    assert_eq msg yes "$([[ "$err" == "codeo: spec tests refused — tests/a/b.sh: "* ]] && echo yes || echo no)"
    assert_eq no-stage no "$([[ -e "$scratch/st11/paths.txt" ]] && echo yes || echo no)"
}

operands_that_start_with_a_dash_are_not_options() {
    local repo
    repo=$(new_repo)
    answer "$scratch/d.json" tests/-d/a.sh one
    mkdir "$scratch/cwd"
    run_in "$repo" stage "$scratch/d.json" "$scratch/cwd/-st"
    assert_eq rc-stage 0 "$rc"
    run_in "$repo" land "$scratch/cwd/-st"
    assert_eq rc-land 0 "$rc"
    assert_eq landed one "$(cat "$repo/tests/-d/a.sh")"
}

refuses_a_stage_directory_inside_the_repository() {
    local repo
    repo=$(new_repo)
    answer "$scratch/a.json" tests/a.sh one
    local tree_before
    tree_before=$(tree_of "$repo")
    run_in "$repo" stage "$scratch/a.json" "$repo/stage-here"
    assert_eq rc 1 "$rc"
    assert_eq msg yes "$([[ "$err" == "codeo: spec tests refused — $repo/stage-here: "* ]] && echo yes || echo no)"
    run_in "$repo" stage "$scratch/a.json" "$repo/src"
    assert_eq rc-existing 1 "$rc"
    assert_eq tree "$tree_before" "$(tree_of "$repo")"
}

land_never_writes_through_a_link_that_appears_at_the_create() {
    local repo shim real_ln
    repo=$(new_repo)
    real_ln=$(command -v ln)
    answer "$scratch/a.json" tests/a.sh one tests/b.sh two
    run_in "$repo" stage "$scratch/a.json" "$scratch/st12"
    assert_eq rc-stage 0 "$rc"
    # A ln wrapper that plants a link to /dev/null at the destination of the second file just
    # before the real ln runs, as another process could in the window after the checks.
    shim="$scratch/shim12"
    mkdir "$shim"
    # shellcheck disable=SC2016
    printf '#!/usr/bin/env bash\ndest="${@: -1}"\n[[ "$dest" != */tests/b.sh ]] || %s -s /dev/null "$dest"\nexec %s "$@"\n' "$real_ln" "$real_ln" > "$shim/ln"
    chmod +x "$shim/ln"
    rc=0
    (cd "$repo" && PATH="$shim:$PATH" bash "$script" land "$scratch/st12") > "$scratch/out" 2> "$scratch/err" || rc=$?
    err=$(cat "$scratch/err")
    assert_eq rc 1 "$rc"
    assert_eq msg "codeo: spec tests refused — tests/b.sh: file already exists" "$err"
    assert_eq link-kept yes "$([[ "$(readlink "$repo/tests/b.sh")" == /dev/null ]] && echo yes || echo no)"
    assert_eq a-rolled-back no "$([[ -e "$repo/tests/a.sh" ]] && echo yes || echo no)"
    assert_eq no-temp-files "tests/b.sh" "$(cd "$repo" && find tests -type f -o -type l)"
}

refuses_an_existing_dash_stage_directory_inside_the_repository() {
    local repo
    repo=$(new_repo)
    mkdir "$repo/-x"
    answer "$scratch/a.json" tests/a.sh one
    run_in "$repo" stage "$scratch/a.json" -x
    assert_eq rc 1 "$rc"
    assert_eq msg yes "$([[ "$err" == "codeo: spec tests refused — -x: stage directory is inside the repository" ]] && echo yes || echo no)"
}

# mode_of <file>: the permission bits, with the GNU or BSD stat.
mode_of() { stat -c %a "$1" 2> /dev/null || stat -f %Lp "$1"; }

land_gives_the_umask_mode_and_never_executable() {
    local repo
    repo=$(new_repo)
    answer "$scratch/a.json" tests/a.sh one
    run_in "$repo" stage "$scratch/a.json" "$scratch/st13"
    rc=0
    (umask 022 && cd "$repo" && bash "$script" land "$scratch/st13") > /dev/null 2>&1 || rc=$?
    assert_eq rc-022 0 "$rc"
    assert_eq mode-022 644 "$(mode_of "$repo/tests/a.sh")"
    rm "$repo/tests/a.sh"
    rc=0
    (umask 077 && cd "$repo" && bash "$script" land "$scratch/st13") > /dev/null 2>&1 || rc=$?
    assert_eq rc-077 0 "$rc"
    assert_eq mode-077 600 "$(mode_of "$repo/tests/a.sh")"
    assert_eq no-temp "tests/a.sh" "$(cd "$repo" && find tests -type f)"
}

land_removes_its_temp_file_and_landed_files_on_sigterm() {
    local repo shim pid i
    repo=$(new_repo)
    answer "$scratch/a.json" tests/a.sh one tests/b.sh two
    run_in "$repo" stage "$scratch/a.json" "$scratch/st14"
    shim="$scratch/shim14"
    mkdir "$shim"
    # The wrapper for ln of the second file blocks; the signal arrives while it runs.
    # shellcheck disable=SC2016
    printf '#!/usr/bin/env bash\n[[ "${@: -1}" == */tests/b.sh ]] || exec %s "$@"\n: > "%s/blocked"\nsleep 2\nexit 1\n' "$(command -v ln)" "$scratch" > "$shim/ln"
    chmod +x "$shim/ln"
    rm -f "$scratch/blocked"
    (cd "$repo" && PATH="$shim:$PATH" exec bash "$script" land "$scratch/st14") > /dev/null 2>&1 &
    pid=$!
    for ((i = 0; i < 50; i++)); do
        [[ -e "$scratch/blocked" ]] && break
        sleep 0.1
    done
    assert_eq blocked yes "$([[ -e "$scratch/blocked" ]] && echo yes || echo no)"
    kill -TERM "$pid"
    rc=0
    wait "$pid" || rc=$?
    assert_eq rc 143 "$rc"
    assert_eq nothing-left "" "$(cd "$repo" && find tests -type f 2> /dev/null)"
}

usage_errors_exit_2() {
    local repo
    repo=$(new_repo)
    run_in "$repo"
    assert_eq none 2 "$rc"
    run_in "$repo" stage onlyone
    assert_eq stage-args 2 "$rc"
    run_in "$repo" land
    assert_eq land-args 2 "$rc"
    run_in "$repo" bogus
    assert_eq bogus 2 "$rc"
}

for c in stage_prints_a_diff_and_leaves_the_repository_untouched land_copies_after_stage_and_leaves_files_unstaged land_without_stage_is_refused refuses_absolute_dotdot_and_backslash_paths refuses_a_path_outside_every_suite_path refuses_dot_git_and_dot_codeo_paths refuses_an_existing_file_at_stage_and_again_at_land refuses_a_path_through_a_symlinked_directory refuses_duplicate_paths_and_empty_content refuses_when_no_suite_is_configured refuses_more_than_20_files stage_refusal_names_the_first_bad_path land_is_all_or_nothing usage_errors_exit_2 refuses_more_than_100000_bytes_in_all_and_accepts_exactly_100000 refuses_a_dangling_symlink_at_the_final_component refuses_git_and_codeo_parts_anywhere_and_git_control_files land_revalidates_nested_git_control_files refuses_a_path_that_nests_inside_another_in_the_answer operands_that_start_with_a_dash_are_not_options refuses_a_stage_directory_inside_the_repository land_never_writes_through_a_link_that_appears_at_the_create refuses_an_existing_dash_stage_directory_inside_the_repository land_gives_the_umask_mode_and_never_executable land_removes_its_temp_file_and_landed_files_on_sigterm; do
    case_desc=$c
    "$c"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
