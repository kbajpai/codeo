# doctor: skip the host-only gate probes inside a container Implementation Plan (#554)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Inside a dev container or sandbox, `scripts/doctor.sh`'s `gate` row validates the gate settings and the user `gate.json`, never runs `ssh` or any other host probe, and reports `unverified` (⚠️ in markdown, `ok` in plain text) with a message saying the host-only checks were skipped. On the host nothing changes.

**Architecture:** One new `elif` in the `gate` row's existing `if / elif` chain in `scripts/doctor.sh`, placed after the settings read (`gate.sh settings`) and before the tool, `setsid --wait`, `shellcheck`-pin and `ssh` probes. The earlier branches (unusable user file, invalid mode, invalid `gate.*` setting) are untouched, so they still fail inside a container. The row's container test is the one already used by the `host-service`, `tools` and `image` rows, plus `CODEO_SANDBOX_MARK`.

**Tech Stack:** bash 4.3+, the project's `tests/*.test.sh` harness (`bash tests/run.sh <pattern>`, the `shell` suite), shellcheck at the pinned version (`bash tools/shellcheck.sh`).

**Spec:** the decisions in `.codeo/554/plan.md` (Q1, answered by the engineer, and the `## Notes`); no separate reference doc, the user-facing reference is `docs/gate.md` (Task 4).

## Decisions

| Question | Decision | Rejected |
|---|---|---|
| Q1 — which probes are skipped inside a container | All of them: `flock`, `setsid`, `git`, `gh`, `jq`, `shellcheck`, `tar`, `setsid --wait`, the `shellcheck` pin and `ssh`. Config validation stays. The row is always `unverified` there. | Skipping only `ssh` (a container missing `flock` or carrying another `shellcheck` would keep a false ❌ about a gatekeeper that does not run there); skipping `ssh` and the pin only. |
| What is "inside a container" | `CODEO_DOCKERENV` (`/.dockerenv`), `CODEO_CONTAINERENV` (`/run/.containerenv`) or `CODEO_SANDBOX_MARK` (`${HOME}/.codeo-sandbox`) exists. | Only the first two (a sandbox would keep the false ❌). |
| Row text | One fixed message: `local; settings valid; host-only checks skipped inside a container (codeo gate runs on the host; run /codeo:doctor there)`. | A message that varies with `macMode` (more wording to keep in step across five docs). |
| Changelog | Fragment `changelog.d/554.md`. | Editing `CHANGELOG.md` (release time only). |

## Global Constraints

No invariants document is configured for this project, so there is no invariant check; the constraints below are the project's own.

- `scripts/gate.sh` is not touched (issue, out of scope); neither are the container files (`~/.ssh` is not mounted).
- The host path of the row is byte-for-byte unchanged: same probes, same order, same messages (`doctor_gate_row_*` cases keep passing without edits).
- The invalid-config failures keep their exact wording; inside a container they come from the same code as on the host.
- A user whose own mode is `github` over a `local` repository gets no `gate` row, in a container as on the host (the row's outer condition is unchanged).
- `doctor_gate_docs_name_the_row` pins one phrase of the `docs/skills.md` doctor section; it stays as written.
- The ruleset rows are unaffected: they follow the committed `gate.mode`, not the container.
- Documentation: `docs/gate.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/configuration.md` and the `scripts/doctor.sh` header comment move (Tasks 3-9). No Mermaid diagram changes: the one in `docs/gate.md` shows how `macHost` is resolved, which this change does not touch. No wiki module is configured.
- No task needs the shared environment (none is configured); every task runs in this checkout.

## File Structure

| File | Change |
|---|---|
| `scripts/doctor.sh` | The new `elif` in the `gate` row; the header comment (lines 33-35). |
| `tests/doctor-3.test.sh` | New gate cases and one docs case, registered in the `cases` list. |
| `docs/gate.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/configuration.md` | The container-versus-host behaviour of the row. |
| `changelog.d/554.md` | New. |

## Tasks

### Task 1: Failing tests for the container behaviour

**Files:** Modify `tests/doctor-3.test.sh` (cases go after `doctor_gate_row_advisory_mac_unreachable_is_unverified`; names go in the `cases` list after it).

- [ ] **Step 1: Write the helper and the cases.**

```bash
# Inside a container or a sandbox the gate row checks the settings and skips every host probe.
# gate_marked <docker|container|sandbox> [args]: gate_run with that one marker present.
gate_marked() {
    local kind=$1; shift
    : > "$work/marker"
    case $kind in
        docker) CODEO_DOCKERENV="$work/marker" gate_run "$@" ;;
        container) CODEO_CONTAINERENV="$work/marker" gate_run "$@" ;;
        sandbox) CODEO_SANDBOX_MARK="$work/marker" gate_run "$@" ;;
    esac
}
gate_skipped_row='ok gate: local; settings valid; host-only checks skipped inside a container (codeo gate runs on the host; run /codeo:doctor there)'

doctor_gate_in_a_container_skips_the_host_probes() {
    local kind
    for kind in docker container sandbox; do
        gate_cfg '{"mode":"local","macHost":"build-mac","macMode":"required"}'
        rm -f "$work/ssh.log"
        GATE_SSH_RC=255 SSH_LOG="$work/ssh.log" gate_marked "$kind"
        grep -qxF "$gate_skipped_row" <<<"$out" || fail "$kind: no skipped gate row: $out"
        [[ $rc -eq 0 ]] || fail "$kind: an unreachable Mac failed doctor in a container: $rc: $out"
        [[ ! -s $work/ssh.log ]] || fail "$kind: ssh was run: $(cat "$work/ssh.log")"
        GATE_SSH_RC=255 gate_marked "$kind" --markdown
        grep -q '^| gate | ⚠️ | local; settings valid; host-only checks skipped' <<<"$out" || fail "$kind: the row is not marked unverified: $out"
    done
}

# The tool, setsid --wait and shellcheck-pin probes are host probes too.
doctor_gate_in_a_container_skips_the_tool_probes() {
    gate_cfg '{"mode":"local"}'
    : > "$work/marker"
    PATH="$work/sshbin:$(path_without_names flock)" CODEO_DOCKERENV="$work/marker" run
    grep -qxF "$gate_skipped_row" <<<"$out" || fail "a missing flock failed the gate row in a container: $out"
    [[ $rc -eq 0 ]] || fail "a missing flock failed doctor in a container: $rc"
}

doctor_gate_in_a_container_still_validates_the_settings() {
    local bad
    for bad in '{"mode":"bogus"}' '{"mode":"local","macMode":"bogus"}' '{"mode":"local","prReview":"bogus"}' \
        '{"mode":"local","macMode":"required"}'; do
        gate_cfg "$bad"
        gate_marked docker
        grep -q '^fail gate: ' <<<"$out" || fail "no fail gate row in a container for $bad: $out"
        [[ $rc -ne 0 ]] || fail "expected non-zero in a container for $bad"
    done
    gate_cfg '{"mode":"local"}'
    mkdir -p "$work/xdg/codeo"; printf '{not json' > "$work/xdg/codeo/gate.json"
    gate_marked sandbox
    grep -q '^fail gate: user settings .*gate.json: invalid JSON' <<<"$out" || fail "no fail gate row for an unusable user file in a container: $out"
}

# On the host (no marker) the same config still probes ssh and fails the row.
doctor_gate_on_the_host_still_probes_ssh() {
    gate_cfg '{"mode":"local","macHost":"build-mac","macMode":"required"}'
    rm -f "$work/ssh.log"
    GATE_SSH_RC=255 SSH_LOG="$work/ssh.log" gate_run
    grep -qxF 'fail gate: build-mac does not answer ssh (macMode required)' <<<"$out" || fail "no fail gate row on the host: $out"
    grep -q 'build-mac true' "$work/ssh.log" || fail "ssh was not probed on the host: $(cat "$work/ssh.log" 2>/dev/null)"
}
```

- [ ] **Step 2: Register the four names** in the `cases` list after `doctor_gate_row_advisory_mac_unreachable_is_unverified`.
- [ ] **Step 3: Proof.** `bash tests/run.sh doctor-3` must fail on `FAIL: docker: no skipped gate row` (the row still says `fail gate: build-mac does not answer ssh (macMode required)` inside a container); that is the expected red.

### Task 2: The container branch in `scripts/doctor.sh`

**Files:** Modify `scripts/doctor.sh` (the `gate` row, after the `elif ! gate_set=$(…)` branch, around line 1027).

- [ ] **Step 1: Add the branch** between the settings `elif` and the `else`:

```bash
    elif [[ -e ${CODEO_DOCKERENV:-/.dockerenv} || -e ${CODEO_CONTAINERENV:-/run/.containerenv} || -e ${CODEO_SANDBOX_MARK:-${HOME:-}/.codeo-sandbox} ]]; then
        # codeo gate runs on the host: its tools and the Mac are not this container's to probe.
        report unverified gate "local; settings valid; host-only checks skipped inside a container (codeo gate runs on the host; run /codeo:doctor there)"
```

Update the comment above the row (lines 1017-1020) with one sentence saying so.
- [ ] **Step 2: Proof.** `bash tests/run.sh doctor-3` passes for every `doctor_gate_*` case (the docs cases of Task 3 do not exist yet), and `bash tools/shellcheck.sh` exits 0.

### Task 3: Failing docs test

**Files:** Modify `tests/doctor-3.test.sh`.

- [ ] **Step 1: Write the case**, registered after `doctor_gate_docs_say_the_committed_mode_decides`:

```bash
doctor_gate_docs_describe_the_container_skip() {
    local page
    for page in docs/gate.md docs/troubleshooting.md docs/setting-up.md docs/configuration.md; do
        grep -q 'host-only checks skipped inside a container' "$plugin_root/$page" || fail "$page does not describe the gate row inside a container"
    done
    awk '/^## doctor$/{f=1;next} /^## meta$/{f=0} f' "$plugin_root/docs/skills.md" | grep -q 'host-only checks skipped inside a container' || fail "docs/skills.md doctor section does not describe the gate row inside a container"
    grep -q 'host-only checks skipped inside a container\|skipped inside a container' "$plugin_root/scripts/doctor.sh" || fail "doctor.sh header does not describe the gate row inside a container"
}
```
- [ ] **Step 2: Proof.** `bash tests/run.sh doctor-3` fails with `docs/gate.md does not describe the gate row inside a container`.

### Task 4: `docs/gate.md`

**Files:** Modify `docs/gate.md`: the `tar` and `ssh` bullet (line 60), the "Check the setup" paragraph (line 76) and the host bullet (line 198).

- [ ] **Step 1: Say** that the row's probes (`flock`, `setsid --wait`, the `shellcheck` pin, `tar`, `ssh`) describe the machine that runs `codeo gate`, so inside a dev container or sandbox (`/.dockerenv`, `/run/.containerenv` or the sandbox marker) the row still validates the settings and the user file (and fails on a bad one), skips those probes and prints ⚠️ (`ok` in plain text) with `host-only checks skipped inside a container`; run `/codeo:doctor` on the host for the full check.
- [ ] **Step 2: Proof.** `grep -c 'host-only checks skipped inside a container' docs/gate.md` prints `1` or more.

### Task 5: `docs/troubleshooting.md`

**Files:** Modify the **gate.** entry (line 443).

- [ ] **Step 1: Add** a sentence at the start of the probe text: inside a container or sandbox the row reads `local; settings valid; host-only checks skipped inside a container …`, is ⚠️ (plain `ok`), exits 0, and the `not on PATH`, `setsid --wait`, `shellcheck … pins` and `does not answer ssh` messages below appear only on the host; the settings and user-file failures appear in both.
- [ ] **Step 2: Proof.** `grep -c 'host-only checks skipped inside a container' docs/troubleshooting.md` prints `1` or more.

### Task 6: `docs/setting-up.md`

**Files:** Modify the "Eight more checks print only in some places" paragraph (line 83), the `gate` clause.

- [ ] **Step 1: Extend** the `gate` clause: ⚠️ (plain `ok`) with `host-only checks skipped inside a container` in a dev container or sandbox, the full check on the host.
- [ ] **Step 2: Proof.** `grep -c 'host-only checks skipped inside a container' docs/setting-up.md` prints `1` or more.

### Task 7: `docs/skills.md`

**Files:** Modify the `## doctor` section (line 377), the `gate` clause, and the list of rows that can be ⚠️ (`gate` (an advisory Mac that does not answer) gains `, or any gate row inside a container`).

- [ ] **Step 1: Extend** both, keeping the pinned phrase `and \`gate\`, printed only when the effective gate mode is \`local\` (your own setting, else \`gate.mode\`)` unchanged.
- [ ] **Step 2: Proof.** `awk '/^## doctor$/{f=1;next} /^## meta$/{f=0} f' docs/skills.md | grep -c 'host-only checks skipped inside a container'` prints `1` or more.

### Task 8: `docs/configuration.md`

**Files:** Modify the `gate.mode` row (line 104), after the sentence that lists the gatekeeper's tools.

- [ ] **Step 1: Add** that `/codeo:doctor` probes those tools and the Mac only on the host; inside a container it validates the settings and reports `host-only checks skipped inside a container`.
- [ ] **Step 2: Proof.** `grep -c 'host-only checks skipped inside a container' docs/configuration.md` prints `1` or more.

### Task 9: The `scripts/doctor.sh` header comment

**Files:** Modify `scripts/doctor.sh` lines 33-39 (the `gate` entry of the header).

- [ ] **Step 1: Add** after the sentence on the Mac probe: `In a container or sandbox (CODEO_DOCKERENV, CODEO_CONTAINERENV or CODEO_SANDBOX_MARK present) none of those probes runs: the settings and the user file are still validated, and the row is unverified, "host-only checks skipped inside a container".`
- [ ] **Step 2: Proof.** `bash tests/run.sh doctor-3` passes, including `doctor_gate_docs_describe_the_container_skip`, and `bash tools/shellcheck.sh` exits 0.

### Task 10: Changelog fragment

**Files:** Create `changelog.d/554.md`.

- [ ] **Step 1: Write** the header lines `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`, a blank line, and one bullet: `- Fixed \`/codeo:doctor\`'s \`gate\` row failing inside every dev container and sandbox when \`gate.macMode\` is \`required\`: inside a container or sandbox the row validates the gate settings and the user \`gate.json\` and is ⚠️ (\`ok\` in plain text) with \`host-only checks skipped inside a container\`, never running \`ssh\` or the other host probes; on the host nothing changes (\`#554\`).`
- [ ] **Step 2: Proof.** `bash tools/changelog.sh cat` prints a line containing `#554`.

### Task 11: Whole-suite check

- [ ] **Step 1: Proof.** `bash tests/run.sh` exits 0 (the one known sandbox failure in `review.test.sh` is not new: check it against `origin/main` before calling it a regression), and `bash tools/shellcheck.sh` exits 0.
