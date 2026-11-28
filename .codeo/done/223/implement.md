# Issue #223 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/223 |
| Branch | `feat/223-record-host-container-runs-show` |
| Updated | 2026-11-28 |

## Where this stands

Round 3, finished (after the send-back from `/codeo:qc` round 2). All seven tasks of the round-3 plan are built and reviewed, the build passes and the whole `shell` suite passes. Nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-11-28-record-host-meta-223.md` (committed in ac4a035). The base branch was already merged in (`sync-main.sh`: nothing to merge), and `overlap.sh` printed nothing.

**Built.**
- `.devcontainer/codeo-host.sh` (+ byte-identical template): `capture` prints the host record; facts it cannot get read `unknown: <reason>`; no network lookup, so no public IP.
- `scripts/meta.sh` and `skills/meta/SKILL.md`: `/codeo:meta`, unguarded like `/codeo:doctor`.
- `codeo-container.sh` and `codeo-sandbox.sh` (+ templates): write `~/.codeo-host` through stdin at creation; a container gets a late record from `codeo home` and `codeo shell`, a sandbox from `codeo issue --sandbox`.
- `codeo` (+ template): downloads and updates `codeo-host.sh` as a fourth script.
- `devcontainer-start.sh` step 3b': the VS Code route writes a record whose host facts are unknown with the reason.
- Tests: `tests/host.test.sh`, `meta.test.sh`, `meta-skill.test.sh`, `host-launch.test.sh` (new); `codeo-command`, `devcontainer`, `cmd-mode` and `role-guard` extended.

**Documentation changed.** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md`, `docs/handoff.md`, `docs/container-templates.md`, `changelog.d/223.md`. No wiki module.

**Build.** The `shell` suite's build command is `true`: exit 0. For the engineer's information, the full `bash tests/run.sh` also passed at the head (`9efc75c`) and `bash scripts/containers.sh --check` is clean; grading them is `/codeo:qc`'s.

**Deviations from the plan.**
- The plan's task 4 and 5 text only named the launchers; `tests/cmd-mode.test.sh` also changed (its docker stub answers the new `test -s` probe) and is **not in the plan's footprint**: `overlap.sh --outside 223` prints it. The footprint is `plan.md`'s, so it is left as is here; `/codeo:qc`'s verdict check will flag it, and the fix is one path added to `files:` by `/codeo:plan`.
- `scripts/containers.sh:13`'s header comment lists the managed scripts and omits `codeo-host.sh`. It is outside the footprint and the behaviour is right (it renders every template), so it is left alone.
- Two fix waves beyond per-task rounds: the new tests piped into `grep -q` under `pipefail`, which failed intermittently in the full suite (SIGPIPE), so they use here-strings and a guard in `tests/meta-skill.test.sh` keeps it that way; and the final review found docs, and `/codeo:meta`'s no-record message, naming `codeo issue` as a late-record command although it refuses an existing container, now corrected.
- Not built on the engineer's Mac: no host trial was run (Q2 skip), so the real `scutil`, `sw_vers`, `sysctl`, `ipconfig` and `networksetup` output, bash 3.2 on macOS, a real `sbx version` and a real `docker exec -i` are unverified. The Wi-Fi name may read unknown on macOS 14.4 and later.
- Pre-existing and left alone: `tests/role-guard.test.sh:26` has the same SIGPIPE pattern and flaked once in a full run.
- Deferred minors (all judged fine to defer by the final review): CRLF or unreadable record handling in `meta.sh`; the `docs/skills.md` flowchart's bare `doctor` and `meta` nodes; some test-strength gaps in the launcher tests; `sbx version` possibly rendering as `sbx sbx <v>`.


### Round 2

2026-11-28
(send-back from qc.md round 1)

Plan: `docs/plans/2026-11-28-record-host-meta-223-round-2.md` (committed in 95f6c56), the answer to a send-back to `/codeo:plan`; round 1's plan stands as its spec. `sync-main.sh`: the branch already contains `origin/main`; `overlap.sh` printed nothing. Each QC finding was checked against the code before work started (F1, F2, F5 and F8 reproduced by reading the lines it names).

**Built (seven tasks).**
- F1: `devcontainer-start.sh` step 3b' writes the `source=dev-container` record only when `CODEO_CMD_MODE` is unset; with it set and no record it writes nothing, so the next `codeo home`/`codeo shell` (container) or `codeo issue --sandbox` (sandbox) writes the real, late record. Tests: `cmd_mode_without_a_record_writes_none`, `cmd_mode_keeps_a_launcher_record`.
- F2 (Q5): `fact_lan` in `.devcontainer/codeo-host.sh` (+ template) takes the first private candidate (IPv4 10/8, 172.16/12, 192.168/16, 100.64/10, 169.254/16; IPv6 fc00::/7, fe80::/10) from `hostname -I`, the `ip route get` source or the macOS interfaces, else `unknown: the host's address is public, so it is not recorded`; boundary tests for every range edge.
- F5: `unknown: not connected to Wi-Fi` and `unknown: neither iwgetid nor nmcli is available`.
- F3: `scripts/meta.sh` names `codeo issue <N> --sandbox` when the sandbox marker exists (checked before the container test); F4: `real_capture_round_trips_through_the_display` feeds a real capture through `meta.sh` and also proves its own guard.
- F6, F8 and the docs: `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `changelog.d/223.md` and the header comment of `.devcontainer/scripts/role.sh` (comment only).

**Documentation pages changed.** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `changelog.d/223.md`. No wiki module.

**Build.** The `shell` suite's build command is `true`: exit 0. For information, at head `85bef51` the whole `bash tests/run.sh` printed `all cases passed`, `bash scripts/containers.sh --check` is all `ok` and `overlap.sh --outside 223` prints nothing; grading them is `/codeo:qc`'s.

**Deviations from the plan.** None. Every task's own review was clean on the first pass (no fix rounds), and the whole-round review found no Critical or Important finding.
- Left alone on purpose, per the plan: F7 (macOS truncates and Linux rounds the memory GiB, harmless) and `scripts/containers.sh:13`'s header comment (F9, no behaviour, outside the footprint).
- Deferred minors from the reviews: `hostname -I` entries are tried before the `ip route get` source, so a docker bridge address listed first is recorded as the LAN IP; `::ffff:`-mapped and leading-zero octets are judged conservatively; with both `iwgetid` and `nmcli` present but silent the reason names only `iwgetid`; a sandbox with no `/.dockerenv` and no marker reads as "not a container"; a few test-pin and stub-breadth gaps; the 3b' comment is ragged.
- An install that ran round 1's start script in cmd mode has the false placeholder, and `ensure_record`'s `test -s` never replaces it. Round 1 sits on this unmerged branch (no release carries it), so no real install has one; if one exists, removing `~/.codeo-host` and running `codeo shell` writes the real record.
- Not verified here: macOS bash 3.2 and the real `scutil`, `sw_vers`, `networksetup` and `ipconfig` output, a real `sbx` (marker, `HOME`, `/.dockerenv`), WSL2 mirrored mode.


### Round 3

2026-11-28
(send-back from qc.md round 2)

Plan: `docs/plans/2026-11-28-record-host-meta-223-round-3.md` (committed in 5280e48), the answer to a send-back to `/codeo:plan`; rounds 1 and 2's plans stand as its spec. `sync-main.sh`: the branch already contains `origin/main`; `overlap.sh` printed nothing. QC round 2's findings F10, F11 and F12 were re-checked against the code before work started.

The rule of the round: record a value only on positive evidence, otherwise `unknown:` with a reason that asserts nothing unobserved.

**Built (seven tasks).**
- F10: `devcontainer-start.sh` step 3b' also requires the sandbox marker to be absent, so a hand re-run in a sandbox writes no "VS Code" placeholder; both launchers' `ensure_record` treat a `source=dev-container` record as absent and replace it with a late record of real facts (a record a launcher wrote is still never rewritten); a late sandbox record's `image` is `unknown: the image pin is not read for an existing sandbox`.
- F11/F16: `lan_ip` is the private address of the default route's interface — Linux: the `ip route get` source decides; without one, `ip -o -4 addr` skipping docker*, br-*, virbr* and veth* interfaces; without `ip`, `hostname -I` skipping 172.17.*; macOS: `route -n get default`'s interface, else en0 then en1. A malformed, loopback, unspecified, multicast or reserved value is never called public (it reads `unknown: <tool> printed nothing usable`).
- F12/F16: the macOS Wi-Fi device comes from `networksetup -listallhardwareports` and a name is taken only from a `Current Wi-Fi Network: ` line, otherwise one `unknown:` text that does not claim the Mac is offline; a Wi-Fi port seen without a usable device reads `unknown: networksetup gave no usable Wi-Fi device name`; the `nmcli` colon escape is undone; both Linux tools silent reads `unknown: neither iwgetid nor nmcli reported a network`; a Docker engine with no platform name reads `Docker Engine <version>`.
- F13/F15: `scripts/meta.sh` shows `Recorded by:` for a late record and `Created by:` otherwise; the container no-record line no longer claims why a record is missing.
- F17: `docs/skills.md`'s `meta` section lists the sandbox marker.

**Documentation pages changed.** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md`, `changelog.d/223.md`. No wiki module.

**Build.** The `shell` suite's build command is `true`: exit 0. For information, at head `28f7577` the whole `bash tests/run.sh` printed `all cases passed`, `bash scripts/containers.sh --check` is all `ok` and `overlap.sh --outside 223` prints nothing; grading them is `/codeo:qc`'s.

**Deviations from the plan.**
- Review found real defects in four of the seven tasks, all fixed in fix rounds before the next task: a malformed route address reported as "public" (Task 3); two untrue sentences in the docs, repeated after the first fix (Task 6: the label is not "the first line", "never a Docker bridge address" overclaimed, the IPv6 sentence contradicted a test); and, from the final review, two `unknown:` reasons that asserted something unobserved (a malformed Wi-Fi device reported as "no Wi-Fi interface", a loopback or garbage value reported as "public"), fixed in one wave (28f7577) and re-reviewed clean. The wave went slightly wider than the plan on purpose: IPv4 0/8, 127/8 and everything from 224 up, and implausible IPv6 strings, count as unusable.
- `.devcontainer/README.md` was edited in that wave to describe the two behaviours; no plan task named that edit, and the page is in the footprint.
- Left alone on purpose: F7 (memory rounding) and `scripts/containers.sh`'s header comment.
- Deferred minors (the final review judged each fine to defer): a `tailscale0` or `wg0` address could be picked by the `ip -o -4 addr` fallback; a VPN default route's tunnel address is recorded as the LAN IP (documented); the macOS en0/en1 fallback is not proven to be the default-route interface; the placeholder's `container=` is the clone folder name; a late container record's `image=` is `codeo-dev:<name>` as `codeo` builds it, not observed; a real network named `Redacted Cafe` is rejected as unknown (a safe false negative); the README's list of unusable values omits reserved 240-254 and IPv4-mapped IPv6; stub and test-hygiene gaps (a failed-write stub leaves a saved record; two stale case names; a CRLF placeholder case unpinned).
- Not verified here: macOS bash 3.2, and the real output of `route -n get default`, `networksetup -listallhardwareports`, `networksetup -getairportnetwork`, `ipconfig getifaddr`, a real `sbx`, a real `docker exec` quoting, WSL2. The macOS parsers were written from documentation and fall to a truthful `unknown:` on any other format.

## Log

- 2026-11-28 — implemented: nine tasks, two review fix rounds plus one final-review wave · cost: 56m · sonnet-5-5 1.1M in + 28.3M cached / 192k out
- 2026-11-28 — implemented (round 2): seven tasks, no fix rounds · cost: 17m · sonnet-5-5 520k in + 16.4M cached / 80k out
- 2026-11-28 — implemented (round 3): seven tasks, four fix rounds and one final-review fix wave · cost: 28m · sonnet-5-5 924k in + 39.3M cached / 162k out
