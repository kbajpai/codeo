# Issue #223 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/223 |
| Branch | `feat/223-record-host-container-runs-show` |
| Updated | 2026-11-28 |

## Where this stands

Round 3, finished. The footprint check prints nothing and the `skill:meta` lease is held. The round-3 plan is written at `docs/plans/2026-11-28-record-host-meta-223-round-3.md`, unstaged. Next: `/codeo:implement`.

## Questions

### Q1 — What should a container started by VS Code record about its host?

**Why it matters:** the `codeo` command and the sbx script both run on the host before the container exists, so they can read the host's facts and write them in. VS Code's route runs nothing of ours on the host: `devcontainer.json` has no host step, and `tests/devcontainer.test.sh` forbids `localEnv` in it today. The second acceptance criterion allows either a full record or a statement of which facts are unknown and why. The answer decides whether `devcontainer.json` and that test change.

**Options:**
- *Record what the container can see and say the rest is unknown* (recommended): the start script writes the record when none exists, with the container's own facts (name, architecture, the CPUs and memory it was given, capture time) and each host fact marked unknown with the reason "VS Code started this container, and nothing of codeo's ran on the host". `devcontainer.json` and its test stay as they are.
- *Add an `initializeCommand` that captures on the host:* VS Code runs it on the host before it builds. It needs bash there, so it fails on a Windows host without WSL, and with "Clone Repository in Container Volume" (the route the README teaches) there is no host checkout for it to run from. I would need a trial on your machine before planning it.
- *Pass a few values through `localEnv`:* only the host user and whatever else the host happens to export, which is rarely the machine name and never the OS version or network. It also means lifting the test's `localEnv` ban.

**Answer:**
Accepted the recommendation: the start script records what the container can see and marks each host fact unknown with the reason; `devcontainer.json` and its test stay as they are (engineer, in the conversation, 2026-11-28: "Go with your picks").

### Q2 — Will you run the short trial in Notes on your Mac now, or should the plan carry it as its first task?

**Why it matters:** this container cannot see your host, so I cannot check which commands give each fact there. The one I expect to fail is the Wi-Fi name: macOS 14.4 and later hide it from command-line tools unless the terminal has Location Services permission, so on your Mac it may always read "unknown". With the output in hand I write one firm capture routine per fact. Without it the plan's first task is the same trial, marked `Runs on: the engineer's host`, and the capture task carries a fallback for each outcome.

**Options:**
- *Run it now* (recommended): seven single commands, listed under Notes → Host trial. Paste the output under each. They only read; none changes anything.
- *Carry it as the first task:* `/codeo:implement` stops there for you to run it.
- *Skip it:* the capture tries the commands in Notes in order and records "unknown" with the reason when all fail. You find out what your Mac shows when `/codeo:qc` checks the first criterion.

If you run it, say which shell you typed in (zsh, bash, or other), so the plan's host tasks are written for it.

**Answer:**
Went with my pick, but its recommended option needs output only the engineer can produce and none was supplied, so I took the *skip* option (my interpretation): no trial. The capture tries the commands in Notes in order and records unknown with the reason when all fail, and `/codeo:qc` checks the first criterion on the engineer's Mac (engineer, in the conversation, 2026-11-28: "Go with your picks").

### Q3 — What should happen in a container that has no record because it was created before this change?

**Why it matters:** every container that exists today (`codeo-home` and this one included) has no record. It decides what `/codeo:meta` prints there and whether the launchers write to a container they did not just create.

**Options:**
- *Capture on the next launcher run, and say so* (recommended): when `codeo home`, `codeo issue` or `codeo shell` finds a running container with no record, it writes one then. The record carries its real capture time and a line saying it was captured after creation, and `/codeo:meta` prints both. A record that exists is never rewritten.
- *Creation only:* `/codeo:meta` prints "no record: this container was created before codeo recorded its host" and names `--rebuild` as the way to get one. The launchers stay simpler, and the record always means "at creation".

**Answer:**
Accepted the recommendation: the launchers write a record into a running container that has none, marked as captured after creation; an existing record is never rewritten (engineer, in the conversation, 2026-11-28: "Go with your picks").

### Q4 — May the capture be a fourth host script, `codeo-host.sh`, installed beside the other three?

**Why it matters:** the host scripts are separate files in `~/codeo` (`codeo`, `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-track.sh`), each downloaded by `codeo` and replaced by `codeo update`. Both launchers need the same capture code. The answer decides whether `codeo`'s download and update lists, the templates for other projects and their tests gain a file.

**Options:**
- *A shared `codeo-host.sh`* (recommended): one copy of the capture, called by both launchers the way they call `codeo-track.sh`. When it is missing the launcher prints one note and creates the container without a host record, as it does for a missing tracker. Existing installs get it on their next `codeo update`.
- *The same function written into both launchers:* no new file to install, as `git_is_usable` is duplicated today. Roughly 80 lines exist twice, one copy under bash 3.2 rules and one under 4.3, and a test has to hold them equal.

**Answer:**
Accepted the recommendation: a shared `codeo-host.sh` beside the other host scripts (engineer, in the conversation, 2026-11-28: "Go with your picks").

### Q5 — Should the record leave out the host's own address when it is a public one?

**Why it matters:** `/codeo:qc` round 1 found (F2) that `lan_ip` is whatever address the host's own network interface has. On a laptop behind a router that is a private address such as `192.168.1.20`. On a cloud VM, or a network that hands out public addresses, it is the machine's public address, and the fourth acceptance criterion says "the public IP address does not appear in the record". Nothing looks an address up either way. The answer decides whether the capture gains a filter and a test, or the criterion keeps its caveat in the docs.

**Options:**
- *Record only a private address* (recommended): keep the address when it is in a private range (10.x, 172.16-31.x, 192.168.x, 100.64-127.x carrier-grade NAT, 169.254.x link-local, IPv6 `fc00::/7` and `fe80::/10`); otherwise write `lan_ip=unknown: the host's address is public, so it is not recorded`. The criterion then holds on every host.
- *Keep it as built:* the address is recorded whatever it is, and the docs keep the sentence saying a host with only a public interface records that address. Nothing changes in the capture.

**Answer:**
Accepted the recommendation: record only a private address, otherwise `unknown: the host's address is public, so it is not recorded` (engineer, in the conversation, 2026-11-28: "go with your picks").

## Notes

**Calls I made, to correct at the draft if wrong** (none needs an answer now):

- The record is a small text file in the container's own filesystem, outside the clone and outside the `/workspaces` volume. It is therefore never committed or pushed, it is written fresh by `--rebuild`, and a volume moved to another machine does not carry the old machine's facts with it.
- A fact the host cannot supply is stored as unknown with a one-line reason, and `/codeo:meta` prints that reason. A failed or slow capture never fails or blocks a creation.
- `/codeo:meta` is unguarded, as `/codeo:doctor` is: it runs in `home`, in an issue container and on a host checkout, with no lock. On a host checkout it says there is no container and so no record.
- The facts are the ones you chose at intake: machine name, host user, OS and version, architecture, CPU and memory, container engine and version, LAN IP address, Wi-Fi name, and the container's name, image, capture time and the version of the `codeo` command that created it. The public IP address is never read.
- On WSL2 the record describes what the WSL shell sees (the distro and the Windows machine's name).
- One pull request. The change moves `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md`, `docs/handoff.md`, `docs/container-templates.md` and the templates, and adds `changelog.d/223.md`.
- `/codeo:meta` carries no role guard, no overlay and no inventory rule, so `role.sh`, `lib/extension-points.tsv` and `docs/skills-inventory.md` stay as they are; `tests/role-guard.test.sh` lists it with the unguarded skills.

**Host trial (Q2).** Run each on the Mac, in the terminal you start `codeo` from, and paste what it prints:

1. `sw_vers`
2. `scutil --get ComputerName`
3. `sysctl -n machdep.cpu.brand_string hw.ncpu hw.memsize`
4. `ipconfig getifaddr en0`
5. `networksetup -getairportnetwork en0`
6. `ipconfig getsummary en0` (only the `SSID` line is needed; it may say `<redacted>`)
7. `docker version --format {{.Server.Platform.Name}}/{{.Server.Version}}`


## Outcome

Plan: `docs/plans/2026-11-28-record-host-meta-223.md` (9 tasks), left unstaged for the engineer to commit. Shape: an executable plan under `docs/plans/`; no reference doc, since no architectural choice outlives the work.

**Decisions.** A shared host script `codeo-host.sh` captures the facts and both launchers pipe the record into `$HOME/.codeo-host` in the environment (Q4). A VS Code container records what it can see and marks each host fact `unknown: <reason>`; `devcontainer.json` is unchanged (Q1). A running container with no record gets a late one, marked captured after creation (Q3). `/codeo:meta` is unguarded like `/codeo:doctor`; no role guard, overlay or inventory rule. The public IP is never read. No codeo version or container-side architecture, CPU or memory is recorded (calls of mine).
**Options rejected.** An `initializeCommand` or `localEnv` for VS Code (needs bash on the host, no host checkout in a volume clone, and the test forbids `localEnv`); the capture duplicated into both launchers; creation-only records.
**Q2 resolved as skip:** no host trial was run, so every task is proved with stubbed commands and `/codeo:qc` checks criterion 1 on the engineer's Mac. The Wi-Fi name may read unknown there.
**Documentation the plan changes:** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md`, `docs/handoff.md`, `docs/container-templates.md`, `changelog.d/223.md`. No wiki module.
**Intake question resolved:** whether each launch path can supply every fact: containers and sandboxes can, VS Code cannot and says why.
**Lock taken:** `skill:meta`.



### Round 2

2026-11-28
(send-back from qc.md round 1)

Plan: `docs/plans/2026-11-28-record-host-meta-223-round-2.md` (7 tasks), unstaged for the engineer to commit; round 1's plan stands as its spec. Shape: an executable plan under `docs/plans/`; no reference doc.

**Decisions.** F1 (blocking, the plan's): `devcontainer-start.sh` writes the VS Code placeholder only when `CODEO_CMD_MODE` is unset, since both launchers set it and VS Code never does, so a launcher-started container with no record gets the real one, late, from the next `codeo home`/`shell` or `codeo issue --sandbox`. F2 (Q5, recommendation accepted): `lan_ip` keeps only a private address (10/8, 172.16/12, 192.168/16, 100.64/10, 169.254/16, IPv6 fc00::/7 and fe80::/10), `unknown: the host's address is public, so it is not recorded` otherwise. F3 `meta.sh` tells a sandbox with no record to run `codeo issue <N> --sandbox`; F4 a test chains a real capture into the display; F5 two Wi-Fi reasons made true; F6 the WSL2 address caveat documented; F8 the unguarded-skills lists name `meta`; F9 the footprint gains `tests/cmd-mode.test.sh` and `.devcontainer/scripts/role.sh`.
**Options rejected.** Keeping the public-address caveat in the docs (Q5); detecting VS Code some other way than `CODEO_CMD_MODE`; fixing `scripts/containers.sh`'s header comment (no behaviour; left out of the footprint) and the macOS/Linux memory rounding (F7, harmless).
**Documentation the plan changes:** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `changelog.d/223.md`. No wiki module.
**Intake question resolved:** none new.
**Lock held:** `skill:meta` (still this issue's).


### Round 3

2026-11-28
(send-back from qc.md round 2)

Plan: `docs/plans/2026-11-28-record-host-meta-223-round-3.md` (7 tasks), unstaged for the engineer to commit; rounds 1 and 2's plans stand as its spec. Shape: an executable plan under `docs/plans/`; no reference doc. No question was raised: each finding has one truthful fix that needs no decision from the engineer.

**Decisions.** The rule of the round: record a value only on positive evidence, otherwise `unknown:` with a reason that asserts nothing unobserved. F10 (blocking, the plan's): the VS Code placeholder also requires the sandbox marker to be absent, and a launcher's `ensure_record` treats a `source=dev-container` record as absent and replaces it with a late record of real facts (a record a launcher wrote is still never rewritten); a late sandbox record's image is `unknown: the image pin is not read for an existing sandbox` (F14). F11 (blocking): `lan_ip` is the private address of the default route's interface (Linux: the `ip route get` source, decisive; fallbacks skip docker, br-, virbr and veth interfaces and 172.17.*; macOS: `route -n get default`'s interface, else en0/en1; a leading-zero octet is not an address). F12 (blocking): the Wi-Fi device is found with `networksetup -listallhardwareports`, a name is accepted only from a `Current Wi-Fi Network: ` line, every other answer is one `unknown:` that does not claim the Mac is offline; the `nmcli` colon escape is undone; a Docker engine with no platform name reads `Docker Engine <version>` (F16). F13/F15: a late record is shown as `Recorded by:` and the container no-record line stops claiming why a record is missing. F17: `docs/skills.md` names the sandbox marker.
**Options rejected.** Gating the placeholder on `REMOTE_CONTAINERS` instead of the marker (a VS Code container started another way would not carry it); keeping the first private `hostname -I` entry with an exclusion list only (a public route source would still fall through to a bridge); a `Wi-Fi`-name allowlist of known `networksetup` phrases (the "Current Wi-Fi Network:" prefix is the only positive evidence).
**Documentation the plan changes:** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md`, `changelog.d/223.md`. No wiki module.
**Intake question resolved:** none new.
**Lock held:** `skill:meta` (still this issue's).

### Footprint

```
files:      .devcontainer/codeo, .devcontainer/codeo-container.sh, .devcontainer/codeo-host.sh, .devcontainer/scripts/devcontainer-start.sh, .devcontainer/scripts/role.sh, .devcontainer/README.md, .sbx/codeo-sandbox.sh, .sbx/README.md, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo-host.sh, templates/containers/.sbx/codeo-sandbox.sh, scripts/meta.sh, skills/meta/**, tests/host.test.sh, tests/meta.test.sh, tests/meta-skill.test.sh, tests/host-launch.test.sh, tests/codeo-command.test.sh, tests/devcontainer.test.sh, tests/role-guard.test.sh, tests/cmd-mode.test.sh, docs/skills.md, docs/handoff.md, docs/container-templates.md, docs/plans/2026-11-28-record-host-meta-223.md, docs/plans/2026-11-28-record-host-meta-223-round-2.md, docs/plans/2026-11-28-record-host-meta-223-round-3.md, README.md, changelog.d/223.md
wiki:       none
exclusive:  skill:meta
sequenced:  none
```

## Log

- 2026-11-28 — Q1-Q4 raised · cost: 3m · fable-5-2 111k in + 1M cached / 14k out · sonnet-5-5 118k in + 1M cached / 13k out
- 2026-11-28 — planned: docs/plans/2026-11-28-record-host-meta-223.md · cost: 8m · fable-5-2 113k in + 1.4M cached / 15k out · sonnet-5-5 249k in + 1.8M cached / 34k out
- 2026-11-28 — round 2 (send-back from qc.md round 1): Q5 raised · cost: 0m · fable-5-2 341k in + 25k cached / 800 out
- 2026-11-28 — planned (round 2): docs/plans/2026-11-28-record-host-meta-223-round-2.md · cost: 9m · fable-5-2 349k in + 762k cached / 3k out · sonnet-5-5 30k in + 1.5M cached / 11k out
- 2026-11-28 — round 3 (send-back from qc.md round 2): no question raised, draft written for review · cost: 1m · fable-5-2 478k in + 28k cached / 3k out
- 2026-11-28 — planned (round 3): docs/plans/2026-11-28-record-host-meta-223-round-3.md · cost: 8m · fable-5-2 495k in + 1.1M cached / 13k out · sonnet-5-5 29k in + 486k cached / 790 out
