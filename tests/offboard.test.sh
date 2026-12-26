#!/usr/bin/env bash
# Exercises scripts/offboard.sh in scratch git repositories with stubbed gh and ssh:
#   - -h / --help and usage errors (missing login, invalid login, unknown flag)
#   - Dry-run audit of open codeo-claim/* refs, active codeo/intake held leases and waiting
#     entries, open assigned GitHub issues, local ~/.ssh/authorized_keys & serve.conf,
#     configured pool.conf hosts (reachable and unreachable), and manual Owner checklist
#   - --apply requires confirmation without --yes (fails closed non-interactively)
#   - --apply --yes safely removes only <login>'s owned claim refs and intake leases/waits
#     without touching another user's claim/lease, stolen/ audit records, or feature branches
#   - --apply skips a claim ref or intake lease whose ownership changed on origin (race guard)
#   - --apply enforces team RBAC owner check when .team is configured
# Makes no network call.
#
#   offboard.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
offboard="$plugin_root/scripts/offboard.sh"

export GIT_AUTHOR_NAME="Offboard Test" GIT_AUTHOR_EMAIL="offboard-test@example.com"
export GIT_COMMITTER_NAME="Offboard Test" GIT_COMMITTER_EMAIL="offboard-test@example.com"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export HOME="$scratch/home"
mkdir -p "$HOME" "$scratch/bin"

failures=0
case_name=""
out=""
rc=0

fail() {
    echo "FAIL: $case_name — $1" >&2
    failures=$((failures + 1))
}

assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        fail "$label: want [$want] got [$got]"
    fi
}

assert_contains() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack != *"$needle"* ]]; then
        fail "$label: expected substring [$needle] in [$haystack]"
    fi
}

assert_not_contains() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack == *"$needle"* ]]; then
        fail "$label: unexpected substring [$needle] in [$haystack]"
    fi
}

run_cmd() {
    rc=0
    out=$("$@" 2>&1) || rc=$?
}

# Stub gh CLI supporting assigned issue listing + team authz checks.
cat >"$scratch/bin/gh" <<'STUB'
#!/usr/bin/env bash
[[ ${1:-} == api ]] || { echo "unexpected gh $*" >&2; exit 1; }
shift
while (($# > 0)); do
    case "$1" in
        -X) shift 2 ;;
        -f | -F) shift 2 ;;
        --paginate) shift ;;
        -q) q=$2; shift 2 ;;
        *) endpoint=$1; shift ;;
    esac
done
case "${endpoint:-}" in
    user)
        printf '%s\tUser\n' "${GH_USER:-alice}"
        ;;
    repos/*/collaborators/*/permission)
        u=${endpoint#repos/*/collaborators/}
        u=${u%/permission}
        case "$u" in
            alice) echo '{"permission":"admin"}' ;;
            bob) echo '{"permission":"write"}' ;;
            *) echo '{"permission":"read"}' ;;
        esac
        ;;
    orgs/*/teams/*/memberships/*)
        rest=${endpoint#orgs/*/teams/}
        team=${rest%%/memberships/*}
        u=${rest##*/memberships/}
        if [[ $team == owners && $u == alice ]] || [[ $team == sde && $u == bob ]]; then
            echo '{"state":"active"}'
        else
            echo '{"message":"Not Found"}' >&2
            exit 1
        fi
        ;;
    repos/*/issues)
        if [[ ${GH_ISSUES_FAIL:-0} == 1 ]]; then
            echo "HTTP 500 internal error" >&2
            exit 1
        fi
        printf '%s\n' "${GH_ASSIGNED_TSV:-}"
        ;;
    *)
        echo "unexpected endpoint: ${endpoint:-}" >&2
        exit 1
        ;;
esac
STUB
chmod +x "$scratch/bin/gh"

# Stub ssh CLI for pool host authorized_keys probing.
cat >"$scratch/bin/ssh" <<'STUB'
#!/usr/bin/env bash
dest=""
for arg in "$@"; do
    case "$arg" in
        *@*) dest=$arg ;;
    esac
done
case "$dest" in
    *@pool-hit.local)
        printf 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAItest bob@laptop\n'
        printf 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIother alice@workstation\n'
        exit 0
        ;;
    *@pool-down.local)
        echo "ssh: connect to host pool-down.local: Connection refused" >&2
        exit 255
        ;;
    *)
        exit 0
        ;;
esac
STUB
chmod +x "$scratch/bin/ssh"

export PATH="$scratch/bin:$PATH"

# make_fixture_repo <name> [with-team]: builds a bare origin + local clone with:
#   - main branch carrying .codeo/config.json
#   - feature branch feat/42-bob-work and claim ref codeo-claim/42 owned by bob
#   - feature branch feat/99-alice-work and claim ref codeo-claim/99 owned by alice
#   - codeo/intake branch holding:
#       .codeo/intake/leases/qa.md             (by: bob, issue: #42)
#       .codeo/intake/leases/staging.md        (by: alice, issue: #99)
#       .codeo/intake/leases/waiting/staging-42.md (by: bob, issue: #42)
#       .codeo/intake/leases/stolen/qa-42-20261225T000000Z.md (audit record — must survive!)
make_fixture_repo() {
    local name=$1 with_team=${2:-0}
    local dir="$scratch/$name"
    local orig="$dir/origin.git"
    local wt="$dir/repo"
    rm -rf "$dir"
    mkdir -p "$orig"
    git init -q --bare "$orig"
    git -C "$orig" symbolic-ref HEAD refs/heads/main

    git init -q -b main "$wt"
    mkdir -p "$wt/.codeo"
    if ((with_team)); then
        cat >"$wt/.codeo/config.json" <<'JSON'
{
  "schema": 1,
  "codename": "widgets",
  "repo": { "owner": "acme", "name": "widgets" },
  "baseBranch": "main",
  "resources": [{ "name": "qa" }, { "name": "staging" }],
  "team": {
    "org": "acme",
    "roles": {
      "owner": { "team": "owners" },
      "sde": { "team": "sde" }
    }
  }
}
JSON
    else
        cat >"$wt/.codeo/config.json" <<'JSON'
{
  "schema": 1,
  "codename": "widgets",
  "repo": { "owner": "acme", "name": "widgets" },
  "baseBranch": "main",
  "resources": [{ "name": "qa" }, { "name": "staging" }]
}
JSON
    fi
    printf 'active\nintake/\n' >"$wt/.codeo/.gitignore"
    git -C "$wt" add .codeo
    git -C "$wt" commit -q -m "initial"
    git -C "$wt" remote add origin "$orig"
    git -C "$wt" push -q -u origin main
    git -C "$wt" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main

    # Push feature branches + claim refs for bob (#42) and alice (#99).
    git -C "$wt" checkout -q -b feat/42-bob-work main
    echo "bob work" >"$wt/bob.txt"
    git -C "$wt" add bob.txt
    git -C "$wt" commit -q -m "bob commit"
    git -C "$wt" push -q origin feat/42-bob-work
    local tree c42 c99
    tree=$(git -C "$wt" hash-object -w -t tree /dev/null)
    c42=$(git -C "$wt" commit-tree "$tree" -m "$(printf 'codeo-claim #42 [skip ci]\n\nIssue: 42\nBranch: feat/42-bob-work\nClaimant: Bob')")
    git -C "$wt" push -q origin "$c42:refs/heads/codeo-claim/42"

    git -C "$wt" checkout -q -b feat/99-alice-work main
    echo "alice work" >"$wt/alice.txt"
    git -C "$wt" add alice.txt
    git -C "$wt" commit -q -m "alice commit"
    git -C "$wt" push -q origin feat/99-alice-work
    c99=$(git -C "$wt" commit-tree "$tree" -m "$(printf 'codeo-claim #99 [skip ci]\n\nIssue: 99\nBranch: feat/99-alice-work\nClaimant: alice')")
    git -C "$wt" push -q origin "$c99:refs/heads/codeo-claim/99"

    git -C "$wt" checkout -q main

    # Seed origin/codeo/intake with leases, waiting entry, and stolen audit record.
    mkdir -p "$wt/.codeo/intake/leases/waiting" "$wt/.codeo/intake/leases/stolen"
    cat >"$wt/.codeo/intake/leases/qa.md" <<'EOF'
issue:   #42
branch:  feat/42-bob-work
by:      bob
checkout: host-bob
since:   2026-12-25T10:00:00Z
purpose: test qa
EOF
    cat >"$wt/.codeo/intake/leases/staging.md" <<'EOF'
issue:   #99
branch:  feat/99-alice-work
by:      alice
checkout: host-alice
since:   2026-12-25T11:00:00Z
purpose: test staging
EOF
    cat >"$wt/.codeo/intake/leases/waiting/staging-42.md" <<'EOF'
issue:   #42
branch:  feat/42-bob-work
by:      Bob
checkout: host-bob
since:   2026-12-25T12:00:00Z
EOF
    cat >"$wt/.codeo/intake/leases/stolen/qa-42-20261225T000000Z.md" <<'EOF'
resource: qa
stolen-by: #42 by bob in host-bob
EOF
    local idx intake_tree intake_sha
    idx="$dir/seed-intake.idx"
    GIT_INDEX_FILE="$idx" git -C "$wt" read-tree --empty
    GIT_INDEX_FILE="$idx" git -C "$wt" add -f .codeo/intake/leases/qa.md .codeo/intake/leases/staging.md \
        .codeo/intake/leases/waiting/staging-42.md .codeo/intake/leases/stolen/qa-42-20261225T000000Z.md
    intake_tree=$(GIT_INDEX_FILE="$idx" git -C "$wt" write-tree)
    rm -f "$idx"
    intake_sha=$(git -C "$wt" commit-tree "$intake_tree" -m "seed intake")
    git -C "$wt" push -q origin "$intake_sha:refs/heads/codeo/intake"
    rm -rf "$wt/.codeo/intake"

    printf '%s' "$wt"
}

# 1. Help and usage errors.
case_name="help_and_usage"
run_cmd bash "$offboard" --help
assert_eq "--help rc" 0 "$rc"
assert_contains "--help name" "offboard.sh - audit and clean" "$out"
run_cmd bash "$offboard" -h
assert_eq "-h rc" 0 "$rc"
run_cmd bash "$offboard"
assert_eq "no args rc" 2 "$rc"
assert_contains "no args usage" "usage: offboard.sh" "$out"
run_cmd bash "$offboard" --unknown
assert_eq "unknown flag rc" 2 "$rc"
run_cmd bash "$offboard" "../bad"
assert_eq "invalid login rc" 2 "$rc"
assert_contains "invalid login msg" "invalid GitHub login" "$out"

# 2. Dry-run audit reports claims, leases, waits, assigned issues, local/pool authorized_keys, and checklist without mutating origin.
case_name="dry_run_audit_reports_all_artifacts"
wt=$(make_fixture_repo dryrun 0)
ssh_dir="$scratch/ssh-dry"
serve_home="$scratch/serve-dry"
mkdir -p "$ssh_dir" "$serve_home"
cat >"$ssh_dir/authorized_keys" <<'EOF'
command="/usr/local/bin/codeo-serve.sh request",restrict ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIserve codeo-serve-key
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIbob bob@devbox
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIalice alice@devbox
EOF
printf 'role=controller\nlogin=bob\n' >"$serve_home/serve.conf"
cat >"$serve_home/pool.conf" <<'EOF'
worker1 eng pool-hit.local 22
worker2 eng pool-down.local 2222
EOF

run_cmd bash -c "cd '$wt' && CODEO_SSH_DIR='$ssh_dir' CODEO_SERVE_HOME='$serve_home' GH_ASSIGNED_TSV=\$'42\tFix widgets\thttps://github.com/acme/widgets/issues/42' bash '$offboard' bob"
assert_eq "dry-run rc" 0 "$rc"
assert_contains "reports bob claim" "codeo-claim/42 — branch: feat/42-bob-work" "$out"
assert_not_contains "does not report alice claim" "codeo-claim/99" "$out"
assert_contains "reports bob held lease" "[held] qa — #42" "$out"
assert_contains "reports bob wait" "[waiting] staging — #42" "$out"
assert_not_contains "does not report alice lease" "[held] staging — #99" "$out"
assert_contains "reports open issue" "#42 — Fix widgets (https://github.com/acme/widgets/issues/42)" "$out"
assert_contains "reports local serve.conf" "local serve.conf" "$out"
assert_contains "reports local ak bob" "bob@devbox" "$out"
assert_contains "reports pool hit" "pool worker1 (eng@pool-hit.local:22) ~/.ssh/authorized_keys: line 1" "$out"
assert_contains "reports pool unreachable" "pool worker2 (eng@pool-down.local:2222): unreachable" "$out"
assert_contains "prints dry-run hint" "offboard: dry-run only — re-run with --apply" "$out"
assert_contains "prints checklist" "Manual Owner Revocation Checklist for bob" "$out"
assert_contains "checklist mentions GCP" "GCP IAM" "$out"
assert_contains "checklist mentions PAT" "Fine-Grained PATs" "$out"

# Verify origin was untouched by dry-run.
if ! git -C "$wt" ls-remote --exit-code --heads origin refs/heads/codeo-claim/42 >/dev/null 2>&1; then
    fail "dry-run deleted codeo-claim/42"
fi

# 3. --apply without --yes refuses in non-interactive stdin and changes nothing.
case_name="apply_requires_confirmation"
run_cmd bash -c "cd '$wt' && CODEO_SSH_DIR='$ssh_dir' CODEO_SERVE_HOME='$serve_home' bash '$offboard' bob --apply </dev/null"
assert_eq "non-tty apply rc" 1 "$rc"
assert_contains "non-tty msg" "requires interactive confirmation" "$out"
if ! git -C "$wt" ls-remote --exit-code --heads origin refs/heads/codeo-claim/42 >/dev/null 2>&1; then
    fail "aborted apply deleted codeo-claim/42"
fi

# 4. --apply --yes removes bob's claim ref and intake leases/waits while preserving alice's, stolen/, and feature branch.
case_name="apply_yes_cleans_owned_artifacts_safely"
run_cmd bash -c "cd '$wt' && CODEO_SSH_DIR='$ssh_dir' CODEO_SERVE_HOME='$serve_home' bash '$offboard' bob --apply --yes"
assert_eq "apply --yes rc" 0 "$rc"
assert_contains "removed claim 42" "offboard: removed refs/heads/codeo-claim/42" "$out"
assert_contains "removed qa lease" "offboard: removed .codeo/intake/leases/qa.md from codeo/intake" "$out"
assert_contains "removed staging wait" "offboard: removed .codeo/intake/leases/waiting/staging-42.md from codeo/intake" "$out"

if git -C "$wt" ls-remote --exit-code --heads origin refs/heads/codeo-claim/42 >/dev/null 2>&1; then
    fail "codeo-claim/42 still exists on origin"
fi
if ! git -C "$wt" ls-remote --exit-code --heads origin refs/heads/codeo-claim/99 >/dev/null 2>&1; then
    fail "alice's codeo-claim/99 was removed"
fi
if ! git -C "$wt" ls-remote --exit-code --heads origin refs/heads/feat/42-bob-work >/dev/null 2>&1; then
    fail "feature branch feat/42-bob-work was deleted"
fi
git -C "$wt" fetch -q origin '+refs/heads/codeo/intake:refs/remotes/origin/codeo/intake'
if git -C "$wt" cat-file -e refs/remotes/origin/codeo/intake:.codeo/intake/leases/qa.md 2>/dev/null; then
    fail "bob's qa.md lease still exists on origin/codeo/intake"
fi
if git -C "$wt" cat-file -e refs/remotes/origin/codeo/intake:.codeo/intake/leases/waiting/staging-42.md 2>/dev/null; then
    fail "bob's waiting entry still exists on origin/codeo/intake"
fi
if ! git -C "$wt" cat-file -e refs/remotes/origin/codeo/intake:.codeo/intake/leases/staging.md 2>/dev/null; then
    fail "alice's staging.md lease was removed"
fi
if ! git -C "$wt" cat-file -e refs/remotes/origin/codeo/intake:.codeo/intake/leases/stolen/qa-42-20261225T000000Z.md 2>/dev/null; then
    fail "stolen/ audit record was removed"
fi

# Re-running --apply --yes when nothing remains is a clean no-op.
run_cmd bash -c "cd '$wt' && CODEO_SSH_DIR='$scratch/empty-ssh' CODEO_SERVE_HOME='$scratch/empty-serve' bash '$offboard' bob --apply --yes"
assert_eq "noop apply rc" 0 "$rc"
assert_contains "noop msg" "no workflow claim refs or intake leases to clean for bob" "$out"

# 5. Team RBAC guard: when .team is configured, non-owner (bob/sde) is denied --apply while owner (alice) succeeds.
case_name="team_rbac_apply_guard"
wt_team=$(make_fixture_repo teamguard 1)
run_cmd bash -c "cd '$wt_team' && CODEO_AUTHZ_CACHE_TTL=0 CODEO_SSH_DIR='$scratch/empty-ssh' CODEO_SERVE_HOME='$scratch/empty-serve' GH_USER=bob bash '$offboard' bob --apply --yes"
assert_eq "non-owner apply denied rc" 1 "$rc"
assert_contains "non-owner denied msg" "authz: denied skill setup for bob" "$out"
if ! git -C "$wt_team" ls-remote --exit-code --heads origin refs/heads/codeo-claim/42 >/dev/null 2>&1; then
    fail "denied non-owner deleted codeo-claim/42"
fi

run_cmd bash -c "cd '$wt_team' && CODEO_AUTHZ_CACHE_TTL=0 CODEO_SSH_DIR='$scratch/empty-ssh' CODEO_SERVE_HOME='$scratch/empty-serve' GH_USER=alice bash '$offboard' bob --apply --yes"
assert_eq "owner apply rc" 0 "$rc"
assert_contains "owner removed claim" "offboard: removed refs/heads/codeo-claim/42" "$out"

if ((failures > 0)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
