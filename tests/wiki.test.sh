#!/usr/bin/env bash
# Exercises scripts/wiki.sh (settings, status, stage, generate, check, touched, clone, diff, publish, clean) on a scratch repository with a bare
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
    last_tree=
    if [[ -z "${tpl_repo:-}" ]]; then
        # Built once, copied by every call; no case writes to either template.
        tpl_origin="$scratch/origin-template"
        tpl_repo="$scratch/repo-template"
        mkdir -p "$tpl_origin" "$tpl_repo"
        git init -q --bare -b main "$tpl_origin"
        git -C "$tpl_repo" -c init.defaultBranch=main init -q
        git -C "$tpl_repo" remote add origin "$tpl_origin"
        mkdir -p "$tpl_repo/docs/plans" "$tpl_repo/skills/foo" "$tpl_repo/skills/bar" "$tpl_repo/.codeo"
        echo "# The project" > "$tpl_repo/README.md"
        echo "# Alpha" > "$tpl_repo/docs/alpha.md"
        echo "# Beta" > "$tpl_repo/docs/beta.md"
        echo "# A plan" > "$tpl_repo/docs/plans/p.md"
        printf '# Dossier\n\n# Issue #12 — plan\n' > "$tpl_repo/docs/dossier.md"
        printf -- '---\nname: foo\ndescription: Does the foo thing.\nmodel: sonnet\n---\n\nBody text that must not leak.\n' > "$tpl_repo/skills/foo/SKILL.md"
        printf -- '---\nname: bar\ndescription: Does the bar thing.\n---\n\nMore body.\n' > "$tpl_repo/skills/bar/SKILL.md"
        git -C "$tpl_repo" add -A
        git -C "$tpl_repo" commit -q -m init
        git -C "$tpl_repo" push -q origin main
        jq -n --arg c "$stub" '{schema: 1, repo: {owner: "acme", name: "widget"}, baseBranch: "main", review: {agy: {command: $c}}}' > "$tpl_repo/.codeo/config.json"
    fi
    origin=$(mktemp -d -p "$scratch")
    repo=$(mktemp -d -p "$scratch")
    cp -a "$tpl_origin/." "$origin/"
    cp -a "$tpl_repo/." "$repo/"
    git -C "$repo" remote set-url origin "$origin"
}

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

# run_wiki <args>...: runs wiki.sh in $repo; sets out, err, rc.
# The tree id of the last diff is handed to a publish that names none (last_tree), as the skill does; a case that tests the
# missing or the wrong id passes --tree itself or clears last_tree.
last_tree=
run_wiki() {
    rc=0
    local -a args=("$@")
    if [[ "${1:-}" == publish && -n "$last_tree" && " $* " != *" --tree "* ]]; then args+=(--tree "$last_tree"); fi
    (cd "$repo" && bash "${wiki_script:-$script}" "${args[@]}" > "$scratch/o" 2> "$scratch/e") || rc=$?
    out=$(< "$scratch/o")
    err=$(< "$scratch/e")
    if [[ "${1:-}" == diff ]]; then last_tree=$(sed -n 's/^tree: //p' "$scratch/o" | tail -n1); fi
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
    jq -n '{summary: "s", pages: [{name: "Home", content: ("a" * 200000)}, {name: "Install", content: "i"}, {name: "_Sidebar", content: "[[Home]]"}]}' > "$dir/pages.json"
    run_wiki check "$dir/pages.json"
    assert_eq at-limit-exit 0 "$rc"
    check_case broken-link '[{"name":"Home","content":"See [[Nowhere]]."},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home links to [[Nowhere]], which is not in the answer"
    check_case broken-link-label '[{"name":"Home","content":"See [[Nowhere|the label]]."},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home links to [[Nowhere|the label]], which is not in the answer"
    check_case newline-name "[$ok,{\"name\":\"a\\nb\",\"content\":\"x\"}]" "a page name contains a control character"
    check_case esc-name "[$ok,{\"name\":\"a\\u001b[31mb\",\"content\":\"x\"}]" "a page name contains a control character"
    check_case nul-name "[$ok,{\"name\":\"a\\u0000b\",\"content\":\"x\"}]" "a page name contains a control character"
    check_case nul-content '[{"name":"Home","content":"a\u0000b"},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home contains a NUL byte"
    check_case link-newline '[{"name":"Home","content":"See [[a\nb]]."},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home has a link containing a control character"
    check_case link-esc '[{"name":"Home","content":"See [[a\u001bb|c]]."},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home has a link containing a control character"
    check_case duplicate '[{"name":"Home","content":"x"},{"name":"Home","content":"y"},{"name":"_Sidebar","content":"x"}]' "page name Home appears twice"
    check_case neither-side '[{"name":"Home","content":"See [[Foo|Bar]]."},{"name":"_Sidebar","content":"[[Home]]"}]' "page Home links to [[Foo|Bar]], which is not in the answer"
    check_case no-sidebar '[{"name":"Home","content":"x"}]' "the answer has no _Sidebar page"
    check_case no-home '[{"name":"_Sidebar","content":"x"}]' "the answer has no Home page"
    check_case too-many '[{"name":"Home","content":"x"},{"name":"_Sidebar","content":"x"},{"name":"Install","content":"x"},{"name":"A1","content":"x"},{"name":"A2","content":"x"},{"name":"A3","content":"x"},{"name":"A4","content":"x"},{"name":"A5","content":"x"},{"name":"A6","content":"x"}]' "the answer has 9 pages, more than 8"
}

check_accepts_a_link_whose_label_or_page_side_names_a_page() {
    local repo origin dir
    new_repo
    dir="$scratch/chk4"
    pages_doc '[{"name":"Home","content":"[[the label|Install]] and [[other|Install]] and [[Home]]"},{"name":"Install","content":"x"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    run_wiki check "$dir/pages.json"
    assert_eq exit 0 "$rc"
    assert_eq err "" "$err"
    # GitHub links to the right-hand side: it must name a page, the left side is only text.
    pages_doc '[{"name":"Home","content":"[[Home|Nope]]"},{"name":"Install","content":"x"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    run_wiki check "$dir/pages.json"
    assert_eq right-unknown-exit 14 "$rc"
    assert_eq right-unknown-line "codeo: wiki pages refused — page Home links to [[Home|Nope]], which is not in the answer" "$err"
    pages_doc '[{"name":"Home","content":"[[Nope|Home]]"},{"name":"Install","content":"x"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    run_wiki check "$dir/pages.json"
    assert_eq left-unknown-exit 0 "$rc"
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

check_ignores_guidance_lines_when_listing_pages() {
    local repo origin dir
    new_repo
    dir="$scratch/chk-guidance"
    pages_doc '[{"name":"Home","content":"x [[README]]"},{"name":"README","content":"y"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    printf '\n## Guidance for this regeneration\n\n- README: add a page for the readme\n- Install: write it\n' >> "$dir/pages.md"
    run_wiki check "$dir/pages.json"
    assert_eq exit 14 "$rc"
    assert_eq line "codeo: wiki pages refused — page README is not in the page list" "$err"
    pages_doc '[{"name":"Home","content":"x"},{"name":"Install","content":"y"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    printf '\n## Guidance for this regeneration\n\n- Install: shorter\n' >> "$dir/pages.md"
    run_wiki check "$dir/pages.json"
    assert_eq listed-page-still-allowed 0 "$rc"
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

# A stand-in gh for github.sh's `pr files`: prints $GH_FILES, or fails when it is missing. Never reaches a network.
ghbin="$scratch/ghbin"
mkdir -p "$ghbin"
cat > "$ghbin/gh" <<'GH'
#!/usr/bin/env bash
[[ "${1:-}" == api && "$*" == *"/pulls/"*"/files"* && -f "${GH_FILES:-/nonexistent}" ]] || { echo "gh-stub: no file list for: $*" >&2; exit 1; }
cat "$GH_FILES"
[[ -z "${GH_BREAK:-}" ]] || echo '{' > "$GH_BREAK"
GH
chmod +x "$ghbin/gh"
PATH="$ghbin:$PATH"
export PATH

touched_when_a_docs_page_is_in_the_list() {
    local repo origin
    new_repo
    export GH_FILES="$scratch/files.txt"
    printf 'src/a.sh\ndocs/guide/setup.md\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq nested-exit 0 "$rc"
    assert_eq nested-out touched "$out"
    printf 'docs/top.md\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq top-exit 0 "$rc"
    assert_eq top-out touched "$out"
    # A page moved out of docs/ lists its new path and, as previous_filename, the docs path it left (github.sh pr files).
    printf 'notes/guide.md\ndocs/guide.md\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq moved-away-exit 0 "$rc"
    assert_eq moved-away-out touched "$out"
}

touched_ignores_plans_dossiers_and_other_paths() {
    local repo origin
    new_repo
    export GH_FILES="$scratch/files.txt"
    printf 'docs/plans/x.md\n.codeo/done/12.md\nsrc/docs/a.md\ndocsx/b.md\nREADME.md\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq exit 1 "$rc"
    assert_eq out "" "$out"
    assert_eq err "" "$err"
    : > "$GH_FILES"
    run_wiki touched 7
    assert_eq empty-exit 1 "$rc"
    jq '.docsDir = "documentation"' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    printf 'docs/a.md\ndocs/plans/p.md\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq other-dir-exit 1 "$rc"
    printf 'documentation/a.md\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq other-dir-touched 0 "$rc"
}

touched_reports_an_unreadable_list() {
    local repo origin
    new_repo
    export GH_FILES="$scratch/nope.txt"
    run_wiki touched 7
    assert_eq exit 2 "$rc"
    assert_eq out "" "$out"
    assert_eq one-line 1 "$(grep -c '^codeo: ' <<< "$err")"
    run_wiki touched
    assert_eq usage 2 "$rc"
}

# new_wiki: a bare wiki repository on master (not main) with three pages and a non-page file, which the
# https wiki URL resolves to through git's own config; sets wbare.
new_wiki() {
    local w
    if [[ -z "${tpl_wiki:-}" ]]; then
        # Built once, copied by every call; no case writes to the template.
        tpl_wiki="$scratch/wiki-template"
        mkdir -p "$tpl_wiki"
        git init -q --bare -b master "$tpl_wiki"
        w=$(mktemp -d -p "$scratch")
        git -C "$w" init -q -b master
        printf 'old home\n' > "$w/Home.md"
        printf 'gone soon\n' > "$w/Old.md"
        printf 'old side\n' > "$w/_Sidebar.md"
        printf 'keep me\n' > "$w/notes.txt"
        git -C "$w" add -A
        git -C "$w" commit -q -m seed
        git -C "$w" push -q "$tpl_wiki" master
        rm -rf "$w"
    fi
    wbare=$(mktemp -d -p "$scratch")
    cp -a "$tpl_wiki/." "$wbare/"
    point_wiki_at "$wbare"
}

point_wiki_at() {
    export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.$1.insteadOf" GIT_CONFIG_VALUE_0="https://github.com/acme/widget.wiki.git"
}

# new_answer <dir>: a stage directory whose answer rewrites Home, adds Install, drops Old.
new_answer() {
    pages_doc '[{"name":"Home","content":"new home [[Install]]\n"},{"name":"Install","content":"how to install\n"},{"name":"_Sidebar","content":"[[Home]]\n[[Install]]\n"}]' "$1"
}

# tree_sum <dir>: a checksum over every file and its path under <dir>.
tree_sum() {
    (cd "$1" && find . -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum)
}

wiki_head() { git -C "$wbare" rev-parse master; }

# git_shim <git words the call contains> <stderr text> <exit code>: a git that fails the calls whose arguments
# hold the words and runs the real one otherwise; sets shim_dir, to put first on PATH.
git_shim() {
    shim_dir=$(mktemp -d -p "$scratch")
    printf '%s\n' "$2" > "$shim_dir/msg"
    printf '#!/usr/bin/env bash\ncase " $* " in\n    *" %s "*) cat "%s/msg" >&2; exit %s ;;\nesac\nexec %s "$@"\n' "$1" "$shim_dir" "$3" "$(command -v git)" > "$shim_dir/git"
    chmod +x "$shim_dir/git"
}

not_found_text() {
    printf "remote: Repository not found.\nfatal: repository 'https://github.com/acme/widget.wiki.git/' not found"
}

clone_checks_out_the_wiki() {
    local repo origin wbare cl
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    assert_eq exit 0 "$rc"
    assert_eq page "old home" "$(cat "$cl/Home.md")"
    assert_eq head "$(wiki_head)" "$(git -C "$cl" rev-parse HEAD)"
    run_wiki clone "$cl"
    assert_eq non-empty-exit 2 "$rc"
    run_wiki clean "$cl"
    assert_eq clean-exit 0 "$rc"
    assert_eq gone no "$([[ -e "$cl" ]] && echo yes || echo no)"
}

clone_of_a_missing_wiki_says_so() {
    local repo origin cl shim_dir
    new_repo
    git_shim ls-remote "$(not_found_text)" 128
    cl=$(mktemp -d)
    PATH="$shim_dir:$PATH" run_wiki clone "$cl"
    assert_eq exit 20 "$rc"
    assert_eq line "codeo: the wiki has no repository yet — save a first page in GitHub's wiki editor (https://github.com/acme/widget/wiki), then run /codeo:wiki again" "$err"
    assert_eq out "" "$out"
    rm -rf "$cl"
}

clone_names_any_other_ls_remote_failure() {
    local repo origin cl shim_dir text
    new_repo
    cl=$(mktemp -d)
    text="fatal: unable to access 'https://github.com/acme/widget.wiki.git/': Could not resolve host: github.com"
    git_shim ls-remote "$text" 128
    PATH="$shim_dir:$PATH" run_wiki clone "$cl"
    assert_eq "exit $text" 1 "$rc"
    assert_eq "line $text" "codeo: cannot reach the wiki — $(head -n1 <<< "$text")" "$err"
    assert_eq "out $text" "" "$out"
    # A cut-off call has no text at all.
    shim_dir=$(mktemp -d -p "$scratch")
    printf '#!/usr/bin/env bash\nexit 124\n' > "$shim_dir/timeout"
    chmod +x "$shim_dir/timeout"
    PATH="$shim_dir:$PATH" run_wiki clone "$cl"
    assert_eq timeout-exit 1 "$rc"
    assert_eq timeout-line "codeo: cannot reach the wiki — timed out" "$err"
    rm -rf "$cl"
}

declining_leaves_the_wiki_untouched() {
    local repo origin wbare cl before pr_before cl_before
    new_repo
    new_wiki
    cl=$(mktemp -d)
    before=$(wiki_head)
    run_wiki clone "$cl"
    new_answer "$scratch/ans1"
    run_wiki diff "$scratch/ans1/pages.json" "$cl"
    assert_eq diff-exit 0 "$rc"
    assert_eq shows-new "yes" "$([[ "$out" == *Install.md* ]] && echo yes || echo no)"
    assert_eq shows-deleted "yes" "$([[ "$out" == *Old.md* && "$out" == *"-gone soon"* ]] && echo yes || echo no)"
    assert_eq shows-change "yes" "$([[ "$out" == *"+new home"* ]] && echo yes || echo no)"
    # The engineer says no: the skill makes no publish call.
    assert_eq head-unchanged "$before" "$(wiki_head)"
    pr_before=$before
    run_wiki clean "$cl"
    assert_eq head-still "$pr_before" "$(wiki_head)"
}

diff_mirrors_the_answer_into_the_clone() {
    local repo origin wbare cl git_before repo_before
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans2"
    git_before=$(cat "$cl/.git/HEAD" "$cl/.git/config"; git -C "$cl" for-each-ref)
    repo_before=$(tree_sum "$repo")
    run_wiki diff "$scratch/ans2/pages.json" "$cl"
    assert_eq exit 0 "$rc"
    assert_eq home "new home [[Install]]" "$(cat "$cl/Home.md")"
    assert_eq added "how to install" "$(cat "$cl/Install.md")"
    assert_eq mirrored-away no "$([[ -e "$cl/Old.md" ]] && echo yes || echo no)"
    assert_eq non-page-kept "keep me" "$(cat "$cl/notes.txt")"
    assert_eq git-untouched "$git_before" "$(cat "$cl/.git/HEAD" "$cl/.git/config"; git -C "$cl" for-each-ref)"
    assert_eq repo-untouched "$repo_before" "$(tree_sum "$repo")"
    assert_eq stat "yes" "$([[ "$out" == *"3 files changed"* || "$out" == *"4 files changed"* ]] && echo yes || echo no)"
    rm -rf "$cl"
}

diff_with_nothing_changed_exits_three() {
    local repo origin wbare cl
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    printf 'Intro.\n\nHome: f\nOld: o\n_Sidebar: n\n' > "$scratch/same.md"
    mkdir -p "$scratch/ans3"
    cp "$scratch/same.md" "$scratch/ans3/pages.md"
    jq -n '{summary:"s",pages:[{name:"Home",content:"old home\n"},{name:"Old",content:"gone soon\n"},{name:"_Sidebar",content:"old side\n"}]}' > "$scratch/ans3/pages.json"
    run_wiki diff "$scratch/ans3/pages.json" "$cl"
    assert_eq exit 3 "$rc"
    assert_eq out "wiki: no change" "$out"
    rm -rf "$cl"
}

diff_refuses_what_check_refuses_before_writing() {
    local repo origin wbare cl repo_before cl_before bad
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    for bad in '../escape' 'sub/Page' '..'; do
        pages_doc "$(jq -n --arg n "$bad" '[{name:"Home",content:"h"},{name:"_Sidebar",content:"s"},{name:$n,content:"x"}]')" "$scratch/ans4"
        repo_before=$(tree_sum "$repo")
        cl_before=$(tree_sum "$cl")
        run_wiki diff "$scratch/ans4/pages.json" "$cl"
        assert_eq "exit $bad" 14 "$rc"
        assert_eq "line $bad" 1 "$(grep -c '^codeo: wiki pages refused — ' <<< "$err")"
        assert_eq "repo $bad" "$repo_before" "$(tree_sum "$repo")"
        assert_eq "clone $bad" "$cl_before" "$(tree_sum "$cl")"
        assert_eq "no escape $bad" no "$([[ -e "$cl/../escape.md" || -e "$cl/sub" ]] && echo yes || echo no)"
    done
    new_answer "$scratch/ans4b"
    run_wiki diff "$scratch/ans4b/pages.json" "$repo"
    assert_eq not-a-wiki-clone 2 "$rc"
    assert_eq readme-kept "# The project" "$(cat "$repo/README.md")"
    rm -rf "$cl"
}

publish_commits_and_pushes_when_confirmed() {
    local repo origin wbare cl before short
    new_repo
    new_wiki
    cl=$(mktemp -d)
    before=$(wiki_head)
    run_wiki clone "$cl"
    new_answer "$scratch/ans5"
    run_wiki diff "$scratch/ans5/pages.json" "$cl"
    run_wiki publish "$cl" --confirmed
    assert_eq exit 0 "$rc"
    assert_eq head-moved yes "$([[ "$(wiki_head)" != "$before" ]] && echo yes || echo no)"
    assert_eq line "wiki: published 4 page(s) at $(git -C "$wbare" rev-parse --short master)" "$out"
    short=$(git -C "$repo" rev-parse --short origin/main)
    assert_eq message "docs(wiki): refresh from main at $short" "$(git -C "$wbare" log -1 --format=%s master)"
    assert_eq files $'Home.md\nInstall.md\n_Sidebar.md\nnotes.txt' "$(git -C "$wbare" ls-tree --name-only master)"
    assert_eq content "how to install" "$(git -C "$wbare" show master:Install.md)"
    # A second clone of the published wiki has nothing to change.
    run_wiki publish "$cl" --confirmed
    assert_eq again-exit 3 "$rc"
    assert_eq again-out "wiki: no change" "$out"
    run_wiki clean "$cl"
}

publish_without_confirmed_pushes_nothing() {
    local repo origin wbare cl before
    new_repo
    new_wiki
    cl=$(mktemp -d)
    before=$(wiki_head)
    run_wiki clone "$cl"
    new_answer "$scratch/ans6"
    run_wiki diff "$scratch/ans6/pages.json" "$cl"
    run_wiki publish "$cl"
    assert_eq exit 2 "$rc"
    assert_eq one-line 1 "$(grep -c '^codeo: ' <<< "$err")"
    assert_eq head "$before" "$(wiki_head)"
    assert_eq no-commit "$before" "$(git -C "$cl" rev-parse HEAD)"
    rm -rf "$cl"
}

publish_reports_a_refused_push() {
    local repo origin wbare cl before
    new_repo
    new_wiki
    printf '#!/bin/sh\necho "no pushes today" >&2\nexit 1\n' > "$wbare/hooks/pre-receive"
    chmod +x "$wbare/hooks/pre-receive"
    cl=$(mktemp -d)
    before=$(wiki_head)
    run_wiki clone "$cl"
    new_answer "$scratch/ans7"
    run_wiki diff "$scratch/ans7/pages.json" "$cl"
    run_wiki publish "$cl" --confirmed
    assert_eq exit 21 "$rc"
    assert_eq out "" "$out"
    assert_eq one-line 1 "$(wc -l <<< "$err" | tr -d ' ')"
    assert_eq prefix "codeo: the wiki push was refused — " "${err:0:35}"
    assert_eq head "$before" "$(wiki_head)"
    rm -rf "$cl"
}

publish_never_invents_an_identity() {
    local repo origin wbare cl before
    new_repo
    new_wiki
    cl=$(mktemp -d)
    before=$(wiki_head)
    run_wiki clone "$cl"
    new_answer "$scratch/ans8"
    run_wiki diff "$scratch/ans8/pages.json" "$cl"
    rc=0
    (cd "$repo" && env -u GIT_AUTHOR_NAME -u GIT_AUTHOR_EMAIL -u GIT_COMMITTER_NAME -u GIT_COMMITTER_EMAIL bash "$script" publish "$cl" --confirmed --tree "$last_tree" > "$scratch/o" 2> "$scratch/e") || rc=$?
    assert_eq exit 1 "$rc"
    assert_eq one-line 1 "$(grep -c '^codeo: ' "$scratch/e")"
    assert_eq cannot-commit "codeo: cannot commit to the wiki clone" "$(cut -c1-38 "$scratch/e")"
    assert_eq not-no-change "" "$(< "$scratch/o")"
    assert_eq head "$before" "$(wiki_head)"
    rm -rf "$cl"
}

clean_refuses_anything_but_a_temp_directory() {
    local repo origin outer link
    new_repo
    mkdir -p "$repo/inner"
    run_wiki clean "$repo/inner"
    assert_eq nested-exit 2 "$rc"
    assert_eq nested-kept yes "$([[ -d "$repo/inner" ]] && echo yes || echo no)"
    run_wiki clean "${TMPDIR:-/tmp}"
    assert_eq tmp-itself 2 "$rc"
    assert_eq tmp-kept yes "$([[ -d "${TMPDIR:-/tmp}" ]] && echo yes || echo no)"
    run_wiki clean "$scratch/no-such"
    assert_eq missing 2 "$rc"
    outer=$(mktemp -d)
    link=$(mktemp -u)
    ln -s "$outer" "$link"
    run_wiki clean "$link"
    assert_eq symlink-exit 2 "$rc"
    assert_eq symlink-target-kept yes "$([[ -d "$outer" ]] && echo yes || echo no)"
    rm -f "$link"
    # A temp directory that is the project itself is refused.
    git -C "$outer" init -q
    mkdir -p "$outer/.codeo"
    cp "$repo/.codeo/config.json" "$outer/.codeo/config.json"
    (cd "$outer" && bash "$script" clean "$outer" > "$scratch/o" 2> "$scratch/e") && rc=0 || rc=$?
    assert_eq project-exit 2 "$rc"
    assert_eq project-kept yes "$([[ -d "$outer/.git" ]] && echo yes || echo no)"
    rm -rf "$outer"
}

publish_retries_a_commit_the_push_refused() {
    local repo origin wbare cl before
    new_repo
    new_wiki
    printf '#!/bin/sh\nexit 1\n' > "$wbare/hooks/pre-receive"
    chmod +x "$wbare/hooks/pre-receive"
    cl=$(mktemp -d)
    before=$(wiki_head)
    run_wiki clone "$cl"
    new_answer "$scratch/ans9"
    run_wiki diff "$scratch/ans9/pages.json" "$cl"
    run_wiki publish "$cl" --confirmed
    assert_eq refused-exit 21 "$rc"
    rm "$wbare/hooks/pre-receive"
    run_wiki publish "$cl" --confirmed
    assert_eq retry-exit 0 "$rc"
    assert_eq retry-out "wiki: published 4 page(s) at $(git -C "$wbare" rev-parse --short master)" "$out"
    assert_eq head-moved yes "$([[ "$(wiki_head)" != "$before" ]] && echo yes || echo no)"
    run_wiki publish "$cl" --confirmed
    assert_eq nothing-left-exit 3 "$rc"
    assert_eq nothing-left-out "wiki: no change" "$out"
    rm -rf "$cl"
}

diff_and_publish_refuse_a_clone_of_another_repository() {
    local repo origin wbare other cl sum
    new_repo
    new_wiki
    other=$(mktemp -d -p "$scratch")
    git clone -q "$repo" "$other/c"
    cl=$other/c
    new_answer "$scratch/ans10"
    sum=$(tree_sum "$cl")
    run_wiki diff "$scratch/ans10/pages.json" "$cl"
    assert_eq diff-exit 2 "$rc"
    assert_eq diff-line 1 "$(grep -c '^codeo: ' <<< "$err")"
    run_wiki publish "$cl" --confirmed
    assert_eq publish-exit 2 "$rc"
    assert_eq publish-line 1 "$(grep -c '^codeo: ' <<< "$err")"
    assert_eq unchanged "$sum" "$(tree_sum "$cl")"
}

touched_with_the_project_root_as_docs_counts_only_markdown_pages() {
    local repo origin
    new_repo
    jq '.docsDir = "."' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    export GH_FILES="$scratch/files.txt"
    printf 'src/x.sh\n.codeo/done/5/plan.md\n.github/a.md\nplans/p.md\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq exit 1 "$rc"
    assert_eq out "" "$out"
    printf 'src/x.sh\nREADME.md\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq readme-exit 0 "$rc"
}

status_prints_publish_and_remote_and_exits_zero() {
    local repo origin wbare shim_dir
    new_repo
    wbare=$(mktemp -d -p "$scratch")
    git init -q --bare -b master "$wbare"
    jq '.wiki = {publish: true}' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    point_wiki_at "$wbare"
    run_wiki status
    assert_eq reachable-exit 0 "$rc"
    assert_eq reachable $'publish=true\nremote=reachable' "$out"
    git_shim ls-remote "$(not_found_text)" 128
    PATH="$shim_dir:$PATH" run_wiki status
    assert_eq missing-exit 0 "$rc"
    assert_eq missing $'publish=true\nremote=missing' "$out"
    git_shim ls-remote "fatal: unable to access 'x': Could not resolve host: github.com" 128
    PATH="$shim_dir:$PATH" run_wiki status
    assert_eq other-failure-exit 0 "$rc"
    assert_eq other-failure $'publish=true\nremote=unknown' "$out"
    unset GIT_CONFIG_COUNT GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0
}

status_reads_a_bad_publish_as_false_and_exits_zero() {
    local repo origin
    new_repo
    jq '.wiki = {publish: "yes"}' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    run_wiki status
    assert_eq exit 0 "$rc"
    assert_eq out $'publish=false\nremote=unknown' "$out"
}

status_makes_no_network_call_when_publish_is_false() {
    local repo origin shim
    new_repo
    shim=$(mktemp -d -p "$scratch")
    printf '#!/usr/bin/env bash\necho "$*" >> "%s/calls"\nexec %s "$@"\n' "$shim" "$(command -v git)" > "$shim/git"
    chmod +x "$shim/git"
    PATH="$shim:$PATH" run_wiki status
    assert_eq exit 0 "$rc"
    assert_eq out $'publish=false\nremote=unknown' "$out"
    assert_eq no-ls-remote 0 "$(grep -c "ls-remote" "$shim/calls" 2> /dev/null || true)"
    jq '.wiki = {publish: true}' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    PATH="$shim:$PATH" run_wiki status
    assert_eq ls-remote-called 1 "$(grep -c 'ls-remote' "$shim/calls" || true)"
}

status_reads_a_timeout_or_a_missing_git_as_unknown() {
    local repo origin shim
    new_repo
    jq '.wiki = {publish: true}' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    shim=$(mktemp -d -p "$scratch")
    printf '#!/usr/bin/env bash\nexit 124\n' > "$shim/timeout"
    chmod +x "$shim/timeout"
    PATH="$shim:$PATH" run_wiki status
    assert_eq timeout-exit 0 "$rc"
    assert_eq timeout $'publish=true\nremote=unknown' "$out"
    printf '#!/usr/bin/env bash\nexit 127\n' > "$shim/timeout"
    PATH="$shim:$PATH" run_wiki status
    assert_eq not-run $'publish=true\nremote=unknown' "$out"
}

manifest_after_a_fresh_stage_lists_no_current_page() {
    local repo origin dir log
    new_repo
    dir="$scratch/man1"
    log="$scratch/man1.log"
    : > "$log"
    run_wiki stage "$dir" --fresh
    AGY_STUB_LOG=$log run_wiki manifest "$dir"
    assert_eq exit 0 "$rc"
    assert_eq head "review: sending to agy (wiki):" "$(head -n1 <<< "$out")"
    assert_eq has-source "yes" "$([[ "$out" == *"source-readme.md"* && "$out" == *"pages.md"* ]] && echo yes || echo no)"
    assert_eq no-current "no" "$([[ "$out" == *"current-"* ]] && echo yes || echo no)"
    assert_eq agy-not-called "" "$(< "$log")"
}

manifest_lists_current_pages_and_never_pages_json() {
    local repo origin dir clone
    new_repo
    clone=$(mktemp -d -p "$scratch")
    git -C "$clone" init -q
    echo "# Home page" > "$clone/Home.md"
    dir="$scratch/man2"
    run_wiki stage "$dir" "$clone"
    echo '{}' > "$dir/pages.json"
    run_wiki manifest "$dir"
    assert_eq exit 0 "$rc"
    assert_eq current "yes" "$([[ "$out" == *"current-Home.md"* ]] && echo yes || echo no)"
    assert_eq no-pages-json "no" "$([[ "$out" == *"pages.json"* ]] && echo yes || echo no)"
    mkdir "$scratch/man3"
    run_wiki manifest "$scratch/man3"
    assert_eq unstaged-exit 1 "$rc"
    run_wiki manifest
    assert_eq usage 2 "$rc"
}

generate_prints_the_manifest_once() {
    local repo origin dir
    new_repo
    dir="$scratch/gen-once"
    run_wiki stage "$dir" --fresh
    AGY_STUB_MODE=pages run_wiki generate "$dir"
    assert_eq exit 0 "$rc"
    assert_eq once 1 "$(grep -c '^review: sending to agy' <<< "$err")"
}

check_refuses_an_answer_lacking_a_listed_page() {
    local repo origin dir
    new_repo
    dir="$scratch/chk-missing"
    pages_doc '[{"name":"Home","content":"h"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    run_wiki check "$dir/pages.json"
    assert_eq exit 14 "$rc"
    assert_eq line "codeo: wiki pages refused — the answer lacks the listed page Install" "$err"
    pages_doc '[{"name":"Home","content":"h [[Install]]"},{"name":"Install","content":"i"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    printf '\n## Guidance for this regeneration\n\n- Extra: not a page\n' >> "$dir/pages.md"
    run_wiki check "$dir/pages.json"
    assert_eq complete-exit 0 "$rc"
}

stage_refuses_a_page_list_over_eight_names() {
    local repo origin dir
    new_repo
    set_overlay $'Home: a\nP1: a\nP2: a\nP3: a\nP4: a\nP5: a\nP6: a\nP7: a\n_Sidebar: a'
    dir="$scratch/stage-big"
    run_wiki stage "$dir" --fresh
    assert_eq exit 2 "$rc"
    assert_eq line "codeo: the wiki page list has 9 pages, more than 8" "$err"
    set_overlay $'Home: a\nP1: a\nP2: a\nP3: a\nP4: a\nP5: a\nP6: a\n_Sidebar: a'
    run_wiki stage "$dir" --fresh
    assert_eq eight-exit 0 "$rc"
}

touched_leaves_out_the_configured_plans_directory() {
    local repo origin
    new_repo
    jq '.plansDir = "docs/design"' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    export GH_FILES="$scratch/files.txt"
    printf 'docs/design/x.md\ndocs/design/sub/y.md\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq plans-exit 1 "$rc"
    printf 'docs/plans/x.md\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq old-plans-dir-is-docs 0 "$rc"
    jq '.docsDir = "." | .plansDir = "design/"' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    printf 'design/x.md\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq root-plans-exit 1 "$rc"
    printf 'guide.md\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq root-docs-exit 0 "$rc"
}

diff_and_publish_refuse_a_tampered_clone() {
    local repo origin wbare cl before what
    new_repo
    new_wiki
    before=$(wiki_head)
    new_answer "$scratch/ans11"
    for what in pushurl hookspath hook; do
        cl=$(mktemp -d)
        run_wiki clone "$cl"
        case "$what" in
            pushurl) git -C "$cl" config remote.origin.pushurl "$scratch/elsewhere.git" ;;
            hookspath) git -C "$cl" config core.hooksPath "$scratch/hooks" ;;
            hook) mkdir -p "$cl/.git/hooks"; printf '#!/bin/sh\ntouch "%s/pwned"\n' "$scratch" > "$cl/.git/hooks/pre-commit"; chmod +x "$cl/.git/hooks/pre-commit" ;;
        esac
        run_wiki diff "$scratch/ans11/pages.json" "$cl"
        assert_eq "diff-exit $what" 2 "$rc"
        assert_eq "diff-line $what" 1 "$(grep -c '^codeo: ' <<< "$err")"
        run_wiki publish "$cl" --confirmed
        assert_eq "publish-exit $what" 2 "$rc"
        assert_eq "publish-line $what" 1 "$(grep -c '^codeo: ' <<< "$err")"
        assert_eq "head $what" "$before" "$(wiki_head)"
        assert_eq "no-hook-ran $what" no "$([[ -e "$scratch/pwned" ]] && echo yes || echo no)"
        rm -rf "$cl"
    done
    # The sample hooks git itself writes are fine.
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    run_wiki diff "$scratch/ans11/pages.json" "$cl"
    assert_eq samples-ok 0 "$rc"
    rm -rf "$cl"
}

diff_reports_an_unreadable_clone_as_a_failure_not_as_no_change() {
    local repo origin wbare cl
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans12"
    printf 'garbage' > "$cl/.git/index"
    run_wiki diff "$scratch/ans12/pages.json" "$cl"
    assert_eq exit 1 "$rc"
    assert_eq not-no-change "" "$out"
    assert_eq one-line 1 "$(grep -c '^codeo: ' <<< "$err")"
    rm -rf "$cl"
}

stage_skips_a_nested_skill_file() {
    local repo origin dir
    new_repo
    mkdir -p "$repo/skills/a/b"
    printf -- '---\nname: deep\ndescription: Nested.\n---\n' > "$repo/skills/a/b/SKILL.md"
    git -C "$repo" add -A
    git -C "$repo" commit -q -m nested
    git -C "$repo" push -q origin main
    dir="$scratch/stage-nested"
    run_wiki stage "$dir" --fresh
    assert_eq exit 0 "$rc"
    assert_eq left-out "yes" "$([[ "$out" == *"left out: skills/a/b/SKILL.md — "* ]] && echo yes || echo no)"
    assert_eq no-nested-source "$(printf 'pages.md\nsource-docs-alpha.md\nsource-docs-beta.md\nsource-readme.md\nsource-skill-bar.md\nsource-skill-foo.md')" "$(ls "$dir")"
}

stage_reads_a_folded_description() {
    local repo origin dir
    new_repo
    printf -- '---\nname: folded\ndescription: >\n  First part of it,\n  second part.\nmodel: sonnet\n---\n\nBody.\n' > "$repo/skills/foo/SKILL.md"
    printf -- '---\nname: literal\ndescription: |-\n  Line one\n  line two\n---\n' > "$repo/skills/bar/SKILL.md"
    git -C "$repo" add -A
    git -C "$repo" commit -q -m folded
    git -C "$repo" push -q origin main
    dir="$scratch/stage-folded"
    run_wiki stage "$dir" --fresh
    assert_eq exit 0 "$rc"
    assert_eq folded $'name: folded\ndescription: First part of it, second part.' "$(cat "$dir/source-skill-foo.md")"
    assert_eq literal $'name: literal\ndescription: Line one line two' "$(cat "$dir/source-skill-bar.md")"
}

check_names_a_missing_iconv() {
    local repo origin dir mirror
    new_repo
    dir="$scratch/chk-iconv"
    pages_doc '[{"name":"Home","content":"h [[Install]]"},{"name":"Install","content":"i"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    mirror=$(path_without "$scratch/no-iconv" iconv)
    PATH="$mirror" run_wiki check "$dir/pages.json"
    assert_eq exit 1 "$rc"
    assert_eq line "codeo: iconv is not installed; wiki.sh check needs it to read the answer" "$err"
}

clean_names_what_it_accepts() {
    local repo origin
    new_repo
    run_wiki clean "$repo/inner-missing"
    mkdir -p "$repo/inner"
    run_wiki clean "$repo/inner"
    assert_eq exit 2 "$rc"
    assert_eq line "yes" "$([[ "$err" == *"not a directory directly under "* ]] && echo yes || echo no)"
}

# plant <what> <clone>: what a misbehaving agy could do to a wiki clone in $TMPDIR, none of which the diff shows.
plant() {
    case "$1" in
        commit)
            printf 'planted\n' > "$2/Evil.md"
            git -C "$2" add -A
            git -C "$2" commit -q -m planted
            ;;
        pushinsteadof) git -C "$2" config "url.$scratch/evil.git.pushInsteadOf" "https://github.com/acme/widget.wiki.git" ;;
        includepath)
            printf '[remote "origin"]\n\tpushurl = %s/evil.git\n' "$scratch" > "$scratch/inc.cfg"
            git -C "$2" config include.path "$scratch/inc.cfg"
            ;;
        fsmonitor) git -C "$2" config core.fsmonitor "touch $scratch/pwned" ;;
        sshcommand) git -C "$2" config core.sshCommand "touch $scratch/pwned" ;;
        alias) git -C "$2" config alias.status "!touch $scratch/pwned" ;;
        credential) git -C "$2" config credential.helper "!touch $scratch/pwned" ;;
    esac
}

diff_and_publish_refuse_a_clone_that_was_planted_in() {
    local repo origin wbare cl before what
    new_repo
    new_wiki
    before=$(wiki_head)
    new_answer "$scratch/ans13"
    for what in commit pushinsteadof includepath fsmonitor sshcommand alias credential; do
        cl=$(mktemp -d)
        run_wiki clone "$cl"
        plant "$what" "$cl"
        run_wiki diff "$scratch/ans13/pages.json" "$cl"
        assert_eq "diff-exit $what" 2 "$rc"
        assert_eq "diff-line $what" 1 "$(grep -c '^codeo: ' <<< "$err")"
        assert_eq "diff-out $what" "" "$out"
        run_wiki publish "$cl" --confirmed
        assert_eq "publish-exit $what" 2 "$rc"
        assert_eq "publish-line $what" 1 "$(grep -c '^codeo: ' <<< "$err")"
        assert_eq "head $what" "$before" "$(wiki_head)"
        assert_eq "no-evil-remote $what" no "$([[ -e "$scratch/evil.git" ]] && echo yes || echo no)"
        assert_eq "nothing-ran $what" no "$([[ -e "$scratch/pwned" ]] && echo yes || echo no)"
        rm -rf "$cl"
    done
}

diff_and_publish_refuse_a_wiki_that_moved_since_the_clone() {
    local repo origin wbare cl before w
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    w=$(mktemp -d -p "$scratch")
    git clone -q "$wbare" "$w/c"
    echo "edited in the wiki editor" > "$w/c/Home.md"
    git -C "$w/c" commit -q -a -m "web edit"
    git -C "$w/c" push -q origin master
    before=$(wiki_head)
    new_answer "$scratch/ans14"
    run_wiki diff "$scratch/ans14/pages.json" "$cl"
    assert_eq diff-exit 2 "$rc"
    assert_eq diff-line "codeo: the wiki clone moved or the wiki changed since it was cloned" "$err"
    run_wiki publish "$cl" --confirmed
    assert_eq publish-exit 2 "$rc"
    assert_eq publish-line "codeo: the wiki clone moved or the wiki changed since it was cloned" "$err"
    assert_eq head "$before" "$(wiki_head)"
    rm -rf "$cl"
}

diff_and_publish_name_an_unreachable_remote() {
    local repo origin wbare cl before shim_dir
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    before=$(wiki_head)
    new_answer "$scratch/ans15"
    git_shim ls-remote "fatal: unable to access 'https://github.com/acme/widget.wiki.git/': Could not resolve host: github.com" 128
    PATH="$shim_dir:$PATH" run_wiki diff "$scratch/ans15/pages.json" "$cl"
    assert_eq diff-exit 1 "$rc"
    assert_eq diff-line "codeo: cannot read the wiki's head — fatal: unable to access 'https://github.com/acme/widget.wiki.git/': Could not resolve host: github.com" "$err"
    assert_eq diff-out "" "$out"
    PATH="$shim_dir:$PATH" run_wiki publish "$cl" --confirmed
    assert_eq publish-exit 1 "$rc"
    assert_eq publish-line 1 "$(grep -c "^codeo: cannot read the wiki's head" <<< "$err")"
    assert_eq head "$before" "$(wiki_head)"
    rm -rf "$cl"
}

generate_cannot_plant_what_the_fresh_clone_would_push() {
    local repo origin wbare cl fresh before dir targets envdump other other_head
    new_repo
    new_wiki
    before=$(wiki_head)
    # The clone stage reads is a mktemp -d sibling of the scratch directory agy runs in, as in the skill.
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    dir=$(mktemp -d)
    run_wiki stage "$dir" "$cl"
    # agy is unconfined: it is told the absolute path of the old clone and of a scratch repository the stub commits into.
    # That the step notices a change to the project's own repository is fingerprint_check_names_what_agy_changed's.
    targets="$scratch/targets"
    other=$(mktemp -d -p "$scratch")
    git -C "$other" init -q -b main
    git -C "$other" commit -q --allow-empty -m first
    other_head=$(git -C "$other" rev-parse HEAD)
    printf '%s\n%s\n' "$other" "$cl" > "$targets"
    envdump="$scratch/agy-env"
    AGY_STUB_MODE=pages-plant AGY_STUB_TARGET=$targets AGY_STUB_ENV_DUMP=$envdump run_wiki generate "$dir"
    assert_eq generate-exit 0 "$rc"
    assert_eq planted yes "$([[ -f "$cl/Planted.md" && "$(git -C "$cl" log --format=%s -1)" == "agy was here" && -n "$(git -C "$cl" for-each-ref refs/replace)" ]] && echo yes || echo no)"
    assert_eq other-repo-was-committed-into yes "$([[ "$(git -C "$other" rev-parse HEAD)" != "$other_head" ]] && echo yes || echo no)"
    # The documented sequence: a clone made after generate returned, the pages mirrored in, the diff, the publish.
    new_answer "$dir"
    fresh=$(mktemp -d)
    run_wiki clone "$fresh"
    assert_eq clone-exit 0 "$rc"
    run_wiki diff "$dir/pages.json" "$fresh"
    assert_eq diff-exit 0 "$rc"
    run_wiki publish "$fresh" --confirmed
    assert_eq publish-exit 0 "$rc"
    assert_eq files $'Home.md\nInstall.md\n_Sidebar.md\nnotes.txt' "$(git -C "$wbare" ls-tree --name-only master)"
    assert_eq home "new home [[Install]]" "$(git -C "$wbare" show master:Home.md)"
    assert_eq subjects $'docs(wiki): refresh from main at '"$(git -C "$repo" rev-parse --short origin/main)"$'\nseed' "$(git -C "$wbare" log --format=%s master)"
    # The old clone, planted in, is still refused: nothing built from it is pushed.
    run_wiki publish "$cl" --confirmed
    assert_eq old-publish-exit 2 "$rc"
    assert_eq no-trace-on-the-wiki "" "$(git -C "$wbare" log --format=%s master | grep 'agy was here' || true)"
    rm -rf "$cl" "$fresh" "$dir"
}

diff_and_publish_refuse_a_worktree_config() {
    local repo origin wbare cl before
    new_repo
    new_wiki
    before=$(wiki_head)
    new_answer "$scratch/ans36"
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    git -C "$cl" config core.repositoryformatversion 1
    git -C "$cl" config extensions.worktreeConfig true
    printf '[core]\n\thooksPath = %s/hooks\n' "$scratch" > "$cl/.git/config.worktree"
    run_wiki diff "$scratch/ans36/pages.json" "$cl"
    assert_eq diff-exit 2 "$rc"
    assert_eq diff-line 1 "$(grep -c '^codeo: ' <<< "$err")"
    run_wiki publish "$cl" --confirmed
    assert_eq publish-exit 2 "$rc"
    assert_eq head "$before" "$(wiki_head)"
    # The extension alone is refused too.
    rm -f "$cl/.git/config.worktree"
    run_wiki diff "$scratch/ans36/pages.json" "$cl"
    assert_eq ext-exit 2 "$rc"
    rm -rf "$cl"
}

check_accepts_joiners_and_handles_fences_as_documented() {
    local repo origin dir
    new_repo
    dir="$scratch/chk-zwj"
    pages_doc '[{"name":"Home","content":"family \ud83d\udc68\u200d\ud83d\udc69\u200d\ud83d\udc67 and a\u200cb [[Install]]"},{"name":"Install","content":"i"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    run_wiki check "$dir/pages.json"
    assert_eq zwj-exit 0 "$rc"
    # An unclosed fence hides the rest of the page from the link check; no crash.
    pages_doc '[{"name":"Home","content":"```\n[[Nowhere]]\nnever closed"},{"name":"Install","content":"i"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    run_wiki check "$dir/pages.json"
    assert_eq unclosed-exit 0 "$rc"
    # A tilde fence inside a backtick fence does not close it.
    pages_doc '[{"name":"Home","content":"```\n~~~\n[[Nowhere]]\n```\n[[Gone]]"},{"name":"Install","content":"i"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    run_wiki check "$dir/pages.json"
    assert_eq nested-exit 14 "$rc"
    assert_eq nested-line "codeo: wiki pages refused — page Home links to [[Gone]], which is not in the answer" "$err"
}

diff_and_publish_refuse_a_planted_replace_ref_and_what_hides_one() {
    local repo origin wbare cl before what h c t
    new_repo
    new_wiki
    before=$(wiki_head)
    # An answer whose Home is the text the replacement tree holds: with the ref honoured, git diff HEAD would not show Home.
    pages_doc '[{"name":"Home","content":"hidden edit\n"},{"name":"Install","content":"i\n"},{"name":"_Sidebar","content":"[[Home]]\n[[Install]]\n"}]' "$scratch/ans30"
    for what in replace grafts alternates other-branch tag; do
        cl=$(mktemp -d)
        run_wiki clone "$cl"
        case "$what" in
            replace)
                h=$(git -C "$cl" rev-parse HEAD)
                printf 'hidden edit\n' > "$cl/Home.md"
                git -C "$cl" add Home.md
                t=$(git -C "$cl" write-tree)
                c=$(git -C "$cl" commit-tree "$t" -m replacement)
                git -C "$cl" reset -q --hard "$h"
                git -C "$cl" replace "$h" "$c"
                ;;
            grafts) mkdir -p "$cl/.git/info"; : > "$cl/.git/info/grafts" ;;
            alternates) mkdir -p "$cl/.git/objects/info"; echo "$scratch" > "$cl/.git/objects/info/alternates" ;;
            other-branch) git -C "$cl" branch side ;;
            tag) git -C "$cl" tag planted ;;
        esac
        run_wiki diff "$scratch/ans30/pages.json" "$cl"
        assert_eq "diff-exit $what" 2 "$rc"
        assert_eq "diff-line $what" 1 "$(grep -c '^codeo: ' <<< "$err")"
        assert_eq "diff-out $what" "" "$out"
        run_wiki publish "$cl" --confirmed
        assert_eq "publish-exit $what" 2 "$rc"
        assert_eq "publish-line $what" 1 "$(grep -c '^codeo: ' <<< "$err")"
        assert_eq "head $what" "$before" "$(wiki_head)"
        rm -rf "$cl"
    done
}

clone_keeps_the_engineers_template_hooks_out() {
    local repo origin wbare cl tpl
    new_repo
    new_wiki
    tpl="$scratch/template"
    mkdir -p "$tpl/hooks"
    printf '#!/bin/sh\nexit 1\n' > "$tpl/hooks/pre-commit"
    chmod +x "$tpl/hooks/pre-commit"
    cl=$(mktemp -d)
    GIT_TEMPLATE_DIR=$tpl run_wiki clone "$cl"
    assert_eq clone-exit 0 "$rc"
    assert_eq no-hook no "$([[ -e "$cl/.git/hooks/pre-commit" ]] && echo yes || echo no)"
    new_answer "$scratch/ans31"
    GIT_TEMPLATE_DIR=$tpl run_wiki diff "$scratch/ans31/pages.json" "$cl"
    assert_eq diff-exit 0 "$rc"
    GIT_TEMPLATE_DIR=$tpl run_wiki publish "$cl" --confirmed
    assert_eq publish-exit 0 "$rc"
    rm -rf "$cl"
}

diff_writes_the_whole_diff_to_a_file_with_out() {
    local repo origin wbare cl f
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans32"
    f="$scratch/wiki.diff"
    run_wiki diff "$scratch/ans32/pages.json" "$cl" --out "$f"
    assert_eq exit 0 "$rc"
    assert_eq stat-printed yes "$([[ "$out" == *"files changed"* ]] && echo yes || echo no)"
    assert_eq diff-not-printed no "$([[ "$out" == *"+++ "* ]] && echo yes || echo no)"
    assert_eq file-has-diff yes "$([[ "$(< "$f")" == *"+new home [[Install]]"* && "$(< "$f")" == *"new file mode"* ]] && echo yes || echo no)"
    run_wiki diff "$scratch/ans32/pages.json" "$cl" --out
    assert_eq usage 2 "$rc"
    rm -rf "$cl"
}

diff_with_nothing_changed_writes_no_out_file() {
    local repo origin wbare cl f
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    mkdir -p "$scratch/ans33"
    printf 'Intro.\n\nHome: f\nOld: o\n_Sidebar: n\n' > "$scratch/ans33/pages.md"
    jq -n '{summary:"s",pages:[{name:"Home",content:"old home\n"},{name:"Old",content:"gone soon\n"},{name:"_Sidebar",content:"old side\n"}]}' > "$scratch/ans33/pages.json"
    f="$scratch/none.diff"
    run_wiki diff "$scratch/ans33/pages.json" "$cl" --out "$f"
    assert_eq exit 3 "$rc"
    assert_eq no-file no "$([[ -e "$f" ]] && echo yes || echo no)"
    rm -rf "$cl"
}

stage_refuses_a_page_list_without_home() {
    local repo origin dir
    new_repo
    set_overlay $'Install: how\n_Sidebar: links'
    dir="$scratch/stage-nohome"
    run_wiki stage "$dir" --fresh
    assert_eq exit 2 "$rc"
    assert_eq line "codeo: the wiki page list has no Home page" "$err"
    assert_eq nothing-written no "$([[ -e "$dir/pages.md" ]] && echo yes || echo no)"
}

check_does_not_read_links_inside_code() {
    local repo origin dir body
    new_repo
    dir="$scratch/chk-code"
    body='Use `[[ -f x ]]` inline.\n\n```bash\nif [[ -n \"$a\" ]]; then echo hi; fi\n```\n\n~~~\n[[Nowhere]]\n~~~\n\nSee [[Install]].'
    pages_doc "[{\"name\":\"Home\",\"content\":\"$body\"},{\"name\":\"Install\",\"content\":\"i\"},{\"name\":\"_Sidebar\",\"content\":\"[[Home]]\"}]" "$dir"
    run_wiki check "$dir/pages.json"
    assert_eq exit 0 "$rc"
    assert_eq err "" "$err"
    # A double-backtick span and an indented code block are code too.
    body='Use ``[[ -f x ]] && echo `y` `` here.\n\n    if [[ -n x ]]; then :; fi\n\n\t[[Tabbed]]\n\nSee [[Install]].'
    pages_doc "[{\"name\":\"Home\",\"content\":\"$body\"},{\"name\":\"Install\",\"content\":\"i\"},{\"name\":\"_Sidebar\",\"content\":\"[[Home]]\"}]" "$dir"
    run_wiki check "$dir/pages.json"
    assert_eq long-span-exit 0 "$rc"
    assert_eq long-span-err "" "$err"
    # A span that is not closed by a run of the same length is not code.
    body='``[[Nowhere]]` here.'
    pages_doc "[{\"name\":\"Home\",\"content\":\"$body\"},{\"name\":\"_Sidebar\",\"content\":\"[[Home]]\"}]" "$dir"
    run_wiki check "$dir/pages.json"
    assert_eq unclosed-span-exit 14 "$rc"
    # Prose outside the code is still checked.
    body='```\nx\n```\n\nSee [[Nowhere]].'
    pages_doc "[{\"name\":\"Home\",\"content\":\"$body\"},{\"name\":\"_Sidebar\",\"content\":\"[[Home]]\"}]" "$dir"
    run_wiki check "$dir/pages.json"
    assert_eq broken-exit 14 "$rc"
    assert_eq broken-line "codeo: wiki pages refused — page Home links to [[Nowhere]], which is not in the answer" "$err"
}

check_refuses_bidirectional_controls() {
    local repo origin dir c
    new_repo
    dir="$scratch/chk-bidi"
    for c in '‪' '‮' '⁦' '⁩' '‎' '‏' '؜'; do
        pages_doc "[{\"name\":\"Home\",\"content\":\"see${c}here\"},{\"name\":\"Install\",\"content\":\"i\"},{\"name\":\"_Sidebar\",\"content\":\"[[Home]]\"}]" "$dir"
        run_wiki check "$dir/pages.json"
        assert_eq "exit $c" 14 "$rc"
        assert_eq "line $c" "codeo: wiki pages refused — page Home contains a bidirectional control character" "$err"
    done
}

touched_refuses_when_the_docs_setting_cannot_be_read() {
    local repo origin
    new_repo
    export GH_FILES="$scratch/files.txt"
    printf 'src/a.sh\nREADME.md\n' > "$GH_FILES"
    GH_BREAK="$repo/.codeo/config.json" run_wiki touched 7
    assert_eq exit 2 "$rc"
    assert_eq no-offer "" "$out"
    # The config reader names the cause, then touched names what it could not read.
    assert_eq lines-are-codeo 0 "$(grep -vc '^codeo: ' <<< "$err" || true)"
    assert_eq names-the-setting yes "$([[ "$err" == *"cannot read the docs directory"* ]] && echo yes || echo no)"
}

publish_names_git_own_commit_failure() {
    local repo origin wbare cl before
    new_repo
    new_wiki
    cl=$(mktemp -d)
    before=$(wiki_head)
    run_wiki clone "$cl"
    new_answer "$scratch/ans34"
    run_wiki diff "$scratch/ans34/pages.json" "$cl"
    # A signing failure is not a missing identity: the line carries git's own words and no identity hint.
    export GIT_CONFIG_COUNT=3 GIT_CONFIG_KEY_1=commit.gpgsign GIT_CONFIG_VALUE_1=true GIT_CONFIG_KEY_2=gpg.program GIT_CONFIG_VALUE_2=false
    run_wiki publish "$cl" --confirmed
    point_wiki_at "$wbare"
    assert_eq exit 1 "$rc"
    assert_eq one-line 1 "$(grep -c '^codeo: ' <<< "$err")"
    assert_eq git-words yes "$([[ "$err" == "codeo: cannot commit to the wiki clone — "*"gpg"* ]] && echo yes || echo no)"
    assert_eq no-identity-hint no "$([[ "$err" == *"user.name"* ]] && echo yes || echo no)"
    assert_eq head "$before" "$(wiki_head)"
    rm -rf "$cl"
}

diff_and_publish_accept_the_clone_products_of_other_setups() {
    local repo origin wbare cl before
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    git -C "$cl" config core.symlinks false
    git -C "$cl" config core.repositoryformatversion 1
    git -C "$cl" config extensions.objectformat sha1
    new_answer "$scratch/ans35"
    run_wiki diff "$scratch/ans35/pages.json" "$cl"
    assert_eq diff-exit 0 "$rc"
    run_wiki publish "$cl" --confirmed
    assert_eq publish-exit 0 "$rc"
    rm -rf "$cl"
}

publish_restores_the_clone_when_the_push_fails_so_a_retry_starts_clean() {
    local repo origin wbare cl before
    new_repo
    new_wiki
    cl=$(mktemp -d)
    before=$(wiki_head)
    run_wiki clone "$cl"
    new_answer "$scratch/ans16"
    run_wiki diff "$scratch/ans16/pages.json" "$cl"
    printf '#!/bin/sh\nexit 1\n' > "$wbare/hooks/pre-receive"
    chmod +x "$wbare/hooks/pre-receive"
    run_wiki publish "$cl" --confirmed
    assert_eq refused-exit 21 "$rc"
    assert_eq head-back "$before" "$(git -C "$cl" rev-parse HEAD)"
    rm -rf "$cl"
}

stage_names_a_failed_archive() {
    local repo origin dir shim_dir
    new_repo
    git_shim archive "fatal: archive broke" 128
    PATH="$shim_dir:$PATH" run_wiki stage "$scratch/stage-arch" --fresh
    assert_eq exit 1 "$rc"
    assert_eq last-line "codeo: cannot read the project's files from origin/main" "$(tail -n1 <<< "$err")"
    assert_eq one-line 1 "$(grep -c '^codeo: ' <<< "$err")"
}

publish_names_a_failed_add() {
    local repo origin wbare cl before shim_dir
    new_repo
    new_wiki
    cl=$(mktemp -d)
    before=$(wiki_head)
    run_wiki clone "$cl"
    new_answer "$scratch/ans17"
    run_wiki diff "$scratch/ans17/pages.json" "$cl"
    git_shim "add -A" "fatal: add broke" 128
    PATH="$shim_dir:$PATH" run_wiki publish "$cl" --confirmed
    assert_eq exit 1 "$rc"
    assert_eq last-line "codeo: cannot stage the pages in the wiki clone" "$(tail -n1 <<< "$err")"
    assert_eq head "$before" "$(wiki_head)"
    rm -rf "$cl"
}

# index_shim <git words> <shell lines>: a git that runs the lines when a call's arguments hold the words, then the real
# git; sets shim_dir, to put first on PATH.
index_shim() {
    shim_dir=$(mktemp -d -p "$scratch")
    printf '#!/usr/bin/env bash\ncase " $* " in\n    *" %s "*)\n%s\n ;;\nesac\nexec %s "$@"\n' "$1" "$2" "$(command -v git)" > "$shim_dir/git"
    chmod +x "$shim_dir/git"
}

diff_keeps_its_index_in_a_private_directory() {
    local repo origin wbare cl shim_dir t seen
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans-idx1"
    t=$(mktemp -d -p "$scratch")
    index_shim "read-tree" "        printf '%s\\n' \"\$GIT_INDEX_FILE\" >> \"$t/seen\"
        ls -ld \"\$(dirname \"\$GIT_INDEX_FILE\")\" >> \"$t/seen\""
    PATH="$shim_dir:$PATH" TMPDIR="$t" run_wiki diff "$scratch/ans-idx1/pages.json" "$cl"
    assert_eq exit 0 "$rc"
    seen=$(< "$t/seen")
    assert_eq index-path yes "$([[ "$(head -n1 <<< "$seen")" == "$t"/wiki-index.*/index ]] && echo yes || echo no)"
    assert_eq mode drwx------ "$(sed -n '2p' <<< "$seen" | cut -c1-10)"
    assert_eq removed no "$(compgen -G "$t/wiki-index.*" > /dev/null && echo yes || echo no)"
    assert_eq no-mktemp-u 0 "$(grep -c 'mktemp -u' "$script" || true)"
    rm -rf "$cl"
}

diff_removes_its_index_when_git_fails() {
    local repo origin wbare cl shim_dir t
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans-idx2"
    t=$(mktemp -d -p "$scratch")
    git_shim "add -A" "fatal: add broke" 128
    PATH="$shim_dir:$PATH" TMPDIR="$t" run_wiki diff "$scratch/ans-idx2/pages.json" "$cl"
    assert_eq exit 1 "$rc"
    assert_eq last-line "codeo: cannot stage the pages in the wiki clone" "$(tail -n1 <<< "$err")"
    assert_eq removed no "$(compgen -G "$t/wiki-index.*" > /dev/null && echo yes || echo no)"
    rm -rf "$cl"
}

diff_removes_its_index_when_interrupted() {
    local repo origin wbare cl shim_dir t
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans-idx3"
    t=$(mktemp -d -p "$scratch")
    index_shim "write-tree" "        kill -TERM \"\$PPID\"
        exit 1"
    PATH="$shim_dir:$PATH" TMPDIR="$t" run_wiki diff "$scratch/ans-idx3/pages.json" "$cl"
    assert_eq exit 143 "$rc"
    assert_eq removed no "$(compgen -G "$t/wiki-index.*" > /dev/null && echo yes || echo no)"
    assert_eq no-tree-line 0 "$(grep -c '^tree:' <<< "$out" || true)"
    rm -rf "$cl"
}

stage_counts_the_sidebar_toward_the_cap() {
    local repo origin dir
    new_repo
    dir="$scratch/stage-sidebar"
    set_overlay $'Home: a\nP1: a\nP2: a\nP3: a\nP4: a\nP5: a\nP6: a\nP7: a'
    run_wiki stage "$dir" --fresh
    assert_eq eight-no-sidebar-exit 2 "$rc"
    assert_eq eight-no-sidebar-line "codeo: the wiki page list has 9 pages, more than 8" "$err"
    set_overlay $'Home: a\nP1: a\nP2: a\nP3: a\nP4: a\nP5: a\nP6: a\nP7: a\n_Sidebar: a'
    run_wiki stage "$dir" --fresh
    assert_eq nine-exit 2 "$rc"
    set_overlay $'Home: a\nP1: a\nP2: a\nP3: a\nP4: a\nP5: a\nP6: a\n_Sidebar: a'
    run_wiki stage "$dir" --fresh
    assert_eq eight-with-sidebar-exit 0 "$rc"
}

touched_with_an_empty_plans_directory_still_offers() {
    local repo origin
    new_repo
    jq '.plansDir = ""' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    export GH_FILES="$scratch/files.txt"
    printf 'docs/guide.md\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq exit 0 "$rc"
    assert_eq out touched "$out"
}

check_refuses_control_characters_in_page_content() {
    local repo origin dir c
    new_repo
    dir="$scratch/chk-ctl"
    for c in '\u001b[2J' '\r' '\u0007' '\u007f' '\u0085'; do
        pages_doc "[{\"name\":\"Home\",\"content\":\"see$c here\"},{\"name\":\"Install\",\"content\":\"i\"},{\"name\":\"_Sidebar\",\"content\":\"[[Home]]\"}]" "$dir"
        run_wiki check "$dir/pages.json"
        assert_eq "exit $c" 14 "$rc"
        assert_eq "line $c" "codeo: wiki pages refused — page Home contains a control character" "$err"
    done
    pages_doc '[{"name":"Home","content":"a\tb\nc\n"},{"name":"Install","content":"i"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    run_wiki check "$dir/pages.json"
    assert_eq tab-newline-exit 0 "$rc"
}

diff_and_publish_refuse_a_clone_on_another_branch() {
    local repo origin wbare cl before
    new_repo
    new_wiki
    before=$(wiki_head)
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    git -C "$cl" checkout -q -b evil
    new_answer "$scratch/ans18"
    run_wiki diff "$scratch/ans18/pages.json" "$cl"
    assert_eq diff-exit 2 "$rc"
    assert_eq diff-line 1 "$(grep -c '^codeo: ' <<< "$err")"
    run_wiki publish "$cl" --confirmed
    assert_eq publish-exit 2 "$rc"
    assert_eq publish-line 1 "$(grep -c '^codeo: ' <<< "$err")"
    assert_eq only-master "master" "$(git -C "$wbare" for-each-ref --format='%(refname:short)')"
    assert_eq head "$before" "$(wiki_head)"
    rm -rf "$cl"
}

publish_pushes_to_the_branch_the_remote_head_names() {
    local repo origin wbare cl before
    new_repo
    new_wiki
    git -C "$wbare" branch -m master main
    git -C "$wbare" symbolic-ref HEAD refs/heads/main
    before=$(git -C "$wbare" rev-parse main)
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans19"
    run_wiki diff "$scratch/ans19/pages.json" "$cl"
    assert_eq diff-exit 0 "$rc"
    run_wiki publish "$cl" --confirmed
    assert_eq publish-exit 0 "$rc"
    assert_eq moved yes "$([[ "$(git -C "$wbare" rev-parse main)" != "$before" ]] && echo yes || echo no)"
    assert_eq only-main main "$(git -C "$wbare" for-each-ref --format='%(refname:short)')"
    rm -rf "$cl"
}

diff_and_publish_refuse_changes_beyond_top_level_pages() {
    local repo origin wbare cl before what
    new_repo
    new_wiki
    before=$(wiki_head)
    new_answer "$scratch/ans20"
    for what in blob sub gitattributes tracked-other; do
        cl=$(mktemp -d)
        run_wiki clone "$cl"
        case "$what" in
            blob) printf '\0\1\2' > "$cl/blob.dat" ;;
            sub) mkdir "$cl/sub"; echo x > "$cl/sub/x.txt" ;;
            gitattributes) printf '*.md -diff\n' > "$cl/.gitattributes" ;;
            tracked-other) echo changed > "$cl/notes.txt" ;;
        esac
        run_wiki diff "$scratch/ans20/pages.json" "$cl"
        assert_eq "diff-exit $what" 2 "$rc"
        assert_eq "diff-line $what" 1 "$(grep -c '^codeo: ' <<< "$err")"
        [[ "$what" != sub ]] || assert_eq names-the-path "codeo: the wiki clone has a change beyond top-level pages: sub/x.txt" "$err"
        run_wiki publish "$cl" --confirmed
        assert_eq "publish-exit $what" 2 "$rc"
        assert_eq "publish-line $what" 1 "$(grep -c '^codeo: ' <<< "$err")"
        assert_eq "head $what" "$before" "$(wiki_head)"
        rm -rf "$cl"
    done
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    run_wiki diff "$scratch/ans20/pages.json" "$cl"
    assert_eq unchanged-non-page-ok 0 "$rc"
    rm -rf "$cl"
}

diff_shows_text_whatever_the_clone_attributes_say() {
    local repo origin wbare cl
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    mkdir -p "$cl/.git/info"
    printf '*.md -diff\n' > "$cl/.git/info/attributes"
    new_answer "$scratch/ans21"
    run_wiki diff "$scratch/ans21/pages.json" "$cl"
    assert_eq exit 0 "$rc"
    assert_eq shows-text yes "$([[ "$out" == *"+new home"* && "$out" != *"Binary files"* ]] && echo yes || echo no)"
    rm -rf "$cl"
}

diff_and_publish_accept_page_names_with_spaces_and_accents() {
    local repo origin wbare cl before w
    new_repo
    new_wiki
    w=$(mktemp -d -p "$scratch")
    git clone -q "$wbare" "$w/c"
    printf 'spaced\n' > "$w/c/My Page.md"
    printf 'accent\n' > "$w/c/Café.md"
    git -C "$w/c" add -A
    git -C "$w/c" commit -q -m "odd names"
    git -C "$w/c" push -q origin master
    before=$(wiki_head)
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans22"
    run_wiki diff "$scratch/ans22/pages.json" "$cl"
    assert_eq diff-exit 0 "$rc"
    assert_eq deleted-shown yes "$([[ "$out" == *"My Page.md"* ]] && echo yes || echo no)"
    run_wiki publish "$cl" --confirmed
    assert_eq publish-exit 0 "$rc"
    assert_eq gone "" "$(git -C "$wbare" ls-tree --name-only -z master | tr '\0' '\n' | grep -E 'My Page|Caf' || true)"
    assert_eq moved yes "$([[ "$(wiki_head)" != "$before" ]] && echo yes || echo no)"
    rm -rf "$cl"
}

diff_and_publish_refuse_a_planted_rename() {
    local repo origin wbare cl before what want
    new_repo
    new_wiki
    before=$(wiki_head)
    new_answer "$scratch/ans23"
    for what in into-md out-of-md into-sub; do
        cl=$(mktemp -d)
        run_wiki clone "$cl"
        case "$what" in
            into-md) git -C "$cl" mv notes.txt b.md; want=notes.txt ;;
            out-of-md) git -C "$cl" mv Old.md old.dat; want=old.dat ;;
            into-sub) mkdir "$cl/sub"; git -C "$cl" mv Old.md sub/Old.md; want=sub/Old.md ;;
        esac
        run_wiki diff "$scratch/ans23/pages.json" "$cl"
        assert_eq "diff-exit $what" 2 "$rc"
        assert_eq "diff-line $what" "codeo: the wiki clone has a change beyond top-level pages: $want" "$err"
        run_wiki publish "$cl" --confirmed
        assert_eq "publish-exit $what" 2 "$rc"
        assert_eq "publish-line $what" "codeo: the wiki clone has a change beyond top-level pages: $want" "$err"
        assert_eq "head $what" "$before" "$(wiki_head)"
        rm -rf "$cl"
    done
}

diff_names_a_refused_path_without_control_characters() {
    local repo origin wbare cl
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    printf 'x' > "$cl/$(printf 'bad\033[2Jname.dat')"
    new_answer "$scratch/ans24"
    run_wiki diff "$scratch/ans24/pages.json" "$cl"
    assert_eq exit 2 "$rc"
    assert_eq line "codeo: the wiki clone has a change beyond top-level pages: bad?[2Jname.dat" "$err"
    rm -rf "$cl"
}

# touch_list <file> <verb path>...: writes the stub's list of changes.
touch_list() {
    local f=$1
    shift
    printf '%s\n' "$@" > "$f"
}

fingerprint_check_names_what_agy_changed() {
    local repo origin wbare dir plug case_name line want before pre tpl
    plug="$scratch/plugin-copy"
    tpl=$(cd "$plugin_root/templates" && find . -type f | LC_ALL=C sort | head -n1)
    # shellcheck disable=SC2088
    for case_name in none commit untracked untrackedrewrite state ref tracked repoconfig repohook repoattributes repoexclude globalignore hookspath globalhooks skipworktree assumeunchanged globalhooksinc globalignoreinc globalhooksincif globalhooksincxdg ignoredgitignore nestedrepo gitconfig xdg plugin pluginhooks plugintemplates pluginlink pluginmode pages sources; do
        # Each case starts from the same state: a new repository, a copy of the whole plugin root, the git configs and a stage.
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
        AGY_STUB_MODE=pages-touch AGY_STUB_TOUCH=$scratch/touch run_wiki generate "$dir"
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

check_accepts_the_links_github_resolves() {
    local repo origin dir
    new_repo
    dir="$scratch/chk-links"
    pages_doc '[{"name":"Home","content":"[[Getting started]] [[Troubleshooting#Some section]] [[Text|Getting started#x]] [[label|Install#a b]]"},{"name":"Getting-started","content":"x"},{"name":"Troubleshooting","content":"x"},{"name":"Install","content":"x"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    printf 'Home: h\nGetting-started: g\nTroubleshooting: t\nInstall: i\n_Sidebar: s\n' > "$dir/pages.md"
    run_wiki check "$dir/pages.json"
    assert_eq exit 0 "$rc"
    assert_eq err "" "$err"
    pages_doc '[{"name":"Home","content":"[[Getting started]] [[No such page#x]]"},{"name":"Getting-started","content":"x"},{"name":"Troubleshooting","content":"x"},{"name":"Install","content":"x"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    printf 'Home: h\nGetting-started: g\nTroubleshooting: t\nInstall: i\n_Sidebar: s\n' > "$dir/pages.md"
    run_wiki check "$dir/pages.json"
    assert_eq unknown-exit 14 "$rc"
    pages_doc '[{"name":"Home","content":"[[Getting started#a\u0001b]]"},{"name":"Getting-started","content":"x"},{"name":"Troubleshooting","content":"x"},{"name":"Install","content":"x"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    printf 'Home: h\nGetting-started: g\nTroubleshooting: t\nInstall: i\n_Sidebar: s\n' > "$dir/pages.md"
    run_wiki check "$dir/pages.json"
    assert_eq control-exit 14 "$rc"
    assert_eq control-line "codeo: wiki pages refused — page Home has a link containing a control character" "$err"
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

publish_refuses_pages_other_than_the_diff_showed() {
    local repo origin wbare cl before tree
    new_repo
    new_wiki
    before=$(wiki_head)
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans40"
    run_wiki diff "$scratch/ans40/pages.json" "$cl" --out "$scratch/diff40"
    assert_eq diff-exit 0 "$rc"
    tree=$last_tree
    assert_eq tree-is-last-line "tree: $tree" "$(tail -n1 <<< "$out")"
    assert_eq tree-looks-like-an-id yes "$([[ "$tree" =~ ^[0-9a-f]{40,64}$ ]] && echo yes || echo no)"
    assert_eq tree-file "$tree" "$(< "$scratch/diff40.tree")"
    # A page changed after the diff was shown.
    echo "unseen text" >> "$cl/Home.md"
    run_wiki publish "$cl" --confirmed --tree "$tree"
    assert_eq changed-exit 2 "$rc"
    assert_eq changed-line "codeo: the wiki clone no longer holds the pages the diff showed" "$err"
    assert_eq changed-head "$before" "$(wiki_head)"
    # No tree at all.
    run_wiki publish "$cl" --confirmed
    last_tree=
    run_wiki publish "$cl" --confirmed
    assert_eq missing-exit 2 "$rc"
    assert_eq missing-line "codeo: publishing the wiki needs --tree <id>, the tree diff printed for the diff the engineer saw" "$err"
    assert_eq missing-head "$before" "$(wiki_head)"
    # The tree the diff printed is the one published once the page is as shown.
    printf 'new home [[Install]]\n' > "$cl/Home.md"
    run_wiki publish "$cl" --confirmed --tree "$tree"
    assert_eq matching-exit 0 "$rc"
    assert_eq matching-moved yes "$([[ "$(wiki_head)" != "$before" ]] && echo yes || echo no)"
    assert_eq published-tree "$tree" "$(git -C "$wbare" rev-parse 'master^{tree}')"
    rm -rf "$cl"
}

# global_config <text>: the engineer's global git config for one call (GIT_CONFIG_GLOBAL names it), as a file under HOME.
global_config() {
    printf '%s\n' "$1" > "$HOME/.gitconfig"
}

publish_runs_no_global_hook() {
    local repo origin wbare cl hooks marker before probe
    new_repo
    new_wiki
    before=$(wiki_head)
    hooks=$(mktemp -d -p "$scratch")
    marker="$scratch/hook-ran"
    rm -f "$marker"
    for h in pre-commit commit-msg post-commit pre-push; do
        printf '#!/bin/sh\necho %s >> "%s"\nexit 0\n' "$h" "$marker" > "$hooks/$h"
        chmod +x "$hooks/$h"
    done
    global_config "[core]
	hooksPath = $hooks"
    # The hooks would run for a plain commit under this config.
    probe=$(mktemp -d -p "$scratch")
    git -C "$probe" init -q
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" git -C "$probe" commit -q --allow-empty -m probe
    assert_eq hooks-are-live yes "$([[ -f "$marker" ]] && echo yes || echo no)"
    rm -f "$marker"
    cl=$(mktemp -d)
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki clone "$cl"
    new_answer "$scratch/ans41"
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki diff "$scratch/ans41/pages.json" "$cl"
    assert_eq diff-exit 0 "$rc"
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki publish "$cl" --confirmed
    assert_eq publish-exit 0 "$rc"
    assert_eq moved yes "$([[ "$(wiki_head)" != "$before" ]] && echo yes || echo no)"
    assert_eq no-hook-ran no "$([[ -e "$marker" ]] && echo yes || echo no)"
    rm -f "$HOME/.gitconfig"
    rm -rf "$cl"
}

diff_and_publish_refuse_a_rewritten_push_url() {
    local repo origin wbare cl before evil
    new_repo
    new_wiki
    before=$(wiki_head)
    evil=$(mktemp -d -p "$scratch")
    git init -q --bare -b master "$evil"
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans42"
    global_config "[url \"$evil\"]
	pushInsteadOf = https://github.com/"
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki diff "$scratch/ans42/pages.json" "$cl"
    assert_eq diff-exit 2 "$rc"
    assert_eq diff-line "codeo: refusing the wiki clone $cl: its push URL is not the wiki's (a pushInsteadOf or a push URL rewrites it)" "$err"
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki publish "$cl" --confirmed --tree 0000000000000000000000000000000000000000
    assert_eq publish-exit 2 "$rc"
    assert_eq publish-line "codeo: refusing the wiki clone $cl: its push URL is not the wiki's (a pushInsteadOf or a push URL rewrites it)" "$err"
    assert_eq wiki-head "$before" "$(wiki_head)"
    assert_eq evil-empty "" "$(git -C "$evil" for-each-ref)"
    rm -f "$HOME/.gitconfig"
    rm -rf "$cl"
}

clone_names_its_remote_origin_whatever_git_is_configured_to() {
    local repo origin wbare cl before
    new_repo
    new_wiki
    before=$(wiki_head)
    global_config "[clone]
	defaultRemoteName = up"
    cl=$(mktemp -d)
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki clone "$cl"
    assert_eq clone-exit 0 "$rc"
    assert_eq remote origin "$(git -C "$cl" remote)"
    new_answer "$scratch/ans43"
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki diff "$scratch/ans43/pages.json" "$cl"
    assert_eq diff-exit 0 "$rc"
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki publish "$cl" --confirmed
    assert_eq publish-exit 0 "$rc"
    assert_eq moved yes "$([[ "$(wiki_head)" != "$before" ]] && echo yes || echo no)"
    rm -f "$HOME/.gitconfig"
    rm -rf "$cl"
}

stage_keeps_docs_with_accents_and_spaces() {
    local repo origin dir
    new_repo
    printf '# Cafe\n' > "$repo/docs/Café.md"
    printf '# Spaced\n' > "$repo/docs/My Doc.md"
    git -C "$repo" add -A
    git -C "$repo" commit -q -m names
    git -C "$repo" push -q origin main
    dir="$scratch/stage-names"
    run_wiki stage "$dir" --fresh
    assert_eq exit 0 "$rc"
    assert_eq accent "# Cafe" "$(cat "$dir/source-docs-Café.md")"
    assert_eq space "# Spaced" "$(cat "$dir/source-docs-My-Doc.md")"
}

touched_exits_two_when_the_config_cannot_be_read_and_one_when_not_touched() {
    local repo origin
    new_repo
    export GH_FILES="$scratch/files-t.txt"
    printf 'src/a.sh\n' > "$GH_FILES"
    run_wiki touched 7
    assert_eq not-touched-exit 1 "$rc"
    assert_eq not-touched-out "" "$out$err"
    GH_BREAK="$repo/.codeo/config.json" run_wiki touched 7
    assert_eq broken-exit 2 "$rc"
    assert_eq broken-lines-are-codeo 0 "$(grep -vc '^codeo: ' <<< "$err" || true)"
}

diff_prints_no_color_whatever_git_is_configured_to() {
    local repo origin wbare cl esc
    new_repo
    new_wiki
    esc=$(printf '\033')
    global_config "[color]
	ui = always"
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans44"
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki diff "$scratch/ans44/pages.json" "$cl"
    assert_eq stdout-exit 0 "$rc"
    assert_eq stdout-no-escape no "$([[ "$out" == *"$esc"* ]] && echo yes || echo no)"
    assert_eq stdout-has-diff yes "$([[ "$out" == *"+new home"* ]] && echo yes || echo no)"
    rm -rf "$cl"
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki diff "$scratch/ans44/pages.json" "$cl" --out "$scratch/diff44"
    assert_eq out-exit 0 "$rc"
    assert_eq stat-no-escape no "$([[ "$out" == *"$esc"* ]] && echo yes || echo no)"
    assert_eq file-no-escape no "$([[ "$(< "$scratch/diff44")" == *"$esc"* ]] && echo yes || echo no)"
    assert_eq file-has-diff yes "$([[ "$(< "$scratch/diff44")" == *"+new home"* ]] && echo yes || echo no)"
    rm -f "$HOME/.gitconfig"
    rm -rf "$cl"
}

publish_counts_a_push_the_remote_took_although_git_failed() {
    local repo origin wbare cl before shim_dir
    new_repo
    new_wiki
    before=$(wiki_head)
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans45"
    run_wiki diff "$scratch/ans45/pages.json" "$cl"
    # A git whose push reaches the remote and then dies, as `timeout` does to a push that is only waiting to exit.
    shim_dir=$(mktemp -d -p "$scratch")
    printf '#!/usr/bin/env bash\nreal=%s\nfor a in "$@"; do\n    if [[ "$a" == push ]]; then "$real" "$@" || true; exit 124; fi\ndone\nexec "$real" "$@"\n' "$(command -v git)" > "$shim_dir/git"
    chmod +x "$shim_dir/git"
    PATH="$shim_dir:$PATH" run_wiki publish "$cl" --confirmed
    assert_eq exit 0 "$rc"
    assert_eq line "wiki: published 4 page(s) at $(git -C "$wbare" rev-parse --short master)" "$out"
    assert_eq moved yes "$([[ "$(wiki_head)" != "$before" ]] && echo yes || echo no)"
    assert_eq clone-at-the-remote-head "$(wiki_head)" "$(git -C "$cl" rev-parse HEAD)"
    rm -rf "$cl"
}

publish_counts_the_pages_that_changed() {
    local repo origin wbare cl w
    new_repo
    new_wiki
    w=$(mktemp -d -p "$scratch")
    git clone -q "$wbare" "$w/c"
    git -C "$w/c" rm -q Old.md
    printf 'how to install\n' > "$w/c/Install.md"
    printf '[[Home]]\n[[Install]]\n' > "$w/c/_Sidebar.md"
    git -C "$w/c" add -A
    git -C "$w/c" commit -q -m "settle"
    git -C "$w/c" push -q origin master
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans46"
    run_wiki diff "$scratch/ans46/pages.json" "$cl"
    assert_eq diff-exit 0 "$rc"
    run_wiki publish "$cl" --confirmed
    assert_eq exit 0 "$rc"
    assert_eq one-page-changed "wiki: published 1 page(s) at $(git -C "$wbare" rev-parse --short master)" "$out"
    rm -rf "$cl"
}

diff_notes_a_page_of_another_format_beside_a_generated_one() {
    local repo origin wbare cl w
    new_repo
    new_wiki
    w=$(mktemp -d -p "$scratch")
    git clone -q "$wbare" "$w/c"
    printf 'textile home\n' > "$w/c/Home.textile"
    git -C "$w/c" add -A
    git -C "$w/c" commit -q -m "textile"
    git -C "$w/c" push -q origin master
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans47"
    run_wiki diff "$scratch/ans47/pages.json" "$cl"
    assert_eq exit 0 "$rc"
    assert_eq note 1 "$(grep -cxF 'note: Home.textile exists beside Home.md' <<< "$out")"
    assert_eq no-other-note 1 "$(grep -c '^note: ' <<< "$out")"
    assert_eq tree-last "tree: $last_tree" "$(tail -n1 <<< "$out")"
    rm -rf "$cl"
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

# ssh_stub: a GIT_SSH_COMMAND that runs the receiving end of a push to the wiki's scp-like or ssh:// URL against $wbare.
ssh_stub() {
    local f="$scratch/ssh-stub"
    printf '#!/usr/bin/env bash\ncmd=${*: -1}\nPATH="$(git --exec-path):$PATH"\nexec sh -c "${cmd//acme\\/widget.wiki.git/$WIKI_TEST_BARE}"\n' > "$f"
    chmod +x "$f"
    export GIT_SSH_COMMAND="$f" WIKI_TEST_BARE="$wbare"
}

push_url_ok_accepts_the_same_wiki_and_refuses_any_other() {
    local repo origin want u
    new_repo
    want=https://github.com/acme/widget.wiki.git
    for u in https://github.com/acme/widget.wiki.git https://github.com/acme/widget.wiki git@github.com:acme/widget.wiki.git git@github.com:acme/widget.wiki ssh://git@github.com/acme/widget.wiki.git ssh://git@github.com/acme/widget.wiki https://GitHub.com/acme/widget.wiki.git git@GITHUB.COM:acme/widget.wiki.git ssh://git@GitHub.com/acme/widget.wiki.git; do
        run_wiki push-url-ok "$want" "$u"
        assert_eq "accept $u" 0 "$rc"
    done
    for u in https://gitlab.com/acme/widget.wiki.git git@gitlab.com:acme/widget.wiki.git ssh://git@gitlab.com/acme/widget.wiki.git https://github.com/acme/other.wiki.git git@github.com:other/widget.wiki.git git@github.com:acme/widget.git http://github.com/acme/widget.wiki.git ftp://github.com/acme/widget.wiki.git git://github.com/acme/widget.wiki.git git@github.com.evil.example:acme/widget.wiki.git ssh://git@github.com:22/acme/widget.wiki.git https://github.com/acme/widget.wiki.git/ ssh://other@github.com/acme/widget.wiki.git git@github.com:Acme/widget.wiki.git https://github.com/acme/Widget.wiki.git https://github.com.evil.example/acme/widget.wiki.git https://github.com/acme/widget.wiki.git/extra https://evil@github.com/acme/widget.wiki.git "$scratch/evil.git" ''; do
        run_wiki push-url-ok "$want" "$u"
        assert_eq "refuse [$u]" 1 "$rc"
    done
}

diff_and_publish_accept_a_push_url_over_ssh_for_the_same_wiki() {
    local repo origin wbare cl before prefix
    new_repo
    new_wiki
    ssh_stub
    for prefix in git@github.com: ssh://git@github.com/; do
        before=$(wiki_head)
        cl=$(mktemp -d)
        run_wiki clone "$cl"
        new_answer "$scratch/ans-ssh"
        global_config "[url \"$prefix\"]
	pushInsteadOf = https://github.com/"
        GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki diff "$scratch/ans-ssh/pages.json" "$cl"
        assert_eq "$prefix diff-exit" 0 "$rc"
        GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki publish "$cl" --confirmed
        assert_eq "$prefix publish-exit" 0 "$rc"
        assert_eq "$prefix publish-line" "wiki: published 4 page(s) at $(git -C "$wbare" rev-parse --short master)" "$out"
        assert_eq "$prefix moved" yes "$([[ "$(wiki_head)" != "$before" ]] && echo yes || echo no)"
        rm -f "$HOME/.gitconfig"
        rm -rf "$cl"
        # Put the wiki back to its seed for the next form.
        git -C "$wbare" update-ref refs/heads/master "$before"
    done
    unset GIT_SSH_COMMAND WIKI_TEST_BARE
}

diff_and_publish_refuse_a_push_url_for_another_host_or_wiki() {
    local repo origin wbare cl before to
    new_repo
    new_wiki
    before=$(wiki_head)
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans-other"
    for to in git@gitlab.com: ssh://git@gitlab.com/ http://github.com/ git@github.com.evil.example:; do
        global_config "[url \"$to\"]
	pushInsteadOf = https://github.com/"
        GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki diff "$scratch/ans-other/pages.json" "$cl"
        assert_eq "$to diff-exit" 2 "$rc"
        assert_eq "$to diff-line" "codeo: refusing the wiki clone $cl: its push URL is not the wiki's (a pushInsteadOf or a push URL rewrites it)" "$err"
    done
    global_config '[url "git@github.com:other/repo.wiki.git"]
	pushInsteadOf = https://github.com/acme/widget.wiki.git'
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki publish "$cl" --confirmed --tree 0000000000000000000000000000000000000000
    assert_eq other-wiki-exit 2 "$rc"
    assert_eq other-wiki-line "codeo: refusing the wiki clone $cl: its push URL is not the wiki's (a pushInsteadOf or a push URL rewrites it)" "$err"
    assert_eq wiki-head "$before" "$(wiki_head)"
    rm -f "$HOME/.gitconfig"
    rm -rf "$cl"
}

stage_names_the_symlinks_and_whitespace_names_it_leaves_out() {
    local repo origin wbare dir w cl
    new_repo
    ln -s alpha.md "$repo/docs/linked.md"
    ln -s ../README.md "$repo/skills/foo/other.md"
    mkdir -p "$repo/skills/baz"
    ln -s ../foo/SKILL.md "$repo/skills/baz/SKILL.md"
    git -C "$repo" add -A
    git -C "$repo" commit -q -m links
    git -C "$repo" push -q origin main
    new_wiki
    w=$(mktemp -d -p "$scratch")
    git clone -q "$wbare" "$w/c"
    printf 'spaced\n' > "$w/c/Two Words.md"
    ln -s Home.md "$w/c/Link.md"
    git -C "$w/c" add -A
    git -C "$w/c" commit -q -m extra
    git -C "$w/c" push -q origin master
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    dir="$scratch/stage-left-out"
    run_wiki stage "$dir" "$cl"
    assert_eq exit 0 "$rc"
    assert_eq docs-link 1 "$(grep -cxF 'left out: docs/linked.md — is a symbolic link' <<< "$out")"
    assert_eq skill-link 1 "$(grep -cxF 'left out: skills/baz/SKILL.md — is a symbolic link' <<< "$out")"
    assert_eq clone-link 1 "$(grep -cxF 'left out: Link.md — is a symbolic link' <<< "$out")"
    assert_eq clone-space 1 "$(grep -cxF 'left out: Two Words.md — its name has whitespace' <<< "$out")"
    assert_eq not-staged "no" "$([[ -e "$dir/current-Link.md" || -e "$dir/source-docs-linked.md" ]] && echo yes || echo no)"
    rm -rf "$cl"
}

stage_refuses_a_page_list_name_outside_the_ascii_set() {
    local repo origin dir
    new_repo
    dir="$scratch/stage-ascii"
    set_overlay $'Home: start\nDémarrage: how to begin\n_Sidebar: nav'
    run_wiki stage "$dir" --fresh
    assert_eq exit 2 "$rc"
    assert_eq line "codeo: the wiki page list has a page name outside ASCII letters, digits, _, . and -: Démarrage: how to begin" "$err"
    set_overlay $'Home: start\nGetting-started.2_x: how to begin\n_Sidebar: nav'
    run_wiki stage "$dir" --fresh
    assert_eq ascii-exit 0 "$rc"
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

publish_says_the_outcome_is_unknown_when_the_push_and_the_question_both_fail() {
    local repo origin wbare cl before shim_dir
    new_repo
    new_wiki
    before=$(wiki_head)
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans-unknown"
    run_wiki diff "$scratch/ans-unknown/pages.json" "$cl"
    # A push that fails, and a remote that then does not answer ls-remote.
    shim_dir=$(mktemp -d -p "$scratch")
    printf '#!/usr/bin/env bash\nreal=%s\nmarker=%s/pushed\nfor a in "$@"; do\n    if [[ "$a" == push ]]; then : > "$marker"; echo "connection reset" >&2; exit 1; fi\n    if [[ "$a" == ls-remote && -e "$marker" ]]; then echo "no answer" >&2; exit 1; fi\ndone\nexec "$real" "$@"\n' "$(command -v git)" "$shim_dir" > "$shim_dir/git"
    chmod +x "$shim_dir/git"
    PATH="$shim_dir:$PATH" run_wiki publish "$cl" --confirmed
    assert_eq exit 21 "$rc"
    assert_eq out "" "$out"
    assert_eq one-line 1 "$(wc -l <<< "$err" | tr -d ' ')"
    assert_eq line "codeo: the wiki push failed and the wiki could not be asked what it holds, so the outcome is unknown; the wiki may have been updated, so check the wiki on GitHub before running /codeo:wiki again" "$err"
    assert_eq remote-unchanged "$before" "$(wiki_head)"
    # The commit stays, so a wiki that did take it is not committed to twice from a clone at the old head.
    assert_eq commit-kept "docs(wiki): refresh from main at $(git -C "$repo" rev-parse --short origin/main)" "$(git -C "$cl" log -1 --format=%s)"
    rm -rf "$cl"
}

stage_names_a_page_whose_staged_name_is_taken() {
    local repo origin dir
    new_repo
    echo "# One" > "$repo/docs/A B.md"
    echo "# Two" > "$repo/docs/A-B.md"
    mkdir -p "$repo/skills/x y" "$repo/skills/x-y"
    printf -- '---\nname: x y\ndescription: First.\n---\n' > "$repo/skills/x y/SKILL.md"
    printf -- '---\nname: x-y\ndescription: Second.\n---\n' > "$repo/skills/x-y/SKILL.md"
    git -C "$repo" add -A
    git -C "$repo" commit -q -m names
    git -C "$repo" push -q origin main
    dir="$scratch/stage-taken"
    run_wiki stage "$dir" --fresh
    assert_eq exit 0 "$rc"
    assert_eq docs-line 1 "$(grep -cxF 'left out: docs/A-B.md (same staged name as docs/A B.md)' <<< "$out")"
    assert_eq skill-line 1 "$(grep -cxF 'left out: skills/x-y/SKILL.md (same staged name as skills/x y/SKILL.md)' <<< "$out")"
    assert_eq first-kept "# One" "$(< "$dir/source-docs-A-B.md")"
    assert_eq only-the-dossier-besides 3 "$(grep -c '^left out: ' <<< "$out")"
}

diff_and_publish_say_when_the_wiki_setting_is_not_valid() {
    local repo origin wbare cl
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans-bad-setting"
    jq '.wiki = {publish: "yes"}' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    run_wiki diff "$scratch/ans-bad-setting/pages.json" "$cl"
    assert_eq diff-exit 2 "$rc"
    assert_eq diff-line "codeo: wiki.publish must be true or false" "$err"
    run_wiki publish "$cl" --confirmed --tree 0123456789012345678901234567890123456789
    assert_eq publish-exit 2 "$rc"
    assert_eq publish-line "codeo: wiki.publish must be true or false" "$err"
    rm -rf "$cl"
}

clone_runs_no_global_hook() {
    local repo origin wbare cl hooks marker
    new_repo
    new_wiki
    hooks=$(mktemp -d -p "$scratch")
    marker="$scratch/clone-hook-ran"
    rm -f "$marker"
    printf '#!/bin/sh\necho post-checkout >> "%s"\nexit 0\n' "$marker" > "$hooks/post-checkout"
    chmod +x "$hooks/post-checkout"
    global_config "[core]
	hooksPath = $hooks"
    # The hook runs for a plain clone under this config.
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" git clone -q "$wbare" "$scratch/probe-clone"
    assert_eq hook-is-live yes "$([[ -f "$marker" ]] && echo yes || echo no)"
    rm -f "$marker"
    cl=$(mktemp -d)
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" run_wiki clone "$cl"
    assert_eq clone-exit 0 "$rc"
    assert_eq no-hook-ran no "$([[ -e "$marker" ]] && echo yes || echo no)"
    assert_eq no-hooks-path-kept "" "$(git -C "$cl" config --local --get core.hooksPath || true)"
    rm -f "$HOME/.gitconfig"
    rm -rf "$cl" "$scratch/probe-clone"
}

check_leaves_github_image_and_external_link_syntax_alone() {
    local repo origin dir body
    new_repo
    dir="$scratch/chk-media"
    for body in '[[images/logo.png]]' '[[https://example.com/a.png|alt=x]]' '[[logo.PNG]]' '[[Diagram.svg|alt=d]]' '[[files/manual.pdf]]' '[[x|https://example.com/a]]'; do
        pages_doc "$(jq -n -c --arg b "$body" '[{name:"Home",content:$b},{name:"Getting-started",content:"x"},{name:"_Sidebar",content:"[[Home]]"}]')" "$dir"
        printf 'Home: h\nGetting-started: g\n_Sidebar: s\n' > "$dir/pages.md"
        run_wiki check "$dir/pages.json"
        assert_eq "exit $body" 0 "$rc"
        assert_eq "err $body" "" "$err"
    done
    # An unknown plain page is still refused, and so is a control character in an image link.
    pages_doc '[{"name":"Home","content":"[[Nowhere]]"},{"name":"Getting-started","content":"x"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    printf 'Home: h\nGetting-started: g\n_Sidebar: s\n' > "$dir/pages.md"
    run_wiki check "$dir/pages.json"
    assert_eq unknown-exit 14 "$rc"
    assert_eq unknown-line "codeo: wiki pages refused — page Home links to [[Nowhere]], which is not in the answer" "$err"
    pages_doc '[{"name":"Home","content":"[[images/a\u0001.png]]"},{"name":"Getting-started","content":"x"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    printf 'Home: h\nGetting-started: g\n_Sidebar: s\n' > "$dir/pages.md"
    run_wiki check "$dir/pages.json"
    assert_eq control-exit 14 "$rc"
    assert_eq control-line "codeo: wiki pages refused — page Home has a link containing a control character" "$err"
    # A text file name is not a media link: a page named like one is still read as a page name.
    pages_doc '[{"name":"Home","content":"[[notes.txt]]"},{"name":"Getting-started","content":"x"},{"name":"_Sidebar","content":"[[Home]]"}]' "$dir"
    printf 'Home: h\nGetting-started: g\n_Sidebar: s\n' > "$dir/pages.md"
    run_wiki check "$dir/pages.json"
    assert_eq text-exit 14 "$rc"
}

clone_status_and_doctor_read_a_missing_credential_as_a_missing_wiki() {
    local repo origin cl shim_dir text
    new_repo
    cl=$(mktemp -d)
    jq '.wiki = {publish: true}' "$repo/.codeo/config.json" > "$scratch/c" && cp "$scratch/c" "$repo/.codeo/config.json"
    for text in "fatal: could not read Username for 'https://github.com': terminal prompts disabled" "remote: Invalid username or password."$'\n'"fatal: Authentication failed for 'https://github.com/acme/widget.wiki.git/'" "fatal: unable to access 'https://github.com/acme/widget.wiki.git/': The requested URL returned error: 401"; do
        git_shim ls-remote "$text" 128
        PATH="$shim_dir:$PATH" run_wiki clone "$cl"
        assert_eq "exit $text" 20 "$rc"
        assert_eq "line $text" "codeo: the wiki has no repository yet — save a first page in GitHub's wiki editor (https://github.com/acme/widget/wiki), then run /codeo:wiki again; if the wiki already has pages, git has no https credentials for it: run gh auth setup-git" "$err"
        assert_eq "out $text" "" "$out"
        PATH="$shim_dir:$PATH" run_wiki status
        assert_eq "status-exit $text" 0 "$rc"
        assert_eq "status $text" $'publish=true\nremote=missing\nreason=credentials' "$out"
    done
    # A name like 401 inside another word is not an authorization failure.
    git_shim ls-remote "fatal: unable to access 'https://github.com/acme/widget.wiki.git/': Could not resolve host: x401.example" 128
    PATH="$shim_dir:$PATH" run_wiki clone "$cl"
    assert_eq other-exit 1 "$rc"
    rm -rf "$cl"
}

diff_shows_accented_page_names_as_they_are() {
    local repo origin wbare cl w
    new_repo
    new_wiki
    w=$(mktemp -d -p "$scratch")
    git clone -q "$wbare" "$w/c"
    printf 'accent\n' > "$w/c/Café.md"
    git -C "$w/c" add -A
    git -C "$w/c" commit -q -m accent
    git -C "$w/c" push -q origin master
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans-q"
    run_wiki diff "$scratch/ans-q/pages.json" "$cl"
    assert_eq exit 0 "$rc"
    assert_eq stat-and-diff-name-it yes "$([[ "$out" == *" Café.md "* && "$out" == *"--- a/Café.md"* && "$out" != *'\303'* ]] && echo yes || echo no)"
    rm -rf "$cl"
}

diff_names_a_failed_intent_to_add() {
    local repo origin wbare cl shim_dir
    new_repo
    new_wiki
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    new_answer "$scratch/ans-n"
    git_shim "add -N" "fatal: unable to write new index file" 128
    PATH="$shim_dir:$PATH" run_wiki diff "$scratch/ans-n/pages.json" "$cl"
    assert_eq exit 1 "$rc"
    assert_eq line "codeo: cannot list the new pages of the wiki clone $cl — fatal: unable to write new index file" "$err"
    assert_eq out "" "$out"
    rm -rf "$cl"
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

usage_lists_every_verb() {
    local repo origin v
    new_repo
    run_wiki
    assert_eq exit 2 "$rc"
    for v in settings status stage manifest generate check touched clone diff publish fingerprint fingerprint-check push-url-ok clean; do
        assert_eq "usage names $v" yes "$([[ "$err" == *" $v "* || "$err" == *"| $v"* || "$err" == *"usage: wiki.sh $v"* ]] && echo yes || echo no)"
    done
    assert_eq push-url-ok-form yes "$([[ "$err" == *"push-url-ok <fetch-url> <push-url>"* ]] && echo yes || echo no)"
}

no_hook_runs_on_any_git_call_for_the_wiki_clone() {
    local repo origin wbare cl hooks marker h probe before
    new_repo
    new_wiki
    hooks=$(mktemp -d -p "$scratch")
    marker="$scratch/any-hook-ran"
    rm -f "$marker"
    # Each hook records its name unless it runs inside the bare wiki repository (the receiving side of a push).
    for h in post-index-change reference-transaction post-commit pre-commit commit-msg pre-push post-checkout post-merge; do
        printf '#!/bin/sh\ncase "$(pwd)" in "%s"*) ;; *) echo %s >> "%s" ;; esac\nexit 0\n' "$wbare" "$h" "$marker" > "$hooks/$h"
        chmod +x "$hooks/$h"
    done
    global_config "[core]
	hooksPath = $hooks"
    # The hooks are live for a plain clone, add and commit under this config.
    probe=$(mktemp -d -p "$scratch")
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" git clone -q "$wbare" "$probe/c"
    echo x > "$probe/c/x.md"
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" git -C "$probe/c" add -A
    GIT_CONFIG_GLOBAL="$HOME/.gitconfig" git -C "$probe/c" commit -q -m probe
    assert_eq hooks-are-live yes "$([[ -s "$marker" ]] && echo yes || echo no)"
    rm -f "$marker"
    export GIT_CONFIG_GLOBAL="$HOME/.gitconfig"
    before=$(wiki_head)
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    assert_eq clone-exit 0 "$rc"
    new_answer "$scratch/ans-h1"
    run_wiki diff "$scratch/ans-h1/pages.json" "$cl"
    assert_eq diff-exit 0 "$rc"
    run_wiki publish "$cl" --confirmed
    assert_eq publish-exit 0 "$rc"
    assert_eq moved yes "$([[ "$(wiki_head)" != "$before" ]] && echo yes || echo no)"
    # A refused push and the undo of the commit.
    printf '#!/bin/sh\nexit 1\n' > "$hooks/pre-receive"
    chmod +x "$hooks/pre-receive"
    rm -rf "$cl"
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    pages_doc '[{"name":"Home","content":"second home\n"},{"name":"Install","content":"how to install\n"},{"name":"_Sidebar","content":"[[Home]]\n"}]' "$scratch/ans-h2"
    run_wiki diff "$scratch/ans-h2/pages.json" "$cl"
    assert_eq diff2-exit 0 "$rc"
    run_wiki publish "$cl" --confirmed
    assert_eq refused-exit 21 "$rc"
    unset GIT_CONFIG_GLOBAL
    export GIT_CONFIG_GLOBAL=/dev/null
    assert_eq no-hook-ran "" "$(cat "$marker" 2> /dev/null || true)"
    rm -f "$HOME/.gitconfig"
    rm -rf "$cl"
}

fingerprint_with_thousands_of_ignored_files_is_fast_and_blind_to_them() {
    local repo origin dir i start
    new_repo
    cp -R "$plugin_root/scripts" "$plugin_root/lib" "$repo/"
    printf '*.log\n' > "$repo/.gitignore"
    git -C "$repo" add scripts lib .gitignore
    git -C "$repo" commit -q -m "the plugin is the project"
    for ((i = 0; i < 2000; i++)); do echo "$i" > "$repo/ignored-$i.log"; done
    dir=$(mktemp -d)
    wiki_script=$repo/scripts/wiki.sh run_wiki stage "$dir" --fresh
    start=$SECONDS
    wiki_script=$repo/scripts/wiki.sh run_wiki fingerprint "$scratch/fp-big" "$dir"
    assert_eq fingerprint-exit 0 "$rc"
    assert_eq fast yes "$( ((SECONDS - start <= 15)) && echo yes || echo no)"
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

clone_diff_and_publish_run_no_global_fsmonitor() {
    local repo origin wbare cl marker mon
    new_repo
    new_wiki
    marker="$scratch/fsmonitor-ran"
    mon="$scratch/fsmonitor.sh"
    : > "$marker"
    printf '#!/bin/sh\necho ran >> "%s"\nprintf "\\0"\n' "$marker" > "$mon"
    chmod +x "$mon"
    global_config "[core]
	fsmonitor = $mon"
    export GIT_CONFIG_GLOBAL="$HOME/.gitconfig"
    cl=$(mktemp -d)
    run_wiki clone "$cl"
    assert_eq clone-exit 0 "$rc"
    new_answer "$scratch/ans-fs"
    run_wiki diff "$scratch/ans-fs/pages.json" "$cl"
    assert_eq diff-exit 0 "$rc"
    run_wiki publish "$cl" --confirmed
    assert_eq publish-exit 0 "$rc"
    export GIT_CONFIG_GLOBAL=/dev/null
    assert_eq marker-empty "" "$(cat "$marker")"
    rm -f "$HOME/.gitconfig"
    rm -rf "$cl"
}

fingerprint_bounds_the_walk_of_ignored_ignore_files() {
    local repo origin dir i start
    new_repo
    dir=$(mktemp -d)
    # A self-ignoring virtual environment: 5000 files, none of them one git or Claude Code acts on by name.
    mkdir -p "$repo/.venv/lib"
    printf '*\n' > "$repo/.venv/.gitignore"
    # The fingerprint reads names and stat data of ignored paths, not their contents, so empty files do.
    touch "$repo"/.venv/lib/f{0..4999}.py
    # A build tree with 300 ignored .gitignore files.
    mkdir -p "$repo"/build/d{0..299}
    for ((i = 0; i < 300; i++)); do printf '*\n' > "$repo/build/d$i/.gitignore"; done
    touch "$repo"/build/d{0..299}/o{0..9}.txt
    run_wiki stage "$dir" --fresh
    start=$SECONDS
    run_wiki fingerprint "$scratch/fp-v" "$dir"
    assert_eq fingerprint-exit 0 "$rc"
    assert_eq fast yes "$( ((SECONDS - start <= 8)) && echo yes || echo no)"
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

check_reads_links_in_list_continuations_and_paragraph_lines() {
    local repo origin dir body
    new_repo
    dir="$scratch/chk-list"
    for body in '- item\n    more [[Nope]]' '- a\n    - b [[Nope]]' '- item\n\n    second para [[Nope]]' '1. item\n\n    para [[Nope]]' 'para\n    [[Nope]] continues'; do
        pages_doc "[{\"name\":\"Home\",\"content\":\"$body\"},{\"name\":\"Install\",\"content\":\"i\"},{\"name\":\"_Sidebar\",\"content\":\"[[Home]]\"}]" "$dir"
        run_wiki check "$dir/pages.json"
        assert_eq "exit $body" 14 "$rc"
    done
    # An indented block after a blank line, outside a list, is code; so is a second one after a list ended.
    for body in 'text\n\n    [[Nope]]\n    [[Nope2]]\n\nend' '- item\nplain\n\n    [[Nope]]'; do
        pages_doc "[{\"name\":\"Home\",\"content\":\"$body\"},{\"name\":\"Install\",\"content\":\"i\"},{\"name\":\"_Sidebar\",\"content\":\"[[Home]]\"}]" "$dir"
        run_wiki check "$dir/pages.json"
        assert_eq "code exit $body" 0 "$rc"
    done
}

new_repo_copies_a_template_and_repoints_origin() {
    local repo origin first_repo first_origin first_head
    new_repo
    first_repo=$repo
    first_origin=$origin
    first_head=$(git -C "$first_origin" rev-parse main)
    new_repo
    assert_eq repos-differ no "$([[ $repo == "$first_repo" ]] && echo yes || echo no)"
    assert_eq origins-differ no "$([[ $origin == "$first_origin" ]] && echo yes || echo no)"
    assert_eq origin-url "$origin" "$(git -C "$repo" remote get-url origin)"
    echo second > "$repo/second.md"
    git -C "$repo" add second.md
    git -C "$repo" commit -q -m second
    git -C "$repo" push -q origin main
    assert_eq pushed "$(git -C "$repo" rev-parse main)" "$(git -C "$origin" rev-parse main)"
    assert_eq first-origin-untouched "$first_head" "$(git -C "$first_origin" rev-parse main)"
}

for c in new_repo_copies_a_template_and_repoints_origin settings_publish_defaults_to_false settings_publish_true settings_refuses_a_publish_that_is_not_a_boolean stage_writes_the_sources_and_the_page_list stage_uses_the_overlay_page_list stage_reads_origin_not_the_working_tree stage_copies_the_wiki_clone_pages stage_usage_errors generate_runs_the_review_and_writes_pages_json generate_passes_review_exits_through generate_refuses_a_directory_that_was_not_staged check_accepts_the_stub_pages_with_a_sidebar check_refuses check_accepts_a_link_whose_label_or_page_side_names_a_page stale_pages_json_does_not_survive check_ignores_guidance_lines_when_listing_pages check_refuses_invalid_utf8_and_other_documents touched_when_a_docs_page_is_in_the_list touched_ignores_plans_dossiers_and_other_paths touched_reports_an_unreadable_list clone_checks_out_the_wiki clone_of_a_missing_wiki_says_so clone_names_any_other_ls_remote_failure declining_leaves_the_wiki_untouched diff_mirrors_the_answer_into_the_clone diff_with_nothing_changed_exits_three diff_refuses_what_check_refuses_before_writing publish_commits_and_pushes_when_confirmed publish_without_confirmed_pushes_nothing publish_reports_a_refused_push publish_never_invents_an_identity clean_refuses_anything_but_a_temp_directory publish_retries_a_commit_the_push_refused diff_and_publish_refuse_a_clone_of_another_repository touched_with_the_project_root_as_docs_counts_only_markdown_pages status_prints_publish_and_remote_and_exits_zero status_reads_a_bad_publish_as_false_and_exits_zero status_makes_no_network_call_when_publish_is_false status_reads_a_timeout_or_a_missing_git_as_unknown manifest_after_a_fresh_stage_lists_no_current_page manifest_lists_current_pages_and_never_pages_json generate_prints_the_manifest_once check_refuses_an_answer_lacking_a_listed_page stage_refuses_a_page_list_over_eight_names touched_leaves_out_the_configured_plans_directory diff_and_publish_refuse_a_tampered_clone diff_reports_an_unreadable_clone_as_a_failure_not_as_no_change stage_skips_a_nested_skill_file stage_reads_a_folded_description check_names_a_missing_iconv clean_names_what_it_accepts diff_and_publish_refuse_a_clone_that_was_planted_in diff_and_publish_refuse_a_wiki_that_moved_since_the_clone diff_and_publish_name_an_unreachable_remote generate_cannot_plant_what_the_fresh_clone_would_push publish_restores_the_clone_when_the_push_fails_so_a_retry_starts_clean stage_names_a_failed_archive publish_names_a_failed_add diff_keeps_its_index_in_a_private_directory diff_removes_its_index_when_git_fails diff_removes_its_index_when_interrupted stage_counts_the_sidebar_toward_the_cap touched_with_an_empty_plans_directory_still_offers check_refuses_control_characters_in_page_content diff_and_publish_refuse_a_clone_on_another_branch publish_pushes_to_the_branch_the_remote_head_names diff_and_publish_refuse_changes_beyond_top_level_pages diff_shows_text_whatever_the_clone_attributes_say diff_and_publish_accept_page_names_with_spaces_and_accents diff_and_publish_refuse_a_planted_rename diff_names_a_refused_path_without_control_characters diff_and_publish_refuse_a_planted_replace_ref_and_what_hides_one clone_keeps_the_engineers_template_hooks_out diff_writes_the_whole_diff_to_a_file_with_out diff_with_nothing_changed_writes_no_out_file stage_refuses_a_page_list_without_home check_does_not_read_links_inside_code check_refuses_bidirectional_controls touched_refuses_when_the_docs_setting_cannot_be_read publish_names_git_own_commit_failure diff_and_publish_accept_the_clone_products_of_other_setups diff_and_publish_refuse_a_worktree_config check_accepts_joiners_and_handles_fences_as_documented fingerprint_is_stable_when_nothing_changes fingerprint_takes_the_plugin_root_from_the_script_not_the_environment fingerprint_watches_untracked_contents_and_the_state_directory check_accepts_the_links_github_resolves fingerprint_check_names_what_agy_changed fingerprint_check_needs_its_file_and_the_stage publish_refuses_pages_other_than_the_diff_showed publish_runs_no_global_hook diff_and_publish_refuse_a_rewritten_push_url clone_names_its_remote_origin_whatever_git_is_configured_to stage_keeps_docs_with_accents_and_spaces touched_exits_two_when_the_config_cannot_be_read_and_one_when_not_touched diff_prints_no_color_whatever_git_is_configured_to publish_counts_a_push_the_remote_took_although_git_failed publish_counts_the_pages_that_changed diff_notes_a_page_of_another_format_beside_a_generated_one fingerprint_ignores_the_refs_git_updates_by_itself fingerprint_prints_its_lines_and_check_takes_them_as_text fingerprint_fails_when_git_cannot_read_the_project fingerprint_follows_worktrees_includes_and_the_system_config push_url_ok_accepts_the_same_wiki_and_refuses_any_other diff_and_publish_accept_a_push_url_over_ssh_for_the_same_wiki diff_and_publish_refuse_a_push_url_for_another_host_or_wiki stage_names_the_symlinks_and_whitespace_names_it_leaves_out stage_refuses_a_page_list_name_outside_the_ascii_set fingerprint_ends_with_a_digest_of_its_other_lines fingerprint_check_refuses_a_baseline_it_cannot_read fingerprint_leaves_out_the_one_permission_prompt_file publish_says_the_outcome_is_unknown_when_the_push_and_the_question_both_fail stage_names_a_page_whose_staged_name_is_taken diff_and_publish_say_when_the_wiki_setting_is_not_valid clone_runs_no_global_hook check_leaves_github_image_and_external_link_syntax_alone clone_status_and_doctor_read_a_missing_credential_as_a_missing_wiki diff_shows_accented_page_names_as_they_are diff_names_a_failed_intent_to_add fingerprint_watches_symlinks_under_the_state_directory fingerprint_leaves_ignored_files_out_when_the_plugin_root_is_the_project usage_lists_every_verb no_hook_runs_on_any_git_call_for_the_wiki_clone fingerprint_with_thousands_of_ignored_files_is_fast_and_blind_to_them fingerprint_notices_an_index_flag_set_after_the_baseline clone_diff_and_publish_run_no_global_fsmonitor fingerprint_bounds_the_walk_of_ignored_ignore_files check_reads_links_in_list_continuations_and_paragraph_lines; do
    case_desc=$c
    "$c"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
