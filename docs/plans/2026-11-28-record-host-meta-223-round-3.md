# Host record and /codeo:meta — Round 3 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make every fact in the host record either true or an honest `unknown: <reason>`, on every route, by fixing what `/codeo:qc` round 2 found (F10-F17).

**Architecture:** Rounds 1 and 2's design stands. The rule this round applies everywhere is *record a value only on positive evidence; otherwise say unknown without asserting why beyond what was observed*. Three places broke it: the VS Code placeholder (written on the absence of a flag), the LAN address (first private candidate, whatever interface it belongs to) and the Wi-Fi name (any output of a probe on an assumed interface). This round gates the placeholder on the sandbox marker too and lets a launcher replace a placeholder with real facts, takes the LAN address from the default route, and accepts a Wi-Fi name only from the Wi-Fi device's own "Current Wi-Fi Network:" line.

**Tech Stack:** bash (host scripts under macOS bash 3.2), the `shell` suite (`bash tests/run.sh`), Markdown.

**Spec:** issue #223 and `.codeo/223/init.md` → Outcome; `.codeo/223/qc.md` → Round 2 (F10-F17); the plans of rounds 1 and 2 (`docs/plans/2026-11-28-record-host-meta-223.md`, `…-round-2.md`).

## Global Constraints

- **Everything in rounds 1 and 2's Global Constraints still holds**, except the two sentences this round replaces: "a record is never rewritten once it exists" becomes "a record a launcher wrote is never rewritten; a `source=dev-container` placeholder is replaced when a launcher later runs", and the candidate order of `lan_ip` is the one below. Commit subjects `fix: … (#223)`; tests use here-strings or file reads, never `… | grep -q`.
- **Invariants:** none configured.
- **Placeholder (F10, F13):** `devcontainer-start.sh` writes the `source=dev-container` record only when `CODEO_CMD_MODE` is unset **and** the sandbox marker (`${CODEO_SANDBOX_MARK:-$HOME/.codeo-sandbox}`, already read at line ~196 as `mark`) does not exist **and** no record exists. A launcher's `ensure_record` treats a record whose `source=` line is `dev-container` as absent and replaces it with a late record of real facts.
- **`lan_ip` (F11, F16):** the address of the interface the default route uses, and only when private (round 2's ranges). Linux: the `src` of `ip route get 1.1.1.1`; it is decisive — private is recorded, public gives `unknown: the host's address is public, so it is not recorded` and nothing else is tried. With no usable `src`: `ip -o -4 addr show scope global`, skipping interfaces named `docker*`, `br-*`, `virbr*`, `veth*`, first private; with no `ip` at all: `hostname -I`, skipping `172.17.*`, first private. macOS: `route -n get default` → its `interface:` → `ipconfig getifaddr <that>`; without a default route, `en0` then `en1`. An IPv4 octet with a leading zero is not an address (not private).
- **`wifi` (F12, F16):** macOS: the Wi-Fi device is the `Device:` line after `Hardware Port: Wi-Fi` in `networksetup -listallhardwareports`; none → `unknown: this Mac has no Wi-Fi interface`. `networksetup -getairportnetwork <device>` gives the name only from a line beginning `Current Wi-Fi Network: ` with a non-empty remainder that is not `<redacted>`; every other answer → `unknown: macOS did not report a Wi-Fi network name (not connected, or the name is withheld without Location Services permission)`. Linux: unchanged tools; `nmcli -t`'s `\:` is unescaped to `:`; both tools present and silent → `unknown: neither iwgetid nor nmcli reported a network`.
- **`engine` (F16):** when Docker's `Platform.Name` is empty the value is `Docker Engine <version>`.
- **Display (F13, F15):** a late record's first label is `Recorded by:` (not `Created by:`); a timely record keeps `Created by:`. The container no-record line no longer claims why the record is missing.
- **Not changed:** F7 (memory rounding), `scripts/containers.sh`'s header comment.
- **Order:** every task is proved in this checkout by the `shell` suite (`bash tests/run.sh <pattern>`; the suite has no single-test `filter`); Task 7 runs the whole suite. No environment, no host task. The macOS command formats are from documentation, not from a run on the engineer's Mac; every parser falls to a truthful `unknown:` when the format differs.
- **Documentation this round moves:** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md`, `changelog.d/223.md`. Task 6 owns them.

## Review Focus

- A sandbox with no record, start script re-run by hand (no `CODEO_CMD_MODE`, marker present): no placeholder; `codeo issue <N> --sandbox` then writes the real late record.
- A container holding a `source=dev-container` placeholder, then `codeo shell`: the placeholder is replaced by a late record with real facts, shown as `Recorded by: the codeo host command`.
- Linux host with Docker: `hostname -I` → `203.0.113.5 172.17.0.1`, route `src 203.0.113.5` → `lan_ip=unknown: the host's address is public, …`; offline host with only `docker0` → an `unknown:` reason, never `172.17.0.1`.
- macOS: Wi-Fi on `en1` while `en0` is Ethernet → the name from `en1`; a Mac with no Wi-Fi port; `en0 is not a Wi-Fi interface.` never becomes a name; a USB Ethernet default route on `en7` → its address.
- A record file that is a placeholder with trailing spaces or CRLF on the `source=` line: the launcher's test must not be fooled into keeping or dropping a real record (match the line exactly, `source=dev-container`).

## File Structure

| File | Change |
|---|---|
| `.devcontainer/scripts/devcontainer-start.sh` | step 3b' also requires the sandbox marker to be absent |
| `.devcontainer/codeo-container.sh`, `.sbx/codeo-sandbox.sh` + templates | `ensure_record` replaces a `dev-container` placeholder; late sandbox `image` is an honest unknown |
| `.devcontainer/codeo-host.sh` + template | `fact_lan`, `fact_wifi`, `fact_engine` |
| `scripts/meta.sh` | `Recorded by:` for a late record; neutral container no-record line |
| `tests/devcontainer.test.sh`, `tests/host-launch.test.sh`, `tests/host.test.sh`, `tests/meta.test.sh`, `tests/meta-skill.test.sh` | proofs |

## Tasks

### Task 1: no placeholder in a sandbox (F10)

**Files:** Modify `.devcontainer/scripts/devcontainer-start.sh` (step 3b', ~line 285), `tests/devcontainer.test.sh`.

**Interfaces:**
- Produces: the step's condition is `[[ -z ${CODEO_CMD_MODE:-} && ! -e $mark && ! -e $host_record ]]` (`mark` is the variable set at ~line 196; if step 3b' runs before it is set, compute the same path there). The comment says why: a sandbox's later shells do not carry `CODEO_CMD_MODE`, so the marker is what tells a sandbox from a VS Code container.

- [ ] **Step 1: Write the failing test** `sandbox_rerun_without_cmd_mode_writes_no_placeholder` in `tests/devcontainer.test.sh`: marker file present (via `CODEO_SANDBOX_MARK`), `CODEO_CMD_MODE` unset, no record → no record file, no "host record" TODO, exit 0. Keep `start_writes_a_dev_container_record_when_none_exists` running with the marker pointed at a missing path. Add it to the case list.
- [ ] **Step 2: Run to see it fail.** Run: `bash tests/run.sh devcontainer`. Expected: FAIL (the placeholder is written).
- [ ] **Step 3: Implement** the condition and comment.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh devcontainer && bash tests/run.sh cmd-mode && bash tests/run.sh agnostic`. Expected: PASS.
- [ ] **Step 5: Commit** `fix: no VS Code placeholder record in a sandbox (#223)`.

### Task 2: a launcher replaces a placeholder; honest late sandbox image (F10, F13, F14)

**Files:** Modify `.devcontainer/codeo-container.sh`, `.sbx/codeo-sandbox.sh`, their two templates, `tests/host-launch.test.sh`.

**Interfaces:**
- Produces: in both `ensure_record` functions the presence test becomes the in-environment command `test -s "$HOME/.codeo-host" && ! grep -qx "source=dev-container" "$HOME/.codeo-host"` (exit 0 = a real record, keep it). A placeholder or a missing record is written over through the existing stdin pipe, always with `--late` when the environment was not created in this run. In `codeo-sandbox.sh` a late record passes `--image "unknown: the image pin is not read for an existing sandbox"` instead of `sbx claude image` (a new sandbox still passes the pin it read). bash 3.2-safe in `codeo-container.sh`.

- [ ] **Step 1: Write the failing tests** in `tests/host-launch.test.sh` (the docker and sbx stubs answer the presence test from a saved record file, so make the stub run the real `test`/`grep` logic against that file): `placeholder_is_replaced_by_a_late_record` (container: saved record has `source=dev-container` → one write, new record `source=host-command` + `after_creation=yes`); `real_record_is_still_kept` (unchanged, zero writes); `sandbox_placeholder_is_replaced` ; `late_sandbox_image_is_an_honest_unknown` (`image=unknown: the image pin is not read for an existing sandbox`); `new_sandbox_image_is_the_pin`. Add them to the case list.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh host-launch`. Expected: FAIL.
- [ ] **Step 3: Implement** in both launchers and mirror each to its template.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh host-launch && bash tests/run.sh cmd-mode && bash tests/run.sh sandbox && bash tests/run.sh containers`, then `bash scripts/containers.sh --check`. Expected: PASS, exit 0. (If an older stub in `tests/cmd-mode.test.sh` or `tests/sandbox.test.sh` matches the presence test by the old text, extend the stub's pattern minimally and say so.)
- [ ] **Step 5: Commit** `fix: a launcher replaces a VS Code placeholder record with real facts (#223)`.

### Task 3: `lan_ip` from the default route (F11, F16)

**Files:** Modify `.devcontainer/codeo-host.sh` (`fact_lan`, `is_private`) and its template (identical bytes), `tests/host.test.sh`.

**Interfaces:**
- Produces: the order in Global Constraints → `lan_ip`. `is_private` rejects an IPv4 octet with a leading zero (`010.1.1.1` is not private). Reasons: `unknown: the host's address is public, so it is not recorded` when the route source (or every remaining candidate) is public; when nothing gives an address, the existing `unknown: <tool> …` reasons. No address ever appears in a reason.

- [ ] **Step 1: Write the failing tests** in `tests/host.test.sh`: `route_source_is_decisive_when_public` (`hostname -I` → `203.0.113.5 172.17.0.1`, `ip route get` → `src 203.0.113.5` → the public reason, and `172.17.0.1` nowhere in the output); `route_source_private_is_recorded` (`src 192.168.1.20` while `hostname -I` lists `172.17.0.1` first → `192.168.1.20`); `no_route_skips_bridge_interfaces` (`ip route get` prints nothing; `ip -o -4 addr show scope global` lists `docker0 172.17.0.1`, `br-ab12 172.18.0.1`, `eth0 10.0.0.5` → `10.0.0.5`); `only_a_bridge_gives_unknown` (only `docker0` → an `unknown:` reason, not the address); `no_ip_tool_skips_172_17` (`hostname -I` → `172.17.0.1 192.168.1.20` → `192.168.1.20`); `macos_default_route_interface_is_used` (`route -n get default` → `interface: en7`, `ipconfig getifaddr en7` → `10.0.0.9`); `macos_without_default_route_tries_en0_en1`; `leading_zero_octet_is_not_private`. Update round 2's cases whose stubs assumed the old order (say which). Add to the case list.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh host`. Expected: FAIL.
- [ ] **Step 3: Implement**; copy to the template byte for byte.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh host && bash tests/run.sh meta.test && bash tests/run.sh containers && bash tests/run.sh agnostic`, then `bash scripts/containers.sh --check`. Expected: PASS.
- [ ] **Step 5: Commit** `fix: take the LAN address from the default route, never a Docker bridge (#223)`.

### Task 4: Wi-Fi name and engine on positive evidence only (F12, F16)

**Files:** Modify `.devcontainer/codeo-host.sh` (`fact_wifi`, `fact_engine`) and its template, `tests/host.test.sh`.

**Interfaces:**
- Produces: the rules in Global Constraints → `wifi` and `engine`, with exactly those reason texts.

- [ ] **Step 1: Write the failing tests** in `tests/host.test.sh`: `wifi_device_is_found_not_assumed` (`listallhardwareports` puts Wi-Fi on `en1`; `-getairportnetwork en1` → `Current Wi-Fi Network: HomeNet` → `wifi=HomeNet`, and `en0` is never asked); `mac_without_wifi_port` → `unknown: this Mac has no Wi-Fi interface`; `not_a_wifi_interface_is_never_a_name` , `not_associated_asserts_nothing` and `redacted_name_is_unknown` → each exactly `wifi=unknown: macOS did not report a Wi-Fi network name (not connected, or the name is withheld without Location Services permission)`; `nmcli_colon_is_unescaped` (`yes:Cafe\:5G` → `Cafe:5G`); `both_tools_silent_names_both` → `unknown: neither iwgetid nor nmcli reported a network`; `engine_without_platform_name` (`docker version` prints ` 27.0.1` → `engine=Docker Engine 27.0.1`). Rewrite round 2's `wifi_not_associated_reads_not_connected` to the new text (say so). Add to the case list.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh host`. Expected: FAIL.
- [ ] **Step 3: Implement**; mirror to the template.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh host && bash tests/run.sh meta.test && bash tests/run.sh containers`, then `bash scripts/containers.sh --check`. Expected: PASS. (`real_capture_round_trips_through_the_display` in `tests/meta.test.sh` stubs `networksetup`; extend its stub for `-listallhardwareports` and say so.)
- [ ] **Step 5: Commit** `fix: record a Wi-Fi name and engine only on positive evidence (#223)`.

### Task 5: `Recorded by:` and a neutral no-record line (F13, F15)

**Files:** Modify `scripts/meta.sh`, `tests/meta.test.sh`.

**Interfaces:**
- Produces: when `after_creation=yes` the label is `Recorded by:` and the `Captured after creation: yes — …` line stays; otherwise `Created by:`. The container no-record line is exactly `No host record: this container has none. Run codeo shell <N> on the host for an issue container, or codeo home for the home container, to write one (run codeo update first if the host scripts are older than this feature).` The sandbox and host lines are unchanged.

- [ ] **Step 1: Write the failing tests** in `tests/meta.test.sh`: `late_record_says_recorded_by` (and has no `Created by:` line); `timely_record_still_says_created_by`; update the container no-record cases to the new exact line and assert it does not contain `created before`. Add to the case list.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh meta.test`. Expected: FAIL.
- [ ] **Step 3: Implement**; update the header comment.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh meta.test && bash tests/run.sh meta-skill && bash tests/run.sh devcontainer`. Expected: PASS.
- [ ] **Step 5: Commit** `fix: say who recorded a late host record, and nothing unproven when there is none (#223)`.

### Task 6: documentation and changelog (F10-F17)

**Files:** Modify `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md`, `changelog.d/223.md`, `tests/meta-skill.test.sh`.

What the pages say afterwards (present tense, no history, every sentence true of the code): the VS Code record is written only in a container VS Code started (no cmd mode, no sandbox marker); a launcher that later runs replaces that record with real facts, shown as `Recorded by:`; a record a launcher wrote is never rewritten; `lan_ip` is the private address of the interface the default route uses, a Docker bridge address is never recorded; the Wi-Fi name comes from the Mac's Wi-Fi device and reads unknown when macOS does not report it; `docs/skills.md`'s `meta` section lists the sandbox marker among what it reads; `.sbx/README.md` says a late sandbox record's image is unknown; the changelog bullets carry the same rules and still end `(#223).`. Update the Mermaid sequence in `.devcontainer/README.md` if a step it draws changed (the presence test now also treats a placeholder as absent).

- [ ] **Step 1: Write the failing assertions** in `tests/meta-skill.test.sh` (exact phrases of the sentences you write): both READMEs say the default-route rule and no longer say `first private address of the host's own network interface`; `.devcontainer/README.md` names the sandbox marker in the VS Code rule and `Recorded by:`; `docs/skills.md` names `.codeo-sandbox` in the `meta` section; `.sbx/README.md` has the late-image sentence; `changelog.d/223.md` mentions the default route and the placeholder being replaced. Run: `bash tests/run.sh meta-skill`. Expected: FAIL.
- [ ] **Step 2: Write the documentation.**
- [ ] **Step 3: Run to see it pass.** Run: `bash tests/run.sh meta-skill && bash tests/run.sh readme && bash tests/run.sh changelog && bash tests/run.sh skills-doc`. Expected: PASS.
- [ ] **Step 4: Commit** `docs: the placeholder, default-route and Wi-Fi rules of the host record (#223)`.

### Task 7: the whole suite

- [ ] **Step 1: Run** `bash tests/run.sh`. Expected: every file passes.
- [ ] **Step 2: Run** `bash scripts/containers.sh --check` (exit 0) and `bash scripts/overlap.sh --outside 223` (prints nothing).
- [ ] **Step 3: Stop.** `/codeo:qc` grades the round.

## Self-review

- **Coverage:** F10 → Tasks 1, 2; F11 → Task 3; F12 → Task 4; F13 → Tasks 2, 5; F14 → Task 2; F15 → Task 5; F16 → Tasks 3 (USB Ethernet via the default route), 4 (nmcli escape, engine name); F17 → Task 6. Round 2's deferred minors: leading-zero octets (Task 3), both-tools-silent reason (Task 4); the `::ffff:` mapping stays conservative.
- **Interfaces:** the presence test string of Task 2 is used by both launchers and nowhere else; Task 5's `Recorded by:` is what Task 6 documents.
