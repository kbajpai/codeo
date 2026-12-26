#!/usr/bin/env bash
# Exercises hooks/home-guard.sh by feeding it the PreToolUse JSON a session would, against scratch
# clones that hold the real role.sh. Every case judges a host: the container markers point at missing
# files and CLAUDE_CODE_REMOTE / CODEO_HOME_EDITS are unset unless a case sets them.
#
#   home-guard.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
hook="$plugin_root/hooks/home-guard.sh"

scratch_root=$(mktemp -d)
trap 'rm -rf "$scratch_root"' EXIT
export HOME="$scratch_root/home"
mkdir -p "$HOME"
unset PLUGIN_ROOT ANTIGRAVITY_CONVERSATION_ID

failures=0
case_desc=
assert_eq() {
    if [[ $2 != "$3" ]]; then
        echo "FAIL: $case_desc — $1: want [$2] got [$3]"
        failures=$((failures + 1))
    fi
}
assert_contains() {
    if [[ $3 != *"$2"* ]]; then
        echo "FAIL: $case_desc — $1: want substring [$2] in [$3]"
        failures=$((failures + 1))
    fi
}

# clone <name> <folder> <branch> [lock]: a scratch clone <scratch>/<name>/<folder> holding the real
# role.sh; prints its path.
clone() {
    local dir="$scratch_root/$1/$2" script
    mkdir -p "$dir/.devcontainer/scripts" "$dir/.codeo" "$dir/src"
    git init -q "$dir"
    git -C "$dir" symbolic-ref HEAD "refs/heads/$3"
    for script in container-name.sh role.sh; do
        cp "$plugin_root/.devcontainer/scripts/$script" "$dir/.devcontainer/scripts/$script"
    done
    printf '%s\n' '{"codename":"codeo","baseBranch":"main"}' >"$dir/.codeo/config.json"
    if [[ -n ${4:-} ]]; then printf 'issue: %s\n' "$4" >"$dir/.codeo/active"; fi
    echo a >"$dir/src/a.txt"
    git -C "$dir" add -A
    git -C "$dir" -c user.name=t -c user.email=t@t commit -q -m init
    printf '%s\n' "$dir"
}

# hook <json>: prints the hook's stdout, from the scratch root, on a host.
hook() {
    local json=$1
    shift
    (cd "$scratch_root" && env -u CLAUDE_CODE_REMOTE -u CODEO_HOME_EDITS -u CLAUDE_PROJECT_DIR \
        CODEO_DOCKERENV="$scratch_root/no-dockerenv" CODEO_CONTAINERENV="$scratch_root/no-containerenv" \
        "$@" bash "$hook") <<<"$json" 2>/dev/null
}
file_json() {
    local key=file_path
    [[ $1 == NotebookEdit ]] && key=notebook_path
    jq -nc --arg t "$1" --arg c "$2" --arg p "$3" --arg k "$key" '{cwd: $c, tool_name: $t, tool_input: {($k): $p}}'
}
bash_json() { jq -nc --arg c "$1" --arg m "$2" '{cwd: $c, tool_name: "Bash", tool_input: {command: $m}}'; }
decision() { if [[ -z $1 ]]; then echo allow; else jq -r ".hookSpecificOutput.permissionDecision // \"allow\"" <<<"$1"; fi; }

tools=(Edit Write NotebookEdit)

case_desc=file_tools_refused_in_guarded_roles
for spec in "home:codeo-home:main:home" "stale:codeo-home:other:stale:?" "stray:elsewhere:main:stray"; do
    IFS=: read -r name folder branch role <<<"$spec"
    c=$(clone "$name" "$folder" "$branch")
    for t in "${tools[@]}"; do
        out=$(hook "$(file_json "$t" "$c" "$c/src/a.txt")")
        assert_eq "$name $t" deny "$(decision "$out")"
        reason=$(jq -r '.hookSpecificOutput.permissionDecisionReason // empty' <<<"$out")
        assert_contains "$name role" "role is $role," "$reason"
        assert_contains "$name issue skill" "/codeo:issue" "$reason"
        assert_contains "$name codeo issue" "codeo issue <N>" "$reason"
        assert_contains "$name override" "CODEO_HOME_EDITS=allow" "$reason"
        [[ $reason != *$'\n'* ]] || assert_eq "$name one line" "no newline" "newline"
    done
done

case_desc=file_tools_allowed_elsewhere
iss=$(clone issue codeo-192 feat/192-x 192)
home=$(clone allowhome codeo-home main)
mkdir -p "$home/.codeo/intake/new-x" "$scratch_root/plain" "$scratch_root/norepo"
plain="$scratch_root/plain"
git init -q "$plain"
for t in "${tools[@]}"; do
    out=$(hook "$(file_json "$t" "$iss" "$iss/src/a.txt")")
    assert_eq "issue clone $t" allow "$(decision "$out")"
    out=$(hook "$(file_json "$t" "$home" "$home/src/a.txt")" CLAUDE_CODE_REMOTE=true)
    assert_eq "remote $t" allow "$(decision "$out")"
    out=$(hook "$(file_json "$t" "$home" "$home/.codeo/intake/new-x/issue.md")")
    assert_eq ".codeo path $t" allow "$(decision "$out")"
    out=$(hook "$(file_json "$t" "$home" "$scratch_root/norepo/x.txt")")
    assert_eq "path outside a repo $t" allow "$(decision "$out")"
    out=$(hook "$(file_json "$t" "$scratch_root/norepo" "$scratch_root/norepo/x.txt")")
    assert_eq "cwd outside a repo $t" allow "$(decision "$out")"
    out=$(hook "$(file_json "$t" "$plain" "$plain/x.txt")")
    assert_eq "no role.sh $t" allow "$(decision "$out")"
done
out=$(hook "$(jq -nc --arg c "$home" '{cwd: $c, tool_name: "Read", tool_input: {file_path: "x"}}')")
assert_eq "other tool" allow "$(decision "$out")"

case_desc=file_tools_resolve_the_path
h=$(clone resolve codeo-home main)
out=$(hook "$(file_json Write "$h" "$h/src/new/deep/f.txt")")
assert_eq "new file in missing dirs" deny "$(decision "$out")"
out=$(hook "$(file_json Edit "$h" "src/a.txt")")
assert_eq "relative path" deny "$(decision "$out")"
ln -s "$h" "$scratch_root/link"
out=$(hook "$(file_json Edit "$scratch_root/norepo" "$scratch_root/link/src/a.txt")" CLAUDE_PROJECT_DIR="$h")
assert_eq "symlink" deny "$(decision "$out")"
out=$(hook "$(file_json Edit "$h" "$iss/src/a.txt")")
assert_eq "issue file with home cwd" allow "$(decision "$out")"
out=$(hook "$(file_json Write "$h" "$h/.codeo/nope/../../src/x.txt")")
assert_eq ".codeo dot-dot escape" deny "$(decision "$out")"
out=$(hook "$(file_json Write "$h" "$h/.codeo/new/dir/f.md")")
assert_eq ".codeo non-exempt subdir denied" deny "$(decision "$out")"
out=$(hook "$(file_json Write "$h" "$h/.codeo/intake/new/dir/f.md")")
assert_eq ".codeo/intake new nested file allowed" allow "$(decision "$out")"
out=$(hook "$(file_json Write "$h" "$h/.codeo/42/init.md")")
assert_eq ".codeo/<digits> new file allowed" allow "$(decision "$out")"
out=$(hook "$(file_json Write "$h" "$h/.codeo-x/f.txt")")
assert_eq ".codeo-x sibling" deny "$(decision "$out")"

case_desc=override_and_fail_open
h=$(clone override codeo-home main)
j=$(file_json Edit "$h" "$h/src/a.txt")
out=$(hook "$j" CODEO_HOME_EDITS=allow)
assert_eq "override" allow "$(decision "$out")"
for v in 1 yes deny ""; do
    out=$(hook "$j" CODEO_HOME_EDITS="$v")
    assert_eq "override [$v]" deny "$(decision "$out")"
done
printf '#!/usr/bin/env bash\nexit 3\n' >"$h/.devcontainer/scripts/role.sh"
out=$(hook "$j")
assert_eq "failing role.sh decision" allow "$(decision "$out")"
assert_contains "failing role.sh says so" "not checking" "$out"
rc=0
printf '%s' "$j" | env CODEO_DOCKERENV=x bash "$hook" >/dev/null 2>&1 || rc=$?
assert_eq "failing role.sh status" 0 "$rc"
rc=0
out=$(printf 'not json' | bash "$hook" 2>/dev/null) || rc=$?
assert_eq "bad json output" "" "$out"
assert_eq "bad json status" 0 "$rc"

# bcheck <want> <cwd> <command> [env…]: the decision for a Bash call.
bcheck() {
    local want=$1 cwd=$2 cmd=$3 out
    shift 3
    out=$(hook "$(bash_json "$cwd" "$cmd")" "$@")
    assert_eq "[$cmd]" "$want" "$(decision "$out")"
}
# bhome <name> [staged]: a home clone with src/a.txt modified, and src/b.txt or .codeo/192/init.md staged.
bhome() {
    local d
    d=$(clone "$1" codeo-home main)
    echo m >>"$d/src/a.txt"
    mkdir -p "$d/.codeo/192"
    case ${2:-} in
        src) echo b >"$d/src/b.txt"; git -C "$d" add src/b.txt ;;
        codeo) echo i >"$d/.codeo/192/init.md"; git -C "$d" add .codeo/192/init.md ;;
    esac
    printf '%s\n' "$d"
}

case_desc=bash_git_writes_refused_in_home
h=$(bhome bw1 src)
for cmd in "git commit -m x" "git push" "git push origin main" "git checkout -b feat/x" "git switch -c feat/x" \
    "git add src/a.txt" "git add -A" "git add ." "git stash" "git reset --hard" "git commit --amend -m x" \
    "git commit -m x -- src/a.txt" "git -C $h commit -m x" "cd $h && git push" "echo hi && git push" \
    "ls | git push" "CODEO_HOME_EDITS=allow git push" "git tag v1" "git merge x" "git rebase main" \
    "git stage src/a.txt" "git update-index --add src/a.txt" "git update-ref refs/heads/x HEAD" "git notes add -m x" \
    "git sparse-checkout set src"; do
    bcheck deny "$h" "$cmd"
done
# What the page promises stays allowed.
for cmd in "git status" "git log" "git diff" "git checkout main"; do
    bcheck allow "$h" "$cmd"
done
h=$(bhome bw2)
bcheck deny "$h" "git commit -a -m x"
bcheck deny "$h" "git commit -am x"

case_desc=bash_allowed_in_home
h=$(bhome ba1 codeo)
mkdir -p "$scratch_root/wt"
for cmd in "git status" "git log --oneline" "git diff" "git fetch origin" "git pull --ff-only" \
    "git worktree add $scratch_root/wt/w1 -b b origin/main" "git worktree remove $scratch_root/wt/w1" \
    "git branch -D b" "git checkout main" "git switch main" "git add .codeo/192/init.md" \
    "git add ./.codeo/192/init.md .codeo/intake/draft.md" "git commit -m x" "bash scripts/claim.sh 1 b w" \
    'echo "git push"' "git status && echo done" 'git commit -m "a; git push"'; do
    bcheck allow "$h" "$cmd"
done

case_desc=bash_judged_by_the_checkout_it_addresses
h=$(bhome bj1 src)
i=$(clone bj2 codeo-192 feat/192-x 192)
bcheck allow "$h" "git -C $i commit -m x"
bcheck allow "$h" "cd $i && git push"
bcheck allow "$i" "git -C $h commit -m x"
bcheck allow "$i" "cd $h && git push"
bcheck allow "$i" "cd $i && git -C $h push"
mkdir -p "$h/.codeo/192"
git -C "$h" -c user.name=t -c user.email=t@t commit -q -m s
git -C "$h" worktree add -q "$scratch_root/bj-wt" -b scratch
mkdir -p "$scratch_root/bj-wt/.codeo/192"
echo i >"$scratch_root/bj-wt/.codeo/192/n.md"
git -C "$scratch_root/bj-wt" add .codeo/192/n.md
bcheck allow "$h" "git -C $scratch_root/bj-wt commit -m x"
echo c >"$scratch_root/bj-wt/src/c.txt"
git -C "$scratch_root/bj-wt" add src/c.txt
bcheck deny "$h" "git -C $scratch_root/bj-wt commit -m x"
bcheck deny "$h" "cd $scratch_root/bj-wt && git commit -m x"
bcheck deny "$scratch_root" "git -C bj-wt commit -m x" CLAUDE_PROJECT_DIR="$h"

case_desc=bash_unguarded_roles
h=$(bhome bu1 src)
for cmd in "git commit -m x" "git add -A" "git checkout -b x" "git stash"; do
    bcheck allow "$i" "$cmd"
    bcheck allow "$h" "$cmd" CLAUDE_CODE_REMOTE=true
    bcheck allow "$scratch_root/norepo" "$cmd"
    bcheck allow "$h" "$cmd" CODEO_HOME_EDITS=allow
done
# git push in issue checkout (off base) or outside a repo is allowed; on base branch it is blocked by the merge guard unless CODEO_ALLOW_AGENT_MERGE=allow.
bcheck allow "$i" "git push"
bcheck allow "$scratch_root/norepo" "git push"
bcheck deny "$h" "git push" CLAUDE_CODE_REMOTE=true
bcheck deny "$h" "git push" CODEO_HOME_EDITS=allow
bcheck allow "$h" "git push" CODEO_HOME_EDITS=allow CODEO_ALLOW_AGENT_MERGE=allow

case_desc=bash_fix_round_1
h=$(bhome fx1)
i=$(clone fx2 codeo-192 feat/192-x 192)
for cmd in "git commit src/a.txt -m x" "git commit -i src/a.txt -m x" "git commit --include src/a.txt -m x" \
    "git checkout -qb x" "git switch -qc x" "git commit -m x src/a.txt" "git commit -m x -- .codeo/x"; do
    bcheck deny "$h" "$cmd"
done
bcheck allow "$i" "git -C \"$h\" push"
bcheck deny "$h" "git -C \"$h\" push"
bcheck allow "$h" "cd \"$i\" && git push"
bcheck allow "$i" "cd \"$h\" && git push"
bcheck deny "$h" "cd \"$h\" && git push"
bcheck deny "$h" "git commit -m \"a; git push\" src/a.txt"
h=$(bhome fx3 codeo)
bcheck allow "$h" "git commit -m x"
bcheck allow "$h" 'git commit -m "a; git push"'
bcheck allow "$h" "git commit .codeo/192/init.md -m x"

case_desc=bash_without_gnu_sed
shim="$scratch_root/shim"
mkdir -p "$shim"
real_sed=$(command -v sed)
printf '#!/bin/sh\nfor a in "$@"; do [ "$a" = -z ] && exit 2; done\nexec %s "$@"\n' "$real_sed" >"$shim/sed"
chmod +x "$shim/sed"
h=$(bhome gs1 src)
i=$(clone gs2 codeo-192 feat/192-x 192)
bcheck deny "$h" "git push" PATH="$shim:$PATH"
bcheck deny "$h" "git commit -m x" PATH="$shim:$PATH"
bcheck allow "$h" "git -C $i commit -m x" PATH="$shim:$PATH"
bcheck allow "$h" "git -C \"$i\" push" PATH="$shim:$PATH"
bcheck deny "$h" "cd \"$h\" && git push" PATH="$shim:$PATH"

case_desc=bash_codeo_commands_in_home
h=$(bhome cc1 codeo)
bcheck allow "$h" "git commit -m x 2>&1"
bcheck allow "$h" "git add .codeo/192/init.md 2>/dev/null"
bcheck allow "$h" "git add $h/.codeo/192/init.md"
bcheck allow "$h" "git add .codeo/192"
bcheck allow "$h" "git add .codeo/intake"
bcheck deny "$h" "git add .codeo"
bcheck deny "$h" "git add .codeo/"
bcheck deny "$h" "git add .codeo/.gitignore"
bcheck allow "$h" "git add ./.codeo/192/init.md &>/dev/null"
bcheck allow "$h" "cd $h/.codeo && git add 192/init.md"
bcheck allow "$h" "git add .codeo/192/init.md >/dev/null 2>&1"
bcheck deny "$h" "git add src/a.txt 2>&1"
git -C "$h" -c user.name=t -c user.email=t@t commit -q -m s
git -C "$h" worktree add -q "$scratch_root/cc-wt" -b scratch2
mkdir -p "$scratch_root/cc-wt/.codeo/9"
echo i >"$scratch_root/cc-wt/.codeo/9/init.md"
git -C "$scratch_root/cc-wt" add .codeo/9/init.md
bcheck allow "$h" "git -C $scratch_root/cc-wt commit -m \"docs(codeo): init dossier for #9\" 2>&1 | tail -2"
h=$(bhome cc2 src)
bcheck deny "$h" "git commit -m x 2>&1"
bcheck deny "$h" "git add $h/src/a.txt 2>&1"
bcheck deny "$h" "git add .codeo-x/f 2>&1"
bcheck deny "$h" "git add .codeo/../src/a.txt"
bcheck deny "$h" "git add $h/.codeo/../src/a.txt"
bcheck deny "$h" "git add $h/.codeo-x/f"
bcheck deny "$h" "git add $scratch_root/other/.codeo/f"
bcheck deny "$h" "git push 2>&1"
bcheck deny "$h" "git push 2>&1 | tail -1"
bcheck deny "$h" "cd $h/.codeo && git add ../src/a.txt"

case_desc=role_sh_only_in_the_project
proj=$(clone rp1 codeo-home main)
other=$(clone rp2 codeo-home main)
marker="$scratch_root/rp-marker"
printf '#!/usr/bin/env bash\ntouch "%s"\necho home\n' "$marker" >"$other/.devcontainer/scripts/role.sh"
chmod +x "$other/.devcontainer/scripts/role.sh"
made() { if [[ -e $marker ]]; then rm -f "$marker"; echo yes; else echo no; fi; }
out=$(hook "$(file_json Edit "$proj" "$other/src/a.txt")")
assert_eq "edit in an unrelated repo" allow "$(decision "$out")"
assert_eq "edit ran no foreign role.sh" no "$(made)"
bcheck allow "$proj" "git -C $other commit -m x"
assert_eq "git -C ran no foreign role.sh" no "$(made)"
bcheck allow "$proj" "cd $other && git push"
assert_eq "cd ran no foreign role.sh" no "$(made)"
out=$(hook "$(file_json Edit "$other" "$other/src/a.txt")")
assert_eq "control: the project's own role.sh runs" deny "$(decision "$out")"
assert_eq "control: marker made" yes "$(made)"
git -C "$proj" worktree add -q "$scratch_root/rp-wt" -b rp-scratch
out=$(hook "$(file_json Edit "$proj" "$scratch_root/rp-wt/src/a.txt")")
assert_eq "worktree of the project is judged" deny "$(decision "$out")"
bcheck deny "$proj" "git -C $scratch_root/rp-wt push"
out=$(hook "$(file_json Edit "$other" "$proj/src/a.txt")" CLAUDE_PROJECT_DIR="$proj")
assert_eq "CLAUDE_PROJECT_DIR wins over cwd (project)" deny "$(decision "$out")"
out=$(hook "$(file_json Edit "$proj" "$proj/src/a.txt")" CLAUDE_PROJECT_DIR="$other")
assert_eq "CLAUDE_PROJECT_DIR wins over cwd (other)" allow "$(decision "$out")"
out=$(hook "$(file_json Edit "$proj" "$proj/src/a.txt")" CLAUDE_PROJECT_DIR="$scratch_root/norepo")
assert_eq "CLAUDE_PROJECT_DIR outside a repo judges nothing" allow "$(decision "$out")"
out=$(hook "$(file_json Edit "$proj" "$proj/src/a.txt")" CLAUDE_PROJECT_DIR="$scratch_root/missing-dir")
assert_eq "CLAUDE_PROJECT_DIR not a directory falls back to cwd" deny "$(decision "$out")"
out=$(hook "$(file_json Edit "$scratch_root/norepo" "$proj/src/a.txt")")
assert_eq "cwd outside a repo judges nothing" allow "$(decision "$out")"

case_desc=bash_long_commands
h=$(bhome lc1 src)
line="echo \"line of text 'quoted' here\" 'and more'"$'\n'
filler=
while [[ ${#filler} -lt 30000 ]]; do filler+=$line; done
# An earlier run failed once under load and the failing assertion was not captured. The most
# probable cause (not reproduced): a whole-second `date +%s` and a 3 s bound against a command
# that took up to 2 s under CPU contention. The check only has to catch a quadratic blow-up
# (minutes), so the bound is 15 s, overridable through CODEO_HOME_GUARD_BOUND.
timed() {
    local want=$1 cmd=$2 t0 t1 bound=${CODEO_HOME_GUARD_BOUND:-15}
    t0=$(date +%s)
    bcheck "$want" "$h" "$cmd" LC_ALL=C.UTF-8
    t1=$(date +%s)
    if [[ $((t1 - t0)) -gt $bound ]]; then
        echo "diagnostics: elapsed $((t1 - t0)) s, command length ${#cmd} bytes"
        assert_eq "a 30 KB command is judged in $bound s" "<= $bound" "$((t1 - t0))"
    fi
}
timed allow "$filler"
timed allow "${filler}git push"
short=
while [[ ${#short} -lt 10000 ]]; do short+="echo hello world; "; done
bcheck deny "$h" "${short}git push" LC_ALL=C.UTF-8
bcheck deny "$h" "git push" LC_ALL=C.UTF-8
bcheck allow "$h" "${filler:0:17000}; git push" LC_ALL=C.UTF-8
timed deny "${filler:0:16000}; git push"

case_desc=bash_commit_abbreviated_options
h=$(bhome ab1 codeo)
for cmd in "git commit --am -m x" "git commit --amen -m x" "git commit --ame -m x" "git commit --amend -m x" "git commit --inc .codeo/192/init.md -m x" \
    "git commit --incl .codeo/192/init.md -m x" "git commit --include .codeo/192/init.md -m x" "git commit --onl .codeo/192/init.md -m x" \
    "git commit --only .codeo/192/init.md -m x"; do
    bcheck deny "$h" "$cmd"
done
bcheck allow "$h" "git commit --all-x -m x"
bcheck allow "$h" "git commit --message x"
bcheck allow "$h" "git commit --no-verify -m x"

case_desc=bash_quoted_targets_with_a_space
h=$(bhome "sp ace" src)
i=$(clone "sp ace-i" codeo-192 feat/192-x 192)
bcheck deny "$i" "git -C \"$h\" commit -m x" CLAUDE_PROJECT_DIR="$h"
bcheck deny "$i" "cd \"$h\" && git commit -m x" CLAUDE_PROJECT_DIR="$h"
bcheck allow "$h" "git -C \"$i\" commit -m x"
bcheck allow "$h" "cd \"$i\" && git commit -m x"

case_desc=bash_commit_rename_into_codeo
h=$(bhome rn1)
git -C "$h" mv src/a.txt .codeo/a.txt
bcheck deny "$h" "git commit -m x"
h=$(bhome rn2)
git -C "$h" mv .codeo/config.json .codeo/c2.json
bcheck deny "$h" "git commit -m x"
h=$(bhome rn3)
mkdir -p "$h/.codeo/intake/a" "$h/.codeo/12"
echo draft >"$h/.codeo/intake/a/issue.md"
git -C "$h" add .codeo/intake/a/issue.md
git -C "$h" -c user.name=t -c user.email=t@t commit -q -m intake
git -C "$h" mv .codeo/intake/a/issue.md .codeo/12/issue.md
bcheck allow "$h" "git commit -m x"

case_desc=bash_unresolvable_targets_target_cwd
# An unresolvable `cd` or `-C` target leaves the directory where it was, so the command is still
# judged in the current directory (never silently skipped).
h=$(bhome ur2 src)
bcheck deny "$h" 'git push'
bcheck deny "$h" 'git -C . push'
bcheck deny "$h" 'git -C "$HV" push'
bcheck deny "$h" 'git -C ~/x push'
bcheck deny "$h" 'git -C $VAR/x push'
bcheck deny "$h" 'git -C nonexistent-dir push'
bcheck deny "$h" 'cd ~/x && git commit -m x'
bcheck deny "$h" 'cd $VAR/x && git commit -m x'
bcheck deny "$h" 'cd nonexistent-dir && git commit -m x'
i=$(clone ur1 codeo-192 feat/192-x 192)
bcheck allow "$i" 'cd ~/x && git commit -m x'
bcheck allow "$i" 'git -C nonexistent-dir commit -m x'
bcheck allow "$h" "cd '$i' && git push"
bcheck deny "$h" "cd -- '$i' && git push"
bcheck deny "$h" "cd -P '$i' && git push"

case_desc=role_sh_need_not_be_executable
h=$(clone nx1 codeo-home main)
chmod 644 "$h/.devcontainer/scripts/role.sh"
out=$(hook "$(file_json Write "$h" "$h/src/a.txt")")
assert_eq "mode 644 role.sh still denies a Write" deny "$(decision "$out")"
bcheck deny "$h" "git push"

case_desc=bash_cwd_through_a_symlink
h=$(bhome sl1 codeo)
ln -s "$h" "$scratch_root/sl-link"
bcheck allow "$scratch_root/sl-link" "git add .codeo/192/init.md"
bcheck deny "$scratch_root/sl-link" "git add src/a.txt"
bcheck allow "$scratch_root/sl-link" "git commit -m x"

case_desc=hooks_json_registers_the_guard
hj="$plugin_root/hooks/hooks.json"
reg=$(jq -r '[.hooks.PreToolUse[] | select(.matcher == "Edit|Write|NotebookEdit|Bash") | .hooks | select(length == 1) | .[0].command] | join("|")' "$hj")
assert_eq "guard entry command" 'bash "${CLAUDE_PLUGIN_ROOT}/hooks/home-guard.sh"' "$reg"
assert_eq "Agent|Task entry kept" 1 "$(jq '[.hooks.PreToolUse[] | select(.matcher == "Agent|Task")] | length' "$hj")"
h=$(clone hj1 codeo-home main)
out=$(file_json Edit "$h" "$h/src/a.txt" | (cd "$scratch_root" && env -u CLAUDE_CODE_REMOTE -u CODEO_HOME_EDITS \
    CODEO_DOCKERENV="$scratch_root/no-dockerenv" CODEO_CONTAINERENV="$scratch_root/no-containerenv" \
    CLAUDE_PLUGIN_ROOT="$plugin_root" bash -c "$reg") 2>/dev/null) || true
assert_eq "registered command denies a home edit" deny "$(decision "$out")"

case_desc=home_guard_says_it_is_not_checking_without_jq
h=$(clone nj1 codeo-home main)
nojq="$scratch_root/nojq-bin"
mkdir -p "$nojq"
for d in /usr/bin /bin /usr/local/bin; do
    for x in "$d"/*; do
        if [[ -x $x && ${x##*/} != jq && ! -e $nojq/${x##*/} ]]; then ln -s "$x" "$nojq/${x##*/}"; fi
    done
done
j=$(file_json Edit "$h" "$h/src/a.txt")
rc=0
out=$( (cd "$scratch_root" && env -u CLAUDE_CODE_REMOTE -u CODEO_HOME_EDITS \
    CLAUDE_PROJECT_DIR="$h" PATH="$nojq" CODEO_DOCKERENV="$scratch_root/no-dockerenv" CODEO_CONTAINERENV="$scratch_root/no-containerenv" \
    "$BASH" "$hook") <<<"$j" 2>/dev/null) || rc=$?
assert_eq "no jq status" 0 "$rc"
assert_eq "no jq message is valid json" "codeo: home-guard: not checking" "$(jq -r '.systemMessage | .[0:31]' <<<"$out")"
assert_contains "no jq reason" "jq" "$out"
j=$(file_json Edit "$h" "$h/src/a.txt")
rc=0
out=$( (cd "$scratch_root" && env -u CLAUDE_CODE_REMOTE -u CLAUDE_PROJECT_DIR PATH="$nojq" CODEO_HOME_EDITS=allow "$BASH" "$hook") <<<"$j" 2>/dev/null) || rc=$?
assert_eq "override without jq: status" 0 "$rc"
assert_eq "override stays silent without jq" "" "$out"

case_desc=home_guard_is_silent_without_jq_in_a_non_codeo_project
h2="$scratch_root/nj2-plain"
mkdir -p "$h2/src"
git init -q "$h2"
echo a >"$h2/src/a.txt"
j=$(file_json Edit "$h2" "$h2/src/a.txt")
rc=0
out=$( (cd "$scratch_root" && env -u CLAUDE_CODE_REMOTE -u CODEO_HOME_EDITS \
    CLAUDE_PROJECT_DIR="$h2" PATH="$nojq" "$BASH" "$hook") <<<"$j" 2>/dev/null) || rc=$?
assert_eq "no jq, non-codeo: status" 0 "$rc"
assert_eq "no jq, non-codeo: silent" "" "$out"
# A --env none project (no role.sh, has .codeo/config.json) still warns when jq is missing.
h2c=$(clone nj2c codeo-home main)
rm "$h2c/.devcontainer/scripts/role.sh"
j=$(file_json Edit "$h2c" "$h2c/src/a.txt")
out=$( (cd "$scratch_root" && env -u CLAUDE_CODE_REMOTE -u CODEO_HOME_EDITS \
    CLAUDE_PROJECT_DIR="$h2c" PATH="$nojq" "$BASH" "$hook") <<<"$j" 2>/dev/null) || rc=$?
assert_contains "no jq, --env none: notice" "jq is missing" "$out"

case_desc=home_guard_without_jq_judges_the_working_directory
h3=$(clone nj3 codeo-home main)
j=$(file_json Edit "$h3" "$h3/src/a.txt")
rc=0
out=$( (cd "$h3/src" && env -u CLAUDE_CODE_REMOTE -u CODEO_HOME_EDITS -u CLAUDE_PROJECT_DIR \
    PATH="$nojq" "$BASH" "$hook") <<<"$j" 2>/dev/null) || rc=$?
assert_eq "no jq, cwd project: status" 0 "$rc"
assert_contains "no jq, cwd project: notice" "jq is missing" "$out"

case_desc=home_guard_says_so_when_role_sh_errors
h=$(clone rs1 codeo-home main)
printf '#!/usr/bin/env bash\nexit 3\n' >"$h/.devcontainer/scripts/role.sh"
out=$(hook "$(file_json Edit "$h" "$h/src/a.txt")")
assert_eq "valid json" "codeo: home-guard: not checking" "$(jq -r '.systemMessage | .[0:31]' <<<"$out")"
assert_contains "reason" "role.sh" "$out"
out=$(hook "$(bash_json "$h" "git stash")")
assert_contains "bash: message" "not checking" "$out"

case_desc=home_guard_says_so_for_a_command_over_the_limit
h=$(bhome ol1 src)
long="git push"
while [[ ${#long} -lt 17000 ]]; do long+="; echo padding padding padding"; done
out=$(hook "$(bash_json "$h" "$long")")
assert_eq "valid json" "codeo: home-guard: not checking" "$(jq -r '.systemMessage | .[0:31]' <<<"$out")"
assert_contains "reason" "16384" "$out"

case_desc=home_guard_env_none_protects_base_branch_and_non_codeo_stays_silent
h=$(clone sl2 codeo-home main)
rm "$h/.devcontainer/scripts/role.sh"
out=$(hook "$(file_json Edit "$h" "$h/src/a.txt")")
assert_eq "--env none on baseBranch denies Edit" deny "$(decision "$out")"
assert_contains "--env none role names base:main" "role is base:main," "$out"
out=$(hook "$(bash_json "$h" "git commit -m x")")
assert_eq "--env none on baseBranch denies git commit" deny "$(decision "$out")"
out=$(hook "$(file_json Write "$h" "$h/.codeo/42/init.md")")
assert_eq "--env none on baseBranch allows .codeo/42/init.md" allow "$(decision "$out")"
out=$(hook "$(file_json Write "$h" "$h/.codeo/config.json")")
assert_eq "--env none on baseBranch denies .codeo/config.json" deny "$(decision "$out")"
# Switching to a feature branch in --env none allows project edits.
git -C "$h" checkout -q -b feat/42-work
out=$(hook "$(file_json Edit "$h" "$h/src/a.txt")")
assert_eq "--env none on feature branch allows Edit" allow "$(decision "$out")"
out=$(hook "$(bash_json "$h" "git commit -m x")")
assert_eq "--env none on feature branch allows git commit" allow "$(decision "$out")"
# Non-codeo repo (neither role.sh nor .codeo/config.json) stays completely silent.
nonc="$scratch_root/sl2-noncodeo"
mkdir -p "$nonc/src"
git init -q "$nonc"
echo a >"$nonc/src/a.txt"
out=$(hook "$(file_json Edit "$nonc" "$nonc/src/a.txt")")
assert_eq "non-codeo repo silent" "" "$out"
out=$(hook "$(bash_json "$nonc" "git push origin main")")
assert_eq "non-codeo repo bash silent" "" "$out"
mkdir -p "$scratch_root/norepo"
out=$(hook "$(file_json Edit "$scratch_root/norepo" "$scratch_root/norepo/x")")
assert_eq "outside a repo" "" "$out"
out=$(hook "$(file_json Edit "$h" "")")
assert_eq "empty path" "" "$out"

case_desc=home_guard_a_deny_wins_over_a_role_sh_error_in_a_compound_command
good=$(bhome ce2 src)
bad="$scratch_root/ce1-wt"
git -C "$good" worktree add -q "$bad" -b ce1-scratch
printf '#!/usr/bin/env bash\nexit 3\n' >"$bad/.devcontainer/scripts/role.sh"
out=$(hook "$(bash_json "$good" "git -C $bad push; git -C $good push")")
assert_eq "deny wins" deny "$(decision "$out")"
assert_eq "one json object" 1 "$(jq -s length <<<"$out")"
assert_eq "no notice beside the deny" null "$(jq -r '.systemMessage' <<<"$out")"
out=$(hook "$(bash_json "$good" "git -C $good status; git -C $bad push")")
assert_eq "only the erroring segment: notice" "codeo: home-guard: not checking" "$(jq -r '.systemMessage | .[0:31]' <<<"$out")"
assert_eq "notice is one object" 1 "$(jq -s length <<<"$out")"
rc=0
printf '%s' "$(bash_json "$good" "git -C $good status; git -C $bad push")" | env CODEO_DOCKERENV="$scratch_root/no-dockerenv" CODEO_CONTAINERENV="$scratch_root/no-containerenv" bash "$hook" >/dev/null 2>&1 || rc=$?
assert_eq "exit status" 0 "$rc"

# dwt <name>: a home clone plus a linked worktree of it on docs/refresh-20260101-000000, in a folder
# without the codename, not yet marked; sets $h and $wt.
dwt() {
    h=$(clone "$1" codeo-home main)
    wt="$scratch_root/$1-wt"
    git -C "$h" worktree add -q "$wt" -b docs/refresh-20260101-000000
}
mark() { : >"$(git -C "$1" rev-parse --absolute-git-dir)/codeo-docs"; }
# fcheck <want> <label> <cwd> <path>: the decision of every Claude file tool for that path.
fcheck() {
    local t out
    for t in "${tools[@]}"; do
        out=$(hook "$(file_json "$t" "$3" "$4")")
        assert_eq "$2 $t" "$1" "$(decision "$out")"
    done
}

case_desc=docs_worktree_allows_file_tools
dwt dw1
for t in "${tools[@]}"; do
    out=$(hook "$(file_json "$t" "$h" "$wt/src/a.txt")")
    assert_eq "unmarked $t" deny "$(decision "$out")"
    assert_contains "unmarked role $t" "role is stray," "$out"
done
mark "$wt"
fcheck allow "marked" "$h" "$wt/src/a.txt"
fcheck allow "marked, new file in missing dirs" "$h" "$wt/docs/new/deep.md"
fcheck allow "marked, relative path" "$wt" "src/a.txt"
agy_json() { jq -nc --arg c "$1" --arg p "$2" '{cwd: $c, workspacePaths: [$c], toolCall: {name: "write_to_file", args: {TargetFile: $p}}}'; }
out=$(hook "$(agy_json "$h" "$wt/src/a.txt")" ANTIGRAVITY_CONVERSATION_ID=c)
assert_eq "agy marked" allow "$(jq -r '.decision // "allow"' <<<"${out:-null}")"
out=$(hook "$(agy_json "$h" "$h/src/a.txt")" ANTIGRAVITY_CONVERSATION_ID=c)
assert_eq "agy control: home file" deny "$(jq -r '.decision // "allow"' <<<"${out:-null}")"

case_desc=docs_worktree_exemption_is_narrow
dwt dw2
mark "$wt"
git -C "$wt" checkout -q -b other
fcheck deny "other branch" "$h" "$wt/src/a.txt"
git -C "$wt" checkout -q -b docs/refreshed
fcheck deny "near-miss branch" "$h" "$wt/src/a.txt"
git -C "$wt" checkout -q --detach
fcheck deny "detached" "$h" "$wt/src/a.txt"
h=$(clone dw3 codeo-home docs/refresh-20260101-000000)
: >"$h/.git/codeo-docs"
fcheck deny "marker in the main clone" "$h" "$h/src/a.txt"
dwt dw4
: >"$h/.git/codeo-docs"
fcheck deny "marker in the common dir only" "$h" "$wt/src/a.txt"
dwt dw5
mark "$wt"
fcheck deny "the worktree's .git" "$h" "$wt/.git"
fcheck deny "the worktree's .git, other case" "$h" "$wt/.GIT"
fcheck deny "under a nested .git" "$h" "$wt/src/.git/config"
fcheck deny "dot-dot out of the worktree" "$h" "$wt/nope/../../dw5/codeo-home/src/a.txt"
ln -s "$h/src/a.txt" "$wt/src/link.txt"
fcheck deny "file symlink into the home checkout" "$h" "$wt/src/link.txt"
ln -s "$h/src/gone" "$wt/dangling"
fcheck deny "dangling symlink" "$h" "$wt/dangling/f.txt"
ln -s "$h/src" "$wt/dirlink"
fcheck deny "directory symlink into the home checkout" "$h" "$wt/dirlink/a.txt"
fcheck deny "home checkout beside a marked worktree" "$h" "$h/src/a.txt"
echo m >>"$wt/src/a.txt"
for cmd in "git -C $wt commit -am x" "git -C $wt push"; do
    out=$(hook "$(bash_json "$h" "$cmd")")
    assert_eq "[$cmd]" deny "$(decision "$out")"
done

case_desc=narrow_codeo_exemption_blocks_self_disarm_and_symlinks
h=$(clone nd1 codeo-home main)
mkdir -p "$h/.codeo/overlays" "$h/.codeo/intake/new-1" "$h/.codeo/42"
echo "overlay" >"$h/.codeo/overlays/init.md"
ln -s "$h/src/a.txt" "$h/.codeo/42/sym.txt"
ln -s "$h/src" "$h/.codeo/intake/dirsym"
ln -s "$h/src/missing" "$h/.codeo/42/dangling"
for p in "$h/.codeo/active" "$h/.codeo/config.json" "$h/.codeo/overlays/init.md" \
    "$h/.codeo/overlays/new.md" "$h/.codeo/42/sym.txt" "$h/.codeo/intake/dirsym/a.txt" \
    "$h/.codeo/42/dangling/x.txt" "$h/.codeo/42abc/x.md" "$h/.codeo/done/42/init.md" \
    "$h/.codeo/intake/sub/../../active"; do
    fcheck deny "denied [$p]" "$h" "$p"
done
for p in "$h/.codeo/intake/new-1/issue.md" "$h/.codeo/42/init.md" "$h/.codeo/42/sub/note.md"; do
    fcheck allow "allowed [$p]" "$h" "$p"
done
for cmd in "git add .codeo/active" "git add .codeo/config.json" "git add .codeo/overlays/init.md" \
    "git add .codeo/42abc/x.md" "git add .codeo"; do
    bcheck deny "$h" "$cmd"
done

case_desc=guarded_roles_include_mismatch_and_stale_n
mc=$(clone mc1 codeo-home main 999)
sc=$(clone sc1 codeo-67 main)
dk="$scratch_root/dk-marker"
: >"$dk"
out=$(hook "$(file_json Edit "$mc" "$mc/src/a.txt")" CODEO_DOCKERENV="$dk")
assert_eq "mismatch role Edit denied" deny "$(decision "$out")"
assert_contains "mismatch role named" "role is mismatch:999:codeo-home," "$out"
out=$(hook "$(file_json Edit "$sc" "$sc/src/a.txt")" CODEO_DOCKERENV="$dk")
assert_eq "stale:67 role Edit denied" deny "$(decision "$out")"
assert_contains "stale:67 role named" "role is stale:67," "$out"
bcheck deny "$mc" "git commit -m x" CODEO_DOCKERENV="$dk"
bcheck deny "$sc" "git commit -m x" CODEO_DOCKERENV="$dk"

case_desc=bash_git_global_flags_and_commit_al
h=$(bhome gf1 src)
for cmd in \
    "git --git-dir $h/.git push" \
    "git --git-dir=$h/.git push" \
    "git --git-dir \"$h/.git\" push" \
    "git --work-tree $h commit -m x" \
    "git --work-tree=$h commit -m x" \
    "git --git-dir $h/.git --work-tree $h commit -m x" \
    "git --namespace foo push" \
    "git --super-prefix bar/ push" \
    "git --config-env foo=BAR push"; do
    bcheck deny "$h" "$cmd"
done
# --al must catch unstaged tracked changes even when only an exempt .codeo/ file is staged.
h_al=$(bhome gf2 codeo)
bcheck allow "$h_al" "git commit -m x"
bcheck deny "$h_al" "git commit --al -m x"
# Also catches --git-dir / --work-tree targeting home from another directory when CLAUDE_PROJECT_DIR=$h.
bcheck deny "$scratch_root/norepo" "git --git-dir $h/.git push" CLAUDE_PROJECT_DIR="$h"
bcheck deny "$scratch_root/norepo" "git --work-tree $h commit -m x" CLAUDE_PROJECT_DIR="$h"

case_desc=agy_multi_replace_cwd_and_multi_root_workspace
h=$(clone agy1 codeo-home main)
other=$(clone agy2 other-repo main)
rm -rf "$other/.devcontainer" "$other/.codeo"
agy_dec() { jq -r '.decision // "allow"' <<<"${1:-null}"; }
# multi_replace_file_content with TargetFile and AbsolutePath
out=$(hook "$(jq -nc --arg c "$h" --arg p "$h/src/a.txt" \
    '{hookEventName:"PreToolUse",cwd:$c,workspacePaths:[$c],toolCall:{name:"multi_replace_file_content",args:{TargetFile:$p}}}')" ANTIGRAVITY_CONVERSATION_ID=c)
assert_eq "multi_replace_file_content TargetFile denied" deny "$(agy_dec "$out")"
out=$(hook "$(jq -nc --arg c "$h" --arg p "$h/src/a.txt" \
    '{hookEventName:"PreToolUse",cwd:$c,workspacePaths:[$c],toolCall:{name:"multi_replace_file_content",args:{AbsolutePath:$p}}}')" ANTIGRAVITY_CONVERSATION_ID=c)
assert_eq "multi_replace_file_content AbsolutePath denied" deny "$(agy_dec "$out")"
# run_command with Cwd / cwd / WorkingDirectory pointing into guarded repo while top-level cwd is elsewhere
for key in Cwd cwd WorkingDirectory; do
    out=$(hook "$(jq -nc --arg o "$other" --arg h "$h" --arg k "$key" \
        '{hookEventName:"PreToolUse",cwd:$o,workspacePaths:[$o,$h],toolCall:{name:"run_command",args:{CommandLine:"git commit -m x",($k):$h}}}')" ANTIGRAVITY_CONVERSATION_ID=c)
    assert_eq "run_command $key multi-root denied" deny "$(agy_dec "$out")"
done
# Multi-root workspacePaths: second entry is guarded home checkout, first is non-codeo
out=$(hook "$(jq -nc --arg o "$other" --arg h "$h" --arg p "$h/src/a.txt" \
    '{hookEventName:"PreToolUse",cwd:$o,workspacePaths:[$o,$h],toolCall:{name:"edit_file",args:{Path:$p}}}')" ANTIGRAVITY_CONVERSATION_ID=c)
assert_eq "multi-root second workspace edit denied" deny "$(agy_dec "$out")"
out=$(hook "$(jq -nc --arg o "$other" --arg h "$h" --arg p "$other/src/a.txt" \
    '{hookEventName:"PreToolUse",cwd:$o,workspacePaths:[$o,$h],toolCall:{name:"edit_file",args:{Path:$p}}}')" ANTIGRAVITY_CONVERSATION_ID=c)
assert_eq "multi-root non-codeo workspace edit allowed" allow "$(agy_dec "$out")"

case_desc=agent_merge_prevention_guard
iss=$(clone mp1 codeo-192 feat/192-x 192)
for cmd in \
    "gh pr merge 42" \
    "gh pr merge --squash --delete-branch 42" \
    "gh -R acme/repo pr merge 42" \
    "gh pr review 42 --approve" \
    "gh pr review 42 -a" \
    "gh pr review --approve -b 'lgtm'" \
    "gh api repos/acme/repo/pulls/42/merge -X PUT" \
    "gh api 'repos/acme/repo/pulls/42/merge' --method PUT" \
    'gh api "/repos/acme/repo/pulls/42/merge" -X PUT' \
    "codeo gate queue 42" \
    "codeo --project codeo gate queue 42" \
    "bash scripts/gate.sh queue 42" \
    'bash "/opt/codeo/scripts/gate.sh" queue 42' \
    "git push origin main" \
    "git push origin HEAD:main" \
    "git push origin HEAD:refs/heads/main" \
    "git push -f origin +main" \
    "git push origin :main" \
    "git push origin --delete main" \
    'git push origin "main"' \
    "git push --all" \
    "git push --mirror" \
    "echo ok && gh pr merge 42"; do
    bcheck deny "$iss" "$cmd"
    # CODEO_HOME_EDITS=allow must NOT bypass merge-prevention guard.
    bcheck deny "$iss" "$cmd" CODEO_HOME_EDITS=allow
    # Explicit human break-glass CODEO_ALLOW_AGENT_MERGE=allow lifts it.
    bcheck allow "$iss" "$cmd" CODEO_ALLOW_AGENT_MERGE=allow
done
# Safe commands remain allowed in issue checkout.
for cmd in \
    "git push" \
    "git push origin feat/192-x" \
    "git push -u origin HEAD" \
    "git push origin --tags" \
    "gh pr view 42" \
    "gh pr review 42 --comment -b 'looks good'" \
    "gh pr review 42 -r -b 'needs fix'" \
    "gh api repos/acme/repo/pulls/42" \
    "gh api repos/acme/repo/pulls/42/reviews" \
    "codeo gate status" \
    "codeo gate run 42 --no-merge" \
    'echo "gh pr merge 42"' \
    'git commit -m "block gh pr merge and codeo gate queue"'; do
    bcheck allow "$iss" "$cmd"
done
# Under agy, merge prevention returns agy JSON format.
out=$(hook "$(jq -nc --arg c "$iss" '{hookEventName:"PreToolUse",cwd:$c,workspacePaths:[$c],toolCall:{name:"run_command",args:{CommandLine:"gh pr merge 42"}}}')" ANTIGRAVITY_CONVERSATION_ID=c)
assert_eq "agy merge guard denies" deny "$(agy_dec "$out")"
assert_contains "agy merge guard mentions break-glass" "CODEO_ALLOW_AGENT_MERGE=allow" "$out"

if [[ $failures -gt 0 ]]; then
    echo "$failures assertion(s) failed" >&2
    exit 1
fi
echo "all cases passed"
