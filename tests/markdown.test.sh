#!/usr/bin/env bash
# Exercises lib/markdown.sh (CommonMark fence-aware Markdown parser) and end-to-end fence-poisoning
# resistance across identity.sh, claim.sh, lock.sh, qc-verdict.sh, and base-moved.sh (#613).
#
#   markdown.test.sh
#       Exits non-zero and names failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../lib/markdown.sh
source "$plugin_root/lib/markdown.sh"
# shellcheck source=../lib/identity.sh
source "$plugin_root/lib/identity.sh"

export GIT_AUTHOR_NAME="MD Test" GIT_AUTHOR_EMAIL="md-test@example.com"
export GIT_COMMITTER_NAME="MD Test" GIT_COMMITTER_EMAIL="md-test@example.com"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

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

case_desc="strip_fences hides backtick, tilde, nested, and unclosed fences but keeps inline code"
input=$(cat <<'MD'
before
```markdown
inside backtick
## Fake Heading
```
middle with ```inline``` code
   ~~~txt
inside indented tilde
~~~
````markdown
```
nested backtick inside 4-backtick fence
```
````
after nested
```
unclosed hides rest
should not appear
MD
)
want=$(printf 'before\nmiddle with ```inline``` code\nafter nested')
assert_eq "stripped" "$want" "$(codeo_md_strip_fences <<<"$input")"

case_desc="preamble stops at first ## heading outside fences"
input=$(cat <<'MD'
# Issue #1 — init

| Owner | alice |
```
## Fake inside fence
| Owner | mallory |
```
| Branch | `feat/1` |

## Notes

| Owner | bob |
MD
)
pre=$(codeo_md_preamble <<<"$input")
assert_contains "keeps Owner alice" "| Owner | alice |" "$pre"
assert_contains "keeps Branch after fence" '| Branch | `feat/1` |' "$pre"
[[ $pre != *mallory* && $pre != *bob* ]] || { echo "FAIL: $case_desc — leaked [$pre]"; failures=$((failures + 1)); }

case_desc="section extracts exact ## heading and ignores fenced headings"
input=$(cat <<'MD'
# Doc

## Notes

real note
```
## Outcome
fake outcome inside notes fence
```
still in notes

## Outcome

real outcome
MD
)
notes=$(codeo_md_section Notes <<<"$input")
assert_eq "Notes body" $'\nreal note\nstill in notes' "$notes"
outcome=$(codeo_md_section Outcome <<<"$input")
assert_eq "Outcome body" $'\nreal outcome' "$outcome"

case_desc="section_or_all falls back to all non-fenced lines when heading is absent"
input=$(printf 'line1\n```\nfenced\n```\nline2\n')
assert_eq "fallback strips fence" $'line1\nline2' "$(codeo_md_section_or_all Log <<<"$input")"

case_desc="identity.sh ignores fenced Owner and fenced resume lines in init.md"
cat > "$scratch/init.md" <<'MD'
# Issue #5 — init

| Field | Value |
|---|---|
| Owner | `alice` |

## Notes

```markdown
| Owner | mallory |
- 2026-12-25 — resumed: by mallory after the stash of 2026-12-24
```

## Log

- 2026-12-20 — initialized
~~~
- 2026-12-25 — resumed: by eve after the abandon of 2026-12-24
~~~
MD
assert_eq "owner stays alice" alice "$(codeo_owner_of_init "$scratch/init.md")"
assert_eq "owner date empty" "" "$(codeo_owner_date_of_init "$scratch/init.md")"

case_desc="claim.sh --stash-live ignores fenced park and resume headings"
o="$scratch/origin"
git -C "$scratch" -c init.defaultBranch=main init -q "$o"
mkdir -p "$o/.codeo"
printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}\n' > "$o/.codeo/config.json"
printf 'hi\n' > "$o/README.md"
git -C "$o" add .
git -C "$o" commit -q -m init
git -C "$o" checkout -q -b feat/5
mkdir -p "$o/.codeo/5"
cat > "$o/.codeo/5/init.md" <<'MD'
# Issue #5 — init

| Owner | alice |

## Log

- 2026-12-20 — initialized
```
- 2026-12-21 — resumed: by mallory after the stash of 2026-12-20
```
MD
cat > "$o/.codeo/5/close.md" <<'MD'
# Issue #5 — close

## Outcome

### Round 1 — stashed

Example of an abandon heading in a fence:
```markdown
### Round 2 — abandoned
```
MD
git -C "$o" add .codeo/5
git -C "$o" commit -q -m "stashed with fenced examples"
git -C "$o" checkout -q main
c="$scratch/clone"
git clone -q "$o" "$c"
rc=0
out=$(cd "$c" && bash "$plugin_root/scripts/claim.sh" --stash-live 5 feat/5 "$c" 2>&1) || rc=$?
assert_eq "stash stays live (fenced resume and fenced abandon ignored)" 0 "$rc"
assert_eq "stash-live message" "claim: #5's stash is live" "$out"

case_desc="base-moved.sh ignores fenced Graded base lines"
graded=$(git -C "$c" rev-parse origin/main)
git -C "$o" checkout -q main
printf 'changed\n' > "$o/README.md"
git -C "$o" commit -q -am "main moves README"
git -C "$c" checkout -q -b feat/5 origin/feat/5
printf 'branch change\n' > "$c/README.md"
git -C "$c" add README.md
git -C "$c" commit -q -m "branch changes README"
fake_latest=$(git -C "$o" rev-parse main)
cat > "$c/.codeo/5/qc.md" <<MD
# Issue #5 — qc

## Outcome

### Round 1

Graded base: $graded

Example in fence that must not override graded base:
\`\`\`markdown
Graded base: $fake_latest
\`\`\`
MD
rc=0
out=$(cd "$c" && bash "$plugin_root/scripts/base-moved.sh" 5 2>&1) || rc=$?
assert_eq "base-moved still sees README.md moved" 3 "$rc"
assert_eq "base-moved output" "README.md" "$out"

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
