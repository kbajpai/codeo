#!/usr/bin/env bash
# Exercises tools/release.sh in scratch git repositories built from the real tracked files, with a
# local bare repository as origin.
#
#   release.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=portable-helpers.sh
source "$plugin_root/tests/portable-helpers.sh"

export GIT_AUTHOR_NAME="Release Test" GIT_AUTHOR_EMAIL="release-test@example.com"
export GIT_COMMITTER_NAME="Release Test" GIT_COMMITTER_EMAIL="release-test@example.com"

scratch_root=$(mktemp -d)
cleanup() { rm -rf "$scratch_root"; }
trap cleanup EXIT
export HOME="$scratch_root/home"
mkdir -p "$HOME"

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}
assert_contains() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack != *"$needle"* ]]; then
        echo "FAIL: $case_desc — $label: want substring [$needle] in [$haystack]"
        failures=$((failures + 1))
    fi
}
assert_not_contains() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack == *"$needle"* ]]; then
        echo "FAIL: $case_desc — $label: unwanted substring [$needle] in [$haystack]"
        failures=$((failures + 1))
    fi
}

# Ends the run: reports the failure count (exit 1) or "all cases passed" (exit 0).
finish_cases() {
    if ((failures > 0)); then
        echo "$failures failure(s)"
        exit 1
    fi
    echo "all cases passed"
    exit 0
}

# The current version of the checkout under test, and one that is always lower than it: the patch number minus one,
# or the previous minor (patch 0) or major (minor and patch 0). Cases that depend on the current version use these,
# never a literal released version.
current_version=$(jq -r .version "$plugin_root/.claude-plugin/plugin.json")
lower_version() {
    local maj min pat
    IFS=. read -r maj min pat <<<"$1"
    if ((pat > 0)); then echo "$maj.$min.$((pat - 1))"
    elif ((min > 0)); then echo "$maj.$((min - 1)).0"
    else echo "$((maj - 1)).0.0"; fi
}
lower_current=$(lower_version "$current_version")

# Tracked paths of the real checkout that the scratch repository copies. If containers.sh --force
# later writes a file the copy does not track, the copy lacks a seed file: add it here.
seed_paths=(.claude-plugin .codeo/config.json .codeo/overlays .devcontainer .sbx templates scripts lib tools
    install.sh CHANGELOG.md changelog.d)

# Builds a scratch repository on branch release/<version> (default v99.0.0) with a local bare origin;
# prints its path.
new_release_repo_scratch() {
    local version=${1:-v99.0.0} repo f
    repo=$(mktemp -d "$scratch_root/repo.XXXXXX")
    while IFS= read -r f; do
        [[ -e $plugin_root/$f ]] || continue
        mkdir -p "$repo/$(dirname "$f")"
        cp -p "$plugin_root/$f" "$repo/$f"
    done < <(cd "$plugin_root" && git ls-files --cached --others --exclude-standard -- "${seed_paths[@]}")
    # Tests seed state through the optional seed_hook (a string of shell run with cwd at the scratch copy).
    [[ -z ${seed_hook:-} ]] || (cd "$repo" && eval "$seed_hook")
    # The tree may hold no fragment, or only fragments that name no schema, while the newest CHANGELOG.md section
    # says none: the fixture then carries a fragment of its own that names one, so prepare has a schema to assemble.
    if ! grep -qs '^Config schema: ' "$repo"/changelog.d/[0-9]*.md; then
        mkdir -p "$repo/changelog.d"
        printf 'Config schema: 1 (unchanged)\nShared state: none\nSafe to bump mid-workflow: yes\n\n- A fixture change.\n' > "$repo/changelog.d/9000.md"
    fi
    (
        cd "$repo"
        git init -q -b main
        git add -A
        git commit -q -m "seed"
        git clone -q --bare . "$repo.origin.git"
        git remote add origin "$repo.origin.git"
        git fetch -q origin
        git branch -q --set-upstream-to=origin/main main
        git checkout -q -b "release/$version"
    )
    printf '%s\n' "$repo"
}

# The same repository as new_release_repo_scratch builds, built once as $scratch_root/release-template (plus its
# bare origin) and copied per call with cp -a; the copy's origin is repointed at its own bare repository and it
# is put on release/<version>. Cases that set seed_hook keep the from-scratch path: the hook's changes belong in
# the seed commit. A case never writes to the template.
new_release_repo() {
    local version=${1:-v99.0.0} repo f tpl="$scratch_root/release-template"
    if [[ -n ${seed_hook:-} ]]; then
        new_release_repo_scratch "$@"
        return
    fi
    if [[ ! -d $tpl.origin.git ]]; then
        rm -rf "$tpl"
        mkdir -p "$tpl"
        while IFS= read -r f; do
            [[ -e $plugin_root/$f ]] || continue
            mkdir -p "$tpl/$(dirname "$f")"
            cp -p "$plugin_root/$f" "$tpl/$f"
        done < <(cd "$plugin_root" && git ls-files --cached --others --exclude-standard -- "${seed_paths[@]}")
        if ! grep -qs '^Config schema: ' "$tpl"/changelog.d/[0-9]*.md; then
            mkdir -p "$tpl/changelog.d"
            printf 'Config schema: 1 (unchanged)\nShared state: none\nSafe to bump mid-workflow: yes\n\n- A fixture change.\n' > "$tpl/changelog.d/9000.md"
        fi
        (
            cd "$tpl"
            git init -q -b main
            git add -A
            git commit -q -m "seed"
            git clone -q --bare . "$tpl.origin.git"
            git remote add origin "$tpl.origin.git"
            git fetch -q origin
            git branch -q --set-upstream-to=origin/main main
        )
    fi
    repo=$(mktemp -d "$scratch_root/repo.XXXXXX")
    cp -a "$tpl/." "$repo/"
    cp -a "$tpl.origin.git" "$repo.origin.git"
    git -C "$repo" remote set-url origin "$repo.origin.git"
    git -C "$repo" checkout -q -b "release/$version"
    printf '%s\n' "$repo"
}


# Runs tools/release.sh in $repo with the given arguments; sets rc, out and err.
rr() {
    local errf="$scratch_root/err"
    rc=0
    out=$(cd "$repo" && bash tools/release.sh "$@" </dev/null 2>"$errf") || rc=$?
    err=$(cat "$errf")
}

# verify_sums <dir>   0 when every hash listed in <dir>/SHA256SUMS matches its file, else 1.
verify_sums() {
    local hash path
    while read -r hash path; do
        [[ $(sha256_of "$1/$path") == "$hash" ]] || return 1
    done < "$1/SHA256SUMS"
}

assert_clean() { assert_eq "git status" "" "$(cd "$repo" && git status --porcelain)"; }

commit_all() { (cd "$repo" && git add -A && git commit -q -m "$1"); }

case_desc=usage_errors
repo=$(new_release_repo)
for args in "" "frob" "prepare" "prepare 1.0.15" "prepare v1.0" "prepare v1.0.15.1" "prepare v1.0.15;x" \
    "prepare v99.0.0 --date 2026-13-01" "prepare v99.0.0 extra"; do
    # shellcheck disable=SC2086
    set -f; rr $args; set +f
    assert_eq "rc [$args]" 2 "$rc"
    assert_contains "usage [$args]" "usage:" "$err"
done
assert_clean

case_desc=help_exits_zero
repo=$(new_release_repo)
for flag in -h --help; do
    rr "$flag"
    assert_eq "rc $flag" 0 "$rc"
    for word in prepare publish --dry-run CODEO_RELEASE_TEST_CMD CODEO_RELEASE_RAW_BASE; do
        assert_contains "$flag names $word" "$word" "$out"
    done
done

case_desc=refuses_pin_disagreeing_with_version
repo=$(new_release_repo)
edit_in_place "s/\"ref\": \"v$current_version\"/\"ref\": \"v$lower_current\"/" "$repo/.codeo/config.json"
commit_all "skew the pin"
rr prepare v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "names pin" "$lower_current" "$err"
assert_contains "names version" "$current_version" "$err"
assert_clean

case_desc=refuses_a_second_version_or_ref_key
for pair in ".claude-plugin/plugin.json:version" ".codeo/config.json:ref"; do
    file=${pair%%:*} key=${pair##*:}
    repo=$(new_release_repo)
    jq --arg k "$key" '.extra = {($k): "x"}' "$repo/$file" > "$repo/$file.new"
    mv "$repo/$file.new" "$repo/$file"
    commit_all "second $key"
    rr prepare v99.0.0 --date 2026-12-02
    assert_eq "rc $key" 1 "$rc"
    assert_contains "names file $key" "$file" "$err"
    assert_contains "names key $key" "\"$key\"" "$err"
    assert_contains "names count $key" "has 2 \"$key\" keys" "$err"
    assert_eq "release: line $key" "release:" "${err%% *}"
    assert_clean
done

case_desc=refuses_the_same_key_written_twice_in_one_object
for pair in ".claude-plugin/plugin.json:version" ".codeo/config.json:ref"; do
    file=${pair%%:*} key=${pair##*:}
    repo=$(new_release_repo)
    # jq collapses a repeated key, so the duplicate is written into the text by hand, just before the real one.
    awk -v key="$key" 'BEGIN { re = "^ *\"" key "\": *\"[^\"]*\",?$" }
        !done && $0 ~ re { match($0, /^ */); print substr($0, 1, RLENGTH) "\"" key "\": \"0.0.1\","; done = 1 }
        { print }' "$repo/$file" > "$repo/$file.new" && mv "$repo/$file.new" "$repo/$file"
    jq empty "$repo/$file" || { echo "FAIL: fixture for $file is not JSON" >&2; exit 1; }
    [[ $(grep -c "\"$key\" *:" "$repo/$file") == 2 ]] || { echo "FAIL: fixture for $file does not hold the key twice" >&2; exit 1; }
    commit_all "duplicate $key"
    rr prepare v99.0.0 --date 2026-12-02
    assert_eq "rc dup $key" 1 "$rc"
    assert_contains "names file dup $key" "$file" "$err"
    assert_contains "names count dup $key" "has 2 \"$key\" keys" "$err"
    assert_clean
done

case_desc=accepts_pin_agreeing_with_version
repo=$(new_release_repo)
rr prepare v99.0.0
assert_not_contains "no disagreement" "disagree" "$err"
assert_eq "rc" 0 "$rc"

case_desc=refuses_version_not_higher
repo=$(new_release_repo "v$current_version")
rr prepare "v$current_version"
assert_eq "rc equal" 1 "$rc"
assert_clean
repo=$(new_release_repo "v$lower_current")
rr prepare "v$lower_current"
assert_eq "rc lower" 1 "$rc"
assert_clean

case_desc=refuses_codeo_version_mismatch
repo=$(new_release_repo)
edit_in_place "s/^CODEO_VERSION=.*/CODEO_VERSION=$lower_current/" "$repo/templates/containers/.devcontainer/codeo"
commit_all "skew CODEO_VERSION"
rr prepare v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "names file" "templates/containers/.devcontainer/codeo" "$err"
assert_clean

case_desc=refuses_dirty_tree
repo=$(new_release_repo)
echo "# touched" >> "$repo/install.sh"
rr prepare v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "says dirty" "not clean" "$err"
assert_eq "tree left as found" " M install.sh" "$(cd "$repo" && git status --porcelain)"

case_desc=prepare_can_cut_the_next_release
repo=$(new_release_repo)
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc first" 0 "$rc"
commit_all "release v99.0.0"
(cd "$repo" && git push -q origin HEAD:main && git checkout -q -b release/v99.0.1)
# a real next release carries its own fragment; it names the schema because the newest section may say none
(cd "$repo" && mkdir -p changelog.d && printf 'Config schema: 1 (unchanged)\nShared state: none\nSafe to bump mid-workflow: yes\n\n- A change after v99.0.0.\n' > changelog.d/999.md)
commit_all "fragment for v99.0.1"
rr prepare v99.0.1 --date 2026-12-03
assert_eq "rc second" 0 "$rc"
assert_eq "plugin version" 99.0.1 "$(cd "$repo" && jq -r .version .claude-plugin/plugin.json)"

case_desc=prepare_survives_a_schema_less_fragment_over_a_none_section
seed_hook='mkdir -p changelog.d && rm -f changelog.d/[0-9]*.md
    printf "Shared state: none\nSafe to bump mid-workflow: yes\n\n- An ordinary change.\n" > changelog.d/300.md
    awk '"'"'!d && /^## v/ { h = 1 } h && !d && /^Config schema: / { print "Config schema: none"; d = 1; next } { print }'"'"' CHANGELOG.md > CHANGELOG.new && mv CHANGELOG.new CHANGELOG.md'
repo=$(new_release_repo)
unset seed_hook
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 0 "$rc"
assert_contains "schema from the fixture fragment" "Config schema: 1" "$(grep -m1 '^Config schema: ' "$repo/CHANGELOG.md")"

case_desc=refuses_wrong_branch
repo=$(new_release_repo)
(cd "$repo" && git checkout -q -b feature/x)
rr prepare v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "names branch" "release/v99.0.0" "$err"
assert_clean

case_desc=refuses_existing_tag
repo=$(new_release_repo)
(cd "$repo" && git tag v99.0.0)
rr prepare v99.0.0
assert_eq "rc local tag" 1 "$rc"
assert_contains "names tag" "v99.0.0" "$err"
assert_clean
repo=$(new_release_repo)
(cd "$repo" && git tag v99.0.0 && git push -q origin v99.0.0 && git tag -d v99.0.0 >/dev/null)
rr prepare v99.0.0
assert_eq "rc origin tag" 1 "$rc"
assert_clean

case_desc=refuses_when_origin_unreachable
repo=$(new_release_repo)
(cd "$repo" && git remote set-url origin "$scratch_root/no-such-origin.git")
rr prepare v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "names origin" "origin" "$err"
assert_clean

tpl_dir=templates/containers/.devcontainer
th_line() { grep '^\.TH CODEO' "$1"; }

case_desc=prepare_moves_the_versions
repo=$(new_release_repo)
had_sha=$(cd "$repo" && jq -r '.plugin | has("sha")' .codeo/config.json)
cfg_del=1; [[ $had_sha == true ]] && cfg_del=2
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 0 "$rc"
assert_eq "plugin version" 99.0.0 "$(cd "$repo" && jq -r .version .claude-plugin/plugin.json)"
assert_eq "plugin.ref" v99.0.0 "$(cd "$repo" && jq -r .plugin.ref .codeo/config.json)"
for f in "$tpl_dir/codeo" .devcontainer/codeo; do
    assert_eq "CODEO_VERSION in $f" "CODEO_VERSION=99.0.0" "$(cd "$repo" && grep '^CODEO_VERSION=' "$f")"
done
for f in "$tpl_dir/codeo.1" .devcontainer/codeo.1; do
    assert_eq ".TH in $f" '.TH CODEO 1 "2026-12-02" "codeo 99.0.0" "codeo manual"' "$(cd "$repo" && th_line "$f")"
done
assert_eq "numstat" "1	1	.claude-plugin/plugin.json
1	${cfg_del}	.codeo/config.json
3	3	$tpl_dir/codeo
2	2	$tpl_dir/codeo.1" "$(cd "$repo" && git diff --numstat -- .claude-plugin/plugin.json .codeo/config.json "$tpl_dir")"
assert_contains "manifest changed" " templates/containers.manifest" "$(cd "$repo" && git diff --stat -- templates/containers.manifest)"
check_rc=0
(cd "$repo" && bash scripts/containers.sh --check >/dev/null 2>&1) || check_rc=$?
assert_eq "containers --check" 0 "$check_rc"
assert_contains "ends prepared" "release: prepared v99.0.0" "$out"

case_desc=prepare_keeps_the_file_modes
repo=$(new_release_repo)
assert_eq "seeded mode" "100755" "$(cd "$repo" && git ls-files -s -- "$tpl_dir/codeo" | cut -d' ' -f1)"
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 0 "$rc"
for f in "$tpl_dir/codeo" .devcontainer/codeo; do
    [[ -x "$repo/$f" ]] || { echo "FAIL: $case_desc — $f is no longer executable"; failures=$((failures + 1)); }
done
assert_eq "mode changes" "" "$(cd "$repo" && git diff --summary | grep "mode change" || true)"
assert_eq "left-over .new files" "" "$(cd "$repo" && find . -name '*.new' -not -path './.git/*')"

case_desc=release_prepare_removes_plugin_sha
seed_hook='jq ".plugin.sha = \"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\"" .codeo/config.json > c.new && mv c.new .codeo/config.json'
repo=$(new_release_repo)
unset seed_hook
assert_eq "seeded sha" aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa "$(cd "$repo" && jq -r .plugin.sha .codeo/config.json)"
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 0 "$rc"
assert_eq "plugin.ref" v99.0.0 "$(cd "$repo" && jq -r .plugin.ref .codeo/config.json)"
assert_eq "plugin.sha removed" false "$(cd "$repo" && jq '.plugin | has("sha")' .codeo/config.json)"

case_desc=prepare_embeds_the_new_th_line
repo=$(new_release_repo)
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 0 "$rc"
embed_rc=0
(cd "$repo" && bash tools/man-embed.sh --check >/dev/null 2>&1) || embed_rc=$?
assert_eq "man-embed --check" 0 "$embed_rc"
assert_contains "embedded .TH" '.TH CODEO 1 "2026-12-02" "codeo 99.0.0" "codeo manual"' "$(cat "$repo/$tpl_dir/codeo")"

case_desc=failed_man_embed_restores_the_tree
repo=$(new_release_repo)
printf '#!/usr/bin/env bash\necho "stub: embed failed" >&2\nexit 1\n' > "$repo/tools/man-embed.sh"
commit_all "stub failing man-embed"
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 1 "$rc"
assert_contains "names the embed" "man page" "$err"
assert_clean

case_desc=prepare_moves_th_line_that_is_not_first
repo=$(new_release_repo)
(cd "$repo" && for f in "$tpl_dir/codeo.1" .devcontainer/codeo.1; do { printf '%s\n' '.\" stamp line'; cat "$f"; } > "$f.tmp" && mv "$f.tmp" "$f"; done)
commit_all "stamp line first"
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 0 "$rc"
assert_eq ".TH" '.TH CODEO 1 "2026-12-02" "codeo 99.0.0" "codeo manual"' "$(cd "$repo" && th_line "$tpl_dir/codeo.1")"
assert_eq "first line kept" '.\" stamp line' "$(cd "$repo" && head -n 1 "$tpl_dir/codeo.1")"

case_desc=prepare_touches_only_its_files
repo=$(new_release_repo)
frags=$(cd "$repo" && ls changelog.d/*.md | grep -E '/[0-9]+\.md$' | sed 's/^/ D /')
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 0 "$rc"
want=$(
    {
        printf '%s\n' " M .claude-plugin/plugin.json" " M .codeo/config.json" " M CHANGELOG.md" \
            " M .devcontainer/codeo" " M .devcontainer/codeo.1" " M $tpl_dir/codeo" " M $tpl_dir/codeo.1" " M templates/containers.manifest"
        [[ ! -f "$repo/plugin.json" ]] || printf '%s\n' " M plugin.json"
        printf '%s\n' "$frags"
    } | LC_ALL=C sort
)
got=$(cd "$repo" && git status --porcelain | LC_ALL=C sort)
want=$(printf '%s\n?? SHA256SUMS\n' "$want" | LC_ALL=C sort)
assert_eq "status" "$want" "$got"

case_desc=prepare_refuses_a_missing_template
repo=$(new_release_repo)
(cd "$repo" && git rm -q templates/containers/.devcontainer/codeo.1 && git commit -q -m "drop the template man page")
before=$(cd "$repo" && git status --porcelain)
rr prepare v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "names the file" "codeo.1" "$err"
assert_contains "release line" "release:" "$err"
assert_eq "tree unchanged" "$before" "$(cd "$repo" && git status --porcelain)"

case_desc=prepare_assembles_the_changelog
repo=$(new_release_repo)
prev=$(cd "$repo" && grep -m1 '^## ' CHANGELOG.md)
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 0 "$rc"
heads=$(cd "$repo" && grep '^## ' CHANGELOG.md | head -n 2)
assert_eq "headings" "## v99.0.0 — 2026-12-02
$prev" "$heads"
assert_eq "fragments left" "" "$(cd "$repo" && ls changelog.d | grep -E '^[0-9]+\.md$' || true)"

case_desc=prepare_default_date_is_today_utc
repo=$(new_release_repo)
today=$(date -u +%F)
rr prepare v99.0.0
assert_eq "rc" 0 "$rc"
assert_contains "heading date" "## v99.0.0 — $today" "$(cd "$repo" && cat CHANGELOG.md)"

case_desc=prepare_checks_containers
repo=$(new_release_repo)
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 0 "$rc"
assert_contains "names the check" "containers.sh --check" "$out"
check_rc=0
(cd "$repo" && bash scripts/containers.sh --check >/dev/null 2>&1) || check_rc=$?
assert_eq "check rc" 0 "$check_rc"

case_desc=failure_restores_the_tree
repo=$(new_release_repo)
(cd "$repo" && printf '\n## Unreleased\n\n- x\n' >> CHANGELOG.md)
commit_all "leftover Unreleased"
before=$(cd "$repo" && ls changelog.d)
rr prepare v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "from changelog.sh" "Unreleased" "$err"
assert_clean
assert_eq "fragments" "$before" "$(cd "$repo" && ls changelog.d)"

# Replaces scripts/containers.sh in $repo with a stub that appends its arguments to $scratch_root/calls.
# With "fail-check" the stub exits 1 under --check. An optional second argument <arm> is a line added to the stub's case.
stub_containers() {
    {
        echo '#!/usr/bin/env bash'
        echo 'echo "$*" >> "'"$scratch_root"'/calls"'
        [[ ${1:-} == fail-check ]] && echo '[[ ${1:-} == --check ]] && { echo "stub: drift" >&2; exit 1; }'
        echo 'case "${1:-}" in'
        [[ -n ${2:-} ]] && echo "    $2"
        echo '    *) ;;'
        echo 'esac'
        echo 'exit 0'
    } > "$repo/scripts/containers.sh"
}

case_desc=prepare_runs_stamp_only_when_supported
repo=$(new_release_repo)
stub_containers
commit_all "stub without stamp"
: > "$scratch_root/calls"
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc plain" 0 "$rc"
assert_eq "calls plain" "--force
--check" "$(cat "$scratch_root/calls")"
repo=$(new_release_repo)
stub_containers "" '--stamp) ;;'
commit_all "stub with stamp"
: > "$scratch_root/calls"
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc stamp" 0 "$rc"
assert_eq "calls stamp" "--stamp
--force
--check" "$(cat "$scratch_root/calls")"
repo=$(new_release_repo)
stub_containers
{
    echo '# supports --stamp'
    echo 'echo "usage: containers.sh [--check] | --stamp" >/dev/null'
} >> "$repo/scripts/containers.sh"
commit_all "stub mentioning stamp only in a comment"
: > "$scratch_root/calls"
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc comment only" 0 "$rc"
assert_eq "calls comment only" "--force
--check" "$(cat "$scratch_root/calls")"
repo=$(new_release_repo)
stub_containers "" '-s | --stamp) ;;'
commit_all "stub with alternatives arm"
: > "$scratch_root/calls"
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc alternatives" 0 "$rc"
assert_eq "calls alternatives" "--stamp
--force
--check" "$(cat "$scratch_root/calls")"

case_desc=failed_containers_check_restores_the_tree
repo=$(new_release_repo)
stub_containers fail-check
commit_all "stub failing check"
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 1 "$rc"
assert_contains "names check" "containers check is not green" "$err"
assert_clean

case_desc=failed_prepare_removes_a_file_the_containers_script_wrote
repo=$(new_release_repo)
{
    echo '#!/usr/bin/env bash'
    echo 'echo junk > stray-file.txt'
    echo 'exit 1'
} > "$repo/scripts/containers.sh"
commit_all "stub writing a stray file"
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 1 "$rc"
assert_clean
assert_eq "stray file gone" "no" "$([[ -e $repo/stray-file.txt ]] && echo yes || echo no)"

case_desc=refuses_an_unreadable_plugin_json_or_config
for f in .claude-plugin/plugin.json .codeo/config.json; do
    repo=$(new_release_repo)
    (cd "$repo" && git rm -q "$f")
    commit_all "remove $f"
    rr prepare v99.0.0
    assert_eq "rc $f" 1 "$rc"
    assert_contains "names $f" "$f" "$err"
    assert_contains "release line $f" "release:" "$err"
    assert_clean
done

covered_paths=".devcontainer/codeo .devcontainer/codeo-container.sh .devcontainer/codeo-host.sh .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo-track.sh .devcontainer/codeo-worktree.sh .devcontainer/codeo.1 .sbx/codeo-sandbox.sh install.sh"
sum_paths() { sed 's/^[0-9a-f]*  //' "$1/SHA256SUMS"; }

case_desc=prepare_writes_verifiable_sums
repo=$(new_release_repo)
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 0 "$rc"
verify_rc=0
verify_sums "$repo" || verify_rc=$?
assert_eq "SHA256SUMS verifies" 0 "$verify_rc"
assert_eq "line count" 10 "$(wc -l < "$repo/SHA256SUMS" | tr -d ' ')"
sort_rc=0
sum_paths "$repo" | LC_ALL=C sort -c 2>/dev/null || sort_rc=$?
assert_eq "sorted" 0 "$sort_rc"
# shellcheck disable=SC2086
assert_eq "paths" "$(printf '%s\n' $covered_paths | LC_ALL=C sort)" "$(sum_paths "$repo")"

case_desc=sums_are_written_after_the_render
repo=$(new_release_repo)
committed=$(sha256_of "$repo/.devcontainer/codeo")
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 0 "$rc"
now=$(sha256_of "$repo/.devcontainer/codeo")
listed=$(cd "$repo" && grep '  \.devcontainer/codeo$' SHA256SUMS | cut -d' ' -f1)
assert_eq "hash is the bumped file's" "$now" "$listed"
if [[ $listed == "$committed" ]]; then
    echo "FAIL: $case_desc — hash is the committed file's"
    failures=$((failures + 1))
fi

case_desc=sums_detect_a_changed_file
repo=$(new_release_repo)
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc" 0 "$rc"
printf 'x' >> "$repo/.devcontainer/codeo-track.sh"
verify_rc=0
verify_sums "$repo" || verify_rc=$?
if ((verify_rc == 0)); then
    echo "FAIL: $case_desc — the sums check accepted a changed file"
    failures=$((failures + 1))
fi

case_desc=covered_equals_codeo_updates_downloads
from_update=$(awk '/^cmd_update\(\)/ { on = 1 } on && /^[[:space:]]*for f in .*; do$/ { print; exit } on && /^}/ { exit }' "$plugin_root/.devcontainer/codeo" |
    sed -E 's/^[[:space:]]*for f in (.*); do$/\1/' | tr ' ' '\n')
from_script=$(sed -n '/^COVERED=(/,/)/p' "$plugin_root/tools/release.sh" | tr '\n' ' ' |
    sed -E 's/^COVERED=\((.*)\) *$/\1/' | tr -s ' ' '\n' | sed '/^$/d')
want=$(printf '%s\n' "$from_update" .devcontainer/codeo.1 install.sh | LC_ALL=C sort)
assert_eq "covered" "$want" "$(printf '%s\n' "$from_script" | LC_ALL=C sort)"
assert_eq "covered count" 10 "$(printf '%s\n' "$from_script" | wc -l | tr -d ' ')"

case_desc=release_docs_name_the_script
checklist=$(cat "$plugin_root/docs/release-checklist.md")
assert_contains "checklist prepare" "bash tools/release.sh prepare" "$checklist"
assert_contains "checklist publish" "bash tools/release.sh publish" "$checklist"
assert_contains "checklist dry run" "--dry-run" "$checklist"
assert_contains "checklist CODEO_VERSION" "CODEO_VERSION" "$checklist"
assert_not_contains "checklist old move list" "move to the release before it" "$checklist"
assert_contains "contributing heading" "## Cutting a release" "$(cat "$plugin_root/CONTRIBUTING.md")"
assert_not_contains "install test ordering stub" "v1.0.15" "$(cat "$plugin_root/tests/install.test.sh")"

# --- No GNU-only tools: the GNU hash tool hidden behind a shasum, a sed that refuses -i -----------------------------------

# These stubs link every other tool found on PATH when they are made; the publish cases below make their own once the stub gh is on PATH.
bsd_prep_dir="$scratch_root/bsd-prepare"
make_bsd_stubs "$bsd_prep_dir"
bsd_prep=$(bsd_path "$bsd_prep_dir")
# rrp <PATH> <args...>   rr with a different PATH.
rrp() {
    local p=$1
    shift
    PATH="$p" rr "$@"
}

case_desc=prepare_without_sed_i_or_gnu_hash
repo=$(new_release_repo)
rr prepare v99.0.0 --date 2026-12-02
assert_eq "rc gnu" 0 "$rc"
want_sums=$(cat "$repo/SHA256SUMS")
repo=$(new_release_repo)
rrp "$bsd_prep" prepare v99.0.0 --date 2026-12-02
assert_eq "rc stubbed" 0 "$rc"
assert_eq "no sed or hash error" "" "$err"
assert_eq "SHA256SUMS bytes" "$want_sums" "$(cat "$repo/SHA256SUMS")"
assert_eq ".TH" '.TH CODEO 1 "2026-12-02" "codeo 99.0.0" "codeo manual"' "$(cd "$repo" && th_line "$tpl_dir/codeo.1")"
assert_eq "CODEO_VERSION" "CODEO_VERSION=99.0.0" "$(grep '^CODEO_VERSION=' "$repo/$tpl_dir/codeo")"
verify_rc=0
verify_sums "$repo" || verify_rc=$?
assert_eq "SHA256SUMS verifies" 0 "$verify_rc"

# The nested run is skipped inside itself (CODEO_RELEASE_TEST_NESTED, which tests/gnu-free-release.test.sh also sets to skip
# it). It runs this file's cases up to, not including, the publish section at a repository that has just been prepared as a
# release, and stops there because the nested invocation also sets CODEO_RELEASE_TEST_STOP_AT_PUBLISH; the publish cases
# build their own repositories, run once on the checkout under test, and the release pull request's own CI runs the whole
# file there. The release docs and BSD prepare cases above run in the nested run too.
case_desc=release_tests_survive_a_release
if [[ -z ${CODEO_RELEASE_TEST_NESTED:-} ]]; then
    # v98.0.0, not v99.0.0: the nested file cuts v99.0.0 itself and needs a lower current version
    repo=$(new_release_repo v98.0.0)
    rr prepare v98.0.0 --date 2026-12-02
    assert_eq "fixture prepare rc" 0 "$rc"
    (cd "$plugin_root" && cp -R tests docs CONTRIBUTING.md "$repo/")
    commit_all "release v98.0.0"
    nested_rc=0
    nested_out=$(cd "$repo" && env -u CODEO_RELEASE_TEST_CMD -u CODEO_RELEASE_RAW_BASE CODEO_RELEASE_TEST_NESTED=1 CODEO_RELEASE_TEST_STOP_AT_PUBLISH=1 \
        bash tests/release.test.sh 2>&1) || nested_rc=$?
    assert_eq "nested rc" 0 "$nested_rc"
    assert_contains "nested run ends before publish" "nested: stopped before publish" "$nested_out"
    assert_eq "nested last line" "all cases passed" "$(printf '%s\n' "$nested_out" | tail -n 1)"
fi

if [[ -n ${CODEO_RELEASE_TEST_STOP_AT_PUBLISH:-} ]]; then
    echo "nested: stopped before publish"
    finish_cases
fi

# ---- publish ----------------------------------------------------------------------------------------

# A stub gh first on PATH. It records each call to $gh_dir/calls; "release create" saves the notes file it is
# given to $gh_dir/notes and exits 0 (1 while $gh_dir/fail_create exists); "auth status" exits 0 (1 while
# $gh_dir/fail_auth exists); "release download" copies
# $gh_dir/sums into --dir.
gh_dir="$scratch_root/gh"
mkdir -p "$gh_dir/bin"
cat > "$gh_dir/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$GH_STUB_DIR/calls"
prev=
for a in "$@"; do
    [[ $prev == --notes-file ]] && cp "$a" "$GH_STUB_DIR/notes"
    [[ $prev == --dir ]] && dl_dir=$a
    prev=$a
done
case "${1:-} ${2:-}" in
"auth status")
    if [[ -e $GH_STUB_DIR/fail_auth ]]; then echo "stub gh: not logged in" >&2; exit 1; fi
    ;;
"release create")
    if [[ -e $GH_STUB_DIR/fail_create ]]; then echo "stub gh: create failed" >&2; exit 1; fi
    ;;
"release view")
    if [[ -e $GH_STUB_DIR/fail_view ]]; then echo "stub gh: view failed" >&2; exit 1; fi
    ;;
"release download") cp "$GH_STUB_DIR/sums" "$dl_dir/SHA256SUMS" ;;
esac
exit 0
STUB
chmod +x "$gh_dir/bin/gh"
export GH_STUB_DIR="$gh_dir" PATH="$gh_dir/bin:$PATH"
export CODEO_RELEASE_TEST_CMD=true CODEO_RELEASE_RAW_BASE="file://$scratch_root/raw"
gh_calls() { cat "$gh_dir/calls" 2>/dev/null || true; }
origin_tag() { (cd "$repo" && git ls-remote --tags origin "$1"); }

# Builds the "merged" release: a scratch repository with prepare run, committed and pushed to origin's main.
# Sets repo and rel_sha, resets the gh stub and lays the release commit's files out under the raw base.
new_published_repo() {
    repo=$(new_release_repo)
    rr prepare v99.0.0 --date 2026-12-02
    assert_eq "fixture prepare rc" 0 "$rc"
    commit_all "release v99.0.0"
    (cd "$repo" && git push -q origin HEAD:main)
    rel_sha=$(cd "$repo" && git rev-parse HEAD)
    rm -rf "$gh_dir/calls" "$gh_dir/notes" "$gh_dir/fail_create" "$gh_dir/fail_view" "$gh_dir/fail_auth" "$scratch_root/raw"
    cp "$repo/SHA256SUMS" "$gh_dir/sums"
    local f
    for f in $covered_paths; do
        mkdir -p "$scratch_root/raw/v99.0.0/$(dirname "$f")"
        (cd "$repo" && git show "$rel_sha:$f") > "$scratch_root/raw/v99.0.0/$f"
    done
}
# Commits the current working tree on top of the release commit and pushes it to origin's main.
push_main() { commit_all "$1"; (cd "$repo" && git push -q origin HEAD:main); }

case_desc=publish_dry_run_creates_nothing
new_published_repo
rr publish v99.0.0 --dry-run
assert_eq "rc" 0 "$rc"
assert_eq "no origin tag" "" "$(origin_tag v99.0.0)"
assert_eq "no local tag" "" "$(cd "$repo" && git tag -l v99.0.0)"
assert_not_contains "no gh create" "release create" "$(gh_calls)"
assert_contains "lists the tag" "git tag v99.0.0 $rel_sha" "$out"
assert_contains "lists the push" "git push origin v99.0.0" "$out"
assert_contains "lists the release" "gh release create v99.0.0 --verify-tag --title v99.0.0" "$out"
assert_clean

case_desc=publish_tags_and_releases
new_published_repo
rr publish v99.0.0
assert_eq "rc" 0 "$rc"
assert_contains "tag at the release commit" "$rel_sha	refs/tags/v99.0.0" "$(origin_tag v99.0.0)"
assert_eq "lightweight" commit "$(cd "$repo" && git cat-file -t v99.0.0)"
assert_contains "release create" "release create v99.0.0 --verify-tag --title v99.0.0 --notes-file" "$(gh_calls)"
assert_contains "attaches the sums" "SHA256SUMS" "$(grep 'release create' "$gh_dir/calls")"
assert_not_contains "no generated notes" "--generate-notes" "$(gh_calls)"
assert_clean

case_desc=publish_notes_are_the_changelog_section
new_published_repo
prev=$(awk '/^## / { n++; if (n == 2) { print; exit } }' "$repo/CHANGELOG.md")
if [[ -z $prev ]]; then echo "FAIL: $case_desc — no previous heading in CHANGELOG.md"; failures=$((failures + 1)); fi
rr publish v99.0.0
assert_eq "rc" 0 "$rc"
assert_eq "first line" "Config schema:" "$(head -n 1 "$gh_dir/notes" | cut -c1-14)"
assert_not_contains "no own heading" "## v99.0.0" "$(cat "$gh_dir/notes")"
assert_not_contains "no previous release" "$prev" "$(cat "$gh_dir/notes")"
assert_not_contains "no next heading" "## " "$(cat "$gh_dir/notes")"

case_desc=publish_refuses_pin_disagreement
new_published_repo
edit_in_place 's/"ref": "v99.0.0"/"ref": "v99.0.1"/' "$repo/.codeo/config.json"
push_main "skew the pin"
rr publish v99.0.0 --commit "$(cd "$repo" && git rev-parse HEAD)"
assert_eq "rc" 1 "$rc"
assert_contains "names the pin" "99.0.1" "$err"
assert_eq "no origin tag" "" "$(origin_tag v99.0.0)"
assert_not_contains "no gh create" "release create" "$(gh_calls)"

case_desc=publish_refuses_stale_sums
new_published_repo
printf 'x' >> "$repo/.devcontainer/codeo-track.sh"
push_main "change a covered file"
rr publish v99.0.0 --commit "$(cd "$repo" && git rev-parse HEAD)"
assert_eq "rc" 1 "$rc"
assert_contains "names SHA256SUMS" "SHA256SUMS" "$err"
assert_eq "no origin tag" "" "$(origin_tag v99.0.0)"
assert_eq "no local tag" "" "$(cd "$repo" && git tag -l v99.0.0)"

case_desc=publish_refuses_a_sums_list_missing_a_path
new_published_repo
edit_in_place '/  install.sh$/d' "$repo/SHA256SUMS"
push_main "drop install.sh from the sums"
rr publish v99.0.0 --commit "$(cd "$repo" && git rev-parse HEAD)"
assert_eq "rc" 1 "$rc"
assert_contains "names SHA256SUMS" "SHA256SUMS" "$err"
assert_eq "no origin tag" "" "$(origin_tag v99.0.0)"

case_desc=publish_refuses_a_sums_list_with_an_extra_path
new_published_repo
printf '%s  %s\n' "$(sha256_of "$repo/tools/release.sh")" tools/release.sh >> "$repo/SHA256SUMS"
push_main "add an extra path to the sums"
rr publish v99.0.0 --commit "$(cd "$repo" && git rev-parse HEAD)"
assert_eq "rc" 1 "$rc"
assert_contains "names SHA256SUMS" "SHA256SUMS" "$err"
assert_eq "no origin tag" "" "$(origin_tag v99.0.0)"

case_desc=publish_commit_option_tags_the_release_commit
new_published_repo
printf 'x' >> "$repo/.devcontainer/codeo-track.sh"
push_main "later change to a covered file"
rr publish v99.0.0 --commit "$rel_sha"
assert_eq "rc" 0 "$rc"
assert_contains "tag at the release commit" "$rel_sha	refs/tags/v99.0.0" "$(origin_tag v99.0.0)"

case_desc=publish_refuses_a_tip_past_the_release_commit
new_published_repo
printf "later\n" > "$repo/notes.txt"
push_main "add a note"
rr publish v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "names --commit" "--commit" "$err"
assert_contains "names the release sha" "${rel_sha:0:7}" "$err"
assert_eq "no origin tag" "" "$(origin_tag v99.0.0)"
assert_not_contains "no gh create" "release create" "$(gh_calls)"
rr publish v99.0.0 --commit "$rel_sha"
assert_eq "rc with --commit" 0 "$rc"
assert_contains "tag at the release commit" "$rel_sha	refs/tags/v99.0.0" "$(origin_tag v99.0.0)"

case_desc=publish_refuses_a_tip_with_a_later_version
new_published_repo
edit_in_place 's/"version": "99.0.0"/"version": "99.0.1"/' "$repo/.claude-plugin/plugin.json"
push_main "bump the version"
rr publish v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "names --commit" "--commit" "$err"
assert_contains "names the release sha" "${rel_sha:0:7}" "$err"
assert_eq "no origin tag" "" "$(origin_tag v99.0.0)"
assert_not_contains "no gh create" "release create" "$(gh_calls)"
rr publish v99.0.0 --commit "$rel_sha"
assert_eq "rc with --commit" 0 "$rc"
assert_contains "tag at the release commit" "$rel_sha	refs/tags/v99.0.0" "$(origin_tag v99.0.0)"

case_desc=publish_refuses_a_commit_not_on_the_base
new_published_repo
(cd "$repo" && git commit -q --allow-empty -m "unmerged")
rr publish v99.0.0 --commit "$(cd "$repo" && git rev-parse HEAD)"
assert_eq "rc" 1 "$rc"
assert_eq "no origin tag" "" "$(origin_tag v99.0.0)"

case_desc=publish_refuses_existing_tag
new_published_repo
(cd "$repo" && git tag v99.0.0 && git push -q origin v99.0.0 && git tag -d v99.0.0 >/dev/null)
rr publish v99.0.0
assert_eq "rc origin tag" 1 "$rc"
assert_contains "names tag" "v99.0.0" "$err"
assert_not_contains "no gh create" "release create" "$(gh_calls)"
new_published_repo
(cd "$repo" && git tag v99.0.0)
rr publish v99.0.0
assert_eq "rc local tag" 1 "$rc"
assert_eq "no origin tag" "" "$(origin_tag v99.0.0)"

case_desc=publish_refuses_failing_suite
new_published_repo
CODEO_RELEASE_TEST_CMD=false rr publish v99.0.0
assert_eq "rc" 1 "$rc"
assert_eq "no origin tag" "" "$(origin_tag v99.0.0)"
assert_not_contains "no gh create" "release create" "$(gh_calls)"

case_desc=publish_refuses_a_missing_tool
new_published_repo
nogh="$scratch_root/nogh"
if [[ ! -d $nogh ]]; then
    mkdir -p "$nogh"
    for d in /usr/bin /bin; do
        for f in "$d"/*; do
            [[ -x $f && ${f##*/} != gh && ! -e $nogh/${f##*/} ]] && ln -s "$f" "$nogh/${f##*/}"
        done
    done
fi
for flags in "" "--dry-run"; do
    rc=0
    # shellcheck disable=SC2086
    out=$(cd "$repo" && PATH="$nogh" bash tools/release.sh publish v99.0.0 $flags 2>"$scratch_root/err") || rc=$?
    err=$(cat "$scratch_root/err")
    assert_eq "rc [$flags]" 1 "$rc"
    assert_contains "names gh [$flags]" "gh" "$err"
    assert_contains "release line [$flags]" "release:" "$err"
    assert_eq "no origin tag [$flags]" "" "$(origin_tag v99.0.0)"
done

case_desc=publish_refuses_when_gh_is_not_logged_in
new_published_repo
: > "$gh_dir/fail_auth"
for flags in "" "--dry-run"; do
    # shellcheck disable=SC2086
    rr publish v99.0.0 $flags
    assert_eq "rc [$flags]" 1 "$rc"
    assert_contains "names auth [$flags]" "gh auth status" "$err"
    assert_eq "no origin tag [$flags]" "" "$(origin_tag v99.0.0)"
    assert_not_contains "no gh create [$flags]" "release create" "$(gh_calls)"
done
rm -f "$gh_dir/fail_auth"

case_desc=publish_refuses_a_version_that_is_not_the_commits
new_published_repo
rr publish v99.0.1
assert_eq "rc" 1 "$rc"
assert_contains "names the commit's version" "99.0.0" "$err"
assert_contains "names the tag's version" "99.0.1" "$err"
assert_eq "no origin tag" "" "$(origin_tag v99.0.1)"

case_desc=publish_keeps_the_tag_when_the_release_fails
new_published_repo
: > "$gh_dir/fail_create"
rr publish v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "tag stays on origin" "refs/tags/v99.0.0" "$(origin_tag v99.0.0)"
assert_contains "prints the repair command" "gh release create v99.0.0 --verify-tag" "$err"

case_desc=publish_detects_a_published_file_that_differs
new_published_repo
printf 'x' >> "$scratch_root/raw/v99.0.0/.devcontainer/codeo-host.sh"
rr publish v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "names the path" ".devcontainer/codeo-host.sh" "$err"
assert_contains "tag stays on origin" "refs/tags/v99.0.0" "$(origin_tag v99.0.0)"

case_desc=publish_detects_a_release_asset_that_differs
new_published_repo
echo "deadbeef  install.sh" > "$gh_dir/sums"
rr publish v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "names SHA256SUMS" "SHA256SUMS" "$err"
assert_contains "tag stays on origin" "refs/tags/v99.0.0" "$(origin_tag v99.0.0)"

case_desc=publish_reports_a_fetch_failure_as_one
new_published_repo
rm -f "$scratch_root/raw/v99.0.0/install.sh"
rr publish v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "says cannot fetch" "cannot fetch" "$err"
assert_contains "names the path" "v99.0.0/install.sh" "$err"
assert_not_contains "not a mismatch" "does not match" "$err"
assert_contains "says where the clone is" "the clone is kept at" "$err"
assert_contains "tag stays on origin" "refs/tags/v99.0.0" "$(origin_tag v99.0.0)"

case_desc=publish_post_tag_failures_say_where_the_clone_is
new_published_repo
printf 'x' >> "$scratch_root/raw/v99.0.0/install.sh"
rr publish v99.0.0
assert_contains "mismatch says where" "the clone is kept at" "$err"
new_published_repo
echo "deadbeef  install.sh" > "$gh_dir/sums"
rr publish v99.0.0
assert_contains "asset differs says where" "the clone is kept at" "$err"
new_published_repo
: > "$gh_dir/fail_create"
rr publish v99.0.0
assert_contains "create failure says where" "the clone is kept at" "$err"

case_desc=publish_warns_when_a_test_override_is_set
new_published_repo
for flags in "--dry-run" ""; do
    # shellcheck disable=SC2086
    rr publish v99.0.0 $flags
    assert_eq "rc set [$flags]" 0 "$rc"
    assert_contains "test cmd warning [$flags]" "release: warning: CODEO_RELEASE_TEST_CMD is set (true);" "$err"
    assert_contains "raw base warning [$flags]" "release: warning: CODEO_RELEASE_RAW_BASE is set (file://$scratch_root/raw);" "$err"
done
new_published_repo
rc=0
out=$(cd "$repo" && env -u CODEO_RELEASE_RAW_BASE bash tools/release.sh publish v99.0.0 --dry-run \
    2>"$scratch_root/err") || rc=$?
err=$(cat "$scratch_root/err")
assert_eq "rc unset" 0 "$rc"
assert_not_contains "no raw base warning when unset" "CODEO_RELEASE_RAW_BASE" "$err"

# Made here, after the stub gh is on PATH: the stubs link the tools found on PATH now, and these cases run publish, which calls gh.
bsd_dir="$scratch_root/bsd"
make_bsd_stubs "$bsd_dir"
bsd=$(bsd_path "$bsd_dir")

case_desc=publish_checks_sums_with_shasum_only
new_published_repo
rrp "$bsd" publish v99.0.0 --dry-run
assert_eq "rc accepts" 0 "$rc"
assert_not_contains "no missing tool" "missing" "$err"
printf 'x' >> "$repo/.devcontainer/codeo-track.sh"
push_main "change a covered file"
rrp "$bsd" publish v99.0.0 --commit "$(cd "$repo" && git rev-parse HEAD)"
assert_eq "rc refuses" 1 "$rc"
assert_contains "names SHA256SUMS" "SHA256SUMS does not match" "$err"
assert_eq "no origin tag" "" "$(origin_tag v99.0.0)"

case_desc=publish_needs_a_hash_tool
new_published_repo
only_dir="$scratch_root/no-hash-tools"
mkdir -p "$only_dir"
for f in "$bsd_dir/nosha256"/*; do ln -sf "$(readlink "$f")" "$only_dir/${f##*/}"; done
ln -sf "$bsd_dir/date" "$bsd_dir/sed" "$only_dir/"
rrp "$only_dir" publish v99.0.0 --dry-run
assert_eq "rc" 1 "$rc"
assert_contains "names the tools" "publish needs these tools, missing:" "$err"
assert_contains "names the GNU tool" "256sum" "$err"
assert_contains "names shasum" "shasum" "$err"

case_desc=publish_confirm_prompt_aborts_on_no_and_publishes_on_yes_with_view_and_worktree_cleanup
new_published_repo
# Create a clean linked worktree on release/v99.0.0 from main checkout to verify post-publish cleanup.
(cd "$repo" && git checkout -q main && git branch -f release/v99.0.0 "$rel_sha" && git worktree add -q "$scratch_root/wt-clean" release/v99.0.0)
# Answer 'n': prints summary, aborts with exit 1, creates no tag/release, keeps worktree.
rc=0
out=$(cd "$repo" && CODEO_RELEASE_CONFIRM=1 bash tools/release.sh publish v99.0.0 <<<"n" 2>"$scratch_root/err") || rc=$?
err=$(cat "$scratch_root/err")
assert_eq "abort rc" 1 "$rc"
assert_contains "summary tag and sha" "release: summary: tag v99.0.0 at $rel_sha" "$out"
assert_contains "summary lists install.sh" "install.sh" "$out"
assert_contains "prompted" "publish v99.0.0 at ${rel_sha:0:12}? [y/N]" "$err"
assert_contains "aborted msg" "aborted; nothing was published" "$err"
assert_eq "no origin tag on abort" "" "$(origin_tag v99.0.0)"
[[ -d "$scratch_root/wt-clean" ]] || fail "clean worktree removed on abort"
# Answer 'y': publishes, runs gh release view, and removes clean release worktree.
rc=0
out=$(cd "$repo" && CODEO_RELEASE_CONFIRM=1 bash tools/release.sh publish v99.0.0 <<<"y" 2>"$scratch_root/err") || rc=$?
err=$(cat "$scratch_root/err")
assert_eq "confirm yes rc" 0 "$rc"
assert_contains "tag pushed" "$rel_sha	refs/tags/v99.0.0" "$(origin_tag v99.0.0)"
assert_contains "gh release view called" "release view v99.0.0" "$(gh_calls)"
assert_contains "worktree removed note" "removed release worktree" "$out"
[[ ! -e "$scratch_root/wt-clean" ]] || fail "clean release worktree was not removed"
# --yes skips confirmation even with CODEO_RELEASE_CONFIRM=1; dirty release worktree is kept.
new_published_repo
(cd "$repo" && git checkout -q main && git branch -f release/v99.0.0 "$rel_sha" && git worktree add -q "$scratch_root/wt-dirty" release/v99.0.0)
echo "local edit" > "$scratch_root/wt-dirty/untracked.txt"
rc=0
out=$(cd "$repo" && CODEO_RELEASE_CONFIRM=1 bash tools/release.sh publish v99.0.0 --yes </dev/null 2>"$scratch_root/err") || rc=$?
err=$(cat "$scratch_root/err")
assert_eq "--yes rc" 0 "$rc"
assert_contains "dirty worktree kept note" "kept dirty release worktree" "$err"
[[ -d "$scratch_root/wt-dirty" ]] || fail "dirty release worktree was removed"

case_desc=publish_verified_tree_skips_tests_only_on_exact_match
new_published_repo
tree_sha=$(cd "$repo" && git rev-parse "${rel_sha}^{tree}")
# Override test command with a failing sentinel to prove --verified-tree skips it on exact match.
rc=0
out=$(cd "$repo" && PATH="$gh_dir:$PATH" CODEO_RELEASE_RAW_BASE="file://$scratch_root/raw" \
    CODEO_RELEASE_TEST_CMD='echo "SHOULD NOT RUN TESTS" >&2; exit 1' \
    CODEO_PROGRESS=1 \
    bash tools/release.sh publish v99.0.0 --dry-run --verified-tree "$tree_sha" 2>"$scratch_root/err") || rc=$?
err=$(cat "$scratch_root/err")
assert_eq "exact match rc" 0 "$rc"
assert_contains "notes verified tree" "verified tree ${tree_sha:0:12}" "$err"
assert_not_contains "did not run test sentinel" "SHOULD NOT RUN TESTS" "$err"
# Wrong tree SHA -> fails closed before tagging or publishing.
wrong_tree="0000000000000000000000000000000000000000"
rr publish v99.0.0 --dry-run --verified-tree "$wrong_tree"
assert_eq "mismatch rc" 1 "$rc"
assert_contains "mismatch message" "does not match --verified-tree" "$err"
# Malformed --verified-tree -> usage error (exit 2).
rr publish v99.0.0 --dry-run --verified-tree "not-a-sha"
assert_eq "malformed sha rc" 2 "$rc"
assert_contains "malformed message" "--verified-tree must be a 40-char hex tree SHA" "$err"
# Without --verified-tree, the failing test sentinel runs and fails publish.
rc=0
out=$(cd "$repo" && PATH="$gh_dir:$PATH" CODEO_RELEASE_RAW_BASE="file://$scratch_root/raw" \
    CODEO_RELEASE_TEST_CMD='echo "SHOULD NOT RUN TESTS" >&2; exit 1' \
    bash tools/release.sh publish v99.0.0 --dry-run 2>"$scratch_root/err") || rc=$?
err=$(cat "$scratch_root/err")
assert_eq "without flag runs tests" 1 "$rc"
assert_contains "ran tests sentinel" "SHOULD NOT RUN TESTS" "$err"

case_desc=publish_prints_pin_sha_and_pin_sha_records_tag_commit
new_published_repo
rr publish v99.0.0 --yes
assert_eq "publish rc" 0 "$rc"
assert_contains "publish prints pin-sha hint" "release: pin plugin.sha on main to $rel_sha with: bash tools/release.sh pin-sha v99.0.0" "$out"
rr pin-sha v99.0.0
assert_eq "pin-sha rc" 0 "$rc"
assert_eq "plugin.sha written" "$rel_sha" "$(cd "$repo" && jq -r .plugin.sha .codeo/config.json)"
assert_contains "pin-sha output" "release: pinned plugin.sha for v99.0.0 to $rel_sha" "$out"
rr pin-sha v99.9.9
assert_eq "wrong tag rc" 1 "$rc"
assert_contains "wrong tag msg" "plugin.ref is v99.0.0, expected v99.9.9" "$err"

case_desc=release_skill_lives_in_plugin_and_not_repo_local
[[ ! -e "$plugin_root/.claude/skills/release/SKILL.md" ]] || fail "stale .claude/skills/release/SKILL.md still exists"
[[ -f "$plugin_root/skills/release/SKILL.md" ]] || fail "missing skills/release/SKILL.md"

finish_cases
