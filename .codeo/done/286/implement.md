# Issue #286 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/286 |
| Branch | `chore/286-release-v1-1-0-once` |
| Owner | kbajpai |
| Updated | 2026-12-06 |

## Where this stands

Part 1 (Tasks 1-8) is built and committed; the suite passes on the branch and on a scratch `prepare v1.1.0` commit. Part 2 (Tasks 9-13: release PR, `publish`, tag, Release, rebuild) runs after `/codeo:close` has merged this branch and is the engineer's.

## Questions

None.

## Notes

Promised later work, no issue number (collected by `/codeo:triage`; not filed now because Backlog and In progress are not clear):

- Document the sandbox name-check refusals (`.sbx/codeo-sandbox.sh:430-439`) in `docs/troubleshooting.md`.
- Add rows for `codeo-serve.sh` and `codeo-pool.sh` to the placeholder table in `docs/container-templates.md`, and mention the shell completions in `docs/installing.md`.
- `.codeo/overlays/cleanup.md` and its template seed still say the owner slug comes from `CODEO_OWNER`, which the scripts no longer read.
- `docs/release-checklist.md` lists nine covered files; the changelog fragment for #265 says six.
- `.devcontainer/README.md:140` shows sample output `building codeo-dev:codeo-home`, a bare name the code no longer builds.
- `docs/setting-up.md` step 3 lists only part of what `codeo serve check` reports (platform, recorded login, whether the home container mounts the volume).

## Outcome

Built Tasks 1-8 of `docs/plans/2026-12-06-release-v1-1-0-286.md`, on subagents (sonnet), with a whole-branch review at the end.

- `tests/host-launch.test.sh`: `t_readme_documents_the_pool` reads `CHANGELOG.md` when `changelog.d/268.md` is gone (60ee41a).
- `changelog.d/`: twelve fragments carry one identical `Config schema: 1 (adds the optional tools, plugin.sha and plugin.allow keys; …)` line (9c1f929).
- Documentation pages changed: README.md, docs/quickstart.md, container-templates.md, home-checkout.md, handoff.md, skills.md, setting-up.md, updating.md, troubleshooting.md (23 entries now), first-workflow.md, uninstalling.md (b944b59, 98de6a3, 41c3bba, d9d4038, 0462ba6, 864ab02).

**Build result:** the shell suite's `build` is `true`; `bash tests/run.sh` ends `all cases passed` on the branch tip, and on a scratch clone after `bash tools/release.sh prepare v1.1.0` (the case that failed on 8dfaa96 now passes; the changelog heading's schema line is the corrected one and `#268` is in `CHANGELOG.md`). QC grades the full suite; this is a build-level check only.

**Deviations from the plan:**
- `tests/readme.test.sh` (lines 39, 477, 481) pinned `24 written, 1 kept`; changed to `28 written, 1 kept` (d6b4062). The plan did not list it: a plan gap, the same kind of change as Task 1.
- `docs/skills.md` keeps the phrase "leftover `codeo-claim/<N>` and `codeo-live/<N>/<login>/<machine>` branches" that `tests/readme.test.sh:516` pins.
- `docs/setting-up.md`: the host-service text is a bold-lead block under "Running on the host", not a subsection, because the page guard allows no `###` there. `README.md` names no `codeo serve` command, so the Task 7 grep count for it stays 0; the paragraph links to the pages that do.
- Two stale `codeo-home` mentions in quickstart.md and home-checkout.md were fixed beyond the brief.
- The Task 4 sample is 29 lines (the old "27-line" was already wrong), and the page says so.
- Tasks 1 and 2, and 3 with 5, 4 with 6, were dispatched in parallel on disjoint files; Tasks 1-2 were checked by reading their diffs rather than a reviewer dispatch.
- The whole-branch review found one Important (a pool.conf sentence) and three Minor; the Important and the `intake:` prefix are fixed (864ab02); the other two are in Notes.

### Round 2 — 2026-12-06
(send-back from qc.md round 1)

All five findings checked against the code and held; none was disputed.

- F1 (blocking): `docs/updating.md` now says `--force` does not refresh the overlays under `.codeo/overlays/` (`init.md`, `cleanup.md` and `close.md` are all seeds) or the `openssh-client` line of the Dockerfile.
- F2 (blocking): `docs/troubleshooting.md` drops `hosts` from the commands that print `cannot tell who you are` with the `pool:` prefix (`cmd_hosts` never reads the login).
- F3: the "second `/codeo:init`" entry leads with the usual `claim: #<N> is claimed by <claimant> on <branch> since <date>` line from `claim.sh --claimed`, then the race-time `already claimed` refusal with exit 2.
- F4: the `lease steal` list reads "stops, among others, with".
- F5: the `tests/readme.test.sh:478` comment says 28 files written, the Dockerfile the kept one.

Edited directly, not dispatched: five one-line wording changes in files already in the footprint, each checked against the cited code.

Build: the `shell` suite's `build` (`true`) exit 0. For information only, `bash tests/run.sh` ended `all cases passed`.

### Round 3 — 2026-12-06
(send-back from qc.md round 2)

F6 (blocking) was checked against the code and held: `cmd_remove` calls `public_key`, which reads the key from the `codeo-serve-<owner>` volume that `serve uninstall` removes. F7 and F8 held as well. F9 to F11 were not sent here to fix, and are not touched.

- F6: `docs/uninstalling.md` lists the pool hosts before the host service, says to run `codeo serve remove <name>` before `codeo serve uninstall` and why, and tells the reader to delete `~/codeo` and the command only after those two steps.
- F7: `docs/home-checkout.md` says Host is `CODEO_TRACK_HOST`, else the `serve.conf` pool name (any name but `local`) for any row written on that machine, else the machine's host name.
- F8: the `tests/readme.test.sh:39` comment says `docs/setting-up.md` carries the count.

Left for the engineer: F11, the contradictory `Safe to bump mid-workflow:` headline that `changelog.sh` builds from `changelog.d/194.md`. It is a wording call about the release notes, so I did not edit the fragment.

Edited directly, not dispatched: three wording fixes in files already in the footprint.

Build: the `shell` suite's `build` (`true`) exit 0. For information, `bash tests/run.sh` ended `all cases passed`.

### Round 4 — 2026-12-06
(send-back from qc.md round 3)

F12 (blocking) was checked against the code and held: `uninstall` removes the key volume, `install` makes a new key, and `.devcontainer/README.md:490-493` says every pool host then authorizes the old one. F13, F14 and F15 held. F16 was already parked; the pre-existing items in qc.md's Notes are not touched.

- F12: `docs/setting-up.md` says a new key after the port change needs every enrolled pool host taken out first with `codeo serve remove <name>` and put back afterwards with `codeo serve add`.
- F13: `docs/home-checkout.md` says Host is the pool name, or the machine's host name for the local machine.
- F14: `docs/setting-up.md` introduces the transcript as an example of the output of a run.
- F15: `docs/uninstalling.md` adds that `serve remove` needs the home image (`codeo home --rebuild` builds it).

Left for the engineer: F11, the contradictory `Safe to bump mid-workflow:` headline built from `changelog.d/194.md`.

Edited directly, not dispatched: four one-sentence wording changes in files already in the footprint.

Build: the `shell` suite's `build` (`true`) exit 0. For information, `bash tests/run.sh` ended `all cases passed`.

### Round 5 — 2026-12-06
(send-back from qc.md round 4)

F17 was checked against the code and held (`request_login`, `.devcontainer/codeo-serve.sh:159-166`, called at `:631`, asserted by `tests/serve.test.sh:1003`); the engineer answered Q1 (a), a docs-only fix. F18 to F20 and F22 held as well. F21 was already parked.

- F17: `docs/setting-up.md` says a pool host needs `codeo`, `codeo update` and a login recorded there by `codeo serve install` (which needs its home image), and names the `could not authorize the key` failure; `docs/quickstart.md` says the same in short.
- F18: `docs/setting-up.md` gives the order remove each pool host, uninstall, install, add each host again, and says why.
- F19: `docs/quickstart.md` adds `openssh-client` only "when it is not there (codeo's own already has it)" and says to commit it to the base branch.
- F20: `docs/setting-up.md` and `docs/uninstalling.md` say `~/<codename>` (`~/codeo` for codeo itself) for `serve.conf`, `pool.conf` and the scripts.
- F22: `docs/quickstart.md` describes the owner-less container names as such, without version-history wording.

Left alone: F11 (the `Safe to bump mid-workflow:` headline from `changelog.d/194.md`, the engineer's call before `prepare`); the code and README gap behind Q1, which qc.md's Notes park for `/codeo:triage`.

Edited directly, not dispatched: wording changes in files already in the footprint.

Build: the `shell` suite's `build` (`true`) exit 0. For information, `bash tests/run.sh` ended `all cases passed`.

### Round 6 — 2026-12-06
(send-back from qc.md round 5)

QC round 5 was clear; the engineer asked for the worth-fixing non-blocking findings before `/codeo:close`. Each was checked against the code first: F23 (`raw_base` in `templates/containers/.devcontainer/codeo` downloads from `@BASE_BRANCH@`), F25 (`request_login` at `.devcontainer/codeo-serve.sh:159-166`, called by `cmd_authorize`; the cause is no recorded login, not the image), F27 (`serve remove` takes only the pool's key off a host; the host's own line, `serve.conf` and volume are `uninstall`'s). F24 and F28 are the same kind of wording fix on the lines already open.

- F23: `docs/setting-up.md` step 1 and `docs/quickstart.md` say that `codeo update` downloads from the base branch, so a project other than codeo itself first runs `containers.sh --force` and commits the result there.
- F24: `docs/setting-up.md` step 2 adds `openssh-client` "when it is not there (codeo's own already has it)", as the quick start does.
- F25: `docs/setting-up.md` ties `could not authorize the key` to `install` not having run, and names `serve authorize` refusing without a recorded login.
- F27: `docs/uninstalling.md` says to run `codeo serve uninstall` on each pool host that ran `install`, and why.
- F28: `docs/setting-up.md` and `docs/quickstart.md` say WSL2 needs `sshd` running in the distribution as well as the engine.

Left alone: F26 (login-shell `PATH`, covered by the linked README section), F29 and F30 (parked or version-history wording the engineer has not asked to move), F11 and the `changelog.d/199.md` owner sentence (the engineer's call before `prepare`).

Edited directly, not dispatched: wording changes in files already in the footprint.

Build: the `shell` suite's `build` (`true`) exit 0. For information, `bash tests/run.sh` ended `all cases passed`.

### Round 7 — 2026-12-06
(send-back from qc.md round 6)

F31 was checked against the code and held: `upd_mode` (`.devcontainer/codeo:1981`) is `releases` for codeo's own repository, `upd_resolve` (`:2029`) then fetches the highest `vX.Y.Z` tag, and the man page says "never from main" (`:619`). Round 6's sentence in `docs/setting-up.md` step 1 was true only for an adopted project.

- F31: step 1 now says that in codeo's own repository `codeo update` downloads from the newest release tag, never from `main`, and that in another project it downloads from the base branch, so `containers.sh --force` and a commit there come first.

Left alone: F32 (the volume is `<codename>-serve-<owner>` in an adopted project; it appears on four pages and predates this round), F33, F34, F35 and F36, which qc.md records as non-blocking for the engineer or `/codeo:triage`. F11 and the stale owner sentence in `changelog.d/199.md` remain the engineer's call before `prepare`.

Edited directly, not dispatched: one sentence in a file already in the footprint.

Build: the `shell` suite's `build` (`true`) exit 0. For information, `bash tests/run.sh` ended `all cases passed`.

### Round 8 — 2026-12-06
(send-back from qc.md round 7)

F37 was checked against the code and held: `templates/containers/.codeo/overlays/init.md` holds the "Try the host service first" paragraph (six `home-launch` mentions, none in the `v1.0.14` template), `containers.sh --force` never rewrites a seed, and `.devcontainer/README.md:369` (step 7) and `changelog.d/268.md:9` say so. F38 held as well: `codeo update` downloads from `raw.githubusercontent.com/<slug>/<base>`, so a commit that is not pushed gives the host stale scripts.

- F37: `docs/setting-up.md` has a step 4 for a project that already has `.codeo/overlays/init.md`: delete it, keeping a copy of any edits, and run `containers.sh`, or copy the paragraph from `<plugin>/templates/containers/.codeo/overlays/init.md` by hand. `docs/quickstart.md` says the same in a sentence and links to that step.
- F38: both pages now say "commit and push" for the refreshed container files and the Dockerfile line.

Left alone: F39 to F44, which qc.md records as non-blocking for the engineer or `/codeo:triage`; F11 and the stale owner sentence in `changelog.d/199.md`, the engineer's call before `prepare`.

Edited directly, not dispatched: wording changes in files already in the footprint.

Build: the `shell` suite's `build` (`true`) exit 0. For information, `bash tests/run.sh` ended `all cases passed`.

### Round 9 — 2026-12-06
(send-back from qc.md round 8)

F45 and F46 were checked against the code and held: `ensure_clone` (`.devcontainer/codeo-container.sh:646`) clones only when the clone is absent and `.devcontainer/scripts/devcontainer-start.sh` has no pull, so a kept home clone never sees a pushed overlay or managed file until someone pulls it; `run_script` (`.devcontainer/codeo:1216`) runs `$(home_dir)/<script>`, the launcher copy only `codeo update` refreshes, and that script writes the `codeo.dockerfile.sha256` label (`codeo-container.sh:601`). F47 held too (`templates/containers/.devcontainer/codeo-serve.sh:387`). Beyond the named lines I walked the adopted-project procedure once in order (refresh and push, `codeo update`, Dockerfile edit and push, rebuild, install and check, seed refresh and push, pull in the home clone) and found no further missing step.

- F45: step 4 of "Running on the host" in `docs/setting-up.md` ends with commit and push to the base branch and a pull in the home container's clone, says why (`/codeo:init` reads the overlay from that clone, which `codeo home --rebuild` keeps), and says the same pull brings the managed files of step 1, such as `home-launch.sh`, into an existing home container. `docs/quickstart.md` says the same in a clause.
- F46: `docs/updating.md` gives the order `--check`, `--force`, commit and push to the base branch, `codeo update` on the host, then the rebuild, with the reason.
- F47: `docs/setting-up.md` and `docs/uninstalling.md` name the volume `<codename>-serve-<owner>` (`codeo-serve-<owner>` for codeo itself) where they speak for any project; `docs/troubleshooting.md` keeps the codeo names it uses throughout.

Left alone: F48 to F51, which qc.md records as non-blocking for the engineer or `/codeo:triage`; F11 and the stale owner sentence in `changelog.d/199.md`, the engineer's call before `prepare`.

Edited directly, not dispatched: wording changes in files already in the footprint.

Build: the `shell` suite's `build` (`true`) exit 0. For information, `bash tests/run.sh` ended `all cases passed`.

### Round 10 — 2026-12-06
(send-back from qc.md round 9)

QC round 9 was clear; the engineer asked for the two findings it named as worth a last docs pass before `/codeo:close`. Both were checked against the code first. F48 held: `v1.0.14`'s launcher has no mention of `codeo-serve.sh` or `codeo-pool.sh`, so its `codeo update` cannot fetch them, and `ensure_home` (`.devcontainer/codeo:880`) then downloads them from `raw_base` on first use; a second `codeo update`, run by the new launcher, fetches them with the rest of the six scripts. F50 held: the pull of the home container's clone was written inside the step for a project that has an `init.md`, so a reader whose overlay is current could skip it, while `ensure_clone` keeps a clone nothing else pulls.

- F48: step 1 of "Running on the host" in `docs/setting-up.md` says that a launcher that predates the host service does not know the two scripts, so its first `codeo update` replaces the launcher and the second downloads them.
- F50: the pull is its own step 5, "in every project", naming `home-launch.sh` and the overlay as what `/codeo:init` reads from the clone and the files pushed in steps 1, 2 and 4 as what the pull brings in. Step 4 now ends at the commit and push.

Left alone: F49 and F51 to F58, which qc.md records as non-blocking for the engineer or `/codeo:triage`; F11 and the stale owner sentence in `changelog.d/199.md`, the engineer's call before `prepare`.

Edited directly, not dispatched: wording changes in a file already in the footprint.

Build: the `shell` suite's `build` (`true`) exit 0. For information, `bash tests/run.sh` ended `all cases passed`.

### Round 11 — 2026-12-06
(send-back from qc.md round 10)

All three findings were checked against the code first and hold. F59: `local_checkout` (`.devcontainer/codeo:1205`) and `choose_context` (`.devcontainer/codeo-container.sh:421`) build `codeo home` from the clone the command runs in with no branch or freshness check, so a clone that lacks the pushed Dockerfile change builds an image without `ssh`. F60: the `v1.0.14` launcher's `raw_base` is the `main` branch (`git show v1.0.14:.devcontainer/codeo`, line 583). F61: the refresh of the `init.md` seed is step 4 and the pull is step 5.

- F59: step 2 of "Running on the host" in `docs/setting-up.md` says to pull the pushed Dockerfile change in the clone `codeo` is run from and to run `codeo home --rebuild` there, and says why: the image is built from that clone whatever branch it is on, and `codeo serve check` does not look inside the container. The quick start's paragraph says the same in short.
- F60: step 1 says the older launcher's first `codeo update` replaces the launcher from `main`; from then on `codeo update` in codeo's own repository downloads from the newest release tag, never from `main`.
- F61: `docs/quickstart.md` points at steps 4 and 5 of "Running on the host" and says the pull in step 5 is for every project.

Left alone: F62 to F68, non-blocking in qc.md; F66 and F67 are outside this diff and go to `/codeo:triage` unless the engineer wants them in this release. F11 and the stale owner sentence in `changelog.d/199.md` remain the engineer's call before `prepare`.

Edited directly, not dispatched: wording changes in files already in the footprint.

Build: the `shell` suite's `build` (`true`) exit 0. For information, `bash tests/run.sh` ended `all cases passed`.

## Log

- 2026-12-06 — Part 1 built (Tasks 1-8), reviewed, build green · cost: codeo 1.0.14 · 20m · sonnet-5-5 472k in + 11.5M cached / 62k out
- 2026-12-06 — round 2: QC findings F1-F5 fixed, build green · cost: codeo 1.0.14 · 6m · sonnet-5-5 19k in + 701k cached / 2k out
- 2026-12-06 — round 3: QC findings F6-F8 fixed, build green · cost: codeo 1.0.14 · 12m · sonnet-5-5 14k in + 584k cached / 2k out
- 2026-12-06 — round 4: QC findings F12-F15 fixed, build green · cost: codeo 1.0.14 · 6m · sonnet-5-5 13k in + 480k cached / 1k out
- 2026-12-06 — round 5: QC findings F17-F20 and F22 fixed, build green · cost: codeo 1.0.14 · 6m · sonnet-5-5 37k in + 1.2M cached / 3k out
- 2026-12-06 — round 6: QC round 5 findings F23-F25, F27, F28 fixed, build green · cost: codeo 1.0.14 · 6m · sonnet-5-5 125k in + 784k cached / 3k out
- 2026-12-06 — round 7: QC round 6 finding F31 fixed, build green · cost: codeo 1.0.14 · 6m · sonnet-5-5 12k in + 353k cached / 1k out
- 2026-12-06 — round 8: QC round 7 findings F37 and F38 fixed, build green · cost: codeo 1.0.14 · 6m · sonnet-5-5 13k in + 445k cached / 2k out
- 2026-12-06 — round 9: QC round 8 findings F45-F47 fixed, build green · cost: codeo 1.0.14 · 6m · sonnet-5-5 17k in + 1.1M cached / 4k out
- 2026-12-06 — round 10: QC round 9 findings F48 and F50 fixed, build green · cost: codeo 1.0.14 · 6m · sonnet-5-5 14k in + 985k cached / 3k out
- 2026-12-06 — round 11: QC round 10 findings F59, F60 and F61 fixed, build green · cost: codeo 1.0.14 · 6m · sonnet-5-5 13k in + 432k cached / 2k out
