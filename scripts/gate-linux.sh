#!/bin/sh
# The remote Linux worker side of `codeo gate`: runs on a Linux worker machine reached over SSH, shipped there
# inside the tar stream gate.sh sends, together with:
#   - repo.bundle (a complete git bundle holding refs/codeo-gate/base and refs/codeo-gate/trial)
#   - suites.tsv (unit-separator-delimited matched Linux suites: name, runner, preflight, build, test, cacheDirs)
#   - trusted-config.json (the gatekeeper's trusted base-branch .codeo/config.json)
#
# It holds no GitHub credential and keeps no git working-tree state: <dir> is a temporary directory the caller
# removes. Configured cacheDirs persist under ${XDG_CACHE_HOME:-$HOME/.cache}/codeo-gate/<repo-slug>/<suite>/
# without leaking git working-tree state between PRs; each suite acquires an exclusive flock on
# <cache-base>/<suite>.lock before running; host suites run under a strict env -i allowlist (with preflight run
# in the trusted base checkout); container suites build .devcontainer/Dockerfile strictly from the trusted base
# checkout by default (unless allow_pr_dockerfile=1), apply --cap-drop=ALL --security-opt=no-new-privileges
# --pids-limit=512, resource limits, and --network=none (or base-branch Compose sidecars), and tear down cleanly.
#
#   gate-linux.sh <dir> <trial-sha> <base-sha> <repo-slug> [<allow-pr-dockerfile:0|1>] [<base-branch>]
#
# Exit codes:
#   0   all suites passed
#   1   (or failing suite's non-infra exit code) a suite failed, with 3, 124, 137 and 255 mapped to 1 so PR code
#       cannot spoof an infrastructure failure
#   3   infrastructure failure on the worker (missing bash 4.3+, git, flock, docker for container suites,
#       failed host suite preflight, invalid/missing bundle or suites.tsv, or commit mismatch)
PATH=${PATH:+$PATH:}/usr/local/bin:/usr/bin:/bin
export PATH

if [ $# -lt 4 ] || [ $# -gt 6 ]; then
    echo "gate-linux: usage: gate-linux.sh <dir> <trial-sha> <base-sha> <repo-slug> [<allow-pr-dockerfile>] [<base-branch>]" >&2
    exit 3
fi
dir=$1
trial_sha=$2
base_sha=$3
repo_slug=$4
allow_pr_df=${5:-0}
base_branch=${6:-}
if [ -z "$base_branch" ] && [ -f "$dir/trusted-config.json" ] && command -v jq >/dev/null 2>&1; then
    base_branch=$(jq -r '.baseBranch // empty' "$dir/trusted-config.json" 2>/dev/null || true)
fi
if [ -z "$base_branch" ]; then
    base_branch=main
fi

case $trial_sha in
    '' | *[!0-9a-f]*)
        echo "gate-linux: not a trial commit id: $trial_sha" >&2
        exit 3
        ;;
esac
case $base_sha in
    '' | *[!0-9a-f]*)
        echo "gate-linux: not a base commit id: $base_sha" >&2
        exit 3
        ;;
esac
case $repo_slug in
    '' | . | .. | *[!A-Za-z0-9._-]*)
        echo "gate-linux: invalid repo slug: $repo_slug" >&2
        exit 3
        ;;
esac
case $allow_pr_df in
    0 | 1) ;;
    *)
        echo "gate-linux: invalid allow-pr-dockerfile flag: $allow_pr_df" >&2
        exit 3
        ;;
esac
case $base_branch in
    '' | -* | */ | *//* | *..* | *.lock | *[!A-Za-z0-9._/-]*)
        echo "gate-linux: invalid base branch: $base_branch" >&2
        exit 3
        ;;
    [A-Za-z0-9]*) ;;
    *)
        echo "gate-linux: invalid base branch: $base_branch" >&2
        exit 3
        ;;
esac

if ! bash -c '[ "${BASH_VERSINFO[0]}" -gt 4 ] || { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]}" -ge 3 ]; }' >/dev/null 2>&1; then
    echo "gate-linux: bash 4.3 or later not found" >&2
    exit 3
fi
if ! command -v git >/dev/null 2>&1; then
    echo "gate-linux: git not found" >&2
    exit 3
fi
if ! command -v flock >/dev/null 2>&1; then
    echo "gate-linux: flock not found" >&2
    exit 3
fi
if [ ! -f "$dir/suites.tsv" ]; then
    echo "gate-linux: suites.tsv missing from bundle" >&2
    exit 3
fi
if [ ! -f "$dir/repo.bundle" ]; then
    echo "gate-linux: repo.bundle missing from bundle" >&2
    exit 3
fi

gpid=
trap '[ -z "$gpid" ] || { kill -TERM "$gpid" 2>/dev/null; wait "$gpid" 2>/dev/null; }; exit 143' HUP INT TERM

unpack_ref() {
    target=$1
    ref=$2
    want=$3
    git init -q "$target" &
    gpid=$!
    wait "$gpid" || exit 3
    gpid=
    git -C "$target" fetch -q "$dir/repo.bundle" "+refs/codeo-gate/base:refs/remotes/origin/$base_branch" &
    gpid=$!
    wait "$gpid" || {
        echo "gate-linux: cannot read refs/codeo-gate/base from bundle" >&2
        exit 3
    }
    gpid=
    got_base=$(git -C "$target" rev-parse "refs/remotes/origin/$base_branch^{commit}") || exit 3
    if [ "$got_base" != "$base_sha" ]; then
        echo "gate-linux: refs/codeo-gate/base holds $got_base, not $base_sha" >&2
        exit 3
    fi
    git -C "$target" symbolic-ref refs/remotes/origin/HEAD "refs/remotes/origin/$base_branch" || exit 3
    if [ "$ref" = "refs/codeo-gate/base" ]; then
        git -C "$target" checkout -q --detach "refs/remotes/origin/$base_branch" &
        gpid=$!
        wait "$gpid" || exit 3
        gpid=
    else
        git -C "$target" fetch -q "$dir/repo.bundle" "$ref" &
        gpid=$!
        wait "$gpid" || {
            echo "gate-linux: cannot read $ref from bundle" >&2
            exit 3
        }
        gpid=
        git -C "$target" checkout -q --detach FETCH_HEAD &
        gpid=$!
        wait "$gpid" || exit 3
        gpid=
    fi
    got=$(git -C "$target" rev-parse HEAD) || exit 3
    if [ "$got" != "$want" ]; then
        echo "gate-linux: $ref holds $got, not $want" >&2
        exit 3
    fi
}

unpack_ref "$dir/main" refs/codeo-gate/base "$base_sha"
unpack_ref "$dir/repo" refs/codeo-gate/trial "$trial_sha"

cd "$dir/repo" || exit 3

# Execute matched Linux suites inside bash 4.3+ with job control (set -m) so TERM/HUP/INT terminates the active
# child's whole process group, tears down any Docker container/Compose stack, and escalates to KILL after grace.
# Restore default INT and QUIT before entering bash: a background job of a non-interactive shell (such as ssh's
# remote command) starts with both ignored, and POSIX forbids a non-interactive shell from resetting SIG_IGN.
set -- bash -c '
set -m
dir=$1
trial_sha=$2
repo_slug=$3
allow_pr_df=$4
base_branch=$5
tcfg="$dir/trusted-config.json"
grace=${CODEO_LINUX_KILL_GRACE:-30}
case $grace in "" | *[!0-9]*) grace=30 ;; esac

pid=""
active_container=""
active_compose_proj=""
active_compose_file=""

teardown_container() {
    local cid nid
    if [[ -n $active_container ]]; then
        docker rm -f "$active_container" >/dev/null 2>&1 </dev/null || true
        active_container=""
    fi
    if [[ -n $active_compose_proj ]]; then
        if [[ -n $active_compose_file && -f $active_compose_file ]]; then
            docker compose -p "$active_compose_proj" -f "$active_compose_file" \
                --project-directory "$(dirname "$active_compose_file")" \
                down -v --remove-orphans >/dev/null 2>&1 </dev/null ||
                docker compose -p "$active_compose_proj" down -v --remove-orphans >/dev/null 2>&1 </dev/null || true
        else
            docker compose -p "$active_compose_proj" down -v --remove-orphans >/dev/null 2>&1 </dev/null || true
        fi
        while IFS= read -r cid; do
            [[ -n $cid ]] || continue
            docker rm -f "$cid" >/dev/null 2>&1 </dev/null || true
        done < <(docker ps -aq --filter "label=com.docker.compose.project=$active_compose_proj" 2>/dev/null </dev/null || true)
        while IFS= read -r nid; do
            [[ -n $nid ]] || continue
            docker network rm "$nid" >/dev/null 2>&1 </dev/null || true
        done < <(docker network ls -q --filter "label=com.docker.compose.project=$active_compose_proj" 2>/dev/null </dev/null || true)
        active_compose_proj=""
        active_compose_file=""
    fi
}

cleanup_sig() {
    if [[ -n "$pid" ]]; then
        kill -TERM -- "-$pid" 2>/dev/null
        local i=0 rr=0
        while [ "$i" -lt "$grace" ]; do
            kill -0 -- "-$pid" 2>/dev/null || break
            rr=0
            read -r -t 0.1 _ <> <(:) 2>/dev/null || rr=$?
            [ "$rr" -gt 128 ] || sleep 0.1 2>/dev/null || sleep 1
            i=$((i + 1))
        done
        kill -KILL -- "-$pid" 2>/dev/null
        wait "$pid" 2>/dev/null
        pid=""
    fi
    teardown_container
    exec 8>&- || true
    exit 143
}
trap cleanup_sig HUP INT TERM

cache_base=${XDG_CACHE_HOME:-}
if [[ -z $cache_base || $cache_base != /* ]]; then
    cache_base="${HOME:-$dir}/.cache"
fi
cache_base="$cache_base/codeo-gate/$repo_slug"

valid_rel_path() {
    local p=$1 seg low
    [[ -n $p && $p != /* && $p != */ && $p != *//* && $p != *,* ]] || return 1
    [[ $p =~ ^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$ ]] || return 1
    local IFS=/
    for seg in $p; do
        low=${seg,,}
        [[ $low != . && $low != .. && $low != .git && $low != .codeo ]] || return 1
    done
    return 0
}

ancestors_safe() {
    local root=$1 rel=$2 parent acc seg
    [[ $rel == */* ]] || return 0
    parent=${rel%/*}
    acc=$root
    local IFS=/
    for seg in $parent; do
        acc="$acc/$seg"
        if [[ -L $acc ]]; then return 1; fi
        if [[ -e $acc && ! -d $acc ]]; then return 1; fi
    done
    return 0
}

hash_context() {
    local wt=$1 df=$2 ctx h=""
    ctx=$(dirname "$df")
    if [[ $ctx == "$wt/.devcontainer" ]]; then
        h=$(git -C "$wt" rev-parse "HEAD:.devcontainer" 2>/dev/null || true)
    fi
    if [[ ! $h =~ ^[0-9a-f]{12,}$ ]]; then
        local manifest="" f fh
        while IFS= read -r f; do
            [[ -n $f && ! -L $f && -f $f ]] || continue
            if command -v sha256sum >/dev/null 2>&1; then
                fh=$(sha256sum "$f" | awk "{print \$1}")
            elif command -v shasum >/dev/null 2>&1; then
                fh=$(shasum -a 256 "$f" | awk "{print \$1}")
            else
                fh=$(cksum "$f" | awk "{print \$1}")
            fi
            manifest+="${f#"$ctx"/}:$fh"$'\''\n'\''
        done < <(find "$ctx" -type f 2>/dev/null | LC_ALL=C sort)
        if command -v sha256sum >/dev/null 2>&1; then
            h=$(printf "%s" "$manifest" | sha256sum | awk "{print \$1}")
        elif command -v shasum >/dev/null 2>&1; then
            h=$(printf "%s" "$manifest" | shasum -a 256 | awk "{print \$1}")
        else
            h=$(printf "%s" "$manifest" | cksum | awk "{print \$1}")
        fi
    fi
    printf "%s" "${h:0:12}"
}

step_wrapper='\''if [[ -n $1 && $1 != true ]]; then bash -c "$1" </dev/null || exit $?; fi; if [[ -n $2 ]]; then bash -c "$2" </dev/null || exit $?; fi'\''

ran=0
host_ran=0
while IFS=$'\''\x1f'\'' read -r -u 3 sname srunner spreflight sbuild stest scaches || [[ -n ${sname:-} ]]; do
    [[ -n $sname ]] || continue
    case $sname in
        . | .. | *[!A-Za-z0-9._-]*) echo "gate-linux: invalid suite name: $sname" >&2; exit 3 ;;
    esac
    case $srunner in
        host | container) ;;
        *) echo "gate-linux: unsupported runner for suite $sname: $srunner" >&2; exit 3 ;;
    esac
    mkdir -p "$cache_base" 2>/dev/null || { echo "gate-linux: cannot create cache dir $cache_base" >&2; exit 3; }
    suite_lock="$cache_base/$sname.lock"
    exec 8>"$suite_lock" || { echo "gate-linux: cannot open lock file $suite_lock" >&2; exit 3; }
    flock 8 </dev/null 3<&- &
    pid=$!
    wait "$pid" || {
        echo "gate-linux: cannot lock $repo_slug/$sname" >&2
        pid=""
        exec 8>&- || true
        exit 3
    }
    pid=""
    suite_cache="$cache_base/$sname"
    s_t0=$(date +%s)

    if [[ $srunner == host ]]; then
        if [[ -n $spreflight ]]; then
            tbin=""
            if command -v timeout >/dev/null 2>&1; then tbin=timeout; elif command -v gtimeout >/dev/null 2>&1; then tbin=gtimeout; fi
            (
                cd "$dir/main" || exit 3
                trap - INT QUIT
                if [[ -n $tbin ]]; then
                    "$tbin" 15 bash -c "$spreflight" </dev/null 3<&- 8>&-
                else
                    bash -c "$spreflight" </dev/null 3<&- 8>&-
                fi
            ) &
            pid=$!
            prc=0
            wait "$pid" || prc=$?
            pid=""
            if [[ $prc -ne 0 ]]; then
                exec 8>&- || true
                echo "gate-linux: preflight for suite $sname failed (exit $prc)" >&2
                exit 3
            fi
        fi
        if ((host_ran > 0)); then
            git -C "$dir/repo" reset -q --hard "$trial_sha" >/dev/null 2>&1 || true
            git -C "$dir/repo" clean -q -fdx >/dev/null 2>&1 || true
        fi
        if [[ -n $scaches ]]; then
            mkdir -p "$suite_cache" 2>/dev/null || { echo "gate-linux: cannot create cache dir $suite_cache" >&2; exec 8>&- || true; exit 3; }
            old_ifs=$IFS
            IFS=,
            for cdir in $scaches; do
                IFS=$old_ifs
                [[ -n $cdir ]] || continue
                valid_rel_path "$cdir" || { echo "gate-linux: invalid cacheDir: $cdir" >&2; exec 8>&- || true; exit 3; }
                mkdir -p "$suite_cache/$cdir" 2>/dev/null || { echo "gate-linux: cannot create cache dir $suite_cache/$cdir" >&2; exec 8>&- || true; exit 3; }
                if ancestors_safe "$dir/repo" "$cdir" \
                    && [[ ! -e "$dir/repo/$cdir" && ! -L "$dir/repo/$cdir" ]] \
                    && ! git -C "$dir/repo" ls-files --error-unmatch -- "$cdir" >/dev/null 2>&1; then
                    mkdir -p "$(dirname "$dir/repo/$cdir")" 2>/dev/null || true
                    ln -s "$suite_cache/$cdir" "$dir/repo/$cdir" 2>/dev/null || true
                fi
            done
            IFS=$old_ifs
        fi
        linux_env=(-i)
        while IFS= read -r _lvar; do
            case $_lvar in
                PATH | HOME | LANG | LC_* | TERM | TMPDIR | USER | LOGNAME | XDG_* | TZ | SHELL | NO_COLOR | CI | CODEO_TEST_JOBS | CODEO_TEST_TIMES)
                    linux_env+=("$_lvar=${!_lvar}")
                    ;;
            esac
        done < <(compgen -e)
        linux_env+=("CODEO_GATE_CACHE_DIR=$suite_cache" "CODEO_TEST_PROGRESS=1")
        for cmd in "$sbuild" "$stest"; do
            [[ -n $cmd && $cmd != true ]] || continue
            (cd "$dir/repo" && trap - INT QUIT && exec env "${linux_env[@]}" bash -c "$cmd") </dev/null 3<&- 8>&- &
            pid=$!
            rc=0
            wait "$pid" || rc=$?
            pid=""
            if [[ $rc -ne 0 ]]; then
                s_secs=$(($(date +%s) - s_t0))
                exec 8>&- || true
                printf "\ngate-linux: suite %s FAIL (exit %s) (%ss)\n" "$sname" "$rc" "$s_secs" >&2
                case $rc in 3 | 124 | 137 | 255) exit 1 ;; esac
                exit "$rc"
            fi
        done
        host_ran=$((host_ran + 1))
    else
        # Container runner on remote Linux worker.
        if ! command -v docker >/dev/null 2>&1; then
            exec 8>&- || true
            echo "gate-linux: docker is required for container suite $sname but not on PATH" >&2
            exit 3
        fi
        if ! docker info >/dev/null 2>&1 </dev/null; then
            exec 8>&- || true
            echo "gate-linux: docker daemon is not reachable for container suite $sname" >&2
            exit 3
        fi
        skey=${sname//[^A-Za-z0-9_]/_}
        skey_low=${skey,,}
        slug_low=${repo_slug,,}
        if [[ $allow_pr_df == 1 ]]; then
            df_wt="$dir/repo"
            df="$dir/repo/.devcontainer/Dockerfile"
            if [[ -L $df ]]; then
                s_secs=$(($(date +%s) - s_t0))
                exec 8>&- || true
                printf "\ngate-linux: suite %s FAIL (.devcontainer/Dockerfile must not be a symlink) (%ss)\n" "$sname" "$s_secs" >&2
                exit 1
            fi
            if [[ ! -f $df ]]; then
                df_wt="$dir/main"
                df="$dir/main/.devcontainer/Dockerfile"
            fi
        else
            df_wt="$dir/main"
            df="$dir/main/.devcontainer/Dockerfile"
        fi
        if [[ -L $df || ! -f $df ]]; then
            s_secs=$(($(date +%s) - s_t0))
            exec 8>&- || true
            printf "\ngate-linux: suite %s FAIL (missing regular .devcontainer/Dockerfile) (%ss)\n" "$sname" "$s_secs" >&2
            exit 1
        fi
        hsha=$(hash_context "$df_wt" "$df")
        img="codeo-gate-${slug_low}:${hsha}"
        if ! docker image inspect "$img" >/dev/null 2>&1 </dev/null; then
            (cd "$df_wt" && exec docker build -f "$df" -t "$img" "$(dirname "$df")") </dev/null 3<&- 8>&- &
            pid=$!
            brc=0
            wait "$pid" || brc=$?
            pid=""
            if [[ $brc -ne 0 ]]; then
                s_secs=$(($(date +%s) - s_t0))
                exec 8>&- || true
                printf "\ngate-linux: suite %s FAIL (docker build exit %s) (%ss)\n" "$sname" "$brc" "$s_secs" >&2
                case $brc in 3 | 124 | 137 | 255) exit 1 ;; esac
                exit "$brc"
            fi
            while IFS= read -r old_img; do
                [[ -n $old_img && $old_img != "$img" && $old_img != *":<none>" ]] || continue
                docker rmi "$old_img" >/dev/null 2>&1 </dev/null || true
            done < <(docker images --format "{{.Repository}}:{{.Tag}}" "codeo-gate-${slug_low}" 2>/dev/null </dev/null || true)
        fi
        drun_args=(--cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512)
        cmem="4g" ccpus="" cshm="" comp_rel=""
        if [[ -f $tcfg ]] && command -v jq >/dev/null 2>&1; then
            cmem=$(jq -r ".container.memory // \"4g\"" "$tcfg" 2>/dev/null || echo 4g)
            [[ $cmem =~ ^[1-9][0-9]*([kmgKMG])?$ ]] || cmem=4g
            ccpus=$(jq -r ".container.cpus // empty" "$tcfg" 2>/dev/null || true)
            cshm=$(jq -r ".container.shmSize // empty" "$tcfg" 2>/dev/null || true)
            comp_rel=$(jq -r ".container.composeFile // empty" "$tcfg" 2>/dev/null || true)
        fi
        drun_args+=(--memory="$cmem")
        [[ -n $ccpus && $ccpus =~ ^[0-9]+(\.[0-9]+)?$ ]] && drun_args+=(--cpus="$ccpus")
        [[ -n $cshm && $cshm =~ ^[1-9][0-9]*([kmgKMG])?$ ]] && drun_args+=(--shm-size="$cshm")
        if [[ -n $comp_rel ]]; then
            if ! valid_rel_path "$comp_rel" || [[ -L "$dir/main/$comp_rel" || ! -f "$dir/main/$comp_rel" ]]; then
                s_secs=$(($(date +%s) - s_t0))
                exec 8>&- || true
                printf "\ngate-linux: suite %s FAIL (invalid base-branch container.composeFile) (%ss)\n" "$sname" "$s_secs" >&2
                exit 1
            fi
            cproj="codeo-gate-remote-${skey_low}-$$"
            active_compose_proj=$cproj
            active_compose_file="$dir/main/$comp_rel"
            (cd "$dir/main" && exec docker compose -p "$cproj" -f "$dir/main/$comp_rel" \
                --project-directory "$(dirname "$dir/main/$comp_rel")" up -d --remove-orphans) </dev/null 3<&- 8>&- &
            pid=$!
            crc=0
            wait "$pid" || crc=$?
            pid=""
            if [[ $crc -ne 0 ]]; then
                s_secs=$(($(date +%s) - s_t0))
                teardown_container
                exec 8>&- || true
                printf "\ngate-linux: suite %s FAIL (compose up exit %s) (%ss)\n" "$sname" "$crc" "$s_secs" >&2
                exit 1
            fi
            drun_args+=(--network "${cproj}_default")
        else
            drun_args+=(--network=none)
        fi
        suite_wt="$dir/suite-${skey_low}"
        rm -rf "$suite_wt"
        git init -q "$suite_wt" >/dev/null 2>&1 &&
            git -C "$suite_wt" fetch -q "$dir/repo.bundle" "+refs/codeo-gate/base:refs/remotes/origin/$base_branch" >/dev/null 2>&1 &&
            git -C "$suite_wt" symbolic-ref refs/remotes/origin/HEAD "refs/remotes/origin/$base_branch" >/dev/null 2>&1 &&
            git -C "$suite_wt" fetch -q "$dir/repo.bundle" refs/codeo-gate/trial >/dev/null 2>&1 &&
            git -C "$suite_wt" checkout -q --detach FETCH_HEAD >/dev/null 2>&1 || {
            teardown_container
            exec 8>&- || true
            echo "gate-linux: cannot prepare isolated checkout for suite $sname" >&2
            exit 3
        }
        cname="codeo-gate-remote-${skey_low}-$$"
        active_container=$cname
        drun_args+=(
            --rm --init --name "$cname"
            -v "$suite_wt:/workspaces/$repo_slug"
            -w "/workspaces/$repo_slug"
            -e CODEO_TEST_PROGRESS=1
            -e GIT_CONFIG_COUNT=1
            -e GIT_CONFIG_KEY_0=safe.directory
            -e "GIT_CONFIG_VALUE_0=/workspaces/$repo_slug"
        )
        [[ -z ${CODEO_TEST_JOBS:-} ]] || drun_args+=(-e "CODEO_TEST_JOBS=$CODEO_TEST_JOBS")
        docker run "${drun_args[@]}" "$img" bash -c "$step_wrapper" _ "$sbuild" "$stest" </dev/null 3<&- 8>&- &
        pid=$!
        rc=0
        wait "$pid" || rc=$?
        pid=""
        teardown_container
        rm -rf "$suite_wt"
        if [[ $rc -ne 0 ]]; then
            s_secs=$(($(date +%s) - s_t0))
            exec 8>&- || true
            printf "\ngate-linux: suite %s FAIL (exit %s) (%ss)\n" "$sname" "$rc" "$s_secs" >&2
            case $rc in 3 | 124 | 137 | 255) exit 1 ;; esac
            exit "$rc"
        fi
    fi

    s_secs=$(($(date +%s) - s_t0))
    printf "\ngate-linux: suite %s ok (%ss)\n" "$sname" "$s_secs"
    exec 8>&- || true
    ran=$((ran + 1))
done 3<"$dir/suites.tsv"

if [[ $ran -eq 0 ]]; then
    echo "gate-linux: no suites in suites.tsv" >&2
    exit 3
fi
echo "gate-linux: suites ok"
exit 0
' _ "$dir" "$trial_sha" "$repo_slug" "$allow_pr_df" "$base_branch"

if command -v perl >/dev/null 2>&1; then
    exec perl -e '$SIG{INT} = $SIG{QUIT} = "DEFAULT"; exec @ARGV or die "gate-linux: exec: $!\n"' -- "$@"
elif command -v python3 >/dev/null 2>&1; then
    exec python3 -c 'import os, signal, sys; signal.signal(signal.SIGINT, signal.SIG_DFL); signal.signal(signal.SIGQUIT, signal.SIG_DFL); os.execvp(sys.argv[1], sys.argv[1:])' "$@"
else
    exec "$@"
fi
