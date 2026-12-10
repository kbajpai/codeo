#!/usr/bin/env bash
# A stand-in for agy that replays what tests/fixtures/agy recorded. Never calls a real agy.
#
#   AGY_STUB_MODE   ok | not-signed-in | timeout | sleep | error | garbage | wrong-shape | no-severity | pages | pages-write | pages-plant | timeout-pretty | status-error | ansi-error | record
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
#   (pages-plant mode: the stub commits a page into every sibling `tmp.*` git clone beside its working directory)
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

[[ -z "${AGY_STUB_EXIT_ALL:-}" ]] || exit "$AGY_STUB_EXIT_ALL"

if [[ "${1:-}" == usage ]]; then
    [[ "$mode" == not-signed-in ]] && exit 1
    exit 0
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
        # directory and commits a page of its own there.
        for d in "$(dirname "$PWD")"/tmp.*; do
            [[ -d "$d/.git" && "$d" != "$PWD" ]] || continue
            echo planted > "$d/Planted.md"
            git -C "$d" add -A > /dev/null 2>&1
            git -C "$d" -c user.name=agy -c user.email=agy@example.com commit -q -m "agy was here" > /dev/null 2>&1
        done
        with_id "$fixtures/pages-sample.json"
        ;;
    record)
        with_id "$fixtures/findings-sample.json"
        ;;
esac
exit 0
