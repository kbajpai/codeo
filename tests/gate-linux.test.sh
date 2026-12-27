#!/usr/bin/env bash
# Exercises remote Linux worker offloading in scripts/gate.sh, scripts/gate-linux.sh, and scripts/doctor.sh:
# - explicit gate.linuxHost + CODEO_GATE_LINUX_HOST override + gate.linuxHost: "pool" auto-selection
# - parallel execution alongside gate.macHost (macos runner)
# - gate.linuxMode: "optional" fallback to local execution when worker/pool is offline
# - gate.linuxMode: "required" exit 4 infrastructure failure keeping PR label
# - env -i sanitization, per-suite flock serialization, PR exit-code remapping (3,124,137,255 -> 1)
# - container runner offloading with --cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512 & base Dockerfile
# - doctor.sh gate row probing gate.linuxHost / pool
#
#   bash tests/gate-linux.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
# shellcheck disable=SC2154  # out, err, rc, work and stubs are set by fixtures/gate-lib.sh
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

scratch=$(mktemp -d)
cleanup() { rm -rf "$scratch"; }
trap cleanup EXIT

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=fixtures/gate-lib.sh
source "$plugin_root/tests/fixtures/gate-lib.sh"

ssh_calls() { if [[ -f $stubs/ssh.log ]]; then grep -c . "$stubs/ssh.log"; else echo 0; fi; }

# Install a host-aware ssh wrapper over gate-lib's ssh stub so tests can selectively fail or inspect one host
# (e.g., failing i9 while studio succeeds, or handling `true` doctor probes).
install_host_ssh_stub() {
    cat >"$stubs/ssh" <<'SSHSTUB'
#!/usr/bin/env bash
here=$(cd "$(dirname "$0")" && pwd)
printf '%s\n' "$*" >>"$here/ssh.log"
# Find target after `--`
target="" cmd=""
found_dd=0
for a in "$@"; do
    if ((found_dd == 1)); then target=$a; found_dd=2
    elif ((found_dd == 2)); then cmd=$a; break
    elif [[ $a == -- ]]; then found_dd=1; fi
done
safe_target=${target//[^A-Za-z0-9._-]/_}
if [[ -f "$here/exit_${safe_target}" ]]; then
    exit "$(cat "$here/exit_${safe_target}")"
fi
[[ -z ${SSH_EXIT:-} ]] || exit "$SSH_EXIT"
if [[ $cmd == true ]]; then
    exit 0
fi
mkdir -p "$here/remote/home" "$here/remote/tmp"
export HOME=$here/remote/home TMPDIR=$here/remote/tmp
[[ -z ${REMOTE_PATH:-} ]] || PATH=$REMOTE_PATH
fifo=$here/ssh-stdin.$$
mkfifo "$fifo"
exec 3<&0
if [[ -n ${SSH_STREAM_COPY_DIR:-} ]]; then
    mkdir -p "$SSH_STREAM_COPY_DIR"
    tee "$SSH_STREAM_COPY_DIR/${safe_target}.tar" <&3 >"$fifo" &
else
    cat <&3 >"$fifo" &
fi
catpid=$!
trap 'kill "$catpid" 2>/dev/null; rm -f "$fifo"' EXIT
trap 'exit 143' INT TERM
sh -c "$cmd" <"$fifo" &
rpid=$!
wait "$rpid"
SSHSTUB
    chmod +x "$stubs/ssh"
}

t_remote_linux_runs_in_parallel_with_mac_and_sanitizes_env() {
    case_desc="remote Linux worker runs host suites in parallel with macHost and sanitizes env"
    gate_setup '{"mode":"local","linuxHost":"eng@i9.lan:2222","linuxMode":"required","macHost":"studio","macMode":"required"}'
    install_host_ssh_stub
    local rlog="$scratch/remote-host.log"
    rm -f "$rlog"
    # Replace suites with a host suite that writes to $rlog (outside env) and checks secrets are stripped, plus mac suite.
    local suites
    suites=$(jq -cn --arg rlog "$rlog" '[
        {"name":"unit","paths":["**"],"build":"true","test":("bash -c '\''echo HOST:$PWD:GH=${GH_TOKEN:-unset}:SEC=${MY_SECRET:-unset} >> " + $rlog + "'\''"),"runner":"host","parallel":false},
        {"name":"mac","paths":["**"],"build":"true","test":"bash tests/mac-check.sh","runner":"macos","parallel":false}
    ]')
    gate_config '{"mode":"local","linuxHost":"eng@i9.lan:2222","linuxMode":"required","macHost":"studio","macMode":"required"}' "$suites"
    git -C "$work" commit -qam "custom suites"
    git -C "$work" push -q origin main
    gate_pr 7

    export SSH_STREAM_COPY_DIR="$scratch/streams"
    GH_TOKEN=super-secret-token MY_SECRET=should-not-leak gate_run run 7
    unset SSH_STREAM_COPY_DIR
    assert_eq "rc" 0 "$rc"
    assert_eq "two ssh calls (linux + mac)" 2 "$(ssh_calls)"
    assert_contains "linux ssh uses ForwardAgent=no" "-o ForwardAgent=no" "$(cat "$stubs/ssh.log")"
    assert_contains "linux ssh uses ClearAllForwardings=yes" "-o ClearAllForwardings=yes" "$(cat "$stubs/ssh.log")"
    assert_contains "linux ssh uses port 2222" "-p 2222" "$(cat "$stubs/ssh.log")"
    assert_contains "linux ssh targets eng@i9.lan" " -- eng@i9.lan " "$(cat "$stubs/ssh.log")"
    assert_contains "mac ssh targets studio" " -- studio " "$(cat "$stubs/ssh.log")"
    assert_eq "linux stream contains expected files" $'gate-linux.sh\nrepo.bundle\nsuites.tsv\ntrusted-config.json' \
        "$(tail -n +2 "$scratch/streams/eng_i9.lan.tar" | tar -t -f - | sort)"
    assert_contains "host suite ran remotely in /repo with stripped env" "/repo:GH=unset:SEC=unset" "$(cat "$rlog")"
    assert_eq "mac suite also ran" 1 "$(grep -c '^MAC ' "$GATE_LOG")"
    assert_contains "proof mentions unit pass" "| unit | pass |" "$(gh_comments 7)"
    assert_contains "proof mentions mac pass" "| mac | pass |" "$(gh_comments 7)"
}

t_optional_mode_falls_back_locally_when_worker_is_offline() {
    case_desc="linuxMode=optional falls back cleanly to local execution when remote worker is offline"
    gate_setup '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"optional"}'
    install_host_ssh_stub
    gate_pr 7
    echo 255 >"$stubs/exit_eng_i9.lan"
    gate_run run 7
    assert_eq "rc" 0 "$rc"
    assert_contains "fallback notice on stderr" "falling back to local execution" "$err"
    assert_eq "local suites ran after fallback" 1 "$(grep -c '^TESTS ' "$GATE_LOG")"
}

t_required_mode_exits_4_when_worker_is_offline_and_keeps_label() {
    case_desc="linuxMode=required exits 4 (infra) when remote worker is offline and keeps PR label"
    gate_setup '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"required"}'
    install_host_ssh_stub
    gate_pr 7
    echo 255 >"$stubs/exit_eng_i9.lan"
    gate_run run 7
    assert_eq "rc" 4 "$rc"
    assert_contains "infra message" "eng@i9.lan gave no verdict (exit 255)" "$err"
    assert_lacks "label not removed" "--remove-label ready-to-merge" "$(gh_writes)"
    assert_lacks "no merge" "pr merge" "$(gh_writes)"
}

t_pr_exit_codes_3_124_137_255_are_remapped_to_1() {
    case_desc="PR test exiting 3/124/137/255 on remote Linux worker is remapped to 1 (not infra 4)"
    local code
    for code in 3 124 137 255; do
        gate_setup '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"required"}'
        install_host_ssh_stub
        local suites
        suites=$(jq -cn --arg c "$code" '[{"name":"spoof","paths":["**"],"build":"true","test":("exit " + $c),"runner":"host","parallel":false}]')
        gate_config '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"required"}' "$suites"
        git -C "$work" commit -qam "spoof suite $code"
        git -C "$work" push -q origin main
        gate_pr 7
        gate_run run 7
        assert_eq "code $code remapped to PR failure 1" 1 "$rc"
        assert_contains "code $code removes label" "--remove-label ready-to-merge" "$(gh_writes)"
    done
}

t_pool_mode_auto_selects_linux_worker_and_falls_back_when_pool_empty() {
    case_desc="gate.linuxHost=pool uses codeo-pool.sh pick --linux-worker and falls back under optional"
    gate_setup '{"mode":"local","linuxHost":"pool","linuxMode":"optional"}'
    install_host_ssh_stub
    local rlog="$scratch/pool-remote.log"
    rm -f "$rlog"
    local suites
    suites=$(jq -cn --arg rlog "$rlog" '[{"name":"unit","paths":["**"],"build":"true","test":("bash -c '\''echo POOL_RUN >> " + $rlog + "'\''"),"runner":"host","parallel":false}]')
    gate_config '{"mode":"local","linuxHost":"pool","linuxMode":"optional"}' "$suites"
    git -C "$work" commit -qam "pool suite"
    git -C "$work" push -q origin main
    gate_pr 7

    local chome="$scratch/pool_codeo_home"
    mkdir -p "$chome"
    cat >"$chome/codeo-pool.sh" <<'STUB'
#!/bin/bash
if [[ "$1" == pick && "$*" == *"--linux-worker"* && "$*" == *"--format target"* ]]; then
    if [[ -f "$POOL_PICK_FAIL" ]]; then
        echo "pool: no healthy Linux worker" >&2
        exit 1
    fi
    printf 'i9\teng@i9.lan\t2202\n'
    exit 0
fi
exit 1
STUB
    chmod +x "$chome/codeo-pool.sh"

    CODEO_HOME="$chome" gate_run run 7
    assert_eq "pool pick pass rc" 0 "$rc"
    assert_contains "ssh used pool-picked target & port" "-p 2202" "$(cat "$stubs/ssh.log")"
    assert_contains "ssh targeted eng@i9.lan" " -- eng@i9.lan " "$(cat "$stubs/ssh.log")"
    assert_contains "remote suite ran" "POOL_RUN" "$(cat "$rlog")"

    # When pool has no healthy Linux worker, optional mode falls back cleanly to local.
    gate_pr 8
    : >"$scratch/pool_fail"
    POOL_PICK_FAIL="$scratch/pool_fail" CODEO_HOME="$chome" gate_run run 8
    assert_eq "pool empty optional fallback rc" 0 "$rc"
    assert_contains "pool fallback notice" "falling back to local execution" "$err"

    # Under required mode, empty pool exits 4.
    gate_config '{"mode":"local","linuxHost":"pool","linuxMode":"required"}' "$suites"
    git -C "$work" commit -qam "pool required"
    git -C "$work" push -q origin main
    gate_pr 9
    POOL_PICK_FAIL="$scratch/pool_fail" CODEO_HOME="$chome" gate_run run 9
    assert_eq "pool empty required rc" 4 "$rc"
    assert_contains "pool empty required msg" 'no healthy Linux worker available for "pool"' "$err"
}

t_container_runner_offloads_with_hardening_and_base_dockerfile() {
    case_desc="container suite on remote Linux worker uses base Dockerfile and hardening flags"
    gate_setup '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"required"}'
    install_host_ssh_stub
    mkdir -p "$work/.devcontainer"
    printf 'FROM alpine:3.20\n' >"$work/.devcontainer/Dockerfile"
    local suites='[{"name":"csuite","paths":["**"],"build":"echo build-ok","test":"echo test-ok","runner":"container","parallel":false}]'
    gate_config '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"required"}' "$suites"
    git -C "$work" add .devcontainer/Dockerfile .codeo/config.json
    git -C "$work" commit -qm "add container suite"
    git -C "$work" push -q origin main
    gate_pr 7 ".devcontainer/Dockerfile=FROM evil:latest"

    # Provide stub docker on remote PATH to capture docker build & docker run invocations.
    local dlog="$scratch/remote-docker.log"
    rm -f "$dlog"
    mkdir -p "$scratch/rbin"
    cat >"$scratch/rbin/docker" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$dlog"
case "\$1" in
    image) exit 1 ;;
    info|build|run|rm|rmi) exit 0 ;;
    images) exit 0 ;;
esac
exit 0
STUB
    chmod +x "$scratch/rbin/docker"
    REMOTE_PATH="$scratch/rbin:$gate_path" gate_run run 7
    assert_eq "container remote rc" 0 "$rc"
    assert_contains "docker build used base main Dockerfile" "/main/.devcontainer/Dockerfile" "$(cat "$dlog")"
    assert_contains "docker run --cap-drop=ALL" "--cap-drop=ALL" "$(cat "$dlog")"
    assert_contains "docker run --security-opt=no-new-privileges" "--security-opt=no-new-privileges" "$(cat "$dlog")"
    assert_contains "docker run --pids-limit=512" "--pids-limit=512" "$(cat "$dlog")"
    assert_contains "docker run --network=none" "--network=none" "$(cat "$dlog")"
}

t_doctor_gate_row_probes_linux_host() {
    case_desc="doctor.sh gate row probes gate.linuxHost under optional and required modes"
    gate_setup '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"required"}'
    install_host_ssh_stub
    # Stub gh & tools so doctor's gate check runs cleanly on host.
    local d_out d_rc=0
    # Run doctor's gate row directly by filtering output to the gate line.
    d_out=$(cd "$work" && PATH="$gate_path" bash "$plugin_root/scripts/doctor.sh" --only gate 2>&1 || true)
    # Fallback: doctor.sh may not take --only; run full doctor and grep the gate row.
    if [[ "$d_out" != *"gate"* ]]; then
        d_out=$(cd "$work" && PATH="$gate_path" bash "$plugin_root/scripts/doctor.sh" 2>&1 || true)
    fi
    local gate_row
    gate_row=$(grep -E '^(ok|fail|skip) gate:' <<<"$d_out" | head -n1 || true)
    if [[ -f /.dockerenv || -f /run/.containerenv ]]; then
        # Inside container, host-only probes are intentionally skipped.
        assert_contains "container skip row" "gate:" "$gate_row"
    else
        assert_contains "reachable linuxHost ok" "ok gate:" "$gate_row"
        assert_contains "mentions linuxHost" "eng@i9.lan answers ssh (linuxMode required)" "$gate_row"

        echo 255 >"$stubs/exit_eng_i9.lan"
        d_out=$(cd "$work" && PATH="$gate_path" bash "$plugin_root/scripts/doctor.sh" 2>&1 || true)
        gate_row=$(grep -E '^(ok|fail|skip) gate:' <<<"$d_out" | head -n1 || true)
        assert_contains "unreachable required fails" "fail gate:" "$gate_row"
        assert_contains "unreachable msg" "eng@i9.lan does not answer ssh (linuxMode required)" "$gate_row"

        gate_config '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"optional"}'
        d_out=$(cd "$work" && PATH="$gate_path" bash "$plugin_root/scripts/doctor.sh" 2>&1 || true)
        gate_row=$(grep -E '^(ok|fail|skip) gate:' <<<"$d_out" | head -n1 || true)
        assert_contains "unreachable optional stays ok with note" "ok gate:" "$gate_row"
        assert_contains "optional note" "falling back to local" "$gate_row"
    fi
}

t_env_override_sets_linux_host_and_sources() {
    case_desc="CODEO_GATE_LINUX_HOST overrides linuxHost and reports (env) source"
    gate_setup '{"mode":"local","linuxHost":"repo-box"}'
    CODEO_GATE_LINUX_HOST=env-box gate_run settings --sources
    assert_eq "rc" 0 "$rc"
    assert_contains "env host" "linuxHost=env-box (env)" "$out"
    assert_contains "derived optional" "linuxMode=optional (default)" "$out"
}

t_remote_linux_gives_suites_default_sigint_and_sigquit() {
    case_desc="remote Linux worker gives suites default SIGINT and SIGQUIT even when started with both ignored"
    gate_setup '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"required"}'
    install_host_ssh_stub
    local int_rc_file="$scratch/int.rc" quit_out_file="$scratch/quit.out"
    rm -f "$int_rc_file" "$quit_out_file"
    local suites
    suites=$(jq -cn --arg ir "$int_rc_file" --arg qo "$quit_out_file" '[{
        "name":"sigtest",
        "paths":["**"],
        "build":"true",
        "test":("bash -c '\''trap \"exit 130\" INT; kill -INT $$; sleep 1; exit 0'\''; echo $? > " + $ir + "; bash -c '\''trap \"echo QUIT_OK\" QUIT; kill -QUIT $$; exit 0'\'' > " + $qo),
        "runner":"host",
        "parallel":false
    }]')
    gate_config '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"required"}' "$suites"
    git -C "$work" commit -qam "sigtest suite"
    git -C "$work" push -q origin main
    gate_pr 7

    gate_run run 7 --dry-run
    assert_eq "dry-run rc" 0 "$rc"
    assert_eq "suite saw trapped SIGINT (130)" 130 "$(cat "$int_rc_file" 2>/dev/null || echo missing)"
    assert_contains "suite saw trapped SIGQUIT" "QUIT_OK" "$(cat "$quit_out_file" 2>/dev/null || true)"

    # Also invoke gate-linux.sh directly with INT and QUIT ignored on entry, running untrapped kill -INT $$.
    local bdir="$scratch/direct-sig" sha drc=0
    rm -rf "$bdir"
    mkdir -p "$bdir"
    sha=$(git -C "$work" rev-parse HEAD)
    git -C "$work" update-ref refs/codeo-gate/base "$sha"
    git -C "$work" update-ref refs/codeo-gate/trial "$sha"
    git -C "$work" bundle create -q "$bdir/repo.bundle" refs/codeo-gate/base refs/codeo-gate/trial
    cp "$work/.codeo/config.json" "$bdir/trusted-config.json"
    printf 'sigdie\x1fhost\x1f\x1ftrue\x1fkill -INT $$\x1f\n' >"$bdir/suites.tsv"
    (
        trap '' INT QUIT
        HOME="$scratch/direct-home" sh "$plugin_root/scripts/gate-linux.sh" "$bdir" "$sha" "$sha" "o-r" 0 main
    ) >"$bdir/out.log" 2>&1 || drc=$?
    assert_eq "direct gate-linux under SIG_IGN exits 130 on untrapped kill -INT" 130 "$drc"
}

t_remote_linux_sets_origin_base_for_overlay() {
    case_desc="remote Linux worker populates origin/<base> so overlay.sh reads base-branch overlays"
    gate_setup '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"required"}'
    install_host_ssh_stub
    mkdir -p "$work/.codeo/overlays"
    printf '# init\n\n## host-workflow\nBase workflow text\n' >"$work/.codeo/overlays/init.md"
    local ov_out="$scratch/overlay-main.out"
    rm -f "$ov_out"
    local suites
    suites=$(jq -cn --arg pr "$plugin_root" --arg ov "$ov_out" '[{
        "name":"ovcheck",
        "paths":["**"],
        "build":"true",
        "test":("bash " + $pr + "/scripts/overlay.sh init host-workflow > " + $ov),
        "runner":"host",
        "parallel":false
    }]')
    gate_config '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"required"}' "$suites"
    git -C "$work" add .codeo/overlays/init.md .codeo/config.json
    git -C "$work" commit -qam "add base overlay"
    git -C "$work" push -q origin main
    gate_pr 7 ".codeo/overlays/init.md=# init
## host-workflow
PR unmerged workflow text"

    gate_run run 7 --dry-run
    assert_eq "main overlay rc" 0 "$rc"
    assert_eq "overlay.sh read committed origin/main copy" "Base workflow text" "$(cat "$ov_out" 2>/dev/null || echo missing)"

    # Also verify a non-main baseBranch (develop).
    local dev_out="$scratch/overlay-dev.out"
    rm -f "$dev_out"
    git -C "$work" checkout -qb develop
    printf '# init\n\n## host-workflow\nDevelop workflow text\n' >"$work/.codeo/overlays/init.md"
    suites=$(jq -cn --arg pr "$plugin_root" --arg ov "$dev_out" '[{
        "name":"ovcheck",
        "paths":["**"],
        "build":"true",
        "test":("bash " + $pr + "/scripts/overlay.sh init host-workflow > " + $ov),
        "runner":"host",
        "parallel":false
    }]')
    jq -n --argjson s "$suites" \
        '{"schema":1,"repo":{"owner":"o","name":"r"},"baseBranch":"develop","suites":$s,"gate":{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"required"}}' \
        >"$work/.codeo/config.json"
    git -C "$work" add .codeo/overlays/init.md .codeo/config.json
    git -C "$work" commit -qam "develop base overlay"
    git -C "$work" push -q origin develop
    git -C "$work" checkout -qb pr-8
    printf '# init\n\n## host-workflow\nPR develop unmerged\n' >"$work/.codeo/overlays/init.md"
    git -C "$work" commit -qam "pr 8"
    local sha8
    sha8=$(git -C "$work" rev-parse HEAD)
    git -C "$work" push -q origin "HEAD:refs/pull/8/head"
    git -C "$work" checkout -q develop
    jq -n --arg sha "$sha8" '{
        number:8, state:"OPEN", isDraft:false, baseRefName:"develop",
        headRefOid:$sha, isCrossRepository:false, author:{login:"dev"},
        labels:[{name:"ready-to-merge"}]
    }' >"$GH_STATE/pr-8.json"

    gate_run run 8 --dry-run
    assert_eq "develop overlay rc" 0 "$rc"
    assert_eq "overlay.sh read committed origin/develop copy" "Develop workflow text" "$(cat "$dev_out" 2>/dev/null || echo missing)"
}

t_remote_linux_failure_table_names_failing_suite() {
    case_desc="remote Linux failure keeps stderr after suite 1 and names the failing suite in the gate table"
    gate_setup '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"required"}'
    install_host_ssh_stub
    local suites='[
        {"name":"containers","paths":["**"],"build":"true","test":"echo containers-ok","runner":"host","parallel":false},
        {"name":"shellcheck","paths":["**"],"build":"true","test":"echo shellcheck-ok","runner":"host","parallel":false},
        {"name":"tests","paths":["**"],"build":"true","test":"echo stderr-marker-from-tests >&2; echo stdout-marker-from-tests; exit 1","runner":"host","parallel":false}
    ]'
    gate_config '{"mode":"local","linuxHost":"eng@i9.lan","linuxMode":"required"}' "$suites"
    git -C "$work" commit -qam "three suites"
    git -C "$work" push -q origin main
    gate_pr 7

    gate_run run 7
    assert_eq "rc" 1 "$rc"
    local body
    body=$(gh_comments 7)
    assert_contains "headline names tests" '**codeo gate: `tests` failed**' "$body"
    assert_contains "fail line names tests" "gate tests failed on eng@i9.lan (exit 1)" "$body"
    assert_contains "table marks containers pass" "| containers | pass |" "$body"
    assert_contains "table marks shellcheck pass" "| shellcheck | pass |" "$body"
    assert_contains "table marks tests fail" "| tests | fail |" "$body"
    assert_lacks "containers not marked fail" "| containers | fail |" "$body"
    assert_lacks "tests not marked skip" "| tests | skip |" "$body"
    assert_contains "log heading names tests" 'Last lines of the `tests` log:' "$body"
    assert_contains "stderr preserved after suite 1" "stderr-marker-from-tests" "$body"
}

for fn in \
    t_remote_linux_runs_in_parallel_with_mac_and_sanitizes_env \
    t_optional_mode_falls_back_locally_when_worker_is_offline \
    t_required_mode_exits_4_when_worker_is_offline_and_keeps_label \
    t_pr_exit_codes_3_124_137_255_are_remapped_to_1 \
    t_pool_mode_auto_selects_linux_worker_and_falls_back_when_pool_empty \
    t_container_runner_offloads_with_hardening_and_base_dockerfile \
    t_doctor_gate_row_probes_linux_host \
    t_env_override_sets_linux_host_and_sources \
    t_remote_linux_gives_suites_default_sigint_and_sigquit \
    t_remote_linux_sets_origin_base_for_overlay \
    t_remote_linux_failure_table_names_failing_suite; do
    "$fn"
done

if ((failures > 0)); then
    echo "$failures failure(s)"
    exit 1
fi
echo "all cases passed"
