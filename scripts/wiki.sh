#!/usr/bin/env bash
# The mechanics of the generated user wiki (docs/wiki.md): what to read, what agy answers and
# whether the answer may be written. The skill decides when; this script never pushes.
#
#   wiki.sh settings                print publish=<true|false>, docs=<docs dir> and remote=<the wiki's clone URL>
#   wiki.sh stage <dir> [<clone>] [--fresh]
#                                   write the generation input into <dir>, read from origin/<base> and never
#                                   the working tree: source-readme.md, source-docs-<name>.md (the docs
#                                   dir's top-level pages), source-skill-<name>.md (a skill's name and
#                                   description) and pages.md (the page list). With <clone>, an existing wiki
#                                   clone, each of its pages is copied to current-<Page>.md; --fresh copies
#                                   none. A file the review input guard refuses is printed as
#                                   "left out: <path> — <reason>" and not written. Writes under <dir> only.
#   wiki.sh generate <dir>          one agy call (review.sh run wiki) over the files stage wrote; the manifest
#                                   goes to stderr and the answer to <dir>/pages.json. review.sh's exit codes
#                                   10-15 and its "codeo: agy not run:" line pass through unchanged.
#   wiki.sh check <pages.json>      exit 0 silent when the pages document may be written; otherwise exit 14 and
#                                   one line "codeo: wiki pages refused — <first problem>". Reads the allowed
#                                   names from pages.md beside the document.
#
# Exit codes: 0 done; 2 a usage error or a setting that is not valid; 14 check refused the pages;
# 10-15 as review.sh; 1 any other failure.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"

usage() {
    echo "usage: wiki.sh settings | stage <dir> [<clone>] [--fresh] | generate <dir> | check <pages.json>" >&2
    exit 2
}

review=$CODEO_PLUGIN_ROOT/scripts/review.sh
max_pages=8
max_bytes=200000

settings() {
    local publish owner name docs
    # jq's // treats false as absent, so read the key's own text.
    publish=$(codeo_cfg '(.wiki // {}) | if type != "object" then "bad" elif .publish == null then "false" elif (.publish | type) == "boolean" then (.publish | tostring) else "bad" end' || true)
    [[ "$publish" == true || "$publish" == false ]] || {
        echo "codeo: wiki.publish must be true or false" >&2
        exit 2
    }
    owner=$(codeo_cfg_required .repo.owner)
    name=$(codeo_cfg_required .repo.name)
    docs=$(codeo_docs_dir)
    printf 'publish=%s\ndocs=%s\nremote=https://github.com/%s/%s.wiki.git\n' "$publish" "$docs" "$owner" "$name"
}

# left_out <path-in-repo> <reason-text from review.sh refuses>
left_out() {
    local why
    case "$2" in
        *header*) why="carries a dossier header" ;;
        *.codeo*) why="is inside a .codeo directory" ;;
        *name*) why="is named like a workflow dossier file" ;;
        *) why="$2" ;;
    esac
    printf 'left out: %s — %s\n' "$1" "$why"
}

# stage_file <tree-file> <repo-path> <dest>: copy the file to <dest> unless the review input guard refuses it.
stage_file() {
    local reason rc=0
    reason=$(bash "$review" refuses "$1") || rc=$?
    case "$rc" in
        0) left_out "$2" "$reason" ;;
        1) cp -- "$1" "$3" ;;
        *) codeo_die "cannot check $2 against the review input guard" ;;
    esac
}

# skill_facts <SKILL.md>: the front matter's name and description, as two lines.
skill_facts() {
    awk '
        NR == 1 && $0 != "---" { exit }
        NR > 1 && $0 == "---" { exit }
        /^name:/ { sub(/^name:[ \t]*/, ""); name = $0 }
        /^description:/ { sub(/^description:[ \t]*/, ""); desc = $0 }
        END { print "name: " name; print "description: " desc }
    ' "$1"
}

page_header='Produce exactly the pages listed below and no others, at most 8 in all. Name each page exactly as listed, without .md. Link between pages as [[Page]], and link every other page from _Sidebar.'

# page_list: the project's page list, the overlay's or the default.
page_list() {
    local rc=0 body
    body=$(bash "$CODEO_PLUGIN_ROOT/scripts/overlay.sh" wiki pages) || rc=$?
    case "$rc" in
        0) printf '%s\n' "$body" ;;
        3) cat "$CODEO_PLUGIN_ROOT/lib/wiki/default-pages.txt" ;;
        *) codeo_die "cannot read the wiki page list from the overlay" ;;
    esac
}

stage() {
    local dir='' clone='' fresh=0 arg
    for arg in "$@"; do
        case "$arg" in
            --fresh) fresh=1 ;;
            *) if [[ -z "$dir" ]]; then dir=$arg; elif [[ -z "$clone" ]]; then clone=$arg; else usage; fi ;;
        esac
    done
    [[ -n "$dir" ]] || usage
    [[ -z "$clone" || -d "$clone" ]] || {
        echo "codeo: wiki clone not found: $clone" >&2
        exit 2
    }
    local base docs ref mode type rest path name
    base=$(codeo_base_branch)
    docs=$(codeo_docs_dir)
    docs=${docs%/}
    docs=${docs#./}
    [[ -n "$docs" ]] || docs=.
    ref=origin/$base
    git -C "$CODEO_PROJECT_ROOT" fetch -q origin "$base" || codeo_die "cannot fetch origin $base"

    local -a want=()
    if git -C "$CODEO_PROJECT_ROOT" cat-file -e "$ref:README.md" 2> /dev/null; then
        want+=(README.md)
    fi
    local -a docs_args=("$docs/")
    [[ "$docs" != . ]] || docs_args=()
    while IFS=$' \t' read -r mode type rest; do
        [[ "$type" == blob && "$mode" != 120000 ]] || continue
        path=${rest#*$'\t'}
        [[ "$path" == *.md ]] || continue
        [[ "$docs" != . || "$path" != README.md ]] || continue
        want+=("$path")
    done < <(git -C "$CODEO_PROJECT_ROOT" ls-tree "$ref" ${docs_args[@]+"${docs_args[@]}"})
    while IFS=$' \t' read -r mode type rest; do
        [[ "$type" == blob && "$mode" != 120000 ]] || continue
        path=${rest#*$'\t'}
        [[ "$path" == skills/*/SKILL.md ]] || continue
        want+=("$path")
    done < <(git -C "$CODEO_PROJECT_ROOT" ls-tree -r "$ref" -- skills)

    tree=$(mktemp -d)
    trap '[[ -z "${tree:-}" ]] || rm -rf -- "$tree"' EXIT
    if [[ ${#want[@]} -gt 0 ]]; then
        git -C "$CODEO_PROJECT_ROOT" archive --format=tar "$ref" -- "${want[@]}" | tar -x -f - -C "$tree"
    fi

    mkdir -p "$dir"
    rm -f -- "$dir"/source-*.md "$dir"/current-*.md "$dir"/pages.md "$dir"/pages.json
    local f
    for path in "${want[@]}"; do
        f=$tree/$path
        [[ -f "$f" && ! -L "$f" ]] || continue
        case "$path" in
            README.md) stage_file "$f" "$path" "$dir/source-readme.md" ;;
            skills/*/SKILL.md)
                name=${path#skills/}
                name=${name%/SKILL.md}
                skill_facts "$f" > "$tree/skill-facts.md"
                # The guard sees the original file; the facts file is derived from it.
                stage_file "$f" "$path" "$tree/skill-guard.md"
                [[ ! -f "$tree/skill-guard.md" ]] || cp -- "$tree/skill-facts.md" "$dir/source-skill-${name//[[:space:]]/-}.md"
                rm -f -- "$tree/skill-guard.md"
                ;;
            *)
                name=$(basename -- "$path" .md)
                stage_file "$f" "$path" "$dir/source-docs-${name//[[:space:]]/-}.md"
                ;;
        esac
    done

    {
        printf '%s\n\n' "$page_header"
        page_list
    } > "$dir/pages.md"

    if [[ -n "$clone" && $fresh -eq 0 ]]; then
        for f in "$clone"/*.md; do
            [[ -f "$f" && ! -L "$f" ]] || continue
            name=$(basename -- "$f" .md)
            [[ "$name" != *[[:space:]]* ]] || continue
            stage_file "$f" "$name.md" "$dir/current-$name.md"
        done
    fi
}

generate() {
    [[ $# -eq 1 ]] || usage
    local dir=$1 f rc=0
    rm -f -- "$dir/pages.json" "$dir/pages.json.new"
    local -a files=()
    for f in "$dir"/source-*.md "$dir"/current-*.md "$dir"/pages.md; do
        [[ -f "$f" ]] && files+=("$f")
    done
    [[ -f "$dir/pages.md" && ${#files[@]} -ge 2 ]] || codeo_die "nothing staged in $dir (run wiki.sh stage first)"
    bash "$review" manifest wiki "${files[@]}" >&2 || exit $?
    bash "$review" run wiki "${files[@]}" > "$dir/pages.json.new" || rc=$?
    if [[ $rc -ne 0 ]]; then
        rm -f -- "$dir/pages.json.new"
        exit "$rc"
    fi
    mv -- "$dir/pages.json.new" "$dir/pages.json"
}

refused() {
    echo "codeo: wiki pages refused — $1" >&2
    exit 14
}

check() {
    [[ $# -eq 1 ]] || usage
    local doc=$1 list problem allowed
    [[ -f "$doc" && -r "$doc" ]] || {
        echo "codeo: not a readable file: $doc" >&2
        exit 2
    }
    list=$(dirname -- "$doc")/pages.md
    [[ -f "$list" ]] || codeo_die "no pages.md beside $doc"
    iconv -f UTF-8 -t UTF-8 < "$doc" > /dev/null 2>&1 || refused "the document is not valid UTF-8"
    allowed=$(sed -nE 's/^[-*]?[[:space:]]*([A-Za-z0-9_.-]+):[[:space:]].*$/\1/p' "$list" | jq -R . | jq -s -c '. + ["_Sidebar"] | unique')
    problem=$(jq -r --argjson allowed "$allowed" --argjson max "$max_pages" --argjson maxbytes "$max_bytes" '
        def refuse_name: (.name | test("[/\\\\]|\\.\\.|^\\.|\\s"));
        def safe: gsub("\\p{Cc}"; "?");
        def links: [.content | scan("\\[\\[([^\\]]*)\\]\\]")[0]];
        if (type == "object" and (.pages | type) == "array"
            and all(.pages[]; type == "object" and (.name | type) == "string" and (.content | type) == "string")) | not
        then "the document is not JSON in the pages shape"
        else
            (.pages | map(.name)) as $names
            | [ (if (.pages | length) > $max then "the answer has \(.pages | length) pages, more than \($max)" else empty end),
                (.pages[] | select(.name | test("\\p{Cc}")) | "a page name contains a control character"),
                (.pages[] | select(.content | contains("\u0000")) | "page \(.name | safe) contains a NUL byte"),
                (.pages[] | select(links | any(.[]; test("\\p{Cc}"))) | "page \(.name | safe) has a link containing a control character"),
                (.pages[] | select(.name == "") | "a page has an empty name"),
                ($names | group_by(.)[] | select(length > 1) | "page name \(.[0] | safe) appears twice"),
                (.pages[] | select(refuse_name) | "page name \(.name | safe) is not allowed"),
                (.pages[] | select((.name as $n | $allowed | index($n)) == null) | "page \(.name | safe) is not in the page list"),
                (.pages[] | select(.content | test("^\\s*$")) | "page \(.name | safe) is empty"),
                (.pages[] | select(.content | utf8bytelength > $maxbytes) | "page \(.name | safe) is over \($maxbytes) bytes"),
                (.pages[] | select(.content | contains("\ufffd")) | "page \(.name | safe) is not valid UTF-8"),
                (.pages[] | .name as $n | [links[] | split("|") | select(any(.[]; . as $l | $names | index($l) != null) | not) | .[0]] | select(length > 0) | "page \($n | safe) links to [[\(.[0])]], which is not in the answer"),
                (if ($names | index("Home")) == null then "the answer has no Home page" else empty end),
                (if ($names | index("_Sidebar")) == null then "the answer has no _Sidebar page" else empty end)
              ] | first // empty
        end' "$doc" 2> /dev/null) || problem="the document is not JSON in the pages shape"
    [[ -z "$problem" ]] || refused "$problem"
}

case "${1:-}" in
    settings)
        [[ $# -eq 1 ]] || usage
        settings
        ;;
    stage)
        shift
        stage "$@"
        ;;
    generate)
        shift
        generate "$@"
        ;;
    check)
        shift
        check "$@"
        ;;
    *)
        usage
        ;;
esac
