# Issue #223 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/223 |
| Branch | `feat/223-record-host-container-runs-show` |
| Updated | 2026-11-28 |

## Where this stands

Round 3, finished: clear. The build passes, the whole `shell` suite passes, all six criteria are met and no finding is blocking. Round 2's three blocking findings (F10-F12) are fixed. Ten non-blocking findings (F18-F27) are recorded; none is open as a question.

## Questions

None.

## Notes

Reviewer: opus (`models.reviewer`), description `QC review: …`, handed the acceptance criteria only. No `.invariants`, no shared environment, no `wiki` module and no overlay rules (`invariants-extra`, `wiki-rules` both exit 3), so steps 6 (rules) and 9 do not apply.

## Outcome

### Round 1 — 2026-11-28

**Commands run, real output.**
- `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0); `overlap.sh 223` → nothing (exit 0).
- `git diff origin/main...HEAD --stat` → 31 files changed, 2235 insertions(+), 47 deletions(-).
- `scope.sh origin/main HEAD` → `scope: suite shell needed for unclassified paths:` (`.codeo/223/*`, `README.md`, `changelog.d/223.md`, the four `templates/containers/...` files …) then `suite.shell=true` (exit 0). No `deploy=` line: no environment is configured.
- Build: the `shell` suite's build is `true` → exit 0.
- Test: `bash tests/run.sh` (the `shell` suite's whole `test`, run whole) → `all cases passed`, `suite rc=0`, real 1m9s. `bash scripts/containers.sh --check` → every line `containers: ok`, exit 0.
- A real capture round-trip, on this Linux box with `PATH=/usr/bin:/bin`: `codeo-host.sh capture --name codeo-home --image codeo-dev:codeo-home --source host-command` → exit 0, every key present (`host_os=Ubuntu 26.04.1 LTS`, `host_cpus=18`, `engine=unknown: docker not available`, `wifi=unknown: iwgetid not available`, …); `meta.sh` of it, run from a fresh directory with `env -i HOME=/nonexistent`, printed all 13 labelled lines, the capture time `2026-11-28T18:19:05Z` and the snapshot note (exit 0). With no record on a non-container it printed `No host record: this is not a container, …` (exit 0).
- Network scan of `.devcontainer/codeo-host.sh` and `scripts/meta.sh` for `curl|wget|dig |nslookup|ipify|ifconfig.me` → only `probe iwgetid -r` matched (the `dig ` pattern inside "iwgetid"; not a network tool).
- `overlap.sh --outside 223` → `tests/cmd-mode.test.sh` (exit 0). The plan is on its first round, so this is not blocking by rule.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| A container started by the `codeo` host command has the record, and `/codeo:meta` prints each captured fact and the capture time | met | `tests/host-launch.test.sh` `home_creation_writes_the_record_once`, `running_container_without_record_gets_a_late_one`; the real round-trip above. On the engineer's Mac it still has to be checked by hand (stubs only for `scutil`, `sw_vers`, `networksetup`) |
| A container started by the VS Code dev container and an sbx sandbox do the same, or `/codeo:meta` says which facts are unknown there and why | met — for the paths as built; F1 is the case where a launcher-started container wrongly gets the VS Code text | `tests/devcontainer.test.sh` `start_writes_a_dev_container_record_when_none_exists` (`meta.sh` shows `Created by: a VS Code dev container` and the reason); `tests/host-launch.test.sh` `sandbox_creation_writes_the_record` |
| The output states that the record is a snapshot from creation and names the facts most likely to be stale | met | `scripts/meta.sh:73`, quoted in the round-trip: "This is a snapshot taken when the container was created, not a live reading. Most likely stale: LAN IP, Wi-Fi, …"; `tests/meta.test.sh` `snapshot_note_names_lan_ip_and_wifi_as_stale` |
| The public IP address does not appear in the record | met — with a caveat (F2): nothing looks a public address up, but a host whose own interface has a public address records it as `lan_ip` | `tests/host.test.sh` `no_network_lookup_is_ever_run`; the network scan above |
| `/codeo:meta` works in `home` with no issue and no lock | met | `tests/meta.test.sh` `works_in_an_empty_directory_with_no_repo`; the fresh-directory run above; `skills/meta/SKILL.md` has no role guard and no lock step |
| Tests cover the capture and the display, including a fact the host cannot supply | met | `tests/host.test.sh` `a_fact_the_host_cannot_supply_is_unknown_with_a_reason`, `empty_path_gives_unknown_everywhere_and_exits_0`; `tests/meta.test.sh` `unknown_fact_prints_its_reason` |

**Documentation.** The pages the plan named were changed and read against the code: `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md`, `docs/handoff.md`, `docs/container-templates.md`, `changelog.d/223.md`; the Mermaid diagram in `.devcontainer/README.md` matches the call order. They are present tense with no issue numbers in prose. Two statements are untrue, F1 and F8 below.

**Findings.**
- **F1 — blocking — `/codeo:plan`'s.** `.devcontainer/scripts/devcontainer-start.sh` step 3b' (lines 280-304) writes the `source=dev-container` placeholder whenever `~/.codeo-host` is absent, and both launchers run this script in cmd mode (`CODEO_CMD_MODE=1`, `codeo-container.sh:124`). So a container or sandbox whose launcher wrote no record — an install that has not run `codeo update` (its old scripts have no `ensure_record`, and the clone carries the new start script), a failed capture or write, a missing `codeo-host.sh` — gets "Created by: a VS Code dev container" with every fact unknown for a false reason, and `ensure_record`'s `test -s` then never replaces it. Root cause (Phase 1): the plan's Task 7 says "The step runs in cmd mode too (it just finds the record present)", an assumption that holds only when the launcher succeeded; the code does what the plan says and the plan was wrong. The distinguishing signal exists — VS Code never sets `CODEO_CMD_MODE`, both launchers do — so the plan should write the placeholder only when it is unset (and test cmd mode with no record leaves none). It makes "an older container gets one from `codeo home` or `codeo shell`" in the docs and changelog true.
- **F2 — non-blocking — `/codeo:plan`'s.** `fact_lan` in `.devcontainer/codeo-host.sh` records the first address `hostname -I` or `ip route get` gives, or `ipconfig getifaddr` on macOS, unfiltered; a host with a public address on its own interface records it, which the docs admit ("a host with only a public interface records that address"). It is no lookup, and intake excluded the public IP because it "needs an outside service", so this is non-blocking; the plan may filter to private ranges (10/8, 172.16/12, 192.168/16, 100.64/10, link-local, fc00::/7) and write `unknown: …` otherwise, or accept the caveat.
- **F3 — non-blocking — `/codeo:implement`'s.** `scripts/meta.sh:17` always tells a container without a record to run `codeo shell <N>`, `codeo home` or `--rebuild`; for an sbx sandbox none of those writes one (only `codeo issue <N> --sandbox` does) and a sandbox may lack `/.dockerenv`, so it may say "this is not a container". The reviewer could not verify sbx's runtime.
- **F4 — non-blocking.** No test chains a real `codeo-host.sh capture` into `meta.sh`; `meta.test.sh` uses a hand-written fixture (I confirmed by hand that the keys agree).
- **F5 — non-blocking.** `fact_wifi` gives `unknown: networksetup printed nothing` for macOS's "You are not associated…", which is untrue; on Linux without `nmcli` the reason names only `iwgetid`.
- **F6 — non-blocking.** Under WSL2 the recorded "LAN IP" is the WSL VM's NAT address; the docs call it the host's own interface address.
- **F7 — non-blocking.** `fact_memory` truncates on macOS and rounds on Linux.
- **F8 — non-blocking — `/codeo:implement`'s (docs) and `/codeo:plan`'s (`role.sh`).** `.devcontainer/README.md` ~line 245 and the comment at `.devcontainer/scripts/role.sh:29` still say only `doctor` and `setup` are outside the role guard; `meta` is too. `role.sh` is not in the plan's footprint.
- **F9 — non-blocking (first plan round) — `/codeo:plan`'s.** `tests/cmd-mode.test.sh` changed (its docker stub answers the new `test -s` probe) and is outside the footprint; the work needs it. `scripts/containers.sh:13`'s header comment omits `codeo-host.sh` (also outside the footprint, behaviour is right).
- The reviewer's findings 4-8 are F4-F8 above; its findings 1-3 are F1-F3.
- Nothing was filed with `/codeo:issue`.

**Routing.** The one blocking finding, F1, is the plan's, so the change goes back to `/codeo:plan`: Task 7 needs the cmd-mode condition and a test, the footprint needs `tests/cmd-mode.test.sh` (and `.devcontainer/scripts/role.sh` if F8's comment is fixed), and F2 needs the engineer's decision, which the plan round should put to them. The rest ride along when `/codeo:implement` runs the new round.

**Verdict: back to `/codeo:plan`.**


### Round 2 — 2026-11-28

**Commands run, real output.**
- `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0); `overlap.sh 223` → nothing; `overlap.sh --outside 223` → nothing (the round-2 footprint covers the branch, including `tests/cmd-mode.test.sh` and `.devcontainer/scripts/role.sh`).
- `git diff origin/main...HEAD --stat` → 34 files changed, 2774 insertions(+), 50 deletions(-). `scope.sh origin/main HEAD` → `suite.shell=true` (exit 0); no `deploy=` line, no environment.
- Build: the `shell` suite's build is `true` → exit 0 (`build rc=0`).
- Test: `bash tests/run.sh`, run whole → `all cases passed`, `suite rc=0`, real 1m09s. `bash scripts/containers.sh --check` → clean; `cmp` of `.devcontainer/codeo-host.sh` and its template → identical.
- Run by hand at head `b68659e`: a real `codeo-host.sh capture` (`PATH=/usr/bin:/bin`) → exit 0, `lan_ip=172.17.0.3`, `wifi=unknown: neither iwgetid nor nmcli is available`, and `meta.sh` of it printed every labelled line plus the snapshot note (exit 0). A stub host whose only addresses are public (`hostname -I` → `203.0.113.9 2001:db8::1`, `ip route get` → `src 203.0.113.9`) → `lan_ip=unknown: the host's address is public, so it is not recorded`, and neither address appears anywhere in the record (0 matches). `meta.sh` in a sandbox with no record (marker present, no container markers) → `No host record: this sandbox was created without a record. Run codeo issue <N> --sandbox on the host to write one.`

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| A container started by the `codeo` host command has the record, and `/codeo:meta` prints each captured fact and the capture time | met | `tests/host-launch.test.sh` `home_creation_writes_the_record_once`, `running_container_without_record_gets_a_late_one`, `t_rebuilt_container_gets_a_normal_record`; `tests/meta.test.sh` `real_capture_round_trips_through_the_display`; the round-trip above. The real macOS commands are not run here |
| A container started by the VS Code dev container and an sbx sandbox do the same, or `/codeo:meta` says which facts are unknown there and why | met — except F10: a sandbox whose start script is re-run by hand with no record gets the false VS Code record | `tests/devcontainer.test.sh` `start_writes_a_dev_container_record_when_none_exists`, `cmd_mode_without_a_record_writes_none`; `tests/host-launch.test.sh` `sandbox_creation_writes_the_record` |
| The output states that the record is a snapshot from creation and names the facts most likely to be stale | met | `scripts/meta.sh:73`, quoted in the round-trip; `tests/meta.test.sh` `snapshot_note_names_lan_ip_and_wifi_as_stale` |
| The public IP address does not appear in the record | met | `tests/host.test.sh` `public_address_is_not_recorded`, `no_network_lookup_is_ever_run`; the public-only stub run above |
| `/codeo:meta` works in `home` with no issue and no lock | met | `tests/meta.test.sh` `works_in_an_empty_directory_with_no_repo`; `skills/meta/SKILL.md` has no role guard and no lock step |
| Tests cover the capture and the display, including a fact the host cannot supply | met | `tests/host.test.sh` `a_fact_the_host_cannot_supply_is_unknown_with_a_reason`, `empty_path_gives_unknown_everywhere_and_exits_0`; `tests/meta.test.sh` `unknown_fact_prints_its_reason` |

**Documentation.** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md`, `docs/handoff.md`, `docs/container-templates.md` and `changelog.d/223.md` were read against the code: the private-address rule, the cmd-mode record, the late-record commands (container: `codeo home`, `codeo shell`; sandbox: `codeo issue <N> --sandbox`), the unguarded-skills lists and the Mermaid sequence match it. One page is incomplete: `docs/skills.md`'s `meta` section does not list the sandbox marker `~/.codeo-sandbox`, which `meta.sh` reads (F17).

**Round 1's findings, recapped.** F1 (blocking in round 1) — fixed by 916c99e. F2 — fixed by 43e3c0e (a public address is never recorded). F3 — fixed by 3aecd5c. F4 — fixed by 982d30f. F5 — fixed by cf1f86b. F6 and F8 — fixed by 85bef51. F7 — left alone on purpose (the memory rounding differs, harmless). F9 — the footprint now covers every changed path; `scripts/containers.sh:13`'s header comment is untouched.

**New findings** (the Opus reviewer's, each checked against the code by me).
- **F10 — blocking — `/codeo:plan`'s.** `.devcontainer/scripts/devcontainer-start.sh:285` writes the `source=dev-container` record whenever `CODEO_CMD_MODE` is unset and there is no record. A container a launcher started inherits `CODEO_CMD_MODE` from `docker run -e`, but a sandbox gets it only on the one `sbx exec` in `run_start` (`.sbx/codeo-sandbox.sh:265`). The project's own init overlay tells the engineer to re-run `bash .devcontainer/scripts/devcontainer-start.sh` inside the issue environment (`.codeo/overlays/init.md:41`), so in a sandbox with no record — every sandbox that predates this change, or one whose write failed — that re-run writes a permanent false "VS Code" record, `ensure_record`'s `test -s` never replaces it, and `/codeo:meta` says "Created by: a VS Code dev container" for a sandbox; `meta.sh` and both READMEs name `codeo issue <N> --sandbox` as the fix and it cannot be. Root cause (Phase 1): round 2's plan gated the placeholder on `CODEO_CMD_MODE` alone, an assumption true for the launcher's own start and false for a re-run; the code does what the plan says and the plan was wrong. Signals that separate a real VS Code start already exist: `REMOTE_CONTAINERS=true` (what `session-title.sh` reads) and the absent sandbox marker (`mark` at `devcontainer-start.sh:196`).
- **F11 — blocking — `/codeo:plan`'s.** On Linux `fact_lan` collects every `hostname -I` address and then the `ip route get` source, and the first private one wins, so a Docker host's `docker0` address (172.17.0.1) is recorded as the host's LAN IP when it is listed first or when the real address is public — the reviewer ran stubs `hostname -I` → `203.0.113.5 172.17.0.1`, `src 203.0.113.5` and got `lan_ip=172.17.0.1`, where the rule says `unknown: the host's address is public, so it is not recorded`. An offline Linux laptop with only `docker0` records it too. The README sentence "the first private address of the host's own network interface" is then untrue. Cause: round 2's plan fixed the candidate order as `hostname -I` first.
- **F12 — blocking — `/codeo:plan`'s.** `fact_wifi` assumes the Wi-Fi device is `en0` and records any other `networksetup -getairportnetwork en0` output as the network name (`*) val=${val#Current Wi-Fi Network: }`): on a Mac whose `en0` is Ethernet (Mac mini, Mac Studio) the answer `en0 is not a Wi-Fi interface.` becomes the "Wi-Fi name", a false fact; and the reviewer, with medium confidence, expects macOS 14.4 and later to answer "You are not associated" even while connected, which would make `unknown: not connected to Wi-Fi` false (round 2's own wording; I could not check it here).
- **F13 — non-blocking.** `codeo home` or `codeo shell` on a container VS Code created that has no record yet writes `source=host-command`, so `/codeo:meta` says "Created by: the codeo host command" beside the "captured after creation" line; once a VS Code placeholder exists no later `codeo home` upgrades it.
- **F14 — non-blocking.** A late sandbox record has `image=sbx claude image`, a stand-in presented as a fact (`.sbx/codeo-sandbox.sh:211`); `unknown: the pin is not read for an existing sandbox` would be true.
- **F15 — non-blocking.** `scripts/meta.sh:21-22` says a container "was created before codeo recorded its host", wrong when `codeo-host.sh` was absent or the capture failed, and the `codeo shell <N>` advice does not apply to a VS Code container whose placeholder write failed.
- **F16 — non-blocking.** Smaller probe gaps: `engine` is a bare version on a Linux engine (`Platform.Name` is empty there); `nmcli -t` escapes `:` in SSIDs; a Mac on a USB or Thunderbolt Ethernet port (`en5` and up) gets `lan_ip=unknown: ipconfig printed nothing`.
- **F17 — non-blocking — `/codeo:implement`'s.** `docs/skills.md`'s `meta` "Reads and writes" omits the sandbox marker.
- Deferred minors from the round-2 implement dossier stand (non-blocking): `::ffff:`-mapped and leading-zero octets, the `iwgetid`-and-`nmcli`-both-silent reason, test-pin and stub-breadth gaps.
- Nothing was filed with `/codeo:issue`.

**Routing.** F10, F11 and F12 are blocking, and each is the plan's: round 2's plan fixed the gate, the candidate order and the interface probe, and the code does what it said. The plan round should (a) write the VS Code placeholder only on a real VS Code start (`REMOTE_CONTAINERS` set, or no sandbox marker, in addition to `CODEO_CMD_MODE` unset), with a test that re-runs the start script in a sandbox; (b) put the `ip route get` source first, treat a public routed address as the answer rather than falling through, and skip the Docker bridge (`docker0`, `br-*`, 172.17.0.0/16) addresses; (c) find the Wi-Fi device with `networksetup -listallhardwareports`, treat `is not a Wi-Fi interface` as a miss, and word the "not associated" reason without asserting the host is offline unless the engineer can confirm macOS's behaviour. F13-F17 can ride the same round; two of them (F15, F17) have no plan question behind them.

**Verdict: back to `/codeo:plan`.**


### Round 3 — 2026-11-28

**Commands run, real output.**
- `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0); `overlap.sh 223` → nothing; `overlap.sh --outside 223` → nothing (exit 0): the footprint covers every changed path.
- `git diff origin/main...HEAD --stat` → 35 files changed, 3700 insertions(+), 51 deletions(-). `scope.sh origin/main HEAD` → `suite.shell=true` (exit 0); no `deploy=` line, no environment.
- Build: the `shell` suite's build is `true` → exit 0 (`build rc=0`).
- Test: `bash tests/run.sh`, run whole → `all cases passed`, `suite rc=0`, real 1m09s, at head `d511885`.
- By hand at head: a real `codeo-host.sh capture` (`PATH=/usr/bin:/bin`) → exit 0, every key present, `lan_ip=unknown: hostname printed nothing usable`, `wifi=unknown: neither iwgetid nor nmcli is available`, and `meta.sh` of it from a fresh directory with `env -i HOME=/nonexistent` printed the heading, every labelled line, the capture time and the snapshot note (exit 0). A stub host with `hostname -I` → `203.0.113.5 172.17.0.1` and `ip route get` → `src 203.0.113.5` → `lan_ip=unknown: the host's address is public, so it is not recorded`, and neither address appears anywhere in the record (0 matches). `env -i PATH= /bin/bash codeo-host.sh capture …` → exit 0, 0 bytes on stderr, no empty value. `cmp` of `.devcontainer/codeo-host.sh` and its template → identical.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| A container started by the `codeo` host command has the record, and `/codeo:meta` prints each captured fact and the capture time | met | `tests/host-launch.test.sh` `home_creation_writes_the_record_once`, `running_container_without_record_gets_a_late_one`, `placeholder_is_replaced_by_a_late_record`; `tests/meta.test.sh` `real_capture_round_trips_through_the_display`; the round-trip above. The real macOS commands are not run here |
| A container started by the VS Code dev container and an sbx sandbox do the same, or `/codeo:meta` says which facts are unknown there and why | met | `tests/devcontainer.test.sh` `start_writes_a_dev_container_record_when_none_exists`, `cmd_mode_without_a_record_writes_none`, `sandbox_rerun_without_cmd_mode_writes_no_placeholder`; `tests/host-launch.test.sh` `sandbox_creation_writes_the_record`, `sandbox_placeholder_is_replaced` |
| The output states that the record is a snapshot from creation and names the facts most likely to be stale | met | `scripts/meta.sh`'s last paragraph, quoted in the round-trip; `tests/meta.test.sh` `snapshot_note_names_lan_ip_and_wifi_as_stale`. For a record written after the environment existed the same footer is untrue (F18, non-blocking) |
| The public IP address does not appear in the record | met | `tests/host.test.sh` `public_address_is_not_recorded`, `route_source_is_decisive_when_public`, `no_network_lookup_is_ever_run`; the public-route-plus-bridge stub run above |
| `/codeo:meta` works in `home` with no issue and no lock | met | `tests/meta.test.sh` `works_in_an_empty_directory_with_no_repo`; the fresh-directory run above; `skills/meta/SKILL.md` has no role guard and no lock step |
| Tests cover the capture and the display, including a fact the host cannot supply | met | `tests/host.test.sh` `a_fact_the_host_cannot_supply_is_unknown_with_a_reason`, `empty_path_gives_unknown_everywhere_and_exits_0`; `tests/meta.test.sh` `unknown_fact_prints_its_reason` |

**Documentation.** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md`, `docs/handoff.md`, `docs/container-templates.md` and `changelog.d/223.md` were read against the code (placeholder rule, replacement rule, default-route LAN address and its per-probe bridge skips, Wi-Fi and engine texts, `Recorded by:`/`Created by:`, the three no-record lines, the sandbox marker in `docs/skills.md`); the Opus reviewer found no sentence the code contradicts. Two gaps: the hand-install sections of `.devcontainer/README.md` and `.sbx/README.md` give curl lines for `codeo-container.sh` and `codeo-track.sh` but not `codeo-host.sh`, and `scripts/containers.sh:13`'s header comment omits it (F26).

**Round 2's findings, recapped.** F10 (blocking in round 2) — fixed by bf69148 and aab9951. F11 (blocking in round 2) — fixed by 4162b90 and f4a93ac. F12 (blocking in round 2) — fixed by 9f2935c and 28f7577. F13 and F15 — fixed by b8ae1b8. F14 — fixed by aab9951. F16 — fixed by 4162b90 and 9f2935c. F17 — fixed by a821f60.

**New findings** (the Opus reviewer's; I checked F18, F20, F23 and F25 against the code, and the others stand on its stub probes). None is blocking: each is a wording or a rare-environment gap, none puts a wrong value in a common record, and the engineer can still send any of them back.
- **F18 — non-blocking — `/codeo:plan`'s.** For a record with `after_creation=yes`, `scripts/meta.sh` still prints the heading `Host that created this container` and ends with `This is a snapshot taken when the container was created` (lines 61 and 76, unconditional), while the line above says the record was written after the container existed. A neutral heading and a footer that says "taken when it was recorded, after the container was created" would be true; the plan's Task 5 changed only the label.
- **F19 — non-blocking.** Under WSL2 the recorded LAN IP and memory are the WSL VM's, shown without a qualifier; only `host_os` carries `(WSL2, <distro>)` and the READMEs state the caveat.
- **F20 — non-blocking.** On a Linux host with `nmcli` but no `iwgetid`, when `nmcli` lists networks but none is active (`no:Neighbour`), `wifi` reads `unknown: nmcli printed nothing`; `nmcli reported no active Wi-Fi network` would be true (`.devcontainer/codeo-host.sh:326-330`, the test uses an empty stub).
- **F21 — non-blocking.** `probe` (`.devcontainer/codeo-host.sh:45`) ignores a command's exit status, so a failing command's stdout can become the fact (`scutil` printing `ComputerName: not set` with exit 1; a docker error on stdout with exit 1).
- **F22 — non-blocking.** The sandbox engine can read `sbx sbx version v0.54.1`: the launcher prefixes `sbx ` to the first line of `sbx version`, and `tests/host-launch.test.sh:292` pins `sbx sbx 0.9.1`. The reviewer cites a repository document for the real output; I could not confirm that line.
- **F23 — non-blocking.** A late container record's `image=` is assumed to be `codeo-dev:<name>`, not read with `docker inspect`.
- **F24 — non-blocking.** Without `ip`, the `hostname -I` fallback skips only 172.17.*, so a user-defined Docker bridge (172.18.x) can be recorded as the LAN IP; the READMEs say so.
- **F25 — non-blocking.** The comment at `.devcontainer/codeo-host.sh:25-26` says an empty PATH still gives a full record; `captured` becomes `unknown: date not available`.
- **F26 — non-blocking.** The documentation gaps named above.
- **F27 — non-blocking.** `is_wsl` matches any case of "microsoft" and so labels WSL1 as WSL2.
- Deferred minors from the round-3 implement dossier stand (non-blocking). Nothing was filed with `/codeo:issue`.

**Routing.** No finding is blocking. All six acceptance criteria are met on this pass's evidence, the build and the whole suite pass, the footprint covers the branch, and every blocking finding of rounds 1 and 2 is fixed. Because F18 and F20 are visible untruths in the output and cost a few lines each, `/codeo:implement` could take F18-F22 and F26 in a short round before the pull request; that is the engineer's call, and sending the change back for non-blocking polish is not this skill's. The real-Mac check of the first criterion (`codeo update`, `codeo home --rebuild`, `/codeo:meta`) stays with the engineer: the macOS commands were exercised only through stubs.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-11-28 — qc round 1: build and suite clear, one blocking finding (F1), routed to /codeo:plan · cost: 4m · opus-5-5 392k in + 2.8M cached / 17k out · sonnet-5-5 30k in + 972k cached / 2k out
- 2026-11-28 — qc round 2: build and suite clear, three blocking findings (F10-F12), routed to /codeo:plan · cost: 6m · opus-5-5 539k in + 3.2M cached / 25k out · sonnet-5-5 27k in + 1.4M cached / 1k out
- 2026-11-28 — qc round 3: build and suite clear, no blocking finding, forward to /codeo:close · cost: 9m · opus-5-5 757k in + 4.9M cached / 38k out · sonnet-5-5 27k in + 2M cached / 999 out
