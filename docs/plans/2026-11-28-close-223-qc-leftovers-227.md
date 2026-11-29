# Close the #223 QC leftovers Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `/codeo:meta` and the host record stop printing untrue or unqualified facts, close the doc and test gaps #223's QC left, and say for every other finding whether it is fixed, already fixed, or accepted.

**Architecture:** Behaviour changes are in `.devcontainer/codeo-host.sh` (what is recorded, with a parenthesised caveat inside the value when a fact is real but may not mean what its label says), `scripts/meta.sh` (what is printed) and the two launchers (`codeo-container.sh`, `codeo-sandbox.sh`). Each task writes its failing test first. The one task that needs real hardware is last and is run by the engineer.

**Tech Stack:** bash 3.2-portable shell, tests under `tests/` (stub-driven, one `.test.sh` per script), Markdown docs.

**Spec:** `.codeo/227/issue.md` (Key Requirements and Acceptance Criteria) and `.codeo/done/223/qc.md` rounds 1-3 and `implement.md`. No reference doc: nothing here is a standing decision. The decisions this plan takes are in dossier Q1-Q3 and in Global Constraints.

## Global Constraints

- **Caveats live in the value (dossier Q2).** A real value that may not mean what its label says gets a trailing ` (<text>)`, as `host_os` already does with `(WSL2, <distro>)`. `meta.sh` prints values verbatim and gains no caveat keys. Several caveats stack in this order: route/fallback caveat first, WSL2 last. Exact texts, pinned by the tests:
  - `(WSL2 VM, <distro>)` on `lan_ip` and `host_memory` under WSL2; none under WSL1 (it shares the Windows network and memory), where `host_os` says `(WSL1, <distro>)`.
  - `(on <iface>, a tunnel interface)` when the default route's interface name starts `tailscale`, `wg`, `tun`, `tap`, `utun` or `zt`.
  - `(from hostname -I, interface not known)` for a `hostname -I` pick in 172.16.0.0/12 (Docker's bridge pools), the only fallback that cannot see the interface.
  - `(on en0, the default route was not read)` (or `en1`) for the macOS fallback.
- **Record only on positive evidence.** Round 3's rule of #223 stands: a reason in `unknown: …` asserts nothing unobserved.
- **No network lookup, no public IP, no use of the record outside `/codeo:meta`** (issue Out of Scope). `tests/host.test.sh`'s `no_network_lookup_is_ever_run` keeps proving it.
- **Byte parity.** `.devcontainer/codeo-host.sh` equals `templates/containers/.devcontainer/codeo-host.sh`; `.devcontainer/codeo-container.sh` and `.sbx/codeo-sandbox.sh` equal their `templates/containers/` copies after the codename substitution. Each edit is made in both places; `bash scripts/containers.sh --check` must print only `containers: ok` lines.
- **Bash 3.2 and macOS portable:** no `${var,,}`, no associative arrays, no `mapfile`; the empty-array idiom `${a[@]+"${a[@]}"}` the file uses stays.
- **Accepted, per dossier Q3** (recorded in the pull request, no task): an IPv4-mapped IPv6 address and a leading-zero octet read `unknown: … printed nothing usable`; a real network named like `Redacted Cafe` reads unknown on macOS; a sandbox with neither marker nor `/.dockerenv` is not detected, only its "not a container" line is reworded (Task 1). Also accepted, the plan's own call: a CRLF-edited `source=dev-container` placeholder is kept as a record, because `grep -qx` does not match it (a hand-edited file is the user's).
- **Documentation this change moves:** `README.md` (the host-record paragraph), `.devcontainer/README.md` (the record section and the hand-install curl lines), `.sbx/README.md` (the sandbox record paragraph and the curl lines), `docs/skills.md` (the `meta` section and its flowchart), `changelog.d/227.md`. All are Task 9. The Mermaid sequence diagram in `.devcontainer/README.md` shows call order, which no task changes; the `docs/skills.md` flowchart loses its two bare nodes (Task 9).
- **Invariants:** none configured. **Shared environment:** none, so no task carries `Needs lease:`; the build and the `shell` suite run in this checkout. Task 10 runs on the engineer's host and says so.
- **Proof of done.** The `shell` suite has no `filter`, so a task's proof is its own test file run directly (`bash tests/<file>.test.sh`, which prints `all cases passed`) and, last, the whole suite `bash tests/run.sh`, which must end `all cases passed`.
- **Commits:** one per task, staged by name; the plan document itself stays unstaged until the engineer asks.

## Review Focus

- A caveat that breaks a test expecting a bare address: Tasks 4-5 change `lan_ip`/`host_memory` values and update every existing case that pinned the bare form.
- `probe` honouring exit status (Task 2) changes every fact: a command that exits non-zero **with** output now reads `unknown: <cmd> failed`; non-zero with **no** output keeps `printed nothing`, so existing reasons do not move.
- A WSL2 host whose default route is a tunnel: both caveats appear, in the order above (Task 5 pins it).
- A macOS Mac whose `route` fails and whose `en0` is Ethernet: the fallback caveat says which interface answered (Task 4).
- `meta.sh` on a CRLF record and on a record that exists but cannot be read (Task 1).

## The findings ledger

`F` numbers are `.codeo/done/223/qc.md`'s. "Already" means #223's round 3 fixed it; the test named proves it on `main` today.

| Finding | Disposition | Where |
|---|---|---|
| F1, F10-F12 (blocking, fixed in #223) | already | — |
| F2 public address; F11 bridge order | already | `t_public_address_is_not_recorded`, `t_route_source_is_decisive_when_public` |
| F2 / F24 / minors: 172.18.x bridge, tunnel, VPN | fixed | Task 4 |
| F3 sandbox advice | already for a sandbox with its marker (`no_record_in_a_sandbox_names_issue_sandbox`); the unmarked sandbox's "not a container" line | Task 1 |
| F4 real capture into `meta.sh` | already | `real_capture_round_trips_through_the_display` |
| F5 macOS "not associated"; Linux names both missing tools | already | `t_not_associated_asserts_nothing`, `t_wifi_names_both_missing_tools`, `t_wifi_one_tool_missing_names_the_other` |
| F6, F19, F27 WSL | fixed | Task 5 |
| F7 memory rounding | fixed | Task 2 |
| F8 role-guard comment and README | already (`role.sh:28`, `.devcontainer/README.md:245`) | — |
| F9 `containers.sh` header | fixed | Task 9 |
| F13 label on a late record | already (`Recorded by:`; placeholder upgraded by `t_placeholder_is_replaced_by_a_late_record`) | — |
| F14 late sandbox image | already (`t_late_sandbox_image_is_an_honest_unknown`) | — |
| F15 container advice | fixed | Task 1 |
| F16 engine, `nmcli` colon, `en5` | already (`t_engine_without_platform_name`, `t_nmcli_colon_is_unescaped`, `t_macos_default_route_interface_is_used`) | — |
| F17 sandbox marker in `docs/skills.md`; flowchart nodes; 240-254 | marker already; the rest fixed | Task 9 |
| F18 heading and footer | fixed | Task 1 |
| F20 `nmcli` no active network | fixed | Task 3 |
| F21 `probe` exit status | fixed | Task 2 |
| F22 `sbx sbx version` | fixed | Task 6 |
| F23 late container image | fixed | Task 7 |
| F25 empty-PATH comment | fixed | Task 2 |
| F26 hand-install curl lines | fixed | Task 9 |
| Minors: CRLF, unreadable record | fixed | Task 1 |
| Minors: macOS `en0`/`en1` fallback | fixed (caveat) | Task 4 |
| Minors: placeholder `container=`; ragged 3b' comment; failed-write stub | fixed | Tasks 7-8 |
| Minors: stale case names | none found: a scan of `host`, `host-launch`, `devcontainer` and `cmd-mode` tests for a `current=` that differs from its function name printed nothing | — |
| Minors: `::ffff:`, leading zero, `Redacted`, unmarked sandbox, CRLF placeholder | accepted | Global Constraints |
| Real-Mac check | commands run in Task 10; the end-to-end `codeo update` → `codeo home --rebuild` → `/codeo:meta` needs a release carrying these scripts, so it is recorded in the pull request as the post-release check | Task 10 |

```mermaid
flowchart TD
    A[fact_lan] --> M{macOS?}
    M -- yes --> R[route -n get default]
    R -- interface found --> P1[ipconfig getifaddr iface]
    R -- none --> P2["en0 then en1<br/>caveat: on en0, the default route was not read"]
    M -- no --> I{ip present?}
    I -- yes --> S[ip route get 1.1.1.1 src and dev]
    S -- src --> P3["src is decisive<br/>caveat if dev is a tunnel"]
    S -- none --> L["ip -o -4 addr, skipping docker br virbr veth<br/>and tailscale wg tun tap utun zt"]
    I -- no --> H["hostname -I, skipping 172.17.*<br/>caveat if 172.16/12"]
    P1 & P2 & P3 & L & H --> W{WSL2?}
    W -- yes --> Q["caveat: WSL2 VM, distro"]
```

## File Structure

| File | Change |
|---|---|
| `scripts/meta.sh` | Task 1 |
| `tests/meta.test.sh` | Task 1 |
| `.devcontainer/codeo-host.sh` + `templates/containers/.devcontainer/codeo-host.sh` | Tasks 2-5 |
| `tests/host.test.sh` | Tasks 2-5 |
| `.sbx/codeo-sandbox.sh` + `templates/containers/.sbx/codeo-sandbox.sh` | Task 6 |
| `.devcontainer/codeo-container.sh` + `templates/containers/.devcontainer/codeo-container.sh` | Task 7 |
| `tests/host-launch.test.sh` | Tasks 6-7 |
| `.devcontainer/scripts/devcontainer-start.sh` | Task 8 |
| `tests/devcontainer.test.sh` | Task 8 |
| `scripts/containers.sh` | Task 9 (header comment) |
| `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md`, `changelog.d/227.md` | Task 9 |
| `docs/plans/2026-11-28-close-223-qc-leftovers-227.md` | this plan |

## Tasks

### Task 1: `meta.sh` — a late record's heading and footer, the no-record texts, CRLF, an unreadable record

**Files:**
- Modify: `scripts/meta.sh`
- Test: `tests/meta.test.sh`

**Interfaces:** Produces the printed texts below; Task 9 quotes them in `docs/skills.md`.

- [ ] **Step 1: Write the failing tests** in `tests/meta.test.sh` (add each name to `cases=(…)`):
  - `late_record_heading_and_footer_say_after_creation`: a record with `after_creation=yes` prints the line `Host record, written after this container was created` and not `Host that created this container`; the last line starts `This is a snapshot taken when the record was written, after the container was created, not a live reading.` and still contains `Most likely stale: LAN IP, Wi-Fi`. A timely record still prints `Host that created this container` and the old footer (extend `timely_record_still_says_created_by`).
  - `crlf_record_prints_clean_values`: the fixture written with `\r\n` line endings prints `Memory: 16 GiB` (no `\r`; check with `grep -c $'\r'` on the output = 0).
  - `unreadable_record_says_so`: skipped when `id -u` is 0; otherwise `chmod 000` a record file and expect `No host record: <path> exists but cannot be read.`
  - Update `no_record_in_a_container_says_created_before` and `no_record_in_a_container_still_names_shell_home_rebuild` to the new container line, and `no_record_on_the_host_says_not_a_container` to the new third line, both below. Add `no_record_text_never_claims_a_sandbox_is_not_a_container`: with neither marker nor `/.dockerenv`, the line contains `sandbox` and `codeo issue <N> --sandbox`.
- [ ] **Step 2: Run it to see it fail.** `bash tests/meta.test.sh` → `FAIL late_record_heading_and_footer_say_after_creation` and the CRLF case (the others fail on text).
- [ ] **Step 3: Implement in `scripts/meta.sh`.** Heading and footer chosen by `$after`; in the read loop `line=${line%$'\r'}`; the unreadable branch before the no-record branch (`-e` and not `-d` and not `-r`). Exact texts:
  - container: `No host record: this container has none. If a codeo command started it, run codeo shell <N> (an issue container) or codeo home (the home container) on the host to write one (run codeo update first if the host scripts are older than this feature); if VS Code started it, run bash .devcontainer/scripts/devcontainer-start.sh in it.`
  - neither marker nor `.dockerenv`: `No host record: no record, sandbox marker, /.dockerenv or /run/.containerenv was found here, so this does not look like a codeo container or sandbox. /codeo:meta reports the host of a codeo container or sandbox; a sandbox whose start script has not run looks the same, and codeo issue <N> --sandbox on the host writes its record.`
  - Update the header comment of the script to match.
- [ ] **Step 4: Proof.** `bash tests/meta.test.sh` → `all cases passed`; `bash tests/meta-skill.test.sh` → `all cases passed` (it greps the script).
- [ ] **Step 5: Commit** `git add scripts/meta.sh tests/meta.test.sh` · `fix: /codeo:meta words a late record, a missing record and CRLF truthfully (#227)`.

### Task 2: `codeo-host.sh` — `probe` honours exit status, memory rounds alike, the empty-PATH comment

**Files:**
- Modify: `.devcontainer/codeo-host.sh`, `templates/containers/.devcontainer/codeo-host.sh`
- Test: `tests/host.test.sh`

**Interfaces:** Produces `probe`'s new rule (below) and the test helper `hs_rc <cmd> <code>`; Tasks 3-5 use both.

- [ ] **Step 1: Extend the stub and write the failing tests.** In `hs_stub`, the final `exit 0` becomes `exit "$(cat "$d/rc_$n" 2>/dev/null || echo 0)"`; add `hs_rc() { printf '%s\n' "$2" >"$hs_dir/rc_$1"; }`. New cases (add to `cases=`):
  - `failing_command_with_output_is_not_a_fact`: macOS setup, `hs_out scutil "ComputerName: not set"`, `hs_rc scutil 1` → `want 'host_name=mac.local'` (the `hostname` fallback). Another: `hs_out docker "Error response from daemon"`, `hs_rc docker 1` → `want 'engine=unknown: docker failed'`.
  - `failing_command_with_no_output_keeps_printed_nothing`: `hs_rc sysctl 1` with no `sysctl_hw.ncpu` output → the reason still reads `unknown: sysctl printed nothing` for `host_cpus` after the `nproc` fallback is absent (`hs_none nproc`).
  - `macos_memory_rounds_like_linux`: `hs_out sysctl_hw.memsize 4026531840` → `want 'host_memory=4 GiB'`.
- [ ] **Step 2: Run to see it fail.** `bash tests/host.test.sh` → the three new cases fail.
- [ ] **Step 3: Implement in `codeo-host.sh`.** `probe`: capture the command's status; non-zero with non-empty cleaned output → `note_miss "unknown: $1 failed"` and return 1; non-zero with empty output → the existing `printed nothing`. macOS memory: `val="$(((val + 536870912) / 1073741824)) GiB"`. Replace the comment at lines 25-26 with: `# Only bash builtins sit on the capture path besides the probed commands themselves, so a host with an empty PATH still gets every key; each fact then reads unknown with its reason, the capture time included.` Mirror into the template.
- [ ] **Step 4: Proof.** `bash tests/host.test.sh` → `all cases passed`.
- [ ] **Step 5: Commit** `git add .devcontainer/codeo-host.sh templates/containers/.devcontainer/codeo-host.sh tests/host.test.sh` · `fix: a failing probe is not a fact; memory rounds alike on macOS and Linux (#227)`.

### Task 3: `codeo-host.sh` — `nmcli` with no active network

**Files:**
- Modify: `.devcontainer/codeo-host.sh` + template
- Test: `tests/host.test.sh`

- [ ] **Step 1: Write the failing test** `nmcli_lists_networks_but_none_active`: Linux setup, `hs_stub nmcli`, `hs_out nmcli $'no:Neighbour\nno:Cafe'`, no `iwgetid` → `want 'wifi=unknown: nmcli reported no active Wi-Fi network'`. And `nmcli_with_iwgetid_silent_names_both`: the same plus `hs_stub iwgetid` (prints nothing) → `want 'wifi=unknown: neither iwgetid nor nmcli reported a network'` (the existing wording stays).
- [ ] **Step 2: Run to see it fail.** `bash tests/host.test.sh` → the first case reads `unknown: nmcli printed nothing`.
- [ ] **Step 3: Implement** in `fact_wifi`: remember whether the `nmcli -t -f active,ssid dev wifi` loop saw any line; with lines but no `yes:`, `miss` is `unknown: nmcli reported no active Wi-Fi network`; with no line at all it stays `nmcli printed nothing`. Template too.
- [ ] **Step 4: Proof.** `bash tests/host.test.sh` → `all cases passed`.
- [ ] **Step 5: Commit** `git add` the three files · `fix: wifi says nmcli found no active network when it lists none active (#227)`.

### Task 4: `codeo-host.sh` — the LAN address carries a caveat where it may mislead

**Files:**
- Modify: `.devcontainer/codeo-host.sh` + template
- Test: `tests/host.test.sh`

**Interfaces:** Produces `lan_note <text>`: appends ` (<text>)` to `val` (Task 5 reuses it for WSL2 — define it near `emit`, not inside `fact_lan`).

- [ ] **Step 1: Write the failing tests:**
  - `hostname_i_bridge_range_pick_has_a_caveat`: Linux, no `ip`, `hostname -I` → `172.18.0.1` → `want 'lan_ip=172.18.0.1 (from hostname -I, interface not known)'`; and `hostname -I` → `192.168.1.20` stays bare.
  - `tunnel_interfaces_are_skipped_in_the_address_list`: `ip` present, no route source, `ip -o -4 addr` gives `tailscale0 100.101.102.103/32` then `eth0 10.0.0.5/24` → `want 'lan_ip=10.0.0.5'`; with only `wg0 10.8.0.2/24` → `want 'lan_ip=unknown: ip printed nothing usable'`.
  - `tunnel_default_route_has_a_caveat`: `ip route get` → `1.1.1.1 dev tun0 src 10.8.0.2 uid 0` → `want 'lan_ip=10.8.0.2 (on tun0, a tunnel interface)'`; `dev eth0 src 192.168.1.20` stays bare.
  - `macos_fallback_names_the_interface`: update `t_macos_without_default_route_tries_en0_en1` and `t_macos_private_en1_wins_over_public_en0` to expect `lan_ip=<addr> (on en0, the default route was not read)` / `(on en1, …)`.
  - A `route -n get default` that names an interface stays bare (`t_macos_default_route_interface_is_used` unchanged).
- [ ] **Step 2: Run to see it fail.** `bash tests/host.test.sh` → each new case fails.
- [ ] **Step 3: Implement.** `is_tunnel_iface <name>` (case on `tailscale*|wg*|tun*|tap*|utun*|zt*`); add it to the skip pattern in the `ip -o -4 addr` loop; read the word after `dev` beside the word after `src` in the route output; the macOS fallback records which of `en0`/`en1` was picked; the `hostname -I` pick that falls in 172.16/12 gets the caveat (octet test with the same regex `is_private` uses). Apply `lan_note` only after a successful pick. Template too.
- [ ] **Step 4: Proof.** `bash tests/host.test.sh` → `all cases passed`.
- [ ] **Step 5: Commit** · `fix: a LAN address that may be a bridge, tunnel or fallback says so (#227)`.

### Task 5: `codeo-host.sh` — WSL1 is not WSL2, and WSL2's address and memory say whose they are

**Files:**
- Modify: `.devcontainer/codeo-host.sh` + template
- Test: `tests/host.test.sh`

**Interfaces:** Consumes `lan_note` (Task 4). Produces `wsl_version` — prints `1`, `2` or nothing.

- [ ] **Step 1: Write the failing tests** (existing WSL2 case at `host.test.sh:137` keeps passing):
  - `wsl2_address_and_memory_carry_the_vm_caveat`: `uname -r` `5.15.90.1-microsoft-standard-WSL2`, `WSL_DISTRO_NAME=Ubuntu`, route source `172.20.0.5` → `want 'lan_ip=172.20.0.5 (WSL2 VM, Ubuntu)'` and `want 'host_memory=16 GiB (WSL2 VM, Ubuntu)'`; with a tunnel route the value is `10.8.0.2 (on tun0, a tunnel interface) (WSL2 VM, Ubuntu)`.
  - `wsl1_is_not_called_wsl2`: `uname -r` `4.4.0-19041-Microsoft`, `WSL_DISTRO_NAME=Ubuntu` → `want 'host_os=Ubuntu 24.04 LTS (WSL1, Ubuntu)'`, `lan_ip` and `host_memory` bare.
  - `microsoft_kernel_without_a_distro_name_is_not_wsl`: no `WSL_DISTRO_NAME` → `host_os` has no parenthesis (today's behaviour, pinned).
- [ ] **Step 2: Run to see it fail.** `bash tests/host.test.sh` → the WSL1 case reads `(WSL2, Ubuntu)`.
- [ ] **Step 3: Implement `wsl_version`** in place of `is_wsl`: WSL2 when `uname -r` contains `WSL2` (any case) or `microsoft-standard`; WSL1 when it contains `microsoft` (any case) otherwise; both only with `WSL_DISTRO_NAME` set. `fact_os` prints `(WSL<v>, <distro>)`; `fact_lan` and `fact_memory` call `lan_note "WSL2 VM, $WSL_DISTRO_NAME"` when it prints `2`. Template too.
- [ ] **Step 4: Proof.** `bash tests/host.test.sh` → `all cases passed`; `bash tests/meta.test.sh` → `all cases passed`.
- [ ] **Step 5: Commit** · `fix: WSL1 is labelled WSL1; a WSL2 address and memory are the VM's (#227)`.

### Task 6: `codeo-sandbox.sh` — the sandbox engine reads `sbx <version>`

**Files:**
- Modify: `.sbx/codeo-sandbox.sh`, `templates/containers/.sbx/codeo-sandbox.sh` (`ensure_record`, lines ~211-215)
- Test: `tests/host-launch.test.sh` (`t_engine_line_names_sbx`, `sx_setup`'s `version` default)

- [ ] **Step 1: Write the failing test.** Make `sx_setup`'s default `version` file the real output `sbx version v0.54.1 3df896d5784200e8dfe6dca28ebd7102fe064169` (`docs/dev-environment-sbx-evaluation.md:490`) and change the first assertion to `engine=sbx v0.54.1`. Keep the failing- and silent-`sbx version` cases (`engine=sbx`). Add: `sbx version` printing only `0.9.1` → `engine=sbx 0.9.1`; two lines → only the first counts.
- [ ] **Step 2: Run to see it fail.** `bash tests/host-launch.test.sh` → `engine line: engine=sbx sbx version v0.54.1 3df896d…`.
- [ ] **Step 3: Implement.** Take the first line, drop a leading word `sbx`, then a leading word `version`, keep the first remaining word as the version; the engine is `sbx <version>`, or `sbx` when nothing is left. Both files.
- [ ] **Step 4: Proof.** `bash tests/host-launch.test.sh` → `all cases passed`; `bash scripts/containers.sh --check` prints only `containers: ok …`.
- [ ] **Step 5: Commit** · `fix: the sandbox engine reads sbx <version>, not sbx sbx version (#227)`.

### Task 7: `codeo-container.sh` — a late record reads the container's image

**Files:**
- Modify: `.devcontainer/codeo-container.sh`, template (`ensure_record`, lines ~177-196)
- Test: `tests/host-launch.test.sh` (`hl_setup`'s docker stub; the failed-write case)

- [ ] **Step 1: Write the failing tests.** The `hl_setup` docker stub answers `inspect --format {{.Config.Image}} <name>` from a file `inspect_out` (default `codeo-dev:<name>`), with an exit code from `inspect_rc`. New cases: `late_container_image_is_read_not_assumed` (`inspect_out` = `custom:7` → `image=custom:7` in the late record); `late_container_image_unreadable_is_unknown` (`inspect_rc`=1 → `image=unknown: the image was not read from the container`); a record written at creation keeps the `image` argument and never calls `inspect`. Fix the stub so a failing write (`write_rc`) does **not** save the record to `home/.codeo-host`, and assert in the existing write-failure case that no record file exists afterwards (the minor from #223's implement round 3, for both `hl_` and `sx_`).
- [ ] **Step 2: Run to see it fail.** `bash tests/host-launch.test.sh` → the late-image case reads `image=codeo-dev:<name>`.
- [ ] **Step 3: Implement.** When `created` is not 1, `image` for the capture is `docker inspect --format '{{.Config.Image}}' "$name"` (trimmed), or the text above when it fails or is empty. Both files.
- [ ] **Step 4: Proof.** `bash tests/host-launch.test.sh` → `all cases passed`; `bash tests/cmd-mode.test.sh` → `all cases passed` (its docker stub answers the new call or ignores it); `bash scripts/containers.sh --check` → only `ok`.
- [ ] **Step 5: Commit** · `fix: a late container record reads its image instead of assuming it (#227)`.

### Task 8: the VS Code placeholder — an honest `container=` and a readable comment

**Files:**
- Modify: `.devcontainer/scripts/devcontainer-start.sh` (step 3b', lines ~280-304)
- Test: `tests/devcontainer.test.sh`

- [ ] **Step 1: Write the failing test** `placeholder_container_is_not_presented_as_a_name`: the placeholder written by a VS Code start has `container=unknown: not known inside the container (clone folder <basename>)`; update the case that pinned `container=<basename>` (`start_writes_a_dev_container_record_when_none_exists`). `meta.sh` of it prints `Container: unknown: not known inside the container (clone folder …)`.
- [ ] **Step 2: Run to see it fail.** `bash tests/devcontainer.test.sh` → the new assertion fails.
- [ ] **Step 3: Implement** the text above, and rewrite the 3b' comment as three short paragraphs: when no placeholder is written (a record exists; `CODEO_CMD_MODE` set; sandbox marker present), what is written, how (temp file, `mv`, one TODO on failure).
- [ ] **Step 4: Proof.** `bash tests/devcontainer.test.sh` → `all cases passed`; `bash tests/cmd-mode.test.sh` → `all cases passed`.
- [ ] **Step 5: Commit** · `fix: the VS Code placeholder does not present the clone folder as the container's name (#227)`.

### Task 9: documentation, comments and the changelog

**Files:**
- Modify: `scripts/containers.sh:13`, `README.md` (the "The host record" paragraph, ~line 294), `.devcontainer/README.md` (~189, 215; curl lines ~40-45), `.sbx/README.md` (~156; curl lines ~144-150), `docs/skills.md` (`meta` section ~329-346 and the flowchart ~10-20), `changelog.d/227.md` (new)
- Test: `tests/readme.test.sh`, `tests/skills-doc.test.sh`

- [ ] **Step 1: Write the failing check.** `grep -c 'codeo-host.sh' scripts/containers.sh` prints `0` and `grep -c 'curl -fsSL -o codeo-host.sh' .devcontainer/README.md .sbx/README.md` prints `0` for both: the gaps exist.
- [ ] **Step 2: Fix each statement so it matches the code of Tasks 1-8:**
  - `scripts/containers.sh:13`: list `codeo-host.sh` among the managed scripts.
  - Add a `curl -fsSL -o codeo-host.sh …/.devcontainer/codeo-host.sh` line beside the `codeo-track.sh` one in `.devcontainer/README.md` and `.sbx/README.md`, in the same form (and the "other project" form `.sbx/README.md` gives).
  - The host-record paragraphs (`README.md`, `.devcontainer/README.md`, `.sbx/README.md`): the four caveat texts of Global Constraints; the WSL1/WSL2 distinction; `hostname -I` skips 172.17.* and a 172.16/12 pick is caveated; tunnel interfaces; memory rounds to the nearest GiB; the unusable-value list adds 224-255 first octets (multicast, reserved); a `nmcli` with no active network reads `nmcli reported no active Wi-Fi network`; the sandbox engine reads `sbx <version>`; a late container record's image is read with `docker inspect`; `/codeo:meta` words a late record's heading and footer as in Task 1.
  - `docs/skills.md`: the `meta` section names the late-record heading, the unreadable-record line and the no-record texts; delete the bare `doctor` and `meta` nodes from the flowchart (they are not part of the workflow, as the page's own first paragraph says).
  - `changelog.d/227.md`: one bullet, in the form of `changelog.d/224.md`, ending `(#227)`.
- [ ] **Step 3: Proof.** `bash tests/readme.test.sh` → `all cases passed`; `bash tests/skills-doc.test.sh` → `all cases passed`; `bash tests/changelog.test.sh` → `all cases passed`; `grep -c 'codeo-host.sh' scripts/containers.sh` prints `1` or more.
- [ ] **Step 4: Commit** the named files · `docs: the host record's pages, comments and changelog match the code (#227)`.

### Task 10: the real-Mac check

Runs on: the engineer's host

This task is run by the engineer on their Mac, after Tasks 1-9 are committed and pushed. The implementer stops here, prints the three commands, and waits for the pasted output; it does not run them. Each command is one line that any shell passes through unchanged.

- [ ] **Step 1: Fetch this branch's script.**
  `curl -fsSL -o codeo-host-227.sh https://raw.githubusercontent.com/kbajpai/codeo/chore/227-close-223-qc-leftovers-untrue/.devcontainer/codeo-host.sh`
  Expected: no output, and a file `codeo-host-227.sh` in the current folder.
- [ ] **Step 2: Capture with macOS's own bash 3.2.**
  `/bin/bash codeo-host-227.sh capture --name probe --image probe --source host-command`
  Expected: exit 0 and the 13 keys. Read against the Mac: `host_name` is the computer name, `host_os` starts `macOS`, `host_memory` is the installed GiB, `lan_ip` is the Wi-Fi or Ethernet address with no caveat when `route -n get default` names its interface, and `wifi` is the network name or an `unknown:` that does not claim the Mac is offline (macOS 14.4 and later may withhold the name).
- [ ] **Step 3: Read the sbx version line.**
  `sbx version`
  Expected: a line shaped `sbx version v<x.y.z> <hash>`, which Task 6 turns into `sbx v<x.y.z>`.
- [ ] **Step 4: Settle.** Paste the outputs back. A fact the real output contradicts becomes a fix and a test in the relevant task's file, committed before the pull request; otherwise the dossier records the outputs. Proof: the pasted `lan_ip`, `wifi` and `engine`-free keys match the Mac, and `bash tests/run.sh` still ends `all cases passed`. The end-to-end route (`codeo update`, `codeo home --rebuild`, `/codeo:meta`) needs a release carrying these scripts, so the pull request description names it as the check to run after the release.

### Task 11: the whole suite

- [ ] **Step 1:** `bash scripts/containers.sh --check` → only `containers: ok …` lines.
- [ ] **Step 2:** `bash tests/readme.test.sh` → `all cases passed`.
- [ ] **Step 3:** `bash tests/run.sh` → ends `all cases passed`.
- [ ] **Step 4:** `bash /workspaces/.claude/plugins/cache/codeo/codeo/1.0.12/scripts/overlap.sh --outside 227` prints nothing (every changed path is in the footprint).

## Self-review

- **Spec coverage:** criteria 1 → Task 1; 2 → Task 3 plus the already-fixed macOS tests in the ledger; 3 → Tasks 4-5 (public already); 4 → Task 1; 5 → ledger (`real_capture_round_trips_through_the_display`); 6 → Task 9 and ledger (F8 already); 7 → the ledger and the pull request description, with Task 10 for the Mac; 8 → Task 11.
- **Type consistency:** `lan_note`, `wsl_version`, `hs_rc`, `is_tunnel_iface` are each defined in one task and used by name in the later ones.
- **Proportion:** the plan is about four times the issue's length because eleven test-first tasks each carry their pins; no step carries a function body.
