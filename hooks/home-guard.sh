#!/usr/bin/env bash
# PreToolUse guard that:
# 1. Keeps project changes out of a checkout whose role is home, stale:*, mismatch:* or stray (as
#    .devcontainer/scripts/role.sh prints it), or on the base branch of a codeo project without role.sh
#    (--env none, role base:<baseBranch>): Edit, Write and NotebookEdit (Claude Code) and edit_file,
#    write_file, replace_file_content, multi_replace_file_content, write_to_file and notebook_edit
#    (Antigravity / agy) are refused there, and so are git writes run through Bash / run_command
#    (bash_guard). Only paths under <root>/.codeo/intake/* and <root>/.codeo/<digits>/* (never
#    .codeo/active, .codeo/config.json, .codeo/overlays/*, or symlink/.. escapes) and a marked docs
#    worktree (file tools only) are exempt. CODEO_HOME_EDITS=allow in the hook's own environment
#    switches off this edit guard only.
# 2. Blocks agent-initiated merges, approvals, merge-queueing, and direct base-branch pushes through
#    Bash / run_command in any codeo project (regardless of role or CODEO_HOME_EDITS): gh pr merge,
#    gh pr review --approve / -a, gh api .../pulls/.../merge, codeo gate queue / gate.sh queue, and
#    direct git push targeting <baseBranch>. CODEO_ALLOW_AGENT_MERGE=allow in the hook's own
#    environment is the explicit human break-glass escape hatch for this guard.
# An abnormal fail-open (no jq, a role.sh that errors, a command over 16384 characters) still exits 0
# and in Claude Code says so in a systemMessage; under agy (which fails open on non-zero exit or non-JSON
# output, Spike #362 A8) the hook always prints valid JSON (or empty stdout) and exits 0.
# No set -e: every failure is swallowed, and the exit status is always 0.

hook_host=claude

# base_branch_of <root>: prints the project's base branch from origin/<defaultBranch>:.codeo/config.json,
# falling back to HEAD:.codeo/config.json, then working-tree .codeo/config.json, then "main".
base_branch_of() {
    local root=$1 default_ref="" origin_head="" cfg_json="" tmp_cfg="" base=""
    if origin_head=$(git -C "$root" symbolic-ref -q refs/remotes/origin/HEAD 2>/dev/null) && [[ -n $origin_head ]]; then
        default_ref=${origin_head#refs/remotes/}
    elif git -C "$root" rev-parse -q --verify refs/remotes/origin/main >/dev/null 2>&1; then
        default_ref=origin/main
    elif git -C "$root" rev-parse -q --verify refs/remotes/origin/master >/dev/null 2>&1; then
        default_ref=origin/master
    fi
    if [[ -n $default_ref ]] && tmp_cfg=$(git -C "$root" show "$default_ref:.codeo/config.json" 2>/dev/null) && [[ -n $tmp_cfg ]]; then
        cfg_json=$tmp_cfg
    elif tmp_cfg=$(git -C "$root" show "HEAD:.codeo/config.json" 2>/dev/null) && [[ -n $tmp_cfg ]]; then
        cfg_json=$tmp_cfg
    elif [[ -f $root/.codeo/config.json ]]; then
        cfg_json=$(cat "$root/.codeo/config.json" 2>/dev/null || true)
    fi
    if [[ -n $cfg_json ]] && command -v jq >/dev/null 2>&1; then
        base=$(jq -r 'if type == "object" and (.baseBranch | type) == "string" then .baseBranch else empty end' <<<"$cfg_json" 2>/dev/null || true)
    fi
    printf '%s\n' "${base:-main}"
}

# guarded_role <dir>: prints the role and returns 0 when the checkout holding <dir> is guarded; returns 2 when
# the checkout's role.sh exists but fails (the caller says so), 1 otherwise.
guarded_role() {
    local root=$1 role base branch_now
    if [[ -f $root/.devcontainer/scripts/role.sh ]]; then
        role=$(bash "$root/.devcontainer/scripts/role.sh" "$root" 2>/dev/null) || return 2
        case $role in
            home | stale:* | mismatch:* | stray) printf '%s\n' "$role"; return 0 ;;
        esac
        return 1
    fi
    # --env none baseline protection: a codeo project without role.sh still guards its base branch.
    [[ -f $root/.codeo/config.json ]] || return 1
    [[ ${CLAUDE_CODE_REMOTE:-} == true ]] && return 1
    base=$(base_branch_of "$root")
    branch_now=$(git -C "$root" branch --show-current 2>/dev/null || true)
    if [[ -n $branch_now && $branch_now == "$base" ]]; then
        printf 'base:%s\n' "$base"
        return 0
    fi
    return 1
}

# common_dir_of <dir>: prints the physical, absolute git common directory of the repository holding <dir>.
common_dir_of() {
    local c
    c=$(git -C "$1" rev-parse --git-common-dir 2>/dev/null) || return 1
    [[ $c == /* ]] || c="$1/$c"
    (cd "$c" 2>/dev/null && pwd -P)
}

# in_project_p <root> <project dir>: succeeds when the repository at <root> is the repository holding
# <project dir> or one of its worktrees (the same git common directory). Only those are judged.
in_project_p() {
    local a b
    a=$(common_dir_of "$1") || return 1
    b=$(common_dir_of "$2") || return 1
    [[ -n $a && $a == "$b" ]]
}

# in_any_project_p <root> <project dir...>: succeeds when <root> matches any project dir in the list.
in_any_project_p() {
    local root=$1 p
    shift
    for p in "$@"; do
        in_project_p "$root" "$p" && return 0
    done
    return 1
}

# docs_worktree_p <root>: succeeds only when <root> is a linked worktree (its git dir is not the common
# dir) whose git dir holds the codeo-docs marker and whose branch is docs/refresh-*.
docs_worktree_p() {
    local gitdir common ref
    gitdir=$(git -C "$1" rev-parse --absolute-git-dir 2>/dev/null) || return 1
    gitdir=$(cd "$gitdir" 2>/dev/null && pwd -P) || return 1
    common=$(common_dir_of "$1") || return 1
    [[ -n $gitdir && -n $common && $gitdir != "$common" && -f $gitdir/codeo-docs ]] || return 1
    ref=$(git -C "$1" symbolic-ref -q HEAD 2>/dev/null) || return 1
    [[ $ref == refs/heads/docs/refresh-* ]]
}

# own_file_p <path> <dir> <rest>: succeeds when a write to <path>, split into its existing directory <dir>
# and the tail <rest>, stays inside the worktree that holds <dir>: no ".." segment, nothing in or at a
# .git, and the tail does not go through a symlink.
own_file_p() {
    local first=${3#/}
    first=${first%%/*}
    [[ "/$1/" != */../* && "$3/" != */.[gG][iI][tT]/* ]] || return 1
    [[ -z $first || ! -L ${2%/}/$first ]]
}

# say_not_checking <reason>: prints the one-line notice that a check was skipped, as the systemMessage the
# session shows in Claude Code, or a valid allow JSON in agy. It is the one output the hook gives without
# jq, so it escapes the text by hand then.
say_not_checking() {
    local m="codeo: home-guard: not checking — $1" e
    if [[ ${hook_host:-claude} == agy ]]; then
        if command -v jq >/dev/null 2>&1; then
            jq -n --arg r "$m" '{decision: "allow", reason: $r}'
        else
            e=${m//\\/\\\\}
            e=${e//\"/\\\"}
            printf '{"decision":"allow","reason":"%s"}\n' "$e"
        fi
        return 0
    fi
    if command -v jq >/dev/null 2>&1; then
        jq -n --arg m "$m" '{systemMessage: $m}'
    else
        e=${m//\\/\\\\}
        e=${e//\"/\\\"}
        printf '{"systemMessage":"%s"}\n' "$e"
    fi
}

# deny <role>: prints the one-line deny object in the active host's hook response format.
deny() {
    if [[ ${hook_host:-claude} == agy ]]; then
        jq -n --arg r "codeo: this checkout's role is $1, so project changes are not made here. File the issue with /codeo:issue, start it with 'codeo issue <N>', and work in its checkout. To allow it for this session, start agy with CODEO_HOME_EDITS=allow." \
            '{decision: "deny", reason: $r}'
        return 0
    fi
    jq -n --arg r "codeo: this checkout's role is $1, so project changes are not made here. File the issue with /codeo:issue, start it with 'codeo issue <N>', and work in its checkout. To allow it for this session, start Claude Code with CODEO_HOME_EDITS=allow." \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny",
        permissionDecisionReason: $r}}'
}

# deny_merge <detail>: prints the one-line deny object for blocked agent merge/approval/queue/base-push actions.
deny_merge() {
    if [[ ${hook_host:-claude} == agy ]]; then
        jq -n --arg r "codeo: $1. To allow it for this session, start agy with CODEO_ALLOW_AGENT_MERGE=allow." \
            '{decision: "deny", reason: $r}'
        return 0
    fi
    jq -n --arg r "codeo: $1. To allow it for this session, start Claude Code with CODEO_ALLOW_AGENT_MERGE=allow." \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny",
        permissionDecisionReason: $r}}'
}

# redirection_p <word>: succeeds when the word is a redirection (>, >>, <, N>, >file, 2>file, <file, and
# what normalize_cmd leaves of N>&M and &>). redirection_op_p: it is the bare operator, so the next
# word is its target.
redirection_p() { local re='^[0-9]*[<>]'; [[ $1 =~ $re ]]; }
redirection_op_p() { local re='^[0-9]*[<>]+$'; [[ $1 =~ $re ]]; }

# under_codeo_p <path> <dir> <root>: succeeds when the path, resolved lexically against <dir>, lies
# strictly under <root>/.codeo/intake(/...) or <root>/.codeo/<digits>(/...) — never .codeo/active,
# .codeo/config.json, .codeo/overlays/*, bare .codeo/, or symlink/.. escapes.
under_codeo_p() {
    local p=$1 rel first num_re='^[0-9]+(/.*)?$'
    [[ "/$p/" != */../* ]] || return 1
    [[ $p == /* ]] || p="$2/$p"
    while [[ $p == *//* ]]; do p=${p//\/\//\/}; done
    while [[ $p == */./* ]]; do p=${p//\/.\//\/}; done
    while [[ $p == */. || $p == */ ]]; do p=${p%/.}; p=${p%/}; done
    [[ $p == "$3/.codeo/"* ]] || return 1
    rel=${p#"$3/.codeo/"}
    first=${rel%%/*}
    [[ ! -L "$3/.codeo" && ! -L "$3/.codeo/$first" ]] || return 1
    case $rel in
        intake | intake/*) return 0 ;;
    esac
    [[ $rel =~ $num_re ]]
}

# under_codeo_file_p <abs-phys-path> <phys-root>: succeeds when a file write path lies strictly
# inside <root>/.codeo/intake/* or <root>/.codeo/<digits>/* (must have a path segment below intake/
# or <digits>/, and neither .codeo nor that subdirectory may be a symlink).
under_codeo_file_p() {
    local p=$1 root=$2 rel first num_re='^[0-9]+/.+$'
    while [[ $p == */ ]]; do p=${p%/}; done
    [[ $p == "$root/.codeo/"* ]] || return 1
    rel=${p#"$root/.codeo/"}
    first=${rel%%/*}
    [[ ! -L "$root/.codeo" && ! -L "$root/.codeo/$first" ]] || return 1
    case $rel in
        intake/?*) return 0 ;;
    esac
    [[ $rel =~ $num_re ]]
}

# git_write_p <subcommand> <dir> <wt_outside> <args…>: succeeds when that git invocation is a write that the
# .codeo/ exemptions do not cover. When <wt_outside> is 1 (--work-tree pointed outside root), exemptions do not apply.
git_write_p() {
    local sub=$1 dir=$2 wt_outside=$3 a path all_codeo=1 n=0 changed cluster_a=0 root skip=0 o
    shift 3
    case $sub in
        push | merge | rebase | cherry-pick | revert | am | apply | reset | stash | tag) return 0 ;;
        update-index | update-ref | notes | sparse-checkout) return 0 ;;
        checkout)
            for a in "$@"; do
                [[ $a == --orphan || $a =~ ^-[A-Za-z]*[bB][A-Za-z]*$ ]] && return 0
            done
            return 1 ;;
        switch)
            for a in "$@"; do
                [[ $a == --create || $a == --force-create || $a == --orphan || $a =~ ^-[A-Za-z]*[cC][A-Za-z]*$ ]] && return 0
            done
            return 1 ;;
        add | stage | rm | mv | restore)
            [[ $wt_outside == 1 ]] && return 0
            root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 0
            root=$(cd "$root" 2>/dev/null && pwd -P) || return 0
            for a in "$@"; do
                if [[ $skip == 1 ]]; then skip=0; continue; fi
                if redirection_p "$a"; then redirection_op_p "$a" && skip=1; continue; fi
                [[ $a == -- ]] && continue
                [[ $a == -* ]] && continue
                n=$((n + 1))
                under_codeo_p "$a" "$dir" "$root" || all_codeo=0
            done
            [[ $n -gt 0 && $all_codeo == 1 ]] && return 1
            return 0 ;;
        commit)
            [[ $wt_outside == 1 ]] && return 0
            root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 0
            root=$(cd "$root" 2>/dev/null && pwd -P) || return 0
            for a in "$@"; do
                if [[ $skip == 1 ]]; then skip=0; continue; fi
                if redirection_p "$a"; then redirection_op_p "$a" && skip=1; continue; fi
                case $a in
                    --amend | --only | -o | -i | --include | --) return 0 ;;
                    --all) cluster_a=1 ;;
                    --message | --file | --author | --reuse-message | --reedit-message) skip=1 ;;
                    --*)
                        o=${a#--}
                        # "--am" is already unambiguous for --amend; "--al" for --all; include and only keep three letters.
                        if [[ ${#o} -ge 2 && amend == "$o"* ]]; then return 0
                        elif [[ ${#o} -ge 2 && all == "$o"* ]]; then cluster_a=1
                        elif [[ ${#o} -ge 3 ]] && [[ include == "$o"* || only == "$o"* ]]; then return 0; fi ;;
                    -?*)
                        [[ $a == *a* ]] && cluster_a=1
                        [[ $a =~ [mFCc]$ ]] && skip=1 ;;
                    *) under_codeo_p "$a" "$dir" "$root" || return 0 ;;
                esac
            done
            # --no-renames lists a rename's source as well as its target; diff.relative=false keeps the paths root-relative.
            changed=$(git -C "$dir" -c diff.relative=false diff --cached --no-renames --name-only 2>/dev/null)
            [[ $cluster_a == 1 ]] && changed+=$'\n'$(git -C "$dir" -c diff.relative=false diff --no-renames --name-only 2>/dev/null)
            while IFS= read -r path; do
                [[ -n $path ]] || continue
                n=$((n + 1))
                under_codeo_p "$path" "$root" "$root" || return 0
            done <<<"$changed"
            [[ $n -gt 0 ]] && return 1
            return 0 ;;
    esac
    return 1
}

# resolve_git_dir_root <resolved-git-dir>: prints the physical worktree/repository root for a --git-dir path.
resolve_git_dir_root() {
    local gd=$1 gfile wdir common
    if [[ -f $gd/gitdir ]]; then
        gfile=$(head -n 1 "$gd/gitdir" 2>/dev/null || true)
        wdir=${gfile%/*}
        [[ -n $wdir && -d $wdir ]] && (cd "$wdir" 2>/dev/null && pwd -P) && return 0
    fi
    if [[ $gd == */.git && -d ${gd%/.git} ]]; then
        (cd "${gd%/.git}" 2>/dev/null && pwd -P) && return 0
    fi
    common=$(git --git-dir="$gd" rev-parse --git-common-dir 2>/dev/null) || return 1
    [[ $common == /* ]] || common="$gd/$common"
    common=$(cd "$common" 2>/dev/null && pwd -P) || return 1
    if [[ $common == */.git && -d ${common%/.git} ]]; then
        (cd "${common%/.git}" 2>/dev/null && pwd -P) && return 0
    fi
    return 1
}

# git_push_targets_base_p <dir> <base> <args…>: succeeds when a `git push` invocation pushes directly to
# <base> (explicit refspec, --all, --mirror, or implicit push while checked out on <base>).
git_push_targets_base_p() {
    local dir=$1 base=$2 a skip=0 end_opts=0 tags_only=0 rs dst branch_now
    local -a pos=()
    shift 2
    for a in "$@"; do
        if [[ $skip == 1 ]]; then skip=0; continue; fi
        if redirection_p "$a"; then redirection_op_p "$a" && skip=1; continue; fi
        a=${a//$'\001'/ }
        if [[ $end_opts == 0 ]]; then
            case $a in
                --) end_opts=1; continue ;;
                --all | --mirror) return 0 ;;
                --tags) tags_only=1; continue ;;
                --repo | --receive-pack | --exec | -o | --push-option) skip=1; continue ;;
                -*) continue ;;
            esac
        fi
        pos+=("$a")
    done
    if [[ ${#pos[@]} -ge 2 ]]; then
        local idx
        for ((idx = 1; idx < ${#pos[@]}; idx++)); do
            rs=${pos[idx]#+}
            if [[ $rs == *:* ]]; then
                dst=${rs#*:}
            else
                dst=$rs
            fi
            if [[ $dst == "$base" || $dst == "refs/heads/$base" ]]; then
                return 0
            fi
            if [[ $rs != *:* && $dst == HEAD ]]; then
                branch_now=$(git -C "$dir" branch --show-current 2>/dev/null || true)
                [[ -n $branch_now && $branch_now == "$base" ]] && return 0
            fi
        done
        return 1
    fi
    [[ $tags_only == 1 ]] && return 1
    branch_now=$(git -C "$dir" branch --show-current 2>/dev/null || true)
    [[ -n $branch_now && $branch_now == "$base" ]]
}

# merge_guard_non_git <words…>: prints a block reason and returns 0 when the segment runs gh pr merge,
# gh pr review --approve/-a, gh api .../pulls/.../merge, codeo gate queue, or gate.sh queue.
merge_guard_non_git() {
    local cmd_base=${1##*/} i a skip=0 end_opts=0 sub1="" sub2="" w
    local -a args=("$@")
    local api_merge_re='(^|/)pulls/[^/]+/merge($|[/?#])'
    local approve_short_re='^-[A-Za-z]*a[A-Za-z]*$'
    case $cmd_base in
        gh)
            i=1
            while [[ $i -lt ${#args[@]} ]]; do
                a=${args[i]//$'\001'/ }
                if redirection_p "$a"; then redirection_op_p "$a" && i=$((i + 2)) || i=$((i + 1)); continue; fi
                case $a in
                    -R | --repo) i=$((i + 2)); continue ;;
                    -*) i=$((i + 1)); continue ;;
                esac
                if [[ -z $sub1 ]]; then sub1=$a; i=$((i + 1)); continue; fi
                if [[ $sub1 == api ]]; then break; fi
                if [[ -z $sub2 ]]; then sub2=$a; i=$((i + 1)); break; fi
            done
            if [[ $sub1 == pr && $sub2 == merge ]]; then
                printf '%s\n' "gh pr merge is blocked for agents; merging pull requests is a human-only action"
                return 0
            fi
            if [[ $sub1 == pr && $sub2 == review ]]; then
                while [[ $i -lt ${#args[@]} ]]; do
                    a=${args[i]//$'\001'/ }
                    if [[ $skip == 1 ]]; then skip=0; i=$((i + 1)); continue; fi
                    if redirection_p "$a"; then redirection_op_p "$a" && skip=1; i=$((i + 1)); continue; fi
                    case $a in
                        --) break ;;
                        --approve)
                            printf '%s\n' "gh pr review --approve is blocked for agents; approving pull requests is a human-only action"
                            return 0 ;;
                        --approve=*)
                            if [[ $a != --approve=false ]]; then
                                printf '%s\n' "gh pr review --approve is blocked for agents; approving pull requests is a human-only action"
                                return 0
                            fi ;;
                        -b | --body | -F | --body-file | -R | --repo) skip=1 ;;
                        -*)
                            if [[ $a =~ $approve_short_re ]]; then
                                printf '%s\n' "gh pr review --approve is blocked for agents; approving pull requests is a human-only action"
                                return 0
                            fi ;;
                    esac
                    i=$((i + 1))
                done
                return 1
            fi
            if [[ $sub1 == api ]]; then
                while [[ $i -lt ${#args[@]} ]]; do
                    a=${args[i]//$'\001'/ }
                    if [[ $skip == 1 ]]; then skip=0; i=$((i + 1)); continue; fi
                    if redirection_p "$a"; then redirection_op_p "$a" && skip=1; i=$((i + 1)); continue; fi
                    if [[ $end_opts == 0 ]]; then
                        case $a in
                            --) end_opts=1; i=$((i + 1)); continue ;;
                            -H | --header | -f | --raw-field | -F | --field | -q | --jq | -t | --template | --input | --cache | --hostname | -X | --method | --preview)
                                skip=1; i=$((i + 1)); continue ;;
                            -*) i=$((i + 1)); continue ;;
                        esac
                    fi
                    if [[ $a =~ $api_merge_re ]]; then
                        printf '%s\n' "gh api .../pulls/.../merge is blocked for agents; merging pull requests is a human-only action"
                        return 0
                    fi
                    i=$((i + 1))
                done
                return 1
            fi
            ;;
        codeo)
            i=1
            while [[ $i -lt ${#args[@]} ]]; do
                a=${args[i]//$'\001'/ }
                if redirection_p "$a"; then redirection_op_p "$a" && i=$((i + 2)) || i=$((i + 1)); continue; fi
                case $a in
                    --project | -p) i=$((i + 2)); continue ;;
                    -*) i=$((i + 1)); continue ;;
                esac
                if [[ -z $sub1 ]]; then sub1=$a; i=$((i + 1)); continue; fi
                sub2=$a
                break
            done
            if [[ $sub1 == gate && $sub2 == queue ]]; then
                printf '%s\n' "codeo gate queue is blocked for agents; queueing pull requests for merge is a human-only action"
                return 0
            fi
            ;;
        gate.sh)
            i=1
            while [[ $i -lt ${#args[@]} ]]; do
                a=${args[i]//$'\001'/ }
                if redirection_p "$a"; then redirection_op_p "$a" && i=$((i + 2)) || i=$((i + 1)); continue; fi
                [[ $a == -* ]] && { i=$((i + 1)); continue; }
                [[ $a == queue ]] && { printf '%s\n' "codeo gate queue is blocked for agents; queueing pull requests for merge is a human-only action"; return 0; }
                break
            done
            ;;
        bash | sh)
            i=1
            while [[ $i -lt ${#args[@]} ]]; do
                a=${args[i]//$'\001'/ }
                case $a in
                    -c) return 1 ;;
                    -o | +o) i=$((i + 2)); continue ;;
                    --) i=$((i + 1)); break ;;
                    -* | +*) i=$((i + 1)); continue ;;
                    *) break ;;
                esac
            done
            if [[ $i -lt ${#args[@]} ]]; then
                w=${args[i]//$'\001'/ }
                if [[ ${w##*/} == gate.sh ]]; then
                    i=$((i + 1))
                    while [[ $i -lt ${#args[@]} ]]; do
                        a=${args[i]//$'\001'/ }
                        if redirection_p "$a"; then redirection_op_p "$a" && i=$((i + 2)) || i=$((i + 1)); continue; fi
                        [[ $a == -* ]] && { i=$((i + 1)); continue; }
                        [[ $a == queue ]] && { printf '%s\n' "codeo gate queue is blocked for agents; queueing pull requests for merge is a human-only action"; return 0; }
                        break
                    done
                fi
            fi
            ;;
    esac
    return 1
}

# normalize_cmd <command>: sets NORM to the command with every quoted span replaced by Q, except a
# quoted word right after "cd ", "-C ", "--git-dir", "--work-tree", "bash/sh ", or inside a "gh api"
# or "git ... push" segment, which keeps its content and loses its quotes, and with every segment break
# (&&, ||, ;, |, &) turned into a newline, except that a redirection N>&M or &> loses its "&" and stays
# one word. Plain bash, no sed -z: a stock macOS has bash 3.2 and the BSD tools.
normalize_cmd() {
    local LC_ALL=C   # byte-wise, so indexing a long command is cheap
    local s=$1 n=${#1} cur_line i=0 c j q rest pre next prev out= keep
    local ctx_cd='(^|[[:space:](])cd[[:space:]]+$'
    local ctx_c='-C[[:space:]]*$'
    local ctx_git_path='--(git-dir|work-tree)([[:space:]]+|=)$'
    local ctx_gh_api='(^|[[:space:](])([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*([^[:space:]]*/)?gh([[:space:]]+(-R|--repo)[[:space:]]+[^[:space:]]+|[[:space:]]+--repo=[^[:space:]]+)*[[:space:]]+api([[:space:]]|$)'
    local ctx_git_push='(^|[[:space:](])([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*([^[:space:]]*/)?git([[:space:]]+[^[:space:]]+)*[[:space:]]+push([[:space:]]|$)'
    local ctx_sh='(^|[[:space:](])([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*([^[:space:]]*/)?(ba)?sh([[:space:]]+[-+][^-c[:space:]][^[:space:]]*)*[[:space:]]+$'
    while [[ $i -lt $n ]]; do
        c=${s:i:1}
        case $c in
            '"' | "'")
                keep=0
                cur_line=${out##*$'\n'}
                [[ ${#cur_line} -le 512 ]] || cur_line=${cur_line: -512}
                if [[ $cur_line =~ $ctx_cd || $cur_line =~ $ctx_c || $cur_line =~ $ctx_git_path || $cur_line =~ $ctx_gh_api || $cur_line =~ $ctx_git_push || $cur_line =~ $ctx_sh ]]; then
                    keep=1
                fi
                rest=${s:i+1}
                if [[ $c == "'" ]]; then
                    pre=${rest%%"'"*}
                    if [[ $pre == "$rest" ]]; then out+=$c; i=$((i + 1)); continue; fi
                    j=$((i + 1 + ${#pre}))
                else
                    j=$((i + 1))
                    while [[ $j -lt $n ]]; do
                        q=${s:j:1}
                        if [[ $q == '\' ]]; then j=$((j + 2)); continue; fi
                        [[ $q == '"' ]] && break
                        j=$((j + 1))
                    done
                    if [[ $j -ge $n ]]; then out+=$c; i=$((i + 1)); continue; fi
                    pre=${s:i+1:j-i-1}
                fi
                # A kept target loses its quotes; spaces and newlines become \001 so word split keeps it whole.
                if [[ $keep == 1 ]]; then
                    pre=${pre// /$'\001'}
                    pre=${pre//$'\n'/$'\001'}
                    out+=$pre
                else
                    out+=Q
                fi
                i=$((j + 1)) ;;
            ';') out+=$'\n'; i=$((i + 1)) ;;
            '|')
                [[ ${s:i+1:1} == '|' ]] && i=$((i + 1))
                out+=$'\n'; i=$((i + 1)) ;;
            '&')
                next=${s:i+1:1}
                prev=; [[ $i -gt 0 ]] && prev=${s:i-1:1}
                if [[ $next == '&' ]]; then out+=$'\n'; i=$((i + 2))
                elif [[ $prev == '>' || $prev == '<' || $next == '>' ]]; then i=$((i + 1))
                else out+=$'\n'; i=$((i + 1)); fi ;;
            *) out+=$c; i=$((i + 1)) ;;
        esac
    done
    NORM=$out
}

# bash_guard <cwd> <command> <project dir...>: prints the deny object for the first refused git write
# or agent merge/approval/queue/base-push command and returns 0; prints nothing and returns 1 otherwise.
bash_guard() {
    local cur=${1:-.} cmd=$2 seg w i d sub root role rc failed=0 cmd_base gd wt target_d resolved base wt_outside msg
    local -a proj_dirs words args
    shift 2
    proj_dirs=("$@")
    [[ ${#proj_dirs[@]} -gt 0 ]] || proj_dirs=(.)
    case $cmd in *git* | *gh* | *codeo* | *gate.sh*) ;; *) return 1 ;; esac
    if [[ $(LC_ALL=C; echo ${#cmd}) -gt 16384 ]]; then
        say_not_checking "the command is over 16384 characters, so it is not read for git writes"
        return 0
    fi
    cur=$(cd "$cur" 2>/dev/null && pwd -P) || cur=$1
    normalize_cmd "$cmd"
    cmd=$NORM
    while IFS= read -r seg; do
        read -ra words <<<"$seg"
        while [[ ${#words[@]} -gt 0 && ${words[0]} =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; do words=("${words[@]:1}"); done
        [[ ${#words[@]} -gt 0 ]] || continue
        words[0]=${words[0]#"${words[0]%%[!(]*}"}
        cmd_base=${words[0]##*/}
        case $cmd_base in
            cd)
                d=${words[1]:-}
                d=${d//$'\001'/ }
                [[ -n $d && $d != - ]] || continue
                [[ $d == /* ]] || d="$cur/$d"
                d=$(cd "$d" 2>/dev/null && pwd -P) && cur=$d
                continue ;;
            gh | codeo | gate.sh | bash | sh)
                if [[ ${CODEO_ALLOW_AGENT_MERGE:-} != allow ]] && msg=$(merge_guard_non_git "${words[@]}"); then
                    deny_merge "$msg"
                    return 0
                fi
                continue ;;
            git) ;;
            *) continue ;;
        esac
        d=$cur
        gd=""
        wt=""
        i=1
        while [[ $i -lt ${#words[@]} && ${words[i]} == -* ]]; do
            case ${words[i]} in
                -C)
                    w=${words[i + 1]:-}
                    w=${w//$'\001'/ }
                    if [[ -n $w ]]; then
                        [[ $w == /* ]] || w="$d/$w"
                        if resolved=$(cd "$w" 2>/dev/null && pwd -P); then
                            d=$resolved
                        fi
                        # Unresolvable -C target: keep d (targets current directory rather than skipping).
                    fi
                    i=$((i + 2)) ;;
                --git-dir)
                    w=${words[i + 1]:-}
                    w=${w//$'\001'/ }
                    if [[ -n $w ]]; then
                        [[ $w == /* ]] || w="$d/$w"
                        resolved=$(cd "$w" 2>/dev/null && pwd -P) && gd=$resolved
                    fi
                    i=$((i + 2)) ;;
                --git-dir=*)
                    w=${words[i]#--git-dir=}
                    w=${w//$'\001'/ }
                    if [[ -n $w ]]; then
                        [[ $w == /* ]] || w="$d/$w"
                        resolved=$(cd "$w" 2>/dev/null && pwd -P) && gd=$resolved
                    fi
                    i=$((i + 1)) ;;
                --work-tree)
                    w=${words[i + 1]:-}
                    w=${w//$'\001'/ }
                    if [[ -n $w ]]; then
                        [[ $w == /* ]] || w="$d/$w"
                        resolved=$(cd "$w" 2>/dev/null && pwd -P) && wt=$resolved
                    fi
                    i=$((i + 2)) ;;
                --work-tree=*)
                    w=${words[i]#--work-tree=}
                    w=${w//$'\001'/ }
                    if [[ -n $w ]]; then
                        [[ $w == /* ]] || w="$d/$w"
                        resolved=$(cd "$w" 2>/dev/null && pwd -P) && wt=$resolved
                    fi
                    i=$((i + 1)) ;;
                -c | --namespace | --super-prefix | --config-env | --attr-source)
                    i=$((i + 2)) ;;
                *) i=$((i + 1)) ;;
            esac
        done
        [[ $i -lt ${#words[@]} ]] || continue
        sub=${words[i]}
        args=("${words[@]:i+1}")
        target_d=$d
        if [[ -n $wt ]] && git -C "$wt" rev-parse --show-toplevel >/dev/null 2>&1; then
            target_d=$wt
        elif [[ -n $gd ]] && resolved=$(resolve_git_dir_root "$gd"); then
            target_d=$resolved
        fi
        root=$(git -C "$target_d" rev-parse --show-toplevel 2>/dev/null) || continue
        root=$(cd "$root" 2>/dev/null && pwd -P) || continue
        in_any_project_p "$root" "${proj_dirs[@]}" || continue
        # Check home/base-branch edit guard first when active; if role.sh fails, still enforce direct base-branch push block.
        if [[ ${CODEO_HOME_EDITS:-} != allow ]]; then
            wt_outside=0
            [[ -n $wt && $wt != "$root" ]] && wt_outside=1
            if git_write_p "$sub" "$target_d" "$wt_outside" "${args[@]}"; then
                rc=0
                role=$(guarded_role "$root") || rc=$?
                if [[ $rc == 0 ]]; then
                    deny "$role"
                    return 0
                elif [[ $rc == 2 ]]; then
                    failed=1
                fi
            fi
        fi
        if [[ ${CODEO_ALLOW_AGENT_MERGE:-} != allow && $sub == push ]]; then
            base=$(base_branch_of "$root")
            if git_push_targets_base_p "$target_d" "$base" "${args[@]}"; then
                deny_merge "direct git push to base branch '$base' is blocked for agents; push to an issue branch and open a pull request instead"
                return 0
            fi
        fi
    done <<<"$cmd"
    # A deny wins over the notice: the hook prints at most one JSON object.
    if [[ $failed == 1 ]]; then
        say_not_checking "role.sh failed, so the checkout's role is unknown"
        return 0
    fi
    return 1
}

main() {
    [[ ${CODEO_HOME_EDITS:-} == allow && ${CODEO_ALLOW_AGENT_MERGE:-} == allow ]] && return 0
    hook_host=claude
    if [[ -n "${ANTIGRAVITY_CONVERSATION_ID:-}${PLUGIN_ROOT:-}" && -z "${CLAUDE_PLUGIN_ROOT:-}" ]]; then
        hook_host=agy
    fi
    local input
    input=$(cat) || return 0
    if ! command -v jq >/dev/null 2>&1; then
        # Without jq, stay silent for file-edit calls when CODEO_HOME_EDITS=allow.
        if [[ ${CODEO_HOME_EDITS:-} == allow ]]; then
            case $input in *'"Bash"'* | *'"run_command"'*) ;; *) return 0 ;; esac
        fi
        # The project is found without jq: the input's cwd is unreadable, so the hook's own working directory stands in.
        local jproj=${CLAUDE_PROJECT_DIR:-${ANTIGRAVITY_PROJECT_DIR:-}} jtop
        [[ -d $jproj ]] || jproj=.
        jtop=$(git -C "$jproj" rev-parse --show-toplevel 2>/dev/null) || jtop=$jproj
        [[ -f $jtop/.devcontainer/scripts/role.sh || -f $jtop/.codeo/config.json ]] || return 0
        say_not_checking "jq is missing, so no edit or git write is judged"
        return 0
    fi
    local payload_host tool cwd cmd_cwd path ws_raw ws env_proj p ptop has_codeo=0
    local -a proj_dirs=()
    # One jq run: host format (agy vs claude), tool, cwd, command cwd, command/path, and workspacePaths (newline-separated), NUL-separated.
    { IFS= read -r -d '' payload_host
      IFS= read -r -d '' tool
      IFS= read -r -d '' cwd
      IFS= read -r -d '' cmd_cwd
      IFS= read -r -d '' path
      IFS= read -r -d '' ws_raw; } < <(printf '%s' "$input" | jq -j '
        (if (type == "object") and (has("hookEventName") or has("toolCall")) then "agy" else "claude" end), "\u0000",
        (.tool_name // .toolCall.name // ""), "\u0000",
        (.cwd // .workspacePaths[0] // ""), "\u0000",
        (if (.toolCall.name // "") == "run_command" then
             (.toolCall.args.Cwd // .toolCall.args.cwd // .toolCall.args.WorkingDirectory // .cwd // .workspacePaths[0] // "")
         else (.cwd // .workspacePaths[0] // "") end), "\u0000",
        (if .tool_name == "NotebookEdit" then .tool_input.notebook_path
         elif has("toolCall") then
             if (.toolCall.name // "") == "run_command" then
                 (.toolCall.args.CommandLine // .toolCall.args.command)
             else
                 (.toolCall.args.TargetFile // .toolCall.args.AbsolutePath // .toolCall.args.Path // .toolCall.args.file_path // .toolCall.args.path // .toolCall.args.notebook_path)
             end
         else (.tool_input.command // .tool_input.file_path) end // ""), "\u0000",
        ((.workspacePaths // []) | if type == "array" then map(select(type == "string" and length > 0)) | join("\n") else "" end), "\u0000"' 2>/dev/null)
    [[ -z $payload_host ]] || hook_host=$payload_host
    case $tool in
        Bash | run_command)
            [[ -n $path ]] || return 0
            case $path in *git* | *gh* | *codeo* | *gate.sh*) ;; *) return 0 ;; esac ;;
        Edit | Write | NotebookEdit | edit_file | write_file | replace_file_content | multi_replace_file_content | write_to_file | notebook_edit)
            [[ ${CODEO_HOME_EDITS:-} == allow ]] && return 0
            [[ -n $path ]] || return 0 ;;
        *) return 0 ;;
    esac

    env_proj=${CLAUDE_PROJECT_DIR:-${ANTIGRAVITY_PROJECT_DIR:-}}
    if [[ -n $env_proj && -d $env_proj ]]; then
        proj_dirs=("$env_proj")
    else
        while IFS= read -r ws; do
            [[ -n $ws && -d $ws ]] && proj_dirs+=("$ws")
        done <<<"$ws_raw"
        if [[ -n $cwd && -d $cwd ]]; then
            local dup=0
            for p in ${proj_dirs[@]+"${proj_dirs[@]}"}; do
                [[ $p == "$cwd" ]] && { dup=1; break; }
            done
            ((dup)) || proj_dirs+=("$cwd")
        fi
        [[ ${#proj_dirs[@]} -gt 0 ]] || proj_dirs=("${cwd:-.}")
    fi

    # Only codeo projects (holding role.sh or .codeo/config.json) are judged.
    for p in "${proj_dirs[@]}"; do
        ptop=$(git -C "$p" rev-parse --show-toplevel 2>/dev/null) || continue
        if [[ -f $ptop/.devcontainer/scripts/role.sh || -f $ptop/.codeo/config.json ]]; then
            has_codeo=1
            break
        fi
    done
    ((has_codeo)) || return 0

    if [[ $tool == Bash || $tool == run_command ]]; then
        bash_guard "${cmd_cwd:-${cwd:-.}}" "$path" "${proj_dirs[@]}"
        return 0
    fi
    [[ $path == /* ]] || path="${cwd:-.}/$path"

    # The nearest existing ancestor decides: the file, or its directories, may not exist yet.
    local dir=$path rest='' base real root role rc
    while [[ ! -d $dir ]]; do
        base=${dir##*/}
        rest="/$base$rest"
        dir=${dir%/*}
        [[ -n $dir ]] || dir=/
        [[ $dir == / ]] && break
    done
    real=$(cd "$dir" 2>/dev/null && pwd -P) || return 0
    root=$(git -C "$real" rev-parse --show-toplevel 2>/dev/null) || return 0
    root=$(cd "$root" 2>/dev/null && pwd -P) || return 0
    [[ -n $root ]] || return 0
    # Narrow .codeo/ exemption: only .codeo/intake/* and .codeo/<digits>/*, with no ".." or symlink escape.
    if own_file_p "$path" "$real" "$rest" && under_codeo_file_p "${real%/}$rest" "$root"; then
        return 0
    fi
    in_any_project_p "$root" "${proj_dirs[@]}" || return 0
    # File tools only: bash_guard has no such exemption.
    own_file_p "$path" "$real" "$rest" && docs_worktree_p "$root" && return 0
    rc=0
    role=$(guarded_role "$root") || rc=$?
    if [[ $rc == 2 ]]; then
        say_not_checking "role.sh failed, so the checkout's role is unknown"
        return 0
    fi
    [[ $rc == 0 ]] || return 0
    deny "$role"
}

# Sourced for guarded_role and deny by the tests; run as the hook otherwise.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main 2>/dev/null
    exit 0
fi
