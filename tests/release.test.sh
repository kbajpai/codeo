#!/usr/bin/env bash
# Exercises tools/release.sh in scratch git repositories built from the real tracked files, with a
# local bare repository as origin.
#
#   release.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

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

# Tracked paths of the real checkout that the scratch repository copies. If containers.sh --force
# later writes a file the copy does not track, the copy lacks a seed file: add it here.
seed_paths=(.claude-plugin .codeo/config.json .codeo/overlays .devcontainer .sbx templates scripts lib tools
    install.sh CHANGELOG.md changelog.d)

# Builds a scratch repository on branch release/<version> (default v99.0.0) with a local bare origin;
# prints its path.
new_release_repo() {
    local version=${1:-v99.0.0} repo f
    repo=$(mktemp -d "$scratch_root/repo.XXXXXX")
    while IFS= read -r f; do
        [[ -e $plugin_root/$f ]] || continue
        mkdir -p "$repo/$(dirname "$f")"
        cp -p "$plugin_root/$f" "$repo/$f"
    done < <(cd "$plugin_root" && git ls-files --cached --others --exclude-standard -- "${seed_paths[@]}")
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

# Runs tools/release.sh in $repo with the given arguments; sets rc, out and err.
rr() {
    local errf="$scratch_root/err"
    rc=0
    out=$(cd "$repo" && bash tools/release.sh "$@" 2>"$errf") || rc=$?
    err=$(cat "$errf")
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
sed -i 's/"ref": "v1.0.14"/"ref": "v1.0.13"/' "$repo/.codeo/config.json"
commit_all "skew the pin"
rr prepare v99.0.0
assert_eq "rc" 1 "$rc"
assert_contains "names pin" "1.0.13" "$err"
assert_contains "names version" "1.0.14" "$err"
assert_clean

case_desc=accepts_pin_agreeing_with_version
repo=$(new_release_repo)
rr prepare v99.0.0
assert_not_contains "no disagreement" "disagree" "$err"
assert_eq "rc" 0 "$rc"
assert_clean

case_desc=refuses_version_not_higher
repo=$(new_release_repo v1.0.14)
rr prepare v1.0.14
assert_eq "rc equal" 1 "$rc"
assert_clean
repo=$(new_release_repo v1.0.13)
rr prepare v1.0.13
assert_eq "rc lower" 1 "$rc"
assert_clean

case_desc=refuses_codeo_version_mismatch
repo=$(new_release_repo)
sed -i 's/^CODEO_VERSION=.*/CODEO_VERSION=1.0.13/' "$repo/templates/containers/.devcontainer/codeo"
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

if ((failures > 0)); then
    echo "$failures failure(s)"
    exit 1
fi
echo "all cases passed"
