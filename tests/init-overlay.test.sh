#!/usr/bin/env bash
# Checks this repo's own init overlay: the host-workflow section is fetched and carries the
# home-container hand-off, and the registry still rejects an unknown point.
#
#   init-overlay.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$plugin_root"

fail() { echo "FAIL: $1" >&2; exit 1; }

rc=0
out=$(bash scripts/overlay.sh init host-workflow 2>/dev/null) || rc=$?
[[ "$rc" -eq 0 ]] || fail "overlay.sh init host-workflow exited $rc"

for needle in 'home checkout' 'the host clone named `codeo-home`' 'This skill does not write `.codeo/active`' 'Clone Repository in Named Container Volume' \
    'https://github.com/kbajpai/codeo/tree/' 'codeo-<N>' 'git worktree remove' 'git branch -D' \
    '/codeo:plan' 'lock: took the lock for #<N>' \
    'codeo issue <N> <branch> --container' 'no clone of the project is needed on the host' 'From a host clone of the project, `bash .devcontainer/codeo-container.sh issue <N> <branch>`' 'codeo shell <N>' 'bash .devcontainer/codeo-container.sh shell <N>' 'codeo issue <N> <branch> --sandbox' 'outside the project clone' 'bash codeo-sandbox.sh issue <N> <branch>' 'command line' 'codeo rm <N>' \
    'bash .devcontainer/codeo-track.sh add <N> branch <branch>' 'track:' 'changes nothing' 'in the closing message as `Tracking: not recorded — <the track: line>; add the row by hand`, then carry on'; do
    [[ "$out" == *"$needle"* ]] || fail "overlay output lacks: $needle"
done
for f in .codeo/overlays/init.md templates/containers/.codeo/overlays/init.md; do
    grep -qF 'in the closing message as `Tracking: not recorded — <the track: line>; add the row by hand`, then carry on' "$f" || fail "$f lacks the tracking relay sentence"
    ! grep -qF 'whatever its exit status' "$f" || fail "$f still says whatever its exit status"
done
for f in .codeo/overlays/init.md templates/containers/.codeo/overlays/init.md; do
    for needle in 'bash .devcontainer/scripts/home-launch.sh start <N> <branch>' 'exit 0' 'exit 1' 'exit 3' 'claude auth login' 'Attach to Running Container' 'print no manual command' '(600000 ms)' 'home-launch.sh status <N>' 'running lock taken' 'the reason line' 'its lock was not taken' 'Do not print them' 'retakes the lock' 'started on' 'skipped' 'skipped <name>: docker did not answer' 'here, on the home machine' 'is already on' 'Remote-SSH' 'home-launch.sh ping' 'still in progress' 'skipped <name>: refused'; do
        grep -qF -- "$needle" "$f" || fail "$f lacks the service paragraph needle: $needle"
    done
done
for f in .codeo/overlays/init.md templates/containers/.codeo/overlays/init.md; do
    for needle in 'home-launch: left to the caller' 'print no command for the engineer to run' 'the caller (`codeo go`) starts the container' "exit 3's other lines are unchanged"; do
        grep -qF -- "$needle" "$f" || fail "$f lacks the left-to-the-caller needle: $needle"
    done
done
for f in .codeo/overlays/init.md templates/containers/.codeo/overlays/init.md; do
    ! grep -qF "Starting an issue's container" "$f" || fail "$f points at a README section a project lacks"
done
for f in .codeo/overlays/init.md templates/containers/.codeo/overlays/init.md; do
    grep -qF -- '-<N>` that already exists fails this way; remove it with codeo rm <N> first, or enter it as the second way explains.' "$f" || fail "$f lacks the existing-container wording"
    ! grep -qF -- 'is refused this way' "$f" || fail "$f still says refused this way"
    ! grep -qF -- 'three ways below' "$f" || fail "$f still says three ways below"
    for needle in 'in `agy` mode start `agy` and sign in' 'in `agy` mode omit the Docker Sandboxes (`--sandbox`) route' 'while in `claude` mode print all three routes' 'print the ways below that apply to the active engine' 'start `claude` there in `claude` mode, or `agy` there in `agy` mode' '`claude` mode only — omit in `agy` mode'; do
        grep -qF -- "$needle" "$f" || fail "$f lacks the engine-aware needle: $needle"
    done
done
for needle in 'home-launch.sh start <N> <branch>' 'exit 3' 'claude auth login' 'Attach to Running Container'; do
    [[ "$out" == *"$needle"* ]] || fail "overlay output lacks: $needle"
done
[[ "$out" != *'docker volume rm'* ]] || fail "overlay output still names docker volume rm"
[[ "$out" != *'claude --cloud'* ]] || fail "overlay output mentions claude --cloud"

rc=0
bash scripts/overlay.sh init no-such-point >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || fail "unknown point exited $rc, expected 2"

echo "all cases passed"
