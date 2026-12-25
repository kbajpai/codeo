#!/usr/bin/env bash
# PreToolUse guard that keeps project changes out of a checkout whose role is home, stale:? or stray
# (as .devcontainer/scripts/role.sh prints it): Edit, Write and NotebookEdit (Claude Code) and
# edit_file, write_file, replace_file_content, write_to_file and notebook_edit (Antigravity / agy) are
# refused there, and so are git writes run through Bash / run_command (bash_guard). The role comes from
# the checkout's own role.sh, never a copy of its rules. Every other role, a path under <root>/.codeo/,
# a path outside any repository and every failure to find out allows the call: the guard fails open.
# The file tools may also write in a docs worktree (docs_worktree_p), which /codeo:docs works in.
# CODEO_HOME_EDITS=allow in the hook's own environment switches it off.
# An abnormal fail-open (no jq, a role.sh that errors, a command over 16384 characters) still exits 0
# and in Claude Code says so in a systemMessage; under agy (which fails open on non-zero exit or non-JSON
# output, Spike #362 A8) the hook always prints valid JSON (or empty stdout) and exits 0.
# No set -e: every failure is swallowed, and the exit status is always 0.

hook_host=claude

# guarded_role <dir>: prints the role and returns 0 when the checkout holding <dir> is guarded; returns 2 when
# the checkout's role.sh exists but fails (the caller says so), 1 otherwise.
guarded_role() {
    local root=$1 role
    [[ -f $root/.devcontainer/scripts/role.sh ]] || return 1
    role=$(bash "$root/.devcontainer/scripts/role.sh" "$root" 2>/dev/null) || return 2
    case $role in
        home | 'stale:?' | stray) printf '%s\n' "$role"; return 0 ;;
    esac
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
    [[ "/$1/" != */../* && "$3/" != */.[gG][iI][tT]/* && ! -L ${2%/}/$first ]]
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

# redirection_p <word>: succeeds when the word is a redirection (>, >>, <, N>, >file, 2>file, <file, and
# what normalize_cmd leaves of N>&M and &>). redirection_op_p: it is the bare operator, so the next
# word is its target.
redirection_p() { local re='^[0-9]*[<>]'; [[ $1 =~ $re ]]; }
redirection_op_p() { local re='^[0-9]*[<>]+$'; [[ $1 =~ $re ]]; }

# under_codeo_p <path> <dir> <root>: succeeds when the path, resolved lexically against <dir>, is
# <root>/.codeo or lies under it. A path with a ".." segment never does.
under_codeo_p() {
    local p=$1
    [[ "/$p/" != */../* ]] || return 1
    [[ $p == /* ]] || p="$2/$p"
    while [[ $p == *//* ]]; do p=${p//\/\//\/}; done
    while [[ $p == */./* ]]; do p=${p//\/.\//\/}; done
    while [[ $p == */. || $p == */ ]]; do p=${p%/.}; p=${p%/}; done
    [[ $p == "$3/.codeo" || $p == "$3/.codeo/"* ]]
}

# git_write_p <subcommand> <dir> <args…>: succeeds when that git invocation is a write that the
# .codeo/ exemptions do not cover.
git_write_p() {
    local sub=$1 dir=$2 a path all_codeo=1 n=0 changed cluster_a=0 root skip=0 o
    shift 2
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
            root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 0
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
            root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 0
            for a in "$@"; do
                if [[ $skip == 1 ]]; then skip=0; continue; fi
                if redirection_p "$a"; then redirection_op_p "$a" && skip=1; continue; fi
                case $a in
                    --amend | --only | -o | -i | --include | --) return 0 ;;
                    --all) cluster_a=1 ;;
                    --message | --file | --author | --reuse-message | --reedit-message) skip=1 ;;
                    --*)
                        o=${a#--}
                        # "--am" is already unambiguous for --amend; include and only keep three letters.
                        if [[ ${#o} -ge 2 && amend == "$o"* ]]; then return 0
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
                under_codeo_p "$path" "$root" "$root" || return 0
            done <<<"$changed"
            return 1 ;;
    esac
    return 1
}

# normalize_cmd <command>: sets NORM to the command with every quoted span replaced by Q, except a
# quoted word right after "cd " or "-C ", which keeps its content and loses its quotes, and with
# every segment break (&&, ||, ;, |, &) turned into a newline, except that a redirection N>&M or &>
# loses its "&" and stays one word. Plain bash, no sed -z: a stock macOS has bash 3.2 and the BSD tools.
normalize_cmd() {
    local LC_ALL=C   # byte-wise, so indexing a long command is cheap
    local s=$1 n=${#1} tail i=0 c j q rest pre next prev out= keep
    local ctx_cd='(^|[[:space:];&|(])cd[[:space:]]+$' ctx_c='-C[[:space:]]*$'
    while [[ $i -lt $n ]]; do
        c=${s:i:1}
        case $c in
            '"' | "'")
                keep=0
                tail=$out; [[ ${#out} -le 256 ]] || tail=${out: -256}
                if [[ $tail =~ $ctx_cd || $tail =~ $ctx_c ]]; then keep=1; fi
                rest=${s:i+1}
                if [[ $c == "'" || $keep == 1 ]]; then
                    pre=${rest%%"$c"*}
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
                # A kept target loses its quotes; its spaces become \001 so the word split keeps it whole.
                if [[ $keep == 1 ]]; then out+=${pre// /$'\001'}; else out+=Q; fi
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

# bash_guard <cwd> <command> <project dir>: prints the deny object for the first refused git write and returns 0;
# prints nothing and returns 1 otherwise. Quoted text is blanked first, so it is never read as a
# command; each segment is judged by the checkout it addresses. Scripts are not looked into.
bash_guard() {
    local cur=${1:-.} cmd=$2 proj=${3:-.} seg w i d sub root role rc failed=0
    local -a words args
    case $cmd in *git*) ;; *) return 1 ;; esac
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
        case ${words[0]} in
            cd)
                d=${words[1]:-}
                d=${d//$'\001'/ }
                [[ -n $d && $d != - ]] || continue
                [[ $d == /* ]] || d="$cur/$d"
                d=$(cd "$d" 2>/dev/null && pwd -P) && cur=$d
                continue ;;
            git) ;;
            *) continue ;;
        esac
        d=$cur
        i=1
        while [[ $i -lt ${#words[@]} && ${words[i]} == -* ]]; do
            case ${words[i]} in
                -C)
                    w=${words[i + 1]:-}
                    w=${w//$'\001'/ }
                    [[ $w == /* ]] || w="$d/$w"
                    d=$(cd "$w" 2>/dev/null && pwd -P) || d=
                    i=$((i + 2)) ;;
                -c) i=$((i + 2)) ;;
                *) i=$((i + 1)) ;;
            esac
        done
        [[ -n $d && $i -lt ${#words[@]} ]] || continue
        sub=${words[i]}
        args=("${words[@]:i+1}")
        git_write_p "$sub" "$d" "${args[@]}" || continue
        root=$(git -C "$d" rev-parse --show-toplevel 2>/dev/null) || continue
        in_project_p "$root" "$proj" || continue
        rc=0
        role=$(guarded_role "$root") || rc=$?
        if [[ $rc == 2 ]]; then failed=1; continue; fi
        [[ $rc == 0 ]] || continue
        deny "$role"
        return 0
    done <<<"$cmd"
    # A deny wins over the notice: the hook prints at most one JSON object.
    if [[ $failed == 1 ]]; then
        say_not_checking "role.sh failed, so the checkout's role is unknown"
        return 0
    fi
    return 1
}

main() {
    [[ ${CODEO_HOME_EDITS:-} == allow ]] && return 0
    hook_host=claude
    if [[ -n "${ANTIGRAVITY_CONVERSATION_ID:-}${PLUGIN_ROOT:-}" && -z "${CLAUDE_PLUGIN_ROOT:-}" ]]; then
        hook_host=agy
    fi
    if ! command -v jq >/dev/null 2>&1; then
        # The project is found without jq: the input's cwd is unreadable, so the hook's own working directory stands in.
        local jproj=${CLAUDE_PROJECT_DIR:-${ANTIGRAVITY_PROJECT_DIR:-}} jtop
        [[ -d $jproj ]] || jproj=.
        jtop=$(git -C "$jproj" rev-parse --show-toplevel 2>/dev/null) || jtop=$jproj
        [[ -f $jtop/.devcontainer/scripts/role.sh ]] || return 0
        say_not_checking "jq is missing, so no edit or git write is judged"
        return 0
    fi
    local input payload_host tool cwd path proj ptop
    input=$(cat) || return 0
    # One jq run: host format (agy vs claude), the tool, the cwd and the command (Bash/run_command) or path (file tools), NUL-separated.
    { IFS= read -r -d '' payload_host; IFS= read -r -d '' tool; IFS= read -r -d '' cwd; IFS= read -r -d '' path; } < <(printf '%s' "$input" | jq -j '
        (if (type == "object") and (has("hookEventName") or has("toolCall")) then "agy" else "claude" end), "\u0000",
        (.tool_name // .toolCall.name // ""), "\u0000",
        (.cwd // .workspacePaths[0] // ""), "\u0000",
        (if .tool_name == "NotebookEdit" then .tool_input.notebook_path
         elif has("toolCall") then
             (.toolCall.args.CommandLine // .toolCall.args.command // .toolCall.args.Path // .toolCall.args.TargetFile // .toolCall.args.file_path // .toolCall.args.path // .toolCall.args.notebook_path)
         else (.tool_input.command // .tool_input.file_path) end // ""), "\u0000"' 2>/dev/null)
    [[ -z $payload_host ]] || hook_host=$payload_host
    case $tool in
        Bash | run_command)
            [[ -n $path ]] || return 0
            case $path in *git*) ;; *) return 0 ;; esac ;;
        Edit | Write | NotebookEdit | edit_file | write_file | replace_file_content | write_to_file | notebook_edit)
            [[ -n $path ]] || return 0 ;;
        *) return 0 ;;
    esac
    proj=${CLAUDE_PROJECT_DIR:-${ANTIGRAVITY_PROJECT_DIR:-}}
    [[ -d $proj ]] || proj=${cwd:-.}
    # A project without the role check judges nothing.
    ptop=$(git -C "$proj" rev-parse --show-toplevel 2>/dev/null) || return 0
    [[ -f $ptop/.devcontainer/scripts/role.sh ]] || return 0
    if [[ $tool == Bash || $tool == run_command ]]; then
        bash_guard "${cwd:-.}" "$path" "$proj"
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
    [[ -n $root ]] || return 0
    # Known limit: a symlink inside .codeo/ pointing at a project file is exempt. A ".." in the tail
    # that does not exist yet could climb out of .codeo/, so it is never exempt.
    [[ "/$rest/" != */../* && "${real%/}$rest" == "$root"/.codeo/* ]] && return 0
    in_project_p "$root" "$proj" || return 0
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
