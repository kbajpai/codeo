#!/usr/bin/env bash
# Guards the owner in .devcontainer/codeo-container.sh: container, volume, hostname, image and credential
# volume names carry the owner (CODEO_OWNER, else the login name, lowercased and sanitised), the clone folder
# does not, `docker run` labels the container with the raw owner, the repo and the kind, no owner means no
# docker call, and a container made before owners (<codename>-<N>) is still found. The script runs with PATH
# holding only a stub docker and tr, so it can use nothing but shell builtins, docker and tr.
#
#   bash tests/owner.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>" line per
# problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$repo/.devcontainer/codeo-container.sh"
bash_abs=$(command -v bash)

failures=0
current=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# ow_setup <name>: a scratch directory ow_dir with a stub docker that logs each call to calls. A container's
# state is the file state.<name> when there is one, else state (missing at first). STUB_OWNER and STUB_REPO
# answer the label queries.
ow_setup() {
    ow_dir="$scratch/$1"
    mkdir -p "$ow_dir/bin" "$ow_dir/s" "$ow_dir/tmp"
    : >"$ow_dir/calls"
    echo missing >"$ow_dir/state"
    cat >"$ow_dir/bin/docker" <<'STUB'
#!/bin/bash
d=${0%/bin/docker}
case "$*" in *"test -s"*) exit 0 ;; esac
echo "$*" >>"$d/calls"
state=$(<"$d/state")
case "$1" in
    info) exit 0 ;;
    volume)
        case "$2" in
            ls)
                [[ ! -e "$d/volslfail" ]] || exit 1
                for v in "$d"/vol.*; do [[ ! -e "$v" ]] || echo "${v##*/vol.}"; done
                ;;
            inspect)
                [[ ! -e "$d/volinspectfail" ]] || exit 1
                [[ -e "$d/vol.${!#}" ]] || exit 1
                case "$*" in
                    *--format*)
                        if [[ -e "$d/volfail" ]]; then exit 1; fi
                        if [[ "$*" == *"codeo.repo"* ]]; then
                            { read -r a; read -r b; read -r c; printf "%s\001%s\001%s\n" "$a" "$b" "$c"; } <"$d/vol.${!#}"
                        else
                            read -r a <"$d/vol.${!#}"
                            printf "%s\n" "$a"
                        fi
                        ;;
                esac
                ;;
        esac
        ;;
    inspect)
        last=${!#}
        [[ ! -e "$d/state.$last" ]] || state=$(<"$d/state.$last")
        case "$*" in *Destination*) if [[ -e "$d/mount.$last" ]]; then read -r v <"$d/mount.$last"; echo "$v"; fi; exit 0 ;; esac
        case "$*" in
            *codeo.owner*) [[ ! -e "$d/labelfail" ]] || exit 1; if [[ -e "$d/owner.$last" ]]; then read -r v <"$d/owner.$last"; echo "$v"; else echo "${STUB_OWNER:-}"; fi ;;
            *codeo.repo*) [[ ! -e "$d/labelfail" ]] || exit 1; if [[ -e "$d/repo.$last" ]]; then read -r v <"$d/repo.$last"; echo "$v"; else echo "${STUB_REPO:-}"; fi ;;
            *)
                [[ ! -e "$d/inspectfail" ]] || exit 1
                case "$state" in
                    missing) exit 1 ;;
                    running) echo true ;;
                    *) echo false ;;
                esac
                ;;
        esac
        ;;
    ps)
        [[ ! -e "$d/psfail" ]] || exit 1
        [[ ! -e "$d/psnames" ]] || echo "$(<"$d/psnames")"
        ;;
    image)
        case "$*" in
            *" --format "*)
                case "$*" in
                    *codeo.owner*) [[ ! -e "$d/image.owner" ]] || { read -r v <"$d/image.owner"; echo "$v"; } ;;
                    *codeo.repo*) [[ ! -e "$d/image.repo" ]] || { read -r v <"$d/image.repo"; echo "$v"; } ;;
                esac
                exit 0 ;;
        esac
        [[ -e "$d/image" ]] || exit 1 ;;
    build) if [[ -e "$d/buildfail" ]]; then [[ ! -e "$d/errurl" ]] || echo "ERROR: failed to fetch '$(<"$d/errurl")'" >&2; exit 1; fi; : >"$d/image" ;;
    run | start) echo running >"$d/state" ;;
    rm) echo missing >"$d/state" ;;
    exec)
        case "$*" in
            *" test -d "*) [[ -e "$d/clone" ]] || exit 1 ;;
            *" git clone "*) if [[ -e "$d/clonefail" ]]; then [[ ! -e "$d/errurl" ]] || echo "fatal: unable to access '$(<"$d/errurl")'" >&2; exit 1; fi; : >"$d/clone" ;;
        esac
        ;;
esac
exit 0
STUB
    chmod +x "$ow_dir/bin/docker"
    ln -sf "$(command -v tr)" "$ow_dir/bin/tr"
    # gh answers `api user -q .login` from STUB_LOGIN and fails when it is unset; id -un answers STUB_OSUSER.
    cat >"$ow_dir/bin/gh" <<'STUB'
#!/bin/bash
[[ "$1" != auth ]] || exit 1
[[ -n "${STUB_LOGIN:-}" ]] || exit 1
echo "$STUB_LOGIN"
STUB
    cat >"$ow_dir/bin/id" <<'STUB'
#!/bin/bash
echo "${STUB_OSUSER:-tester}"
STUB
    chmod +x "$ow_dir/bin/gh" "$ow_dir/bin/id"
    # The tracker: logs into calls, so its place among the docker calls shows; STUB_TRACK_RC is its exit status.
    printf '#!/bin/bash\necho "track $*" >>"%s/calls"\nexit "${STUB_TRACK_RC:-0}"\n' "$ow_dir" >"$ow_dir/track.sh"
    for tool in mktemp sha256sum rm sed od awk; do ln -sf "$(command -v "$tool")" "$ow_dir/bin/$tool"; done
    : >"$ow_dir/gitconfig"
    cp "$script" "$ow_dir/s/codeo-container.sh"
}

# ow_run <login> <args...>: run the script as the GitHub login <login> (STUB_LOGIN; empty: gh fails) with only the stubs on
# PATH; CODEO_OWNER stays unset unless the caller sets it; sets ow_rc, ow_out, ow_err.
ow_run() {
    local owner=$1
    shift
    ow_rc=0
    env -u CODEO_CONTEXT -u CODEO_CHECKOUT -u CODEO_REPO_URL -u GIT_AUTHOR_NAME -u GIT_AUTHOR_EMAIL -u STUB_LOGIN -u SSH_CONNECTION -u CODEO_SSH_HOST \
        ${owner:+STUB_LOGIN="$owner"} TMPDIR="$ow_dir/tmp" CODEO_TRACK="$(if [[ -n "${OW_TRACK:-}" ]]; then echo "$ow_dir/track.sh"; else echo /nonexistent; fi)" CODEO_CONTEXT=/x \
        PATH="$ow_dir/bin" HOME="$ow_dir" GIT_CONFIG_GLOBAL="$ow_dir/gitconfig" \
        "$bash_abs" "$ow_dir/s/codeo-container.sh" "$@" >"$ow_dir/out" 2>"$ow_dir/err" || ow_rc=$?
    # shellcheck disable=SC2034 # a documented output variable of ow_run, read by the callers that need stdout
    ow_out=$(<"$ow_dir/out")
    ow_err=$(<"$ow_dir/err")
}

# ow_run_line: the docker run call of the last run.
ow_run_line() { grep '^run ' "$ow_dir/calls" || true; }

names_carry_the_owner() {
    ow_setup names
    ow_run alice home
    ((ow_rc == 0)) || fail "home exited $ow_rc: $ow_err"
    local line
    line=$(ow_run_line)
    [[ "$line" == *"--name codeo-alice-2bd806c9-home --hostname codeo-alice-2bd806c9-home "* ]] || fail "name or hostname: $line"
    [[ "$line" == *"-v codeo-alice-2bd806c9-home:/workspaces -v codeo-gh-alice-2bd806c9:/home/dev/.config/gh -v codeo-home-git-alice-2bd806c9:/home/dev/.config/git -v codeo-home-gemini-alice-2bd806c9:/home/dev/.gemini "* ]] || fail "volumes: $line"
    [[ "$line" == *" codeo-dev:codeo-alice-2bd806c9-home sleep infinity" ]] || fail "image: $line"
    grep -qx 'exec codeo-alice-2bd806c9-home git clone --branch main https://github.com/kbajpai/codeo.git /workspaces/codeo-home' "$ow_dir/calls" || fail "home clone: $(<"$ow_dir/calls")"
    grep -qx 'exec -w /workspaces/codeo-home codeo-alice-2bd806c9-home bash .devcontainer/scripts/devcontainer-start.sh' "$ow_dir/calls" || fail "home start: $(<"$ow_dir/calls")"
    ow_setup names_issue
    ow_run alice issue 12 feat/x
    ((ow_rc == 0)) || fail "issue exited $ow_rc: $ow_err"
    line=$(ow_run_line)
    [[ "$line" == *"--name codeo-alice-2bd806c9-12 --hostname codeo-alice-2bd806c9-12 "* && "$line" == *"-v codeo-alice-2bd806c9-12:/workspaces -v codeo-gh-alice-2bd806c9:/home/dev/.config/gh -v codeo-git-alice-2bd806c9:/home/dev/.config/git -v codeo-gemini-alice-2bd806c9:/home/dev/.gemini "* ]] || fail "issue run: $line"
    grep -qx 'exec codeo-alice-2bd806c9-12 git clone --branch feat/x https://github.com/kbajpai/codeo.git /workspaces/codeo-12' "$ow_dir/calls" || fail "issue clone: $(<"$ow_dir/calls")"
    grep -qx 'exec -e CODEO_CLONE_DIR=/workspaces/codeo-12 -w /workspaces/codeo-12 codeo-alice-2bd806c9-12 bash /run/codeo-base-scripts/.devcontainer/scripts/devcontainer-start.sh' "$ow_dir/calls" || fail "issue start: $(<"$ow_dir/calls")"
}

two_users_two_names() {
    local a b
    ow_setup alice
    ow_run alice issue 12 feat/x
    a=$(ow_run_line)
    ow_setup bob
    ow_run bob issue 12 feat/x
    b=$(ow_run_line)
    [[ -n "$a" && -n "$b" && "$a" != "$b" ]] || fail "the run lines are empty or equal: $a | $b"
    [[ "$a" == *codeo-alice-2bd806c9-12* && "$a" != *codeo-bob* && "$b" == *codeo-bob-81b637d8-12* && "$b" != *codeo-alice* ]] || fail "names leak: $a | $b"
    [[ "$a" == *codeo-gh-alice-2bd806c9* && "$a" == *codeo-gemini-alice-2bd806c9* && "$b" == *codeo-gh-bob-81b637d8* && "$b" == *codeo-git-bob-81b637d8* && "$b" == *codeo-gemini-bob-81b637d8* ]] || fail "credential volumes: $a | $b"
}

owner_is_sanitised() {
    ow_setup sanitised
    ow_run 'Bob.Smith' home
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    local line
    line=$(ow_run_line)
    [[ "$line" == *"--name codeo-bob-smith-365b77fb-home "* ]] || fail "name: $line"
    [[ "$line" == *"--label codeo.owner=Bob.Smith "* ]] || fail "label: $line"
    ow_setup long
    ow_run '--A-very-long-owner-NAME.more-than-twenty-four--' home
    line=$(ow_run_line)
    [[ "$line" == *"--name codeo-a-very-long-own-e3c512e6-home "* ]] || fail "long name: $line"
    ow_setup nothing
    ow_run '...' home
    ((ow_rc == 1)) || fail "an owner with nothing to name exited $ow_rc, not 1"
    [[ "$ow_err" == *"no letters or digits"* ]] || fail "stderr was: $ow_err"
}

labels_on_run() {
    ow_setup labels
    ow_run alice home
    [[ "$(ow_run_line)" == *"--label codeo.owner=alice --label codeo.repo=kbajpai/codeo --label codeo.kind=home "* ]] || fail "home: $(ow_run_line)"
    ow_setup labels_issue
    ow_run alice issue 12 feat/x
    [[ "$(ow_run_line)" == *"--label codeo.owner=alice --label codeo.repo=kbajpai/codeo --label codeo.kind=issue "* ]] || fail "issue: $(ow_run_line)"
}

no_owner_dies() {
    ow_setup noowner
    ow_run '' home
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    [[ "$ow_err" == *"cannot tell who you are: gh could not answer. Sign in with gh auth login; on a macOS host reached over ssh the token must not sit in the locked login keychain (gh auth login --insecure-storage)"* ]] || fail "stderr was: $ow_err"
    [[ "$(<"$ow_dir/calls")" == info ]] || fail "docker calls were: $(<"$ow_dir/calls")"
}

legacy_is_found() {
    ow_setup legacy
    echo missing >"$ow_dir/state.codeo-alice-2bd806c9-12"
    echo missing >"$ow_dir/state.codeo-alice-12"
    echo running >"$ow_dir/state.codeo-12"
    echo Alice >"$ow_dir/owner.codeo-12"
    ow_run alice shell 12
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    grep -q '^exec -i -w /workspaces/codeo-12 codeo-12 bash -l$' "$ow_dir/calls" || fail "no exec into codeo-12: $(<"$ow_dir/calls")"
    if grep -q '^run ' "$ow_dir/calls"; then fail "docker run was called"; fi
}


# ow_vol <name> <owner> <repo> <branch>: the volume <name> exists with these label values (an empty owner is no label).
ow_vol() { printf '%s\n%s\n%s\n' "$2" "$3" "$4" >"$ow_dir/vol.$1"; }

fresh_volume_is_created_labeled() {
    ow_setup freshvol
    ow_run alice issue 12 feat/x
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    local want='volume create --label codeo.owner=alice --label codeo.repo=kbajpai/codeo --label codeo.branch=feat/x codeo-alice-2bd806c9-12'
    grep -qx 'volume inspect codeo-alice-2bd806c9-12' "$ow_dir/calls" || fail "no volume inspect: $(<"$ow_dir/calls")"
    grep -qx "$want" "$ow_dir/calls" || fail "workspace volume create missing: $(<"$ow_dir/calls")"
    grep -qx 'volume create --label codeo.owner=alice --label codeo.kind=credentials codeo-gh-alice-2bd806c9' "$ow_dir/calls" || fail "gh cred volume not created labelled: $(<"$ow_dir/calls")"
    grep -qx 'volume create --label codeo.owner=alice --label codeo.kind=credentials codeo-git-alice-2bd806c9' "$ow_dir/calls" || fail "git cred volume not created labelled: $(<"$ow_dir/calls")"
    grep -qx 'volume create --label codeo.owner=alice --label codeo.kind=credentials codeo-gemini-alice-2bd806c9' "$ow_dir/calls" || fail "gemini cred volume not created labelled: $(<"$ow_dir/calls")"
    ow_setup freshhome
    ow_run alice home
    grep -qx 'volume create --label codeo.owner=alice --label codeo.repo=kbajpai/codeo --label codeo.branch=main codeo-alice-2bd806c9-home' "$ow_dir/calls" \
        || fail "home volume: $(<"$ow_dir/calls")"
}

# refused_volume <case> <owner> <repo> <branch>: an issue 12 run on feat/x against an existing volume with these labels is refused.
refused_volume() {
    ow_setup "$1"
    ow_vol codeo-alice-2bd806c9-12 "$2" "$3" "$4"
    ow_run alice issue 12 feat/x
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    [[ "$ow_err" == *"volume codeo-alice-2bd806c9-12 belongs to $2 (repo $3, branch $4); not reused: "* ]] || fail "stderr was: $ow_err"
    if grep -q '^run \|^rm \|^volume rm\|^volume create' "$ow_dir/calls"; then fail "something ran: $(<"$ow_dir/calls")"; fi
}

# The refusal names docker volume rm only for a volume of the caller's own owner and repository.
volume_refusal_names_removal_only_for_the_callers_own() {
    refused_volume ownbranch alice kbajpai/codeo feat/y
    [[ "$ow_err" == *"it is yours, so docker volume rm codeo-alice-2bd806c9-12 once nothing in it is needed"* ]] || fail "own volume: $ow_err"
    refused_volume othermine bob kbajpai/codeo feat/x
    [[ "$ow_err" == *"ask bob"* && "$ow_err" != *"docker volume rm"* ]] || fail "another owner's volume: $ow_err"
    refused_volume otherrepomine alice someone/else feat/x
    [[ "$ow_err" == *"it is yours, for another repository, so docker volume rm codeo-alice-2bd806c9-12 once nothing in it is needed"* && "$ow_err" != *"ask alice"* ]] || fail "another repository's volume: $ow_err"
}

# A volume let through for another owner by --override is still not the caller's: the refusal says to ask that owner.
override_volume_refusal_does_not_say_it_is_yours() {
    ow_setup ovvol
    OW_TRACK=1
    echo running >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-bob-81b637d8-12"
    ow_vol codeo-bob-81b637d8-12 alice kbajpai/codeo feat/y
    ow_run bob issue 12 feat/x --rebuild --override "alice is out"
    ((ow_rc == 1)) || fail "exited $ow_rc: $ow_err"
    [[ "$ow_err" == *"belongs to alice (repo kbajpai/codeo, branch feat/y); not reused: it is not yours, so ask alice before removing it"* ]] || fail "stderr was: $ow_err"
    [[ "$ow_err" != *"it is yours"* && "$ow_err" != *"docker volume rm"* ]] || fail "stderr was: $ow_err"
}

# The caller's own volume of another repository is not "ask yourself": it says whose it is and how to remove it.
own_volume_of_another_repository_is_not_ask_yourself() {
    refused_volume ownotherrepo alice someone/else feat/x
    [[ "$ow_err" == *"not reused: it is yours, for another repository, so docker volume rm codeo-alice-2bd806c9-12 once nothing in it is needed"* ]] || fail "stderr was: $ow_err"
    [[ "$ow_err" != *"ask alice"* ]] || fail "stderr was: $ow_err"
}

foreign_volume_is_not_reused() { refused_volume foreignvol bob kbajpai/codeo feat/x; }
other_repo_volume_is_not_reused() { refused_volume otherrepo alice someone/else feat/x; }
other_branch_volume_is_not_reused() { refused_volume otherbranch alice kbajpai/codeo feat/y; }

own_volume_is_reused() {
    ow_setup ownvol
    ow_vol codeo-alice-2bd806c9-12 alice kbajpai/codeo feat/x
    ow_run alice issue 12 feat/x
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    [[ -n "$(ow_run_line)" ]] || fail "no run: $(<"$ow_dir/calls")"
    if grep -q '^volume create .* codeo-alice-2bd806c9-12$' "$ow_dir/calls"; then fail "workspace volume was created: $(<"$ow_dir/calls")"; fi
    ow_setup ownhome
    ow_vol codeo-alice-2bd806c9-home alice kbajpai/codeo main
    ow_run alice home
    ((ow_rc == 0)) || fail "home exited $ow_rc: $ow_err"
    [[ -n "$(ow_run_line)" ]] || fail "no home run: $(<"$ow_dir/calls")"
    ow_setup ownhome2
    ow_vol codeo-alice-2bd806c9-home alice kbajpai/codeo develop
    ow_run alice home
    ((ow_rc == 1)) || fail "a home volume of another branch exited $ow_rc, not 1"
    [[ "$ow_err" == *"volume codeo-alice-2bd806c9-home belongs to alice (repo kbajpai/codeo, branch develop); not reused: it is yours, so docker volume rm codeo-alice-2bd806c9-home"* ]] || fail "home stderr was: $ow_err"
    if grep -q "^run \|^rm \|^volume create" "$ow_dir/calls"; then fail "something ran for a home volume of another branch: $(<"$ow_dir/calls")"; fi
}

unlabeled_volume_is_refused_even_when_rebuilding() {
    ow_setup unlabeled
    ow_vol codeo-alice-2bd806c9-12 '' '' ''
    ow_run alice issue 12 feat/x
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    [[ "$ow_err" == *"volume codeo-alice-2bd806c9-12 has no owner record"*"docker volume rm codeo-alice-2bd806c9-12"* ]] || fail "stderr was: $ow_err"
    if grep -q '^run ' "$ow_dir/calls"; then fail "run happened"; fi
    ow_setup rebuilt
    ow_vol codeo-alice-2bd806c9-12 '' '' ''
    echo running >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-alice-2bd806c9-12"
    echo codeo-alice-2bd806c9-12 >"$ow_dir/mount.codeo-alice-2bd806c9-12"
    ow_run alice issue 12 feat/x --rebuild
    ((ow_rc == 1)) || fail "rebuild exited $ow_rc, not 1"
    [[ "$ow_err" == *"volume codeo-alice-2bd806c9-12 has no owner record"*"docker volume rm codeo-alice-2bd806c9-12"* ]] || fail "rebuild stderr was: $ow_err"
    if grep -Eq '^(run|rm|start) ' "$ow_dir/calls"; then fail "rebuild changed something: $(<"$ow_dir/calls")"; fi
}


no_value_owner_is_no_owner() {
    ow_setup novalue
    printf '<no value>\r\n\r\n\r\n' >"$ow_dir/vol.codeo-alice-2bd806c9-12"
    ow_run alice issue 12 feat/x
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    [[ "$ow_err" == *"volume codeo-alice-2bd806c9-12 has no owner record"* ]] || fail "stderr was: $ow_err"
    if grep -q '^run ' "$ow_dir/calls"; then fail "run happened"; fi
}

failed_label_read_is_refused() {
    local state
    for state in 0 1; do
        ow_setup "failedread$state"
        ow_vol codeo-alice-2bd806c9-12 alice kbajpai/codeo feat/x
        : >"$ow_dir/volfail"
        if ((state == 1)); then
            ow_vol codeo-alice-2bd806c9-12 '' '' ''
            echo running >"$ow_dir/state"
            echo alice >"$ow_dir/owner.codeo-alice-2bd806c9-12"
            echo codeo-alice-2bd806c9-12 >"$ow_dir/mount.codeo-alice-2bd806c9-12"
            ow_run alice issue 12 feat/x --rebuild
        else
            ow_run alice issue 12 feat/x
        fi
        ((ow_rc == 1)) || fail "exited $ow_rc, not 1 (rebuild=$state)"
        [[ "$ow_err" == *"could not read the labels of volume codeo-alice-2bd806c9-12"* ]] || fail "stderr was: $ow_err"
        if grep -q '^run \|^volume create\|^volume rm' "$ow_dir/calls"; then fail "something ran after a failed read (rebuild=$state): $(<"$ow_dir/calls")"; fi
    done
}

# ow_only_reads: succeed when the log holds only info and inspect calls.
ow_only_reads() { ! grep -qv '^info\|^inspect ' "$ow_dir/calls"; }

# ow_image <owner> <repo>: an existing image labelled with the owner and repo (an empty argument: no such label).
ow_image() {
    : >"$ow_dir/image"
    if [[ -n "$1" ]]; then echo "$1" >"$ow_dir/image.owner"; fi
    if [[ -n "$2" ]]; then echo "$2" >"$ow_dir/image.repo"; fi
}

an_image_with_matching_labels_is_reused() {
    ow_setup imgmatch
    ow_image alice kbajpai/codeo
    ow_run alice issue 12 feat/x
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    if grep -q '^build ' "$ow_dir/calls"; then fail "the image was rebuilt: $(<"$ow_dir/calls")"; fi
}

an_image_of_another_owner_is_rebuilt() {
    ow_setup imgowner
    ow_image bob kbajpai/codeo
    ow_run alice issue 12 feat/x
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    grep -q '^build ' "$ow_dir/calls" || fail "the image was reused: $(<"$ow_dir/calls")"
}

an_image_of_another_repository_is_rebuilt() {
    ow_setup imgrepo
    ow_image alice someone/else
    ow_run alice issue 12 feat/x
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    grep -q '^build ' "$ow_dir/calls" || fail "the image was reused: $(<"$ow_dir/calls")"
}

an_unlabelled_image_is_rebuilt() {
    ow_setup imgnone
    ow_image '' ''
    ow_run alice issue 12 feat/x
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    grep -q '^build ' "$ow_dir/calls" || fail "the image was reused: $(<"$ow_dir/calls")"
}

a_built_image_carries_both_labels() {
    ow_setup imglabels
    ow_run alice issue 12 feat/x
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    local line
    line=$(grep '^build ' "$ow_dir/calls" || true)
    [[ "$line" == *"--label codeo.owner=alice"* ]] || fail "no owner label: $line"
    [[ "$line" == *"--label codeo.repo=kbajpai/codeo"* ]] || fail "no repo label: $line"
}

rebuild_builds_before_it_removes() {
    ow_setup rebuildorder
    echo running >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-alice-2bd806c9-12"
    ow_run alice issue 12 feat/x --rebuild
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    local ins build vol rm run
    ins=$(grep -n '^inspect .*codeo.owner' "$ow_dir/calls" | head -n 1 | cut -d: -f1)
    build=$(grep -n '^build ' "$ow_dir/calls" | head -n 1 | cut -d: -f1)
    vol=$(grep -n '^volume inspect codeo-alice-2bd806c9-12$' "$ow_dir/calls" | head -n 1 | cut -d: -f1)
    rm=$(grep -n '^rm -f codeo-alice-2bd806c9-12$' "$ow_dir/calls" | head -n 1 | cut -d: -f1)
    run=$(grep -n '^run ' "$ow_dir/calls" | head -n 1 | cut -d: -f1)
    [[ -n "$ins" && -n "$build" && -n "$vol" && -n "$rm" && -n "$run" ]] || { fail "a call is missing: $(<"$ow_dir/calls")"; return 0; }
    ((ins < build && build < vol && vol < rm && rm < run)) || fail "order is not labels, build, volume check, rm, run: $(<"$ow_dir/calls")"
}

failed_build_keeps_the_container() {
    ow_setup failbuild
    echo running >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-alice-2bd806c9-12"
    : >"$ow_dir/buildfail"
    ow_run alice issue 12 feat/x --rebuild
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    if grep -q '^rm \|^run ' "$ow_dir/calls"; then fail "the container was touched: $(<"$ow_dir/calls")"; fi
}

refused_volume_keeps_the_container_on_rebuild() {
    ow_setup refusedvolrebuild
    echo running >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-alice-2bd806c9-12"
    ow_vol codeo-alice-2bd806c9-12 bob kbajpai/codeo feat/x
    ow_run alice issue 12 feat/x --rebuild
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    [[ "$ow_err" == *"volume codeo-alice-2bd806c9-12 belongs to bob"* ]] || fail "stderr was: $ow_err"
    if grep -q '^rm \|^run ' "$ow_dir/calls"; then fail "the container was touched: $(<"$ow_dir/calls")"; fi
}

rebuild_of_another_owners_container_is_refused() {
    ow_setup rebuildforeign
    echo running >"$ow_dir/state"
    echo bob >"$ow_dir/owner.codeo-alice-2bd806c9-12"
    ow_run alice issue 12 feat/x --rebuild
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    [[ "$ow_err" == *"codeo-alice-2bd806c9-12 belongs to bob; nothing was touched (pass --override \"<words>\" to act on it anyway)"* ]] || fail "stderr was: $ow_err"
    ow_only_reads || fail "more than info and inspect ran: $(<"$ow_dir/calls")"
}

shell_of_another_owners_container_is_refused() {
    ow_setup shellforeign
    echo running >"$ow_dir/state"
    echo bob >"$ow_dir/owner.codeo-alice-2bd806c9-12"
    ow_run alice shell 12
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    [[ "$ow_err" == *"codeo-alice-2bd806c9-12 belongs to bob; nothing was touched"* ]] || fail "stderr was: $ow_err"
    ow_only_reads || fail "more than info and inspect ran: $(<"$ow_dir/calls")"
}

# ow_code: a stub VS Code CLI at $ow_dir/code that logs "code <args>" in calls; export CODEO_CODE for the run.
ow_code() {
    printf '#!/bin/bash\necho "code $*" >>"%s/calls"\n' "$ow_dir" >"$ow_dir/code"
    chmod +x "$ow_dir/code"
}

open_of_another_owners_container_is_refused() {
    ow_setup openforeign
    echo running >"$ow_dir/state"
    echo bob >"$ow_dir/owner.codeo-alice-2bd806c9-12"
    ow_code
    CODEO_CODE="$ow_dir/code" ow_run alice open 12
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    [[ "$ow_err" == *"codeo-alice-2bd806c9-12 belongs to bob; nothing was touched"* ]] || fail "stderr was: $ow_err"
    ow_only_reads || fail "more than info and inspect ran: $(<"$ow_dir/calls")"
}

open_override_is_recorded_before_the_launch() {
    ow_setup openoverride
    echo stopped >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-bob-81b637d8-12"
    ow_code
    CODEO_CODE="$ow_dir/code" ow_run bob open 12 --override "alice is out"
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    local rec start launch
    rec=$(grep -n '^track override 12 alice alice is out$' "$ow_dir/calls" | head -n 1 | cut -d: -f1)
    start=$(grep -n '^start ' "$ow_dir/calls" | head -n 1 | cut -d: -f1)
    launch=$(grep -n '^code ' "$ow_dir/calls" | head -n 1 | cut -d: -f1)
    [[ -n "$rec" && -n "$start" && -n "$launch" ]] && ((rec < start && start < launch)) || fail "order wrong: $(<"$ow_dir/calls")"
    ow_setup openoverridefail
    echo stopped >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-bob-81b637d8-12"
    ow_code
    STUB_TRACK_RC=3 CODEO_CODE="$ow_dir/code" ow_run bob open 12 --override "alice is out"
    ((ow_rc == 1)) || fail "failed record: exited $ow_rc, not 1"
    if grep -Eq '^(start|code) ' "$ow_dir/calls"; then fail "failed record, but something ran: $(<"$ow_dir/calls")"; fi
}

another_repos_container_is_refused() {
    ow_setup repoforeign
    echo running >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-alice-2bd806c9-12"
    echo someone/else >"$ow_dir/repo.codeo-alice-2bd806c9-12"
    ow_run alice shell 12
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    [[ "$ow_err" == *"codeo-alice-2bd806c9-12 belongs to repo someone/else, not kbajpai/codeo; nothing was touched"* ]] || fail "stderr was: $ow_err"
    ow_only_reads || fail "more than info and inspect ran: $(<"$ow_dir/calls")"
}

# no_owner_line <name>: the refusal for a container with no owner label.
no_owner_line() { echo "$1 has no owner label (made before containers had an owner, or opened by VS Code); nothing was touched. If it is yours, inspect it with docker inspect $1 and remove it with docker rm $1"; }

unlabeled_container_is_refused() {
    local cmd
    for cmd in "issue 12 feat/x" "issue 12 feat/x --rebuild" "issue 12 feat/x --rebuild --override words" "shell 12"; do
        ow_setup unlabeledcontainer
        echo running >"$ow_dir/state"
        # shellcheck disable=SC2086
        ow_run alice $cmd
        ((ow_rc == 1)) || fail "$cmd: exited $ow_rc, not 1"
        [[ "$ow_err" == *"$(no_owner_line codeo-alice-2bd806c9-12)"* ]] || fail "$cmd: stderr was: $ow_err"
        if grep -Eq '^(start|restart|stop|exec|rm|run|build|volume create) ' "$ow_dir/calls"; then fail "$cmd: something changed: $(<"$ow_dir/calls")"; fi
    done
}

owner_is_mine_ignores_case_on_a_real_container() {
    ow_setup casecontainer
    echo running >"$ow_dir/state"
    echo Alice >"$ow_dir/owner.codeo-alice-2bd806c9-12"
    ow_run alice shell 12
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    grep -q '^exec ' "$ow_dir/calls" || fail "no exec: $(<"$ow_dir/calls")"
}

labelled_legacy_of_another_owner_is_not_picked_up() {
    ow_setup legacyforeign
    echo missing >"$ow_dir/state.codeo-alice-2bd806c9-12"
    echo missing >"$ow_dir/state.codeo-alice-12"
    echo running >"$ow_dir/state.codeo-12"
    echo bob >"$ow_dir/owner.codeo-12"
    ow_run alice issue 12 feat/x
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    grep -q '^run .*--name codeo-alice-2bd806c9-12' "$ow_dir/calls" || fail "codeo-alice-2bd806c9-12 was not created: $(<"$ow_dir/calls")"
    if grep -qE '(^| )codeo-12( |$)' <(grep -v '^inspect ' "$ow_dir/calls"); then fail "a call named codeo-12: $(<"$ow_dir/calls")"; fi
    if grep -vq 'State.Running\|codeo.owner' <(grep '^inspect ' "$ow_dir/calls" | grep 'codeo-12\b'); then fail "an unexpected read of codeo-12: $(<"$ow_dir/calls")"; fi
}

another_owners_legacy_home_does_not_block_home() {
    ow_setup legacyhome
    echo missing >"$ow_dir/state.codeo-alice-2bd806c9-home"
    echo missing >"$ow_dir/state.codeo-alice-home"
    echo running >"$ow_dir/state.codeo-home"
    echo bob >"$ow_dir/owner.codeo-home"
    ow_run alice home
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    grep -q '^run .*--name codeo-alice-2bd806c9-home' "$ow_dir/calls" || fail "codeo-alice-2bd806c9-home was not created: $(<"$ow_dir/calls")"
    if grep -qE '(^| )codeo-home( |$)' <(grep -v '^inspect ' "$ow_dir/calls"); then fail "a call named codeo-home: $(<"$ow_dir/calls")"; fi
}

legacy_labelled_for_the_caller_in_another_case_is_chosen() {
    ow_setup legacycase
    echo missing >"$ow_dir/state.codeo-bob-81b637d8-12"
    echo missing >"$ow_dir/state.codeo-bob-12"
    echo running >"$ow_dir/state.codeo-12"
    echo Bob >"$ow_dir/owner.codeo-12"
    ow_run bob shell 12
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    grep -q '^exec .*codeo-12' "$ow_dir/calls" || fail "no exec into codeo-12: $(<"$ow_dir/calls")"
}

# fn_body <name> <file>: the lines of function <name>, up to its closing } (its own line for a one-line function).
fn_body() { awk -v n="$1" '$0 ~ "^" n "\\(\\) \\{" { on = 1; first = 1 } on { print } on && (/^}/ || (first && /\}$/)) { exit } { first = 0 }' "$2"; }

# helper_parity: the helpers the launcher, the host command and (owner_raw, owner_slug) the sandbox script share have byte-identical bodies. repo_id is
# not one of them: the launcher reads $repo_url, the command its $proj_repo_slug. container_name and legacy_name both read $proj_codename.
helper_parity() {
    local fn a b cli="$repo/.devcontainer/codeo" sbx="$repo/.sbx/codeo-sandbox.sh"
    for fn in owner_raw owner_slug owner_is_mine container_name legacy_name url_norm; do
        a=$(fn_body "$fn" "$script")
        b=$(fn_body "$fn" "$cli")
        [[ -n "$a" ]] || { fail "$fn is not in the launcher"; continue; }
        [[ "$a" == "$b" ]] || fail "$fn differs between the launcher and codeo"
    done
    for fn in owner_raw owner_slug; do
        a=$(fn_body "$fn" "$script")
        b=$(fn_body "$fn" "$sbx")
        [[ "$a" == "$b" ]] || fail "$fn differs between the launcher and the sandbox script"
    done
    for fn in conf_value request_login; do
        a=$(fn_body "$fn" "$script")
        [[ -n "$a" && "$a" == "$(fn_body "$fn" "$repo/.devcontainer/codeo-serve.sh")" ]] || fail "$fn differs between the launcher and codeo-serve.sh"
    done
    for fn in owner_raw owner_slug; do
        a=$(fn_body "$fn" "$script")
        for b in "$repo/.devcontainer/codeo-serve.sh" "$repo/.devcontainer/codeo-pool.sh" "$repo/.devcontainer/codeo-worktree.sh"; do
            [[ "$a" == "$(fn_body "$fn" "$b")" ]] || fail "$fn differs between the launcher and ${b##*/}"
        done
    done
}

# run_fn <file> <fn> [args]: run function <fn> (and url_norm, when the file has it) as it is in <file>, in a fresh bash, with die stubbed.
run_fn() {
    local file=$1 fn=$2
    shift 2
    bash -c 'die() { echo "$*" >&2; exit 1; }; eval "$1"; eval "$2"; shift 2; "$@"' _ "$(fn_body url_norm "$file")" "$(fn_body "$fn" "$file")" "$fn" "$@"
}

owner_slug_is_ascii_whatever_the_locale() {
    local f got
    for f in "$script" "$repo/.devcontainer/codeo" "$repo/.sbx/codeo-sandbox.sh" "$repo/.devcontainer/codeo-worktree.sh"; do
        got=$(LC_ALL=en_US.UTF-8 run_fn "$f" owner_slug 'Ünal') || true
        [[ "$got" == nal-d48b25c6 ]] || fail "owner_slug 'Ünal' in ${f##*/} gave '$got'"
        got=$(LC_ALL=en_US.UTF-8 run_fn "$f" owner_slug 'Al_ice') || true
        [[ "$got" == al-ice-ca262738 ]] || fail "owner_slug 'Al_ice' in ${f##*/} gave '$got'"
    done
}

# every_tr_in_the_owner_helpers_runs_under_lc_all_c: in each copy of the owner helpers, the tr words and the LC_ALL=C tr words are as many.
every_tr_in_the_owner_helpers_runs_under_lc_all_c() {
    local f fn body all c
    for f in "$script" "$repo/.devcontainer/codeo" "$repo/.sbx/codeo-sandbox.sh"; do
        for fn in owner_slug owner_is_mine repo_id repo_norm; do
            body=$(fn_body "$fn" "$f")
            [[ -n "$body" ]] || continue
            all=$({ grep -Eo '(^|[^[:alnum:]_-])tr ' <<<"$body" || true; } | wc -l)
            c=$({ grep -Eo 'LC_ALL=C tr ' <<<"$body" || true; } | wc -l)
            [[ "$all" -eq "$c" ]] || fail "$fn in ${f##*/} has $all tr but $c under LC_ALL=C"
        done
    done
}

# url_spellings: the spellings of the default repository o/n.
url_spellings=('https://github.com/O/N.git' 'https://user:TOKEN@github.com/o/n.git' 'https://TOKEN@github.com/o/n' 'ssh://git@github.com/o/n' 'https://www.github.com/o/n/' 'git@github.com:o/n.git')

repo_id_gives_one_label_for_equivalent_spellings() {
    local u got
    for u in "${url_spellings[@]}"; do
        got=$(repo_url=$u run_fn "$script" repo_id) || true
        [[ "$got" == o/n ]] || fail "launcher repo_id of $u gave '$got'"
        got=$(CODEO_REPO_URL=$u run_fn "$repo/.devcontainer/codeo" repo_id) || true
        [[ "$got" == o/n ]] || fail "codeo repo_id of $u gave '$got'"
    done
}

repo_id_of_another_host_keeps_the_host() {
    local got
    got=$(repo_url=https://git.example.com/o/n.git run_fn "$script" repo_id) || true
    [[ "$got" == git.example.com/o/n ]] || fail "launcher repo_id gave '$got'"
    got=$(CODEO_REPO_URL=https://git.example.com/o/n.git run_fn "$repo/.devcontainer/codeo" repo_id) || true
    [[ "$got" == git.example.com/o/n ]] || fail "codeo repo_id gave '$got'"
}

sandbox_repo_norm_agrees_with_repo_id() {
    local u got id
    for u in "${url_spellings[@]}"; do
        got=$(run_fn "$repo/.sbx/codeo-sandbox.sh" repo_norm "$u") || true
        id=$(repo_url=$u run_fn "$script" repo_id) || true
        [[ "$got" == "github.com/$id" ]] || fail "repo_norm of $u gave '$got', repo_id '$id'"
    done
}

redact_url_drops_userinfo() {
    local f got
    for f in "$script" "$repo/.devcontainer/codeo"; do
        got=$(run_fn "$f" redact_url 'https://user:TOKEN@host/p') || true
        [[ "$got" == https://host/p ]] || fail "redact_url in ${f##*/} gave '$got'"
        got=$(run_fn "$f" redact_url 'git@github.com:o/n') || true
        [[ "$got" == git@github.com:o/n ]] || fail "redact_url of an scp url in ${f##*/} gave '$got'"
    done
}

failed_owner_read_is_refused() {
    ow_setup failedowner
    echo running >"$ow_dir/state"
    : >"$ow_dir/labelfail"
    ow_run alice shell 12
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    [[ "$ow_err" == *"could not read the owner of codeo-alice-2bd806c9-12; nothing was touched"* ]] || fail "stderr was: $ow_err"
    ow_only_reads || fail "more than info and inspect ran: $(<"$ow_dir/calls")"
}

failed_legacy_owner_read_is_refused() {
    ow_setup failedlegacy
    echo missing >"$ow_dir/state.codeo-alice-2bd806c9-12"
    echo missing >"$ow_dir/state.codeo-alice-12"
    echo running >"$ow_dir/state.codeo-12"
    : >"$ow_dir/labelfail"
    ow_run alice issue 12 feat/x
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    [[ "$ow_err" == *"could not read the owner of codeo-12; nothing was touched"* ]] || fail "stderr was: $ow_err"
    if grep -q '^run \|^start \|^rm ' "$ow_dir/calls"; then fail "something ran: $(<"$ow_dir/calls")"; fi
}

# ow_nothing_changed: none of run, rm, start or volume create ran (a build before the volume check is allowed).
ow_nothing_changed() {
    if grep -Eq '^(run|rm|start|volume create) ' "$ow_dir/calls"; then fail "something changed: $(<"$ow_dir/calls")"; fi
}

unreadable_volume_is_refused() {
    ow_setup volunreadable
    ow_vol codeo-alice-2bd806c9-12 bob kbajpai/codeo feat/x
    : >"$ow_dir/volinspectfail"
    ow_run alice issue 12 feat/x
    ((ow_rc == 1)) || fail "listing works: exited $ow_rc, not 1"
    [[ "$ow_err" == *"could not read volume codeo-alice-2bd806c9-12; nothing was touched"* ]] || fail "listing works: stderr was: $ow_err"
    ow_nothing_changed
    ow_setup volunreadable_ls
    ow_vol codeo-alice-2bd806c9-12 bob kbajpai/codeo feat/x
    : >"$ow_dir/volinspectfail"
    : >"$ow_dir/volslfail"
    ow_run alice issue 12 feat/x
    ((ow_rc == 1)) || fail "listing fails: exited $ow_rc, not 1"
    [[ "$ow_err" == *"could not read volume codeo-alice-2bd806c9-12; nothing was touched"* ]] || fail "listing fails: stderr was: $ow_err"
    ow_nothing_changed
}

unreadable_container_is_refused() {
    ow_setup ctrunreadable
    echo running >"$ow_dir/state"
    : >"$ow_dir/inspectfail"
    : >"$ow_dir/psfail"
    ow_run alice issue 12 feat/x --rebuild
    ((ow_rc == 1)) || fail "listing fails: exited $ow_rc, not 1"
    [[ "$ow_err" == *"could not read the state of codeo-alice-2bd806c9-12; nothing was touched"* ]] || fail "listing fails: stderr was: $ow_err"
    ow_nothing_changed
    ow_setup ctrunreadable_listed
    echo running >"$ow_dir/state"
    : >"$ow_dir/inspectfail"
    echo codeo-alice-2bd806c9-12 >"$ow_dir/psnames"
    ow_run alice issue 12 feat/x --rebuild
    ((ow_rc == 1)) || fail "name listed: exited $ow_rc, not 1"
    [[ "$ow_err" == *"could not read the state of codeo-alice-2bd806c9-12; nothing was touched"* ]] || fail "name listed: stderr was: $ow_err"
    ow_nothing_changed
}

owner_is_the_github_login() {
    ow_setup login
    STUB_OSUSER=someoneelse ow_run Bob.Smith issue 12 feat/x
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    local line
    line=$(ow_run_line)
    [[ "$line" == *"--name codeo-bob-smith-365b77fb-12 "* ]] || fail "name: $line"
    [[ "$line" == *"--label codeo.owner=Bob.Smith "* ]] || fail "label: $line"
}

# A container labelled alice, the caller bob: refused, whatever CODEO_OWNER says.
owner_env_is_not_a_bypass() {
    ow_setup envbypass
    echo running >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-bob-81b637d8-12"
    CODEO_OWNER=alice ow_run bob shell 12
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    [[ "$ow_err" == *"codeo-bob-81b637d8-12 belongs to alice; nothing was touched (pass --override \"<words>\" to act on it anyway)"* ]] || fail "stderr was: $ow_err"
    [[ "$(grep -c 'note: CODEO_OWNER is ignored' <<<"$ow_err")" == 1 ]] || fail "not exactly one CODEO_OWNER note: $ow_err"
    ow_only_reads || fail "a mutating docker call ran: $(<"$ow_dir/calls")"
}

override_requires_words() {
    ow_setup nowords
    echo running >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-bob-81b637d8-12"
    ow_run bob shell 12 --override ""
    ((ow_rc == 2)) || fail "empty words: exited $ow_rc, not 2"
    ow_run bob shell 12 --override
    ((ow_rc == 2)) || fail "no words: exited $ow_rc, not 2"
    ow_run bob issue 12 feat/x --rebuild --override "   "
    ((ow_rc == 2)) || fail "blank words: exited $ow_rc, not 2"
    ow_only_reads || fail "docker was used: $(<"$ow_dir/calls")"
}

override_acts_and_records() {
    ow_setup acts
    OW_TRACK=1
    echo running >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-bob-81b637d8-12"
    ow_run bob issue 12 feat/x --rebuild --override "alice is out"
    ((ow_rc == 0)) || fail "rebuild exited $ow_rc: $ow_err"
    [[ "$(grep -c '^track override ' "$ow_dir/calls")" == 1 ]] || fail "not one record: $(<"$ow_dir/calls")"
    grep -qx 'track override 12 alice alice is out' "$ow_dir/calls" || fail "record: $(<"$ow_dir/calls")"
    local rec first
    rec=$(grep -n '^track override ' "$ow_dir/calls" | head -n 1 | cut -d: -f1)
    first=$(grep -n '^\(build\|rm\|run\|start\|volume create\) ' "$ow_dir/calls" | head -n 1 | cut -d: -f1)
    ((rec < first)) || fail "the record is not before the first mutating call: $(<"$ow_dir/calls")"
    ow_setup acts_shell
    echo running >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-bob-81b637d8-12"
    ow_run bob shell 12 --override "alice is out"
    ((ow_rc == 0)) || fail "shell exited $ow_rc: $ow_err"
    grep -qx 'track override 12 alice alice is out' "$ow_dir/calls" || fail "shell record: $(<"$ow_dir/calls")"
    ow_setup acts_failed
    echo stopped >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-bob-81b637d8-12"
    STUB_TRACK_RC=3 ow_run bob shell 12 --override "alice is out"
    ((ow_rc == 1)) || fail "failed record: exited $ow_rc, not 1"
    if grep -Eq '^(run|rm|start|build|volume create) |^exec ' "$ow_dir/calls"; then fail "failed record, but docker changed something: $(<"$ow_dir/calls")"; fi
    ow_setup acts_notracker
    echo stopped >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-bob-81b637d8-12"
    OW_TRACK='' ow_run bob shell 12 --override "alice is out"
    ((ow_rc == 1)) || fail "no tracker: exited $ow_rc, not 1"
    if grep -Eq '^(run|rm|start|build) ' "$ow_dir/calls"; then fail "no tracker, but docker changed something"; fi
    OW_TRACK=''
}

no_login_refuses() {
    ow_setup nologin
    echo running >"$ow_dir/state"
    ow_run '' shell 12
    ((ow_rc == 1)) || fail "exited $ow_rc, not 1"
    [[ "$ow_err" == *"cannot tell who you are: gh could not answer. Sign in with gh auth login; on a macOS host reached over ssh the token must not sit in the locked login keychain (gh auth login --insecure-storage)"* ]] || fail "stderr was: $ow_err"
    [[ "$(<"$ow_dir/calls")" == info ]] || fail "docker calls were: $(<"$ow_dir/calls")"
}

container_made_before_owners_is_refused_with_the_inspect_hint() {
    ow_setup oldname
    echo missing >"$ow_dir/state.codeo-bob-smith-365b77fb-12"
    echo missing >"$ow_dir/state.codeo-bob-smith-12"
    echo running >"$ow_dir/state.codeo-12"
    ow_run Bob.Smith shell 12
    ((ow_rc == 1)) || fail "unlabelled: exited $ow_rc, not 1"
    [[ "$ow_err" == *"$(no_owner_line codeo-12)"* ]] || fail "unlabelled stderr: $ow_err"
    ow_nothing_changed
    if grep -q '^exec ' "$ow_dir/calls"; then fail "unlabelled: exec ran: $(<"$ow_dir/calls")"; fi
    ow_setup oldname_login
    echo missing >"$ow_dir/state.codeo-bob-smith-365b77fb-12"
    echo missing >"$ow_dir/state.codeo-bob-smith-12"
    echo running >"$ow_dir/state.codeo-12"
    echo bob.smith >"$ow_dir/owner.codeo-12"
    ow_run Bob.Smith shell 12
    ((ow_rc == 0)) || fail "labelled with the login: exited $ow_rc: $ow_err"
    ow_setup oldname_foreign
    echo missing >"$ow_dir/state.codeo-bob-smith-365b77fb-12"
    echo missing >"$ow_dir/state.codeo-bob-smith-12"
    echo running >"$ow_dir/state.codeo-12"
    echo dave >"$ow_dir/owner.codeo-12"
    ow_run Bob.Smith shell 12
    ((ow_rc == 1)) || fail "foreign label: exited $ow_rc, not 1"
    [[ "$ow_err" == *"no container codeo-bob-smith-365b77fb-12"* ]] || fail "foreign label stderr: $ow_err"
    ow_nothing_changed
    if grep -q '^exec ' "$ow_dir/calls"; then fail "foreign label: exec ran: $(<"$ow_dir/calls")"; fi
}

# owner_is_mine_of <file> <label> <login> <osuser>: the exit status of owner_is_mine <label> in <file> for the caller <login>, whose OS user is <osuser>.
owner_is_mine_of() {
    local file=$1 label=$2 login=$3 osu=$4 d="$scratch/oim"
    mkdir -p "$d"
    printf '#!/bin/bash\necho "%s"\n' "$login" >"$d/gh"
    printf '#!/bin/bash\necho "%s"\n' "$osu" >"$d/id"
    chmod +x "$d/gh" "$d/id"
    ln -sf "$(command -v tr)" "$d/tr"
    PATH="$d" CODEO_OWNER='' "$bash_abs" -c 'die() { echo "$*" >&2; exit 1; }; eval "$1"; eval "$2"; eval "$3"; owner_is_mine "$4"' _ \
        "$(fn_body owner_raw "$file")" "$(fn_body owner_slug "$file")" "$(fn_body owner_is_mine "$file")" "$label" >/dev/null 2>&1
}

a_label_naming_the_os_user_is_not_mine() {
    local f rc
    for f in "$script" "$repo/.devcontainer/codeo"; do
        rc=0
        owner_is_mine_of "$f" carol bob carol || rc=$?
        ((rc != 0)) || fail "${f##*/}: a label naming the OS user counted as mine"
    done
}

owner_is_mine_ignores_case() {
    local f rc
    for f in "$script" "$repo/.devcontainer/codeo"; do
        rc=0
        owner_is_mine_of "$f" Alice alice bob || rc=$?
        ((rc == 0)) || fail "${f##*/}: Alice was not mine for the login alice"
    done
}

# login_from_serve: the option codeo serve passes takes the login from serve.conf, never from gh; without it gh is asked; with
# it and no recorded login the launcher refuses before docker.
login_from_serve() {
    ow_setup fromserve
    mkdir -p "$ow_dir/codeo"
    printf 'repo_url=x\nowner=alice\n' >"$ow_dir/codeo/serve.conf"
    ow_run '' issue 12 feat/x --login-from-serve
    ((ow_rc == 0)) || fail "exited $ow_rc: $ow_err"
    [[ "$(ow_run_line)" == *"--name codeo-alice-2bd806c9-12 "* ]] || fail "no run of codeo-alice-2bd806c9-12: $(<"$ow_dir/calls")"
    ow_setup fromserve_gh
    mkdir -p "$ow_dir/codeo"
    printf 'owner=alice\n' >"$ow_dir/codeo/serve.conf"
    ow_run bob issue 12 feat/x
    ((ow_rc == 0)) || fail "without the option: exited $ow_rc: $ow_err"
    [[ "$(ow_run_line)" == *"--name codeo-bob-81b637d8-12 "* ]] || fail "without the option gh is not used: $(<"$ow_dir/calls")"
    ow_setup fromserve_none
    ow_run bob issue 12 feat/x --login-from-serve
    ((ow_rc == 1)) || fail "no record: exited $ow_rc, not 1"
    [[ "$ow_err" == *"no login recorded: run codeo serve install"* ]] || fail "no record stderr: $ow_err"
    [[ ! -s "$ow_dir/calls" ]] || fail "no record: docker was used: $(<"$ow_dir/calls")"
    ow_setup fromserve_bad
    mkdir -p "$ow_dir/codeo"
    printf 'owner=a b\n' >"$ow_dir/codeo/serve.conf"
    ow_run bob issue 12 feat/x --login-from-serve
    ((ow_rc == 1)) || fail "bad record: exited $ow_rc, not 1"
    [[ ! -s "$ow_dir/calls" ]] || fail "bad record: docker was used: $(<"$ow_dir/calls")"
}

home_has_no_override() {
    ow_setup homenoov
    ow_run bob home --override "x"
    ((ow_rc == 2)) || fail "home: exited $ow_rc, not 2"
    ow_run bob shell home --override "x"
    ((ow_rc == 2)) || fail "shell home: exited $ow_rc, not 2"
    ow_only_reads || fail "docker was used: $(<"$ow_dir/calls")"
}

# credentials_in_the_repo_url_never_reach_a_label_or_a_message: three spellings of a url with credentials, each run with
# a failing git ls-remote and then a failing build and a failing in-container clone: no secret in stdout, stderr or a label.
credentials_in_the_repo_url_never_reach_a_label_or_a_message() {
    local url n=0 stage
    for url in 'https://alice:s3cr3t@github.com/o/n.git' 'https://s3cr3t@github.com/o/n.git' 'https://alice:s3@cr3t@github.com/o/n.git'; do
        for stage in build clone; do
            n=$((n + 1))
            ow_setup "creds$n"
            printf '#!/bin/bash\nexit 1\n' >"$ow_dir/bin/git"
            chmod +x "$ow_dir/bin/git"
            printf '%s\n' "$url" >"$ow_dir/errurl"
            if [[ "$stage" == build ]]; then : >"$ow_dir/buildfail"; else : >"$ow_dir/clonefail"; fi
            ow_rc=0
            env -u CODEO_CONTEXT -u CODEO_CHECKOUT -u STUB_LOGIN STUB_LOGIN=alice CODEO_REPO_URL="$url" TMPDIR="$ow_dir/tmp" \
                CODEO_TRACK=/nonexistent PATH="$ow_dir/bin" HOME="$ow_dir" GIT_CONFIG_GLOBAL="$ow_dir/gitconfig" \
                "$bash_abs" "$ow_dir/s/codeo-container.sh" issue 7 feat/7-x >"$ow_dir/out" 2>"$ow_dir/err" || ow_rc=$?
            ((ow_rc != 0)) || fail "$stage/$url: the run did not fail"
            grep -q 'unable to access\|failed to fetch' "$ow_dir/err" || fail "$stage/$url: no tool error relayed: $(cat "$ow_dir/err")"
            if grep -q 's3cr3t\|cr3t@' "$ow_dir/out" "$ow_dir/err"; then fail "$stage/$url: a credential reached the output: $(cat "$ow_dir/out" "$ow_dir/err")"; fi
            if grep -q 's3cr3t\|cr3t@' <(grep -o -- '--label [^ ]*' "$ow_dir/calls"); then fail "$stage/$url: a credential reached a label"; fi
        done
    done
}

two_distinct_24char_prefix_logins_produce_distinct_slugs() {
    local a b c d
    a=$(run_fn "$script" owner_slug 'aaaaaaaaaaaaaaaaaaaaaaaa-one')
    b=$(run_fn "$script" owner_slug 'aaaaaaaaaaaaaaaaaaaaaaaa-two')
    [[ -n "$a" && -n "$b" && "$a" != "$b" ]] || fail "24-char prefix logins collided: '$a' vs '$b'"
    ((${#a} <= 24 && ${#b} <= 24)) || fail "slug exceeds 24 chars: '$a' (${#a}), '$b' (${#b})"
    c=$(run_fn "$script" owner_slug 'alice_bob')
    d=$(run_fn "$script" owner_slug 'alice-bob')
    [[ -n "$c" && -n "$d" && "$c" != "$d" ]] || fail "underscore vs hyphen logins collided: '$c' vs '$d'"
}

credential_volumes_verify_owner_label_before_mount() {
    # Foreign-owned gh volume is refused before docker run
    ow_setup credforeign
    ow_vol codeo-gh-alice-2bd806c9 bob '' ''
    ow_run alice issue 12 feat/x
    ((ow_rc == 1)) || fail "foreign cred vol exited $ow_rc, not 1"
    [[ "$ow_err" == *"credential volume codeo-gh-alice-2bd806c9 belongs to bob, not alice; refusing to mount"* ]] || fail "stderr: $ow_err"
    if grep -q '^run ' "$ow_dir/calls"; then fail "docker run executed despite foreign cred volume"; fi

    # Unlabelled gemini volume is refused before docker run
    ow_setup credunlabelled
    ow_vol codeo-gemini-alice-2bd806c9 '' '' ''
    ow_run alice issue 12 feat/x
    ((ow_rc == 1)) || fail "unlabelled cred vol exited $ow_rc, not 1"
    [[ "$ow_err" == *"credential volume codeo-gemini-alice-2bd806c9 has no codeo.owner label; refusing to mount"* ]] || fail "stderr: $ow_err"
    if grep -q '^run ' "$ow_dir/calls"; then fail "docker run executed despite unlabelled cred volume"; fi

    # Foreign-owned home-git volume is refused on home
    ow_setup credhomeforeign
    ow_vol codeo-home-git-alice-2bd806c9 eve '' ''
    ow_run alice home
    ((ow_rc == 1)) || fail "foreign home-git vol exited $ow_rc, not 1"
    [[ "$ow_err" == *"credential volume codeo-home-git-alice-2bd806c9 belongs to eve, not alice; refusing to mount"* ]] || fail "stderr: $ow_err"
    if grep -q '^run ' "$ow_dir/calls"; then fail "docker run executed despite foreign home-git volume"; fi
}

override_rebuild_and_shell_protect_credentials() {
    # 1. rebuild --override mounts the CALLER's (bob's) credential volumes and labels the container bob, never alice.
    ow_setup ovrebuildcred
    OW_TRACK=1
    echo running >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-bob-81b637d8-12"
    ow_vol codeo-bob-81b637d8-12 alice kbajpai/codeo feat/x
    ow_run bob issue 12 feat/x --rebuild --override "alice is out"
    ((ow_rc == 0)) || fail "rebuild --override exited $ow_rc: $ow_err"
    local line
    line=$(ow_run_line)
    [[ "$line" == *"-v codeo-gh-bob-81b637d8:/home/dev/.config/gh -v codeo-git-bob-81b637d8:/home/dev/.config/git -v codeo-gemini-bob-81b637d8:/home/dev/.gemini "* ]] ||
        fail "rebuild --override did not mount caller bob's credential volumes: $line"
    [[ "$line" == *"--label codeo.owner=bob "* ]] || fail "rebuilt container not labelled for caller bob: $line"
    [[ "$line" != *"codeo-gh-alice"* && "$line" != *"codeo-git-alice"* && "$line" != *"codeo-gemini-alice"* ]] ||
        fail "alice's credential volumes leaked into rebuild: $line"

    # 2. shell --override refuses when the container mounts another owner's credential volume (and touches nothing).
    ow_setup ovshellcred
    OW_TRACK=1
    echo running >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-bob-81b637d8-12"
    echo '/workspaces=volume:codeo-bob-81b637d8-12 /home/dev/.config/gh=volume:codeo-gh-alice-2bd806c9' >"$ow_dir/mount.codeo-bob-81b637d8-12"
    ow_vol codeo-gh-alice-2bd806c9 alice '' ''
    ow_run bob shell 12 --override "alice is out"
    ((ow_rc == 1)) || fail "shell --override into foreign-cred container exited $ow_rc, not 1"
    [[ "$ow_err" == *"refusing to enter codeo-bob-81b637d8-12 with --override"* && "$ow_err" == *"codeo-gh-alice-2bd806c9"* && "$ow_err" == *"--rebuild --override"* ]] ||
        fail "unexpected stderr: $ow_err"
    if grep -Eq '^(exec|start|track override) ' "$ow_dir/calls"; then fail "shell --override ran mutating/track call: $(<"$ow_dir/calls")"; fi

    # 3. open --override also refuses when the container mounts another owner's credential volume.
    ow_setup ovopencred
    OW_TRACK=1
    echo running >"$ow_dir/state"
    echo alice >"$ow_dir/owner.codeo-bob-81b637d8-12"
    echo '/workspaces=volume:codeo-bob-81b637d8-12 /home/dev/.gemini=volume:codeo-gemini-alice-2bd806c9' >"$ow_dir/mount.codeo-bob-81b637d8-12"
    ow_vol codeo-gemini-alice-2bd806c9 alice '' ''
    ow_code
    CODEO_CODE="$ow_dir/code" ow_run bob open 12 --override "alice is out"
    ((ow_rc == 1)) || fail "open --override into foreign-cred container exited $ow_rc, not 1"
    [[ "$ow_err" == *"refusing to enter codeo-bob-81b637d8-12 with --override"* && "$ow_err" == *"codeo-gemini-alice-2bd806c9"* ]] ||
        fail "unexpected open stderr: $ow_err"
    if grep -Eq '^(exec|start|code|track override) ' "$ow_dir/calls"; then fail "open --override ran mutating/track call: $(<"$ow_dir/calls")"; fi
    OW_TRACK=''
}

build_logs_redact_tokens_headers_and_pem_keys() {
    ow_setup logredact
    printf 'Authorization: Bearer supersecret123 ghp_ABCDEF1234567890 api_key="mysecretkey"\n-----BEGIN RSA PRIVATE KEY-----\nMIIEowIBAAKCAQEAsecretkeymaterial\n-----END RSA PRIVATE KEY-----\n' >"$ow_dir/errurl"
    : >"$ow_dir/buildfail"
    ow_run alice issue 7 feat/7-x
    ((ow_rc != 0)) || fail "build did not fail"
    if grep -qE 'supersecret123|ghp_ABCDEF1234567890|mysecretkey|MIIEowIBAAKCAQEAsecretkeymaterial' "$ow_dir/out" "$ow_dir/err"; then
        fail "secret leaked into build output: $(<"$ow_dir/err")"
    fi
    grep -q '<redacted>' "$ow_dir/err" || fail "redacted marker missing: $(<"$ow_dir/err")"
}

cases=(an_image_with_matching_labels_is_reused an_image_of_another_owner_is_rebuilt an_image_of_another_repository_is_rebuilt an_unlabelled_image_is_rebuilt a_built_image_carries_both_labels names_carry_the_owner two_users_two_names owner_is_sanitised labels_on_run no_owner_dies legacy_is_found fresh_volume_is_created_labeled own_volume_of_another_repository_is_not_ask_yourself foreign_volume_is_not_reused other_repo_volume_is_not_reused other_branch_volume_is_not_reused volume_refusal_names_removal_only_for_the_callers_own override_volume_refusal_does_not_say_it_is_yours own_volume_is_reused unlabeled_volume_is_refused_even_when_rebuilding no_value_owner_is_no_owner failed_label_read_is_refused rebuild_builds_before_it_removes failed_build_keeps_the_container refused_volume_keeps_the_container_on_rebuild rebuild_of_another_owners_container_is_refused shell_of_another_owners_container_is_refused open_of_another_owners_container_is_refused open_override_is_recorded_before_the_launch another_repos_container_is_refused unlabeled_container_is_refused owner_is_mine_ignores_case_on_a_real_container labelled_legacy_of_another_owner_is_not_picked_up another_owners_legacy_home_does_not_block_home legacy_labelled_for_the_caller_in_another_case_is_chosen helper_parity failed_owner_read_is_refused failed_legacy_owner_read_is_refused unreadable_volume_is_refused unreadable_container_is_refused owner_is_the_github_login owner_env_is_not_a_bypass override_requires_words override_acts_and_records no_login_refuses container_made_before_owners_is_refused_with_the_inspect_hint a_label_naming_the_os_user_is_not_mine owner_is_mine_ignores_case login_from_serve home_has_no_override owner_slug_is_ascii_whatever_the_locale every_tr_in_the_owner_helpers_runs_under_lc_all_c repo_id_gives_one_label_for_equivalent_spellings repo_id_of_another_host_keeps_the_host sandbox_repo_norm_agrees_with_repo_id redact_url_drops_userinfo credentials_in_the_repo_url_never_reach_a_label_or_a_message two_distinct_24char_prefix_logins_produce_distinct_slugs credential_volumes_verify_owner_label_before_mount override_rebuild_and_shell_protect_credentials build_logs_redact_tokens_headers_and_pem_keys)
for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
