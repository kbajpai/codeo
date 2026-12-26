#!/usr/bin/env bash
# Checks that /codeo:close prints the host commands that remove its container: the overlay's
# host-workflow section carries the removal command, the role-guard section is still there, and
# the skill's generic host: container default says the commands run on the host, with no
# container-engine command in it.
#
#   close-removal.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$plugin_root"

fail() { echo "FAIL: $1" >&2; exit 1; }

rc=0
out=$(bash scripts/overlay.sh close host-workflow 2>/dev/null) || rc=$?
[[ "$rc" -eq 0 ]] || fail "overlay.sh close host-workflow exited $rc"
for needle in 'codeo rm <N>' 'codeo done <N>' '^codeo-([a-z0-9][a-z0-9-]{0,23}-)?<N>$' 'unknown' 'docker ps' \
    'not inside this container' 'git status' 'bash shell on the host (Linux, macOS, or WSL2 on Windows)' 'docker rm -f codeo-<owner>-<N>' 'docker volume rm codeo-<owner>-<N>' 'does not check for unpushed work' \
    'When the lock'"'"'s `host` is `container`' 'no checkout to remove' '/codeo:triage' '/codeo:cleanup' 'home checkout' 'the host clone named `codeo-home`' \
    'After a finished close' 'After a stash:' 'After an abandon:' \
    'its number is the lock'"'"'s `issue`' '/codeo:init #<N>' 'codeo help' \
    'When the lock has a `sandbox:` line' 'codeo-sandbox.sh issue <N> <branch>' \
    'bash .devcontainer/codeo-track.sh mark <N> branch <branch> deleted' 'track:' 'project root' 'step 14' \
    'in the closing message as `Tracking: not recorded — <the track: line>; add the row by hand`, then carry on' 'docker rmi codeo-dev:codeo-<owner>-<N>' 'on the host that created the container' 'bash codeo-sandbox.sh end <N>' 'does not end a sandbox'; do
    [[ "$out" == *"$needle"* ]] || fail "overlay output lacks: $needle"
done

for f in .codeo/overlays/close.md templates/containers/.codeo/overlays/close.md; do
    ! grep -qF 'whatever its exit status' "$f" || fail "$f still says whatever its exit status"
done

seg=${out#*'Add one sentence'}
[[ "${seg%%'docker rm -f'*}" == *'git status'* ]] || fail "the without-codeo sentence does not put git status before docker rm -f"
for needle in 'go on only when it shows nothing unpushed' 'from the folder that holds the script' 'else codeo-track.sh sits beside' 'CODEO_TRACK names it'; do
    [[ "$out" == *"$needle"* ]] || fail "overlay output lacks: $needle"
done

# Structural checks on the overlay text, in one function so a scratch copy can be fed to it.
check_overlay() {
    local text=$1 fin rest stash aband part name needle cmd='codeo done <N>'
    fin=${text#*'After a finished close'}
    fin=${fin%%'After a stash:'*}
    [[ "$fin" == *"$cmd"* && "$fin" != *'codeo rm <N>'* ]] \
        || { echo "check a: finished-close paragraph lacks the removal command"; return 1; }
    [[ "$fin" == *'docker rm -f codeo-<owner>-<N>'* ]] \
        || { echo "check a: finished-close paragraph lacks the docker fallback"; return 1; }
    rest='After a stash:'${text#*'After a stash:'}
    stash=${rest%%'After an abandon:'*}
    aband='After an abandon:'${rest#*'After an abandon:'}
    aband=${aband%%'When the lock has a `sandbox:` line'*}
    aband=${aband%%'For any other host'*}
    for name in stash abandon; do
        part=$stash; [[ $name == abandon ]] && part=$aband
        if [[ "$part" == *'docker rm'* || "$part" == *'docker volume rm'* ]]; then
            echo "check b: the $name paragraph names a removal command"; return 1
        fi
    done
    for name in stash abandon; do
        part=$stash; [[ $name == abandon ]] && part=$aband
        [[ "$part" == *'print no removal command'* ]] \
            || { echo "check c: the $name paragraph lacks 'print no removal command'"; return 1; }
        [[ "$part" == *'home checkout'* ]] \
            || { echo "check c: the $name paragraph lacks 'home checkout'"; return 1; }
    done
    for needle in 'the only copy' '`codeo help` lists `codeo rm`'; do
        [[ "$aband" == *"$needle"* ]] || { echo "check d: the abandon paragraph lacks $needle"; return 1; }
    done
    sbx='When the lock has a `sandbox:` line'${text#*'When the lock has a `sandbox:` line'}
    sbx=${sbx%%'For a `container` lock with neither'*}
    sbx=${sbx%%'For any other host'*}
    if [[ "$sbx" == *'docker rm'* || "$sbx" == *'docker volume rm'* ]]; then
        echo "check e: the sandbox section names a removal command"; return 1
    fi
    local sfin
    sfin=${sbx%%'After a stash:'*}
    [[ "$sfin" == *'codeo done <N>'* && "$sfin" != *'codeo rm <N>'* && "$sfin" != *'codeo-sandbox.sh end'* ]] \
        || { echo "check g: the sandbox finished paragraph does not print codeo done <N>"; return 1; }
    local sstash saband
    sstash='After a stash:'${sbx#*'After a stash:'}
    sstash=${sstash%%'After an abandon:'*}
    saband='After an abandon:'${sbx#*'After an abandon:'}
    for needle in 'print no removal command' 'codeo-home'; do
        [[ "$sstash" == *"$needle"* ]] || { echo "check f: the sandbox stash paragraph lacks $needle"; return 1; }
    done
    for needle in 'print no removal command' 'codeo-home' 'codeo rm <N>' '--force' 'only copy'; do
        [[ "$saband" == *"$needle"* ]] || { echo "check f: the sandbox abandon paragraph lacks $needle"; return 1; }
    done
}
msg=$(check_overlay "$out") || fail "$msg"

# No page mentions PowerShell.
for f in README.md docs/installing.md docs/setting-up.md docs/first-workflow.md docs/configuration.md docs/troubleshooting.md docs/uninstalling.md docs/updating.md .devcontainer/README.md .sbx/README.md CHANGELOG.md .codeo/overlays/*.md; do
    ! grep -qi 'powershell' "$f" || fail "$f mentions PowerShell"
done
# Self-check: each mutant of the real overlay must fail, and from its own check.
cmd='docker rm -f x; docker volume rm x'
mutant() { # $1 label, $2 overlay text, $3 expected message prefix
    local m
    m=$(check_overlay "$2") && fail "self-check: $1 passed the checks"
    [[ "$m" == "$3"* ]] || fail "self-check: $1 failed from the wrong check: $m"
}
mutant 'a removal command in the abandon paragraph' \
    "${out/'When the lock has a `sandbox:` line'/"$cmd
When the lock has a \`sandbox:\` line"}" 'check b: the abandon'
mutant 'a removal command in the sandbox section' \
    "${out/'For a `container` lock with neither'/"docker rm -f x
For a \`container\` lock with neither"}" 'check e:'
mutant 'a removal command in the stash paragraph' \
    "${out/'After an abandon:'/"$cmd
After an abandon:"}" 'check b: the stash'
mutant 'the sandbox abandon paragraph without --force' \
    "${out/'refuses without `--force`'/'refuses'}" 'check f: the sandbox abandon'
mutant 'the removal command deleted from the finished paragraph' \
    "${out/'codeo done <N>'/'(removed)'}" 'check a:'
mutant 'codeo rm <N> back in the finished paragraph' \
    "${out/'print `codeo done <N>`'/'print `codeo rm <N>`'}" 'check a:'

# The volume rule: the overlay's stated regex, mirrored in a bash helper, over a table of locks.
volume_rule_prints() { # $1 the volume: value, $2 the lock's issue
    local re="^codeo-([a-z0-9][a-z0-9-]{0,23}-)?$2\$"
    [[ "$1" == "codeo-$2" || "$1" =~ $re ]]
}
while IFS='|' read -r vol issue want; do
    rc=0; volume_rule_prints "$vol" "$issue" || rc=$?
    [[ ($want == yes && $rc -eq 0) || ($want == no && $rc -ne 0) ]] || fail "volume rule: '$vol' for #$issue should be $want"
done <<'TABLE'
codeo-405|405|yes
codeo-kbajpai-405|405|yes
codeo-bob-4-405|405|yes
codeo-kbajpai-404|405|no
codeo-home|405|no
unknown|405|no
TABLE
for f in .codeo/overlays/close.md templates/containers/.codeo/overlays/close.md; do
    fin=$(awk '/^After a finished close/ {print}' "$f")
    [[ "$(grep -c 'print `codeo done <N>`' <<<"$fin")" -eq 2 ]] || fail "$f: both finished-close paragraphs must print codeo done <N>"
    [[ "$fin" != *'print `codeo rm <N>`'* ]] || fail "$f: a finished-close paragraph still prints codeo rm <N>"
    for needle in 'proves the issue finished' 'removes it' 'records the removal for `/codeo:cleanup`' 'runs on the host'; do
        [[ "$fin" == *"$needle"* ]] || fail "$f: finished-close paragraphs lack: $needle"
    done
    stashab=$(grep -E '^After an? (stash|abandon):' "$f")
    [[ "$stashab" == *'codeo rm <N>'* && "$stashab" != *'codeo done'* ]] || fail "$f: stash and abandon paragraphs must keep codeo rm <N> and not name codeo done"
done

rc=0
bash scripts/overlay.sh close role-guard >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 0 ]] || fail "overlay.sh close role-guard exited $rc"

skill=skills/close/SKILL.md
bullet=$(awk '/^    - \*\*`host: container`\*\*/ {on=1; print; next} on && /^    - \*\*/ {exit} on {print}' "$skill")
[[ -n "$bullet" ]] || fail "no host: container bullet in $skill"
for needle in 'on the host' 'git status' 'volume:'; do
    [[ "$bullet" == *"$needle"* ]] || fail "host: container bullet lacks: $needle"
done
fin=$(awk '/\*\*Closing block — finished:\*\*/ {on=1} on && $0 == "" {exit} on {print}' "$skill")
[[ -n "$fin" ]] || fail "no Closing block — finished paragraph in $skill"
[[ "$fin" == *"the checkout the project's host workflow names"* ]] \
    || fail "finished closing block does not name the checkout the host workflow names"
if grep -qF 'nothing is lost either way' "$skill"; then
    fail "$skill still says nothing is lost either way"
fi
if grep -qi 'docker' "$skill"; then
    fail "$skill names a container engine: $(grep -i 'docker' "$skill" | head -1)"
fi

# The cleanup overlay's fallback checks for unpushed work inside the container, before any removal.
fallback_checks_unpushed_work() {
    local f line pre needle
    for f in .codeo/overlays/cleanup.md templates/containers/.codeo/overlays/cleanup.md; do
        line=$(grep '^fallback:' "$f") || fail "$f has no fallback: line"
        line=${line//@CODENAME@/codeo}
        [[ "$line" == *'docker rm -f'* ]] || fail "$f fallback lacks docker rm -f"
        pre=${line%%'docker rm -f'*}
        for needle in 'docker start NAME' '--untracked-files=normal' 'a failure is not an empty result' 'docker exec' 'status --porcelain' 'stash list' 'fetch --prune origin' 'rev-list --branches --not --remotes=origin'; do
            [[ "$pre" == *"$needle"* ]] || fail "$f fallback lacks, before docker rm -f: $needle"
        done
        [[ "${pre#*fetch --prune origin}" == *'status --porcelain'*'stash list'*'rev-list --branches'* ]] || fail "$f fallback reads out of order"
        # the owner is read before anything is started, and a foreign owner or a failed read stops the removal
        for needle in 'docker inspect NAME' 'codeo.owner' 'an owner other than you or the read fails'; do
            [[ "$pre" == *"$needle"* ]] || fail "$f fallback lacks, before docker rm -f: $needle"
        done
        [[ "${pre%%'docker start NAME'*}" == *'codeo.owner'* ]] || fail "$f fallback starts NAME before reading its owner"
        # the pull-request heads are fetched before the commits not on origin are listed (a squash merge leaves them nowhere else)
        for needle in "fetch origin '+refs/pull/*/head:refs/remotes/origin/pr/*'" 'branch --show-current' 'branch -r --contains HEAD' 'docker stop NAME' 'codeo.repo' 'the lowercase slug of your login' 'at most 24 characters'; do
            [[ "$pre" == *"$needle"* ]] || fail "$f fallback lacks, before docker rm -f: $needle"
        done
        [[ "$line" != *CODEO_OWNER* ]] || fail "$f fallback still names CODEO_OWNER"
        [[ "${pre#*fetch --prune origin}" == *"refs/pull/*/head"*'rev-list --branches'* ]] || fail "$f fallback does not fetch the pull-request heads before rev-list"
        [[ "${pre#*'branch --show-current'}" == *'branch -r --contains HEAD'* && "${pre#*'branch -r --contains HEAD'}" == *'docker stop NAME'* ]] || fail "$f fallback has the detached-HEAD rule or the docker stop out of order"
        [[ "${pre%%'docker start NAME'*}" == *'codeo.repo'* ]] || fail "$f fallback starts NAME before reading codeo.repo"
        # a failure is a non-zero exit only: fetch writes its ref-update lines to stderr on every run
        [[ "$pre" != *'error on stderr'* ]] || fail "$f fallback stops on an error on stderr"
        for needle in 'a non-zero exit' 'progress lines on stderr are normal output' 'leading or trailing -' 'only ASCII a-z and 0-9' \
            'docker inspect NAME shows the mount named NAME at /workspaces' 'if /workspaces is anything but the volume NAME'; do
            [[ "$pre" == *"$needle"* ]] || fail "$f fallback lacks, before docker rm -f: $needle"
        done
        for needle in 'codeo-<you>-{N}' 'codeo-{N}'; do
            [[ "$line" == *"$needle"* ]] || fail "$f fallback does not name $needle"
        done
        grep -q '^command: codeo done {N}$' "$f" || fail "$f command: line changed"
        grep -Eq '^name: [a-z@A-Z]+-\{N\}$' "$f" || fail "$f name: line changed"
        grep -Eq '^pattern: \^[a-z@A-Z]+-\[0-9\]\+\$$' "$f" || fail "$f pattern: line changed"
    done
}
cleanup_fallback_covers_a_bind_mount_or_no_mount() {
    local f
    for f in .codeo/overlays/cleanup.md templates/containers/.codeo/overlays/cleanup.md; do
        grep -qF 'if /workspaces is anything but the volume NAME (another volume, a bind mount, or none), do not run docker volume rm NAME' "$f" \
            || fail "$f fallback does not cover a bind mount or no mount"
    done
}
# An empty codeo.owner stops the fallback with no removal command, before the first docker rm -f and before anything is started.
fallback_refuses_a_container_with_no_owner_label() {
    local f line pre
    for f in .codeo/overlays/cleanup.md templates/containers/.codeo/overlays/cleanup.md; do
        line=$(grep '^fallback:' "$f") || fail "$f has no fallback: line"
        pre=${line%%'docker rm -f'*}
        [[ "${pre%%'docker start NAME'*}" == *'an empty codeo.owner'*'stop, removing nothing and printing no removal command'* ]] \
            || fail "$f fallback does not stop on an empty codeo.owner before it starts NAME"
        [[ "$line" != *'which is yours'* ]] || fail "$f fallback still takes an unlabelled container as the caller's"
    done
}
fallback_checks_unpushed_work
fallback_refuses_a_container_with_no_owner_label
cleanup_fallback_covers_a_bind_mount_or_no_mount
echo "all cases passed"
