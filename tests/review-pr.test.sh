#!/usr/bin/env bash
# Exercises the pr review point of scripts/review.sh against scratch git repos and the stub agy. Calls
# no real agy and makes no network call.
#
#   review-pr.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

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
export CODEO_CROSS_ENGINE=1

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/review.sh"
# shellcheck source=fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"

# A real agy may sit on this machine's PATH; no case may reach it.
mkdir -p "$scratch/stubbin"
printf '#!/usr/bin/env bash\nexec "%s" "$@"\n' "$plugin_root/tests/fixtures/agy/stub-agy.sh" > "$scratch/stubbin/stub-agy"
chmod +x "$scratch/stubbin/stub-agy"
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

USAGE="usage: review.sh settings [--backend <agy|claude>] [<point>] | default | status [--backend <agy|claude>] | manifest [--backend <agy|claude>] [--boundary <a|b>] [--require-boundary] <point> <file>... | run [--backend <agy|claude>] [--boundary <a|b>] [--require-boundary] <point> <file>... (point: qc, plan, issue, triage, wiki, map, tests or pr; pr takes [--base <ref>] and its files are optional)"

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

pr_base_needs_a_ref_not_empty() {
    pr_run manifest pr --base ""
    assert_eq exit 2 "$rc"
    assert_eq text "codeo: --base needs a ref" "$err"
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

stub="stub-agy"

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
    local name="fake-agy-$RANDOM"
    mkdir -p "$2"
    cat > "$scratch/stubbin/$name" << EOF
#!/usr/bin/env bash
if [[ "\${1:-}" == usage ]]; then exit 0; fi
cp -R input "$2/input"
cat "$plugin_root/tests/fixtures/agy/findings-sample.json"
EOF
    chmod +x "$scratch/stubbin/$name"
    jq --arg c "$name" '.review.agy.command = $c' "$1/.codeo/config.json" > "$1/c.json" && mv "$1/c.json" "$1/.codeo/config.json"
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
    assert_eq base-empty yes "$(has "$out" "no reviewable changes between $sha and HEAD")"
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

pr_leaves_a_header_file_out_of_the_diff() {
    local repo m
    repo=$(pr_repo)
    printf 'one\n# Issue #5 — qc\ntwo\n' > "$repo/h.txt"
    commit_in "$repo" ctx
    git -C "$repo" update-ref refs/remotes/origin/main HEAD
    printf 'one\n# Issue #5 — qc\ntwo\nthree\n' > "$repo/h.txt"
    echo ok >> "$repo/a.txt"
    commit_in "$repo" work
    for m in manifest run; do
        pr_go "$repo" $m pr
        assert_eq "$m exit" 0 "$rc"
    done
    local d="$scratch/stage-ctx"
    fake_agy "$repo" "$d"
    (cd "$repo" && bash "$script" run pr > /dev/null 2>&1) || true
    assert_eq ctx-not-in-diff no "$(has "$(cat "$d/input/diff.patch")" h.txt)"
    assert_eq ctx-not-in-files no "$(has "$(cat "$d/input/files.txt")" h.txt)"
    assert_eq ctx-ordinary yes "$(has "$(cat "$d/input/diff.patch")" a.txt)"
}

pr_refuses_a_dossier_header_in_an_extra_input() {
    local repo
    repo=$(pr_repo)
    echo x >> "$repo/a.txt"
    commit_in "$repo" work
    printf '# Issue #5 — qc\n' > "$scratch/extra.md"
    pr_go "$repo" manifest pr "$scratch/extra.md"
    assert_eq extra-exit 15 "$rc"
}

pr_diff_leaves_out_dossier_shaped_paths() {
    local repo d="$scratch/stage-shape" staged f
    repo=$(pr_repo)
    mkdir -p "$repo/docs" "$repo/sub/.codeo/3" "$repo/src"
    printf '# Issue #5 — qc\nSECRET dossier body\n' > "$repo/docs/qc.md"
    printf 'SECRET nested body\n' > "$repo/sub/.codeo/3/implement.md"
    printf 'plain\n# Issue #7 — plan\nSECRET header body\n' > "$repo/notes.md"
    echo visible > "$repo/src/ordinary.txt"
    commit_in "$repo" work
    pr_go "$repo" manifest pr
    assert_eq exit 0 "$rc"
    fake_agy "$repo" "$d"
    rc=0
    (cd "$repo" && bash "$script" run pr > /dev/null 2>&1) || rc=$?
    assert_eq run-exit 0 "$rc"
    staged=$(cat "$d/input/diff.patch" "$d/input/files.txt")
    for f in SECRET docs/qc.md .codeo notes.md; do
        assert_eq "no $f" no "$(has "$staged" "$f")"
    done
    assert_eq ordinary yes "$(has "$staged" src/ordinary.txt)"
    # A header that only the merge-base side has (the branch rewrites it away) is left out too.
    repo=$(pr_repo)
    printf 'x\n# Issue #5 — qc\n' > "$repo/old.md"
    commit_in "$repo" ctx
    git -C "$repo" update-ref refs/remotes/origin/main HEAD
    printf 'x\nSECRET rewritten\n' > "$repo/old.md"
    echo visible > "$repo/src.txt"
    commit_in "$repo" work
    d="$scratch/stage-shape2"
    fake_agy "$repo" "$d"
    (cd "$repo" && bash "$script" run pr > /dev/null 2>&1) || true
    staged=$(cat "$d/input/diff.patch" "$d/input/files.txt")
    assert_eq base-side no "$(has "$staged" old.md)"
    assert_eq base-side-ordinary yes "$(has "$staged" src.txt)"
}

pr_diffstat_keeps_full_paths() {
    local repo d="$scratch/stage-stat" dir
    repo=$(pr_repo)
    dir=$(printf 'a%.0s' $(seq 35))/$(printf 'b%.0s' $(seq 35))/$(printf 'c%.0s' $(seq 35))
    mkdir -p "$repo/$dir"
    head -c 800 /dev/zero | tr '\0' 'x' > "$repo/$dir/file.txt"
    echo y > "$repo/small.txt"
    commit_in "$repo" work
    fake_agy "$repo" "$d"
    (cd "$repo" && CODEO_REVIEW_PR_DIFF_MAX=100 bash "$script" run pr > /dev/null 2>&1) || true
    assert_eq full-path yes "$(has "$(cat "$d/input/diffstat.txt")" "$dir/file.txt")"
    assert_eq no-ellipsis no "$(has "$(cat "$d/input/diffstat.txt")" "...")"
}

# staged_of <dir>: the staged diff and file list of a stubbed run, as one string.
staged_of() { cat "$1/input/diff.patch" "$1/input/files.txt"; }

pr_diff_leaves_out_a_changed_submodule() {
    local repo sub d="$scratch/stage-sm" staged
    sub=$(mktemp -d -p "$scratch")
    git -C "$sub" -c init.defaultBranch=main init -q
    mkdir -p "$sub/.codeo/1"
    echo "SECRET one" > "$sub/.codeo/1/notes.txt"
    commit_in "$sub" one
    repo=$(pr_repo)
    git -C "$repo" -c protocol.file.allow=always submodule add -q "$sub" sm > /dev/null 2>&1
    commit_in "$repo" addsm
    git -C "$repo" update-ref refs/remotes/origin/main HEAD
    echo "SECRET two" > "$sub/.codeo/1/notes.txt"
    commit_in "$sub" two
    git -C "$repo/sm" -c protocol.file.allow=always pull -q > /dev/null 2>&1
    echo ordinary >> "$repo/a.txt"
    commit_in "$repo" bump
    git -C "$repo" config diff.submodule diff
    assert_eq premise yes "$(has "$(git -C "$repo" diff origin/main...HEAD)" SECRET)"
    fake_agy "$repo" "$d"
    rc=0
    (cd "$repo" && bash "$script" run pr > /dev/null 2>&1) || rc=$?
    assert_eq exit 0 "$rc"
    staged=$(staged_of "$d")
    assert_eq no-secret no "$(has "$staged" SECRET)"
    assert_eq no-sm-codeo no "$(has "$staged" sm/.codeo)"
    assert_eq no-gitlink no "$(has "$(cat "$d/input/files.txt")" sm)"
    assert_eq ordinary yes "$(has "$staged" a.txt)"
}

pr_diff_leaves_out_a_symlink() {
    local repo d="$scratch/stage-lnk" staged
    repo=$(pr_repo)
    ln -s .codeo/1/qc.md "$repo/lnk"
    echo visible > "$repo/ordinary.txt"
    commit_in "$repo" work
    fake_agy "$repo" "$d"
    rc=0
    (cd "$repo" && bash "$script" run pr > /dev/null 2>&1) || rc=$?
    assert_eq exit 0 "$rc"
    staged=$(staged_of "$d")
    assert_eq no-link no "$(has "$staged" lnk)"
    assert_eq no-target no "$(has "$staged" qc.md)"
    assert_eq ordinary yes "$(has "$staged" ordinary.txt)"
}

pr_diff_handles_odd_path_names() {
    local repo d="$scratch/stage-odd" staged
    repo=$(pr_repo)
    echo v > "$repo/a b.txt"
    echo v > "$repo/-dash.txt"
    echo v > "$repo/g[1]*.txt"
    printf 'x\n# Issue #5 — qc\nSECRET odd\n' > "$repo/-hdr [1].md"
    commit_in "$repo" work
    fake_agy "$repo" "$d"
    (cd "$repo" && bash "$script" run pr > /dev/null 2>&1) || true
    staged=$(staged_of "$d")
    assert_eq space yes "$(has "$staged" "a b.txt")"
    assert_eq dash yes "$(has "$staged" "-dash.txt")"
    assert_eq glob yes "$(has "$staged" 'g[1]*.txt')"
    assert_eq odd-header no "$(has "$staged" SECRET)"
}

pr_diff_takes_magic_looking_paths_literally() {
    local repo d="$scratch/stage-magic" staged
    repo=$(pr_repo)
    printf 'x\n# Issue #12 — secret\nSECRET colon\n' > "$repo/:foo"
    printf 'x\n# Issue #12 — secret\nSECRET top\n' > "$repo/:(top)bar"
    ln -s .codeo/1/qc.md "$repo/:x"
    echo visible > "$repo/:ok.txt"
    echo visible > "$repo/:(top)fine.txt"
    commit_in "$repo" work
    fake_agy "$repo" "$d"
    (cd "$repo" && bash "$script" run pr > /dev/null 2>&1) || true
    staged=$(staged_of "$d")
    assert_eq colon-secret no "$(has "$staged" "SECRET colon")"
    assert_eq colon-name no "$(has "$staged" ":foo")"
    assert_eq top-secret no "$(has "$staged" "SECRET top")"
    assert_eq top-name no "$(has "$staged" ":(top)bar")"
    assert_eq link-name no "$(has "$staged" ":x")"
    assert_eq link-target no "$(has "$staged" "qc.md")"
    assert_eq colon-ordinary yes "$(has "$staged" ":ok.txt")"
    assert_eq top-ordinary yes "$(has "$staged" ":(top)fine.txt")"
}

pr_diff_keeps_the_files_of_a_file_directory_swap() {
    local repo d="$scratch/stage-swap" staged
    repo=$(pr_repo)
    echo old > "$repo/swap"
    mkdir "$repo/rev"
    echo old > "$repo/rev/inner.txt"
    commit_in "$repo" ctx
    git -C "$repo" update-ref refs/remotes/origin/main HEAD
    rm "$repo/swap"
    mkdir "$repo/swap"
    echo new > "$repo/swap/inner.txt"
    commit_in "$repo" swap
    fake_agy "$repo" "$d"
    rc=0
    (cd "$repo" && bash "$script" run pr > /dev/null 2>&1) || rc=$?
    staged=$(staged_of "$d")
    assert_eq file-to-dir-exit 0 "$rc"
    assert_eq file-to-dir yes "$(has "$(cat "$d/input/files.txt")" swap/inner.txt)"
    assert_eq file-to-dir-diff yes "$(has "$staged" "+new")"
    rm -rf "$repo/rev"
    echo newfile > "$repo/rev"
    commit_in "$repo" reverse
    git -C "$repo" update-ref refs/remotes/origin/main HEAD~1
    d="$scratch/stage-swap2"
    fake_agy "$repo" "$d"
    (cd "$repo" && bash "$script" run pr > /dev/null 2>&1) || true
    assert_eq dir-to-file yes "$(has "$(cat "$d/input/files.txt")" rev)"
    assert_eq dir-to-file-diff yes "$(has "$(cat "$d/input/diff.patch")" "+newfile")"
}

pr_diffstat_shows_a_rename_in_full() {
    local repo d="$scratch/stage-ren" dir stat
    repo=$(pr_repo)
    dir=$(printf 'a%.0s' $(seq 35))/$(printf 'b%.0s' $(seq 35))
    mkdir -p "$repo/$dir"
    seq 1 200 > "$repo/$dir/f.txt"
    commit_in "$repo" ctx
    git -C "$repo" update-ref refs/remotes/origin/main HEAD
    git -C "$repo" mv "$dir/f.txt" "$dir/g.txt"
    echo 201 >> "$repo/$dir/g.txt"
    commit_in "$repo" rename
    fake_agy "$repo" "$d"
    (cd "$repo" && CODEO_REVIEW_PR_DIFF_MAX=100 bash "$script" run pr > /dev/null 2>&1) || true
    stat=$(cat "$d/input/diffstat.txt")
    assert_eq old-path yes "$(has "$stat" "$dir/f.txt")"
    assert_eq new-path yes "$(has "$stat" "$dir/g.txt")"
    assert_eq no-brace no "$(has "$stat" "{")"
    assert_eq no-arrow no "$(has "$stat" "=>")"
}

pr_bad_base_is_reported_before_the_extra_inputs() {
    local repo outside
    repo=$(pr_repo)
    # A header refusal comes after the base check: the bad base wins.
    printf '# Issue #5 — qc\n' > "$scratch/hdr3.md"
    pr_go "$repo" run pr --base nope "$scratch/hdr3.md"
    assert_eq header-exit 1 "$rc"
    assert_eq header-text "codeo: cannot diff against nope" "$err"
    # A refusal by name comes while the arguments are read: it wins over the bad base.
    outside=$(mktemp -d -p "$scratch")
    : > "$outside/qc.md"
    pr_go "$repo" run pr --base nope "$outside/qc.md"
    assert_eq name-exit 15 "$rc"
}

pr_empty_diff_is_exit_0_and_calls_nothing() {
    local repo note="review: nothing to send to agy (pr): no reviewable changes between origin/main and HEAD"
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
    assert_eq r-summary "No reviewable changes between origin/main and HEAD; agy was not called." "$(jq -r .summary <<< "$out")"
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

# cap_agy <repo> <dir>: point the repo's agy at a script that keeps what it was handed in <dir> (prompt, listing, file list,
# environment, argv) and answers with the findings sample.
cap_agy() {
    local name="cap-agy-$RANDOM"
    mkdir -p "$2"
    cat > "$scratch/stubbin/$name" << EOF
#!/usr/bin/env bash
if [[ "\${1:-}" == usage ]]; then exit 0; fi
printf '%s\n' "\$@" > "$2/argv"
for last in "\$@"; do :; done
printf '%s' "\$last" > "$2/prompt"
find . | sort > "$2/find"
cp repo-files.txt "$2/repo-files.txt" 2> /dev/null || true
env > "$2/env"
cat "$plugin_root/tests/fixtures/agy/findings-sample.json"
EOF
    chmod +x "$scratch/stubbin/$name"
    jq --arg c "$name" '.review.agy.command = $c' "$1/.codeo/config.json" > "$1/c.json" && mv "$1/c.json" "$1/.codeo/config.json"
}

# pr_work_repo: a repo with a committed change and files that must stay out of the repository copy; the committed
# config says repoContext false and names a map repository.
pr_work_repo() {
    local dir other
    dir=$(pr_repo)
    other=$(mktemp -d -p "$scratch")
    jq --arg m "$other" '.review.agy.repoContext = false | .review.agy.mapRepos = [$m]' "$dir/.codeo/config.json" > "$dir/c.json" \
        && mv "$dir/c.json" "$dir/.codeo/config.json"
    mkdir -p "$dir/src" "$dir/docs/plans" "$dir/.codeo/7" "$dir/sub"
    echo code > "$dir/src/keep.txt"
    echo p > "$dir/docs/plans/x.md"
    echo p > "$dir/.codeo/7/plan.md"
    echo p > "$dir/sub/plan.md"
    ln -s keep.txt "$dir/src/link"
    commit_in "$dir" work
    echo "$dir"
}

pr_always_sends_the_repository_copy() {
    local repo d="$scratch/cap1" extra="$scratch/extra.md" prompt
    repo=$(pr_work_repo)
    echo ctx > "$extra"
    pr_go "$repo" manifest pr "$extra"
    assert_eq manifest-exit 0 "$rc"
    assert_eq manifest-copy yes "$(has "$out" "review:   repository copy: ")"
    assert_eq manifest-copy-lines 1 "$(printf '%s\n' "$out" | grep -c 'repository copy')"
    assert_eq manifest-copy-plain 1 "$(printf '%s\n' "$out" | grep -c '^review:   repository copy: [0-9]* files, [0-9]* bytes$')"
    cap_agy "$repo" "$d"
    rc=0
    (cd "$repo" && bash "$script" run pr "$extra" > /dev/null 2>&1) || rc=$?
    assert_eq run-exit 0 "$rc"
    assert_eq kept-file yes "$(has "$(cat "$d/find")" "./repo/src/keep.txt")"
    assert_eq listing yes "$(has "$(cat "$d/find")" "./repo-files.txt")"
    assert_eq no-codeo no "$(has "$(cat "$d/find")" ".codeo")"
    assert_eq no-link no "$(has "$(cat "$d/find")" "./repo/src/link")"
    assert_eq no-dossier-name no "$(has "$(cat "$d/find")" "plan.md")"
    assert_eq no-plans no "$(has "$(cat "$d/find")" "docs/plans")"
    assert_eq list-no-plans no "$(has "$(cat "$d/repo-files.txt")" "plan")"
    assert_eq list-has-keep yes "$(has "$(cat "$d/repo-files.txt")" "repo/src/keep.txt")"
    prompt=$(cat "$d/prompt")
    # The prompt file names the list once (review.test.sh holds every point to that) and the run appends the one listing sentence.
    assert_eq prompt-file-names-list 1 "$(grep -c 'repo-files\.txt' "$plugin_root/lib/review/prompt-pr.txt")"
    assert_eq prompt-listing-sentence 1 "$(printf '%s' "$prompt" | grep -c '^The file repo-files\.txt lists every file')"
    assert_eq prompt-inputs $'input/diff.patch\ninput/files.txt\ninput/extra.md' "$(printf '%s\n' "$prompt" | grep '^input/')"
}

pr_ignores_mapRepos() {
    local repo d="$scratch/cap2"
    repo=$(pr_work_repo)
    pr_go "$repo" manifest pr
    assert_eq manifest-one-copy 1 "$(printf '%s\n' "$out" | grep -c 'repository copy')"
    assert_eq manifest-plain-copy 1 "$(printf '%s\n' "$out" | grep -c '^review:   repository copy: [0-9]* files, [0-9]* bytes$')"
    cap_agy "$repo" "$d"
    rc=0
    (cd "$repo" && bash "$script" run pr > /dev/null 2>&1) || rc=$?
    assert_eq run-exit 0 "$rc"
    assert_eq find-captured yes "$([[ -s $d/find ]] && echo yes || echo no)"
    assert_eq no-repos-dir no "$(has "$(cat "$d/find")" "./repos")"
}

pr_run_returns_the_findings_and_records_the_run() {
    local repo common log lines want_lines
    repo=$(pr_work_repo)
    pr_go "$repo" manifest pr
    want_lines=$out
    rc=0
    out=$(cd "$repo" && AGY_STUB_MODE=ok bash "$script" run pr 2> "$scratch/err") || rc=$?
    err=$(cat "$scratch/err")
    assert_eq exit 0 "$rc"
    assert_eq findings "$(jq -S .structured_output "$plugin_root/tests/fixtures/agy/findings-sample.json")" "$(printf '%s' "$out" | jq -S .)"
    assert_eq manifest-lines-total yes "$(has "$want_lines" "review:   total ")"
    assert_eq same-lines "$want_lines" "$(printf '%s\n' "$err" | grep '^review:')"
    common=$(cd "$repo" && cd "$(git rev-parse --git-common-dir)" && pwd -P)
    log="$common/codeo/agy-runs.jsonl"
    lines=$(wc -l < "$log" | tr -d ' ')
    assert_eq one-line 1 "$lines"
    assert_eq point pr "$(jq -r .point "$log")"
}

pr_keeps_the_agy_flags() {
    local repo
    repo=$(pr_work_repo)
    pr_go "$repo" run pr
    assert_eq exit 0 "$rc"
    assert_eq mode-plan 1 "$(grep -c '^plan$' "$plog")"
    assert_eq flag-mode 1 "$(grep -c -- '^--mode$' "$plog")"
    assert_eq slash 1 "$(grep -c -- '^--disable-slash-commands$' "$plog")"
    assert_eq schema 1 "$(grep -c -- '^--json-schema$' "$plog")"
}

pr_strips_the_environment() {
    local repo dump="$scratch/env.dump"
    repo=$(pr_work_repo)
    rm -f "$dump"
    rc=0
    (cd "$repo" && CODEO_HOME=/x CLAUDE_CONFIG_DIR=/y GH_TOKEN=secret ANTHROPIC_API_KEY=k ANTIGRAVITY_CSRF_TOKEN=c ANTIGRAVITY_OTHER=o SOME_SERVICE_TOKEN=s AGY_STUB_MODE=ok AGY_STUB_ENV_DUMP=$dump \
        bash "$script" run pr > /dev/null 2>&1) || rc=$?
    assert_eq exit 0 "$rc"
    assert_eq dumped yes "$([[ -s $dump ]] && echo yes || echo no)"
    assert_eq no-codeo 0 "$(grep -c '^CODEO_' "$dump" || true)"
    assert_eq no-claude 0 "$(grep -c '^CLAUDE_' "$dump" || true)"
    assert_eq no-anthropic 0 "$(grep -c '^ANTHROPIC_' "$dump" || true)"
    assert_eq no-antigravity 0 "$(grep -c '^ANTIGRAVITY_' "$dump" || true)"
    assert_eq no-token 0 "$(grep -c 'TOKEN' "$dump" || true)"
}

# leftovers: scratch directories (the kept unusable-output log is not one) under TMPDIR and brain directories under HOME, one count per line.
leftovers() {
    find "$TMPDIR" -mindepth 1 -maxdepth 1 -name 'tmp.*' | wc -l | tr -d ' '
    find "$HOME/.gemini" -mindepth 4 -maxdepth 4 -path '*/brain/*' 2> /dev/null | wc -l | tr -d ' '
}

pr_names_the_six_failures() {
    local repo spec mode want cause brain=44444444-4444-4444-8444-444444444444
    repo=$(pr_work_repo)
    for spec in not-signed-in:11:"not signed in" timeout:12:"timed out" error:13:"agy error" garbage:14:"unusable output"; do
        mode=${spec%%:*}
        want=${spec#*:}
        cause=${want#*:}
        want=${want%%:*}
        rm -rf "$HOME/.gemini"
        rc=0
        err=$(cd "$repo" && AGY_STUB_MODE=$mode AGY_STUB_BRAIN=$brain bash "$script" run pr 2>&1 > /dev/null) || rc=$?
        assert_eq "$mode exit" "$want" "$rc"
        assert_eq "$mode line" yes "$(has "$err" "codeo: agy not run: $cause")"
        assert_eq "$mode leftovers" $'0\n0' "$(leftovers)"
    done
    # a reply in the wrong shape (the map answer)
    rc=0
    err=$(cd "$repo" && AGY_STUB_MODE=reply AGY_STUB_REPLY="$plugin_root/tests/fixtures/agy/map-sample.json" bash "$script" run pr 2>&1 > /dev/null) || rc=$?
    assert_eq map-exit 14 "$rc"
    assert_eq map-line yes "$(has "$err" "codeo: agy not run: unusable output")"
    assert_eq map-leftovers $'0\n0' "$(leftovers)"
    # not installed
    jq '.review.agy.command = "nonexistent-agy"' "$repo/.codeo/config.json" > "$repo/c.json" && mv "$repo/c.json" "$repo/.codeo/config.json"
    rc=0
    err=$(cd "$repo" && bash "$script" run pr 2>&1 > /dev/null) || rc=$?
    assert_eq missing-exit 10 "$rc"
    assert_eq missing-line yes "$(has "$err" "codeo: agy not run: not installed")"
    assert_eq missing-leftovers $'0\n0' "$(leftovers)"
}

pr_scratch_is_removed() {
    local repo
    repo=$(pr_work_repo)
    pr_go "$repo" manifest pr
    assert_eq manifest-clean 0 "$(find "$TMPDIR" -mindepth 1 -maxdepth 1 -name 'tmp.*' | wc -l | tr -d ' ')"
    pr_go "$repo" run pr
    assert_eq run-clean 0 "$(find "$TMPDIR" -mindepth 1 -maxdepth 1 -name 'tmp.*' | wc -l | tr -d ' ')"
    printf '# Issue #5 — qc\n' > "$scratch/hdr2.md"
    pr_go "$repo" run pr "$scratch/hdr2.md"
    assert_eq refused 15 "$rc"
    assert_eq refused-clean 0 "$(find "$TMPDIR" -mindepth 1 -maxdepth 1 -name 'tmp.*' | wc -l | tr -d ' ')"
}

for c in pr_prompt_states_the_four_lenses pr_needs_no_file other_points_still_need_a_file pr_base_needs_a_value \
    pr_refuses_a_base_that_looks_like_an_option pr_refuses_an_unknown_flag pr_reserves_its_staged_names \
    manifest_pr_stages_the_diff_and_the_status_list pr_defaults_to_origin_baseBranch_and_honours_base \
    pr_diff_leaves_out_dossiers_and_plans pr_ignores_an_external_diff_driver pr_unresolved_base_is_exit_1 \
    pr_cuts_a_large_diff pr_leaves_a_header_file_out_of_the_diff pr_refuses_a_dossier_header_in_an_extra_input \
    pr_diff_leaves_out_dossier_shaped_paths pr_diffstat_keeps_full_paths pr_base_needs_a_ref_not_empty pr_empty_diff_is_exit_0_and_calls_nothing \
    pr_diff_leaves_out_a_changed_submodule pr_diff_leaves_out_a_symlink pr_diff_handles_odd_path_names \
    pr_diff_takes_magic_looking_paths_literally pr_diff_keeps_the_files_of_a_file_directory_swap \
    pr_diffstat_shows_a_rename_in_full pr_bad_base_is_reported_before_the_extra_inputs \
    pr_empty_diff_still_refuses_a_bad_input pr_always_sends_the_repository_copy pr_ignores_mapRepos \
    pr_run_returns_the_findings_and_records_the_run pr_keeps_the_agy_flags pr_strips_the_environment pr_names_the_six_failures \
    pr_scratch_is_removed; do
    case_desc=$c
    "$c"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
