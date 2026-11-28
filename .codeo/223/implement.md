# Issue #223 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/223 |
| Branch | `feat/223-record-host-container-runs-show` |
| Updated | 2026-11-28 |

## Where this stands

Round 1, finished. All nine tasks are built and reviewed, the build passes and the whole `shell` suite passes. Nothing is open. Next: `/codeo:qc`.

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

## Log

- 2026-11-28 — implemented: nine tasks, two review fix rounds plus one final-review wave · cost: 56m · sonnet-5-5 1.1M in + 28.3M cached / 192k out
