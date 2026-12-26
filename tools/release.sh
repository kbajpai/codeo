#!/usr/bin/env bash
# Cuts a release of this repository: prepares the release commit, then publishes the tag.
# This repository only, not part of the shipped plugin scripts. Run it from any directory; it works at
# the repository root. The owner, repository and base branch come from .codeo/config.json.
#
#   release.sh prepare vX.Y.Z [--date YYYY-MM-DD]
#       On branch release/vX.Y.Z, refuses unless the tree is clean, the tag is absent locally and on
#       origin, plugin.json, plugin.ref and the template CODEO_VERSION/.TH lines agree, and vX.Y.Z is
#       higher than the current version. Writes nothing when it refuses.
#       Otherwise bumps the versions, assembles the changelog, refreshes the man page embedded in the template
#       codeo (tools/man-embed.sh), then stamps and regenerates the container files and SHA256SUMS.
#   release.sh publish vX.Y.Z [--commit <sha>] [--verified-tree <tree-sha>] [--dry-run] [--yes]
#       From a clean clone of origin at its tip, which must be the release commit (or --commit, an ancestor of
#       origin/<base>; publish refuses naming --commit when other commits have merged after the release commit):
#       checks agreement, SHA256SUMS and the suite (or verifies HEAD^{tree} equals --verified-tree when an
#       upstream gate run already validated that exact tree), prints the release summary (commit SHA, tag,
#       covered files and checksums), prompts once ([y/N]) on an interactive terminal (unless --yes is given),
#       then tags, pushes, creates the GitHub Release, verifies the tag, release view and published files, and
#       removes any clean linked release/vX.Y.Z worktree. --dry-run runs every check and prints what it would
#       run without prompting. Never moves the tag.
#       The release pull request reaches origin/<base> as one commit (a squash merge or a merge commit): publish takes
#       the first commit of the release version as the release commit, so a rebase merge that lands several commits
#       needs --commit <the last of them>.
#   release.sh -h | --help
#       Prints this text.
#
# Exit codes: 0 done, 1 a refusal (nothing changed), 2 a usage error. Results go to stdout, refusals
# and errors to stderr, one "release:" line each.
#
# Environment (for the tests):
#   CODEO_RELEASE_TEST_CMD   the suite command publish runs in the clean clone (default: bash tests/run.sh)
#   CODEO_RELEASE_RAW_BASE   where publish fetches the tag's files from (default:
#                            https://raw.githubusercontent.com/<owner>/<repo>)
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=$(cd "$script_dir/.." && pwd)
# shellcheck source=../lib/version.sh
source "$root/lib/version.sh"
# shellcheck source=../lib/ui.sh
source "$root/lib/ui.sh"

rel_cap_out=""
rel_cap_err=""
rel_ui_cleanup() {
    ui_cleanup
    rm -f ${rel_cap_out:+"$rel_cap_out"} ${rel_cap_err:+"$rel_cap_err"}
    rel_cap_out=""
    rel_cap_err=""
}
trap 'rel_ui_cleanup' EXIT
trap 'rel_ui_cleanup; exit 130' INT
trap 'rel_ui_cleanup; exit 143' TERM

# rel_capture <cmd...>: run <cmd...> capturing stdout and stderr into rel_cap_out/rel_cap_err so
# output never collides with an active TTY spinner. Returns the exact exit code of <cmd...>.
rel_capture() {
    local rc=0
    rm -f ${rel_cap_out:+"$rel_cap_out"} ${rel_cap_err:+"$rel_cap_err"}
    rel_cap_out=$(mktemp "${TMPDIR:-/tmp}/codeo-rel-out.XXXXXX")
    rel_cap_err=$(mktemp "${TMPDIR:-/tmp}/codeo-rel-err.XXXXXX")
    "$@" >"$rel_cap_out" 2>"$rel_cap_err" || rc=$?
    return "$rc"
}

# rel_replay: replay captured stdout/stderr (after spinner has stopped) and remove the capture files.
rel_replay() {
    [[ -z $rel_cap_out || ! -s $rel_cap_out ]] || cat "$rel_cap_out"
    [[ -z $rel_cap_err || ! -s $rel_cap_err ]] || cat "$rel_cap_err" >&2
    rm -f ${rel_cap_out:+"$rel_cap_out"} ${rel_cap_err:+"$rel_cap_err"}
    rel_cap_out=""
    rel_cap_err=""
}

# rel_fail_passthrough <rc>: settle active step, replay captured stdout/stderr verbatim, and exit <rc>
# without adding an extra "release:" line (preserves exact non-TTY stderr and exit codes).
rel_fail_passthrough() {
    local rc=$1
    if [[ -n ${_ui_step_tag:-} ]]; then
        ui_step_fail "$_ui_step_tag" "failed (exit $rc)"
    else
        ui_spin_stop
    fi
    rel_replay
    exit "$rc"
}

usage_text() {
    cat <<'USAGE'
usage: release.sh prepare vX.Y.Z [--date YYYY-MM-DD]
       release.sh publish vX.Y.Z [--commit <sha>] [--verified-tree <tree-sha>] [--dry-run] [--yes]
       release.sh pin-sha vX.Y.Z
       release.sh -h | --help

  prepare   on branch release/vX.Y.Z, check the refusals and prepare the release commit
  publish   verify, confirm, tag, publish and verify the merged release (--dry-run proves it without pushing)
  pin-sha   record the published tag's commit SHA in .codeo/config.json plugin.sha

Environment:
  CODEO_RELEASE_TEST_CMD   suite command publish runs in the clean clone (default: bash tests/run.sh)
  CODEO_RELEASE_RAW_BASE   where publish fetches the tag's files from
                           (default: https://raw.githubusercontent.com/<owner>/<repo>)
  CODEO_RELEASE_CONFIRM    when set to 1, force the interactive [y/N] prompt even without a TTY (unless --yes)

Exit codes: 0 done, 1 a refusal (nothing changed), 2 a usage error.
USAGE
}

usage() { usage_text; }

die() {
    if [[ -n ${_ui_step_tag:-} ]]; then
        ui_step_fail "$_ui_step_tag" "$*"
    else
        ui_spin_stop
    fi
    echo "release: $*" >&2
    exit 1
}

usage_error() {
    echo "release: $*" >&2
    echo "usage: release.sh prepare vX.Y.Z [--date YYYY-MM-DD] | release.sh publish vX.Y.Z [--commit <sha>] [--verified-tree <tree-sha>] [--dry-run] [--yes] | release.sh pin-sha vX.Y.Z" >&2
    exit 2
}

version_re='^v[0-9]+\.[0-9]+\.[0-9]+$'
date_re='^[0-9]{4}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$'

config=.codeo/config.json
tpl_script=templates/containers/.devcontainer/codeo
tpl_man=templates/containers/.devcontainer/codeo.1
rendered_script=.devcontainer/codeo
rendered_man=.devcontainer/codeo.1

# Sets owner, repo_name and base_branch from .codeo/config.json in the current directory.
read_config() {
    [[ -f $config ]] || die "no $config here"
    jq -e . "$config" >/dev/null 2>&1 || die "cannot read $config"
    owner=$(jq -er '.repo.owner' "$config") || die "$config has no repo.owner"
    repo_name=$(jq -er '.repo.name' "$config") || die "$config has no repo.name"
    base_branch=$(jq -er '.baseBranch' "$config") || die "$config has no baseBranch"
}

# read_versions [dir]   sets plugin_ver, pin_ver (plugin.ref without its v), script_ver and
# rendered_script_ver (CODEO_VERSION of the template and rendered codeo), man_ver and rendered_man_ver
# (the .TH versions of the template and rendered codeo.1). All are without a v; an unreadable one is empty.
read_versions() {
    local dir=${1:-.} f
    for f in "$tpl_script" "$rendered_script" "$tpl_man" "$rendered_man"; do
        [[ -r $dir/$f ]] || die "cannot read $dir/$f"
    done
    plugin_ver=$(jq -r '.version // ""' "$dir/.claude-plugin/plugin.json") ||
        die "cannot read $dir/.claude-plugin/plugin.json"
    root_plugin_ver=
    if [[ -f $dir/plugin.json ]]; then
        root_plugin_ver=$(jq -r '.version // ""' "$dir/plugin.json") ||
            die "cannot read $dir/plugin.json"
    fi
    pin_ver=$(jq -r '.plugin.ref // ""' "$dir/$config") || die "cannot read $dir/$config"
    pin_ver=${pin_ver#v}
    script_ver=$(sed -n 's/^CODEO_VERSION=//p' "$dir/$tpl_script" | head -n 1)
    rendered_script_ver=$(sed -n 's/^CODEO_VERSION=//p' "$dir/$rendered_script" | head -n 1)
    man_ver=$(sed -n 's/^\.TH [^"]*"[^"]*" "codeo \([^"]*\)".*/\1/p' "$dir/$tpl_man" | head -n 1)
    rendered_man_ver=$(sed -n 's/^\.TH [^"]*"[^"]*" "codeo \([^"]*\)".*/\1/p' "$dir/$rendered_man" | head -n 1)
}

# check_agreement [dir]   refuses (exit 1) unless plugin.json, plugin.ref and the CODEO_VERSION and .TH
# versions all name the same version.
check_agreement() {
    local dir=${1:-.}
    read_versions "$dir"
    if [[ -n $root_plugin_ver && $root_plugin_ver != "$plugin_ver" ]]; then
        die "plugin.json version $root_plugin_ver and .claude-plugin/plugin.json version $plugin_ver disagree"
    fi
    if [[ $plugin_ver != "$pin_ver" ]]; then
        die "plugin.json version $plugin_ver and $config plugin.ref $pin_ver disagree"
    fi
    local pair file ver
    for pair in "$tpl_script:$script_ver" "$rendered_script:$rendered_script_ver" \
        "$tpl_man:$man_ver" "$rendered_man:$rendered_man_ver"; do
        file=${pair%%:*} ver=${pair#*:}
        if [[ $ver != "$plugin_ver" ]]; then
            die "$file names version [$ver] but plugin.json says $plugin_ver"
        fi
    done
}

# check_single_key <file> <key> <path>   refuses (exit 1) unless <key> occurs exactly once in <file>, counted both in the
# parsed JSON (any depth) and in the raw text (jq collapses a key written twice in one object), and that one sits at <path>
# (a jq path such as .plugin.ref) holding a string.
check_single_key() {
    local file=$1 key=$2 path=$3 parsed raw n
    parsed=$(jq --arg k "$key" '[.. | objects | select(has($k))] | length' "$file") || die "could not read $file"
    raw=$({ grep -o "\"$key\"[[:space:]]*:" "$file" || true; } | wc -l | tr -d '[:space:]')
    n=$(( raw > parsed ? raw : parsed ))
    if [[ $n != 1 ]]; then
        die "$file has $n \"$key\" keys, expected exactly one"
    fi
    jq -e "$path | strings" "$file" >/dev/null 2>&1 || die "$file has \"$key\" but not as a string at $path"
}

# keep_mode <new> <file>   writes <new> over <file> and removes <new>. cat into the existing file keeps its inode and so
# its mode (a launcher stays executable); mv would leave the umask mode, and the GNU-only ways of copying a mode are out.
keep_mode() {
    cat "$1" > "$2" && rm -f "$1"
}

# set_key <file> <path> <value>   sets <path> in <file> to the string <value> with jq, through <file>.new.
set_key() {
    jq --arg v "$3" "$2 = \$v" "$1" > "$1.new" && keep_mode "$1.new" "$1" || { rm -f "$1.new"; die "could not set $2 in $1"; }
}

# move_versions <version-without-v> <date>   after checking that each key occurs exactly once, rewrites the plugin version
# and plugin.ref with jq (removing plugin.sha, which named the old tag) and, in the two templates,
# the CODEO_VERSION line and the .TH line (date and version), each by an anchored sed on that one line, then
# reads them back. The rendered copies follow from containers.sh --force.
move_versions() {
    local ver=$1 date=$2 f
    check_single_key .claude-plugin/plugin.json version .version
    if [[ -f plugin.json ]]; then
        check_single_key plugin.json version .version
    fi
    check_single_key "$config" ref .plugin.ref
    set_key .claude-plugin/plugin.json .version "$ver"
    if [[ -f plugin.json ]]; then
        set_key plugin.json .version "$ver"
    fi
    set_key "$config" .plugin.ref "v$ver"
    if [[ $(jq ".plugin | objects | has(\"sha\")" "$config") == true ]]; then
        jq "del(.plugin.sha)" "$config" > "$config.new" && keep_mode "$config.new" "$config" || { rm -f "$config.new"; die "could not remove plugin.sha from $config"; }
    fi
    if ! { sed -E "s/^CODEO_VERSION=.*/CODEO_VERSION=$ver/" "$tpl_script" > "$tpl_script.new" && keep_mode "$tpl_script.new" "$tpl_script"; }; then
        rm -f "$tpl_script.new"
        die "could not edit $tpl_script"
    fi
    if ! { sed -E "s/^(\.TH CODEO [^ ]+ )\"[^\"]*\" \"codeo [^\"]*\"/\1\"$date\" \"codeo $ver\"/" "$tpl_man" > "$tpl_man.new" && keep_mode "$tpl_man.new" "$tpl_man"; }; then
        rm -f "$tpl_man.new"
        die "could not edit $tpl_man"
    fi
    read_versions .
    [[ $plugin_ver == "$ver" && $pin_ver == "$ver" && $script_ver == "$ver" && $man_ver == "$ver" ]] ||
        die "the version edits did not stick (plugin $plugin_ver, ref $pin_ver, $tpl_script $script_ver, $tpl_man $man_ver)"
}

# The files SHA256SUMS covers: the nine that codeo update downloads (a test keeps this equal to its list)
# plus install.sh.
COVERED=(.devcontainer/codeo .devcontainer/codeo-container.sh .devcontainer/codeo-host.sh .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo-track.sh .devcontainer/codeo-worktree.sh
    .devcontainer/codeo.1 .sbx/codeo-sandbox.sh install.sh)

# sha256_of_stdin   the bare SHA-256 hash of stdin, by the GNU hash tool or else shasum (stock macOS has only shasum).
sha256_of_stdin() {
    local out
    if command -v sha256sum >/dev/null 2>&1; then # gnu-free: ok
        out=$(sha256sum) || return 1 # gnu-free: ok
    elif command -v shasum >/dev/null 2>&1; then
        out=$(shasum -a 256) || return 1
    else
        die "need sha256sum or shasum to hash files" # gnu-free: ok
    fi
    printf '%s\n' "${out%% *}"
}

# sha256_of <file>   the bare SHA-256 hash of a file.
sha256_of() { sha256_of_stdin < "$1"; }

# write_sums   writes SHA256SUMS in the current directory from COVERED, LC_ALL=C sorted, in the GNU tool's format.
write_sums() {
    local path hash
    : > SHA256SUMS
    while IFS= read -r path; do
        hash=$(sha256_of "$path") || die "cannot hash $path"
        printf '%s  %s\n' "$hash" "$path" >> SHA256SUMS
    done < <(printf '%s\n' "${COVERED[@]}" | LC_ALL=C sort)
}

# check_sums <dir>   refuses (exit 1) unless <dir>/SHA256SUMS lists exactly the COVERED paths and every
# listed hash matches the file in <dir>.
check_sums() {
    local dir=$1 listed want hash path
    [[ -f $dir/SHA256SUMS ]] || die "no SHA256SUMS in $dir"
    listed=$(sed 's/^[0-9a-f]*  //' "$dir/SHA256SUMS" | LC_ALL=C sort)
    want=$(printf '%s\n' "${COVERED[@]}" | LC_ALL=C sort)
    [[ $listed == "$want" ]] || die "SHA256SUMS does not list exactly the covered files"
    while read -r hash path; do
        [[ -f $dir/$path && $(sha256_of "$dir/$path") == "$hash" ]] || die "SHA256SUMS does not match the files in $dir"
    done < "$dir/SHA256SUMS"
}

# check_tag_absent <tag>   refuses (exit 1) when the tag exists locally or on origin, or origin cannot be reached.
check_tag_absent() {
    local tag=$1 ls_rc=0
    if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
        die "tag $tag already exists locally"
    fi
    git ls-remote --exit-code --tags origin "refs/tags/$tag" >/dev/null 2>&1 || ls_rc=$?
    case $ls_rc in
    0) die "tag $tag already exists on origin" ;;
    2) ;;
    *) die "cannot reach origin to check for tag $tag" ;;
    esac
}

# restore_tree   puts the tree back at its starting commit: the clean-tree preflight guarantees no untracked file
# existed before the first write, so removing every untracked file is exact.
restore_tree() {
    rm -f SHA256SUMS
    git reset -q --hard HEAD || true
    git clean -fdq || true
}

# containers_supports_stamp: exit 0 when scripts/containers.sh has a `--stamp` case arm, 1 otherwise.
# Matches a line that is only a case pattern (optionally `-x | --stamp | -y`) ending in `)`, so a
# comment or a usage message that merely mentions --stamp does not count.
containers_supports_stamp() {
    grep -Eq '^[[:space:]]*(-[-[:alnum:]]+[[:space:]]*\|[[:space:]]*)*--stamp([[:space:]]*\|[[:space:]]*-[-[:alnum:]]+)*[[:space:]]*\)' scripts/containers.sh
}

# prepare <tag> <date>
cmd_prepare() {
    local tag=$1 date=$2 current prep_t0=$SECONDS rc=0
    cd "$root"
    ui_step_start "[1/5] preflight" "checking branch, tag, and version agreement..."
    read_config
    [[ -z $(git status --porcelain) ]] || die "the working tree is not clean"
    [[ $(git rev-parse --abbrev-ref HEAD) == "release/$tag" ]] || die "not on branch release/$tag"
    check_tag_absent "$tag"
    check_agreement .
    current=$plugin_ver
    [[ $(codeo_version_cmp "${tag#v}" "$current") == 1 ]] || die "$tag is not higher than the current version $current"
    ui_step_done "[1/5] preflight" "ready to bump $current -> ${tag#v}"

    # From the first write on, any failure puts the tree back.
    trap 'rc=$?; rel_ui_cleanup; if ((rc != 0)); then restore_tree; fi' EXIT
    ui_step_start "[2/5] versions" "bumping version files to $tag..."
    move_versions "${tag#v}" "$date"
    ui_step_done "[2/5] versions" "bumped to $tag"

    ui_step_start "[3/5] changelog" "assembling changelog and embedding man page..."
    rc=0
    rel_capture bash tools/changelog.sh assemble "$tag" "$date" || rc=$?
    ((rc == 0)) || rel_fail_passthrough "$rc"
    local cl_out="" cl_err=""
    cl_out=$(cat "$rel_cap_out" 2>/dev/null || true)
    cl_err=$(cat "$rel_cap_err" 2>/dev/null || true)
    rm -f ${rel_cap_out:+"$rel_cap_out"} ${rel_cap_err:+"$rel_cap_err"}
    rel_cap_out="" rel_cap_err=""
    # The embedded man page carries the .TH line move_versions just bumped; the stamp hashes the result.
    bash tools/man-embed.sh >/dev/null 2>&1 || die "could not refresh the man page embedded in the codeo template"
    ui_step_done "[3/5] changelog" "assembled"
    [[ -z $cl_out ]] || printf '%s\n' "$cl_out"
    [[ -z $cl_err ]] || printf '%s\n' "$cl_err" >&2

    ui_step_start "[4/5] containers" "stamping, rendering, and verifying templates..."
    local st_out="" st_err="" fc_out="" fc_err=""
    if containers_supports_stamp; then
        rc=0
        rel_capture bash scripts/containers.sh --stamp || rc=$?
        ((rc == 0)) || rel_fail_passthrough "$rc"
        st_out=$(cat "$rel_cap_out" 2>/dev/null || true)
        st_err=$(cat "$rel_cap_err" 2>/dev/null || true)
        rm -f ${rel_cap_out:+"$rel_cap_out"} ${rel_cap_err:+"$rel_cap_err"}
        rel_cap_out="" rel_cap_err=""
    fi
    rc=0
    rel_capture bash scripts/containers.sh --force || rc=$?
    ((rc == 0)) || rel_fail_passthrough "$rc"
    fc_out=$(cat "$rel_cap_out" 2>/dev/null || true)
    fc_err=$(cat "$rel_cap_err" 2>/dev/null || true)
    rm -f ${rel_cap_out:+"$rel_cap_out"} ${rel_cap_err:+"$rel_cap_err"}
    rel_cap_out="" rel_cap_err=""
    local check_out
    check_out=$(bash scripts/containers.sh --check 2>&1) ||
        die "the containers check is not green after the bump: $check_out"
    ui_step_done "[4/5] containers" "templates synced"
    [[ -z $st_out ]] || printf '%s\n' "$st_out"
    [[ -z $st_err ]] || printf '%s\n' "$st_err" >&2
    [[ -z $fc_out ]] || printf '%s\n' "$fc_out"
    [[ -z $fc_err ]] || printf '%s\n' "$fc_err" >&2

    ui_step_start "[5/5] checksums" "writing SHA256SUMS..."
    write_sums
    ui_step_done "[5/5] checksums" "wrote SHA256SUMS"
    trap 'rel_ui_cleanup' EXIT
    echo "release: containers.sh --check is green"
    echo "release: wrote SHA256SUMS"
    echo "release: prepared $tag; review \`git diff\`, commit, open the pull request"
    ui_done_summary "$((SECONDS - prep_t0))" "review git diff, commit, and open the pull request"
}

# publish_notes <tag> <changelog>   prints the lines between "## <tag>" and the next "## " heading, heading
# excluded, without leading and trailing blank lines.
publish_notes() {
    awk -v h="## $1" '
        /^## / { if (on) exit; if (index($0, h) == 1 && (length($0) == length(h) || substr($0, length(h) + 1, 1) == " ")) { on = 1 }; next }
        on { lines[++n] = $0 }
        END {
            s = 1; while (s <= n && lines[s] == "") s++
            e = n; while (e >= s && lines[e] == "") e--
            for (i = s; i <= e; i++) print lines[i]
        }' "$2"
}

# plugin_version_at <commit>   prints the plugin.json version at a commit, empty when it has none.
plugin_version_at() { git show "$1:.claude-plugin/plugin.json" 2>/dev/null | jq -r '.version // ""' 2>/dev/null || true; }

# release_commit <tag-version> <tip>   prints the oldest commit of the newest run of first-parent commits, walking
# back from <tip>, whose plugin.json version is <tag-version>; prints <tip> when no commit has that version.
release_commit() {
    local ver=$1 c found=
    while IFS= read -r c; do
        if [[ $(plugin_version_at "$c") == "$ver" ]]; then found=$c
        elif [[ -n $found ]]; then break; fi
    done < <(git rev-list --first-parent --max-count=500 "$2")
    echo "${found:-$2}"
}

# cleanup_release_worktree <tag>   removes any clean linked worktree checked out on refs/heads/release/<tag>
# (never the checkout publish is running in, and never a dirty worktree).
cleanup_release_worktree() {
    local tag=$1 want="refs/heads/release/$1" cur_wt="" cur_br="" line root_real wt_real
    root_real=$(cd "$root" && pwd -P)
    while IFS= read -r line || [[ -n $line ]]; do
        if [[ -z $line ]]; then
            if [[ -n $cur_wt && $cur_br == "$want" && -d $cur_wt ]]; then
                wt_real=$(cd "$cur_wt" && pwd -P)
                if [[ $wt_real != "$root_real" ]]; then
                    if [[ -z $(git -C "$cur_wt" status --porcelain 2>/dev/null || echo dirty) ]]; then
                        if git worktree remove "$cur_wt" >/dev/null 2>&1; then
                            echo "release: removed release worktree $cur_wt"
                        else
                            echo "release: note: could not remove release worktree $cur_wt" >&2
                        fi
                    else
                        echo "release: kept dirty release worktree $cur_wt" >&2
                    fi
                fi
            fi
            cur_wt="" cur_br=""
        elif [[ $line == "worktree "* ]]; then
            cur_wt=${line#worktree }
        elif [[ $line == "branch "* ]]; then
            cur_br=${line#branch }
        fi
    done < <(git worktree list --porcelain; printf '\n')
}

# print_publish_summary <tag> <sha> <sums-file>
print_publish_summary() {
    local tag=$1 sha=$2 sums=$3 line
    echo "release: summary: tag $tag at $sha"
    while IFS= read -r line; do
        [[ -n $line ]] || continue
        echo "release:   $line"
    done < "$sums"
}

# publish <tag> <commit-or-empty> <dry-run 0|1> <yes 0|1> <verified-tree-or-empty>
cmd_publish() {
    local tag=$1 commit=$2 dry_run=$3 assume_yes=${4:-0} verified_tree=${5:-} sha clone notes dl reply pub_t0=$SECONDS pub_tot=7
    ((!dry_run)) || pub_tot=5
    tmp='' keep=0 # global: the EXIT trap reads them
    cd "$root"
    ui_step_start "[1/$pub_tot] preflight" "checking tools, auth, and origin/$tag..."
    local missing= t
    for t in gh curl jq; do
        command -v "$t" >/dev/null 2>&1 || missing+=" $t"
    done
    command -v sha256sum >/dev/null 2>&1 || command -v shasum >/dev/null 2>&1 || missing+=" sha256sum-or-shasum" # gnu-free: ok
    [[ -z $missing ]] || die "publish needs these tools, missing:$missing"
    gh auth status >/dev/null 2>&1 || die "gh is not logged in (gh auth status fails)"
    read_config
    git fetch -q origin "$base_branch" --tags || die "cannot fetch $base_branch from origin"
    local tip
    tip=$(git rev-parse --verify -q "refs/remotes/origin/$base_branch^{commit}") ||
        die "origin/$base_branch is not known after the fetch"
    if [[ -n $commit ]]; then
        sha=$(git rev-parse --verify -q "$commit^{commit}") || die "--commit $commit is not a commit"
        git merge-base --is-ancestor "$sha" "$tip" || die "--commit $commit is not an ancestor of origin/$base_branch"
    else
        sha=$tip
        local rel
        rel=$(release_commit "${tag#v}" "$tip")
        [[ $rel == "$tip" ]] ||
            die "origin/$base_branch is at ${tip:0:7}, past the release commit ${rel:0:7} (the first commit at version ${tag#v}); pass --commit <sha> naming the release commit, the last commit of the release pull request when it landed as several ($rel when it landed as one)"
    fi
    check_tag_absent "$tag"
    ui_step_done "[1/$pub_tot] preflight" "$tag at ${sha:0:12}"

    tmp=$(mktemp -d)
    trap 'rel_ui_cleanup; if ((keep == 0)); then rm -rf "$tmp"; fi' EXIT
    ui_step_start "[2/$pub_tot] clone" "cloning clean copy and checking checksums..."
    clone=$tmp/clone
    git clone -q "$(git remote get-url origin)" "$clone" || die "cannot clone origin"
    git -C "$clone" checkout -q --detach "$sha" || die "cannot check out $sha in the clone"

    check_agreement "$clone"
    [[ $plugin_ver == "${tag#v}" ]] || die "$sha has version $plugin_ver, not ${tag#v}"
    check_sums "$clone"
    ui_step_done "[2/$pub_tot] clone" "versions and SHA256SUMS match"

    local suite_log=$tmp/suite.log got_tree
    if [[ -n $verified_tree ]]; then
        ui_step_start "[3/$pub_tot] tests" "verifying merged tree matches gated tree..."
        got_tree=$(git -C "$clone" rev-parse "HEAD^{tree}" 2>/dev/null) ||
            die "cannot read tree SHA of $sha"
        [[ $got_tree == "$verified_tree" ]] ||
            die "tree of $sha ($got_tree) does not match --verified-tree ($verified_tree); refusing to skip tests"
        ui_step_done "[3/$pub_tot] tests" "verified tree ${got_tree:0:12} (matches gated run)"
    else
        [[ -z ${CODEO_RELEASE_TEST_CMD:-} ]] ||
            echo "release: warning: CODEO_RELEASE_TEST_CMD is set ($CODEO_RELEASE_TEST_CMD); it replaces bash tests/run.sh as the suite command" >&2
        ui_step_start "[3/$pub_tot] tests" "running test suite in clean clone..."
        (cd "$clone" && bash -c "${CODEO_RELEASE_TEST_CMD:-bash tests/run.sh}") >"$suite_log" 2>&1 ||
            die "the test suite failed in the clean clone of $sha: $(tail -n 5 "$suite_log" | tr '\n' ' ')"
        ui_step_done "[3/$pub_tot] tests" "suite passed"
    fi

    ui_step_start "[4/$pub_tot] notes" "extracting release notes from CHANGELOG.md..."
    notes=$tmp/notes.md
    publish_notes "$tag" "$clone/CHANGELOG.md" > "$notes"
    [[ $(head -n 1 "$notes") == "Config schema:"* ]] ||
        die "CHANGELOG.md has no $tag section opening with \"Config schema:\""
    ui_step_done "[4/$pub_tot] notes" "release notes ready"

    [[ -z ${CODEO_RELEASE_RAW_BASE:-} ]] ||
        echo "release: warning: CODEO_RELEASE_RAW_BASE is set ($CODEO_RELEASE_RAW_BASE); it replaces https://raw.githubusercontent.com/$owner/$repo_name as the place the published files are fetched from" >&2
    local base=${CODEO_RELEASE_RAW_BASE:-https://raw.githubusercontent.com/$owner/$repo_name}
    local create_cmd="gh release create $tag --verify-tag --title $tag --notes-file $notes SHA256SUMS"
    if ((dry_run)); then
        ui_step_start "[5/5] dry-run" "finalizing dry run..."
        ui_step_done "[5/5] dry-run" "every check passed"
    fi
    print_publish_summary "$tag" "$sha" "$clone/SHA256SUMS"
    if ((dry_run)); then
        echo "release: dry run, every check passed for $tag at $sha; nothing created. It would run:"
        echo "release:   git tag $tag $sha"
        echo "release:   git push origin $tag"
        echo "release:   git ls-remote --tags origin $tag"
        echo "release:   (in a clone at $sha) $create_cmd"
        echo "release:   gh release view $tag"
        echo "release:   gh release download $tag --pattern SHA256SUMS, then fetch each covered file from $base/$tag/<path>"
        ui_done_summary "$((SECONDS - pub_t0))" "bash tools/release.sh publish $tag"
        return 0
    fi

    if (( ! assume_yes )) && { [[ -t 0 ]] || [[ ${CODEO_RELEASE_CONFIRM:-0} == 1 ]]; }; then
        printf 'release: publish %s at %s? [y/N] ' "$tag" "${sha:0:12}" >&2
        reply=""
        IFS= read -r reply || reply=""
        case $reply in
            y | Y | yes | YES) ;;
            *) die "aborted; nothing was published" ;;
        esac
    fi

    ui_step_start "[5/7] tag" "tagging and pushing $tag..."
    git tag "$tag" "$sha"
    if ! rel_capture git push -q origin "$tag"; then
        git tag -d "$tag" >/dev/null 2>&1 || true
        ui_step_fail "[5/7] tag" "cannot push $tag to origin"
        rel_replay
        die "cannot push $tag to origin; nothing was published"
    fi
    rel_replay
    git ls-remote --tags origin "$tag" | grep -q "refs/tags/$tag\$" ||
        die "origin does not list $tag after the push; the tag was not moved or deleted"
    ui_step_done "[5/7] tag" "pushed $tag"
    echo "release: pushed $tag at $sha"

    # From here the tag is public and stays: a failure prints the command that repairs it.
    keep=1
    ui_step_start "[6/7] release" "creating GitHub release $tag..."
    local repair="cd $clone && $create_cmd"
    if ! rel_capture bash -c 'cd "$1" && shift && "$@"' _ "$clone" gh release create "$tag" --verify-tag --title "$tag" --notes-file "$notes" SHA256SUMS; then
        ui_step_fail "[6/7] release" "gh release create failed"
        rel_replay
        die "gh release create failed; the tag $tag stays on origin and the clone is kept at $clone. Repair with: $repair"
    fi
    ui_step_done "[6/7] release" "created $tag"
    rel_replay
    echo "release: created the GitHub release $tag"

    ui_step_start "[7/7] verify" "verifying published release and checksums..."
    dl=$tmp/download
    mkdir -p "$dl"
    local after="the tag $tag and its release stay; the clone is kept at $clone"
    (cd "$clone" && gh release view "$tag" >/dev/null 2>&1) ||
        die "gh release view $tag failed after creation; $after"
    if ! rel_capture bash -c 'cd "$1" && shift && "$@"' _ "$clone" gh release download "$tag" --pattern SHA256SUMS --dir "$dl"; then
        ui_step_fail "[7/7] verify" "cannot download SHA256SUMS"
        rel_replay
        die "cannot download SHA256SUMS from the release; $after. Check: gh release view $tag"
    fi
    rel_replay
    cmp -s "$dl/SHA256SUMS" "$clone/SHA256SUMS" ||
        die "the release's SHA256SUMS differs from the committed one; $after. Repair with: cd $clone && gh release upload $tag SHA256SUMS --clobber"
    local hash path got body=$tmp/fetched
    while read -r hash path; do
        curl -fsSL "$base/$tag/$path" -o "$body" || die "cannot fetch $base/$tag/$path; $after"
        got=$(sha256_of "$body")
        [[ $got == "$hash" ]] ||
            die "$path as published at $base/$tag/$path does not match SHA256SUMS; $after"
    done < <(sed 's/^\([0-9a-f]*\)  \(.*\)$/\1 \2/' "$clone/SHA256SUMS")
    # shellcheck disable=SC2034 # read by the EXIT trap set in this function
    keep=0
    ui_step_done "[7/7] verify" "every published file matches SHA256SUMS"
    cleanup_release_worktree "$tag"
    echo "release: published $tag; SHA256SUMS and every covered file match the published copies"
    echo "release: pin plugin.sha on $base_branch to $sha with: bash tools/release.sh pin-sha $tag"
    ui_done_summary "$((SECONDS - pub_t0))"
}

# pin-sha <tag>: resolves the published tag's target commit SHA (locally, else from origin) and writes it
# to .codeo/config.json .plugin.sha (separate from prepare because a release commit cannot contain its own SHA).
cmd_pin_sha() {
    local tag=$1 cur_ref sha="" out line peeled="" plain=""
    cd "$root"
    read_config
    check_single_key "$config" ref .plugin.ref
    cur_ref=$(jq -r '.plugin.ref // ""' "$config") || die "cannot read $config"
    [[ $cur_ref == "$tag" ]] || die "$config plugin.ref is $cur_ref, expected $tag"
    sha=$(git rev-parse --verify -q "refs/tags/$tag^{commit}" 2>/dev/null || true)
    if [[ -z $sha ]]; then
        out=$(GIT_TERMINAL_PROMPT=0 git ls-remote origin "refs/tags/$tag" "refs/tags/$tag^{}" 2>/dev/null) ||
            die "cannot reach origin to resolve tag $tag"
        while IFS= read -r line; do
            case ${line#*[[:space:]]} in
                "refs/tags/$tag^{}") peeled=${line%%[[:space:]]*} ;;
                "refs/tags/$tag") plain=${line%%[[:space:]]*} ;;
            esac
        done <<<"$out"
        sha=${peeled:-$plain}
    fi
    [[ $sha =~ ^[0-9a-f]{40}$ ]] || die "tag $tag not found locally or on origin"
    set_key "$config" .plugin.sha "$sha"
    echo "release: pinned plugin.sha for $tag to $sha in $config"
}

main() {
    local cmd=${1:-}
    case $cmd in
    -h | --help)
        usage_text
        exit 0
        ;;
    prepare | publish | pin-sha) shift ;;
    '') usage_error "missing subcommand" ;;
    *) usage_error "unknown subcommand: $cmd" ;;
    esac

    local tag=${1:-}
    [[ -n $tag ]] || usage_error "$cmd needs a version"
    shift
    [[ $tag =~ $version_re ]] || usage_error "version must look like vX.Y.Z, got: $tag"

    local date commit= verified_tree= dry_run=0 assume_yes=0
    date=$(date -u +%F)
    while (($# > 0)); do
        case $1 in
        --date)
            [[ $cmd == prepare ]] || usage_error "--date is for prepare"
            (($# >= 2)) || usage_error "--date needs a value"
            [[ $2 =~ $date_re ]] || usage_error "--date must be YYYY-MM-DD, got: $2"
            date=$2
            shift 2
            ;;
        --commit)
            [[ $cmd == publish ]] || usage_error "--commit is for publish"
            (($# >= 2)) || usage_error "--commit needs a value"
            commit=$2
            shift 2
            ;;
        --verified-tree)
            [[ $cmd == publish ]] || usage_error "--verified-tree is for publish"
            (($# >= 2)) || usage_error "--verified-tree needs a value"
            [[ $2 =~ ^[0-9a-f]{40}$ ]] || usage_error "--verified-tree must be a 40-char hex tree SHA, got: $2"
            verified_tree=$2
            shift 2
            ;;
        --dry-run)
            [[ $cmd == publish ]] || usage_error "--dry-run is for publish"
            dry_run=1
            shift
            ;;
        --yes)
            [[ $cmd == publish ]] || usage_error "--yes is for publish"
            assume_yes=1
            shift
            ;;
        *) usage_error "unexpected argument: $1" ;;
        esac
    done

    case $cmd in
    prepare) cmd_prepare "$tag" "$date" ;;
    publish) cmd_publish "$tag" "$commit" "$dry_run" "$assume_yes" "$verified_tree" ;;
    pin-sha) cmd_pin_sha "$tag" ;;
    esac
}

main "$@"
