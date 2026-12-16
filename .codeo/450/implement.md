# Issue #450 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/450 |
| Branch | `chore/450-release-v1-2-0-once` |
| Owner | kbajpai |
| Updated | 2026-12-16 |

## Where this stands

Part 1 of the plan (Tasks 1-8) is built, reviewed and builds; round 2 answered `/codeo:qc` round 1 (F1 and F2 fixed); round 3 answered round 2 (F3, F4 and F5 fixed); round 4 answered round 3 (F6 to F9 fixed); round 5 answered round 4 (F10 and F11 fixed); round 6 answered round 5 (F12 fixed). Part 2 (Tasks 9-13: the release PR from `release/v1.2.0`, the merge, `publish`, the tag and Release proofs, the container rebuild) runs after this branch's pull request merges; `publish` and the tag push are the engineer's own actions.

## Questions

None.

## Notes

- 2026-12-16 — promised, not filed (Q2 pick; for `/codeo:triage`): `.devcontainer/README.md` "Attach to the new container" does not point to `codeo open <N>`; `docs/skills-inventory.md:3` says "the nine skills" (a historical note).
- 2026-12-16 — promised, not filed (reviewer minors, none blocking): `docs/setting-up.md` agy wording could add that an unverified sign-in reads `ok`; `docs/quickstart.md` clone-folder sentence may read as covering `codeo open home`; the `(#334)`/`(#335)` fallbacks in `tests/host-launch.test.sh` match anywhere in `CHANGELOG.md`; `changelog.d/416.md` `Shared state:` omits the `wifi=none` host-record value; the assembled `Safe to bump mid-workflow:` line repeats the `yes, with a step:` prefix (a tool artifact).

## Outcome

- **Built (Tasks 1-8, plan `docs/plans/2026-12-16-release-v1-2-0-450.md`):**
  - Task 1: the `Config schema: unchanged` line is gone from 24 fragments; `changelog.d/377.md` says `Config schema: 1 (adds the optional prune.keep key; a config without it is unchanged)` (258a45a).
  - Task 2: the `Shared state: unchanged` line is gone from 18 fragments; `377.md` names the triage-ledger `scan:<N>` rows and `416.md` the host record's `pool_role` and `pool_name` keys (2ba9efa). The read of `docs/dossier.md`, `docs/handoff.md` and `scripts/dossier-check.sh` since v1.1.1 found no other read-back convention.
  - Task 3: one identical `containers.sh --force` and `codeo update` clause in `336`, `368`, `371`, `382`, `387`; `379`, `381` and `405` keep only their own step, each with a leading `yes`; the template revision numbers are dropped (afc521e). The assembled line names `containers.sh --force` once.
  - Task 4: `docs/setting-up.md` says seven conditional checks (`host-service` added), describes `agy` as failing on an invalid `review.agy.*` setting, and carries the `git-identity` row in the table and inside the `<details>` init transcript, whose heading now says 30 lines (92460c9).
  - Task 5: `codeo open` on `docs/quickstart.md`, `docs/setting-up.md` and `docs/first-workflow.md`, with the `devcontainer.json` seed note (4b8c35c).
  - Task 6: `docs/uninstalling.md` says what `install.sh` leaves on the host (df41b17).
  - Task 7: the two `tests/host-launch.test.sh` cases that read `changelog.d/335.md` and `334.md` fall back to `CHANGELOG.md` when the fragment is gone (787cd1d).
  - Task 8: see the build result.
- **Documentation pages changed:** `docs/setting-up.md`, `docs/quickstart.md`, `docs/first-workflow.md`, `docs/uninstalling.md`.
- **Build result:** the configured `shell` suite's build is `true` and exits 0. Evidence beyond the build, for `/codeo:qc` to repeat: `bash tests/run.sh` on the branch ended `all cases passed`; in a scratch clone with `release/v1.2.0` prepared (`bash tools/release.sh prepare v1.2.0 --date 2026-12-16`, exit 0, `sha256sum -c SHA256SUMS` all `OK`, `changelog.d` emptied) the full suite also ended `all cases passed`, where before Task 7 it failed four assertions in `host-launch.test.sh`.
- **Review:** every task's batch passed its task review with no Critical or Important finding, and the whole-branch review said ready to merge.
- **Deviations from the plan:** (1) the plan's Task 2 proof expected `agy-runs.jsonl` in the assembled `Shared state:` line; `359.md` names the record file as "new record file under the git common directory" and the file name only in its bullet, which is true and sufficient, so `359.md` is unchanged. (2) `changelog.d/381.md` also lost its `serve.conf is unchanged` clause (8fc459d), which read as contradicting `382.md`'s `serve.conf gains role=…` in the assembled line. (3) The final whole-branch review ran on the subagent model (sonnet) rather than the most capable one, because the project rule forbids escalating subagent models. No environment work: no shared environment is configured.

### Round 2 — 2026-12-16

(send-back from qc.md round 1)

Sync: `sync-main: the branch already contains origin/main`; `overlap.sh 450`: no output, exit 0. Both findings were checked against the code before any edit (`scripts/clock.sh:133-155`, `docs/dossier.md:295`, `scripts/doctor.sh:13-14,1039`, `docs/troubleshooting.md:448`) and both held.

- **F1 (blocking) fixed:** `changelog.d/359.md`'s `Shared state:` line now names the `agy <model>` groups a dossier Log line's cost part may carry, that init's context-map line may carry only those groups, that `clock.sh run` counts them for a line with no clock, and the `agyLines` count; a line or comment without them reads as before (317a8fc). On a scratch assembly the line contains `agyLines` once and still names `scan:<N>`, `pool_role`, `role=controller` and `docker-config/config.json`; `bash tests/changelog.test.sh` ends `all cases passed`.
- **F2 (non-blocking) fixed:** `docs/setting-up.md` says the `agy` row is ✅ for `sign-in yes` or `sign-in no` and ⚠️ when the sign-in cannot be verified (4216040); `bash tests/readme.test.sh` and `bash tests/links.test.sh` end `all cases passed`.
- **Build result:** the `shell` suite's build is `true` and exits 0. Task review of both commits: approved, no Critical or Important finding.
- **Not changed:** the two items qc.md round 1 recorded as promises (the `405.md` seed-overlay note and the `every pool host` wording) stay under `## Notes` for `/codeo:triage`. A reviewer minor, left as is: `agyLines` appears only in `clock.sh run --json`, which the `359.md` line reads as "the clock comment".
- **Documentation pages changed:** `docs/setting-up.md`. No environment work: no shared environment is configured.

### Round 3 — 2026-12-16

(send-back from qc.md round 2)

Sync: `sync-main: the branch already contains origin/main`; `overlap.sh 450`: no output, exit 0. Each finding was checked against the code before any edit (`codeo-serve.sh:877`, `:1226`, `:815-835`, `codeo-pool.sh:402`, `templates/containers/.devcontainer/codeo:169,181`, both `devcontainer.json:21`) and all three held.

- **F3 (blocking) fixed:** `changelog.d/381.md`'s `Safe to bump mid-workflow:` line keeps its leading `yes, with a step:` and now says, after `codeo update`, run `codeo serve install` on a Mac controller, and for each Mac worker run `codeo serve uninstall` on the worker, then `codeo serve remove <name>` and `codeo serve add` on the controller, so each host's Docker config holds `auths` (ebd9629). The reviewer traced that path: `uninstall` forgets the worker, `remove` frees the name, `add` runs `authorize`, which ends in `write_conf … worker` and rewrites `docker-config/config.json`. On a scratch assembly the line 7 holds the clause once and `containers.sh --force` still appears once; `bash tests/changelog.test.sh` ends `all cases passed`.
- **F4 (non-blocking) fixed:** `docs/uninstalling.md` says `${CODEO_HOME:-~/codeo}` holds the six scripts and the command's sandbox clones (d9f999f).
- **F5 (non-blocking) fixed:** `docs/quickstart.md` limits the hand edit to a project whose `devcontainer.json` was written before the seed listed the extension (6f556b1). `bash tests/readme.test.sh` and `bash tests/links.test.sh` end `all cases passed`.
- **Build result:** the `shell` suite's build is `true` and exits 0. Task review of all three commits: approved, no Critical or Important finding.
- **Not changed:** the two promises under `## Notes` (the `405.md` seed-overlay note, the `every pool host` wording) and the `tests/host-launch.test.sh` if/else nit stay for `/codeo:triage`; the nit works on both trees.
- **Documentation pages changed:** `docs/uninstalling.md`, `docs/quickstart.md`. No environment work: no shared environment is configured.

### Round 4 — 2026-12-16

(send-back from qc.md round 3)

Sync: `sync-main: the branch already contains origin/main`; `overlap.sh 450`: no output, exit 0. Each finding was checked against the code before any edit (`scripts/doctor.sh:58-70`, `templates/containers/.devcontainer/codeo:1735`, `.devcontainer/README.md:220`, `scripts/doctor.sh:945`) and all four held.

- **F6 (blocking) fixed:** `docs/setting-up.md` says `-h` or `--help` prints the help on stdout and exits 0, and any other argument prints `usage: doctor.sh [--markdown]` on stderr and exits 2 (06dae35). The round-1 promise for this line is now done, so it leaves the `## Notes` list below.
- **F7 (blocking) fixed:** the three `codeo open` sentences (`docs/quickstart.md`, `docs/setting-up.md`, `docs/first-workflow.md`) say `codeo open` refuses a container that another pool host holds (b6a2be6).
- **F8 (non-blocking) fixed:** the `git-identity` table cell and its transcript line show `Jane Doe <jane@example.com>`, the table cell in backticks; the transcript block stays 30 lines (d0608c5).
- **F9 (non-blocking) fixed:** the placeholders and commands in the `Shared state:` and `Safe to bump mid-workflow:` lines of `changelog.d/359.md`, `377.md` and `381.md` are in backticks (7546700). On a scratch assembly lines 5-7 hold no bare `<` outside backticks, line 7 still starts `Safe to bump mid-workflow: yes` and `containers.sh --force` appears once; `bash tests/changelog.test.sh`, `tests/readme.test.sh`, `tests/links.test.sh` and `tests/host-launch.test.sh` end `all cases passed`.
- **Build result:** the `shell` suite's build is `true` and exits 0. Task review of all four commits: approved, no Critical or Important finding.
- **Left as is:** the two parentheticals that sit back to back in the `docs/setting-up.md` and `docs/first-workflow.md` `codeo open` sentences read clumsily but are correct (the reviewer's optional merge); the `405.md` seed-overlay note, the `every pool host` wording and the `tests/host-launch.test.sh` if/else nit stay for `/codeo:triage`.
- **Documentation pages changed:** `docs/setting-up.md`, `docs/quickstart.md`, `docs/first-workflow.md`. No environment work: no shared environment is configured.

### Round 5 — 2026-12-16

(send-back from qc.md round 4)

Sync: `sync-main: the branch already contains origin/main`; `overlap.sh 450`: no output, exit 0. Both findings were checked against the code before any edit (`codeo-pool.sh:374-381` and the `remove` path, `codeo-serve.sh` `cmd_deauthorize`, `forget_worker`, `cmd_authorize`, `write_conf`, `scripts/doctor.sh:10-12,1116-1157`) and both held.

- **F10 (blocking) fixed:** `changelog.d/381.md`'s `Safe to bump mid-workflow:` line keeps its leading `yes, with a step:` and now says, after `codeo update` on each host, on a Mac controller run `codeo serve install`, and for each Mac worker run `codeo serve remove <name>` and then `codeo serve add <name> <user>@<address>[:<port>]` on the controller (`codeo serve hosts` lists them), so each host's Docker config holds `auths` (7904a6e). The worker-side `codeo serve uninstall` is dropped: `serve remove` runs `deauthorize` on the worker, which calls `forget_worker` when its last key goes, and `serve add` runs `authorize`, which ends in `write_conf … worker` and rewrites `docker-config/config.json` with `auths` on macOS. The reviewer traced that path, including a worker that is unreachable during `remove`. On a scratch assembly line 7 holds `codeo serve add <name>` once and no `serve uninstall`, still starts `Safe to bump mid-workflow: yes`, `containers.sh --force` appears once and lines 5-7 hold no bare `<`; `bash tests/changelog.test.sh` ends `all cases passed`.
- **F11 (non-blocking) fixed:** `docs/setting-up.md` reads the `host-service` row as the table shows it: ✅ (`ok`) when a host answers, ⚠️ (plain text `ok`) when none does, ❌ (`fail`) on a malformed or refused configuration (0414d83). `bash tests/readme.test.sh` and `bash tests/links.test.sh` end `all cases passed`.
- **Build result:** the `shell` suite's build is `true` and exits 0. Task review of both commits: approved, no Critical or Important finding.
- **Left as is:** the reviewer's optional wording point that `when none does` does not cover the two `unverified` cases where no host was asked (no `timeout` or `gtimeout` on `PATH`, no host service configured); the unusual case of two pool names on one address and port, where `serve remove` skips the remote `deauthorize`. The `405.md` seed-overlay note, the `every pool host` wording and the `tests/host-launch.test.sh` if/else nit stay for `/codeo:triage`.
- **Documentation pages changed:** `docs/setting-up.md`. No environment work: no shared environment is configured.

### Round 6 — 2026-12-16

(send-back from qc.md round 5)

Sync: `sync-main: the branch already contains origin/main`; `overlap.sh 450`: no output, exit 0. F12 was checked against `upd_resolve` in `templates/containers/.devcontainer/codeo` (an adopted project's `codeo update` downloads from the project's base branch), `docs/updating.md:128` and `docs/setting-up.md:97` before any edit, and it held.

- **F12 (blocking) fixed:** the shared `Safe to bump mid-workflow:` line of `changelog.d/336.md`, `368.md`, `371.md`, `387.md` and `382.md` now reads, byte-identical in all five, `yes, with a step: run `bash <plugin>/scripts/containers.sh --force` to refresh the managed container files, then in a project that adopted codeo commit and push them to the base branch, then run `codeo update` on every host` (e4e0c40). It keeps the leading `yes, with a step:`, carries no semicolon, and keeps `<plugin>` inside backticks. On a scratch assembly the Safe line prints it once, `containers.sh --force` appears once on line 7, and `bash tests/changelog.test.sh` ends `all cases passed`.
- **Build result:** the `shell` suite's build is `true` and exits 0. The diff is five files and one line each; I read it directly instead of dispatching a reviewer for a five-line identical edit.
- **Left as is:** the non-blocking items QC round 5 routed to `/codeo:triage`: `377.md`'s Shared state does not say archived `.codeo/done/<N>/` dossiers may be pruned, the backticks around the git-identity example, the older version labels in the `docs/setting-up.md` transcript, the `405.md` seed-overlay note and the `tests/host-launch.test.sh` fallback nit.
- **Documentation pages changed:** none. No environment work: no shared environment is configured.

## Log

- 2026-12-16 — implemented: Tasks 1-8 of docs/plans/2026-12-16-release-v1-2-0-450.md · cost: codeo 1.1.1 · 24m · sonnet-5-5 430k in + 13M cached / 59k out · time: model 23m31s · tools 0m17s · network 0m00s · engineer 0m23s · idle 0m00s · wall 24m11s · on linux-x86_64
- 2026-12-16 — implemented round 2 (send-back from qc.md round 1): F1, F2 · cost: codeo 1.1.1 · 2m · sonnet-5-5 117k in + 2.6M cached / 12k out · time: model 1m29s · tools 0m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m34s · on linux-x86_64
- 2026-12-16 — implemented round 3 (send-back from qc.md round 2): F3, F4, F5 · cost: codeo 1.1.1 · 2m · sonnet-5-5 123k in + 2.1M cached / 14k out · time: model 1m39s · tools 0m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m44s · on linux-x86_64
- 2026-12-16 — implemented round 4 (send-back from qc.md round 3): F6, F7, F8, F9 · cost: codeo 1.1.1 · 2m · sonnet-5-5 128k in + 2.5M cached / 15k out · time: model 2m08s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m12s · on linux-x86_64
- 2026-12-16 — implemented round 5 (send-back from qc.md round 4): F10, F11 · cost: codeo 1.1.1 · 2m · sonnet-5-5 124k in + 3.2M cached / 16k out · time: model 2m00s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m04s · on linux-x86_64
- 2026-12-16 — implemented round 6 (send-back from qc.md round 5): F12 · cost: codeo 1.1.1 · 1m · sonnet-5-5 67k in + 1.5M cached / 5k out · time: model 0m37s · tools 0m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m42s · on linux-x86_64
