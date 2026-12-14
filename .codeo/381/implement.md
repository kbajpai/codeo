# Issue #381 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/381 |
| Branch | `fix/381-preserve-docker-desktop-cli-plugins` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Round 2 (send-back from qc.md round 1): Tasks 1-4 of `docs/plans/2026-12-14-docker-config-auths-381.md` are built, reviewed and committed (`17ff448`, `62dd50c`, `d8b7bf2`, `e674bd2`, final-review fixes `2e917ae`). The whole-change proof: `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0; `bash tests/run.sh` passes 129 of 130 files (`wiki-fingerprint.test.sh` fails on a wall-clock bound under the parallel run and passes alone). The build (`true`) exits 0. Task 5, `bash tests/serve-live.sh` on the engineer\'s Mac, is not done and is the engineer\'s. Q1 (an overlap with #379 that appeared at the end of the round) is open; the round\'s `## Outcome` waits for it.

## Questions

### Q1 — Overlap with #379: proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh 381` printed, at the end of round 2:

- `379	docs/setting-up.md`
- `379	docs/troubleshooting.md`
- `379	glob:docs/setting-up.md`
- `379	glob:docs/troubleshooting.md`

#379 (`feat/379-make-codeo-open-attach-vs`, assignee kbajpai, step: qc, working) and this branch both change those two pages. #379's own footprint already records `beside #381 — docs/setting-up.md, docs/troubleshooting.md`; this dossier does not. Whichever merges second merges the other's edits to the same pages (and re-counts `docs/troubleshooting.md`'s `During a workflow (N entries)`). `main` also gained #367 (`.devcontainer/codeo-serve.sh` and `.devcontainer/codeo`) after this round began, which `/codeo:qc`'s sync will merge into this branch.
**Options:** proceed and coordinate · sequence after #379 · re-scope. **Recommended:** proceed and coordinate (the edits are to different entries; the second to merge re-counts and re-stamps).

**Answer:**


## Notes

- 2026-12-14 — `sync-main.sh`: the branch already contained `origin/main` (508162f); `overlap.sh 381` printed nothing at the start and at the end; `main` had not moved by the end of the round. No shared environment is configured: no lease, no deploy.
- 2026-12-14 — no `agy tests` cue, so step 4a did not run.

## Outcome

**Built** (one commit per task, each task through its own review; the ledger of fix rounds is below):
- Task 1 (`db05946`): `write_conf` writes `docker-config/config.json` on macOS as `{}`, or `{"cliPluginsExtraDirs":[…]}` for the candidates that exist (`~/.docker/cli-plugins`, Docker Desktop's `cli-plugins` in `/Applications` or `~/Applications`, Homebrew's `/opt/homebrew/lib/docker/cli-plugins`); never a `credsStore`; an unrecordable path is skipped with a warning; `install` and `authorize` both write it. Seam: `CODEO_HOST_ROOT` (undocumented, allow-listed).
- Task 2 (`cbc5158`, fix round `821d4c9`): `codeo serve check` runs `docker info`, and on macOS `docker buildx version`, under `serve.conf`'s `path=` plus `/usr/bin:/bin:/usr/sbin:/sbin`, its `docker_host=` and `docker_config=`, bounded by `timeout`/`gtimeout` 20 s, for controllers and workers; failure lines name `codeo serve install` or the worker's `uninstall`/`remove`/`add` sequence. Round 1 made a recorded `path=`/`docker_host=`/`docker_config=` the service refuses a reported failure (`docker: serve.conf has a bad <key>; <fix>`).
- Task 3 (`df6beb1`): on macOS `check` fails unless gh's `hosts.yml` holds an `oauth_token:`; never calls `gh`; a terminal `GH_TOKEN` does not count; controllers and workers.
- Task 4 (`42cb928`): `tests/serve-live.sh` gains a macOS block: config has no `credsStore` and lists `~/.docker/cli-plugins`, `docker buildx version` under the service's config, a public build with stand-in credential helpers that must never run, and the three `check` lines.
- Task 5 (`c57c565`, polish `df2c6ed`): the documentation below.
- Suite-level fix (`3946b90`): `CODEO_HOST_ROOT` row in `tests/env-allow.tsv`; system directories moved out of PATH lines in `tests/serve.test.sh` (`tests/system-path.test.sh`).
- Final-review fix wave (`4f64063`): `service_docker` also drops the terminal's `DOCKER_CONTEXT`, `DOCKER_TLS_VERIFY` and `DOCKER_CERT_PATH` (new case, new `docker_env2` stub line); the live probe stubs `docker-credential-osxkeychain` as well as `docker-credential-desktop` and builds with `--pull --no-cache`.

**Documentation changed:** `.devcontainer/README.md` (*The keychain over SSH on macOS*, step 6 of *Starting an issue's container from the home container*, *Per platform → macOS*), `docs/troubleshooting.md` (the owner entry, one new entry; *During a workflow* now counts 44), `docs/setting-up.md` (what `serve check` prints), `changelog.d/381.md`.

**Build result:** the `shell` suite's `build` is `true`: exit 0. Not graded here: that is `/codeo:qc`'s. For the record, the implementers and the closing check ran the plan's whole-change proof on the final tree: `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0, and `bash tests/run.sh` passed 129 of 130 files; `wiki-fingerprint.test.sh` failed once under the parallel run on a wall-clock bound (`fast: want [yes] got [no]`) and passes alone; this branch changes none of the code it covers.

**Deviations from the plan, and why:**
- `tests/env-allow.tsv` was changed and is not in the plan's footprint `files:` (`tests/env-docs.test.sh` fails a read variable that is neither documented nor allow-listed, and `CODEO_HOST_ROOT` is a test seam). `plan.md` is `/codeo:plan`'s file and was not edited: `qc-verdict` may flag it; add the path to the footprint if it does.
- The plan lists no `docker: serve.conf has a bad <key>; <fix>` line; the code prints it (review of Task 2: a silently ignored invalid recorded value could let `check` pass for a service that refuses every request); it is documented in `docs/troubleshooting.md`.
- Tests: existing fixtures changed only where the plan said (`worker_fixture` records `path=$scratch/bin`; the installed-controller exact output gains `docker: answers`); additionally the stub gained `docker_env2`, and `t_start_runs_only_container_issue`'s allow-list grep gained `-e '^docker_env2 '` for that line.

**Open for the engineer:** Task 6, `bash tests/serve-live.sh` on the Mac (Docker Desktop running, `gh auth login --insecure-storage`, `sshd` on, the home image built, a checkout of this branch); the README's *Per platform → macOS* sentence on what `serve-live.sh` has run on is updated from that run, in its own commit. Acceptance criterion 2 (`docker build` never calls `docker-credential-desktop`, `buildx` stays discoverable) is provable only there.

**Deferred minors** (reviewers' Minor findings, not fixed): Task 1: five cases each repeat `rm -rf "$scratch/hhome" "$scratch/root" "$scratch/h h"`; Task 2: the worker `<fix>` text is asserted only when the host has no system `docker`, a docker exiting 127 reads as not found, `service_path`/`service_docker` still drop an invalid value silently (guarded by `check_docker`), no test pins the worker fix string for a bad recorded value; Task 3: `gh_token_fixture ""` then deleting `hosts.yml` is roundabout, an early failing case skips the `rm` of the `uname`/`buildx_rc` stubs; `check_gh_token` accepts a token for any host and honours the terminal's `GH_CONFIG_DIR`/`XDG_CONFIG_HOME` (a heuristic the plan accepts); Task 4: dangling build cache is not pruned. No `Ruling:` was needed.

## Log

- 2026-12-14 — implemented: Tasks 1-5 (Task 6 is the engineer's, on a Mac) · cost: codeo 1.1.1 · 118m · sonnet-5-5 995k in + 36.8M cached / 147k out · time: model 80m40s · tools 5m22s · network 0m00s · engineer 32m16s · idle 0m00s · wall 118m18s · on linux-x86_64
- 2026-12-14 — round 2 built; Q1 raised (overlap with #379) · cost: codeo 1.1.1 · 59m · sonnet-5-5 686k in + 25.5M cached / 93k out · time: model 54m18s · tools 3m52s · network 0m00s · engineer 1m03s · idle 0m00s · wall 59m13s · on linux-x86_64
