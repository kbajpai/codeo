# Host record and /codeo:meta — Round 2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix what `/codeo:qc` round 1 found in the host record and `/codeo:meta`: a launcher-started container must never carry a false "VS Code" record, a public address must never be recorded, and the messages and docs must tell the truth.

**Architecture:** Round 1's design stands (`docs/plans/2026-11-28-record-host-meta-223.md`): `codeo-host.sh` captures, the launchers and the VS Code start script write `~/.codeo-host`, `scripts/meta.sh` shows it. This round changes five small things in that design: the start script's placeholder is gated on cmd mode, `lan_ip` keeps only a private address, `meta.sh`'s no-record message tells a sandbox the sandbox remedy, two capture reasons become true, and a test chains a real capture into the display.

**Tech Stack:** bash (host scripts under macOS bash 3.2), the `shell` suite (`bash tests/run.sh`), Markdown.

**Spec:** issue #223 and `.codeo/223/init.md` → Outcome; `.codeo/223/qc.md` → Round 1 (findings F1-F9, which this plan answers); round 1's plan above.

## Global Constraints

- **Everything in round 1's Global Constraints still holds** (record path and format, key order, `unknown: <reason>`, no network service, a failed capture never fails a creation, bash 3.2 on the host, byte parity with `templates/containers/`, `/codeo:meta` unguarded). Commit subjects `fix: … (#223)`; tests use here-strings, never `printf … | grep -q` (a guard in `tests/meta-skill.test.sh` enforces it).
- **Invariants:** none configured.
- **Public address (Q5):** `lan_ip` is recorded only when it is private: IPv4 `10/8`, `172.16/12`, `192.168/16`, `100.64/10`, `169.254/16`; IPv6 `fc00::/7` and `fe80::/10`. When the host has addresses but none is private the value is `unknown: the host's address is public, so it is not recorded`. A host with a public and a private address records the private one.
- **VS Code placeholder (F1):** `devcontainer-start.sh` step 3b' writes the `source=dev-container` record only when `CODEO_CMD_MODE` is unset: both launchers set it, VS Code never does. In cmd mode with no record it writes nothing, so the next `codeo home` or `codeo shell` (or `codeo issue --sandbox`) writes the real, late record.
- **Not changed this round:** the macOS/Linux memory rounding difference (F7, harmless) and `scripts/containers.sh`'s header comment (F9, no behaviour). The WSL2 address caveat (F6) is documented, not coded.
- **Order:** every task is proved in this checkout by the `shell` suite; no environment, no host trial. The proof of each task is `bash tests/run.sh <pattern>` (the suite has no single-test `filter`); Task 7 runs the whole suite.
- **Documentation this round moves:** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `changelog.d/223.md`. Task 6 owns them.

## Review Focus

- A container started by a launcher whose capture failed, or by an old `codeo-container.sh`, has no record after the start script ran; `codeo shell` then writes a late one that `/codeo:meta` shows.
- A host whose interface lists a public address first and a private address second records the private one; a host with only a public address records `unknown: …`, never the address.
- Boundaries of the ranges: `172.15.0.1` and `172.32.0.1` are public, `172.16.0.1` and `172.31.255.254` are private, `100.63.255.255` and `100.128.0.1` are public, `100.64.0.1` and `100.127.255.255` are private; `::1` and a global IPv6 address are not private.
- `/codeo:meta` in an sbx sandbox with no record, on a sandbox that lacks `/.dockerenv`, names `codeo issue <N> --sandbox` and does not say "not a container".
- The Wi-Fi name when a Mac is not on Wi-Fi reads `unknown: not connected to Wi-Fi`, not "printed nothing".

## File Structure

| File | Change |
|---|---|
| `.devcontainer/scripts/devcontainer-start.sh` | step 3b' gated on `CODEO_CMD_MODE` unset |
| `.devcontainer/codeo-host.sh` + `templates/containers/.devcontainer/codeo-host.sh` | private-address filter in `fact_lan`; two Wi-Fi reasons |
| `scripts/meta.sh` | sandbox-aware no-record message |
| `.devcontainer/scripts/role.sh` | the header comment names `meta` beside `doctor` and `setup` |
| `tests/devcontainer.test.sh`, `tests/host.test.sh`, `tests/meta.test.sh`, `tests/meta-skill.test.sh` | proofs |
| `tests/cmd-mode.test.sh` | already changed in round 1; now in the footprint |

## Tasks

### Task 1: no placeholder record in cmd mode (F1)

**Files:** Modify `.devcontainer/scripts/devcontainer-start.sh` (step 3b', lines ~280-304), `tests/devcontainer.test.sh` (the three record cases near line ~677-740).

**Interfaces:**
- Produces: step 3b' runs only when `${CODEO_CMD_MODE:-}` is empty; with it set and no record, the script writes no record, adds no TODO and leaves the exit status alone. An existing record is still never touched.

- [ ] **Step 1: Write the failing tests** in `tests/devcontainer.test.sh`:
  - `cmd_mode_without_a_record_writes_none`: run the start script with `CODEO_CMD_MODE=1` and no record; assert the record path does not exist, no TODO mentions "host record", exit 0.
  - `cmd_mode_keeps_a_launcher_record`: with `CODEO_CMD_MODE=1` and a launcher-written record, it is byte-identical afterwards.
  - Keep `start_writes_a_dev_container_record_when_none_exists` and make sure it runs with `CODEO_CMD_MODE` **unset** (set it explicitly with `env -u CODEO_CMD_MODE` if the harness exports it); keep the unwritable-path case on the same footing.
  - Add both new names to the file's case list.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh devcontainer`. Expected: FAIL on `cmd_mode_without_a_record_writes_none` (the placeholder is written).
- [ ] **Step 3: Implement** the guard: `if [[ -z ${CODEO_CMD_MODE:-} && ! -e $host_record ]]`; update the step's comment to say why (both launchers set `CODEO_CMD_MODE`, VS Code does not, so a missing record in cmd mode is the launcher's to write, late, on the next run).
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh devcontainer && bash tests/run.sh cmd-mode && bash tests/run.sh host-launch`. Expected: PASS.
- [ ] **Step 5: Commit** `fix: no placeholder host record when a launcher started the container (#223)`.

### Task 2: record only a private address (F2)

**Files:** Modify `.devcontainer/codeo-host.sh` (`fact_lan`) and its template copy (identical bytes), `tests/host.test.sh`.

**Interfaces:**
- Produces: `is_private <addr>` (returns 0 for the ranges in Global Constraints) and a `fact_lan` that collects the candidate addresses its sources give (macOS `ipconfig getifaddr en0` then `en1`; `hostname -I` all fields; the `src` of `ip route get 1.1.1.1`), records the first private one, and when candidates exist but none is private records `unknown: the host's address is public, so it is not recorded`. With no candidate the existing `unknown: <tool> …` reasons stand. bash 3.2 only (no associative arrays; parse octets with `${a%%.*}` and `IFS=. read`).

- [ ] **Step 1: Write the failing tests** in `tests/host.test.sh` (stubbed `hostname`, `ip`, `ipconfig`, in the file's style): `private_address_is_recorded` for each of `10.1.2.3`, `172.16.0.1`, `172.31.255.254`, `192.168.1.20`, `100.64.0.1`, `100.127.255.255`, `169.254.1.1`, `fd12:3456::1`, `fe80::1`; `public_address_is_not_recorded` for `203.0.113.9`, `8.8.8.8`, `172.15.0.1`, `172.32.0.1`, `100.63.255.255`, `100.128.0.1`, `2001:db8::1` and `::1`, each giving exactly `lan_ip=unknown: the host's address is public, so it is not recorded` and the address nowhere in the output; `private_wins_over_a_public_first_address` (`hostname -I` prints `203.0.113.9 192.168.1.20` → `192.168.1.20`); the macOS `en0`-public/`en1`-private case. Add them to the case list.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh host`. Expected: FAIL (public addresses are recorded).
- [ ] **Step 3: Implement** `is_private` and the candidate loop in `fact_lan`; copy the file to the template path byte for byte.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh host && bash tests/run.sh containers && bash tests/run.sh agnostic`, then `bash scripts/containers.sh --check`. Expected: PASS, exit 0.
- [ ] **Step 5: Commit** `fix: record only a private LAN address (#223)`.

### Task 3: true Wi-Fi reasons (F5)

**Files:** Modify `.devcontainer/codeo-host.sh` (`fact_wifi`) and its template copy, `tests/host.test.sh`.

**Interfaces:**
- Produces: a macOS `networksetup` answer beginning `You are not associated` gives `wifi=unknown: not connected to Wi-Fi`; on a non-macOS host where both `iwgetid` and `nmcli` are missing the reason is `unknown: neither iwgetid nor nmcli is available` (when only one is missing, the reason names the one that answered nothing).

- [ ] **Step 1: Write the failing tests** `wifi_not_associated_reads_not_connected` and `wifi_names_both_missing_tools` in `tests/host.test.sh`; add them to the case list.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh host`. Expected: FAIL.
- [ ] **Step 3: Implement** both reasons; mirror to the template.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh host && bash tests/run.sh containers`. Expected: PASS.
- [ ] **Step 5: Commit** `fix: say why the Wi-Fi name is unknown, truthfully (#223)`.

### Task 4: the no-record message knows sandboxes (F3)

**Files:** Modify `scripts/meta.sh`, `tests/meta.test.sh`.

**Interfaces:**
- Produces: when there is no record and the sandbox marker `${CODEO_SANDBOX_MARK:-$HOME/.codeo-sandbox}` exists, the message is `No host record: this sandbox was created without a record. Run codeo issue <N> --sandbox on the host to write one.` — checked before the container test, so a sandbox without `/.dockerenv` never reads "this is not a container". The container and host messages are unchanged.

- [ ] **Step 1: Write the failing tests** in `tests/meta.test.sh`: `no_record_in_a_sandbox_names_issue_sandbox` (marker present, `CODEO_DOCKERENV`/`CODEO_CONTAINERENV` absent → the sandbox message, and not "not a container"); `no_record_in_a_container_still_names_shell_home_rebuild` (marker absent, container marker present → the existing message). Add to the case list.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh meta.test`. Expected: FAIL.
- [ ] **Step 3: Implement** the marker check at the top of the no-record branch.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh meta.test && bash tests/run.sh meta-skill`. Expected: PASS.
- [ ] **Step 5: Commit** `fix: tell a sandbox the sandbox way to get a host record (#223)`.

### Task 5: a real capture round-trips through the display (F4)

**Files:** Modify `tests/meta.test.sh`.

- [ ] **Step 1: Write the test** `real_capture_round_trips_through_the_display`: run `.devcontainer/codeo-host.sh capture --name c --image i:1 --source host-command` with a stub `PATH` (`uname`, `sw_vers`, `scutil`, `sysctl`, `ipconfig` answering a macOS host with a private address), save its output, run `scripts/meta.sh` on it, and assert each of the 13 labels appears with its value (`Host OS: macOS 15.1`, `LAN IP: 192.168.1.20`, …) and none prints `unknown: not recorded` (a key `codeo-host.sh` prints and `meta.sh` fails to read would). Add it to the case list.
- [ ] **Step 2: Run it.** Run: `bash tests/run.sh meta.test`. Expected: PASS at once (it guards a contract that holds); to see it can fail, temporarily rename one key in the saved record and check it FAILs, then restore.
- [ ] **Step 3: Commit** `test: a real capture round-trips through /codeo:meta (#223)`.

### Task 6: documentation and changelog (F1, F2, F3, F6, F8)

**Files:** Modify `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `.devcontainer/scripts/role.sh` (header comment only, lines ~28-29), `changelog.d/223.md`, `tests/meta-skill.test.sh`.

What the pages say afterwards (present tense, no history):
- `lan_ip` is recorded only when private; a public address reads `unknown: the host's address is public, so it is not recorded`; remove the clause saying a host with only a public interface records that address (README.md, `.devcontainer/README.md`). Under WSL2 the recorded address is the WSL VM's, not the Windows machine's.
- The VS Code route: the start script writes the "VS Code" record only when a launcher did not start the container; a container a launcher started that lacks a record gets the real one, late, from `codeo home`/`codeo shell` (container) or `codeo issue --sandbox` (sandbox).
- `/codeo:meta` works in the home container, an issue container and a sandbox; its no-record message names the route that applies. `.devcontainer/README.md` ~245 and `role.sh`'s header comment name `meta` with `doctor` and `setup` as the skills outside the role guard.
- `changelog.d/223.md`: add the private-address rule and the cmd-mode rule to the bullets, still ending `(#223).`.

- [ ] **Step 1: Write the failing assertions** in `tests/meta-skill.test.sh`: README.md and `.devcontainer/README.md` no longer contain `records that address`; `.devcontainer/README.md` and `role.sh` say `doctor, meta and setup` (or the equivalent list including `meta`) where they list the unguarded skills; `.sbx/README.md` names `codeo issue <N> --sandbox` as the way a sandbox without a record gets one; `changelog.d/223.md` mentions `private`. Run: `bash tests/run.sh meta-skill`. Expected: FAIL.
- [ ] **Step 2: Write the documentation** above.
- [ ] **Step 3: Run to see it pass.** Run: `bash tests/run.sh meta-skill && bash tests/run.sh readme && bash tests/run.sh changelog && bash tests/run.sh role`. Expected: PASS.
- [ ] **Step 4: Commit** `docs: state the private-address rule, the cmd-mode record and the unguarded skills (#223)`.

### Task 7: the whole suite

- [ ] **Step 1: Run** `bash tests/run.sh`. Expected: every file passes (the `shell` suite's `test`; its `build` is `true`).
- [ ] **Step 2: Run** `bash scripts/containers.sh --check` (exit 0) and `bash scripts/overlap.sh --outside 223` (prints nothing: the footprint covers the branch).
- [ ] **Step 3: Stop.** `/codeo:qc` grades the round.

## Self-review

- **Coverage:** F1 → Task 1 (+ docs in 6); F2 → Task 2 (+ docs); F3 → Task 4; F4 → Task 5; F5 → Task 3; F6 → docs sentence in Task 6; F7 → not changed, said above; F8 → Task 6; F9 → the footprint adds `tests/cmd-mode.test.sh` and `.devcontainer/scripts/role.sh`; `scripts/containers.sh` stays unchanged by decision.
- **Interfaces:** `is_private` and `fact_lan` are defined in Task 2 and used nowhere else; the sandbox marker path in Task 4 is the one `devcontainer-start.sh` and `session-title.sh` already read.
