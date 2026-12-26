#!/usr/bin/env bash
# Exercises examples/csharp-angular: its suites merge into a project's config and doctor resolves them
# (with stub dotnet, npm and kubectl), its Dockerfile equals the template outside the toolchain section,
# scripts/run-suites.sh stops at the first failing suite, and no manifest names a codeo project.
# Makes no network call.
#
#   example.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
ex="$plugin_root/examples/csharp-angular"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# A real agy may sit on this machine's PATH; no case may reach it.
# shellcheck source=fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"
PATH="$(path_without "$work/.realpath" agy)"
export PATH
export HOME="$work/home"
mkdir -p "$HOME" "$work/bin"

fail() { echo "FAIL: $1" >&2; exit 1; }

# Stubs: gh always fails (only the suites line is asserted); the toolchain binaries log their arguments.
# STUB_<tool>_EXIT sets the exit status, STUB_<tool>_FAILON fails only when the tool's first argument matches
# (kubectl and dotnet take the phase second, npm names it in the arguments), STUB_<tool>_SWALLOW drains stdin.
printf '#!/usr/bin/env bash\nexit 1\n' >"$work/bin/gh"
for t in dotnet npm kubectl; do
    cat >"$work/bin/$t" <<STUB
#!/usr/bin/env bash
echo "$t \$*" >>"\${STUB_LOG:-/dev/null}"
[[ -z \${STUB_${t}_SWALLOW:-} ]] || cat >/dev/null
[[ -z \${STUB_${t}_FAILON:-} || " \$* " != *" \$STUB_${t}_FAILON "* ]] || exit 1
exit "\${STUB_${t}_EXIT:-0}"
STUB
done
chmod +x "$work/bin"/*
export PATH="$work/bin:$PATH"

# A scratch project whose config carries the example's suites.
new_project() {
    local d="$work/$1"
    git init -q "$d"
    mkdir "$d/.codeo"
    jq -n --slurpfile s "$ex/codeo-suites.json" \
        '{schema:1,codename:"shop",repo:{owner:"acme-co",name:"shop"},baseBranch:"main",suites:$s[0]}' >"$d/.codeo/config.json"
    echo "$d"
}

suites_merge_into_a_config_and_doctor_resolves_them() {
    local d out
    [[ $(jq length "$ex/codeo-suites.json") -eq 3 ]] || fail "not three suites"
    d=$(new_project merged)
    out=$(cd "$d" && bash "$plugin_root/scripts/doctor.sh" 2>/dev/null || true)
    grep -q '^ok suites: 3 suite(s)' <<<"$out" || fail "suites not resolved: $(grep suites <<<"$out")"
}

the_dockerfile_extends_the_template_only_inside_its_section() {
    local strip='/^# ---- Project toolchain/,/^# ---- End project toolchain/d'
    diff <(sed "$strip" "$plugin_root/templates/containers/.devcontainer/Dockerfile") <(sed "$strip" "$ex/.devcontainer/Dockerfile") >"$work/dfdiff" ||
        fail "the example's Dockerfile differs from the template outside the toolchain section: $(cat "$work/dfdiff")"
    grep -q '^# ---- Project toolchain' "$ex/.devcontainer/Dockerfile" || fail "toolchain marker missing"
}

run_suites_stops_at_the_first_failure() {
    local d out
    d=$(new_project runs)
    out=$(cd "$d" && bash "$ex/scripts/run-suites.sh" 2>&1) || fail "all-stubs-passing run failed: $out"
    grep -q 'suite: k8s ok' <<<"$out" || fail "no pass line for the last suite: $out"
    if out=$(cd "$d" && STUB_dotnet_EXIT=1 bash "$ex/scripts/run-suites.sh" 2>&1); then fail "a failing suite exited 0"; fi
    grep -q 'suite: api FAIL' <<<"$out" || fail "failure not named: $out"
    ! grep -q 'suite: web' <<<"$out" || fail "ran past the failure: $out"
}

api_directory_resolves_to_exactly_one_solution_that_lists_the_test_project() {
    local files p
    files=$(find "$ex/api" -maxdepth 1 -type f \( -name '*.sln' -o -name '*.slnx' -o -name '*.csproj' \))
    [[ $(wc -l <<<"$files") -eq 1 && $files == *.slnx ]] || fail "api/ must hold exactly one solution file, found: $files"
    for p in Api/Api.csproj Api.Tests/Api.Tests.csproj; do
        grep -q "Path=\"$p\"" "$files" || fail "solution does not list $p"
        [[ -f $ex/api/$p ]] || fail "$p does not exist"
    done
}

run_suites_does_not_let_a_suite_swallow_the_rest() {
    local d out
    d=$(new_project swallow)
    out=$(cd "$d" && STUB_dotnet_SWALLOW=1 bash "$ex/scripts/run-suites.sh" 2>&1) || fail "run failed: $out"
    grep -q 'suite: web ok' <<<"$out" && grep -q 'suite: k8s ok' <<<"$out" || fail "later suites skipped: $out"
}

run_suites_fails_when_a_test_phase_fails() {
    local d out
    d=$(new_project testfail)
    if out=$(cd "$d" && STUB_LOG="$work/log" STUB_dotnet_FAILON=test bash "$ex/scripts/run-suites.sh" 2>&1); then fail "failing test phase exited 0"; fi
    grep -q 'suite: api FAIL' <<<"$out" || fail "failure not named: $out"
    grep -q 'dotnet build api' "$work/log" || fail "build did not run first"
}

run_suites_passes_arguments_through_bash_c() {
    local d
    d=$(new_project args)
    : >"$work/log"
    (cd "$d" && STUB_LOG="$work/log" bash "$ex/scripts/run-suites.sh" >/dev/null 2>&1) || fail "run failed"
    grep -qx 'npm web test -- --watch=false --browsers=ChromeHeadless' <(sed 's/--prefix //' "$work/log") || fail "arguments not intact: $(cat "$work/log")"
}

run_suites_fails_on_invalid_config() {
    local d
    d=$(new_project bad)
    echo '{not json' >"$d/.codeo/config.json"
    if (cd "$d" && bash "$ex/scripts/run-suites.sh" >"$work/out" 2>&1); then fail "invalid JSON exited 0"; fi
    grep -q 'run-suites:' "$work/out" || fail "no reason given"
    echo '{"schema":1,"suites":[]}' >"$d/.codeo/config.json"
    if (cd "$d" && bash "$ex/scripts/run-suites.sh" >"$work/out" 2>&1); then fail "zero suites exited 0"; fi
}

the_manifests_name_no_codeo_project() {
    local hits
    hits=$(grep -rInE 'kbajpai|codeo-([0-9]|<N>)' "$ex" || true)
    [[ -z $hits ]] || fail "a codeo name remains: $hits"
}

generate_web_names_a_pinned_cli_and_refuses_an_existing_app() {
    local d="$work/gw" log="$work/gw.log" line
    mkdir -p "$d/examples" "$d/bin"
    cp -R "$ex" "$d/examples/csharp-angular"
    # The example ships its generated app; start from an empty web/ as on a fresh generation.
    rm -rf "$d/examples/csharp-angular/web"
    mkdir -p "$d/examples/csharp-angular/web"
    : >"$d/examples/csharp-angular/web/.gitkeep"
    printf '#!/usr/bin/env bash\necho "npx $*" >>"%s"\n' "$log" >"$d/bin/npx"
    chmod +x "$d/bin/npx"
    : >"$log"
    (cd "$work" && PATH="$d/bin:$PATH" bash "$d/examples/csharp-angular/scripts/generate-web.sh" >"$work/out" 2>&1) || fail "generate-web failed: $(cat "$work/out")"
    grep -qx 'generated: examples/csharp-angular/web' "$work/out" || fail "no generated line: $(cat "$work/out")"
    line=$(cat "$log")
    [[ $line =~ @angular/cli@[0-9]+ && $line == *' new web '* && $line == *--skip-install* && $line == *--directory* ]] || fail "unexpected npx call: $line"
    [[ $(wc -l <"$log") -eq 1 ]] || fail "npx ran more than once"
    # A second run with an app in place refuses and runs nothing.
    : >"$d/examples/csharp-angular/web/angular.json"
    : >"$log"
    if PATH="$d/bin:$PATH" bash "$d/examples/csharp-angular/scripts/generate-web.sh" >"$work/out" 2>&1; then fail "an existing app exited 0"; fi
    grep -qx 'generate-web: examples/csharp-angular/web/angular.json already exists; nothing was run' "$work/out" || fail "no refusal line: $(cat "$work/out")"
    [[ ! -s $log ]] || fail "npx ran despite the refusal: $(cat "$log")"
    # Without npx it stops with one line.
    rm "$d/examples/csharp-angular/web/angular.json"
    # PATH holds only the tools the script uses before its npx check (dirname), so npx is absent wherever a host installs it.
    mkdir -p "$work/tools"
    ln -sf "$(command -v dirname)" "$work/tools/dirname"
    if PATH="$work/tools" "$BASH" "$d/examples/csharp-angular/scripts/generate-web.sh" >"$work/out" 2>&1; then fail "missing npx exited 0"; fi
    grep -q '^generate-web: npx not found' "$work/out" || fail "no npx message: $(cat "$work/out")"
    # The same minimal PATH with a stub npx passes the npx check (here it then refuses on the existing app).
    : >"$d/examples/csharp-angular/web/angular.json"
    ln -sf "$d/bin/npx" "$work/tools/npx"
    if PATH="$work/tools" "$BASH" "$d/examples/csharp-angular/scripts/generate-web.sh" >"$work/out" 2>&1; then fail "an existing app exited 0 with npx present"; fi
    grep -q 'already exists; nothing was run' "$work/out" || fail "npx present but the script stopped elsewhere: $(cat "$work/out")"
}

the_dockerfile_points_chrome_bin_at_a_no_sandbox_wrapper() {
    local df="$ex/.devcontainer/Dockerfile" bin
    bin=$(sed -n 's/^ENV CHROME_BIN=//p' "$df")
    [[ -n $bin ]] || fail "no ENV CHROME_BIN"
    grep -q "$bin" <(grep -v '^ENV CHROME_BIN=' "$df") || fail "the Dockerfile never creates $bin"
    grep -q -- '--no-sandbox' <(grep -E "$bin" "$df" | grep -v '^ENV') || fail "the wrapper $bin does not pass --no-sandbox"
}

host_run_refuses_without_docker_and_arguments() {
    local script="$ex/scripts/host-run.sh" tools="$work/host-run-tools" rc=0 bad
    # No argument: usage, exit 2 (checked before anything else).
    "$BASH" "$script" >"$work/out" 2>&1 || rc=$?
    [[ $rc -eq 2 ]] || fail "no argument exited $rc, not 2: $(cat "$work/out")"
    # PATH holds nothing: the script checks its argument and docker with builtins only, so docker is absent
    # wherever a host installs it.
    mkdir -p "$tools"
    rc=0
    PATH="$tools" "$BASH" "$script" owner/repo >"$work/out" 2>&1 || rc=$?
    [[ $rc -eq 1 ]] || fail "missing docker exited $rc, not 1: $(cat "$work/out")"
    [[ $(grep -c '^host-run: fail docker' "$work/out") -eq 1 ]] || fail "not exactly one docker line: $(cat "$work/out")"
    # An argument that is not owner/repo is refused before the tools are looked for.
    for bad in justarepo owner/repo/extra -owner/repo 'owner/re po' ''; do
        rc=0
        PATH="$tools" "$BASH" "$script" "$bad" >"$work/out" 2>&1 || rc=$?
        [[ $rc -eq 2 ]] || fail "argument '$bad' exited $rc, not 2: $(cat "$work/out")"
    done
    rc=0
    PATH="$tools" "$BASH" "$script" owner/repo extra >"$work/out" 2>&1 || rc=$?
    [[ $rc -eq 2 ]] || fail "two arguments exited $rc, not 2: $(cat "$work/out")"
}

host_run_ignores_codeo_overrides() {
    local script="$ex/scripts/host-run.sh" tools="$work/host-run-ovr" rc=0 t
    mkdir -p "$tools"
    # Scratch bin of symlinks and stubs: docker answers info, then records its environment and fails the build.
    ln -sf "$(command -v jq)" "$tools/jq"
    for t in git gh; do
        printf "#!%s\nexit 0\n" "$BASH" >"$tools/$t"
        chmod +x "$tools/$t"
    done
    cat >"$tools/docker" <<STUB
#!$BASH
[[ \$1 == info ]] && exit 0
export -p >"$work/docker-env"
exit 1
STUB
    chmod +x "$tools/docker"
    # Each run starts from a clean slate: the caller's own CODEO_* exports must not leak in (subshell, shell unset
    # because the scratch PATH has no env binary).
    (
        unset CODEO_CONTEXT CODEO_CHECKOUT CODEO_REPO_URL CODEO_RAW_URL CODEO_TRACK CODEO_HOME
        export CODEO_CONTEXT=/x CODEO_REPO_URL=https://example.invalid/r
        PATH="$tools" "$BASH" "$script" owner/repo >"$work/out" 2>&1
    ) || rc=$?
    [[ $rc -eq 1 ]] || fail "stubbed run exited $rc, not 1: $(cat "$work/out")"
    [[ $(grep -c '^host-run: note: ignoring ' "$work/out") -eq 1 ]] || fail "not exactly one ignoring line: $(cat "$work/out")"
    grep -qx 'host-run: note: ignoring CODEO_CONTEXT CODEO_REPO_URL' "$work/out" || fail "the note does not list both: $(cat "$work/out")"
    [[ -f $work/docker-env ]] || fail "the stub docker never ran its build"
    ! grep -Eq "CODEO_(CONTEXT|CHECKOUT|REPO_URL|RAW_URL|TRACK|HOME)=" "$work/docker-env" || fail "docker still sees an override: $(cat "$work/docker-env")"
    # Only CODEO_HOME set: the note lists exactly it.
    rc=0
    (
        unset CODEO_CONTEXT CODEO_CHECKOUT CODEO_REPO_URL CODEO_RAW_URL CODEO_TRACK CODEO_HOME
        export CODEO_HOME=/h
        PATH="$tools" "$BASH" "$script" owner/repo >"$work/out" 2>&1
    ) || rc=$?
    grep -qx 'host-run: note: ignoring CODEO_HOME' "$work/out" || fail "the note is not exactly CODEO_HOME: $(cat "$work/out")"
    # Only CODEO_CHECKOUT set: the note lists exactly it and docker never sees it.
    rc=0
    rm -f "$work/docker-env"
    (
        unset CODEO_CONTEXT CODEO_CHECKOUT CODEO_REPO_URL CODEO_RAW_URL CODEO_TRACK CODEO_HOME
        export CODEO_CHECKOUT=/c
        PATH="$tools" "$BASH" "$script" owner/repo >"$work/out" 2>&1
    ) || rc=$?
    grep -qx 'host-run: note: ignoring CODEO_CHECKOUT' "$work/out" || fail "the note is not exactly CODEO_CHECKOUT: $(cat "$work/out")"
    [[ -f $work/docker-env ]] || fail "the stub docker never ran its build"
    ! grep -q "CODEO_CHECKOUT=" "$work/docker-env" || fail "docker still sees CODEO_CHECKOUT: $(cat "$work/docker-env")"
    # Nothing set: no note.
    rc=0
    (
        unset CODEO_CONTEXT CODEO_CHECKOUT CODEO_REPO_URL CODEO_RAW_URL CODEO_TRACK CODEO_HOME
        PATH="$tools" "$BASH" "$script" owner/repo >"$work/out" 2>&1
    ) || rc=$?
    ! grep -q 'ignoring' "$work/out" || fail "a note was printed with nothing set: $(cat "$work/out")"
}

host_run_checks_the_toolchain_before_the_suites() {
    local script="$ex/scripts/host-run.sh" c i f x s
    # A full stubbed run is not feasible (clone, wizard, pushes) and the check is inline in the main flow, so this
    # asserts by line number that the container start, then the check, its FAIL line and its exit 1, then the suites
    # run come in that order. No test runs the failure path itself.
    c=$(grep -n 'codeo-container.sh issue' "$script" | grep -v '^[0-9]*:#' | head -1 | cut -d: -f1)
    i=$(grep -n '^if ! docker exec .*dotnet --version && node --version && kubectl version --client' "$script" | head -1 | cut -d: -f1)
    f=$(grep -n "^    echo 'host-run: FAIL issue container toolchain'" "$script" | head -1 | cut -d: -f1)
    x=$(awk -v s="${f:-0}" 'NR>s && /^    exit 1$/ {print NR; exit}' "$script")
    s=$(grep -n '^docker exec -w .* bash scripts/run-suites.sh' "$script" | head -1 | cut -d: -f1)
    [[ -n $c && -n $i && -n $f && -n $x && -n $s ]] || fail "a toolchain-check line is missing ($c $i $f $x $s)"
    [[ $c -lt $i && $i -lt $f && $f -lt $x && $x -lt $s ]] || fail "the toolchain check is out of order ($c $i $f $x $s)"
}

host_run_accepts_only_the_unreadable_base_config_of_plugin_allow() {
    local script="$ex/scripts/host-run.sh" re ok bad
    re=$(sed -n "s/^others=.*grep -Ev '\\(.*\\)' || true)\$/\\1/p" "$script")
    [[ -n $re ]] || fail "the accepted-failure pattern was not found in $script"
    ok=$(printf '%s\n' 'fail plugin-allow: cannot read origin/main:.codeo/config.json' 'fail ruleset-base: main lacks: deletion' 'fail ruleset-tags: no active tag ruleset restricts creation, update and deletion of v* tags' | grep -Ev "$re" || true)
    [[ -z $ok ]] || fail "an accepted failure is not accepted: $ok"
    for bad in 'fail plugin-allow: plugin.repo evil/codeo is not in the allow-list on origin/main' 'fail plugin-allow' 'fail plugin-allow: plugin.sha is not 40 hex characters'; do
        [[ -n $(printf '%s\n' "$bad" | grep -Ev "$re" || true) ]] || fail "accepted a plugin-allow failure that must stop the run: $bad"
    done
}

the_web_suite_installs_its_dependencies_before_it_builds() {
    local build
    build=$(jq -r '.[] | select(.name == "web") | .build' "$ex/codeo-suites.json")
    [[ $build == 'npm --prefix web install '*' && npm --prefix web run build' ]] || fail "the web build does not install before it builds: $build"
    [[ $build != *:* ]] || fail "the web build holds a colon, which codeo-init.sh's --suite split would break: $build"
}

the_dotnet_sdk_is_pinned_and_checked() {
    local df="$ex/.devcontainer/Dockerfile" run n name
    ! grep -q 'dotnet-install' "$df" || fail "the Dockerfile still names dotnet-install"
    n=$(grep -cE '^ARG DOTNET_SDK_VERSION=10\.0\.[0-9]+$' "$df" || true)
    [[ $n == 1 ]] || fail "expected one pinned ARG DOTNET_SDK_VERSION=10.0.<n>, found $n"
    for name in AMD64 ARM64; do
        n=$(grep -cE "^ARG DOTNET_SHA512_${name}=[0-9a-f]{128}\$" "$df" || true)
        [[ $n == 1 ]] || fail "expected one pinned ARG DOTNET_SHA512_${name} (128 hex digits), found $n"
    done
    run=$(sed -e ':a' -e '/\\$/{N;s/\\\n//;ba}' "$df" | grep 'builds\.dotnet\.microsoft\.com/dotnet/Sdk/\${DOTNET_SDK_VERSION}/' || true)
    [[ -n $run ]] || fail "no RUN downloads the SDK from builds.dotnet.microsoft.com/dotnet/Sdk/\${DOTNET_SDK_VERSION}/"
    [[ $run =~ builds\.dotnet\.microsoft\.com/dotnet/Sdk/.*sha512sum\ -c.*tar\  ]] || fail "the SDK RUN does not check sha512sum -c between the download and tar"
}

# The key RUN $1 compares the keyring fingerprints with ARG $2 and only then, past its exit 1, installs the key with $3 ($4 names the RUN).
the_key_is_compared_before_it_is_installed() {
    local run=$1 var=$2 inst=$3 label=$4 cmp before rest
    cmp="[ \"\$fp\" = \"\${${var}}\" ]"
    [[ $run == *"$cmp"* ]] || fail "the $label RUN does not compare \$fp with \${${var}}"
    before=${run%%"$cmp"*}
    [[ $before != *"$inst"* ]] || fail "the $label RUN installs the key before it compares the fingerprints"
    rest=${run#*"$cmp"}
    [[ $rest == *'exit 1'* ]] || fail "the $label RUN has no exit 1 after the fingerprint compare"
    rest=${rest#*'exit 1'}
    [[ $rest == *"$inst"* ]] || fail "the $label RUN does not install the key after the compare"
}

node_comes_from_nodesource_with_a_pinned_key() {
    local df="$ex/.devcontainer/Dockerfile" run n needle rest
    ! grep -qE 'setup_22|\| *bash' "$df" || fail "the Dockerfile still pipes NodeSource's setup script into bash"
    n=$(grep -cE '^ARG NODESOURCE_APT_FINGERPRINTS=[0-9A-F]{40}$' "$df" || true)
    [[ $n == 1 ]] || fail "expected one pinned ARG NODESOURCE_APT_FINGERPRINTS (40 hex digits), found $n"
    run=$(sed -e ':a' -e '/\\$/{N;s/\\\n//;ba}' "$df" | grep 'nodesource\.asc' | grep 'apt-get install' || true)
    [[ -n $run ]] || fail "no RUN installs nodejs from NodeSource's keyring"
    rest=$run
    for needle in 'curl' 'gpg --show-keys' 'nodesource keyring: fingerprints are' '/etc/apt/keyrings/nodesource.asc' 'apt-get install' 'nodejs'; do
        [[ $rest == *"$needle"* ]] || fail "the Node RUN lacks '$needle', or has it out of order"
        rest=${rest#*"$needle"}
    done
    # shellcheck disable=SC2016  # the literal $(...) text of the Dockerfile
    for needle in 'printf '"'"'Package: nodejs\nPin: origin deb.nodesource.com\nPin-Priority: 600\n'"'"' > /etc/apt/preferences.d/nodejs' '&& [ "$(node --version | cut -d. -f1)" = v22 ]'; do
        [[ $run == *"$needle"* ]] || fail "the Node RUN lacks '$needle'"
    done
    [[ $run == *'= v22 ]' ]] || fail "the Node RUN does not end with the v22 assertion"
    the_key_is_compared_before_it_is_installed "$run" NODESOURCE_APT_FINGERPRINTS 'install -m 0644 /tmp/nodesource.asc' Node
}

the_docker_apt_key_is_pinned_by_fingerprint() {
    local df="$ex/.devcontainer/Dockerfile" run n needle rest
    n=$(grep -cE '^ARG DOCKER_APT_FINGERPRINTS=[0-9A-F]{40}$' "$df" || true)
    [[ $n == 1 ]] || fail "expected one pinned ARG DOCKER_APT_FINGERPRINTS (40 hex digits), found $n"
    run=$(sed -e ':a' -e '/\\$/{N;s/\\\n//;ba}' "$df" | grep 'docker\.asc' | grep 'apt-get install' || true)
    [[ -n $run ]] || fail "no RUN installs docker-ce-cli from Docker's keyring"
    rest=$run
    for needle in 'download.docker.com/linux/ubuntu/gpg' 'gpg --show-keys' 'docker keyring: fingerprints are' 'exit 1' 'install -m 0644 /tmp/docker.asc /etc/apt/keyrings/docker.asc' 'apt-get install -y --no-install-recommends docker-ce-cli docker-buildx-plugin docker-compose-plugin'; do
        [[ $rest == *"$needle"* ]] || fail "the Docker RUN lacks '$needle', or has it out of order"
        rest=${rest#*"$needle"}
    done
    the_key_is_compared_before_it_is_installed "$run" DOCKER_APT_FINGERPRINTS 'install -m 0644 /tmp/docker.asc' Docker
}

the_key_compare_check_notices_a_dropped_compare() {
    local df="$ex/.devcontainer/Dockerfile" run cmp out
    run=$(sed -e ':a' -e '/\\$/{N;s/\\\n//;ba}' "$df" | grep 'docker\.asc' | grep 'apt-get install')
    # shellcheck disable=SC2016  # the literal ${...} text of the Dockerfile
    cmp='[ "$fp" = "${DOCKER_APT_FINGERPRINTS}" ]'
    out=$(the_key_is_compared_before_it_is_installed "$run" DOCKER_APT_FINGERPRINTS 'install -m 0644 /tmp/docker.asc' Docker 2>&1) || fail "the unmutated Docker RUN fails the compare check"
    out=$(the_key_is_compared_before_it_is_installed "${run/"$cmp"/}" DOCKER_APT_FINGERPRINTS 'install -m 0644 /tmp/docker.asc' Docker 2>&1) || true
    [[ $out == *FAIL* || $out == *"does not compare"* ]] || fail "dropping the Docker compare went unnoticed"
}

kubectl_is_pinned_and_checked() {
    local df="$ex/.devcontainer/Dockerfile" run n name needle rest
    ! grep -q 'stable\.txt' "$df" || fail "the Dockerfile still reads kubectl's version from stable.txt"
    n=$(grep -cE '^ARG KUBECTL_VERSION=v[0-9]+\.[0-9]+\.[0-9]+$' "$df" || true)
    [[ $n == 1 ]] || fail "expected one pinned ARG KUBECTL_VERSION=v<n>.<n>.<n>, found $n"
    for name in AMD64 ARM64; do
        n=$(grep -cE "^ARG KUBECTL_SHA256_${name}=[0-9a-f]{64}\$" "$df" || true)
        [[ $n == 1 ]] || fail "expected one pinned ARG KUBECTL_SHA256_${name} (64 hex digits), found $n"
    done
    run=$(sed -e ':a' -e '/\\$/{N;s/\\\n//;ba}' "$df" | grep 'dl\.k8s\.io/release/\${KUBECTL_VERSION}/' || true)
    [[ -n $run ]] || fail "no RUN downloads kubectl from dl.k8s.io/release/\${KUBECTL_VERSION}/"
    rest=$run
    for needle in 'KUBECTL_SHA256_AMD64' 'KUBECTL_SHA256_ARM64' 'no pinned kubectl for' 'exit 1' 'curl' '-o /tmp/kubectl' \
        'echo "${sum}  /tmp/kubectl" | sha256sum -c -' 'install -m 0755 /tmp/kubectl /usr/local/bin/kubectl' 'rm -f /tmp/kubectl' 'kubectl version --client'; do
        [[ $rest == *"$needle"* ]] || fail "the kubectl RUN lacks '$needle', or has it out of order"
        rest=${rest#*"$needle"}
    done
    [[ $run != *chmod* ]] || fail "the kubectl RUN still uses chmod instead of install -m 0755"
}

playwright_is_pinned_by_version() {
    local df="$ex/.devcontainer/Dockerfile" n
    n=$(grep -cE '^ARG PLAYWRIGHT_VERSION=[0-9]+\.[0-9]+\.[0-9]+$' "$df" || true)
    [[ $n == 1 ]] || fail "expected one pinned ARG PLAYWRIGHT_VERSION=<n>.<n>.<n>, found $n"
    grep -qF 'npx --yes playwright@${PLAYWRIGHT_VERSION} install' "$df" || fail "the Dockerfile does not run npx --yes playwright@\${PLAYWRIGHT_VERSION} install"
    ! grep -qF 'npx --yes playwright install' "$df" || fail "the Dockerfile still runs an unpinned npx playwright"
}

for c in suites_merge_into_a_config_and_doctor_resolves_them the_dockerfile_extends_the_template_only_inside_its_section \
    run_suites_stops_at_the_first_failure api_directory_resolves_to_exactly_one_solution_that_lists_the_test_project \
    run_suites_does_not_let_a_suite_swallow_the_rest run_suites_fails_when_a_test_phase_fails run_suites_passes_arguments_through_bash_c \
    run_suites_fails_on_invalid_config the_manifests_name_no_codeo_project \
    generate_web_names_a_pinned_cli_and_refuses_an_existing_app the_dockerfile_points_chrome_bin_at_a_no_sandbox_wrapper \
    host_run_refuses_without_docker_and_arguments host_run_ignores_codeo_overrides host_run_checks_the_toolchain_before_the_suites host_run_accepts_only_the_unreadable_base_config_of_plugin_allow the_web_suite_installs_its_dependencies_before_it_builds the_dotnet_sdk_is_pinned_and_checked node_comes_from_nodesource_with_a_pinned_key the_docker_apt_key_is_pinned_by_fingerprint the_key_compare_check_notices_a_dropped_compare kubectl_is_pinned_and_checked playwright_is_pinned_by_version; do
    "$c"
done
echo "all cases passed"
