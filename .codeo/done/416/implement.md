# Issue #416 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/416 |
| Branch | `feat/416-improve-codeo-meta-pool-role` |
| Updated | 2026-12-15 |

## Where this stands

Round 2 is complete: `/codeo:qc` round 1 sent back F1 and F2, both fixed and re-reviewed, and the build passes. Nothing is open. Next step is `/codeo:qc`.

## Questions

None.

## Notes

- The overlap check with #402 raised nothing new (Q4-Q5 of plan.md already answered *proceed and coordinate*).
- Plan gap (implement-08): `README.md` row for `/codeo:meta` still says "it reads one file and writes nothing". The plan does not name that page, so it was left alone. It should read that `/codeo:meta` also shows the host's own facts on a host checkout. File it with `/codeo:issue`, or amend the plan footprint in a send-back.
- Deferred minors (not blocking): the half-given `--source host --name n` case is unpinned; `fact_pool` trims whitespace where `machine_role` does not; no test for an unreadable or directory `serve.conf` or a duplicate `role=`; `render_live` prints `0 GiB` for tiny memory limits; `row_marks` is a global flag; `.devcontainer/README.md` capture diagram does not show the live table.

## Outcome

### Round 1

2026-12-15

**Built** (11 tasks, subagent-driven on `sonnet`, one implementer and one reviewer per task, then a whole-branch review and one fix wave):

- `.devcontainer/codeo-host.sh` (and its template copy, byte-identical, re-stamped): `--source host` with optional `--name`/`--image`; `pool_role` and `pool_name` facts; `wifi=none` on a wired Linux host. `.devcontainer/scripts/devcontainer-start.sh` placeholder record lists the new keys. `templates/containers.manifest` re-stamped.
- `scripts/meta.sh`: `-h`/`--help`; Pool role and Pool host rows; record age on `Captured`; ⚠️ only on real values; "sandbox" wording for sandbox records; live `This container, now`/`This sandbox, now` table (memory and CPU limit, checkout, codeo version, image freshness); host-checkout output (`This host, now`, `This checkout, now`) instead of a dead-end line; mktemp failures silenced and the temp file removed on exit.
- `skills/meta/SKILL.md`: `model: haiku`, the closing block written out, no read of `docs/handoff.md`.
- Tests: `tests/host.test.sh`, `devcontainer.test.sh`, `meta.test.sh`, `meta-skill.test.sh`, `script-help.test.sh`, `closing-block.test.sh`.
- `changelog.d/416.md`.

**Documentation pages changed:** `docs/skills.md` (meta section, with a Mermaid flowchart, and the `CODEO_*` seams), `docs/setting-up.md`, `.devcontainer/README.md`, `.sbx/README.md`.

**Build:** the one suite, `shell`, has `build` = `true`; it exited 0. (Beyond the build, the whole-branch gate also ran clean: `tools/shellcheck.sh` silent, `scripts/containers.sh --check` exit 0, `bash tests/run.sh` all passed. QC grades these again.)

**Deviations from the plan:**

- Tasks 1-3 each copied `codeo-host.sh` over the template in a second commit, because `tests/host.test.sh` pins script == template; Task 4 did only the stamp (ruling R2).
- Task 4 reworded two comments containing the literal `~/codeo` to satisfy the leakscan in `tests/containers.test.sh` (R4).
- After `--`, a record path beginning with `-` is a usage error (R3). Tests fix `CODEO_NOW` to captured + 3 days so the `Captured` age is deterministic (R1).
- Small extras folded in: the `meta.sh` header comment rewrite, `10#` in `age_text`, a dead check removed from `tests/host.test.sh`.
- Task 10's review found the env seams `CODEO_CGROUP`, `CODEO_NOW`, `CODEO_SYS_NET` undocumented (caught by `env-docs.test.sh`); documented in `docs/skills.md` in a fix round, not re-reviewed separately (R6).
- `README.md:72` left stale, as a plan gap (R5, see Notes).
- One full-suite run failed once in `doctor.test.sh` while a reviewer ran in parallel; the file passed on re-run and the later full run was clean (R7).

### Round 2

2026-12-15

(send-back from qc.md round 1)

Sync: `sync-main: the branch already contains origin/main`; `overlap.sh 416` printed nothing.

Each finding was checked against the code and held.

- **F1 (WSL `wifi=none`)** — fixed in `cdfe087`. `fact_wifi` in `.devcontainer/codeo-host.sh` applies the wired-only shortcut only when `WSL_DISTRO_NAME` is unset or empty; on WSL it falls through to the `iwgetid`/`nmcli` probing and its honest `unknown: …` text. The template copy is byte-identical, `codeo-template` is revision 4, `templates/containers.manifest` matches, and `scripts/containers.sh --check` exits 0. New test `t_wired_wsl_host_does_not_record_wifi_none` in `tests/host.test.sh`, seen failing before the fix.
- **F2 (stale paragraph)** — fixed in `ec09b38`. The first bullet of "Reads and writes" in `docs/skills.md` no longer lists the neither-marker case as a `No host record` hint, says the live table follows the snapshot and the container and sandbox hints, and describes the no-record, no-marker case as the host checkout. No other page carried the stale text.
- **F3 (`README.md:72`)** — not done. The page is outside the plan's footprint; implement-08 forbids writing a page the plan does not name. It stays a plan gap for `/codeo:plan` or a follow-up issue.
- **F5-F10** — non-blocking, left as recorded in `qc.md`. The re-reviewer noted that the host-checkout sentence in `docs/skills.md:401` omits the leading `No host record: … host checkout` line (Minor, optional).

**Documentation pages changed:** `docs/skills.md`.

**Build:** the one suite, `shell`, has `build` = `true`; it exited 0. Proof from the fix: `tests/host.test.sh`, `meta-skill`, `devcontainer`, `containers`, `links` and `readme` each `all cases passed`, `tools/shellcheck.sh` silent. A scoped re-review of both commits returned Approved.

**Deviations from the plan:** the fix is not a plan task; it answers QC's send-back. `/codeo:qc` grades the full suite again.

### Round 3

2026-12-15

(after plan.md round 2)

Sync: `sync-main: the branch already contains origin/main`; `overlap.sh 416` printed nothing (Q4-Q6 of plan.md already answered *proceed and coordinate*).

**Built** (3 test-first tasks and the gate, subagent-driven on `sonnet`, one implementer and one reviewer per task, then a whole-branch review):

- Task 1, `4875303`: `templates/containers/.devcontainer/codeo-host.sh` reads `serve.conf` under `${HOME:-}/@CODENAME@` (the comment above `fact_pool` too); `.devcontainer/codeo-host.sh` is its rendering for `codeo`; stamp 4 to 5 and `templates/containers.manifest`. `tests/host.test.sh` compares the script with the template rendered for `codeo` and pins `pool_role=controller` from `$HOME/codeo` with only `HOME` set; `tests/containers.test.sh` pins `/shop}` and no `/codeo}` in a `shop` project's rendering.
- Task 2, `6cdbfb1`: `scripts/meta.sh` on a host checkout reads `.codename` through `config.sh` (accepted only as `^[a-z][a-z0-9-]*$`) and runs the capture with `CODEO_SERVE_HOME=$HOME/<codename>` unless `CODEO_SERVE_HOME` or `CODEO_HOME` is set; a distinct line when `mktemp` fails; the host-checkout line says an unmarked sandbox looks the same and names `codeo issue <N> --sandbox`; `--help` corrected (mark only on a real value, an unreadable record prints one line and no live table). Six new cases in `tests/meta.test.sh`.
- Task 3, `34355aa` and `26e857a`: the `/codeo:meta` row of `README.md`, the first "Reads and writes" bullet of `docs/skills.md`, the WSL exception for `wifi=none` in `docs/setting-up.md` and `.devcontainer/README.md`, `changelog.d/416.md`, pins in `tests/meta-skill.test.sh`. Review found the first WSL wording too strong (on WSL the value is never `none`, but it can be a network name); fixed in `26e857a`.

**Documentation pages changed:** `README.md` (one row), `docs/skills.md`, `docs/setting-up.md`, `.devcontainer/README.md`.

**Build:** the one suite, `shell`, has `build` = `true`; it exited 0. Beyond the build, the gate ran clean: `tools/shellcheck.sh` silent, `scripts/containers.sh --check` exit 0, `bash tests/run.sh` `all cases passed`. A manual check with a `shop` project (`HOME` holding `shop/serve.conf`, `name=local`) shows Pool role `controller` and Pool host `local` on a host checkout.

**Deviations from the plan:** none in scope. The sandbox sentence is appended to the existing `No host record:` line rather than put on a new line, so the first sentence is unchanged; two literals in `tests/meta.test.sh` that matched that line were updated.

**Deferred minors** (whole-branch review, not blocking): the codename check in `meta.sh` is looser than `lib/codename.sh`'s rule (harmless: it only blocks path-unsafe values); the template's help text says "the codeo home directory" without naming `~/<codename>`; the `/shop}` grep assumes the fixture's codename; the two `capture` command lines in `meta.sh` repeat. F7-F10 and F14 from `qc.md` round 2 stay for `/codeo:triage`.

## Log

- 2026-12-15 — implemented: 11 tasks, build passed · cost: codeo 1.1.1 · 102m · sonnet-5-5 1.6M in + 35.3M cached / 199k out · time: model 82m47s · tools 18m50s · network 0m00s · engineer 0m00s · idle 0m00s · wall 101m37s · on linux-x86_64
- 2026-12-15 — round 2: QC F1 and F2 fixed, build passed · cost: codeo 1.1.1 · 11m · sonnet-5-5 163k in + 3M cached / 14k out · time: model 10m50s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 11m04s · on linux-x86_64
- 2026-12-15 — round 3: serve home by codename and wording fixes, build passed · cost: codeo 1.1.1 · 33m · sonnet-5-5 571k in + 10.1M cached / 45k out · time: model 22m37s · tools 10m47s · network 0m00s · engineer 0m00s · idle 0m00s · wall 33m24s · on linux-x86_64
