#!/usr/bin/env bash
# The intake branch, codeo/intake: where the issue step commits its dossiers, which exist before
# any feature branch does and must never be committed to the base branch, and where every
# workflow's shared state lives — the triage ledger and the leases.
#
#   intake.sh commit <dir> <message> [--drop <old-dir>]
#   intake.sh restore <dir>
#   intake.sh draft-dir <slug>
#   intake.sh run-file <triage|cleanup>
#   intake.sh lease take <resource> <N> <purpose> [--override <reason>]
#   intake.sh lease wait <resource> <N>
#   intake.sh lease steal <resource> <N> "<reason>"
#   intake.sh lease release <resource> <N>
#   intake.sh lease release-all <N>
#   intake.sh lease check <resource> [N]
#   intake.sh lease list [--tsv]
#
# commit and restore:
#   commit puts .codeo/intake/<dir>/ as it stands in the working tree onto codeo/intake, and pushes
#   it. commit adds and updates files and deletes only what --drop names; a file missing from this
#   clone is left on the branch. --drop removes <old-dir> from the branch in the same commit (the
#   rename from new-<slug>.<login> to <N> once the issue is filed). restore writes any file of .codeo/intake/<dir>/ that the branch
#   has and this clone does not; a file already here is left alone, as it may carry answers not yet
#   committed. Neither reads the project config.
#
# commit triage and cleanup:
#   commit triage and commit cleanup add only the caller's own run files and the shared records:
#   ledger.md (triage), removed/ (cleanup), and files named <YYYY-MM-DD>.<login>.md or
#   <YYYY-MM-DD>.<login>.<n>.md (a second run that day). Another login's file or a legacy unowned
#   <date>.md is not added, so a stale local copy never overwrites origin's; a file left out stays on
#   the branch untouched. These two need the login (codeo_whoami's `codeo:` line when it fails).
#
# run-file:
#   run-file triage|cleanup prints one line, resume<TAB><path> or new<TAB><path>, the path relative to the
#   project root. It reads origin's branch (stale-ok fetch, like restore) and the local folder and looks
#   at the caller's run files of every day. A run is open when it has a `### Q` line and its `## Outcome`
#   section is empty or begins `_Pending`; the newest open run (greatest date, then counter) is resumed,
#   otherwise the next free counter over today's files (UTC; $CODEO_TODAY overrides the date, for tests)
#   is new. Counters are read in base 10. Any other argument is a usage error.
#   When origin has finished a run the local copy still holds as open, run-file rewrites the stale copy
#   from origin; when the open local copy holds edits origin never saw, run-file (and commit) stops with
#   one `intake:` line naming the file and overwrites nothing.
#
# draft-dir and whose draft it is:
#   draft-dir prints new-<slug>.<login>, the directory this engineer's issue draft lives in, so two
#   engineers drafting the same slug do not collide. The slug is lowercase letters, digits and single
#   hyphens; the login comes from codeo_whoami, and a failure there ends the verb with its one
#   `codeo:` line. A login and a slug never hold a dot, so everything after the first dot of a new-*
#   directory is its owner. commit of a new-* directory, and --drop of one, is refused when the owner
#   is not the caller (the login is compared without regard to case); a new-* name with no dot
#   names no owner and is refused, telling the caller to rename it. Only drafts, run files, run-file and the lease
#   verbs need a login: commit <N> and restore never call gh.
#
# lease take:
#   A lease is a lock on an exclusive resource, under .codeo/intake/leases/. The resource must be
#   one the config's resources[] lists; an entry with "parameterised": true stands for
#   <name>:<suffix> (the suffix letters, digits, '.', '_' or '-'), never the bare name. A take fails
#   naming the holder while another issue holds it. A plain resource x_y and a parameterised x:y
#   share the lease file name x_y, so avoid configuring both.
#   The config's environment.resource alone has side effects. Its take needs the branch to contain
#   origin/<baseBranch>, since the environment is about to run this branch and one missing merged
#   work would roll it back. It then publishes the lease first — the push is the compare-and-swap —
#   and only then runs the environment.hooks, in order: start, preflight, activate. A take that
#   loses the race runs no hook and no revoke. A non-zero exit from any of them refuses the take,
#   --override or not: the lease is removed in a second commit (the issue's own wait is not
#   restored), revoke runs, and the take exits 1. An interruption (INT, TERM) or an abort while the
#   hooks run does the same. If origin refuses that removal, the line says to run
#   `intake.sh lease release` and revoke still runs. A holder's own re-take runs the hooks again and
#   keeps the lease (and its activation) whatever they answer.
#   A retry after a push whose answer was lost recognises its own landed lease by the take: nonce and runs
#   the hooks once; `took` is printed after a re-read of origin finds the lease still the caller's; when origin
#   cannot be re-read, a warning says so and `took` is printed from the last read.
#   Who holds a lease: the file records issue, branch, by, checkout, since and purpose (then override,
#   stolen-from, and take, a per-take nonce written by `lease take` only). by is the login from codeo_whoami; checkout is codeo_machine_label of the
#   lock's host (the host's own label with no lock). take, wait, release, release-all and steal need a
#   login (codeo_whoami's `codeo:` line when there is none); check needs one only when the lease
#   records a checkout. An old lease without one (codeo 1.0.14 or earlier) is held by the caller whose login
#   matches its by:; when its by: is an email (written when the login could not be resolved) nobody
#   holds it, and it is taken over only with steal, which the queue and the age check gate. A lease that
#   records a checkout keeps the strict login and checkout rule. The holder is the
#   same login (case-insensitively) and, when the lease records a checkout, the same checkout. A
#   take of a lease its issue holds from another checkout or login is refused before any hook, and
#   a release by anyone else is refused; release-all leaves such a lease, releases the rest and
#   exits 1. check exits 1 naming the holder when it is not the caller's, and 2 when it cannot tell who is asking.
#   --override <reason> applies to environment.resource only. The reason is exported to the hooks
#   as CODEO_OVERRIDE — whether it excuses anything is the hooks' decision — and recorded as the
#   lease's last line, "override: <reason>". A holder's re-take with --override replaces that
#   line; one without it drops a stale one.
#
# The hooks:
#   Each is a shell command from the config, run with `bash -c` from the project root with
#   CODEO_ISSUE (digits), CODEO_RESOURCE and CODEO_OVERRIDE (empty without --override) exported;
#   its stdout and stderr are the caller's. An absent hook is skipped, and with no
#   environment.resource configured no environment hook runs at all. On a take the hooks see the
#   lease already on origin, and revoke must be safe to run when activation never finished.
#   environment.hooks.deployed is not read here.
#
# lease wait and the queue:
#   A wait queues an issue behind the holder, and the queue binds: while any earlier wait has right
#   of way — each waiter in turn, its clock starting when the one ahead of it ends, for
#   CODEO_LEASE_GRACE_SECONDS (default 3600) — a take by any other issue is refused naming the
#   first live one. A second wait by an issue already queued says it is already waiting; once its
#   right of way has lapsed and the lease is free, it is renewed instead.
#   The queue's order is the order origin accepted the waits: the position of the commit that added
#   each wait file on the intake branch, not the since: each writer stamped (since is shown, never
#   sorts). The remaining limit is the clock: a commit time or since is the writer's own clock, so
#   a right of way is measured as a duration from it, clamped never later than now, never earlier
#   than the lease's freeing or the wait ahead's end — never trusted as an instant.
#   A renewed wait (rewritten in place) keeps its original position, so a waiter who keeps renewing
#   is not pushed behind later arrivals; a wait whose file was removed and recorded again is a new
#   add and takes a new position, behind everyone queued meanwhile. A writer's commit time in the
#   future still slides the start to now until that time passes, so such a wait holds right of way
#   for the grace from then. In a shallow clone positions can tie, and ties fall back to issue number.
#
# lease steal:
#   intake.sh lease steal <resource> <N> "<reason>" takes a lease from a holder that has gone quiet,
#   and leaves a record of it. The reason is required. It is refused, exit 1 and one line each, when
#   the resource is not held; the caller (issue N, same login and checkout) already holds it;
#   another waiter has right of way (the line names whose turn, as a take does); the holder's live
#   signal — issue, login by: and, when recorded, machine checkout:, read through live.sh fetch and
#   list --tsv — is fresh, or the signals cannot be fetched; or, unless the caller is the lease
#   issue's recorded owner (N is the lease's issue, the lock is N's, and `lock.sh verify --no-live`
#   passes — a takeover from another checkout of the same issue), the holder's last sign of life is
#   newer than CODEO_LEASE_STALE_SECONDS (default 86400; the line says when it will be stale). The
#   sign of life is the newest of the lease's since: (never later than now) and the committer time
#   of origin's tip of the lease's branch: (a branch origin lacks counts for nothing).
#   Success is one commit: the lease rewritten to the caller with `stolen-from: #<M> by <login> in
#   <checkout>`, a record leases/stolen/<lease-file>-<N>-<UTC yyyymmddThhmmssZ>.md (-<pid> is added to the
#   name when origin already holds it; the record has resource, who
#   stole from whom, the old since:, the last sign of life and where it came from, the reason), and
#   the caller's own wait dropped. The push is the compare-and-swap, retried as a take is, and every
#   check is made again on the new tip, so of two simultaneous steals one wins and the other is
#   refused. An environment resource then runs the hooks as a take does (and needs the branch to
#   contain origin/<baseBranch> first); a hook failure releases the lease again, runs revoke, and
#   the stolen/ record stays. hooks.onLeaseChange runs. `lease list` shows stolen-from. Nothing ever
#   removes a stolen/ record: release and release-all leave leases/stolen/ alone.
#
# lease release and release-all:
#   release-all and wait write an issue's rows, so they run only for the issue this checkout's lock
#   names and `lock.sh verify --no-live` passes for; otherwise "intake: #<N> is not yours to change —
#   <the verify line>", exit 1, nothing changed. A lease record with no issue line is unreadable
#   everywhere (exit 2, nothing changed; `list` shows it as unreadable).
#   A release is refused from an issue that does not hold the lease; releasing environment.resource
#   runs the revoke hook. release-all releases everything an issue holds and waits for; it removes
#   no leases/stolen/ record.
#
# lease check:
#   Exits 0 when N (default: the issue of .codeo/active) holds <resource> on origin, 1 when not
#   (naming the holder), 2 when origin cannot be asked or, for a lease that records a checkout, when
#   the caller's login cannot be resolved (a checkout-less old lease needs no login lookup). It fetches strictly and publishes nothing;
#   after a failed fetch it asks origin whether the branch exists, so it never answers from a ref it
#   could not refresh. With no .codeo/active and no N, exit 1: a checkout with no workflow holds
#   nothing.
#
# lease list --tsv:
#   Prints one line per lease instead of the human form, tab-separated:
#   held|waiting<TAB>resource<TAB>issue<TAB>by<TAB>since<TAB>checkout (issue is digits, no #; checkout
#   is empty for an old lease). Held leases come
#   first, then waiting ones, each in git ls-tree order; nothing is printed when there is no lease
#   or no intake branch.
#
# Every lease decision is read from origin's branch after a fetch. An origin that does not answer
# at all is fatal: `take`, `wait`, `release` and `release-all` fail and say so, and `list` answers
# from the last fetch and says it may be stale. A failed fetch from a reachable origin (the branch
# not created yet, or a transient fetch failure) continues from the last-fetched ref, except
# `check`, which asks origin whether the branch exists and never answers from a ref it could not
# refresh. A push origin refused is retried, never reported as done — and a refused lease push
# moves nothing locally, so no later push from this clone can carry a lease origin never granted. A
# refused commit does keep its local commit, as its PUSH FAILED line says.
#
# After every lease change that reaches origin (take, wait, release, once per `release-all` that
# removed anything) it runs the config's hooks.onLeaseChange, when there is one, best effort: a
# push to the intake branch is how the change lands, and nothing else watches that branch for
# whoever reports on it. Its stdout is discarded and a failure is one stderr line, never a failure
# of the verb — the lease is already on the branch.
#
# None of these checks the branch out, touches the index, or changes what is checked out: every
# commit is built in a throwaway index with plumbing, so it works from any branch or checkout,
# dirty or not. Several engineers push here at once, so a rejected push is rebuilt on origin's new
# tip and retried — safe because `commit` only adds and updates files and deletes only what --drop
# names, so a retry cannot delete a file another writer added. A commit of an issue's or a draft's
# directory (<N> or new-<slug>.<login>) puts this clone's copy of every file in the directory on the
# branch, so a clone holding an older copy of a file that another clone has since changed puts the
# older copy back. commit triage and commit cleanup add only the caller's own run files and the
# shared records, and triage/ledger.md is merged by fingerprint, so neither puts back another
# engineer's file.
#
# Needs git and jq (lib/time.sh turns ISO times and epoch seconds into each other with jq; the lease times use it).
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/identity.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/machine.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/time.sh"
[[ -n $CODEO_PROJECT_ROOT ]] || codeo_die "not inside a git repository"
cd "$CODEO_PROJECT_ROOT"

branch=codeo/intake
# Relative to the project root: git trees and every path the pipeline records are relative.
base=${CODEO_STATE_DIR#"$CODEO_PROJECT_ROOT"/}/intake
attempts=6
# release-all defers its onLeaseChange and runs it once at the end if any removal asked for one.
# One that exits through push_failed or die after publishing a removal drops that pending run:
# acceptable, as the command is best effort.
defer_notify=
notify_pending=
# strict: a fetch of origin that fails because origin is unreachable is fatal, since no lease
# decision may come from a stale ref. list, commit and restore set stale-ok and read what they have.
fetch_mode=strict
# What the hooks are told, set once the lease verb has parsed its arguments. Globals rather than
# lease()'s locals because the revoke trap can fire after the frame that set them is gone.
hook_issue=
hook_resource=
hook_override=
# Whether abort_take announces its removal to hooks.onLeaseChange: set when the take or steal being
# undone changed what origin held before it (a steal always; a take that ended waits).
abort_notify=
# environment.resource, read by lease() once the config is known to be usable.
env_resource=

die() { echo "intake: $*" >&2; exit 1; }

# Randomized sub-second backoff between push retries to reduce lockstep contention across concurrent developers.
retry_backoff() {
    local attempt=$1
    [[ ${CODEO_INTAKE_BACKOFF:-1} != 0 ]] || return 0
    local ms=$((attempt * 50 + RANDOM % 100))
    local sec=$((ms / 1000)) frac=$((ms % 1000))
    sleep "$(printf '%d.%03d' "$sec" "$frac")"
}

# Collapse CR, LF, and TAB to spaces and trim outer whitespace so values written to lease files
# cannot inject extra key: value lines.
sanitize_line() { printf '%s' "$1" | tr '\r\n\t' '   ' | sed 's/^ *//; s/ *$//'; }

# Strict allowlist for intake commit <dir>, --drop, and restore <dir>:
# allows triage, cleanup, numeric issue dirs, and new-<slug>.<login> (plus cleanup/removed/<N>.md
# for --drop); rejects /, ., .., leases, and arbitrary nested paths.
validate_intake_dir() {
    local label=$1 d=${2:-}
    [[ -n $d ]] || die "$label must not be empty"
    if [[ $label == "--drop directory" && $d =~ ^cleanup/removed/[0-9]+\.md$ ]]; then
        return 0
    fi
    if [[ $d == */* || $d == "." || $d == ".." || $d == "leases" ]]; then
        die "invalid $label '$d': must be triage, cleanup, an issue number, or new-<slug>.<login>"
    fi
    if [[ $d == "triage" || $d == "cleanup" || $d =~ ^[0-9]+$ || $d =~ ^new-[a-z0-9-]+\.[A-Za-z0-9-]+$ ]]; then
        return 0
    fi
    if [[ $d =~ ^new-[a-z0-9-]+$ ]]; then
        die "$d names no owner: rename it to $d.<your login> (git mv) and run it again"
    fi
    die "invalid $label '$d': must be triage, cleanup, an issue number, or new-<slug>.<login>"
}

# The login of whoever is acting, or the one `codeo:` line of codeo_whoami and exit 1. A draft
# directory (new-<slug>.<login>), run-file, commit triage|cleanup and the lease write verbs need it;
# commit <N> and restore never call gh.
me_row() {
    local row login
    row=$(codeo_whoami) || exit 1
    login=${row%%$'\t'*}
    # An unverified login in a hosted web session can be any string; a file name parses only letters,
    # digits and hyphens.
    [[ $login =~ ^[A-Za-z0-9-]+$ ]] || die "\"$login\" cannot name a file: a login holds letters, digits and hyphens (set CODEO_GITHUB_LOGIN to your GitHub login)"
    printf '%s\t%s\n' "$login" "${row#*$'\t'}"
}
me() { local row; row=$(me_row) || exit 1; printf '%s\n' "${row%%$'\t'*}"; }

# Verified GitHub User login required before mutating drafts or shared triage/cleanup runs.
me_verified() {
    local row login type
    row=$(me_row) || exit 1
    login=${row%%$'\t'*}
    type=${row#*$'\t'}
    [[ $type == User ]] || die "$login is not verified ($type) — a verified GitHub login is required to commit drafts or triage/cleanup runs"
    printf '%s\n' "$login"
}

# Refuses a new-*.<login> directory that is not the caller's (and requires a verified User login).
# A login and a slug hold letters, digits and hyphens, never a dot, so everything after the first dot
# is the owner, compared without regard to case. A new-* name with no dot names no owner and is refused.
guard_draft() {
    local d=$1 owner who
    [[ $d == new-* ]] || return 0
    [[ $d == *.* ]] || die "$d names no owner: rename it to $d.<your login> (git mv) and run it again"
    owner=${d#*.}
    who=$(me_verified) || exit 1
    [[ $(lc "$owner") == "$(lc "$who")" ]] || die "$d belongs to $owner, not $who"
}

# <text> in lowercase: a GitHub login is case-insensitive.
lc() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# new-<slug>.<login>, the directory this engineer's issue draft lives in.
draft_dir() {
    local slug=${1:-} who
    [[ $slug =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || die "draft slug must be lowercase letters, digits and hyphens, got [$slug]"
    who=$(me) || exit 1
    echo "new-$slug.$who"
}

# The newer of the local branch and origin's, after a fetch. Diverged, origin's wins when every
# local-only commit touches nothing but the paths given — the ones the caller is about to re-add
# from the working tree or remove anyway, which is what a push that lost a race leaves behind.
# Anything else is the engineer's to reconcile. With no paths, a reader, origin's wins with a
# warning: what other people pushed is the shared truth.
tip() {
    if ! git fetch -q origin "+refs/heads/$branch:refs/remotes/origin/$branch" 2>/dev/null; then
        # The refspec also fails for a branch origin has not got yet, which is no outage: the first
        # lease ever creates it. Only an origin that will not answer at all is unreachable.
        # --heads: this is a reachability probe, and heads are the cheapest answer — tags are not
        # wanted. --exit-code is not either: an origin with no branch yet is reachable.
        if ! git ls-remote -q --heads origin >/dev/null 2>&1; then
            if [[ $fetch_mode == strict ]]; then
                die "origin is unreachable — could not fetch $branch, and no lease decision is made from a stale ref"
            fi
            echo "intake: origin is unreachable — reading $branch as of the last fetch, which may be stale" >&2
        fi
    fi
    local here there path own
    here=$(git rev-parse -q --verify "refs/heads/$branch" || true)
    there=$(git rev-parse -q --verify "refs/remotes/origin/$branch" || true)
    if [[ -z $here || -z $there ]]; then echo "${here:-$there}"; return 0; fi
    if git merge-base --is-ancestor "$there" "$here"; then echo "$here"; return 0; fi
    if git merge-base --is-ancestor "$here" "$there"; then echo "$there"; return 0; fi
    if (($# == 0)); then
        echo "intake: local $branch has diverged from origin's; reading origin's" >&2
        echo "$there"
        return 0
    fi
    while IFS= read -r path; do
        own=
        for p; do [[ $path == "$p" || $path == "$p"/* ]] && own=1; done
        [[ -n $own ]] || die "local $branch has unpushed commits touching $path; reconcile them by hand"
    done < <(git diff --name-only "$(git merge-base "$here" "$there")" "$here")
    echo "$there"
}

# A commit on <parent> with <drop> removed and each remaining path taken from the working tree,
# echoed; <parent> itself is echoed when that changes nothing. Its own index, so the real one —
# and whatever the engineer has staged — is untouched.
build() {
    local parent=$1 message=$2 drop=$3 dropped
    shift 3
    # <drop> may name several paths, space-separated (none contains a space: resource suffixes and
    # issue numbers are restricted so).
    read -ra dropped <<< "$drop"
    (
        # Inside the git dir rather than mktemp's /tmp, which a native Windows git cannot see when
        # MSYS path conversion is off.
        GIT_INDEX_FILE=$(git rev-parse --git-path "intake-index.$$")
        export GIT_INDEX_FILE
        trap 'rm -f "$GIT_INDEX_FILE"' EXIT
        if [[ -n $parent ]]; then git read-tree "$parent"; else git read-tree --empty; fi
        # -f: a row rewritten on origin since this clone last wrote it differs from the index entry.
        ((${#dropped[@]} == 0)) || git rm -f -r -q --cached --ignore-unmatch -- "${dropped[@]}"
        # -f: the intake directory is ignored on every other branch. --ignore-removal: a file absent
        # from this clone is one it never restored, not one to delete; only <drop> removes. Without
        # it a directory pathspec stages those deletions.
        (($# == 0)) || git add -f --ignore-removal -- "$@"
        local tree
        tree=$(git write-tree)
        if [[ -n $parent && $tree == "$(git rev-parse "$parent^{tree}")" ]]; then
            echo "$parent"
        else
            # The nonce keeps two takers that build the same tree in the same second from making
            # byte-identical commits: a push of the second would be a no-op that "succeeds".
            git commit-tree "$tree" ${parent:+-p "$parent"} -m "$message" -m "nonce: $$-$RANDOM-$(date -u +%s%N)"
        fi
    )
}

# Push <commit> by sha and move the local branch only once origin took it, so a refused lease push
# leaves nothing a later push could carry (a lease nobody was granted, or a removal nobody
# accepted); `commit` is the one caller that keeps a refused commit, and moves the ref itself.
# Non-zero when origin refused it — almost always because someone else pushed first.
publish() {
    git push -q origin "$1:refs/heads/$branch" && git update-ref "refs/heads/$branch" "$1"
}

# hook_base_branch: resolve the trusted base branch on origin (preferring origin/HEAD over working-tree
# .codeo/config.json so an unmerged PR cannot redirect hook config reads to a PR branch).
hook_base_branch() {
    local head_ref="" b="" cfg_b=""
    head_ref=$(git symbolic-ref -q refs/remotes/origin/HEAD 2>/dev/null || true)
    head_ref=${head_ref#refs/remotes/origin/}
    if [[ -n $head_ref && $head_ref != -* && $head_ref != *..* ]]; then
        cfg_b=$(git show "origin/$head_ref:.codeo/config.json" 2>/dev/null | jq -r '.baseBranch // empty' 2>/dev/null || true)
        if [[ -n $cfg_b && $cfg_b =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && $cfg_b != *..* ]]; then
            b=$cfg_b
        else
            b=$head_ref
        fi
    fi
    if [[ -z $b ]]; then
        cfg_b=$(codeo_cfg '.baseBranch' 2>/dev/null || true)
        if [[ -n $cfg_b && $cfg_b =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ && $cfg_b != *..* ]]; then
            b=$cfg_b
        fi
    fi
    printf '%s\n' "${b:-main}"
}

# hook_cfg <jq-filter>: read an executable hook command from committed origin/<baseBranch>:.codeo/config.json
# by default (CODEO_ALLOW_WORKING_TREE_HOOKS=1 opts in to working-tree config for local hook development).
# Returns 0 with command on stdout, 1 when absent, 2 when refused (working-tree hook exists without readable base).
hook_cfg() {
    local filter=$1 base_b="" wt_val="" base_cfg="" base_val=""
    if [[ ${CODEO_ALLOW_WORKING_TREE_HOOKS:-0} == 1 ]]; then
        codeo_cfg "$filter" 2>/dev/null
        return $?
    fi
    base_b=$(hook_base_branch)
    wt_val=$(codeo_cfg "$filter" 2>/dev/null || true)
    if base_cfg=$(git show "origin/$base_b:.codeo/config.json" 2>/dev/null) && [[ -n $base_cfg ]] && jq empty <<<"$base_cfg" 2>/dev/null; then
        base_val=$(jq -r "$filter" <<<"$base_cfg" 2>/dev/null || true)
        [[ $base_val != null ]] || base_val=""
        if [[ -n $wt_val && $wt_val != "$base_val" ]]; then
            echo "intake: warning: working-tree $filter differs from origin/$base_b:.codeo/config.json; using committed origin/$base_b hook (set CODEO_ALLOW_WORKING_TREE_HOOKS=1 to test local edits)" >&2
        fi
        [[ -n $base_val ]] || return 1
        printf '%s\n' "$base_val"
        return 0
    fi
    [[ -n $wt_val ]] || return 1
    echo "intake: refusing to run working-tree $filter without origin/$base_b:.codeo/config.json (fetch origin/$base_b or set CODEO_ALLOW_WORKING_TREE_HOOKS=1)" >&2
    return 2
}

# Runs hooks.onLeaseChange after a lease change reached origin. Never fatal and never on stdout —
# the lease is already on the branch, so nothing here may change the command's status or output.
lease_changed() {
    [[ -z $defer_notify ]] || { notify_pending=1; return 0; }
    local cmd err_file rc=0 reason
    cmd=$(hook_cfg '.hooks.onLeaseChange') || return 0
    err_file=$(mktemp)
    CODEO_ISSUE=$hook_issue CODEO_RESOURCE=$hook_resource CODEO_OVERRIDE=$hook_override \
        bash -c "$cmd" >/dev/null 2>"$err_file" || rc=$?
    if ((rc)); then
        reason=$(sed '/^$/d' "$err_file" | tail -n 1)
        echo "intake: hooks.onLeaseChange failed (${reason:-exit $rc}); the lease change stands" >&2
    fi
    rm -f "$err_file"
    return 0
}

# Runs environment.hooks.<name>, or nothing when the config names none. Its status is the hook's.
run_hook() {
    local cmd rc=0
    cmd=$(hook_cfg ".environment.hooks.$1") || rc=$?
    if ((rc == 1)); then return 0; fi
    if ((rc != 0)); then return 1; fi
    CODEO_ISSUE=$hook_issue CODEO_RESOURCE=$hook_resource CODEO_OVERRIDE=$hook_override bash -c "$cmd"
}

# The revoke hook, never fatal: it runs after a release is already on origin, or on the way out of
# a take that is failing anyway, and neither may be turned into a different outcome by it.
revoke() {
    local rc=0
    run_hook revoke || rc=$?
    ((rc == 0)) || echo "intake: the revoke hook exited $rc — $hook_resource may still be active in this checkout" >&2
    return 0
}

# start, preflight and activate in order; 0 when every one passed, else 1 after naming the first
# that did not.
env_hooks() {
    local name rc
    for name in start preflight activate; do
        rc=0
        run_hook "$name" || rc=$?
        if ((rc)); then
            echo "intake: $hook_resource refused — the $name hook exited $rc${hook_override:+ (--override does not cover a failing hook)}" >&2
            return 1
        fi
    done
}

# A take that published the environment's lease and then failed — a hook refused, or the take was
# interrupted: remove the lease in a second commit (its own wait is not restored), then revoke.
# Globals only, as the EXIT/INT/TERM trap can fire after lease()'s frame is gone. A removal origin
# refuses leaves the lease, and the line says how to release it by hand; revoke runs either way.
abort_take() {
    trap - EXIT INT TERM
    local lease_path attempt parent new
    lease_path=$base/leases/$(lease_file "$hook_resource").md
    for ((attempt = 1; attempt <= attempts; attempt++)); do
        parent=$(tip "$lease_path") || break
        # Only this take's own lease is removed: this issue, held by this login and checkout. A steal
        # from another checkout while the hooks were failing holds a lease that is not ours.
        [[ $(holder "$(origin_tip)" "$lease_path") == "$hook_issue" ]] && same_holder "$(origin_tip)" "$lease_path" || { attempt=0; break; }
        # A failed build ends the loop like a refused push: the "release it with" line, then revoke.
        new=$(build "$parent" "docs(codeo): release $hook_resource from #$hook_issue — a hook refused it" "$lease_path") || break
        if publish "$new"; then
            rm -f "$lease_path"
            echo "intake: #$hook_issue's lease on $hook_resource was removed" >&2
            [[ -z $abort_notify ]] || lease_changed
            attempt=0
            break
        fi
        ((attempt < attempts)) && retry_backoff "$attempt"
    done
    if ((attempt)); then
        echo "intake: could not remove #$hook_issue's lease on $hook_resource — release it with: intake.sh lease release $hook_resource $hook_issue" >&2
    fi
    revoke
}

# Exit 0 when <resource> is the configured environment's.
is_env() { [[ -n $env_resource && $1 == "$env_resource" ]]; }

# The environment is about to run this branch. Missing something already merged, it would roll the
# environment back and test against a base that no longer exists: die unless the branch contains
# origin/<baseBranch>, naming <resource> in the line.
env_base_check() {
    local base_branch
    base_branch=$(codeo_base_branch) || exit 1
    if ! git fetch -q origin "$base_branch" 2>/dev/null; then
        # A failed fetch is an outage only when origin answers nothing at all (the
        # probe tip() uses); otherwise the configured base branch is the thing at fault.
        if git ls-remote -q --heads origin >/dev/null 2>&1; then
            die "branch $base_branch does not exist on origin — check baseBranch in config.json"
        fi
        die "origin is unreachable — could not fetch $base_branch, which $1 must be checked against"
    fi
    git merge-base --is-ancestor "origin/$base_branch" HEAD ||
        die "this branch does not contain origin/$base_branch — merge it in first, then take $1"
}

# The environment lease is on origin: run its hooks with the abort trap up, so a refusal or an
# interruption removes it again. Non-zero after abort_take when a hook refused. A take or a steal
# that lost the race never gets here, so it runs no hook and has nothing to revoke. The traps go up
# before the first hook: a hook may take seconds, and an interruption (Ctrl-C, a closed terminal, a
# killed agent) or a set -e abort in that window would otherwise leave a lease published for an
# environment that never activated. INT and TERM become exits so the EXIT trap runs and the status
# is still signal-style. This runs in the top-level shell (the dispatch calls `lease` directly), so
# the traps are the process's.
granted_hooks() {
    trap abort_take EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    if ! env_hooks; then
        abort_take
        return 1
    fi
    trap - EXIT INT TERM
}

# The holder's last sign of life, from the lease file <path> at <commit>: sets life (epoch seconds)
# and life_evidence. The newest of the lease's since: (clamped to now: a clock that runs ahead is
# not trusted) and the committer time of origin's tip of the lease's branch: (a branch origin does
# not have counts for nothing). Nothing readable at all is life=0.
life=0
life_evidence=
# life_unreadable is the branch's name when origin could not be asked about it: a transient failure
# must never read as an absent branch, so the steal is refused on it (the owner's, which needs no
# age, is not).
life_unreadable=
sign_of_life() {
    local since branch_name t now listed life_ref nofh=
    now=$(date -u +%s)
    life=0 life_evidence="no sign of life recorded" life_unreadable=
    since=$(field "$1" "$2" since)
    if [[ $since =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] && t=$(time_epoch_of_iso "$since" 2>/dev/null); then
        ((t <= now)) || t=$now
        life=$t life_evidence="the lease's since: $since"
    fi
    branch_name=$(field "$1" "$2" branch)
    [[ -n $branch_name && $branch_name != -* ]] && git check-ref-format "refs/heads/$branch_name" 2>/dev/null || return 0
    life_ref="refs/codeo/intake-life/$$"
    if [[ $(git fetch -h 2>&1) == *write-fetch-head* ]]; then nofh=--no-write-fetch-head; fi
    if git fetch -q ${nofh:+"$nofh"} origin "+refs/heads/$branch_name:$life_ref" 2>/dev/null; then
        t=$(git log -1 --format=%ct "$life_ref" 2>/dev/null) || t=
        git update-ref -d "$life_ref" 2>/dev/null || true
        [[ $t =~ ^[0-9]+$ ]] || { life_unreadable=$branch_name; return 0; }
        ((t <= now)) || t=$now
        if ((t > life)); then
            life=$t life_evidence="the tip of $branch_name on origin"
        fi
        return 0
    fi
    git update-ref -d "$life_ref" 2>/dev/null || true
    # The fetch failed: only an origin that answers and has no such branch makes it absent.
    if listed=$(git ls-remote --heads origin "refs/heads/$branch_name" 2>/dev/null); then
        while read -r _ ref; do
            [[ $ref != "refs/heads/$branch_name" ]] || life_unreadable=$branch_name
        done <<< "$listed"
    else
        life_unreadable=$branch_name
    fi
    return 0
}

# Whether the holder of the lease file <path> at <commit> is live: 0 live (a line saying who, on
# stdout), 1 not live, 2 the signals cannot be read (the reason on stdout). A signal is the holder's
# when it is for the lease's issue, by the lease's login and, when the lease records a checkout, on
# that checkout; a lease whose by: is an email (codeo 1.0.14 or earlier) names no login a signal
# could carry, so it has no live holder.
holder_live() {
    local here reason rows i u m h a by checkout issue_m
    here=$(dirname "${BASH_SOURCE[0]}")
    by=$(field "$1" "$2" by)
    checkout=$(field "$1" "$2" checkout)
    [[ $by != *@* ]] || return 1
    issue_m=$(holder "$1" "$2") || { echo "the lease record is unreadable"; return 2; }
    if ! reason=$(bash "$here/live.sh" fetch 2>&1); then
        echo "${reason##*$'\n'}"
        return 2
    fi
    if ! rows=$(bash "$here/live.sh" list --tsv 2>&1); then
        echo "${rows##*$'\n'}"
        return 2
    fi
    while IFS=$'\t' read -r i u m h a; do
        [[ $i == "$issue_m" ]] || continue
        [[ $(lc "$u") == "$(lc "$by")" ]] || continue
        [[ -z $checkout || $m == "$checkout" ]] || continue
        echo "$u on $m ($h) signalled ${a}s ago"
        return 0
    done <<< "$rows"
    return 1
}

# Two triage runs on two machines both append to the one shared file, so a rebuild on a newer tip
# unions the rows by fingerprint rather than letting the later push drop the earlier one's
# decisions. A decision cell starting "deferred" or "fix named" is weak, every other is firm: a weak
# row never replaces a firm one and a firm row always replaces a weak one, whatever the dates. When
# a "|" inside a cell splits a row into extra fragments, every fragment from the Decision column on
# (up to the Date column) is read conservatively so any weak fragment keeps the row weak. Within
# one tier the later Date wins; a tie keeps the local row.
merge_ledger() {
    local parent=$1 ledger=$base/triage/ledger.md theirs merged local_clean
    [[ -n $parent && -f $ledger ]] || return 0
    theirs=$(mktemp)
    merged=$(mktemp)
    local_clean=$(mktemp)
    if git show "$parent:$ledger" 2>/dev/null | tr -d '\r' > "$theirs" && [[ -s $theirs ]]; then
        tr -d '\r' < "$ledger" > "$local_clean"
        awk -F'|' '
            function keep(line,   norm, f, n, key, d, dec, w, j, take) {
                norm = line
                gsub(/\\\|/, "\001", norm)
                n = split(norm, f, "|"); key = f[2]; d = f[n - 1]
                gsub(/ /, "", key); gsub(/ /, "", d)
                # A raw "|" in a cell splits it; escaped "\|" stays inside its cell.
                # Read every fragment from the Decision on conservatively.
                w = 0
                for (j = (n > 5 ? 4 : n - 2); j <= n - 2; j++) {
                    dec = tolower(f[j]); sub(/^[ \t]+/, "", dec)
                    if (dec ~ /^(deferred|fix named)/) w = 1
                }
                if (!(key in row)) order[++count] = key
                if (!(key in row)) take = 1
                else if (weak[key] != w) take = (weak[key] == 1)
                else take = (d >= dated[key])
                if (take) { row[key] = line; dated[key] = d; weak[key] = w }
            }
            /^\| `/ { keep($0); if (FILENAME == ARGV[2]) rows = 1; next }
            FILENAME == ARGV[2] { if (rows) tail[++t] = $0; else head[++h] = $0 }
            END {
                for (i = 1; i <= h; i++) print head[i]
                for (i = 1; i <= count; i++) print row[order[i]]
                for (i = 1; i <= t; i++) print tail[i]
            }' "$theirs" "$local_clean" > "$merged"
        cat "$merged" > "$ledger"
    fi
    rm -f "$theirs" "$merged" "$local_clean"
}

push_failed() {
    local why="no commit reached origin, and local $branch was not advanced"
    [[ ${1:-} != lease ]] || why="no lease change reached origin, and none was kept locally"
    echo "intake: PUSH FAILED after $attempts attempts — $why" >&2
    exit 3
}

# Exit 0 when <name> is a run file of <login> — <YYYY-MM-DD>.<login>.md or <YYYY-MM-DD>.<login>.<n>.md —
# and, when <date> is given, of that day. A login never holds a dot, so the first dot ends the date
# and the next ends the login, which is compared without regard to case.
is_run_file_of() {
    local name=$1 login=$2 date=${3:-} stem day rest
    [[ $name == *.md ]] || return 1
    stem=${name%.md}
    [[ $stem == *.* ]] || return 1
    day=${stem%%.*}
    rest=${stem#*.}
    [[ $day =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || return 1
    [[ -z $date || $day == "$date" ]] || return 1
    [[ $(lc "${rest%%.*}") == "$(lc "$login")" ]] || return 1
    rest=${rest:${#login}}
    [[ -z $rest || $rest =~ ^\.[0-9]+$ ]]
}

# The paths a triage or cleanup commit adds: the ledger (triage) and the removal records (cleanup)
# when there, and the caller's own run files. Another login's file, or a legacy unowned one, stays
# out, so a stale local copy never overwrites what origin has.
run_paths() {
    local dir=$1 who=$2 f
    [[ $dir != triage || ! -f $base/triage/ledger.md ]] || echo "$base/triage/ledger.md"
    [[ $dir != cleanup || ! -d $base/cleanup/removed ]] || echo "$base/cleanup/removed"
    for f in "$base/$dir"/*.md; do
        [[ -f $f ]] || continue
        ! is_run_file_of "${f##*/}" "$who" || echo "$f"
    done
}

# Exit 0 when the run file on stdin is unfinished: it has a `### Q` line, and its `## Outcome` section
# (the lines up to the next `## ` heading or the end of the file) has no non-blank line or begins
# with `_Pending`. A run with no `### Q`, such as a cleanup run, is never open.
run_is_open() {
    awk '
        /^### Q/ { hasq = 1 }
        /^## / { inout = ($0 ~ /^## Outcome[ \t]*$/); next }
        inout && !seen && /[^ \t]/ { seen = 1; first = $0 }
        END { exit !(hasq && (!seen || first ~ /^_Pending/)) }'
}

# Settles the local copy of one run file against <tip>'s, when the local copy is open and origin's
# is finished. A local blob that is a version of the file in <tip>'s history is a stale copy: origin
# wins and the local file is refreshed. Any other local blob holds edits origin has never seen: one
# `intake:` line naming the file, exit 1, nothing overwritten. In every other case the local copy
# wins: a finished local copy is the engineer's deliberate edit, and an open one may carry answers
# not yet committed. <path> is relative to the project root.
reconcile_run() {
    local from=$1 path=$2 theirs blob c
    [[ -n $from && -f $path ]] || return 0
    theirs=$(git show "$from:$path" 2>/dev/null) || return 0
    ! run_is_open <<< "$theirs" || return 0
    run_is_open < "$path" || return 0
    blob=$(git hash-object -- "$path")
    while IFS= read -r c; do
        if [[ $(git rev-parse -q --verify "$c:$path" 2>/dev/null || true) == "$blob" ]]; then
            git show "$from:$path" > "$path"
            return 0
        fi
    done < <(git rev-list --full-history "$from" -- "$path")
    die "$path is still open beside a run already finished on $branch; delete the local file (the finished run stands and run-file starts a new one) or move it to another run file name (nothing was overwritten)"
}

# run-file <triage|cleanup>: where this engineer's run goes. Reads origin's branch and the local
# folder; prints resume<TAB><path> for the caller's newest open run of any day (greatest date, then
# counter), else new<TAB><path> with the next free counter over today's files. Today is
# `date -u +%F`, or $CODEO_TODAY when set (tests). Counters are read in base 10.
run_file() {
    local dir=${1:-} who today name n day max=0 best= bestday= bestn=0 body from
    (($# == 1)) && [[ $dir == triage || $dir == cleanup ]] || die "usage: intake.sh run-file <triage|cleanup>"
    who=$(me) || exit 1
    today=${CODEO_TODAY:-$(date -u +%F)}
    fetch_mode='stale-ok'
    from=$(tip)
    local -A seen=()
    while IFS= read -r name; do
        name=${name##*/}
        is_run_file_of "$name" "$who" || continue
        seen[$name]=1
    done < <({ [[ -z $from ]] || git ls-tree --name-only "$from" -- "$base/$dir/" 2>/dev/null || true
               ls "$base/$dir" 2>/dev/null || true; })
    local -a names=()
    while IFS= read -r name; do
        [[ -z $name ]] || names+=("$name")
    done < <(for name in "${!seen[@]}"; do
                 n=${name%.md}; n=${n#*.}; n=${n:${#who}}; n=${n#.}
                 printf '%s\t%09d\t%s\n' "${name%%.*}" "$((10#${n:-1}))" "$name"
             done | sort | cut -f3)
    for name in ${names[@]+"${names[@]}"}; do
        day=${name%%.*}
        n=${name%.md}
        n=${n#*.}; n=${n:${#who}}; n=${n#.}
        n=$((10#${n:-1}))
        [[ $day != "$today" ]] || ((n <= max)) || max=$n
        # The local file is the one with answers not yet committed, unless it is open beside a run
        # origin has finished. Every name is settled, in (day, counter) order, so a stop never
        # depends on which run is the best one; origin's copy is the fallback.
        reconcile_run "$from" "$base/$dir/$name"
        if [[ $day > $bestday || ( $day == "$bestday" && $n -gt $bestn ) ]]; then
            if [[ -f $base/$dir/$name ]]; then body=$(cat "$base/$dir/$name")
            else body=$(git show "$from:$base/$dir/$name" 2>/dev/null || true); fi
            if run_is_open <<< "$body"; then best=$name bestday=$day bestn=$n; fi
        fi
    done
    if [[ -n $best ]]; then
        printf 'resume\t%s/%s/%s\n' "$base" "$dir" "$best"
    elif ((max == 0)); then
        printf 'new\t%s/%s/%s.%s.md\n' "$base" "$dir" "$today" "$who"
    else
        printf 'new\t%s/%s/%s.%s.%d.md\n' "$base" "$dir" "$today" "$who" $((max + 1))
    fi
}

commit() {
    local dir=${1:?dir} message=${2:?message} drop=
    shift 2
    if [[ ${1:-} == --drop ]]; then
        drop=${2:?old dir}
        shift 2
    fi
    (($# == 0)) || die "usage: intake.sh commit <dir> <message> [--drop <old-dir>]"
    validate_intake_dir "directory" "$dir"
    [[ -z $drop ]] || validate_intake_dir "--drop directory" "$drop"
    guard_draft "$dir"
    [[ -z $drop || $drop == "$dir" ]] || guard_draft "$drop"
    [[ -d $base/$dir ]] || die "$base/$dir does not exist"
    # triage and cleanup hold several engineers' run files: only the caller's own go in, so a stale
    # local copy of anyone else's never overwrites origin's, and a verified GitHub login is required.
    local -a paths=("$base/$dir")
    local who=
    if [[ $dir == triage || $dir == cleanup ]]; then who=$(me_verified) || exit 1; fi

    fetch_mode='stale-ok'
    local attempt parent new
    for ((attempt = 1; attempt <= attempts; attempt++)); do
        parent=$(tip "$base/$dir" ${drop:+"$base/$drop"})
        # Per attempt: the filter reads the tip this attempt builds on.
        if [[ -n $who ]]; then
            mapfile -t paths < <(run_paths "$dir" "$who")
            local p
            for p in ${paths[@]+"${paths[@]}"}; do
                ! is_run_file_of "${p##*/}" "$who" || reconcile_run "$parent" "$p"
            done
        fi
        [[ $dir != triage ]] || merge_ledger "$parent"
        # Nothing to add and no branch yet: a commit would be an empty root commit.
        if [[ -z $parent && ${#paths[@]} -eq 0 ]]; then echo "intake: nothing to commit for $dir"; return 0; fi
        new=$(build "$parent" "$message" "${drop:+$base/$drop}" ${paths[@]+"${paths[@]}"})
        if [[ $new == "$parent" ]]; then echo "intake: nothing to commit for $dir"
        else echo "intake: committed $dir as ${new:0:7}"
        fi
        # Move local refs/heads/codeo/intake only once origin accepts the push (inside publish), so
        # a failed push never leaves local codeo/intake diverged/wedged for future commits or leases.
        publish "$new" && return 0
        echo "intake: push refused (attempt $attempt) — rebuilding on origin's tip" >&2
        ((attempt < attempts)) && retry_backoff "$attempt"
    done
    push_failed
}

restore() {
    local dir=${1:?dir} from path
    validate_intake_dir "directory" "$dir"
    fetch_mode='stale-ok'
    from=$(tip)
    [[ -n $from ]] || die "no $branch branch, locally or on origin"
    git cat-file -e "$from:$base/$dir" 2>/dev/null || die "$branch has no $base/$dir"
    while IFS= read -r path; do
        if [[ -e $path ]]; then
            echo "intake: kept local $path"
        else
            mkdir -p "$(dirname "$path")"
            git show "$from:$path" > "$path"
            echo "intake: restored $path"
        fi
    done < <(git ls-tree -r --name-only "$from" -- "$base/$dir")
}

# The sha origin's intake branch is at, as of the last fetch, or nothing. Never fetches: `tip` already
# did. Decisions ("already holds", "already waiting") read this, builds read `tip`, because `tip` may be
# ahead by a commit origin refused — a dossier from `commit`, never a lease — which the next push
# carries; a lease is only ever read from what origin accepted.
origin_tip() { git rev-parse -q --verify "refs/remotes/origin/$branch" || true; }

# Exit 0 when origin's intake branch holds <path>.
on_origin() {
    local there
    there=$(origin_tip)
    [[ -n $there ]] && git cat-file -e "$there:$1" 2>/dev/null
}

# The issue holding <lease path> at <commit>, or nothing when there is no such file. Status 1 (and
# nothing on stdout) when the file is there but names no issue: a record that cannot be read is not a
# free lease. Callers that act on the answer test the status; under set -e an unguarded assignment
# from it ends the script.
holder() {
    [[ -n $1 ]] || return 0
    git cat-file -e "$1:$2" 2>/dev/null || return 0
    local issue
    issue=$(field "$1" "$2" issue | sed 's/^#//')
    [[ -n $issue ]] || return 1
    echo "$issue"
}

# Says the lease record for <resource> cannot be read, and ends the verb with exit 2 ("could not check").
unreadable_lease() {
    echo "intake: $1's lease record is unreadable — nothing was changed" >&2
    exit 2
}

# Like holder, for the rows `lease list` prints: the word unreadable for a record with no issue line,
# so the row is shown rather than dropped or left blank.
holder_or_unreadable() { holder "$1" "$2" || echo unreadable; }

# Ends the verb unless this checkout's lock names <issue> and lock.sh verify (no live check) passes
# for it: release-all and wait write another issue's rows, so only that issue's verified owner
# runs them. The engineer's override is on `lock.sh verify`, recorded by the skills, not here.
own_issue_or_die() {
    local line
    [[ -f $CODEO_STATE_DIR/active && $(codeo_lock_field issue | sed 's/^#//') == "$1" ]] ||
        die "#$1 is not yours to change — this checkout's lock does not name #$1"
    line=$(bash "$(dirname "${BASH_SOURCE[0]}")/lock.sh" verify --no-live --recorded-override 2>&1) ||
        die "#$1 is not yours to change — ${line##*$'\n'}"
}

# The value of <key>: in the lease file <path> at <commit>, or nothing.
field() { { git show "$1:$2" 2>/dev/null || true; } | sed -n "s/^$3: *//p" | head -n 1; }

# Who is acting, set by lease() for the verbs that write: the GitHub login (codeo_whoami's `codeo:`
# line and exit 1 when there is none) and this checkout, the machine label of the lock's host.
who_login=
who_checkout=
lease_who() {
    local row
    row=$(me_row) || exit 1
    who_login=${row%%$'\t'*}
    who_checkout=$(codeo_machine_label "$(codeo_effective_host)")
}

# Whether the caller (lease_who) holds the lease file <path> at <commit>: the same login without
# regard to case and, when the lease records a checkout, the same checkout.
same_holder() {
    local by checkout
    by=$(field "$1" "$2" by)
    checkout=$(field "$1" "$2" checkout)
    [[ $(lc "$by") == "$(lc "$who_login")" ]] || return 1
    [[ -z $checkout || $checkout == "$who_checkout" ]]
}

# The line that refuses a release by anyone but the holder: <resource> <commit> <lease path>.
not_holder_line() {
    local checkout
    checkout=$(field "$2" "$3" checkout)
    if [[ -z $checkout && $(field "$2" "$3" by) != *@* ]]; then
        echo "$1 is held by $(field "$2" "$3" by) (#$(holder "$2" "$3")) — only the holder releases it; another checkout can steal it once it is stale"
        return 0
    fi
    if [[ -z $checkout ]]; then
        echo "$1 is held by $(field "$2" "$3" by) (#$(holder "$2" "$3")) — the lease predates holder checkouts, so no login holds it; take it over with: intake.sh lease steal $1 <your issue> \"<reason>\" once it is stale"
        return 0
    fi
    echo "$1 is held by $(field "$2" "$3" by)${checkout:+ in $checkout} (#$(holder "$2" "$3")) — only the holder releases it; another checkout can steal it once it is stale"
}

# The commit time (epoch seconds) of the newest commit on origin's intake branch that deleted
# <resource>'s lease file, or nothing when it was never held (or never freed).
lease_freed_at() {
    local there
    there=$(origin_tip)
    [[ -n $there ]] || return 0
    git log -1 --diff-filter=D --format=%ct "$there" -- "$base/leases/$(lease_file "$1").md" 2>/dev/null || true
}

# Every wait for <resource> as "<right of way ends, epoch> <issue> <since>", in queue order: the
# position of the commit that added each wait file on origin's intake branch (git rev-list --count),
# then issue number. since is shown and never sorts. A wait's right of way starts at its since
# (clamped never later than the newest commit touching the wait, nor than now), when the lease
# last freed, or when the wait ahead of it ends,
# whichever is latest — time spent behind a holder, or behind the waiter ahead, is not time spent
# waiting — and lasts the grace. Right of way is cumulative so that every waiter is protected in
# turn, not only the first.
queue_rows() {
    local resource=$1 there prefix file stem n since freed grace=${CODEO_LEASE_GRACE_SECONDS:-3600} start prev_end=0 now adder pos accepted
    there=$(origin_tip)
    [[ -n $there ]] || return 0
    prefix=$(lease_file "$resource")
    freed=$(lease_freed_at "$resource")
    now=$(date -u +%s)
    # A release stamped in the future (a clock that ran ahead) frees the lease now at the latest, so
    # it never delays a waiter past now plus the grace.
    [[ -z $freed ]] || ((freed <= now)) || freed=$now
    # While the lease is held no wait has right of way yet: the clock starts when it frees, so a
    # held lease counts as freeing now.
    # A record that cannot be read is not a free lease: it counts as held.
    [[ -z $(holder "$there" "$base/leases/$(lease_file "$resource").md" || echo unreadable) ]] || freed=$now
    local -a rows=()
    while IFS= read -r file; do
        # Compared as strings, not a regex: a configured name may hold a regex metacharacter.
        stem=$(basename "$file" .md)
        [[ $file == *.md && $stem == "$prefix"-* ]] || continue
        n=${stem#"$prefix"-}
        [[ $n =~ ^[0-9]+$ ]] || continue
        since=$(field "$there" "$file" since)
        # A malformed since is skipped, never handed to date.
        [[ $since =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] || continue
        # The newest commit that added this file, and its place in origin's history.
        adder=$(git log -1 --diff-filter=A --format=%H "$there" -- "$file" 2>/dev/null || true)
        [[ -n $adder ]] || continue
        pos=$(git rev-list --count "$adder")
        accepted=$(git log -1 --format=%ct "$there" -- "$file")
        rows+=("$pos $n $since $accepted")
    done < <(git ls-tree --name-only "$there" -- "$base/leases/waiting/")
    ((${#rows[@]})) || return 0
    while read -r _ n since accepted; do
        start=$(time_epoch_of_iso "$since")
        # A since later than the commit that last wrote the wait, or than now, is a clock that runs ahead.
        ((start <= accepted)) || start=$accepted
        ((start <= now)) || start=$now
        ((${freed:-0} <= start)) || start=$freed
        ((prev_end <= start)) || start=$prev_end
        prev_end=$((start + grace))
        echo "$prev_end $n $since"
    done < <(printf '%s\n' "${rows[@]}" | sort -k1,1n -k2,2n)
}

# The first live wait ahead of <issue> in the cumulative order, for <resource> by an issue other than <issue>:
# right of way is per waiter in turn, not just the earliest. That is a wait sorting before <issue>'s
# own wait (or before an absent one), as "<issue> until <right of way ends, ISO>" or, while the lease is held, "<issue> while the lease is held", or nothing. The
# search stops at <issue>'s own wait only while that wait is live: an expired own wait is skipped
# like any other, so the waiters behind it still hold their turn.
queue_head() {
    local end n now
    now=$(date -u +%s)
    while read -r end n _; do
        ((end > now)) || continue
        [[ $n != "$2" ]] || break
        # While the lease is held the end moves with the clock (the wait's turn starts when it
        # frees), so no time is named: the refusal says what holds the turn instead.
        if [[ -n $(holder "$(origin_tip)" "$base/leases/$(lease_file "$1").md" || echo unreadable) ]]; then
            echo "$n while the lease is held"
        else
            echo "$n until $(time_iso_of_epoch "$end")"
        fi
        return 0
    done < <(queue_rows "$1")
}

# Every wait for <resource> by an issue other than <issue> whose right of way has ended, as
# "<issue> <ended, ISO>" lines.
queue_expired() {
    local end n now
    now=$(date -u +%s)
    while read -r end n _; do
        [[ $n != "$2" ]] || continue
        ((end > now)) || echo "$n $(time_iso_of_epoch "$end")"
    done < <(queue_rows "$1")
}

# Exit 0 when <issue>'s own wait for <resource> is on origin and its right of way has ended.
own_wait_lapsed() {
    local end n now
    now=$(date -u +%s)
    while read -r end n _; do
        [[ $n == "$2" ]] || continue
        ((end <= now)) && return 0
        return 1
    done < <(queue_rows "$1")
    return 1
}

# The configured resources: plain names, then parameterised ones, one per line each.
plain_resources() { codeo_cfg '.resources[]? | select(.parameterised != true) | .name // empty' 2>/dev/null || true; }
parameterised_resources() { codeo_cfg '.resources[]? | select(.parameterised == true) | .name // empty' 2>/dev/null || true; }

# The resources a project lists are the things two branches cannot both change and merge cleanly,
# or the one shared environment; anything else is a typo that would lock nothing anyone checks.
# A parameterised suffix is restricted to characters that are safe in a file name and in the
# space-separated drop list build() takes.
resource_ok() {
    local r=$1 name list=()
    while IFS= read -r name; do
        [[ -n $name ]] || continue
        [[ $r != "$name" ]] || return 0
        list+=("$name")
    done < <(plain_resources)
    while IFS= read -r name; do
        [[ -n $name ]] || continue
        if [[ $r == "$name":* && ${r#"$name":} =~ ^[A-Za-z0-9._-]+$ ]]; then return 0; fi
        list+=("$name:<name>")
    done < <(parameterised_resources)
    local configured=none
    if ((${#list[@]})); then
        configured=$(printf '%s, ' "${list[@]}")
        configured=${configured%, }
    fi
    die "unknown resource $r; configured: $configured"
}

# A file name cannot carry the colon of <name>:<suffix>, so it is spelled _ on disk.
lease_file() { echo "${1//:/_}"; }

# A take's lease is on origin (its push answered, or a later read found its own take: nonce on the
# file): run the environment's hooks, re-read origin's tip, and print the outcome. Non-zero when a
# hook refused. A lease that origin no longer holds for this issue, login and checkout once the hooks
# are done was lost to a steal or a release while they ran: that is fatal, never `took`. It runs in
# lease()'s frame and reads its variables ($resource, $issue, $path, $waiting, $override, expired).
took_lease() {
    local row
    rm -f "$waiting"
    # Granted, so the hooks may run (see granted_hooks).
    ! is_env "$resource" || granted_hooks || return 1
    if git fetch -q origin "+refs/heads/$branch:refs/remotes/origin/$branch" 2>/dev/null; then
        if [[ $(holder "$(origin_tip)" "$path") != "$issue" ]] || ! same_holder "$(origin_tip)" "$path"; then
            # The abort path removes a lease only if it is still this take's own, and revokes.
            ! is_env "$resource" || abort_take
            die "lost the lease while its hooks ran: $resource is no longer held by #$issue for $who_login in $who_checkout"
        fi
    else
        echo "intake: could not re-read $branch from origin after the hooks — $resource is reported as taken from the last read" >&2
    fi
    echo "intake: #$issue took $resource"
    for row in ${expired[@]+"${expired[@]}"}; do
        echo "intake: dropped #${row%% *}'s wait for $resource — right of way ended ${row#* }"
    done
    [[ -z $override ]] ||
        echo "intake: #$issue took $resource WITH OVERRIDE: $override — record it in your dossier's ## Log line"
    lease_changed
}
# Post-publish handler for a steal that landed on origin (either publish succeeded, or a retry
# recognized our own take: nonce): clean local wait, run environment hooks, re-verify ownership on
# origin, print the steal message, and fire hooks.onLeaseChange. Runs in lease()'s frame.
stole_lease() {
    rm -f "$waiting"
    abort_notify=1
    ! is_env "$resource" || granted_hooks || return 1
    if git fetch -q origin "+refs/heads/$branch:refs/remotes/origin/$branch" 2>/dev/null; then
        if [[ $(holder "$(origin_tip)" "$path") != "$issue" ]] || ! same_holder "$(origin_tip)" "$path"; then
            ! is_env "$resource" || abort_take
            die "lost the lease while its hooks ran: $resource is no longer held by #$issue for $who_login in $who_checkout"
        fi
    else
        echo "intake: could not re-read $branch from origin after the hooks — $resource is reported as stolen from the last read" >&2
    fi
    echo "intake: #$issue stole $resource from $steal_from — recorded in $steal_record"
    if ! bash "$CODEO_PLUGIN_ROOT/scripts/authz.sh" audit lease-steal "$issue" "$who_login" "resource=$resource checkout=$who_checkout stolen-from=${steal_from:-previous holder} record=${steal_record:-codeo/intake}" "${reason:-}"; then
        echo "intake: warning: could not post GitHub audit comment for lease steal on #$issue" >&2
    fi
    lease_changed
}

# The resource a lease file's name stands for; `release-all` and `list` print it as the config
# spells it. Only a configured parameterised name's first _ is read back as the colon, so a plain
# name that itself holds an underscore is printed as it is.
lease_name() {
    local name
    while IFS= read -r name; do
        [[ -n $name && $1 == "$name"_* ]] || continue
        echo "$name:${1#"$name"_}"
        return 0
    done < <(parameterised_resources)
    echo "$1"
}

lease() {
    local head there reason_live op=${1:-} resource='' issue='' purpose path waiting attempt parent held new file found='' override='' checked='' lost='' take_nonce='' held_in ls_status row n end drop steal_from='' steal_record=''
    local -a expired=()
    # An unusable config ends the script here, in the top-level shell, in one line: every lease verb
    # reads the resource list from it.
    codeo_cfg .schema >/dev/null || true
    env_resource=$(codeo_cfg .environment.resource 2>/dev/null || true)
    case $op in
        take | release | wait | steal)
            resource=${2:?resource} issue=${3:?issue number}
            resource_ok "$resource"
            [[ $issue =~ ^[0-9]+$ ]] || die "issue must be a number, got $issue"
            path=$base/leases/$(lease_file "$resource").md
            waiting=$base/leases/waiting/$(lease_file "$resource")-$issue.md
            if [[ $op == take || $op == steal ]]; then
                bash "$CODEO_PLUGIN_ROOT/scripts/authz.sh" check lease "$resource" || exit 1
            fi
            lease_who
            # Unconditionally verify the caller owns this issue so no one can pass another issue's
            # number to jump queues, release another issue's lease, or steal on its behalf.
            own_issue_or_die "$issue"
            ;;
    esac
    hook_issue=$issue hook_resource=$resource

    case $op in
        check)
            # Read-only: exit 0 holds, 1 does not, 2 origin cannot be asked — a caller that gates a
            # deploy on this must tell "not yours" from "could not find out".
            resource=${2:?resource}
            resource_ok "$resource"
            issue=${3:-}
            if [[ -z $issue ]]; then
                [[ -f $CODEO_STATE_DIR/active ]] || die "no workflow here — name the issue: lease check <resource> <N>"
                issue=$(sed -n 's/^issue: *#\{0,1\}//p' "$CODEO_STATE_DIR/active" | head -n 1)
            fi
            [[ $issue =~ ^[0-9]+$ ]] || die "issue must be a number, got ${issue:-nothing}"
            path=$base/leases/$(lease_file "$resource").md
            held=
            if ! git fetch -q origin "+refs/heads/$branch:refs/remotes/origin/$branch" 2>/dev/null; then
                # The failed fetch left the last-fetched ref, which may name a holder origin has since
                # dropped, so ask origin whether the branch is there before reading anything from it:
                # exit 2 is "no such branch" (nothing is leased), 0 is a fetch that failed against
                # a branch that exists, and anything else is an origin that does not answer.
                ls_status=0
                git ls-remote -q --exit-code --heads origin "refs/heads/$branch" >/dev/null 2>&1 || ls_status=$?
                case $ls_status in
                    2) ;;
                    0)
                        echo "intake: could not refresh $branch from origin — cannot tell whether #$issue holds $resource" >&2
                        exit 2
                        ;;
                    *)
                        echo "intake: origin is unreachable — cannot tell whether #$issue holds $resource" >&2
                        exit 2
                        ;;
                esac
            else
                held=$(holder "$(origin_tip)" "$path") || unreadable_lease "$resource"
            fi
            if [[ $held == "$issue" ]]; then
                # An old lease records no checkout: it is the issue's alone and asks for no login.
                [[ -n $(field "$(origin_tip)" "$path" checkout) ]] || return 0
                # An identity failure is "cannot find out" (2), never "not held" (1).
                who_login=$(me) || { echo "intake: cannot tell who is asking whether #$issue holds $resource" >&2; exit 2; }
                who_checkout=$(codeo_machine_label "$(codeo_effective_host)")
                ! same_holder "$(origin_tip)" "$path" || return 0
                echo "intake: #$issue holds $resource for $(field "$(origin_tip)" "$path" by) in $(field "$(origin_tip)" "$path" checkout), not for $who_login in $who_checkout" >&2
                return 1
            fi
            echo "intake: #$issue does not hold $resource (${held:+held by #}${held:-not held})" >&2
            return 1
            ;;
        take)
            purpose=$(sanitize_line "${4:?purpose}")
            [[ -n $purpose ]] || die "purpose must not be empty"
            if [[ ${5:-} == --override ]]; then
                [[ -n ${6:-} ]] || die "--override needs a reason: lease take <resource> <N> <purpose> --override <reason>"
                (($# == 6)) || die "usage: intake.sh lease take <resource> <N> <purpose> [--override <reason>]"
                is_env "$resource" ||
                    die "--override applies only to the environment resource${env_resource:+ ($env_resource)}: $resource has no preflight"
                override=$(sanitize_line "$6")
                [[ -n $override ]] || die "--override needs a reason: lease take <resource> <N> <purpose> --override <reason>"
            else
                (($# == 4)) || die "usage: intake.sh lease take <resource> <N> <purpose> [--override <reason>]"
            fi
            hook_override=$override
            take_nonce=$$-$RANDOM-$(date -u +%s)
            ! is_env "$resource" || env_base_check "$resource"
            for ((attempt = 1; attempt <= attempts; attempt++)); do
                parent=$(tip "$path" "$waiting")
                held=$(holder "$(origin_tip)" "$path") || unreadable_lease "$resource"
                if [[ $held == "$issue" ]]; then
                    held_in=$(field "$(origin_tip)" "$path" checkout)
                    same_holder "$(origin_tip)" "$path" ||
                        die "#$issue holds $resource — taken by $(field "$(origin_tip)" "$path" by)${held_in:+ in $held_in} since $(field "$(origin_tip)" "$path" since); this is $who_login in $who_checkout. Its recorded owner can take it over with: intake.sh lease steal $resource $issue \"<reason>\""
                    if [[ $(field "$(origin_tip)" "$path" take) == "$take_nonce" ]]; then
                        # This process's own take: a push whose answer was lost landed. It is the
                        # granted lease, so its hooks have not run yet and run exactly once, here.
                        took_lease || return 1
                        return 0
                    fi
                    if [[ -n $lost ]]; then
                        # This invocation lost a push, so the holder it now reads may be a racer with
                        # this very login and checkout, still inside its own hooks: running them again
                        # here would run them twice. Touch nothing.
                        echo "intake: a concurrent take by the same login and checkout won $resource — it runs its own hooks; take again once it finishes" >&2
                        return 1
                    fi
                    echo "intake: #$issue already holds $resource"
                    if is_env "$resource"; then
                        # Holding it already, this checkout keeps its activation however the hooks
                        # end — never revoked on this path, and no trap is set.
                        if [[ -z $checked ]]; then
                            if ! env_hooks; then
                                echo "intake: #$issue still holds $resource — the lease is unchanged" >&2
                                return 1
                            fi
                            checked=1
                        fi
                        if [[ -z $override ]] &&
                            git show "$(origin_tip):$path" 2>/dev/null | grep '^override:' >/dev/null; then
                            # The hooks pass without one, so the override the lease records is
                            # stale: dropped the same way it was written, or the lease keeps
                            # claiming one was needed.
                            { git show "$(origin_tip):$path" | grep -v '^override:' || true; } > "$path"
                            new=$(build "$parent" "docs(codeo): $resource override dropped for #$issue" "" "$path")
                            if publish "$new"; then
                                echo "intake: the hooks pass without --override — dropped the lease's override line"
                                lease_changed
                                return 0
                            fi
                            continue
                        fi
                        if [[ -n $override ]]; then
                            # Recorded on the lease: its override line is replaced, the rest kept.
                            { git show "$(origin_tip):$path" | grep -v '^override:' || true; } > "$path"
                            echo "override: $override" >> "$path"
                            new=$(build "$parent" "docs(codeo): $resource override for #$issue" "" "$path")
                            if publish "$new"; then
                                echo "intake: #$issue took $resource WITH OVERRIDE: $override — record it in your dossier's ## Log line"
                                lease_changed
                                return 0
                            fi
                            continue
                        fi
                    fi
                    return 0
                fi
                if [[ -n $held ]]; then
                    git show "$(origin_tip):$path" >&2
                    die "$resource is leased to #$held — record the wait with 'lease wait', or ask its holder"
                fi
                head=$(queue_head "$resource" "$issue")
                if [[ -n $head ]]; then
                    die "$resource is #${head%% *}'s turn — it has waited since $(field "$(origin_tip)" "$base/leases/waiting/$(lease_file "$resource")-${head%% *}.md" since) and keeps right of way ${head#* }; record your own wait with 'lease wait', or ask #${head%% *}"
                fi
                expired=()
                while read -r n end; do
                    [[ -z $n ]] || expired+=("$n $end")
                done < <(queue_expired "$resource" "$issue")
                mkdir -p "$(dirname "$path")"
                # take: names this process's take, so a retry after a push whose answer was lost
                # finds its own lease on origin and knows the push landed.
                printf 'issue:   #%s\nbranch:  %s\nby:      %s\ncheckout: %s\nsince:   %s\npurpose: %s\ntake:    %s\n' \
                    "$issue" "$(git branch --show-current)" "$who_login" "$who_checkout" \
                    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$purpose" "$take_nonce" > "$path"
                [[ -z $override ]] || echo "override: $override" >> "$path"
                # Taking the lease ends this issue's wait, in the same commit.
                # A wait whose right of way has ended is dropped with it: the take that finds it
                # expired is the one that grants the lease, so no separate sweep exists.
                drop=$waiting
                for row in ${expired[@]+"${expired[@]}"}; do
                    drop+=" $base/leases/waiting/$(lease_file "$resource")-${row%% *}.md"
                done
                new=$(build "$parent" "docs(codeo): lease $resource for #$issue" "$drop" "$path")
                # The push is the compare-and-swap: refused means someone moved the branch, so the
                # holder is read again rather than the take retried blindly.
                abort_notify=
                ! on_origin "$waiting" && ((${#expired[@]} == 0)) || abort_notify=1
                if publish "$new"; then
                    took_lease || return 1
                    return 0
                fi
                lost=1
                ((attempt < attempts)) && retry_backoff "$attempt"
            done
            push_failed lease
            ;;
        steal)
            # An audited takeover of a lease whose holder has gone quiet: refused unless the holder
            # is not live and, unless the caller is the lease issue's own recorded owner, has shown
            # no sign of life for CODEO_LEASE_STALE_SECONDS. Everything is read again on every
            # attempt: a push that lost the race finds the winner holding the lease, and the winner
            # is neither stale nor the loser's own.
            (($# == 4)) || die "usage: intake.sh lease steal <resource> <N> \"<reason>\""
            local reason stale=${CODEO_LEASE_STALE_SECONDS:-86400} record now by_old checkout_old since_old from owner= verdict first_read= now_read
            reason=$(sanitize_line "$4")
            [[ -n $reason ]] || die "a steal needs a reason: intake.sh lease steal $resource $issue \"<why the holder's lease is dead>\""
            [[ $stale =~ ^[0-9]+$ ]] || die "CODEO_LEASE_STALE_SECONDS must be a number of seconds, got $stale"
            hook_override=
            take_nonce=$$-$RANDOM-$(date -u +%s)
            ! is_env "$resource" || env_base_check "$resource"
            for ((attempt = 1; attempt <= attempts; attempt++)); do
                parent=$(tip "$path" "$waiting" "$base/leases/stolen")
                there=$(origin_tip)
                held=$(holder "$there" "$path") || unreadable_lease "$resource"
                [[ -n $held ]] || die "$resource is not held — take it with: intake.sh lease take $resource $issue <purpose>"
                if [[ $held == "$issue" ]] && same_holder "$there" "$path" && [[ $(field "$there" "$path" take) == "$take_nonce" ]]; then
                    # This process's own steal landed despite a lost push response: run hooks once and verify.
                    stole_lease || return 1
                    return 0
                fi
                now_read=$(git rev-parse -q --verify "$there:$path" 2>/dev/null || true)
                [[ -n $first_read ]] || first_read=$now_read
                if [[ -n $lost && $held == "$issue" && $now_read != "$first_read" ]]; then
                    # This invocation lost a push, and the lease it first read has since changed hands to
                    # the issue itself (its other checkout, or another taker): that one won, and runs its
                    # own hooks. Change nothing. A lease that is unchanged was lost to an unrelated commit.
                    echo "intake: a concurrent steal or take by #$issue won $resource — it runs its own hooks; look at who holds it with: intake.sh lease list" >&2
                    return 1
                fi
                if [[ $held == "$issue" ]] && same_holder "$there" "$path"; then
                    die "#$issue already holds $resource — there is nothing to steal"
                fi
                # The issue's own owner taking its lease over from another checkout jumps nobody: the issue
                # already holds the place. Everyone else's steal meets the queue.
                owner=
                if [[ $held == "$issue" && -f $CODEO_STATE_DIR/active && $(codeo_lock_field issue | sed 's/^#//') == "$issue" ]] &&
                    bash "$(dirname "${BASH_SOURCE[0]}")/lock.sh" verify --no-live >/dev/null 2>&1; then
                    owner=1
                fi
                head=
                [[ -n $owner ]] || head=$(queue_head "$resource" "$issue")
                if [[ -n $head ]]; then
                    die "$resource is #${head%% *}'s turn — it has waited since $(field "$there" "$base/leases/waiting/$(lease_file "$resource")-${head%% *}.md" since) and keeps right of way ${head#* }; a steal does not jump the queue"
                fi
                by_old=$(field "$there" "$path" by)
                checkout_old=$(field "$there" "$path" checkout)
                from="#$held by $by_old${checkout_old:+ in $checkout_old}"
                verdict=0
                reason_live=$(holder_live "$there" "$path") || verdict=$?
                case $verdict in
                    0) die "$from is live — $reason_live; $resource is not stale" ;;
                    2) die "cannot read the live signals ($reason_live) — not stealing $resource from $from blind" ;;
                esac
                sign_of_life "$there" "$path"
                if [[ -z $owner && -n $life_unreadable ]]; then
                    die "could not read $life_unreadable on origin — not judging $from stale without it, and not stealing $resource"
                fi
                now=$(date -u +%s)
                if [[ -z $owner ]] && ((now - life < stale)); then
                    die "$from last showed a sign of life at $(time_iso_of_epoch "$life") ($life_evidence) — $resource is not stale until $(time_iso_of_epoch "$((life + stale))")"
                fi
                since_old=$(field "$there" "$path" since)
                record=$base/leases/stolen/$(lease_file "$resource")-$issue-$(date -u +%Y%m%dT%H%M%SZ).md
                # Two steals by one issue in one second would name one file: the second is told apart.
                ! on_origin "$record" || record=${record%.md}-$$.md
                mkdir -p "$(dirname "$path")" "$(dirname "$record")"
                printf 'issue:   #%s\nbranch:  %s\nby:      %s\ncheckout: %s\nsince:   %s\npurpose: %s\nstolen-from: %s\ntake:    %s\n' \
                    "$issue" "$(git branch --show-current)" "$who_login" "$who_checkout" \
                    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "stolen: $reason" "$from" "$take_nonce" > "$path"
                printf 'resource: %s\nstolen-by: #%s by %s in %s\nstolen-at: %s\nstolen-from: %s\nholder-since: %s\nlast-sign-of-life: %s\nevidence: %s\nreason: %s\n' \
                    "$resource" "$issue" "$who_login" "$who_checkout" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$from" \
                    "$since_old" "$(time_iso_of_epoch "$life")" "$life_evidence" "$reason" > "$record"
                steal_from=$from
                steal_record=$record
                new=$(build "$parent" "docs(codeo): #$issue steals $resource from #$held — $reason" "$waiting" "$path" "$record")
                # The push is the compare-and-swap, as in a take: refused means someone moved the
                # branch, so the holder is read again.
                if publish "$new"; then
                    stole_lease || return 1
                    return 0
                fi
                rm -f "$record"
                lost=1
                ((attempt < attempts)) && retry_backoff "$attempt"
            done
            push_failed lease
            ;;
        wait)
            # The queue binds: while a wait has right of way, a take by anyone else is refused (see
            # queue_head), and the list shows who has been waiting since when. A wait whose right of
            # way has lapsed protects nobody, so on a free lease it is renewed (since: is rewritten to
            # now) rather than reported as already waiting; on a held lease it is left alone, as the
            # holder's time is not time spent waiting.
            local renewed=
            for ((attempt = 1; attempt <= attempts; attempt++)); do
                parent=$(tip "$waiting")
                held=$(holder "$(origin_tip)" "$path") || unreadable_lease "$resource"
                if on_origin "$waiting"; then
                    if [[ -n $held ]] || ! own_wait_lapsed "$resource" "$issue"; then
                        echo "intake: #$issue is already waiting for $resource"
                        return 0
                    fi
                    renewed=1
                fi
                mkdir -p "$(dirname "$waiting")"
                printf 'issue:   #%s\nbranch:  %s\nby:      %s\ncheckout: %s\nsince:   %s\n' \
                    "$issue" "$(git branch --show-current)" "$who_login" "$who_checkout" \
                    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$waiting"
                new=$(build "$parent" "docs(codeo): #$issue waits for $resource" "" "$waiting")
                if publish "$new"; then
                    if [[ -n $renewed ]]; then
                        echo "intake: #$issue's wait for $resource had lapsed — renewed"
                    else
                        echo "intake: #$issue is waiting for $resource"
                    fi
                    lease_changed
                    return 0
                fi
                ((attempt < attempts)) && retry_backoff "$attempt"
            done
            push_failed lease
            ;;
        release)
            for ((attempt = 1; attempt <= attempts; attempt++)); do
                parent=$(tip "$path")
                held=$(holder "$(origin_tip)" "$path") || unreadable_lease "$resource"
                if [[ -z $held ]]; then
                    rm -f "$path"
                    echo "intake: $resource is not leased"
                    # Not leased, but this checkout may still be activated from a take whose
                    # release was lost; revoking an inactive one is the hook's no-op.
                    ! is_env "$resource" || revoke
                    return 0
                fi
                [[ $held == "$issue" ]] || { same_holder "$(origin_tip)" "$path" && die "$resource is leased to #$held, not #$issue — only its holder releases it"; }
                same_holder "$(origin_tip)" "$path" || die "$(not_holder_line "$resource" "$(origin_tip)" "$path")"
                new=$(build "$parent" "docs(codeo): release $resource from #$issue" "$path")
                if publish "$new"; then
                    rm -f "$path"
                    echo "intake: #$issue released $resource"
                    lease_changed
                    ! is_env "$resource" || revoke
                    return 0
                fi
                ((attempt < attempts)) && retry_backoff "$attempt"
            done
            push_failed lease
            ;;
        release-all)
            # Everything an issue has on the board — what it holds and what it waits for — for
            # every exit of the close step.
            issue=${2:?issue number}
            [[ $issue =~ ^[0-9]+$ ]] || die "issue must be a number, got $issue"
            hook_issue=$issue
            lease_who
            own_issue_or_die "$issue"
            local kept=
            # tip's fetch is what makes origin_tip current; origin_tip never fetches.
            tip >/dev/null
            parent=$(origin_tip)
            [[ -n $parent ]] || { echo "intake: no leases"; return 0; }
            # A record that cannot be read may be this issue's: nothing is released until all can be read.
            for file in $(git ls-tree --name-only "$parent" -- "$base/leases/"); do
                [[ $file == *.md ]] || continue
                holder "$parent" "$file" >/dev/null || unreadable_lease "$(lease_name "$(basename "$file" .md)")"
            done
            defer_notify=1
            for file in $(git ls-tree --name-only "$parent" -- "$base/leases/"); do
                [[ $file == *.md ]] || continue
                if [[ $(holder "$parent" "$file") == "$issue" ]]; then
                    if ! same_holder "$parent" "$file"; then
                        echo "intake: $(not_holder_line "$(lease_name "$(basename "$file" .md)")" "$parent" "$file")" >&2
                        kept=1
                        continue
                    fi
                    lease release "$(lease_name "$(basename "$file" .md)")" "$issue"
                fi
            done
            # The releases above moved origin's tip, so the waiting list is read from it afresh.
            hook_issue=$issue hook_resource=
            for file in $(git ls-tree --name-only "$(origin_tip)" -- "$base/leases/waiting/"); do
                [[ $file == */*-"$issue".md ]] || continue
                removed=
                for ((attempt = 1; attempt <= attempts; attempt++)); do
                    parent=$(tip "$file")
                    new=$(build "$parent" "docs(codeo): #$issue stops waiting" "$file")
                    if publish "$new"; then
                        rm -f "$file"
                        echo "intake: #$issue no longer waits ($(basename "$file" .md))"
                        lease_changed
                        removed=1
                        break
                    fi
                    ((attempt < attempts)) && retry_backoff "$attempt"
                done
                [[ -n $removed ]] || push_failed lease
            done
            defer_notify=
            hook_issue=$issue hook_resource=
            [[ -z $notify_pending ]] || lease_changed
            [[ -z $kept ]] || return 1
            echo "intake: #$issue holds and waits for nothing"
            ;;
        list)
            (($# <= 2)) || die "usage: intake.sh lease list [--tsv]"
            local tsv= resource_name
            case ${2:-} in
                "") ;;
                --tsv) tsv=1 ;;
                *) die "usage: intake.sh lease list [--tsv]" ;;
            esac
            fetch_mode='stale-ok'
            parent=$(tip)
            if [[ -n $parent ]]; then
                for file in $(git ls-tree --name-only "$parent" -- "$base/leases/"); do
                    [[ $file == *.md ]] || continue
                    found=1
                    if [[ -n $tsv ]]; then
                        printf '%s\t%s\t%s\t%s\t%s\t%s\n' held "$(lease_name "$(basename "$file" .md)")" "$(holder_or_unreadable "$parent" "$file")" "$(field "$parent" "$file" by)" "$(field "$parent" "$file" since)" "$(field "$parent" "$file" checkout)"
                        continue
                    fi
                    echo "== $(lease_name "$(basename "$file" .md)") — held$(holder "$parent" "$file" >/dev/null || echo " (lease record unreadable)")"
                    git show "$parent:$file"
                done
                for file in $(git ls-tree --name-only "$parent" -- "$base/leases/waiting/"); do
                    found=1
                    if [[ -n $tsv ]]; then
                        resource_name=$(basename "$file" .md)
                        printf '%s\t%s\t%s\t%s\t%s\t%s\n' waiting "$(lease_name "${resource_name%-*}")" "$(holder_or_unreadable "$parent" "$file")" "$(field "$parent" "$file" by)" "$(field "$parent" "$file" since)" "$(field "$parent" "$file" checkout)"
                        continue
                    fi
                    echo "== $(lease_name "$(basename "$file" .md)") — waiting"
                    git show "$parent:$file"
                done
            fi
            [[ -n $found || -n $tsv ]] || echo "intake: no leases"
            ;;
        *) die "usage: intake.sh lease take <resource> <N> <purpose> [--override <reason>] | wait <resource> <N> | release <resource> <N> | steal <resource> <N> \"<reason>\" | release-all <N> | check <resource> [N] | list [--tsv]" ;;
    esac
}

case ${1:-} in
    commit) shift; commit "$@" ;;
    restore) shift; restore "$@" ;;
    draft-dir) shift; draft_dir "$@" ;;
    run-file) shift; run_file "$@" ;;
    lease) shift; lease "$@" ;;
    *) die "usage: intake.sh commit <dir> <message> [--drop <old-dir>] | restore <dir> | draft-dir <slug> | lease … | run-file <triage|cleanup>" ;;
esac
