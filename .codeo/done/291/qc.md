# Issue #291 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/291 |
| Branch | `fix/291-fix-open-findings-host-launch` |
| Updated | 2026-12-08 |

## Where this stands

Round 3 (full pass, Claude and agy reviewers): build and both full runs pass, all six criteria are met (criterion 2's `sshd` test skips here), no blocking finding. Clear, forward to `/codeo:close`.

## Questions

## Notes

- Role check `bash .devcontainer/scripts/role.sh --check qc` exited 0; `lock.sh verify` printed `lock: verified #291 as kbajpai`. No environment and no invariants file are configured.
- Later work, no issue yet: a start that timed out and is still building on a pool host reads `serve: <name> missing` from `status` (F10 below), so a retried start can build a second container on another host; the fix is `do_status` answering `starting` while `.start-<N>.lock` names a live pid, with `home-launch.sh` and the init overlay treating it as in progress.

## Outcome

### Round 1 — 2026-12-08

`bash sync-main.sh --abort-on-conflict` exited 2:

```
sync-main: conflict: .devcontainer/codeo
sync-main: conflict: .devcontainer/codeo.1
sync-main: conflict: docs/setting-up.md
sync-main: conflict: templates/containers.manifest
sync-main: conflict: templates/containers/.devcontainer/codeo
sync-main: conflict: templates/containers/.devcontainer/codeo.1
```

`origin/main` gained, since this branch's base `0cded90`:

```
39013f4 docs: tighten the wording notes left over from the #298 doc corrections (#309) (#321)
16e5836 fix: remove the empty .PP in the codeo man page's ENVIRONMENT section and check for it without a renderer (#314) (#320)
6207949 fix: apply the checked-in rulesets so doctor's ruleset-review, ruleset-bypass and ruleset-branches pass (#319)
```

The pass stopped here: no build, suite, criterion or review was run, and no `Graded base:` line is recorded.

| # | Acceptance criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A pool host whose Docker never answers is abandoned within a stated timeout, and the start continues with the next host. | not yet checkable — pass stopped at step 2 | — |
| 2 | A test refuses a caller without the key. | not yet checkable — pass stopped at step 2 | — |
| 3 | `drop_line` on a symlinked `authorized_keys` leaves the symlink in place. | not yet checkable — pass stopped at step 2 | — |
| 4 | Two same-codename installs with different `CODEO_HOME` keep separate keys. | not yet checkable — pass stopped at step 2 | — |
| 5 | `codeo rm N` for a container held here and for one on a pool host reaches the right holder, including a legacy-named one. | not yet checkable — pass stopped at step 2 | — |
| 6 | The doc corrections listed are made and `bash tests/run.sh` passes on a host without `hostname` and `pgrep`. | not yet checkable — pass stopped at step 2 | — |

**Findings**

- F1 — blocking, `/codeo:implement`'s: the branch conflicts with `origin/main` in the six files above. #309 rewords `docs/setting-up.md` and the man page; #314 removes the empty `.PP` in `codeo.1` and adds a check for it. Resolve each file against both changes' intent, then re-run `bash tools/man-embed.sh` and `bash scripts/containers.sh --stamp --force` (`--check` and `man-embed.sh --check` must pass), so the embedded man page in `codeo` and the manifest hashes are regenerated rather than hand-merged. The coordination was agreed in `implement.md` Q1-Q2.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-08

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0, nothing merged; round 1's conflict is resolved, `ffe50de`).

Graded base: 39013f47b4c7f0f6e43d894a57f4928afc403d39

`overlap.sh 291` printed nothing (exit 0). `overlap.sh --outside 291` printed `lib/machine.sh`, `tests/completion.test.sh`, `tests/live.test.sh` (exit 0): the plan's second task names `lib/machine.sh` and its tasks add the `serve env` completion and the live checks, and `plan.md` has no `### Round 2`, so none of the three blocks. Not a finding.

`scope.sh origin/main HEAD` (exit 0): `suite.shell=true` (unclassified paths: `.codeo/291/*`, `changelog.d/291.md`, `templates/containers.manifest`, the `templates/containers/` sources and overlay).

**Build** (`shell`, `true`): exit 0.

**Suites.** `bash tests/run.sh`, whole, twice in sequence on the merged tree: normal, `all cases passed`, `exit=0`; with `hostname` and `pgrep` hidden (`path_without`), `all cases passed`, `exit=0`. `tests/serve-sshd.test.sh` printed `skip: no sshd` here (no `/usr/sbin/sshd`), so the real-`sshd` refusal ran in neither. `.github/workflows/ci.yml` runs `bash tests/run.sh` and installs nothing, so it runs on the runner's own `sshd` if it has one; this pass cannot confirm that.

| # | Acceptance criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A pool host whose Docker never answers is abandoned within a stated timeout, and the start continues with the next host. | met | `bounded` and `CODEO_POOL_TIMEOUT` (default 20 s) in `codeo-pool.sh`, `pdown` 2 handling in `home-launch.sh`; `tests/home-launch.test.sh` and `tests/codeo-pool.test.sh` pass; the reviewer ran `bounded` on a hung command (124 at the bound, no stray process) |
| 2 | A test refuses a caller without the key. | met, with a gap here | `tests/serve-sshd.test.sh:164` expects exit 255 and `Permission denied` from a real `sshd`; it skips here (`skip: no sshd`), so it is proven only where an `sshd` exists (F6) |
| 3 | `drop_line` on a symlinked `authorized_keys` leaves the symlink in place. | met | `drop_line` in `codeo-serve.sh` resolves the chain and keeps the link; its case in `tests/serve.test.sh` passes |
| 4 | Two same-codename installs with different `CODEO_HOME` keep separate keys. | met | `serve_suffix` volume suffix, identical in the three scripts; the two-home case in `tests/serve.test.sh` passes |
| 5 | `codeo rm N` for a container held here and for one on a pool host reaches the right holder, including a legacy-named one. | met | one owner/legacy rule in `do_status`, `cmd_holds`, `local_has`; `tests/codeo-pool.test.sh` and `tests/serve.test.sh` cases pass. F2 below affects the remote path on hosts with a chatty login profile |
| 6 | The doc corrections listed are made and `bash tests/run.sh` passes on a host without `hostname` and `pgrep`. | met except F3 | README:374, `serve` help and man page, `docs/setting-up.md` step 4, holder flowchart, `--force`, tracking-comment wording all present; both full runs above pass; `docs/updating.md:144` contradicts the change (F3) |

**Documentation check.** Every page the plan named is changed and says what the code does, except `docs/updating.md:144` (F3). `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0 (the reviewer ran both). No wiki module. No rendering rules (`overlay.sh qc wiki-rules` exit 3), so the existing pages' conventions apply.

**Reviewer** (opus, `QC review:`): no Critical; one Important (F2); minor findings 2 to 7 below, in its numbering mapped to F4 to F9; assessment "With fixes". Its declined-to-judge list (a `bounded` race window of under a second, `start` not bounded by plan decision Q3, `add_key_line` `chmod 600` on a link target, volume-suffix collision with a hand-named owner, `pool_holder` falling back locally when `codeo-pool.sh` is missing, the single-host `client.conf` path not bounded) is ruled on here: all out of the issue's scope and none blocking.

**Findings**

- **F1 (blocking in round 1) — fixed by `ffe50de`.** The merge conflict with `origin/main`; the branch now contains it.
- **F2 — blocking, `/codeo:implement`'s.** `templates/containers/.devcontainer/codeo-pool.sh:627-640` (`cmd_run`): the client reads `codeo serve env` through `bash -lc`, and any line whose key is not `path`, `docker_host` or `docker_config` hits `*) die "the host's docker setting is not valid"`. A banner printed by the host's login profile (`.bash_profile`, nvm, conda) or a key a later version adds stops `codeo rm` and `codeo shell` for that host, which worked there before this change, while the holder lookup (`holds_on` matches `serve: holds` leniently) succeeds first. Confirmed by reading the loop and `cmd_env` (`codeo-serve.sh:914`). Root cause is the strict `*)` arm, not the host. The plan asks that the values be checked, which skipping unknown lines still does. Needs: unknown lines skipped, an invalid value of a known key still refused, and a case with a banner line.
- **F3 — blocking (documentation), `/codeo:implement`'s.** `docs/updating.md:144` still says `codeo update --version <tag>` for a release that predates `codeo-serve.sh` fails and that the same holds for `codeo-pool.sh`; the code now keeps the installed copy and prints `codeo: <script> is not in <tag>; the installed one is kept` (`docs/updating.md:215` and `.devcontainer/README.md:233` say so). The page contradicts itself.
- **F4 — non-blocking.** README:471 and `templates/containers/.codeo/overlays/init.md:33-34` quote the skip line as `home-launch: skipped <name>: refused`; `home-launch.sh:287` prints `refused: <reason>` when there is one.
- **F5 — non-blocking.** `cmd_authorize` in `codeo-serve.sh` writes the key line on WSL1 and refuses afterwards (`install` refuses first); a check before `add_key_line` leaves nothing behind.
- **F6 — non-blocking.** Criterion 2's test skips without an `sshd`; confirm the CI log of this branch shows it passing, not `skip: no sshd`, before relying on it.
- **F7 — non-blocking.** The comments on `label_is_mine` (`codeo-serve.sh`) and `local_has` (`codeo-pool.sh`) say they follow `resolve_name`'s rule, but they compare the OS user case-insensitively while `owner_is_mine` (`codeo:1041`) compares it exactly. Already a deferred minor in `implement.md`; the claim in the comments is untrue as written.
- **F8 — non-blocking.** A start lock left by a hard kill can block one issue's starts; the message `a start for #N is already running` does not name `$(serve_home)/.start-N.lock`.
- **F9 — non-blocking.** `codeo.1` and the `codeo` help say `CODEO_POOL_TIMEOUT` bounds "a lookup or status call" without saying the variable is read inside the home container, not the host shell.

No issue was filed. Noted without a finding: `forget_name` clears the one `name=` for every home machine (existing design); after the volume-suffix change an old unsuffixed `codeo-serve-<owner>` volume may remain, which the docs tell the user to remove.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-08

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0).

Graded base: 39013f47b4c7f0f6e43d894a57f4928afc403d39

`overlap.sh 291` printed nothing (exit 0); `overlap.sh --outside 291` printed `lib/machine.sh`, `tests/completion.test.sh`, `tests/live.test.sh` (exit 0; named by the plan's tasks, and `plan.md` has no `### Round 2`, so none blocks). `scope.sh origin/main HEAD` (exit 0): `suite.shell=true`.

**Build** (`shell`, `true`): exit 0.

**Suites.** `bash tests/run.sh`, whole, twice in sequence on this tree (`b8dea93`): normal, `all cases passed`, `exit=0`; with `hostname` and `pgrep` hidden (`path_without`), `all cases passed`, `exit=0`. `tests/serve-sshd.test.sh` skips here (`skip: no sshd`); see F6.

| # | Acceptance criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A pool host whose Docker never answers is abandoned within a stated timeout, and the start continues with the next host. | met | `bounded` and `CODEO_POOL_TIMEOUT` (20 s default) in `home-launch.sh` and `codeo-pool.sh`; `t_a_hung_docker_host_is_abandoned_and_the_next_host_starts`, `t_every_host_hung_exits_3`, `t_the_start_call_is_not_bounded` in `tests/home-launch.test.sh` pass; both reviewers ran or read the watchdog |
| 2 | A test refuses a caller without the key. | met, with a gap here | `tests/serve-sshd.test.sh:164` (real `sshd`, expects exit 255 and `Permission denied`); skips here for lack of `/usr/sbin/sshd`, so it is proven only where an `sshd` exists (F6) |
| 3 | `drop_line` on a symlinked `authorized_keys` leaves the symlink in place. | met | `drop_line` in `codeo-serve.sh`; its symlink case in `tests/serve.test.sh` passes |
| 4 | Two same-codename installs with different `CODEO_HOME` keep separate keys. | met | `serve_suffix` in the three scripts; the two-home cases in `tests/serve.test.sh` and `tests/codeo-pool.test.sh` pass |
| 5 | `codeo rm N` for a container held here and for one on a pool host reaches the right holder, including a legacy-named one. | met | one owner and legacy rule in `do_status`, `cmd_holds`, `local_has`; `tests/codeo-pool.test.sh`, `tests/serve.test.sh`, `tests/codeo-command.test.sh` pass; `t_remote_run_ignores_banner_lines_in_serve_env` covers the remote path round 2's F2 broke |
| 6 | The doc corrections listed are made and `bash tests/run.sh` passes on a host without `hostname` and `pgrep`. | met | pages as in round 2, and `docs/updating.md` now says an older tag keeps the installed script (checked: `keeps the installed copy of that script`); the hidden-tools run above passes |

**Documentation check.** Round 2's F3 is fixed (`docs/updating.md` no longer says `--version <older tag>` fails). `docs/updating.md` sizes were checked by the Claude reviewer against the files (total 352.7 kB). `scripts/containers.sh --check` and `tools/man-embed.sh --check` exit 0 (the reviewer ran both). The remaining untrue statements are minor and listed as F7 to F9.

**Reviewers**, each on the same criteria and diff, neither seeing the other's output.

*Claude* (opus, `QC review:`): no Critical; one Important (F10); minor findings F11 to F15; "With fixes". Its declined-to-judge list (`start` is not bounded by plan decision Q3, a start can go ahead while a hung host may hold the container, `add_key_line` `chmod 600`, `drop_line` with no arguments being old behaviour, `gh` needed under non-interactive ssh for remote `rm`, non-atomic `write_conf` and no lock on `add` and sequential `status` (out of scope in the issue), no `from=` (plan Q5), pid reuse in the start lock (plan Q4), `serve env` and the remote `rm` not bounded, a relative `CODEO_SERVE_HOME` hashing differently when the script is run directly) is ruled on here: all outside the issue or decided by the plan; none blocking.

*agy* (files sent: `criteria.md` 604 bytes, `diff.patch` 369484 bytes with dossiers excluded, `description.txt` 100 bytes; first run exit 11, not signed in, the engineer signed in and chose to retry; second run exit 0): "satisfies all six acceptance criteria … no blocking issues found", four non-blocking findings (F7, F8, F5, F9).

**Findings**

- **F1 (blocking in round 1) — fixed by `ffe50de`.** The merge conflict with `origin/main`.
- **F2 (blocking in round 2) — fixed by `9ae0218`.** `cmd_run` skips unknown lines of `codeo serve env`; `t_remote_run_ignores_banner_lines_in_serve_env` passes.
- **F3 (blocking in round 2) — fixed by `9ae0218`.** `docs/updating.md` older-tag sentence.
- **F4 — non-blocking, `/codeo:implement`'s.** README:471 and the init overlay quote the skip line as `skipped <name>: refused`; `home-launch.sh:287` prints `refused: <reason>` when there is one (round 2's F4, still open).
- **F5 — non-blocking, `/codeo:implement`'s.** `cmd_authorize` in `codeo-serve.sh` writes the key line and `serve.conf` on WSL1 and only then does `cmd_add` refuse; `install` refuses first, and README:385 says `add` refuses WSL1 "before enrolling it". Found by both reviewers (round 2's F5, still open).
- **F6 — non-blocking.** Criterion 2's test skips without `sshd`; confirm on this branch's CI log that it passes and does not print `skip: no sshd`. `ci.yml` runs `bash tests/run.sh` and installs nothing.
- **F7 — non-blocking, `/codeo:implement`'s.** The holder flowchart in `.devcontainer/README.md:478-500` sends `T -- yes` straight to `R`, but `pool_holder` (`codeo:1310`) refuses a remote holder plus a local sandbox with no kind flag on every route; and its `F` edge reads `--force --container` where the code (`codeo:1297`) accepts `--force` or `--container`. Found by agy and confirmed by reading `pool_holder`.
- **F8 — non-blocking, `/codeo:implement`'s.** `.codeo/overlays/init.md` was named by agy as possibly unedited; it is edited (`git diff` shows 5 changed lines, and it holds `still in progress`). No defect; recorded as checked.
- **F9 — non-blocking, `/codeo:implement`'s.** `tests/codeo-pool.test.sh:37`, `tests/host-launch.test.sh:468` and `tests/serve.test.sh:41` call `sha256sum` directly, absent on stock macOS where the product scripts use `shasum -a 256` first.
- **F10 — non-blocking, `/codeo:plan`'s.** `do_status` in `codeo-serve.sh` prints `serve: <name> missing` while a first start is still building, though `.start-<N>.lock` names a live pid; on a pool a retried start can then pick another host and build a second container. The code does what the approved plan says (the exit-5 text and the init overlay's "check again"; plan Task 8 and Task 14), so the gap is the plan's; the issue's acceptance criteria do not name it, so it does not block. Recorded under `## Notes` as later work.
- **F11 — non-blocking.** `cmd_install` after the volume-suffix upgrade calls `drop_line` with no key and removes every `codeo-serve` line with this forced command, including keys other home machines authorized with `serve add`; the upgrade notes do not say they must re-run `codeo serve add`.
- **F12 — non-blocking.** `home-launch.sh:223-227` counts a timed-out `ping` or `status` as answered and labels it `docker did not answer`; `ping` never touches docker, and with every host hung `ping` and `status` exit 0 where the help says 3.
- **F13 — non-blocking.** `take_start_lock` (`codeo-serve.sh:275-277`): when the moved lock proves live, a third request that created `$lock` meanwhile makes `mv` move the directory inside it and the live lock is lost; a very narrow window.
- **F14 — non-blocking.** `lock_taken` (`codeo-serve.sh:334`) needs at least one space and at most one `#`; `devcontainer-start.sh` and `container-name.sh` accept `issue:[[:space:]]*#*N`. `lock.sh` always writes `issue:   N`, so nothing breaks today.
- **F15 — non-blocking.** Round 2's F7 to F9 stand unchanged: the "same rule" comments on `label_is_mine` and `local_has` overstate the match with `codeo`'s exact OS-user compare, the stale start-lock message does not name the lock file, and the `CODEO_POOL_TIMEOUT` sentence in `codeo.1` and the `codeo` help does not say where the variable is read (the Claude reviewer adds that `codeo` itself bounds only holder lookups).

No issue was filed. No environment is configured.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-08 — round 1 stopped at step 2: merge with origin/main conflicts in six files (#309, #314), back to /codeo:implement · cost: codeo 1.1.0 · 0m · opus-5-5 272k in + 890k cached / 3k out
- 2026-12-08 — round 2: merged tree graded, build and both full runs pass, two blocking findings (F2, F3), back to /codeo:implement · cost: codeo 1.1.0 · 14m · opus-5-5 499k in + 7M cached / 41k out · sonnet-5-5 118k in + 1.1M cached / 8k out
- 2026-12-08 — round 3: build and both full runs pass, Claude and agy reviews, no blocking finding, clear to /codeo:close · cost: codeo 1.1.0 · 14m · opus-5-5 333k in + 5.6M cached / 39k out · sonnet-5-5 191k in + 2.9M cached / 9k out
