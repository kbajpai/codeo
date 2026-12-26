#!/usr/bin/env bash
# The dev container image checks the claude binary that ends up on PATH, not only the file it downloaded, and says why agy's
# install may fail. The mutation cases prove the checks notice a dropped or misplaced checksum. Run: bash tests/run.sh image-verify
# shellcheck disable=SC2016  # the Dockerfile text holds literal ${sum} and $(...), which must not expand
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
files=(
    "$repo/templates/containers/.devcontainer/Dockerfile"
    "$repo/.devcontainer/Dockerfile"
    "$repo/examples/csharp-angular/.devcontainer/Dockerfile"
)
failures=0
fail() { echo "FAIL ${current:-}: $*"; failures=$((failures + 1)); }

# Dockerfile text with each RUN's continuation lines joined, comments dropped: one line per instruction.
instructions() { sed -e '/^[[:space:]]*#/d' -e ':a' -e '/\\$/{N;s/\\\n[[:space:]]*/ /;ba' -e '}' "$1"; }

# The joined RUN that installs Claude Code.
claude_run() { instructions "$1" | grep -F '/tmp/claude install' || true; }

# Offset of the first $2 in $1 at or after offset $3 (default 0); prints -1 when there is none.
pos() {
    local text=${1:$((${3:-0}))} rest
    [[ $text == *"$2"* ]] || { echo -1; return 0; }
    rest=${text#*"$2"}
    echo $((${3:-0} + ${#text} - ${#rest} - ${#2}))
}

# 0 when the check at offset $2 of $1 can fail the build: no |, ; or & stands between it and the next &&, no || or lone & or ; follows it
# anywhere later in the RUN, and no ! negates it.
# A RUN is "sh -c" with no -e and no pipefail, so each of those throws the check's exit status away.
cannot_fail() {
    local t=$1 off=$2 after before rest
    after=${t:off+${#CHECK}}
    # Nothing later in the RUN may end it in a ||, a lone & or a ; either: the shipped Claude RUN has none, and one would throw the check away.
    rest=${after//'&&'/}; rest=${rest//'>&'/}; rest=${rest//'&>'/}
    [[ $after != *'||'* && $rest != *['&;']* ]] || return 1
    after=${after%%'&&'*}
    [[ $after != *['|;&']* ]] || return 1
    before=${t:0:off}
    before=${before##*'&&'}
    [[ $before != *'!'* ]]
}

CHECK='sha256sum -c -'

# 0 when the instruction checks the download, then installs, then checks the binary on PATH; else 1, printing the rule broken.
claude_verified() {
    local t=$1 c1 chmod inst c2 ver between
    c1=$(pos "$t" 'sha256sum -c -')
    chmod=$(pos "$t" 'chmod +x /tmp/claude')
    inst=$(pos "$t" '/tmp/claude install')
    if ((c1 < 0 || chmod < 0 || inst < 0)); then echo "a step is missing (check $c1, chmod $chmod, install $inst)"; return 1; fi
    if ! ((c1 < chmod && chmod < inst)); then echo "the first sha256sum -c - is not before chmod +x, then install"; return 1; fi
    [[ ${t:0:c1} == *'"${sum}  /tmp/claude"'* ]] || { echo 'the first check does not echo "${sum}  /tmp/claude"'; return 1; }
    c2=$(pos "$t" 'sha256sum -c -' $((inst + 1)))
    ver=$(pos "$t" 'claude --version')
    if ((c2 < 0 || ver < 0 || c2 > ver)); then echo "no second sha256sum -c - between install and claude --version"; return 1; fi
    cannot_fail "$t" "$c1" || { echo "the first sha256sum -c - cannot fail the build (a ||, |, ; or & follows it anywhere later, or a ! negates it)"; return 1; }
    cannot_fail "$t" "$c2" || { echo "the second sha256sum -c - cannot fail the build (a ||, |, ; or & follows it anywhere later, or a ! negates it)"; return 1; }
    between=${t:inst:c2-inst}
    [[ $between == *'"${sum}  '* && $between == *'readlink -f "$(command -v claude)"'* ]] ||
        { echo 'the second check does not echo "${sum}  ... readlink -f "$(command -v claude)""'; return 1; }
}

# 0 when agy's SHA512 is checked before the archive is unpacked and before the binary is installed,
# and the installed binary on PATH is re-checked against its unpacked SHA512 after agy install; else 1.
agy_verified() {
    local t=$1 c1 tar bsum inst agy_inst c2 ver between saved_check=$CHECK
    c1=$(pos "$t" 'sha512sum -c -')
    tar=$(pos "$t" 'tar -xzf')
    bsum=$(pos "$t" 'bin_sum="$(sha512sum /tmp/antigravity')
    inst=$(pos "$t" 'install -D')
    agy_inst=$(pos "$t" 'agy install')
    ver=$(pos "$t" 'agy --version')
    ((c1 >= 0 && tar >= 0 && inst >= 0 && c1 < tar && tar < inst)) || { echo "sha512sum -c - is not before tar -xzf, then install -D"; return 1; }
    ((bsum > tar && bsum < inst)) || { echo "bin_sum is not computed from unpacked /tmp/antigravity before install -D"; return 1; }
    ((agy_inst > inst && ver > agy_inst)) || { echo "agy install / agy --version missing or out of order"; return 1; }
    c2=$(pos "$t" 'sha512sum -c -' $((agy_inst + 1)))
    ((c2 > agy_inst && c2 < ver)) || { echo "no post-install sha512sum -c - between agy install and agy --version"; return 1; }
    between=${t:agy_inst:c2-agy_inst}
    [[ $between == *'"${bin_sum}  '* && $between == *'readlink -f "$(command -v agy)"'* ]] ||
        { echo 'post-install check does not echo "${bin_sum}  ... readlink -f "$(command -v agy)""'; return 1; }
    CHECK='sha512sum -c -'
    if ! cannot_fail "$t" "$c2"; then
        CHECK=$saved_check
        echo "post-install sha512sum -c - cannot fail the build (a ||, |, ; or & follows it, or ! negates it)"
        return 1
    fi
    CHECK=$saved_check
}

# $1 with its first $2 cut out.
cut_out() { echo -n "${1%%"$2"*}${1#*"$2"}"; }

# The comment lines directly above the first AGY ARG.
agy_comment() {
    awk '/^#/ { c[++n] = $0; next } /^ARG AGY_URL_AMD64=/ { while (n > 0) print c[n--]; exit } { n = 0 }' "$1"
}

claude_run_checks_the_download_then_the_installed_binary() {
    local out
    out=$(claude_verified "$(claude_run "$1")") || fail "$1: $out"
}

claude_verified_fails_when_the_checksum_is_dropped() {
    local t s1 s2 chmod sum_ref head tail m name
    t=$(claude_run "$1")
    [[ -n $t ]] || { fail "$1: no RUN installs Claude Code"; return 0; }
    s1='&& echo "${sum}  /tmp/claude" | sha256sum -c - '
    s2='&& echo "${sum}  $(readlink -f "$(command -v claude)")" | sha256sum -c - '
    chmod='&& chmod +x /tmp/claude '
    sum_ref='${sum}'
    declare -A mutants
    mutants[first_removed]=$(cut_out "$t" "$s1")
    mutants[second_removed]=$(cut_out "$t" "$s2")
    mutants[sum_replaced]=${t//"$sum_ref"/x}
    m=$(cut_out "$t" "$s1")
    head=${m%%"$chmod"*}
    tail=${m#*"$chmod"}
    mutants[first_after_chmod]="$head$chmod$s1$tail"
    mutants[first_or_true]=${t//"$s1"/'&& echo "${sum}  /tmp/claude" | sha256sum -c - || true '}
    mutants[second_or_true]=${t//"$s2"/'&& echo "${sum}  $(readlink -f "$(command -v claude)")" | sha256sum -c - || true '}
    mutants[first_pipe_cat]=${t//"$s1"/'&& echo "${sum}  /tmp/claude" | sha256sum -c - | cat '}
    mutants[second_semicolon_true]=${t//"$s2"/'&& echo "${sum}  $(readlink -f "$(command -v claude)")" | sha256sum -c - ; true '}
    mutants[first_background]=${t//"$s1"/'&& echo "${sum}  /tmp/claude" | sha256sum -c - & '}
    mutants[first_negated]=${t//"$s1"/'&& ! echo "${sum}  /tmp/claude" | sha256sum -c - '}
    mutants[second_or_echo]=${t//"$s2"/'&& { echo "${sum}  $(readlink -f "$(command -v claude)")" | sha256sum -c - || echo warn; } '}
    mutants[trailing_or_true]="$t || true"
    mutants[wrapped_or_true]="( $t ) || true"
    mutants[trailing_background]="$t & wait"
    mutants[later_semicolon]=${t//'&& rm -f /tmp/claude '/'; rm -f /tmp/claude '}
    for name in first_removed second_removed sum_replaced first_after_chmod first_or_true second_or_true second_or_echo first_pipe_cat second_semicolon_true first_background first_negated trailing_or_true wrapped_or_true trailing_background later_semicolon; do
        [[ ${mutants[$name]} != "$t" ]] || { fail "$1: mutation $name changed nothing"; continue; }
        if claude_verified "${mutants[$name]}" >/dev/null; then fail "$1: claude_verified still passes with $name"; fi
    done
}

agy_run_checks_before_it_unpacks_or_installs() {
    local t s s2 out
    t=$(instructions "$1" | grep -F 'sha512sum -c -' | grep -F '/tmp/agy.tar.gz' || true)
    out=$(agy_verified "$t") || { fail "$1: $out"; return 0; }
    s='&& echo "${sum}  /tmp/agy.tar.gz" | sha512sum -c - '
    s2='&& echo "${bin_sum}  $(readlink -f "$(command -v agy)")" | sha512sum -c - '
    [[ $t == *"$s"* ]] || { fail "$1: the agy check segment is not '$s'"; return 0; }
    [[ $t == *"$s2"* ]] || { fail "$1: the agy post-install check segment is not '$s2'"; return 0; }
    if agy_verified "$(cut_out "$t" "$s")" >/dev/null; then fail "$1: agy_verified passes with the archive check removed"; fi
    if agy_verified "$(cut_out "$t" "$s2")" >/dev/null; then fail "$1: agy_verified passes with the post-install check removed"; fi
    if agy_verified "${t//"$s2"/'&& echo "${bin_sum}  $(readlink -f "$(command -v agy)")" | sha512sum -c - || true '}" >/dev/null; then
        fail "$1: agy_verified passes with post-install check || true"
    fi
    if agy_verified "${t//"$s2"/'&& echo "${bin_sum}  $(readlink -f "$(command -v agy)")" | sha512sum -c - ; true '}" >/dev/null; then
        fail "$1: agy_verified passes with post-install check ; true"
    fi
    local m=${t%%"$s"*}
    m=$m${t#*"$s"}
    local tarseg='&& tar -xzf /tmp/agy.tar.gz -C /tmp antigravity '
    [[ $m == *"$tarseg"* ]] || { fail "$1: no tar segment to move"; return 0; }
    m="${m%%"$tarseg"*}$tarseg$s${m#*"$tarseg"}"
    if agy_verified "$m" >/dev/null; then fail "$1: agy_verified passes with the check after tar -xzf"; fi
}

agy_install_failure_is_explained() {
    local c
    c=$(agy_comment "$1")
    [[ $c == *'|| true'* && $c == *optional* ]] || fail "$1: the comment above the agy RUN does not explain '|| true' and 'optional'"
}

header_comment_says_apt_is_signature_checked() {
    local l
    l=$(sed -n 4p "$1")
    [[ $l == *signature-checked* && $l == *'not version-pinned'* ]] || fail "$1: line 4 does not say apt is signature-checked, not version-pinned"
    [[ $l == *'claude install'* && $l == *'agy install'* ]] || fail "$1: line 4 does not say what claude install and agy install fetch is not checked"
}

# The shell text of the gh RUN from fp="$(...) through the end of the compare group, with the keyring path made a variable.
gh_snippet() {
    local t rest
    t=$(instructions "$1" | grep -F 'gh-keyring.gpg' || true)
    [[ $t == *'fp="$('* ]] || return 1
    rest=fp=\"\$\(${t#*'fp="$('}
    rest=${rest%%'exit 1; }; }'*}'exit 1; }; }'
    echo -n "${rest//\/tmp\/gh-keyring.gpg/\"\$KEYRING\"}"
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mkdir -m 700 "$scratch/gnupg"
export GNUPGHOME=$scratch/gnupg
new_key() { # name -> $scratch/<name>.gpg and fingerprint in $scratch/<name>.fp
    gpg --batch --quiet --pinentry-mode loopback --passphrase '' --quick-gen-key "t-$1 <$1@example.test>" ed25519 sign never 2>/dev/null
    gpg --batch --export "$1@example.test" 2>/dev/null > "$scratch/$1.gpg"
    gpg --batch --with-colons --fingerprint "$1@example.test" 2>/dev/null | awk -F: '$1=="fpr" && !f { print $10; f = 1 }' > "$scratch/$1.fp"
}
new_key a
new_key b
fp_a=$(cat "$scratch/a.fp")
fp_b=$(cat "$scratch/b.fp")
cat "$scratch/a.gpg" "$scratch/a.gpg" > "$scratch/aa.gpg"
cat "$scratch/a.gpg" "$scratch/b.gpg" > "$scratch/ab.gpg"

# Runs the snippet under sh with list $2 and keyring $3; sets status and err.
run_gh() {
    local snippet
    snippet=$(gh_snippet "$1") || { status=99; err="no gh snippet in $1"; return 0; }
    status=0
    err=$(GH_APT_FINGERPRINTS=$2 KEYRING=$3 sh -c "$snippet" 2>&1 >/dev/null) || status=$?
}

gh_snippet_passes_when_the_keyring_matches() {
    run_gh "$1" "$fp_a" "$scratch/a.gpg"
    [[ $status == 0 ]] || fail "$1: exit $status: $err"
}

gh_snippet_fails_on_an_extra_or_missing_fingerprint() {
    run_gh "$1" "$fp_a,$fp_b" "$scratch/a.gpg"
    [[ $status == 1 && $err == *'gh keyring: fingerprints are'* ]] || fail "$1: extra fingerprint: exit $status: $err"
    run_gh "$1" "$fp_a" "$scratch/ab.gpg"
    [[ $status == 1 && $err == *'gh keyring: fingerprints are'* ]] || fail "$1: missing fingerprint: exit $status: $err"
}

gh_snippet_fails_on_an_unreadable_keyring() {
    run_gh "$1" "$fp_a" "$scratch/no-such.gpg"
    [[ $status == 1 ]] || fail "$1: exit $status: $err"
}

gh_snippet_accepts_a_keyring_that_lists_a_key_twice() {
    run_gh "$1" "$fp_a" "$scratch/aa.gpg"
    [[ $status == 0 ]] || fail "$1: exit $status: $err"
}

gh_run_removes_the_downloaded_keyring_after_installing_it() {
    local t inst rm_at
    t=$(instructions "$1" | grep -F 'gh-keyring.gpg' || true)
    inst=$(pos "$t" 'install -m 0644 /tmp/gh-keyring.gpg')
    rm_at=$(pos "$t" 'rm -f /tmp/gh-keyring.gpg')
    ((inst >= 0 && rm_at > inst)) || fail "$1: rm -f /tmp/gh-keyring.gpg is not after install -m 0644 /tmp/gh-keyring.gpg"
}

for f in "${files[@]}"; do
    for current in gh_snippet_passes_when_the_keyring_matches gh_snippet_fails_on_an_extra_or_missing_fingerprint \
        gh_snippet_fails_on_an_unreadable_keyring gh_snippet_accepts_a_keyring_that_lists_a_key_twice \
        gh_run_removes_the_downloaded_keyring_after_installing_it; do
        "$current" "$f"
    done
    for current in claude_run_checks_the_download_then_the_installed_binary claude_verified_fails_when_the_checksum_is_dropped \
        agy_run_checks_before_it_unpacks_or_installs agy_install_failure_is_explained header_comment_says_apt_is_signature_checked; do
        "$current" "$f"
    done
done
((failures == 0)) || exit 1
echo "all cases passed"
