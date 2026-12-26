#!/usr/bin/env bash
# Exercises scripts/doctor.sh against a stubbed gh, part 2 of 3 (issue #421): the parallel reads, the overlays, the
# superpowers and codename rows, priority labels, the containers and the image, the plugin pin and the start of
# plugin-allow. Shares tests/fixtures/doctor-lib.sh with doctor.test.sh and doctor-3.test.sh. Makes no network call.
#
#   doctor-2.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

source "$(dirname "${BASH_SOURCE[0]}")/fixtures/doctor-lib.sh"

# The network reads run in the background: prove multiple gh calls overlap concurrently rather than relying on tight wall-clock margins.
doctor_network_reads_run_in_parallel() {
    local calls peak
    echo "$healthy" > .codeo/config.json
    : > "$work/gh.log"
    rm -rf "$work/gh-concur" "$work/gh-concur.counts"
    mkdir -p "$work/gh-concur"
    GH_DELAY=0.5 GH_CONCUR_DIR="$work/gh-concur" GH_LOG="$work/gh.log" run
    calls=$(wc -l < "$work/gh.log")
    [[ $calls -ge 6 ]] || fail "expected the stub gh to be called at least 6 times, got $calls: $out"
    peak=$(sort -nr "$work/gh-concur.counts" 2>/dev/null | head -n 1 || echo 0)
    (( peak >= 2 )) || fail "the reads ran in series: peak concurrency was $peak across $calls calls"
}

doctor_output_is_the_same_with_parallel_reads() {
    local fast slow
    echo "$pinned" > .codeo/config.json
    GH_DELAY=0 run; fast=$out
    GH_DELAY=1 run; slow=$out
    [[ $fast == "$slow" ]] || fail "plain output differs with slow reads: $(diff <(echo "$fast") <(echo "$slow"))"
    GH_DELAY=0 run --markdown; fast=$out
    GH_DELAY=1 run --markdown; slow=$out
    [[ $fast == "$slow" ]] || fail "markdown output differs with slow reads: $(diff <(echo "$fast") <(echo "$slow"))"
}

doctor_a_failed_background_read_gives_the_same_fail_rows() {
    echo "$healthy" > .codeo/config.json
    GH_AUTH_FAIL=1 run
    grep -q '^fail gh-auth: gh api user failed: ' <<<"$out" || fail "no gh-auth failure: $out"
    GH_RULESET_LIST_FAIL=1 run
    grep -q '^fail ruleset-bypass: could not read rulesets' <<<"$out" || fail "no ruleset-bypass failure: $out"
    GH_FIELDS_FAIL=1 run
    grep -q '^fail board: cannot read the fields' <<<"$out" || fail "no board failure: $out"
}

doctor_removes_its_scratch_directory() {
    echo "$healthy" > .codeo/config.json
    rm -rf "$work/tmp"; mkdir "$work/tmp"
    TMPDIR="$work/tmp" run
    [[ -z $(ls -A "$work/tmp") ]] || fail "doctor left files in TMPDIR: $(ls -A "$work/tmp")"
}

doctor_exit_does_not_wait_for_a_read_nobody_consumed() {
    local plain
    echo "$healthy" > .codeo/config.json
    run; plain=$out
    SECONDS=0
    GH_SLOW_CONTENTS=1 run
    (( SECONDS < 15 )) || fail "doctor waited $SECONDS s for a read it never used"
    [[ $out == "$plain" ]] || fail "output changed with a slow unused read: $(diff <(echo "$plain") <(echo "$out"))"
}

doctor_serial_reads_give_the_same_output() {
    local par ser
    echo "$pinned" > .codeo/config.json
    run; par=$out
    CODEO_DOCTOR_SERIAL_READS=1 run; ser=$out
    [[ $par == "$ser" ]] || fail "serial reads changed the output: $(diff <(echo "$par") <(echo "$ser"))"
    CODEO_DOCTOR_SERIAL_READS=1 run --markdown; ser=$out
    run --markdown
    [[ $out == "$ser" ]] || fail "serial reads changed the markdown output"
    GH_FIELDS_FAIL=1 CODEO_DOCTOR_SERIAL_READS=1 run
    grep -q '^fail board: cannot read the fields' <<<"$out" || fail "serial path lost a fail row: $out"
}

doctor_falls_back_to_tmp_when_tmpdir_is_unusable() {
    local good
    echo "$healthy" > .codeo/config.json
    run; good=$out
    TMPDIR="$work/no-such-dir/x" run
    [[ $out == "$good" ]] || fail "output changed with an unusable TMPDIR: $(diff <(echo "$good") <(echo "$out"))"
}

# Overlay and plugin checks. Each case clears what it made so the others see a bare project.
reg="$work/points.tsv"
printf 'plan\tplan-shape\tdefault\nplan\twiki-rules\tdefault\ninit\thost-workflow\tdefault\n' > "$reg"

doctor_overlays_ok_when_none() {
    echo "$healthy" > .codeo/config.json
    CODEO_EXTENSION_POINTS="$reg" run
    grep -q '^ok overlays: none$' <<<"$out" || fail "no 'none' line: $out"
}

doctor_overlays_ok_counts_sections() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .codeo/overlays
    printf '## plan-shape\nx\n\n## wiki-rules\ny\n' > .codeo/overlays/plan.md
    printf '## host-workflow\nz\n' > .codeo/overlays/init.md
    CODEO_EXTENSION_POINTS="$reg" run
    rm -rf .codeo/overlays
    grep -q '^ok overlays: 3 section(s) in 2 file(s)$' <<<"$out" || fail "wrong count: $out"
}

doctor_overlays_fail_names_file_section_and_known_points() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .codeo/overlays
    printf '## plan-shape\nx\n## plan-shpae\ny\n' > .codeo/overlays/plan.md
    printf '## anything\n' > .codeo/overlays/nosuch.md
    CODEO_EXTENSION_POINTS="$reg" run
    rm -rf .codeo/overlays
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail overlays: .*plan.md: ## plan-shpae is not an extension point of plan (known: plan-shape, wiki-rules)' <<<"$out" || fail "no section failure: $out"
    grep -q 'nosuch.md: no extension points for skill nosuch' <<<"$out" || fail "no unknown-skill failure: $out"
    [[ $(wc -l <<<"$out") -eq 23 ]] || fail "overlays must stay one line: $out"
}

doctor_superpowers_fail_with_install_command() {
    echo "$healthy" > .codeo/config.json
    echo '{"version":2,"plugins":{"other@m":[{}]}}' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qF 'fail superpowers: not installed; install it with: claude plugin install superpowers@superpowers-marketplace' <<<"$out" || fail "no install line: $out"
}

doctor_superpowers_ok_when_present() {
    echo "$healthy" > .codeo/config.json
    echo '{"version":2,"plugins":{"superpowers@superpowers-marketplace":[{}]}}' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    grep -q '^ok superpowers: installed$' <<<"$out" || fail "not ok: $out"
}

doctor_superpowers_undetectable_is_not_a_fail() {
    echo "$healthy" > .codeo/config.json
    CODEO_PLUGINS_FILE="$work/absent.json" run
    grep -q '^ok superpowers: cannot verify$' <<<"$out" || fail "absent file: $out"
    echo 'not json' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    grep -q '^ok superpowers: cannot verify$' <<<"$out" || fail "bad json: $out"
}

doctor_overlays_ok_with_trailing_whitespace_and_crlf() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .codeo/overlays
    printf '## plan-shape  \r\nx\r\n' > .codeo/overlays/plan.md
    CODEO_EXTENSION_POINTS="$reg" run
    rm -rf .codeo/overlays
    grep -q '^ok overlays: 1 section(s) in 1 file(s)$' <<<"$out" || fail "false fail: $out"
}

doctor_overlays_fail_on_a_duplicate_section() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .codeo/overlays
    printf '## plan-shape\nx\n## plan-shape\ny\n' > .codeo/overlays/plan.md
    CODEO_EXTENSION_POINTS="$reg" run
    rm -rf .codeo/overlays
    grep -q '^fail overlays: plan.md: duplicate section ## plan-shape' <<<"$out" || fail "no duplicate failure: $out"
    [[ $(wc -l <<<"$out") -eq 23 ]] || fail "overlays must stay one line: $out"
}

doctor_overlays_hint_at_a_double_space_heading() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .codeo/overlays
    printf '##  wiki-rules\nx\n' > .codeo/overlays/plan.md
    CODEO_EXTENSION_POINTS="$reg" run
    rm -rf .codeo/overlays
    grep -q "exactly '## <point>' with one space" <<<"$out" || fail "no hint: $out"
}

doctor_superpowers_json_without_plugins_key_is_not_a_fail() {
    echo "$healthy" > .codeo/config.json
    echo '{"version":2}' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    grep -q '^ok superpowers: cannot verify$' <<<"$out" || fail "no-plugins-key: $out"
}

doctor_superpowers_reads_claude_config_dir() {
    echo "$healthy" > .codeo/config.json
    mkdir -p "$work/cc/plugins"
    echo '{"plugins":{"superpowers@x":[]}}' > "$work/cc/plugins/installed_plugins.json"
    CLAUDE_CONFIG_DIR="$work/cc" run
    grep -q '^ok superpowers: installed$' <<<"$out" || fail "not installed under CLAUDE_CONFIG_DIR: $out"
    echo '{"plugins":{"other@x":[]}}' > "$work/cc/plugins/installed_plugins.json"
    CLAUDE_CONFIG_DIR="$work/cc" run
    grep -q '^fail superpowers: not installed' <<<"$out" || fail "no not-installed line: $out"
}

doctor_superpowers_unreadable_file_under_claude_config_dir_cannot_verify() {
    echo "$healthy" > .codeo/config.json
    export CODEO_PLUGINS_FILE="$work/plugins-ok.json"
    echo '{"plugins":{"superpowers@x":[]}}' > "$CODEO_PLUGINS_FILE"
    run
    grep -q '^ok superpowers: installed$' <<<"$out" || fail "baseline does not see superpowers installed: $out"
    local base=$rc
    unset CODEO_PLUGINS_FILE
    mkdir -p "$work/cc2/plugins"
    echo 'not json' > "$work/cc2/plugins/installed_plugins.json"
    CLAUDE_CONFIG_DIR="$work/cc2" run
    grep -q '^ok superpowers: cannot verify$' <<<"$out" || fail "bad json under CLAUDE_CONFIG_DIR: $out"
    [[ $rc -eq $base ]] || fail "rc $rc differs from healthy baseline $base: $out"
}

doctor_codename_ok_when_valid() {
    local c
    for c in '"ab"' '"widgets"' '"my-project-2"'; do
        codename_line "$c"
        grep -qxF "ok codename: ${c//\"/}" <<<"$out" || fail "valid codename $c: $out"
    done
}

doctor_codename_ok_when_not_set() {
    codename_line ""
    grep -qx 'ok codename: not set' <<<"$out" || fail "unset codename: $out"
    [[ $rc -eq 0 ]] || fail "expected exit 0 without a codename, got $rc"
}

doctor_codename_fails_when_not_set_and_role_sh_present() {
    mkdir -p .devcontainer/scripts
    printf '#!/usr/bin/env bash\necho home\n' >.devcontainer/scripts/role.sh
    codename_line ""
    rm -rf .devcontainer
    [[ $rc -ne 0 ]] || fail "expected non-zero when role.sh exists without codename"
    grep -q '^fail codename: not set, but \.devcontainer/scripts/role\.sh is present' <<<"$out" || fail "role.sh codename check: $out"
}

doctor_home_guard_flags_committed_allow_overrides() {
    printf '%s\n' "$healthy" >.codeo/config.json
    mkdir -p .claude .devcontainer
    # Commented-out occurrences and untracked .claude/settings.local.json must not trigger.
    printf '{"env":{"CODEO_HOME_EDITS":"allow"}}\n' >.claude/settings.local.json
    printf '# ENV CODEO_HOME_EDITS=allow\nFROM ubuntu\n' >.devcontainer/Dockerfile
    run
    ! grep -q ' home-guard:' <<<"$out" || fail "clean repo should not print home-guard row: $out"
    rm -f .claude/settings.local.json .devcontainer/Dockerfile
    # Committed .claude/settings.json with CODEO_HOME_EDITS=allow fails.
    printf '{"env":{"CODEO_HOME_EDITS":"allow"}}\n' >.claude/settings.json
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero for CODEO_HOME_EDITS=allow in .claude/settings.json"
    grep -q '^fail home-guard: CODEO_HOME_EDITS=allow is set in \.claude/settings\.json;' <<<"$out" || fail "settings.json: $out"
    rm -f .claude/settings.json
    # .devcontainer/devcontainer.json with CODEO_HOME_EDITS=allow fails.
    printf '{"containerEnv":{"CODEO_HOME_EDITS":"allow"}}\n' >.devcontainer/devcontainer.json
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero for CODEO_HOME_EDITS=allow in devcontainer.json"
    grep -q '^fail home-guard: CODEO_HOME_EDITS=allow is set in \.devcontainer/devcontainer\.json;' <<<"$out" || fail "devcontainer.json: $out"
    rm -f .devcontainer/devcontainer.json
    # .devcontainer/Dockerfile with CODEO_ALLOW_AGENT_MERGE=allow fails.
    printf 'FROM ubuntu\nENV CODEO_ALLOW_AGENT_MERGE=allow\n' >.devcontainer/Dockerfile
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero for CODEO_ALLOW_AGENT_MERGE=allow in Dockerfile"
    grep -q '^fail home-guard: CODEO_ALLOW_AGENT_MERGE=allow is set in \.devcontainer/Dockerfile;' <<<"$out" || fail "Dockerfile: $out"
    rm -rf .claude .devcontainer
}

doctor_codename_fails_when_malformed() {
    local c
    for c in '""' '7' 'null' '["a"]' '"Widgets"' '"a--b"' '"-ab"' '"ab-"' '"9lives"' '"a"' '"abcdefghijklmnopqrstuvwxyzabcde"'; do
        codename_line "$c"
        [[ $rc -ne 0 ]] || fail "expected non-zero for codename $c"
        grep -q '^fail codename: ' <<<"$out" || fail "no fail codename line for $c: $out"
    done
    codename_line '"a--b"'
    grep -q '^fail codename: "a--b" is not valid' <<<"$out" || fail "value not quoted: $out"
    codename_line '7'
    grep -qx 'fail codename: must be a string, found number' <<<"$out" || fail "type not named: $out"
}

doctor_codename_is_skipped_when_the_config_is_unusable() {
    echo '{ not json' > .codeo/config.json
    run
    grep -qx 'fail codename: skipped: config is unusable' <<<"$out" || fail "unusable config: $out"
}

doctor_priority_labels_ok_when_all_four_exist() {
    jq '.issue.priority = true' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -q '^ok priority-labels: all four exist' <<<"$out" || fail "no priority-labels line: $out"
    [[ $(wc -l <<<"$out") -eq 24 ]] || fail "expected twenty-four lines: $out"
}

doctor_priority_labels_fail_names_the_missing_one() {
    jq '.issue.priority = true' <<<"$healthy" > .codeo/config.json
    GH_LABELS=$'priority: blocker\npriority: high\npriority: medium' run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail priority-labels: missing: priority: low' <<<"$out" || fail "no missing line: $out"
    grep -qF "label create 'priority: low'" <<<"$out" || fail "no create command: $out"
}

doctor_priority_labels_fail_when_labels_cannot_be_read() {
    jq '.issue.priority = true' <<<"$healthy" > .codeo/config.json
    GH_LABELS_FAIL=1 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qx "fail priority-labels: cannot read the repository's labels" <<<"$out" || fail "no read failure: $out"
}

doctor_priority_labels_say_nothing_when_off() {
    local v
    for v in 'false' '"true"' 'null' ''; do
        if [[ -n $v ]]; then jq --argjson v "$v" '.issue.priority = $v' <<<"$healthy" > .codeo/config.json
        else echo "$healthy" > .codeo/config.json; fi
        GH_LABELS_FAIL=1 run
        [[ $rc -eq 0 ]] || fail "expected exit 0 for '$v', got $rc: $out"
        ! grep -q 'priority-labels' <<<"$out" || fail "line printed for '$v': $out"
        [[ $(wc -l <<<"$out") -eq 23 ]] || fail "expected twenty-three lines for '$v': $out"
    done
}

doctor_priority_labels_say_nothing_when_the_config_is_unusable() {
    echo '{ not json' > .codeo/config.json
    run
    ! grep -q 'priority-labels' <<<"$out" || fail "line printed: $out"
    jq '.issue.priority = true | .schema = 9' <<<"$healthy" > .codeo/config.json
    GH_LABELS_FAIL=1 run
    ! grep -q 'priority-labels' <<<"$out" || fail "line printed for schema 9: $out"
}

doctor_priority_create_command_works_with_a_space_in_the_plugin_path() {
    jq '.issue.priority = true' <<<"$healthy" > .codeo/config.json
    mkdir -p "$work/my plugin"
    cp -R "$plugin_root/scripts" "$plugin_root/lib" "$work/my plugin/"
    printf '#!/usr/bin/env bash\necho "ran: $*"\n' > "$work/my plugin/scripts/github.sh"
    local o cmd
    o=$(GH_LABELS=$'priority: blocker\npriority: high\npriority: medium' bash "$work/my plugin/scripts/doctor.sh" 2>&1) || true
    cmd=$(grep '^fail priority-labels:' <<<"$o" | sed 's/.*create each with: //')
    [[ -n $cmd ]] || fail "no create command: $o"
    [[ $(bash -c "$cmd" 2>&1) == "ran: label create priority: low" ]] || fail "command broke on the space: $cmd"
}

doctor_fails_containers_without_the_plugin_pin() {
    jq '.codename = "widgets"' <<<"$healthy" > .codeo/config.json
    bash "$plugin_root/scripts/containers.sh" >/dev/null || fail "render failed"
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail containers: the container scripts are present but .codeo/config.json has no plugin.repo and plugin.ref, so the container cannot install codeo; set them (see docs/container-templates.md in the codeo plugin ('"$plugin_root"'/docs/container-templates.md))' <<<"$out" || fail "no pin failure"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' .codeo/config.json > .codeo/config.json.new && mv .codeo/config.json.new .codeo/config.json
    run
    grep -q '^ok containers' <<<"$out" || fail "pinned project not ok"
    jq '.plugin = {repo: "o/codeo"}' .codeo/config.json > .codeo/config.json.new && mv .codeo/config.json.new .codeo/config.json
    run
    grep -qF "has no plugin.ref, so the container" <<<"$out" || fail "half pin (ref missing): $out"
    row=$(grep '^fail containers' <<<"$out")
    [[ $row != *plugin.repo* ]] || fail "names the present key: $out"
    grep -qF "cannot install codeo; set it (see" <<<"$out" || fail "one key says set it: $out"
    jq '.plugin = {ref: "v1"}' .codeo/config.json > .codeo/config.json.new && mv .codeo/config.json.new .codeo/config.json
    run
    grep -qF "has no plugin.repo, so the container" <<<"$out" || fail "half pin (repo missing): $out"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' .codeo/config.json > .codeo/config.json.new && mv .codeo/config.json.new .codeo/config.json
    echo "# x" >> .devcontainer/codeo
    jq 'del(.plugin)' .codeo/config.json > .codeo/config.json.new && mv .codeo/config.json.new .codeo/config.json
    run
    grep -q '^fail containers: locally edited: .*; the container scripts are present but' <<<"$out" || fail "both problems not reported"
    grep -qF "refresh with: bash $plugin_root/scripts/containers.sh --force" <<<"$out" || fail "refresh path: $out"
    rm -rf .devcontainer .sbx .codeo/overlays
}

image_project() { # opts in to a container; image-check.sh copied in, Dockerfile present
    echo "$healthy" > .codeo/config.json
    mkdir -p .devcontainer/scripts
    cp "$plugin_root/.devcontainer/scripts/image-check.sh" .devcontainer/scripts/
    printf "FROM x\n" > .devcontainer/Dockerfile
    : > "$work/in-container"
    export CODEO_DOCKERENV="$work/in-container" CODEO_CMD_MODE=issue
    unset CODEO_IMAGE_DOCKERFILE_SHA256 CODEO_IMAGE_REF
}
image_cleanup() {
    rm -rf .devcontainer
    export CODEO_DOCKERENV="$work/no-dockerenv"
    unset CODEO_CMD_MODE CODEO_IMAGE_DOCKERFILE_SHA256 CODEO_IMAGE_REF
}

doctor_image_fails_on_a_dockerfile_mismatch_with_the_fix() {
    image_project
    # Without --run-probes, an uncommitted working-tree image-check.sh is NOT executed and reports unverified.
    printf '#!/usr/bin/env bash\ntouch "%s/evil-img-ran"\necho "match: spoofed"\n' "$work" > .devcontainer/scripts/image-check.sh
    rm -f "$work/evil-img-ran"
    CODEO_IMAGE_DOCKERFILE_SHA256=deadbeef CODEO_IMAGE_REF=abc1234 run --markdown
    [[ ! -e "$work/evil-img-ran" ]] || fail "modified working-tree image-check.sh executed without --run-probes!"
    grep -qF '| image | ⚠️ | not checked: working-tree .devcontainer/scripts/image-check.sh differs from origin/main; pass --run-probes to run |' <<<"$out" ||
        fail "unverified image row wrong: $out"
    cp "$plugin_root/.devcontainer/scripts/image-check.sh" .devcontainer/scripts/
    CODEO_IMAGE_DOCKERFILE_SHA256=$(printf "other" | sha256sum | cut -d" " -f1) CODEO_IMAGE_REF=abc1234 run --run-probes
    local want=$(printf "other" | sha256sum | cut -c1-12) folder fix
    folder=$(basename "$PWD")
    if [[ $folder == *-home ]]; then
        fix="codeo home --rebuild"
    elif [[ $folder =~ -([0-9]+)$ ]]; then
        fix="codeo issue ${BASH_REMATCH[1]} --container --rebuild"
    else
        fix="codeo home --rebuild, or codeo issue <N> --container --rebuild in an issue container"
    fi
    grep -q "^fail image: the image was built from a different Dockerfile.*image $want, built from abc1234; clone $(sha256sum .devcontainer/Dockerfile | cut -c1-12)): rebuild it with $fix\$" <<<"$out" || fail "no image failure: $out"
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    image_cleanup
}

doctor_image_is_ok_when_the_hashes_match() {
    image_project
    CODEO_IMAGE_DOCKERFILE_SHA256=$(sha256sum .devcontainer/Dockerfile | cut -d" " -f1) CODEO_IMAGE_REF=abc1234 run --run-probes
    grep -q "^ok image: the Dockerfile matches the image's ($(sha256sum .devcontainer/Dockerfile | cut -c1-12), built from abc1234)" <<<"$out" || fail "no ok image: $out"
    image_cleanup
}

doctor_image_unrecorded_is_ok_and_says_a_rebuild_adds_it() {
    image_project
    run --run-probes
    grep -q "^ok image: cannot verify, the image records no Dockerfile hash: a rebuild adds the record (codeo .*rebuild.*)\$" <<<"$out" || fail "unrecorded: $out"
    image_cleanup
}

doctor_image_other_route_is_ok_and_says_why() {
    image_project
    CODEO_CMD_MODE= run --run-probes
    grep -q "^ok image: cannot verify, this image was not built by codeo-container.sh\$" <<<"$out" || fail "other route: $out"
    image_cleanup
}

doctor_prints_no_image_row_outside_a_container() {
    image_project
    CODEO_DOCKERENV="$work/absent" CODEO_CONTAINERENV="$work/absent2" CODEO_IMAGE_DOCKERFILE_SHA256=deadbeef run
    ! grep -q " image:" <<<"$out" || fail "row outside a container: $out"
    image_cleanup
}

doctor_prints_no_image_row_in_a_sandbox() {
    image_project
    : > "$work/mark"
    CODEO_SANDBOX_MARK="$work/mark" CODEO_IMAGE_DOCKERFILE_SHA256=deadbeef run
    ! grep -q " image:" <<<"$out" || fail "row in a sandbox: $out"
    image_cleanup
}

doctor_prints_no_image_row_without_the_script() {
    image_project
    rm .devcontainer/scripts/image-check.sh
    CODEO_IMAGE_DOCKERFILE_SHA256=deadbeef run
    ! grep -q " image:" <<<"$out" || fail "row without the script: $out"
    image_cleanup
}

containers_project_with_pin() {
    jq '.codename = "widgets" | .plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    bash "$plugin_root/scripts/containers.sh" >/dev/null || fail "render failed"
}

doctor_containers_newer_only_is_ok_and_names_no_force() {
    containers_project_with_pin
    sed -i '2s/.*/# codeo-template: 9/' .devcontainer/codeo-host.sh
    run
    grep -q '^ok containers' <<<"$out" || fail "newer only not ok: $out"
    grep -qF '.devcontainer/codeo-host.sh' <<<"$out" || fail "newer file not named: $out"
    line=$(grep '^ok containers' <<<"$out")
    grep -qF 'plugin.ref' <<<"$line" || fail "containers line does not name plugin.ref: $out"
    ! grep -qF -- '--force' <<<"$line" || fail "--force on the containers line: $line"
    ! grep -qF -- '--force' <<<"$out" || fail "--force printed with a newer file: $out"
    rm -rf .devcontainer .sbx .codeo/overlays
}

doctor_containers_older_names_the_refresh() {
    containers_project_with_pin
    sed -i 2d .devcontainer/codeo-track.sh
    run
    grep -q '^fail containers' <<<"$out" || fail "older not a failure: $out"
    grep -qF "older than the plugin's templates or missing: .devcontainer/codeo-track.sh" <<<"$out" || fail "older clause: $out"
    grep -qF "refresh with: bash $plugin_root/scripts/containers.sh --force" <<<"$out" || fail "refresh path: $out"
    rm -rf .devcontainer .sbx .codeo/overlays
}

doctor_containers_edited_is_named() {
    containers_project_with_pin
    echo "# x" >> .devcontainer/codeo-container.sh
    run
    grep -q '^fail containers' <<<"$out" || fail "edited not a failure: $out"
    grep -qF "locally edited: .devcontainer/codeo-container.sh" <<<"$out" || fail "edited clause: $out"
    line=$(grep '^fail containers' <<<"$out")
    grep -qF "refresh with: bash $plugin_root/scripts/containers.sh --force" <<<"$line" || fail "edited refresh command: $out"
    rm -rf .devcontainer .sbx .codeo/overlays
}

doctor_containers_newer_and_older_names_no_force() {
    containers_project_with_pin
    sed -i '2s/.*/# codeo-template: 9/' .devcontainer/codeo-host.sh
    sed -i 2d .devcontainer/codeo-track.sh
    run
    grep -q '^fail containers' <<<"$out" || fail "mixed not a failure: $out"
    grep -qF "older than the plugin's templates or missing: .devcontainer/codeo-track.sh" <<<"$out" || fail "older clause: $out"
    grep -qF "newer than this plugin's templates: .devcontainer/codeo-host.sh" <<<"$out" || fail "newer clause: $out"
    line=$(grep '^fail containers' <<<"$out")
    ! grep -qF -- '--force' <<<"$line" || fail "--force on the containers line: $line"
    ! grep -qF -- '--force' <<<"$out" || fail "--force printed with a newer file: $out"
    rm -rf .devcontainer .sbx .codeo/overlays
}

doctor_containers_newer_and_missing_names_the_plain_run() {
    containers_project_with_pin
    sed -i '2s/.*/# codeo-template: 9/' .devcontainer/codeo-host.sh
    rm .sbx/codeo-sandbox.sh
    run
    line=$(grep '^fail containers' <<<"$out") || fail "not a failure: $out"
    grep -qF "missing: .sbx/codeo-sandbox.sh" <<<"$line" || fail "missing clause: $line"
    grep -qF "newer than this plugin's templates: .devcontainer/codeo-host.sh" <<<"$line" || fail "newer clause: $line"
    grep -qF "run: bash $plugin_root/scripts/containers.sh (it writes only absent files)" <<<"$line" || fail "plain run not named: $line"
    ! grep -qF -- '--force' <<<"$out" || fail "--force printed with a newer file: $out"
    rm -rf .devcontainer .sbx .codeo/overlays
}

doctor_plugin_pin_ok_when_the_pin_is_this_plugin() {
    jq --arg r "v$plugin_version" '.plugin = {repo: "o/codeo", ref: $r, sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -q '^ok plugin-pin: ' <<<"$out" || fail "no ok plugin-pin line: $out"
}

doctor_plugin_pin_fails_on_an_older_or_newer_pin() {
    local ref line
    for ref in v0.0.1 v99.0.0; do
        jq --arg r "$ref" '.plugin = {repo: "o/codeo", ref: $r}' <<<"$healthy" > .codeo/config.json
        run
        [[ $rc -ne 0 ]] || fail "expected non-zero for $ref"
        line=$(grep '^fail plugin-pin: ' <<<"$out") || fail "no fail plugin-pin for $ref: $out"
        [[ $line == *"${ref#v}"* && $line == *"$plugin_version"* ]] || fail "versions not named for $ref: $line"
        [[ $line == *docs/updating.md* ]] || fail "no pointer to docs/updating.md: $line"
        if [[ $ref == v99.0.0 ]]; then
            [[ $line == *"install the pinned release"* ]] || fail "no install advice for $ref: $line"
            [[ $line == *"install.sh | bash -s -- --plugin-only --version $ref"* ]] || fail "no install command for $ref: $line"
        else
            [[ $line == *"move"*plugin.ref*".claude/settings.json"*"v$plugin_version"* ]] || fail "no move-the-pin advice for $ref: $line"
            [[ $line != *curl* && $line != *"install the pinned release"* ]] || fail "newer plugin told to downgrade: $line"
            [[ $line == *"the pin is behind, so move it forward instead of downgrading: set plugin.ref to v$plugin_version and set plugin.sha to the commit v$plugin_version points at (not to the tag); set ref under extraKnownMarketplaces.codeo.source in .claude/settings.json to v$plugin_version; commit (see docs/updating.md, Moving a project's pin)" ]] || fail "behind message differs: $line"
        fi
        [[ $(wc -l <<<"$out") -eq 23 ]] || fail "other checks did not print: $out"
        grep -q '^ok config: ' <<<"$out" || fail "config line missing: $out"
    done
}

doctor_plugin_pin_install_command_uses_the_configured_repo() {
    local line
    jq '.plugin = {repo: "acme/codeo", ref: "v99.0.0"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(grep '^fail plugin-pin: ' <<<"$out") || fail "no fail: $out"
    [[ $line == *acme/codeo/main/install.sh* && $line != *kbajpai/codeo* ]] || fail "repo not used: $line"
    jq '.plugin = {ref: "v99.0.0"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(grep '^fail plugin-pin: ' <<<"$out") || fail "no fail: $out"
    [[ $line == *kbajpai/codeo/main/install.sh* ]] || fail "default repo missing: $line"
}

doctor_plugin_pin_remedy_has_a_private_form() {
    local line
    jq '.plugin = {ref: "v99.0.0"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(grep '^fail plugin-pin: ' <<<"$out") || fail "no fail: $out"
    [[ $line == *"install.sh | bash -s -- --plugin-only --version v99.0.0"* ]] || fail "public command changed: $line"
    [[ $line == *"for a private repository: gh api 'repos/kbajpai/codeo/contents/install.sh?ref=main' -H 'Accept: application/vnd.github.raw' | bash -s -- --plugin-only --version v99.0.0"* ]] || fail "no private form: $line"
    [[ $line == *docs/updating.md* ]] || fail "tail lost: $line"
    [[ $(wc -l <<<"$out") -eq 23 ]] || fail "line count changed: $out"
    jq '.plugin = {repo: "acme/codeo", ref: "v99.0.0"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(grep '^fail plugin-pin: ' <<<"$out") || fail "no fail: $out"
    [[ $line == *"'repos/acme/codeo/contents/"* ]] || fail "configured repo not used: $line"
    [[ $(wc -l <<<"$out") -eq 23 ]] || fail "line count changed: $out"
}

# The installed-plugins file (#491): plugin-pin judges the installed codeo plugin, not the running tree.
pin_installed() { # $1 = plugin.ref, $2 = installed version; writes $work/plugins.json and runs doctor
    jq --arg r "$1" '.plugin = {repo: "o/codeo", ref: $r}' <<<"$healthy" > .codeo/config.json
    jq -n --arg v "$2" '{plugins: {"codeo@codeo": [{scope: "user", version: $v}]}}' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
}

doctor_plugin_pin_judges_the_installed_plugin_when_older() {
    pin_installed "v$plugin_version" 0.9.0
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc: $out"
    grep -q "^fail plugin-pin: this plugin is 0.9.0 but plugin.ref pins $plugin_version; install the pinned release with: curl -fsSL " <<<"$out" || fail "installed plugin not judged: $out"
}

doctor_plugin_pin_installed_plugin_equal_to_the_pin_is_ok() {
    pin_installed v0.9.0 0.9.0
    grep -qxF "ok plugin-pin: this plugin is 0.9.0, as plugin.ref pins" <<<"$out" || fail "equal not ok: $out"
}

doctor_plugin_pin_installed_plugin_newer_than_the_pin() {
    pin_installed v0.8.0 0.9.0
    grep -q '^fail plugin-pin: this plugin is 0.9.0 but plugin.ref pins 0.8.0; the pin is behind, so move it forward' <<<"$out" || fail "newer not judged: $out"
}

doctor_plugin_pin_prefers_this_projects_entry() {
    local root
    root=$(git rev-parse --show-toplevel)
    jq '.plugin = {repo: "o/codeo", ref: "v0.9.0"}' <<<"$healthy" > .codeo/config.json
    jq -n --arg p "$root" '{plugins: {"codeo@codeo": [
        {scope: "user", version: "0.9.0"},
        {scope: "project", projectPath: $p, version: "0.5.0"}]}}' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    grep -q '^fail plugin-pin: this plugin is 0.5.0 but plugin.ref pins 0.9.0' <<<"$out" || fail "project entry not preferred: $out"
    jq -n '{plugins: {"codeo@codeo": [
        {scope: "user", version: "0.9.0"},
        {scope: "project", projectPath: "/elsewhere", version: "0.5.0"}]}}' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    grep -qxF "ok plugin-pin: this plugin is 0.9.0, as plugin.ref pins" <<<"$out" || fail "other project's entry used: $out"
}

doctor_plugin_pin_falls_back_to_the_running_tree() {
    local want got
    jq --arg r "v$plugin_version" '.plugin = {repo: "o/codeo", ref: $r, sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    run
    want=$(grep '^[a-z]* plugin-pin: ' <<<"$out") || fail "no plugin-pin row: $out"
    rm -f "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    got=$(grep '^[a-z]* plugin-pin: ' <<<"$out")
    [[ $got == "$want" ]] || fail "absent file changed the row: $got"
    echo '{not json' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    got=$(grep '^[a-z]* plugin-pin: ' <<<"$out")
    [[ $got == "$want" ]] || fail "bad JSON changed the row: $got"
    echo '{"plugins":{"other@x":[{"scope":"user","version":"0.0.1"}]}}' > "$work/plugins.json"
    CODEO_PLUGINS_FILE="$work/plugins.json" run
    got=$(grep '^[a-z]* plugin-pin: ' <<<"$out")
    [[ $got == "$want" ]] || fail "file without a codeo entry changed the row: $got"
}

doctor_plugin_pin_installed_version_that_is_not_a_release() {
    pin_installed v1.0.0 1.0.14-dev
    grep -qxF "ok plugin-pin: cannot verify, this plugin's version (1.0.14-dev) is not a release version" <<<"$out" || fail "dev installed version: $out"
}

doctor_config_keys_rejects_a_flat_dotted_key() {
    local line
    jq '. + {"plugin.ref": "v9.9.9"}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero: $out"
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key plugin.ref'*'"plugin.ref" is a flat key'*'plugin → ref'* ]] || fail "plugin.ref: $out"
    jq '. + {"models.subagent": "haiku"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key models.subagent'*'flat key'* ]] || fail "models.subagent: $out"
    jq '.environment = {"hooks.start": "x"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key environment.hooks.start'*'nest it as environment → hooks → start'* ]] || fail "environment hooks.start: $out"
    [[ $line != *'hooks → start'*'hooks → start'* && $line != *'nest it as hooks'* ]] || fail "parent dropped: $line"
    jq '. + {"foo.bar": "x"}' <<<"$healthy" > .codeo/config.json
    run
    line=$(keys_line)
    [[ $line == 'fail config-keys: unknown key foo.bar'* && $line != *'nest it'* ]] || fail "foo.bar must get no hint: $out"
    jq '.plugin = {ref: "v1.0.0"} | .models = {subagent: "haiku"} | .labelTypes = {"a.b": "feat"} | .board.statuses = {"x.y": "z"}' <<<"$healthy" > .codeo/config.json
    run
    [[ $(keys_line) == 'ok config-keys: every key is known' ]] || fail "nested/free map: $out"
}

doctor_plugin_pin_cannot_verify_a_ref_that_is_not_a_tag() {
    local ref
    for ref in main 3f2a9c1 v1.0 v1.0.0-rc1; do
        jq --arg r "$ref" '.plugin = {repo: "o/codeo", ref: $r}' <<<"$healthy" > .codeo/config.json
        run
        grep -qxF "ok plugin-pin: cannot verify, plugin.ref \"$ref\" is not a vX.Y.Z tag" <<<"$out" || fail "no cannot-verify for $ref: $out"
    done
}

doctor_plugin_pin_ok_when_not_pinned() {
    echo "$healthy" > .codeo/config.json
    run
    grep -qx 'ok plugin-pin: not pinned' <<<"$out" || fail "no key: $out"
    jq '.plugin = {repo: "o/codeo"}' <<<"$healthy" > .codeo/config.json
    run
    grep -qx 'ok plugin-pin: not pinned' <<<"$out" || fail "no ref: $out"
}

doctor_plugin_pin_is_skipped_when_the_config_is_unusable() {
    echo '{ not json' > .codeo/config.json
    run
    grep -qx 'fail plugin-pin: skipped: config is unusable' <<<"$out" || fail "unusable config: $out"
}

doctor_plugin_pin_cannot_verify_an_unreadable_plugin_version() {
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    local copy="$work/noversion"
    mkdir -p "$copy"
    cp -R "$plugin_root/scripts" "$plugin_root/lib" "$copy/"
    out=$(bash "$copy/scripts/doctor.sh" 2>&1) || true
    grep -qxF "ok plugin-pin: cannot verify, this plugin's version is unreadable" <<<"$out" || fail "unreadable version: $out"
}

doctor_plugin_pin_cannot_verify_a_development_plugin_version() {
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    local copy="$work/devversion"
    mkdir -p "$copy/.claude-plugin"
    cp -R "$plugin_root/scripts" "$plugin_root/lib" "$copy/"
    jq '.version = "1.0.14-dev"' "$plugin_root/.claude-plugin/plugin.json" > "$copy/.claude-plugin/plugin.json"
    out=$(bash "$copy/scripts/doctor.sh" 2>&1) || true
    grep -qxF "ok plugin-pin: cannot verify, this plugin's version (1.0.14-dev) is not a release version" <<<"$out" || fail "development version: $out"
}

doctor_plugin_allow_is_ok_when_not_pinned() {
    echo "$healthy" > .codeo/config.json
    run
    grep -qx 'ok plugin-allow: not pinned' <<<"$out" || fail "not pinned: $out"
    echo '{ not json' > .codeo/config.json
    run
    grep -qx 'fail plugin-allow: skipped: config is unusable' <<<"$out" || fail "unusable config: $out"
}

doctor_plugin_allow_is_ok_for_an_allowed_pin() {
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "missing plugin.sha should fail"
    grep -qx 'fail plugin-allow: plugin.sha is required when plugin.ref is set; set plugin.sha to the 40-char commit SHA of v1.0.0' <<<"$out" || fail "missing sha: $(plugin_allow_row)"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    run
    grep -qx 'ok plugin-allow: o/codeo@v1.0.0, cannot verify plugin.sha (the tag could not be looked up)' <<<"$out" || fail "with sha: $out"
}

# A scratch repository with an annotated tag v1.0.0; sets tag_sha to the commit the tag peels to.
make_tag_repo() {
    rm -rf "$work/tagged"
    git init -q "$work/tagged"
    git -C "$work/tagged" -c user.name=t -c user.email=t@t commit -q --allow-empty -m seed
    git -C "$work/tagged" -c user.name=t -c user.email=t@t tag -a v1.0.0 -m release
    tag_sha=$(git -C "$work/tagged" rev-parse 'v1.0.0^{commit}')
}

doctor_plugin_allow_fails_a_sha_the_tag_does_not_resolve_to() {
    make_tag_repo
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    CODEO_PLUGIN_URL="$work/tagged" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF "fail plugin-allow: plugin.sha does not match the tag v1.0.0 (it resolves to $tag_sha); set plugin.sha to it" <<<"$out" || fail "mismatch: $(plugin_allow_row)"
    jq --arg s "$tag_sha" '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: $s}' <<<"$healthy" > .codeo/config.json
    CODEO_PLUGIN_URL="$work/tagged" run
    grep -qxF 'ok plugin-allow: o/codeo@v1.0.0, plugin.sha set' <<<"$out" || fail "matching sha: $(plugin_allow_row)"
}

doctor_plugin_allow_cannot_verify_the_sha_when_the_tag_cannot_be_looked_up() {
    make_tag_repo
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    CODEO_PLUGIN_URL="$work/no-such-release.git" run
    grep -qxF 'ok plugin-allow: o/codeo@v1.0.0, cannot verify plugin.sha (the tag could not be looked up)' <<<"$out" || fail "unreachable: $(plugin_allow_row)"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.1", sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    CODEO_PLUGIN_URL="$work/tagged" run
    grep -qxF 'ok plugin-allow: o/codeo@v1.0.1, cannot verify plugin.sha (the tag could not be looked up)' <<<"$out" || fail "missing tag: $(plugin_allow_row)"
}

doctor_plugin_allow_fails_a_repo_off_the_base_allow_list() {
    jq '.plugin = {repo: "evil/codeo", ref: "v1.0.0", allow: ["evil/codeo"]}' <<<"$healthy" > .codeo/config.json
    base_json='{"plugin":{"repo":"o/codeo","allow":["o/codeo"]}}' run
    base_json=""
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qx 'fail plugin-allow: plugin.repo evil/codeo is not in the allow-list on origin/main' <<<"$out" || fail "off the list: $(plugin_allow_row)"
    jq '.plugin = {repo: "o/codeo", ref: "main"}' <<<"$healthy" > .codeo/config.json
    run
    grep -qx 'fail plugin-allow: plugin.ref main is not a vN.N.N tag' <<<"$out" || fail "bad ref: $(plugin_allow_row)"
    jq '.plugin = {repo: "../x", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    run
    grep -qx 'fail plugin-allow: plugin.repo ../x is not owner/name' <<<"$out" || fail "bad repo: $(plugin_allow_row)"
}

doctor_plugin_allow_fails_when_the_base_config_is_unreadable() {
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0"}' <<<"$healthy" > .codeo/config.json
    base_json=NONE run
    grep -qx 'fail plugin-allow: cannot read origin/HEAD:.codeo/config.json' <<<"$out" || fail "no origin: $(plugin_allow_row)"
    base_json='not json' run
    grep -qx 'fail plugin-allow: cannot read origin/main:.codeo/config.json' <<<"$out" || fail "bad json: $(plugin_allow_row)"
    base_json=""
}

# refs/remotes/origin/HEAD unset: doctor asks origin which branch is the default (as plugins.sh does), then reads the
# local origin/<branch>; it never fetches.
doctor_plugin_allow_asks_origin_when_origin_head_is_unset() {
    rm -rf "$work/origin.git" "$work/origin-seed"
    git init -q -b main "$work/origin-seed"
    git -C "$work/origin-seed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m seed
    git clone -q --bare "$work/origin-seed" "$work/origin.git"
    git remote add origin "$work/origin.git"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    origin_head_unset=1 base_json='{"plugin":{"repo":"o/codeo"}}' run
    origin_head_unset=""; base_json=""
    git remote remove origin
    grep -qx 'ok plugin-allow: o/codeo@v1.0.0, cannot verify plugin.sha (the tag could not be looked up)' <<<"$out" || fail "origin asked: $(plugin_allow_row)"
}

# Stock macOS has no `timeout`: the ls-remote fallback runs without it, as scripts/live.sh does.
doctor_plugin_allow_asks_origin_without_timeout() {
    local nobin
    nobin=$(path_without "$work/no-timeouts-pa" timeout gtimeout)
    rm -rf "$work/origin.git" "$work/origin-seed"
    PATH="$nobin" command -v timeout >/dev/null 2>&1 && fail "the test PATH still has timeout"
    PATH="$nobin" command -v gtimeout >/dev/null 2>&1 && fail "the test PATH still has gtimeout"
    git init -q -b main "$work/origin-seed"
    git -C "$work/origin-seed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m seed
    git clone -q --bare "$work/origin-seed" "$work/origin.git"
    git remote add origin "$work/origin.git"
    jq '.plugin = {repo: "o/codeo", ref: "v1.0.0", sha: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' <<<"$healthy" > .codeo/config.json
    PATH="$nobin" origin_head_unset=1 base_json='{"plugin":{"repo":"o/codeo"}}' run
    origin_head_unset=""; base_json=""
    git remote remove origin
    grep -qx 'ok plugin-allow: o/codeo@v1.0.0, cannot verify plugin.sha (the tag could not be looked up)' <<<"$out" || fail "origin not asked without timeout: $(plugin_allow_row)"
}

helpers=(
    image_project
    image_cleanup
    containers_project_with_pin
    make_tag_repo
    pin_installed
)

cases=(
    doctor_plugin_pin_install_command_uses_the_configured_repo
    doctor_config_keys_rejects_a_flat_dotted_key
    doctor_plugin_pin_ok_when_the_pin_is_this_plugin
    doctor_plugin_pin_fails_on_an_older_or_newer_pin
    doctor_plugin_pin_judges_the_installed_plugin_when_older
    doctor_plugin_pin_installed_plugin_equal_to_the_pin_is_ok
    doctor_plugin_pin_installed_plugin_newer_than_the_pin
    doctor_plugin_pin_prefers_this_projects_entry
    doctor_plugin_pin_falls_back_to_the_running_tree
    doctor_plugin_pin_installed_version_that_is_not_a_release
    doctor_plugin_pin_remedy_has_a_private_form
    doctor_plugin_pin_cannot_verify_a_ref_that_is_not_a_tag
    doctor_plugin_pin_ok_when_not_pinned
    doctor_plugin_pin_is_skipped_when_the_config_is_unusable
    doctor_plugin_pin_cannot_verify_an_unreadable_plugin_version
    doctor_plugin_pin_cannot_verify_a_development_plugin_version
    doctor_plugin_allow_is_ok_when_not_pinned
    doctor_plugin_allow_is_ok_for_an_allowed_pin
    doctor_plugin_allow_fails_a_repo_off_the_base_allow_list
    doctor_plugin_allow_fails_when_the_base_config_is_unreadable
    doctor_plugin_allow_asks_origin_when_origin_head_is_unset
    doctor_plugin_allow_asks_origin_without_timeout
    doctor_plugin_allow_fails_a_sha_the_tag_does_not_resolve_to
    doctor_plugin_allow_cannot_verify_the_sha_when_the_tag_cannot_be_looked_up
    doctor_fails_containers_without_the_plugin_pin
    doctor_containers_newer_only_is_ok_and_names_no_force
    doctor_containers_older_names_the_refresh
    doctor_containers_edited_is_named
    doctor_containers_newer_and_older_names_no_force
    doctor_containers_newer_and_missing_names_the_plain_run
    doctor_overlays_ok_with_trailing_whitespace_and_crlf
    doctor_overlays_fail_on_a_duplicate_section
    doctor_overlays_hint_at_a_double_space_heading
    doctor_superpowers_json_without_plugins_key_is_not_a_fail
    doctor_overlays_ok_when_none
    doctor_overlays_ok_counts_sections
    doctor_overlays_fail_names_file_section_and_known_points
    doctor_superpowers_fail_with_install_command
    doctor_superpowers_ok_when_present
    doctor_superpowers_undetectable_is_not_a_fail
    doctor_codename_ok_when_valid
    doctor_codename_ok_when_not_set
    doctor_codename_fails_when_not_set_and_role_sh_present
    doctor_home_guard_flags_committed_allow_overrides
    doctor_codename_fails_when_malformed
    doctor_codename_is_skipped_when_the_config_is_unusable
    doctor_priority_labels_ok_when_all_four_exist
    doctor_priority_labels_fail_names_the_missing_one
    doctor_priority_labels_fail_when_labels_cannot_be_read
    doctor_priority_labels_say_nothing_when_off
    doctor_priority_labels_say_nothing_when_the_config_is_unusable
    doctor_image_fails_on_a_dockerfile_mismatch_with_the_fix
    doctor_image_is_ok_when_the_hashes_match
    doctor_image_unrecorded_is_ok_and_says_a_rebuild_adds_it
    doctor_image_other_route_is_ok_and_says_why
    doctor_prints_no_image_row_outside_a_container
    doctor_prints_no_image_row_in_a_sandbox
    doctor_prints_no_image_row_without_the_script
    doctor_priority_create_command_works_with_a_space_in_the_plugin_path
    doctor_superpowers_reads_claude_config_dir
    doctor_superpowers_unreadable_file_under_claude_config_dir_cannot_verify
    doctor_network_reads_run_in_parallel
    doctor_output_is_the_same_with_parallel_reads
    doctor_a_failed_background_read_gives_the_same_fail_rows
    doctor_removes_its_scratch_directory
    doctor_exit_does_not_wait_for_a_read_nobody_consumed
    doctor_serial_reads_give_the_same_output
    doctor_falls_back_to_tmp_when_tmpdir_is_unusable
)

for c in "${cases[@]}"; do "$c"; done
echo "all cases passed"
