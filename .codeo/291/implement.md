# Issue #291 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/291 |
| Branch | `fix/291-fix-open-findings-host-launch` |
| Updated | 2026-12-08 |

## Where this stands

Round 3: the two blocking findings of `qc.md` round 2 (F2, F3) are fixed and pushed. Next step: `/codeo:qc`.

## Questions

### Q1 — #309 (`docs/309-tighten-wording-notes-left-over`, kbajpai, step init, waiting on its plan.md Q2) shares nine files with this plan. How do we proceed?

**Why it matters:** the shared paths, as `overlap.sh` printed them: `glob:.devcontainer/README.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:docs/setting-up.md`, `glob:docs/troubleshooting.md`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:tests/manpage.test.sh`. #309 tightens wording in docs and the man page; this plan edits the README's pool and setup sections (Task 14), `codeo`'s `serve` help and `codeo.1` (Tasks 8, 14), two docs pages and `tests/manpage.test.sh`. The shared files are prose and the generated pair (`codeo.1` embedded in `codeo`, the manifest), so conflicts are likely in the same paragraphs only where both rewrite a sentence; the second to merge re-runs `bash tools/man-embed.sh` and `bash scripts/containers.sh --stamp --force`.

**Options:**
- *Proceed and coordinate* (my recommendation): this branch goes on; whoever merges second rebases onto the first and regenerates the man page embed and the manifest.
- *Sequence after #309:* hold this work until #309 merges; #309 is still at init and waits on its own question, so this could wait a long while.
- *Re-scope:* drop Task 14's man page and `troubleshooting.md` / `setting-up.md` edits from this issue.

**Answer:**
Proceed and coordinate: this branch goes on; whoever merges second rebases and regenerates the man page embed and the manifest (engineer, 2026-12-08: "Go with your picks").

### Q2 — #314 (`fix/314-remove-empty-pp-codeo-man`, kbajpai, step init, waiting on /codeo:plan) shares six files with this plan. How do we proceed?

**Why it matters:** the shared paths: `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:tests/manpage.test.sh`. #314 removes an empty `.PP` from `codeo.1`; this plan adds text to the same page (the `CODEO_POOL_TIMEOUT` entry and the `codeo serve` wording). The two edits are in different lines of the page; the embedded copy in `codeo` and the manifest need regenerating by whichever merges second.

**Options:**
- *Proceed and coordinate* (my recommendation): as in Q1.
- *Sequence after #314:* it is a one-line fix and is the smaller change, so waiting for it costs little if it is planned soon.
- *Re-scope:* leave the `codeo.1` edits out of this issue.

**Answer:**
Proceed and coordinate: this branch goes on; whoever merges second rebases and regenerates the man page embed and the manifest (engineer, 2026-12-08: "Go with your picks").

## Notes

- Role check `bash .devcontainer/scripts/role.sh --check implement` exited 0; `overlay.sh implement wiki-rules` exited 3 (no overlay text); no environment is configured, so no lease is taken.

## Outcome

### Round 1
2026-12-08

All 15 tasks of `docs/plans/2026-12-08-fix-open-findings-host-launch-291.md` were dispatched through `superpowers:subagent-driven-development`, every dispatch on `sonnet` (`models.subagent`, never escalated). Each task had a task review; Tasks 3, 4, 5, 6, 8, 11, 13 and 14 each needed one fix round, and Task 8 a second (below). The branch then had one final whole-branch review and one fix wave, re-reviewed once.

**What was built** (acceptance criteria of #291):
1. A pool host whose Docker never answers is abandoned within `CODEO_POOL_TIMEOUT` (20 s default; a positive number, else 20) and the start goes on with the next host: `bounded` in `home-launch.sh` and `codeo-pool.sh` wraps `status`, `ping` and the holder lookup, never `start`, `shell` or `rm`. A refusing host is skipped as well, and a tracked host is asked once.
2. `tests/serve-sshd.test.sh` starts an unprivileged `sshd` with the key line `authorize` writes: the key holder gets `serve: ok`, a refused command answers `serve: refused:`, another key and no key get `Permission denied`. `t_the_key_line_is_restricted_and_has_nothing_else` always runs; `tests/serve-live.sh` gained a keyless step.
3. `drop_line` writes through a symlinked `authorized_keys` and keeps the file's mode.
4. Volume names carry an 8-hex suffix of the serve home for a non-default `CODEO_HOME` (default, with or without a trailing slash, keeps its name); the key line carries `CODEO_SERVE_HOME`.
5. `status`, `holds` and `local_has` use `resolve_name`'s rule, including a legacy `codeo-<N>` whose `codeo.owner` label is empty or mine; remote `rm` and `shell` apply the host's docker settings through the new `codeo serve env` verb (not a request verb).
6. The suite passes without `hostname` and `pgrep` (a stub for `hostname`, `ps` for `pgrep`, a portable `mode_of`/`inode_of`; `lib/machine.sh` falls back to `uname -n`).
Also: an unreachable origin is a failure, not a refusal; a start lock per issue; `lock_taken` checks the issue number (`issue: N` or `issue: #N`); the key is chowned to the image's user; pool hygiene (duplicate address:port refused, newline guard, `deauthorize` forgets the name, WSL1 refused, WSL2 warning, a lone install writes no `local` line); `ensure_home` fetches the serve and pool scripts only where used and `update --version` tolerates their 404.

**Documentation pages changed:** `.devcontainer/README.md` (holder flowchart, pool and upgrade notes), `docs/updating.md` (file sizes, upgrade note), `docs/troubleshooting.md` (two entries, count 32), the `codeo` help and `codeo.1` (one added entry for `CODEO_POOL_TIMEOUT`, one line for `serve env`), the init overlay and its template twin, `changelog.d/291.md`.

**Build:** the `shell` suite's build command is `true`: exit 0. For information (grading is `/codeo:qc`'s): two sequential `bash tests/run.sh` runs after the last commit, one normal and one with `hostname` and `pgrep` hidden, both failed only `tests/manpage.test.sh`, on the empty `.PP` warning at `codeo.1:197` that was there before this branch (#314's subject; the branch adds no `.PP`).

**Deviations from the plan, and why:**
- `codeo-pool.sh` was edited in Tasks 3 and 5 (volume suffix, the sync's chown) although those tasks did not list it; both were needed to keep the install and the pool sync agreeing.
- `add_key_line`'s `chmod 600` still resets a symlink target's mode at install (ruled outside Task 2's text; 600 is the safe mode).
- Task 8 needed a second fix round found by the sequential full run: `home-launch` once lost its temp directory, because the forked watchdog inherited the script's EXIT trap; the watchdog is now a fresh `bash -c` process, with a regression test.
- Task 11: installs made before `kind=` was recorded keep their `local` line through a `serve.known_hosts` fallback (found in review).
- Task 13 changed `lib/machine.sh` (not stamped) and needed `env` added to the completion test's serve verbs.
- Task 14 also fixed a product bug the pages exposed: a lone install left an empty `pool.conf` on the volume, so `home-launch` took the pool path and exited 3; `sync_script` now removes `pool.conf` when it has no lines.
- The final review added an upgrade note (non-default `CODEO_HOME` installs made before this branch need `codeo serve install` and `codeo home --rebuild`) and the trailing-slash rule.
- `tests/serve-sshd.test.sh` printed `skip: no sshd` in this container (no `sshd`, no Docker); CI runs it. Its four ssh assertions were checked by reading only.
- Overlap with #309 and #314 (Q1, Q2): the second of the three branches to merge rebases and re-runs `bash tools/man-embed.sh` and `bash scripts/containers.sh --stamp --force`. No `also changed on` lines were printed by `sync-main.sh`.

**Deferred minor findings** (none touches an acceptance criterion): a `cat-file` timeout reads as a refusal; a stale start-lock take-over has a residual window and can leave a `.start-N.lock.stale.$$` directory; no test for the 1000 fallback in the pool sync, or for a failing label inspect, or for a tracked host answering "none"; the OS-user comparison is lowercased where `owner_is_mine` is case-sensitive; `bounded` and `valid_conf_*` are duplicated between scripts with only a comment guarding them; the `serve env` ssh is bounded only by `ConnectTimeout`; the `pool_holder` note looks in `CODEO_HOME`, not `CODEO_SERVE_HOME`; the docs quote the pool-sync error as a paraphrase; the README says "exit 5/3/4" for `codeo-pool.sh holder`'s codes where `codeo` itself exits 1; a 500 on the serve or pool script under `update --version` has no test. No environment is configured, so no lease was taken and nothing was deployed.

### Round 2
2026-12-08
(send-back from qc.md round 1)

`qc.md` round 1 stopped at its first step: merging `origin/main` conflicted in six files, because #309 (#321) and #314 (#320) merged to `main` after this branch was cut (the overlap `Q1` and `Q2` foresaw). Finding F1 held: `sync-main.sh` reproduced the same six conflicts. `main` gained `39013f4` (#309), `16e5836` (#314) and `6207949` (#319, rulesets).

**Resolved** in `ffe50de`, each against both changes' intent:
- `docs/setting-up.md` — #309's wording of step 3 (`serve check`), this branch's new step 4 (`gh` under `sshd`) and the renumbering to 6 steps.
- `templates/containers/.devcontainer/codeo` and `codeo.1` — only the `codeo-template` stamp lines conflicted; the text merged cleanly, so #314's removal of the empty `.PP` and this branch's `CODEO_POOL_TIMEOUT` entry and `serve env` line both stand.
- `.devcontainer/codeo`, `.devcontainer/codeo.1` and `templates/containers.manifest` — generated; regenerated with `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `--force` (stamps 63 and 31, both above `main`'s 57 and 29), `containers.sh --check` and `man-embed.sh --check` both exit 0.
- `docs/updating.md` — the file sizes changed with the merged `codeo` and `codeo.1`: 149.5 kB and 19.0 kB, total 352.6 kB (352642 bytes) in both example blocks (`cfbb4b6`).

No code changed beyond the merge. `overlap.sh 291` printed nothing.

**Build:** the `shell` suite's build command is `true`: exit 0. For information (grading is `/codeo:qc`'s): two sequential `bash tests/run.sh` runs on the merged tree, one normal and one with `hostname` and `pgrep` hidden, both printed `all cases passed` (exit 0) — `tests/manpage.test.sh` passes now that #314 is in.

### Round 3
2026-12-08
(send-back from qc.md round 2)

`sync-main.sh`: the branch already contains `origin/main`; `overlap.sh 291` printed nothing. Both findings were checked against the code and held.

- **F2** — `cmd_run` in `templates/containers/.devcontainer/codeo-pool.sh` read each line of `codeo serve env` and died on any key it did not know, so a login banner on the host stopped remote `codeo rm` and `codeo shell`. Any line that is not `path`, `docker_host` or `docker_config` is now skipped; an invalid value of a known key still dies with the same message. New test `t_remote_run_ignores_banner_lines_in_serve_env` (banner, `motd: x=y`, an unknown key, an empty `docker_host`; both `rm` and `shell` still run with the `PATH` export), which fails on the old code. Two cases left `t_run_applies_the_hosts_docker_settings`' bad-value list because they are no longer errors (`other=1`, and a second line `b` after `path=/a`); the three real bad values stay.
- **F3** — `docs/updating.md`'s sentence saying `codeo update --version <tag>` fails for a release without `codeo-serve.sh` or `codeo-pool.sh` now says the installed copy is kept and the run says so, as the page's later section does.

Regenerated: `codeo-pool.sh` stamp 26, `.devcontainer/codeo-pool.sh`, `templates/containers.manifest` (`containers.sh --check` exit 0). `docs/updating.md` totals: 352.7 kB (352678 bytes; `codeo-pool.sh` stays 32.9 kB). Commit `9ae0218`.

**Build:** the `shell` suite's `true`: exit 0. For information only: two sequential full `bash tests/run.sh` runs, normal and with `hostname` and `pgrep` hidden, both `all cases passed` (exit 0).

Not done, as non-blocking in `qc.md` round 2: F4 to F9 (skip-line wording, `authorize` on WSL1, the OS-user comment, the stale-lock message, the `CODEO_POOL_TIMEOUT` scope sentence, the CI check of the `sshd` test).

## Log

- 2026-12-08 — Q1-Q2 raised (overlap with #309 and #314) · cost: codeo 1.1.0 · 1m · sonnet-5-5 13k in + 690k cached / 1k out
- 2026-12-08 — implemented all 15 tasks of the plan, final review and one fix wave done, build `true` ok, handed off to /codeo:qc · cost: codeo 1.1.0 · 312m · sonnet-5-5 3.1M in + 100.2M cached / 493k out
- 2026-12-08 — round 2: merged origin/main (#309, #314), resolved six conflicts, regenerated man embed and manifest, build `true` ok, handed off to /codeo:qc · cost: codeo 1.1.0 · 14m · sonnet-5-5 52k in + 5.7M cached / 9k out
- 2026-12-08 — round 3: fixed qc round 2 F2 (serve env banner lines) and F3 (updating.md), build `true` ok, handed off to /codeo:qc · cost: codeo 1.1.0 · 17m · sonnet-5-5 69k in + 1.5M cached / 10k out
