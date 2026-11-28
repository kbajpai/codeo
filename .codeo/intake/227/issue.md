# Issue #227 — issue

## Questions

### Q1 — One issue or several?

**Answer:** one, consolidated, as #219 and #226 (engineer: "Try consolidate issues", run 5).

## Draft

Title: Close the #223 QC leftovers: untrue /codeo:meta lines, host-fact probes on unusual hosts, and doc and test gaps
Type: none. Labels: none. Priority: low (polish; nobody is waiting on it).

### Description

Close the non-blocking findings that `/codeo:qc` and `/codeo:implement` left on #223 (`/codeo:meta` and the host record) and that no issue carries. Two make `/codeo:meta` print untrue lines today; the rest are wrong-looking facts on unusual hosts, doc and comment slips and test gaps. They are fixed or ruled out in one pull request, as #185, #193, #205, #219 and #226 do for earlier workflows.

### Motivation / Context

`/codeo:triage` collected them on 2026-11-28 (run 6, Q1), and the engineer chose to file them as one issue. They sit in `.codeo/done/223/qc.md` (rounds 1-3) and `.codeo/done/223/implement.md` on `main`; the final QC round said "Nothing was filed with `/codeo:issue`" and called F18 and F20 "visible untruths in the output". #224 (v1.0.12) ships `/codeo:meta`.

### Key Requirements

Untrue `/codeo:meta` output:
- For a record with `after_creation=yes`, `scripts/meta.sh` (lines 61 and 76) no longer prints the heading "Host that created this container" and the footer "This is a snapshot taken when the container was created" unconditionally (F18).
- `wifi` reads `nmcli reported no active Wi-Fi network`, not `unknown: nmcli printed nothing`, when `nmcli` lists networks but none is active (`.devcontainer/codeo-host.sh:326-330`, F20). macOS's "You are not associated…" is not recorded as `unknown: networksetup printed nothing`, and a Linux host without `nmcli` names both probes it tried (F5).
- `scripts/meta.sh:21-22` no longer says a container "was created before codeo recorded its host" when `codeo-host.sh` was absent or the capture failed, and its `codeo shell <N>` advice does not appear for a VS Code container whose placeholder write failed (F15). `meta.sh:17` does not advise `codeo shell`, `codeo home` or `--rebuild` for an sbx sandbox, which none of them writes a record for, and does not say "this is not a container" for a sandbox without `/.dockerenv` (F3).

Wrong-looking facts on unusual hosts (each fixed, or stated as a caveat where the record shows it):
- `fact_lan` filters to private, CGNAT and link-local ranges (or says so), so a public address or a user-defined Docker bridge (172.18.x) is not recorded as the LAN IP; the `hostname -I` fallback skips more than 172.17.*; a `tailscale0` or `wg0` address and a VPN tunnel are not picked silently (F2, F24 and minors).
- Under WSL2 the LAN IP and memory carry the same `(WSL2, <distro>)` qualifier as `host_os`; `is_wsl` no longer labels WSL1 as WSL2 (F6, F19, F27).
- `fact_memory` truncates or rounds the same way on macOS and Linux (F7).
- A VS Code container with no record that `codeo home` or `codeo shell` records later is not labelled `source=host-command`, and a placeholder is upgraded by a later capture (F13). A late sandbox record does not present `image=sbx claude image` or an assumed `codeo-dev:<name>` as a fact (F14, F23).
- The sandbox engine string is not `sbx sbx <version>`, and `tests/host-launch.test.sh:292` pins the real output of `sbx version` (F22). `engine` is not a bare version on a Linux engine, `nmcli -t` SSIDs with `:` are unescaped, and a Mac on `en5` or higher gets a LAN IP (F16).
- `probe` (`.devcontainer/codeo-host.sh:45`) honours a command's exit status (F21); the comment at `codeo-host.sh:25-26` about an empty `PATH` is true (F25).
- Smaller: `::ffff:`-mapped and leading-zero octets, `iwgetid` and `nmcli` both silent, the macOS `en0`/`en1` fallback not proven to be the default-route interface, the placeholder's `container=` taking the clone folder name, and CRLF or unreadable record handling in `meta.sh`.

Docs, comments and tests:
- `.devcontainer/README.md` (~line 245) and the comment at `.devcontainer/scripts/role.sh:29` list `meta` among the skills outside the role guard (F8). `scripts/containers.sh:13` names `codeo-host.sh` (F9). `docs/skills.md`'s `meta` "Reads and writes" names the sandbox marker, its flowchart no longer shows bare `doctor` and `meta` nodes, and the README's list of unusable values includes reserved 240-254 (F17, F26, minors).
- A test chains a real `codeo-host.sh capture` into `meta.sh` rather than a hand-written fixture (F4); the test-pin and stub-breadth gaps and the ragged 3b' comment from `implement.md` are closed or recorded as accepted.
- The macOS commands (`scutil`, `sw_vers`, `sysctl`, `ipconfig`, `networksetup`, bash 3.2) and a real `sbx version` have been run on real hardware, or the gap is recorded: #223's first acceptance criterion (`codeo update`, `codeo home --rebuild`, `/codeo:meta`) was checked only through stubs.

### Acceptance Criteria
- [ ] `/codeo:meta` on a record with `after_creation=yes` prints a heading and footer that say it was recorded after the container was created; a test covers it.
- [ ] A host with `nmcli` and no active Wi-Fi network, and a macOS "not associated" reply, each record a true reason; a test covers each.
- [ ] A public address, a `172.18.x` bridge address and a WSL1 host are not recorded as a LAN IP or as WSL2 without a caveat; a test covers each.
- [ ] `meta.sh`'s advice and "not a container" text are right for an sbx sandbox and for a VS Code container whose placeholder write failed.
- [ ] A test runs a real `codeo-host.sh capture` into `meta.sh` and passes.
- [ ] The role-guard comment, `containers.sh` header and `docs/skills.md` statements listed above match the code.
- [ ] Each finding listed above is fixed or recorded as accepted in the pull request description, including the real-Mac check.
- [ ] `bash tests/readme.test.sh` and `bash tests/run.sh` pass.

### Out of Scope
- Container ownership and naming (#199), the #207 and #217 leftovers (#226), CI flakes (#220).
- Refreshing or live-querying the host record, a public IP lookup, and using the record anywhere but `/codeo:meta`.

### Reference
`.codeo/intake/triage/2026-11-28-6.md` Q1; `.codeo/done/223/qc.md` rounds 1-3 and `.codeo/done/223/implement.md` on `main`. Siblings: #185, #193, #205, #219, #226. Related: #223 (the feature), #224 (the release that ships it).

## Outcome

Approved and filed as #227 (priority: low).

## Log

- 2026-11-28 — drafted · cost: unavailable
