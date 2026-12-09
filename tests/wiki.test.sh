#!/usr/bin/env bash
# Exercises scripts/wiki.sh (settings, stage, generate, check) on a scratch repository with a bare
# origin, the stub agy in tests/fixtures/agy and a scratch extension-point registry (the real one
# gets its wiki rows in a later task). Calls no real agy and makes no network call.
#
#   wiki.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
set -euo pipefail

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
export GIT_AUTHOR_NAME="Wiki Test" GIT_AUTHOR_EMAIL="wiki-test@example.com"
export GIT_COMMITTER_NAME="Wiki Test" GIT_COMMITTER_EMAIL="wiki-test@example.com"
export HOME="$scratch/home"
mkdir -p "$HOME"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/wiki.sh"
stub="$plugin_root/tests/fixtures/agy/stub-agy.sh"
# shellcheck source=fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"
PATH="$(path_without "$scratch/realpath" agy)"
export PATH

# A registry holding only the row this script reads; the real rows arrive with the wiki skill.
printf 'wiki\tpages\tdefault\n' > "$scratch/points.tsv"
export CODEO_EXTENSION_POINTS="$scratch/points.tsv"

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}

# new_repo: a repository on main with a bare origin, pushed; sets repo and origin. The config sets the stub as agy.
new_repo() {
    origin=$(mktemp -d -p "$scratch")
    git init -q --bare -b main "$origin"
    repo=$(mktemp -d -p "$scratch")
    git -C "$repo" -c init.defaultBranch=main init -q
    git -C "$repo" remote add origin "$origin"
    mkdir -p "$repo/docs/plans" "$repo/skills/foo" "$repo/skills/bar" "$repo/.codeo"
    echo "# The project" > "$repo/README.md"
    echo "# Alpha" > "$repo/docs/alpha.md"
    echo "# Beta" > "$repo/docs/beta.md"
    echo "# A plan" > "$repo/docs/plans/p.md"
    printf '# Dossier\n\n# Issue #12 — plan\n' > "$repo/docs/dossier.md"
    printf -- '---\nname: foo\ndescription: Does the foo thing.\nmodel: sonnet\n---\n\nBody text that must not leak.\n' > "$repo/skills/foo/SKILL.md"
    printf -- '---\nname: bar\ndescription: Does the bar thing.\n---\n\nMore body.\n' > "$repo/skills/bar/SKILL.md"
    git -C "$repo" add -A
    git -C "$repo" commit -q -m init
    git -C "$repo" push -q origin main
    jq -n --arg c "$stub" '{schema: 1, repo: {owner: "acme", name: "widget"}, baseBranch: "main", review: {agy: {command: $c}}}' > "$repo/.codeo/config.json"
}

# run_wiki <args>...: runs wiki.sh in $repo; sets out, err, rc.
run_wiki() {
    rc=0
    (cd "$repo" && bash "$script" "$@" > "$scratch/o" 2> "$scratch/e") || rc=$?
    out=$(< "$scratch/o")
    err=$(< "$scratch/e")
}

set_overlay() {
    mkdir -p "$repo/.codeo/overlays"
    printf '## pages\n%s\n' "$1" > "$repo/.codeo/overlays/wiki.md"
}

settings_publish_defaults_to_false() {
    local repo origin
    new_repo
    run_wiki settings
    assert_eq exit 0 "$rc"
    assert_eq out $'publish=false\ndocs=docs\nremote=https://github.com/acme/widget.wiki.git' "$out"
    jq '.wiki = {publish: false} | .docsDir = "documentation"' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    run_wiki settings
    assert_eq false-explicit $'publish=false\ndocs=documentation\nremote=https://github.com/acme/widget.wiki.git' "$out"
}

settings_publish_true() {
    local repo origin
    new_repo
    jq '.wiki = {publish: true}' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    run_wiki settings
    assert_eq exit 0 "$rc"
    assert_eq publish "publish=true" "$(head -n1 <<< "$out")"
}

settings_refuses_a_publish_that_is_not_a_boolean() {
    local repo origin v
    new_repo
    for v in '"yes"' 1 null-string '{}'; do
        [[ "$v" != null-string ]] || v='"null"'
        jq --argjson v "$v" '.wiki = {publish: $v}' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
        run_wiki settings
        assert_eq "exit $v" 2 "$rc"
        assert_eq "line $v" "codeo: wiki.publish must be true or false" "$err"
        assert_eq "out $v" "" "$out"
    done
}

stage_writes_the_sources_and_the_page_list() {
    local repo origin dir
    new_repo
    dir="$scratch/stage1"
    run_wiki stage "$dir" --fresh
    assert_eq exit 0 "$rc"
    assert_eq files $'pages.md\nsource-docs-alpha.md\nsource-docs-beta.md\nsource-readme.md\nsource-skill-bar.md\nsource-skill-foo.md' "$(ls "$dir")"
    assert_eq readme "# The project" "$(cat "$dir/source-readme.md")"
    assert_eq skill $'name: foo\ndescription: Does the foo thing.' "$(cat "$dir/source-skill-foo.md")"
    assert_eq left-out "left out: docs/dossier.md — carries a dossier header" "$out"
    assert_eq pages-default "yes" "$([[ "$(grep -c '^Home: ' "$dir/pages.md")" == 1 && "$(grep -c '^_Sidebar: ' "$dir/pages.md")" == 1 ]] && echo yes || echo no)"
    assert_eq pages-header yes "$([[ "$(head -n1 "$dir/pages.md")" == *"exactly"* ]] && echo yes || echo no)"
    assert_eq no-codeo-writes "config.json" "$(ls "$repo/.codeo")"
}

stage_uses_the_overlay_page_list() {
    local repo origin dir
    new_repo
    set_overlay $'Home: the front page\nInstall: how to install\n_Sidebar: links'
    dir="$scratch/stage2"
    run_wiki stage "$dir" --fresh
    assert_eq exit 0 "$rc"
    assert_eq lines $'Home: the front page\nInstall: how to install\n_Sidebar: links' "$(grep -E '^[A-Za-z_-]+: ' "$dir/pages.md")"
}

stage_reads_origin_not_the_working_tree() {
    local repo origin dir
    new_repo
    echo "# changed, uncommitted" > "$repo/docs/alpha.md"
    git -C "$repo" checkout -q -b work
    echo "# committed to work only" > "$repo/docs/beta.md"
    echo "# new" > "$repo/docs/gamma.md"
    git -C "$repo" add -A
    git -C "$repo" commit -q -m work
    echo "# dirty again" > "$repo/docs/beta.md"
    dir="$scratch/stage3"
    run_wiki stage "$dir" --fresh
    assert_eq exit 0 "$rc"
    assert_eq alpha "# Alpha" "$(cat "$dir/source-docs-alpha.md")"
    assert_eq beta "# Beta" "$(cat "$dir/source-docs-beta.md")"
    assert_eq gamma no "$([[ -e "$dir/source-docs-gamma.md" ]] && echo yes || echo no)"
    # A change that reached origin is seen: stage fetches first.
    git -C "$repo" push -q origin work:main
    run_wiki stage "$dir" --fresh
    assert_eq fetched "# committed to work only" "$(cat "$dir/source-docs-beta.md")"
}

stage_copies_the_wiki_clone_pages() {
    local repo origin dir clone
    new_repo
    clone=$(mktemp -d -p "$scratch")
    git -C "$clone" init -q
    echo "# Home page" > "$clone/Home.md"
    echo "# Old" > "$clone/Old-page.md"
    echo "not a page" > "$clone/notes.txt"
    mkdir "$clone/sub"
    echo "# nested" > "$clone/sub/Nested.md"
    echo "# in git" > "$clone/.git/Hidden.md"
    dir="$scratch/stage4"
    run_wiki stage "$dir" "$clone"
    assert_eq exit 0 "$rc"
    assert_eq current $'current-Home.md\ncurrent-Old-page.md' "$(cd "$dir" && ls current-*)"
    assert_eq content "# Home page" "$(cat "$dir/current-Home.md")"
    dir="$scratch/stage5"
    run_wiki stage --fresh "$dir" "$clone"
    assert_eq fresh-exit 0 "$rc"
    assert_eq fresh "" "$(cd "$dir" && ls current-* 2> /dev/null || true)"
    assert_eq clone-untouched $'Home.md\nOld-page.md\nnotes.txt\nsub' "$(ls "$clone")"
}

stage_usage_errors() {
    local repo origin
    new_repo
    run_wiki stage
    assert_eq no-dir 2 "$rc"
    run_wiki stage "$scratch/x" "$scratch/does-not-exist"
    assert_eq no-clone 2 "$rc"
    assert_eq no-clone-line "codeo: wiki clone not found: $scratch/does-not-exist" "$err"
    run_wiki nope
    assert_eq unknown 2 "$rc"
}

generate_runs_the_review_and_writes_pages_json() {
    local repo origin dir log
    new_repo
    set_overlay $'Home: the front page\nInstall: how to install\n_Sidebar: links'
    dir="$scratch/gen1"
    log="$scratch/gen1.log"
    : > "$log"
    run_wiki stage "$dir" --fresh
    AGY_STUB_MODE=pages AGY_STUB_LOG=$log run_wiki generate "$dir"
    assert_eq exit 0 "$rc"
    assert_eq manifest-head "review: sending to agy (wiki):" "$(head -n1 <<< "$err")"
    assert_eq manifest-file "review:   source-readme.md  14 bytes" "$(grep 'source-readme' <<< "$err" | head -n1)"
    assert_eq no-pages-json-in-manifest "" "$(grep 'pages.json' <<< "$err" || true)"
    assert_eq pages 2 "$(jq '.pages | length' "$dir/pages.json")"
    assert_eq summary "Two pages." "$(jq -r .summary "$dir/pages.json")"
    assert_eq stdout "" "$out"
    assert_eq ran-once 1 "$(grep -c -x -e '--mode' "$log")"
}

generate_passes_review_exits_through() {
    local repo origin dir mode want
    new_repo
    dir="$scratch/gen2"
    run_wiki stage "$dir" --fresh
    for mode in not-signed-in:11 garbage:14 error:13; do
        want=${mode#*:}
        AGY_STUB_MODE=${mode%%:*} run_wiki generate "$dir"
        assert_eq "exit $mode" "$want" "$rc"
        assert_eq "line $mode" "codeo: agy not run: " "$(grep -o '^codeo: agy not run: ' <<< "$err" | head -n1)"
        assert_eq "no pages.json $mode" no "$([[ -e "$dir/pages.json" ]] && echo yes || echo no)"
    done
    jq '.review.agy.command = "/nonexistent/agy"' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    run_wiki generate "$dir"
    assert_eq not-installed 10 "$rc"
    assert_eq not-installed-line "codeo: agy not run: not installed — /nonexistent/agy is not an executable command (set review.agy.command)" "$(tail -n1 <<< "$err")"
}

generate_refuses_a_directory_that_was_not_staged() {
    local repo origin
    new_repo
    mkdir "$scratch/empty"
    run_wiki generate "$scratch/empty"
    assert_eq exit 1 "$rc"
    assert_eq line "codeo: nothing staged in $scratch/empty (run wiki.sh stage first)" "$err"
}

# pages_doc <json-pages-array> <dir>: a pages.json in the dir; the dir holds a pages.md with Home, Install and _Sidebar.
pages_doc() {
    mkdir -p "$2"
    printf 'Intro line.\n\nHome: front\nInstall: how\n_Sidebar: nav\n' > "$2/pages.md"
    jq -n --argjson p "$1" '{summary: "s", pages: $p}' > "$2/pages.json"
}

check_accepts_the_stub_pages_with_a_sidebar() {
    local repo origin dir stubdir
    new_repo
    stubdir="$scratch/chk1"
    mkdir -p "$stubdir"
    AGY_STUB_MODE=pages run_wiki generate "$scratch/gen1" || true
    jq '.structured_output | .pages += [{name: "_Sidebar", content: "[[Home]]\n[[Install]]"}]' "$plugin_root/tests/fixtures/agy/pages-sample.json" > "$scratch/doc.json"
    pages_doc '[]' "$stubdir"
    cp "$scratch/doc.json" "$stubdir/pages.json"
    run_wiki check "$stubdir/pages.json"
    assert_eq exit 0 "$rc"
    assert_eq out "" "$out"
    assert_eq err "" "$err"
}

check_refuses() {
    local repo origin dir
    new_repo
    dir="$scratch/chk2"
    # check_case <label> <pages array> <message after the dash>
    check_case() {
        pages_doc "$2" "$dir"
        run_wiki check "$dir/pages.json"
        assert_eq "exit $1" 14 "$rc"
        assert_eq "line $1" "codeo: wiki pages refused — $3" "$err"
        assert_eq "out $1" "" "$out"
    }
    local ok='{"name":"Home","content":"# Home [[Install]]"},{"name":"Install","content":"# I"},{"name":"_Sidebar","content":"[[Home]]"}'
    check_case unknown-name "[$ok,{\"name\":\"Extra\",\"content\":\"x\"}]" "page Extra is not in the page list"
    check_case slash "[$ok,{\"name\":\"a/b\",\"content\":\"x\"}]" "page name a/b is not allowed"
    check_case backslash "[$ok,{\"name\":\"a\\\\b\",\"content\":\"x\"}]" "page name a\\b is not allowed"
    check_case dotdot "[$ok,{\"name\":\"..\",\"content\":\"x\"}]" "page name .. is not allowed"
    check_case dotdot-inside "[$ok,{\"name\":\"a..b\",\"content\":\"x\"}]" "page name a..b is not allowed"
    check_case leading-dot "[$ok,{\"name\":\".hidden\",\"content\":\"x\"}]" "page name .hidden is not allowed"
    check_case dotgit "[$ok,{\"name\":\".git\",\"content\":\"x\"}]" "page name .git is not allowed"
    check_case space "[$ok,{\"name\":\"Install guide\",\"content\":\"x\"}]" "page name Install guide is not allowed"
    check_case empty-name "[$ok,{\"name\":\"\",\"content\":\"x\"}]" "a page has an empty name"
    check_case empty-page '[{"name":"Home","content":""},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home is empty"
    check_case blank-page '[{"name":"Home","content":" \n\n"},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home is empty"
    pages_doc '[]' "$dir"
    jq -n '{summary: "s", pages: [{name: "Home", content: ("a" * 200001)}, {name: "_Sidebar", content: "[[Home]]"}]}' > "$dir/pages.json"
    run_wiki check "$dir/pages.json"
    assert_eq too-big-exit 14 "$rc"
    assert_eq too-big-line "codeo: wiki pages refused — page Home is over 200000 bytes" "$err"
    jq -n '{summary: "s", pages: [{name: "Home", content: ("a" * 200000)}, {name: "_Sidebar", content: "[[Home]]"}]}' > "$dir/pages.json"
    run_wiki check "$dir/pages.json"
    assert_eq at-limit-exit 0 "$rc"
    check_case broken-link '[{"name":"Home","content":"See [[Nowhere]]."},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home links to [[Nowhere]], which is not in the answer"
    check_case broken-link-label '[{"name":"Home","content":"See [[Nowhere|the label]]."},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home links to [[Nowhere]], which is not in the answer"
    check_case newline-name "[$ok,{\"name\":\"a\\nb\",\"content\":\"x\"}]" "a page name contains a control character"
    check_case esc-name "[$ok,{\"name\":\"a\\u001b[31mb\",\"content\":\"x\"}]" "a page name contains a control character"
    check_case nul-name "[$ok,{\"name\":\"a\\u0000b\",\"content\":\"x\"}]" "a page name contains a control character"
    check_case nul-content '[{"name":"Home","content":"a\u0000b"},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home contains a NUL byte"
    check_case link-newline '[{"name":"Home","content":"See [[a\nb]]."},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home has a link containing a control character"
    check_case link-esc '[{"name":"Home","content":"See [[a\u001bb|c]]."},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home has a link containing a control character"
    check_case duplicate '[{"name":"Home","content":"x"},{"name":"Home","content":"y"},{"name":"_Sidebar","content":"x"}]' "page name Home appears twice"
    check_case neither-side '[{"name":"Home","content":"See [[Foo|Bar]]."},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home links to [[Foo]], which is not in the answer"
    check_case no-sidebar '[{"name":"Home","content":"x"}]' "the answer has no _Sidebar page"
    check_case no-home '[{"name":"_Sidebar","content":"x"}]' "the answer has no Home page"
    check_case too-many '[{"name":"Home","content":"x"},{"name":"_Sidebar","content":"x"},{"name":"Install","content":"x"},{"name":"A1","content":"x"},{"name":"A2","content":"x"},{"name":"A3","content":"x"},{"name":"A4","content":"x"},{"name":"A5","content":"x"},{"name":"A6","content":"x"}]' "the answer has 9 pages, more than 8"
}

check_accepts_a_link_whose_label_or_page_side_names_a_page() {
    local repo origin dir
    new_repo
    dir="$scratch/chk4"
    pages_doc '[{"name":"Home","content":"[[the label|Install]] and [[Install|other]] and [[Home]]"},{"name":"Install","content":"x"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    run_wiki check "$dir/pages.json"
    assert_eq exit 0 "$rc"
    assert_eq err "" "$err"
}

stale_pages_json_does_not_survive() {
    local repo origin dir
    new_repo
    dir="$scratch/stale"
    mkdir -p "$dir"
    echo '{"stale":true}' > "$dir/pages.json"
    run_wiki stage "$dir" --fresh
    assert_eq stage-removes no "$([[ -e "$dir/pages.json" ]] && echo yes || echo no)"
    echo '{"stale":true}' > "$dir/pages.json"
    AGY_STUB_MODE=garbage run_wiki generate "$dir"
    assert_eq generate-fails 14 "$rc"
    assert_eq generate-removes no "$([[ -e "$dir/pages.json" ]] && echo yes || echo no)"
}

check_refuses_invalid_utf8_and_other_documents() {
    local repo origin dir
    new_repo
    dir="$scratch/chk3"
    pages_doc '[]' "$dir"
    printf '{"summary":"s","pages":[{"name":"Home","content":"bad \xff byte"},{"name":"_Sidebar","content":"[[Home]]"}]}' > "$dir/pages.json"
    run_wiki check "$dir/pages.json"
    assert_eq raw-exit 14 "$rc"
    assert_eq raw-line "codeo: wiki pages refused — the document is not valid UTF-8" "$err"
    printf '{"summary":"s","pages":[{"name":"Home","content":"replacement \\ufffd char"},{"name":"_Sidebar","content":"[[Home]]"}]}' > "$dir/pages.json"
    run_wiki check "$dir/pages.json"
    assert_eq esc-exit 14 "$rc"
    assert_eq esc-line "codeo: wiki pages refused — page Home is not valid UTF-8" "$err"
    echo 'not json' > "$dir/pages.json"
    run_wiki check "$dir/pages.json"
    assert_eq json-exit 14 "$rc"
    assert_eq json-line "codeo: wiki pages refused — the document is not JSON in the pages shape" "$err"
    echo '{"summary":"s","pages":"x"}' > "$dir/pages.json"
    run_wiki check "$dir/pages.json"
    assert_eq shape-exit 14 "$rc"
    run_wiki check "$dir/missing.json"
    assert_eq missing-exit 2 "$rc"
    rm "$dir/pages.md"
    echo '{"summary":"s","pages":[]}' > "$dir/pages.json"
    run_wiki check "$dir/pages.json"
    assert_eq no-list-exit 1 "$rc"
}

for c in settings_publish_defaults_to_false settings_publish_true settings_refuses_a_publish_that_is_not_a_boolean stage_writes_the_sources_and_the_page_list stage_uses_the_overlay_page_list stage_reads_origin_not_the_working_tree stage_copies_the_wiki_clone_pages stage_usage_errors generate_runs_the_review_and_writes_pages_json generate_passes_review_exits_through generate_refuses_a_directory_that_was_not_staged check_accepts_the_stub_pages_with_a_sidebar check_refuses check_accepts_a_link_whose_label_or_page_side_names_a_page stale_pages_json_does_not_survive check_refuses_invalid_utf8_and_other_documents; do
    case_desc=$c
    "$c"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
