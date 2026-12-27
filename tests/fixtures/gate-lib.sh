#!/usr/bin/env bash
# Sourced by tests/gate*.test.sh. Never run. Builds the scratch world a gate.sh test needs and runs the
# script in it.
#
#   gate_setup [<gate-json>]   makes $scratch/origin.git (bare), $work (a clone on main with
#                              .codeo/config.json; <gate-json> is the value of its "gate" key, none when
#                              omitted), the stubs gh, ssh and sleep in $stubs (each logs its arguments to
#                              $stubs/<name>.log; sleep succeeds; ssh is described at its definition), and sets PATH to the stubs plus a mirror of
#                              the system programs. Needs $scratch (a directory the caller removes).
#   gate_config [<gate-json>]  rewrites $work/.codeo/config.json
#   gate_run <args...>         runs $gate_bin (scripts/gate.sh of the plugin under test, unless gate_stub_review
#                              switched it) in $work; sets out, err (stdout, stderr) and rc
#   gate_stub_review [<findings-json>]  runs the gate from a scratch copy of scripts/ and lib/ ($scratch/root, so
#                              $gate_bin changes) whose scripts/review.sh is a stub: it appends "REVIEW <script> <cwd>
#                              <args>" to $GATE_LOG, prints the given document (default: no findings) and exits with
#                              $REVIEW_EXIT (default 0; 10-15 also print a "codeo: agy not run:" line on stderr). When
#                              $REVIEW_READY is set it touches that file and waits on the fifo $REVIEW_FIFO first.
#                              Like the real review.sh it takes its settings from the working tree's
#                              .codeo/config.json: it appends "<review.agy.command> plans=<plansDir committed at
#                              HEAD>" to $GATE_LOG-config, and when that command is an executable file it prints
#                              that program's output (standing for the agy it would start) instead of the given
#                              document. No test ever starts a real agy.
#   gh_calls                   prints the gh stub's log (one call per line)
#   gh_solo <n>                sets PR <n> to reviewDecision REVIEW_REQUIRED and writes $GH_STATE/bypass-* files
#                              under which the solo admin bypass holds (collaborators, rules, rulesets, branch,
#                              check-runs, status, threads, rollup); the gh stub answers those reads with them, and
#                              with HTTP 403 when a file is absent
#   gh_solo_threads <bool>     rewrites $GH_STATE/bypass-threads with one review thread, resolved as given
#   gate_pr <n> [file=content|-file|link->target...]  commits a PR branch on origin/main with those files (-file
#                              removes one, link->target makes a symbolic link), pushes it to
#                              refs/pull/<n>/head of the scratch origin and gives the gh stub an OPEN,
#                              non-draft, same-repository PR <n> by user "dev" (permission "write")
#   gh_pr_edit <n> <jq-filter>  edits the stub's JSON for PR <n> (e.g. '.isDraft=true')
#   gh_queue <n>:<createdAt>...  sets what `gh pr list` prints (in the order given); a merge or a label removal
#                              takes that PR out of it; the file $GH_STATE/list-fail makes the read fail
#   gh_perm <login> <permission|fail>  sets the answer of the permission read
#   (the base commit holds stub gates scripts/qc-verdict.sh, scripts/containers.sh, tools/shellcheck.sh,
#   tests/run.sh and tests/mac-check.sh (the last also writes the marker file mac-ran in its directory) logging to $GATE_LOG; a PR adds FAIL_<QC_VERDICT|CONTAINERS|SHELLCHECK|TESTS|MAC> to fail one)
#   (pr merge fails with "Head branch was modified" when --match-head-commit is not the stub PR's headRefOid, or
#   with the text of $GH_STATE/merge-fail when it exists; the text of $GH_STATE/merge-fail-once fails only the first
#   call; a fifo $GH_STATE/merge-block makes it touch $GH_STATE/merge-blocked and wait for a line; pr comment appends each body to
#   $GH_STATE/comments-<n> and fails when $GH_STATE/comment-fail exists; pr edit fails when $GH_STATE/edit-fail exists)
#   gh_comments <n>            prints the bodies of the comments posted on PR <n>
#   gh_writes                  the logged gh calls that write (pr merge, edit, comment; not commit statuses)
#   gh_statuses                one "<sha> <state> <description>" line per commit status write attempted; the gh stub fails
#                              a write of state S with "gh: forbidden (HTTP 403)" when $GH_STATE/status-fail-S exists,
#                              and with a fifo $GH_STATE/status-block-S it touches $GH_STATE/status-blocked and waits
#   assert_eq, assert_contains, assert_lacks   count failures in $failures; $case_desc names the case
#
# Needs $plugin_root set by the caller.
# shellcheck disable=SC2154,SC2034  # plugin_root and scratch come from the caller; out, err, rc are read by it
# shellcheck source=system-mirror.sh
source "$plugin_root/tests/fixtures/system-mirror.sh"
# shellcheck source=path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}
assert_contains() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack != *"$needle"* ]]; then
        echo "FAIL: $case_desc — $label: [$haystack] does not contain [$needle]"
        failures=$((failures + 1))
    fi
}
assert_lacks() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack == *"$needle"* ]]; then
        echo "FAIL: $case_desc — $label: [$haystack] contains [$needle]"
        failures=$((failures + 1))
    fi
}

gate_default_suites='[{"name":"containers","paths":["**"],"build":"true","test":"bash scripts/containers.sh --check","runner":"host","parallel":false},{"name":"shellcheck","paths":["**"],"preflight":"bash tools/shellcheck.sh --check-host","build":"true","test":"bash tools/shellcheck.sh","runner":"host","parallel":false},{"name":"tests","paths":["**"],"build":"true","test":"bash tests/run.sh","runner":"host","parallel":false},{"name":"mac","paths":["**"],"build":"true","test":"bash tests/mac-check.sh","runner":"macos","parallel":false}]'

gate_config() {
    local gate=${1:-} suites=${2:-$gate_default_suites}
    {
        printf '{"schema":1,"repo":{"owner":"o","name":"r"},"baseBranch":"main","suites":%s' "$suites"
        [[ -z $gate ]] || printf ',"gate":%s' "$gate"
        printf '}\n'
    } >"$work/.codeo/config.json"
}

# gate_make_plugin_root: create a scratch copy of the plugin (scripts/ and lib/) with a stub qc-verdict.sh
# that logs "QC_VERDICT <script> <cwd> <args>" to $GATE_LOG (failing when FAIL_QC_VERDICT exists in cwd).
gate_make_plugin_root() {
    rm -rf "$scratch/root"
    mkdir -p "$scratch/root"
    cp -R "$plugin_root/scripts" "$plugin_root/lib" "$scratch/root/"
    cat >"$scratch/root/scripts/qc-verdict.sh" <<'QCSTUB'
#!/usr/bin/env bash
echo "QC_VERDICT $0 $PWD $*" >>"$GATE_LOG"
if [[ -e FAIL_QC_VERDICT ]]; then
    echo "log line from QC_VERDICT"
    code=$(cat FAIL_QC_VERDICT)
    exit "${code:-1}"
fi
exit 0
QCSTUB
    chmod +x "$scratch/root/scripts/qc-verdict.sh"
    gate_bin=$scratch/root/scripts/gate.sh
}

gate_setup() {
    export GIT_CONFIG_GLOBAL="$scratch/gitconfig" GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
    export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
    : >"$GIT_CONFIG_GLOBAL"
    unset CODEO_GATE_MAC_HOST CODEO_GATE_LINUX_HOST CODEO_PROJECT_ROOT
    rm -rf "$scratch/work" "$scratch/origin.git" "$scratch/stubs" "$scratch/ghstate" "$scratch/root" "$scratch/xdg"
    gate_make_plugin_root
    unset REVIEW_EXIT REVIEW_READY REVIEW_FIFO
    work=$scratch/work
    stubs=$scratch/stubs
    mkdir -p "$stubs"
    local name
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >>"%s/sleep.log"\nexit 0\n' "$stubs" >"$stubs/sleep"
    chmod +x "$stubs/sleep"
    # ssh logs its arguments (one line), exits with $SSH_EXIT without running anything when that is set, and
    # otherwise runs the last argument (the remote command) with sh -c, here, in a scratch HOME and TMPDIR
    # ($stubs/remote/home, $stubs/remote/tmp), stdin passed through. $SSH_STREAM_COPY names a file that gets a
    # copy of stdin; $FAKE_OLD_BASH names a directory put first on the remote PATH. With $SSH_DETACH set the remote
    # command is a session of its own (not in the caller's process group, never sent a signal) and reads stdin
    # through a pipe this stub feeds: killing the stub ends that pipe, which is all a real sshd does when the
    # connection goes away (it makes no pty, so it does not signal the command).
    cat >"$stubs/ssh" <<'SSHSTUB'
#!/usr/bin/env bash
here=$(cd "$(dirname "$0")" && pwd)
printf '%s\n' "$*" >>"$here/ssh.log"
[[ -z ${SSH_EXIT:-} ]] || exit "$SSH_EXIT"
last=${!#}
mkdir -p "$here/remote/home" "$here/remote/tmp"
export HOME=$here/remote/home TMPDIR=$here/remote/tmp
[[ -z ${REMOTE_PATH:-} ]] || PATH=$REMOTE_PATH
[[ -z ${FAKE_OLD_BASH:-} ]] || PATH=$FAKE_OLD_BASH:$PATH
# stdin reaches the command through a fifo, and the command's end ends the stub at once (a real ssh returns
# when the command does, whatever stdin still holds open); a TERM to the stub closes the fifo, which is the
# remote's EOF
fifo=$here/ssh-stdin.$$
mkfifo "$fifo"
exec 3<&0 # (a background command would get /dev/null as its stdin)
if [[ -n ${SSH_STREAM_COPY:-} ]]; then tee "$SSH_STREAM_COPY" <&3 >"$fifo" & else cat <&3 >"$fifo" & fi
catpid=$!
trap 'kill "$catpid" 2>/dev/null; rm -f "$fifo"' EXIT
trap 'exit 143' INT TERM
if [[ -n ${SSH_DETACH:-} ]]; then
    setsid --wait sh -c "$last" <"$fifo" &
else
    sh -c "$last" <"$fifo" &
fi
rpid=$!
printf '%s\n' "$rpid" >>"$here/ssh-remote.pids"
wait "$rpid"
SSHSTUB
    chmod +x "$stubs/ssh"
    # gh answers pr view and the permission read from files under $GH_STATE, and logs every call
    export GH_STATE=$scratch/ghstate
    mkdir -p "$GH_STATE"
    cat >"$stubs/gh" <<'GHSTUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$(dirname "$0")/gh.log"
gh_bypass() {
    if [[ -x $GH_STATE/on-bypass-$1 ]]; then
        "$GH_STATE/on-bypass-$1"
    fi
    [[ -f $GH_STATE/bypass-$1 ]] || { echo "gh: forbidden (HTTP 403)" >&2; exit 1; }
    cat "$GH_STATE/bypass-$1"
    exit 0
}
case "$1 $2" in
    "api graphql")
        case "$*" in
            *reviewThreads*) gh_bypass threads ;;
            *statusCheckRollup*) gh_bypass rollup ;;
        esac
        ;;
    "api --paginate")
        case ${3%%\?*} in
            repos/*/collaborators) gh_bypass collaborators ;;
            repos/*/rules/branches/*) gh_bypass rules ;;
            repos/*/check-runs) gh_bypass check-runs ;;
            repos/*/commits/*/status) gh_bypass status ;;
        esac
        ;;
    "api repos"*)
        case $2 in
            repos/*/rulesets/*) gh_bypass "ruleset-${2##*/}" ;;
            repos/*/branches/*/protection) gh_bypass protection ;;
            repos/*/branches/*) gh_bypass branch ;;
        esac
        ;;
esac
gh_unqueue() {
    [[ -f $GH_STATE/list.json ]] || return 0
    jq -c --argjson n "$1" 'map(select(.number != $n))' "$GH_STATE/list.json" >"$GH_STATE/list.tmp" &&
        mv "$GH_STATE/list.tmp" "$GH_STATE/list.json"
}
case "$1 $2" in
    "pr view")
        target=$3
        if [[ $* == *"reviewDecision,headRefOid,baseRefName"* ]]; then
            if [[ -x $GH_STATE/on-bypass-pr ]]; then
                "$GH_STATE/on-bypass-pr" "$target"
            fi
            if [[ -f $GH_STATE/bypass-pr-fail ]]; then
                echo "gh: Internal Server Error (HTTP 500)" >&2
                exit 1
            fi
        fi
        if [[ ! -f $GH_STATE/pr-$target.json && -f $GH_STATE/branch-${target//\//_}.num ]]; then
            target=$(<"$GH_STATE/branch-${target//\//_}.num")
        fi
        [[ -f $GH_STATE/pr-$target.json ]] || exit 1
        filter=
        for ((i = 1; i <= $#; i++)); do
            [[ ${!i} == --jq ]] && j=$((i + 1)) && filter=${!j}
        done
        if [[ -n $filter ]]; then
            jq -r "$filter" "$GH_STATE/pr-$target.json"
        else
            cat "$GH_STATE/pr-$target.json"
        fi
        ;;
    "api --paginate")
        endpoint=$3
        if [[ $endpoint == repos/*/issues/*/events* ]]; then
            n=${endpoint#*/issues/}
            n=${n%%/events*}
            if [[ -f $GH_STATE/events-fail-$n || -f $GH_STATE/events-fail ]]; then
                echo "gh: Internal Server Error (HTTP 500)" >&2
                exit 1
            fi
            if [[ -f $GH_STATE/events-$n.json ]]; then
                cat "$GH_STATE/events-$n.json"
            else
                # Default: the queue label(s) on this PR (plus ready-to-merge) were applied by dev (or $GH_STATE/labeler-$n).
                actor=$(cat "$GH_STATE/labeler-$n" 2>/dev/null || echo dev)
                jq -cn --arg a "$actor" --arg l "${GH_QUEUE_LABEL:-ready-to-merge}" \
                    '[{event:"labeled",label:{name:$l},actor:{login:$a}}]'
                if [[ -f $GH_STATE/pr-$n.json ]]; then
                    jq -c --arg a "$actor" '[(.labels // [])[] | {event:"labeled",label:{name:.name},actor:{login:$a}}]' "$GH_STATE/pr-$n.json"
                fi
            fi
        else
            echo '[]'
        fi
        ;;
    "api repos"*)
        if [[ $2 == */collaborators/*/permission ]]; then
            login=${2#*/collaborators/}
            login=${login%/permission}
            login=${login//%5B/[}
            login=${login//%5D/]}
            p=$(cat "$GH_STATE/perm-$login" 2>/dev/null || echo write)
            if [[ $p == fail ]]; then
                exit 1
            elif [[ $p == 404 ]]; then
                echo "gh: Not Found (HTTP 404)" >&2
                exit 1
            fi
            printf '%s\n' "$p"
        elif [[ $2 == */issues/*/events* ]]; then
            n=${2#*/issues/}
            n=${n%%/events*}
            if [[ -f $GH_STATE/events-fail-$n || -f $GH_STATE/events-fail ]]; then
                echo "gh: Internal Server Error (HTTP 500)" >&2
                exit 1
            fi
            if [[ -f $GH_STATE/events-$n.json ]]; then
                cat "$GH_STATE/events-$n.json"
            else
                actor=$(cat "$GH_STATE/labeler-$n" 2>/dev/null || echo dev)
                jq -cn --arg a "$actor" --arg l "${GH_QUEUE_LABEL:-ready-to-merge}" \
                    '[{event:"labeled",label:{name:$l},actor:{login:$a}}]'
            fi
        else
            echo '{}'
        fi
        ;;
    "pr merge")
        n=$3
        shift 3
        want=
        while (($#)); do
            [[ $1 == --match-head-commit ]] && want=$2
            shift
        done
        if [[ -p $GH_STATE/merge-block ]]; then
            if [[ -f $GH_STATE/merge-lands-before-block ]]; then
                jq '.state="MERGED"' "$GH_STATE/pr-$n.json" >"$GH_STATE/pr-$n.tmp" && mv "$GH_STATE/pr-$n.tmp" "$GH_STATE/pr-$n.json"
            fi
            : >"$GH_STATE/merge-blocked"
            read -r -t 60 _ <>"$GH_STATE/merge-block"
        fi
        if [[ -f $GH_STATE/merge-fail-once ]]; then
            cat "$GH_STATE/merge-fail-once" >&2
            rm -f "$GH_STATE/merge-fail-once"
            exit 1
        fi
        if [[ -f $GH_STATE/merge-fail ]]; then
            # merge-lands: the merge happened and a later step failed (deleting the branch, say)
            if [[ -f $GH_STATE/merge-lands ]]; then
                jq '.state="MERGED"' "$GH_STATE/pr-$n.json" >"$GH_STATE/pr-$n.tmp" && mv "$GH_STATE/pr-$n.tmp" "$GH_STATE/pr-$n.json"
            fi
            cat "$GH_STATE/merge-fail" >&2
            exit 1
        fi
        if [[ $want != "$(jq -r .headRefOid "$GH_STATE/pr-$n.json")" ]]; then
            echo "GraphQL: Head branch was modified. Review and try the merge again. (mergePullRequest)" >&2
            exit 1
        fi
        gh_unqueue "$n"
        ;;
    "pr list")
        [[ ! -f $GH_STATE/list-fail ]] || exit 1
        cat "$GH_STATE/list.json" 2>/dev/null || echo '[]'
        ;;
    "api -X")
        if [[ $3 == POST && $4 == repos/*/statuses/* ]]; then
            sha=${4##*/}
            state= desc=
            for a in "$@"; do
                case $a in
                    state=*) state=${a#state=} ;;
                    description=*) desc=${a#description=} ;;
                esac
            done
            printf '%s %s %s\n' "$sha" "$state" "$desc" >>"$(dirname "$0")/gh-statuses.log"
            if [[ -p $GH_STATE/status-block-$state ]]; then
                : >"$GH_STATE/status-blocked"
                read -r -t 60 _ <>"$GH_STATE/status-block-$state"
            fi
            if [[ -f $GH_STATE/status-fail-$state ]]; then
                if [[ -s $GH_STATE/status-fail-$state ]]; then
                    cat "$GH_STATE/status-fail-$state" >&2
                else
                    echo "gh: forbidden (HTTP 403)" >&2
                fi
                exit 1
            fi
            exit 0
        fi
        if [[ $3 == POST && $4 == repos/*/issues/*/labels ]]; then
            body=$(cat)
            printf '%s\n' "$body" >>"$(dirname "$0")/gh-body.log"
            [[ ! -f $GH_STATE/edit-fail ]] || exit 1
            n=${4#*/issues/}
            n=${n%%/labels}
            if [[ -f $GH_STATE/pr-$n.json ]]; then
                jq --argjson add "$body" '.labels = ((.labels // []) + ($add.labels | map({name: .})))' \
                    "$GH_STATE/pr-$n.json" >"$GH_STATE/pr-$n.tmp" && mv "$GH_STATE/pr-$n.tmp" "$GH_STATE/pr-$n.json"
            fi
            exit 0
        fi
        if [[ $3 == DELETE && $4 == repos/*/issues/*/labels/* ]]; then
            if [[ -f $GH_STATE/delete-404 ]]; then
                echo "gh: Label does not exist (HTTP 404)" >&2
                exit 1
            fi
            [[ ! -f $GH_STATE/edit-fail ]] || exit 1
            n=${4#*/issues/}
            n=${n%%/labels/*}
            gh_unqueue "$n"
            exit 0
        fi
        exit 0
        ;;
    "pr edit")
        # fails when $GH_STATE/edit-fail exists; edit-projectcards simulates gh 2.46 Projects (classic) deprecation
        if [[ -f $GH_STATE/edit-projectcards ]]; then
            echo "GraphQL: Projects (classic) is being deprecated (repository.pullRequest.projectCards)" >&2
            exit 1
        fi
        [[ ! -f $GH_STATE/edit-fail ]] || exit 1
        for a in "$@"; do
            [[ $a == --remove-label ]] && gh_unqueue "$3"
        done
        exit 0
        ;;
    "pr comment")
        n=$3
        shift 3
        bfile=
        while (($#)); do
            [[ $1 == --body-file ]] && bfile=$2 && cat "$2" >>"$GH_STATE/comments-$n" && echo "=====" >>"$GH_STATE/comments-$n"
            shift
        done
        [[ ! -f $GH_STATE/comment-fail ]] || exit 1
        if [[ -n $bfile && -f $GH_STATE/pr-$n.json ]]; then
            jq --rawfile b "$bfile" '.comments = ((.comments // []) + [{author: {login: "dev"}, body: $b}])' "$GH_STATE/pr-$n.json" >"$GH_STATE/pr-$n.tmp" &&
                mv "$GH_STATE/pr-$n.tmp" "$GH_STATE/pr-$n.json"
        fi
        ;;
    *) exit 0 ;;
esac
GHSTUB
    chmod +x "$stubs/gh"
    # the mirror is slow to build, so it is built once per scratch directory
    [[ -d $scratch/mirror ]] || system_mirror "$scratch/mirror"
    gate_path="$stubs:$scratch/mirror"
    git init -q --bare -b main "$scratch/origin.git"
    git clone -q "$scratch/origin.git" "$work" 2>/dev/null
    git -C "$work" checkout -q -b main 2>/dev/null || true
    mkdir -p "$work/.codeo"
    gate_config "${1:-}" "${2:-$gate_default_suites}"
    echo base >"$work/README"
    # stub gates: each logs "<name> <script> <cwd> <args>" to $GATE_LOG and fails (with the exit status the
    # marker file holds, 1 when empty) when FAIL_<GATE> exists in its working directory
    export GATE_LOG=$scratch/gate.log
    : >"$GATE_LOG"
    rm -f "$GATE_LOG-config"
    local gname gpath
    for gname in QC_VERDICT:scripts/qc-verdict.sh CONTAINERS:scripts/containers.sh SHELLCHECK:tools/shellcheck.sh TESTS:tests/run.sh MAC:tests/mac-check.sh; do
        gpath=${gname#*:}
        mkdir -p "$work/$(dirname "$gpath")"
        cat >"$work/$gpath" <<STUB
#!/usr/bin/env bash
$(if [[ ${gname%%:*} == SHELLCHECK ]]; then
    cat <<'SC'
if [[ "${1:-}" == --pin ]]; then echo "${GATE_PIN:-}"; exit 0; fi
if [[ "${1:-}" == --check-host ]]; then
    if ! command -v shellcheck >/dev/null 2>&1; then
        echo "shellcheck is not installed" >&2
        exit 1
    fi
    if [[ "${GATE_PIN:-}" =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
        inst=$(shellcheck --version 2>/dev/null | tr -d '\r' | awk '$1 == "version:" && !seen { print $2; seen=1 }')
        if [[ "$inst" != "$GATE_PIN" ]]; then
            echo "shellcheck ${inst:-unknown} is installed but tools/shellcheck.sh pins $GATE_PIN" >&2
            exit 1
        fi
    fi
    exit 0
fi
SC
fi)
echo "${gname%%:*} \$0 \$PWD \$*" >>"$GATE_LOG"
$([[ ${gname%%:*} != MAC ]] || echo 'echo ran >mac-ran')
if [[ -e FAIL_${gname%%:*} ]]; then
    echo "log line from ${gname%%:*}"
    code=\$(cat FAIL_${gname%%:*})
    exit "\${code:-1}"
fi
exit 0
STUB
    done
    git -C "$work" add -A
    git -C "$work" commit -q -m base
    git -C "$work" push -q origin main 2>/dev/null
}

gate_run() {
    out=$(cd "$work" && PATH="$gate_path" bash "$gate_bin" "$@" 2>"$scratch/err") && rc=0 || rc=$?
    err=$(<"$scratch/err")
}

gate_stub_review() {
    local doc=${1-'{"summary":"nothing to report","findings":[]}'}
    export CODEO_CROSS_ENGINE=1
    [[ -d $scratch/root ]] || gate_make_plugin_root
    printf '%s' "$doc" >"$scratch/review.json"
    export REVIEW_JSON=$scratch/review.json
    cat >"$scratch/root/scripts/review.sh" <<'REVIEWSTUB'
#!/usr/bin/env bash
echo "REVIEW $0 $PWD $*" >>"$GATE_LOG"
cfg_cmd=$(jq -r '.review.agy.command // ""' .codeo/config.json 2>/dev/null || true)
cfg_plans=$(git show HEAD:.codeo/config.json 2>/dev/null | jq -r '.plansDir // ""' 2>/dev/null || true)
echo "$cfg_cmd plans=$cfg_plans" >>"$GATE_LOG-config"
if [[ -n ${REVIEW_READY:-} ]]; then
    : >"$REVIEW_READY"
    read -r -t 60 _ <>"$REVIEW_FIFO"
fi
if [[ -n $cfg_cmd && $cfg_cmd != */* && $cfg_cmd != agy ]] && command -v "$cfg_cmd" >/dev/null 2>&1; then
    "$cfg_cmd"
elif [[ $cfg_cmd == /* && -x $cfg_cmd ]]; then
    "$cfg_cmd"
else
    cat "$REVIEW_JSON"
fi
code=${REVIEW_EXIT:-0}
if ((code >= 10 && code <= 15)); then
    echo "codeo: agy not run: stub cause — stub detail" >&2
fi
exit "$code"
REVIEWSTUB
    gate_bin=$scratch/root/scripts/gate.sh
}

gh_calls() {
    cat "$stubs/gh.log" 2>/dev/null || true
}

gate_pr() {
    local n=$1 kv sha
    shift
    git -C "$work" checkout -q -b "pr-$n" main
    if (($# == 0)); then
        echo "pr $n" >"$work/pr-$n.txt"
    fi
    for kv in "$@"; do
        if [[ $kv == -* ]]; then
            git -C "$work" rm -q -f -- "${kv#-}"
        elif [[ $kv == *'->'* ]]; then
            mkdir -p "$work/$(dirname "${kv%%->*}")"
            rm -f "$work/${kv%%->*}"
            ln -s "${kv#*->}" "$work/${kv%%->*}"
        else
            mkdir -p "$work/$(dirname "${kv%%=*}")"
            rm -f "$work/${kv%%=*}"
            printf '%s\n' "${kv#*=}" >"$work/${kv%%=*}"
        fi
    done
    git -C "$work" add -A
    git -C "$work" commit -q -m "pr $n"
    sha=$(git -C "$work" rev-parse HEAD)
    git -C "$work" push -q origin "HEAD:refs/pull/$n/head" 2>/dev/null
    git -C "$work" checkout -q main
    git -C "$work" branch -q -D "pr-$n"
    mkdir -p "$GH_STATE"
    jq -n --argjson n "$n" --arg sha "$sha" '{number:$n,state:"OPEN",isDraft:false,baseRefName:"main",
        headRefOid:$sha,isCrossRepository:false,author:{login:"dev"},labels:[],comments:[]}' >"$GH_STATE/pr-$n.json"
}

gh_pr_edit() {
    local n=$1 filter=$2
    jq "$filter" "$GH_STATE/pr-$n.json" >"$GH_STATE/pr-$n.tmp"
    mv "$GH_STATE/pr-$n.tmp" "$GH_STATE/pr-$n.json"
}

gh_perm() {
    printf '%s\n' "$2" >"$GH_STATE/perm-$1"
}

gh_labeler() {
    printf '%s\n' "$2" >"$GH_STATE/labeler-$1"
}

gh_events() {
    printf '%s\n' "$2" >"$GH_STATE/events-$1.json"
}

gh_solo_threads() {
    printf '{"data":{"repository":{"pullRequest":{"reviewThreads":{"pageInfo":{"hasNextPage":false,"endCursor":"c"},"nodes":[{"isResolved":%s}]}}}}}\n' "$1" >"$GH_STATE/bypass-threads"
}

gh_solo() {
    local n=$1 sha
    gh_pr_edit "$n" '.reviewDecision="REVIEW_REQUIRED"'
    sha=$(jq -r .headRefOid "$GH_STATE/pr-$n.json")
    echo '[{"login":"dev","type":"User","permissions":{"push":true}}]' >"$GH_STATE/bypass-collaborators"
    echo '[{"type":"pull_request","ruleset_id":1,"parameters":{"required_approving_review_count":1}},{"type":"required_status_checks","ruleset_id":2,"parameters":{"required_status_checks":[{"context":"codeo/gate"}]}}]' >"$GH_STATE/bypass-rules"
    echo '{"rules":[{"type":"pull_request","parameters":{"required_approving_review_count":1}}],"bypass_actors":[{"actor_id":5}],"current_user_can_bypass":"pull_requests_only"}' >"$GH_STATE/bypass-ruleset-1"
    echo '{"rules":[{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"codeo/gate"}]}}],"bypass_actors":[],"current_user_can_bypass":"never"}' >"$GH_STATE/bypass-ruleset-2"
    echo '{"protection":{"enabled":false,"required_status_checks":{"contexts":[],"checks":[]}}}' >"$GH_STATE/bypass-branch"
    echo '{"check_runs":[]}' >"$GH_STATE/bypass-check-runs"
    echo '{"statuses":[]}' >"$GH_STATE/bypass-status"
    printf '{"data":{"repository":{"pullRequest":{"commits":{"nodes":[{"commit":{"oid":"%s","statusCheckRollup":null}}]}}}}}\n' "$sha" >"$GH_STATE/bypass-rollup"
    gh_solo_threads true
}

gh_comments() {
    cat "$GH_STATE/comments-$1" 2>/dev/null || true
}

gh_writes() {
    gh_calls | grep -E '^(pr (merge|edit|comment)|api -X (POST|DELETE))' | grep -vE '^api -X POST repos/[^ ]+/statuses/' || true
}

gh_statuses() {
    cat "$stubs/gh-statuses.log" 2>/dev/null || true
}

gh_queue() {
    local item first=1
    {
        printf '['
        for item in "$@"; do
            ((first)) || printf ','
            first=0
            printf '{"number":%s,"createdAt":"%s"}' "${item%%:*}" "${item#*:}"
        done
        printf ']\n'
    } >"$GH_STATE/list.json"
}
