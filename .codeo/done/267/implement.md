# Issue #267 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/267 |
| Branch | `feat/267-host-service-that-starts-issue` |
| Updated | 2026-12-04 |

## Where this stands

Round 7 is finished: the setup order and the host-script refresh are fixed (QC F35, F36), `codeo serve check` reports the home container's mount (F43), and F37 to F40 are fixed. The build passes and the whole suite passes. Next: `/codeo:qc`.

## Questions

### Q1 — #199 now lists paths this plan also edits: proceed and coordinate, sequence after it, or re-scope?

**Why it matters:** when #267's plan was written, #199 had no footprint, so plan Q4 settled "proceed and coordinate" without seeing it. #199 (branch `feat/199-give-containers-sandboxes-volumes-owner`, assignee kbajpai, step `plan`, working, no changed files yet) now declares the same paths and says `beside #267` itself (its Q7), so both plans already expect to proceed side by side. The overlap is on these printed items, each shared with #267: `glob:.devcontainer/README.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo-container.sh`, `glob:.devcontainer/codeo.1`, `glob:docs/troubleshooting.md`, `glob:templates/containers.manifest`, `glob:templates/containers/.codeo/overlays/cleanup.md`, `glob:templates/containers/.devcontainer/**`, `glob:templates/containers/.sbx/**` and `glob:tests/codeo-command.test.sh`. #199 renames containers, volumes and images, which this plan's `serve_name` and `docker run` edit touch. No exclusive resource is involved. Proceeding means whichever branch merges second rebases, re-runs `bash scripts/containers.sh --stamp` for the manifest, and follows #199's naming in `serve_name`.

**Options:** *proceed and coordinate* (recommended) · *sequence after #199* · *re-scope*.

**Answer:**
Proceed and coordinate (engineer, 2026-12-04: "Proceed & Coordinate"). Whichever branch merges second rebases, re-runs `bash scripts/containers.sh --stamp`, and follows #199's naming in `serve_name`.

### Q2 — Six more paths now overlap #199: proceed and coordinate, sequence after it, or re-scope?

**Why it matters:** Q1 settled the ten paths known when this step started. Building the plan turned up work the plan did not list, and `overlap.sh` now also prints six paths that #199 (branch `feat/199-give-containers-sandboxes-volumes-owner`, assignee kbajpai, step `plan`) declares: `glob:templates/containers/.devcontainer/Dockerfile`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo-container.sh`, `glob:templates/containers/.devcontainer/codeo-serve.sh`, `glob:templates/containers/.devcontainer/codeo.1` and `glob:tests/cmd-mode.test.sh`. The cause is that every change to a managed container file also has to be made in its template, and `tests/cmd-mode.test.sh` compares the exact home `docker run` line. #199 renames containers and volumes in the same files, so the second branch to merge rebases these files and re-runs `bash scripts/containers.sh --stamp`. No exclusive resource is involved. This branch has finished all ten tasks; nothing else is blocked on the answer.

**Options:** *proceed and coordinate* (recommended, as for Q1) · *sequence after #199* · *re-scope*.

**Answer:**
Proceed and coordinate (engineer, 2026-12-04: "Go with your picks"). Same rebase-and-restamp rule as Q1.

### Q3 — Three more paths overlap #199: proceed and coordinate, sequence after it, or re-scope?

**Why it matters:** `overlap.sh` printed three more paths when this step resumed. #199 (branch `feat/199-give-containers-sandboxes-volumes-owner`, assignee kbajpai, step `plan`) declares `glob:templates/containers/.sbx/codeo-sandbox.sh`, `glob:tests/containers.test.sh` and `glob:tests/host-launch.test.sh`, and this branch edits the last two (the manifest count test, and the host-launch tests for the service). It is the same situation as Q1 and Q2: #199 renames, this branch adds, and whichever merges second rebases and re-runs `bash scripts/containers.sh --stamp`. No exclusive resource is involved, and all ten tasks are already built.

**Options:** *proceed and coordinate* (recommended) · *sequence after #199* · *re-scope*.

**Answer:**
Proceed and coordinate (engineer, 2026-12-04: "Proceed & Coordinate"). The second branch to merge rebases and re-runs `bash scripts/containers.sh --stamp`.

## Outcome

### Round 1

**Plan:** `docs/plans/2026-12-04-host-launch-service-267.md`. All ten tasks are done and each passed its review. The final whole-branch review found one bug, fixed in a single wave and re-reviewed clean.

**Built:**
- `.devcontainer/codeo-serve.sh`: the forced-command request handler (`start <N> <branch>`, `status <N>`, `ping`) and `install`, `uninstall`, `check`. Linux only.
- `.devcontainer/scripts/home-launch.sh`: the home-container client (exit 0 started, 1 refused or failed, 3 no service).
- `codeo home` mounts the read-only `codeo-serve` volume and `host.docker.internal` for the home container only; the image gains `openssh-client`; `devcontainer.json` is unchanged.
- `codeo serve install|uninstall|check` with help, completions and man page.
- The init overlay tries the service first and falls back to the manual commands.
- `tests/serve.test.sh`, `tests/home-launch.test.sh`, extensions to the host-launch, overlay, command, completion, help and man-page tests, and `tests/serve-live.sh` for the engineer's host.
- Final-review fix: the container script now runs with the service's own `CODEO_REPO_URL` and a scrubbed `CODEO_*` environment, git runs with `GIT_TERMINAL_PROMPT=0` and a 60-second timeout, and a test covers each.

**Documentation changed:** `.devcontainer/README.md` (new section "Starting an issue's container from the home container", including the Linux-only scope, VS Code attach steps, what a stolen key can do and the PATH note), `docs/first-workflow.md`, `docs/troubleshooting.md`, `docs/updating.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/release-checklist.md`, `changelog.d/267.md`, and the man page.

**Build:** `bash scripts/containers.sh --check` exits 0 and the `shell` suite's `build` (`true`) exits 0. As a deviation from this step's build-only rule, the whole suite was also run (`bash tests/run.sh`, exit 0, after the final fix wave) because the final review depended on it. `/codeo:qc` still grades it.

**Overlap with #199:** Q1, Q2 and Q3 are answered "proceed and coordinate". Whichever branch merges second rebases, re-runs `bash scripts/containers.sh --stamp`, and follows #199's naming in `serve_name`.

**Deviations from the plan, and why:**
- The plan's footprint predates the work. These paths are changed but not listed: `docs/updating.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/release-checklist.md`, `scripts/containers.sh`, `tools/release.sh`, `tests/release.test.sh`, `tests/containers.test.sh`, `tests/cmd-mode.test.sh`, `tests/manpage.test.sh`, `examples/csharp-angular/.devcontainer/Dockerfile`. `overlap.sh --outside 267` printed nothing, but the plan's footprint should be amended before `/codeo:qc`.
- `codeo-serve.sh` and `home-launch.sh` are managed, templated files under `templates/containers/**`, stamped in `templates/containers.manifest`; `codeo-serve.sh` is covered by the release checksums. Every change to a managed file is also made in its template.
- `tests/cmd-mode.test.sh` has the expected home `docker run` line updated, and the home-only extra arguments avoid the literal `=(` that cmd-mode forbids.
- Stale script lists and a wrong "refused" wording in the docs were corrected in the same pass.

**Not done here:** Task 10 Step 2 is the engineer's: `bash tests/serve-live.sh` on a Linux host with Docker and `sshd`, then a real `/codeo:init` and a VS Code attach.

**Deferred minors, not fixed:** a tab is refused as a control character; the port regex admits values above 65535; `drop_line` is not atomic; `serve.conf` is rewritten on every install; the overlay says exit 1 always prints a `serve:` line though a malformed `client.conf` prints `home-launch: refused:`; the overlay tests assert substrings only; `docs/setting-up.md` says "five scripts" where `docs/updating.md` lists seven files.

### Round 2

(send-back from qc.md round 1)

**Findings checked against the code, all held:** F1, F2, F3, F6 and F10 were read in the code before any change (`cmd_uninstall` really runs `docker volume rm` while `codeo-home` mounts the volume; `cmd_check` really tests only three files; both overlay copies really said "refused" and "resume"). F4 (no `from=` restriction) is not a defect: the code does what the approved plan chose (the key authenticates the caller), so it is left for the engineer as a hardening question. F5 is the plan's footprint gap, which this step cannot edit. F7, F8 and F9 are non-blocking and were left, as QC allowed.

**Fixed (commit `e52193d`):**
- F1: `codeo serve uninstall` no longer fails when the home container still uses the volume. It drops the key line, removes `serve.conf`, tries `docker volume rm`, and when that is refused empties the volume with a constant `rm -f` of `id_ed25519`, `known_hosts` and `client.conf` run by the same kind of fixed `docker run` that install uses (no request or environment words in it), then prints that the volume is removed with the home container. If emptying fails too it stops and says the key may remain. Three new cases in `tests/serve.test.sh`: refused and emptied, removed when unused, both fail. The first and third failed before the fix (`rc=1 err=serve: could not remove the volume codeo-serve`, no emptying run, `serve.conf` still present).
- F2: `check` is described as reporting what is installed and not contacting `sshd`, in the `codeo serve` help, the man page, its embedded copy and the README setup step.
- F3: both init overlay copies now say an existing container fails the start and is removed with `codeo rm <N>` or entered, and `tests/init-overlay.test.sh` asserts the wording.
- F6: the help, man page and README say exactly what `uninstall` removes.
- F10: the `codeo-serve.sh` header comment limits the "runs no git" claim to a malformed request.
- The templates for `codeo-serve.sh`, `codeo`, `codeo.1` and the overlay carry the same changes; stamps and the manifest were regenerated with `scripts/containers.sh`.

**Documentation changed:** `.devcontainer/README.md`, `.devcontainer/codeo` (help and embedded man page), `.devcontainer/codeo.1`, `.codeo/overlays/init.md` and its template.

**Build:** `bash scripts/containers.sh --check` exits 0 and the `shell` suite's `build` (`true`) exits 0. The fix agent's whole suite after the change ended `all cases passed`, exit 0; a scoped review of the fix diff found all five fixes addressed and nothing broken.

**Deviations and notes:** `tests/serve-live.sh` is unchanged: it uninstalls only an install it made itself, and it never starts the home container, so the in-use volume path is covered by the stubbed tests and is the engineer's to see on the host. `docs/plans/2026-12-04-host-launch-service-267.md` lines 108 and 110 still say uninstall "removes the line and `docker volume rm`"; the plan is not edited here. The footprint gap noted in round 1 stands (F5), and Task 10 Step 2 (`bash tests/serve-live.sh` on a Linux host, then a real `/codeo:init` and a VS Code attach) is still the engineer's.

### Round 3

(send-back from qc.md round 2)

**Findings checked against the code, all held:** F11 (`request` read `serve.conf` from `${CODEO_SERVE_HOME:-${CODEO_HOME:-$HOME/codeo}}`, and `sshd` runs the forced command without `CODEO_HOME`), F12 (`our_line` compared only the ending of the command, not the script path), F13 (`scripts/containers.sh` lists the Dockerfile as a seed, written only when absent, so the changelog's "gains `openssh-client`" is untrue for an existing project) and F14 (`do_start` piped the container script through `tee` to the client, so a lost client could end the start). F4, F6, F9, F15 and F16 were non-blocking and cheap, so they were fixed in the same round. F5 (the plan's footprint) stays with `/codeo:plan`.

**Fixed (commit `18c986a`):**
- F11: install bakes the serve home into the forced command (`command="CODEO_SERVE_HOME=<dir> bash <script> request"`, the directory validated like the script path), so a non-default `CODEO_HOME` works under `sshd`.
- F12: `our_line` matches the exact forced command of this script and this serve home in `has_line`, `drop_line` and the install branch, so two projects on one host keep each other's lines.
- F13: the changelog, the README setup steps and `docs/troubleshooting.md` say a project that already has its Dockerfile adds `openssh-client` to its apt line and commits it before `codeo home --rebuild`.
- F14: `do_start` writes the container script's output to its log only and relays it with `tail -f --pid`, ignores HUP and PIPE, takes the status from the container script and keeps polling the lock, so a lost client does not stop the start. The init overlay (project and template) says to run `home-launch.sh start` with the longest tool timeout and, after a cut-off, to run `status <N>` and treat `running lock taken` as started.
- F4: the README's stolen-key paragraph says the key line has no source-address restriction.
- F6: the emptied-volume message and the README say to run `docker volume rm codeo-serve` after removing the home container.
- F9: the overlay says exit 1 printed "the reason line" (`serve:` or `home-launch:`); the README's usage sentence is corrected.
- F15: `check` and the install shortcut treat a volume without `client.conf` and the key as missing.
- F16: `drop_line` writes a temporary file beside `authorized_keys` and moves it over, keeping mode 600; `uninstall` says when `docker` is not found.
- New tests in `tests/serve.test.sh` and `tests/init-overlay.test.sh`; each of F11, F12 and F14 failed before its fix and passes after.

**Documentation changed:** `.devcontainer/README.md`, `changelog.d/267.md`, `docs/troubleshooting.md`, `.codeo/overlays/init.md` and its template.

**Build:** `bash scripts/containers.sh --check` exits 0 and the `shell` suite's `build` (`true`) exits 0. The fix agent's whole suite after the change ended `all cases passed`, exit 0, and a scoped review found every fix addressed with no blocking breakage.

**Deviations and notes:**
- An `authorized_keys` line written by an earlier build of install no longer matches `our_line`: install adds a new line and uninstall leaves the old one. The branch is unreleased, so this matters only on a host that already ran the old install, where the old line is deleted by hand.
- Two clones of the same project on one host share the volume `codeo-serve`, and a second install regenerates the key on it, so the first clone's line stops working. Different projects have separate volumes. Not changed here.
- The README names no command that refreshes the Dockerfile, because the managed-files refresh never rewrites it.
- `tests/serve-live.sh` is unchanged. The footprint gap (F5) and Task 10 Step 2 (`bash tests/serve-live.sh` on a Linux host, then a real `/codeo:init` and a VS Code attach) remain open for the engineer.

### Round 4

(send-back from qc.md round 3)

**Finding checked:** F17 held. `sync-main.sh` exited 2 with conflicts in eight files after #199 merged to `main` (`bc6709b`), the workflow this branch agreed to proceed beside (Q1 to Q3).

**Merge (commit `e190038`)**, each file resolved against both changes:
- `.devcontainer/codeo-container.sh` and its template: took #199's body and re-added the home-only serve volume mount (`:ro`) and `--add-host`, keyed on the home container kind, because the old check on the name `codeo-home` no longer matches the owner-based home name.
- `.devcontainer/codeo` and its template: only the stamp line conflicted; took main's, and `--stamp` renumbered it.
- `templates/containers.manifest`: took main's side and regenerated it with `bash scripts/containers.sh --stamp`, `--force` and `--check`.
- `.devcontainer/README.md`: kept #199's removal text for `codeo-<owner>-<N>` and the "removal needs the host" sentence; the serve section uses the owner names.
- `docs/troubleshooting.md`: both sides' entries kept (the group count follows).
- `tests/cmd-mode.test.sh`: took #199's expected docker calls and added the serve volume and add-host flags to the home `run` line.
- `also changed on main` (#199): `.codeo/done/199/*`, `.codeo/overlays/cleanup.md`, `.devcontainer/codeo.1`, `.sbx/README.md`, `.sbx/codeo-sandbox.sh`, `changelog.d/199.md`, `docs/plans/2026-12-04-container-owners-199.md` and the templates; this branch's work was rechecked against them.

**Naming follows #199, as Q1 agreed:**
- `serve_name` in `codeo-serve.sh` is `codeo-<owner-slug>-<N>`, mirroring #199's `owner_raw` and `owner_slug` with "keep in step" comments (no sourcing, no eval). The owner is `CODEO_OWNER`, else `owner=` in `serve.conf`, else `id -un`; `install` writes `owner=`, and `do_start` passes `CODEO_OWNER` to the container script, so both sides name the same container.
- The serve volume is `codeo-serve-<slug>` and the home image `codeo-dev:codeo-<slug>-home`, for install, uninstall and check.
- `lock_taken` reads the lock under the clone folder `codeo-<N>`, which #199 keeps.
- The init overlay and its template, `changelog.d/267.md`, the serve, host-launch and cmd-mode tests and `tests/serve-live.sh` use the owner names; `serve.test.sh` gained owner cases. A scoped review found `serve_name` byte-for-byte consistent with the container script and no naming mismatch.
- The `codeo serve` help and man page name the volume `codeo-serve-<owner>` (commit `78eb9d6`); the live check uses the owner names (commit `b2c38a1`).

**Documentation changed:** `.devcontainer/README.md`, `docs/troubleshooting.md`, `changelog.d/267.md`, `.devcontainer/codeo` (help and embedded man page), `.devcontainer/codeo.1`, the init overlay and its template.

**Build:** `bash scripts/containers.sh --check` exits 0 and the `shell` suite's `build` (`true`) exits 0. As in earlier rounds the whole suite was also run on the merged tree (`bash tests/run.sh`, `all cases passed`, exit 0); `/codeo:qc` still grades it.

**Deviations and notes:**
- An existing install made before the merge has an old `codeo-serve` volume and no `owner=` in `serve.conf`; `codeo serve install` is run again, and the old volume is removed by hand. A home container opened through VS Code has no owner and no serve volume, so it is started with `codeo home`. A pre-owner container `codeo-<N>` is reported "missing" by `status`.
- `docs/quickstart.md` and `docs/dev-environment-sbx-evaluation.md` still say `codeo-home` and `codeo-<N>`; #199 left them so, and so does this branch.
- Open for the engineer: the plan's footprint gap (QC F5), and Task 10 Step 2 (`bash tests/serve-live.sh` on a Linux host, then a real `/codeo:init` and a VS Code attach).

### Round 5

(send-back from qc.md round 4)

**Findings checked against the code:** F18 held (`templates/containers/.devcontainer/codeo-container.sh:510` named the volume `codeo-serve-$slug` while the template's `codeo-serve.sh` and help use the codename). F19, F21 and F24 held. F20, F22, F23 and F25 are non-blocking and are not done here.

**Fixed:**
- F18 (`3c80b40`): the template mounts `@CODENAME@-serve-$slug`; the project copy renders to the same `codeo-serve-` name. The leak scan in `tests/containers.test.sh` now flags `serve-` names, and it failed on the old template (`codeo's names remain: .../leakscan/.devcontainer/codeo-container.sh:510`) before the fix.
- F19 (`562b779`, `e23af40`): the init overlay no longer cites a README section that rendered projects lack; the attach steps are in the overlay text itself, in the template and in codeo's own copy (the two must stay equal), and `tests/init-overlay.test.sh` follows.
- F21 (`07f7a2b`): `CODEO_SERVE_LOCK_TRIES` and `CODEO_SERVE_LOCK_SLEEP` must match `^[0-9]+$` (read base 10) or fall back to 30 and 2; a request takes its owner from `owner=` in `serve.conf` only, not from the environment. New tests cover a command-bearing value and an exported `CODEO_OWNER`; the serve suite fails against the old script.
- F24 (`a5cb460`): the README and the troubleshooting entry say the start needs `gh` authentication under `sshd`.

**Documentation changed:** `.devcontainer/README.md`, `docs/troubleshooting.md`, the init overlay and its template.

**Build:** `bash scripts/containers.sh --check` exits 0 and the `shell` suite's `build` (`true`) exits 0. The whole suite also passed on this tree (`all cases passed`; log `/tmp/claude-1000/s/116096297269/scratchpad/r5-suite.log`); `/codeo:qc` grades it. `sync-main.sh` reported the branch already contains `origin/main`; `overlap.sh 267` printed nothing.

**Deviations and notes:**
- F20 (`drop_line` mode and symlink), F22 (network failure reported as "not on origin"), F23 (ssh exit 255 hides its cause) and F25 (two installs sharing a volume) are left for a later change; each is recorded in `qc.md` round 4 as non-blocking.
- Still open for the engineer: the plan's footprint gap (QC F5), and `bash tests/serve-live.sh` on a Linux host, then a real `/codeo:init` and a VS Code attach.

### Round 6

(send-back from qc.md round 5)

**Findings checked against the code:** F26 held (`init_names` in `codeo-serve.sh` only ever set the owner-named image, while `resolve_name` in `codeo-container.sh` keeps a legacy `codeo-home` and its image). F27 held (the init overlay is a seed, so `--force` leaves an adopted project's copy alone). F28 held (`gh auth login --help` lists `--insecure-storage` for plain-text storage). F30, F32, F33 and F29 held.

**Fixed:**
- F26 (`5687716`): `choose_image` in `codeo-serve.sh` and its template picks the owner-named home image, else the one a legacy `codeo-home` runs from (`codeo-dev:codeo-home`); `install`, `check` and `uninstall`'s emptying call it, and the failure message names both images. `t_install_and_check_use_the_legacy_home_image` failed before the fix (`serve: the image codeo-dev:codeo-tester-home is missing; run codeo home first`) and passes after; `t_install_needs_home_image` still covers neither image present. The README setup steps say a legacy `codeo-home` was created without the serve mount and gets it through `codeo home --rebuild`, which keeps the name and the volumes.
- F27 (`e5add39`): the README (a new setup step), `changelog.d/267.md`, `docs/container-templates.md` and `docs/first-workflow.md` say the init overlay is a seed that an existing project updates by deleting it and re-rendering, or by copying the "Try the host service first" paragraph; without it `/codeo:init` prints the manual commands as before.
- F28 (`405d828`): the README and `docs/troubleshooting.md` say `gh auth login --insecure-storage`, why, and what it costs.
- F30 (`5b87e6f`): the init overlay (template and codeo's own copy, still equal) singles out `serve: failed: the container started but its lock was not taken`: attach, fix what the TODO lists and re-run the start script that retakes the lock; `tests/init-overlay.test.sh` checks it.
- F32, F33, F29 (`9cfce10`, `5fbb8e2`, `8884a4e`): the README lists the `git ls-remote`, `git init --bare` and depth-1 `git fetch` of the branch check and says to uninstall then install after a port or host-key change; `docs/updating.md` says `codeo update --version` fails for a release that predates `codeo-serve.sh`.

**Documentation changed:** `.devcontainer/README.md`, `docs/troubleshooting.md`, `changelog.d/267.md`, `docs/container-templates.md`, `docs/first-workflow.md`, `docs/updating.md`, the init overlay and its template.

**Build:** `bash scripts/containers.sh --check` exits 0 and the `shell` suite's `build` (`true`) exits 0. The whole suite also passed on this tree (`all cases passed`; log `/tmp/claude-1000/s/116096297269/scratchpad/r6-suite.log`); `/codeo:qc` grades it. `sync-main.sh` reported the branch already contains `origin/main`; `overlap.sh 267` printed nothing.

**Deviations and notes:**
- F20 (`drop_line` mode and symlink), F31 (concurrent starts for one issue) and the earlier F22, F23, F25 are left for a later change; each is recorded in `qc.md` as non-blocking.
- F34 (no automated test for a caller without the key) stays: it rests on sshd and `tests/serve-live.sh`.
- Still open for the engineer: the plan's footprint gap (QC F5), and `bash tests/serve-live.sh` on a Linux host, then a real `/codeo:init` and a VS Code attach.

### Round 7

(send-back from qc.md round 6)

**Findings checked against the code:** F35 held (a VS Code-made `codeo-home` has no `codeo-dev:` image, so `codeo serve install` in step 2 died before the rebuild in step 6). F36 held (`ensure_home` downloads only missing scripts, so an upgrader keeps an old `codeo-container.sh` and the rebuilt home container has no serve mount while `check` said present). F37, F38, F39, F40 held. F43 held and is the check that proves F36's remedy took.

**Fixed:**
- F37 (`00593b5`): on ssh exit 255 `home-launch.sh` prints ssh's last non-empty stderr line before `the host service did not answer`, and still exits 3; the stamp and manifest hash moved.
- F35 and F36, code (`14a6692`): the install error now says `run codeo home --rebuild first` (both copies of `codeo-serve.sh`); `codeo serve check` prints `home container <name>: mounts <volume>` or `does not mount <volume>; run codeo home --rebuild` (exit 1), or `home container: not found` (no failure), trying the owner-named home container and then the legacy `codeo-home`. Tests were written first and failed first; the legacy-image fallback tests are kept.
- F35 and F36, README (`4bf8921`): the setup is now `codeo update`, the Dockerfile edit, `codeo home --rebuild`, `codeo serve install`, `sshd`, `codeo serve check`, the seed-overlay update. No other page referred to the old step numbers.
- F38 (`a2490c7`), F39 (`9e5f58f`, `22.3 kB`, one decimal like the neighbouring lines), F40 (`43d62d1`): the line already ended with a full stop; the missing one was mid-bullet, before "Its text".

**Documentation changed:** `.devcontainer/README.md`, `docs/troubleshooting.md`, `docs/updating.md`, `changelog.d/267.md`.

**Build:** `bash scripts/containers.sh --check` exits 0 and the `shell` suite's `build` (`true`) exits 0. The whole suite also passed on this tree (`all cases passed`, exit 0).

**Deviations and notes:**
- F41 (WSL), F42 (timed-out start shows as missing), F44 (`status` blind to a legacy `codeo-<N>`) and F45 (`ensure_home` hard-fails without `codeo-serve.sh`) are not fixed: non-blocking, recorded in `qc.md`. F20, F22, F23, F25, F31, F34 stand as before.
- Still open for the engineer: the plan's footprint gap (QC F5), and `bash tests/serve-live.sh` on a Linux host, then a real `/codeo:init` and a VS Code attach.

## Log

- 2026-12-04 — Q1 raised (overlap with #199) · cost: codeo 1.0.14 · 0m · sonnet-5-5 152k in + 527k cached / 3k out
- 2026-12-04 — Q1 answered; tasks 1-10 built, Q2 raised (more overlap with #199) · cost: codeo 1.0.14 · 89m · sonnet-5-5 1.6M in + 44M cached / 266k out
- 2026-12-04 — Q2 answered, Q3 raised (three more overlaps with #199) · cost: codeo 1.0.14 · 1m · sonnet-5-5 98k in + 708k cached / 4k out
- 2026-12-04 — Q3 answered; round 1 finished, handed to qc · cost: codeo 1.0.14 · 62m · sonnet-5-5 104k in + 2.1M cached / 8k out
- 2026-12-04 — round 2 (send-back from qc.md round 1): F1-F3, F6, F10 fixed, handed to qc · cost: codeo 1.0.14 · 10m · sonnet-5-5 152k in + 4.6M cached / 28k out
- 2026-12-04 — round 3 (send-back from qc.md round 2): F11-F14 and F4, F6, F9, F15, F16 fixed, handed to qc · cost: codeo 1.0.14 · 13m · sonnet-5-5 190k in + 6.1M cached / 43k out
- 2026-12-04 — round 4 (send-back from qc.md round 3): merged main (#199), serve names follow the owner scheme, handed to qc · cost: codeo 1.0.14 · 28m · sonnet-5-5 341k in + 11.7M cached / 51k out
- 2026-12-04 — round 5 (send-back from qc.md round 4): template names the serve volume with the codename, F19 F21 F24 fixed, handed to qc · cost: codeo 1.0.14 · 15m · sonnet-5-5 198k in + 2.6M cached / 17k out
- 2026-12-04 — round 6 (send-back from qc.md round 5): legacy home image, seed overlay docs, gh advice fixed, handed to qc · cost: codeo 1.0.14 · 9m · sonnet-5-5 112k in + 4M cached / 23k out
- 2026-12-05 — round 7 (send-back from qc.md round 6): setup order, host-script refresh, check mount line, F37-F40 fixed, handed to qc · cost: codeo 1.0.14 · 17m · sonnet-5-5 110k in + 2.9M cached / 14k out
