#!/usr/bin/env bash
# Exercises `claim.sh` — the create-only branch push that claims an issue — against real scratch git repos:
# the first push claims, the second on the same name is refused (a descendant of origin's tip
# included) and names the first pusher and what the branch carries, and a network failure is exit 1.
# The resume modes (--stash-live, --resume) are covered below the create-only cases.
# No network, no real git config: "origin" is a scratch repo reached by a local path.
#
#   claim.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
claim="$plugin_root/scripts/claim.sh"

export GIT_COMMITTER_NAME="Claim Test" GIT_COMMITTER_EMAIL="claim-test@example.com"
export GIT_AUTHOR_NAME="Claim Test" GIT_AUTHOR_EMAIL="claim-test@example.com"

scratch_root=$(mktemp -d)
cleanup() { rm -rf "$scratch_root"; }
trap cleanup EXIT
export HOME="$scratch_root/home"
mkdir -p "$HOME"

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
        echo "FAIL: $case_desc — $label: want substring [$needle] in [$haystack]"
        failures=$((failures + 1))
    fi
}
assert_not_contains() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack == *"$needle"* ]]; then
        echo "FAIL: $case_desc — $label: unwanted substring [$needle] in [$haystack]"
        failures=$((failures + 1))
    fi
}

fresh_origin() {
    local dir
    dir=$(mktemp -d "$scratch_root/origin.XXXXXX")
    git -C "$dir" -c init.defaultBranch=main init -q
    # Every push into this origin makes receive-pack start a detached `git maintenance run --auto`,
    # whose repack deletes loose objects while a later local clone is hardlinking them ("fatal:
    # failed to copy file"). It is the origin's own config that counts: receive-pack drops the
    # caller's GIT_CONFIG_* environment.
    git -C "$dir" config gc.auto 0
    git -C "$dir" config maintenance.auto false
    git -C "$dir" config receive.autogc false
    echo placeholder > "$dir/README.md"
    git -C "$dir" add README.md
    git -C "$dir" commit -q -m init
    printf '%s' "$dir"
}

clone_of() {
    local dir
    dir=$(mktemp -d "$scratch_root/clone.XXXXXX")
    git clone -q "$1" "$dir"
    printf '%s' "$dir"
}

# worktree_for <clone> <branch> <issue> <author-name> <author-email>: a worktree on <branch> off
# origin/main carrying .codeo/<issue>/init.md, committed by that author.
worktree_for() {
    local clone=$1 branch=$2 issue=$3 name=$4 email=$5 wt
    wt=$(mktemp -d "$scratch_root/wt.XXXXXX")
    rmdir "$wt"
    git -C "$clone" worktree add -q --no-track "$wt" -b "$branch" origin/main
    mkdir -p "$wt/.codeo/$issue"
    printf '| | |\n|---|---|\n| Issue | https://example.com/issues/%s — title |\n' "$issue" > "$wt/.codeo/$issue/init.md"
    git -C "$wt" add .codeo
    GIT_AUTHOR_NAME=$name GIT_AUTHOR_EMAIL=$email git -C "$wt" commit -q -m "docs: dossier for #$issue"
    printf '%s' "$wt"
}

# claim.sh reads the base branch from the config of the project it runs in; the repos it is
# pointed at (-C) are scratch ones, so the project is a repo of its own.
project=$(mktemp -d "$scratch_root/project.XXXXXX")
git -C "$project" init -q
mkdir -p "$project/.codeo"
printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}\n' > "$project/.codeo/config.json"

# Stub gh for claim.sh --release ownership and merged-PR checks.
gh_stub_bin="$scratch_root/gh-stub"
mkdir -p "$gh_stub_bin"
cat > "$gh_stub_bin/gh" <<'GHSTUB'
#!/usr/bin/env bash
[[ ${1:-} == api ]] || exit 1
shift
query= path=
while (($#)); do
    case $1 in
        -q) query=$2; shift 2 ;;
        -X|--method|-f|-F) shift 2 ;;
        -*) shift ;;
        *) path=$1; shift ;;
    esac
done
case $path in
    user)
        [[ ${CLAIM_WHOAMI:-alice} != FAIL ]] || exit 1
        json=$(printf '{"login":"%s","type":"%s"}' "${CLAIM_WHOAMI:-alice}" "${CLAIM_WHOAMI_TYPE:-User}") ;;
    repos/*/pulls)
        if [[ ${CLAIM_PR_MERGED:-0} == 1 ]]; then
            json='[{"number":99,"html_url":"https://example.com/pull/99","state":"closed","merged_at":"2026-12-25T00:00:00Z","merge_commit_sha":"abc","head":{"sha":"def"},"base":{"ref":"main"}}]'
        else
            json='[]'
        fi ;;
    repos/*/pulls/*/reviews)
        json='[]' ;;
    *) exit 1 ;;
esac
if [[ -n $query ]]; then jq -rc "$query" <<<"$json"; else printf '%s\n' "$json"; fi
GHSTUB
chmod +x "$gh_stub_bin/gh"

status=0 out= err=
run_claim() {
    local errfile
    errfile=$(mktemp "$scratch_root/err.XXXXXX")
    status=0
    out=$(cd "$project" && PATH="$gh_stub_bin:$PATH" bash "$claim" "$@" 2>"$errfile") || status=$?
    err=$(cat "$errfile")
}

o=$(fresh_origin)
a=$(clone_of "$o"); b=$(clone_of "$o")
a_wt=$(worktree_for "$a" feat/x 42 "Engineer A" a@example.com)
b_wt=$(worktree_for "$b" feat/x 42 "Engineer B" b@example.com)

case_desc="first push claims"
run_claim 42 feat/x "$a_wt" alice
assert_eq "exit" 0 "$status"
assert_contains "claimed" "claim: #42 claimed feat/x" "$out"
a_tip=$(git -C "$o" rev-parse feat/x)
assert_eq "origin has A's tip" "$(git -C "$a_wt" rev-parse HEAD)" "$a_tip"

case_desc="second push on the same name is refused and names the first pusher"
run_claim 42 feat/x "$b_wt" alice
assert_eq "exit" 2 "$status"
assert_contains "names the claim" "claim: #42 is already claimed by alice on feat/x, since " "$err"
assert_eq "origin unchanged" "$a_tip" "$(git -C "$o" rev-parse feat/x)"
assert_eq "one stderr line is the refusal" 1 "$(grep -c 'already claimed' <<<"$err")"

case_desc="a descendant of origin's tip is refused too (no fast-forward claim)"
git -C "$b_wt" reset -q --hard "$a_tip"
echo more > "$b_wt/more.txt"
git -C "$b_wt" add more.txt
git -C "$b_wt" commit -q -m "one more"
run_claim 42 feat/x "$b_wt" alice
assert_eq "exit" 2 "$status"
assert_eq "origin unchanged" "$a_tip" "$(git -C "$o" rev-parse feat/x)"

case_desc="another issue's dossier"
o2=$(fresh_origin)
c1=$(clone_of "$o2"); c2=$(clone_of "$o2")
c1_wt=$(worktree_for "$c1" feat/y 43 "Engineer C" c@example.com)
c2_wt=$(worktree_for "$c2" feat/y 42 "Engineer B" b@example.com)
run_claim 43 feat/y "$c1_wt" alice
assert_eq "first exit" 0 "$status"
run_claim 42 feat/y "$c2_wt" alice
assert_eq "exit" 2 "$status"
assert_contains "names the other issue" "it carries #43's dossier" "$err"
assert_not_contains "not a resume" "init.md" "$err"

case_desc="a branch with no dossier"
o3=$(fresh_origin)
d1=$(clone_of "$o3"); d2=$(clone_of "$o3")
git -C "$d1" push -q origin HEAD:refs/heads/feat/z
d2_wt=$(worktree_for "$d2" feat/z 42 "Engineer B" b@example.com)
run_claim 42 feat/z "$d2_wt" alice
assert_eq "exit" 2 "$status"
assert_contains "says so" "it carries no dossier" "$err"

case_desc="a network failure is exit 1, not 2"
o4=$(fresh_origin)
e=$(clone_of "$o4")
e_wt=$(worktree_for "$e" feat/n 42 "Engineer A" a@example.com)
git -C "$e_wt" remote set-url origin "$scratch_root/does-not-exist"
run_claim 42 feat/n "$e_wt" alice
assert_eq "exit" 1 "$status"
assert_not_contains "not a refusal" "already exists" "$err"

# --- resume mode (--stash-live, --resume) ----------------------------------------------------

# stashed_branch <origin> <branch> <issue>: pushes <branch> carrying .codeo/<issue>/init.md and,
# in a later commit, a close.md whose ## Outcome carries a stash heading.
stashed_branch() {
    local origin=$1 branch=$2 issue=$3 c
    c=$(clone_of "$origin")
    git -C "$c" checkout -q -b "$branch" origin/main
    mkdir -p "$c/.codeo/$issue"
    printf '| | |\n|---|---|\n| Issue | https://example.com/issues/%s — title |\n\n## Log\n\n- initialized: branch %s\n' "$issue" "$branch" > "$c/.codeo/$issue/init.md"
    git -C "$c" add .codeo
    git -C "$c" commit -q -m "docs: init for #$issue"
    stash_commit "$c" "$issue"
    git -C "$c" push -q origin "$branch"
}

# stash_commit <clone> <issue>: commits, on the clone's HEAD, a close.md whose ## Outcome carries the
# next "### Round <n> — stashed" heading (n counts the headings already there).
stash_commit() {
    local c=$1 issue=$2 f n
    f="$c/.codeo/$issue/close.md"
    [[ -f $f ]] || printf '## Outcome\n\n' > "$f"
    n=$(( $(grep -cE '^### Round [0-9]+ — stashed$' "$f" || true) + 1 ))
    printf '### Round %s — stashed\n\nparked, see the notes\n\n' "$n" >> "$f"
    git -C "$c" add .codeo
    git -C "$c" commit -q -m "docs: close for #$issue"
}

# resume_wt <clone> <branch> <issue> <name> <email>: fetches, makes a worktree on <branch> at
# origin/<branch>, appends a dated resumed: line under ## Log in init.md and commits it as that author.
resume_wt() {
    local clone=$1 branch=$2 issue=$3 name=$4 email=$5 wt
    git -C "$clone" fetch -q origin
    wt=$(mktemp -d "$scratch_root/rwt.XXXXXX")
    rmdir "$wt"
    git -C "$clone" worktree add -q --no-track -B "$branch" "$wt" "origin/$branch"
    printf -- '- 2026-10-01 — resumed: by %s after the stash of 2026-10-01\n' "$name" >> "$wt/.codeo/$issue/init.md"
    git -C "$wt" add ".codeo/$issue/init.md"
    GIT_AUTHOR_NAME=$name GIT_AUTHOR_EMAIL=$email git -C "$wt" commit -q -m "docs: resumed #$issue"
    printf '%s' "$wt"
}

ro=$(fresh_origin)
stashed_branch "$ro" feat/s 42
a=$(clone_of "$ro"); b=$(clone_of "$ro")
git -C "$a" fetch -q origin; git -C "$b" fetch -q origin
seen=$(git -C "$a" rev-parse origin/feat/s)
a_wt=$(resume_wt "$a" feat/s 42 "Engineer A" a@example.com)
b_wt=$(resume_wt "$b" feat/s 42 "Engineer B" b@example.com)

case_desc="a stash is live before any resume"
run_claim --stash-live 42 feat/s "$a"; assert_eq "exit" 0 "$status"
assert_contains "says live" "claim: #42's stash is live" "$out"

case_desc="first resume claims against the tip it saw"
run_claim --resume 42 feat/s "$a_wt" "$seen" alice; assert_eq "exit" 0 "$status"
assert_contains "resumed" "claim: #42 resumed feat/s" "$out"
assert_eq "origin has A's resume" "$(git -C "$a_wt" rev-parse HEAD)" "$(git -C "$ro" rev-parse feat/s)"
a_tip=$(git -C "$ro" rev-parse feat/s)

case_desc="a simultaneous second resume is refused and names the first"
run_claim --resume 42 feat/s "$b_wt" "$seen" alice; assert_eq "exit" 2 "$status"
assert_contains "says resumed" "was resumed since" "$err"
assert_contains "names the resumer" "resumed: by Engineer A" "$err"
assert_eq "origin unchanged" "$a_tip" "$(git -C "$ro" rev-parse feat/s)"

case_desc="a resume that fetched after the winner, still expecting the old tip, is refused"
git -C "$b_wt" reset -q --hard "$a_tip"
echo more > "$b_wt/more.txt"
git -C "$b_wt" add more.txt
git -C "$b_wt" commit -q -m "one more"
run_claim --resume 42 feat/s "$b_wt" "$seen" alice; assert_eq "exit" 2 "$status"
assert_contains "says resumed" "was resumed since" "$err"
assert_contains "names the resumer" "resumed: by Engineer A" "$err"
assert_eq "origin unchanged" "$a_tip" "$(git -C "$ro" rev-parse feat/s)"

case_desc="after a resume the stash is spent"
git -C "$b" fetch -q origin
run_claim --stash-live 42 feat/s "$b"; assert_eq "exit" 3 "$status"
assert_contains "names who" "already resumed — 2026-10-01 — resumed: by Engineer A" "$out"

case_desc="a second stash makes it live again"
git -C "$a_wt" reset -q --hard "$a_tip"
stash_commit "$a_wt" 42
git -C "$a_wt" push -q origin feat/s
git -C "$b" fetch -q origin
run_claim --stash-live 42 feat/s "$b"; assert_eq "exit" 0 "$status"
assert_contains "says live" "claim: #42's stash is live" "$out"

case_desc="a branch with no close.md has no stash"
ro2=$(fresh_origin)
n1=$(clone_of "$ro2")
n1_wt=$(worktree_for "$n1" feat/q 42 "Engineer A" a@example.com)
git -C "$n1_wt" push -q origin feat/q
git -C "$n1" fetch -q origin
run_claim --stash-live 42 feat/q "$n1"; assert_eq "exit" 3 "$status"
assert_contains "says none" "claim: #42 has no stash" "$out"

case_desc="a missing branch is exit 1"
run_claim --stash-live 42 feat/nope "$n1"; assert_eq "exit" 1 "$status"

case_desc="a tip moved by something other than a resume"
ro3=$(fresh_origin)
stashed_branch "$ro3" feat/m 42
m=$(clone_of "$ro3"); m2=$(clone_of "$ro3")
m_seen=$(git -C "$m" rev-parse origin/feat/m)
m_wt=$(resume_wt "$m" feat/m 42 "Engineer B" b@example.com)
git -C "$m2" checkout -q -b feat/m origin/feat/m
echo plan > "$m2/.codeo/42/plan.md"
git -C "$m2" add .codeo/42/plan.md
GIT_AUTHOR_NAME="Engineer C" GIT_AUTHOR_EMAIL=c@example.com git -C "$m2" commit -q -m "docs: plan"
git -C "$m2" push -q origin feat/m
run_claim --resume 42 feat/m "$m_wt" "$m_seen" alice; assert_eq "exit" 2 "$status"
assert_contains "moved" "moved since" "$err"
assert_contains "names pusher" "pushed by Engineer C <c@example.com>" "$err"
assert_not_contains "not a resume" "was resumed" "$err"

case_desc="a network failure on a resume is exit 1"
git -C "$m_wt" remote set-url origin "$scratch_root/does-not-exist"
run_claim --resume 42 feat/m "$m_wt" "$m_seen" alice; assert_eq "exit" 1 "$status"
assert_not_contains "not a refusal" "resumed by" "$err"

# resume_wt_from <clone> <branch> <name> <email> <dir>: like resume_wt, but the dossier sits at
# .codeo/<dir> (an archived one) and the commit touches its close.md.
resume_wt_from() {
    local clone=$1 branch=$2 name=$3 email=$4 dir=$5 wt
    git -C "$clone" fetch -q origin
    wt=$(mktemp -d "$scratch_root/rwt.XXXXXX")
    rmdir "$wt"
    git -C "$clone" worktree add -q --no-track -B "$branch" "$wt" "origin/$branch"
    printf 'seen by %s\n' "$name" >> "$wt/.codeo/$dir/close.md"
    git -C "$wt" add .codeo
    GIT_AUTHOR_NAME=$name GIT_AUTHOR_EMAIL=$email git -C "$wt" commit -q -m "docs: touch"
    printf '%s' "$wt"
}

# commit_all <clone> <message>: stages .codeo and commits.
commit_all() { git -C "$1" add .codeo; git -C "$1" commit -q -m "$2"; }

# dossier_branch <origin> <branch> <issue>: a clone on <branch> off main with init.md committed.
dossier_branch() {
    local c
    c=$(clone_of "$1")
    git -C "$c" checkout -q -b "$2" origin/main
    mkdir -p "$c/.codeo/$3"
    printf '| | |\n|---|---|\n| Issue | https://example.com/issues/%s — title |\n\n## Log\n\n- initialized: branch %s\n' "$3" "$2" > "$c/.codeo/$3/init.md"
    commit_all "$c" "docs: init"
    printf '%s' "$c"
}

# --- --carries ---------------------------------------------------------------------------------

case_desc="--carries: this issue's init.md is exit 0"
co=$(fresh_origin); c=$(dossier_branch "$co" feat/c 42); git -C "$c" push -q origin feat/c
d=$(clone_of "$co"); git -C "$d" checkout -q -b feat/d origin/main
mkdir -p "$d/.codeo/done/42"; echo x > "$d/.codeo/done/42/init.md"
commit_all "$d" "docs: archived"; git -C "$d" push -q origin feat/d
e=$(clone_of "$co"); git -C "$e" checkout -q -b feat/e origin/main
mkdir -p "$e/src"; echo x > "$e/src/x.txt"
git -C "$e" add src; git -C "$e" commit -q -m "feat: x"; git -C "$e" push -q origin feat/e
r=$(clone_of "$co"); git -C "$r" fetch -q origin
run_claim --carries 42 feat/c "$r"; assert_eq "exit" 0 "$status"
assert_contains "names it" "claim: feat/c carries #42's init.md (| Issue | https://example.com/issues/42" "$out"
case_desc="--carries: another issue's dossier is a collision, exit 2, naming #M and the remedy"
run_claim --carries 43 feat/c "$r"; assert_eq "exit" 2 "$status"
assert_contains "names the other" "it carries #42's dossier (| Issue | https://example.com/issues/42" "$out"
assert_contains "remedy" "claim: feat/c carries #42's dossier, not #43's — rename or delete it on origin" "$out"
assert_not_contains "no title advice" "derives the same branch name" "$out"
assert_not_contains "no hand-push claim" "pushed by hand" "$out"
assert_not_contains "no retitle there" "retitle" "$out"
case_desc="--carries: an archived dossier still names its issue"
run_claim --carries 43 feat/d "$r"; assert_eq "exit" 2 "$status"; assert_contains "done/" "#42's dossier" "$out"
case_desc="--carries: only the issue's own archived dossier says it has been through close"
run_claim --carries 42 feat/d "$r"; assert_eq "exit" 2 "$status"
assert_contains "own" "claim: feat/d carries only #42's own archived dossier — #42 has already been through close; finish or verify it with close in its container, and retitle #42 only for an issue reopened after its merge" "$out"
assert_not_contains "old remedy" "start a new branch name by retitling" "$out"
assert_not_contains "no collision wording" "derives the same branch name" "$out"
case_desc="--carries: no dossier"
run_claim --carries 43 feat/e "$r"; assert_eq "exit" 2 "$status"
assert_contains "none" "it carries no dossier" "$out"; assert_contains "remedy" "is not a pipeline branch" "$out"
assert_not_contains "no retitle there" "retitle" "$out"
assert_contains "same remedy as the header" "rename or delete it on origin" "$out"
case_desc="claim.sh header: the Known-limit sentence offers no retitling remedy"
header_hit=$(grep -c 'retitling is the right remedy\|whose title derives' "$claim" || true)
assert_eq "stale retitle remedy in header" 0 "$header_hit"
case_desc="--carries: a missing branch is exit 1"
run_claim --carries 43 feat/none "$r"; assert_eq "exit" 1 "$status"

case_desc="--carries: a branch merged into main with a merge commit and left behind says so"
# main is checked out in the non-bare scratch origin and this case pushes to it.
mo=$(fresh_origin); git -C "$mo" config receive.denyCurrentBranch ignore
m=$(clone_of "$mo"); git -C "$m" checkout -q -b feat/m origin/main
mkdir -p "$m/.codeo/done/42"
printf '| | |\n|---|---|\n| Issue | https://example.com/issues/42 — title |\n' > "$m/.codeo/done/42/init.md"
commit_all "$m" "docs: archived"; git -C "$m" push -q origin feat/m
git -C "$m" checkout -q main
git -C "$m" merge -q --no-ff feat/m -m "Merge pull request #1 from feat/m"; git -C "$m" push -q origin main
mr=$(clone_of "$mo"); git -C "$mr" fetch -q origin
run_claim --carries 42 feat/m "$mr"; assert_eq "exit" 2 "$status"
assert_contains "merged" "it was merged into main and left behind" "$out"
assert_contains "remedy" "claim: #42 has already been through close — delete feat/m on origin" "$out"
assert_not_contains "not no-dossier" "carries no dossier" "$out"
assert_not_contains "not own-archived" "own archived dossier" "$out"
assert_not_contains "not bare" "it is bare" "$out"

case_desc="--carries: a squash-merged branch left behind is still the own-archived dossier"
# main is checked out in the non-bare scratch origin and this case pushes to it.
sqo=$(fresh_origin); git -C "$sqo" config receive.denyCurrentBranch ignore
sq=$(clone_of "$sqo"); git -C "$sq" checkout -q -b feat/sq origin/main
mkdir -p "$sq/.codeo/done/42"
printf '| | |\n|---|---|\n| Issue | https://example.com/issues/42 — title |\n' > "$sq/.codeo/done/42/init.md"
commit_all "$sq" "docs: archived"; git -C "$sq" push -q origin feat/sq
git -C "$sq" checkout -q main
git -C "$sq" checkout -q feat/sq -- .codeo/done/42
git -C "$sq" commit -q -m "feat: squash of feat/sq"; git -C "$sq" push -q origin main
sqr=$(clone_of "$sqo"); git -C "$sqr" fetch -q origin
run_claim --carries 42 feat/sq "$sqr"; assert_eq "exit" 2 "$status"
assert_contains "own" "carries only #42's own archived dossier" "$out"
assert_not_contains "not merged-and-left" "left behind" "$out"

case_desc="--carries: a branch cut from main with nothing added and no archive of the issue is no dossier"
git -C "$mr" push -q origin origin/main:refs/heads/feat/n
git -C "$mr" fetch -q origin
run_claim --carries 43 feat/n "$mr"; assert_eq "exit" 2 "$status"
assert_contains "none" "it carries no dossier" "$out"
assert_not_contains "not merged-and-left" "left behind" "$out"

case_desc="--carries: a branch with its own commits and no dossier is no dossier even when main archived the issue"
git -C "$mr" checkout -q -b feat/z origin/main
mkdir -p "$mr/src"; echo x > "$mr/src/y.txt"
git -C "$mr" add src; git -C "$mr" commit -q -m "feat: y"; git -C "$mr" push -q origin feat/z
git -C "$mr" fetch -q origin
run_claim --carries 42 feat/z "$mr"; assert_eq "exit" 2 "$status"
assert_contains "none" "it carries no dossier" "$out"
assert_not_contains "not merged-and-left" "left behind" "$out"

case_desc="--carries: a branch cut from main with nothing added, for an issue main has archived, is bare, not merged"
git -C "$mr" push -q origin origin/main:refs/heads/feat/bare
git -C "$mr" fetch -q origin
run_claim --carries 42 feat/bare "$mr"; assert_eq "exit" 2 "$status"
assert_contains "bare" "it is bare — cut from main with nothing of its own, and main holds #42's archive" "$out"
assert_contains "remedy" "claim: #42 has already been through close — delete feat/bare on origin" "$out"
assert_not_contains "not merged-and-left" "merged into main and left behind" "$out"

case_desc="--carries: a bare branch is still bare when main's first-parent history is long (no SIGPIPE under pipefail)"
# rev-list's output must be far past what grep -q has read when it quits, or the pipe never takes SIGPIPE:
# measured, 6000 first-parent commits (~240 KB of shas) still passes and 8000 fails every run; 12000 is margin.
# The branch is cut from the TIP, so the match is the first line, early in the stream.
lo=$(fresh_origin); git -C "$lo" config receive.denyCurrentBranch ignore
l=$(clone_of "$lo")
body=$'| | |\n|---|---|\n| Issue | https://example.com/issues/42 — title |'
body_bytes=$(printf %s "$body" | wc -c)
{
    for i in $(seq 1 12000); do
        printf 'commit refs/heads/main\ncommitter t <t@example.com> %s +0000\ndata 2\nc\n' "$((1700000000 + i))"
        [ "$i" -eq 1 ] && printf 'from refs/remotes/origin/main\n'
        [ "$i" -eq 12000 ] && printf 'M 100644 inline .codeo/done/42/init.md\ndata %s\n%s\n' "$body_bytes" "$body"
    done
} | git -C "$l" fast-import --quiet
git -C "$l" push -q origin main
git -C "$l" push -q origin main:refs/heads/feat/long
lr=$(clone_of "$lo"); git -C "$lr" fetch -q origin
assert_eq "history is long" 1 "$([ "$(git -C "$lr" rev-list --first-parent --count origin/main)" -ge 12000 ] && echo 1 || echo 0)"
run_claim --carries 42 feat/long "$lr"; assert_eq "exit" 2 "$status"
assert_contains "bare" "it is bare — cut from main with nothing of its own, and main holds #42's archive" "$out"
assert_not_contains "not merged-and-left" "merged into main and left behind" "$out"

case_desc="a stash of an archived dossier is live (P7)"
po=$(fresh_origin)
p=$(dossier_branch "$po" feat/p 42)
printf '## Outcome\n\nPR opened\n' > "$p/.codeo/42/close.md"
commit_all "$p" "docs: close"
mkdir -p "$p/.codeo/done"
git -C "$p" mv .codeo/42 .codeo/done/42
commit_all "$p" "docs: archive"
git -C "$p" mv .codeo/done/42 .codeo/42
printf '### Round 2 — stashed\n\nparked\n' >> "$p/.codeo/42/close.md"
commit_all "$p" "docs: stash"
git -C "$p" push -q origin feat/p
run_claim --stash-live 42 feat/p "$p"; assert_eq "exit" 0 "$status"
assert_contains "says live" "is live" "$out"

case_desc="a close round after a resume does not revive the stash (P8)"
qo=$(fresh_origin)
stashed_branch "$qo" feat/r 42
q=$(clone_of "$qo")
q_wt=$(resume_wt "$q" feat/r 42 "Engineer A" a@example.com)
printf '### Round 3 — conflicts with main\n\nrebase needed\n' >> "$q_wt/.codeo/42/close.md"
commit_all "$q_wt" "docs: close round"
git -C "$q_wt" push -q origin feat/r
git -C "$q" fetch -q origin
run_claim --stash-live 42 feat/r "$q"; assert_eq "exit" 3 "$status"
assert_contains "spent" "already resumed" "$out"

case_desc="an abandoned workflow is exit 4 and names its round, not a stash (P8)"
ao=$(fresh_origin)
x=$(dossier_branch "$ao" feat/a 42)
printf '## Outcome\n\n### Round 2 — abandoned\n\nnot stashed — abandoned\n' > "$x/.codeo/42/close.md"
commit_all "$x" "docs: abandon"
git -C "$x" push -q origin feat/a
run_claim --stash-live 42 feat/a "$x"; assert_eq "exit" 4 "$status"
assert_contains "names the abandon" "claim: #42 was abandoned on " "$out"
assert_contains "names the round" "(close.md round 2)" "$out"

case_desc="prose saying stash without the heading is not a stash"
x=$(dossier_branch "$ao" feat/prose 42)
printf '## Outcome\n\nthe work was stashed\n' > "$x/.codeo/42/close.md"
commit_all "$x" "docs: prose"
git -C "$x" push -q origin feat/prose
run_claim --stash-live 42 feat/prose "$x"; assert_eq "exit" 3 "$status"
assert_contains "none" "has no stash" "$out"

case_desc="stash, resume, stash is live; a second resume spends it"
so=$(fresh_origin)
stashed_branch "$so" feat/t 42
s1=$(clone_of "$so")
s_wt=$(resume_wt "$s1" feat/t 42 "Engineer A" a@example.com)
stash_commit "$s_wt" 42
git -C "$s_wt" push -q origin feat/t
git -C "$s1" fetch -q origin
run_claim --stash-live 42 feat/t "$s1"; assert_eq "live exit" 0 "$status"
printf -- '- 2026-10-02 — resumed: by Engineer B after the stash of 2026-10-02\n' >> "$s_wt/.codeo/42/init.md"
commit_all "$s_wt" "docs: resumed again"
git -C "$s_wt" push -q origin feat/t
git -C "$s1" fetch -q origin
run_claim --stash-live 42 feat/t "$s1"; assert_eq "spent exit" 3 "$status"
assert_contains "last resume" "already resumed — 2026-10-02 — resumed: by Engineer B" "$out"

case_desc="a resume refused by an un-archive alone says moved, not resumed (minor 7)"
uo=$(fresh_origin)
u=$(dossier_branch "$uo" feat/u 42)
printf '### Round 1 — stashed\n\nparked\n' > "$u/.codeo/42/close.md"
mkdir -p "$u/.codeo/done"
git -C "$u" mv .codeo/42 .codeo/done/42
commit_all "$u" "docs: archived stash"
git -C "$u" push -q origin feat/u
u_seen=$(git -C "$u" rev-parse HEAD)
u2=$(clone_of "$uo")
u_wt=$(resume_wt_from "$u2" feat/u "Engineer B" b@example.com "done/42")
git -C "$u" mv .codeo/done/42 .codeo/42
commit_all "$u" "docs: un-archive"
git -C "$u" push -q origin feat/u
run_claim --resume 42 feat/u "$u_wt" "$u_seen" alice; assert_eq "exit" 2 "$status"
assert_contains "moved" "moved since" "$err"
assert_not_contains "not a resume" "resumed" "$err"

# --- --resume-line, and a tolerant stash heading ---------------------------------------

# run_dated <args…>: run_claim, bracketed by the UTC date before and after (M5: a run across
# midnight UTC may print either).
before= after=
run_dated() {
    before=$(date -u +%F)
    run_claim "$@"
    after=$(date -u +%F)
}
# assert_dated <label> <suffix> <out>: <out> is "- <before> — <suffix>" or "- <after> — <suffix>".
assert_dated() {
    local label=$1 suffix=$2 got=$3
    if [[ $got != "- $before — $suffix" && $got != "- $after — $suffix" ]]; then
        echo "FAIL: $case_desc — $label: want [- $before — $suffix] (or $after) got [$got]"
        failures=$((failures + 1))
    fi
}

case_desc="resume-line after a live stash names the stash and its date"
rlo=$(fresh_origin)
GIT_COMMITTER_DATE=2026-09-30T12:00:00Z GIT_AUTHOR_DATE=2026-09-30T12:00:00Z stashed_branch "$rlo" feat/s 42
a=$(clone_of "$rlo")
run_dated --resume-line 42 feat/s "$a" a-login; assert_eq "exit" 0 "$status"
assert_dated "line" "resumed: by a-login after the stash of 2026-09-30" "$out"

case_desc="resume-line with no login is refused"
run_claim --resume-line 42 feat/s "$a"
assert_eq "exit" 1 "$status"; assert_eq "stdout empty" "" "$out"
assert_contains "stderr" "needs the acting login" "$err"

case_desc="resume-line with an empty login is refused"
run_claim --resume-line 42 feat/s "$a" ""
assert_eq "exit" 1 "$status"; assert_eq "stdout empty" "" "$out"
assert_contains "stderr" "needs the acting login" "$err"

case_desc="resume-line with a login names it"
run_claim --resume-line 42 feat/s "$a" alice
assert_eq "exit" 0 "$status"; assert_contains "line" "resumed: by alice after" "$out"

case_desc="the printed stash line spends the stash"
run_claim --resume-line 42 feat/s "$a" a-login
git -C "$a" checkout -q -B feat/s origin/feat/s
printf -- '%s · cost: 1m\n' "$out" >> "$a/.codeo/42/init.md"
commit_all "$a" "docs: resumed"
git -C "$a" push -q origin feat/s
git -C "$a" fetch -q origin
run_claim --stash-live 42 feat/s "$a"; assert_eq "exit" 3 "$status"

case_desc="resume-line on a spent stash says a lost container"
lo=$(fresh_origin)
stashed_branch "$lo" feat/l 42
l=$(clone_of "$lo")
git -C "$l" checkout -q -B feat/l origin/feat/l
printf -- '- 2026-10-01 — resumed: by a-login after the stash of 2026-10-01 · cost: 1m\n' >> "$l/.codeo/42/init.md"
commit_all "$l" "docs: resumed"
git -C "$l" push -q origin feat/l; git -C "$l" fetch -q origin
run_dated --resume-line 42 feat/l "$l" a-login; assert_eq "exit" 0 "$status"
assert_dated "line" "resumed: by a-login after a lost container" "$out"

case_desc="stash, resume, lost-container resume, stash: live (P10)"
po2=$(fresh_origin)
stashed_branch "$po2" feat/pp 42
pp=$(clone_of "$po2")
git -C "$pp" checkout -q -B feat/pp origin/feat/pp
printf -- '- 2026-10-01 — resumed: by a-login after the stash of 2026-10-01 · cost: 1m\n' >> "$pp/.codeo/42/init.md"
commit_all "$pp" "docs: resumed"
git -C "$pp" push -q origin feat/pp; git -C "$pp" fetch -q origin
run_claim --resume-line 42 feat/pp "$pp" a-login
printf -- '%s · cost: 1m\n' "$out" >> "$pp/.codeo/42/init.md"
commit_all "$pp" "docs: lost container"
stash_commit "$pp" 42
git -C "$pp" push -q origin feat/pp
git -C "$pp" fetch -q origin
run_claim --stash-live 42 feat/pp "$pp"; assert_eq "exit" 0 "$status"

case_desc="the stash date is the commit that added the heading, not a later close.md commit (M4)"
mo=$(fresh_origin)
GIT_COMMITTER_DATE=2026-09-30T12:00:00Z GIT_AUTHOR_DATE=2026-09-30T12:00:00Z stashed_branch "$mo" feat/m4 42
m4=$(clone_of "$mo"); git -C "$m4" checkout -q -B feat/m4 origin/feat/m4
printf '\n## Log\n\n- 2026-10-01 — stashed · board: Ready on #2\n' >> "$m4/.codeo/42/close.md"
GIT_COMMITTER_DATE=2026-10-01T12:00:00Z GIT_AUTHOR_DATE=2026-10-01T12:00:00Z commit_all "$m4" "docs: close log line"
git -C "$m4" push -q origin feat/m4; git -C "$m4" fetch -q origin
run_dated --resume-line 42 feat/m4 "$m4" a-login
assert_dated "line" "resumed: by a-login after the stash of 2026-09-30" "$out"

case_desc="two stashes: the date is the second stash's commit"
to=$(fresh_origin)
GIT_COMMITTER_DATE=2026-09-28T12:00:00Z GIT_AUTHOR_DATE=2026-09-28T12:00:00Z stashed_branch "$to" feat/m5 42
t=$(clone_of "$to"); git -C "$t" checkout -q -B feat/m5 origin/feat/m5
printf -- '- 2026-09-29 — resumed: by a-login after the stash of 2026-09-28\n' >> "$t/.codeo/42/init.md"
GIT_COMMITTER_DATE=2026-09-29T12:00:00Z GIT_AUTHOR_DATE=2026-09-29T12:00:00Z commit_all "$t" "docs: resumed"
GIT_COMMITTER_DATE=2026-09-30T12:00:00Z GIT_AUTHOR_DATE=2026-09-30T12:00:00Z stash_commit "$t" 42
printf '\n## Log\n\n- 2026-10-01 — stashed · board: Ready on #2\n' >> "$t/.codeo/42/close.md"
GIT_COMMITTER_DATE=2026-10-01T12:00:00Z GIT_AUTHOR_DATE=2026-10-01T12:00:00Z commit_all "$t" "docs: close log line"
git -C "$t" push -q origin feat/m5; git -C "$t" fetch -q origin
run_dated --resume-line 42 feat/m5 "$t" a-login
assert_dated "line" "resumed: by a-login after the stash of 2026-09-30" "$out"

case_desc="the stash date survives a diff whose first added line is the heading and ~1500 more follow"
bo=$(fresh_origin)
b=$(dossier_branch "$bo" feat/big 42)
{ printf '### Round 1 — stashed\n\n'; for i in $(seq 1 1500); do printf 'filler line %s of the parked notes\n' "$i"; done; } > "$b/.codeo/42/close.md"
GIT_COMMITTER_DATE=2026-09-30T12:00:00Z GIT_AUTHOR_DATE=2026-09-30T12:00:00Z commit_all "$b" "docs: big stash"
printf '\n## Log\n\n- 2026-10-01 — stashed · board: Ready on #2\n' >> "$b/.codeo/42/close.md"
GIT_COMMITTER_DATE=2026-10-01T12:00:00Z GIT_AUTHOR_DATE=2026-10-01T12:00:00Z commit_all "$b" "docs: close log line"
git -C "$b" push -q origin feat/big; git -C "$b" fetch -q origin
run_dated --resume-line 42 feat/big "$b" a-login
assert_dated "line" "resumed: by a-login after the stash of 2026-09-30" "$out"

# heading_branch <origin> <branch> <heading>: a branch whose close.md carries only that heading line.
heading_branch() {
    local c
    c=$(dossier_branch "$1" "$2" 42)
    printf '## Outcome\n\n%s\n\nparked\n' "$3" > "$c/.codeo/42/close.md"
    commit_all "$c" "docs: heading"
    git -C "$c" push -q origin "$2"
    printf '%s' "$c"
}

case_desc="a dated stash heading counts (P11)"
ho=$(fresh_origin)
i=0
for heading in "### Round 2 — stashed (2026-10-01)" "### Round 2 — 2026-10-01 — stashed" "### Round 2 — stashed " $'### Round 2 — stashed\r'; do
    i=$((i + 1))
    h=$(heading_branch "$ho" "feat/h$i" "$heading")
    run_claim --stash-live 42 "feat/h$i" "$h"; assert_eq "exit for [$heading]" 0 "$status"
done

case_desc="headings that only mention a stash do not count (P11)"
for heading in "### Round 2 — not stashed" "### Round 2 — unstashed" "### Round 2 — retro (was stashed)"; do
    i=$((i + 1))
    h=$(heading_branch "$ho" "feat/h$i" "$heading")
    run_claim --stash-live 42 "feat/h$i" "$h"; assert_eq "exit for [$heading]" 3 "$status"
    assert_contains "none for [$heading]" "has no stash" "$out"
done

case_desc="the last park decides: stash, resume, abandon is exit 4; abandon, resume, stash is live"
sa=$(fresh_origin)
stashed_branch "$sa" feat/sa 42
sa1=$(clone_of "$sa")
sa_wt=$(resume_wt "$sa1" feat/sa 42 "Engineer A" a@example.com)
printf '### Round 2 — abandoned\n\ngave up\n\n' >> "$sa_wt/.codeo/42/close.md"
commit_all "$sa_wt" "docs: abandon"
git -C "$sa_wt" push -q origin feat/sa
git -C "$sa1" fetch -q origin
run_claim --stash-live 42 feat/sa "$sa1"; assert_eq "exit after stash, resume, abandon" 4 "$status"
assert_contains "round" "(close.md round 2)" "$out"
abo=$(fresh_origin)
abh=$(heading_branch "$abo" feat/ab2 "### Round 1 — abandoned")
printf -- '- 2026-10-01 — resumed: by a-login after the abandon of 2026-10-01\n' >> "$abh/.codeo/42/init.md"
stash_commit "$abh" 42
git -C "$abh" push -q origin feat/ab2
run_claim --stash-live 42 feat/ab2 "$abh"; assert_eq "exit after abandon, resume, stash" 0 "$status"
assert_contains "live" "is live" "$out"

case_desc="resume-line after an abandon names the abandon and its date, and the line spends it"
abo=$(fresh_origin)
abh=$(GIT_COMMITTER_DATE=2026-09-30T12:00:00Z GIT_AUTHOR_DATE=2026-09-30T12:00:00Z \
    heading_branch "$abo" feat/ab1 "### Round 1 — abandoned")
run_dated --resume-line 42 feat/ab1 "$abh" a-login; assert_eq "exit" 0 "$status"
assert_dated "line" "resumed: by a-login after the abandon of 2026-09-30" "$out"
printf -- '%s · cost: 1m\n' "$out" >> "$abh/.codeo/42/init.md"
commit_all "$abh" "docs: resumed"
git -C "$abh" push -q origin feat/ab1
git -C "$abh" fetch -q origin
run_claim --stash-live 42 feat/ab1 "$abh"; assert_eq "spent exit" 3 "$status"
assert_contains "spent" "abandon was already resumed" "$out"

case_desc="a dated, padded or CRLF abandon heading counts, and so does one that mentions a stash"
hao=$(fresh_origin)
i=0
for heading in "### Round 2 — abandoned (2026-10-01)" "### Round 2 — 2026-10-01 — abandoned" "### Round 2 — abandoned " $'### Round 2 — abandoned\r' "### Round 2 — abandoned (was stashed)"; do
    i=$((i + 1))
    h=$(heading_branch "$hao" "feat/ha$i" "$heading")
    run_claim --stash-live 42 "feat/ha$i" "$h"; assert_eq "exit for [$heading]" 4 "$status"
done

case_desc="headings that only mention an abandon do not count, and neither does prose"
for heading in "### Round 2 — not abandoned" "### Round 2 — unabandoned" "### Round 2 — retro (was abandoned)"; do
    i=$((i + 1))
    h=$(heading_branch "$hao" "feat/ha$i" "$heading")
    run_claim --stash-live 42 "feat/ha$i" "$h"; assert_eq "exit for [$heading]" 3 "$status"
    assert_contains "none for [$heading]" "has no stash" "$out"
done
x=$(dossier_branch "$hao" feat/haprose 42)
printf '## Outcome\n\nthe work was abandoned\n' > "$x/.codeo/42/close.md"
commit_all "$x" "docs: prose"; git -C "$x" push -q origin feat/haprose
run_claim --stash-live 42 feat/haprose "$x"; assert_eq "prose exit" 3 "$status"
assert_contains "prose none" "has no stash" "$out"

case_desc="resume-line on a missing branch is exit 1"
run_claim --resume-line 42 feat/nope "$a" a-login; assert_eq "exit" 1 "$status"

case_desc="a develop base branch: the first push claims, the second is refused"
od=$(fresh_origin)
git -C "$od" branch -m main develop
cd1=$(clone_of "$od"); cd2=$(clone_of "$od")
dev_worktree() { # <clone> <name> <email>: a worktree on feat/d off origin/develop with #44's dossier
    local wt
    wt=$(mktemp -d "$scratch_root/wt.XXXXXX"); rmdir "$wt"
    git -C "$1" worktree add -q --no-track "$wt" -b feat/d origin/develop
    mkdir -p "$wt/.codeo/44"
    printf '| | |\n|---|---|\n| Issue | https://example.com/issues/44 — title |\n' > "$wt/.codeo/44/init.md"
    git -C "$wt" add .codeo
    GIT_AUTHOR_NAME=$2 GIT_AUTHOR_EMAIL=$3 git -C "$wt" commit -q -m "docs: dossier for #44"
    printf '%s' "$wt"
}
d1=$(dev_worktree "$cd1" "Engineer D" d@example.com)
d2=$(dev_worktree "$cd2" "Engineer E" e@example.com)
sed -i 's/"baseBranch":"main"/"baseBranch":"develop"/' "$project/.codeo/config.json"
run_claim 44 feat/d "$d1" alice
assert_eq "first exit" 0 "$status"
run_claim 44 feat/d "$d2" alice
assert_eq "second exit" 2 "$status"
assert_contains "names the claim" "claim: #44 is already claimed by alice on feat/d, since " "$err"
sed -i 's/"baseBranch":"develop"/"baseBranch":"main"/' "$project/.codeo/config.json"

# --- the per-issue claim ref (#197) -----------------------------------------------------------

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch_root/xdg"

case_desc="claim_creates_both_refs"
ko=$(fresh_origin); k=$(clone_of "$ko")
k_wt=$(worktree_for "$k" feat/7-old 7 "Engineer A" a@example.com)
run_claim 7 feat/7-old "$k_wt" alice
assert_eq "exit" 0 "$status"
assert_contains "claimed" "claim: #7 claimed feat/7-old" "$out"
assert_eq "branch on origin" "$(git -C "$k_wt" rev-parse HEAD)" "$(git -C "$ko" rev-parse refs/heads/feat/7-old)"
claim_sha=$(git -C "$ko" rev-parse refs/heads/codeo-claim/7)
assert_eq "empty tree" "$(git hash-object -t tree /dev/null)" "$(git -C "$ko" rev-parse "$claim_sha^{tree}")"
assert_eq "message" $'codeo-claim #7 [skip ci]\n\nIssue: 7\nBranch: feat/7-old\nClaimant: alice' "$(git -C "$ko" log -1 --format=%B "$claim_sha" | sed '/^$/N;/^\n$/D' | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}')"
assert_eq "author" "codeo-claim <codeo-claim@invalid>" "$(git -C "$ko" log -1 --format='%an <%ae>' "$claim_sha")"
assert_eq "committer" "codeo-claim <codeo-claim@invalid>" "$(git -C "$ko" log -1 --format='%cn <%ce>' "$claim_sha")"
assert_eq "dates are the tip's" "$(git -C "$k_wt" log -1 --format=%cI HEAD)|$(git -C "$k_wt" log -1 --format=%cI HEAD)" "$(git -C "$ko" log -1 --format=%aI "$claim_sha")|$(git -C "$ko" log -1 --format=%cI "$claim_sha")"

case_desc="claim_without_a_login_refuses"
ko2=$(fresh_origin); k2=$(clone_of "$ko2")
k2_wt=$(worktree_for "$k2" feat/8 8 "Engineer A" a@example.com)
run_claim 8 feat/8 "$k2_wt"
assert_eq "exit" 1 "$status"
assert_contains "names the login" "claim: <login> is required" "$err"
assert_eq "one stderr line" 1 "$(wc -l <<<"$err")"
assert_eq "nothing pushed" "" "$(git -C "$ko2" for-each-ref refs/heads/feat refs/heads/codeo-claim)"
run_claim 8 feat/8 "$k2_wt" ""
assert_eq "empty login exit" 1 "$status"
assert_eq "empty login nothing pushed" "" "$(git -C "$ko2" for-each-ref refs/heads/feat refs/heads/codeo-claim)"

case_desc="retitle_second_refused"
k_b=$(clone_of "$ko")
kb_wt=$(worktree_for "$k_b" feat/7-new 7 "Engineer B" b@example.com)
claim_before=$(git -C "$ko" rev-parse refs/heads/codeo-claim/7)
run_claim 7 feat/7-new "$kb_wt" bob
assert_eq "exit" 2 "$status"
assert_contains "names the old branch" "feat/7-old" "$err"
assert_contains "names the claimant" "already claimed by alice on feat/7-old, since $(git -C "$k_wt" log -1 --format=%cs HEAD);" "$err"
assert_contains "remedy" "resume it there, or delete feat/7-old and codeo-claim/7 on origin to start over" "$err"
assert_eq "one stderr line" 1 "$(wc -l <<<"$err")"
assert_eq "new branch not on origin" "" "$(git -C "$ko" branch --list feat/7-new)"
assert_eq "claim ref unchanged" "$claim_before" "$(git -C "$ko" rev-parse refs/heads/codeo-claim/7)"

case_desc="a rejected atomic push leaves both refs unwritten for the loser"
ko3=$(fresh_origin); k3a=$(clone_of "$ko3"); k3b=$(clone_of "$ko3")
git -C "$ko3" update-ref refs/heads/codeo-claim/9 "$(git -C "$ko3" rev-parse HEAD)"
k3_wt=$(worktree_for "$k3b" feat/9 9 "Engineer B" b@example.com)
run_claim 9 feat/9 "$k3_wt" bob
assert_eq "exit" 2 "$status"
assert_eq "branch absent" "" "$(git -C "$ko3" branch --list feat/9)"
assert_eq "claim ref unchanged" "$(git -C "$ko3" rev-parse HEAD)" "$(git -C "$ko3" rev-parse refs/heads/codeo-claim/9)"
assert_contains "unparsable claim says so" "message does not parse" "$err"

case_desc="concurrent_one_wins"
for round in 1 2 3 4 5; do
    co=$(fresh_origin); ca=$(clone_of "$co"); cb=$(clone_of "$co")
    ca_wt=$(worktree_for "$ca" feat/c-a 11 "Engineer A" a@example.com)
    cb_wt=$(worktree_for "$cb" feat/c-b 11 "Engineer B" b@example.com)
    (cd "$project" && rc=0 && { bash "$claim" 11 feat/c-a "$ca_wt" a >/dev/null 2>"$scratch_root/err.a" || rc=$?; } && echo "$rc" > "$scratch_root/rc.a") &
    (cd "$project" && rc=0 && { bash "$claim" 11 feat/c-b "$cb_wt" b >/dev/null 2>"$scratch_root/err.b" || rc=$?; } && echo "$rc" > "$scratch_root/rc.b") &
    wait
    zeros=0
    for r in a b; do
        if [[ $(cat "$scratch_root/rc.$r") == 0 ]]; then
            zeros=$((zeros + 1)); winner=$r
        else
            loser=$r
        fi
    done
    assert_eq "round $round: exactly one exit 0" 1 "$zeros"
    assert_eq "round $round: the loser is exit 2" 2 "$(cat "$scratch_root/rc.$loser")"
    assert_contains "round $round: the loser names the winner" "already claimed by $winner on feat/c-$winner," "$(cat "$scratch_root/err.$loser")"
    heads=$(git -C "$co" for-each-ref --format='%(refname)' 'refs/heads/feat/c-*' | wc -l)
    assert_eq "round $round: exactly one branch on origin" 1 "$heads"
done

case_desc="server_race_names_the_winner"
# A pre-receive hook plants the competing claim ref after the loser's client saw empty refs,
# so the push fails at the server (atomic transaction failed / reference already exists).
ro=$(fresh_origin); rl=$(clone_of "$ro")
race_tree=$(git -C "$ro" hash-object -w -t tree /dev/null)
race_sha=$(GIT_AUTHOR_NAME=codeo-claim GIT_AUTHOR_EMAIL=codeo-claim@invalid GIT_COMMITTER_NAME=codeo-claim GIT_COMMITTER_EMAIL=codeo-claim@invalid \
    git -C "$ro" commit-tree "$race_tree" -m $'codeo-claim #13\n\nIssue: 13\nBranch: feat/13-win\nClaimant: winner')
cat > "$ro/.git/hooks/pre-receive" <<HOOK
#!/bin/sh
env -u GIT_QUARANTINE_PATH git update-ref refs/heads/codeo-claim/13 $race_sha
exit 0
HOOK
chmod +x "$ro/.git/hooks/pre-receive"
rl_wt=$(worktree_for "$rl" feat/13-lose 13 "Engineer L" l@example.com)
run_claim 13 feat/13-lose "$rl_wt" loser
assert_eq "exit" 2 "$status"
assert_contains "names the winner" "claim: #13 is already claimed by winner on feat/13-win, since $(git -C "$ro" log -1 --format=%cs "$race_sha"); resume it there" "$err"
assert_eq "one stderr line" 1 "$(wc -l <<<"$err")"
assert_eq "loser's branch absent" "" "$(git -C "$ro" branch --list feat/13-lose)"
assert_eq "one claim ref" 1 "$(git -C "$ro" for-each-ref 'refs/heads/codeo-claim/*' | wc -l)"
assert_eq "it is the winner's" "$race_sha" "$(git -C "$ro" rev-parse refs/heads/codeo-claim/13)"

case_desc="a hook that declines the push is exit 1 with git's message, not a refusal"
ho=$(fresh_origin); hl=$(clone_of "$ho")
printf '#!/bin/sh\necho "pre-receive hook declined" >&2\nexit 1\n' > "$ho/.git/hooks/pre-receive"
chmod +x "$ho/.git/hooks/pre-receive"
hl_wt=$(worktree_for "$hl" feat/14 14 "Engineer H" h@example.com)
run_claim 14 feat/14 "$hl_wt" hank
assert_eq "exit" 1 "$status"
assert_contains "git's message" "pre-receive hook declined" "$err"
assert_not_contains "not a claim refusal" "already claimed" "$err"
assert_eq "branch absent" "" "$(git -C "$ho" branch --list feat/14)"
assert_eq "no claim ref" 0 "$(git -C "$ho" for-each-ref 'refs/heads/codeo-claim/*' | wc -l)"

case_desc="a legacy branch with no claim ref keeps the old refusal"
lo=$(fresh_origin); ll=$(clone_of "$lo")
ll_wt=$(worktree_for "$ll" feat/15 15 "Engineer P" p@example.com)
git -C "$ll_wt" push -q origin feat/15
ll2=$(clone_of "$lo"); ll2_wt=$(worktree_for "$ll2" feat/15 15 "Engineer Q" q@example.com)
run_claim 15 feat/15 "$ll2_wt" quinn
assert_eq "exit" 2 "$status"
assert_contains "old line" "claim: feat/15 already exists on origin — pushed by Engineer P <p@example.com>" "$err"
assert_contains "carries" "it carries #15's init.md" "$err"
assert_not_contains "not a claim refusal" "already claimed" "$err"
assert_eq "no claim ref written" 0 "$(git -C "$lo" for-each-ref 'refs/heads/codeo-claim/*' | wc -l)"

case_desc="rerun_identical_is_zero"
run_claim 7 feat/7-old "$k_wt" alice
assert_eq "exit" 0 "$status"
assert_eq "claim ref unchanged" "$claim_before" "$(git -C "$ko" rev-parse refs/heads/codeo-claim/7)"

case_desc="claimed_reads"
kr=$(clone_of "$ko"); git -C "$kr" fetch -q origin 'refs/heads/codeo-claim/*:refs/remotes/origin/codeo-claim/*'
run_claim --claimed 7 "$kr"
assert_eq "exit" 0 "$status"
assert_eq "line" "claim: #7 is claimed by alice on feat/7-old since $(git -C "$k_wt" log -1 --format=%cs HEAD)" "$out"
run_claim --claimed 99 "$kr"
assert_eq "no claim exit" 3 "$status"
assert_eq "no claim line" "claim: #99 has no claim" "$out"

case_desc="claimed_reads_old_subject"
old_sha=$(GIT_AUTHOR_NAME=x GIT_AUTHOR_EMAIL=x@x GIT_COMMITTER_NAME=x GIT_COMMITTER_EMAIL=x@x GIT_COMMITTER_DATE="$(git -C "$k_wt" log -1 --format=%cI HEAD)" \
    git -C "$kr" commit-tree -m $'codeo-claim #8\n\nIssue: 8\nBranch: feat/7-old\nClaimant: alice' "$(git -C "$kr" hash-object -w -t tree /dev/null)")
git -C "$kr" update-ref refs/remotes/origin/codeo-claim/8 "$old_sha"
run_claim --claimed 8 "$kr"
assert_eq "exit" 0 "$status"
assert_eq "line" "claim: #8 is claimed by alice on feat/7-old since $(git -C "$kr" log -1 --format=%cs "$old_sha")" "$out"
case_desc="claimed_reads_new_subject"
run_claim --claimed 7 "$kr"
assert_eq "exit" 0 "$status"
assert_contains "subject carries [skip ci]" "codeo-claim #7 [skip ci]" "$(git -C "$kr" log -1 --format=%s refs/remotes/origin/codeo-claim/7)"

case_desc="--claimed exits 1 on a claim ref whose message does not parse"
bad=$(GIT_AUTHOR_NAME=x GIT_AUTHOR_EMAIL=x@x GIT_COMMITTER_NAME=x GIT_COMMITTER_EMAIL=x@x git -C "$kr" commit-tree -m "hello" "$(git -C "$kr" hash-object -w -t tree /dev/null)")
git -C "$kr" update-ref refs/remotes/origin/codeo-claim/12 "$bad"
run_claim --claimed 12 "$kr"
assert_eq "exit" 1 "$status"

# --- --resume ensures the claim ref, --release deletes it (#197) ------------------------------------

# mk_claim_ref <origin> <issue> <branch> <login>: plants a claim ref on <origin> naming <branch>, as init would.
mk_claim_ref() {
    local tree sha
    tree=$(git -C "$1" hash-object -w -t tree /dev/null)
    sha=$(GIT_AUTHOR_NAME=codeo-claim GIT_AUTHOR_EMAIL=codeo-claim@invalid GIT_COMMITTER_NAME=codeo-claim GIT_COMMITTER_EMAIL=codeo-claim@invalid \
        git -C "$1" commit-tree "$tree" -m "$(printf 'codeo-claim #%s\n\nIssue: %s\nBranch: %s\nClaimant: %s' "$2" "$2" "$3" "$4")")
    git -C "$1" update-ref "refs/heads/codeo-claim/$2" "$sha"
}

# resume_setup <issue> <branch>: sets rs_o (origin with a stashed <branch>), rs_seen and rs_wt (a resume worktree).
resume_setup() {
    rs_o=$(fresh_origin)
    stashed_branch "$rs_o" "$2" "$1"
    local c
    c=$(clone_of "$rs_o")
    rs_seen=$(git -C "$c" rev-parse "origin/$2")
    rs_wt=$(resume_wt "$c" "$2" "$1" "Engineer A" a@example.com)
}

case_desc="resume_creates_missing_claim"
resume_setup 21 feat/21
run_claim --resume 21 feat/21 "$rs_wt" "$rs_seen" alice
assert_eq "exit" 0 "$status"
assert_contains "resumed" "claim: #21 resumed feat/21" "$out"
assert_eq "branch pushed" "$(git -C "$rs_wt" rev-parse HEAD)" "$(git -C "$rs_o" rev-parse refs/heads/feat/21)"
assert_contains "claim names branch and login" $'Branch: feat/21\nClaimant: alice' "$(git -C "$rs_o" log -1 --format=%B refs/heads/codeo-claim/21)"

case_desc="resume without a login refuses"
resume_setup 22 feat/22
tip_before=$(git -C "$rs_o" rev-parse refs/heads/feat/22)
run_claim --resume 22 feat/22 "$rs_wt" "$rs_seen"
assert_eq "exit" 1 "$status"
assert_contains "names the login" "claim: <login> is required" "$err"
assert_eq "nothing pushed" "$tip_before" "$(git -C "$rs_o" rev-parse refs/heads/feat/22)"
assert_eq "no claim ref" "" "$(git -C "$rs_o" for-each-ref refs/heads/codeo-claim/22)"

case_desc="resume_claim_names_other_branch_refused"
resume_setup 23 feat/23
mk_claim_ref "$rs_o" 23 feat/23-other zed
tip_before=$(git -C "$rs_o" rev-parse refs/heads/feat/23)
claim_before=$(git -C "$rs_o" rev-parse refs/heads/codeo-claim/23)
run_claim --resume 23 feat/23 "$rs_wt" "$rs_seen" alice
assert_eq "exit" 2 "$status"
assert_contains "already claimed" "claim: #23 is already claimed by zed on feat/23-other, since " "$err"
assert_contains "remedy" "resume it there, or delete feat/23-other and codeo-claim/23 on origin to start over" "$err"
assert_eq "branch tip unchanged" "$tip_before" "$(git -C "$rs_o" rev-parse refs/heads/feat/23)"
assert_eq "claim unchanged" "$claim_before" "$(git -C "$rs_o" rev-parse refs/heads/codeo-claim/23)"

case_desc="resume with an unparsable claim ref is exit 2, nothing pushed"
resume_setup 24 feat/24
git -C "$rs_o" update-ref refs/heads/codeo-claim/24 "$(git -C "$rs_o" rev-parse HEAD)"
tip_before=$(git -C "$rs_o" rev-parse refs/heads/feat/24)
run_claim --resume 24 feat/24 "$rs_wt" "$rs_seen" alice
assert_eq "exit" 2 "$status"
assert_contains "does not parse" "message does not parse" "$err"
assert_eq "branch tip unchanged" "$tip_before" "$(git -C "$rs_o" rev-parse refs/heads/feat/24)"

case_desc="resume_with_matching_claim_same_owner_keeps_ref_and_handoff_updates_claimant"
resume_setup 25 feat/25
mk_claim_ref "$rs_o" 25 feat/25 bob
claim_before=$(git -C "$rs_o" rev-parse refs/heads/codeo-claim/25)
run_claim --resume 25 feat/25 "$rs_wt" "$rs_seen" bob
assert_eq "same-owner exit" 0 "$status"
assert_contains "same-owner resumed" "claim: #25 resumed feat/25" "$out"
assert_eq "same-owner branch pushed" "$(git -C "$rs_wt" rev-parse HEAD)" "$(git -C "$rs_o" rev-parse refs/heads/feat/25)"
assert_eq "same-owner claim unchanged" "$claim_before" "$(git -C "$rs_o" rev-parse refs/heads/codeo-claim/25)"

# Handoff: alice resumes bob's branch -> Claimant: is updated atomically to alice.
rs_seen2=$(git -C "$rs_o" rev-parse refs/heads/feat/25)
printf -- '- 2026-10-03 — resumed: by alice after a lost container\n' >> "$rs_wt/.codeo/25/init.md"
git -C "$rs_wt" add .codeo/25/init.md
git -C "$rs_wt" commit -q -m "handoff to alice"
run_claim --resume 25 feat/25 "$rs_wt" "$rs_seen2" alice
assert_eq "handoff exit" 0 "$status"
assert_contains "handoff resumed" "claim: #25 resumed feat/25" "$out"
assert_contains "claimant updated to alice" "Claimant: alice" "$(git -C "$rs_o" log -1 --format=%B refs/heads/codeo-claim/25)"

case_desc="resume_race_still_one_winner: claim ref present, then absent (legacy)"
for shape in present absent; do
    resume_setup 26 feat/26
    [[ $shape == absent ]] || mk_claim_ref "$rs_o" 26 feat/26 bob
    rc=$(clone_of "$rs_o")
    rb_wt=$(resume_wt "$rc" feat/26 26 "Engineer B" b@example.com)
    (cd "$project" && rc=0 && { bash "$claim" --resume 26 feat/26 "$rs_wt" "$rs_seen" a >/dev/null 2>"$scratch_root/err.a" || rc=$?; } && echo "$rc" > "$scratch_root/rc.a") &
    (cd "$project" && rc=0 && { bash "$claim" --resume 26 feat/26 "$rb_wt" "$rs_seen" b >/dev/null 2>"$scratch_root/err.b" || rc=$?; } && echo "$rc" > "$scratch_root/rc.b") &
    wait
    zeros=0
    for r in a b; do
        if [[ $(cat "$scratch_root/rc.$r") == 0 ]]; then zeros=$((zeros + 1)); winner=$r; else loser=$r; fi
    done
    assert_eq "$shape: exactly one exit 0" 1 "$zeros"
    assert_eq "$shape: the loser is exit 2" 2 "$(cat "$scratch_root/rc.$loser")"
    assert_contains "$shape: the loser says resumed" "was resumed since" "$(cat "$scratch_root/err.$loser")"
    assert_eq "$shape: one claim ref" 1 "$(git -C "$rs_o" for-each-ref 'refs/heads/codeo-claim/*' | wc -l)"
done

case_desc="resume: a claim ref planted by the server mid-push (other branch) is the already-claimed refusal"
resume_setup 27 feat/27
race_sha=$(GIT_AUTHOR_NAME=codeo-claim GIT_AUTHOR_EMAIL=codeo-claim@invalid GIT_COMMITTER_NAME=codeo-claim GIT_COMMITTER_EMAIL=codeo-claim@invalid \
    git -C "$rs_o" commit-tree "$(git -C "$rs_o" hash-object -w -t tree /dev/null)" -m $'codeo-claim #27\n\nIssue: 27\nBranch: feat/27-win\nClaimant: winner')
cat > "$rs_o/.git/hooks/pre-receive" <<HOOK
#!/bin/sh
env -u GIT_QUARANTINE_PATH git update-ref refs/heads/codeo-claim/27 $race_sha
exit 0
HOOK
chmod +x "$rs_o/.git/hooks/pre-receive"
tip_before=$(git -C "$rs_o" rev-parse refs/heads/feat/27)
run_claim --resume 27 feat/27 "$rs_wt" "$rs_seen" alice
assert_eq "exit" 2 "$status"
assert_contains "names the winner" "claim: #27 is already claimed by winner on feat/27-win, since " "$err"
assert_eq "branch tip unchanged" "$tip_before" "$(git -C "$rs_o" rev-parse refs/heads/feat/27)"

case_desc="a hook that declines a resume push is exit 1 with git's message"
resume_setup 28 feat/28
printf '#!/bin/sh\necho "pre-receive hook declined" >&2\nexit 1\n' > "$rs_o/.git/hooks/pre-receive"
chmod +x "$rs_o/.git/hooks/pre-receive"
run_claim --resume 28 feat/28 "$rs_wt" "$rs_seen" alice
assert_eq "exit" 1 "$status"
assert_contains "git's message" "pre-receive hook declined" "$err"

case_desc="resume with an unreachable origin is exit 1 and pushes nothing"
resume_setup 29 feat/29
git -C "$rs_wt" remote set-url origin "$scratch_root/does-not-exist"
run_claim --resume 29 feat/29 "$rs_wt" "$rs_seen" alice
assert_eq "exit" 1 "$status"
assert_contains "git's message" "does-not-exist" "$err"

case_desc="release_deletes"
reo=$(fresh_origin); rel=$(clone_of "$reo")
mk_claim_ref "$reo" 31 feat/31 alice
run_claim --release 31 "$rel" feat/31
assert_eq "exit" 0 "$status"
assert_eq "line" "claim: #31 released" "$out"
assert_eq "claim ref gone" 0 "$(git -C "$reo" for-each-ref 'refs/heads/codeo-claim/*' | wc -l)"

case_desc="release_absent_ok"
run_claim --release 31 "$rel" feat/31
assert_eq "exit" 0 "$status"
assert_eq "line" "claim: #31 has no claim" "$out"

case_desc="release_web_prints_command"
mk_claim_ref "$reo" 32 feat/32 alice
claim_before=$(git -C "$reo" rev-parse refs/heads/codeo-claim/32)
status=0; out=$(cd "$project" && PATH="$gh_stub_bin:$PATH" CLAUDE_CODE_REMOTE=true bash "$claim" --release 32 "$rel" feat/32 2>/dev/null) || status=$?
assert_eq "exit" 0 "$status"
assert_eq "line" "claim: a hosted session cannot delete branches — delete codeo-claim/32 on origin by hand" "$out"
assert_eq "nothing deleted" "$claim_before" "$(git -C "$reo" rev-parse refs/heads/codeo-claim/32)"

case_desc="release_unreachable_exit_1"
git -C "$rel" remote set-url origin "$scratch_root/does-not-exist"
run_claim --release 32 "$rel" feat/32
assert_eq "exit" 1 "$status"
assert_contains "git's message" "does-not-exist" "$err"
git -C "$rel" remote set-url origin "$reo"

case_desc="release: a delete that origin refuses is exit 1 with git's message, the claim ref stays"
printf '#!/bin/sh\ncase "$1" in refs/heads/codeo-claim/*) echo "update hook: no deleting claims" >&2; exit 1;; esac\nexit 0\n' > "$reo/.git/hooks/update"
chmod +x "$reo/.git/hooks/update"
run_claim --release 32 "$rel" feat/32
assert_eq "exit" 1 "$status"
assert_contains "git's message" "update hook: no deleting claims" "$err"
assert_eq "claim ref stays" "$claim_before" "$(git -C "$reo" rev-parse refs/heads/codeo-claim/32)"

case_desc="release with CLAUDE_CODE_REMOTE and no claim ref is has-no-claim"
status=0; out=$(cd "$project" && CLAUDE_CODE_REMOTE=true bash "$claim" --release 99 "$rel" feat/99 2>/dev/null) || status=$?
git -C "$rel" remote set-url origin "$reo" 2>/dev/null || true
assert_eq "exit" 0 "$status"
assert_eq "line" "claim: #99 has no claim" "$out"

# A git stub for the release cases: STUB_MODE=lease-lost moves the claim ref on STUB_ORIGIN just before the
# lease-guarded delete runs; STUB_MODE=fetch-fails fails every fetch. Everything else goes to the real git.
real_git=$(command -v git)
stub_bin="$scratch_root/stubbin"
mkdir -p "$stub_bin"
cat > "$stub_bin/git" <<STUB
#!/usr/bin/env bash
args=" \$* "
if [[ \${STUB_MODE:-} == lease-lost && \$args == *" --delete "* && \$args == *"--force-with-lease=refs/heads/codeo-claim/"* ]]; then
    env -u GIT_QUARANTINE_PATH $real_git -C "\$STUB_ORIGIN" update-ref "refs/heads/codeo-claim/\$STUB_N" "\$STUB_NEW"
fi
if [[ \${STUB_MODE:-} == fetch-fails && \$args == *" fetch "* ]]; then
    echo "fatal: stubbed fetch failure" >&2
    exit 128
fi
exec $real_git "\$@"
STUB
chmod +x "$stub_bin/git"

# --- --release names the branch and leases the delete (#197 QC F4) ---
case_desc="release_other_branch_left_in_place"
ro=$(fresh_origin); rc=$(clone_of "$ro")
mk_claim_ref "$ro" 41 feat/41-a alice
claim_before=$(git -C "$ro" rev-parse refs/heads/codeo-claim/41)
run_claim --release 41 "$rc" feat/41-b
assert_eq "exit" 0 "$status"
assert_eq "line" "claim: #41 is claimed on feat/41-a, not feat/41-b; left in place" "$out"
assert_eq "claim stays" "$claim_before" "$(git -C "$ro" rev-parse refs/heads/codeo-claim/41)"

case_desc="release_branch_given_unreadable_claim_left_in_place"
git -C "$ro" update-ref refs/heads/codeo-claim/42 "$(GIT_AUTHOR_NAME=x GIT_AUTHOR_EMAIL=x@x GIT_COMMITTER_NAME=x GIT_COMMITTER_EMAIL=x@x git -C "$ro" commit-tree -m hello "$(git -C "$ro" hash-object -w -t tree /dev/null)")"
claim_before=$(git -C "$ro" rev-parse refs/heads/codeo-claim/42)
run_claim --release 42 "$rc" feat/42
assert_eq "exit" 0 "$status"
assert_eq "line" "claim: #42 is claimed on an unreadable claim, not feat/42; left in place" "$out"
assert_eq "claim stays" "$claim_before" "$(git -C "$ro" rev-parse refs/heads/codeo-claim/42)"

case_desc="release_matching_branch_deletes"
mk_claim_ref "$ro" 43 feat/43 alice
run_claim --release 43 "$rc" feat/43
assert_eq "exit" 0 "$status"
assert_eq "line" "claim: #43 released" "$out"
assert_eq "claim gone" "" "$(git -C "$ro" for-each-ref refs/heads/codeo-claim/43)"

case_desc="release_without_a_branch_refuses"
mk_claim_ref "$ro" 44 feat/44 alice
claim_before=$(git -C "$ro" rev-parse refs/heads/codeo-claim/44)
run_claim --release 44 "$rc"
assert_eq "exit" 2 "$status"
assert_contains "usage" "usage: claim.sh --release <issue> <repo> <branch>" "$err"
assert_eq "claim stays" "$claim_before" "$(git -C "$ro" rev-parse refs/heads/codeo-claim/44)"
run_claim --release 44 "$rc" ""
assert_eq "empty branch exit" 2 "$status"
assert_eq "empty branch claim stays" "$claim_before" "$(git -C "$ro" rev-parse refs/heads/codeo-claim/44)"

case_desc="release_lease_lost_left_in_place"
for given in feat/45; do
    mk_claim_ref "$ro" 45 feat/45 alice
    old=$(git -C "$ro" rev-parse refs/heads/codeo-claim/45)
    mk_claim_ref "$ro" 46 feat/45-new bob
    new=$(git -C "$ro" rev-parse refs/heads/codeo-claim/46)
    git -C "$ro" update-ref -d refs/heads/codeo-claim/46
    status=0
    out=$(cd "$project" && PATH="$stub_bin:$gh_stub_bin:$PATH" STUB_MODE=lease-lost STUB_ORIGIN="$ro" STUB_N=45 STUB_NEW="$new" \
        bash "$claim" --release 45 "$rc" "$given" 2>/dev/null) || status=$?
    assert_eq "[$given] exit" 0 "$status"
    assert_eq "[$given] line" "claim: #45 changed since it was read; left in place" "$out"
    assert_eq "[$given] their claim stays" "$new" "$(git -C "$ro" rev-parse refs/heads/codeo-claim/45)"
    git -C "$ro" update-ref -d refs/heads/codeo-claim/45
done

case_desc="release_branch_given_fetch_fails_exit_1"
mk_claim_ref "$ro" 47 feat/47 alice
claim_before=$(git -C "$ro" rev-parse refs/heads/codeo-claim/47)
status=0
out=$(cd "$project" && PATH="$stub_bin:$PATH" STUB_MODE=fetch-fails bash "$claim" --release 47 "$rc" feat/47 2>"$scratch_root/err.f") || status=$?
assert_eq "exit" 1 "$status"
assert_contains "git's message" "stubbed fetch failure" "$(cat "$scratch_root/err.f")"
assert_eq "claim stays" "$claim_before" "$(git -C "$ro" rev-parse refs/heads/codeo-claim/47)"

# --- --release compares the branch before the hosted exit; read_claim checks the Issue line (#197 QC round 2) ---
case_desc="release_hosted_other_branch_left_in_place"
ho=$(fresh_origin); hc=$(clone_of "$ho")
mk_claim_ref "$ho" 51 feat/51-a alice
claim_before=$(git -C "$ho" rev-parse refs/heads/codeo-claim/51)
status=0; out=$(cd "$project" && CLAUDE_CODE_REMOTE=true bash "$claim" --release 51 "$hc" feat/51-b 2>/dev/null) || status=$?
assert_eq "exit" 0 "$status"
assert_eq "line" "claim: #51 is claimed on feat/51-a, not feat/51-b; left in place" "$out"
assert_not_contains "no hosted line" "hosted session" "$out"
assert_eq "claim stays" "$claim_before" "$(git -C "$ho" rev-parse refs/heads/codeo-claim/51)"

case_desc="release_hosted_matching_branch_prints_command"
status=0; out=$(cd "$project" && PATH="$gh_stub_bin:$PATH" CLAUDE_CODE_REMOTE=true bash "$claim" --release 51 "$hc" feat/51-a 2>/dev/null) || status=$?
assert_eq "exit" 0 "$status"
assert_eq "line" "claim: a hosted session cannot delete branches — delete codeo-claim/51 on origin by hand" "$out"
assert_eq "claim stays" "$claim_before" "$(git -C "$ho" rev-parse refs/heads/codeo-claim/51)"

case_desc="release_verifies_claimant_ownership_unless_force_or_merged_pr"
oo=$(fresh_origin); oc=$(clone_of "$oo")
mk_claim_ref "$oo" 61 feat/61 alice
claim_before=$(git -C "$oo" rev-parse refs/heads/codeo-claim/61)
CLAIM_WHOAMI=bob run_claim --release 61 "$oc" feat/61
assert_eq "non-claimant exit" 1 "$status"
assert_contains "non-claimant stderr" "claimed by alice, not bob" "$err"
assert_eq "claim stays for non-claimant" "$claim_before" "$(git -C "$oo" rev-parse refs/heads/codeo-claim/61)"
CLAIM_WHOAMI=FAIL run_claim --release 61 "$oc" feat/61
assert_eq "whoami-fail exit" 1 "$status"
assert_contains "whoami-fail stderr" "cannot verify who you are" "$err"
assert_eq "claim stays on whoami fail" "$claim_before" "$(git -C "$oo" rev-parse refs/heads/codeo-claim/61)"
CLAIM_WHOAMI=bob CLAIM_PR_MERGED=1 run_claim --release 61 "$oc" feat/61
assert_eq "merged-PR release exit" 0 "$status"
assert_eq "merged-PR release line" "claim: #61 released" "$out"
assert_eq "claim deleted on merged PR" "" "$(git -C "$oo" for-each-ref refs/heads/codeo-claim/61)"
mk_claim_ref "$oo" 62 feat/62 alice
CLAIM_WHOAMI=bob run_claim --release --force 62 "$oc" feat/62
assert_eq "force release exit" 0 "$status"
assert_eq "force release line" "claim: #62 released" "$out"
assert_eq "claim deleted on --force" "" "$(git -C "$oo" for-each-ref refs/heads/codeo-claim/62)"

case_desc="invalid_login_rejected_on_claim_resume_and_resume_line"
lo=$(fresh_origin); lc=$(clone_of "$lo")
l_wt=$(worktree_for "$lc" feat/70 70 "Engineer A" a@example.com)
for bad_login in "alice bob" $'alice\nBranch: evil' "-alice" "alice.smith"; do
    run_claim 70 feat/70 "$l_wt" "$bad_login"
    assert_eq "fresh [$bad_login] exit" 1 "$status"
    assert_contains "fresh [$bad_login] msg" "valid GitHub login" "$err"
done
run_claim 70 feat/70 "$l_wt" alice
assert_eq "valid fresh claim exit" 0 "$status"
git -C "$lc" fetch -q origin
run_claim --resume-line 70 feat/70 "$lc" "alice bob"
assert_eq "resume-line bad login exit" 1 "$status"
assert_contains "resume-line bad login msg" "valid GitHub login" "$err"
run_claim --resume 70 feat/70 "$l_wt" "$(git -C "$l_wt" rev-parse HEAD)" "alice bob"
assert_eq "resume bad login exit" 1 "$status"
assert_contains "resume bad login msg" "valid GitHub login" "$err"

case_desc="release_hosted_unreadable_claim_left_in_place"
git -C "$ho" update-ref refs/heads/codeo-claim/52 "$(GIT_AUTHOR_NAME=x GIT_AUTHOR_EMAIL=x@x GIT_COMMITTER_NAME=x GIT_COMMITTER_EMAIL=x@x git -C "$ho" commit-tree -m hello "$(git -C "$ho" hash-object -w -t tree /dev/null)")"
status=0; out=$(cd "$project" && CLAUDE_CODE_REMOTE=true bash "$claim" --release 52 "$hc" feat/52 2>/dev/null) || status=$?
assert_eq "exit" 0 "$status"
assert_eq "line" "claim: #52 is claimed on an unreadable claim, not feat/52; left in place" "$out"

case_desc="read_claim_requires_the_issue_line"
io=$(fresh_origin); ic=$(clone_of "$io")
mk_claim_ref "$io" 99 feat/99 alice
git -C "$io" update-ref refs/heads/codeo-claim/7 "$(git -C "$io" rev-parse refs/heads/codeo-claim/99)"
git -C "$ic" fetch -q origin 'refs/heads/codeo-claim/*:refs/remotes/origin/codeo-claim/*'
run_claim --claimed 7 "$ic"
assert_eq "claimed exit" 1 "$status"
assert_contains "claimed message" "does not parse" "$err"
run_claim --claimed 99 "$ic"
assert_eq "own issue still parses" 0 "$status"
i_wt=$(worktree_for "$ic" feat/7-x 7 "Engineer A" a@example.com)
run_claim 7 feat/7-x "$i_wt" alice
assert_eq "fresh exit" 2 "$status"
assert_contains "fresh message" "message does not parse" "$err"
claim_before=$(git -C "$io" rev-parse refs/heads/codeo-claim/7)
run_claim --release 7 "$ic" feat/99
assert_eq "release exit" 0 "$status"
assert_eq "release line" "claim: #7 is claimed on an unreadable claim, not feat/99; left in place" "$out"
assert_eq "claim stays" "$claim_before" "$(git -C "$io" rev-parse refs/heads/codeo-claim/7)"

case_desc="n_must_be_numeric"
no=$(fresh_origin); nl=$(clone_of "$no")
mk_claim_ref "$no" 7 feat/7 alice
n_refs_before=$(git -C "$no" for-each-ref)
n_wt=$(worktree_for "$nl" feat/n 7 "Engineer A" a@example.com)
for bad in '7 --all' '../x' '7x'; do
    run_claim --release "$bad" "$nl" feat/n
    assert_eq "release [$bad] exit" 1 "$status"
    assert_contains "release [$bad] message" "<issue> must be a number, got '$bad'" "$err"
    run_claim --resume "$bad" feat/n "$n_wt" "$(git -C "$n_wt" rev-parse HEAD)" alice
    assert_eq "resume [$bad] exit" 1 "$status"
    assert_contains "resume [$bad] message" "<issue> must be a number, got '$bad'" "$err"
    run_claim "$bad" feat/n "$n_wt" alice
    assert_eq "fresh [$bad] exit" 1 "$status"
    assert_contains "fresh [$bad] message" "<issue> must be a number, got '$bad'" "$err"
done
assert_eq "origin refs unchanged" "$n_refs_before" "$(git -C "$no" for-each-ref)"

case_desc="hook_text_is_not_a_race"
for text in "error: got X but expected Y" "rejected: incorrect old value provided"; do
    resume_setup 33 feat/33
    printf '#!/bin/sh\necho "%s" >&2\nexit 1\n' "$text" > "$rs_o/.git/hooks/pre-receive"
    chmod +x "$rs_o/.git/hooks/pre-receive"
    tip_before=$(git -C "$rs_o" rev-parse refs/heads/feat/33)
    run_claim --resume 33 feat/33 "$rs_wt" "$rs_seen" alice
    assert_eq "[$text] exit" 1 "$status"
    assert_contains "[$text] git's stderr" "$text" "$err"
    assert_not_contains "[$text] not moved" "moved since" "$err"
    assert_not_contains "[$text] not resumed" "resumed since" "$err"
    assert_not_contains "[$text] not claimed" "already claimed" "$err"
    assert_eq "[$text] tip unchanged" "$tip_before" "$(git -C "$rs_o" rev-parse refs/heads/feat/33)"
done

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
