#!/usr/bin/env bash
# Exercises `codeo-track.sh holder <N>` against a read-only stub `gh` (answers only `gh api` GETs, no
# jq, no network): the comment lives as a file in a scratch dir and every call is logged with all its
# arguments. Never touches the real gh.
#
#   track-holder.test.sh
#       Exits non-zero naming the first failing case; prints "all cases passed" otherwise.
set -uo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$root/.devcontainer/codeo-track.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
stub_bin=$work/bin
state=$work/state
mkdir -p "$stub_bin"

# State: $state/list_<N> ("<id> <association>" per comment), $state/body_<id>, $state/calls (every call,
# all arguments), $state/fail (any call fails). A write call (-X other than GET, or -F) is answered with
# a failure and logged, so a test can see it.
cat > "$stub_bin/gh" <<'STUB'
#!/usr/bin/env bash
[[ ${1:-} == api ]] || { echo "gh-stub: only api" >&2; exit 1; }
echo "$*" >> "$GH_STATE/calls"
shift
method=GET path=
while [[ $# -gt 0 ]]; do
    case $1 in
        -X) method=$2; shift 2 ;;
        -F) method=WRITE; shift 2 ;;
        --jq|--paginate) [[ $1 == --jq ]] && shift; shift ;;
        -*) shift ;;
        *) path=$1; shift ;;
    esac
done
[[ $method == GET && ! -f $GH_STATE/fail ]] || exit 1
marker='<!-- codeo:tracking -->'
case $path in
    repos/acme/widgets/issues/*/comments)
        n=${path#repos/acme/widgets/issues/}; n=${n%/comments}
        [[ -f $GH_STATE/list_$n ]] || exit 0
        while read -r id assoc; do
            case $assoc in OWNER|MEMBER|COLLABORATOR) ;; *) continue ;; esac
            first=$(head -n1 "$GH_STATE/body_$id" 2>/dev/null)
            [[ $first == "$marker"* ]] && echo "$id"
        done < "$GH_STATE/list_$n"
        exit 0 ;;
    repos/acme/widgets/issues/comments/*)
        [[ -f $GH_STATE/body_${path##*/} ]] || exit 1
        cat "$GH_STATE/body_${path##*/}"; exit 0 ;;
esac
exit 1
STUB
chmod +x "$stub_bin/gh"
export GH_STATE=$state
export CODEO_REPO_URL=https://github.com/acme/widgets.git
export CODEO_TRACK_HOST=box1 CODEO_TRACK_NOW=2026-11-22T10:00:00Z
unset CODEO_TRACK_TTY

failures=0
case_desc=
fail() { echo "FAIL: $case_desc - $*"; failures=$((failures + 1)); }
assert_eq() { [[ $2 == "$3" ]] || fail "$1: want [$2] got [$3]"; }
assert_has() { [[ $3 == *"$2"* ]] || fail "$1: want [$2] in [$3]"; }
assert_not() { [[ $3 != *"$2"* ]] || fail "$1: did not want [$2] in [$3]"; }
calls() { cat "$state/calls" 2>/dev/null; }
reset() { rm -rf "$state"; mkdir -p "$state"; : > "$state/calls"; }
run() { out=$(PATH="$stub_bin:$PATH" bash "$script" "$@" 2>&1 < /dev/null); rc=$?; }

hdr='| Kind | Name | Host | Status | Created (UTC) | Removed (UTC) |'
fixture() { # fixture <rows...>: the tracking comment 77 of issue 152
    echo "77 OWNER" > "$state/list_152"
    { printf '<!-- codeo:tracking -->\nnote\n\n%s\n|---|---|---|---|---|---|\n' "$hdr"
      for r in "$@"; do printf '%s\n' "$r"; done
      printf '\nfooter\n'; } > "$state/body_77"
}

t_holder_prints_the_host_of_the_live_container_row() {
    reset
    fixture '| branch | `feat/x` | | active | 2026-11-01T00:00:00Z | |' \
        '| container | `codeo-152` | pool-a | active | 2026-11-02T00:00:00Z | |' \
        '| container | `codeo-152-old` | pool-z | active | 2026-11-01T00:00:00Z | |' \
        '| sandbox | `sbx-152` | pool-s | active | 2026-11-03T00:00:00Z | |'
    run holder 152
    assert_eq rc 0 "$rc"; assert_eq out "pool-a" "$out"
}

t_holder_ignores_removed_rows() {
    reset
    fixture '| container | `codeo-152` | pool-a | removed | 2026-11-02T00:00:00Z | 2026-11-05T00:00:00Z |' \
        '| container | `codeo-152` | pool-b | active | 2026-11-06T00:00:00Z | |'
    run holder 152
    assert_eq rc 0 "$rc"; assert_eq out "pool-b" "$out"
    reset
    fixture '| container | `codeo-152` | pool-a | removed | 2026-11-02T00:00:00Z | 2026-11-05T00:00:00Z |'
    run holder 152
    assert_eq rc3 3 "$rc"; assert_has out "track:" "$out"
}

t_holder_exits_3_without_a_comment_or_row() {
    reset
    run holder 152
    assert_eq rc-nocomment 3 "$rc"; assert_has out "track:" "$out"
    assert_eq lines 1 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
    reset
    fixture '| branch | `feat/x` | | active | 2026-11-01T00:00:00Z | |'
    run holder 152
    assert_eq rc-norow 3 "$rc"; assert_has out "track:" "$out"
    assert_eq lines 1 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
}

t_holder_exits_3_when_gh_fails() {
    reset
    fixture '| container | `codeo-152` | pool-a | active | 2026-11-02T00:00:00Z | |'
    : > "$state/fail"
    run holder 152
    assert_eq rc 3 "$rc"; assert_has out "track:" "$out"
    assert_not out "pool-a" "$out"
    assert_eq lines 1 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
}

t_holder_never_writes() {
    reset
    fixture '| container | `codeo-152` | pool-a | active | 2026-11-02T00:00:00Z | |'
    run holder 152
    run holder 999
    assert_not PATCH "PATCH" "$(calls)"; assert_not POST "POST" "$(calls)"
    assert_not DELETE "DELETE" "$(calls)"; assert_not body "-F" "$(calls)"
    assert_not X "-X" "$(calls)"
    [[ -s $state/calls ]] || fail "no gh call was made at all"
}

t_help_and_usage_name_holder() {
    reset
    run --help
    assert_eq rc 0 "$rc"; assert_has help "codeo-track.sh holder <N>" "$out"
    run holder --help
    assert_eq rc-h 0 "$rc"; assert_has help2 "codeo-track.sh holder <N>" "$out"
    run holder
    assert_eq rc-usage 2 "$rc"; assert_has usage "usage: codeo-track.sh holder <N>" "$out"
    run holder abc
    assert_eq rc-bad 2 "$rc"
    run bogus
    assert_has usage-all "codeo-track.sh holder <N>" "$out"
}

cases=(
    t_holder_prints_the_host_of_the_live_container_row
    t_holder_ignores_removed_rows
    t_holder_exits_3_without_a_comment_or_row
    t_holder_exits_3_when_gh_fails
    t_holder_never_writes
    t_help_and_usage_name_holder
)
for case_desc in "${cases[@]}"; do "$case_desc"; done

if ((failures)); then echo "$failures failure(s)"; exit 1; fi
echo "all cases passed"
