#!/usr/bin/env bash
# Offboarding audit and cleanup CLI for a departing team member.
# Scans and reports (dry-run by default; --apply to clean owned workflow refs and intake leases
# with confirmation unless --yes is given) a departing user's:
#   1. Open origin/codeo-claim/* refs owned by <login>
#   2. Active origin/codeo/intake held leases and waiting entries owned by <login>
#   3. Open assigned GitHub issues
#   4. Local and configured pool host ~/.ssh/authorized_keys entries (and serve.conf login match)
# Prints a complete manual Owner revocation checklist covering GitHub Org removal, fine-grained
# PAT revocation, GCP IAM / service-account bindings, workstations/pool containers, and open work.
# Never requires admin:org or cloud admin tokens.
#
#   offboard.sh <login> [--apply] [--yes] [-h|--help]
#
# Portable to Bash 3.2+ and BSD/macOS tools (no associative arrays, namerefs, or GNU-only flags).
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

usage() {
    {
        echo "usage: offboard.sh <login> [--apply] [--yes] [-h|--help]"
        echo "Try 'offboard.sh --help' for more information."
    } >&2
    exit 2
}

help_text() {
    cat <<'HELP'
NAME
  offboard.sh - audit and clean workflow artifacts for a departing team member

SYNOPSIS
  offboard.sh <login> [--apply] [--yes]
  offboard.sh -h | --help

DESCRIPTION
  Scans this repository's origin refs, intake branch, open GitHub issues, and local/pool
  authorized_keys for workflow artifacts owned by <login>. By default runs in read-only dry-run
  mode and prints a structured audit report plus a manual Owner revocation checklist.

  With --apply, safely deletes <login>'s owned origin/codeo-claim/* refs (using
  --force-with-lease) and removes <login>'s owned leases and waiting entries from
  origin/codeo/intake in a single plumbing commit (re-verifying ownership on every retry without
  touching the working tree or leases/stolen/ audit records). Never deletes feature branches,
  never mutates ~/.ssh/authorized_keys, and never requires admin:org or cloud admin tokens.

OPTIONS
  --apply     Clean owned codeo-claim/* refs and codeo/intake leases/waiting entries on origin.
              Prompts for confirmation unless --yes is also given.
  --yes       Skip the interactive confirmation prompt for --apply.
  -h, --help  Print this help text and exit 0.

EXIT STATUS
  0  Audit completed (and --apply cleanup succeeded when requested).
  1  Runtime error, denied authorization, refused confirmation, or partial cleanup failure.
  2  Usage error (missing or invalid login, unknown flag).

ENVIRONMENT
  CODEO_SERVE_HOME    Directory holding serve.conf and pool.conf (default $CODEO_HOME, else
                      ~/<codename> when present and not a git checkout, else
                      ${XDG_DATA_HOME:-~/.local/share}/<codename>).
  CODEO_HOME          Fallback serve home when CODEO_SERVE_HOME is unset.
  CODEO_POOL_TIMEOUT  Timeout in seconds for best-effort pool host SSH probes (default 20).

EXAMPLES
  bash scripts/offboard.sh alice
  bash scripts/offboard.sh alice --apply
  bash scripts/offboard.sh alice --apply --yes
HELP
}

die() {
    echo "offboard: $*" >&2
    exit 1
}

lc() {
    printf '%s' "$1" | tr '[:upper:]' '[:lower:]'
}

valid_login() {
    local v=${1:-}
    [[ $v =~ ^[A-Za-z0-9]([A-Za-z0-9-]{0,37}[A-Za-z0-9])?$ ]]
}

apply=0
assume_yes=0
target_login=""
saw_dashdash=0
while (($# > 0)); do
    if ((saw_dashdash)); then
        [[ -z $target_login ]] || usage
        target_login=$1
        shift
        continue
    fi
    case "$1" in
        -h | --help)
            help_text
            exit 0
            ;;
        --apply)
            apply=1
            shift
            ;;
        --yes)
            assume_yes=1
            shift
            ;;
        --)
            saw_dashdash=1
            shift
            ;;
        -*)
            usage
            ;;
        *)
            [[ -z $target_login ]] || usage
            target_login=$1
            shift
            ;;
    esac
done

[[ -n $target_login ]] || usage
valid_login "$target_login" || {
    echo "offboard: invalid GitHub login '$target_login' (expected letters, digits, and internal hyphens, 1-39 chars)" >&2
    exit 2
}

# shellcheck source=../lib/env.sh
source "$script_dir/../lib/env.sh"
# shellcheck source=../lib/identity.sh
source "$script_dir/../lib/identity.sh"

[[ -n ${CODEO_PROJECT_ROOT:-} ]] || die "not inside a git repository"
cd "$CODEO_PROJECT_ROOT"

target_lc=$(lc "$target_login")
state_rel=${CODEO_STATE_DIR#"$CODEO_PROJECT_ROOT"/}
intake_base="$state_rel/intake"
intake_branch="codeo/intake"
has_origin=0
if git remote get-url origin >/dev/null 2>&1; then
    has_origin=1
fi

repo_owner=""
repo_name=""
codename="codeo"
if [[ -f "$CODEO_STATE_DIR/config.json" ]] && jq empty "$CODEO_STATE_DIR/config.json" 2>/dev/null; then
    repo_owner=$(jq -r '.repo.owner // empty' "$CODEO_STATE_DIR/config.json" 2>/dev/null || true)
    repo_name=$(jq -r '.repo.name // empty' "$CODEO_STATE_DIR/config.json" 2>/dev/null || true)
    cn_cfg=$(jq -r '.codename // empty' "$CODEO_STATE_DIR/config.json" 2>/dev/null || true)
    [[ -z $cn_cfg ]] || codename=$cn_cfg
fi

# Resolve serve home consistently with codeo-serve.sh / codeo-pool.sh.
resolve_serve_home() {
    if [[ -n ${CODEO_SERVE_HOME:-} ]]; then
        printf '%s\n' "$CODEO_SERVE_HOME"
        return 0
    fi
    if [[ -n ${CODEO_HOME:-} ]]; then
        printf '%s\n' "$CODEO_HOME"
        return 0
    fi
    if [[ -n ${HOME:-} && -d "$HOME/$codename" && ! -e "$HOME/$codename/.git" ]]; then
        printf '%s\n' "$HOME/$codename"
        return 0
    fi
    local xdg=${XDG_DATA_HOME:-}
    [[ $xdg == /* ]] || xdg="${HOME:-}/.local/share"
    printf '%s/%s\n' "$xdg" "$codename"
}

# Read a "<key>: <value>" field from a blob on a git ref.
intake_field() {
    local ref=$1 path=$2 key=$3
    { git show "$ref:$path" 2>/dev/null || true; } | sed -n "s/^$key: *//p" | head -n 1
}

# Resolve resource display name for a lease filename (mapping parameterised prefix_suffix -> prefix:suffix).
lease_display_name() {
    local stem=$1 name
    if [[ -f "$CODEO_STATE_DIR/config.json" ]]; then
        while IFS= read -r name; do
            [[ -n $name && $stem == "${name}_"* ]] || continue
            printf '%s:%s\n' "$name" "${stem#"${name}_"}"
            return 0
        done < <(jq -r '.resources[]? | select(.parameterised == true) | .name // empty' "$CODEO_STATE_DIR/config.json" 2>/dev/null || true)
    fi
    printf '%s\n' "$stem"
}

# ---------------------------------------------------------------------------
# 1. Scan open origin/codeo-claim/* refs
# ---------------------------------------------------------------------------
claim_issues=()
claim_branches=()
claim_dates=()
claim_shas=()
claim_warn=""

scan_claims() {
    if ((has_origin == 0)); then
        claim_warn="no origin remote configured; skipped remote claim ref scan"
        return 0
    fi
    local listed=""
    if ! listed=$(git ls-remote --heads origin 'refs/heads/codeo-claim/*' 2>&1); then
        claim_warn="could not list origin/codeo-claim/* refs: $(printf '%s' "$listed" | head -n 1)"
        return 0
    fi
    [[ -n $listed ]] || return 0

    git fetch -q origin '+refs/heads/codeo-claim/*:refs/remotes/origin/codeo-claim/*' 2>/dev/null || true

    local sha ref issue msg claimant branch cdate matched author_meta tmp_init init_owner
    while read -r sha ref; do
        [[ -n $sha && -n $ref ]] || continue
        issue=${ref#refs/heads/codeo-claim/}
        [[ $issue =~ ^[0-9]+$ ]] || continue
        local track="refs/remotes/origin/codeo-claim/$issue"
        local obj="$track"
        if ! git rev-parse -q --verify "$obj^{commit}" >/dev/null 2>&1; then
            if git rev-parse -q --verify "$sha^{commit}" >/dev/null 2>&1; then
                obj=$sha
            else
                continue
            fi
        fi
        msg=$(git log -1 --format=%B "$obj" 2>/dev/null || true)
        claimant=$(sed -n 's/^Claimant: *//p' <<<"$msg" | head -n 1)
        branch=$(sed -n 's/^Branch: *//p' <<<"$msg" | head -n 1)
        cdate=$(git log -1 --format=%cs "$obj" 2>/dev/null || true)
        matched=0
        if [[ -n $claimant ]]; then
            if [[ $(lc "$claimant") == "$target_lc" ]]; then
                matched=1
            fi
        else
            author_meta=$(git log -1 --format='%an %ae %cn %ce' "$obj" 2>/dev/null || true)
            if [[ $(lc "$author_meta") == *"$target_lc"* ]]; then
                matched=1
            elif [[ -n $branch ]] && git rev-parse -q --verify "refs/remotes/origin/$branch^{commit}" >/dev/null 2>&1; then
                if git cat-file -e "refs/remotes/origin/$branch:$state_rel/$issue/init.md" 2>/dev/null; then
                    tmp_init=$(mktemp "${TMPDIR:-/tmp}/codeo-offboard-init.XXXXXX")
                    git show "refs/remotes/origin/$branch:$state_rel/$issue/init.md" >"$tmp_init" 2>/dev/null || true
                    init_owner=$(codeo_owner_of_init "$tmp_init" || true)
                    rm -f "$tmp_init"
                    if [[ -n $init_owner && $(lc "$init_owner") == "$target_lc" ]]; then
                        matched=1
                    fi
                fi
            fi
        fi
        if ((matched)); then
            claim_issues+=("$issue")
            claim_branches+=("${branch:-unknown}")
            claim_dates+=("${cdate:-unknown}")
            claim_shas+=("$sha")
        fi
    done <<<"$listed"
}

# ---------------------------------------------------------------------------
# 2. Scan active origin/codeo/intake leases and waiting entries
# ---------------------------------------------------------------------------
lease_kinds=()
lease_paths=()
lease_resources=()
lease_issues=()
lease_sinces=()
lease_checkouts=()
intake_warn=""

scan_intake_leases() {
    if ((has_origin == 0)); then
        intake_warn="no origin remote configured; skipped codeo/intake lease scan"
        return 0
    fi
    if ! git fetch -q origin "+refs/heads/$intake_branch:refs/remotes/origin/$intake_branch" 2>/dev/null; then
        if ! git ls-remote -q --heads origin >/dev/null 2>&1; then
            intake_warn="origin is unreachable; skipped codeo/intake lease scan"
            return 0
        fi
        # Branch may not exist yet — no leases.
        return 0
    fi
    local tip
    tip=$(git rev-parse -q --verify "refs/remotes/origin/$intake_branch" 2>/dev/null || true)
    [[ -n $tip ]] || return 0

    local path by issue since checkout stem res
    while IFS= read -r path; do
        [[ -n $path && $path == *.md ]] || continue
        by=$(intake_field "$tip" "$path" by)
        [[ $(lc "$by") == "$target_lc" ]] || continue
        issue=$(intake_field "$tip" "$path" issue | sed 's/^#//')
        since=$(intake_field "$tip" "$path" since)
        checkout=$(intake_field "$tip" "$path" checkout)
        stem=$(basename "$path" .md)
        res=$(lease_display_name "$stem")
        lease_kinds+=("held")
        lease_paths+=("$path")
        lease_resources+=("$res")
        lease_issues+=("${issue:-unknown}")
        lease_sinces+=("${since:-unknown}")
        lease_checkouts+=("${checkout:-unknown}")
    done < <(git ls-tree --name-only "$tip" -- "$intake_base/leases/" 2>/dev/null || true)

    while IFS= read -r path; do
        [[ -n $path && $path == *.md ]] || continue
        by=$(intake_field "$tip" "$path" by)
        [[ $(lc "$by") == "$target_lc" ]] || continue
        issue=$(intake_field "$tip" "$path" issue | sed 's/^#//')
        since=$(intake_field "$tip" "$path" since)
        checkout=$(intake_field "$tip" "$path" checkout)
        stem=$(basename "$path" .md)
        res=$(lease_display_name "${stem%-*}")
        lease_kinds+=("waiting")
        lease_paths+=("$path")
        lease_resources+=("$res")
        lease_issues+=("${issue:-unknown}")
        lease_sinces+=("${since:-unknown}")
        lease_checkouts+=("${checkout:-unknown}")
    done < <(git ls-tree --name-only "$tip" -- "$intake_base/leases/waiting/" 2>/dev/null || true)
}

# ---------------------------------------------------------------------------
# 3. Scan open assigned GitHub issues
# ---------------------------------------------------------------------------
assigned_issues=()
issues_warn=""

scan_assigned_issues() {
    if [[ -z $repo_owner || -z $repo_name || $repo_owner == TODO-set-me || $repo_name == TODO-set-me ]]; then
        issues_warn="repo.owner/repo.name not configured in .codeo/config.json; skipped GitHub issue scan"
        return 0
    fi
    if ! command -v gh >/dev/null 2>&1; then
        issues_warn="gh CLI is not installed; skipped GitHub issue scan"
        return 0
    fi
    local out="" rc=0
    out=$(gh api -X GET "repos/$repo_owner/$repo_name/issues" \
        -f state=open -f "assignee=$target_login" --paginate \
        -q '.[] | select(.pull_request == null) | [.number, .title, .html_url] | @tsv' 2>&1) || rc=$?
    if ((rc != 0)); then
        issues_warn="could not query open assigned issues for $target_login: $(printf '%s' "$out" | head -n 1)"
        return 0
    fi
    local line
    while IFS= read -r line; do
        [[ -n $line ]] || continue
        assigned_issues+=("$line")
    done <<<"$out"
}

# ---------------------------------------------------------------------------
# 4. Scan local and pool ~/.ssh/authorized_keys & serve.conf
# ---------------------------------------------------------------------------
ssh_findings=()

# Redact key material while keeping line number, key type/options hint, and comment.
summarize_ak_line() {
    local lnum=$1 raw=$2
    local kind="key"
    if [[ $raw == *"codeo-serve"* ]]; then
        kind="codeo-serve forced-command"
    fi
    local tail_comment
    tail_comment=$(awk '{ print $NF }' <<<"$raw")
    printf 'line %s (%s, comment/tail: %s)' "$lnum" "$kind" "${tail_comment:0:60}"
}

line_matches_login() {
    local low_line=$1 serve_owner_match=$2
    if [[ $low_line =~ (^|[^a-z0-9-])${target_lc}([^a-z0-9-]|$) ]]; then
        return 0
    fi
    if ((serve_owner_match == 1)) && [[ $low_line == *"codeo-serve"* ]]; then
        return 0
    fi
    return 1
}

scan_authorized_keys() {
    local ssh_dir="${CODEO_SSH_DIR:-${HOME:-}/.ssh}"
    local ak_file="$ssh_dir/authorized_keys"
    local shome serve_conf pool_conf serve_login="" serve_match=0
    shome=$(resolve_serve_home)
    serve_conf="$shome/serve.conf"
    pool_conf="$shome/pool.conf"

    if [[ -r $serve_conf ]]; then
        serve_login=$(sed -n 's/^login=//p' "$serve_conf" 2>/dev/null | head -n 1 || true)
        if [[ -n $serve_login && $(lc "$serve_login") == "$target_lc" ]]; then
            serve_match=1
            ssh_findings+=("local serve.conf ($serve_conf): login=$serve_login")
        fi
    fi

    if [[ -r $ak_file ]]; then
        local lnum=0 line low_line
        while IFS= read -r line || [[ -n $line ]]; do
            lnum=$((lnum + 1))
            [[ -n ${line//[[:space:]]/} && $line != '#'* ]] || continue
            low_line=$(lc "$line")
            if line_matches_login "$low_line" "$serve_match"; then
                ssh_findings+=("local $ak_file: $(summarize_ak_line "$lnum" "$line")")
            fi
        done <"$ak_file"
    fi

    if [[ -r $pool_conf ]]; then
        local timeout=${CODEO_POOL_TIMEOUT:-20}
        [[ $timeout =~ ^[1-9][0-9]*$ ]] || timeout=20
        local pline pname puser paddr pport remote_ak rc lnum line low_line found_remote
        while IFS= read -r pline || [[ -n $pline ]]; do
            pline=${pline//$'\r'/}
            [[ -n ${pline//[[:space:]]/} && $pline != '#'* ]] || continue
            pname="" puser="" paddr="" pport=""
            read -r pname puser paddr pport _ <<<"$pline" || true
            [[ -n $pname && -n $puser && -n $paddr && $pport =~ ^[1-9][0-9]*$ ]] || continue
            if ! command -v ssh >/dev/null 2>&1; then
                ssh_findings+=("pool $pname ($puser@$paddr:$pport): ssh not installed — inspect ~/.ssh/authorized_keys manually")
                continue
            fi
            rc=0
            remote_ak=$(codeo_run_bounded "$timeout" ssh -n -o BatchMode=yes -o ConnectTimeout="$timeout" \
                -p "$pport" "$puser@$paddr" 'test -r ~/.ssh/authorized_keys && cat ~/.ssh/authorized_keys' 2>/dev/null) || rc=$?
            if ((rc != 0)); then
                ssh_findings+=("pool $pname ($puser@$paddr:$pport): unreachable — inspect ~/.ssh/authorized_keys manually")
                continue
            fi
            lnum=0
            found_remote=0
            while IFS= read -r line || [[ -n $line ]]; do
                lnum=$((lnum + 1))
                [[ -n ${line//[[:space:]]/} && $line != '#'* ]] || continue
                low_line=$(lc "$line")
                if line_matches_login "$low_line" 0; then
                    ssh_findings+=("pool $pname ($puser@$paddr:$pport) ~/.ssh/authorized_keys: $(summarize_ak_line "$lnum" "$line")")
                    found_remote=1
                fi
            done <<<"$remote_ak"
            if ((found_remote == 0)); then
                ssh_findings+=("pool $pname ($puser@$paddr:$pport): reachable, no ~/.ssh/authorized_keys entry matched $target_login")
            fi
        done <"$pool_conf"
    fi
}

# ---------------------------------------------------------------------------
# Report printing
# ---------------------------------------------------------------------------
print_report() {
    local repo_label="${repo_owner:-unknown}/${repo_name:-unknown}"
    echo "# codeo offboarding audit: $target_login ($repo_label)"
    echo ""

    echo "## 1. Open codeo-claim/* refs (${#claim_issues[@]})"
    if [[ -n $claim_warn ]]; then
        echo "- warning: $claim_warn"
    elif ((${#claim_issues[@]} == 0)); then
        echo "- none"
    else
        local i
        for ((i = 0; i < ${#claim_issues[@]}; i++)); do
            printf -- '- codeo-claim/%s — branch: %s, since: %s, sha: %s\n' \
                "${claim_issues[$i]}" "${claim_branches[$i]}" "${claim_dates[$i]}" "${claim_shas[$i]:0:7}"
        done
    fi
    echo ""

    echo "## 2. Active codeo/intake leases and waiting entries (${#lease_paths[@]})"
    if [[ -n $intake_warn ]]; then
        echo "- warning: $intake_warn"
    elif ((${#lease_paths[@]} == 0)); then
        echo "- none"
    else
        local i
        for ((i = 0; i < ${#lease_paths[@]}; i++)); do
            printf -- '- [%s] %s — #%s, since: %s, checkout: %s (%s)\n' \
                "${lease_kinds[$i]}" "${lease_resources[$i]}" "${lease_issues[$i]}" \
                "${lease_sinces[$i]}" "${lease_checkouts[$i]}" "${lease_paths[$i]}"
        done
    fi
    echo ""

    echo "## 3. Open assigned GitHub issues (${#assigned_issues[@]})"
    if [[ -n $issues_warn ]]; then
        echo "- warning: $issues_warn"
    elif ((${#assigned_issues[@]} == 0)); then
        echo "- none"
    else
        local row num title url
        for row in "${assigned_issues[@]}"; do
            IFS=$'\t' read -r num title url <<<"$row"
            printf -- '- #%s — %s (%s)\n' "$num" "$title" "$url"
        done
    fi
    echo ""

    echo "## 4. Local and pool authorized_keys (${#ssh_findings[@]})"
    if ((${#ssh_findings[@]} == 0)); then
        echo "- none"
    else
        local item
        for item in "${ssh_findings[@]}"; do
            printf -- '- %s\n' "$item"
        done
    fi
    echo ""
}

print_checklist() {
    local repo_label="${repo_owner:-<owner>}/${repo_name:-<repo>}"
    cat <<CHECKLIST
## 5. Manual Owner Revocation Checklist for $target_login

Complete these steps outside codeo (codeo intentionally does not hold admin:org or cloud admin tokens):

- [ ] **GitHub Organization & Teams:** Remove \`$target_login\` from the GitHub Organization (or repository collaborators for \`$repo_label\`) and from all Org Teams (\`owner\`, \`sde\`, \`sdet\`, \`stakeholder\`); verify with \`bash scripts/doctor.sh --team\`.
- [ ] **Fine-Grained PATs & GitHub Keys:** Revoke any organization-approved fine-grained PATs, deploy keys, or GitHub App authorizations for \`$target_login\` (Organization Settings -> Personal access tokens -> Active tokens).
- [ ] **GCP IAM & Service Account Bindings:** Remove \`$target_login\`'s principal from GCP IAM groups, Workload Identity Federation pools, and \`roles/iam.serviceAccountTokenCreator\` bindings; revoke active Google Workspace / ADC sessions.
- [ ] **Workstations, Pool Hosts & Containers:** Remove \`$target_login\`'s entries from local and pool host \`~/.ssh/authorized_keys\`, run \`codeo serve remove\` / \`codeo serve uninstall\` on any worker owned by \`$target_login\`, remove \`${codename}-${target_login}-*\` containers and volumes (\`${codename}-serve-${target_login}\`, \`${codename}-gemini-${target_login}\`), and revoke per-seat Claude / Antigravity licenses.
- [ ] **Open Issues & Unmerged Branches:** Reassign any open issues listed in Section 3 and hand off or close any unmerged feature branches whose \`codeo-claim/*\` refs were released.
CHECKLIST
}

# ---------------------------------------------------------------------------
# Cleanup (--apply)
# ---------------------------------------------------------------------------
apply_cleanup() {
    # Enforce team RBAC when .team is configured (owner-only; exits 0 when .team is absent).
    if [[ -f "$CODEO_STATE_DIR/config.json" ]]; then
        bash "$script_dir/authz.sh" check skill setup || exit 1
    fi

    local n_claims=${#claim_issues[@]}
    local n_leases=${#lease_paths[@]}
    if ((n_claims == 0 && n_leases == 0)); then
        echo "offboard: no workflow claim refs or intake leases to clean for $target_login"
        return 0
    fi

    if ((assume_yes == 0)); then
        if [[ ! -t 0 ]]; then
            echo "offboard: --apply requires interactive confirmation (or pass --yes)" >&2
            exit 1
        fi
        local reply=""
        printf 'offboard: remove %d claim ref(s) and %d intake lease/wait entry(ies) for %s? [y/N] ' \
            "$n_claims" "$n_leases" "$target_login" >&2
        read -r reply || reply=""
        case "$(lc "$reply")" in
            y | yes) ;;
            *)
                echo "offboard: aborted — nothing was changed" >&2
                exit 1
                ;;
        esac
    fi

    local apply_errors=0
    local i ref n sha err_out rc

    # 1. Delete matched codeo-claim/* refs with --force-with-lease against scanned SHA.
    for ((i = 0; i < n_claims; i++)); do
        n=${claim_issues[$i]}
        sha=${claim_shas[$i]}
        ref="refs/heads/codeo-claim/$n"
        rc=0
        err_out=$(git push -q --no-verify --force-with-lease="$ref:$sha" origin --delete "$ref" 2>&1) || rc=$?
        if ((rc == 0)); then
            git update-ref -d "refs/remotes/origin/codeo-claim/$n" 2>/dev/null || true
            echo "offboard: removed $ref (was ${sha:0:7})"
        elif grep -Eq '\[rejected\]|stale info' <<<"$err_out"; then
            echo "offboard: skipped $ref — changed on origin since scan; left in place" >&2
        else
            echo "offboard: failed to remove $ref: $(printf '%s' "$err_out" | head -n 1)" >&2
            apply_errors=$((apply_errors + 1))
        fi
    done

    # 2. Remove matched codeo/intake lease and waiting entries in one plumbing commit with CAS retry.
    if ((n_leases > 0)); then
        local attempt tip still_owned path by tree new_sha idx_file
        local pushed=0
        idx_file=$(git rev-parse --git-path "offboard-intake-index.$$")
        trap 'rm -f "$idx_file"' EXIT
        for ((attempt = 1; attempt <= 6; attempt++)); do
            if ! git fetch -q origin "+refs/heads/$intake_branch:refs/remotes/origin/$intake_branch" 2>/dev/null; then
                echo "offboard: failed to fetch $intake_branch from origin (attempt $attempt)" >&2
                apply_errors=$((apply_errors + 1))
                break
            fi
            tip=$(git rev-parse -q --verify "refs/remotes/origin/$intake_branch" 2>/dev/null || true)
            [[ -n $tip ]] || { pushed=1; break; }

            still_owned=()
            for path in "${lease_paths[@]}"; do
                git cat-file -e "$tip:$path" 2>/dev/null || continue
                by=$(intake_field "$tip" "$path" by)
                if [[ $(lc "$by") == "$target_lc" ]]; then
                    still_owned+=("$path")
                else
                    echo "offboard: skipped $path — now owned by ${by:-another user}; left in place" >&2
                fi
            done

            if ((${#still_owned[@]} == 0)); then
                echo "offboard: all scanned intake leases/waits for $target_login were already cleared or reassigned"
                pushed=1
                break
            fi

            rm -f "$idx_file"
            GIT_INDEX_FILE="$idx_file" git read-tree "$tip"
            GIT_INDEX_FILE="$idx_file" git rm -f -q --cached --ignore-unmatch -- "${still_owned[@]}"
            tree=$(GIT_INDEX_FILE="$idx_file" git write-tree)
            rm -f "$idx_file"

            if [[ $tree == "$(git rev-parse "$tip^{tree}")" ]]; then
                pushed=1
                break
            fi

            new_sha=$(git commit-tree "$tree" -p "$tip" \
                -m "docs(codeo): offboard $target_login — release owned leases and waits")
            if git push -q origin "$new_sha:refs/heads/$intake_branch" 2>/dev/null; then
                git update-ref "refs/heads/$intake_branch" "$new_sha" 2>/dev/null || true
                for path in "${still_owned[@]}"; do
                    rm -f "$CODEO_PROJECT_ROOT/$path" 2>/dev/null || true
                    echo "offboard: removed $path from $intake_branch"
                done
                pushed=1
                break
            fi
            echo "offboard: push to $intake_branch refused (attempt $attempt) — retrying on origin's tip" >&2
        done
        rm -f "$idx_file"
        trap - EXIT
        if ((pushed == 0)); then
            echo "offboard: failed to update $intake_branch after retries" >&2
            apply_errors=$((apply_errors + 1))
        fi
    fi

    ((apply_errors == 0)) || exit 1
}

scan_claims
scan_intake_leases
scan_assigned_issues
scan_authorized_keys

print_report
if ((apply)); then
    apply_cleanup
    echo ""
elif ((${#claim_issues[@]} > 0 || ${#lease_paths[@]} > 0)); then
    echo "offboard: dry-run only — re-run with --apply to clean ${#claim_issues[@]} claim ref(s) and ${#lease_paths[@]} intake lease/wait entry(ies)"
    echo ""
fi
print_checklist
