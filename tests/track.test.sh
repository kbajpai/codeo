#!/usr/bin/env bash
# Exercises .devcontainer/codeo-track.sh against a stateful stub `gh` (answers only `gh api`, no
# jq, no network): comments live as files in a scratch dir, POST/PATCH rewrite them, every call is
# logged. Never touches the real gh.
#
#   track.test.sh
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

# State layout: $state/list_<N> (one row per comment of the issue, in API order: "<id> <association>"),
# $state/body_<id>, $state/calls (log), $state/fail (any call fails), $state/failread (GETs fail),
# $state/failbody (comment body reads fail),
# $state/failrelist (after a POST, listing fails), $state/norecognise (after a POST, listing matches nothing),
# $state/race_body (when present, a POST also makes an older valid comment 50 with that body appear).
# $state/race (a table row): before the stub serves a comment body for the second time it inserts that
# row into the table and deletes the file; $state/raceall does so (a fresh row) before EVERY read from the
# second on. $state/reads_<id> counts the body reads.
# $state/nologin: `gh api user` fails; STUB_LOGIN is the login it answers (default alice).
# $state/after_patch (a sed script) is applied to the written body right after a PATCH, while
# $state/after_patch_n holds a count left (or "all"), simulating another writer's later write;
# $state/stale_once (a body): the first body read after a PATCH serves it instead; $state/failverify:
# body reads after a PATCH fail; $state/faildelete: DELETE fails; $state/failpatch: PATCH fails (POST still works).
# $state/errtext: when present, every failing exit above first prints its content on stderr.
# The stub does no jq: it applies the author-association and starts-with-marker conditions itself,
# and fails a list call whose --jq program text lacks author_association or startswith.
cat > "$stub_bin/gh" <<'STUB'
#!/usr/bin/env bash
[[ ${1:-} == api ]] || { echo "gh-stub: only api" >&2; exit 1; }
shift
method= path= bodyfile= jq=
marker='<!-- codeo:tracking -->'
while [[ $# -gt 0 ]]; do
    case $1 in
        -X) method=$2; shift 2 ;;
        -F) case $2 in body=@*) bodyfile=${2#body=@} ;; esac; shift 2 ;;
        --jq) jq=$2; shift 2 ;;
        --paginate) shift ;;
        -*) shift ;;
        *) path=$1; shift ;;
    esac
done
[[ -n $method ]] || { [[ -n $bodyfile ]] && method=POST || method=GET; }
echo "$method $path" >> "$GH_STATE/calls"
die() { [[ -f $GH_STATE/errtext ]] && cat "$GH_STATE/errtext" >&2; exit 1; }
[[ -f $GH_STATE/fail ]] && die
case $method in
    GET)
        if [[ $path == user ]]; then
            [[ -f $GH_STATE/nologin ]] && exit 1
            [[ $jq == .login ]] || { echo "gh-stub: user wants --jq .login" >&2; exit 1; }
            echo "${STUB_LOGIN:-alice}"; exit 0
        fi
        [[ -f $GH_STATE/failread ]] && die
        case $path in
            repos/acme/widgets/issues/*/comments)
                n=${path#repos/acme/widgets/issues/}; n=${n%/comments}
                if [[ $jq != *author_association* || $jq != *startswith* ]]; then
                    echo "gh-stub: --jq lacks author_association/startswith" >&2; echo bad > "$GH_STATE/jqbad"; exit 1
                fi
                [[ -f $GH_STATE/posted && -f $GH_STATE/failrelist ]] && exit 1
                [[ -f $GH_STATE/posted && -f $GH_STATE/norecognise ]] && exit 0
                [[ -f $GH_STATE/list_$n ]] || exit 0
                while read -r id assoc; do
                    case $assoc in OWNER|MEMBER|COLLABORATOR) ;; *) continue ;; esac
                    first=$(head -n1 "$GH_STATE/body_$id" 2>/dev/null)
                    [[ $first == "$marker"* ]] && echo "$id"
                done < "$GH_STATE/list_$n"
                exit 0 ;;
            repos/acme/widgets/issues/comments/*)
                cid=${path##*/}
                [[ -f $GH_STATE/failbody ]] && die
                [[ -f $GH_STATE/failverify && -f $GH_STATE/patched_$cid ]] && die
                if [[ -f $GH_STATE/stale_once && -f $GH_STATE/patched_$cid ]]; then
                    cat "$GH_STATE/stale_once"; rm -f "$GH_STATE/stale_once"; exit 0
                fi
                [[ -f $GH_STATE/body_$cid ]] || exit 1
                reads=$(cat "$GH_STATE/reads_$cid" 2>/dev/null || echo 0); reads=$((reads + 1)); echo "$reads" > "$GH_STATE/reads_$cid"
                newrow=
                if [[ $reads -ge 2 && -f $GH_STATE/raceall ]]; then newrow="| image | \`raced$reads\` | box2 | active | 2026-11-01T00:00:00Z | |"
                elif [[ $reads -eq 2 && -f $GH_STATE/race ]]; then newrow=$(cat "$GH_STATE/race"); rm -f "$GH_STATE/race"; fi
                if [[ -n $newrow ]]; then
                    awk -v row="$newrow" 'NR==FNR { if ($0 ~ /^\|/) last=NR; next } { print; if (FNR==last) print row }' \
                        "$GH_STATE/body_$cid" "$GH_STATE/body_$cid" > "$GH_STATE/body_$cid.new"
                    mv "$GH_STATE/body_$cid.new" "$GH_STATE/body_$cid"
                fi
                cat "$GH_STATE/body_$cid"; exit 0 ;;
        esac
        case $path in repos/*/issues/*/comments) exit 0 ;; esac
        exit 1 ;;
    POST)
        n=${path#repos/acme/widgets/issues/}; n=${n%/comments}
        if [[ -f $GH_STATE/race_body ]]; then
            echo "50 OWNER" >> "$GH_STATE/list_$n"; cp "$GH_STATE/race_body" "$GH_STATE/body_50"
        fi
        echo "99 OWNER" >> "$GH_STATE/list_$n"; cp "$bodyfile" "$GH_STATE/body_99"; cp "$bodyfile" "$GH_STATE/posted"
        echo 99; exit 0 ;;
    PATCH)
        [[ -f $GH_STATE/failpatch ]] && die
        id=${path##*/}
        cp "$bodyfile" "$GH_STATE/body_$id"; : > "$GH_STATE/patched_$id"
        if [[ -f $GH_STATE/after_patch && -f $GH_STATE/after_patch_n ]]; then
            left=$(cat "$GH_STATE/after_patch_n")
            if [[ $left == all || $left -gt 0 ]]; then
                sed -f "$GH_STATE/after_patch" "$GH_STATE/body_$id" > "$GH_STATE/body_$id.new"; mv "$GH_STATE/body_$id.new" "$GH_STATE/body_$id"
                [[ $left == all ]] || echo $((left - 1)) > "$GH_STATE/after_patch_n"
            fi
        fi
        exit 0 ;;
    DELETE)
        [[ -f $GH_STATE/faildelete ]] && die
        id=${path##*/}
        for l in "$GH_STATE"/list_*; do
            [[ -f $l ]] || continue
            grep -v "^$id " "$l" > "$l.new"; mv "$l.new" "$l"
        done
        rm -f "$GH_STATE/body_$id"; exit 0 ;;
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
body() { cat "$state/body_${1:-99}" 2>/dev/null; }
reset() { rm -rf "$state"; mkdir -p "$state"; : > "$state/calls"; }
# run <args...>: sets out (stdout+stderr) and rc, with the stub gh first on PATH.
run() { out=$(PATH="$stub_bin:$PATH" bash "$script" "$@" 2>&1 < /dev/null); rc=$?; }
run_in() { local input=$1; shift; out=$(printf '%s' "$input" | PATH="$stub_bin:$PATH" CODEO_TRACK_TTY=1 bash "$script" "$@" 2>&1); rc=$?; }

hdr='| Kind | Name | Host | Status | Created (UTC) | Removed (UTC) |'
fixture() { # fixture <id> <rows...>: a tracking comment 77-style with a hand-written line
    local id=$1; shift
    echo "$id OWNER" > "$state/list_152"
    { printf '<!-- codeo:tracking -->\nMy own note above the table.\n\n%s\n|---|---|---|---|---|---|\n' "$hdr"
      for r in "$@"; do printf '%s\n' "$r"; done
      printf '\nfooter kept\n'; } > "$state/body_$id"
}

case_desc=add_creates_once
reset
run add 152 container codeo-152
assert_eq rc 0 "$rc"; assert_eq out "" "$out"
assert_eq calls "GET repos/acme/widgets/issues/152/comments
POST repos/acme/widgets/issues/152/comments
GET repos/acme/widgets/issues/152/comments" "$(calls)"
posted=$(cat "$state/posted")
assert_eq first-line '<!-- codeo:tracking -->' "$(head -n1 "$state/posted")"
assert_has header "$hdr" "$posted"
assert_has row '| container | `codeo-152` | box1 | active | 2026-11-22T10:00:00Z | |' "$posted"
: > "$state/calls"
run add 152 container codeo-152
assert_eq rc2 0 "$rc"
assert_not post "POST" "$(calls)"; assert_not patch "PATCH" "$(calls)"

case_desc=add_edits_existing
reset; fixture 77 '| image | `x` | box1 | active | 2026-11-01T00:00:00Z | |'
run add 152 container codeo-152
assert_eq rc 0 "$rc"
assert_has patch "PATCH repos/acme/widgets/issues/comments/77" "$(calls)"
assert_not post "POST" "$(calls)"
b=$(body 77)
assert_has note "My own note above the table." "$b"
assert_has footer "footer kept" "$b"
assert_has old '| image | `x` | box1 | active | 2026-11-01T00:00:00Z | |' "$b"
assert_has new '| container | `codeo-152` | box1 | active | 2026-11-22T10:00:00Z | |' "$b"

case_desc=host_and_times
reset
run add 152 container codeo-152; run add 152 branch feat/x
b=$(body 99)
assert_has row '| container | `codeo-152` | box1 | active | 2026-11-22T10:00:00Z | |' "$b"
assert_has branch '| branch | `feat/x` | | active | 2026-11-22T10:00:00Z | |' "$b"

case_desc=mark_removed
reset
fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |' \
    '| image | `i1` | box1 | active | 2026-11-01T00:00:00Z | |' \
    '| volume | `v1` | box1 | active | 2026-11-01T00:00:00Z | |' \
    '| container | `c1` | box2 | active | 2026-11-01T00:00:00Z | |' \
    '| branch | `b1` | | active | 2026-11-01T00:00:00Z | |'
export CODEO_TRACK_NOW=2026-11-22T11:00:00Z
for k in "container c1" "image i1" "volume v1"; do run mark 152 $k removed; assert_eq "rc $k" 0 "$rc"; done
run mark 152 branch b1 deleted; assert_eq rc-branch 0 "$rc"
run mark 152 container nothere removed; assert_eq rc-none 0 "$rc"
b=$(body 77)
assert_has c1 '| container | `c1` | box1 | removed | 2026-11-01T00:00:00Z | 2026-11-22T11:00:00Z |' "$b"
assert_has i1 '| image | `i1` | box1 | removed | 2026-11-01T00:00:00Z | 2026-11-22T11:00:00Z |' "$b"
assert_has v1 '| volume | `v1` | box1 | removed | 2026-11-01T00:00:00Z | 2026-11-22T11:00:00Z |' "$b"
assert_has other-host '| container | `c1` | box2 | active | 2026-11-01T00:00:00Z | |' "$b"
assert_has branch '| branch | `b1` | | deleted | 2026-11-01T00:00:00Z | 2026-11-22T11:00:00Z |' "$b"
run mark 152 container nothere removed
: > "$state/calls"; run mark 152 container c1 removed
assert_not patch-noop "PATCH" "$(calls)"
run mark 152 container c1 deleted; assert_eq rc-deleted-usage 2 "$rc"
run add 152 container c1
assert_has history '| container | `c1` | box1 | removed |' "$(body 77)"
assert_has again '| container | `c1` | box1 | active | 2026-11-22T11:00:00Z | |' "$(body 77)"
export CODEO_TRACK_NOW=2026-11-22T10:00:00Z

case_desc=gh_missing_and_failing
reset
empty_bin=$work/empty; mkdir -p "$empty_bin"
out=$(PATH="$empty_bin" "$BASH" "$script" add 152 container codeo-152 2>&1 < /dev/null); rc=$?
assert_eq rc 3 "$rc"
assert_eq out '| container | `codeo-152` | box1 | active | 2026-11-22T10:00:00Z | |' "${out#track: *add this row by hand: }"
assert_eq lines 1 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
assert_eq prefix "track:" "${out%% *}"
out=$(PATH="$empty_bin" "$BASH" "$script" mark 152 container codeo-152 removed 2>&1 < /dev/null); rc=$?
assert_eq mark-rc 3 "$rc"; assert_eq mark-lines 1 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
assert_eq mark-prefix "track:" "${out%% *}"
touch "$state/fail"
run add 152 container codeo-152
assert_eq fail-rc 3 "$rc"; assert_has fail-row '| container | `codeo-152` | box1 | active | 2026-11-22T10:00:00Z | |' "$out"
assert_eq fail-lines 1 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
run mark 152 container codeo-152 removed
assert_eq failmark-rc 3 "$rc"; assert_eq failmark-prefix "track:" "${out%% *}"

case_desc=malformed_table
reset
echo "77 OWNER" > "$state/list_152"; printf '<!-- codeo:tracking -->\nno table here\n' > "$state/body_77"
run add 152 container codeo-152
assert_eq rc 3 "$rc"; assert_has names "77" "$out"; assert_has untouched "untouched" "$out"
assert_not patch PATCH "$(calls)"
run mark 152 container codeo-152 removed
assert_eq mark-rc 3 "$rc"; assert_not patch PATCH "$(calls)"

case_desc=confirm_no_rows
reset
run confirm 152; assert_eq rc 0 "$rc"; assert_eq out "" "$out"
fixture 77 '| container | `c1` | box2 | removed | 2026-11-01T00:00:00Z | 2026-11-02T00:00:00Z |'
run confirm 152; assert_eq rc-removed 0 "$rc"; assert_eq out-removed "" "$out"

case_desc=confirm_yes
reset; fixture 77 '| container | `c1` | box2 | active | 2026-11-01T00:00:00Z | |'
run confirm 152 --yes
assert_eq rc 0 "$rc"; assert_has host box2 "$out"; assert_has time 2026-11-01T00:00:00Z "$out"
assert_has status active "$out"; assert_has proof "not proof" "$out"

case_desc=confirm_no_tty
run confirm 152
assert_eq rc 1 "$rc"; assert_has hint "pass --yes" "$out"

case_desc=confirm_local_only
reset
run confirm 152 --local "a container codeo-152 exists here"
assert_eq rc 1 "$rc"; assert_has local "a container codeo-152 exists here" "$out"; assert_has proof "not proof" "$out"
run confirm 152 --yes --local "a container codeo-152 exists here"; assert_eq rc-yes 0 "$rc"

case_desc=confirm_prompt
reset; fixture 77 '| sandbox | `s1` | box2 | active | 2026-11-01T00:00:00Z | |'
run_in 'y
' confirm 152; assert_eq rc-y 0 "$rc"; assert_has prompt "Create another? [y/N]" "$out"
run_in 'n
' confirm 152; assert_eq rc-n 1 "$rc"
run_in '' confirm 152; assert_eq rc-empty 1 "$rc"

case_desc=confirm_unreadable
reset; touch "$state/failread"
want="track: could not read the tracking comment for #152; not going on"
run confirm 152
assert_eq rc 1 "$rc"; assert_eq msg "$want" "$out"
run confirm 152 --yes
assert_eq rc-yes 1 "$rc"; assert_eq msg-yes "$want" "$out"
run confirm 152 --yes --local "a container codeo-152 exists here"
assert_eq rc-local 1 "$rc"; assert_eq msg-local "$want" "$out"

case_desc=confirm_unreadable_list
reset; touch "$state/fail"
run confirm 152 --yes
assert_eq rc 1 "$rc"; assert_eq msg "$want" "$out"

case_desc=confirm_unreadable_body
reset; fixture 77 '| container | `c1` | box2 | active | 2026-11-01T00:00:00Z | |'; touch "$state/failbody"
run confirm 152 --yes --local "x"
assert_eq rc 1 "$rc"; assert_eq msg "$want" "$out"

case_desc=confirm_unreadable_no_gh
reset; mkdir -p "$work/empty"
out=$(PATH="$work/empty" "$BASH" "$script" confirm 152 --yes 2>&1 < /dev/null); rc=$?
assert_eq rc 1 "$rc"; assert_eq msg "$want" "$out"

case_desc=confirm_unrecognisable_table
reset; echo "77 OWNER" > "$state/list_152"; printf '<!-- codeo:tracking -->\nno table here\n' > "$state/body_77"
run confirm 152 --yes
assert_eq rc 1 "$rc"; assert_eq msg "$want" "$out"

case_desc=confirm_no_comment_is_readable
reset
run confirm 152 --yes --local "x"
assert_eq rc 0 "$rc"; assert_not unreadable "could not read" "$out"

case_desc=values_with_pipe_refused
reset
run add 152 container 'a|b'; assert_eq rc 2 "$rc"
run add 152 bogus x; assert_eq rc-kind 2 "$rc"
run mark 152 container 'a|b' removed; assert_eq rc-mark 2 "$rc"
assert_eq calls "" "$(calls)"

# --- round 2: repository choice, malformed rows, mark misses ---
repo=$work/repo; mkdir -p "$repo"; git -C "$repo" init -q; git -C "$repo" remote add origin git@github.com:someone/fork.git
nogit=$work/nogit; mkdir -p "$nogit"
run_cwd() { local d=$1; shift; out=$(cd "$d" && env -u CODEO_REPO_URL PATH="$stub_bin:$PATH" bash "$script" "$@" 2>&1 < /dev/null); rc=$?; }
nlines() { printf '%s\n' "$1" | wc -l | tr -d ' '; }

case_desc=slug_from_origin
reset; run_cwd "$repo" add 152 container c1
assert_has get "GET repos/someone/fork/issues/152/comments" "$(calls)"

case_desc=slug_url_wins_over_origin
reset; out=$(cd "$repo" && PATH="$stub_bin:$PATH" bash "$script" add 152 container c1 2>&1 < /dev/null)
assert_has get "GET repos/acme/widgets/issues/152/comments" "$(calls)"; assert_not fork "someone/fork" "$(calls)"

case_desc=slug_default_outside_checkout
reset; GIT_CEILING_DIRECTORIES=$work run_cwd "$nogit" add 152 container c1
assert_has get "GET repos/kbajpai/codeo/issues/152/comments" "$(calls)"

bad_case() { # bad_case <name> <row>
    case_desc=$1; reset; fixture 77 '| image | `ok` | box1 | active | 2026-11-01T00:00:00Z | |' "$2"
    run add 152 container c1
    assert_eq rc 3 "$rc"; assert_eq lines 1 "$(nlines "$out")"; assert_has prefix "track:" "$out"
    assert_has lineno "line 7" "$out"
    assert_not patch PATCH "$(calls)"; assert_not post POST "$(calls)"
}
bad_case row_five_cells '| image | `x` | box1 | active | 2026-11-01T00:00:00Z |'
bad_case row_eight_cells '| image | `x` | box1 | active | 2026-11-01T00:00:00Z | | extra |'
bad_case row_unknown_kind '| widget | `x` | box1 | active | 2026-11-01T00:00:00Z | |'
bad_case row_unknown_status '| image | `x` | box1 | zombie | 2026-11-01T00:00:00Z | |'

case_desc=confirm_refuses_a_malformed_row
reset; fixture 77 '| container | `c1` | box2 | active | 2026-11-01T00:00:00Z | |' '| image | `x` | box1 | zombie | t | |'
run confirm 152 --yes
assert_eq rc 1 "$rc"; assert_eq msg "track: could not read the tracking comment for #152; not going on" "$out"

case_desc=mark_miss_prints_a_note
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'
: > "$state/calls"; run mark 152 container nothere removed
assert_eq rc 0 "$rc"
assert_eq out "track: no active container nothere row on box1 in #152's tracking comment; nothing changed" "$out"
assert_not patch PATCH "$(calls)"

case_desc=mark_without_comment_prints_a_note
reset; run mark 152 container c1 removed
assert_eq rc 0 "$rc"
assert_eq out "track: no active container c1 row on box1 in #152's tracking comment; nothing changed" "$out"
assert_not post POST "$(calls)"

case_desc=no_temp_file_left
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'
tdir=$work/tmp; rm -rf "$tdir"; mkdir -p "$tdir"
saved_tmpdir=${TMPDIR-unset}
export TMPDIR=$tdir
run add 152 container codeo-152; assert_eq add_edit_rc 0 "$rc"
run mark 152 container c1 removed; assert_eq mark_rc 0 "$rc"
reset; run add 152 container codeo-152; assert_eq add_create_rc 0 "$rc"
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'; touch "$state/fail"
run add 152 container codeo-152; assert_eq failed_save_rc 3 "$rc"
if [[ $saved_tmpdir == unset ]]; then unset TMPDIR; else export TMPDIR=$saved_tmpdir; fi
assert_eq "TMPDIR restored" "${saved_tmpdir-unset}" "${TMPDIR-unset}"
assert_eq "files left in TMPDIR" "0" "$(find "$tdir" -name 'codeo-track.*' | wc -l | tr -d ' ')"

case_desc=foreign_marker_ignored
reset
echo "31 CONTRIBUTOR" > "$state/list_152"; printf '<!-- codeo:tracking -->\nquoted by a stranger\n' > "$state/body_31"
run add 152 container codeo-152
assert_eq rc 0 "$rc"
assert_has post "POST repos/acme/widgets/issues/152/comments" "$(calls)"
assert_not patch "PATCH" "$(calls)"
assert_eq foreign-untouched $'<!-- codeo:tracking -->\nquoted by a stranger' "$(body 31)"
assert_has row 'codeo-152' "$(body 99)"
[[ ! -f $state/jqbad ]] || fail "jq program lacked author_association/startswith"

case_desc=marker_not_at_start_ignored
reset
echo "32 OWNER" > "$state/list_152"; printf 'see below\n<!-- codeo:tracking -->\n' > "$state/body_32"
run add 152 container codeo-152
assert_eq rc 0 "$rc"
assert_has post "POST repos/acme/widgets/issues/152/comments" "$(calls)"
assert_not patch "PATCH" "$(calls)"
assert_not untouched "codeo-152" "$(body 32)"

case_desc=oldest_wins
reset; fixture 70 '| image | `b` | box1 | active | 2026-11-02T00:00:00Z | |'
fixture 60 '| image | `a` | box1 | active | 2026-11-01T00:00:00Z | |'
printf '60 OWNER\n70 OWNER\n' > "$state/list_152"
run add 152 container codeo-152
assert_eq rc 0 "$rc"
assert_has patch "PATCH repos/acme/widgets/issues/comments/60" "$(calls)"
assert_not patch70 "PATCH repos/acme/widgets/issues/comments/70" "$(calls)"
assert_has new 'codeo-152' "$(body 60)"

case_desc=create_race_merges
reset
{ printf '<!-- codeo:tracking -->\nraced\n\n%s\n|---|---|---|---|---|---|\n' "$hdr"
  printf '| image | `theirs` | box2 | active | 2026-11-01T00:00:00Z | |\n\nfooter kept\n'; } > "$state/race_body"
run add 152 container codeo-152
assert_eq rc 0 "$rc"
assert_has delete "DELETE repos/acme/widgets/issues/comments/99" "$(calls)"
assert_has patch "PATCH repos/acme/widgets/issues/comments/50" "$(calls)"
b=$(body 50)
assert_has theirs '| image | `theirs` | box2 | active | 2026-11-01T00:00:00Z | |' "$b"
assert_has ours '| container | `codeo-152` | box1 | active | 2026-11-22T10:00:00Z | |' "$b"
assert_eq newer-gone "" "$(body 99)"
assert_eq list "50 OWNER" "$(cat "$state/list_152")"

case_desc=relist_fails_exit_3
reset; touch "$state/failrelist"
run add 152 container codeo-152
assert_eq rc 3 "$rc"; assert_eq prefix "track:" "${out%% *}"; assert_eq lines 1 "$(nlines "$out")"
assert_has msg "could not verify" "$out"

case_desc=created_not_recognised_exit_3
reset; touch "$state/norecognise"
run add 152 container codeo-152
assert_eq rc 3 "$rc"; assert_eq prefix "track:" "${out%% *}"; assert_eq lines 1 "$(nlines "$out")"
assert_has msg "not recognised" "$out"

# --- round 3: simultaneous edits both survive ---
case_desc=simultaneous_adds
reset; fixture 77 '| image | `x` | box1 | active | 2026-11-01T00:00:00Z | |'
echo '| container | `b` | box2 | active | 2026-11-01T00:00:00Z | |' > "$state/race"
run add 152 container a
assert_eq rc 0 "$rc"; assert_eq out "" "$out"
b=$(body 77)
assert_has x '| image | `x` | box1 | active | 2026-11-01T00:00:00Z | |' "$b"
assert_has b '| container | `b` | box2 | active | 2026-11-01T00:00:00Z | |' "$b"
assert_has a '| container | `a` | box1 | active | 2026-11-22T10:00:00Z | |' "$b"
assert_has footer "footer kept" "$b"
assert_eq one-patch 1 "$(grep -c '^PATCH' "$state/calls")"

case_desc=simultaneous_mark_and_add
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'
echo '| volume | `v9` | box2 | active | 2026-11-01T00:00:00Z | |' > "$state/race"
export CODEO_TRACK_NOW=2026-11-22T11:00:00Z
run mark 152 container c1 removed
export CODEO_TRACK_NOW=2026-11-22T10:00:00Z
assert_eq rc 0 "$rc"
b=$(body 77)
assert_has marked '| container | `c1` | box1 | removed | 2026-11-01T00:00:00Z | 2026-11-22T11:00:00Z |' "$b"
assert_has other '| volume | `v9` | box2 | active | 2026-11-01T00:00:00Z | |' "$b"
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'
echo '| container | `c1` | box1 | removed | 2026-11-01T00:00:00Z | 2026-11-22T09:00:00Z |' > "$state/race"
run add 152 container c2
assert_eq rc-add 0 "$rc"
assert_has theirs '| container | `c1` | box1 | removed |' "$(body 77)"
assert_has mine '| container | `c2` | box1 | active |' "$(body 77)"

case_desc=race_exhausted
reset; fixture 77 '| image | `x` | box1 | active | 2026-11-01T00:00:00Z | |'
touch "$state/raceall"
run add 152 container a
assert_eq rc 3 "$rc"; assert_eq lines 1 "$(nlines "$out")"; assert_eq prefix "track:" "${out%% *}"
assert_has msg "tracking comment 77 on #152 kept changing; not recorded; add this row by hand:" "$out"
assert_not patch PATCH "$(calls)"
assert_has theirs '`raced' "$(body 77)"
assert_not mine '`a`' "$(body 77)"
assert_eq ten-reads 10 "$(cat "$state/reads_77")"
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'; touch "$state/raceall"
run mark 152 container c1 removed
assert_eq mark-rc 3 "$rc"; assert_has mark-msg "kept changing; not recorded; set container" "$out"
assert_not mark-patch PATCH "$(calls)"

# --- verify after write ---
# after_patch <sed script> <count|all>: another writer's later write, simulated right after a PATCH.
after_patch() { printf '%s\n' "$1" > "$state/after_patch"; echo "$2" > "$state/after_patch_n"; }
patches() { grep -c '^PATCH' "$state/calls"; }

case_desc=row_erased_after_write_is_rewritten
reset; fixture 77 '| image | `x` | box1 | active | 2026-11-01T00:00:00Z | |'
after_patch '/codeo-152/d' 1
run add 152 container codeo-152
assert_eq rc 0 "$rc"; assert_eq out "" "$out"
assert_has row '| container | `codeo-152` | box1 | active | 2026-11-22T10:00:00Z | |' "$(body 77)"
assert_eq patches 2 "$(patches)"

case_desc=mark_erased_is_reapplied
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'
after_patch 's/| removed | 2026-11-01T00:00:00Z | 2026-11-22T10:00:00Z |/| active | 2026-11-01T00:00:00Z | |/' 1
run mark 152 container c1 removed
assert_eq rc 0 "$rc"; assert_eq out "" "$out"
assert_has marked '| container | `c1` | box1 | removed | 2026-11-01T00:00:00Z | 2026-11-22T10:00:00Z |' "$(body 77)"
assert_eq patches 2 "$(patches)"

case_desc=mark_retry_after_own_write_is_silent
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'
# the first read after our PATCH shows the old (active) row; the comment itself holds our mark
{ printf '<!-- codeo:tracking -->\nMy own note above the table.\n\n%s\n|---|---|---|---|---|---|\n' "$hdr"
  printf '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |\n\nfooter kept\n'; } > "$state/stale_once"
run mark 152 container c1 removed
assert_eq rc 0 "$rc"; assert_eq out "" "$out"
assert_not note "nothing changed" "$out"
assert_eq patches 1 "$(patches)"
assert_has marked '| removed |' "$(body 77)"

case_desc=later_writer_merged_ours_counts_as_success
reset; fixture 77 '| image | `x` | box1 | active | 2026-11-01T00:00:00Z | |'
after_patch '/codeo-152/a| volume | `v9` | box2 | active | 2026-11-01T00:00:00Z | |' 1
run add 152 container codeo-152
assert_eq rc 0 "$rc"; assert_eq out "" "$out"
assert_eq patches 1 "$(patches)"
assert_has theirs '`v9`' "$(body 77)"; assert_has ours '`codeo-152`' "$(body 77)"

case_desc=verify_exhausted_exit_3
reset; fixture 77 '| image | `x` | box1 | active | 2026-11-01T00:00:00Z | |'
after_patch '/codeo-152/d' all
run add 152 container codeo-152
assert_eq rc 3 "$rc"; assert_eq lines 1 "$(nlines "$out")"; assert_eq prefix "track:" "${out%% *}"
assert_has msg "tracking comment 77 on #152 kept changing; not recorded; add this row by hand:" "$out"
assert_eq patches 5 "$(patches)"

case_desc=verify_read_fails_exit_3
reset; fixture 77 '| image | `x` | box1 | active | 2026-11-01T00:00:00Z | |'
touch "$state/failverify"
run add 152 container codeo-152
assert_eq rc 3 "$rc"; assert_eq lines 1 "$(nlines "$out")"; assert_eq prefix "track:" "${out%% *}"
assert_has msg "could not verify tracking comment 77 on #152 after updating it; add this row by hand:" "$out"

case_desc=merge_patch_is_verified
reset
{ printf '<!-- codeo:tracking -->\nraced\n\n%s\n|---|---|---|---|---|---|\n' "$hdr"
  printf '| image | `theirs` | box2 | active | 2026-11-01T00:00:00Z | |\n\nfooter kept\n'; } > "$state/race_body"
after_patch '/codeo-152/d' 1
run add 152 container codeo-152
# the merge PATCH is verified; our erased row is rewritten by a second pass on the older comment
assert_eq rc 0 "$rc"; assert_eq out "" "$out"
assert_eq patches 2 "$(patches)"
assert_has ours '| container | `codeo-152` | box1 | active | 2026-11-22T10:00:00Z | |' "$(body 50)"
assert_has theirs '`theirs`' "$(body 50)"
assert_eq newer-gone "" "$(body 99)"
assert_eq list "50 OWNER" "$(cat "$state/list_152")"

case_desc=unrecognised_new_comment_is_deleted
reset; touch "$state/norecognise"
run add 152 container codeo-152
assert_eq rc 3 "$rc"; assert_eq lines 1 "$(nlines "$out")"
assert_has msg "not recognised" "$out"; assert_not suffix "could not be deleted" "$out"
assert_has delete "DELETE repos/acme/widgets/issues/comments/99" "$(calls)"
assert_eq gone "" "$(body 99)"

case_desc=unrecognised_delete_failure_is_reported
reset; touch "$state/norecognise" "$state/faildelete"
run add 152 container codeo-152
assert_eq rc 3 "$rc"; assert_eq lines 1 "$(nlines "$out")"; assert_eq prefix "track:" "${out%% *}"
assert_has msg "not recognised" "$out"
assert_has suffix "; the created comment 99 could not be deleted — delete it by hand" "$out"
assert_has delete "DELETE repos/acme/widgets/issues/comments/99" "$(calls)"

# The service exports CODEO_TRACK_HOST=<serve.conf name> when it starts a container; `codeo rm` does not.
# run_nohost: like run, with no CODEO_TRACK_HOST and CODEO_SERVE_HOME pointing at $conf_home.
conf_home=$work/serve_home
run_nohost() { out=$(env -u CODEO_TRACK_HOST CODEO_SERVE_HOME="$conf_home" PATH="$stub_bin:$PATH" bash "$script" "$@" 2>&1 < /dev/null); rc=$?; }
real_host=$(hostname 2>/dev/null || uname -n)

case_desc=mark_finds_the_row_the_service_wrote
reset; rm -rf "$conf_home"; mkdir -p "$conf_home"; printf 'name=lab\nport=2222\n' > "$conf_home/serve.conf"
CODEO_TRACK_HOST=lab run add 152 container codeo-152
export CODEO_TRACK_NOW=2026-11-22T11:00:00Z
run_nohost mark 152 container codeo-152 removed
assert_eq rc 0 "$rc"; assert_eq out "" "$out"
assert_has removed '| container | `codeo-152` | lab | removed | 2026-11-22T10:00:00Z | 2026-11-22T11:00:00Z |' "$(body 99)"

case_desc=mark_without_serve_conf_uses_hostname
reset; rm -rf "$conf_home"; mkdir -p "$conf_home"
fixture 77 "| container | \`c1\` | $real_host | active | 2026-11-01T00:00:00Z | |"
run_nohost mark 152 container c1 removed
assert_eq rc 0 "$rc"; assert_eq out "" "$out"
assert_has removed "| container | \`c1\` | $real_host | removed |" "$(body 77)"
fixture 77 '| container | `c1` | local | active | 2026-11-01T00:00:00Z | |'
run_nohost mark 152 container c1 removed
assert_has untouched "no active container c1 row on $real_host" "$out"
assert_has still-active '| local | active |' "$(body 77)"

case_desc=mark_still_closes_a_hostname_row_when_serve_conf_names_another
reset; rm -rf "$conf_home"; mkdir -p "$conf_home"; printf 'name=lab\n' > "$conf_home/serve.conf"
fixture 77 "| container | \`c1\` | $real_host | active | 2026-11-01T00:00:00Z | |" \
    '| container | `c2` | other | active | 2026-11-01T00:00:00Z | |'
run_nohost mark 152 container c1 removed; assert_eq rc 0 "$rc"
run_nohost mark 152 container c2 removed
assert_has hostrow "| container | \`c1\` | $real_host | removed |" "$(body 77)"
assert_has otherrow '| container | `c2` | other | active |' "$(body 77)"

# A machine's serve.conf names it local (every `install` does): its own rows carry the hostname, so two installed machines
# are two hosts and `rm` on one never closes the other's row. hostname is stubbed per machine through $stub_hostname.
host_bin=$work/hostbin; mkdir -p "$host_bin"
printf '#!/bin/bash\necho "$STUB_HOSTNAME"\n' > "$host_bin/hostname"; chmod +x "$host_bin/hostname"
run_on() { local m=$1 home=$2; shift 2; out=$(env -u CODEO_TRACK_HOST STUB_HOSTNAME="$m" CODEO_SERVE_HOME="$home" PATH="$host_bin:$stub_bin:$PATH" bash "$script" "$@" 2>&1 < /dev/null); rc=$?; }

case_desc=a_machine_named_local_records_its_hostname
reset; rm -rf "$conf_home"; mkdir -p "$conf_home"; printf 'name=local\nport=2222\n' > "$conf_home/serve.conf"
run_on Kunals-MacBook-Pro.local "$conf_home" add 152 container c1
assert_eq rc 0 "$rc"
assert_has hostname '| container | `c1` | Kunals-MacBook-Pro.local | active |' "$(body 99)"
assert_not local '| local |' "$(body 99)"

case_desc=a_pool_named_machine_records_the_pool_name
reset; rm -rf "$conf_home"; mkdir -p "$conf_home"; printf 'name=lab\n' > "$conf_home/serve.conf"
run_on some-box "$conf_home" add 152 container c1
assert_has poolname '| container | `c1` | lab | active |' "$(body 99)"

case_desc=mark_on_one_installed_machine_closes_only_its_own_row
reset
home_a=$work/home_a; home_b=$work/home_b; mkdir -p "$home_a" "$home_b"
printf 'name=local\n' > "$home_a/serve.conf"; printf 'name=local\n' > "$home_b/serve.conf"
run_on mac-a "$home_a" add 152 container codeo-152
run_on mac-b "$home_b" add 152 container codeo-152
export CODEO_TRACK_NOW=2026-11-22T11:00:00Z
run_on mac-a "$home_a" mark 152 container codeo-152 removed
assert_eq rc 0 "$rc"
assert_has a-closed '| container | `codeo-152` | mac-a | removed |' "$(body 99)"
assert_has b-live '| container | `codeo-152` | mac-b | active |' "$(body 99)"
export CODEO_TRACK_NOW=2026-11-22T10:00:00Z

case_desc=mark_closes_a_row_the_service_wrote_under_a_pool_name
reset; rm -rf "$conf_home"; mkdir -p "$conf_home"; printf 'name=lab\n' > "$conf_home/serve.conf"
CODEO_TRACK_HOST=lab run add 152 container c1
export CODEO_TRACK_NOW=2026-11-22T11:00:00Z
run_on some-box "$conf_home" mark 152 container c1 removed
assert_has closed '| container | `c1` | lab | removed |' "$(body 99)"
export CODEO_TRACK_NOW=2026-11-22T10:00:00Z

case_desc=serve_conf_with_a_bad_name_is_ignored
reset; rm -rf "$conf_home"; mkdir -p "$conf_home"; printf 'name=Bad Name;x\n' > "$conf_home/serve.conf"
fixture 77 '| container | `c1` | Bad Name;x | active | 2026-11-01T00:00:00Z | |'
run_nohost mark 152 container c1 removed
assert_has ignored "no active container c1 row on $real_host" "$out"
printf 'name=-lab\n' > "$conf_home/serve.conf"
run_nohost mark 152 container c1 removed
assert_has ignored2 "no active container c1 row on $real_host" "$out"
export CODEO_TRACK_NOW=2026-11-22T10:00:00Z


case_desc=override_verb_appends_a_line
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'
before_table=$(grep '^|' "$state/body_77")
run override 152 bob 'bob is out'
assert_eq rc 0 "$rc"; assert_eq out "" "$out"
b=$(body 77)
assert_eq table "$before_table" "$(printf '%s\n' "$b" | grep '^|')"
assert_has line '- 2026-11-22 — override: alice over bob: "bob is out"' "$b"
assert_has note "My own note above the table." "$b"
assert_has footer "footer kept" "$b"
assert_has patch "PATCH repos/acme/widgets/issues/comments/77" "$(calls)"
assert_not post "POST" "$(calls)"
tbl_end=$(printf '%s\n' "$b" | grep -n '^|' | tail -n1 | cut -d: -f1)
line_at=$(printf '%s\n' "$b" | grep -n '^- 2026-11-22 — override:' | head -n1 | cut -d: -f1)
[[ $line_at -gt $tbl_end ]] || fail "line is not below the table ($line_at <= $tbl_end)"
STUB_LOGIN=carol run override 152 bob 'second one'
assert_eq rc2 0 "$rc"
b=$(body 77)
assert_has first '- 2026-11-22 — override: alice over bob: "bob is out"' "$b"
assert_has second '- 2026-11-22 — override: carol over bob: "second one"' "$b"
assert_eq table2 "$before_table" "$(printf '%s\n' "$b" | grep '^|')"
STUB_LOGIN=carol run override 152 bob 'second one'
assert_eq twice 2 "$(printf '%s\n' "$(body 77)" | grep -c 'carol over bob: "second one"')"

case_desc=override_verb_creates_the_comment_when_there_is_none
reset
run override 152 bob 'bob is out'
assert_eq rc 0 "$rc"
assert_has line '- 2026-11-22 — override: alice over bob: "bob is out"' "$(body 99)"
assert_has hdr "$hdr" "$(body 99)"

case_desc=override_verb_fails_closed_when_the_comment_cannot_be_read
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'
touch "$state/failread"
run override 152 bob 'x'
assert_eq rc 3 "$rc"; assert_eq lines 1 "$(nlines "$out")"; assert_has track "track: " "$out"
assert_not patch PATCH "$(calls)"
rm -f "$state/failread"; touch "$state/failbody"
run override 152 bob 'x'
assert_eq rc2 3 "$rc"; assert_eq lines2 1 "$(nlines "$out")"; assert_has track2 "track: " "$out"
assert_not patch2 PATCH "$(calls)"

case_desc=override_verb_fails_closed_when_the_login_cannot_be_read
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'
touch "$state/nologin"
run override 152 bob 'x'
assert_eq rc 3 "$rc"; assert_eq lines 1 "$(nlines "$out")"; assert_has track "track: " "$out"
assert_not patch PATCH "$(calls)"; assert_not post POST "$(calls)"
assert_not written "override:" "$(body 77)"

case_desc=override_verb_fails_closed_when_the_write_cannot_be_verified
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'
touch "$state/failverify"
run override 152 bob 'x'
assert_eq rc 3 "$rc"; assert_eq lines 1 "$(nlines "$out")"; assert_has track "track: " "$out"

case_desc=override_verb_usage_errors
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'
run override; assert_eq rc0 2 "$rc"
assert_has usage "usage: codeo-track.sh override <N> <owner> <words>" "$out"
run override 152 bob; assert_eq rc1 2 "$rc"
run override 152 bob ''; assert_eq rc2 2 "$rc"
run override 152 '' 'x'; assert_eq rc3 2 "$rc"
run override abc bob 'x'; assert_eq rc4 2 "$rc"
run override 152 bob 'x' extra; assert_eq rc5 2 "$rc"
run override 152 bob $'a\nb'; assert_eq rc6 2 "$rc"
assert_eq nocalls "" "$(calls)"
run --help; assert_has help "codeo-track.sh override <N> <owner> <words>" "$out"

case_desc=override_verb_records_help_words_as_text
reset; fixture 77 '| container | `c1` | box1 | active | 2026-11-01T00:00:00Z | |'
run override 152 bob -h
assert_eq rc 0 "$rc"; assert_eq out "" "$out"
assert_has words '- 2026-11-22 — override: alice over bob: "-h"' "$(body 77)"
run override 152 bob --help
assert_eq rc2 0 "$rc"; assert_has words2 'over bob: "--help"' "$(body 77)"
run override 152 -h 'x'
assert_eq rc3 0 "$rc"; assert_has owner '- 2026-11-22 — override: alice over -h: "x"' "$(body 77)"
run override -h
assert_eq rc4 0 "$rc"; assert_has help "usage" "$(printf '%s' "$out" | tr 'A-Z' 'a-z')"
assert_eq written 3 "$(body 77 | grep -c '^- 2026-11-22 — override:')"

case_desc=resume_after_a_lost_container
reset; echo "7 OWNER" > "$state/list_333"
old_rows=('| branch | `fix/333-x` | | active | 2026-11-01T00:00:00Z | |'
    '| image | `codeo-dev:codeo-alice-333` | studio | removed | 2026-11-01T00:00:00Z | 2026-11-02T00:00:00Z |'
    '| container | `codeo-alice-333` | studio | removed | 2026-11-01T00:00:00Z | 2026-11-02T00:00:00Z |'
    '| volume | `codeo-alice-333` | studio | removed | 2026-11-01T00:00:00Z | 2026-11-02T00:00:00Z |')
{ printf '<!-- codeo:tracking -->\n\n%s\n|---|---|---|---|---|---|\n' "$hdr"
  for r in "${old_rows[@]}"; do printf '%s\n' "$r"; done; } > "$state/body_7"
run add 333 image codeo-dev:codeo-alice-333; assert_eq rc-image 0 "$rc"
run add 333 container codeo-alice-333; assert_eq rc-container 0 "$rc"
run add 333 volume codeo-alice-333; assert_eq rc-volume 0 "$rc"
b=$(body 7)
assert_has new-image '| image | `codeo-dev:codeo-alice-333` | box1 | active |' "$b"
assert_has new-container '| container | `codeo-alice-333` | box1 | active |' "$b"
assert_has new-volume '| volume | `codeo-alice-333` | box1 | active |' "$b"
assert_eq three-new 3 "$(printf '%s\n' "$b" | grep -c '| box1 | active |')"
for r in "${old_rows[@]}"; do assert_has old-row "$r" "$b"; done
assert_not post POST "$(calls)"
assert_eq patches 3 "$(grep -c '^PATCH repos/acme/widgets/issues/comments/7$' "$state/calls")"

case_desc=failed_update_names_its_cause
cause_fixture() {
    reset; echo "7 OWNER" > "$state/list_336"
    { printf '<!-- codeo:tracking -->\n\n%s\n|---|---|---|---|---|---|\n' "$hdr"
      printf '%s\n' '| container | `codeo-alice-336` | box1 | active | 2026-11-01T00:00:00Z | |'; } > "$state/body_7"
    touch "$state/failpatch"
}
cause_fixture
printf '%s\n' 'gh: Resource not accessible by personal access token (HTTP 403)' > "$state/errtext"
run add 336 container codeo-alice-337
assert_eq rc-add 3 "$rc"
assert_eq lines-add 1 "$(nlines "$out")"
want='track: could not update tracking comment 7 on #336 (gh: Resource not accessible by personal access token (HTTP 403)'
assert_eq prefix-add "$want" "${out:0:${#want}}"
assert_has hint-add 'a fine-grained token needs Issues: Read and write' "$out"
assert_has tail-add 'add this row by hand: | container | `codeo-alice-337` | box1 | active | 2026-11-22T10:00:00Z | |' "$out"
run mark 336 container codeo-alice-336 removed
assert_eq rc-mark 3 "$rc"
assert_has msg-mark 'could not update tracking comment 7 on #336 (gh: Resource not accessible by personal access token (HTTP 403)' "$out"
assert_has hint-mark 'a fine-grained token needs Issues: Read and write' "$out"
assert_has row-mark 'set container `codeo-alice-336` to removed' "$out"
cause_fixture
printf '%s\n' 'gh: bad credentials ghp_abcdefghijklmnopqrstuvwxyz0123456789 and github_pat_11ABCDEFG_xyz and Bearer abc123' > "$state/errtext"
run add 336 container codeo-alice-337
assert_eq redacted 3 "$(printf '%s' "$out" | grep -o '<redacted>' | wc -l | tr -d ' ')"
assert_not secret1 'ghp_abcdefghijklmnopqrstuvwxyz0123456789' "$out"
assert_not secret2 'github_pat_11ABCDEFG_xyz' "$out"
assert_not secret3 'abc123' "$out"
cause_fixture
long=$(printf 'x%.0s' $(seq 1 500))
printf 'gh: %s\nsecond line text\n' "$long" > "$state/errtext"
run add 336 container codeo-alice-337
assert_not second-line 'second line text' "$out"
assert_not over-long "$(printf 'x%.0s' $(seq 1 201))" "$out"
assert_has cut-200 "$(printf 'x%.0s' $(seq 1 190))" "$out"
cause_fixture
printf '%s\n' 'gh: Internal Server Error (HTTP 500)' > "$state/errtext"
run add 336 container codeo-alice-337
assert_has cause-500 'could not update tracking comment 7 on #336 (gh: Internal Server Error (HTTP 500))' "$out"
assert_not no-hint-500 'fine-grained' "$out"

case_desc=failed_update_404_gets_the_hint
cause_fixture
printf '%s\n' 'gh: Not Found (HTTP 404)' > "$state/errtext"
run add 336 container codeo-alice-337
assert_has cause-404 'could not update tracking comment 7 on #336 (gh: Not Found (HTTP 404); a fine-grained token needs Issues: Read and write)' "$out"

case_desc=cause_redacts_every_credential_form
# redact_row <name> <first line> <expected cause> <secret>...: the cause line must hold the expected text and none of the secrets
redact_row() {
    local name=$1 line=$2 want=$3 s
    shift 3
    cause_fixture
    printf '%s\n' "$line" > "$state/errtext"
    run add 336 container codeo-alice-337
    assert_has "$name" "(gh: $want)" "$out"
    for s in "$@"; do assert_not "$name-secret" "$s" "$out"; done
}
hex40=0123456789abcdef0123456789abcdef01234567
redact_row ghp 'gh: bad credentials ghp_abcDEF123456' 'bad credentials <redacted>' ghp_abcDEF123456
redact_row pat 'gh: github_pat_11ABCDEFG_xyz refused' '<redacted> refused' github_pat_11ABCDEFG_xyz
redact_row bearer 'Authorization: Bearer abc123' 'Authorization: Bearer <redacted>' abc123
redact_row auth-token "curl: Authorization: token $hex40 rejected" 'curl: Authorization: token <redacted>' 0123456789abcdef
redact_row basic 'Authorization: Basic dXNlcjpwYXNz' 'Authorization: Basic <redacted>' dXNlcjpwYXNz
redact_row bare40 "gh: $hex40 is not valid" '<redacted> is not valid' 0123456789abcdef
redact_row sha256 'gh: sha256 e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855 mismatch' 'sha256 <redacted> mismatch' e3b0c442 7852b855
redact_row url-pw 'fatal: unable to access https://user:s3cretpw@github.com/x/y.git/' 'fatal: unable to access https://<redacted>@github.com/x/y.git/' s3cretpw 'user:'
redact_row url-token 'fatal: unable to access https://ghx0TOKENonly@github.com/x/y.git/' 'fatal: unable to access https://<redacted>@github.com/x/y.git/' ghx0TOKENonly
redact_row word-token 'gh: the token glpat-AbCdEfGhIjKlMnOpQrSt was refused' 'the token <redacted> was refused' glpat-AbCdEf
redact_row env-token 'gh: GH_TOKEN=AbCdEfGhIjKlMnOpQrStUv is invalid' 'GH_TOKEN=<redacted> is invalid' AbCdEfGhIjKl
redact_row auth-bare 'Authorization: s3cr3tvalue' 'Authorization: <redacted>' s3cr3tvalue
redact_row auth-bare-tail 'gh: Authorization: abcdefXYZ rejected' 'Authorization: <redacted>' abcdefXYZ
redact_row auth-nospace 'Authorization:s3cr3t' 'Authorization:<redacted>' s3cr3t
redact_row auth-lower 'authorization: bearer abc123' 'authorization: bearer <redacted>' abc123
redact_row auth-prose 'gh: authorization: required for this endpoint' 'authorization: required for this endpoint' '<redacted>'
redact_row token-b64 'gh: token=abcd+efgh/ijkl+mnop/qrst== refused' 'token=<redacted> refused' 'abcd+efgh' 'mnop/qrst'
redact_row path-abs 'gh: could not read token: /home/alice/.config/gh/hosts.yml' 'could not read token: /home/alice/.config/gh/hosts.yml' '<redacted>'
redact_row path-home 'gh: could not read token: ~/.config/gh/hosts.yml' 'could not read token: ~/.config/gh/hosts.yml' '<redacted>'
redact_row auth-upper 'Authorization: BEARER abc123secret' 'Authorization: BEARER <redacted>' abc123secret
redact_row auth-negotiate 'Authorization: Negotiate YIIsecretblob123' 'Authorization: <redacted>' YIIsecretblob123
redact_row auth-ntlm-tail 'gh: Authorization: NTLM TlRMTVNTUAABsecret (HTTP 401)' 'Authorization: <redacted>' TlRMTVNTUAABsecret
redact_row auth-digest 'Authorization: Digest username="alice", response="6629fae4"' 'Authorization: <redacted>' username= 6629fae4
redact_row auth-name-upper 'AUTHORIZATION: Negotiate YIIsecretblob123' 'AUTHORIZATION: <redacted>' YIIsecretblob123
redact_row auth-hinted 'gh: HTTP 403: Authorization: Negotiate YIIsecretblob123' 'HTTP 403: Authorization: <redacted>; a fine-grained token needs Issues: Read and write' YIIsecretblob123
redact_row bearer-upper 'gh: BEARER abc123secret was refused' 'BEARER <redacted> was refused' abc123secret
redact_row token-tab "$(printf 'gh: the token\tglpat-AbCdEfGhIjKlMnOpQrSt was refused')" 'the token <redacted> was refused' glpat-AbCdEf
redact_row bearer-tab "$(printf 'gh: Bearer\tabc123secret')" 'Bearer <redacted>' abc123secret
redact_row auth-json 'gh: "Authorization":"Basic dXNlcjpwdw=="' '"Authorization":"Basic <redacted>' dXNlcjpwdw
redact_row auth-space-colon 'gh: Authorization : Basic dXNlcjpwdw==' 'Authorization : Basic <redacted>' dXNlcjpwdw
redact_row token-quoted 'gh: token "abcdefghijklmnopqrstuvwxyz0123"' 'token "<redacted>"' abcdefghij
redact_row token-json 'gh: {"token":"abcdefghijklmnopqrstuvwxyz0123"}' '{"token":"<redacted>"}' abcdefghij
redact_row url-slash 'gh: https://user:pa/ss@github.com/x' 'https://<redacted>@github.com/x' pa/ss 'user:'
redact_row url-port-query 'gh: see https://github.com:443/x?q=a@b.com' 'see https://<redacted>@b.com' github.com:443
redact_row url-query-kept 'gh: see https://github.com/x/y?q=a@b.com now' 'see https://github.com/x/y?q=a@b.com now' '<redacted>'
redact_row auth-prose-http 'gh: authorization: required for this endpoint (HTTP 401)' 'authorization: required for this endpoint (HTTP 401)' '<redacted>'
redact_row auth-prose-hinted 'gh: HTTP 403: authorization: required for this endpoint' 'HTTP 403: authorization: required for this endpoint; a fine-grained token needs Issues: Read and write' '<redacted>'
redact_row auth-prose-after-secret 'gh: authorization: abc authorization: required for this endpoint' 'authorization: <redacted>' abc
redact_row auth-hawk 'gh: authorization: hawk abcdef' 'authorization: <redacted>' abcdef
redact_row url-user-at 'gh: https://me@corp.com:hunter2@github.com/o/r.git' 'https://<redacted>@github.com/o/r.git' hunter2 corp.com
redact_row url-pw-at 'gh: https://user:p@ss@github.com/x' 'https://<redacted>@github.com/x' 'p@ss' 'ss@'
redact_row url-two 'gh: a https://u:p@h/x and https://github.com/x?q=a@b.com' 'a https://<redacted>@h/x and https://github.com/x?q=a@b.com' 'u:p'
redact_row auth-glued 'gh: metaAuthorization: s3cr3tvalue authorization: required for this endpoint' 'metaAuthorization: <redacted>' s3cr3tvalue
redact_row auth-glued-a 'gh: aAuthorization: s3cr3tvalue authorization: required for this endpoint' 'aAuthorization: <redacted>' s3cr3tvalue
redact_row auth-prose-prefixed 'gh: unauthorized: authorization: required for this endpoint' 'unauthorized: authorization: required for this endpoint' '<redacted>'
redact_row auth-prose-twice 'gh: authorization header missing; authorization: required for this endpoint' 'authorization header missing; authorization: <redacted>' 'required for'
redact_row auth-scheme-lower 'gh: authorization: basic secret word here' 'authorization: basic <redacted>' 'secret word'
redact_row auth-scheme-token 'gh: authorization: token abc def ghi' 'authorization: token <redacted>' 'abc def'
redact_row token-single "gh: token='abcdefghijklmnopqrstuvwxyz0123'" "token='<redacted>'" abcdefghij
redact_row auth-single "gh: Authorization: 'abc123secret'" "Authorization: '<redacted>" abc123secret
redact_row api-key 'gh: api_key=sk-ant-api03-AbCdEf12' 'api_key=<redacted>' sk-ant-api03
redact_row password 'gh: password: incorrect' 'password: <redacted>' incorrect
redact_row cookie 'gh: Cookie: SID=abcdef123456' 'Cookie: <redacted>' abcdef123456
redact_row client-secret 'gh: "client_secret":"GOCSPX-AbCdEf12"' '"client_secret":"<redacted>"' GOCSPX
redact_row secret-access-key 'gh: AWS_SECRET_ACCESS_KEY=wJalr/AbCdEf+12' 'AWS_SECRET_ACCESS_KEY=<redacted>' wJalr
redact_row url-code 'gh: https://x.com/cb?code=4/0AfAbCdEf&state=1' 'https://x.com/cb?code=<redacted>&state=1' 4/0AfAbCdEf
redact_row code-number 'gh: "code": 404' '"code": 404' '<redacted>'
redact_row dq-tail 'gh: "password":"ab,cd;ef&gh"' '"password":"<redacted>"' 'cd;ef'
redact_row unquoted-tail 'gh: password=p@ss;word' 'password=<redacted>' ';word'
redact_row escaped-secret 'gh: {"response":"{\"client_secret\":\"GOCSPX-ZZ\"}"}' '{"response":"{\"client_secret\":\"<redacted>\"}"}' GOCSPX
redact_row mixed-dq-sq 'gh: "password": '"'"'SECRETVAL'"'"'' '"password": '"'"'<redacted>'"'"'' SECRETVAL
redact_row escaped-after-eq 'gh: password=\"abc\" next' 'password=\"<redacted>\" next' abc
redact_row dq-inner-escape 'gh: "password":"a\"bcd" "x":1' '"password":"<redacted>" "x":1' bcd
redact_row escaped-inner-quote 'gh: {\"password\":\"a\\\"b LEAK56\"}' '{\"password\":\"<redacted>\"}' LEAK56
redact_row arrow-separator 'gh: "password" => "LEAK43"' '"password" => "<redacted>"' LEAK43
redact_row gt-first-value 'gh: password=>>LEAK58' 'password=><redacted>' LEAK58
redact_row escaped-sq-first 'gh: PASSWORD=\'"'"'abc def\'"'"'' 'PASSWORD=\'"'"'<redacted>'"'"'' def
redact_row url-fragment 'gh: https://x/cb#access_token=AbCdEf&token_type=Bearer' 'https://x/cb#access_token=<redacted>&token_type=Bearer' AbCdEf
redact_row password-prose 'gh: enter your password' 'enter your password' '<redacted>'
redact_row two-secrets 'gh: password=aaaa1111 api_key=bbbb2222' 'password=<redacted> api_key=<redacted>' aaaa1111 bbbb2222
cause_fixture
printf '%s\n' 'gh: token authentication failed for alice (HTTP 401)' > "$state/errtext"
run add 336 container codeo-alice-337
assert_has prose '(gh: token authentication failed for alice (HTTP 401))' "$out"
assert_not prose-redacted '<redacted>' "$out"
cause_fixture
printf '%s\n' "gh: HTTP 403: token $hex40 refused" > "$state/errtext"
run add 336 container codeo-alice-337
assert_has redacted-hinted '(gh: HTTP 403: token <redacted> refused; a fine-grained token needs Issues: Read and write)' "$out"

case_desc=cause_cut_never_splits_a_secret
pad=$(printf 'x%.0s' $(seq 1 180))
cause_fixture
printf '%s\n' "gh: $pad $hex40 tail" > "$state/errtext"
run add 336 container codeo-alice-337
assert_has span-200 "$pad <redacted> tail" "$out"
assert_not span-200-secret 0123456789 "$out"
cause_fixture
printf '%s\n' "gh: ${pad}xxxxxxxxxxxxxxx $hex40" > "$state/errtext"
run add 336 container codeo-alice-337
assert_has marker-cut 'x <red)' "$out"
assert_not marker-cut-secret 'x 0123' "$out"
c=${out#*'(gh: '}
c=${c%%')'*}
assert_eq marker-cut-long 200 "${#c}"

case_desc=failed_reads_name_their_cause
read_fixture() {
    reset; echo "7 OWNER" > "$state/list_336"
    { printf '<!-- codeo:tracking -->\n\n%s\n|---|---|---|---|---|---|\n' "$hdr"
      printf '%s\n' '| container | `codeo-alice-336` | box1 | active | 2026-11-01T00:00:00Z | |'; } > "$state/body_7"
    printf '%s\n' 'gh: HTTP 401: Bad credentials' > "$state/errtext"
}
cause='(gh: HTTP 401: Bad credentials)'
read_fixture; touch "$state/fail"
run add 336 container codeo-alice-337
assert_eq rc-list 3 "$rc"; assert_eq lines-list 1 "$(nlines "$out")"
assert_has list "track: could not read the comments of #336 $cause; add this row by hand: " "$out"
read_fixture; touch "$state/failbody"
run add 336 container codeo-alice-337
assert_eq rc-body 3 "$rc"
assert_has body "could not read tracking comment 7 on #336 $cause; " "$out"
read_fixture; touch "$state/failverify"
run add 336 container codeo-alice-337
assert_eq rc-verify 3 "$rc"
assert_has verify "could not verify tracking comment 7 on #336 after updating it $cause; " "$out"
read_fixture; touch "$state/failread"
run confirm 336 --yes
assert_eq rc-confirm 1 "$rc"
assert_eq msg-confirm "track: could not read the tracking comment for #336 $cause; not going on" "$out"
rm -f "$state/errtext"
run confirm 336 --yes
assert_eq rc-confirm-plain 1 "$rc"
assert_eq msg-confirm-plain "track: could not read the tracking comment for #336; not going on" "$out"
read_fixture; touch "$state/fail"
run holder 336
assert_eq rc-holder 3 "$rc"
assert_eq msg-holder "track: could not read the comments of #336 $cause; see the tracking comment of #336 by hand" "$out"
read_fixture
{ printf '<!-- codeo:tracking -->\n\n%s\n|---|---|---|---|---|---|\n' "$hdr"
  printf '%s\n' '| widget | `x` | box1 | zombie | t | |'; } > "$state/body_7"
run confirm 336 --yes
assert_eq rc-stale 1 "$rc"; assert_not stale '(gh:' "$out"
assert_eq msg-stale "track: could not read the tracking comment for #336; not going on" "$out"
run holder 336
assert_eq rc-stale-holder 3 "$rc"; assert_not stale-holder '(gh:' "$out"

if ((failures)); then echo "$failures failure(s)"; exit 1; fi
echo "all cases passed"
