#!/usr/bin/env bash
# The mechanics of the generated user wiki (docs/wiki.md): what to read, what agy answers and
# whether the answer may be written. The skill decides when; this script never pushes.
#
#   wiki.sh status                  print publish=<true|false> and remote=<reachable|missing|unknown>; always exits 0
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
#                                   names from pages.md beside the document, above any "## Guidance" heading.
#   wiki.sh touched <N>             exit 0 and print "touched" when pull request <N> changes a file under the docs
#                                   dir other than <docs>/plans/; exit 1 and print nothing when it does not; exit 2
#                                   and one "codeo:" line when the file list cannot be read.
#   wiki.sh clone <dir>             clone the wiki (remote= of settings) into <dir>, which must not exist or be
#                                   empty. A wiki with no repository yet exits 20 with one line saying so.
#   wiki.sh diff <pages.json> <clone>
#                                   run check, then make the clone's top-level *.md files the answer's pages (a
#                                   page not in the answer is deleted) and print the stat and the full diff, new
#                                   files included. Exit 0 when something changed, else 1 and "wiki: no change".
#                                   Writes nothing outside the clone and nothing under its .git but the index.
#   wiki.sh publish <clone> --confirmed
#                                   commit the clone's changes as "docs(wiki): refresh from <base> at <short sha>"
#                                   with the identity git already has, push HEAD, print "wiki: published <n>
#                                   page(s) at <sha>". Without --confirmed: exit 2, nothing done. Nothing to
#                                   commit: exit 1 and "wiki: no change". A refused push exits 21.
#   wiki.sh clean <dir>             remove a clone or stage directory made by mktemp -d directly under the
#                                   temp directory; refuses anything else (exit 2).
#
# Exit codes: 0 done; 2 a usage error or a setting that is not valid; 14 check refused the pages; 20 the wiki has
# no repository yet; 21 the wiki push was refused; 10-15 as review.sh; 1 any other failure. A "no" to a
# publication is the absence of the publish call: nothing here pushes but publish --confirmed.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"

usage() {
    echo "usage: wiki.sh settings | status | stage <dir> [<clone>] [--fresh] | generate <dir> | check <pages.json> | touched <N> | clone <dir> | diff <pages.json> <clone> | publish <clone> --confirmed | clean <dir>" >&2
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
    allowed=$(sed -nE '/^## Guidance/q; s/^[-*]?[[:space:]]*([A-Za-z0-9_.-]+):[[:space:]].*$/\1/p' "$list" | jq -R . | jq -s -c '. + ["_Sidebar"] | unique')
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

# touched <N>
touched() {
    [[ $# -eq 1 && "$1" =~ ^[0-9]+$ ]] || usage
    local files docs f
    files=$(bash "$CODEO_PLUGIN_ROOT/scripts/github.sh" pr files "$1" 2> /dev/null) || {
        echo "codeo: cannot read the files of pull request $1" >&2
        exit 2
    }
    docs=$(codeo_docs_dir)
    docs=${docs%/}
    docs=${docs#./}
    while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        if [[ -z "$docs" || "$docs" == . ]]; then
            # The project root as docs dir: only Markdown pages, and not plans, dossiers or workflows.
            [[ "$f" == *.md && "$f" != plans/* && "$f" != .codeo/* && "$f" != .github/* ]] || continue
        else
            [[ "$f" == "$docs"/* && "$f" != "$docs"/plans/* ]] || continue
        fi
        echo touched
        return 0
    done <<< "$files"
    return 1
}

# net_git <git args>: git with no credential prompt and a time limit (net_limit seconds, default 60).
net_git() {
    if command -v timeout > /dev/null 2>&1; then
        GIT_TERMINAL_PROMPT=0 timeout "${net_limit:-60}" git "$@"
    else
        GIT_TERMINAL_PROMPT=0 git "$@"
    fi
}

# first_line <stderr text> <exit code>: git's first line, or "timed out" when timeout cut it off.
first_line() {
    local l
    l=$(sed -n '/[^[:space:]]/{p;q;}' <<< "$1")
    if [[ -n "$l" ]]; then echo "$l"; elif [[ "${2:-}" == 124 ]]; then echo "timed out"; else echo "no detail from git"; fi
}

clone() {
    [[ $# -eq 1 && -n "$1" ]] || usage
    local dir=$1 owner name url errs rc
    if [[ -e "$dir" ]]; then
        [[ -d "$dir" && ! -L "$dir" && -z "$(ls -A -- "$dir")" ]] || {
            echo "codeo: $dir exists and is not an empty directory" >&2
            exit 2
        }
    fi
    owner=$(codeo_cfg_required .repo.owner)
    name=$(codeo_cfg_required .repo.name)
    url=https://github.com/$owner/$name.wiki.git
    net_git ls-remote -q -- "$url" HEAD > /dev/null 2>&1 || {
        printf "codeo: the wiki has no repository yet — save a first page in GitHub's wiki editor (https://github.com/%s/%s/wiki), then run /codeo:wiki again\n" "$owner" "$name" >&2
        exit 20
    }
    rc=0
    errs=$(net_git clone -q -- "$url" "$dir" 2>&1 > /dev/null) || rc=$?
    [[ $rc -eq 0 ]] || {
        echo "codeo: cannot clone the wiki — $(first_line "$errs" "$rc")" >&2
        exit 1
    }
}

# clone_dir <path>: succeeds for a git work tree that is not the project itself.
require_clone() {
    local real root want have
    [[ -d "$1/.git" && ! -L "$1" ]] || {
        echo "codeo: not a wiki clone: $1" >&2
        exit 2
    }
    want=$(settings | sed -n 's/^remote=//p')
    have=$(git -C "$1" config --get remote.origin.url 2> /dev/null || true)
    [[ "$have" == "$want" ]] || {
        echo "codeo: $1 is not a clone of this project's wiki ($want)" >&2
        exit 2
    }
    real=$(cd -- "$1" && pwd -P)
    root=$(cd -- "$CODEO_PROJECT_ROOT" && pwd -P)
    [[ "$real" != "$root" ]] || {
        echo "codeo: refusing to treat the project itself as a wiki clone" >&2
        exit 2
    }
}

diff_pages() {
    [[ $# -eq 2 ]] || usage
    local doc=$1 clone=$2 n f
    check "$doc"
    require_clone "$clone"
    # Names are validated by check: no slash, no "..", no leading dot, no whitespace.
    find -H "$clone" -maxdepth 1 \( -type f -o -type l \) -name '*.md' -delete
    while IFS= read -r n; do
        jq -j --arg n "$n" '.pages[] | select(.name == $n) | .content' "$doc" > "$clone/$n.md"
    done < <(jq -r '.pages[].name' "$doc")
    git -C "$clone" add -N -- . 2> /dev/null || true
    if [[ -z "$(git -C "$clone" status --porcelain)" ]]; then
        echo "wiki: no change"
        return 1
    fi
    f=$(git -C "$clone" --no-pager diff --no-ext-diff --stat HEAD)
    printf '%s\n\n' "$f"
    git -C "$clone" --no-pager diff --no-ext-diff HEAD
}

# unpushed <clone>: succeeds when HEAD holds a commit the remote does not have (a push that was refused earlier).
unpushed() {
    local n heads
    if n=$(git -C "$1" rev-list --count '@{u}..HEAD' 2> /dev/null); then
        [[ "$n" -gt 0 ]]
        return
    fi
    # No upstream: ask the remote whether any ref is at HEAD.
    heads=$(net_git -C "$1" ls-remote origin 2> /dev/null) || return 0
    ! grep -q "^$(git -C "$1" rev-parse HEAD)[[:space:]]" <<< "$heads"
}

publish() {
    local clone='' confirmed=0 arg
    for arg in "$@"; do
        case "$arg" in
            --confirmed) confirmed=1 ;;
            *) if [[ -z "$clone" ]]; then clone=$arg; else usage; fi ;;
        esac
    done
    [[ -n "$clone" ]] || usage
    [[ $confirmed -eq 1 ]] || {
        echo "codeo: publishing the wiki needs --confirmed, after the engineer has seen the diff and said yes" >&2
        exit 2
    }
    require_clone "$clone"
    local base short errs count
    base=$(codeo_base_branch)
    short=$(git -C "$CODEO_PROJECT_ROOT" rev-parse --short "origin/$base" 2> /dev/null) \
        || short=$(git -C "$CODEO_PROJECT_ROOT" rev-parse --short HEAD) || codeo_die "cannot name the project commit"
    git -C "$clone" add -A
    if ! git -C "$clone" diff --cached --quiet; then
        # useConfigOnly: the identity git is configured with, never one guessed from the host name.
        errs=$(git -C "$clone" -c user.useConfigOnly=true commit -q -m "docs(wiki): refresh from $base at $short" 2>&1) || {
            echo "codeo: cannot commit to the wiki clone (is user.name and user.email set?) — $(first_line "$errs")" >&2
            exit 1
        }
    elif ! unpushed "$clone"; then
        echo "wiki: no change"
        return 1
    fi
    local rc=0
    errs=$(net_git -C "$clone" push -q origin HEAD 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || {
        echo "codeo: the wiki push was refused — $(first_line "$errs" "$rc")" >&2
        exit 21
    }
    count=$(find -H "$clone" -maxdepth 1 -type f -name '*.md' | wc -l | tr -d ' ')
    printf 'wiki: published %s page(s) at %s\n' "$count" "$(git -C "$clone" rev-parse --short HEAD)"
}

clean() {
    [[ $# -eq 1 && -n "$1" ]] || usage
    local dir=${1%/} tmp real root
    [[ -d "$dir" && ! -L "$dir" ]] || {
        echo "codeo: not a directory to clean: $1" >&2
        exit 2
    }
    tmp=$(cd -- "${TMPDIR:-/tmp}" && pwd -P)
    real=$(cd -- "$dir" && pwd -P)
    [[ "$(dirname -- "$real")" == "$tmp" && "$real" != "$tmp" ]] || {
        echo "codeo: refusing to remove $1: not a directory made by mktemp -d directly under $tmp" >&2
        exit 2
    }
    root=$(cd -- "$CODEO_PROJECT_ROOT" && pwd -P)
    [[ "$root/" != "$real/"* ]] || {
        echo "codeo: refusing to remove $1: it holds the project" >&2
        exit 2
    }
    rm -rf -- "$real"
}

# status: publish=<true|false> and remote=<reachable|missing|unknown>; always exits 0. A bad wiki.publish reads as
# false, and nothing touches the network unless publish is true.
status() {
    local publish url remote=unknown rc=0
    publish=$(codeo_cfg '(.wiki // {}) | if type == "object" and .publish == true then "true" else "false" end' 2> /dev/null) || publish=false
    [[ "$publish" == true ]] || publish=false
    if [[ "$publish" == true ]] && command -v git > /dev/null 2>&1; then
        url=$(settings 2> /dev/null | sed -n 's/^remote=//p') || url=
        if [[ -n "$url" ]]; then
            net_limit=20 net_git ls-remote -q -- "$url" HEAD > /dev/null 2>&1 || rc=$?
            case "$rc" in
                0) remote=reachable ;;
                124 | 126 | 127) remote=unknown ;;
                *) remote=missing ;;
            esac
        fi
    fi
    printf 'publish=%s\nremote=%s\n' "$publish" "$remote"
}

case "${1:-}" in
    status)
        [[ $# -eq 1 ]] || usage
        status
        ;;
    touched)
        shift
        rc=0
        touched "$@" || rc=$?
        exit "$rc"
        ;;
    clone)
        shift
        clone "$@"
        ;;
    diff)
        shift
        rc=0
        diff_pages "$@" || rc=$?
        exit "$rc"
        ;;
    publish)
        shift
        rc=0
        publish "$@" || rc=$?
        exit "$rc"
        ;;
    clean)
        shift
        clean "$@"
        ;;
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
