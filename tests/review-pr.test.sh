#!/usr/bin/env bash
# Exercises the pr review point of scripts/review.sh against scratch git repos and the stub agy. Calls
# no real agy and makes no network call.
#
#   review-pr.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
set -euo pipefail

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
# The machine's git configuration (a signing key, a template directory) must not change a result.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
export HOME="$scratch/home"
# Keep any diagnostic log out of the machine's own TMPDIR.
export TMPDIR="$scratch/tmp"
mkdir -p "$HOME" "$TMPDIR"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
# Nothing inherited from the engineer's shell may leak in.
unset CODEO_REVIEW_PR_DIFF_MAX CODEO_HOME CLAUDE_CONFIG_DIR

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/review.sh"
# shellcheck source=fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"

# A real agy may sit on this machine's PATH; no case may reach it.
PATH="$(path_without "$scratch/realpath" agy)"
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

# new_repo [<review-json>]: a scratch repo whose config holds the required keys plus the review key.
new_repo() {
    local dir
    dir=$(mktemp -d -p "$scratch")
    git -C "$dir" -c init.defaultBranch=main init -q
    mkdir "$dir/.codeo"
    jq -n --argjson review "${1:-null}" \
        '{schema: 1, repo: {owner: "o", name: "n"}, baseBranch: "main"} + (if $review == null then {} else {review: $review} end)' \
        > "$dir/.codeo/config.json"
    echo "$dir"
}

pr_prompt_states_the_four_lenses() {
    local word prompt="$plugin_root/lib/review/prompt-pr.txt"
    for word in stale macOS portab checksum credential CODEO_HOME fixture; do
        if grep -q -e "$word" "$prompt" 2>/dev/null; then
            assert_eq "lens $word" present present
        else
            assert_eq "lens $word" present missing
        fi
    done
}

USAGE="usage: review.sh settings | status | manifest <point> <file>... | run <point> <file>... (point: qc, plan, issue, triage, wiki, map, tests or pr; pr takes [--base <ref>] and its files are optional)"

# pr_run <args...>: run review.sh in a fresh repo; sets rc, out (stdout) and err (stderr).
pr_run() {
    local repo
    repo=$(new_repo)
    rc=0
    out=$(cd "$repo" && bash "$script" "$@" 2> "$scratch/err") || rc=$?
    err=$(cat "$scratch/err")
}

pr_needs_no_file() {
    local m
    for m in manifest run; do
        pr_run "$m" pr
        assert_eq "$m usage line" no "$([[ $err == *"usage: review.sh"* ]] && echo yes || echo no)"
        assert_eq "$m not exit 2 from arity" no "$([[ $rc -eq 2 && $err == *usage* ]] && echo yes || echo no)"
    done
}

other_points_still_need_a_file() {
    pr_run run qc
    assert_eq exit 2 "$rc"
    assert_eq usage "$USAGE" "$err"
}

pr_base_needs_a_value() {
    pr_run manifest pr --base
    assert_eq exit 2 "$rc"
    assert_eq names-flag yes "$([[ $err == *--base* ]] && echo yes || echo no)"
}

pr_refuses_a_base_that_looks_like_an_option() {
    pr_run manifest pr --base -x
    assert_eq exit 2 "$rc"
    assert_eq names-flag yes "$([[ $err == *--base* ]] && echo yes || echo no)"
}

pr_refuses_an_unknown_flag() {
    pr_run manifest pr --nope
    assert_eq exit 2 "$rc"
    assert_eq names-flag yes "$([[ $err == *--nope* ]] && echo yes || echo no)"
}

pr_reserves_its_staged_names() {
    local repo name
    repo=$(new_repo)
    for name in diff.patch files.txt diffstat.txt; do
        mkdir -p "$scratch/in-$name"
        echo hello > "$scratch/in-$name/$name"
        rc=0
        err=$(cd "$repo" && bash "$script" manifest pr "$scratch/in-$name/$name" 2>&1 > /dev/null) || rc=$?
        assert_eq "$name exit" 2 "$rc"
        assert_eq "$name text" "codeo: two inputs are named $name" "$err"
        rc=0
        err=$(cd "$repo" && bash "$script" manifest qc "$scratch/in-$name/$name" 2>&1 > /dev/null) || rc=$?
        assert_eq "$name at qc" no "$([[ $err == *"two inputs are named"* ]] && echo yes || echo no)"
    done
}

stub="$plugin_root/tests/fixtures/agy/stub-agy.sh"

# commit_in <repo> <message>: commit everything in the repo.
commit_in() {
    git -C "$1" add -A
    git -C "$1" commit -q -m "$2"
}

# pr_repo [<plansDir>]: a repo whose agy is the stub, with a base commit that origin/main points at, on branch feat.
pr_repo() {
    local dir review
    review="{\"agy\":{\"command\":\"$stub\",\"repoContext\":true}}"
    dir=$(new_repo "$review")
    if [[ -n "${1:-}" ]]; then
        jq --arg p "$1" '.plansDir = $p' "$dir/.codeo/config.json" > "$dir/c.json" && mv "$dir/c.json" "$dir/.codeo/config.json"
    fi
    echo base > "$dir/a.txt"
    commit_in "$dir" base
    git -C "$dir" update-ref refs/remotes/origin/main "$(git -C "$dir" rev-parse HEAD)"
    git -C "$dir" checkout -q -b feat
    echo "$dir"
}

# pr_go <repo> <mode> <args...>: run review.sh <mode> pr ... in the repo; sets rc, out, err and plog (the stub's log).
pr_go() {
    local repo=$1 mode=$2
    shift 2
    plog="$scratch/stub.log"
    : > "$plog"
    rc=0
    out=$(cd "$repo" && AGY_STUB_MODE=record AGY_STUB_LOG=$plog bash "$script" "$mode" "$@" 2> "$scratch/err") || rc=$?
    err=$(cat "$scratch/err")
}

has() { [[ $1 == *"$2"* ]] && echo yes || echo no; }

# diff_size <repo> <exclude...>: the byte size of the expected diff.
diff_size() {
    local repo=$1
    shift
    git -C "$repo" diff --no-ext-diff origin/main...HEAD -- . ':(exclude).codeo' "$@" | wc -c | tr -d ' '
}

# fake_agy <repo> <dir>: point the repo's agy at a script that copies what it was handed into <dir>.
fake_agy() {
    mkdir -p "$2"
    cat > "$2/agy" << EOF
#!/usr/bin/env bash
if [[ "\${1:-}" == usage ]]; then exit 0; fi
cp -R input "$2/input"
cat "$plugin_root/tests/fixtures/agy/findings-sample.json"
EOF
    chmod +x "$2/agy"
    jq --arg c "$2/agy" '.review.agy.command = $c' "$1/.codeo/config.json" > "$1/c.json" && mv "$1/c.json" "$1/.codeo/config.json"
}

manifest_pr_stages_the_diff_and_the_status_list() {
    local repo want
    repo=$(pr_repo)
    echo more >> "$repo/a.txt"
    mkdir "$repo/src"
    echo hi > "$repo/src/b.txt"
    commit_in "$repo" work
    pr_go "$repo" manifest pr
    assert_eq exit 0 "$rc"
    want=$(diff_size "$repo")
    assert_eq diff-line yes "$(has "$out" "review:   diff.patch  $want bytes")"
    assert_eq files-line yes "$(has "$out" "review:   files.txt  ")"
    assert_eq repo-copy yes "$(has "$out" "review:   repository copy: ")"
    assert_eq last "review:   agy mode: plan" "${out##*$'\n'}"
    assert_eq no-agy "" "$(cat "$plog")"
}

pr_defaults_to_origin_baseBranch_and_honours_base() {
    local repo sha
    repo=$(pr_repo)
    jq '.baseBranch = "trunk"' "$repo/.codeo/config.json" > "$repo/c.json" && mv "$repo/c.json" "$repo/.codeo/config.json"
    echo x > "$repo/n.txt"
    commit_in "$repo" work
    git -C "$repo" update-ref refs/remotes/origin/trunk "$(git -C "$repo" rev-parse feat~1)"
    pr_go "$repo" manifest pr
    assert_eq trunk-exit 0 "$rc"
    assert_eq trunk-diff yes "$(has "$out" "diff.patch")"
    sha=$(git -C "$repo" rev-parse HEAD)
    pr_go "$repo" manifest pr --base "$sha"
    assert_eq base-exit 0 "$rc"
    assert_eq base-empty yes "$(has "$out" "no changes between $sha and HEAD")"
}

pr_diff_leaves_out_dossiers_and_plans() {
    local repo d="$scratch/stage1"
    repo=$(pr_repo)
    mkdir -p "$repo/.codeo/9" "$repo/docs/plans" "$repo/src" "$repo/notes/plans"
    echo p > "$repo/.codeo/9/plan.md"
    echo p > "$repo/docs/plans/x.md"
    echo p > "$repo/notes/plans/y.md"
    echo p > "$repo/src/a.txt"
    commit_in "$repo" work
    fake_agy "$repo" "$d"
    rc=0
    (cd "$repo" && bash "$script" run pr > /dev/null 2>&1) || rc=$?
    assert_eq run-exit 0 "$rc"
    assert_eq default-plans $'A\tnotes/plans/y.md\nA\tsrc/a.txt' "$(cut -f1,2 "$d/input/files.txt")"
    assert_eq patch-no-plans no "$(has "$(cat "$d/input/diff.patch")" docs/plans)"
    # plansDir set in the committed config: docs/plans is then ordinary, notes/plans is left out.
    d="$scratch/stage2"
    repo=$(pr_repo notes/plans)
    mkdir -p "$repo/docs/plans" "$repo/notes/plans"
    echo p > "$repo/docs/plans/x.md"
    echo p > "$repo/notes/plans/y.md"
    commit_in "$repo" work
    fake_agy "$repo" "$d"
    commit_in "$repo" fake
    git -C "$repo" update-ref refs/remotes/origin/main HEAD~2
    (cd "$repo" && bash "$script" run pr > /dev/null 2>&1) || true
    assert_eq custom-plans "A	docs/plans/x.md" "$(grep -v '^M' "$d/input/files.txt")"
}

pr_ignores_an_external_diff_driver() {
    local repo d="$scratch/stage3"
    repo=$(pr_repo)
    printf '#!/bin/sh\necho HACKED\n' > "$scratch/ext.sh"
    chmod +x "$scratch/ext.sh"
    git -C "$repo" config diff.external "$scratch/ext.sh"
    echo changed >> "$repo/a.txt"
    commit_in "$repo" work
    fake_agy "$repo" "$d"
    (cd "$repo" && bash "$script" run pr > /dev/null 2>&1) || true
    assert_eq not-hacked no "$(has "$(cat "$d/input/diff.patch")" HACKED)"
    assert_eq real-diff yes "$(has "$(cat "$d/input/diff.patch")" "+changed")"
}

pr_unresolved_base_is_exit_1() {
    local repo other
    repo=$(pr_repo)
    echo x >> "$repo/a.txt"
    commit_in "$repo" work
    pr_go "$repo" manifest pr --base nope
    assert_eq exit 1 "$rc"
    assert_eq text "codeo: cannot diff against nope" "$err"
    assert_eq no-scratch 0 "$(find "$TMPDIR" -mindepth 1 -maxdepth 1 -name 'tmp.*' | wc -l | tr -d ' ')"
    # A root commit has no merge-base with HEAD.
    git -C "$repo" checkout -q --orphan unrelated
    git -C "$repo" rm -rq --cached .
    echo u > "$repo/u.txt"
    git -C "$repo" add u.txt
    git -C "$repo" commit -q -m unrelated
    other=$(git -C "$repo" rev-parse HEAD)
    git -C "$repo" checkout -q -f feat
    pr_go "$repo" run pr --base "$other"
    assert_eq unrelated-exit 1 "$rc"
    assert_eq unrelated-text "codeo: cannot diff against $other" "$err"
    assert_eq no-scratch2 0 "$(find "$TMPDIR" -mindepth 1 -maxdepth 1 -name 'tmp.*' | wc -l | tr -d ' ')"
}

pr_cuts_a_large_diff() {
    local repo staged want full f s t=0 total d="$scratch/stage4"
    repo=$(pr_repo)
    head -c 1000 /dev/zero | tr '\0' 'x' > "$repo/big.txt"
    echo >> "$repo/big.txt"
    echo y > "$repo/small.txt"
    commit_in "$repo" work
    full=$(diff_size "$repo")
    out=$(cd "$repo" && CODEO_REVIEW_PR_DIFF_MAX=200 bash "$script" manifest pr 2>&1)
    staged=$((200 + $(printf '\n[cut: %s more bytes]\n' $((full - 200)) | wc -c | tr -d ' ')))
    assert_eq cut-line yes "$(has "$out" "review:   diff.patch  $staged bytes (cut from $full)")"
    assert_eq stat-line yes "$(has "$out" "review:   diffstat.txt  ")"
    for f in files.txt diffstat.txt; do
        s=$(grep "review:   $f  " <<< "$out" | sed -E 's/.*  ([0-9]+) bytes.*/\1/')
        t=$((t + s))
    done
    s=$(grep 'repository copy:' <<< "$out" | sed -E 's/.*, ([0-9]+) bytes.*/\1/')
    total=$(grep 'review:   total' <<< "$out" | sed -E 's/.*total ([0-9]+) bytes.*/\1/')
    assert_eq total $((t + staged + s)) "$total"
    fake_agy "$repo" "$d"
    (cd "$repo" && CODEO_REVIEW_PR_DIFF_MAX=200 bash "$script" run pr > /dev/null 2>&1) || true
    want=$(git -C "$repo" diff --no-ext-diff origin/main...HEAD -- . ':(exclude).codeo' | head -c 200
        printf '\n[cut: %s more bytes]\n' $((full - 200)))
    assert_eq cut-bytes "$want" "$(cat "$d/input/diff.patch")"
    assert_eq stat-lists-all 2 "$(grep -c '|' "$d/input/diffstat.txt")"
    out=$(cd "$repo" && CODEO_REVIEW_PR_DIFF_MAX=$full bash "$script" manifest pr 2>&1)
    assert_eq at-cap no "$(has "$out" "(cut from")"
    assert_eq at-cap-stat no "$(has "$out" diffstat.txt)"
    for want in 0 -1 abc; do
        rc=0
        err=$(cd "$repo" && CODEO_REVIEW_PR_DIFF_MAX=$want bash "$script" manifest pr 2>&1) || rc=$?
        assert_eq "cap $want exit" 2 "$rc"
        assert_eq "cap $want names" yes "$(has "$err" CODEO_REVIEW_PR_DIFF_MAX)"
    done
}

pr_refuses_a_dossier_header_in_the_diff() {
    local repo m
    repo=$(pr_repo)
    printf 'one\n# Issue #5 — qc\ntwo\n' > "$repo/h.txt"
    commit_in "$repo" ctx
    git -C "$repo" update-ref refs/remotes/origin/main HEAD
    printf 'one\n# Issue #5 — qc\ntwo\nthree\n' > "$repo/h.txt"
    commit_in "$repo" work
    for m in manifest run; do
        pr_go "$repo" $m pr
        assert_eq "$m exit" 15 "$rc"
        assert_eq "$m text" yes "$(has "$err" "refused input — diff.patch:")"
        assert_eq "$m no-agy" "" "$(cat "$plog")"
    done
    repo=$(pr_repo)
    echo x >> "$repo/a.txt"
    commit_in "$repo" work
    printf '# Issue #5 — qc\n' > "$scratch/extra.md"
    pr_go "$repo" manifest pr "$scratch/extra.md"
    assert_eq extra-exit 15 "$rc"
}

pr_empty_diff_is_exit_0_and_calls_nothing() {
    local repo note="review: nothing to send to agy (pr): no changes between origin/main and HEAD"
    repo=$(pr_repo)
    pr_go "$repo" manifest pr
    assert_eq m-exit 0 "$rc"
    assert_eq m-text "$note" "$out"
    mkdir -p "$repo/.codeo/9" "$repo/docs/plans"
    echo p > "$repo/.codeo/9/plan.md"
    echo p > "$repo/docs/plans/x.md"
    commit_in "$repo" dossiers
    pr_go "$repo" manifest pr
    assert_eq m2-exit 0 "$rc"
    assert_eq m2-text "$note" "$out"
    pr_go "$repo" run pr
    assert_eq r-exit 0 "$rc"
    assert_eq r-err "$note" "$err"
    assert_eq r-summary "No changes between origin/main and HEAD; agy was not called." "$(jq -r .summary <<< "$out")"
    assert_eq r-findings 0 "$(jq '.findings | length' <<< "$out")"
    assert_eq r-no-agy "" "$(cat "$plog")"
    assert_eq r-no-record 0 "$(find "$HOME" "$repo" -name 'agy-runs.jsonl' | wc -l | tr -d ' ')"
    assert_eq r-no-scratch 0 "$(find "$TMPDIR" -mindepth 1 -maxdepth 1 -name 'tmp.*' | wc -l | tr -d ' ')"
}

pr_empty_diff_still_refuses_a_bad_input() {
    local repo
    repo=$(pr_repo)
    printf '# Issue #5 — qc\n' > "$scratch/hdr.md"
    pr_go "$repo" manifest pr "$scratch/hdr.md"
    assert_eq header 15 "$rc"
    pr_go "$repo" run pr "$repo/.codeo/config.json"
    assert_eq codeo-path 15 "$rc"
    pr_go "$repo" run pr "$scratch/missing.md"
    assert_eq missing 2 "$rc"
}

for c in pr_prompt_states_the_four_lenses pr_needs_no_file other_points_still_need_a_file pr_base_needs_a_value \
    pr_refuses_a_base_that_looks_like_an_option pr_refuses_an_unknown_flag pr_reserves_its_staged_names \
    manifest_pr_stages_the_diff_and_the_status_list pr_defaults_to_origin_baseBranch_and_honours_base \
    pr_diff_leaves_out_dossiers_and_plans pr_ignores_an_external_diff_driver pr_unresolved_base_is_exit_1 \
    pr_cuts_a_large_diff pr_refuses_a_dossier_header_in_the_diff pr_empty_diff_is_exit_0_and_calls_nothing \
    pr_empty_diff_still_refuses_a_bad_input; do
    case_desc=$c
    "$c"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
