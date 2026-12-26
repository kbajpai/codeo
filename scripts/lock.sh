#!/usr/bin/env bash
# $CODEO_STATE_DIR/active — the workflow lock: which issue this checkout is bound to. Shared by the
# dev container's start script (host container), a web session's start script (host web) and a
# plain checkout (host local, which the default init takes itself). Only a web session needs the
# branch-checkout step below; container and local differ only in the line that identifies the
# checkout: a container records its volume (or its sandbox, when told with --sandbox), and a plain
# checkout has nothing to identify.
#
#   lock.sh take <container|web|local> [--sandbox <name>] [session-id]
#       Writes $CODEO_STATE_DIR/active from the working tree's dossier and prints what it did, or
#       a TODO line when it could not. Never fails the caller.
#       With CODEO_LOCK_SKIP_PARKED=1 in the environment it takes no lock, and says so in a TODO
#       line, when the dossier it found is parked by claim.sh's rule: more park headings
#       (park_re) in <state>/<N>/close.md than resume lines (resume_re) in <state>/<N>/init.md, both
#       trimmed of trailing whitespace, an absent file counting 0. Decided before any web checkout.
#       Unset, or anything else, it behaves as above.
#       Needs a login (lib/identity.sh codeo_whoami): without one, or when the issue's owner or
#       assignees are someone else, it takes no lock and prints a TODO line. A hosted web session's
#       unverified login ($CODEO_GITHUB_LOGIN) is compared exactly like a verified one. The lock
#       records the codeo version that took it on a `codeo: <version>` line after `host:`, and the login
#       on a `user:` line after that.
#
#   lock.sh verify [--override "<words>"] [--confirm-live "<words>"] [--no-live] [--recorded-override]
#       Exit 0 and "lock: verified #<N> as <login>" when the acting login owns the locked issue and is verified
#       (a web session's unverified $CODEO_GITHUB_LOGIN never is: it is refused with "codeo: <login> is
#       not verified (hosted web session) ..." and passes only with --override, recorded as
#       "override: <login> over unverified"; a could-not-check refusal is not lifted by it);
#       exit 1 and one "codeo:" line on stderr otherwise. Once ownership passes it also refuses, with
#       one "codeo: #<N> was last written by codeo <X>, this is codeo <Y>; update this codeo ..." line,
#       when the newest version stamp (the lock's `codeo:` line, the `cost: codeo <v>` of every Log
#       line in <state>/<N>/*.md, or <state>/done/<N>/*.md once archived) is newer than this codeo or not X.Y.Z; no stamp, or an equal or
#       older one, passes. --override passes one ownership refusal (never a version refusal)
#       and records an `override:` line under ## Notes of the local init.md.
#       --recorded-override (used by intake.sh lease wait / release-all) lifts only the unverified
#       refusal, and only when ## Notes of the issue's local init.md already holds
#       `- <date> — override: <this login> over unverified: "..."`: it prints "lock: verified #<N> as
#       <login> (by recorded override)" and writes nothing. It never lifts an owner or lock-user
#       refusal or a version refusal (the skew check still runs); an unreadable or absent init.md refuses.
#       After ownership and version pass, unless --no-live, it asks `live.sh others` who else is live on
#       the issue and drops the sessions already confirmed in this checkout (<git dir>/codeo-live-confirmed,
#       lines <N><TAB><user><TAB><machine>). Any left: exit 3 and one "codeo: #<N> is live in another
#       session — <user> on <machine> (<host>), <age> ago; ask the engineer, then run verify again with
#       --confirm-live ..." line each. --confirm-live (the engineer's words required) records one
#       `confirmed:` line per such session under ## Notes of the local init.md, remembers it in the
#       confirmed file and passes. Signals that cannot be read pass with the note "live signals unreadable".
#       An ownership refusal is always decided first: without --override a foreign owner never reaches
#       the live check. With --override the live check comes before the override is recorded: while another
#       live session is pending and --confirm-live is not given, verify exits 3 and records nothing (no
#       `override:` line); run it again with the same --override and --confirm-live together, which
#       records the override and then the confirmation.
#
#   lock.sh owner [<N>]
#       Prints the recorded owner login of #<N> (default: the locked issue), or nothing.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/identity.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/time.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/version.sh"
# The dossier globs and git pathspecs below are relative to the repo root, not the caller's cwd.
[[ -z $CODEO_PROJECT_ROOT ]] || cd "$CODEO_PROJECT_ROOT"

# The state directory as git sees it (relative to the repo root, where this runs): dossier paths
# are compared against branch contents, which are never absolute.
state_rel=${CODEO_STATE_DIR#"$CODEO_PROJECT_ROOT"/}

say() { echo "lock: $*"; }

# The park rule of claim.sh --stash-live (same regexes, trimming, and fence-aware sections):
# parked while the park headings in <dossier>/close.md outnumber the resume lines in <dossier>/init.md.
park_re='^### Round [0-9]+ — (.+ — )?(stashed|abandoned)([^[:alnum:]].*)?$'
resume_re='^- .* — resumed: by .* after the (stash|abandon) of '
is_parked() {
    local parks=0 resumes=0
    [[ ! -f $1/close.md ]] || parks=$(codeo_md_section_or_all Outcome < "$1/close.md" | sed 's/[[:space:]]*$//' | grep -cE "$park_re" || true)
    [[ ! -f $1/init.md ]] || resumes=$(codeo_md_section_or_all Log < "$1/init.md" | sed 's/[[:space:]]*$//' | grep -cE "$resume_re" || true)
    ((parks > resumes))
}

# The issue whose init.md header table (before the first `## ` heading, ignoring fences) names <branch>:
# the live dossier at <state>/<N>/ first, else one archived under done/ by close while its PR is open —
# but only an archive the base branch does not have yet, since every branch carries the base branch's
# archive of issues long merged.
find_issue() {
    local branch=$1 path re pre
    # Anchored at column 0 in the preamble: an indented line or anything in a fence/section never counts.
    re="^[|] Branch [|] \`$(printf '%s' "$branch" | sed 's/[][\.*^$+?(){}|]/\\&/g')\`"
    for path in "$state_rel"/[0-9]*/init.md; do
        [[ -f $path ]] || continue
        pre=$(codeo_md_preamble < "$path")
        if grep -qE "$re" <<<"$pre"; then found+=("$path"); fi
    done
    if ((${#found[@]} == 0)); then
        git fetch -q origin "$base" 2>/dev/null || true
        for path in "$state_rel"/done/[0-9]*/init.md; do
            [[ -f $path ]] || continue
            pre=$(codeo_md_preamble < "$path")
            if grep -qE "$re" <<<"$pre"; then
                git cat-file -e "origin/$base:$path" 2>/dev/null || found+=("$path")
            fi
        done
    fi
}

# A local branch of this name exists and is not an ancestor of <target>: `checkout -B <branch>
# <target>` would move it off commits that only it holds, leaving them in the reflog.
stale_local() {
    local branch=$1 target=$2
    git show-ref --verify --quiet "refs/heads/$branch" &&
        ! git merge-base --is-ancestor "$branch" "$target"
}

same_login() { [[ $(printf '%s' "$1" | tr '[:upper:]' '[:lower:]') == "$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')" ]]; }

# recorded_override <file> <login>: succeeds when a non-fenced line under `## Notes` of <file> reads
# `- <YYYY-MM-DD> — override: <login> over unverified: "...` for this login (compared by same_login)
# and its date is valid, not in the future, and within CODEO_OVERRIDE_TTL_DAYS (default 7) of today.
# Fails closed: an unreadable file, no ## Notes, expired/future date, or no matching line fails.
recorded_override() {
    local file=$1 login=$2 notes l d d_epoch today now_epoch ttl_days
    local re='^- ([0-9]{4}-[0-9]{2}-[0-9]{2}) — override: ([^ ]+) over unverified: "'
    [[ -f $file && -r $file ]] || return 1
    ttl_days=${CODEO_OVERRIDE_TTL_DAYS:-7}
    [[ $ttl_days =~ ^[0-9]+$ ]] || ttl_days=7
    today=${CODEO_TODAY:-$(date -u +%F)}
    now_epoch=$(time_epoch_of_date "$today") || return 1
    notes=$(codeo_md_section Notes < "$file") || return 1
    while IFS= read -r l; do
        if [[ $l =~ $re ]] && same_login "${BASH_REMATCH[2]}" "$login"; then
            d=${BASH_REMATCH[1]}
            time_valid_date "$d" || continue
            d_epoch=$(time_epoch_of_date "$d") || continue
            if ((d_epoch <= now_epoch && now_epoch - d_epoch <= ttl_days * 86400)); then
                return 0
            fi
        fi
    done <<<"$notes"
    return 1
}

# write_active_atomic: writes stdin atomically to $CODEO_STATE_DIR/active via temp file + mv.
write_active_atomic() {
    local tmp
    mkdir -p "$CODEO_STATE_DIR"
    tmp=$(mktemp "$CODEO_STATE_DIR/.active.tmp.XXXXXX") || return 1
    if cat > "$tmp" && mv -f "$tmp" "$CODEO_STATE_DIR/active"; then
        return 0
    fi
    rm -f "$tmp"
    return 1
}

# The local dossier file of <issue>: live, else archived under done/. Prints nothing when absent.
local_init() {
    local f
    for f in "$state_rel/$1/init.md" "$state_rel/done/$1/init.md"; do
        [[ -f $f ]] && { printf '%s\n' "$f"; return 0; }
    done
    return 0
}

# verify_conflict <ref>: prints, one per line, the refs under refs/codeo/verify/ that keep git from writing
# <ref> and returns 0: the one that is a proper path-prefix of <ref> (git allows at most one), else every
# ref below <ref>/. Prints nothing and returns 1 when none exists. Deletes nothing.
verify_conflict() {
    local ref=$1 base=refs/codeo/verify rest prefix= part found
    rest=${ref#"$base/"}
    while [[ $rest == */* ]]; do
        part=${rest%%/*}; rest=${rest#*/}
        prefix="$prefix/$part"
        if git show-ref --verify --quiet "$base$prefix"; then printf '%s\n' "$base$prefix"; return 0; fi
    done
    found=$(git for-each-ref --format='%(refname)' "$ref/")
    if [[ -n $found ]]; then printf '%s\n' "$found"; return 0; fi
    return 1
}

# check_owner <issue> <branch> <login> <type>: exit 0 when <login> may act on the issue; 1 with one
# "codeo:" line in $refusal (and $refused_owner) when it belongs to someone else; 2 when it could
# not be checked (no override applies). $note collects what a pass should say. Every login type is
# compared the same way, with the owner and then the assignees; an unverified login (a hosted web
# session's $CODEO_GITHUB_LOGIN) that passes carries the note "not independently verified: hosted
# web session" here, but verify() never lets it satisfy `verify` without --override (take still
# accepts it, to hold the lock). The pushed dossier is read from the private ref refs/codeo/verify/<branch>, which
# the fetch of <branch> writes (never from FETCH_HEAD, which another fetch can overwrite); no such
# branch on origin, or no origin remote at all, means the local dossier; a branch on origin without
# a dossier, or any other failure to reach origin, fails closed.
check_owner() {
    local n=$1 branch=$2 login=$3 type=$4 rc=0 src= p tmp owner date when assignees out ref nofh= ferr conflict login_lc
    refusal= refused_owner= note= owner_src= owner_origin_ref= owner_origin_path=
    [[ $type != unverified ]] || note="not independently verified: hosted web session"
    ref="refs/codeo/verify/$branch"
    if [[ $(git fetch -h 2>&1) == *write-fetch-head* ]]; then nofh=--no-write-fetch-head; fi
    tmp=$(mktemp)
    if git remote get-url origin >/dev/null 2>&1; then
        # ls-remote matches a pattern tail-wise, so a ref refs/x/refs/heads/<branch> could answer;
        # the only effect is that the next fetch fails and the read refuses (fails closed, never a
        # wrong pass): "the fetch of origin's <branch> failed: ..." with git's own words.
        GIT_TERMINAL_PROMPT=0 git ls-remote --exit-code origin "refs/heads/$branch" >/dev/null 2>&1 || rc=$?
        if ((rc == 0)); then
            if ! ferr=$(GIT_TERMINAL_PROMPT=0 git fetch -q ${nofh:+"$nofh"} origin "+refs/heads/$branch:$ref" 2>&1 >/dev/null); then
                conflict=$(verify_conflict "$ref") || conflict=
                ferr=$(printf '%s' "$ferr" | tr -s '[:space:]' ' ')
                ferr=${ferr# }; ferr=${ferr% }
                if [[ $conflict == *$'\n'* ]]; then
                    refusal="codeo: could not check who owns #$n: the stale private refs ${conflict//$'\n'/, } are in the way of $ref: remove them with git for-each-ref --format='delete %(refname)' $ref/ | git update-ref --stdin"
                elif [[ -n $conflict ]]; then
                    refusal="codeo: could not check who owns #$n: the stale private ref $conflict is in the way of $ref: remove it with git update-ref -d $conflict"
                elif [[ -n $ferr ]]; then
                    refusal="codeo: could not check who owns #$n: the fetch of origin's $branch failed: $ferr"
                else
                    refusal="codeo: could not check who owns #$n: cannot reach origin"
                fi
                rm -f "$tmp"; return 2
            fi
            for p in "$state_rel/$n/init.md" "$state_rel/done/$n/init.md"; do
                if git show "$ref:$p" > "$tmp" 2>/dev/null; then
                    src=origin
                    owner_src=origin
                    owner_origin_ref=$ref
                    owner_origin_path=$p
                    break
                fi
            done
            if [[ -z $src ]]; then
                refusal="codeo: could not check who owns #$n: no dossier on origin's $branch"
                rm -f "$tmp"; return 2
            fi
        elif ((rc != 2)); then
            refusal="codeo: could not check who owns #$n: cannot reach origin"
            rm -f "$tmp"; return 2
        fi
    fi
    if [[ -z $src ]]; then
        owner_src=local
        p=$(local_init "$n")
        if [[ -n $p ]]; then cp "$p" "$tmp"; fi
        note="${note:+$note; }branch not on origin: read the local dossier"
    fi
    owner=$(codeo_owner_of_init "$tmp")
    date=$(codeo_owner_date_of_init "$tmp")
    rm -f "$tmp"
    if [[ -n $owner ]] && ! same_login "$owner" "$login"; then
        refused_owner=$owner
        when=claimed
        if [[ -n $date ]]; then when="last resumed $date"; fi
        refusal="codeo: #$n belongs to $owner ($when) — you are $login; ask them, or take it over with /codeo:init #$n"
        return 1
    fi
    if ! out=$(bash "$CODEO_PLUGIN_ROOT/scripts/github.sh" issue view "$n" 2>/dev/null) ||
        ! assignees=$(jq -r '.assignees | join(", ")' <<< "$out" 2>/dev/null); then
        refusal="codeo: could not check who owns #$n: cannot read the issue's assignees"
        return 2
    fi
    login_lc=$(printf '%s' "$login" | tr '[:upper:]' '[:lower:]')
    if [[ -n $assignees ]] && ! jq -e --arg l "$login_lc" '.assignees | map(ascii_downcase) | index($l)' <<< "$out" >/dev/null; then
        refused_owner=${owner:-$assignees}
        if [[ -n $owner ]] && same_login "$owner" "$login"; then
            refusal="codeo: #$n is assigned to $assignees, not $login, though you are its recorded owner — add yourself: github.sh issue assignee-add $n $login"
        else
            refusal="codeo: #$n is assigned to $assignees, not $login — ask them, or take it over with /codeo:init #$n"
        fi
        return 1
    fi
    if [[ -z $owner && -z $assignees ]]; then
        refusal="codeo: #$n has no recorded owner and no assignee — run /codeo:init #$n to record one"
        return 1
    fi
    return 0
}

# Appends one override line to the local dossier's ## Notes (created before ## Outcome when absent),
# ignoring headings inside fenced code blocks.
record_override() {
    local file=$1 line=$2 i notes=-1 outcome=-1 end lines=() fch= flen=0 r ch n rest
    mapfile -t lines < "$file"
    for i in "${!lines[@]}"; do
        r=${lines[i]%$'\r'}
        r=${r#   }; r=${r#  }; r=${r# }
        # Track CommonMark fences so headings inside code blocks are never matched.
        if [[ -z $fch ]]; then
            if [[ $r =~ ^(\`{3,}|~{3,})(.*)$ ]]; then
                ch=${BASH_REMATCH[1]:0:1}
                n=${#BASH_REMATCH[1]}
                rest=${BASH_REMATCH[2]}
                if [[ $ch == '~' || $rest != *'`'* ]]; then
                    fch=$ch flen=$n
                    continue
                fi
            fi
        else
            if [[ $r =~ ^(${fch}{3,})[[:space:]]*$ && ${#BASH_REMATCH[1]} -ge $flen ]]; then
                fch= flen=0
            fi
            continue
        fi
        if [[ ${lines[i]} == '## Notes' && $notes -lt 0 ]]; then notes=$i; fi
        if [[ ${lines[i]} == '## Outcome' && $outcome -lt 0 ]]; then outcome=$i; fi
    done
    {
        if ((notes >= 0)); then
            end=${#lines[@]}
            fch= flen=0
            for ((i = notes + 1; i < ${#lines[@]}; i++)); do
                r=${lines[i]%$'\r'}
                r=${r#   }; r=${r#  }; r=${r# }
                if [[ -z $fch ]]; then
                    if [[ $r =~ ^(\`{3,}|~{3,})(.*)$ ]]; then
                        ch=${BASH_REMATCH[1]:0:1}
                        n=${#BASH_REMATCH[1]}
                        rest=${BASH_REMATCH[2]}
                        if [[ $ch == '~' || $rest != *'`'* ]]; then
                            fch=$ch flen=$n
                            continue
                        fi
                    fi
                else
                    if [[ $r =~ ^(${fch}{3,})[[:space:]]*$ && ${#BASH_REMATCH[1]} -ge $flen ]]; then
                        fch= flen=0
                    fi
                    continue
                fi
                if [[ ${lines[i]} == '## '* ]]; then end=$i; break; fi
            done
            while ((end - 1 > notes)) && [[ -z ${lines[end - 1]} ]]; do end=$((end - 1)); done
            printf '%s\n' "${lines[@]:0:end}"
            if ((end == notes + 1)); then echo; fi
            printf '%s\n' "$line"
            if ((end < ${#lines[@]})); then echo; printf '%s\n' "${lines[@]:end}"; fi
        elif ((outcome >= 0)); then
            if ((outcome > 0)); then printf '%s\n' "${lines[@]:0:outcome}"; fi
            printf '## Notes\n\n%s\n\n' "$line"
            printf '%s\n' "${lines[@]:outcome}"
        else
            printf '%s\n' "${lines[@]}"
            printf '\n## Notes\n\n%s\n' "$line"
        fi
    } > "$file.tmp.$$" && mv "$file.tmp.$$" "$file"
}

# is_live_confirmed <file> <issue> <user> <machine> <now> <ttl>: succeeds when <file> has a fresh
# (non-expired, timestamped) confirmation entry for (<issue>, <user>, <machine>).
is_live_confirmed() {
    local file=$1 n=$2 u=$3 m=$4 now=$5 ttl=$6 fn fu fm fts
    [[ -f $file ]] || return 1
    while IFS=$'\t' read -r fn fu fm fts; do
        [[ $fn == "$n" && $fu == "$u" && $fm == "$m" ]] || continue
        [[ $fts =~ ^[0-9]+$ ]] || continue
        if ((now - fts <= ttl && fts - now <= 60)); then return 0; fi
    done < "$file"
    return 1
}

# Sets live_rows (user<TAB>machine<TAB>host<TAB>age) to the other sessions live on <issue> that this
# checkout has not confirmed (or whose confirmation expired), or live_unreadable when live.sh could not say.
pending_live() {
    local n=$1 out confirmed u m h a now ttl
    live_rows=()
    live_unreadable=
    out=$(bash "$CODEO_PLUGIN_ROOT/scripts/live.sh" others 2>/dev/null) || { live_unreadable=1; return 0; }
    confirmed=$(git rev-parse --git-path codeo-live-confirmed)
    now=$(date -u +%s)
    ttl=${CODEO_LIVE_CONFIRMED_TTL_SECONDS:-86400}
    [[ $ttl =~ ^[0-9]+$ ]] || ttl=86400
    while IFS=$'\t' read -r u m h a; do
        [[ -n $u && -n $m ]] || continue
        if is_live_confirmed "$confirmed" "$n" "$u" "$m" "$now" "$ttl"; then continue; fi
        live_rows+=("$u"$'\t'"$m"$'\t'"$h"$'\t'"$a")
    done <<< "$out"
}

# One exit-3 line per pending session.
report_live() {
    local r u m h a
    for r in ${live_rows[@]+"${live_rows[@]}"}; do
        IFS=$'\t' read -r u m h a <<< "$r"
        if [[ $a =~ ^[0-9]+$ ]] && ((a >= 60)); then a="$((a / 60))m"; else a="${a:-0}s"; fi
        echo "codeo: #$1 is live in another session — $u on $m ($h), $a ago; ask the engineer, then run verify again with --confirm-live \"<their words>\"" >&2
    done
}

# For each pending session: a confirmed: line in the dossier's ## Notes, and its timestamped entry in the confirmed file.
record_confirmed() {
    local n=$1 login=$2 file=$3 words=$4 r u m h a confirmed line now
    words=${words//$'\r\n'/ }; words=${words//$'\r'/ }; words=${words//$'\n'/ }
    confirmed=$(git rev-parse --git-path codeo-live-confirmed)
    now=$(date -u +%s)
    for r in ${live_rows[@]+"${live_rows[@]}"}; do
        IFS=$'\t' read -r u m h a <<< "$r"
        line="- $(date -u +%Y-%m-%d) — confirmed: $login alongside $u on $m: \"$words\""
        record_override "$file" "$line"
        echo "$line"
        printf '%s\t%s\t%s\t%s\n' "$n" "$u" "$m" "$now" >> "$confirmed"
    done
}

verify() {
    local skew override= have_override= row login type n branch locked_user rc=0 file line
    local confirm= have_confirm= no_live= live_rows=() live_unreadable= recorded=
    while (($#)); do
        case $1 in
            --override) have_override=1; override=${2:-}; shift; if (($# > 0)); then shift; fi ;;
            --confirm-live) have_confirm=1; confirm=${2:-}; shift; if (($# > 0)); then shift; fi ;;
            --no-live) no_live=1; shift ;;
            --recorded-override) recorded=1; shift ;;
            *) echo "usage: lock.sh verify [--override \"<words>\"] [--confirm-live \"<words>\"] [--no-live] [--recorded-override]" >&2; return 1 ;;
        esac
    done
    if [[ -n $have_confirm && -z ${confirm//[[:space:]]/} ]]; then
        echo "codeo: --confirm-live needs the engineer's words" >&2
        return 1
    fi
    if [[ -n $have_override && -z ${override//[[:space:]]/} ]]; then
        echo "codeo: --override needs the engineer's words" >&2
        return 1
    fi
    if [[ ! -f $CODEO_STATE_DIR/active ]]; then
        echo "lock: no workflow lock here" >&2
        return 1
    fi
    n=$(sed -n 's/^issue: *//p' "$CODEO_STATE_DIR/active" | head -n1)
    branch=$(sed -n 's/^branch: *//p' "$CODEO_STATE_DIR/active" | head -n1)
    locked_user=$(sed -n 's/^user: *//p' "$CODEO_STATE_DIR/active" | head -n1)
    row=$(codeo_whoami) || return 1
    login=${row%%$'\t'*}
    type=${row#*$'\t'}

    refusal=
    note=
    refused_owner=
    check_owner "$n" "$branch" "$login" "$type" || rc=$?
    if ((rc == 2)); then echo "$refusal" >&2; return 1; fi
    if ((rc == 0)); then
        if [[ -z $locked_user ]]; then
            note="${note:+$note; }legacy lock: no recorded user"
        elif ! same_login "$locked_user" "$login"; then
            refused_owner=$locked_user
            refusal="codeo: this checkout was locked by $locked_user, you are $login — ask them, or take it over with /codeo:init #$n"
        fi
        # A login nobody verified (a hosted web session's $CODEO_GITHUB_LOGIN) names the actor but
        # never satisfies verify: only --override with the engineer's words lifts it, and the
        # override line records "over unverified".
        if [[ -z $refusal && $type == unverified ]]; then
            refused_owner=unverified
            refusal="codeo: $login is not verified (hosted web session) — pass --override with the engineer's words to act as them"
        fi
    fi

    # A skew refusal is not an ownership refusal: it comes after the ownership checks pass and
    # --override does not lift it.
    if [[ -z $refusal ]] && skew=$(version_skew "$n"); then
        echo "$skew" >&2
        return 1
    fi

    # --recorded-override: the unverified refusal alone is lifted by a non-expired override this login
    # already recorded on origin/<branch>'s init.md (never solely a local uncommitted init.md); it
    # writes nothing, and a version refusal still stops here.
    if [[ -n $recorded && -z $have_override && $refused_owner == unverified && $refusal == *"is not verified (hosted web session)"* ]]; then
        if skew=$(version_skew "$n"); then
            echo "$skew" >&2
            return 1
        fi
        if [[ $owner_src == origin && -n $owner_origin_ref && -n $owner_origin_path ]]; then
            local tmp_ov
            tmp_ov=$(mktemp)
            if git show "$owner_origin_ref:$owner_origin_path" > "$tmp_ov" 2>/dev/null && recorded_override "$tmp_ov" "$login"; then
                rm -f "$tmp_ov"
                say "verified #$n as $login (by recorded override)"
                return 0
            fi
            rm -f "$tmp_ov"
        fi
    fi

    if [[ -n $refusal ]]; then
        if [[ -z $have_override ]]; then
            echo "$refusal" >&2
            return 1
        fi
        # An override lifts the ownership refusal only; a version refusal still stops here.
        if skew=$(version_skew "$n"); then
            echo "$skew" >&2
            return 1
        fi
        file=$(local_init "$n")
        if [[ -z $file ]]; then
            echo "codeo: no local dossier for #$n to record the override in" >&2
            return 1
        fi
        if [[ -z $no_live ]]; then
            pending_live "$n"
            if ((${#live_rows[@]})) && [[ -z $have_confirm ]]; then report_live "$n"; return 3; fi
        fi
        override=${override//$'\r\n'/ }
        override=${override//$'\r'/ }
        override=${override//$'\n'/ }
        line="- $(date -u +%Y-%m-%d) — override: $login over ${refused_owner:-unknown}: \"$override\""
        record_override "$file" "$line"
        echo "$line"
        if ! bash "$CODEO_PLUGIN_ROOT/scripts/authz.sh" audit lock-override "$n" "$login" "over=${refused_owner:-unknown} branch=$branch" "$override"; then
            echo "lock: warning: could not post GitHub audit comment for override on #$n" >&2
        fi
        record_confirmed "$n" "$login" "$file" "$confirm"
        say "verified #$n as $login (by override${live_unreadable:+; live signals unreadable})"
        return 0
    fi
    if [[ -z $no_live ]]; then
        pending_live "$n"
        if ((${#live_rows[@]})); then
            if [[ -z $have_confirm ]]; then report_live "$n"; return 3; fi
            file=$(local_init "$n")
            if [[ -z $file ]]; then
                echo "codeo: no local dossier for #$n to record the confirmation in" >&2
                return 1
            fi
            record_confirmed "$n" "$login" "$file" "$confirm"
        fi
        [[ -z $live_unreadable ]] || note="${note:+$note; }live signals unreadable"
    fi
    say "verified #$n as $login${note:+ ($note)}"
}

# Succeeds, printing the one refusal line, when the newest codeo stamp on #<N> (the lock's `codeo:`
# line and the `## Log` stamps of each file in <state>/<N>/*.md, or in <state>/done/<N>/*.md once /codeo:close has
# archived the dossier) is newer than this codeo or cannot be read; fails,
# printing nothing, when there is no stamp, none is newer, or this codeo's own version is unreadable or not X.Y.Z.
version_skew() {
    local n=$1 mine stamp newest= cmp unreadable= file
    if ! codeo_version_stampable; then
        mine=$(codeo_version 2>/dev/null || true)
        echo "codeo: version skew check skipped (plugin version '${mine:-unreadable}' is not X.Y.Z)" >&2
        return 1
    fi
    mine=$(codeo_version)
    while IFS= read -r stamp; do
        [[ -n $stamp ]] || continue
        cmp=$(codeo_version_cmp "$stamp" "$mine")
        if [[ $cmp == '?' ]]; then
            unreadable=${unreadable:-$stamp}
        elif [[ -z $newest || $(codeo_version_cmp "$stamp" "$newest") == 1 ]]; then
            newest=$stamp
        fi
    done < <(
        if [[ -f $CODEO_STATE_DIR/active ]]; then codeo_lock_stamp_of < "$CODEO_STATE_DIR/active"; fi
        for file in "$CODEO_STATE_DIR/$n"/*.md "$CODEO_STATE_DIR/done/$n"/*.md; do
            if [[ -f $file ]]; then codeo_stamps_of < "$file"; fi
        done
    )
    if [[ -n $unreadable ]]; then
        echo "codeo: #$n has a codeo version stamp this codeo cannot read ($unreadable); update this codeo (docs/updating.md)"
    elif [[ -n $newest && $(codeo_version_cmp "$newest" "$mine") == 1 ]]; then
        echo "codeo: #$n was last written by codeo $newest, this is codeo $mine; update this codeo to $newest or newer (docs/updating.md)"
    else
        return 1
    fi
}

owner() {
    local n=${1:-} file
    if [[ -z $n ]]; then
        [[ -f $CODEO_STATE_DIR/active ]] || { echo "lock: no workflow lock here" >&2; return 1; }
        n=$(sed -n 's/^issue: *//p' "$CODEO_STATE_DIR/active" | head -n1)
    fi
    file=$(local_init "$n")
    if [[ -n $file ]]; then codeo_owner_of_init "$file"; fi
    return 0
}

take() {
    local host=${1:?container, web or local} session todo=() refused= sandbox= sandbox_flag=
    shift
    # --sandbox <name> is read only for a container, and shifted off before the session id.
    if [[ ${1:-} == --sandbox ]]; then
        sandbox_flag=1
        sandbox=${2:-}
        shift
        (($# == 0)) || shift
    fi
    session=${1:-}

    if [[ $host == web ]]; then
        # Exactly one live dossier in the working tree, whose recorded branch differs from what
        # is checked out: fetch and check it out first, so every later commit and push lands on
        # the issue's branch rather than whatever harness-named branch the session started on.
        mapfile -t live_dirs < <(find "$CODEO_STATE_DIR" -mindepth 1 -maxdepth 1 -type d -name '[0-9]*' 2>/dev/null)
        if [[ ${CODEO_LOCK_SKIP_PARKED:-} == 1 ]] && ((${#live_dirs[@]} == 1)) && is_parked "${live_dirs[0]}"; then
            echo "lock: TODO — #$(basename "${live_dirs[0]}") is stashed or abandoned: no lock taken" >&2
            return 0
        fi
        if ((${#live_dirs[@]} == 1)) && [[ -f "${live_dirs[0]}/init.md" ]]; then
            dossier_branch=$(codeo_md_preamble < "${live_dirs[0]}/init.md" 2>/dev/null | sed -n 's/^| Branch | `\([^`]*\)`.*/\1/p' | head -n1 || true)
            current=$(git branch --show-current)
            if [[ -n $dossier_branch && $dossier_branch != "$current" ]]; then
                # What HEAD holds that origin/<branch> does not decides the checkout. Nothing:
                # check out as before. Commits of its own, with origin/<branch> an ancestor: this
                # session's work, committed on the harness branch before a VM was reclaimed and
                # never pushed — carried as the issue branch's unpushed tip rather than left in
                # the reflog, which is what `-B origin/<branch>` did. A divergence: refused; only
                # the engineer can say which side wins, and with no checkout no dossier names
                # $current, so no lock is taken and every skill stops until it is reconciled.
                # A local <branch> holding commits the checkout would discard (stale_local) is
                # refused the same way, on either path. A refusal sets $refused, so it leaves one
                # TODO and no lock rather than a second, misleading "run init".
                if ! git fetch -q origin "$dossier_branch" 2>/dev/null; then
                    todo+=("could not check out $dossier_branch: fetch or checkout failed; the lock will be judged against $current instead")
                elif git merge-base --is-ancestor HEAD "origin/$dossier_branch"; then
                    if stale_local "$dossier_branch" "origin/$dossier_branch"; then
                        todo+=("local $dossier_branch holds commits origin/$dossier_branch lacks: not checking out, so no lock is taken here — reconcile by hand (git log --oneline origin/$dossier_branch..$dossier_branch shows them), then re-run this script")
                        refused=1
                    elif git checkout -q -B "$dossier_branch" "origin/$dossier_branch"; then
                        say "checked out $dossier_branch (was $current)"
                    else
                        todo+=("could not check out $dossier_branch: fetch or checkout failed; the lock will be judged against $current instead")
                    fi
                elif git merge-base --is-ancestor "origin/$dossier_branch" HEAD; then
                    ahead=$(git rev-list --count "origin/$dossier_branch..HEAD") || ahead="an unknown number of"
                    if stale_local "$dossier_branch" HEAD; then
                        todo+=("local $dossier_branch holds commits HEAD lacks: not checking out, so no lock is taken here — reconcile by hand (git log --oneline HEAD..$dossier_branch shows them), then re-run this script")
                        refused=1
                    elif git checkout -q -B "$dossier_branch" HEAD; then
                        say "checked out $dossier_branch (was $current), carrying $ahead unpushed commit(s) from $current — push before anything else"
                        git branch -q --set-upstream-to="origin/$dossier_branch" "$dossier_branch" ||
                            todo+=("could not set the upstream of $dossier_branch to origin/$dossier_branch: run git branch --set-upstream-to=origin/$dossier_branch $dossier_branch")
                    else
                        todo+=("could not check out $dossier_branch with $current's $ahead unpushed commit(s): checkout failed; the lock will be judged against $current instead")
                    fi
                else
                    todo+=("$current and origin/$dossier_branch have diverged: not checking out, so no lock is taken here — reconcile by hand (git log --oneline origin/$dossier_branch..HEAD shows what $current has), then re-run this script")
                    refused=1
                fi
            fi
        fi
    fi

    # Read only now, and as a TODO rather than a failure: the lock never fails its caller.
    if ! base=$(codeo_base_branch 2>&1); then
        todo+=("${base}")
        for t in "${todo[@]}"; do echo "lock: TODO — $t" >&2; done
        return 0
    fi
    branch=$(git branch --show-current)
    if [[ $branch == "$base" ]]; then
        say "on $base: no workflow lock"
    elif [[ -f "$CODEO_STATE_DIR/active" ]]; then
        # A lock first written while the session id was unset says `session: unknown` for good,
        # since a taken lock is never rewritten. Only that one line is refreshed, only for web,
        # and only by a real id: a real id already recorded is the session that owns the lock.
        if [[ $host == web && -n $session && $session != unknown ]] &&
            grep -qx 'session: unknown' "$CODEO_STATE_DIR/active"; then
            # awk, not sed: the id is data, and must not be read as a sed replacement. Captured
            # first and written back in place only when awk succeeded, so a failed refresh is
            # reported as one — and the file keeps its inode and mode, with no temp file to leave
            # behind.
            if new=$(awk -v id="$session" '$0 == "session: unknown" { print "session: " id; next } { print }' "$CODEO_STATE_DIR/active") &&
                printf '%s\n' "$new" | write_active_atomic; then
                say "refreshed the lock's session id to $session"
            else
                todo+=("could not refresh the lock's session id to $session: the lock still says session: unknown")
            fi
        fi
        say "lock already taken: $(tr -s ' \n' ' ' < "$CODEO_STATE_DIR/active")"
    elif [[ -n $refused ]]; then
        # A refusal above has already recorded its TODO and taken no lock, so there is nothing to
        # decide here, and the init advice below would be wrong for a divergence.
        :
    else
        found=()
        find_issue "$branch"
        if ((${#found[@]} != 1)); then
            todo+=("no single init.md names branch $branch (found ${#found[@]}): run init for the issue, and bind this host to the branch it pushes")
        elif n=$(basename "$(dirname "${found[0]}")") &&
            [[ ${CODEO_LOCK_SKIP_PARKED:-} == 1 ]] && is_parked "$(dirname "${found[0]}")"; then
            # Opt-in, for a session whose hook retakes the lock: close --stash and an abandon leave
            # the dossier at <state>/<N>/ with no lock, and a retake would undo them.
            todo+=("#$n is stashed or abandoned: no lock taken")
        elif ! who=$(codeo_whoami 2>&1); then
            todo+=("no lock taken: ${who#codeo: }")
        elif n=$(basename "$(dirname "${found[0]}")") && login=${who%%$'\t'*} &&
            ! check_owner "$n" "$branch" "$login" "${who#*$'\t'}"; then
            todo+=("no lock taken: ${refusal#codeo: }")
        else
            n=$(basename "$(dirname "${found[0]}")")
            local active_tmp
            active_tmp=$(mktemp "$CODEO_STATE_DIR/.active.tmp.XXXXXX")
            {
                printf 'issue:   %s\nbranch:  %s\nstarted: %s\nhost:    %s\n' \
                    "$n" "$branch" "$(date -u +%Y-%m-%d)" "$host"
                # The codeo that took the lock; left out when its own version is unreadable or not X.Y.Z.
                if codeo_version_stampable && v=$(codeo_version); then printf 'codeo: %s\n' "$v"; fi
                printf 'user:    %s\n' "$login"
                if [[ $host == container && -n $sandbox_flag && $sandbox =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
                    # Told which sandbox this checkout runs in: record it, not a volume.
                    printf 'sandbox: %s\n' "$sandbox"
                elif [[ $host == container ]]; then
                    [[ -z $sandbox_flag ]] ||
                        todo+=("--sandbox needs a name of letters, digits, ., _ and -: the lock records a volume instead")
                    # A host convention (the dev container mounts its volume at /workspaces), kept in
                    # the core for parity with web sessions; the host module will own it later.
                    volume=$(awk '$5 == "/workspaces" { n = split($4, p, "/"); if (p[n] == "_data") print p[n - 1] }' \
                        "${CODEO_MOUNTINFO:-/proc/self/mountinfo}" 2>/dev/null | head -n 1) || volume=
                    printf 'volume:  %s\n' "${volume:-unknown}"
                    [[ -n $volume ]] || todo+=("could not read the workspace volume's name from /proc/self/mountinfo: fill the lock's volume line in by hand (docker volume ls on the host)")
                elif [[ $host == local ]]; then
                    # A plain checkout is identified by its own path, which the lock never records.
                    :
                else
                    printf 'session: %s\n' "${session:-unknown}"
                fi
            } > "$active_tmp" && mv -f "$active_tmp" "$CODEO_STATE_DIR/active" || { rm -f "$active_tmp"; todo+=("could not write $CODEO_STATE_DIR/active"); }
            say "took the lock for #$n on $branch"
            bash "$CODEO_PLUGIN_ROOT/scripts/intake.sh" restore "$n" >/dev/null 2>&1 || true
        fi
    fi

    for t in "${todo[@]}"; do echo "lock: TODO — $t" >&2; done
}

case ${1:-} in
    take) shift; take "$@" ;;
    verify) shift; verify "$@" ;;
    owner) shift; owner "$@" ;;
    *) echo "usage: lock.sh take <container|web|local> [--sandbox <name>] [session-id] | verify [--override \"<words>\"] [--confirm-live \"<words>\"] [--no-live] | owner [<N>]" >&2; exit 1 ;;
esac
