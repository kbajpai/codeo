# Issue #199 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/199 |
| Branch | `feat/199-give-containers-sandboxes-volumes-owner` |
| Updated | 2026-12-04 |

## Where this stands

Done: tasks 1-8 and 10's checks are built, reviewed (task review, fix rounds, final whole-branch review and one fix wave) and committed. Task 9 (file C9, C10, C14) is not done: the project's role check refuses `/codeo:issue` in this checkout. Round 2 answered `qc.md` round 1's four blocking findings (F1, F2, F3, F7) and round 3 answered round 2's three (F18, F19, F20); both are reviewed and committed. Next: `/codeo:qc`, which runs the whole suite. Everything is pushed.

## Questions

### Q1 — Overlap with #267

Answered at the plan step ("Proceed & Coordinate", 2026-12-04): this branch proceeds beside #267, which shares eight paths. Whoever merges second rebases and re-runs `bash scripts/containers.sh --stamp`.

**Answer:** Proceed and coordinate.

## Notes

- Not yet filed (the role check in an issue checkout refuses `/codeo:issue`; file them with `/codeo:issue` in the home checkout): pin and verify downloads and base images (audit finding C9); document the role-guard overrides `CLAUDE_CODE_REMOTE`, `CODEO_DOCKERENV` and `CODEO_CONTAINERENV` as trust boundaries (C10); make the hooks that fail open say so in their output (C14).
- Not yet filed: the sandbox `cmd_issue` runs the start script before `check_name`, because `check_name` reads the workflow lock the start script creates. A refusal therefore comes after the start script has run, though nothing is started or removed by `codeo` itself.
- Not yet filed: the launcher's `container_state` reads any failed `docker inspect` as "missing", which skips `owner_gate` (a pre-existing function). The review judged it not load-bearing for the safety property: `docker run --name` then fails on the name conflict and the foreign volume is not used.
- Not yet filed: a sandbox origin with an explicit port (`https://github.com:443/...`) is refused as another repository, which is safe but wrong.
- Not yet filed: `host_kinds` counts a legacy container labelled for another owner; `codeo go` refuses after a successful issue without the "branch is pushed, retry" hint; `owner_raw` is required on sandbox-only `rm` and `shell`; the sandbox `2>/dev/null` hides the real exec error.
- Not yet filed: a reused unlabeled volume stays unlabeled until it is removed and re-created (documented).

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-04-container-owners-199.md` |
| Commits | `4f8b35a..4ff0512`, 15 commits |
| Build | the `shell` suite's build is `true`: passed. No shared environment, so no lease, deploy or redeploy check |
| Sync | `sync-main.sh` merged cleanly before the work started |

**Built:**
- Launcher (`codeo-container.sh`): owner (`CODEO_OWNER`, else `id -un`), names `<codename>-<owner>-<N>` / `-home` for container, volume and hostname, image `<codename>-dev:<name>`, per-owner `gh` and `git` volumes; labels on containers (`codeo.owner`, `codeo.repo`, `codeo.kind`) and on explicitly created volumes (`codeo.owner`, `codeo.repo`, `codeo.branch`); `owner_gate` before anything starts, restarts, stops, execs or removes (another owner or repo, or an unreadable label, is refused and `--force` never lifts it); volumes reused only on matching labels (an unlabeled one only when the container being rebuilt mounted it) otherwise refused with the `docker volume rm` command; `--rebuild` builds, checks the volume, then removes the old container, so a failed build or a refused volume leaves it.
- Host CLI (`codeo`): `rm`, `shell`, `list`, `go` and the kind lookup find containers by owner, refuse another's, read the clone folder `/workspaces/codeo-<N>`, and gate a leftover volume when no container is listed; legacy `<codename>-<N>` containers are the caller's own.
- Sandbox script: `check_name` refuses (another lock, no lock, unreadable lock, another repository, unreadable origin) and compares the clone's `origin` by normalised host and path.
- Cleanup fallback (`.codeo/overlays/cleanup.md`): reads the owner, starts a stopped container, fetches, runs the three unpushed-work reads, stops on any failure, then removes.
- Templates restamped once (Task 7), then again after the final fix wave: `codeo` 18 to 21, `codeo-container.sh` 5 to 6, `codeo.1` 9 to 11, `codeo-sandbox.sh` 1 to 2.
- Tests: new `tests/owner.test.sh`; changed `cmd-mode`, `host-launch`, `codeo-command`, `sandbox`, `close-removal`, `cleanup-skill`, `containers`.

**Documentation moved:** `.devcontainer/README.md`, `.devcontainer/codeo.1` (and its embedded copy in `codeo`), `.sbx/README.md`, `docs/troubleshooting.md`, `changelog.d/199.md`.

**Deviations from the plan:**
- Ruling 6: `--rebuild` checks the volume before `rm -f`, not after, so a refused volume leaves the old container (the plan's Task 2 order was wrong).
- Task 9 is not done (see Notes): the role check refused `/codeo:issue` here. C9, C10 and C14 stay unfiled.
- Task 10: the whole suite is not run here; it is `/codeo:qc`'s. Run here: `shellcheck` on the four scripts (no warning-level finding on a changed line), `bash scripts/containers.sh --check` (ok), the configured build, and each task's own suites.
- A legacy `--rebuild` keeps the old name and adds the labels (the plan said "re-created with labels"); the README says so.
- The final review's fix wave also made the CLI's `repo_id` follow `CODEO_REPO_URL` as the launcher's does, and declined to run `check_name` before the start script (it reads the lock the start script creates).

**Footprint gap:** the work also edited `tests/cleanup-skill.test.sh` (matches `tests/*-skill.test.sh`, so it is under the exclusive resource `skill:cleanup`), `tests/host-launch.test.sh` and `tests/containers.test.sh`, none of which `plan.md`'s footprint lists. No lease or other workflow was in flight on them (`inflight.sh` showed #267 only, for the paths already named). The plan dossier is `/codeo:plan`'s file, so it is not amended here.

**Filed:** none (see Notes).

**Open for the engineer:** file C9, C10 and C14 from the home checkout; #267 overlap: whoever merges second rebases and re-runs `--stamp`.

### Round 2 — 2026-12-04

(send-back from qc.md round 1)

Step 2a: `sync-main.sh` printed `the branch already contains origin/main`; `overlap.sh 199` printed nothing new (Q1 of `qc.md` answered *proceed and coordinate*).

**Built** (the four blocking findings of `qc.md` round 1, each checked against the code before work began; commit `3c81839`):
- F1: the launcher's `container_state` answers "missing" only when `docker inspect` fails and a succeeding `docker ps -a` lacks the exact name, and `check_volume` only when `docker volume inspect` fails and a succeeding `docker volume ls` lacks the exact name; any other failure dies with `could not read ...; nothing was touched`. Tests in `tests/owner.test.sh` for a failing inspect, with the listing working and failing, assert exit 1 and no run, rm, start or volume create.
- F2: the sandbox's `track_confirm` matches both `codeo-<owner>-<N>` and `codeo-<N>`; the owner helpers are the launcher's, pinned byte-identical by `helper_parity`.
- F3 and F12: the cleanup fallback reads `codeo.owner` and `codeo.repo` before `docker start`, fetches the pull-request heads after `fetch --prune`, applies the detached-HEAD rule, stops the container again when it stops after starting it, and says `<you>` is the lowercase slug of the login or `CODEO_OWNER`.
- F7: the sandbox's `repo_matches` compares the clone's origin with `CODEO_REPO_URL` normalised by the same rule when it is set, else `github.com/<slug>`; the refusal prints only normalised host and path.
- Taken with them: F6 (the README, troubleshooting and changelog limit the "told apart by the raw label" claim to the container and `/workspaces` volume; the credential volumes are shared by owners with the same slug) and F13 (a legacy container re-created with `--rebuild` moves to the per-owner credential volumes).
- Templates restamped once: `codeo-container.sh` 6 to 7, `codeo-sandbox.sh` 2 to 3. `tests/cmd-mode.test.sh` call lists follow the two extra read calls.

**Documentation moved:** `.devcontainer/README.md`, `.sbx/README.md`, `docs/troubleshooting.md`, `changelog.d/199.md`.

**Build:** the `shell` suite's build is `true`: exit 0. `bash scripts/containers.sh --check`: every file `ok`. The whole suite is `/codeo:qc`'s.

**Not taken (routed by `qc.md`, recorded under Notes or left to `/codeo:triage`):** F4, F5 and F15 are the plan's decisions; F8-F11 and F14 are non-blocking and deferred.

**Deviations:** none from the plan. F1's fail-closed check uses a pure-bash match against the listing, because the launcher's tests run with a stub `docker` on `PATH` and no `grep`.

### Round 3 — 2026-12-04

(send-back from qc.md round 2)

Step 2a: `sync-main.sh` printed `the branch already contains origin/main`; `overlap.sh 199` printed nothing new.

**Built** (the three blocking findings of `qc.md` round 2, each checked against the code before work began; commit `e931e82`):
- F18: the sandbox script lists `CODEO_OWNER` in its header comment and its `--help` ENVIRONMENT section, which is what `script-help.test.sh` `case_every_variable_is_documented` requires. Round 2 had added the owner helper to that script without documenting the variable.
- F19: the help and pages name the owner form where they named the bare container. `codeo issue --help` and `codeo go --help` name `<codename>-<owner>-<N>` (or the legacy name for a container made before owners); `codeo rm --help` lists the ownership refusal under exit status 1. `.devcontainer/README.md` names `codeo-git-<owner>` on the command-line route (`codeo-git` on the VS Code route) and the owner-named container on the host. `.sbx/README.md` names the owner-named and legacy containers the host CLI looks up, and quotes the sandbox refusal as the code prints it (`does not hold github.com/<owner>/<name> (its origin is <origin>): ...`), with `CODEO_REPO_URL` replacing the project's repository in the comparison.
- F20: the cleanup fallback stops on "a non-zero exit" only (fetch's progress lines on stderr are normal output), says a leading or trailing `-` of the slug is dropped and only ASCII `a-z` and `0-9` count, and checks that `/workspaces` is the volume `NAME` before it vouches for `docker volume rm NAME`. `tests/close-removal.test.sh` pins each in both overlay files and before `docker rm -f`.
- Templates restamped: `codeo` 21 to 24 (three stamps, because a comment the edit introduced ran past 120 columns and `codeo-command` flagged it) and `codeo-sandbox.sh` 3 to 4.

**Documentation moved:** `.devcontainer/README.md`, `.sbx/README.md` (and the help text inside `codeo` and the sandbox script).

**Build:** the `shell` suite's build is `true`: exit 0. `bash scripts/containers.sh --check`: every file `ok`. The whole suite is `/codeo:qc`'s.

**Not taken:** F17 is the plan's decision and F21-F26 are non-blocking; they stay in `qc.md` for `/codeo:triage`. The task review's one Minor (the fallback's "stop and remove nothing else if /workspaces is another volume" can be read as leaving the container removal allowed; `codeo rm` keeps the volume and still removes the container, while the fallback refuses everything, which is the safe direction) is recorded here and not changed.

**Deviations:** none from the plan.

## Log

- 2026-12-04 — implemented: 15 commits (4f8b35a..4ff0512) · Task 9 not done (role check) · cost: codeo 1.0.14 · 105m · sonnet-5-5 2M in + 63.2M cached / 336k out
- 2026-12-04 — round 2 (send-back from qc round 1): F1, F2, F3, F7 fixed, 1 commit (3c81839) · cost: 8m · sonnet-5-5 231k in + 7.6M cached / 44k out
- 2026-12-04 — round 3 (send-back from qc round 2): F18, F19, F20 fixed, 1 commit (e931e82) · cost: 18m · sonnet-5-5 138k in + 5.6M cached / 26k out
