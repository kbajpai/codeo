#!/usr/bin/env bash
# Antigravity (agy) SessionStart / PreInvocation hook wrapper that delegates to the workspace's
# .devcontainer/scripts/session-title.sh when present, so agy conversations in dev containers and
# sandboxes receive "<codename> [home|#N] · <NN>-<convId8>" titles and VS Code window title
# refreshes matching Claude Code. Always exits 0 with empty stdout and stderr on every path.
# No `set -e`: every failure is swallowed on purpose.

input=$(cat 2>/dev/null) || input=
cwd=$(jq -r '.cwd // .workspacePaths[0] // empty' <<<"$input" 2>/dev/null) || cwd=
root=$(git -C "${cwd:-.}" rev-parse --show-toplevel 2>/dev/null) || exit 0
[[ -n $root && -f $root/.devcontainer/scripts/session-title.sh ]] || exit 0

bash "$root/.devcontainer/scripts/session-title.sh" <<<"$input" >/dev/null 2>&1 || true
exit 0
