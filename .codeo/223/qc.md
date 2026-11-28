# Issue #223 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/223 |
| Branch | `feat/223-record-host-container-runs-show` |
| Updated | 2026-11-28 |

## Where this stands

Round 1, finished: back to `/codeo:plan`. The build passes, the whole `shell` suite passes and five of six criteria are met. One blocking finding (F1) is the plan's: Task 7 had the start script write a "VS Code" placeholder record in cmd mode too, so a container a launcher started, with an old or failed capture, keeps a false record for life. Nothing is open as a question.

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

## Log

- 2026-11-28 — qc round 1: build and suite clear, one blocking finding (F1), routed to /codeo:plan · cost: 4m · opus-5-5 392k in + 2.8M cached / 17k out · sonnet-5-5 30k in + 972k cached / 2k out
