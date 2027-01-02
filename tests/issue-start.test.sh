#!/usr/bin/env bash
# Exercises scripts/issue-start.sh against scratch repos: where `add` puts the "How to start this
# issue" section, that it is idempotent, that `fill` changes the section and nothing else, how an
# overlay (issue/start-section) replaces or fails to replace the default text, and that the default
# text in lib/issue-start.md names only commands, flags, skills and files that exist. HOME is
# pointed at a scratch directory.
#
#   issue-start.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
# shellcheck disable=SC2016  # backticks in single quotes are literal Markdown here
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
start_sh="$plugin_root/scripts/issue-start.sh"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export HOME="$scratch/home"
mkdir -p "$HOME"

open_marker='<!-- codeo: how-to-start -->'
close_marker='<!-- /codeo: how-to-start -->'

fail() { echo "FAIL: $1" >&2; exit 1; }

# A scratch repo with origin/main; prints its path.
make_repo() {
    local dir origin
    origin=$(mktemp -d "$scratch/origin.XXXXXX")
    git -C "$origin" init -q --bare -b main
    dir=$(mktemp -d "$scratch/repo.XXXXXX")
    git -C "$dir" init -q -b main
    git -C "$dir" remote add origin "$origin"
    mkdir -p "$dir/.codeo"
    printf '{"schema":1,"repo":{"owner":"o","name":"r"},"baseBranch":"main"}\n' >"$dir/.codeo/config.json"
    git -C "$dir" add .codeo/config.json
    git -C "$dir" -c user.name=t -c user.email=t@t commit -q -m init
    git -C "$dir" push -q -u origin main
    git -C "$dir" remote set-head origin main
    echo "$dir"
}

# Writes an overlay file and commits it to origin/main.
write_overlay() {
    mkdir -p "$1/.codeo/overlays"
    printf '%b' "$3" > "$1/.codeo/overlays/$2.md"
    git -C "$1" add ".codeo/overlays/$2.md"
    git -C "$1" -c user.name=t -c user.email=t@t commit -q -m "overlay $2"
    git -C "$1" push -q origin main
}

# Runs issue-start.sh in a repo, capturing stdout, stderr and the exit code in $out, $err, $rc.
run_start() {
    local repo=$1; shift
    rc=0
    out=$(cd "$repo" && bash "$start_sh" "$@" 2>"$scratch/err") || rc=$?
    err=$(cat "$scratch/err")
}

default_text=$(cat "$plugin_root/lib/issue-start.md" 2>/dev/null || true)
first_sentence="Start only when the issue is Ready on the project board"

add_puts_the_section_before_reference() {
    local repo body; repo=$(make_repo); body="$repo/body.md"
    printf '### Description\n\nSomething <N> here.\n\n### Reference\n\n- https://example.com/x\n' > "$body"
    run_start "$repo" add "$body"
    [[ "$rc" -eq 0 && -z "$err" ]] || fail "rc=$rc err=$err"
    local want
    want=$(printf '### Description\n\nSomething <N> here.\n\n%s\n### How to start this issue\n\n%s\n%s\n\n### Reference\n\n- https://example.com/x' \
        "$open_marker" "$default_text" "$close_marker")
    [[ "$out" == "$want" ]] || fail "add output differs: $out"
}

add_appends_when_there_is_no_reference() {
    local repo body; repo=$(make_repo); body="$repo/body.md"
    printf '### Description\n\nText.\n' > "$body"
    run_start "$repo" add "$body"
    [[ "$rc" -eq 0 ]] || fail "rc=$rc err=$err"
    local want
    want=$(printf '### Description\n\nText.\n\n%s\n### How to start this issue\n\n%s\n%s' \
        "$open_marker" "$default_text" "$close_marker")
    [[ "$out" == "$want" ]] || fail "add output differs: $out"
}

add_twice_is_add_once() {
    local repo body; repo=$(make_repo); body="$repo/body.md"
    printf '### Description\n\nText.\n\n### Reference\n\nlink\n' > "$body"
    run_start "$repo" add "$body"
    printf '%s\n' "$out" > "$repo/once.md"
    run_start "$repo" add "$repo/once.md"
    [[ "$rc" -eq 0 && "$out" == "$(cat "$repo/once.md")" ]] || fail "second add changed the body: rc=$rc"
}

fill_replaces_the_number_in_the_section_only() {
    local repo body; repo=$(make_repo); body="$repo/body.md"
    printf '### Description\n\nRun `codeo go <N>` later; <N> is the number.\n\n### Reference\n\nlink\n' > "$body"
    run_start "$repo" add "$body"
    printf '%s\n' "$out" > "$repo/with.md"
    run_start "$repo" fill 302 "$repo/with.md"
    [[ "$rc" -eq 0 && -z "$err" ]] || fail "rc=$rc err=$err"
    [[ "$out" == *'Run `codeo go <N>` later; <N> is the number.'* ]] || fail "Description lost its <N>"
    local section=${out#*"$open_marker"}
    section=${section%%"$close_marker"*}
    [[ "$section" != *'<N>'* ]] || fail "section still holds <N>"
    local want
    for want in '/codeo:init #302' 'codeo go 302' 'codeo issue 302 --sandbox' 'needs no host clone and no host' 'https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites'; do
        [[ "$section" == *"$want"* ]] || fail "section lacks: $want"
    done
    [[ "$out" == *'### Reference'* && "$out" == *"$close_marker"* ]] || fail "rest of the body lost"
}

fill_refuses_a_bad_number_or_a_body_without_the_section() {
    local repo body; repo=$(make_repo); body="$repo/body.md"
    printf '### Description\n\nText <N>.\n' > "$body"
    run_start "$repo" fill abc "$body"
    [[ "$rc" -eq 2 ]] || fail "fill abc: rc=$rc"
    run_start "$repo" fill 0 "$body"
    [[ "$rc" -eq 2 ]] || fail "fill 0: rc=$rc"
    run_start "$repo" fill 5
    [[ "$rc" -eq 2 ]] || fail "fill with no file: rc=$rc"
    run_start "$repo" add
    [[ "$rc" -eq 2 ]] || fail "add with no file: rc=$rc"
    run_start "$repo" fill 5 "$body"
    [[ "$rc" -eq 1 && "$err" == codeo:* && "$err" != *$'\n'* && -z "$out" ]] || fail "no markers: rc=$rc err=$err out=$out"
}

an_overlay_replaces_the_default() {
    local repo body; repo=$(make_repo); body="$repo/body.md"
    printf '### Description\n\nText.\n' > "$body"
    write_overlay "$repo" issue '## start-section\n\nAsk in #dev.\n'
    run_start "$repo" add "$body"
    [[ "$rc" -eq 0 && -z "$err" ]] || fail "rc=$rc err=$err"
    [[ "$out" == *'Ask in #dev.'* && "$out" != *"$first_sentence"* ]] || fail "overlay not used: $out"
    printf '%s\n' "$out" > "$repo/with.md"
    run_start "$repo" fill 7 "$repo/with.md"
    [[ "$rc" -eq 0 && "$out" == "$(cat "$repo/with.md")" ]] || fail "fill changed an overlay without <N>: rc=$rc"
}

a_broken_overlay_uses_the_default_and_says_so() {
    local repo body; repo=$(make_repo); body="$repo/body.md"
    printf '### Description\n\nText.\n' > "$body"
    write_overlay "$repo" issue '## start-section\none\n## start-section\ntwo\n'
    run_start "$repo" add "$body"
    [[ "$rc" -eq 0 ]] || fail "rc=$rc"
    [[ "$out" == *"$first_sentence"* ]] || fail "default not used"
    [[ "$err" == codeo:* && "$err" != *$'\n'* ]] || fail "stderr not one codeo: line: $err"
}

an_unwritable_tmpdir_still_gives_the_default() {
    local repo body; repo=$(make_repo); body="$repo/body.md"
    printf '### Description\n\nText.\n' > "$body"
    rc=0
    out=$(cd "$repo" && TMPDIR="$scratch/no/such/dir" bash "$start_sh" add "$body" 2>"$scratch/err") || rc=$?
    [[ "$rc" -eq 0 ]] || fail "rc=$rc err=$(cat "$scratch/err")"
    [[ "$out" == *"$first_sentence"* ]] || fail "default section not printed with an unwritable TMPDIR"
}

# check_text <file>: prints one FAIL line per finding in a start-section text.
check_text() {
    local file=$1 help words word cmd flag text
    text=$(cat "$file")
    help=$(env -i HOME="$scratch/home" PATH="$PATH" bash "$plugin_root/.devcontainer/codeo" help)
    words=$(printf '%s\n' "$help" | awk '/^  Commands:/ { on = 1; next } on && /^    [a-z]/ { print $1 } on && !/^    / { on = 0 }')
    # `codeo <word>`: the word must be a command.
    while IFS= read -r word; do
        [[ -n "$word" ]] || continue
        grep -Fxe "$word" <<<"$words" >/dev/null || echo "FAIL: codeo $word is not a command"
    done < <(grep -oE '`codeo [a-z][a-z-]*' <<<"$text" | awk '{ print $2 }' | sort -u || true)
    # A --flag in a code span that starts `codeo <command>` must be in that command's help.
    while IFS= read -r span; do
        [[ -n "$span" ]] || continue
        cmd=$(awk '{ print $2 }' <<<"$span")
        grep -Fxe "$cmd" <<<"$words" >/dev/null || continue
        help=$(env -i HOME="$scratch/home" PATH="$PATH" bash "$plugin_root/.devcontainer/codeo" help "$cmd")
        for flag in $(grep -oE -e '--[a-z][a-z-]*' <<<"$span" || true); do
            [[ "$help" == *"$flag"* ]] || echo "FAIL: codeo $cmd has no $flag"
        done
    done < <(grep -oE '`codeo [^`]*`' <<<"$text" | tr -d '`' || true)
    # /codeo:<name> needs a skill.
    while IFS= read -r name; do
        [[ -n "$name" ]] || continue
        [[ -f "$plugin_root/skills/$name/SKILL.md" ]] || echo "FAIL: /codeo:$name has no skill"
    done < <(grep -oE '/codeo:[a-z][a-z-]*' <<<"$text" | sed 's|/codeo:||' | sort -u || true)
    # blob/main/<path> must be a file here.
    while IFS= read -r path; do
        [[ -n "$path" ]] || continue
        [[ -f "$plugin_root/$path" ]] || echo "FAIL: link names missing file $path"
    done < <(grep -oE 'blob/main/[A-Za-z0-9_./-]*[A-Za-z0-9_]' <<<"$text" | sed 's|blob/main/||' | sort -u || true)
}

the_default_names_only_real_commands() {
    [[ -f "$plugin_root/lib/issue-start.md" ]] || fail "lib/issue-start.md does not exist"
    local found
    found=$(check_text "$plugin_root/lib/issue-start.md")
    [[ -z "$found" ]] || fail "the default text names something that does not exist:
$found"
}

the_command_check_sees_a_bad_text() {
    local f="$scratch/text.md" found
    printf 'Run `codeo frobnicate 5` now.\n' > "$f"
    found=$(check_text "$f")
    [[ "$found" == *frobnicate* ]] || fail "missed a bad command: $found"
    printf 'Run `codeo go 5 --approved` now.\n' > "$f"
    found=$(check_text "$f")
    [[ "$found" == *--approved* ]] || fail "missed a bad flag: $found"
    printf 'Run `/codeo:nosuch` now.\n' > "$f"
    found=$(check_text "$f")
    [[ "$found" == *nosuch* ]] || fail "missed a bad skill: $found"
    printf 'See [x](https://github.com/o/r/blob/main/docs/nosuch.md).\n' > "$f"
    found=$(check_text "$f")
    [[ "$found" == *nosuch.md* ]] || fail "missed a bad link: $found"
    printf 'Run `codeo go 5 --sandbox` and `/codeo:plan`, see [q](https://x/blob/main/docs/quickstart.md).\n' > "$f"
    found=$(check_text "$f")
    [[ -z "$found" ]] || fail "flagged a good text: $found"
}

the_default_names_both_engines_and_marks_sandbox_claude_only() {
    local f="$plugin_root/lib/issue-start.md"
    grep -qF 'start `claude` or `agy`' "$f" || fail "lib/issue-start.md Path 1 does not name both claude and agy"
    grep -qF 'no host `claude` or `agy`' "$f" || fail "lib/issue-start.md Path 3 does not name both claude and agy"
    grep -qF 'Claude only; `agy` uses `--container`' "$f" || fail "lib/issue-start.md Path 5 does not mark --sandbox Claude-only"
}

for c in add_puts_the_section_before_reference add_appends_when_there_is_no_reference \
    add_twice_is_add_once fill_replaces_the_number_in_the_section_only \
    fill_refuses_a_bad_number_or_a_body_without_the_section an_overlay_replaces_the_default \
    a_broken_overlay_uses_the_default_and_says_so an_unwritable_tmpdir_still_gives_the_default the_default_names_only_real_commands \
    the_command_check_sees_a_bad_text the_default_names_both_engines_and_marks_sandbox_claude_only; do
    "$c"
done
echo "all cases passed"
