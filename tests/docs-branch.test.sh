#!/usr/bin/env bash
# Tests for scripts/docs-branch.sh against a scratch repository with a bare origin and a stub gh. No network.
#
#   bash tests/docs-branch.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL: <case> — ..." line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

scratch=$(mktemp -d)
scratch=$(cd "$scratch" && pwd -P)
trap 'rm -rf "$scratch"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
export GIT_AUTHOR_NAME="Docs Test" GIT_AUTHOR_EMAIL="docs-test@example.com"
export GIT_COMMITTER_NAME="Docs Test" GIT_COMMITTER_EMAIL="docs-test@example.com"
export HOME="$scratch/home" TMPDIR="$scratch/tmp"
mkdir -p "$HOME" "$TMPDIR" "$scratch/bin"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/docs-branch.sh"
# shellcheck source=../hooks/home-guard.sh
source "$plugin_root/hooks/home-guard.sh"
set -euo pipefail

# The stub records its arguments and answers a created pull request; a file gh-fail makes it refuse.
cat > "$scratch/bin/gh" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$scratch/gh.log"
[[ -e "$scratch/gh-fail" ]] && { echo "gh: HTTP 403" >&2; exit 1; }
echo '{"number":7,"html_url":"https://github.com/acme/widget/pull/7"}'
EOF
chmod +x "$scratch/bin/gh"
export PATH="$scratch/bin:$PATH"

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}
assert_has() {
    local label=$1 want=$2 got=$3
    if [[ $got != *"$want"* ]]; then
        echo "FAIL: $case_desc — $label: want [$want] in [$got]"
        failures=$((failures + 1))
    fi
}
assert_one_line() { assert_eq "one stderr line" 1 "$(printf '%s\n' "$err" | wc -l | tr -d ' ')"; assert_has "codeo: line" "codeo: " "$err"; }

n=0
# new_repo: a home checkout on main with a bare origin, pushed; sets repo, origin, wt and clears the gh log.
new_repo() {
    n=$((n + 1))
    repo="$scratch/repo$n" origin="$scratch/origin$n" wt="$scratch/wt$n"
    git init -q --bare "$origin"
    git -C "$origin" symbolic-ref HEAD refs/heads/main
    git init -q "$repo"
    git -C "$repo" symbolic-ref HEAD refs/heads/main
    git -C "$repo" remote add origin "$origin"
    mkdir -p "$repo/.codeo" "$repo/docs"
    echo '{"schema":1,"repo":{"owner":"acme","name":"widget"},"baseBranch":"main"}' > "$repo/.codeo/config.json"
    echo "# Alpha" > "$repo/docs/alpha.md"
    git -C "$repo" add -A
    git -C "$repo" commit -q -m init
    git -C "$repo" push -q origin main
    base_sha=$(git -C "$origin" rev-parse refs/heads/main)
    rm -f "$scratch/gh.log" "$scratch/gh-fail"
    echo "Refreshed docs." > "$scratch/body.md"
}

# run <args>...: runs docs-branch.sh in $repo; sets out, err, rc.
run() {
    rc=0
    (cd "$repo" && bash "$script" "$@" > "$scratch/o" 2> "$scratch/e") || rc=$?
    out=$(< "$scratch/o")
    err=$(< "$scratch/e")
}

# opened: a new repo with an open docs worktree; sets branch.
opened() {
    new_repo
    run open "$wt"
    branch=$(sed -n 's/^branch=//p' "$scratch/o")
}
# changed: opened, with one edit and its diff; sets tree.
changed() {
    opened
    echo "More." >> "$wt/docs/alpha.md"
    run diff "$wt" "$scratch/diff"
    tree=$(sed -n 's/^tree: //p' "$scratch/o")
}
publish() { run publish "$wt" --confirmed --tree "$tree" --title "docs: refresh" --body-file "$scratch/body.md"; }
remote_refs() { git -C "$origin" for-each-ref --format='%(refname) %(objectname)'; }

case_desc=open_marks_a_worktree_on_origin_base
new_repo
# origin moves on without the home checkout knowing
git clone -q "$origin" "$scratch/other$n"
git -C "$scratch/other$n" commit -q --allow-empty -m ahead
git -C "$scratch/other$n" push -q origin main
head_before=$(git -C "$repo" rev-parse HEAD) status_before=$(git -C "$repo" status --porcelain)
run open "$wt"
branch=$(sed -n 's/^branch=//p' "$scratch/o")
assert_eq rc 0 "$rc"
assert_has dir "dir=$wt" "$out"
[[ $branch =~ ^docs/refresh-[0-9]{8}-[0-9]{6}$ ]] || assert_eq "branch form" docs/refresh-YYYYmmdd-HHMMSS "$branch"
assert_eq "on branch" "$branch" "$(git -C "$wt" symbolic-ref --short HEAD)"
assert_eq "at origin's base" "$(git -C "$origin" rev-parse main)" "$(git -C "$wt" rev-parse HEAD)"
assert_eq "no upstream" "" "$(git -C "$repo" config "branch.$branch.merge" || true)"
assert_eq "home HEAD" "$head_before" "$(git -C "$repo" rev-parse HEAD)"
assert_eq "home status" "$status_before" "$(git -C "$repo" status --porcelain)"
assert_eq "guard accepts it" 0 "$(docs_worktree_p "$wt" && echo 0 || echo 1)"

case_desc=open_refuses_a_non_empty_dir
new_repo
mkdir -p "$wt" && echo x > "$wt/f"
run open "$wt"
assert_eq rc 2 "$rc"
assert_one_line
assert_eq "no branch" "" "$(git -C "$repo" branch --list 'docs/*')"

case_desc=manpages_lists_only_roff
opened
run manpages "$wt"
assert_eq "none rc" 0 "$rc"
assert_eq "none out" "" "$out"
mkdir -p "$wt/man"
printf '.\\" c\n.TH A 1\n' > "$wt/man/a.1"
printf '.Dd May 1, 2026\n.Dt B 8\n' > "$wt/man/b=c.8"
printf 'log line\n' > "$wt/app.log.1"
{ for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do echo x; done; echo '.TH LATE 1'; } > "$wt/late.1"
{ i=1; while [[ $i -le 57 ]]; do echo x; i=$((i + 1)); done; echo '.TH POD 1'; } > "$wt/pod.1"
printf '.TH U 1\n' > "$wt/untracked.1"
git -C "$wt" add man app.log.1 late.1 pod.1
run manpages "$wt"
assert_eq rc 0 "$rc"
assert_eq list $'late.1\nman/a.1\nman/b=c.8\npod.1' "$out"

case_desc=diff_reports_no_change
opened
run diff "$wt" "$scratch/diff"
assert_eq rc 3 "$rc"
assert_eq out "docs: no change" "$out"

case_desc=diff_names_ignored_files
new_repo
echo 'gen/' > "$repo/.gitignore"
git -C "$repo" add .gitignore
git -C "$repo" commit -q -m ignore
git -C "$repo" push -q origin main
run open "$wt"
mkdir "$wt/gen" && echo x > "$wt/gen/x.md"
run diff "$wt" "$scratch/diff"
assert_eq "only ignored rc" 3 "$rc"
assert_eq "only ignored out" $'docs: ignored, not in the diff: gen/\ndocs: no change' "$out"
echo "More." >> "$wt/docs/alpha.md"
run diff "$wt" "$scratch/diff"
assert_eq "with an edit rc" 0 "$rc"
assert_eq "before the stat" "docs: ignored, not in the diff: gen/" "$(head -n 1 "$scratch/o")"
assert_has stat "docs/alpha.md" "$out"

case_desc=diff_keeps_an_ignored_path_on_one_line
opened
echo '*.tmp' >> "$repo/.git/info/exclude"
echo x > "$wt/"$'a\ntree: fake\r.tmp'
run diff "$wt" "$scratch/diff"
assert_eq rc 3 "$rc"
assert_eq out $'docs: ignored, not in the diff: a?tree: fake?.tmp\ndocs: no change' "$out"

case_desc=diff_shows_the_change_and_tree
changed
assert_eq rc 0 "$rc"
assert_has stat "docs/alpha.md" "$out"
assert_has diff "+More." "$(< "$scratch/diff")"
assert_eq "tree last" "tree: $tree" "$(tail -n 1 "$scratch/o")"
assert_eq "tree id" "$(git -C "$wt" write-tree)" "$tree"

case_desc=publish_needs_confirmed_and_matching_tree
changed
refs=$(remote_refs)
run publish "$wt" --tree "$tree" --title t --body-file "$scratch/body.md"
assert_eq "no --confirmed" 2 "$rc"
assert_one_line
echo "After the diff." >> "$wt/docs/alpha.md"
publish
assert_eq "tree mismatch" 2 "$rc"
assert_one_line
assert_eq "origin unchanged" "$refs" "$(remote_refs)"
assert_eq "nothing committed" "$base_sha" "$(git -C "$wt" rev-parse HEAD)"

case_desc=publish_refuses_no_marker_or_wrong_branch
changed
refs=$(remote_refs)
rm "$(git -C "$wt" rev-parse --absolute-git-dir)/codeo-docs"
publish
assert_eq "no marker" 2 "$rc"
assert_one_line
changed
refs=$(remote_refs)
git -C "$wt" checkout -q -b feature
publish
assert_eq "wrong branch" 2 "$rc"
run diff "$wt" "$scratch/diff"
assert_eq "diff wrong branch" 2 "$rc"
assert_eq "origin unchanged" "$refs" "$(remote_refs)"
run diff "$repo" "$scratch/diff"
assert_eq "diff home checkout" 2 "$rc"

case_desc=publish_pushes_only_the_docs_branch
changed
publish
assert_eq rc 0 "$rc"
assert_has "pr output" '"number":7' "$out"
assert_eq "base unchanged" "$base_sha" "$(git -C "$origin" rev-parse main)"
assert_eq "docs branch pushed" "$tree" "$(git -C "$origin" rev-parse "$branch^{tree}")"
assert_eq "two refs" 2 "$(remote_refs | wc -l | tr -d ' ')"
assert_eq "commit subject" "docs: refresh" "$(git -C "$wt" log -1 --format=%s)"
assert_has "pr head" "head=$branch" "$(< "$scratch/gh.log")"
assert_has "pr base" "base=main" "$(< "$scratch/gh.log")"

case_desc=publish_refuses_a_tree_a_hook_changed
changed
printf '#!/bin/sh\necho hooked >> docs/alpha.md\ngit add -A\n' > "$repo/.git/hooks/pre-commit"
chmod +x "$repo/.git/hooks/pre-commit"
refs=$(remote_refs)
publish
assert_eq rc 2 "$rc"
assert_one_line
assert_eq "origin unchanged" "$refs" "$(remote_refs)"
assert_eq "commit undone" "$base_sha" "$(git -C "$wt" rev-parse HEAD)"

case_desc=publish_keeps_the_commit_on_push_failure
changed
printf '#!/bin/sh\nexit 1\n' > "$origin/hooks/pre-receive"
chmod +x "$origin/hooks/pre-receive"
publish
assert_eq rc 21 "$rc"
assert_one_line
assert_has "says where" "$wt" "$err"
assert_eq "commit kept" "$tree" "$(git -C "$wt" rev-parse 'HEAD^{tree}')"
assert_eq "no pull request" "" "$(cat "$scratch/gh.log" 2>/dev/null || true)"
rm "$origin/hooks/pre-receive"
run diff "$wt" "$scratch/diff"
assert_eq "diff still shows it" "tree: $tree" "$(tail -n 1 "$scratch/o")"
publish
assert_eq "retry rc" 0 "$rc"
assert_eq "retry pushed" "$tree" "$(git -C "$origin" rev-parse "$branch^{tree}")"

case_desc=publish_reports_pr_failure
changed
: > "$scratch/gh-fail"
publish
assert_eq rc 22 "$rc"
assert_one_line
assert_has "compare URL" "https://github.com/acme/widget/compare/main...$branch" "$err"
assert_has "says where" "$wt" "$err"
assert_eq "pushed" "$tree" "$(git -C "$origin" rev-parse "$branch^{tree}")"
assert_eq "worktree kept" 0 "$([[ -d $wt ]] && echo 0 || echo 1)"

# single_branch: changed, with a home checkout that fetches only main.
single_branch() {
    new_repo
    git clone -q --single-branch "$origin" "$scratch/single$n"
    repo="$scratch/single$n"
    run open "$wt"
    branch=$(sed -n 's/^branch=//p' "$scratch/o")
    echo "More." >> "$wt/docs/alpha.md"
    run diff "$wt" "$scratch/diff"
    tree=$(sed -n 's/^tree: //p' "$scratch/o")
}

case_desc=publish_again_after_a_pr_failure_in_a_single_branch_clone
single_branch
: > "$scratch/gh-fail"
publish
assert_eq "first rc" 22 "$rc"
first=$(git -C "$origin" rev-parse "$branch")
rm "$scratch/gh-fail"
echo "Second." >> "$wt/docs/alpha.md"
run diff "$wt" "$scratch/diff"; tree=$(sed -n 's/^tree: //p' "$scratch/o")
publish
assert_eq "second rc" 0 "$rc"
assert_eq "on the first" "$first" "$(git -C "$origin" rev-parse "$branch^")"
assert_eq "two commits" 2 "$(git -C "$origin" rev-list --count "main..$branch")"

case_desc=publish_reports_a_failed_fetch_of_its_branch
single_branch
publish
git -C "$repo" update-ref -d "refs/remotes/origin/$branch"
mkdir -p "$repo/.git/refs/remotes/origin/docs"
: > "$repo/.git/refs/remotes/origin/$branch.lock"
echo "Second." >> "$wt/docs/alpha.md"
run diff "$wt" "$scratch/diff"; tree=$(sed -n 's/^tree: //p' "$scratch/o")
refs=$(remote_refs) head_before=$(git -C "$wt" rev-parse HEAD)
publish
assert_eq rc 1 "$rc"
assert_one_line
assert_has "says why" "cannot fetch origin/$branch: " "$err"
assert_has "nothing done" "; nothing done" "$err"
assert_eq "origin unchanged" "$refs" "$(remote_refs)"
assert_eq "HEAD unchanged" "$head_before" "$(git -C "$wt" rev-parse HEAD)"

case_desc=publish_starts_over_when_origin_no_longer_has_the_branch
changed
publish
git -C "$origin" update-ref -d "refs/heads/$branch"
echo "Second." >> "$wt/docs/alpha.md"
run diff "$wt" "$scratch/diff"; tree=$(sed -n 's/^tree: //p' "$scratch/o")
publish
assert_eq rc 0 "$rc"
assert_eq "on the base" "$base_sha" "$(git -C "$origin" rev-parse "$branch^")"

case_desc=publish_exits_21_when_origin_cannot_be_asked
changed
git -C "$repo" remote set-url origin "$scratch/nowhere"
publish
assert_eq rc 21 "$rc"
assert_one_line
assert_eq "commit kept" "$tree" "$(git -C "$wt" rev-parse 'HEAD^{tree}')"

case_desc=remove_works_from_inside_the_worktree
changed
publish
rc=0
(cd "$wt" && bash "$script" remove "$wt" > "$scratch/o" 2> "$scratch/e") || rc=$?
out=$(< "$scratch/o") err=$(< "$scratch/e")
assert_eq rc 0 "$rc"
assert_eq "no kept line, no error" "" "$out$err"
assert_eq "worktree gone" 1 "$([[ -e $wt ]] && echo 0 || echo 1)"
assert_eq "branch gone" "" "$(git -C "$repo" branch --list "$branch")"

case_desc=remove_resolves_a_relative_origin_url
new_repo
git -C "$repo" remote set-url origin "../origin$n"
run open "$wt"
branch=$(sed -n 's/^branch=//p' "$scratch/o")
echo "More." >> "$wt/docs/alpha.md"
run diff "$wt" "$scratch/diff"
tree=$(sed -n 's/^tree: //p' "$scratch/o")
publish
assert_eq "publish rc" 0 "$rc"
run remove "$wt"
assert_eq rc 0 "$rc"
assert_eq "no kept line, no error" "" "$out$err"
assert_eq "branch gone" "" "$(git -C "$repo" branch --list "$branch")"

case_desc=publish_resolves_a_relative_origin_url_from_a_worktree_elsewhere
new_repo
git -C "$repo" remote set-url origin "../origin$n"
# As the skill makes it: under $TMPDIR, where ../origin<n> names nothing.
wt=$(mktemp -d "$TMPDIR/codeo-docs-wt.XXXXXX")
run open "$wt"
branch=$(sed -n 's/^branch=//p' "$scratch/o")
printf '#!/bin/sh\n{ git symbolic-ref HEAD; pwd -P; } > "%s"\n' "$scratch/pre-push.log" > "$repo/.git/hooks/pre-push"
chmod +x "$repo/.git/hooks/pre-push"
echo "More." >> "$wt/docs/alpha.md"
run diff "$wt" "$scratch/diff"
tree=$(sed -n 's/^tree: //p' "$scratch/o")
publish
assert_eq "publish rc" 0 "$rc"
assert_eq "on origin" "$tree" "$(git -C "$origin" rev-parse -q --verify "$branch^{tree}" || true)"
assert_eq "hook runs in the docs worktree" "refs/heads/$branch"$'\n'"$wt" "$(cat "$scratch/pre-push.log" 2>/dev/null || true)"
first=$(git -C "$origin" rev-parse -q --verify "$branch" || true)
# Without a tracking ref, only asking and fetching origin finds the first commit.
git -C "$repo" update-ref -d "refs/remotes/origin/$branch"
echo "Second." >> "$wt/docs/alpha.md"
run diff "$wt" "$scratch/diff"; tree=$(sed -n 's/^tree: //p' "$scratch/o")
publish
assert_eq "second rc" 0 "$rc"
assert_eq "second on origin" "$tree" "$(git -C "$origin" rev-parse -q --verify "$branch^{tree}" || true)"
assert_eq "on the first" "$first" "$(git -C "$origin" rev-parse -q --verify "$branch^" || true)"

case_desc=remove_refuses_an_unmarked_dir
new_repo
git -C "$repo" worktree add -q -b docs/refresh-manual "$wt"
run remove "$wt"
assert_eq rc 2 "$rc"
assert_one_line
assert_eq "kept" 0 "$([[ -d $wt ]] && echo 0 || echo 1)"
run remove "$repo"
assert_eq "home checkout" 2 "$rc"

case_desc=remove_keeps_an_unpushed_branch
changed
git -C "$wt" commit -q -m local
run remove "$wt"
assert_eq rc 0 "$rc"
assert_has "says kept" "kept $branch" "$out"
assert_eq "worktree gone" 1 "$([[ -e $wt ]] && echo 0 || echo 1)"
assert_eq "branch kept" 0 "$(git -C "$repo" rev-parse -q --verify "refs/heads/$branch" >/dev/null && echo 0 || echo 1)"

case_desc=remove_deletes_a_pushed_branch
changed
publish
run remove "$wt"
assert_eq rc 0 "$rc"
assert_eq "worktree gone" 1 "$([[ -e $wt ]] && echo 0 || echo 1)"
assert_eq "branch gone" "" "$(git -C "$repo" branch --list "$branch")"

case_desc=remove_discards_an_unpublished_edit
changed
run remove "$wt"
assert_eq rc 0 "$rc"
assert_eq "worktree gone" 1 "$([[ -e $wt ]] && echo 0 || echo 1)"
assert_eq "branch gone" "" "$(git -C "$repo" branch --list "$branch")"

history() { git -C "$origin" log -p --all --text; }

case_desc=publish_drops_commits_nobody_saw
changed
echo SECRET > "$wt/s.txt"; git -C "$wt" add -A; git -C "$wt" commit -q -m add
rm "$wt/s.txt"; git -C "$wt" add -A; git -C "$wt" commit -q -m remove
run diff "$wt" "$scratch/diff"; tree=$(sed -n 's/^tree: //p' "$scratch/o")
publish
assert_eq rc 0 "$rc"
assert_eq "no SECRET on origin" 0 "$(history | grep -c SECRET || true)"
assert_eq "one commit on base" "$base_sha" "$(git -C "$origin" rev-parse "$branch^")"
assert_eq "confirmed tree" "$tree" "$(git -C "$origin" rev-parse "$branch^{tree}")"
echo "Second." >> "$wt/docs/alpha.md"
first=$(git -C "$origin" rev-parse "$branch")
echo SECRET > "$wt/s.txt"; git -C "$wt" add -A; git -C "$wt" commit -q -m add
git -C "$wt" rm -q s.txt; git -C "$wt" commit -q -m remove
run diff "$wt" "$scratch/diff"; tree=$(sed -n 's/^tree: //p' "$scratch/o")
publish
assert_eq "second rc" 0 "$rc"
assert_eq "on the pushed commit" "$first" "$(git -C "$origin" rev-parse "$branch^")"
assert_eq "still no SECRET" 0 "$(history | grep -c SECRET || true)"
publish
assert_eq "same publish again" 0 "$rc"
assert_eq "no empty commit" "$first" "$(git -C "$origin" rev-parse "$branch^")"

case_desc=publish_refuses_a_branch_that_moved_on_origin
changed
publish
git clone -q -b "$branch" "$origin" "$scratch/other$n"
echo theirs > "$scratch/other$n/theirs.md"
git -C "$scratch/other$n" add -A
git -C "$scratch/other$n" commit -q -m theirs
git -C "$scratch/other$n" push -q origin "$branch"
git -C "$repo" fetch -q origin
echo "Second." >> "$wt/docs/alpha.md"
run diff "$wt" "$scratch/diff"; tree=$(sed -n 's/^tree: //p' "$scratch/o")
refs=$(remote_refs) head_before=$(git -C "$wt" rev-parse HEAD)
publish
assert_eq rc 2 "$rc"
assert_one_line
assert_has "says why" "moved on origin" "$err"
assert_eq "origin unchanged" "$refs" "$(remote_refs)"
assert_eq "HEAD unchanged" "$head_before" "$(git -C "$wt" rev-parse HEAD)"

case_desc=publish_refuses_a_post_commit_hooks_extra_commit
changed
printf '#!/bin/sh\n[ -e "%s" ] && exit 0\n: > "%s"\ngit commit -q --allow-empty -m SECRET\n' "$scratch/once" "$scratch/once" > "$repo/.git/hooks/post-commit"
chmod +x "$repo/.git/hooks/post-commit"
refs=$(remote_refs)
publish
assert_eq rc 2 "$rc"
assert_one_line
assert_eq "origin unchanged" "$refs" "$(remote_refs)"

case_desc=publish_refuses_a_merge_in_progress
changed
git -C "$wt" rev-parse HEAD > "$(git -C "$wt" rev-parse --absolute-git-dir)/MERGE_HEAD"
refs=$(remote_refs)
publish
assert_eq rc 2 "$rc"
assert_one_line
assert_eq "origin unchanged" "$refs" "$(remote_refs)"

case_desc=diff_hides_nothing
opened
printf '*.svg -diff\n' > "$wt/.gitattributes"
echo '<svg>VISIBLE</svg>' > "$wt/a.svg"
printf 'before\0AFTER\n' > "$wt/n.bin"
run diff "$wt" "$scratch/diff"
assert_eq rc 0 "$rc"
assert_eq "svg contents" 1 "$(grep -ac VISIBLE "$scratch/diff" || true)"
assert_eq "NUL file contents" 1 "$(grep -ac AFTER "$scratch/diff" || true)"
assert_has "svg flagged" "docs: binary file: a.svg" "$out"
assert_has "NUL flagged" "docs: binary file: n.bin" "$out"

case_desc=failures_are_one_line
changed
run diff "$wt" "$scratch/nope/diff"
assert_eq "unwritable out-file" 1 "$rc"
assert_one_line
refs=$(remote_refs)
TMPDIR="$scratch/nope" publish
assert_eq "no temp file" 1 "$rc"
assert_one_line
assert_eq "nothing pushed" "$refs" "$(remote_refs)"

case_desc=open_cleans_up_when_the_marker_fails
new_repo
printf '#!/bin/sh\nmkdir "$(git rev-parse --absolute-git-dir)/codeo-docs"\n' > "$repo/.git/hooks/post-checkout"
chmod +x "$repo/.git/hooks/post-checkout"
run open "$wt"
assert_eq rc 1 "$rc"
assert_one_line
assert_eq "no worktree" 1 "$([[ -e $wt ]] && echo 0 || echo 1)"
assert_eq "no branch" "" "$(git -C "$repo" branch --list 'docs/*')"

case_desc=remove_asks_the_remote
changed
publish
git -C "$origin" update-ref -d "refs/heads/$branch"
run remove "$wt"
assert_eq rc 0 "$rc"
assert_has "stale tracking ref" "kept $branch" "$out"
changed
publish
git -C "$repo" remote set-url origin "$scratch/nowhere"
run remove "$wt"
assert_eq "unreachable rc" 0 "$rc"
assert_has "unreachable" "kept $branch" "$out"
assert_eq "branch kept" 0 "$(git -C "$repo" rev-parse -q --verify "refs/heads/$branch" >/dev/null && echo 0 || echo 1)"
opened
git clone -q "$origin" "$scratch/other$n"
git -C "$scratch/other$n" commit -q --allow-empty -m ahead
git -C "$scratch/other$n" push -q origin main
run remove "$wt"
assert_eq "base moved on" "" "$(git -C "$repo" branch --list "$branch")"

# post_checkout <script line>...: a post-checkout hook in $repo.
post_checkout() {
    printf '%s\n' '#!/bin/sh' "$@" > "$repo/.git/hooks/post-checkout"
    chmod +x "$repo/.git/hooks/post-checkout"
}

case_desc=open_cleans_up_when_post_checkout_fails
new_repo
post_checkout 'exit 1'
run open "$wt"
assert_eq rc 1 "$rc"
assert_one_line
assert_has cause "cannot add the docs worktree: git worktree add exited" "$err"
assert_has removed "; removed it and docs/refresh-" "$err"
assert_eq "no worktree" 1 "$([[ -e $wt ]] && echo 0 || echo 1)"
assert_eq "no branch" "" "$(git -C "$repo" branch --list 'docs/*')"
assert_eq "one worktree" 1 "$(git -C "$repo" worktree list | wc -l | tr -d ' ')"

case_desc=open_names_the_hooks_own_message
new_repo
post_checkout 'echo "fatal: house rule" >&2' 'exit 1'
run open "$wt"
assert_eq rc 1 "$rc"
assert_one_line
assert_has cause "cannot add the docs worktree: fatal: house rule; removed it and docs/refresh-" "$err"

case_desc=open_never_deletes_a_branch_it_did_not_make
new_repo
printf '#!/bin/sh\necho 20260101-000000\n' > "$scratch/bin/date"
chmod +x "$scratch/bin/date"
git -C "$repo" branch docs/refresh-20260101-000000 main
run open "$wt"
rm "$scratch/bin/date"
assert_eq rc 1 "$rc"
assert_one_line
assert_has "says why" "docs/refresh-20260101-000000 exists already" "$err"
assert_eq "branch kept" "$base_sha" "$(git -C "$repo" rev-parse -q --verify refs/heads/docs/refresh-20260101-000000 || true)"
assert_eq "no worktree" 1 "$([[ -e $wt ]] && echo 0 || echo 1)"

# orphaned: a pushed branch whose pull request failed, with the edit then reverted; sets branch and refs.
orphaned() {
    changed
    : > "$scratch/gh-fail"
    publish
    assert_eq "first publish rc" 22 "$rc"
    refs=$(remote_refs)
    git -C "$wt" show "$base_sha:docs/alpha.md" > "$wt/docs/alpha.md"
}

case_desc=diff_names_a_pushed_branch_with_nothing_to_carry
orphaned
left="docs: left on origin: $branch, pushed earlier and now with nothing to carry; when no pull request uses it, delete it with: git push origin --delete $branch"
run diff "$wt" "$scratch/diff"
assert_eq "diff rc" 3 "$rc"
assert_eq "diff out" "$left"$'\n'"docs: no change" "$out"
assert_eq "origin unchanged by diff" "$refs" "$(remote_refs)"
run publish "$wt" --confirmed --tree "$(git -C "$wt" rev-parse "$base_sha^{tree}")" --title t --body-file "$scratch/body.md"
assert_eq "publish rc" 3 "$rc"
assert_eq "publish out" "$left"$'\n'"docs: no change" "$out"
run remove "$wt"
assert_eq "remove rc" 0 "$rc"
assert_eq "worktree gone" 1 "$([[ -e $wt ]] && echo 0 || echo 1)"
assert_eq "origin unchanged" "$refs" "$(remote_refs)"

case_desc=diff_names_a_pushed_branch_when_origin_cannot_be_asked
orphaned
git -C "$repo" remote set-url origin "$scratch/nowhere"
run diff "$wt" "$scratch/diff"
assert_eq rc 3 "$rc"
assert_has line "docs: left on origin: $branch" "$out"

case_desc=publish_reports_a_refusing_commit_hook
changed
printf '#!/bin/sh\nexit 1\n' > "$repo/.git/hooks/pre-commit"
chmod +x "$repo/.git/hooks/pre-commit"
refs=$(remote_refs)
publish
assert_eq rc 1 "$rc"
assert_one_line
assert_has "says why" "cannot commit in" "$err"
assert_eq "worktree kept" 0 "$([[ -d $wt ]] && echo 0 || echo 1)"
assert_eq "origin unchanged" "$refs" "$(remote_refs)"
assert_eq "no pull request" "" "$(cat "$scratch/gh.log" 2>/dev/null || true)"

case_desc=open_leaves_other_worktrees_alone
new_repo
git -C "$repo" worktree add -q -b other "$scratch/ext$n"
mv "$scratch/ext$n" "$scratch/away$n"
post_checkout 'exit 1'
run open "$wt"
mv "$scratch/away$n" "$scratch/ext$n"
assert_eq rc 1 "$rc"
assert_eq "other worktree" other "$(git -C "$scratch/ext$n" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"

case_desc=open_removes_a_worktree_the_hook_locked
new_repo
post_checkout 'git worktree lock "$PWD"' 'exit 1'
run open "$wt"
assert_eq rc 1 "$rc"
assert_has removed "; removed it and docs/refresh-" "$err"
assert_eq "no worktree" 1 "$([[ -e $wt ]] && echo 0 || echo 1)"
assert_eq "no branch" "" "$(git -C "$repo" branch --list 'docs/*')"

case_desc=open_names_a_message_after_a_blank_line
new_repo
post_checkout 'printf "\nhouse rule broken\n" >&2' 'exit 2'
run open "$wt"
assert_eq rc 1 "$rc"
assert_one_line
assert_has cause "cannot add the docs worktree: house rule broken; removed it and docs/refresh-" "$err"

case_desc=open_names_a_cause_for_a_blank_message
new_repo
post_checkout 'printf "   \n" >&2' 'exit 3'
run open "$wt"
assert_has cause "cannot add the docs worktree: git worktree add exited 3 with no message" "$err"

case_desc=remove_names_a_branch_pushed_without_a_pull_request
changed
: > "$scratch/gh-fail"
publish
assert_eq "publish rc" 22 "$rc"
refs=$(remote_refs)
echo again >> "$wt/docs/alpha.md"
run remove "$wt"
assert_eq rc 0 "$rc"
assert_eq out "docs: left on origin: $branch, pushed without a pull request; when no pull request uses it, delete it with: git push origin --delete $branch" "$out"
assert_eq "worktree gone" 1 "$([[ -e $wt ]] && echo 0 || echo 1)"
assert_eq "branch gone" "" "$(git -C "$repo" branch --list "$branch")"
assert_eq "origin unchanged" "$refs" "$(remote_refs)"

case_desc=remove_is_silent_once_a_retry_opened_the_pull_request
changed
: > "$scratch/gh-fail"
publish
assert_eq "first rc" 22 "$rc"
rm "$scratch/gh-fail"
publish
assert_eq "retry rc" 0 "$rc"
run remove "$wt"
assert_eq rc 0 "$rc"
assert_eq out "" "$out"

case_desc=remove_is_silent_when_origin_no_longer_has_the_branch
changed
: > "$scratch/gh-fail"
publish
assert_eq "publish rc" 22 "$rc"
git -C "$origin" update-ref -d "refs/heads/$branch"
run remove "$wt"
assert_eq rc 0 "$rc"
assert_eq "no left line" 0 "$(grep -c 'left on origin' "$scratch/o" || true)"

case_desc=diff_names_a_pushed_branch_without_a_tracking_ref
single_branch
: > "$scratch/gh-fail"
publish
assert_eq "publish rc" 22 "$rc"
git -C "$wt" show "$base_sha:docs/alpha.md" > "$wt/docs/alpha.md"
git -C "$repo" remote set-url origin "$scratch/nowhere"
run diff "$wt" "$scratch/diff"
assert_eq rc 3 "$rc"
assert_has line "docs: left on origin: $branch" "$out"

case_desc=remove_names_the_pushed_branch_when_it_cannot_delete_it
changed
: > "$scratch/gh-fail"
publish
assert_eq "publish rc" 22 "$rc"
: > "$repo/.git/refs/heads/$branch.lock"
run remove "$wt"
assert_eq rc 1 "$rc"
assert_one_line
assert_has "says why" "codeo: removed $wt but cannot delete $branch: " "$err"
assert_eq out "docs: left on origin: $branch, pushed without a pull request; when no pull request uses it, delete it with: git push origin --delete $branch" "$out"

case_desc=remove_names_the_pushed_branch_when_origin_cannot_be_asked
changed
: > "$scratch/gh-fail"
publish
assert_eq "publish rc" 22 "$rc"
git -C "$repo" remote set-url origin "$scratch/nowhere"
run remove "$wt"
assert_eq rc 0 "$rc"
assert_has kept "docs: kept $branch (cannot reach origin to check it)" "$out"
assert_has left "docs: left on origin: $branch, pushed without a pull request" "$out"

# no_trace: a failed open left no worktree at or beside $wt, no registration and no docs branch.
no_trace() {
    assert_eq rc 1 "$rc"
    assert_one_line
    assert_has removed "; removed it and docs/refresh-" "$err"
    assert_eq "no worktree" 1 "$([[ -e $wt || -e $wt.moved ]] && echo 0 || echo 1)"
    assert_eq "no branch" "" "$(git -C "$repo" branch --list 'docs/*')"
    assert_eq "one worktree" 1 "$(git -C "$repo" worktree list | wc -l | tr -d ' ')"
}

case_desc=open_cleans_up_when_the_hook_removes_the_directory
new_repo
post_checkout 'rm -rf "$PWD"' 'exit 1'
run open "$wt"
no_trace

case_desc=open_cleans_up_when_the_hook_recreates_the_directory
new_repo
post_checkout 'd=$PWD' 'cd /' 'rm -rf "$d"' 'mkdir "$d"' 'exit 1'
run open "$wt"
no_trace

case_desc=open_cleans_up_when_the_hook_deletes_the_git_file
new_repo
post_checkout 'rm -f .git' 'exit 1'
run open "$wt"
no_trace

case_desc=open_cleans_up_when_the_hook_moves_the_worktree
new_repo
post_checkout 'git worktree move "$PWD" "$PWD.moved"' 'exit 1'
run open "$wt"
no_trace

# A plain mv leaves a copy at a path git does not know; only the registration and the branch can go.
case_desc=open_cleans_up_when_the_hook_moves_the_directory
new_repo
post_checkout 'mv "$PWD" "$PWD.plain"' 'exit 1'
run open "$wt"
no_trace

case_desc=open_removes_a_pre_existing_empty_dir_it_filled
new_repo
mkdir "$wt"
post_checkout 'exit 1'
run open "$wt"
no_trace

case_desc=open_says_removed_for_a_symlink_to_an_empty_dir
new_repo
mkdir "$scratch/target$n"
ln -s "$scratch/target$n" "$wt"
post_checkout 'exit 1'
run open "$wt"
assert_has removed "; removed it and docs/refresh-" "$err"
assert_eq "target gone" 1 "$([[ -e $scratch/target$n ]] && echo 0 || echo 1)"
assert_eq "no branch" "" "$(git -C "$repo" branch --list 'docs/*')"

case_desc=open_names_only_the_branch_it_cannot_remove
new_repo
post_checkout ': > "$(git rev-parse --git-common-dir)/$(git symbolic-ref HEAD).lock"' 'exit 1'
run open "$wt"
assert_eq rc 1 "$rc"
assert_one_line
assert_has left "; could not remove docs/refresh-" "$err"

if [[ $(id -u) -ne 0 ]]; then
    case_desc=open_names_only_the_directory_it_cannot_remove
    new_repo
    post_checkout 'mkdir ro' ': > ro/f' 'chmod a-w ro' 'exit 1'
    run open "$wt"
    assert_eq rc 1 "$rc"
    assert_one_line
    assert_eq left "could not remove $wt" "${err##*; }"
    assert_eq "no branch" "" "$(git -C "$repo" branch --list 'docs/*')"
    chmod u+w "$wt/ro"

    case_desc=remove_names_the_pushed_branch_when_the_directory_stays
    changed
    : > "$scratch/gh-fail"
    publish
    assert_eq "publish rc" 22 "$rc"
    mkdir "$wt/ro" && : > "$wt/ro/f" && chmod a-w "$wt/ro"
    run remove "$wt"
    chmod u+w "$wt/ro"
    assert_eq rc 1 "$rc"
    assert_one_line
    assert_has "says why" "codeo: cannot remove the docs worktree: " "$err"
    assert_eq out "docs: left on origin: $branch, pushed without a pull request; when no pull request uses it, delete it with: git push origin --delete $branch" "$out"
fi

case_desc=open_names_a_message_after_a_colour_only_line
new_repo
post_checkout 'printf "\033[1;31m\033[0m\nhouse rule broken\n" >&2' 'exit 2'
run open "$wt"
assert_has cause "cannot add the docs worktree: house rule broken; removed it and docs/refresh-" "$err"

# rival <branch> <dir>: a git in $scratch/shim that, once, makes another run's worktree of $repo on <branch>
# at <dir> just before the script creates its branch or worktree; also pins the date in the branch name.
rival() {
    local real
    real=$(command -v git)
    mkdir -p "$scratch/shim"
    rm -f "$scratch/rival.done"
    cat > "$scratch/shim/git" <<EOF
#!/usr/bin/env bash
case " \$* " in
    *" branch --quiet --no-track docs/refresh-"*|*" worktree add "*)
        if [[ ! -e "$scratch/rival.done" ]]; then
            : > "$scratch/rival.done"
            "$real" -C "$repo" worktree add -q -b "$1" "$2" refs/remotes/origin/main
        fi ;;
esac
exec "$real" "\$@"
EOF
    printf '#!/bin/sh\necho 20260101-000000\n' > "$scratch/shim/date"
    chmod +x "$scratch/shim/git" "$scratch/shim/date"
}
# rival_kept <branch> <dir>: the other run's worktree and branch are as it made them.
rival_kept() {
    assert_eq rc 1 "$rc"
    assert_one_line
    assert_eq "rival worktree" "$1" "$(git -C "$2" symbolic-ref --short HEAD 2>/dev/null || true)"
    assert_eq "rival files" 0 "$([[ -f $2/docs/alpha.md ]] && echo 0 || echo 1)"
}

case_desc=open_leaves_a_same_second_runs_worktree
new_repo
rival docs/refresh-20260101-000000 "$scratch/winner$n"
PATH="$scratch/shim:$PATH" run open "$wt"
rival_kept docs/refresh-20260101-000000 "$scratch/winner$n"
assert_has "says why" "docs/refresh-20260101-000000 exists already; run open again" "$err"

case_desc=open_leaves_another_runs_worktree_at_the_same_dir
new_repo
rival docs/refresh-20250101-000000 "$wt"
PATH="$scratch/shim:$PATH" run open "$wt"
rival_kept docs/refresh-20250101-000000 "$wt"
assert_has removed "; removed docs/refresh-20260101-000000" "$err"
assert_eq "only the rival's branch" docs/refresh-20250101-000000 \
    "$(git -C "$repo" for-each-ref --format='%(refname:short)' refs/heads/docs)"

case_desc=open_leaves_a_registration_that_was_at_the_dir_before
new_repo
git -C "$repo" worktree add -q -b other "$wt"
rm -rf "$wt"
run open "$wt"
assert_eq rc 1 "$rc"
assert_one_line
assert_eq "still registered" 1 "$(git -C "$repo" worktree list --porcelain | grep -c '^branch refs/heads/other$' || true)"
assert_eq "no docs branch" "" "$(git -C "$repo" branch --list 'docs/*')"

# update-ref fires no post-checkout, so this hook cannot recurse.
case_desc=open_cleans_up_when_the_hook_detaches_and_removes
new_repo
post_checkout 'git update-ref --no-deref HEAD "$(git rev-parse HEAD)"' 'rm -rf "$PWD"' 'exit 1'
run open "$wt"
no_trace

case_desc=open_cleans_up_when_the_hook_renames_and_removes
new_repo
post_checkout 'git branch -q -m renamed' 'rm -rf "$PWD"' 'exit 1'
run open "$wt"
no_trace

case_desc=usage
new_repo
run frob
assert_eq rc 2 "$rc"
assert_one_line

if [[ $failures -ne 0 ]]; then exit 1; fi
echo "all cases passed"
