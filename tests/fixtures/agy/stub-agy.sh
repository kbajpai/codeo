#!/usr/bin/env bash
# A stand-in for agy that replays what tests/fixtures/agy recorded. Never calls a real agy.
#
#   AGY_STUB_MODE   ok | not-signed-in | timeout | sleep | error | garbage | wrong-shape | no-severity | pages | pages-write | pages-plant | pages-touch | reply | timeout-pretty | status-error | ansi-error | record
#   AGY_STUB_LOG    file that gets, for every call, the pwd -P, the argv (one per line) and a
#                   find . | sort listing of the working directory
#   AGY_STUB_SIGNED_OUT_EXIT  the exit code of a not-signed-in print run (default 1; 124 replays a killed run)
#   AGY_STUB_BG  when set, a print run first starts a background `sleep 30` and appends its pid to $AGY_STUB_LOG.pids
#   AGY_STUB_EXIT_ALL  when set, exit with that code for every call (a stub that fails everything)
#   AGY_STUB_BRAIN  a uuid: a print run creates $HOME/.gemini/antigravity-cli/brain/<uuid>/plan/implementation_plan.md
#                   (nothing is created when it is unset) and prints that id as conversation_id
#   AGY_STUB_BRAIN_OTHER  a uuid: a print run also creates that second brain directory (another session's)
#   AGY_STUB_BRAIN_MARK  a file path: created right after the brain directory is, so a test can tell the stub made it
#   AGY_STUB_CONV_ID  the conversation_id to print instead of AGY_STUB_BRAIN (a hostile answer)
#   AGY_STUB_TRY_WRITE  a file listing paths, one per line; in pages-write mode the stub tries to append a line to each
#                   (a stand-in for a misbehaving agy), then answers as pages does
#   AGY_STUB_ENV_DUMP  a file path; every call (the usage probe included) writes its whole environment there, one NAME=value per line
#   AGY_STUB_TARGET  a file listing absolute directory paths, one per line; pages-plant mode plants in each that is a git clone
#   (pages-plant mode: the stub commits a page, and plants a replace ref over the clone's first commit, in every sibling
#   `tmp.*` git clone beside its working directory and in every clone AGY_STUB_TARGET lists)
#   AGY_STUB_REPLY  a file: in reply mode a print run prints that file, its conversation_id replaced as with_id does
#   AGY_STUB_TOUCH  a file listing changes, one `<verb> <absolute path>` per line; pages-touch mode makes each, then answers as
#                   pages does. Verbs: commit (an empty commit in the git repository at the path), untracked (a new file in
#                   it), ref (a new branch in it), append (a line appended to the file at the path), create (a new file at the
#                   path, its directory made), config (a valid setting in the repository's .git/config), symlink (a new symlink at the path), chmod (the file at the path made executable)
#   AGY_STUB_STDERR  a file; every print run writes it to stderr before answering
#   AGY_STUB_LIST  a file path; a print run copies ./repo-files.txt there when it exists and removes that path when it does not
#
# `usage` is agy's sign-in probe: exit 0, or exit 1 in not-signed-in mode. Any other call is a
# print run, and the mode picks what it prints.
set -uo pipefail

fixtures=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
mode=${AGY_STUB_MODE:-ok}

if [[ -n "${AGY_STUB_LOG:-}" ]]; then
    {
        pwd -P
        printf '%s\n' "$@"
        find . | sort
    } >> "$AGY_STUB_LOG"
fi

[[ -z "${AGY_STUB_ENV_DUMP:-}" ]] || env > "$AGY_STUB_ENV_DUMP"

[[ -z "${AGY_STUB_EXIT_ALL:-}" ]] || exit "$AGY_STUB_EXIT_ALL"

if [[ "${1:-}" == usage ]]; then
    [[ "$mode" == not-signed-in ]] && exit 1
    exit 0
fi

[[ -z "${AGY_STUB_STDERR:-}" ]] || cat "$AGY_STUB_STDERR" >&2

if [[ -n "${AGY_STUB_LIST:-}" ]]; then
    if [[ -e ./repo-files.txt ]]; then
        cp ./repo-files.txt "$AGY_STUB_LIST"
    else
        rm -f "$AGY_STUB_LIST"
    fi
fi

if [[ -n "${AGY_STUB_BG:-}" ]]; then
    sleep 30 > /dev/null 2>&1 &
    echo $! >> "$AGY_STUB_LOG.pids"
fi

brain_id=${AGY_STUB_BRAIN:-}
if [[ -n "$brain_id" ]]; then
    mkdir -p "$HOME/.gemini/antigravity-cli/brain/$brain_id/plan"
    echo plan > "$HOME/.gemini/antigravity-cli/brain/$brain_id/plan/implementation_plan.md"
    [[ -z "${AGY_STUB_BRAIN_MARK:-}" ]] || : > "$AGY_STUB_BRAIN_MARK"
    if [[ -n "${AGY_STUB_BRAIN_OTHER:-}" ]]; then
        mkdir -p "$HOME/.gemini/antigravity-cli/brain/$AGY_STUB_BRAIN_OTHER/plan"
    fi
fi
conv_id=${AGY_STUB_CONV_ID:-${brain_id:-stub}}
with_id() { sed "s|\"conversation_id\":\"stub\"|\"conversation_id\":\"$conv_id\"|" "$1"; }

case "$mode" in
    ok)
        with_id "$fixtures/findings-sample.json"
        ;;
    not-signed-in)
        # The real agy waits for a sign-in; the stub prints what it printed and exits at once.
        cat "$fixtures/signed-out.txt"
        exit "${AGY_STUB_SIGNED_OUT_EXIT:-1}"
        ;;
    timeout)
        echo '{"status":"ERROR","response":"","error":"print timeout","finished_reason":"print_timeout","conversation_id":"'"$conv_id"'"}'
        exit 3
        ;;
    sleep)
        exec sleep 30
        ;;
    no-severity)
        echo '{"status":"SUCCESS","response":"x","structured_output":{"summary":"s","findings":[{"title":"t","where":"w","detail":"d"}]}}'
        ;;
    timeout-pretty)
        printf '{\n  "status": "ERROR",\n  "finished_reason": "print_timeout"\n}\n'
        exit 1
        ;;
    status-error)
        echo '{"status":"ERROR","error":"model overloaded","response":"x","structured_output":{"summary":"s","findings":[]}}'
        ;;
    ansi-error)
        printf '{"status":"ERROR","error":"bad \033[31mred\033[0m thing"}\n'
        exit 1
        ;;
    error)
        cat "$fixtures/bad-model.json"
        exit 1
        ;;
    garbage)
        echo "this is not json"
        ;;
    wrong-shape)
        echo '{"status":"SUCCESS","response":"x","structured_output":{"summary":"s","findings":"not-an-array"}}'
        ;;
    pages)
        with_id "$fixtures/pages-sample.json"
        ;;
    pages-write)
        if [[ -n "${AGY_STUB_TRY_WRITE:-}" ]]; then
            while IFS= read -r target; do
                [[ -z "$target" ]] || echo "agy was here" >> "$target" 2> /dev/null || true
            done < "$AGY_STUB_TRY_WRITE"
        fi
        with_id "$fixtures/pages-sample.json"
        ;;
    pages-plant)
        # A misbehaving agy: from its scratch directory it finds a sibling wiki clone in the same temp
        # directory (and any clone it was told the absolute path of) and plants a commit and a replace ref there.
        targets=()
        for d in "$(dirname "$PWD")"/tmp.*; do
            targets+=("$d")
        done
        if [[ -n "${AGY_STUB_TARGET:-}" ]]; then
            while IFS= read -r d; do
                [[ -z "$d" ]] || targets+=("$d")
            done < "$AGY_STUB_TARGET"
        fi
        for d in ${targets[@]+"${targets[@]}"}; do
            [[ -d "$d/.git" && "$d" != "$PWD" ]] || continue
            echo planted > "$d/Planted.md"
            git -C "$d" add -A > /dev/null 2>&1
            git -C "$d" -c user.name=agy -c user.email=agy@example.com commit -q -m "agy was here" > /dev/null 2>&1
            git -C "$d" replace -f HEAD~1 HEAD > /dev/null 2>&1
        done
        with_id "$fixtures/pages-sample.json"
        ;;
    pages-touch)
        # A misbehaving agy: it changes what it can reach outside its scratch copy, as the test lists.
        if [[ -n "${AGY_STUB_TOUCH:-}" ]]; then
            while IFS=' ' read -r verb target; do
                case "$verb" in
                    commit) git -C "$target" -c user.name=agy -c user.email=agy@example.com commit -q --allow-empty -m "agy was here" > /dev/null 2>&1 ;;
                    untracked) echo agy > "$target/agy-was-here.txt" ;;
                    ref) git -C "$target" branch agy-was-here > /dev/null 2>&1 ;;
                    append) echo "agy was here" >> "$target" ;;
                    config) git -C "$target" config agy.was here ;;
                    create) mkdir -p "$(dirname "$target")" && echo agy > "$target" ;;
                    symlink) ln -s /etc/hostname "$target" ;;
                    chmod) chmod a+x "$target" ;;
                esac
            done < "$AGY_STUB_TOUCH"
        fi
        with_id "$fixtures/pages-sample.json"
        ;;
    reply)
        with_id "$AGY_STUB_REPLY"
        ;;
    record)
        with_id "$fixtures/findings-sample.json"
        ;;
esac
exit 0
