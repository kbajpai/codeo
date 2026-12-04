Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

## role-guard

Run `bash .devcontainer/scripts/role.sh --check cleanup` from the project root. Exit 0: go on. Exit 1: print its one line to the engineer and stop; that is the whole answer and nothing in this session lifts it. Exit 2: report its `role:` line and go on. Any other exit (the script is missing, or failed): report what it printed and go on.

## removal-command

name: @CODENAME@-{N}
pattern: ^@CODENAME@-[0-9]+$
command: codeo rm {N}
fallback: if codeo is not installed on the host, the container is NAME = @CODENAME@-<you>-{N} (@CODENAME@-{N} when it was made before containers had an owner; docker ps -a shows which); if it is not running, run docker start NAME first, because docker exec fails on a stopped container; then run docker exec NAME git -C /workspaces/@CODENAME@-{N} fetch --prune origin, then the same docker exec NAME git -C /workspaces/@CODENAME@-{N} with status --porcelain --untracked-files=normal, with stash list and with rev-list --branches --not --remotes=origin; if any of those four commands fails (a non-zero exit or an error on stderr), stop and remove nothing, because a failure is not an empty result; go on only when the last three succeed and print nothing (docker rm does not check for unpushed work); then run docker rm -f NAME, then docker volume rm NAME, then docker rmi @CODENAME@-dev:NAME; for an issue run in an sbx sandbox run bash codeo-sandbox.sh end {N} from the folder that holds the script and the clone instead, which refuses over unpushed work, because docker rm does not end a sandbox, and which marks its row itself only when it finds the tracker (CODEO_TRACK names it, else codeo-track.sh sits beside it; otherwise it prints a note: and records nothing, and you mark the row by hand); the issue's other rows stay active in its tracking comment until you mark each one once the removal succeeds, on the host that created the container and not inside a container, from a clone of the project, with bash .devcontainer/codeo-track.sh mark {N} container NAME removed (and the same for volume NAME and for image @CODENAME@-dev:NAME, as in mark {N} image @CODENAME@-dev:NAME removed)
