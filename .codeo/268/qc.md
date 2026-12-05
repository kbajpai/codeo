# Issue #268 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/268 |
| Branch | `feat/268-run-issue-containers-pool-macos` |
| Updated | 2026-12-05 |

## Where this stands

Round 2, stopped at step 2. `sync-main` found the branch already contains origin/main (merge base 6d076a5). `overlap.sh 268` printed one overlap with #194 that Q1 did not name (Q2). The pass resumes from step 2 once Q2 is answered.

## Questions

### Q1 — #194 changes the same container scripts, templates and tests: go ahead, wait for it, or re-scope?

**Why it matters:** `bash overlap.sh 268` printed these paths for #194 (branch `feat/194-make-codeo-safe-several-engineers`, assignee kbajpai, step plan, working; waits on `/codeo:implement`):

`.devcontainer/README.md`, `.devcontainer/codeo`, `.devcontainer/codeo-container.sh`, `.devcontainer/codeo-pool.sh`, `.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-track.sh`, `.devcontainer/codeo.1`, `.devcontainer/scripts/home-launch.sh`, `docs/release-checklist.md`, `docs/troubleshooting.md`, `glob:.devcontainer/**`, `glob:docs/troubleshooting.md`, `glob:templates/containers.manifest`, `glob:templates/containers/**`, `glob:tests/**`, `templates/containers.manifest`, `templates/containers/.codeo/overlays/init.md`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo-pool.sh`, `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `templates/containers/.devcontainer/codeo.1`, and the test files `tests/codeo-command.test.sh`, `tests/codeo-pool.test.sh`, `tests/completion.test.sh`, `tests/containers.test.sh`, `tests/home-launch.test.sh`, `tests/host-launch.test.sh`, `tests/init-overlay.test.sh`, `tests/release.test.sh`, `tests/script-help.test.sh`, `tests/serve-live.sh`, `tests/serve-portable.test.sh`, `tests/serve.test.sh`, `tests/track-holder.test.sh`, `tests/track.test.sh`.

Most of these come from #194's footprint globs (`.devcontainer/**`, `templates/containers/**`, `tests/**`). Its branch has not changed any of these files yet. #194's footprint already says `sequenced: after #268 — tasks 9-11 (the container scripts) wait for it to merge; it changes the same scripts and restamps the same templates (Q9, Q10)`. When this plan was written, #194 had no footprint, so plan.md recorded no overlap.

**Options:**
- *Proceed and coordinate* (recommended): #194 has already put its container-script tasks after this issue's merge, so this branch goes on to `/codeo:close` unchanged, and #194 rebases onto it.
- *Sequence after #194:* hold this pull request until #194 merges. #194 is still at plan and itself waits for this issue, so the two would wait on each other.
- *Re-scope:* move some of the shared files out of one of the two issues.

**Answer:**
Proceed and coordinate: #268 goes on to `/codeo:close` unchanged, and #194 rebases onto it, as its own plan already sequences (engineer, 2026-12-05: "Go with your picks & proceed").

### Q2 — #194 also changes `tests/codeo-help.test.sh`: go ahead as in Q1?

**Why it matters:** round 2 of `/codeo:implement` changed `tests/codeo-help.test.sh`, the help-text check for the `holds` sentence. `bash overlap.sh 268` now prints `194	tests/codeo-help.test.sh`. #194 is on branch `feat/194-make-codeo-safe-several-engineers`, assigned to kbajpai and at plan. The overlap comes from its footprint glob `tests/**`, and its branch has not changed that file. It is the same workflow and the same kind of overlap Q1 settled. #194's footprint already puts its container-script tasks after this issue's merge.

**Options:**
- *Proceed and coordinate* (recommended): the same answer as Q1. #194 rebases onto this change.
- *Sequence after #194:* #194 waits for this issue, so the two would wait on each other.
- *Re-scope:* move the help-text test change out of this issue.

**Answer:**
Proceed and coordinate, as in Q1: #194 rebases onto this change (engineer, 2026-12-05: "go with your picks & proceed").

## Notes

- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`; `git merge-base HEAD origin/main` = 6d076a5337c58ec081d5de521a6c09af917e3496.

## Outcome

### Round 1 — 2026-12-05

Graded base: 6d076a5337c58ec081d5de521a6c09af917e3496

**Scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. `scope.sh origin/main HEAD`: `suite.shell=true` (46 files changed, 4618 insertions, 252 deletions). Overlap with #194 was Q1, answered "proceed and coordinate".

**Build.** Suite `shell`, build command `true`: ok.

**Suite.** `bash tests/run.sh` (the `shell` suite's `test` command, whole): `all cases passed`, `exit=0`.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Successive starts rotate across the healthy hosts | met | `.devcontainer/scripts/home-launch.sh` `pool_main` (cursor file, first healthy host after it, file order); rotation, cursor and no-retry cases in `tests/home-launch.test.sh` |
| A down host is skipped and reported | met, with F1 | `home-launch: skipped <name>: did not answer` before the start (`home-launch.sh`), the ssh last line (`t_down_host_shows_ssh_last_line`); but a host whose sshd answers and whose Docker does not is not seen as down (F1) |
| `codeo shell/rm/done <N>` act on the host that holds the container | met | `pool_holder` in `.devcontainer/codeo`, `codeo-pool.sh holder|run`, `codeo-track.sh holder`; `t_rm_passes_force_and_runs_on_the_holder`, `t_done_local_holder_removes_here`, `t_rm_stops_when_no_host_holds_it` in `tests/codeo-command.test.sh`, `tests/codeo-pool.test.sh`, `tests/track-holder.test.sh` |
| The service runs on macOS and WSL2 hosts as well as Linux | not yet checkable on a real host | code and stubs: `platform()`, bash 3.2 scan in `tests/serve-portable.test.sh`, `serve.conf` path/Docker settings; only `bash tests/serve-live.sh` on a Mac and in WSL2 (plan Task 12, the engineer's) can prove it. The docs say "not verified" |

**Documentation.** The README pool section, the two Mermaid diagrams, the per-platform setup, `docs/first-workflow.md`, `docs/troubleshooting.md`, `docs/updating.md`, `docs/container-templates.md`, `docs/setting-up.md`, `docs/release-checklist.md`, `changelog.d/268.md`, `codeo help serve` and the man page describe the change and carry no issue numbers (changelog entries follow the project's `(#NNN)` convention). Inaccuracies are F5, F6, F7 below. The plan named no page it left untouched.

**Footprint.** `overlap.sh --outside 268` printed five files the plan's footprint did not list: `.devcontainer/codeo-container.sh` (a stamp bump), `docs/release-checklist.md` and `docs/setting-up.md` (script counts), `tests/script-help.test.sh` (an environment-variable help check) and `tests/track.test.sh` (the tracker fix). Each is a consequence of work the plan called for; this is a first-round plan, so it is not blocking. Non-blocking, the plan's (F8).

**Independent review** (`opus`, given the acceptance criteria and the diff only). It confirmed the restricted key still only accepts `ping`, `status` and `start`, host keys are checked strictly against a volume `known_hosts`, remote commands are built from checked words, key material only travels on stdin, and `add` rolls back on a failed sync. Its findings are classified below. I checked F1 and F2's claims against `do_status` (`.devcontainer/codeo-serve.sh:297-308`), the cursor write (`home-launch.sh:264`, after a successful start only) and `cmd_sync` (`codeo-pool.sh:213`).

**Findings.**

- **F1 — blocking — `/codeo:implement`'s.** `do_status` (`.devcontainer/codeo-serve.sh:301-302`) prints `serve: <name> missing` whenever `docker inspect` fails, whether the container does not exist or the Docker daemon is stopped or not on the recorded `PATH`. A host with sshd up and Docker unusable then looks healthy. A start picks it, fails (`serve: failed …`, exit 1, no retry), and the cursor (`home-launch.sh:264`) is only written after a success, so every later start picks the same host again until it is repaired. Scenario: pool `local, b, c`, Docker stopped on `b`. The skipped-host rule the criterion asks for is defeated by the most common way a host is unusable. Needed: a Docker failure that is not "no such object" must not read as `missing` (a distinct answer, counted as down or as an error the client reports and skips), and a failed start on a host must not pin the cursor (move it past the failed host, still without retrying on another host in the same request). `cmd_authorize` should also refuse a host where `docker` does not resolve.
- **F2 — non-blocking — the plan's.** Every `install` writes a `local` line into the volume's `pool.conf` (`codeo-pool.sh:213`), so every new install takes the pool path with a pool of one named `local` (`status`/`ping` print `local: serve: …`, a held container reads `#N is already on local`). The plan's own old-installs rule says a pool of one named `local`; its line saying "no `pool.conf` runs the old path unchanged" only applies to volumes written before. The behaviour is equivalent and the README says so (line 411). Recorded, not sent back.
- **F3 — non-blocking — the plan's.** The service's `name=local` (written by `install`) goes into the tracking comment's Host column, so two machines that both ran `install` record the same host name; `holder` returns `local` for a tracked `local` without confirming (`codeo-pool.sh:415`). Needs two installed machines holding the same issue to matter. Worth fixing together with F1: record the hostname when the name is `local`, and treat a tracked `local` that this machine does not hold as unknown.
- **F4 — non-blocking — the implementer's.** `holds` and `local_has` look for different container names: the legacy `codeo-<N>` is not found on a pool host (`codeo-serve.sh:~607` vs `codeo-pool.sh:385`).
- **F5 — non-blocking — the implementer's.** `codeo help serve` and the man page say `authorize`, `deauthorize` and `holds` are the verbs `add` and `remove` use; `holds` is used by the holder lookup for `shell`/`rm`/`done`.
- **F6 — non-blocking — the implementer's.** `codeo-pool.sh add` (`:304-306`): when `authorize` succeeds on the host but its answer fails a check, the key stays authorized there and only the sync-failure path prints the `deauthorize` line.
- **F7 — non-blocking — the implementer's.** `.devcontainer/README.md:325` says `codeo done` after a hand removal prints `no container codeo-<N> found; nothing removed`; with a pool it stops earlier with `pool: no pool host holds #N`. `:487` says `install` "changes nothing" on a machine that already has the service, but `cmd_install` rewrites `serve.conf` with `name=local`.
- **F8 — non-blocking — the plan's.** The footprint left out five files listed above.
- **F9 — non-blocking — the implementer's.** `codeo-pool.sh remove` (`:349-352`) misses an indented `pool.conf` entry but still drops its host key; `platform()` reports WSL1 as `wsl2`; `pool_holder` with no kind flag and a local sandbox prints `pool: no pool host holds #N` and asks every host.
- **F10 — non-blocking — the plan's.** `codeo update --version <older tag>` dies for a tag with no `codeo-pool.sh`, the same precedent as `codeo-serve.sh` when it was added.
- The criterion-4 gap (macOS and WSL2 on real hosts) is not a finding against the code: it is plan Task 12, which the engineer runs.

Blocking: F1. Everything else is recorded and routed; F3, F5, F6 and F7 are cheap to do in the same round as F1 and are worth taking, but on their own would not send the change back.

**Verdict: back to `/codeo:implement`.**


## Log

- 2026-12-05 — Q1 raised (overlap with #194) · cost: codeo 1.0.14 · 0m · opus-5-5 145k in + 512k cached / 3k out
- 2026-12-05 — round 1: Q1 answered, graded, back to implement (F1) · cost: codeo 1.0.14 · 8m · opus-5-5 295k in + 3.2M cached / 37k out · sonnet-5-5 166k in + 1.8M cached / 10k out
- 2026-12-05 — round 2: Q2 raised (overlap with #194 on tests/codeo-help.test.sh) · cost: codeo 1.0.14 · 0m · opus-5-5 221k in + 269k cached / 2k out
