#!/usr/bin/env bash
# Pins /codeo:wiki: its front matter, the precedence sentence, the order in which it drives
# scripts/wiki.sh, the four rules, its two extension points (registry, doc, skill marker), the
# engine cue it prints, and this repository's overlay and switch.
#
#   bash tests/wiki-skill.test.sh
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
skill="$repo/skills/wiki/SKILL.md"
fail=0
check_fail() { printf 'FAIL %s\n' "$1"; fail=1; }

[[ -f $skill ]] || { check_fail "skills/wiki/SKILL.md does not exist"; exit 1; }
text=$(<"$skill")

# Front matter and the first body line.
fm=$(awk 'NR>1{if(/^---$/)exit;print}' "$skill")
[[ $(sed -n 1p "$skill") == '---' ]] || check_fail "no front matter"
grep -qxF 'name: wiki' <<<"$fm" || check_fail "front matter lacks name: wiki"
grep -qE '^description: .{40,}' <<<"$fm" || check_fail "front matter lacks a description"
grep -qxF 'model: sonnet' <<<"$fm" || check_fail "front matter lacks model: sonnet"
grep -qxF 'argument-hint: "[optional: --fresh to regenerate every page from nothing]"' <<<"$fm" || check_fail "front matter lacks the argument-hint"
desc=$(sed -n 's/^description: //p' <<<"$fm")
for needle in 'refresh the wiki' 'update the wiki' 'publish the wiki' 'agy' 'diff'; do
    [[ $desc == *"$needle"* ]] || check_fail "the description lacks: $needle"
done
precedence='Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.'
first=$(awk 'BEGIN{n=0} /^---$/{n++; next} n>=2 && NF{print; exit}' "$skill")
[[ $first == "$precedence" ]] || check_fail "the precedence sentence is not the first body line"

# The engine cue is the one the skill owns.
want='**Engine cue.** This skill has no review point. agy runs here only on the engineer'"'"'s yes at step 3, never on a cue in the invocation; if the engineer'"'"'s words ask for agy when invoking, say that agy is asked at step 3 and carry on.'
grep -qxF -- "$want" "$skill" || check_fail "the Engine cue line is not the one agy-cue.test.sh expects"

# Scripts are called one way only, and the skill names no script path outside that form.
# The one other form is step 4's direct sha256sum of the three scripts the detector itself relies on.
# (or the same three paths under shasum -a 256, which stands in for sha256sum where that is missing).
hash_form='(sha256sum|shasum -a 256) "\$\{CLAUDE_PLUGIN_ROOT\}/scripts/wiki\.sh" "\$\{CLAUDE_PLUGIN_ROOT\}/scripts/review\.sh" "\$\{CLAUDE_PLUGIN_ROOT\}/lib/env\.sh"'
strip_forms() { sed -E 's#bash "\$\{CLAUDE_PLUGIN_ROOT\}/scripts/[A-Za-z0-9_.-]+\.sh"##g; s#'"$hash_form"'##g'; }
stripped=$(strip_forms < "$skill")
# The allowance is exactly those forms: other scripts, other paths or another hasher stay visible to the check below.
for bad in 'shasum -a 256 "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" "${CLAUDE_PLUGIN_ROOT}/scripts/other.sh" "${CLAUDE_PLUGIN_ROOT}/lib/env.sh"' 'shasum -a 256 "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh"' 'sha1sum "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" "${CLAUDE_PLUGIN_ROOT}/scripts/review.sh" "${CLAUDE_PLUGIN_ROOT}/lib/env.sh"'; do
    grep -qE 'scripts/[A-Za-z0-9_.-]+\.sh' <<<"$(strip_forms <<<"$bad")" || check_fail "the hash-form allowance lets through: $bad"
done
grep -qE 'scripts/[A-Za-z0-9_.-]+\.sh' <<<"$(strip_forms <<<'shasum -a 256 "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" "${CLAUDE_PLUGIN_ROOT}/scripts/review.sh" "${CLAUDE_PLUGIN_ROOT}/lib/env.sh"')" && check_fail "the shasum form is not allowed" || true
! grep -qE 'scripts/[A-Za-z0-9_.-]+\.sh' <<<"$stripped" || check_fail "a script is named outside the bash \"\${CLAUDE_PLUGIN_ROOT}/scripts/...\" form"
grep -qF 'bash "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh"' "$skill" || check_fail "the skill does not call wiki.sh"

# The verbs, in the order the flow runs them. The steps are numbered 0 to 9.
step() { awk -v n="$1" '$0 ~ "^" n "\\. \\*\\*" {f=1; print; next} /^[0-9]+\. \*\*/{f=0} /^## /{f=0} f' "$skill"; }
for n in 0 1 2 3 4 5 6 7 8 9; do
    [[ -n $(step "$n") ]] || check_fail "step $n is missing"
done
s0=$(step 0) s1=$(step 1) s2=$(step 2) s3=$(step 3) s4=$(step 4) s5=$(step 5) s6=$(step 6) s7=$(step 7) s8=$(step 8) s9=$(step 9)
need() { # <step text> <label> <needle>...
    local body=$1 label=$2 n; shift 2
    for n in "$@"; do [[ $body == *"$n"* ]] || check_fail "$label lacks: $n"; done
}
need "$s0" "step 0" 'wiki.sh" settings' 'publish' '"wiki": {"publish": true}' '.codeo/config.json' '.codeo/active'
need "$s1" "step 1" 'wiki.sh" clone' 'mktemp -d' 'Exit 20'
# A failure at step 0 or 1 still has the scratch directories of the preamble to remove.
need "$s0" "step 0" 'go to step 9 and stop' 'go to step 9 and stop; no'
need "$s1" "step 1" 'go to step 9 and stop' 'exit 1'
[[ $s0 != *'and stop.'* || $s0 == *'step 9'* ]] || check_fail "step 0 stops without going to step 9"
[[ $(grep -o 'stop' <<<"$s1" | wc -l) -eq $(grep -o 'step 9 and stop' <<<"$s1" | wc -l) ]] || check_fail "step 1 stops somewhere without going to step 9"
need "$(step 6)" "step 6" 'moved or the wiki changed since it was cloned'
need "$(step 8)" "step 8" 'transient' 'non-fast-forward' 'fresh `/codeo:wiki`'
need "$(sed -n '/^## Tips/,$p' "$skill")" "the tips" 'transient cause' 'wiki moved'
need "$s2" "step 2" 'wiki.sh" stage' '--fresh' 'left out:'
need "$s3" "step 3" 'wiki.sh" manifest <stage>' 'Google' 'bytes' 'yes' 'no yes, no agy'
[[ $s3 != *'review.sh'* ]] || check_fail "step 3 builds the manifest itself; it must call wiki.sh manifest, not review.sh"
[[ $s3 != *'current-*.md'* ]] || check_fail "step 3 names a current-*.md glob; wiki.sh manifest builds the list"
need "$s4" "step 4" 'wiki.sh" generate' 'run_in_background' 'completion notice' 'review.agy.timeout' 'codeo: agy not run:' 'retry'
# agy is unconfined: what it could change outside its scratch copy is fingerprinted before generate and checked right after.
need "$s4" "step 4" 'wiki.sh" fingerprint <scratch>/fingerprint <stage>' 'wiki.sh" fingerprint-check --baseline-text "<the printed lines>" <stage>' 'Exit 22' 'stop' 'nothing is published'
# The detector is itself in agy's reach: the printed baseline stays in context and the scripts are hashed in the skill, before and after.
need "$s4" "step 4" 'shasum -a 256 "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" "${CLAUDE_PLUGIN_ROOT}/scripts/review.sh" "${CLAUDE_PLUGIN_ROOT}/lib/env.sh"' 'in place of `sha256sum` when' 'the digest line'
need "$s4" "step 4" 'keep the printed lines in context' 'sha256sum "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh" "${CLAUDE_PLUGIN_ROOT}/scripts/review.sh" "${CLAUDE_PLUGIN_ROOT}/lib/env.sh"' 'run that same hash command' 'compare the two outputs yourself'
need "$(sed -n '/^## Workflow/,/^The scripts/p' "$skill")" "the preamble" '`/codeo:close` runs these steps in place, its own role check stands in for this one'
need "$s5" "step 5" 'wiki.sh" check' 'pages.json' 'Exit 14'
need "$s6" "step 6" 'wiki.sh" diff' 'wiki: no change'
need "$s7" "step 7" 'source-' 'do not support' 'page' 'never edits'
need "$s8" "step 8" 'wiki.sh" publish' '--confirmed' 'Exit 21' 'regenerate' 'discard' 'pages.md'
need "$s9" "step 9" 'wiki.sh" clean' 'one line'
pos() { grep -nF -- "$1" "$skill" | head -1 | cut -d: -f1; }
prev=0
for needle in 'wiki.sh" settings' 'wiki.sh" clone' 'wiki.sh" stage' 'wiki.sh" manifest <stage>' 'wiki.sh" generate' 'wiki.sh" check' 'wiki.sh" diff' 'wiki.sh" publish' 'wiki.sh" clean'; do
    p=$(pos "$needle")
    [[ -n $p ]] || { check_fail "the skill never names: $needle"; continue; }
    ((p > prev)) || check_fail "$needle is out of order (line $p, after line $prev)"
    prev=$p
done
# Every exit is covered: one general sentence, and the named cases.
need "$text" "the skill" 'not handled by its own step' ' — run /codeo:wiki to retry' 'lines pass through as printed'
need "$s2" "step 2" 'stage` fails'
need "$s5" "step 5" 'other than 14'
need "$s6" "step 6" 'Exit 3' 'other than 14 and 3'
[[ $s6 != *'Exit 1,'* ]] || check_fail "step 6 still reads exit 1 as no change"
need "$s8" "step 8" 'Exit 21 has two forms' 'the outcome is unknown' 'never offer a retry of `publish`' 'check the wiki on GitHub' 'Otherwise the push was refused'
need "$(step 6)" "step 6" 'followed by the retry suffix'
need "$s8" "step 8" 'publish` exit 3' 'nothing to push' 'exit 2' 'exit 1' 'cannot commit'
# The manifest is wiki.sh's, the list generate sends, and never pages.json.
[[ $s3 != *'<stage>/pages.json'* ]] || check_fail "step 3 names pages.json among the manifest files"
# The scratch directories: clone, stage and scratch are each their own mktemp -d, siblings under $TMPDIR, so wiki.sh clean takes each.
pre=$(awk '/^## Workflow/{f=1} /^0\. \*\*/{f=0} f' "$skill")
need "$pre" "the preamble" '`<clone>`, `<stage>` and `<scratch>`' 'each its own `mktemp -d`' 'only the log files'
[[ $pre != *'in it a `clone`'* ]] || check_fail "the preamble makes clone and stage inside <scratch>; wiki.sh clean refuses a directory not directly under TMPDIR"
need "$s9" "step 9" 'clean <scratch>'
need "$s9" "step 9" 'clean <fresh>'
# agy is unconfined: diff and publish run on a clone made after generate, never on the one agy could reach.
need "$pre" "the preamble" '`<fresh>`' 'nothing is ever diffed or published from it'
need "$s6" "step 6" 'wiki.sh" clone <fresh>' 'wiki.sh" diff <stage>/pages.json <fresh> --out <scratch>/wiki.diff' 'leave `<clone>` alone'
[[ $s6 != *'<clone>`.'*'diff <stage>/pages.json <clone>'* ]] || check_fail "step 6 still diffs the clone agy could reach"
[[ $s8 != *'publish <clone>'* ]] || check_fail "step 8 publishes the clone agy could reach"
need "$s7" "step 7" '<scratch>/wiki.diff' 'whole of' 'before asking'
need "$s8" "step 8" 'publish <fresh> --confirmed --tree <id>'
need "$s6" "step 6" 'Every `note:` line' 'shown to the engineer'
need "$s7" "step 7" 'every `note:` line'
need "$s4" "step 4" 'do not edit the checkout while it runs' "reads as agy's change"
# L1: step 4 is an explicit order, and both baselines precede the launch of agy.
need "$s4" "step 4" 'Take both baselines before agy starts; a baseline taken after it started cannot show what agy did first.'
[[ $(sed -n 1p <<<"$s4") == *'Take both baselines before agy starts; a baseline taken after it started cannot show what agy did first.'* ]] || check_fail "step 4 does not say it in its first sentence"
[[ $(grep -c 'Take both baselines before agy starts' <<<"$s4") -eq 1 ]] || check_fail "step 4 does not say it exactly once"
line_of() { grep -nF -- "$1" <<<"$s4" | head -1 | cut -d: -f1; }
l_fp=$(line_of 'wiki.sh" fingerprint <scratch>/fingerprint <stage>')
l_hash=$(line_of 'sha256sum "${CLAUDE_PLUGIN_ROOT}/scripts/wiki.sh"')
l_gen=$(line_of 'wiki.sh" generate <stage>')
l_chk=$(line_of 'wiki.sh" fingerprint-check')
for v in "$l_fp" "$l_hash" "$l_gen" "$l_chk"; do [[ -n $v ]] || check_fail "step 4 lacks one of fingerprint, the hash, generate, fingerprint-check"; done
if [[ -n $l_fp && -n $l_hash && -n $l_gen && -n $l_chk ]]; then
    ((l_fp < l_gen)) || check_fail "step 4 names fingerprint after generate"
    ((l_hash < l_gen)) || check_fail "step 4 names the hash command after generate"
    ((l_chk > l_gen)) || check_fail "step 4 names fingerprint-check before generate"
    ((l_fp < l_hash)) || check_fail "step 4 takes the hash before the fingerprint"
fi
for n in 1 2 3 4 5 6; do
    [[ $(grep -cE "^   +$n\. " <<<"$s4") -eq 1 ]] || check_fail "step 4 has no numbered item $n on its own line"
done
n_gen=$(grep -nE '^   +3\. ' <<<"$s4" | head -1 | cut -d: -f1)
[[ -n $n_gen && -n $l_gen && $n_gen -le $l_gen ]] || check_fail "numbered item 3 is not where generate starts"
need "$s4" "step 4" 'in the background' 'redirected to files in `<scratch>`' 'never poll or sleep'
# L5: the retry suffix names the home checkout when /codeo:close drives the steps.
need "$pre" "the preamble" 'run /codeo:wiki to retry` when run by hand' 'run /codeo:wiki from the home checkout to retry` when driven from `/codeo:close`'
need "$s6" "step 6" 'tree: <id>'
# One line for an agy failure: step 4 prints it, step 9 does not print it again.
need "$s4" "step 4" 'print it, once, here'
need "$s9" "step 9" 'not printed again' 'line step 4 printed'
[[ $s9 != *"the failure's \`codeo:\` line"* ]] || check_fail "step 9 prints the failure line again"

# Guidance cannot be read as a page name by check.
need "$s8" "step 8" '## Guidance for this regeneration' 'a hyphen and a space'
# Only one step pushes.
[[ $(grep -c -- 'git push' "$skill") -eq 0 ]] || check_fail "the skill names git push; only wiki.sh publish pushes"
grep -qF 'wiki.sh" publish' <<<"$s1$s2$s3$s4$s5$s6$s7" && check_fail "publish is named before step 8"

# Rules.
for r in 01 02 03 04 05; do
    [[ $(grep -oF "<!-- rule: wiki-$r -->" "$skill" | wc -l) -eq 1 ]] || check_fail "rule marker wiki-$r does not appear exactly once"
done
rule() { grep -F -A4 -- "<!-- rule: wiki-$1 -->" "$skill" | tail -n +2; }
r1=$(rule 01) r2=$(rule 02) r3=$(rule 03) r4=$(rule 04) r5=$(rule 05)
need "$r1" "rule wiki-01" 'yes' 'cue' 'no agy call'
need "$r2" "rule wiki-02" 'never edits' 'generated page' 'clone'
need "$r3" "rule wiki-03" 'after the diff was shown' '--confirmed' 'nothing else pushes'
need "$r4" "rule wiki-04" 'one `codeo:` line' 'run /codeo:wiki to retry'
need "$r5" "rule wiki-05" "The engineer's words do not lift it"

# Role guard, no lock, hand-off, non-goals.
need "$text" "the skill" '## Hand-off' '## Non-goals' '## Tips' 'overlay.sh" wiki role-guard' 'pages' 'wiki.sh' 'outside the workflow lock' 'changes neither the working tree nor any branch' 'remote-tracking ref'
! grep -qE 'git (commit|push|checkout|switch)' <<<"$text" || check_fail "the skill names a git write"

# Extension points: registry, doc and marker.
for p in role-guard pages; do
    awk -F'\t' -v p="$p" '$1=="wiki" && $2==p{f=1} END{exit !f}' "$repo/lib/extension-points.tsv" || check_fail "wiki/$p is not in lib/extension-points.tsv"
    grep -qxF "### wiki/$p" "$repo/docs/extension-points.md" || check_fail "docs/extension-points.md has no ### wiki/$p"
    [[ $(grep -oF "<!-- point: wiki/$p -->" "$skill" | wc -l) -eq 1 ]] || check_fail "the skill does not carry <!-- point: wiki/$p --> once"
done
grep -qF 'lib/wiki/default-pages.txt' "$repo/docs/extension-points.md" || check_fail "docs/extension-points.md does not name lib/wiki/default-pages.txt"

# This repository's overlay and switch.
overlay="$repo/.codeo/overlays/wiki.md"
[[ -f $overlay ]] || check_fail "no .codeo/overlays/wiki.md"
guard=$(bash "$repo/scripts/overlay.sh" wiki role-guard 2>&1) || check_fail "overlay.sh wiki role-guard failed: $guard"
[[ $guard == *'role.sh --check wiki'* ]] || check_fail "the role-guard overlay does not run role.sh --check wiki"
pages=$(bash "$repo/scripts/overlay.sh" wiki pages 2>&1) || check_fail "overlay.sh wiki pages failed: $pages"
[[ $(grep -c . <<<"$pages") -eq 7 ]] || check_fail "the pages overlay is not seven lines: $pages"
names=$(sed -n 's/^\([A-Za-z_-]*\): .*/\1/p' <<<"$pages" | paste -sd' ')
[[ $names == 'Home Getting-started Skills Codeo-command Troubleshooting Configuration _Sidebar' ]] || check_fail "the pages overlay names: $names"
[[ $(jq -c '.wiki' "$repo/.codeo/config.json") == '{"publish":true}' ]] || check_fail ".codeo/config.json does not set wiki.publish true"
home=$(CODEO_PLUGIN_ROOT="$repo" bash "$repo/scripts/wiki.sh" settings 2>&1) || true
grep -qxF 'publish=true' <<<"$home" || check_fail "wiki.sh settings does not say publish=true here: $home"

[[ $fail -eq 0 ]] || exit 1
echo "all cases passed"
