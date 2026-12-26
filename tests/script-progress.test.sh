#!/usr/bin/env bash
# Tests for live lib/ui.sh terminal progress in scripts/codeo-init.sh, scripts/doctor.sh,
# scripts/review.sh, scripts/wiki.sh, and tools/release.sh (issue #598).
# Portable across Linux and macOS (uses tests/portable-helpers.sh make_pty_run).
#
#   bash tests/script-progress.test.sh
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=portable-helpers.sh
source "$repo/tests/portable-helpers.sh"

scratch=$(mktemp -d "${TMPDIR:-/tmp}/codeo-script-prog.XXXXXX")
trap 'rm -rf "$scratch"' EXIT

bash_abs=$(command -v bash)
pty_run="$scratch/pty_run"
make_pty_run "$pty_run" "$bash_abs"

export GIT_AUTHOR_NAME="Progress Test" GIT_AUTHOR_EMAIL="progress@example.com"
export GIT_COMMITTER_NAME="Progress Test" GIT_COMMITTER_EMAIL="progress@example.com"

failures=0
current=""

fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

has_esc() { LC_ALL=C grep -q $'\033' "$1"; }
has_cr() { LC_ALL=C grep -q $'\r' "$1"; }
has_utf8_spinner() { grep -qE '◰|◳|◲|◱' "$1"; }

make_stub_gh() {
    local dest=$1 delay=${2:-0.25}
    cat >"$dest" <<STUB
#!/usr/bin/env bash
case "\${1:-}" in
    auth)
        [[ "\${2:-}" == status ]] && exit 0
        exit 0
        ;;
    api)
        sleep "$delay"
        case "\$*" in
            *repos/*/*) printf 'false public\n'; exit 0 ;;
            *"-i user"*) printf 'HTTP/2 200\nx-oauth-scopes: repo, read:project, project\n\n{"login":"tester"}\n'; exit 0 ;;
            *) printf '{}\n'; exit 0 ;;
        esac
        ;;
    *) exit 0 ;;
esac
STUB
    chmod +x "$dest"
}

t_codeo_init_progress() {
    local d="$scratch/init"
    mkdir -p "$d/bin" "$d/home"
    make_stub_gh "$d/bin/gh" 0.3

    git init -q -b main "$d/proj"
    git -C "$d/proj" remote add origin https://github.com/acme/demo.git
    printf 'hi\n' >"$d/proj/README.md"
    git -C "$d/proj" add README.md
    git -C "$d/proj" commit -q -m init

    # 1. TTY run: UTF-8 spinner, [1/6]..[6/6], ✓, Done in ..., cursor hide/restore, init: stdout intact.
    cat >"$d/run_tty.sh" <<DRV
#!/usr/bin/env bash
export PATH="$d/bin:\$PATH" HOME="$d/home"
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset NO_COLOR CODEO_PROGRESS
cd "$d/proj"
"$bash_abs" "$repo/scripts/codeo-init.sh" --yes --skip-install --env none --codename demo || true
DRV
    chmod +x "$d/run_tty.sh"
    "$pty_run" "$d/tty" "$bash_abs $d/run_tty.sh" </dev/null >/dev/null 2>&1 || true

    has_utf8_spinner "$d/tty" || fail "codeo-init missing UTF-8 spinner on TTY"
    LC_ALL=C grep -q $'\033\[?25l' "$d/tty" || fail "codeo-init missing cursor hide"
    LC_ALL=C grep -q $'\033\[?25h' "$d/tty" || fail "codeo-init missing cursor restore"
    grep -Fq '[1/6] preflight' "$d/tty" || fail "codeo-init missing [1/6] preflight"
    grep -Fq '[2/6] install' "$d/tty" || fail "codeo-init missing [2/6] install"
    grep -Fq '[3/6] config' "$d/tty" || fail "codeo-init missing [3/6] config"
    grep -Fq '[6/6] doctor' "$d/tty" || fail "codeo-init missing [6/6] doctor"
    grep -Fq '✓' "$d/tty" || fail "codeo-init missing checkmark"
    grep -Fq 'Done in ' "$d/tty" || fail "codeo-init missing Done summary"
    grep -Fq 'init: ok preflight: acme/demo exists and gh can see it' "$d/tty" || fail "codeo-init lost stdout line"

    # 2. NO_COLOR=1 on TTY: zero escapes, still animates.
    cat >"$d/run_nc.sh" <<DRV
#!/usr/bin/env bash
export PATH="$d/bin:\$PATH" HOME="$d/home"
export NO_COLOR=1 TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset CODEO_PROGRESS
cd "$d/proj"
"$bash_abs" "$repo/scripts/codeo-init.sh" --yes --skip-install --env none --codename demo || true
DRV
    chmod +x "$d/run_nc.sh"
    "$pty_run" "$d/nc.tty" "$bash_abs $d/run_nc.sh" </dev/null >/dev/null 2>&1 || true
    ! has_esc "$d/nc.tty" || fail "codeo-init NO_COLOR emitted ANSI escapes"
    has_utf8_spinner "$d/nc.tty" || fail "codeo-init NO_COLOR did not animate spinner"

    # 3. Plain non-TTY (CODEO_PROGRESS unset): zero progress lines on stderr, zero ANSI/CR.
    (
        export PATH="$d/bin:$PATH" HOME="$d/home"
        unset CODEO_PROGRESS NO_COLOR
        cd "$d/proj"
        "$bash_abs" "$repo/scripts/codeo-init.sh" --yes --skip-install --env none --codename demo >"$d/out" 2>"$d/err" || true
    )
    ! has_esc "$d/err" || fail "codeo-init non-TTY emitted ANSI"
    ! has_cr "$d/err" || fail "codeo-init non-TTY emitted CR"
    ! grep -Fq '[1/6]' "$d/err" || fail "codeo-init non-TTY emitted progress steps on stderr"
    ! grep -Fq 'Done in ' "$d/err" || fail "codeo-init non-TTY emitted Done summary on stderr"
    grep -Fq 'init: ok preflight: acme/demo exists and gh can see it' "$d/out" || fail "codeo-init non-TTY stdout changed"

    # 4. CODEO_PROGRESS=1 on non-TTY: plain text steps, zero ANSI/CR.
    (
        export PATH="$d/bin:$PATH" HOME="$d/home" CODEO_PROGRESS=1
        cd "$d/proj"
        "$bash_abs" "$repo/scripts/codeo-init.sh" --yes --skip-install --env none --codename demo >"$d/out1" 2>"$d/err1" || true
    )
    ! has_esc "$d/err1" || fail "codeo-init CODEO_PROGRESS=1 emitted ANSI"
    ! has_cr "$d/err1" || fail "codeo-init CODEO_PROGRESS=1 emitted CR"
    grep -Fq '[1/6] preflight' "$d/err1" || fail "codeo-init CODEO_PROGRESS=1 missing plain step"
    grep -Fq 'Done in ' "$d/err1" || fail "codeo-init CODEO_PROGRESS=1 missing Done summary"
}

t_doctor_progress() {
    local d="$scratch/doc"
    mkdir -p "$d/bin" "$d/home" "$d/proj/.codeo"
    make_stub_gh "$d/bin/gh" 0.35
    cat >"$d/bin/ssh" <<'STUB'
#!/usr/bin/env bash
sleep 0.3
exit 0
STUB
    chmod +x "$d/bin/ssh"

    git init -q -b main "$d/proj"
    git -C "$d/proj" remote add origin https://github.com/acme/demo.git
    cat >"$d/proj/.codeo/config.json" <<'JSON'
{
  "schema": 1,
  "codename": "demo",
  "repo": { "owner": "acme", "name": "demo" },
  "baseBranch": "main",
  "gate": { "mode": "local", "macHost": "mini.lan", "macMode": "advisory" },
  "suites": []
}
JSON
    git -C "$d/proj" add .codeo/config.json
    git -C "$d/proj" commit -q -m init

    # 1. TTY run: UTF-8 spinner during network/SSH probes, ✓, Done in ..., cursor restore, stdout rows intact.
    cat >"$d/run_tty.sh" <<DRV
#!/usr/bin/env bash
export PATH="$d/bin:\$PATH" HOME="$d/home" CODEO_DOCKERENV="$d/no-dockerenv" CODEO_CONTAINERENV="$d/no-contenv"
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset NO_COLOR CODEO_PROGRESS
cd "$d/proj"
"$bash_abs" "$repo/scripts/doctor.sh" || true
DRV
    chmod +x "$d/run_tty.sh"
    "$pty_run" "$d/tty" "$bash_abs $d/run_tty.sh" </dev/null >/dev/null 2>&1 || true

    has_utf8_spinner "$d/tty" || fail "doctor.sh missing UTF-8 spinner on TTY"
    LC_ALL=C grep -q $'\033\[?25h' "$d/tty" || fail "doctor.sh missing cursor restore"
    grep -Fq 'checking GitHub auth' "$d/tty" || fail "doctor.sh missing GitHub auth probe spinner"
    grep -Fq '✓' "$d/tty" || fail "doctor.sh missing settled checkmark"
    grep -Fq 'Done in ' "$d/tty" || fail "doctor.sh missing Done summary"
    grep -Fq 'ok config: config.json is valid' "$d/tty" || fail "doctor.sh lost stdout row"

    # 2. Plain non-TTY: zero ANSI/CR, zero progress stderr, stdout rows unchanged.
    (
        export PATH="$d/bin:$PATH" HOME="$d/home" CODEO_DOCKERENV="$d/no-dockerenv" CODEO_CONTAINERENV="$d/no-contenv"
        unset CODEO_PROGRESS NO_COLOR
        cd "$d/proj"
        "$bash_abs" "$repo/scripts/doctor.sh" >"$d/out" 2>"$d/err" || true
    )
    ! has_esc "$d/err" || fail "doctor.sh non-TTY emitted ANSI"
    ! has_cr "$d/err" || fail "doctor.sh non-TTY emitted CR"
    ! grep -Fq 'Done in ' "$d/err" || fail "doctor.sh non-TTY emitted Done summary"
    ! grep -Fq 'checking GitHub auth' "$d/err" || fail "doctor.sh non-TTY emitted probe line"
    grep -Fq 'ok config: config.json is valid' "$d/out" || fail "doctor.sh non-TTY stdout changed"

    # 3. CODEO_PROGRESS=0 on TTY: silent progress.
    cat >"$d/run_zero.sh" <<DRV
#!/usr/bin/env bash
export PATH="$d/bin:\$PATH" HOME="$d/home" CODEO_PROGRESS=0
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
cd "$d/proj"
"$bash_abs" "$repo/scripts/doctor.sh" || true
DRV
    chmod +x "$d/run_zero.sh"
    "$pty_run" "$d/tty0" "$bash_abs $d/run_zero.sh" </dev/null >/dev/null 2>&1 || true
    if has_utf8_spinner "$d/tty0" || grep -Fq 'Done in ' "$d/tty0"; then
        fail "doctor.sh CODEO_PROGRESS=0 emitted progress on TTY"
    fi
}

t_review_progress() {
    local d="$scratch/rev"
    mkdir -p "$d/bin" "$d/home" "$d/proj/.codeo"
    cat >"$d/bin/claude" <<'STUB'
#!/usr/bin/env bash
sleep 0.35
if [[ "${STUB_CLAUDE_FAIL:-0}" == 1 ]]; then
    echo "simulated backend crash" >&2
    exit 1
fi
printf '{"type":"result","subtype":"success","is_error":false,"structured_output":{"summary":"All clear","findings":[]}}\n'
STUB
    chmod +x "$d/bin/claude"

    git init -q -b main "$d/proj"
    cat >"$d/proj/.codeo/config.json" <<JSON
{
  "schema": 1,
  "codename": "demo",
  "repo": { "owner": "acme", "name": "demo" },
  "baseBranch": "main",
  "review": { "backend": "claude", "claude": { "command": "claude", "timeout": 30 } }
}
JSON
    printf 'hello world\n' >"$d/proj/app.txt"
    git -C "$d/proj" add .codeo/config.json app.txt
    git -C "$d/proj" commit -q -m init

    # 1. TTY success: spinner, ✓, Done in ..., cursor restore, JSON on stdout.
    cat >"$d/run_tty.sh" <<DRV
#!/usr/bin/env bash
export PATH="$d/bin:\$PATH" HOME="$d/home" CODEO_HOST_MODE=claude
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset NO_COLOR CODEO_PROGRESS
cd "$d/proj"
"$bash_abs" "$repo/scripts/review.sh" run --backend claude qc "$d/proj/app.txt"
DRV
    chmod +x "$d/run_tty.sh"
    "$pty_run" "$d/tty" "$bash_abs $d/run_tty.sh" </dev/null >/dev/null 2>&1 || fail "review.sh TTY failed"

    has_utf8_spinner "$d/tty" || fail "review.sh missing UTF-8 spinner on TTY"
    LC_ALL=C grep -q $'\033\[?25h' "$d/tty" || fail "review.sh missing cursor restore"
    grep -Fq 'running claude review (qc)...' "$d/tty" || fail "review.sh missing spinner description"
    grep -Fq '✓' "$d/tty" || fail "review.sh missing checkmark"
    grep -Fq 'Done in ' "$d/tty" || fail "review.sh missing Done summary"
    grep -Fq '"All clear"' "$d/tty" || fail "review.sh lost JSON output"

    # 2. TTY failure: settles with ✗ and keeps exit 13.
    cat >"$d/run_fail.sh" <<DRV
#!/usr/bin/env bash
export PATH="$d/bin:\$PATH" HOME="$d/home" CODEO_HOST_MODE=claude STUB_CLAUDE_FAIL=1
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset NO_COLOR CODEO_PROGRESS
cd "$d/proj"
rc=0
"$bash_abs" "$repo/scripts/review.sh" run --backend claude qc "$d/proj/app.txt" || rc=\$?
printf '%s\n' "\$rc" >"$d/fail.rc"
DRV
    chmod +x "$d/run_fail.sh"
    "$pty_run" "$d/fail.tty" "$bash_abs $d/run_fail.sh" </dev/null >/dev/null 2>&1 || true
    [[ "$(cat "$d/fail.rc" 2>/dev/null || true)" == "13" ]] || fail "review.sh failure exit was '$(cat "$d/fail.rc" 2>/dev/null || true)', expected 13"
    grep -Fq '✗' "$d/fail.tty" || fail "review.sh failure missing ✗ mark"
    LC_ALL=C grep -q $'\033\[?25h' "$d/fail.tty" || fail "review.sh failure did not restore cursor"

    # 3. Plain non-TTY: exact JSON on stdout, zero progress/ANSI/CR on stderr.
    (
        export PATH="$d/bin:$PATH" HOME="$d/home" CODEO_HOST_MODE=claude
        unset CODEO_PROGRESS NO_COLOR
        cd "$d/proj"
        "$bash_abs" "$repo/scripts/review.sh" run --backend claude qc "$d/proj/app.txt" >"$d/out" 2>"$d/err"
    ) || fail "review.sh non-TTY failed"
    jq -e '.summary == "All clear"' "$d/out" >/dev/null 2>&1 || fail "review.sh non-TTY stdout not valid JSON"
    ! has_esc "$d/err" || fail "review.sh non-TTY emitted ANSI"
    ! has_cr "$d/err" || fail "review.sh non-TTY emitted CR"
    ! grep -Fq 'Done in ' "$d/err" || fail "review.sh non-TTY emitted Done summary"

    # 4. review.sh status on TTY (spinner + ✓ + cursor restore) and non-TTY (zero stderr).
    cat >"$d/bin/claude_auth" <<'STUB'
#!/usr/bin/env bash
sleep 0.3
printf '{"loggedIn":true}\n'
STUB
    chmod +x "$d/bin/claude_auth"
    jq --arg cmd "claude_auth" '.review.claude.command = $cmd' "$d/proj/.codeo/config.json" >"$d/proj/.codeo/config.json.new"
    mv "$d/proj/.codeo/config.json.new" "$d/proj/.codeo/config.json"
    cat >"$d/run_status.sh" <<DRV
#!/usr/bin/env bash
export PATH="$d/bin:\$PATH" HOME="$d/home" CODEO_HOST_MODE=claude
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset NO_COLOR CODEO_PROGRESS
cd "$d/proj"
"$bash_abs" "$repo/scripts/review.sh" status --backend claude
DRV
    chmod +x "$d/run_status.sh"
    "$pty_run" "$d/st.tty" "$bash_abs $d/run_status.sh" </dev/null >/dev/null 2>&1 || fail "review.sh status TTY failed"
    has_utf8_spinner "$d/st.tty" || fail "review.sh status missing UTF-8 spinner"
    LC_ALL=C grep -q $'\033\[?25h' "$d/st.tty" || fail "review.sh status missing cursor restore"
    grep -Fq 'sign-in=yes' "$d/st.tty" || fail "review.sh status lost stdout"
    (
        export PATH="$d/bin:$PATH" HOME="$d/home" CODEO_HOST_MODE=claude
        unset CODEO_PROGRESS NO_COLOR
        cd "$d/proj"
        "$bash_abs" "$repo/scripts/review.sh" status --backend claude >"$d/st.out" 2>"$d/st.err"
    ) || fail "review.sh status non-TTY failed"
    [[ ! -s "$d/st.err" ]] || fail "review.sh status non-TTY wrote stderr: $(cat "$d/st.err")"
    grep -Fq 'sign-in=yes' "$d/st.out" || fail "review.sh status non-TTY stdout changed"
}

t_wiki_progress() {
    local d="$scratch/wiki"
    mkdir -p "$d/home" "$d/stage"
    git init -q --bare "$d/origin.git"
    git init -q --bare "$d/wiki.git"

    git init -q -b main "$d/proj"
    git -C "$d/proj" remote add origin "$d/origin.git"
    mkdir -p "$d/proj/.codeo" "$d/proj/docs"
    cat >"$d/proj/.codeo/config.json" <<'JSON'
{
  "schema": 1,
  "codename": "demo",
  "repo": { "owner": "acme", "name": "demo" },
  "baseBranch": "main",
  "wiki": { "publish": true }
}
JSON
    printf '# Demo\n' >"$d/proj/README.md"
    printf '# Guide\n' >"$d/proj/docs/guide.md"
    git -C "$d/proj" add .
    git -C "$d/proj" commit -q -m init
    git -C "$d/proj" push -q origin main

    # Seed the bare wiki repo with an initial commit.
    git clone -q "$d/wiki.git" "$d/wseed"
    printf '# Home\n' >"$d/wseed/Home.md"
    git -C "$d/wseed" add Home.md
    git -C "$d/wseed" commit -q -m "initial wiki"
    git -C "$d/wseed" push -q origin HEAD

    # Rewrite github.com wiki URL via insteadOf to our local bare wiki repo.
    cat >"$d/home/.gitconfig" <<CFG
[user]
    name = Progress Test
    email = progress@example.com
[url "file://$d/wiki.git"]
    insteadOf = https://github.com/acme/demo.wiki.git
CFG

    # Wrap git with a small delay on fetch/clone/push so the TTY spinner animates visibly.
    mkdir -p "$d/bin"
    local real_git
    real_git=$(command -v git)
    cat >"$d/bin/git" <<STUB
#!/usr/bin/env bash
case " \$* " in
    *" clone "* | *" fetch "* | *" push "* | *" ls-remote "*) sleep 0.2 ;;
esac
exec "$real_git" "\$@"
STUB
    chmod +x "$d/bin/git"

    # 1. TTY clone + publish: [1/2]..[2/2], [1/3]..[3/3], UTF-8 spinner, ✓, Done in ..., stdout intact.
    cat >"$d/run_tty.sh" <<DRV
#!/usr/bin/env bash
set -euo pipefail
export PATH="$d/bin:\$PATH" HOME="$d/home" GIT_CONFIG_GLOBAL="$d/home/.gitconfig"
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset NO_COLOR CODEO_PROGRESS
cd "$d/proj"
"$bash_abs" "$repo/scripts/wiki.sh" clone "$d/wclone"
printf '# Updated Home\n' >"$d/wclone/Home.md"
git -C "$d/wclone" add -A
tree=\$(git -C "$d/wclone" write-tree)
"$bash_abs" "$repo/scripts/wiki.sh" publish "$d/wclone" --confirmed --tree "\$tree"
DRV
    chmod +x "$d/run_tty.sh"
    "$pty_run" "$d/tty" "$bash_abs $d/run_tty.sh" </dev/null >/dev/null 2>&1 || fail "wiki.sh TTY failed"

    has_utf8_spinner "$d/tty" || fail "wiki.sh missing UTF-8 spinner on TTY"
    LC_ALL=C grep -q $'\033\[?25h' "$d/tty" || fail "wiki.sh missing cursor restore"
    grep -Fq '[1/2] wiki' "$d/tty" || fail "wiki.sh clone missing [1/2]"
    grep -Fq '[2/2] wiki' "$d/tty" || fail "wiki.sh clone missing [2/2]"
    grep -Fq '[1/3] verify' "$d/tty" || fail "wiki.sh publish missing [1/3]"
    grep -Fq '[2/3] commit' "$d/tty" || fail "wiki.sh publish missing [2/3]"
    grep -Fq '[3/3] push' "$d/tty" || fail "wiki.sh publish missing [3/3]"
    grep -Fq 'Done in ' "$d/tty" || fail "wiki.sh missing Done summary"
    grep -Fq 'wiki: published 1 page(s) at ' "$d/tty" || fail "wiki.sh lost publish stdout"

    # 2. TTY publish failure inside [1/3] verify settles [1/3] verify with ✗ before printing codeo: error.
    printf 'not markdown\n' >"$d/wclone/extra.txt"
    cat >"$d/run_pub_fail.sh" <<DRV
#!/usr/bin/env bash
export PATH="$d/bin:\$PATH" HOME="$d/home" GIT_CONFIG_GLOBAL="$d/home/.gitconfig"
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset NO_COLOR CODEO_PROGRESS
cd "$d/proj"
rc=0
"$bash_abs" "$repo/scripts/wiki.sh" publish "$d/wclone" --confirmed --tree "\$(git -C "$d/wclone" rev-parse HEAD^{tree})" || rc=\$?
printf '%s\n' "\$rc" >"$d/wfail.rc"
DRV
    chmod +x "$d/run_pub_fail.sh"
    "$pty_run" "$d/wfail.tty" "$bash_abs $d/run_pub_fail.sh" </dev/null >/dev/null 2>&1 || true
    [[ "$(cat "$d/wfail.rc" 2>/dev/null || true)" == "2" ]] || fail "wiki.sh verify fail rc was '$(cat "$d/wfail.rc" 2>/dev/null || true)', expected 2"
    grep -Fq '✗' "$d/wfail.tty" || fail "wiki.sh verify fail did not settle [1/3] verify with ✗"
    grep -Fq '[1/3] verify' "$d/wfail.tty" || fail "wiki.sh verify fail missing [1/3] verify"
    grep -Fq 'codeo: the wiki clone has a change beyond top-level pages: extra.txt' "$d/wfail.tty" || fail "wiki.sh verify fail lost error message"
    LC_ALL=C grep -q $'\033\[?25h' "$d/wfail.tty" || fail "wiki.sh verify fail did not restore cursor"
    rm -f "$d/wclone/extra.txt"

    # 3. Plain non-TTY stage: zero ANSI/CR, zero progress stderr.
    (
        export HOME="$d/home" GIT_CONFIG_GLOBAL="$d/home/.gitconfig"
        unset CODEO_PROGRESS NO_COLOR
        cd "$d/proj"
        "$bash_abs" "$repo/scripts/wiki.sh" stage "$d/stage" >"$d/out" 2>"$d/err"
    ) || fail "wiki.sh stage non-TTY failed"
    ! has_esc "$d/err" || fail "wiki.sh non-TTY emitted ANSI"
    ! has_cr "$d/err" || fail "wiki.sh non-TTY emitted CR"
    [[ ! -s "$d/err" ]] || fail "wiki.sh stage non-TTY wrote stderr: $(cat "$d/err")"
}

t_release_progress() {
    local d="$scratch/rel"
    mkdir -p "$d/bin" "$d/home" "$d/repo"
    make_stub_gh "$d/bin/gh" 0.1

    # Copy tracked release seed paths into scratch repo (same minimal set as release.test.sh).
    git init -q --bare "$d/origin.git"
    git init -q -b main "$d/repo"
    git -C "$d/repo" remote add origin "$d/origin.git"
    local p f
    for p in .claude-plugin .codeo/config.json .codeo/overlays .devcontainer .sbx templates scripts lib tools install.sh CHANGELOG.md changelog.d; do
        while IFS= read -r f; do
            [[ -e "$repo/$f" ]] || continue
            mkdir -p "$d/repo/$(dirname "$f")"
            cp -p "$repo/$f" "$d/repo/$f"
        done < <(git -C "$repo" ls-files -- "$p")
    done
    # Ensure a changelog fragment exists for v99.0.0 assemble.
    mkdir -p "$d/repo/changelog.d"
    printf -- '- Test progress release entry (#598).\n' >"$d/repo/changelog.d/999.md"
    git -C "$d/repo" add -A
    git -C "$d/repo" commit -q -m "seed"
    git -C "$d/repo" push -q origin main
    git -C "$d/repo" checkout -q -b release/v99.0.0

    # 1. TTY prepare: [1/5]..[5/5], UTF-8 spinner, ✓, Done in ..., cursor restore, stdout intact.
    cat >"$d/run_prep.sh" <<DRV
#!/usr/bin/env bash
set -euo pipefail
export PATH="$d/bin:\$PATH" HOME="$d/home"
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset NO_COLOR CODEO_PROGRESS
cd "$d/repo"
"$bash_abs" tools/release.sh prepare v99.0.0 --date 2026-12-25
DRV
    chmod +x "$d/run_prep.sh"
    "$pty_run" "$d/prep.tty" "$bash_abs $d/run_prep.sh" </dev/null >/dev/null 2>&1 || fail "release.sh prepare TTY failed"

    has_utf8_spinner "$d/prep.tty" || fail "release.sh prepare missing UTF-8 spinner"
    LC_ALL=C grep -q $'\033\[?25h' "$d/prep.tty" || fail "release.sh prepare missing cursor restore"
    grep -Fq '[1/5] preflight' "$d/prep.tty" || fail "release.sh prepare missing [1/5]"
    grep -Fq '[5/5] checksums' "$d/prep.tty" || fail "release.sh prepare missing [5/5]"
    grep -Fq 'Done in ' "$d/prep.tty" || fail "release.sh prepare missing Done summary"
    grep -Fq 'release: prepared v99.0.0' "$d/prep.tty" || fail "release.sh prepare lost stdout"

    # Commit the prepared release onto main so publish --dry-run can verify it.
    git -C "$d/repo" add -A
    git -C "$d/repo" commit -q -m "release v99.0.0"
    git -C "$d/repo" checkout -q main
    git -C "$d/repo" merge -q --ff-only release/v99.0.0
    git -C "$d/repo" push -q origin main

    # 2. TTY publish --dry-run: [1/5]..[5/5], spinner during slow test suite, Done in ... · Next:.
    cat >"$d/run_pub.sh" <<DRV
#!/usr/bin/env bash
set -euo pipefail
export PATH="$d/bin:\$PATH" HOME="$d/home" CODEO_RELEASE_TEST_CMD="sleep 0.35"
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset NO_COLOR CODEO_PROGRESS
cd "$d/repo"
"$bash_abs" tools/release.sh publish v99.0.0 --dry-run --yes
DRV
    chmod +x "$d/run_pub.sh"
    "$pty_run" "$d/pub.tty" "$bash_abs $d/run_pub.sh" </dev/null >/dev/null 2>&1 || fail "release.sh publish --dry-run TTY failed"

    has_utf8_spinner "$d/pub.tty" || fail "release.sh publish missing UTF-8 spinner"
    grep -Fq '[3/5] tests' "$d/pub.tty" || fail "release.sh publish missing [3/5] tests"
    grep -Fq '[5/5] dry-run' "$d/pub.tty" || fail "release.sh publish missing [5/5] dry-run"
    grep -Fq 'Done in ' "$d/pub.tty" || fail "release.sh publish missing Done summary"
    grep -Fq 'release: dry run, every check passed for v99.0.0' "$d/pub.tty" || fail "release.sh publish lost stdout"

    # 3. Plain non-TTY publish --dry-run: zero ANSI/CR, zero progress lines on stderr.
    (
        export PATH="$d/bin:$PATH" HOME="$d/home" CODEO_RELEASE_TEST_CMD="true"
        unset CODEO_PROGRESS NO_COLOR
        cd "$d/repo"
        "$bash_abs" tools/release.sh publish v99.0.0 --dry-run --yes >"$d/pub.out" 2>"$d/pub.err"
    ) || fail "release.sh publish non-TTY failed"
    ! has_esc "$d/pub.err" || fail "release.sh non-TTY emitted ANSI"
    ! has_cr "$d/pub.err" || fail "release.sh non-TTY emitted CR"
    ! grep -Fq '[1/5]' "$d/pub.err" || fail "release.sh non-TTY emitted progress steps"
    ! grep -Fq 'Done in ' "$d/pub.err" || fail "release.sh non-TTY emitted Done summary"
    grep -Fq 'release: dry run, every check passed for v99.0.0' "$d/pub.out" || fail "release.sh non-TTY stdout changed"

    # 4. TTY live publish [5/7]..[7/7] with CODEO_RELEASE_CONFIRM=1, stub gh release create URL, and curl verification.
    cat >"$d/bin/gh" <<STUB
#!/usr/bin/env bash
case "\${1:-} \${2:-}" in
    "auth status") exit 0 ;;
    "release create")
        sleep 0.25
        printf 'https://github.com/kbajpai/codeo/releases/tag/%s\n' "\$3"
        exit 0
        ;;
    "release view") exit 0 ;;
    "release download")
        shift 2
        local_dir=""
        while [[ \$# -gt 0 ]]; do
            case "\$1" in --dir) local_dir=\$2; shift 2 ;; *) shift ;; esac
        done
        cp "$d/repo/SHA256SUMS" "\$local_dir/SHA256SUMS"
        exit 0
        ;;
    *) exit 0 ;;
esac
STUB
    chmod +x "$d/bin/gh"
    cat >"$d/bin/curl" <<STUB
#!/usr/bin/env bash
url="" out=""
while [[ \$# -gt 0 ]]; do
    case "\$1" in -o) out=\$2; shift 2 ;; -*) shift ;; *) url=\$1; shift ;; esac
done
rel=\${url#*/v99.0.0/}
cp "$d/repo/\$rel" "\$out"
STUB
    chmod +x "$d/bin/curl"
    cat >"$d/run_live.sh" <<DRV
#!/usr/bin/env bash
set -euo pipefail
export PATH="$d/bin:\$PATH" HOME="$d/home" CODEO_RELEASE_TEST_CMD="true" CODEO_RELEASE_CONFIRM=1
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset NO_COLOR CODEO_PROGRESS
cd "$d/repo"
printf 'y\n' | "$bash_abs" tools/release.sh publish v99.0.0
DRV
    chmod +x "$d/run_live.sh"
    "$pty_run" "$d/live.tty" "$bash_abs $d/run_live.sh" </dev/null >/dev/null 2>&1 || fail "release.sh live publish TTY failed"
    grep -Fq '[5/7] tag' "$d/live.tty" || fail "release.sh live publish missing [5/7] tag"
    grep -Fq '[6/7] release' "$d/live.tty" || fail "release.sh live publish missing [6/7] release"
    grep -Fq '[7/7] verify' "$d/live.tty" || fail "release.sh live publish missing [7/7] verify"
    grep -Fq 'https://github.com/kbajpai/codeo/releases/tag/v99.0.0' "$d/live.tty" || fail "release.sh live publish lost gh release URL stdout"
    grep -Fq 'release: published v99.0.0' "$d/live.tty" || fail "release.sh live publish lost final stdout"
    grep -Fq 'Done in ' "$d/live.tty" || fail "release.sh live publish missing Done summary"

    # 5. Plain non-TTY prepare subcommand failure preserves exact exit code and adds no extra release: line.
    git -C "$d/repo" checkout -q -b release/v99.1.0
    printf '## Unreleased\n\n- leftover\n' >"$d/repo/CHANGELOG.md"
    git -C "$d/repo" add CHANGELOG.md
    git -C "$d/repo" commit -q -m "add unreleased"
    local prc=0
    (
        export PATH="$d/bin:$PATH" HOME="$d/home"
        unset CODEO_PROGRESS NO_COLOR
        cd "$d/repo"
        "$bash_abs" tools/release.sh prepare v99.1.0 --date 2026-12-25 >"$d/pfail.out" 2>"$d/pfail.err"
    ) || prc=$?
    [[ "$prc" -ne 0 ]] || fail "release.sh prepare expected non-zero on leftover Unreleased"
    ! grep -Fq 'release: changelog assemble failed' "$d/pfail.err" || fail "release.sh prepare added extra release: line on subcommand failure"
}

t_signal_cleanup_review() {
    local sig code d
    for sig in INT TERM; do
        code=130
        [[ "$sig" == TERM ]] && code=143
        d="$scratch/sig-$sig"
        mkdir -p "$d/bin" "$d/home" "$d/proj/.codeo"
        cat >"$d/bin/claude" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$\$" >"$d/child.pid"
sleep 15
STUB
        chmod +x "$d/bin/claude"
        git init -q -b main "$d/proj"
        cat >"$d/proj/.codeo/config.json" <<JSON
{
  "schema": 1,
  "codename": "demo",
  "repo": { "owner": "acme", "name": "demo" },
  "baseBranch": "main",
  "review": { "backend": "claude", "claude": { "command": "claude", "timeout": 30 } }
}
JSON
        printf 'hello\n' >"$d/proj/app.txt"
        git -C "$d/proj" add .
        git -C "$d/proj" commit -q -m init

        cat >"$d/driver.sh" <<DRV
#!/usr/bin/env bash
export PATH="$d/bin:\$PATH" HOME="$d/home" CODEO_HOST_MODE=claude
export TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8
unset NO_COLOR CODEO_PROGRESS
cd "$d/proj"
# Run review.sh in the foreground so it inherits SIGINT=DEFAULT (backgrounding in a non-interactive
# shell ignores SIGINT per POSIX); record its PID via a wrapper that execs review.sh.
cat >"$d/exec_rev.sh" <<'EX'
#!/usr/bin/env bash
printf '%s\n' "\$\$" >"$d/review.pid"
exec "$bash_abs" "$repo/scripts/review.sh" run --backend claude qc "$d/proj/app.txt"
EX
chmod +x "$d/exec_rev.sh"
rc=0
"$d/exec_rev.sh" || rc=\$?
printf '%s\n' "\$rc" >"$d/rc"
DRV
        chmod +x "$d/driver.sh"
        (
            perl -e '$SIG{INT} = $SIG{QUIT} = "DEFAULT"; exec @ARGV or die "exec: $!\n"' \
                "$pty_run" "$d/tty" "$bash_abs $d/driver.sh" </dev/null >/dev/null 2>&1
        ) &
        local runner_pid=$!
        local tries=0
        while [[ ( ! -s "$d/review.pid" || ! -s "$d/child.pid" ) && $tries -lt 80 ]]; do
            sleep 0.05
            tries=$((tries + 1))
        done
        if [[ ! -s "$d/review.pid" ]]; then
            kill "$runner_pid" 2>/dev/null || true
            wait "$runner_pid" 2>/dev/null || true
            fail "review $sig never started"
            continue
        fi
        sleep 0.25
        local rpid cpid got_rc
        rpid=$(cat "$d/review.pid")
        cpid=$(cat "$d/child.pid" 2>/dev/null || true)
        kill "-$sig" "$rpid" 2>/dev/null || true
        wait "$runner_pid" 2>/dev/null || true

        got_rc=$(cat "$d/rc" 2>/dev/null || true)
        [[ "$got_rc" == "$code" ]] || fail "review $sig exit code was '${got_rc:-missing}', expected $code"
        LC_ALL=C grep -q $'\033\[?25h' "$d/tty" || fail "review $sig did not restore cursor"
        if [[ -n "$cpid" ]] && kill -0 "$cpid" 2>/dev/null; then
            kill -9 "$cpid" 2>/dev/null || true
            fail "review $sig left orphan child pid $cpid"
        fi
    done
}

cases=(
    t_codeo_init_progress
    t_doctor_progress
    t_review_progress
    t_wiki_progress
    t_release_progress
    t_signal_cleanup_review
)

for c in "${cases[@]}"; do
    current=$c
    "$c"
done

if [[ "$failures" -gt 0 ]]; then
    printf 'script-progress.test: %d failure(s)\n' "$failures"
    exit 1
fi
printf 'script-progress.test: all %d cases passed\n' "${#cases[@]}"
