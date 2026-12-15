#!/usr/bin/env bash
# Guards docs/quickstart.md, the quick start from a bare host to a running `codeo home`. Each case is a
# function named in the cases=( ... ) array.
#   sections       the "##" headings are the expected ones, in order
#   commands       every codeo line of a fenced bash or text block is accepted (never exit 2), at least eight
#   help           each `codeo <command>` the guide uses is a command `codeo --help` lists
#   install-line   the install line names the man page path and the codeo.1 URL
#   links          every relative link resolves, and its #anchor is a GitHub slug of a heading in the target
#
#   bash tests/quickstart.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo"
# shellcheck source=fixtures/help-harness.sh
source "$repo/tests/fixtures/help-harness.sh"

guide=docs/quickstart.md
case_name=""

fail() { h_fail "$case_name" "$1"; }

# prose <file>: the file without fenced code blocks, CRLF removed.
prose() { tr -d '\r' <"$1" | awk '/^```/ { f = !f; next } !f'; }

# slugs <file>: GitHub slugs of every heading of the file outside fences.
slugs() {
    prose "$1" | sed -n 's/^#\{1,6\} \(.*\)$/\1/p' |
        tr 'A-Z' 'a-z' | sed 's/[^a-z0-9 _-]//g; s/ /-/g' |
        awk '{ n = seen[$0]++; print (n ? $0 "-" n : $0) }'
}

# codeo_lines: every line of a fenced bash or text block of the guide that starts a codeo command,
# with <N> replaced by 12.
codeo_lines() {
    tr -d '\r' <"$guide" | awk '
        /^```/ { if (f) { f = 0 } else { f = ($0 ~ /^```(bash|text)[[:space:]]*$/) } next }
        f && /^(codeo|codeo-container\.sh|codeo-sandbox\.sh) / { print }' | sed 's/<N>/12/g'
}

case_the_guide_exists_with_its_sections() {
    [[ -f $guide ]] || { fail "$guide: No such file"; return 0; }
    local want got
    want=$'Contents\nBefore you start\n1. Prerequisites\n2. Log in\n3. Install the codeo command\n4. Start the home container\n5. Your first issue\nOr use a sandbox\nA home checkout on the host instead\nWhen something fails'
    got=$(prose "$guide" | sed -n 's/^## \(.*\)$/\1/p')
    [[ "$got" == "$want" ]] || fail "the ## headings are: $(tr '\n' '|' <<<"$got")"
    [[ "$(prose "$guide" | sed -n '1,/^## /p' | grep -c 'Status')" -ge 1 ]] || fail "no status banner before Contents"
}

case_every_codeo_command_is_accepted() {
    [[ -f $guide ]] || { fail "$guide: No such file"; return 0; }
    h_setup
    mkdir -p "$h_dir/codeo"
    local s n=0 line
    for s in codeo-container.sh codeo-sandbox.sh codeo-host.sh codeo-track.sh; do
        printf '#!/bin/bash\nexit 0\n' >"$h_dir/codeo/$s"
    done
    while IFS= read -r line; do
        n=$((n + 1))
        local -a words
        read -r -a words <<<"$line"
        case ${words[0]} in
            codeo) h_run "$repo/.devcontainer/codeo" "${words[@]:1}" ;;
            codeo-container.sh) h_run "$repo/.devcontainer/codeo-container.sh" "${words[@]:1}" ;;
            codeo-sandbox.sh) h_run "$repo/.sbx/codeo-sandbox.sh" "${words[@]:1}" ;;
        esac
        [[ "$h_status" -ne 2 ]] || fail "'$line' exits 2: $h_err"
    done < <(codeo_lines)
    ((n >= 8)) || fail "found $n codeo lines, want at least 8"
}

case_commands_are_in_help() {
    [[ -f $guide ]] || { fail "$guide: No such file"; return 0; }
    h_setup
    h_run "$repo/.devcontainer/codeo" --help
    local listed word
    listed=$(sed -n 's/^    \([a-z][a-z]*\)  .*/\1/p' <<<"$h_out")
    while IFS= read -r word; do
        grep -qxF -- "$word" <<<"$listed" || fail "codeo $word is not a command codeo --help lists"
    done < <(codeo_lines | awk '$1 == "codeo" && $2 !~ /^-/ { print $2 }' | sort -u)
}

case_install_line_matches_the_man_page_path() {
    [[ -f $guide ]] || { fail "$guide: No such file"; return 0; }
    local line
    line=$(grep -F 'curl -fsSL -o ~/.local/bin/codeo' "$guide" || true)
    [[ -n $line ]] || { fail "no install line"; return 0; }
    grep -qF -- '-o ~/.local/share/man/man1/codeo.1' <<<"$line" || fail "the install line does not write ~/.local/share/man/man1/codeo.1"
    grep -qF -- 'main/.devcontainer/codeo.1' <<<"$line" || fail "the install line does not fetch .devcontainer/codeo.1"
    [[ -f .devcontainer/codeo.1 ]] || fail ".devcontainer/codeo.1 does not exist"
    # chmod follows the codeo download and precedes the page download, so a page that cannot be fetched leaves codeo executable.
    grep -qF -- '/.devcontainer/codeo && chmod +x ~/.local/bin/codeo && curl -fsSL -o ~/.local/share/man/man1/codeo.1 ' <<<"$line" || fail "the install line does not chmod codeo before it fetches the page"
    if [[ $line == *codeo.1*"chmod +x"* ]]; then fail "the install line has chmod after the page download"; fi
    grep -qF -- 'codeo completion bash > ~/.local/share/bash-completion/completions/codeo' <<<"$line" || fail "the install line does not write the bash completion"
    grep -qF -- 'codeo completion zsh > ~/.local/share/zsh/site-functions/_codeo' <<<"$line" || fail "the install line does not write the zsh completion"
    [[ $line == *codeo.1*"codeo completion bash"*"codeo completion zsh"* ]] || fail "the install line writes the completions before the page or out of order"
    grep -qF -- '/codeo.1; ~/.local/bin/codeo completion bash > ' <<<"$line" || fail "the install line does not write the completions after a failed page fetch"
    grep -qF -- '/codeo && ~/.local/bin/codeo completion zsh > ' <<<"$line" || fail "the zsh completion does not follow the bash one with &&"
    grep -qF -- 'mkdir -p ~/.local/bin ~/.local/share/man/man1 ~/.local/share/bash-completion/completions ~/.local/share/zsh/site-functions && ' <<<"$line" || fail "the install line does not make the completion directories"
    grep -qF -- 'autoload -U compinit && compinit' "$guide" || fail "the quick start does not show the compinit line for zsh"
    grep -qF -- 'source ~/.local/share/bash-completion/completions/codeo' "$guide" || fail "the quick start does not give the bash source fallback"
}

case_the_clone_comes_after_its_heading() {
    [[ -f $guide ]] || { fail "$guide: No such file"; return 0; }
    local heading='## A home checkout on the host instead' h before
    h=$(grep -nxF -- "$heading" "$guide" | head -1 | cut -d: -f1 || true)
    [[ -n $h ]] || { fail "the guide has no '$heading' heading"; return 0; }
    before=$(head -n "$((h - 1))" "$guide")
    if grep -qE 'git clone .*~/codeo-home' <<<"$before"; then fail "a git clone of ~/codeo-home comes before '$heading'"; fi
    if grep -qF 'export CODEO_HOME_CLONE' <<<"$before"; then fail "export CODEO_HOME_CLONE comes before '$heading'"; fi
    grep -qE 'git clone .*~/codeo-home' "$guide" || fail "the guide never shows the home clone"
    grep -qF 'export CODEO_HOME_CLONE' "$guide" || fail "the guide never shows export CODEO_HOME_CLONE"
    if grep -qE '^\| `claude`' "$guide"; then fail "the prerequisites table still has a claude row"; fi
}

case_go_and_done_name_their_home_clone() {
    [[ -f $guide ]] || { fail "$guide: No such file"; return 0; }
    [[ -n $(codeo_lines | grep -E '^codeo (go|done) ' || true) ]] || return 0
    grep -qF 'CODEO_HOME_CLONE' "$guide" || fail "the guide uses codeo go or done but never names CODEO_HOME_CLONE"
    grep -qF '](../.devcontainer/README.md#starting-and-finishing-an-issue-with-one-command)' "$guide" ||
        fail "the guide does not link .devcontainer/README.md#starting-and-finishing-an-issue-with-one-command"
}

case_links_resolve() {
    [[ -f $guide ]] || { fail "$guide: No such file"; return 0; }
    local link file anchor n=0
    while IFS= read -r link; do
        [[ "$link" == http* || "$link" == mailto:* ]] && continue
        n=$((n + 1))
        file=${link%%#*}
        anchor=""
        [[ "$link" == *'#'* ]] && anchor=${link#*#}
        if [[ -z "$file" ]]; then file=$guide; else file=$(dirname "$guide")/$file; fi
        [[ -e "$file" ]] || { fail "$link: $file does not exist"; continue; }
        if [[ -n "$anchor" && -f "$file" && "$file" == *.md ]]; then
            grep -qxF -- "$anchor" <(slugs "$file") || fail "$link has no heading $anchor in $file"
        fi
    done < <(prose "$guide" | grep -o ']([^)]*)' | sed 's/^](//; s/)$//' | sort -u || true)
    ((n >= 4)) || fail "found $n relative links, want at least 4"
}

case_devcontainer_readme_describes_the_help() {
    local readme=.devcontainer/README.md needle h
    [[ -f $readme ]] || { fail "$readme: No such file"; return 0; }
    for needle in 'codeo help <command>' 'man codeo' '-o ~/.local/share/man/man1/codeo.1' 'main/.devcontainer/codeo.1' \
        CODEO_HOME CODEO_RAW_URL CODEO_REPO_URL CODEO_TRACK CODEO_CONTEXT CODEO_SBX CODEO_SBX_IMAGE CODEO_HOME_CLONE CODEO_CODE; do
        grep -qF -- "$needle" "$readme" || fail "$readme lacks '$needle'"
    done
    h=$(grep -nxF '### Help, exit codes and the manual' "$readme" | head -1 | cut -d: -f1 || true)
    if [[ -z $h ]]; then
        fail "$readme has no '### Help, exit codes and the manual' heading"
    else
        grep -qxF '```mermaid' <<<"$(tail -n +"$h" "$readme")" || fail "no mermaid block after the help heading"
    fi
    if grep -qxF '  codeo help                                                              show this help' "$readme"; then
        fail "$readme still quotes the whole codeo help list"
    fi
}

case_sbx_readme_names_the_help() {
    local f=.sbx/README.md needle
    for needle in 'codeo-sandbox.sh --help' 'Try'; do
        grep -qF -- "$needle" "$f" || fail "$f lacks '$needle'"
    done
}

case_container_templates_lists_the_man_page() {
    local f=docs/container-templates.md
    grep -qxF -- '- `.devcontainer/codeo.1`' "$f" || fail "$f has no managed-list line for .devcontainer/codeo.1"
    grep -qF -- '~/.local/share/man/man1/codeo.1' "$f" || fail "$f lacks the man page's install path"
}

case_home_checkout_mentions_the_man_page() {
    local f=docs/home-checkout.md
    grep -qF -- 'man page' "$f" || fail "$f does not mention the man page"
    grep -qF -- '](quickstart.md)' "$f" || fail "$f does not link the quick start"
}

case_release_checklist_moves_the_man_page_version() {
    local f=docs/release-checklist.md
    grep -qF -- 'codeo.1' "$f" || fail "$f does not name codeo.1"
    grep -qF -- '.TH' "$f" || fail "$f does not name the .TH line"
}

case_changelog_fragment_exists() {
    local out
    if out=$(bash tools/changelog.sh cat); then
        [[ $out == *'codeo(1)'* ]] || fail "changelog.sh cat does not include codeo(1)"
        grep -E -- '^- .*\(#233\)\.$' <<<"$out" >/dev/null || fail "changelog.sh cat has no entry ending (#233)."
    else
        fail "changelog.sh cat exits non-zero"
    fi
}

case_docs_do_not_describe_the_old_update() {
    local f s
    for s in 'fetches the five host scripts' 'and changes nothing when one fails' "the \`codeo\` command, its scripts and the project's" "four script downloads" "downloads its four scripts from"; do
        for f in README.md docs/container-templates.md docs/installing.md docs/setting-up.md docs/first-workflow.md docs/configuration.md docs/troubleshooting.md docs/uninstalling.md docs/updating.md; do
            if grep -qF -- "$s" "$f"; then fail "$f still says '$s'"; fi
        done
    done
}

case_docs_do_not_ask_for_a_second_update() {
    local f
    for f in docs/updating.md docs/quickstart.md .devcontainer/README.md; do
        if grep -qF -- 'a second time to install' "$f"; then fail "$f still asks for a second update ('a second time to install')"; fi
    done
    for f in docs/updating.md .devcontainer/README.md; do
        grep -qF -- 'man page' "$f" && grep -qF -- 'first `codeo` command' "$f" || fail "$f does not say the first codeo command installs the man page"
    done
}

case_go_needs_no_host_clone_and_no_host_claude() {
    local f=docs/quickstart.md
    if grep -qF 'needs only the' "$f"; then fail "$f still says 'needs only the'"; fi
    grep -qF 'no host clone' "$f" || fail "$f does not say go needs no host clone"
    grep -qF 'no host `claude`' "$f" || fail "$f does not say go needs no host claude"
    grep -qF '(#1-prerequisites)' "$f" || fail "$f does not link its prerequisites from the one-command paragraph"
}

cases=(
    case_the_guide_exists_with_its_sections
    case_every_codeo_command_is_accepted
    case_commands_are_in_help
    case_install_line_matches_the_man_page_path
    case_the_clone_comes_after_its_heading
    case_go_and_done_name_their_home_clone
    case_links_resolve
    case_go_needs_no_host_clone_and_no_host_claude
    case_devcontainer_readme_describes_the_help
    case_sbx_readme_names_the_help
    case_container_templates_lists_the_man_page
    case_home_checkout_mentions_the_man_page
    case_release_checklist_moves_the_man_page_version
    case_changelog_fragment_exists
    case_docs_do_not_describe_the_old_update
    case_docs_do_not_ask_for_a_second_update
)
for case_name in "${cases[@]}"; do "$case_name"; done
h_finish
