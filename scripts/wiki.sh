#!/usr/bin/env bash
# The mechanics of the generated user wiki (docs/wiki.md): what to read, what agy answers and
# whether the answer may be written. The skill decides when; this script never pushes.
#
#   wiki.sh status                  print publish=<true|false> and remote=<reachable|missing|unknown>; always exits 0 (missing is also a wiki git cannot see
#                                   without credentials, which adds a line reason=credentials)
#   wiki.sh settings                print publish=<true|false>, docs=<docs dir> and remote=<the wiki's clone URL>
#   wiki.sh stage <dir> [<clone>] [--fresh]
#                                   write the generation input into <dir>, read from origin/<base> and never
#                                   the working tree: source-readme.md, source-docs-<name>.md (the docs
#                                   dir's top-level pages), source-skill-<name>.md (a skill's name and
#                                   description) and pages.md (the page list; a list without Home is refused, exit 2).
#                                   Two files that map to one staged name: the later is printed "left out: <path> (same staged name as <other>)".
#                                   With <clone>, an existing wiki
#                                   clone, each of its pages is copied to current-<Page>.md; --fresh copies
#                                   none. A file the review input guard refuses is printed as
#                                   "left out: <path> — <reason>" and not written. Writes under <dir> only.
#   wiki.sh manifest <dir>          print what generate would send, the files and bytes (review.sh manifest wiki),
#                                   over the same list generate uses: source-*.md, current-*.md when there are any,
#                                   pages.md, never pages.json. Never calls agy.
#   wiki.sh generate <dir>          one agy call (review.sh run wiki) over the files stage wrote; the manifest
#                                   goes to stderr once and the answer to <dir>/pages.json. review.sh's exit codes
#                                   10-15 and its "codeo: agy not run:" line pass through unchanged. agy is not
#                                   confined: any clone that exists while it runs may have been changed, so the
#                                   skill clones the wiki again after generate returns and diffs and publishes that one.
#   wiki.sh fingerprint <out-file> <stage>
#                                   write a fingerprint of what agy could reach and the step relies on, the whole of what is
#                                   detected (docs/wiki.md lists it once; a place outside it is the documented limit, agy is not
#                                   confined): the project's HEAD, branch, tag, stash and replace refs, working tree status, tracked-file diff,
#                                   the contents of the untracked files that git does not ignore (item untracked), every file and
#                                   symlink under the project's .codeo directory (item state), its .git/config, the hooks git runs
#                                   (the directory git resolves, core.hooksPath followed, and the global core.hooksPath directory),
#                                   info/attributes and exclude, the files core.excludesFile and core.attributesFile name with the XDG
#                                   git/ignore and git/attributes (item gitignore), the global git config files (~/.gitconfig, the XDG
#                                   one, /etc/gitconfig), the whole plugin root (where this script lives, CODEO_PLUGIN_ROOT; the
#                                   environment's CLAUDE_PLUGIN_ROOT only when that is unset; every entry's path, mode and content or link
#                                   target, .git left out; when the root holds the project, ignored files too) and the
#                                   stage's pages.md and source-*.md and current-*.md. The status, untracked and plugin items leave out the one file
#                                   .claude/settings.local.json (a permission prompt writes it). Every value is 64 hex digits; the
#                                   last line is "digest<TAB><sha256 of the lines before it>". The skill takes it right before generate.
#   wiki.sh fingerprint-check <before-file | - | --baseline-text <text>> <stage>
#                                   recompute and compare with the lines fingerprint wrote: a baseline that does not hold every key
#                                   exactly once with a 64-hex value (a run of spaces or tabs between them), or holds another key, is
#                                   exit 2 and one "codeo:" line; a digest line that does not match the others is exit 2 "the baseline
#                                   was mistyped". Otherwise exit 0 and silent when nothing
#                                   differs; otherwise one line "codeo: agy changed <the first item that differs> outside its
#                                   scratch copy" and exit 22. The skill runs it right after generate and publishes nothing on 22.
#   wiki.sh check <pages.json>      exit 0 silent when the pages document may be written; otherwise exit 14 and
#                                   one line "codeo: wiki pages refused — <first problem>". Reads the allowed
#                                   names from pages.md beside the document, above any "## Guidance" heading.
#   wiki.sh touched <N>             exit 0 and print "touched" when pull request <N> changes a file under the docs
#                                   dir other than under the configured plans directory; exit 1 and print nothing when it does not; exit 2
#                                   and one "codeo:" line when the file list or the config cannot be read.
#   wiki.sh clone <dir>             clone the wiki (remote= of settings) into <dir>, which must not exist or be
#                                   empty, with no hook run (git clone -c core.hooksPath=/dev/null -c core.fsmonitor=false, so a global hooksPath's post-checkout does not
#                                   run) and none copied in (--template=), and no tags. Exit 20 with one line when git says the repository does not
#                                   exist ("Repository not found") or that it asked for credentials it has none for ("could not read Username",
#                                   "Authentication failed", HTTP 401: GitHub answers a wiki it does not show so), the line then adding the
#                                   gh auth setup-git remedy; any other ls-remote failure is exit 1 and a line.
#   wiki.sh diff <pages.json> <clone>
#                                   run check, then make the clone's top-level *.md files the answer's pages (a
#                                   page not in the answer is deleted) and print the stat and the full diff, new
#                                   files included; with --out <file> the diff is written to <file> and only the stat
#                                   is printed (nothing is written when nothing changed). A "note: <Name>.<ext> exists
#                                   beside <Name>.md" line names a non-Markdown file of the clone that shares a generated
#                                   page's name. The last line printed is "tree: <id>", the tree publish would commit
#                                   (also written to <file>.tree with --out); publish --tree takes it. Exit 0 when something
#                                   changed, else 3 and "wiki: no change";
#                                   any other failure is exit 1 with a "codeo:" line.
#                                   Writes nothing outside the clone (and the --out files), a temporary index under $TMPDIR that
#                                   is removed afterwards, and nothing under the clone's .git but its index (intent-to-add entries
#                                   for new pages) and the objects of the pages (blobs and trees).
#                                   Before anything is written it verifies the clone (diff and publish alike): its
#                                   config holds only an allow-list of keys, it has no hook, no graft and no alternate
#                                   object store, its refs are only its branch and origin's, and its HEAD is the commit
#                                   the remote has now (asked with ls-remote, never read from the clone). Otherwise exit
#                                   2 "the wiki clone moved or the wiki changed"; an unreachable remote is exit 1. Every
#                                   git call on the clone runs with GIT_NO_REPLACE_OBJECTS=1.
#   wiki.sh publish <clone> --confirmed --tree <id>
#                                   commit the clone's changes as "docs(wiki): refresh from <base> at <short sha>"
#                                   with the identity git already has, push HEAD, print "wiki: published <n>
#                                   page(s) at <sha>" (n counts the pages that changed). The tree <id> is the one diff
#                                   printed: exit 2 and one line when it is missing or the clone's tree differs, so only
#                                   what the engineer saw is committed. No git call on the clone runs a hook: every one goes through clone_git (-c core.hooksPath=/dev/null),
#                                   commit and push also take --no-verify. Without --confirmed: exit 2, nothing done. Nothing to commit: exit 3 and
#                                   "wiki: no change". A commit that fails (no git identity) exits 1 with
#                                   "codeo: cannot commit …". A refused push exits 21 and undoes the commit, keeping
#                                   the pages, so the clone is at the wiki's head again; a push the remote took although
#                                   git reported a failure (the wiki's head is the commit) counts as published. A failed push
#                                   followed by a failed ls-remote leaves the outcome unknown: exit 21, one line saying the wiki
#                                   may have been updated, and the commit is kept.
#   wiki.sh push-url-ok <fetch-url> <push-url>
#                                   exit 0 when the push URL is the fetch URL's own owner/name.wiki on github.com over https, scp-like
#                                   ssh or ssh://, else exit 1 (the comparison diff and publish make; here to be tested alone).
#   wiki.sh clean <dir>             remove a clone, stage or scratch directory that is directly under the temp
#                                   directory; refuses anything else (exit 2).
#
# Exit codes: 0 done; 2 a usage error or a setting that is not valid; 3 diff or publish found nothing to change;
# 14 check refused the pages; 20 the wiki has no repository yet; 21 the wiki push was refused; 22 agy changed
# something outside its scratch copy; 10-15 as
# review.sh; 1 any other failure (an unreachable wiki included). A "no" to a
# publication is the absence of the publish call: nothing here pushes but publish --confirmed.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
# shellcheck source=../lib/ui.sh
source "$CODEO_PLUGIN_ROOT/lib/ui.sh"

trap 'ui_cleanup' EXIT
trap 'ui_cleanup; exit 130' INT
trap 'ui_cleanup; exit 143' TERM

# wiki_fail <rc> <msg>: settle any active progress step before printing an error and exiting.
wiki_fail() {
    local rc=$1
    shift
    if [[ -n "${_ui_step_tag:-}" ]]; then
        ui_step_fail "$_ui_step_tag" "failed"
    else
        ui_spin_stop
    fi
    printf '%s\n' "$*" >&2
    exit "$rc"
}
codeo_die() { wiki_fail 1 "codeo: $*"; }

usage() {
    echo "usage: wiki.sh settings | status | stage <dir> [<clone>] [--fresh] | manifest <dir> | generate <dir> | check <pages.json> | touched <N> | clone <dir> | diff <pages.json> <clone> | publish <clone> --confirmed --tree <id> | fingerprint <out-file> <stage> | fingerprint-check <before-file | - | --baseline-text <text>> <stage> | push-url-ok <fetch-url> <push-url> | clean <dir>" >&2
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
    # A folded or literal block ("description: >", "|", with an optional - or +) is its indented lines joined by one space.
    awk '
        NR == 1 && $0 != "---" { exit }
        NR > 1 && $0 == "---" { exit }
        block && /^[ \t]+[^ \t]/ { line = $0; sub(/^[ \t]+/, "", line); sub(/[ \t]+$/, "", line); desc = (desc == "" ? line : desc " " line); next }
        { block = 0 }
        /^name:/ { sub(/^name:[ \t]*/, ""); name = $0 }
        /^description:[ \t]*[>|][-+]?[ \t]*$/ { block = 1; desc = ""; next }
        /^description:/ { sub(/^description:[ \t]*/, ""); desc = $0 }
        END { print "name: " name; print "description: " desc }
    ' "$1"
}

page_header='Produce exactly the pages listed below and no others, at most 8 in all. Name each page exactly as listed, without .md. Link between pages as [[Page]], and link every other page from _Sidebar.'

# page_list: the project's page list, the overlay's or the default.
page_list() {
    local rc=0 body
    # The overlay of the skill's old name may hold a page list: publishing the default one instead could drop pages.
    [[ ! -e "$CODEO_STATE_DIR/overlays/wiki.md" ]] \
        || codeo_die ".codeo/overlays/wiki.md is no longer read — rename it to docs.md (and its role check to --check docs), and refresh the container files"
    body=$(bash "$CODEO_PLUGIN_ROOT/scripts/overlay.sh" docs pages) || rc=$?
    case "$rc" in
        0) printf '%s\n' "$body" ;;
        3) cat "$CODEO_PLUGIN_ROOT/lib/wiki/default-pages.txt" ;;
        *) codeo_die "cannot read the wiki page list from the overlay" ;;
    esac
}

# taken_by <taken lines> <staged file>: the repo path already staged under that name, or nothing.
taken_by() {
    awk -F'\t' -v d="$2" '$1 == d { print $2; exit }' <<< "$1"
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
    ui_step_start "wiki" "fetching origin/$base..."
    local fetch_err=""
    if ! fetch_err=$(git -C "$CODEO_PROJECT_ROOT" fetch -q origin "$base" 2>&1); then
        ui_step_fail "wiki" "cannot fetch origin $base"
        [[ -z "$fetch_err" ]] || printf '%s\n' "$fetch_err" >&2
        codeo_die "cannot fetch origin $base"
    fi
    ui_step_done "wiki" "fetched origin/$base"

    local -a want=()
    if git -C "$CODEO_PROJECT_ROOT" cat-file -e "$ref:README.md" 2> /dev/null; then
        want+=(README.md)
    fi
    local -a docs_args=("$docs/")
    [[ "$docs" != . ]] || docs_args=()
    # ls-tree -z: NUL-ended records, so a name with an accent or a space is not C-quoted into something *.md misses.
    while IFS=' ' read -r -d '' mode type rest; do
        [[ "$type" == blob ]] || continue
        path=${rest#*$'\t'}
        [[ "$path" == *.md ]] || continue
        [[ "$docs" != . || "$path" != README.md ]] || continue
        if [[ "$mode" == 120000 ]]; then
            printf 'left out: %s — %s\n' "$path" "is a symbolic link"
            continue
        fi
        want+=("$path")
    done < <(git -C "$CODEO_PROJECT_ROOT" --literal-pathspecs ls-tree -z "$ref" ${docs_args[@]+"${docs_args[@]}"})
    while IFS=' ' read -r -d '' mode type rest; do
        [[ "$type" == blob ]] || continue
        path=${rest#*$'\t'}
        [[ "$path" == skills/*/SKILL.md ]] || continue
        if [[ "$mode" == 120000 ]]; then
            printf 'left out: %s — %s\n' "$path" "is a symbolic link"
            continue
        fi
        want+=("$path")
    done < <(git -C "$CODEO_PROJECT_ROOT" --literal-pathspecs ls-tree -r -z "$ref" -- skills)

    tree=$(mktemp -d)
    trap 'ui_cleanup; [[ -z "${tree:-}" ]] || rm -rf -- "$tree"' EXIT
    if [[ ${#want[@]} -gt 0 ]]; then
        git -C "$CODEO_PROJECT_ROOT" --literal-pathspecs archive --format=tar "$ref" -- "${want[@]}" | tar -x -f - -C "$tree" \
            || codeo_die "cannot read the project's files from $ref"
    fi

    mkdir -p "$dir"
    # taken: "<staged file>\t<repo path>" lines, so two paths that map to one staged name are noticed.
    local taken='' dest was
    rm -f -- "$dir"/source-*.md "$dir"/current-*.md "$dir"/pages.md "$dir"/pages.json
    local f
    for path in "${want[@]}"; do
        f=$tree/$path
        if [[ -L "$f" ]]; then
            printf 'left out: %s — %s\n' "$path" "is a symbolic link"
            continue
        fi
        [[ -f "$f" ]] || continue
        case "$path" in
            README.md) stage_file "$f" "$path" "$dir/source-readme.md" ;;
            skills/*/SKILL.md)
                name=${path#skills/}
                name=${name%/SKILL.md}
                if [[ "$name" == */* ]]; then
                    printf 'left out: %s — %s\n' "$path" "is not a top-level skill"
                    continue
                fi
                dest=$dir/source-skill-${name//[[:space:]]/-}.md
                was=$(taken_by "$taken" "$dest")
                if [[ -n "$was" ]]; then
                    printf 'left out: %s (same staged name as %s)\n' "$path" "$was"
                    continue
                fi
                skill_facts "$f" > "$tree/skill-facts.md"
                # The guard sees the original file; the facts file is derived from it.
                stage_file "$f" "$path" "$tree/skill-guard.md"
                if [[ -f "$tree/skill-guard.md" ]]; then
                    cp -- "$tree/skill-facts.md" "$dest"
                    taken+=$dest$'\t'$path$'\n'
                fi
                rm -f -- "$tree/skill-guard.md"
                ;;
            *)
                name=$(basename -- "$path" .md)
                dest=$dir/source-docs-${name//[[:space:]]/-}.md
                was=$(taken_by "$taken" "$dest")
                if [[ -n "$was" ]]; then
                    printf 'left out: %s (same staged name as %s)\n' "$path" "$was"
                    continue
                fi
                stage_file "$f" "$path" "$dest"
                [[ ! -f "$dest" ]] || taken+=$dest$'\t'$path$'\n'
                ;;
        esac
    done

    local list count bad
    list=$(page_list)
    # check requires Home, so a list without it would spend an agy call on an answer that is then refused.
    grep -qE '^[-*]?[[:space:]]*Home:[[:space:]]' <<< "$list" || {
        echo "codeo: the wiki page list has no Home page" >&2
        exit 2
    }
    # check allows [A-Za-z0-9_.-] names only, so a "Name:" line with another character would be refused for good, its cause unnamed.
    bad=$(LC_ALL=C sed -nE -e '/^## Guidance/q' -e '/^[-*]?[[:space:]]*[A-Za-z0-9_.-]+:[[:space:]]/d' -e '/^[-*]?[[:space:]]*[^[:space:]:]+:[[:space:]]/{p;q;}' <<< "$list")
    [[ -z "$bad" ]] || {
        echo "codeo: the wiki page list has a page name outside ASCII letters, digits, _, . and -: $bad" >&2
        exit 2
    }
    count=$(grep -cE '^[-*]?[[:space:]]*[A-Za-z0-9_.-]+:[[:space:]]' <<< "$list" || true)
    # check requires _Sidebar too, so it counts toward the cap whether or not the list names it.
    grep -qE '^[-*]?[[:space:]]*_Sidebar:[[:space:]]' <<< "$list" || count=$((count + 1))
    [[ "$count" -le "$max_pages" ]] || {
        echo "codeo: the wiki page list has $count pages, more than $max_pages" >&2
        exit 2
    }
    {
        printf '%s\n\n' "$page_header"
        printf '%s\n' "$list"
    } > "$dir/pages.md"

    if [[ -n "$clone" && $fresh -eq 0 ]]; then
        for f in "$clone"/*.md; do
            [[ -f "$f" || -L "$f" ]] || continue
            name=$(basename -- "$f" .md)
            if [[ -L "$f" ]]; then
                printf 'left out: %s — %s\n' "$name.md" "is a symbolic link"
                continue
            fi
            if [[ "$name" == *[[:space:]]* ]]; then
                printf 'left out: %s — %s\n' "$name.md" "its name has whitespace"
                continue
            fi
            stage_file "$f" "$name.md" "$dir/current-$name.md"
        done
    fi
}

# staged_files <dir>: sets the array files to what is sent to agy, the one list manifest and generate share.
staged_files() {
    local f
    files=()
    for f in "$1"/source-*.md "$1"/current-*.md "$1"/pages.md; do
        [[ -f "$f" ]] && files+=("$f")
    done
    [[ -f "$1/pages.md" && ${#files[@]} -ge 2 ]] || codeo_die "nothing staged in $1 (run wiki.sh stage first)"
    return 0
}

manifest() {
    local -a bargs=()
    if [[ "${1:-}" == --backend ]]; then
        [[ $# -ge 2 && ( "$2" == agy || "$2" == claude ) ]] || {
            echo "codeo: --backend must be agy or claude" >&2
            exit 2
        }
        bargs=(--backend "$2")
        shift 2
    fi
    [[ $# -eq 1 ]] || usage
    local -a files
    staged_files "$1"
    bash "$review" manifest ${bargs[@]+"${bargs[@]}"} wiki "${files[@]}"
}

generate() {
    local -a bargs=()
    if [[ "${1:-}" == --backend ]]; then
        [[ $# -ge 2 && ( "$2" == agy || "$2" == claude ) ]] || {
            echo "codeo: --backend must be agy or claude" >&2
            exit 2
        }
        bargs=(--backend "$2")
        shift 2
    fi
    [[ $# -eq 1 ]] || usage
    local dir=$1 rc=0
    rm -f -- "$dir/pages.json" "$dir/pages.json.new"
    local -a files
    staged_files "$dir"
    bash "$review" run ${bargs[@]+"${bargs[@]}"} wiki "${files[@]}" > "$dir/pages.json.new" || rc=$?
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
    local doc=$1 list problem allowed listed
    [[ -f "$doc" && -r "$doc" ]] || {
        echo "codeo: not a readable file: $doc" >&2
        exit 2
    }
    list=$(dirname -- "$doc")/pages.md
    [[ -f "$list" ]] || codeo_die "no pages.md beside $doc"
    command -v iconv > /dev/null 2>&1 || codeo_die "iconv is not installed; wiki.sh check needs it to read the answer"
    iconv -f UTF-8 -t UTF-8 < "$doc" > /dev/null 2>&1 || refused "the document is not valid UTF-8"
    listed=$(sed -nE -e '/^## Guidance/q' -e 's/^[-*]?[[:space:]]*([A-Za-z0-9_.-]+):[[:space:]].*$/\1/p' "$list" | jq -R . | jq -s -c '. + ["_Sidebar"] | unique')
    allowed=$listed
    problem=$(jq -r --argjson allowed "$allowed" --argjson listed "$listed" --argjson max "$max_pages" --argjson maxbytes "$max_bytes" '
        def refuse_name: (.name | test("[/\\\\]|\\.\\.|^\\.|\\s"));
        def safe: gsub("\\p{Cc}"; "?");
        # Links are read from the prose: a fenced block, an indented code block and an inline code span (any run of backticks closed
        # by a run of the same length) can show [[ ]] as code. An indented line (4 spaces or a tab) is code only after a blank line or
        # another code line, never inside an open list item (a list opens at a "-", "*", "+" or "1." marker and closes at a non-blank
        # line with no indent that is not a marker); otherwise it continues the paragraph or the item and its links count.
        def prose: split("\n")
            | reduce .[] as $l ({fence: null, out: [], pb: true, code: false, list: false};
                ($l | test("^\\s*$")) as $blank
                | if .fence != null then (.fence as $f | if ($l | test("^\\s*" + $f + ($f[0:1]) + "*\\s*$")) then .fence = null else . end)
                elif ($l | test("^\\s*(`{3,}|~{3,})")) then (.fence = ($l | capture("^\\s*(?<f>`{3,}|~{3,})").f) | .pb = false | .code = false)
                elif ($blank | not) and ($l | test("^(    |\t)")) and (.pb or .code) and (.list | not) then .code = true | .pb = false
                else .out += [$l]
                    | .code = (if $blank then .code else false end)
                    | .pb = $blank
                    | .list = (if $blank then .list elif ($l | test("^ {0,3}([-*+]|[0-9]+[.)])\\s")) then true elif ($l | test("^[^ \t]")) then false else .list end)
                end)
            | .out | join("\n") | gsub("(?<!`)(?<t>`+)(?<b>[^`\n]|[^`\n](?:[^\n]|\\n(?!\\n))*?[^`\n])\\k<t>(?!`)"; "");
        # GitHub resolves [[Getting started]] to Getting-started and drops a #section from the page it names.
        def link_page: sub("#.*$"; "") | gsub(" "; "-");
        def links: [.content | prose | scan("\\[\\[([^\\]]*)\\]\\]")[0]];
        # GitHub image and file syntax ([[images/logo.png]], [[https://example.com/a.png|alt=x]]) names a file or a URL, not a page.
        # For [[label|target]], check the target on the right; treat the left side as media only when the right side is empty or an image option (alt=..., width=..., etc.).
        def media: contains("/") or test("\\.(png|jpe?g|gif|svg|webp|pdf)$"; "i");
        def image_opt: . == "" or test("^(alt|width|height|align)="; "i") or test("^(frame|border|left|right|center)$"; "i");
        def is_media_link: if length > 1 then ((.[1] | media) or ((.[0] | media) and (.[1] | image_opt))) else (.[0] | media) end;
        if (type == "object" and (.pages | type) == "array"
            and all(.pages[]; type == "object" and (.name | type) == "string" and (.content | type) == "string")) | not
        then "the document is not JSON in the pages shape"
        else
            (.pages | map(.name)) as $names
            | [ (if (.pages | length) > $max then "the answer has \(.pages | length) pages, more than \($max)" else empty end),
                (.pages[] | select(.name | test("\\p{Cc}")) | "a page name contains a control character"),
                (.pages[] | select(.content | contains("\u0000")) | "page \(.name | safe) contains a NUL byte"),
                (.pages[] | select(links | any(.[]; test("\\p{Cc}"))) | "page \(.name | safe) has a link containing a control character"),
                (.pages[] | select(.content | test("[\u0001-\u0008\u000b-\u001f\u007f-\u009f]")) | "page \(.name | safe) contains a control character"),
                (.pages[] | select(.content | test("[\u061c\u200e\u200f\u202a-\u202e\u2066-\u2069]")) | "page \(.name | safe) contains a bidirectional control character"),
                (.pages[] | select(.name == "") | "a page has an empty name"),
                ($names | group_by(.)[] | select(length > 1) | "page name \(.[0] | safe) appears twice"),
                (.pages[] | select(refuse_name) | "page name \(.name | safe) is not allowed"),
                (.pages[] | select((.name as $n | $allowed | index($n)) == null) | "page \(.name | safe) is not in the page list"),
                (.pages[] | select(.content | test("^\\s*$")) | "page \(.name | safe) is empty"),
                (.pages[] | select(.content | utf8bytelength > $maxbytes) | "page \(.name | safe) is over \($maxbytes) bytes"),
                (.pages[] | select(.content | contains("\ufffd")) | "page \(.name | safe) is not valid UTF-8"),
                (.pages[] | .name as $n | [links[] | . as $raw | split("|") | select(is_media_link | not) | select((if length > 1 then .[1] else .[0] end) | link_page | . as $l | $names | index($l) != null | not) | $raw] | select(length > 0) | "page \($n | safe) links to [[\(.[0])]], which is not in the answer"),
                (if ($names | index("Home")) == null then "the answer has no Home page" else empty end),
                (if ($names | index("_Sidebar")) == null then "the answer has no _Sidebar page" else empty end),
                ($listed[] | select(. as $l | ($names | index($l)) == null) | "the answer lacks the listed page \(. | safe)")
              ] | first // empty
        end' "$doc" 2> /dev/null) || problem="the document is not JSON in the pages shape"
    [[ -z "$problem" ]] || refused "$problem"
}

# touched <N>
touched() {
    [[ $# -eq 1 && "$1" =~ ^[0-9]+$ ]] || usage
    local files docs f plans
    files=$(bash "$CODEO_PLUGIN_ROOT/scripts/github.sh" pr files "$1" 2> /dev/null) || {
        echo "codeo: cannot read the files of pull request $1" >&2
        exit 2
    }
    # Under the caller's || this function runs with errexit off, so each setting is checked here: an empty value
    # would read as the project root and offer a refresh for any Markdown change.
    docs=$(codeo_docs_dir) || {
        echo "codeo: cannot read the docs directory from .codeo/config.json" >&2
        exit 2
    }
    docs=${docs%/}
    docs=${docs#./}
    plans=$(codeo_plans_dir) || {
        echo "codeo: cannot read the plans directory from .codeo/config.json" >&2
        exit 2
    }
    plans=${plans%/}
    plans=${plans#./}
    while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        [[ -z "$plans" || "$f" != "$plans"/* ]] || continue
        if [[ -z "$docs" || "$docs" == . ]]; then
            # The project root as docs dir: only Markdown pages, and not plans, dossiers or workflows.
            [[ "$f" == *.md && "$f" != plans/* && "$f" != .codeo/* && "$f" != .github/* ]] || continue
        else
            [[ "$f" == "$docs"/* ]] || continue
        fi
        echo touched
        return 0
    done <<< "$files"
    return 1
}

# net_git <git args>: git with no credential prompt and a time limit (net_limit seconds, default 60) under timeout, or
# gtimeout when timeout is absent; no limit when neither exists.
net_git() {
    local bin
    bin=$(codeo_timeout_bin)
    if [[ -n $bin ]]; then
        GIT_TERMINAL_PROMPT=0 "$bin" "${net_limit:-60}" git "$@"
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

# not_found <git's stderr>: succeeds only when git says the repository does not exist.
not_found() {
    grep -Eiq "repository ('[^']*' )?not found" <<< "$1"
}

# needs_credentials <git's stderr>: succeeds when git was refused for want of https credentials. GitHub answers a wiki it does
# not show to an anonymous caller with a sign-in challenge, so a wiki that does not exist (or is private) reads like this too.
needs_credentials() {
    grep -Eiq "could not read Username|Authentication failed|(^|[^0-9A-Za-z])401([^0-9A-Za-z]|$)" <<< "$1"
}

# clone_git <clone> <git args>, clone_net_git <clone> <git args>: every git call on the wiki clone or on a temporary index of
# it goes through these, so no hook of the engineer's global core.hooksPath (post-index-change, reference-transaction,
# post-commit and the rest) runs for any verb, whatever it is; clone_net_git keeps net_git's time limit for a network verb.
clone_git() {
    local c=$1
    shift
    git -C "$c" -c core.hooksPath=/dev/null -c core.fsmonitor=false "$@"
}
clone_net_git() {
    local c=$1
    shift
    net_git -C "$c" -c core.hooksPath=/dev/null -c core.fsmonitor=false "$@"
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
    local clone_t0=$SECONDS
    ui_step_start "[1/2] wiki" "checking wiki remote..."
    rc=0
    errs=$(net_git ls-remote -q -- "$url" HEAD 2>&1 > /dev/null) || rc=$?
    if [[ $rc -ne 0 ]]; then
        ui_step_fail "[1/2] wiki" "wiki remote check failed"
        if not_found "$errs"; then
            printf "codeo: the wiki has no repository yet — save a first page in GitHub's wiki editor (https://github.com/%s/%s/wiki), then run /codeo:docs wiki again\n" "$owner" "$name" >&2
            exit 20
        fi
        if needs_credentials "$errs"; then
            printf "codeo: the wiki has no repository yet — save a first page in GitHub's wiki editor (https://github.com/%s/%s/wiki), then run /codeo:docs wiki again; if the wiki already has pages, git has no https credentials for it: run gh auth setup-git\n" "$owner" "$name" >&2
            exit 20
        fi
        echo "codeo: cannot reach the wiki — $(first_line "$errs" "$rc")" >&2
        exit 1
    fi
    ui_step_done "[1/2] wiki" "remote reachable"
    ui_step_start "[2/2] wiki" "cloning wiki repository..."
    rc=0
    # -c core.hooksPath=/dev/null keeps every hook out of the clone, the engineer's global core.hooksPath included (the checkout
    # would run its post-checkout), and, given before the verb, is not written into the clone's config; --template= keeps the
    # init.templateDir hooks out, so a hook found later was planted; --no-tags keeps tags out;
    # --origin origin keeps a global clone.defaultRemoteName from naming the remote something the checks do not know.
    errs=$(net_git -c core.hooksPath=/dev/null -c core.fsmonitor=false clone -q --origin origin --template= --no-tags -- "$url" "$dir" 2>&1 > /dev/null) || rc=$?
    if [[ $rc -ne 0 ]]; then
        ui_step_fail "[2/2] wiki" "clone failed"
        echo "codeo: cannot clone the wiki — $(first_line "$errs" "$rc")" >&2
        exit 1
    fi
    ui_step_done "[2/2] wiki" "cloned wiki repository"
    ui_done_summary "$((SECONDS - clone_t0))"
}

# remote_head <clone>: sets remote_sha and remote_branch to the commit and the branch the wiki's own remote has at HEAD,
# asked of the remote (ls-remote --symref) and never read from the clone; an unreachable remote is a failure of its own.
remote_head() {
    local out rc=0
    out=$(clone_net_git "$1" ls-remote --symref origin HEAD 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || wiki_fail 1 "codeo: cannot read the wiki's head — $(first_line "$out" "$rc")"
    remote_sha=$(awk '$2 == "HEAD" && $1 != "ref:" { print $1; exit }' <<< "$out")
    remote_branch=$(awk '$1 == "ref:" && $3 == "HEAD" { sub("^refs/heads/", "", $2); print $2; exit }' <<< "$out")
    [[ "$remote_sha" =~ ^[0-9a-f]{40,64}$ && -n "$remote_branch" ]] \
        || wiki_fail 1 "codeo: cannot read the wiki's head — the remote names no HEAD commit or branch"
}

# only_pages <clone>: refuses a clone whose changed paths (tracked or not, both sides of a rename or copy) are anything
# but top-level *.md files. Reads git's NUL-separated records, which quote nothing, so a page named with a space or an
# accent passes; the refusal line prints the path with control characters shown as "?".
only_pages() {
    local rec path expect_second=0 re='^[^/]+\.md$' safe list
    list=$(mktemp)
    clone_git "$1" status --porcelain -z --untracked-files=all > "$list" 2> /dev/null || {
        rm -f -- "$list"
        codeo_die "cannot read the status of the wiki clone $1"
    }
    while IFS= read -r -d '' rec; do
        if [[ $expect_second -eq 1 ]]; then
            expect_second=0
            path=$rec
        else
            [[ "${rec:0:2}" != *[RC]* ]] || expect_second=1
            path=${rec:3}
        fi
        [[ "$path" =~ $re ]] || {
            safe=$(printf '%s' "$path" | LC_ALL=C tr '[:cntrl:]' '?')
            rm -f -- "$list"
            wiki_fail 2 "codeo: the wiki clone has a change beyond top-level pages: $safe"
        }
    done < "$list"
    rm -f -- "$list"
}

# push_url_ok <wiki fetch URL> <push URL>: success when the push URL is the same owner/name.wiki on github.com over https,
# scp-like ssh (git@github.com:o/r.wiki.git) or ssh://git@github.com/o/r.wiki.git, with or without the trailing .git and with
# the host in any case. Any other host, owner, name or scheme fails.
push_url_ok() {
    local path rest low prefix
    path=${1#https://github.com/}
    [[ "$path" != "$1" && -n "$path" ]] || return 1
    path=${path%.git}
    low=$(printf '%s' "$2" | LC_ALL=C tr '[:upper:]' '[:lower:]')
    for prefix in https://github.com/ git@github.com: ssh://git@github.com/; do
        [[ "$low" == "$prefix"* ]] || continue
        rest=${2:${#prefix}}
        [[ "$rest" == "$path" || "$rest" == "$path.git" ]] && return 0
    done
    return 1
}

# require_clone <path>: the path is a clone of this project's wiki that nothing has planted anything in, and its
# HEAD is the commit the wiki has now. What agy's run could have planted shows in neither the diff nor the
# pages: a commit, a config entry (a push URL, a url.*.pushInsteadOf, an include) or a hook.
require_clone() {
    local real root want have key value bad line cur s_rc=0
    [[ -d "$1/.git" && ! -L "$1" ]] || wiki_fail 2 "codeo: not a wiki clone: $1"
    # settings prints its own one line and exits 2 when wiki.publish is not a boolean (or the repo is not named); that is the answer.
    want=$(settings 2>&1) || s_rc=$?
    [[ $s_rc -eq 0 ]] || wiki_fail "$s_rc" "$want"
    want=$(sed -n 's/^remote=//p' <<< "$want")
    have=$(clone_git "$1" config --get remote.origin.url 2> /dev/null || true)
    [[ "$have" == "$want" ]] || wiki_fail 2 "codeo: $1 is not a clone of this project's wiki ($want)"
    # A global url.<base>.pushInsteadOf rewrites only where a push goes: the push URL must be the fetch URL, or the
    # same wiki on github.com over ssh (a common https-fetch, ssh-push setup).
    have=$(clone_git "$1" remote get-url origin 2> /dev/null || true)
    cur=$(clone_git "$1" remote get-url --push origin 2> /dev/null || true)
    [[ -n "$have" && -n "$cur" && ( "$cur" == "$have" || -n "$(push_url_ok "$want" "$cur" && echo ok)" ) ]] \
        || wiki_fail 2 "codeo: refusing the wiki clone $1: its push URL is not the wiki's (a pushInsteadOf or a push URL rewrites it)"
    real=$(cd -- "$1" && pwd -P)
    root=$(cd -- "$CODEO_PROJECT_ROOT" && pwd -P)
    [[ "$real" != "$root" ]] || wiki_fail 2 "codeo: refusing to treat the project itself as a wiki clone"
    # The clone's own config, includes followed, allows a short list of keys and nothing else.
    local cfg
    cfg=$(clone_git "$1" config --local --includes --list 2> /dev/null) \
        || wiki_fail 2 "codeo: refusing the wiki clone $1: its git config cannot be read"
    bad=
    while IFS= read -r line; do
        [[ -n "$line" ]] || continue
        key=${line%%=*}
        value=${line#*=}
        case "$key" in
            core.repositoryformatversion | core.filemode | core.bare | core.logallrefupdates | core.ignorecase | core.precomposeunicode | core.symlinks) ;;
            extensions.objectformat | extensions.refstorage) ;;
            remote.origin.fetch | remote.origin.tagopt) ;;
            remote.origin.url) [[ "$value" == "$want" ]] || bad="the setting $key" ;;
            branch.*.remote | branch.*.merge) ;;
            user.* | init.*) ;;
            *) bad="the setting $key" ;;
        esac
        [[ -z "$bad" ]] || break
    done <<< "$cfg"
    [[ -z "$bad" && -d "$1/.git/hooks" && -n "$(find "$1/.git/hooks" -mindepth 1 ! -type d ! -name '*.sample' -print -quit)" ]] && bad="a git hook"
    [[ -z "$bad" ]] || wiki_fail 2 "codeo: refusing the wiki clone $1: it has $bad"
    have=$(clone_git "$1" rev-parse HEAD 2> /dev/null) || wiki_fail 2 "codeo: refusing the wiki clone $1: it has no HEAD"
    remote_head "$1"
    # Only the wiki's own branch and what the clone fetched: a replace ref (or a graft, or an alternate object store)
    # would make git show a tree that is not the commit's.
    # config.worktree is read by git but not listed by --local; a hooksPath or fsmonitor there would take effect.
    [[ ! -e "$1/.git/config.worktree" ]] || wiki_fail 2 "codeo: refusing the wiki clone $1: it has a worktree config"
    [[ ! -e "$1/.git/info/grafts" && ! -e "$1/.git/objects/info/alternates" ]] \
        || wiki_fail 2 "codeo: refusing the wiki clone $1: it has a graft or an alternate object store"
    local ref
    while IFS= read -r ref; do
        [[ -n "$ref" ]] || continue
        case "$ref" in
            "refs/heads/$remote_branch" | refs/remotes/origin/*) ;;
            *)
                wiki_fail 2 "codeo: refusing the wiki clone $1: it has the ref $(printf '%s' "$ref" | LC_ALL=C tr '[:cntrl:]' '?')"
                ;;
        esac
    done < <(clone_git "$1" for-each-ref --format='%(refname)')
    cur=$(clone_git "$1" symbolic-ref --short -q HEAD 2> /dev/null || true)
    [[ "$cur" == "$remote_branch" ]] \
        || wiki_fail 2 "codeo: the wiki clone is on ${cur:-no branch}, not the wiki's own branch $remote_branch"
    [[ "$have" == "$remote_sha" ]] || wiki_fail 2 "codeo: the wiki clone moved or the wiki changed since it was cloned"
}

# clone_tree <clone>: sets clone_tree_id to the tree the clone's pages would commit: every change added (as publish
# does) into a temporary index, so the clone's own index is not touched. The index lives in a private directory that the
# subshell's own trap removes on success, failure, INT and TERM.
clone_tree() {
    local errf rc=0 emsg=""
    errf=$(mktemp "${TMPDIR:-/tmp}/wiki-tree-err.XXXXXX") || codeo_die "cannot create a temporary directory in ${TMPDIR:-/tmp}"
    clone_tree_id=$(
        dir=$(mktemp -d "${TMPDIR:-/tmp}/wiki-index.XXXXXX") || { echo "codeo: cannot create a temporary directory in ${TMPDIR:-/tmp}" >&2; exit 1; }
        trap 'rm -rf -- "$dir"' EXIT
        trap 'exit 130' INT
        trap 'exit 143' TERM
        export GIT_INDEX_FILE=$dir/index
        clone_git "$1" read-tree HEAD > /dev/null 2>&1 || { echo "codeo: cannot read the tree of the wiki clone $1" >&2; exit 1; }
        clone_git "$1" add -A -- . > /dev/null 2>&1 || { echo "codeo: cannot stage the pages in the wiki clone" >&2; exit 1; }
        clone_git "$1" write-tree 2> /dev/null || { echo "codeo: cannot read the tree of the wiki clone $1" >&2; exit 1; }
    ) 2>"$errf" || rc=$?
    if [[ $rc -ne 0 ]]; then
        emsg=$(cat "$errf" 2>/dev/null || true)
        rm -f -- "$errf"
        if [[ -n "${_ui_step_tag:-}" ]]; then ui_step_fail "$_ui_step_tag" "failed"; else ui_spin_stop; fi
        [[ -z "$emsg" ]] || printf '%s\n' "$emsg" >&2
        exit "$rc"
    fi
    rm -f -- "$errf"
    [[ -n "$clone_tree_id" ]] || codeo_die "cannot read the tree of the wiki clone $1"
}

diff_pages() {
    local doc='' clone='' out='' n f
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --out)
                [[ $# -ge 2 && -n "$2" && -z "$out" ]] || usage
                out=$2
                shift
                ;;
            *) if [[ -z "$doc" ]]; then doc=$1; elif [[ -z "$clone" ]]; then clone=$1; else usage; fi ;;
        esac
        shift
    done
    [[ -n "$doc" && -n "$clone" ]] || usage
    export GIT_NO_REPLACE_OBJECTS=1
    check "$doc"
    require_clone "$clone"
    # Names are validated by check: no slash, no "..", no leading dot, no whitespace.
    find -H "$clone" -maxdepth 1 \( -type f -o -type l \) -name '*.md' -delete || codeo_die "cannot clear the pages of $clone"
    while IFS= read -r n; do
        jq -j --arg n "$n" '.pages[] | select(.name == $n) | .content' "$doc" > "$clone/$n.md" || codeo_die "cannot write $n.md into $clone"
    done < <(jq -r '.pages[].name' "$doc")
    f=$(clone_git "$clone" add -N -- . 2>&1) || codeo_die "cannot list the new pages of the wiki clone $clone — $(first_line "$f")"
    only_pages "$clone"
    # No change is exit 3; a failed git call is a failure (exit 1), never read as "no change".
    f=$(clone_git "$clone" status --porcelain 2> /dev/null) || codeo_die "cannot read the status of the wiki clone $clone"
    if [[ -z "$f" ]]; then
        echo "wiki: no change"
        return 3
    fi
    clone_tree "$clone"
    f=$(clone_git "$clone" -c core.quotePath=false --no-pager diff --no-color --no-ext-diff --no-textconv --text --stat HEAD) || codeo_die "cannot diff the wiki clone $clone"
    printf '%s\n\n' "$f"
    # A page of another format with a generated page's name (Home.textile beside Home.md) is not touched; GitHub picks one of them.
    local e base notes=0
    while IFS= read -r n; do
        for e in "$clone/$n".*; do
            [[ -f "$e" ]] || continue
            base=${e##*/}
            [[ "$base" != *.md ]] || continue
            printf 'note: %s exists beside %s.md\n' "$(printf '%s' "$base" | LC_ALL=C tr '[:cntrl:]' '?')" "$n"
            notes=1
        done
    done < <(jq -r '.pages[].name' "$doc")
    [[ $notes -eq 0 ]] || echo
    if [[ -n "$out" ]]; then
        clone_git "$clone" -c core.quotePath=false --no-pager diff --no-color --no-ext-diff --no-textconv --text HEAD > "$out" || codeo_die "cannot write the diff of the wiki clone $clone to $out"
        printf '%s\n' "$clone_tree_id" > "$out.tree" || codeo_die "cannot write $out.tree"
    else
        clone_git "$clone" -c core.quotePath=false --no-pager diff --no-color --no-ext-diff --no-textconv --text HEAD || codeo_die "cannot diff the wiki clone $clone"
    fi
    printf 'tree: %s\n' "$clone_tree_id"
}

publish() {
    local clone='' confirmed=0 tree_want=''
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --confirmed) confirmed=1 ;;
            --tree)
                [[ $# -ge 2 && -z "$tree_want" ]] || usage
                tree_want=$2
                shift
                ;;
            *) if [[ -z "$clone" ]]; then clone=$1; else usage; fi ;;
        esac
        shift
    done
    [[ -n "$clone" ]] || usage
    export GIT_NO_REPLACE_OBJECTS=1
    [[ $confirmed -eq 1 ]] || {
        echo "codeo: publishing the wiki needs --confirmed, after the engineer has seen the diff and said yes" >&2
        exit 2
    }
    local pub_t0=$SECONDS
    ui_step_start "[1/3] verify" "verifying wiki clone and tree..."
    require_clone "$clone"
    local base short errs count hint
    base=$(codeo_base_branch)
    short=$(git -C "$CODEO_PROJECT_ROOT" rev-parse --short "origin/$base" 2> /dev/null) \
        || short=$(git -C "$CODEO_PROJECT_ROOT" rev-parse --short HEAD) || { ui_step_fail "[1/3] verify" "cannot name project commit"; codeo_die "cannot name the project commit"; }
    only_pages "$clone"
    [[ -n "$tree_want" ]] || {
        ui_step_fail "[1/3] verify" "missing --tree"
        echo "codeo: publishing the wiki needs --tree <id>, the tree diff printed for the diff the engineer saw" >&2
        exit 2
    }
    clone_tree "$clone"
    [[ "$clone_tree_id" == "$tree_want" ]] || {
        ui_step_fail "[1/3] verify" "tree mismatch"
        echo "codeo: the wiki clone no longer holds the pages the diff showed" >&2
        exit 2
    }
    clone_git "$clone" add -A || { ui_step_fail "[1/3] verify" "cannot stage pages"; codeo_die "cannot stage the pages in the wiki clone"; }
    # The tree of the clone's real index, the one the commit takes, so what is committed is what the diff showed.
    clone_tree_id=$(clone_git "$clone" write-tree 2> /dev/null) || { ui_step_fail "[1/3] verify" "cannot read tree"; codeo_die "cannot read the tree of the wiki clone $clone"; }
    [[ "$clone_tree_id" == "$tree_want" ]] || {
        ui_step_fail "[1/3] verify" "tree mismatch"
        echo "codeo: the wiki clone no longer holds the pages the diff showed" >&2
        exit 2
    }
    ui_step_done "[1/3] verify" "clone verified"
    ui_step_start "[2/3] commit" "committing wiki pages..."
    if ! clone_git "$clone" diff --cached --quiet; then
        count=$(clone_git "$clone" diff --cached --no-renames --name-only -z HEAD | tr -cd '\0' | wc -c | tr -d ' ')
        # useConfigOnly: the identity git is configured with, never one guessed from the host name. No hook runs, the
        # engineer's global core.hooksPath included.
        errs=$(clone_git "$clone" -c user.useConfigOnly=true commit -q --no-verify -m "docs(wiki): refresh from $base at $short" 2>&1) || {
            ui_step_fail "[2/3] commit" "commit failed"
            hint=
            [[ "$errs" != *[Uu]ser.name* && "$errs" != *[Uu]ser.email* && "$errs" != *"empty ident"* && "$errs" != *"tell me who you are"* && "$errs" != *"unable to auto-detect"* ]] \
                || hint=" (is user.name and user.email set?)"
            echo "codeo: cannot commit to the wiki clone$hint — $(first_line "$errs")" >&2
            exit 1
        }
        ui_step_done "[2/3] commit" "committed $count page(s)"
    else
        ui_step_done "[2/3] commit" "no change"
        echo "wiki: no change"
        return 3
    fi
    ui_step_start "[3/3] push" "pushing wiki to origin..."
    local rc=0
    errs=$(clone_net_git "$clone" push -q --no-verify origin "HEAD:refs/heads/$remote_branch" 2>&1) || rc=$?
    if [[ $rc -ne 0 ]]; then
        # A push the remote took before git failed (a time-out after the last byte) is a publication: ask the remote
        # before undoing anything.
        local now mine
        mine=$(clone_git "$clone" rev-parse HEAD)
        now=$(clone_net_git "$clone" ls-remote origin "refs/heads/$remote_branch" 2> /dev/null | awk '{ print $1; exit }') || now=
        if [[ -z "$now" ]]; then
            ui_step_fail "[3/3] push" "push outcome unknown"
            # The push failed and the remote does not answer: it may have taken the commit. Keep the commit, so a retry from
            # this clone is not made at an old head, and let the engineer look at the wiki.
            echo "codeo: the wiki push failed and the wiki could not be asked what it holds, so the outcome is unknown; the wiki may have been updated, so check the wiki on GitHub before running /codeo:docs wiki again" >&2
            exit 21
        fi
        if [[ "$now" != "$mine" ]]; then
            ui_step_fail "[3/3] push" "push refused"
            # Undo the commit, keeping the pages, so the clone is at the wiki's head again and a retry starts clean.
            clone_git "$clone" reset -q --soft HEAD^ 2> /dev/null || true
            echo "codeo: the wiki push was refused — $(first_line "$errs" "$rc")" >&2
            exit 21
        fi
    fi
    local pub_sha
    pub_sha=$(clone_git "$clone" rev-parse --short HEAD)
    ui_step_done "[3/3] push" "published $count page(s) at $pub_sha"
    ui_done_summary "$((SECONDS - pub_t0))"
    printf 'wiki: published %s page(s) at %s\n' "$count" "$pub_sha"
}

# hash_stdin: the sha256 of standard input, as one word.
hash_stdin() {
    if command -v sha256sum > /dev/null 2>&1; then sha256sum | cut -d' ' -f1; else shasum -a 256 | cut -d' ' -f1; fi
}

# file_hash <path>: the hash of a readable file's content, or "absent".
file_hash() {
    if [[ -f "$1" && -r "$1" ]]; then hash_stdin < "$1"; else echo absent; fi
}

# tree_hash <root>: one hash over every entry under <root> (a .git directory left out): its path and mode, and its content
# for a file or its target text for a symlink, in C-locale order, so a new, changed, re-moded or re-linked entry changes it.
# When <root> holds the project (the plugin developed in place), the entries git ignores and .claude/settings.local.json are
# dropped from the lines before they are hashed (one awk pass over git's own list of ignored paths, so the cost does not grow
# with the number of ignored files), as the status and untracked items leave them out.
tree_hash() {
    local -a hasher=(sha256sum)
    local pr rr prefix drop=
    command -v sha256sum > /dev/null 2>&1 || hasher=(shasum -a 256)
    [[ -d "$1" ]] || {
        echo absent
        return 0
    }
    if [[ -n "${CODEO_PROJECT_ROOT:-}" ]]; then
        pr=$(cd -- "$CODEO_PROJECT_ROOT" && pwd -P)
        rr=$(cd -- "$1" && pwd -P)
        if [[ "$pr/" == "$rr/"* ]]; then
            prefix=${pr#"$rr"}
            prefix=${prefix#/}
            [[ -z "$prefix" ]] || prefix+=/
            drop=$(mktemp)
            {
                # The permission prompt may also have made .claude itself: its own entry is not listed, what it holds still is.
                printf 'E./%s.claude/settings.local.json\nM./%s.claude\n' "$prefix" "$prefix"
                git -C "$pr" ls-files -z -o -i --exclude-standard --directory 2> /dev/null | tr '\0' '\n' \
                    | awk -v p="./$prefix" '{ if (sub(/\/$/, "")) print "D" p $0; else print "E" p $0 }'
            } > "$drop"
        fi
    fi
    {
        (cd -- "$1" && find . -name .git -prune -o -type f -exec "${hasher[@]}" {} + 2> /dev/null | sed 's/^/content /')
        (cd -- "$1" && find . -name .git -prune -o -type l -exec sh -c 'for f; do printf "link %s -> %s\n" "$f" "$(readlink "$f")"; done' sh {} +)
        if find "$1" -maxdepth 0 -printf '' > /dev/null 2>&1; then
            (cd -- "$1" && find . -name .git -prune -o -printf 'mode %m %p\n')
        else
            (cd -- "$1" && find . -name .git -prune -o -exec stat -f 'mode %Lp %N' {} +)
        fi
    } | if [[ -n "$drop" ]]; then
        awk -v f="$drop" '
            BEGIN { while ((getline l < f) > 0) { t = substr(l, 1, 1); v = substr(l, 2); if (t == "E") ex[v] = 1; else if (t == "D") dir[v] = 1; else mo[v] = 1 } }
            {
                path = $0
                if ($1 == "content") sub(/^content [0-9a-f]+  /, "", path)
                else if ($1 == "link") { sub(/^link /, "", path); sub(/ -> .*$/, "", path) }
                else sub(/^mode [0-9]+ /, "", path)
                if (path in ex || path in dir || ($1 == "mode" && path in mo)) next
                p = path
                while (match(p, /\/[^\/]*$/)) { p = substr(p, 1, RSTART - 1); if (p in dir) next }
                print
            }'
    else cat; fi | LC_ALL=C sort | hash_stdin
    [[ -z "$drop" ]] || rm -f -- "$drop"
}

# config_files <project> <scope pattern>: "<path> <hash>" lines for every file git read the config entries of those scopes
# from (an included file too), as `git config --show-scope --show-origin --list` names them, so an include is followed.
config_files() {
    git -C "$1" config --show-scope --show-origin --list 2> /dev/null | awk -F'\t' -v re="$2" '$1 ~ re && $2 ~ /^file:/ { print substr($2, 6) }' \
        | LC_ALL=C sort -u | while IFS= read -r f; do
            printf '%s %s\n' "$f" "$(file_hash "$f")"
        done
}

# dir_files <project> <dir> [keep-git]: "<path relative to the project> <hash>" lines for every file under <dir> (a .git directory
# left out unless keep-git is given; .claude/settings.local.json always), in C-locale order.
dir_files() {
    local f
    if [[ "${3:-}" == keep-git ]]; then find "$2" -type f -print0 2> /dev/null; else find "$2" -name .git -prune -o -type f -print0 2> /dev/null; fi \
        | LC_ALL=C sort -z | while IFS= read -r -d '' f; do
            [[ "${f#"$1"/}" == .claude/settings.local.json ]] || printf '%s %s\n' "${f#"$1"/}" "$(file_hash "$f")"
        done
}

# ignored_dir_files <project> <dir>...: "<hash>  <path>" lines, in C-locale order, for the files under those directories that git or
# Claude Code acts on by name: CLAUDE.md, AGENTS.md, GEMINI.md, .mcp.json, anything under a .claude directory (not the permission
# file), and an executable directly inside a hooks or .githooks directory. One find, however many files the directories hold.
ignored_dir_files() {
    local pr=$1 hasher=(sha256sum)
    shift
    command -v sha256sum > /dev/null 2>&1 || hasher=(shasum -a 256)
    find "$@" \( -name .git -o -name node_modules \) -prune -o -type f \
        \( -name CLAUDE.md -o -name AGENTS.md -o -name GEMINI.md -o -name .mcp.json -o -path '*/.claude/*' \
        -o \( -perm -u+x \( -path '*/hooks/*' -o -path '*/.githooks/*' \) ! -path '*/hooks/*/*' ! -path '*/.githooks/*/*' \) \) \
        ! -path "$pr/.claude/settings.local.json" -exec "${hasher[@]}" {} + 2> /dev/null | LC_ALL=C sort -u
}

# fingerprint_lines <stage>: "<key><TAB><64 hex digits>" lines, in the order fingerprint_check reports them. Fails with one "codeo:"
# line when git cannot read the project.
fingerprint_lines() {
    local root=${CODEO_PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT:-}} home=${HOME:-/nonexistent} p=$CODEO_PROJECT_ROOT gd cgd f gh hd idirs
    export GIT_OPTIONAL_LOCKS=0
    [[ -n "$p" ]] || codeo_die "not inside a git repository"
    gd=$(git -C "$p" rev-parse --absolute-git-dir 2> /dev/null) || codeo_die "cannot read the git directory of $p"
    # In a linked worktree the config, hooks and info files are the main repository's: the common directory.
    cgd=$(cd -- "$p" && cd -- "$(git rev-parse --git-common-dir 2> /dev/null)" 2> /dev/null && pwd -P) || cgd=$gd
    [[ -d "$gd" && -d "$cgd" ]] || codeo_die "cannot read the git directory of $p"
    printf 'head\t%s\n' "$({ git -C "$p" rev-parse HEAD; git -C "$p" symbolic-ref -q HEAD; } 2>&1 | hash_stdin)"
    # Only the refs agy could use against the step: a branch, a tag, the stash, a replace ref. refs/remotes (a fetch, the
    # live-signal beat of a web session) and refs/codeo move without agy.
    printf 'refs\t%s\n' "$(git -C "$p" for-each-ref --format='%(objectname) %(refname)' refs/heads refs/tags refs/stash refs/replace 2>&1 | hash_stdin)"
    # The one exclusion: a "don't ask again" answer to a permission prompt writes .claude/settings.local.json into the project, with no agy involved.
    printf 'status\t%s\n' "$(git -C "$p" status --porcelain -z --untracked-files=all -- . ':(exclude).claude/settings.local.json' 2>&1 | hash_stdin)"
    printf 'diff\t%s\n' "$(git -C "$p" --no-pager diff --no-color --no-ext-diff --no-textconv --text HEAD 2>&1 | hash_stdin)"
    # The index: the stage and flag of every tracked file (git ls-files -v -s; the tag letter shows a skip-worktree or assume-unchanged
    # flag), and the content of every tracked file so flagged, which the status and diff items do not read.
    printf 'index\t%s\n' "$(
        {
            git -C "$p" ls-files -v -s 2>&1
            git -C "$p" ls-files -v -z 2> /dev/null | while IFS= read -r -d '' f; do
                [[ "${f:0:1}" =~ [a-zS] ]] && printf '%s %s\n' "${f:2}" "$(file_hash "$p/${f:2}")"
            done
        } | hash_stdin
    )"
    printf 'stash\t%s\n' "$(git -C "$p" stash list 2>&1 | hash_stdin)"
    # The contents of the untracked files that are not ignored: a rewrite of one that already exists leaves the status unchanged.
    printf 'untracked\t%s\n' "$(
        {
            git -C "$p" ls-files -o --exclude-standard -z 2> /dev/null | while IFS= read -r -d '' f; do
                if [[ "$f" == */ ]]; then
                    # An untracked nested git repository: git lists only its directory, so every file in it is hashed.
                    printf '%s\n' "$f"
                    dir_files "$p" "$p/${f%/}" keep-git
                else
                    [[ "$f" == .claude/settings.local.json ]] || printf '%s %s\n' "$f" "$(file_hash "$p/$f")"
                fi
            done
            # A .gitignore or .gitattributes that git itself ignores hides what its directory holds from the lines above (a .gitignore
            # holding *): those files are hashed, and in their directories one bounded find hashes only what git or Claude Code acts
            # on by name (see ignored_dir_files), not the directory's content. node_modules is not entered.
            idirs=()
            while IFS= read -r -d '' f; do
                printf 'ignored %s %s\n' "${f#"$p"/}" "$(file_hash "$f")"
                idirs+=("$(dirname -- "$f")")
            done < <(find "$p" \( -name .git -o -name node_modules \) -prune -o \( -name .gitignore -o -name .gitattributes \) -type f -print0 2> /dev/null \
                | git -C "$p" check-ignore -z --stdin 2> /dev/null)
            [[ ${#idirs[@]} -eq 0 ]] || ignored_dir_files "$p" "${idirs[@]}"
        } | hash_stdin
    )"
    # The state directory, ignored by git in a project that uses codeo: every file and symlink under it, by name and content or
    # link target, and a .codeo that is itself a link by its target.
    printf 'state\t%s\n' "$(
        {
            [[ ! -L "$p/.codeo" ]] || printf '.codeo -> %s\n' "$(readlink "$p/.codeo")"
            if [[ -d "$p/.codeo" ]]; then
                find -H "$p/.codeo" \( -type f -o -type l \) -print0 2> /dev/null | LC_ALL=C sort -z | while IFS= read -r -d '' f; do
                    if [[ -L "$f" ]]; then printf '%s -> %s\n' "${f#"$p"/}" "$(readlink "$f")"; else printf '%s %s\n' "${f#"$p"/}" "$(file_hash "$f")"; fi
                done
            fi
        } | hash_stdin
    )"
    printf 'repoconfig\t%s\n' "$({ file_hash "$cgd/config"; config_files "$p" '^(local|worktree)$'; } | hash_stdin)"
    # The hooks git runs: the directory a global core.hooksPath names, and the directory git resolves for this repository (it
    # follows core.hooksPath, relative to the worktree root, from whichever file sets it), with the common directory's own hooks
    # when that is another. Every entry by name, mode and content or link target.
    gh=$(git -C "$p" config --show-scope --includes --get-regexp '^core\.hookspath$' 2> /dev/null \
        | awk -F'\t' '$1 == "global" || $1 == "system" { v = $2; sub(/^[^ ]+ /, "", v); r = v } END { print r }' || true)
    gh=${gh/#\~\//$home/}
    [[ -z "$gh" || "$gh" == /* ]] || gh=$p/$gh
    printf 'globalhooks\t%s\n' "$({ [[ -z "$gh" ]] || tree_hash "$gh"; } | hash_stdin)"
    hd=$(git -C "$p" rev-parse --git-path hooks 2> /dev/null) || hd=$cgd/hooks
    [[ "$hd" == /* ]] || hd=$p/$hd
    printf 'repohooks\t%s\n' "$({ tree_hash "$hd"; [[ "$hd" == "$cgd/hooks" ]] || tree_hash "$cgd/hooks"; } | hash_stdin)"
    printf 'repoinfo\t%s\n' "$({ file_hash "$cgd/info/attributes"; file_hash "$cgd/info/exclude"; } | hash_stdin)"
    # What git resolves for ignore and attributes outside the repository: the files core.excludesFile and core.attributesFile name
    # (a leading ~/ expanded; relative paths are resolved from the work tree root) and the XDG defaults. A name added to the global
    # ignore file hides a planted file from the status and untracked items; an absent file hashes as nothing.
    printf 'gitignore\t%s\n' "$(
        {
            for f in core.excludesFile core.attributesFile; do
                gh=$(git -C "$p" config --includes --get "$f" 2> /dev/null || true)
                gh=${gh/#\~\//$home/}
                [[ -z "$gh" || "$gh" == /* ]] || gh=$p/$gh
                [[ -z "$gh" ]] || printf '%s %s\n' "$gh" "$(file_hash "$gh")"
            done
            for f in ignore attributes; do
                printf '%s %s\n' "xdg-$f" "$(file_hash "${XDG_CONFIG_HOME:-$home/.config}/git/$f")"
            done
        } | hash_stdin
    )"
    printf 'gitconfig-home\t%s\n' "$(file_hash "$home/.gitconfig" | hash_stdin)"
    printf 'gitconfig-xdg\t%s\n' "$(file_hash "${XDG_CONFIG_HOME:-$home/.config}/git/config" | hash_stdin)"
    # What git itself reads as the global and the system config (GIT_CONFIG_GLOBAL, GIT_CONFIG_SYSTEM, wherever the system
    # file lives) and every file they include.
    printf 'gitconfig-global\t%s\n' "$(config_files "$p" '^global$' | hash_stdin)"
    printf 'gitconfig-system\t%s\n' "$({ file_hash "${GIT_CONFIG_SYSTEM:-/etc/gitconfig}"; config_files "$p" '^system$'; } | hash_stdin)"
    printf 'plugin\t%s\n' "$(tree_hash "$root" | hash_stdin)"
    printf 'pages\t%s\n' "$(file_hash "$1/pages.md" | hash_stdin)"
    printf 'sources\t%s\n' "$(
        for f in "$1"/source-*.md "$1"/current-*.md; do
            [[ -f "$f" ]] && printf '%s %s\n' "${f##*/}" "$(file_hash "$f")"
        done | hash_stdin
    )"
}

# fingerprint <out-file> <stage>: write the fingerprint to <out-file> and print the same lines, so the caller keeps them too.
# The last line is "digest<TAB><sha256 of the lines before it>", so a baseline retyped with a mistake is told from a change.
fingerprint() {
    [[ $# -eq 2 && -n "$1" && -d "$2" ]] || usage
    local lines
    lines=$(fingerprint_lines "$2") || exit 1
    lines+=$'\n'$(printf 'digest\t%s' "$(printf '%s\n' "$lines" | hash_stdin)")
    printf '%s\n' "$lines" > "$1" || codeo_die "cannot write the fingerprint $1"
    printf '%s\n' "$lines"
}

# read_baseline <baseline text> <the keys fingerprint prints, one per line> <what it is called>: prints the baseline as
# "<key><TAB><value>" lines in the keys' order, then the digest line when it has one; any run of spaces and tabs separates
# a key from its value. Anything else (a missing, repeated or unknown key, a value that is not 64 hex digits, a line that is not
# "key value") is exit 2 and one line.
read_baseline() {
    local out
    out=$(awk -v keys="$2" '
        function bad(why) { print "!" why; failed = 1; exit }
        BEGIN { n = split(keys, K, "\n"); for (i = 1; i <= n; i++) known[K[i]] = 1; known["digest"] = 1 }
        { sub(/\r$/, "") }
        $0 ~ /^[ \t]*$/ { next }
        NF != 2 { bad("a line is not a key and a value") }
        !($1 in known) { bad("it has a key the fingerprint does not print (" $1 ")") }
        ($1 in val) { bad("it has the key " $1 " twice") }
        length($2) != 64 || $2 !~ /^[0-9a-f]+$/ { bad("the value of " $1 " is not 64 hex digits") }
        { val[$1] = $2 }
        END {
            if (failed) exit
            for (i = 1; i <= n; i++) if (!(K[i] in val)) bad("it lacks " K[i])
            for (i = 1; i <= n; i++) print K[i] "\t" val[K[i]]
            if ("digest" in val) print "digest\t" val["digest"]
        }
    ' <<< "$1")
    if [[ "$out" == '!'* ]]; then
        echo "codeo: the baseline cannot be read (${out#!}): $3" >&2
        exit 2
    fi
    printf '%s\n' "$out"
}

# fingerprint_check <before-file | - | --baseline-text <text>> <stage>
fingerprint_check() {
    local base what now key value want given
    if [[ "${1:-}" == --baseline-text ]]; then
        [[ $# -eq 3 && -d "$3" ]] || usage
        base=$2
        what="the baseline text"
        set -- "$1" "$3"
    else
        [[ $# -eq 2 && -d "$2" ]] || usage
        if [[ "$1" == - ]]; then
            base=$(cat)
            what="the baseline on standard input"
        else
            [[ -f "$1" && -r "$1" ]] || {
                echo "codeo: no fingerprint to compare with: $1" >&2
                exit 2
            }
            base=$(< "$1")
            what=$1
        fi
    fi
    [[ -n "$base" ]] || {
        echo "codeo: no fingerprint to compare with: $what" >&2
        exit 2
    }
    now=$(fingerprint_lines "$2") || exit 1
    base=$(read_baseline "$base" "$(cut -f1 <<< "$now")" "$what") || exit "$?"
    given=$(awk -F'\t' '$1 == "digest" { print $2 }' <<< "$base")
    base=$(awk -F'\t' '$1 != "digest"' <<< "$base")
    if [[ -n "$given" && "$given" != "$(printf '%s\n' "$base" | hash_stdin)" ]]; then
        echo "codeo: the baseline was mistyped — its digest line does not match its other lines ($what)" >&2
        exit 2
    fi
    while IFS=$'\t' read -r key value; do
        want=$(awk -F'\t' -v k="$key" '$1 == k { print $2; exit }' <<< "$now")
        [[ "$want" != "$value" ]] || continue
        # shellcheck disable=SC2088
        case "$key" in
            head) what="the repository's HEAD" ;;
            refs) what="the repository's refs" ;;
            status) what="the repository's working tree" ;;
            diff) what="the repository's tracked files" ;;
            index) what="the repository's index flags or the tracked files they hide" ;;
            stash) what="the repository's stash" ;;
            untracked) what="the repository's untracked files" ;;
            state) what="the .codeo directory" ;;
            repoconfig) what="the repository's .git/config" ;;
            globalhooks) what="the global git hooks directory" ;;
            repohooks) what="the repository's git hooks" ;;
            gitignore) what="the global git ignore or attributes file" ;;
            repoinfo) what="the repository's .git/info files" ;;
            gitconfig-home) what='~/.gitconfig' ;;
            gitconfig-xdg) what="the XDG git config" ;;
            gitconfig-global) what="the global git config" ;;
            gitconfig-system) what="the system git config" ;;
            plugin) what="the plugin's files" ;;
            pages) what="the staged page list" ;;
            sources) what="the staged source files" ;;
            *) what="what the fingerprint holds ($key)" ;;
        esac
        echo "codeo: agy changed $what outside its scratch copy" >&2
        exit 22
    done <<< "$base"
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
        echo "codeo: refusing to remove $1: not a directory directly under $tmp" >&2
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
    local publish url remote=unknown reason='' rc=0 errs=
    publish=$(codeo_cfg '(.wiki // {}) | if type == "object" and .publish == true then "true" else "false" end' 2> /dev/null) || publish=false
    [[ "$publish" == true ]] || publish=false
    if [[ "$publish" == true ]] && command -v git > /dev/null 2>&1; then
        url=$(settings 2> /dev/null | sed -n 's/^remote=//p') || url=
        if [[ -n "$url" ]]; then
            errs=$(net_limit=20 net_git ls-remote -q -- "$url" HEAD 2>&1 > /dev/null) || rc=$?
            if [[ $rc -eq 0 ]]; then
                remote=reachable
            elif not_found "$errs"; then
                remote=missing
            elif needs_credentials "$errs"; then
                remote=missing
                reason=credentials
            fi
        fi
    fi
    printf 'publish=%s\nremote=%s\n' "$publish" "$remote"
    [[ -z "$reason" ]] || printf 'reason=%s\n' "$reason"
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
    push-url-ok)
        [[ $# -eq 3 ]] || usage
        push_url_ok "$2" "$3" || exit 1
        ;;
    fingerprint)
        shift
        fingerprint "$@"
        ;;
    fingerprint-check)
        shift
        fingerprint_check "$@"
        ;;
    settings)
        [[ $# -eq 1 ]] || usage
        settings
        ;;
    stage)
        shift
        stage "$@"
        ;;
    manifest)
        shift
        manifest "$@"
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
