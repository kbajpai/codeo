#!/usr/bin/env bash
# Exercises scripts/overlap.sh against real scratch git repos: "origin" is a scratch repo
# reached by a local path, and no case touches the network or a real git config.
#
#   overlap.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_src=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

export GIT_AUTHOR_NAME="Overlap Test" GIT_AUTHOR_EMAIL="overlap-test@example.com"
export GIT_COMMITTER_NAME="Overlap Test" GIT_COMMITTER_EMAIL="overlap-test@example.com"

scratch_root=$(mktemp -d)
trap 'rm -rf "$scratch_root"' EXIT
export HOME="$scratch_root/home"
mkdir -p "$HOME"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch_root/xdg"
mkdir -p "$XDG_CONFIG_HOME"

# The plugin as installed, so lib/env.sh resolves CODEO_PLUGIN_ROOT to a directory this test owns.
# overlap.sh asks inflight.sh (beside it) which workflows are in flight; inflight.sh in turn asks
# github.sh for assignees only when it is not given --branches, which overlap.sh always passes —
# so github.sh is stubbed as a script that must never be reached.
plugin="$scratch_root/plugin"
mkdir -p "$plugin"
cp -R "$plugin_src/scripts" "$plugin/scripts"
cp -R "$plugin_src/lib" "$plugin/lib"
cp -R "$plugin_src/.claude-plugin" "$plugin/.claude-plugin"
printf '#!/usr/bin/env bash\necho "github.sh stub reached" >&2\nexit 1\n' > "$plugin/scripts/github.sh"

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

tab=$'\t'

# commit_file <repo> <path> — a one-line file, committed.
commit_file() {
    mkdir -p "$(dirname "$1/$2")"
    echo "$2" > "$1/$2"
    git -C "$1" add "$2"
    git -C "$1" commit -q -m "$2"
}

# plan <repo> <issue> <files> <exclusive> [extra] [wiki] — .codeo/<issue>/plan.md with a footprint block.
plan() {
    mkdir -p "$1/.codeo/$2"
    printf '# Plan\n\n## Footprint\n\n### Footprint\n\n```\nfiles:      %s\nwiki:       %s\nexclusive:  %s\n```\n\n## Questions\n%s\n' \
        "$3" "${6:-none}" "$4" "${5:-}" > "$1/.codeo/$2/plan.md"
    git -C "$1" add ".codeo/$2"
    git -C "$1" commit -q -m "plan $2"
}

# write_config <clone> — .codeo/config.json, untracked; modules come from SC_MODULES (default: wiki on).
write_config() {
    mkdir -p "$1/.codeo"
    printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"%s","modules":%s}\n' \
        "${SC_BASE:-main}" "${SC_MODULES:-[\"wiki\"]}" > "$1/.codeo/config.json"
}

# scenario <b_files> [a_extra_file] [a_question] — prints the clone, on feat/a (issue 7), with feat/b
# (issue 9) pushed to origin. b changes Clips/Endpoints/Health.cs and Docs/x.md; a changes
# Clips/Endpoints/Health.cs and Terraform/a.tf. Optional environment, unset in every older case:
# SC_A_FILES (a's footprint files, default Terraform/**), SC_A_WIKI and SC_B_WIKI (their wiki: lines),
# SC_BASE=<name> (the origin's base branch and the config's baseBranch, default main), SC_BULK=<n> (n extra files under Clips/Zbulk/ on main), SC_APART=1 (the diffs share nothing:
# Health.cs is already on main and neither branch changes it).
scenario() {
    local origin clone
    origin=$(mktemp -d "$scratch_root/origin.XXXXXX")
    git -C "$origin" -c init.defaultBranch="${SC_BASE:-main}" init -q
    # No background maintenance after a push or a commit: it would race a later clone — see
    # claim.test.sh's fresh_origin.
    git -C "$origin" config gc.auto 0
    git -C "$origin" config maintenance.auto false
    git -C "$origin" config receive.autogc false
    commit_file "$origin" README.md
    [[ -z ${SC_APART:-} ]] || commit_file "$origin" Clips/Endpoints/Health.cs
    if ((${SC_BULK:-0})); then
        mkdir -p "$origin/Clips/Zbulk"
        for ((i = 0; i < SC_BULK; i++)); do echo "$i" > "$origin/Clips/Zbulk/f$i.cs"; done
        git -C "$origin" add Clips/Zbulk
        git -C "$origin" commit -q -m bulk
    fi
    git -C "$origin" checkout -q -b feat/b
    [[ -n ${SC_APART:-} ]] || commit_file "$origin" Clips/Endpoints/Health.cs
    commit_file "$origin" Docs/x.md
    plan "$origin" 9 "$1" terraform '' "${SC_B_WIKI:-none}"
    git -C "$origin" checkout -q "${SC_BASE:-main}"
    git -C "$origin" checkout -q -b feat/a
    clone=$(mktemp -d "$scratch_root/clone.XXXXXX")
    git clone -q "$origin" "$clone"
    git -C "$clone" checkout -q feat/a
    git -C "$clone" checkout -q -b work "origin/${SC_BASE:-main}"
    [[ -n ${SC_APART:-} ]] || commit_file "$clone" Clips/Endpoints/Health.cs
    commit_file "$clone" Terraform/a.tf
    [[ -z ${2:-} ]] || commit_file "$clone" "$2"
    plan "$clone" 7 "${SC_A_FILES:-Terraform/**}" terraform "${3:-}" "${SC_A_WIKI:-none}"
    write_config "$clone"
    printf '%s' "$clone"
}

run() {
    local clone=$1
    shift
    (cd "$clone" && bash "$plugin/scripts/overlap.sh" "$@" 2>/dev/null)
}

case_desc="pairs from both diffs, the glob, and the exclusive"
clone=$(scenario 'Clips/Endpoints/**')
want="9${tab}Clips/Endpoints/Health.cs
9${tab}exclusive:terraform"
assert_eq "lines" "$want" "$(run "$clone" 7)"

case_desc="pair from their glob"
clone=$(scenario 'Clips/Endpoints/**' Clips/Endpoints/Other.cs)
want="9${tab}Clips/Endpoints/Health.cs
9${tab}Clips/Endpoints/Other.cs
9${tab}exclusive:terraform"
assert_eq "lines" "$want" "$(run "$clone" 7)"

case_desc="pair from my glob"
origin_of() { git -C "$1" remote get-url origin; }
clone=$(scenario 'Clips/Endpoints/**')
git -C "$(origin_of "$clone")" checkout -q feat/b
commit_file "$(origin_of "$clone")" Terraform/b.tf
want="9${tab}Clips/Endpoints/Health.cs
9${tab}Terraform/b.tf
9${tab}exclusive:terraform"
assert_eq "lines" "$want" "$(run "$clone" 7)"

case_desc="globstar matches a path below the glob's directory"
clone=$(scenario 'Clips/**' Clips/Endpoints/Deep/Other.cs)
assert_eq "deep path" 1 "$(run "$clone" 7 | grep -c "Clips/Endpoints/Deep/Other.cs" || true)"

case_desc="none footprint leaves only the diff pair"
clone=$(scenario none Clips/Endpoints/Other.cs)
want="9${tab}Clips/Endpoints/Health.cs
9${tab}exclusive:terraform"
assert_eq "lines" "$want" "$(run "$clone" 7)"

case_desc="already raised pairs are dropped"
clone=$(scenario 'Clips/Endpoints/**' '' $'\n### Q3 — Overlap\n\nIssue #9 also changes Clips/Endpoints/Health.cs.\n')
assert_eq "lines" "9${tab}exclusive:terraform" "$(run "$clone" 7)"

case_desc="a question naming #90 and a longer path does not suppress the #9 pair"
clone=$(scenario 'Clips/Endpoints/**' '' $'\n### Q3 — Overlap\n\nIssue #90 also changes Clips/Endpoints/Health.cs.bak.\n')
want="9${tab}Clips/Endpoints/Health.cs
9${tab}exclusive:terraform"
assert_eq "lines" "$want" "$(run "$clone" 7)"

case_desc="dossiers never pair"
clone=$(scenario '.codeo/**' )
assert_eq "no dossier line" 0 "$(run "$clone" 7 | grep -c '\.codeo' || true)"

case_desc="--outside lists changes outside the branch's own footprint"
clone=$(scenario 'Clips/Endpoints/**' Clips/Endpoints/Other.cs)
mkdir -p "$clone/docs/plans"
echo p > "$clone/docs/plans/p.md"
git -C "$clone" add docs/plans
git -C "$clone" commit -q -m "plan doc"
want="Clips/Endpoints/Health.cs
Clips/Endpoints/Other.cs"
assert_eq "lines" "$want" "$(run "$clone" --outside 7)"

case_desc="--outside leaves out the configured plansDir, not docs/plans"
clone=$(scenario 'Clips/Endpoints/**' Clips/Endpoints/Other.cs)
jq '.plansDir = "Docs/plans"' "$clone/.codeo/config.json" > "$clone/cfg" && mv "$clone/cfg" "$clone/.codeo/config.json"
mkdir -p "$clone/Docs/plans" "$clone/docs/plans"
echo p > "$clone/Docs/plans/p.md"
echo p > "$clone/docs/plans/q.md"
git -C "$clone" add Docs/plans docs/plans
git -C "$clone" commit -q -m "plan docs"
want="Clips/Endpoints/Health.cs
Clips/Endpoints/Other.cs
docs/plans/q.md"
assert_eq "lines" "$want" "$(run "$clone" --outside 7)"

# wiki_plan <clone> <wiki> — rewrites issue 7's footprint `wiki:` line and commits it.
wiki_plan() {
    sed -i "s/^wiki:.*/wiki:       $2/" "$1/.codeo/7/plan.md"
    git -C "$1" add .codeo/7
    git -C "$1" commit -q -m "wiki footprint"
}

case_desc="--outside treats a page named under wiki: as inside the footprint"
clone=$(scenario none wiki/Foo.md)
wiki_plan "$clone" Foo
assert_eq "lines" "Clips/Endpoints/Health.cs" "$(run "$clone" --outside 7)"

case_desc="--outside reports a wiki page the footprint does not name"
clone=$(scenario none wiki/Foo.md)
wiki_plan "$clone" Bar
want="Clips/Endpoints/Health.cs
wiki/Foo.md"
assert_eq "lines" "$want" "$(run "$clone" --outside 7)"

case_desc="--outside does not let wiki: cover wiki/images"
clone=$(scenario none wiki/images/Foo.png)
wiki_plan "$clone" Foo
want="Clips/Endpoints/Health.cs
wiki/images/Foo.png"
assert_eq "lines" "$want" "$(run "$clone" --outside 7)"

# footprint against footprint: two plans that name the same files, before either has written them.
case_desc="footprint vs footprint: a their-glob sharing a path with mine pairs once"
clone=$(SC_APART=1 SC_A_FILES='Clips/**' scenario 'Clips/Endpoints/**')
assert_eq "lines" "9${tab}exclusive:terraform
9${tab}glob:Clips/Endpoints/**" "$(run "$clone" 7)"

case_desc="identical globs give one glob line"
clone=$(SC_APART=1 SC_A_FILES='Docs/**' scenario 'Docs/**')
assert_eq "lines" "9${tab}Docs/x.md
9${tab}exclusive:terraform
9${tab}glob:Docs/**" "$(run "$clone" 7)"

case_desc="a their-glob resolving to many paths still pairs when the shared path comes first"
clone=$(SC_BULK=300 SC_APART=1 SC_A_FILES='Clips/Endpoints/Health.cs' scenario 'Clips/**')
assert_eq "lines" "9${tab}exclusive:terraform
9${tab}glob:Clips/**" "$(run "$clone" 7)"

case_desc="a glob that resolves to nothing pairs with nothing"
clone=$(SC_APART=1 SC_A_FILES='Clips/**' scenario 'Nowhere/**')
assert_eq "lines" "9${tab}exclusive:terraform" "$(run "$clone" 7)"

case_desc="a shared wiki page pairs"
clone=$(SC_APART=1 SC_A_WIKI=Deployment SC_B_WIKI=Deployment scenario none)
assert_eq "lines" "9${tab}exclusive:terraform
9${tab}wiki:Deployment" "$(run "$clone" 7)"

case_desc="overlap_ignores_wiki_pairing_when_the_module_is_off"
clone=$(SC_MODULES='[]' SC_APART=1 SC_A_WIKI=Deployment SC_B_WIKI=Deployment scenario none)
assert_eq "no wiki line" "9${tab}exclusive:terraform" "$(run "$clone" 7)"
clone=$(SC_MODULES='[]' scenario none wiki/Foo.md)
wiki_plan "$clone" Foo
want="Clips/Endpoints/Health.cs
wiki/Foo.md"
assert_eq "--outside no longer treats a page as covered" "$want" "$(run "$clone" --outside 7)"

case_desc="overlap_follows_a_non_main_base_branch"
clone=$(SC_BASE=trunk scenario 'Clips/Endpoints/**')
assert_eq "no main branch anywhere" "" "$(git -C "$clone" branch -a --list '*main')"
want="9${tab}Clips/Endpoints/Health.cs
9${tab}exclusive:terraform"
assert_eq "lines" "$want" "$(run "$clone" 7)"

case_desc="a raised glob pair is dropped"
clone=$(SC_APART=1 SC_A_FILES='Clips/**' scenario 'Clips/Endpoints/**' '' $'\n### Q3 — Overlap\n\nIssue #9 also names glob:Clips/Endpoints/**.\n')
assert_eq "lines" "9${tab}exclusive:terraform" "$(run "$clone" 7)"

case_desc="--outside is unchanged by footprints"
clone=$(SC_APART=1 SC_A_FILES='Clips/**' scenario 'Clips/Endpoints/**')
assert_eq "lines" "Terraform/a.tf" "$(run "$clone" --outside 7)"

case_desc="two plans naming a literal path neither branch has written pair"
clone=$(SC_APART=1 SC_A_FILES='Clips/New/Thing.cs' scenario 'Clips/New/Thing.cs')
assert_eq "lines" "9${tab}exclusive:terraform
9${tab}glob:Clips/New/Thing.cs" "$(run "$clone" 7)"

case_desc="my literal pairs with their glob before either has written it"
clone=$(SC_APART=1 SC_A_FILES='Clips/New/Thing.cs' scenario 'Clips/New/**')
assert_eq "lines" "9${tab}exclusive:terraform
9${tab}glob:Clips/New/**" "$(run "$clone" 7)"

case_desc="a dossier literal never pairs"
clone=$(SC_APART=1 SC_A_FILES='.codeo/42/plan.md' scenario '.codeo/42/plan.md')
assert_eq "lines" "9${tab}exclusive:terraform" "$(run "$clone" 7)"

case_desc="a literal already on main pairs once"
clone=$(SC_APART=1 SC_A_FILES='Clips/Endpoints/Health.cs' scenario 'Clips/Endpoints/Health.cs')
assert_eq "lines" "9${tab}exclusive:terraform
9${tab}glob:Clips/Endpoints/Health.cs" "$(run "$clone" 7)"

case_desc="a none footprint against a literal pairs nothing"
clone=$(SC_APART=1 SC_A_FILES='none' scenario 'Clips/New/Thing.cs')
assert_eq "lines" "9${tab}exclusive:terraform" "$(run "$clone" 7)"

# skill_scenario <their_files> <their_exclusive> — a scenario where issue 9 (pushed) and issue 7 (this
# clone) both name skills/close/SKILL.md and exclusive skill:close, with 9's footprint then rewritten
# to the given files and exclusive on origin's feat/b.
skill_scenario() {
    local clone origin
    clone=$(SC_APART=1 SC_A_FILES='skills/close/SKILL.md' scenario 'skills/close/SKILL.md')
    sed -i "s/^exclusive:.*/exclusive:  skill:close/" "$clone/.codeo/7/plan.md"
    git -C "$clone" add .codeo
    git -C "$clone" commit -q -m "exclusive skill:close"
    origin=$(origin_of "$clone")
    git -C "$origin" checkout -q feat/b
    sed -i "s|^files:.*|files:      $1|; s/^exclusive:.*/exclusive:  $2/" "$origin/.codeo/9/plan.md"
    git -C "$origin" add .codeo
    git -C "$origin" commit -q -m "skill footprint"
    git -C "$origin" checkout -q main
    printf '%s' "$clone"
}

case_desc="a second issue on one skill file names the other issue and the file"
clone=$(skill_scenario 'skills/close/SKILL.md' 'skill:close')
assert_eq "lines" "9${tab}exclusive:skill:close
9${tab}glob:skills/close/SKILL.md" "$(run "$clone" 7)"

case_desc="a raised skill file pair is dropped while the exclusive still prints"
clone=$(skill_scenario 'skills/close/SKILL.md' 'skill:close')
printf '\n### Q3 — Overlap\n\nIssue #9 also names glob:skills/close/SKILL.md.\n' >> "$clone/.codeo/7/plan.md"
git -C "$clone" add .codeo
git -C "$clone" commit -q -m "raise the pair"
assert_eq "lines" "9${tab}exclusive:skill:close" "$(run "$clone" 7)"

case_desc="a different skill and a different skill exclusive do not pair"
clone=$(skill_scenario 'skills/plan/SKILL.md' 'skill:plan')
assert_eq "lines" "" "$(run "$clone" 7)"

# two_block_plan <clone> <files1> <files2> — issue 7's plan.md with two `### Footprint` blocks, committed.
two_block_plan() {
    printf '# Plan\n\n## Notes\n\n### Footprint\n\n```\nfiles:      %s\nwiki:       none\nexclusive:  terraform\n```\n\n### Footprint\n\n```\nfiles:      %s\nwiki:       none\nexclusive:  terraform\n```\n' \
        "$2" "$3" > "$1/.codeo/7/plan.md"
    git -C "$1" add .codeo/7
    git -C "$1" commit -q -m "two blocks"
}

case_desc="replaced-block: round 2 alone leaves round 1's path outside"
clone=$(SC_A_FILES='Terraform/**' scenario none)
assert_eq "lines" "Clips/Endpoints/Health.cs" "$(run "$clone" --outside 7)"

case_desc="union-block: a block naming both rounds leaves nothing outside"
clone=$(SC_A_FILES='Terraform/**, Clips/Endpoints/Health.cs' scenario none)
assert_eq "lines" "" "$(run "$clone" --outside 7)"

case_desc="both-blocks: two footprint blocks give the union"
clone=$(scenario none)
two_block_plan "$clone" 'Terraform/**' 'Clips/Endpoints/Health.cs'
assert_eq "lines" "" "$(run "$clone" --outside 7)"

# head_repo <files> — a clone checked out at main whose branch feat/h adds a.txt, b.txt and a done/7
# plan whose only block lists <files> (none: no plan at all). Prints the clone.
head_repo() {
    local origin clone
    origin=$(mktemp -d "$scratch_root/origin.XXXXXX")
    git -C "$origin" -c init.defaultBranch=main init -q
    git -C "$origin" config gc.auto 0
    git -C "$origin" config maintenance.auto false
    git -C "$origin" config receive.autogc false
    commit_file "$origin" README.md
    clone=$(mktemp -d "$scratch_root/clone.XXXXXX")
    git clone -q "$origin" "$clone"
    git -C "$clone" checkout -q -b feat/h
    commit_file "$clone" a.txt
    commit_file "$clone" b.txt
    if [[ $1 != none ]]; then
        mkdir -p "$clone/.codeo/done/7"
        printf '# Plan\n\n### Footprint\n\n```\nfiles:      %s\nwiki:       none\nexclusive:  none\n```\n' "$1" > "$clone/.codeo/done/7/plan.md"
        git -C "$clone" add .codeo
        git -C "$clone" commit -q -m "done plan"
    fi
    git -C "$clone" checkout -q main
    write_config "$clone"
    printf '%s' "$clone"
}

case_desc="--outside --base --head reads the plan from the head, not the working tree"
clone=$(head_repo 'a.txt')
assert_eq "lines" "b.txt" "$(run "$clone" --outside 7 --base main --head feat/h)"

case_desc="--outside --head with a plan covering both paths prints nothing"
clone=$(head_repo 'a.txt, b.txt')
assert_eq "lines" "" "$(run "$clone" --outside 7 --base main --head feat/h)"

case_desc="--outside --head with no plan at the head prints every changed path"
clone=$(head_repo none)
assert_eq "lines" "a.txt
b.txt" "$(run "$clone" --outside 7 --base main --head feat/h)"

case_desc="--outside --head accepts commit SHAs and defaults --base to origin/<base>"
clone=$(head_repo 'a.txt')
sha=$(git -C "$clone" rev-parse feat/h)
assert_eq "sha" "b.txt" "$(run "$clone" --outside 7 --base "$(git -C "$clone" rev-parse main)" --head "$sha")"
assert_eq "default base" "b.txt" "$(run "$clone" --outside 7 --head "$sha")"

case_desc="--base and --head are valid only with --outside"
clone=$(head_repo 'a.txt')
rc=0
(cd "$clone" && bash "$plugin/scripts/overlap.sh" 7 --base main >/dev/null 2>&1) || rc=$?
assert_eq "exit without --outside" 1 "$rc"
rc=0
(cd "$clone" && bash "$plugin/scripts/overlap.sh" --outside 7 --base >/dev/null 2>&1) || rc=$?
assert_eq "exit with a missing value" 1 "$rc"

case_desc="--outside with a --base or --head that does not resolve is an error"
clone=$(head_repo 'a.txt')
for refs in "--base main --head no-such-ref" "--base no-such-ref --head feat/h"; do
    rc=0
    # shellcheck disable=SC2086
    out=$(cd "$clone" && bash "$plugin/scripts/overlap.sh" --outside 7 $refs 2>"$scratch_root/err") || rc=$?
    assert_eq "exit ($refs)" 1 "$rc"
    assert_eq "stdout ($refs)" "" "$out"
    grep -q 'overlap: cannot resolve no-such-ref' "$scratch_root/err" || { echo "no 'cannot resolve' on stderr ($refs)"; exit 1; }
done


# errs <clone> <args...> — stdout to $out, stderr to $err, exit code to $rc.
errs() {
    local clone=$1
    shift
    rc=0
    out=$(cd "$clone" && bash "$plugin/scripts/overlap.sh" "$@" 2>"$scratch_root/err") || rc=$?
    err=$(cat "$scratch_root/err")
}

case_desc="--outside with an empty --base or --head is an error"
clone=$(head_repo 'a.txt')
for flag in base head; do
    errs "$clone" --outside 7 "--$flag" ""
    assert_eq "exit (--$flag)" 1 "$rc"
    assert_eq "stdout (--$flag)" "" "$out"
    [[ $err == *"overlap: --$flag needs a ref"* ]] || { echo "FAIL: $case_desc — no '--$flag needs a ref' on stderr: [$err]"; failures=$((failures + 1)); }
done

case_desc="--outside with --base alone reads the plan from the working tree"
clone=$(head_repo 'a.txt')
git -C "$clone" checkout -q feat/h
assert_eq "lines" "b.txt" "$(run "$clone" --outside 7 --base main)"

case_desc="--outside against a base with no merge base is an error, not an empty diff"
clone=$(head_repo 'a.txt')
root=$(git -C "$clone" commit-tree -m x 4b825dc642cb6eb9a060e54bf8d69288fbee4904)
errs "$clone" --outside 7 --base "$root"
assert_eq "exit (base)" 1 "$rc"
assert_eq "stdout (base)" "" "$out"
[[ $err == *"overlap: cannot diff"* ]] || { echo "FAIL: $case_desc — no 'cannot diff' on stderr: [$err]"; failures=$((failures + 1)); }
errs "$clone" --outside 7 --base "$root" --head feat/h
assert_eq "exit (base, head)" 1 "$rc"
assert_eq "stdout (base, head)" "" "$out"
[[ $err == *"overlap: cannot diff"* ]] || { echo "FAIL: $case_desc — no 'cannot diff' on stderr (head): [$err]"; failures=$((failures + 1)); }

case_desc="pair mode: this branch's diff failing is an error"
clone=$(scenario 'Clips/Endpoints/**')
git -C "$clone" update-ref -d refs/remotes/origin/main
errs "$clone" 7
assert_eq "exit" 1 "$rc"
assert_eq "stdout" "" "$out"
[[ $err == *"overlap: cannot diff origin/main...HEAD"* ]] || { echo "FAIL: $case_desc — no 'cannot diff origin/main...HEAD' on stderr: [$err]"; failures=$((failures + 1)); }

case_desc="pair mode: another workflow's diff failing is skipped with a warning"
clone=$(scenario 'Terraform/**')
o=$(origin_of "$clone")
git -C "$o" checkout -q --orphan feat/c
git -C "$o" rm -rq -f .
commit_file "$o" Other/c.txt
plan "$o" 11 'Terraform/**' none
git -C "$o" checkout -q main
git -C "$clone" fetch -q origin
errs "$clone" 7
assert_eq "exit" 0 "$rc"
[[ $err == *"overlap: skipping #11's changed paths"* ]] || { echo "FAIL: $case_desc — no skipping warning on stderr: [$err]"; failures=$((failures + 1)); }
[[ $out == *"11${tab}glob:Terraform/**"* ]] || { echo "FAIL: $case_desc — footprint overlap with #11 not printed: [$out]"; failures=$((failures + 1)); }

case_desc="--outside on a branch that changed nothing prints nothing"
clone=$(head_repo 'a.txt')
git -C "$clone" checkout -q -b same main
assert_eq "lines" "" "$(run "$clone" --outside 7)"
errs "$clone" --outside 7
assert_eq "exit" 0 "$rc"

case_desc="--outside --head reads a plan at the live dossier path"
clone=$(head_repo none)
git -C "$clone" checkout -q feat/h
mkdir -p "$clone/.codeo/7"
printf '# Plan\n\n### Footprint\n\n```\nfiles:      a.txt\nwiki:       none\nexclusive:  none\n```\n' > "$clone/.codeo/7/plan.md"
git -C "$clone" add .codeo/7
git -C "$clone" commit -q -m "live plan"
git -C "$clone" checkout -q main
assert_eq "lines" "b.txt" "$(run "$clone" --outside 7 --base main --head feat/h)"

case_desc="nothing in flight"
origin=$(mktemp -d "$scratch_root/origin.XXXXXX")
git -C "$origin" -c init.defaultBranch=main init -q
# No background maintenance after a push or a commit: it would race a later clone — see
# claim.test.sh's fresh_origin.
git -C "$origin" config gc.auto 0
git -C "$origin" config maintenance.auto false
git -C "$origin" config receive.autogc false
commit_file "$origin" README.md
clone=$(mktemp -d "$scratch_root/clone.XXXXXX")
git clone -q "$origin" "$clone"
git -C "$clone" checkout -q -b feat/a
plan "$clone" 7 'Terraform/**' terraform
write_config "$clone"
rc=0
out=$(cd "$clone" && bash "$plugin/scripts/overlap.sh" 7 2>/dev/null) || rc=$?
assert_eq "stdout" "" "$out"
assert_eq "exit" 0 "$rc"

case_desc="no issue number is a usage error"
rc=0
(cd "$clone" && bash "$plugin/scripts/overlap.sh" >/dev/null 2>&1) || rc=$?
assert_eq "exit" 1 "$rc"

# Version skew (#200): another workflow written by a newer codeo is one stderr line, never a change to stdout.
this_ver=$(jq -r .version "$plugin_src/.claude-plugin/plugin.json")
# skew_clone <plan-stamp|""> [<qc-stamp>] — a scenario whose workflow #9 carries those stamps in its dossiers.
skew_clone() {
    local clone origin
    clone=$(scenario 'Clips/Endpoints/**')
    origin=$(origin_of "$clone")
    git -C "$origin" checkout -q feat/b
    if [[ -n ${1:-} ]]; then
        printf '\n## Log\n\n- 2026-11-10 — planned · cost: codeo %s · 3m · model x\n' "$1" >> "$origin/.codeo/9/plan.md"
    else
        printf '\n## Log\n\n- 2026-11-10 — planned\n' >> "$origin/.codeo/9/plan.md"
    fi
    if [[ -n ${2:-} ]]; then
        printf '# qc\n\n## Log\n\n- 2026-11-10 — graded · cost: codeo %s · 3m\n' "$2" > "$origin/.codeo/9/qc.md"
    fi
    if [[ -n ${SKEW_FENCE:-} ]]; then printf '# issue\n\n```\nan issue body copied with an unclosed fence\n' > "$origin/.codeo/9/issue.md"; fi
    git -C "$origin" add .codeo
    git -C "$origin" commit -q -m "stamp"
    git -C "$origin" checkout -q feat/a
    printf '%s' "$clone"
}
# skew_run <clone> <outfile> <errfile> — prints the exit code.
skew_run() {
    local rc=0
    (cd "$1" && bash "$plugin/scripts/overlap.sh" 7 >"$2" 2>"$3") || rc=$?
    echo "$rc"
}
skew_line="codeo: #9 was written by codeo 99.0.0, this is codeo $this_ver; its footprint may be read wrongly"
# The reference: the same run under a plugin newer than every stamp.
clone=$(skew_clone 99.0.0)
jq '.version = "999.0.0"' "$plugin_src/.claude-plugin/plugin.json" > "$plugin/.claude-plugin/plugin.json"
ref_rc=$(skew_run "$clone" "$scratch_root/ref.out" "$scratch_root/ref.err")
cp "$plugin_src/.claude-plugin/plugin.json" "$plugin/.claude-plugin/plugin.json"

case_desc="skew: a newer stamp warns once on stderr and changes nothing else"
rc=$(skew_run "$clone" "$scratch_root/s.out" "$scratch_root/s.err")
assert_eq "exit" "$ref_rc" "$rc"
assert_eq "stdout" "$(cat "$scratch_root/ref.out")" "$(cat "$scratch_root/s.out")"
assert_eq "stdout is not empty" 1 "$([[ -s $scratch_root/s.out ]] && echo 1 || echo 0)"
assert_eq "stderr" "$skew_line" "$(cat "$scratch_root/s.err")"
assert_eq "reference stderr" "" "$(cat "$scratch_root/ref.err")"

case_desc="skew: two files written by newer codeos give one line"
clone=$(skew_clone 99.0.0 98.0.0)
rc=$(skew_run "$clone" "$scratch_root/s.out" "$scratch_root/s.err")
assert_eq "exit" "$ref_rc" "$rc"
assert_eq "stdout" "$(cat "$scratch_root/ref.out")" "$(cat "$scratch_root/s.out")"
assert_eq "stderr" "$skew_line" "$(cat "$scratch_root/s.err")"

case_desc="skew: an older stamp prints nothing"
clone=$(skew_clone 0.0.1)
rc=$(skew_run "$clone" "$scratch_root/s.out" "$scratch_root/s.err")
assert_eq "exit" "$ref_rc" "$rc"
assert_eq "stdout" "$(cat "$scratch_root/ref.out")" "$(cat "$scratch_root/s.out")"
assert_eq "stderr" "" "$(cat "$scratch_root/s.err")"

case_desc="skew: no stamp prints nothing"
clone=$(skew_clone "")
rc=$(skew_run "$clone" "$scratch_root/s.out" "$scratch_root/s.err")
assert_eq "exit" "$ref_rc" "$rc"
assert_eq "stderr" "" "$(cat "$scratch_root/s.err")"

case_desc="skew: an unreadable stamp is named"
clone=$(skew_clone 1.0)
rc=$(skew_run "$clone" "$scratch_root/s.out" "$scratch_root/s.err")
assert_eq "stderr" "codeo: #9 was written by codeo 1.0, this is codeo $this_ver; its footprint may be read wrongly" "$(cat "$scratch_root/s.err")"

case_desc="skew: a newer stamp after an unclosed fence in an earlier file still warns once"
clone=$(SKEW_FENCE=1 skew_clone 99.0.0)
rc=$(skew_run "$clone" "$scratch_root/s.out" "$scratch_root/s.err")
assert_eq "exit" "$ref_rc" "$rc"
assert_eq "stdout" "$(cat "$scratch_root/ref.out")" "$(cat "$scratch_root/s.out")"
assert_eq "stderr" "$skew_line" "$(cat "$scratch_root/s.err")"

case_desc="skew: a development version warns about nothing"
clone=$(skew_clone 99.0.0)
jq '.version = "1.0.14-dev"' "$plugin_src/.claude-plugin/plugin.json" > "$plugin/.claude-plugin/plugin.json"
rc=$(skew_run "$clone" "$scratch_root/s.out" "$scratch_root/s.err")
cp "$plugin_src/.claude-plugin/plugin.json" "$plugin/.claude-plugin/plugin.json"
assert_eq "exit" "$ref_rc" "$rc"
assert_eq "stderr" "" "$(cat "$scratch_root/s.err")"

case_desc="inflight_unreadable: one overlap line, nothing on stdout, exit 1"
clone=$(scenario 'Clips/Endpoints/**')
git -C "$clone" remote set-url origin "$scratch_root/no-such-origin"
rc=0
(cd "$clone" && bash "$plugin/scripts/overlap.sh" 7 >"$scratch_root/u.out" 2>"$scratch_root/u.err") || rc=$?
assert_eq "exit" 1 "$rc"
assert_eq "stdout" "" "$(cat "$scratch_root/u.out")"
assert_eq "stderr lines" 1 "$(wc -l < "$scratch_root/u.err" | tr -d ' ')"
assert_contains "stderr" "overlap: cannot list the workflows in flight — cannot read origin — " "$(cat "$scratch_root/u.err")"

case_desc="skew: inflight's own warning stays hidden when the run succeeds (one line, from overlap)"
clone=$(skew_clone 99.0.0)
rc=$(skew_run "$clone" "$scratch_root/s.out" "$scratch_root/s.err")
assert_eq "exit" 0 "$rc"
assert_eq "stderr lines" 1 "$(wc -l < "$scratch_root/s.err" | tr -d ' ')"

case_desc="single_branch_clone_still_sees_other_workflows"
clone=$(scenario 'Clips/Endpoints/**')
git -C "$clone" config remote.origin.fetch '+refs/heads/main:refs/remotes/origin/main'
git -C "$clone" for-each-ref --format='%(refname)' refs/remotes/origin | grep -v '/main$' | xargs -r -n1 git -C "$clone" update-ref -d
want="9${tab}Clips/Endpoints/Health.cs
9${tab}exclusive:terraform"
assert_eq "lines" "$want" "$(run "$clone" 7)"

case_desc="overlap detects concurrent edits to .codeo/config.json and .codeo/overlays/*.md"
co_origin=$(mktemp -d "$scratch_root/origin-cfg.XXXXXX")
git -C "$co_origin" -c init.defaultBranch=main init -q
git -C "$co_origin" config gc.auto 0
git -C "$co_origin" config maintenance.auto false
git -C "$co_origin" config receive.autogc false
mkdir -p "$co_origin/.codeo/overlays"
printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}\n' > "$co_origin/.codeo/config.json"
printf 'base overlay\n' > "$co_origin/.codeo/overlays/qc.md"
git -C "$co_origin" add .codeo/config.json .codeo/overlays/qc.md
git -C "$co_origin" commit -q -m init
git -C "$co_origin" checkout -q -b feat/b
printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main","docsDir":"docs"}\n' > "$co_origin/.codeo/config.json"
printf 'b overlay\n' > "$co_origin/.codeo/overlays/qc.md"
git -C "$co_origin" add .codeo/config.json .codeo/overlays/qc.md
git -C "$co_origin" commit -q -m "b edits config and overlay"
plan "$co_origin" 9 '.codeo/config.json, .codeo/overlays/*.md' none
git -C "$co_origin" checkout -q main
git -C "$co_origin" checkout -q -b feat/a
printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main","plansDir":"docs/plans"}\n' > "$co_origin/.codeo/config.json"
printf 'a overlay\n' > "$co_origin/.codeo/overlays/qc.md"
git -C "$co_origin" add .codeo/config.json .codeo/overlays/qc.md
git -C "$co_origin" commit -q -m "a edits config and overlay"
plan "$co_origin" 7 '.codeo/config.json, .codeo/overlays/*.md' none
git -C "$co_origin" checkout -q main
co_clone=$(mktemp -d "$scratch_root/clone-cfg.XXXXXX")
git clone -q "$co_origin" "$co_clone"
git -C "$co_clone" checkout -q -b feat/a origin/feat/a
got_co=$(run "$co_clone" 7)
assert_contains "detects .codeo/config.json" "9${tab}.codeo/config.json" "$got_co"
assert_contains "detects .codeo/overlays/qc.md" "9${tab}.codeo/overlays/qc.md" "$got_co"
assert_contains "detects glob .codeo/overlays/*.md" "9${tab}glob:.codeo/overlays/*.md" "$got_co"
if grep -q '\.codeo/7/' <<<"$got_co" || grep -q '\.codeo/9/' <<<"$got_co"; then
    echo "FAIL: $case_desc — dossier paths leaked into overlap: [$got_co]"
    failures=$((failures + 1))
fi

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
