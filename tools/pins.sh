#!/usr/bin/env bash
# Checks the pins of the dev container image: the nine ARG lines (the base image digest, the gh key fingerprints, and the
# Claude Code and agy downloads with their checksums) that the three Dockerfiles hold, and the nine more that only the
# example holds (the .NET SDK, kubectl, the NodeSource and Docker key fingerprints, and the Playwright version). This repository only, not part of
# the shipped plugin scripts. Run it from any directory; it works at the repository root, or at PINS_ROOT when that is set.
# Needs bash 4.3 or later; refresh also needs curl, jq, gpg and sha256sum (or shasum).
#
#   pins.sh check
#       Read-only; a text lint, not a Dockerfile or shell parser. Also checks GitHub Actions SHA pins in
#       .github/workflows/*.yml and templates/workflows/*.yml and obra/superpowers tag/SHA pins in install.sh
#       and .devcontainer/scripts/plugins.sh when those paths exist under PINS_ROOT. For each of templates/containers/.devcontainer/Dockerfile,
#       .devcontainer/Dockerfile and examples/csharp-angular/.devcontainer/Dockerfile it requires:
#         - all nine pins present once and well formed, and the three files agreeing on every value;
#         - the first FROM is "FROM ubuntu:<tag>@${UBUNTU_DIGEST}", and the three files carry the same <tag>;
#         - every later FROM, the toolchain section included, names @sha256:<64 hex> or @${NAME}, except FROM scratch and a
#           FROM of a stage defined earlier with AS (flags such as --platform and a trailing AS name are ignored);
#       and, in every RUN and ADD of the file, the Project toolchain section included:
#         - a RUN (an ONBUILD RUN and an ONBUILD ADD are read like RUN and ADD) is judged command by command, cut at &&, ||, ;
#           and |: every download (curl or wget as a command word, path-qualified or not; a URL is not one) must be followed
#           by its own check (sha256sum -c, sha512sum -c or gpg --show-keys, as a command, not as text) before the next
#           download and before the RUN ends, so a second download in a RUN that checks only one is refused; a download
#           inside the check's own command (sha256sum -c <(curl ...)) is refused; the first command after a download must
#           be its check (or an echo or printf piped straight into one), so a download that is run or unpacked first is
#           refused; and a check (sha256sum or sha512sum, also spelled --check) followed by ||, |, & or ;, or negated by !
#           (on the check, on the echo or printf piped into it, or on a { ( if or then before them), is refused since it
#           cannot fail the build (a RUN is sh -c with no -e and no pipefail); a ; that closes a group or an if (; } ; ) ; fi)
#           is allowed and what follows the group is judged in its place, so { ... ; } || true is refused; after the check,
#           the group depth and group-kind stack are tracked: closers ) } fi done count wherever they stand unquoted (also
#           glued to a redirection, } >f, fi>f, done<f), and openers ( { if while until for only where an unquoted command
#           word stands (the first word of a stage, or after then, else, elif, do, ! or another opener), so echo if or
#           printf "(%s" opens nothing, plus unquoted or double-quoted $(; never below 0; single-quoted '...', $'...',
#           double-quoted "..." (outside $(...)) and backslash-escaped characters do not split stages or open groups, so a
#           quoted "; else", "| if", "$(" or "\$(" cannot hide a later ||, & or ;, and else/elif only ends a branch when
#           the enclosing group is an if; a ||, a lone & or a ; at the check's group depth or lower (the lowest depth
#           reached since the check) is refused whatever follows it, && included, while one inside a group opened after the
#           check is allowed (check && { x ; y ; } is fine; check && x || true && agy --version is refused, so the agy RUN
#           groups its || true); 2>&1, >&N and <&N after apt-get install are redirections, skipped, not taken for a lone &,
#           while &>file is a lone & as in dash; a ; before then or do is not a hand-over, so a check in an
#           if, while or until condition is refused; a check at the end of a loop body (; done) is refused, since a loop's status is its
#           last pass's; a gpg --show-keys whose output is piped on is allowed, a || directly after it is not, and the same
#           RUN must follow it (before any next download) with a fingerprint comparison ([ / test / [[ with = or != and a
#           variable) that can fail the build (a bare echo of the pin variable is refused);
#         - a download piped on to a shell, through any chain (tee, env, sudo, a path-qualified shell), is refused;
#         - an ADD of an http://, https://, git://, ssh:// or user@host: source (also in quotes), or of a source that starts with
#           $ (a variable is not read), is refused unless its flags hold --checksum=sha256:<64 hex> (bare or quoted around
#           the flag or its value): it is a second download nothing else checks. ADD of a local file and COPY are never refused.
#       What it cannot see: case ... esac after a check is refused because of its ;; ; an unquoted opener inside an echo's
#       here-document counts as a group opener and can hide a later ; or ||; wget -qO- URL | sha256sum -c - is taken as a
#       check; a check behind a case branch label (a) sha256sum -c ...) is not a command word and does not count; sudo with
#       options before a shell (| sudo -u root bash) is not seen as a shell; an indented FROM and the JSON form of ADD are
#       not read; any stage that holds curl or wget as a word, such as "which curl" or "ls /usr/bin/curl", is judged a
#       download; a RUN heredoc (RUN <<EOT) body is not read; COPY --from=<image> without a digest is not read; gpg
#       --show-keys verifies nothing by itself (this lint checks for a following comparison in text, not by running gpg; the
#       shipped gh RUN compares the fingerprints it prints, which tests/image-verify.test.sh runs); a download piped through
#       "tee file" before its check is refused though it works (a check inside the body of an if is allowed); a check inside
#       an echo "$(...)" counts as a check though echo always succeeds; a missing "# ---- End project toolchain" line is a
#       fault.
#         - every RUN stage whose command word is npx (path-qualified or not) names its package with @<x.y.z> or @${NAME}
#           once its -options (--yes, -y) are skipped; npx with no pinned version is refused, as it runs whatever is newest;
#       and, in the example's Dockerfile only, the nine toolchain pins (EXAMPLE_PIN_NAMES: the .NET SDK version and its two
#       SHA512s, the NodeSource and Docker apt key fingerprints, kubectl's version and two SHA256s, the Playwright version),
#       each present once, well formed and used (${NAME} appears on some line besides its own ARG).
#       Limits of the npx and use rules: "sudo npx pkg" is not recognised as npx; a ${NAME} mentioned in a comment counts as
#       a use; and "npx -p <pkg> <bin>" is refused conservatively, since the first non-option word is taken as the package.
#       Prints one "pins: <path>: <what is wrong>" line per fault; prints nothing when all is well.
#   pins.sh refresh [--accept-key]
#       Network. Reads every pin from its vendor (the registry digest of the template's ubuntu tag, the Claude Code and agy
#       manifests, the gh keyring) and, for the example only, the .NET SDK version and its SHA512s (Microsoft's release
#       metadata), kubectl's version and SHA256s (dl.k8s.io), the Playwright version (the npm registry) and the Docker and
#       NodeSource apt keyrings' fingerprints; checks all of them first, and only then rewrites the Dockerfiles (the
#       example's own pins in the example only). Prints one line per pin, the nine first, then the example's nine:
#       "pins: <NAME> unchanged" or "pins: <NAME> <old> -> <new>" (with "CHANGED under the same version" for a
#       checksum that moved under an unmoved version). A changed apt key set (gh's, NodeSource's or Docker's) stops with exit 1
#       and writes nothing unless --accept-key is given; each changed set is printed with "pins: the <NAME> changed".
#
# PINS_ROOT names the repository root (default: the parent of this script's directory); tests set it to a scratch copy.
# Exit codes: 0 ok, 1 a fault found, 2 a bad call (a "usage: pins.sh ..." line on stderr).
set -euo pipefail

PINS_ROOT=${PINS_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}

readonly PIN_NAMES=(UBUNTU_DIGEST GH_APT_FINGERPRINTS CLAUDE_VERSION CLAUDE_SHA256_AMD64 CLAUDE_SHA256_ARM64
    AGY_URL_AMD64 AGY_SHA512_AMD64 AGY_URL_ARM64 AGY_SHA512_ARM64)

# The nine pins only the example's Project toolchain section holds (the template and codeo's own Dockerfile have none of them).
readonly EXAMPLE_PIN_NAMES=(DOTNET_SDK_VERSION DOTNET_SHA512_AMD64 DOTNET_SHA512_ARM64 NODESOURCE_APT_FINGERPRINTS
    DOCKER_APT_FINGERPRINTS KUBECTL_VERSION KUBECTL_SHA256_AMD64 KUBECTL_SHA256_ARM64 PLAYWRIGHT_VERSION)

usage_error() { echo "usage: pins.sh check | refresh [--accept-key]" >&2; exit 2; }

# The three Dockerfiles, relative to PINS_ROOT, the template first.
pin_files() {
    printf '%s\n' templates/containers/.devcontainer/Dockerfile .devcontainer/Dockerfile \
        examples/csharp-angular/.devcontainer/Dockerfile
}

# The example's Dockerfile, relative to PINS_ROOT.
example_file() { echo examples/csharp-angular/.devcontainer/Dockerfile; }

# pin_value <file> <NAME>: prints the value of the one "ARG NAME=" line; returns 1 when there are none or more than one.
pin_value() {
    local file=$1 name=$2 lines
    lines=$(grep -E "^ARG ${name}=" "$file" || true)
    [[ -n $lines && $lines != *$'\n'* ]] || return 1
    printf '%s\n' "${lines#ARG "${name}"=}"
}

# pin_ok <NAME> <value>: the format rule for each pin.
pin_ok() {
    local name=$1 value=$2 sorted
    case "$name" in
        UBUNTU_DIGEST) [[ $value =~ ^sha256:[0-9a-f]{64}$ ]] ;;
        GH_APT_FINGERPRINTS|NODESOURCE_APT_FINGERPRINTS|DOCKER_APT_FINGERPRINTS)
            [[ $value =~ ^[0-9A-F]{40}(,[0-9A-F]{40})*$ ]] || return 1
            sorted=$(printf '%s\n' "${value//,/$'\n'}" | LC_ALL=C sort -u | paste -sd,)
            [[ $sorted == "$value" ]] ;;
        CLAUDE_VERSION|DOTNET_SDK_VERSION|PLAYWRIGHT_VERSION) [[ $value =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ;;
        KUBECTL_VERSION) [[ $value =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] ;;
        CLAUDE_SHA256_*|KUBECTL_SHA256_*) [[ $value =~ ^[0-9a-f]{64}$ ]] ;;
        AGY_SHA512_*|DOTNET_SHA512_*) [[ $value =~ ^[0-9a-f]{128}$ ]] ;;
        AGY_URL_*) [[ $value =~ ^https://storage\.googleapis\.com/antigravity-public/[^[:space:]]+$ ]] ;;
        *) return 1 ;;
    esac
}

# key_fingerprints: reads "gpg --show-keys --with-colons" output on stdin and prints the fingerprint of each primary key,
# not of its subkeys. This awk program is the one the template Dockerfile runs; tests/pins.test.sh compares the two.
key_fingerprints() { awk -F: '$1=="pub"{n=1} $1=="fpr"&&n{print $10;n=0}'; }

faults=0
fault() { echo "pins: $1: $2"; faults=$((faults + 1)); }

# lead_strip <stage>: sets LEAD to the stage without its leading shell glue: then, else, do, {, (, a ( glued to the command word, !, a NAME= assignment
# prefix and a "$( or $( opener. What is left starts with the command word.
LEAD=""
lead_strip() {
    local s=$1 w rest q1="\"\$(" q2="\$("
    while :; do
        s=${s#"${s%%[![:space:]]*}"}
        read -r w rest <<<"$s" || true
        case "$w" in
            then|else|do|'{'|'('|'!') s=$rest; continue ;;
        esac
        if [[ $w == '('[!'(']* ]]; then s=${s#'('}; continue; fi
        if [[ $w =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; then
            s=${s#*=}
            if [[ $s == "$q1"* ]]; then s=${s#"$q1"}; elif [[ $s == "$q2"* ]]; then s=${s#"$q2"}
            else read -r w rest <<<"$s" || true; s=$rest; fi
            continue
        fi
        if [[ $s == "$q1"* ]]; then s=${s#"$q1"}; continue; fi
        if [[ $s == "$q2"* ]]; then s=${s#"$q2"}; continue; fi
        break
    done
    LEAD=$s
}

# is_check <stage>: a command that checks a download: sha256sum or sha512sum with -c, or gpg with --show-keys.
is_check() {
    local w rest
    lead_strip "$1"
    read -r w rest <<<"$LEAD" || true
    case "$w" in
        sha256sum|sha512sum) [[ " $rest " == *" -c "* || " $rest " == *" --check "* ]] ;;
        gpg) [[ " $rest " == *" --show-keys "* ]] ;;
        *) return 1 ;;
    esac
}

# is_shell <stage>: the command word, after sudo, env and its NAME= words, exec, command, time and nice, is a shell.
is_shell() {
    local s=$1 w rest stripped=0
    while :; do
        read -r w rest <<<"$s" || true
        case "$w" in
            sudo|env|exec|command|time|nice) s=$rest; stripped=1; continue ;;
        esac
        if [[ $w =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; then s=$rest; continue; fi
        if [[ $stripped -eq 1 && $w == -* ]]; then s=$rest; continue; fi
        break
    done
    case "${w##*/}" in sh|bash|dash|zsh|ash|ksh) return 0 ;; *) return 1 ;; esac
}

# has_bang <stage>: true when the stage starts with ! once any group opener ({, (, if, then, do, else, elif, while, until) is stripped.
has_bang() {
    local s=$1
    while :; do
        s=${s#"${s%%[![:space:]]*}"}
        case $s in
            '!'*) return 0 ;;
            '{'* | '('*) s=${s:1} ;;
            if[[:space:]]* | then[[:space:]]* | do[[:space:]]* | else[[:space:]]* | elif[[:space:]]* | while[[:space:]]* | until[[:space:]]*) s=${s#* } ;;
            *) return 1 ;;
        esac
    done
}

# group_depth <unquoted-stage> <depth> <gstack>: sets d and gstack to the group depth and group-kind stack ("I" for if,
# "O" for any other group) after <unquoted-stage>, given the values before it. The caller has already replaced quoted
# strings and backslash-escaped spans with Q and unquoted/double-quoted $( with \x01. Closers count wherever they stand:
# ) and the words } fi done, also glued to a redirection (a < or > ends a word, so done</list is done). Openers count only
# where a command word stands: the first word of the stage, or after a leading then, else, elif, do or !, or after an
# opener. There if, while, until, { and ( open a group and keep the position (a command follows), for opens one and ends
# it; any other word ends it, so echo if, echo { and printf "(%s" open nothing. \x01 ($( ) opens a group anywhere and a
# command follows it. Depth never goes below 0, so a stray closer cannot excuse a later || or &. d and gstack are the
# caller's variables (check_run's); words are split with read -ra, so a stage is never globbed.
group_depth() {
    local t=$1 w ws=() cmd=1 open=$'\x01'
    d=$2
    gstack=$3
    t=${t//\(/ ( }
    t=${t//\)/ ) }
    t=${t//</ < }
    t=${t//>/ > }
    read -ra ws <<<"$t" || true
    for w in ${ws[@]+"${ws[@]}"}; do
        case $w in
            "$open") d=$((d + 1)); gstack+="O"; cmd=1 ;;
            if) if [[ $cmd -eq 1 ]]; then d=$((d + 1)); gstack+="I"; fi ;;
            while | until | '{' | '(') if [[ $cmd -eq 1 ]]; then d=$((d + 1)); gstack+="O"; fi ;;
            for) if [[ $cmd -eq 1 ]]; then d=$((d + 1)); gstack+="O"; fi; cmd=0 ;;
            then | else | elif | do | '!') ;;
            ')' | '}' | fi | done)
                if [[ $d -gt 0 ]]; then
                    d=$((d - 1))
                    gstack=${gstack%?}
                fi ;;
            *) cmd=0 ;;
        esac
    done
}

# check_run <rel> <start-line> <instruction>: judges one RUN instruction command by command. It is a text lint, not a
# shell parser: it tracks single quotes, $'...', double quotes (entering fresh unquoted mode inside $(...)) and backslash
# escapes while cutting at unquoted &&, ||, ;, | and &. A download (curl or wget as a command word, path-qualified or not;
# a URL is not one) must be followed by a check before the next download and before the instruction ends; a download piped
# on to a shell, through any chain, is refused.
check_run() {
    local rel=$1 start=$2 text=$3
    local run_re='(^|[[:space:]"'\''(`=\\])(/[^[:space:]"'\'']*/)?(curl|wget)([^[:alnum:]_.-]|$)'
    local apt_re='(apt-get|apt)[[:space:]]+install([^;&|)]|[0-9]*[<>]&[0-9-]*)*' url_re='[A-Za-z][A-Za-z0-9+.-]*://[^[:space:])"'\'';&|]*'
    local stages=() seps=() cur="" cur_unq="" sep="" i c two pending=0 piped=0 used=0 k stage w rest nxt j e m bad min sib dd d=0
    local depth=() gstack="" gstacks=() q="" ctx="" in_qword=0 top="" open=$'\x01' bs=$'\\' sub="\$("
    local hand_re='^[[:space:]]*(\}|\)|fi([[:space:])}<>]|$))'
    while [[ $text =~ $apt_re ]]; do text=${text/"${BASH_REMATCH[0]}"/ }; done
    while [[ $text =~ $url_re ]]; do text=${text/"${BASH_REMATCH[0]}"/URL}; done
    for ((i = 0; i < ${#text}; i++)); do
        c=${text:i:1} two=${text:i:2}
        if [[ $q == "'" ]]; then
            cur+=$c
            [[ $c == "'" ]] && q=""
        elif [[ $q == "C" ]]; then
            if [[ $c == "$bs" && $((i + 1)) -lt ${#text} ]]; then
                cur+=$two; i=$((i + 1))
            else
                cur+=$c
                [[ $c == "'" ]] && q=""
            fi
        elif [[ $q == '"' ]]; then
            if [[ $c == "$bs" && $((i + 1)) -lt ${#text} ]]; then
                cur+=$two; i=$((i + 1))
            elif [[ $two == "$sub" ]]; then
                cur+=$two; cur_unq+=" $open "; ctx+="D"; q=""; in_qword=0; i=$((i + 1))
            elif [[ $c == '"' ]]; then
                cur+=$c; q=""
            else
                cur+=$c
            fi
        else
            if [[ $c == "$bs" && $((i + 1)) -lt ${#text} ]]; then
                cur+=$two
                if [[ $in_qword -eq 0 ]]; then cur_unq+="Q"; in_qword=1; fi
                i=$((i + 1))
            elif [[ $two == "\$'" ]]; then
                cur+=$two; q="C"
                if [[ $in_qword -eq 0 ]]; then cur_unq+="Q"; in_qword=1; fi
                i=$((i + 1))
            elif [[ $c == "'" ]]; then
                cur+=$c; q="'"
                if [[ $in_qword -eq 0 ]]; then cur_unq+="Q"; in_qword=1; fi
            elif [[ $c == '"' ]]; then
                cur+=$c; q='"'
                if [[ $in_qword -eq 0 ]]; then cur_unq+="Q"; in_qword=1; fi
            elif [[ $two == "$sub" ]]; then
                cur+=$two; cur_unq+=" $open "; ctx+="U"; in_qword=0; i=$((i + 1))
            elif [[ $c == '(' && -n $ctx ]]; then
                cur+=$c; cur_unq+=$c; ctx+="P"; in_qword=0
            elif [[ $c == ')' && -n $ctx ]]; then
                cur+=$c; cur_unq+=$c; in_qword=0
                top=${ctx:${#ctx}-1:1}
                ctx=${ctx%?}
                [[ $top == D ]] && q='"'
            elif [[ $two == '&&' || $two == '||' ]]; then
                stages+=("$cur"); seps+=("$sep"); group_depth "$cur_unq" "$d" "$gstack"; depth+=("$d"); gstacks+=("$gstack")
                cur="" cur_unq="" sep=$two in_qword=0; i=$((i + 1))
            elif [[ $c == ';' || $c == '|' ]] ||
                [[ $c == '&' && ( $i -eq 0 || ${text:i-1:1} != [\<\>] ) ]]; then
                stages+=("$cur"); seps+=("$sep"); group_depth "$cur_unq" "$d" "$gstack"; depth+=("$d"); gstacks+=("$gstack")
                cur="" cur_unq="" sep=$c in_qword=0
            else
                cur+=$c; cur_unq+=$c
                case $c in
                    ' '|$'\t'|$'\n'|'('|')'|'<'|'>') in_qword=0 ;;
                esac
            fi
        fi
    done
    stages+=("$cur"); seps+=("$sep"); group_depth "$cur_unq" "$d" "$gstack"; depth+=("$d"); gstacks+=("$gstack")
    for k in "${!stages[@]}"; do
        stage=${stages[k]}
        [[ ${seps[k]} == '|' ]] || piped=0
        [[ $stage =~ [^[:space:]] ]] || continue
        # npx fetches and runs a package: its first word must carry @<x.y.z> or @${NAME}, after its -options.
        lead_strip "$stage"
        read -r w rest <<<"$LEAD" || true
        if [[ ${w##*/} == npx ]]; then
            while read -r w rest <<<"$rest" && [[ $w == -* ]]; do :; done
            while [[ $w == *')' ]]; do w=${w%')'}; done
            if [[ -n $w && ! $w =~ @([0-9]+\.[0-9]+\.[0-9]+|\$\{[A-Za-z_][A-Za-z0-9_]*\})$ ]]; then
                fault "$rel" "line $start: npx runs $w with no pinned version (use npx --yes <package>@<x.y.z or \${NAME}>)"
            fi
        fi
        if is_check "$stage"; then
            # lead_strip (inside is_check) left the command word at the start of $LEAD.
            read -r w _ <<<"$LEAD" || true
            # A ! on the check, on the echo or printf piped into it, or on a group opener before either, negates the pipeline.
            j=$k
            while [[ $j -gt 0 && ${seps[j]} == '|' ]]; do j=$((j - 1)); done
            # The separator that follows the check; a ; that closes a group (} or ) or fi) hands over to what follows the group.
            e=$k nxt=${seps[k + 1]:-}
            while [[ $nxt == ';' && ${stages[e + 1]:-} =~ $hand_re ]]; do
                e=$((e + 1)); nxt=${seps[e + 1]:-}
            done
            # A ; before else or elif ends a then-branch only when the enclosing group is an if.
            [[ $nxt == ';' && ${gstacks[e]} == *I && ${stages[e + 1]:-} =~ ^[[:space:]]*(else|elif)([[:space:]]|$) ]] && nxt=""
            # For a sha*sum check, a ; or || or & at or below the lowest group depth reached since the check (depth[k] to start) throws
            # a failed check away, whatever follows it: check && x || true, ( ... ) || true, check && x &, check; x. One deeper than
            # that is inside a group, if or loop opened after the check and is ignored. A ; that closes a group or an if hands over;
            # one before else or elif inside an if ends its then-branch and the sibling branches up to the closing fi (depth below
            # the branch's) are skipped, since only one of them runs.
            bad="" min=${depth[k]} sib=-1
            if [[ $w == sha256sum || $w == sha512sum ]]; then
                for ((m = k + 1; m < ${#seps[@]}; m++)); do
                    dd=${depth[m - 1]}
                    [[ $dd -ge $min ]] || min=$dd
                    [[ $sib -ge 0 && $dd -ge $sib ]] && continue
                    sib=-1
                    case ${seps[m]} in
                        '||' | '&') [[ $dd -le $min ]] && { bad=${seps[m]}; break; } ;;
                        ';')
                            [[ $m -gt $e ]] || continue
                            if [[ ${gstacks[m - 1]} == *I && ${stages[m]:-} =~ ^[[:space:]]*(else|elif)([[:space:]]|$) ]]; then sib=$dd
                            elif ! [[ ${stages[m]:-} =~ $hand_re ]]; then
                                [[ $dd -le $min ]] && { bad=';'; break; }
                            fi ;;
                    esac
                done
            fi
            if has_bang "${stages[j]}" || has_bang "$stage"; then
                fault "$rel" "line $start: a check is negated by !, which cannot fail the build"
            elif [[ $nxt == '||' ]]; then
                fault "$rel" "line $start: a check is followed by ||, which cannot fail the build"
            elif [[ ($w == sha256sum || $w == sha512sum) && ($nxt == '|' || $nxt == '&' || $nxt == ';') ]]; then
                # A sha*sum check must end its pipeline and be followed by && (or end the RUN, or close a group or an if).
                fault "$rel" "line $start: a check is followed by $nxt, which cannot fail the build"
            elif [[ -n $bad ]]; then
                fault "$rel" "line $start: a check is followed later by $bad, which cannot fail the build"
            elif [[ $w == gpg ]]; then
                # gpg --show-keys prints fingerprints without failing; require a later comparison that can fail the build.
                local cmp_ok=0 cw crest csep r rlead
                for ((m = k + 1; m < ${#stages[@]}; m++)); do
                    [[ ${stages[m]} =~ $run_re ]] && break
                    lead_strip "${stages[m]}"
                    read -r cw crest <<<"$LEAD" || true
                    if [[ $cw == if || $cw == elif ]]; then
                        lead_strip "$crest"
                        read -r cw crest <<<"$LEAD" || true
                    fi
                    if [[ ($cw == '[' || $cw == test || $cw == '[[') && $crest == *=* && $crest == *'$'* ]]; then
                        csep=${seps[m + 1]:-}
                        if [[ $crest == *'!='* ]]; then
                            for ((r = m + 1; r < ${#stages[@]}; r++)); do
                                [[ ${stages[r]} =~ $run_re ]] && break
                                lead_strip "${stages[r]}"
                                rlead=$LEAD
                                if [[ $rlead =~ ^exit[[:space:]]+[1-9] || $rlead =~ ^false([[:space:]]|$) ]]; then
                                    cmp_ok=1; break
                                fi
                                [[ ${depth[r]} -lt ${depth[m]} ]] && break
                            done
                        elif ! has_bang "${stages[m]}"; then
                            if [[ -z $csep || $csep == '&&' ]] || [[ $csep == ';' && ${stages[m + 1]:-} =~ $hand_re ]]; then
                                cmp_ok=1
                            elif [[ $csep == '||' ]]; then
                                for ((r = m + 1; r < ${#stages[@]}; r++)); do
                                    [[ ${stages[r]} =~ $run_re ]] && break
                                    lead_strip "${stages[r]}"
                                    rlead=$LEAD
                                    if [[ $rlead =~ ^exit[[:space:]]+[1-9] || $rlead =~ ^false([[:space:]]|$) ]]; then
                                        cmp_ok=1; break
                                    fi
                                    [[ ${depth[r]} -lt ${depth[m]} ]] && break
                                    [[ ${depth[r]} -eq ${depth[m]} && ${seps[r + 1]:-} == '&&' ]] && break
                                done
                            fi
                        fi
                        [[ $cmp_ok -eq 1 ]] && break
                    fi
                done
                if [[ $cmp_ok -eq 0 ]]; then
                    fault "$rel" "line $start: gpg --show-keys is not followed by a fingerprint comparison that can fail the build"
                fi
            fi
            if [[ $stage =~ $run_re ]]; then
                fault "$rel" "line $start: a check reads a download (curl or wget) in its own command, which nothing checks"
            fi
            pending=0
        elif [[ $stage =~ $run_re ]]; then
            if [[ $pending -eq 1 ]]; then
                fault "$rel" "line $start starts a second download before the first is checked"
            fi
            pending=1 piped=1 used=0
        elif [[ $piped -eq 1 && ${seps[k]} == '|' ]] && is_shell "$stage"; then
            fault "$rel" "line $start pipes curl or wget into a shell"
        elif [[ $pending -eq 1 ]]; then
            # The first command after a download is its check, or an echo or printf piped straight into one.
            lead_strip "$stage"
            read -r w _ <<<"$LEAD" || true
            if [[ $w == echo || $w == printf ]] && [[ ${seps[k + 1]:-} == '|' ]] && is_check "${stages[k + 1]}"; then
                :
            elif [[ $used -eq 0 ]]; then
                used=1
                fault "$rel" "line $start uses the download before it is checked"
            fi
        fi
    done
    if [[ $pending -eq 1 ]]; then
        fault "$rel" "line $start downloads with curl or wget and the download is not checked (sha256sum -c, sha512sum -c or gpg --show-keys)"
    fi
}

# STAGES: the stage names (AS <name>, lowercased) defined so far in the file being read.
STAGES=" "

# check_from <rel> <line> <text> [quiet]: <text> is what follows FROM. Records an AS name, and faults when the image has no
# digest (@sha256:<64 hex> or @${NAME}); scratch and an earlier stage need none. With a fourth argument it only records.
check_from() {
    local rel=$1 n=$2 words image="" w prev="" as_name=""
    read -ra words <<<"$3" || true
    for w in ${words[@]+"${words[@]}"}; do
        if [[ $prev == [Aa][Ss] && -z $as_name ]]; then as_name=${w,,}
        elif [[ -z $image && $w != --* ]]; then image=$w; fi
        prev=$w
    done
    if [[ $# -lt 4 && -n $image && $image != scratch && $STAGES != *" ${image,,} "* \
        && ! $image =~ @(sha256:[0-9a-f]{64}|\$\{[A-Za-z_][A-Za-z0-9_]*\})$ ]]; then
        fault "$rel" "line $n: FROM $image has no digest (@sha256:<64 hex> or @\${NAME})"
    fi
    [[ -z $as_name ]] || STAGES+="$as_name "
}

# check_add <rel> <line> <instruction>: faults on an ADD with an http://, https://, git://, ssh:// or user@host: source unless its flags hold
# --checksum=sha256: and 64 lowercase hex digits. A local source never faults.
check_add() {
    local rel=$1 n=$2 words w ok=0 si
    read -ra words <<<"$3" || true
    # One pair of surrounding quotes, single or double, is dropped from each word before it is tested.
    for si in "${!words[@]}"; do
        w=${words[si]}
        if [[ $w =~ ^\"(.*)\"$ || $w =~ ^\'(.*)\'$ ]]; then words[si]=${BASH_REMATCH[1]}; fi
    done
    for w in ${words[@]+"${words[@]}"}; do
        [[ $w =~ ^--checksum=(sha256:[0-9a-f]{64}|\"sha256:[0-9a-f]{64}\"|\'sha256:[0-9a-f]{64}\')$ ]] && ok=1
    done
    [[ $ok -eq 0 ]] || return 0
    [[ ${#words[@]} -gt 1 ]] || return 0
    local srcs=()
    for w in "${words[@]:1}"; do [[ $w == --* ]] || srcs+=("$w"); done
    for ((si = 0; si < ${#srcs[@]} - 1; si++)); do
        [[ ${srcs[si]} == '$'* ]] || continue
        fault "$rel" "line $n: ADD ${srcs[si]} takes its source from a variable, which is not read (use --checksum=sha256:<64 hex>, or curl and sha256sum -c)"
    done
    for w in "${words[@]:1}"; do
        if [[ $w =~ ^(https?|git|ssh):// || $w =~ ^[A-Za-z0-9._-]+@[A-Za-z0-9.-]+: ]]; then
            fault "$rel" "line $n: ADD $w fetches a download nothing checks (use --checksum=sha256:<64 hex>, or curl and sha256sum -c)"
        fi
    done
}

# check_instructions <relative path>: the FROM rules on the whole file, and the ADD and download rules on every
# RUN and ADD, the toolchain section included. Sets FIRST_TAG to the tag of the first FROM ("" when it has none).
FIRST_TAG=""
check_instructions() {
    local rel=$1 line instr="" start=0 n=0 in_section=0 seen_from=0 from_re='^[Ff][Rr][Oo][Mm][[:space:]]+' rest
    FIRST_TAG="" STAGES=" "
    flush() {
        [[ -n $instr ]] || return 0
        # An ONBUILD prefix (any case) is read through: ONBUILD RUN and ONBUILD ADD are judged like RUN and ADD.
        local ob='^[[:space:]]*([Oo][Nn][Bb][Uu][Ii][Ll][Dd][[:space:]]+)?'
        if [[ $instr =~ ${ob}[Rr][Uu][Nn][[:space:]] ]]; then
            check_run "$rel" "$start" "${instr#"${BASH_REMATCH[0]}"}"
        elif [[ $instr =~ ${ob}[Aa][Dd][Dd][[:space:]] ]]; then
            instr=${instr#"${BASH_REMATCH[0]}"}
            check_add "$rel" "$start" "ADD $instr"
        fi
        instr=""
    }
    while IFS= read -r line || [[ -n $line ]]; do
        n=$((n + 1))
        if [[ $line == "# ---- Project toolchain"* ]]; then flush; in_section=1; continue; fi
        if [[ $line == "# ---- End project toolchain"* ]]; then in_section=0; continue; fi
        if [[ $line =~ $from_re ]]; then
            rest=${line#"${BASH_REMATCH[0]}"}
            if [[ $seen_from -eq 0 ]]; then
                seen_from=1
                if [[ $line =~ ^FROM\ ubuntu:([^@[:space:]]+)@\$\{UBUNTU_DIGEST\}$ ]]; then FIRST_TAG=${BASH_REMATCH[1]}
                else fault "$rel" "line $n: the first FROM must be FROM ubuntu:<tag>@\${UBUNTU_DIGEST}"; fi
                check_from "$rel" "$n" "$rest" quiet
            else
                check_from "$rel" "$n" "$rest"
            fi
        fi
        [[ $line =~ ^[[:space:]]*# ]] && continue
        # Docker joins a line ending in a backslash and trailing blanks, and drops a blank line inside a continuation.
        [[ -n $instr && ! $line =~ [^[:space:]] ]] && continue
        [[ -n $instr ]] || start=$n
        if [[ $line =~ \\[[:space:]]*$ ]]; then
            line=${line%\\*}
            instr+="$line "
        else
            instr+="$line"
            flush
        fi
    done < "$PINS_ROOT/$rel"
    flush
    [[ $in_section -eq 0 ]] || fault "$rel" "the Project toolchain section has no \"# ---- End project toolchain\" line, so its end is not marked"
    [[ $seen_from -eq 1 ]] || fault "$rel" "no FROM line"
}

# check_workflows: when .github/workflows or templates/workflows exists under PINS_ROOT, require every non-comment
# `uses:` in every workflow file to pin to a 40-char lowercase hex commit SHA (local `./` actions exempt), and
# require repeated actions (such as actions/checkout) to agree on the same SHA across all workflow files.
check_workflows() {
    local d f rel line n ref act sha
    local -A seen_act=() seen_act_in=()
    local -a wf_files=()
    for d in .github/workflows templates/workflows; do
        [[ -d $PINS_ROOT/$d ]] || continue
        for f in ci.yml qc-verdict.yml; do
            if [[ ! -f $PINS_ROOT/$d/$f ]]; then
                fault "$d/$f" "workflow file not found"
            fi
        done
        while IFS= read -r f; do
            [[ -n $f ]] || continue
            wf_files+=("$f")
        done < <(find "$PINS_ROOT/$d" -maxdepth 1 -type f \( -name '*.yml' -o -name '*.yaml' \) | LC_ALL=C sort)
    done
    ((${#wf_files[@]} > 0)) || return 0
    for f in "${wf_files[@]}"; do
        rel=${f#"$PINS_ROOT"/}
        n=0
        while IFS= read -r line || [[ -n $line ]]; do
            n=$((n + 1))
            line=${line%$'\r'}
            [[ $line =~ ^[[:space:]]*# ]] && continue
            if [[ $line =~ ^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*(.+)$ ]]; then
                ref=${BASH_REMATCH[2]}
                ref=${ref%%#*}
                ref=${ref#"${ref%%[![:space:]]*}"}
                ref=${ref%"${ref##*[![:space:]]}"}
                if [[ $ref =~ ^\"(.*)\"$ || $ref =~ ^\'(.*)\'$ ]]; then
                    ref=${BASH_REMATCH[1]}
                fi
                [[ $ref == ./* ]] && continue
                if [[ ! $ref =~ ^([^@[:space:]]+)@([0-9a-f]{40})$ ]]; then
                    fault "$rel" "line $n: uses $ref is not pinned to a 40-char commit SHA"
                    continue
                fi
                act=${BASH_REMATCH[1]}
                sha=${BASH_REMATCH[2]}
                if [[ -z ${seen_act[$act]+set} ]]; then
                    seen_act[$act]=$sha
                    seen_act_in[$act]=$rel
                elif [[ ${seen_act[$act]} != "$sha" ]]; then
                    fault "$rel" "line $n: $act is pinned to $sha but ${seen_act_in[$act]} has ${seen_act[$act]}"
                fi
            fi
        done < "$f"
    done
}

# check_superpowers: when install.sh or .devcontainer/scripts/plugins.sh exists under PINS_ROOT, require both
# files to declare SUPERPOWERS_TAG (vN.N.N) and SUPERPOWERS_SHA (40 lowercase hex) exactly once and agree.
check_superpowers() {
    [[ -f $PINS_ROOT/install.sh || -f $PINS_ROOT/.devcontainer/scripts/plugins.sh ]] || return 0
    local rel name lines val
    local -A seen_sp=() seen_sp_in=()
    for rel in install.sh .devcontainer/scripts/plugins.sh; do
        if [[ ! -f $PINS_ROOT/$rel ]]; then
            fault "$rel" "file not found"
            continue
        fi
        for name in SUPERPOWERS_TAG SUPERPOWERS_SHA; do
            lines=$(grep -E "^${name}=" "$PINS_ROOT/$rel" || true)
            if [[ -z $lines || $lines == *$'\n'* ]]; then
                fault "$rel" "$name: want exactly one ${name}= line"
                continue
            fi
            val=${lines#"${name}"=}
            val=${val%$'\r'}
            if [[ $name == SUPERPOWERS_TAG && ! $val =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
                fault "$rel" "$name: malformed value [$val]"
                continue
            fi
            if [[ $name == SUPERPOWERS_SHA && ! $val =~ ^[0-9a-f]{40}$ ]]; then
                fault "$rel" "$name: malformed value [$val]"
                continue
            fi
            if [[ -z ${seen_sp[$name]+set} ]]; then
                seen_sp[$name]=$val
                seen_sp_in[$name]=$rel
            elif [[ ${seen_sp[$name]} != "$val" ]]; then
                fault "$rel" "$name is [$val] but ${seen_sp_in[$name]} has [${seen_sp[$name]}]"
            fi
        done
    done
}

check() {
    local rel name value body tag="" tag_in=""
    local -A seen=() seen_in=()
    while IFS= read -r rel; do
        if [[ ! -f $PINS_ROOT/$rel ]]; then fault "$rel" "file not found"; continue; fi
        for name in "${PIN_NAMES[@]}"; do
            if ! value=$(pin_value "$PINS_ROOT/$rel" "$name"); then
                fault "$rel" "$name: want exactly one ARG $name= line"
                continue
            fi
            if ! pin_ok "$name" "$value"; then
                fault "$rel" "$name: malformed value [$value]"
                continue
            fi
            if [[ -z ${seen[$name]+set} ]]; then
                seen[$name]=$value seen_in[$name]=$rel
            elif [[ ${seen[$name]} != "$value" ]]; then
                fault "$rel" "$name is [$value] but ${seen_in[$name]} has [${seen[$name]}]"
            fi
        done
        if [[ $rel == "$(example_file)" ]]; then
            for name in "${EXAMPLE_PIN_NAMES[@]}"; do
                if ! value=$(pin_value "$PINS_ROOT/$rel" "$name"); then
                    fault "$rel" "$name: want exactly one ARG $name= line"
                elif ! pin_ok "$name" "$value"; then
                    fault "$rel" "$name: malformed value [$value]"
                elif body=$(grep -v "^ARG ${name}=" "$PINS_ROOT/$rel" || true); [[ $body != *"\${${name}}"* ]]; then
                    fault "$rel" "$name is never used (no \${${name}})"
                fi
            done
        fi
        check_instructions "$rel"
        if [[ -z $tag_in ]]; then tag=$FIRST_TAG tag_in=$rel
        elif [[ -n $FIRST_TAG && -n $tag && $FIRST_TAG != "$tag" ]]; then
            fault "$rel" "the first FROM tag is [$FIRST_TAG] but $tag_in has [$tag]"
        fi
    done < <(pin_files)
    check_workflows
    check_superpowers
    [[ $faults -eq 0 ]]
}

# ---- refresh -------------------------------------------------------------------------------------------------------

# NEW holds each pin's fetched value; the fetch_* functions fill it. Each returns 1 after printing one "pins:" line.
declare -A NEW=()
tmp=""

# get <url> [curl args...]: the body on stdout, or a "pins:" line and return 1.
get() {
    local url=$1; shift
    curl -fsSL --max-time 30 "$@" "$url" || { echo "pins: cannot fetch $url"; return 1; }
}

# sha256_file <path>: print the lowercase SHA-256 hex digest of <path>, using sha256sum or shasum -a 256.
sha256_file() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum -- "$1" | awk '{print $1}'
    else
        shasum -a 256 -- "$1" | awk '{print $1}'
    fi
}

fetch_ubuntu() {
    local line tag token body digest
    line=$(grep -m1 '^FROM ubuntu:' "$PINS_ROOT/$(pin_files | head -n1)" || true)
    tag=${line#FROM ubuntu:}; tag=${tag%%@*}
    [[ -n $line && -n $tag ]] || { echo "pins: no FROM ubuntu:<tag>@ line in the template"; return 1; }
    get "https://auth.docker.io/token?service=registry.docker.io&scope=repository:library/ubuntu:pull" -o "$tmp/token.json" || return 1
    token=$(jq -r '.token // empty' "$tmp/token.json" 2>/dev/null) || token=""
    [[ -n $token ]] || { echo "pins: the registry answered with no token"; return 1; }
    body="$tmp/ubuntu-index.json"
    get "https://registry-1.docker.io/v2/library/ubuntu/manifests/$tag" -o "$body" \
        -H "Authorization: Bearer $token" -H "Accept: application/vnd.oci.image.index.v1+json" \
        -H "Accept: application/vnd.docker.distribution.manifest.list.v2+json" || return 1
    jq -e '.manifests | type == "array"' "$body" >/dev/null 2>&1 \
        || { echo "pins: ubuntu:$tag is not a multi-architecture index (no .manifests array)"; return 1; }
    digest="sha256:$(sha256_file "$body")"
    pin_ok UBUNTU_DIGEST "$digest" || { echo "pins: bad ubuntu digest [$digest]"; return 1; }
    NEW[UBUNTU_DIGEST]=$digest
}

fetch_claude() {
    local version manifest arch name sum
    get https://downloads.claude.ai/claude-code-releases/latest -o "$tmp/latest" || return 1
    version=$(<"$tmp/latest")
    version=${version//[$'\r\n ']/}
    pin_ok CLAUDE_VERSION "$version" || { echo "pins: the latest Claude Code version is not x.y.z: [$version]"; return 1; }
    manifest="$tmp/claude-manifest.json"
    get "https://downloads.claude.ai/claude-code-releases/$version/manifest.json" -o "$manifest" || return 1
    NEW[CLAUDE_VERSION]=$version
    for arch in amd64:linux-x64 arm64:linux-arm64; do
        name=CLAUDE_SHA256_${arch%%:*}; name=${name^^}
        sum=$(jq -r --arg p "${arch#*:}" '.platforms[$p].checksum // empty' "$manifest" 2>/dev/null) || sum=""
        pin_ok "$name" "$sum" || { echo "pins: Claude Code $version has no 64-hex checksum for ${arch#*:}: [$sum]"; return 1; }
        NEW[$name]=$sum
    done
}

fetch_agy() {
    local base=https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests arch up version="" v url sum f
    for arch in amd64 arm64; do
        up=${arch^^}
        f="$tmp/agy-$arch.json"
        get "$base/linux_$arch.json" -o "$f" || return 1
        v=$(jq -r '.version // empty' "$f" 2>/dev/null) || v=""
        url=$(jq -r '.url // empty' "$f" 2>/dev/null) || url=""
        sum=$(jq -r '.sha512 // empty' "$f" 2>/dev/null) || sum=""
        [[ -n $v ]] || { echo "pins: the agy $arch manifest has no version"; return 1; }
        if [[ -z $version ]]; then version=$v
        elif [[ $version != "$v" ]]; then
            echo "pins: the agy manifests disagree on the version: [$version] and [$v]"; return 1
        fi
        pin_ok "AGY_URL_$up" "$url" || { echo "pins: the agy $arch url is not under https://storage.googleapis.com/antigravity-public/: [$url]"; return 1; }
        pin_ok "AGY_SHA512_$up" "$sum" || { echo "pins: the agy $arch sha512 is not 128 hex: [$sum]"; return 1; }
        NEW[AGY_URL_$up]=$url NEW[AGY_SHA512_$up]=$sum
    done
}

# fetch_apt_key <NAME> <url> <what>: the fingerprints of the key at url (a binary keyring or an armored file; gpg reads both),
# sorted and comma-joined, become NEW[NAME]. The Dockerfile fetches the same url itself.
fetch_apt_key() {
    local name=$1 url=$2 what=$3 ring fps
    ring="$tmp/key-$name"
    get "$url" -o "$ring" || return 1
    fps=$(gpg --show-keys --with-colons "$ring" 2>/dev/null | key_fingerprints | LC_ALL=C sort -u | paste -sd,) || fps=""
    pin_ok "$name" "$fps" || { echo "pins: cannot read the $what's fingerprints: [$fps]"; return 1; }
    NEW[$name]=$fps
}
fetch_gh_key() { fetch_apt_key GH_APT_FINGERPRINTS https://cli.github.com/packages/githubcli-archive-keyring.gpg "gh keyring"; }
fetch_docker_key() { fetch_apt_key DOCKER_APT_FINGERPRINTS https://download.docker.com/linux/ubuntu/gpg "Docker key"; }
fetch_nodesource_key() { fetch_apt_key NODESOURCE_APT_FINGERPRINTS https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key "NodeSource key"; }

# fetch_dotnet: the latest SDK of the example's channel (its DOTNET_SDK_VERSION without the last component) and the SHA512 of
# its linux-x64 and linux-arm64 tar.gz, from Microsoft's release metadata. The Dockerfile builds each url itself, so an entry
# whose url is anything else is refused.
fetch_dotnet() {
    local current channel f latest arch rid row url sum want name
    current=$(pin_value "$PINS_ROOT/$(example_file)" DOTNET_SDK_VERSION) \
        || { echo "pins: $(example_file): want exactly one ARG DOTNET_SDK_VERSION= line"; return 1; }
    pin_ok DOTNET_SDK_VERSION "$current" || { echo "pins: $(example_file): DOTNET_SDK_VERSION is malformed: [$current]"; return 1; }
    channel=${current%.*}
    f="$tmp/dotnet-releases.json"
    get "https://builds.dotnet.microsoft.com/dotnet/release-metadata/$channel/releases.json" -o "$f" || return 1
    latest=$(jq -r '."latest-sdk" // empty' "$f" 2>/dev/null) || latest=""
    pin_ok DOTNET_SDK_VERSION "$latest" || { echo "pins: the .NET $channel latest-sdk is not x.y.z: [$latest]"; return 1; }
    for arch in amd64:x64 arm64:arm64; do
        rid=linux-${arch#*:}
        row=$(jq -r --arg v "$latest" --arg rid "$rid" '[.releases[] | (.sdk, (.sdks[]?)) | select(.version == $v)
            | (.files // [])[] | select(.rid == $rid and (.name | endswith(".tar.gz")))] | first // empty
            | "\(.url) \(.hash)"' "$f" 2>/dev/null) || row=""
        [[ -n $row ]] || { echo "pins: the .NET $channel releases list no $rid tar.gz for SDK $latest"; return 1; }
        url=${row% *} sum=${row##* }
        want="https://builds.dotnet.microsoft.com/dotnet/Sdk/$latest/dotnet-sdk-$latest-$rid.tar.gz"
        [[ $url == "$want" ]] || { echo "pins: the .NET $rid url is not the one the Dockerfile builds ($want): [$url]"; return 1; }
        name=DOTNET_SHA512_${arch%%:*}; name=${name^^}
        pin_ok "$name" "$sum" || { echo "pins: the .NET SDK $latest $rid sha512 is not 128 hex: [$sum]"; return 1; }
        NEW[$name]=$sum
    done
    NEW[DOTNET_SDK_VERSION]=$latest
}

# fetch_kubectl: the stable kubectl version and the SHA256 of its linux amd64 and arm64 binaries.
fetch_kubectl() {
    local version arch name sum
    get https://dl.k8s.io/release/stable.txt -o "$tmp/kubectl-stable" || return 1
    version=$(<"$tmp/kubectl-stable")
    version=${version//[[:space:]]/}
    pin_ok KUBECTL_VERSION "$version" || { echo "pins: the stable kubectl version is not vN.N.N: [$version]"; return 1; }
    for arch in amd64 arm64; do
        get "https://dl.k8s.io/release/$version/bin/linux/$arch/kubectl.sha256" -o "$tmp/kubectl-$arch.sha256" || return 1
        sum=$(<"$tmp/kubectl-$arch.sha256")
        sum=${sum//[[:space:]]/}
        name=KUBECTL_SHA256_${arch^^}
        pin_ok "$name" "$sum" || { echo "pins: kubectl $version has no 64-hex checksum for $arch: [$sum]"; return 1; }
        NEW[$name]=$sum
    done
    NEW[KUBECTL_VERSION]=$version
}

# fetch_playwright: the latest playwright package version on the npm registry.
fetch_playwright() {
    local version
    get https://registry.npmjs.org/playwright/latest -o "$tmp/playwright.json" || return 1
    version=$(jq -r '.version // empty' "$tmp/playwright.json" 2>/dev/null) || version=""
    pin_ok PLAYWRIGHT_VERSION "$version" || { echo "pins: the latest playwright version is not x.y.z: [$version]"; return 1; }
    NEW[PLAYWRIGHT_VERSION]=$version
}

# Temp files made beside the Dockerfiles; the EXIT trap removes whatever is left of them.
STAGED=()

# stage_file <rel> <NAME>...: writes the whole new text of one Dockerfile (every listed pin rewritten in one pass, from
# NEW) to a temp file beside it, keeping its mode, and records it in STAGED.
stage_file() {
    local rel=$1 file="$PINS_ROOT/$1" staged line name had_newline; shift
    staged=$(mktemp "$file.XXXXXX") || { echo "pins: $rel: cannot write beside it"; return 1; }
    STAGED+=("$staged")
    cp -p "$file" "$staged" || { echo "pins: $rel: cannot copy it"; return 1; }
    while :; do
        had_newline=1
        IFS= read -r line || { had_newline=0; [[ -n $line ]] || break; }
        for name in "$@"; do
            if [[ $line == "ARG $name="* ]]; then line="ARG $name=${NEW[$name]}"; break; fi
        done
        if [[ $had_newline -eq 1 ]]; then printf '%s\n' "$line"; else printf '%s' "$line"; fi
    done < "$file" > "$staged"
}

refresh() {
    local accept=0 arg tool missing=() name new note changed=0 rel value first_old companion
    for arg in "$@"; do
        if [[ $arg == --accept-key ]]; then accept=1; else usage_error; fi
    done
    for tool in curl jq gpg; do command -v "$tool" >/dev/null 2>&1 || missing+=("$tool"); done
    if ! command -v sha256sum >/dev/null 2>&1 && ! command -v shasum >/dev/null 2>&1; then
        missing+=("sha256sum")
    fi
    if [[ ${#missing[@]} -gt 0 ]]; then echo "pins: needs ${missing[*]}"; exit 1; fi
    tmp=$(mktemp -d)
    trap 'rm -rf "${tmp:?}"; rm -f ${STAGED[@]+"${STAGED[@]}"}' EXIT
    export GNUPGHOME="$tmp/gnupg"; mkdir -m 700 "$GNUPGHOME"
    local files=()
    mapfile -t files < <(pin_files)
    for rel in "${files[@]}"; do
        [[ -f $PINS_ROOT/$rel ]] || { echo "pins: $rel: file not found"; exit 1; }
    done

    fetch_ubuntu && fetch_claude && fetch_agy && fetch_gh_key && fetch_docker_key && fetch_nodesource_key && fetch_dotnet && fetch_kubectl && fetch_playwright || exit 1

    # Every file's value of every pin: a missing or doubled ARG line in any file stops the run before anything is written.
    # The nine pins come first (all three files), then the example's nine (the example only).
    local -A LINE=() DIFFERS=()
    local first_rel example pass_files
    example=$(example_file)
    for name in "${PIN_NAMES[@]}" "${EXAMPLE_PIN_NAMES[@]}"; do
        if [[ " ${EXAMPLE_PIN_NAMES[*]} " == *" $name "* ]]; then pass_files=("$example"); else pass_files=("${files[@]}"); fi
        first_rel=${pass_files[0]}
        pin_value "$PINS_ROOT/$first_rel" "$name" >/dev/null || { echo "pins: $first_rel: want exactly one ARG $name= line"; exit 1; }
        # A pin no fetch_* function reads keeps its current value.
        if [[ -z ${NEW[$name]+set} ]]; then NEW[$name]=$(pin_value "$PINS_ROOT/$first_rel" "$name"); fi
        new=${NEW[$name]} first_old="" note=""
        for rel in "${pass_files[@]}"; do
            value=$(pin_value "$PINS_ROOT/$rel" "$name") || { echo "pins: $rel: want exactly one ARG $name= line"; exit 1; }
            if [[ $value != "$new" ]]; then
                DIFFERS[$rel]+=" $name"
                [[ -n $first_old ]] || first_old=$value
                # The checksum moved while its companion (the version, or the agy url) in the same file is already the new one.
                companion=""
                case "$name" in
                    CLAUDE_SHA256_*) companion=CLAUDE_VERSION ;;
                    AGY_SHA512_*) companion=AGY_URL_${name#AGY_SHA512_} ;;
                    DOTNET_SHA512_*) companion=DOTNET_SDK_VERSION ;;
                    KUBECTL_SHA256_*) companion=KUBECTL_VERSION ;;
                esac
                if [[ -n $companion && $(pin_value "$PINS_ROOT/$rel" "$companion") == "${NEW[$companion]}" ]]; then
                    note=" CHANGED under the same version"
                fi
            fi
        done
        if [[ -z $first_old ]]; then
            LINE[$name]="pins: $name unchanged"
            continue
        fi
        changed=1
        LINE[$name]="pins: $name $first_old -> $new$note"
    done
    local stop=0 keyname
    for keyname in GH_APT_FINGERPRINTS NODESOURCE_APT_FINGERPRINTS DOCKER_APT_FINGERPRINTS; do
        [[ ${LINE[$keyname]} == *" unchanged" ]] && continue
        [[ $accept -eq 0 ]] || continue
        echo "${LINE[$keyname]}"
        if [[ $keyname == GH_APT_FINGERPRINTS ]]; then echo "pins: the gh apt key changed; read it, then run refresh --accept-key"
        else echo "pins: the $keyname changed; read it, then run refresh --accept-key"; fi
        stop=1
    done
    [[ $stop -eq 0 ]] || exit 1
    if [[ $changed -eq 1 ]]; then
        # Stage the complete new text of every file that differs, then move the staged files into place. Three renames
        # cannot be one atomic step: the guarantee is that each file is complete (never half-rewritten) and a failed move
        # is reported loudly; the change lines are printed only once every move has succeeded.
        local staged_rel=()
        for rel in "${files[@]}"; do
            [[ -n ${DIFFERS[$rel]:-} ]] || continue
            # shellcheck disable=SC2086 # the words of DIFFERS are pin names
            stage_file "$rel" ${DIFFERS[$rel]} || exit 1
            staged_rel+=("$rel")
        done
        local i
        for i in "${!staged_rel[@]}"; do
            rel=${staged_rel[i]}
            mv "${STAGED[i]}" "$PINS_ROOT/$rel" || { echo "pins: $rel: cannot replace it; ${#staged_rel[@]} file(s) were to change, check git status"; exit 1; }
        done
    fi
    for name in "${PIN_NAMES[@]}" "${EXAMPLE_PIN_NAMES[@]}"; do echo "${LINE[$name]}"; done
}

main() {
    case "${1:-}" in
        check) [[ $# -eq 1 ]] || usage_error; check || exit 1 ;;
        refresh) shift; refresh "$@" ;;
        *) usage_error ;;
    esac
}

main "$@"
