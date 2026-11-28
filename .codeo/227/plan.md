# Issue #227 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/227 |
| Branch | `chore/227-close-223-qc-leftovers-untrue` |
| Updated | 2026-11-28 |

## Where this stands

Planned and approved. Plan: `docs/plans/2026-11-28-close-223-qc-leftovers-227.md` (unstaged). Nothing is open. Next: `/codeo:implement`.

## Questions

### Q1 — Is the real-Mac check run in this workflow, or recorded as an accepted gap?

**Why it matters:** the seventh acceptance criterion asks for the real-Mac check to be "fixed or recorded as accepted". The macOS parsers in `.devcontainer/codeo-host.sh` (`scutil`, `sw_vers`, `sysctl`, `route -n get default`, `ipconfig getifaddr`, `networksetup`) were written from documentation and have only ever run against stubs, and so has the sandbox engine line (F22). With *run it*, the plan gets one last task marked `Runs on: the engineer's host`: three commands on your Mac, whose output you paste back (copy this branch's `codeo-host.sh` out of the container with `docker cp`, run `bash codeo-host-227.sh capture --name probe --image probe --source host-command`, run `sbx version`), and a parser the real output contradicts is fixed in this pull request. With *accept*, no task is added, the pull request description says the macOS commands remain unverified, and F22 is fixed from the one real line the repository holds (`sbx version v0.54.1 3df896d…`, `docs/dev-environment-sbx-evaluation.md:490`).

If you pick *run it*, say whether the machine you would run it on is the Mac (zsh or bash); the three commands are written so that any shell passes them through unchanged.

**Options:** run it on my Mac in this workflow (recommended) · accept the gap, record it in the pull request.

**Answer:**
Run it on my Mac in this workflow. (The engineer's reply in the conversation, 2026-11-28: "go ahead with your picks", taking the recommended option; the machine is taken to be the Mac. The commands are neutral, so any shell passes them.)

### Q2 — Where does a caveat about a doubtful fact go: in the recorded value, or in a line `meta.sh` adds?

**Why it matters:** several leftovers are values that are real but may not mean what the label says: the LAN IP and memory under WSL2 are the WSL VM's (F6, F19); without `ip`, `hostname -I` gives addresses with no interface, so a `172.18.x` Docker bridge or a tunnel address can be the one picked (F24); a `tailscale0`, `wg0` or VPN default-route address is picked silently; the macOS `en0`/`en1` fallback is not proven to be the default route's interface. The issue allows "fixed, or stated as a caveat where the record shows it".

- *In the value* (recommended): the capture appends a parenthesis, as `host_os` already does with `(WSL2, <distro>)`: `lan_ip=172.20.0.5 (WSL2 VM, Ubuntu)`, `host_memory=8 GiB (WSL2 VM, Ubuntu)`, `lan_ip=172.18.0.1 (from hostname -I, interface not known)`, `lan_ip=10.8.0.2 (on tun0, a tunnel interface)`. One mechanism, all in `codeo-host.sh`; `meta.sh` keeps printing values verbatim. The value is no longer a bare address.
- *A line from `meta.sh`*: the record gains keys (`lan_note=`, `memory_note=`) and `meta.sh` prints them under the fact. The value stays a bare address; two scripts and the record format change.
- *Refuse instead*: any doubtful address reads `unknown: <reason>`. Simplest and never wrong, but a WSL2 or VPN host then never shows an address at all.

Either way the tunnel and bridge interface names (`tailscale*`, `wg*`, `tun*`, `tap*`, `utun*`, `zt*`) join the skip list of the `ip -o -4 addr` fallback, where skipping is possible.

**Options:** in the value (recommended) · a line from `meta.sh` · refuse instead.

**Answer:**
In the value. (The engineer's reply in the conversation, 2026-11-28: "go ahead with your picks", taking the recommended option.)

### Q3 — Which small leftovers are recorded as accepted and left as they are?

**Why it matters:** each one accepted is a line in the pull request description and no task; each one fixed is a test and a change in `codeo-host.sh` and its template. I propose to accept these four, because in each the code already gives a truthful `unknown:` and a fix adds parsing for a case nobody has met:

1. An IPv4-mapped IPv6 address (`::ffff:192.168.1.5`) is not recognised as an address, so it reads `unknown: … printed nothing usable`.
2. An IPv4 octet with a leading zero (`192.168.01.5`) is treated the same way.
3. A real Wi-Fi network whose name contains "redacted" (`Redacted Cafe`) reads as unknown on macOS.
4. A sandbox that has neither the `~/.codeo-sandbox` marker nor `/.dockerenv` cannot be told from a plain host; the "not a container" line is reworded to say what was looked for and not found, but no new detection is added.

Everything else the issue lists is fixed, or shown in the plan's ledger as already fixed by #223's round 3 with the commit that did it (F3's marker check, F5's macOS text, F8, F13, F14, F16, F17 and the `iwgetid`-and-`nmcli`-both-silent reason are in that group; the real-capture test of F4 exists as `real_capture_round_trips_through_the_display`).

**Options:** accept all four (recommended) · accept some (name them) · fix all four.

**Answer:**
Accept all four. (The engineer's reply in the conversation, 2026-11-28: "go ahead with your picks", taking the recommended option.)

## Notes

- Other workflows in flight (`inflight.sh --except 227`, 2026-11-28): #193 (`docs/193-close-179-182-qc-leftovers`, kbajpai, at `init`, waiting on its own `plan.md` Q1) and #220 (`fix/220-make-shell-tests-deterministic-under`, kbajpai, at `init`, waiting for `/codeo:plan`). Neither has a footprint and neither branch has changed a file, so there is nothing to compare yet; that is not the same as no overlap. #220 is about the shell tests and this plan adds cases to `tests/host.test.sh`, `tests/meta.test.sh`, `tests/host-launch.test.sh` and `tests/devcontainer.test.sh`; `overlap.sh` is run again at the hand-off.
- No invariants document, no shared environment, no `wiki` module; the overlay has no `plan-shape`, `proof-of-done` or `wiki-rules` section (each exits 3). The `shell` suite has no `filter`, so a task's proof is `bash tests/run.sh`.
- Decided without a question, to be shown in the draft: `probe` treats a non-zero exit as a miss (F21); a late container record reads its image with `docker inspect` (F23); the sandbox engine reads `sbx <version>` (F22); WSL1 is told from WSL2 by the kernel release and carries no VM qualifier, since WSL1 shares the Windows network stack (F27); memory rounds the same way on macOS and Linux (F7).

- 2026-11-28 — approved by the engineer ("Approved"); the plan is `docs/plans/2026-11-28-close-223-qc-leftovers-227.md`, left unstaged.

## Outcome

**Plan:** `docs/plans/2026-11-28-close-223-qc-leftovers-227.md`, approved by the engineer, left unstaged. Shape: a scoped, executable plan under `plansDir` (eleven test-first tasks, one `Runs on: the engineer's host`); no reference doc, since nothing here is a standing decision. `superpowers:brainstorming` and `superpowers:writing-plans` were used; `engineering:system-design` and `engineering:architecture` were not needed (no new component; the one design choice, Q2, is in the plan's Global Constraints).

**Decisions.**
- Q1: the real-Mac check runs in this workflow (Task 10: three neutral commands on the engineer's Mac). The end-to-end `codeo update` → `codeo home --rebuild` → `/codeo:meta` needs a release, so the pull request names it as the post-release check.
- Q2: a caveat about a doubtful fact is a parenthesis inside the recorded value, as `host_os` already does. Rejected: caveat keys printed by `meta.sh`; refusing the value as `unknown:`.
- Q3: accepted as they are: an IPv4-mapped IPv6 address, a leading-zero octet, a network named like `Redacted Cafe`, and the unmarked sandbox (only its line is reworded). The plan also accepts a CRLF-edited placeholder as a record.
- Plan's own calls: a `hostname -I` pick in 172.16/12 carries the caveat and other picks stay bare; the VS Code placeholder's `container=` reads `unknown: not known inside the container (clone folder <name>)`; `probe` treats non-zero status with output as a miss and keeps `printed nothing` for non-zero with none.
- About half the issue's findings were already fixed by #223's round 3; the plan's ledger names the test that proves each.

**Documentation the plan changes:** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md` (including its flowchart) and `changelog.d/227.md`. No wiki module. No intake question was resolved here.

**Overlap:** `overlap.sh 227` and `overlap.sh --outside 227` printed nothing; #193 and #220 had no footprint and no changed path. No exclusive resource is named, so no lease was taken.

### Footprint

```
files:      scripts/meta.sh, scripts/containers.sh, .devcontainer/codeo-host.sh, .devcontainer/codeo-container.sh, .devcontainer/scripts/devcontainer-start.sh, .sbx/codeo-sandbox.sh, templates/containers/.devcontainer/codeo-host.sh, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.sbx/codeo-sandbox.sh, tests/meta.test.sh, tests/host.test.sh, tests/host-launch.test.sh, tests/devcontainer.test.sh, tests/cmd-mode.test.sh, README.md, .devcontainer/README.md, .sbx/README.md, docs/skills.md, docs/plans/2026-11-28-close-223-qc-leftovers-227.md, changelog.d/227.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-11-28 — Q1-Q3 raised · cost: 2m · fable-5-2 109k in + 511k cached / 8k out
- 2026-11-28 — Q1-Q3 answered; plan drafted in plan-draft.md, awaiting approval · cost: 7m · fable-5-2 129k in + 944k cached / 13k out · sonnet-5-5 167k in + 684k cached / 31k out
- 2026-11-28 — planned: docs/plans/2026-11-28-close-223-qc-leftovers-227.md · cost: 9m · fable-5-2 129k in + 944k cached / 13k out · sonnet-5-5 173k in + 2M cached / 37k out
