# Issue #267 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/267 |
| Branch | `feat/267-host-service-that-starts-issue` |
| Updated | 2026-12-04 |

## Where this stands

Round 7 is finished. Verdict: clear, forward to `/codeo:close`. No blocking finding; F46 to F50 are non-blocking documentation items. The engineer still owes `bash tests/serve-live.sh` on a Linux host and the plan footprint (F5).

## Questions

None open.

## Notes

- Role check `bash .devcontainer/scripts/role.sh --check qc` exited 0. `overlay.sh qc invariants-extra` and `qc wiki-rules` exited 3 (no overlay text); no invariants file and no wiki module are configured, and no shared environment is configured.

## Outcome

### Round 1 — 2026-12-04

Graded base: 160e4b74cf4e15eaf83a171f21091b5f7e2b9b9f

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, so no `Behind:` line. Graded head: `285b98b`.

**Commands and output**

- `overlap.sh 267`: exit 0, nothing printed (Q1-Q3 of `implement.md` already raised the #199 overlaps, all answered "proceed and coordinate").
- `scope.sh origin/main HEAD`: `suite.shell=true`; the paths it listed as needing the suite include `.codeo/267/*`, `changelog.d/267.md`, `templates/containers/**`, `tools/release.sh` and `examples/csharp-angular/.devcontainer/Dockerfile`.
- Build: the `shell` suite's `build` is `true`; it exited 0.
- Test: `bash tests/run.sh` printed `all cases passed`, exit 0 (log `/tmp/claude-1000/s/116096297269/scratchpad/qc-suite.log`).
- `overlap.sh --outside 267`: exit 0, printed eleven paths that the plan's footprint did not list: `docs/container-templates.md`, `docs/release-checklist.md`, `docs/setting-up.md`, `docs/updating.md`, `examples/csharp-angular/.devcontainer/Dockerfile`, `scripts/containers.sh`, `tests/cmd-mode.test.sh`, `tests/containers.test.sh`, `tests/manpage.test.sh`, `tests/release.test.sh`, `tools/release.sh`. This is a first-round plan, so it is not blocking by rule (finding F5).
- Independent review (opus, read-only, ran the serve, home-launch, init-overlay and host-launch tests, all passing): assessment "With fixes", no Critical. Its three Important findings and six Minor findings were checked against the code at the lines below.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | With the service running, `/codeo:init #<N>` in the home container ends with `codeo-<N>` running on the host and its lock taken, with no host terminal | `tests/serve.test.sh` `t_start_reports_started_when_lock_taken`, `t_start_without_lock_fails`; `tests/home-launch.test.sh` `t_started_exits_0`; the real path needs a host with `sshd` and Docker (`tests/serve-live.sh`, not run) | untestable here — the end-to-end start needs the engineer's host; every part is covered by stubbed tests that pass |
| 2 | Without the service, init behaves as it does today and prints the manual commands | `tests/home-launch.test.sh` `t_no_config_falls_back`, `t_unreachable_falls_back`; `tests/init-overlay.test.sh`; overlay text keeps the manual routes unchanged | met |
| 3 | The service refuses an unknown or malformed request and runs no other container command | `tests/serve.test.sh` `t_start_rejects_bad_number`, `t_start_rejects_bad_branch`, `t_start_rejects_extra_words`, `t_unknown_verb_refused`, `t_empty_or_interactive_refused`, `t_newline_and_control_chars_refused`, `t_refusal_runs_nothing`, `t_start_branch_not_on_origin_refused`, `t_start_runs_only_container_issue` | met |
| 4 | A caller that is not the home container is refused | the forced-command key line `restrict,command="bash <path> request"` at `.devcontainer/codeo-serve.sh:335`: `sshd` refuses a caller without the key; no test exercises a caller without the key, and the key line has no `from=` restriction (F4) | met — as "no key, no access", which is what the approved plan chose (plan Q1-A); the weaker point is raised as non-blocking F4 |
| 5 | The home container still has no container engine and no Docker socket | `tests/host-launch.test.sh` `t_home_run_mounts_serve_volume_read_only`; `tests/home-launch.test.sh` `t_home_has_no_engine_calls`; `grep -n 'docker.sock\|--privileged\|pid=host'` over `.devcontainer/codeo-container.sh` and `devcontainer.json` printed nothing | met |
| 6 | VS Code can attach to the started container (documented steps) | `.devcontainer/README.md:380` ("Attach to the new container", *Dev Containers: Attach to Running Container…*, `codeo-<N>`, `/workspaces/codeo-<N>`, `claude auth login`) | met |
| 7 | The service and its docs state the Linux-only scope | `.devcontainer/codeo-serve.sh:286` refuses off Linux (`t_install_refuses_off_linux`); README first sentence of the section; `codeo.1:94`; `.devcontainer/codeo:245` | met |
| 8 | Tests cover the request validation, the refusal cases and the no-service fallback | `tests/serve.test.sh` (validation and refusal cases above), `tests/home-launch.test.sh` (fallback), `tests/init-overlay.test.sh` | met |

**Documentation check.** The README section "Starting an issue's container from the home container" matches the code for the protocol, the refusals, the fallback, the attach steps and the stolen-key paragraph (read against `codeo-serve.sh` and `home-launch.sh`). Four statements say something untrue: the `codeo serve` help and `codeo.1` say `check` reports whether the service is "working" (F2); the same pages and the README say `uninstall` removes the line and the volume, which fails in the normal setup (F1) and `removes what install added`, which leaves `serve.conf` (F6); the init overlay and its template call an existing container "refused" and tell the engineer to "resume it with `codeo rm <N>`" (F3). No page names an issue number.

**Findings**

- **F1 — blocking — `/codeo:implement`'s.** `codeo serve uninstall` fails in the normal setup. `cmd_uninstall` (`.devcontainer/codeo-serve.sh:346-353`) drops the `authorized_keys` line and then runs `docker volume rm codeo-serve`. `install` requires `codeo home` to have run, and `codeo home` creates the persistent `codeo-home` container with `-v codeo-serve:/home/dev/.config/codeo-serve:ro` (`.devcontainer/codeo-container.sh:345-352`). Docker refuses to remove a volume any container references, so `uninstall` ends with `serve: could not remove the volume codeo-serve` (exit 1), the private key stays on the volume, and `codeo serve check` still reports the volume present. Root cause (Phase 1): the volume is still referenced by the home container when `uninstall` removes it. The stubbed tests and `tests/serve-live.sh` never have a container that holds the volume, so none caught it (`serve-live.sh` removes its throwaway container before uninstalling). What must change: make `uninstall` succeed when the volume is in use (for example empty the key files through the same fixed writer and say the home container must be removed to drop the volume, or print the exact instruction), make the help, man page and README say what it does, and add a test where the volume removal is refused.
- **F2 — blocking — `/codeo:implement`'s.** The `codeo serve` help (`.devcontainer/codeo:248` and `:255`, `:2360`) and `.devcontainer/codeo.1:96` say `check` reports whether the service is "installed and working". `cmd_check` (`.devcontainer/codeo-serve.sh:356-364`) tests only that the line, `serve.conf` and the volume exist, and never contacts `sshd`; a host with `sshd` stopped passes. What must change: drop "and working" in those places, or make `check` ping the service.
- **F3 — blocking — `/codeo:implement`'s.** `.codeo/overlays/init.md:35` and `templates/containers/.codeo/overlays/init.md:35` say an existing container "is refused this way; resume it with `codeo rm <N>` first". The README says it is not a refusal but a `serve: failed:` (exit 1), and `codeo rm` removes the container, it does not resume it. The text tells the engineer something untrue. What must change: reword both copies, for example "fails this way; remove it with `codeo rm <N>` first, or enter it as the second way explains".
- **F4 — non-blocking — `/codeo:plan`'s question for the next round, not a defect.** The key line has no `from=` restriction, so anyone who copies the key (readable by `dev` in the home container) can use it from any machine that reaches the host's `sshd`. The code does what the approved plan chose (authentication by the key) and the README's "If the key is stolen" paragraph states the blast radius; a `from=<docker bridge subnet>` option is a hardening the engineer may want. No test exercises a caller that does not hold the key.
- **F5 — non-blocking — `/codeo:plan`'s.** The footprint in `plan.md` omits eleven paths (listed above) that the work needed. The code is right to touch them; the footprint predates the work. `implement.md` records the same gap.
- **F6 — non-blocking — `/codeo:implement`'s.** The `codeo serve` help and man page say `uninstall` "removes what install added"; it leaves `~/codeo/serve.conf` and any `~/.ssh` it created. `.devcontainer/codeo-serve.sh:63` states it accurately. Fix together with F1.
- **F7 — non-blocking — `/codeo:implement`'s.** `.devcontainer/codeo-serve.sh:135,142`: a network or credential failure of `git ls-remote` or the fetch is reported as `serve: refused: branch is not on origin` (exit 2), which misreports a failure as a refusal.
- **F8 — non-blocking — `/codeo:implement`'s.** `.devcontainer/codeo-serve.sh:241` hard-codes `chown 1000:1000` for the key on the volume, but the Dockerfile's `USER_UID` is a build argument; an image built with another UID cannot read the key, and every request silently falls back (exit 3).
- **F9 — non-blocking — `/codeo:implement`'s.** `.devcontainer/codeo-serve.sh:149-151`: `lock_taken` tests only that `.codeo/active` is non-empty, not that it names issue N. Low risk: the container was just cloned on N's branch.
- **F10 — non-blocking — `/codeo:implement`'s.** `.devcontainer/codeo-serve.sh:6-7` says a refusal "runs no docker or git command", but the origin refusals run `git ls-remote` and `fetch`; the help at lines 55-58 limits the claim correctly.

Already deferred in `implement.md` (not re-raised): tab refused as a control character, port regex admits values above 65535, `drop_line` not atomic, `serve.conf` rewritten on every install, overlay wording for a malformed `client.conf`, substring-only overlay tests, "five scripts" in `docs/setting-up.md`.

No issue was filed for this pass.

**Routing.** F1, F2 and F3 are blocking and are the code and its pages not doing what they say; the plan is not wrong about them. Fix F1-F3 and, in the same round, F6 (one edit with F1) and F10 (a comment); F7-F9 may wait. Then `/codeo:qc` runs the whole pass again.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-04

Graded base: 160e4b74cf4e15eaf83a171f21091b5f7e2b9b9f

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, so no `Behind:` line. Graded head: `42a78d0`.

**Commands and output**

- `overlap.sh 267`: exit 0, nothing printed.
- `scope.sh origin/main HEAD`: `suite.shell=true`.
- Build: the `shell` suite's `build` is `true`; exit 0.
- Test: `bash tests/run.sh` printed `all cases passed`, exit 0 (log `/tmp/claude-1000/s/116096297269/scratchpad/qc2-suite.log`).
- `overlap.sh --outside 267`: exit 0, printed the same eleven paths as round 1 (finding F5 below).
- Independent review (opus, read-only; ran the serve, home-launch and host-launch tests, all passing): assessment "With fixes", no Critical, five Important and six Minor. The ones below were checked against the code.

**Round 1's blocking findings, rechecked in this tree**

- F1 (blocking in round 1) — fixed by `e52193d`: `cmd_uninstall` empties the volume when `docker volume rm` is refused; `serve.conf` is removed (`.devcontainer/codeo-serve.sh`, `cmd_uninstall`).
- F2 (blocking in round 1) — fixed by `e52193d`: `grep -rn 'and working' .devcontainer templates docs` printed nothing.
- F3 (blocking in round 1) — fixed by `e52193d`: both overlay copies read "fails this way; remove it with codeo rm <N> first, or enter it as the second way explains" (`.codeo/overlays/init.md:35`, `templates/containers/.codeo/overlays/init.md:35`).

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | With the service running, `/codeo:init #<N>` in the home container ends with `codeo-<N>` running on the host and its lock taken, with no host terminal | stubbed tests in `tests/serve.test.sh` and `tests/home-launch.test.sh` pass; the real start needs the engineer's host (`tests/serve-live.sh`, not run); but F11 and F12 below break it in ordinary setups (a non-default `CODEO_HOME`; a first start that outlives the init call) | not met — F11 makes every request fail when `CODEO_HOME` is not the default, so the service is refused where `codeo` itself requires `CODEO_HOME`; F13 and F14 add further gaps |
| 2 | Without the service, init behaves as it does today and prints the manual commands | `tests/home-launch.test.sh` `t_no_config_falls_back`, `t_unreachable_falls_back`; `tests/init-overlay.test.sh` | met |
| 3 | The service refuses an unknown or malformed request and runs no other container command | `tests/serve.test.sh` `t_start_rejects_bad_number`, `t_start_rejects_bad_branch`, `t_start_rejects_extra_words`, `t_unknown_verb_refused`, `t_refusal_runs_nothing`, `t_start_runs_only_container_issue` | met |
| 4 | A caller that is not the home container is refused | the forced-command key (`restrict,command=...`, `.devcontainer/codeo-serve.sh`); no `from=` restriction | met — as "no key, no access", the plan's choice; the unstated exposure is non-blocking F4 |
| 5 | The home container still has no container engine and no Docker socket | `tests/host-launch.test.sh` `t_home_run_mounts_serve_volume_read_only`; `tests/home-launch.test.sh` `t_home_has_no_engine_calls` | met |
| 6 | VS Code can attach to the started container (documented steps) | `.devcontainer/README.md` "Attach to the new container" | met |
| 7 | The service and its docs state the Linux-only scope | `need_linux` in `.devcontainer/codeo-serve.sh`; README first sentence; `codeo.1` | met |
| 8 | Tests cover the request validation, the refusal cases and the no-service fallback | the serve and home-launch tests above; none covers a second project or a non-default `CODEO_HOME` | met |

**Documentation check.** The README, help and man page match the code except: the changelog says the home container "gains `openssh-client`" and that `codeo home --rebuild` once is enough, which is untrue for a project that already has a Dockerfile (F13); the new uninstall text and message say the emptied volume "goes with the home container" and nothing removes it (F6, non-blocking); the README says the script prints "four command lines" as usage and the overlay says exit 1 always prints a `serve:` line (non-blocking, F9). No page names an issue number.

**Findings**

- **F11 — blocking — `/codeo:implement`'s.** The service refuses every request when `CODEO_HOME` is not the default. `install` writes `serve.conf` to `${CODEO_SERVE_HOME:-${CODEO_HOME:-$HOME/codeo}}` (`serve_home`, `.devcontainer/codeo-serve.sh:246`), but the forced command runs under `sshd` without `CODEO_HOME`, so `read_conf` (`:109`) looks in `$HOME/codeo` and prints `serve: refused: the service is not installed (no serve.conf)`. `codeo` itself requires `CODEO_HOME` whenever `~/codeo` is a git checkout, so this is an ordinary setup. Root cause (Phase 1): the config directory is resolved from the caller's environment at request time instead of fixed at install time. What must change: have `request` read `serve.conf` from a path fixed at install (the script's own directory, or a path baked into the forced command) and add a test with a non-default `CODEO_HOME`.
- **F12 — blocking — `/codeo:implement`'s.** Two projects on one host break each other's service. `our_line` (`.devcontainer/codeo-serve.sh:250-252`), which `has_line`, `drop_line` and the install branch use, matches any line ending ` codeo-serve` whose command ends in `codeo-serve.sh request`; it does not compare the script path, and each project has its own `~/<codename>` and `<codename>-serve` volume. A second project's `install` deletes the first project's line; if the second volume already exists it prints `already installed` and adds nothing; its `uninstall` removes the first project's line. What must change: match the exact forced command (`command="bash <this script> request"`) in all three places, and add a test with two script paths.
- **F13 — blocking — `/codeo:implement`'s.** A project that already has its Dockerfile never gets `openssh-client`, and the docs say it does. The Dockerfile is a seed file (`scripts/containers.sh` header: seed files are the ones a project edits), so `--force` does not update it, and `home-launch.sh` then exits 3 with "ssh is not installed" after `codeo home --rebuild`. `changelog.d/267.md` says the home container "gains `openssh-client`" and that `codeo home --rebuild` once is enough; the README setup steps and `docs/troubleshooting.md` do not say to add it. What must change: document adding `openssh-client` to the project's Dockerfile apt line and committing it before the rebuild, in the changelog, the README setup and the troubleshooting entry.
- **F14 — blocking — `/codeo:implement`'s.** A first start probably outlives the `/codeo:init` call (found by reading the code, not run). `home-launch.sh start` blocks through the image build, the clone, `devcontainer-start.sh` and up to 60 seconds of lock polling, but the overlay runs it as one tool call with the default two-minute timeout and says nothing about it; a killed client likely ends the remote `codeo-container.sh` at its next write and leaves a half-started container, so the manual `codeo issue` that follows may hit "already exists". What must change: have the overlay say to run it with the longest allowed timeout and, if it times out, to check `home-launch.sh status <N>` before printing the manual commands; optionally make `do_start` survive a lost client.
- **F4 (non-blocking)** — carried from round 1, `/codeo:plan`'s question: the key has no `from=` restriction; the code does what the approved plan chose. The README's stolen-key paragraph should state that a copied key works from any machine that reaches `sshd`; this is a one-sentence doc gap, fixable in the same round.
- **F5 (non-blocking)** — `/codeo:plan`'s: the footprint omits the eleven paths printed by `overlap.sh --outside` (this is still a first-round plan).
- **F6 (non-blocking)** — `/codeo:implement`'s: "it is removed with the home container" (`.devcontainer/codeo-serve.sh:360`, README setup step 2) is untrue: nothing in `codeo` removes the `codeo-serve` volume and `docker rm` keeps named volumes. Say the engineer removes it with `docker volume rm codeo-serve` after removing the home container.
- **F15 (non-blocking)** — `/codeo:implement`'s: `check` and the install shortcut treat an emptied or half-written volume as present (`.devcontainer/codeo-serve.sh:316,373`); testing for `client.conf` and `id_ed25519` on the volume would be accurate.
- **F9 (non-blocking)** — `/codeo:implement`'s: the overlay says exit 1 always prints a `serve:` line, but a local refusal or a bad `client.conf` prints `home-launch: refused:`; say "the reason line". The README says the script prints "four command lines" as usage; it prints one.
- **F16 (non-blocking)** — `/codeo:implement`'s: `drop_line` rewrites `authorized_keys` in place (`cat >"$f"`), so a failure mid-write can truncate the engineer's other keys; write a temporary file and `mv` it over. `uninstall` with no `docker` on `PATH` skips the volume and still prints `serve: uninstalled` although the key stays on it.

Already deferred in `implement.md` and not re-raised: tab refused as a control character, port regex above 65535, serve.conf rewritten on install, F7 to F10 from round 1 (network failure reported as "not on origin", UID 1000, lock names no issue, header comment). No issue was filed for this pass.

**Routing.** F11 to F14 are blocking and are the code and its documentation not doing what they say in ordinary setups; the plan chose the design and is not wrong about them. Fix them together with F4, F6, F9, F15 and F16 in one round, then `/codeo:qc` runs the whole pass again.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-04

Graded head: `b976c07`. The pass stopped at step 2: `sync-main.sh --abort-on-conflict` exited 2 and aborted the merge, leaving the tree as it was. `origin/main` gained `bc6709b feat: give containers, sandboxes and volumes an owner and close the low-severity container gaps (#199) (#284)`, the workflow this branch agreed to proceed beside (implement Q1-Q3). The script printed:

```
sync-main: conflict: .devcontainer/README.md
sync-main: conflict: .devcontainer/codeo
sync-main: conflict: .devcontainer/codeo-container.sh
sync-main: conflict: docs/troubleshooting.md
sync-main: conflict: templates/containers.manifest
sync-main: conflict: templates/containers/.devcontainer/codeo
sync-main: conflict: templates/containers/.devcontainer/codeo-container.sh
sync-main: conflict: tests/cmd-mode.test.sh
```

No build, suite, review or criterion check ran on this tree, since the merge would replace what they would judge.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | With the service running, `/codeo:init #<N>` in the home container ends with `codeo-<N>` running on the host and its lock taken, with no host terminal | — | not yet checkable — pass stopped at step 2 |
| 2 | Without the service, init behaves as it does today and prints the manual commands | — | not yet checkable — pass stopped at step 2 |
| 3 | The service refuses an unknown or malformed request and runs no other container command | — | not yet checkable — pass stopped at step 2 |
| 4 | A caller that is not the home container is refused | — | not yet checkable — pass stopped at step 2 |
| 5 | The home container still has no container engine and no Docker socket | — | not yet checkable — pass stopped at step 2 |
| 6 | VS Code can attach to the started container (documented steps) | — | not yet checkable — pass stopped at step 2 |
| 7 | The service and its docs state the Linux-only scope | — | not yet checkable — pass stopped at step 2 |
| 8 | Tests cover the request validation, the refusal cases and the no-service fallback | — | not yet checkable — pass stopped at step 2 |

**Findings**

- **F17 — blocking — `/codeo:implement`'s.** The branch conflicts with `origin/main` after #199 merged, in the eight files above. What must change: merge `origin/main`, resolving each file against both changes' intent, and, as Q1 of `implement.md` agreed, follow #199's naming in `serve_name` and the home `docker run` line (container, volume and image names now carry the owner), re-run `bash scripts/containers.sh --stamp` for the manifest rather than hand-merging it, and recheck the README, help and man page against the merged names (the `codeo-serve` volume, `codeo-<N>`, `codeo-dev:codeo-home`).
- Round 2's blocking findings F11-F14 are fixed by `18c986a` according to `implement.md`; this round could not verify them and the next round rechecks them.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-04

Graded base: bc6709b4600e8afa57b1ca2ab05ebcfd08fa49da

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, so no `Behind:` line. Graded head: `5c9f57c`. Round 3's finding F17 (blocking in round 3) is fixed by the merge `e190038`, and round 2's F11-F14 (blocking in round 2) by `18c986a`; both were rechecked in this tree (`bash tests/run.sh serve` covers the non-default home, two projects and lost-client cases and passes).

**Commands and output**

- `overlap.sh 267`: exit 0, nothing printed.
- `scope.sh origin/main HEAD`: `suite.shell=true`.
- Build: the `shell` suite's `build` is `true`; exit 0.
- Test: `bash tests/run.sh` printed `all cases passed`, exit 0 (log `/tmp/claude-1000/s/116096297269/scratchpad/qc4-suite.log`).
- `overlap.sh --outside 267`: exit 0, printed the same eleven paths as before (F5).
- Independent review (opus, read-only, ran the serve, home-launch, init-overlay and containers tests, all passing): assessment "With fixes", one Critical, no Important, eight Minor. The ones below were checked against the code; the Critical was confirmed by reading `templates/containers/.devcontainer/codeo-container.sh:510`.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | With the service running, `/codeo:init #<N>` in the home container ends with `codeo-<N>` running on the host and its lock taken, with no host terminal | stubbed tests in `tests/serve.test.sh`, `tests/home-launch.test.sh`, `tests/host-launch.test.sh` pass for codeo's own files; the real start needs the engineer's host (`tests/serve-live.sh`, not run); in a project rendered from the templates the home container mounts a different volume from the one `install` fills (F18) | not met — F18 breaks it in every project except codeo itself; for codeo's own repository it is untestable here, the real start needing the engineer's host |
| 2 | Without the service, init behaves as it does today and prints the manual commands | `tests/home-launch.test.sh` `t_no_config_falls_back`, `t_unreachable_falls_back`; `tests/init-overlay.test.sh` | met |
| 3 | The service refuses an unknown or malformed request and runs no other container command | `tests/serve.test.sh` `t_start_rejects_bad_number`, `t_start_rejects_bad_branch`, `t_start_rejects_extra_words`, `t_unknown_verb_refused`, `t_refusal_runs_nothing`, `t_start_runs_only_container_issue` | met |
| 4 | A caller that is not the home container is refused | the forced-command key (`restrict,command=...`); no `from=` restriction, and no automated test of a caller without the key (F4, F25) | met — as "no key, no access", the plan's choice; the weaker points are non-blocking |
| 5 | The home container still has no container engine and no Docker socket | `tests/host-launch.test.sh` `t_home_run_mounts_serve_volume_read_only` and the owner-name cases; `tests/home-launch.test.sh` `t_home_has_no_engine_calls` | met |
| 6 | VS Code can attach to the started container (documented steps) | `.devcontainer/README.md` "Attach to the new container" (owner name and folder `/workspaces/codeo-<N>`) | met |
| 7 | The service and its docs state the Linux-only scope | `need_linux` in `.devcontainer/codeo-serve.sh`; README first sentence; `codeo.1` | met |
| 8 | Tests cover the request validation, the refusal cases and the no-service fallback | the serve and home-launch tests above; the template leak scan does not cover the serve volume name (F18) | met |

**Documentation check.** The README section, the help and the man page match the code for codeo's own repository, including the owner names. In a project rendered from the templates, the init overlay points to the README section "Starting an issue's container from the home container" in `.devcontainer/README.md`, which rendered projects do not have (F19). No page names an issue number.

**Findings**

- **F18 — blocking — `/codeo:implement`'s.** `templates/containers/.devcontainer/codeo-container.sh:510` hard-codes `codeo-serve-$slug` for the home container's serve volume, while the template's `codeo-serve.sh` (`@CODENAME@-serve-$slug`) and `codeo` help use the codename. Rendered for a project with codename `shop`, `codeo serve install` fills `shop-serve-<owner>` and `codeo home` mounts `codeo-serve-<owner>`, which Docker creates empty: `home-launch.sh` always exits 3 and the service never works there while `codeo serve check` reports everything present; on a host that also runs codeo's own service the home container would pick up codeo's key and talk to the wrong service. Root cause (Phase 1): the line was resolved to the project copy's literal name in the merge instead of the placeholder, and the leak scan in `tests/containers.test.sh:63` does not look for `codeo-serve`, so nothing failed. What must change: use `@CODENAME@-serve-$slug` in the template (and the matching mount path text), add `serve` (and `<owner>`) to the scan's pattern so a hard-coded name fails, then re-run `bash scripts/containers.sh --stamp`, `--force` and `--check`.
- **F19 (non-blocking)** — `/codeo:implement`'s: `templates/containers/.codeo/overlays/init.md:31-32` points to a README section that rendered projects do not have; say where the steps are (for example `codeo serve --help`) or carry the attach steps into the overlay.
- **F20 (non-blocking)** — `/codeo:implement`'s: `drop_line` (`.devcontainer/codeo-serve.sh`) says it keeps the file mode but sets 600, and it replaces a symlinked `authorized_keys` (common with dotfile managers) by a regular file; it runs on every fresh install. Write through the existing file or resolve the link, and correct the comment.
- **F21 (non-blocking)** — `/codeo:implement`'s: `CODEO_SERVE_LOCK_TRIES` and `CODEO_SERVE_LOCK_SLEEP` are read from the environment on the request path and used in bash arithmetic, and `CODEO_OWNER` overrides the recorded owner. Not reachable with default `sshd` (`AcceptEnv LANG LC_*`), but a broader `AcceptEnv` would let the key holder reach beyond the forced command. Validate the two numbers as integers and ignore `CODEO_OWNER` in `request` mode.
- **F22 (non-blocking)** — `/codeo:implement`'s: a network or credential failure of `git ls-remote` or the fetch is reported as `serve: refused: branch is not on origin` (exit 2); `serve: failed:` (exit 1) would be accurate (carried over from round 1 F7).
- **F23 (non-blocking)** — `/codeo:implement`'s: every ssh exit 255 prints "the host service did not answer" and exits 3, including a host-key mismatch or an auth failure, so init silently falls back; print the last line of ssh's own error.
- **F24 (non-blocking)** — `/codeo:implement`'s: the README's "When `docker` is not found" paragraph does not say that the tracker's confirm step needs `gh` authentication under `sshd` (a locked keyring or a `GH_TOKEN` set only in a shell profile makes every start fail with `serve: failed: track: …` and init falls back).
- **F25 (non-blocking)** — `/codeo:implement`'s: two installs with the same codename and owner but different `CODEO_HOME`s share one volume; the second overwrites the first's key while the first's `check` still reports present. Either uninstall says so, or `check` verifies the key on the volume matches the installed line; the README sentence "install, uninstall and check leave it alone" holds only when the codenames differ. There is no automated test that a caller without the key is refused (it rests on `sshd`).
- **F5 (non-blocking)** — `/codeo:plan`'s: the footprint omits the eleven paths printed above; still a first-round plan.

Already deferred in `implement.md` and not re-raised: tab refused as a control character, the port regex above 65535, serve.conf rewritten on install, F8 to F10 from round 1, a pre-owner container reported "missing". No issue was filed for this pass.

**Routing.** F18 is the only blocking finding: the code does what the plan says in codeo's own repository, but the templates it ships do not, so the feature fails in every other project. Fix it with the test that would have caught it, and fix F19 in the same edit; F20 to F25 may be done in the same round or left. Then `/codeo:qc` runs the whole pass again.

**Verdict: back to `/codeo:implement`.**

### Round 5 — 2026-12-04

Graded base: bc6709b4600e8afa57b1ca2ab05ebcfd08fa49da

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, so no `Behind:` line. Graded head: `7672103`. Round 4's F18 (blocking in round 4) is fixed by `3c80b40`: the template mounts `@CODENAME@-serve-$slug`, and the reviewer rendered a project with codename `acme` and found the volume, image, container and lock names agree between the service, the container script, the overlay and the man page. F19, F21 and F24 are fixed by `562b779`, `e23af40`, `07f7a2b` and `a5cb460`.

**Commands and output**

- `overlap.sh 267`: exit 0, nothing printed.
- `scope.sh origin/main HEAD`: `suite.shell=true`.
- Build: the `shell` suite's `build` is `true`; exit 0.
- Test: `bash tests/run.sh` printed `all cases passed`, exit 0 (log `/tmp/claude-1000/s/116096297269/scratchpad/qc5-suite.log`).
- `overlap.sh --outside 267`: printed the same eleven paths as before (F5).
- Independent review (opus, read-only; ran the serve, home-launch, host-launch, init-overlay, containers, release, codeo-help, manpage and completion tests, all passing): assessment "With fixes", no Critical, three Important, seven Minor. I checked the three Important against the code before classifying them (below).

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | With the service running, `/codeo:init #<N>` in the home container ends with `codeo-<N>` running on the host and its lock taken, with no host terminal | stubbed tests in `tests/serve.test.sh`, `tests/home-launch.test.sh`, `tests/host-launch.test.sh`; real start needs the engineer's host (`tests/serve-live.sh`, not run). Install cannot complete for a legacy `codeo-home` (F26), and an adopted project keeps its old init overlay (F27) | not met — the documented setup does not reach the feature for upgraders (F26) or adopted projects (F27); for a fresh install in codeo's own repository it is untestable here, the real start needing the engineer's host |
| 2 | Without the service, init behaves as it does today and prints the manual commands | `tests/home-launch.test.sh` `t_no_config_falls_back`, `t_unreachable_falls_back`; `tests/init-overlay.test.sh` | met |
| 3 | The service refuses an unknown or malformed request and runs no other container command | `tests/serve.test.sh` `t_start_rejects_bad_number`, `t_start_rejects_bad_branch`, `t_start_rejects_extra_words`, `t_unknown_verb_refused`, `t_refusal_runs_nothing`, `t_start_runs_only_container_issue` | met |
| 4 | A caller that is not the home container is refused | the forced-command key (`restrict,command=...`); sshd's key check, shown only by the manual `tests/serve-live.sh` (not run) | met — as "no key, no access"; no automated test (F34) |
| 5 | The home container still has no container engine and no Docker socket | `tests/host-launch.test.sh` `t_home_run_mounts_serve_volume_read_only`; `tests/home-launch.test.sh` `t_home_has_no_engine_calls` | met |
| 6 | VS Code can attach to the started container (documented steps) | `.devcontainer/README.md` "Attach to the new container"; the init overlay carries the same steps | met |
| 7 | The service and its docs state the Linux-only scope | `need_linux` in `.devcontainer/codeo-serve.sh`; README first sentence; `codeo.1` | met |
| 8 | Tests cover the request validation, the refusal cases and the no-service fallback | the serve and home-launch tests above; the leak scan now covers `serve-` names | met |

**Documentation check.** The README section, help, man page and overlays match the code in codeo's own files and in a project rendered with another codename. Two statements are untrue as written: the README, `docs/first-workflow.md` and the changelog say `/codeo:init` asks the service first, which an adopted project's existing overlay never does (F27); and `docs/troubleshooting.md` and the README tell the engineer that `gh auth login` stores the token in `gh`'s config file, which is not what `gh` does on a host with a credential store (F28).

**Findings**

- **F26 — blocking — `/codeo:implement`'s.** `codeo serve install` (`.devcontainer/codeo-serve.sh:294` and `:382`, template copy too) requires the image `codeo-dev:codeo-<owner>-home`. `resolve_name` in `codeo-container.sh` (lines 225-244) keeps using a legacy `codeo-home` when no owner-named container exists, and that container's image is `codeo-dev:codeo-home`; `codeo home` and `codeo home --rebuild` re-create it under the legacy name, so the owner-named image is never built. Verified in the code. Effect: every engineer upgrading from before owner naming gets "the image … is missing; run codeo home first" from `install`, forever, and the setup steps (README steps 1 and 6) do not cover it. `check` (`has_volume`) has the same dependency. What must change: fall back to the legacy image when the owner-named one is missing, or detect a legacy home and say to remove it first; add a test for the legacy case.
- **F27 — blocking — `/codeo:implement`'s.** `templates/containers/.codeo/overlays/init.md` is a seed file: `scripts/containers.sh` writes seeds only when absent and `--force` skips them (`codeo_template_is_seed`, lines 95 and 124). A project that already has the overlay keeps the old text and `/codeo:init` never calls `home-launch.sh`, yet `changelog.d/267.md` (bullet 4), the README ("With it set up, `/codeo:init #<N>` … ends with the container … running") and `docs/first-workflow.md` say it does. What must change: a setup step and a changelog line telling existing projects to bring the overlay's host-workflow paragraph up to date (delete the seed and re-render, or merge by hand), so the docs are true for them.
- **F28 — blocking — `/codeo:implement`'s.** `docs/troubleshooting.md` and the README (the paragraph "When `docker` is not found", added for round 4's F24) say `gh auth login` stores the token in `gh`'s config file, which `sshd` sessions read. `gh auth login --help` shows plain-text storage needs `--insecure-storage`; with a credential store the token goes back into the keyring and every start still fails with `serve: failed: track: …`. The fix I accepted last round was wrong in its detail. What must change: say `gh auth login --insecure-storage`, or give the service the token another way, and say what that costs.
- **F29 (non-blocking)** — `/codeo:implement`'s: a second `codeo serve install` stops at "already installed" without refreshing `client.conf` or `known_hosts` on the volume, so a changed `CODEO_SERVE_PORT` or a rotated host key makes `home-launch.sh` fail with ssh exit 255, reported as "did not answer". Document "uninstall, then install" for these, or compare the volume's files on reinstall (`codeo-serve.sh:400-402`).
- **F20 (non-blocking, carried from round 4, re-found)** — `drop_line` (`codeo-serve.sh:349-363`) says it keeps the file mode but always sets 600 and replaces a symlinked `authorized_keys` with a regular file.
- **F30 (non-blocking)** — `/codeo:implement`'s: `serve: failed: the container started but its lock was not taken` (`codeo-serve.sh:240`) leaves a container that the overlay's manual commands cannot start again; the overlay should single this reason out ("attach and fix the TODO").
- **F31 (non-blocking)** — `/codeo:implement`'s: two concurrent `start` requests for one issue race at the container-name conflict; a per-issue `flock` would close it.
- **F32 (non-blocking)** — `/codeo:implement`'s: README line 391 says the script runs only `codeo-container.sh issue` or a read-only `docker inspect` and `docker exec … test`; it also runs `git ls-remote`, `git init --bare` and `git fetch` for the branch check.
- **F33 (non-blocking)** — `/codeo:implement`'s: `codeo update --version <tag older than the file>` now fails because `codeo-serve.sh` is missing from that release; one line in `docs/updating.md` (the same pattern as `codeo-host.sh` and `codeo-track.sh`).
- **F34 (non-blocking)** — no automated test that a caller without the key is refused; it rests on sshd and the manual live check, which has not run.
- **F21-F25 recap.** F21 and F24 are fixed (see above); F22, F23 and F25 from round 4 stand as non-blocking and are not re-raised.
- **F5 (non-blocking)** — `/codeo:plan`'s: the footprint omits the eleven paths printed above; still a first-round plan.

No issue was filed for this pass.

**Routing.** F26, F27 and F28 are blocking and are the code and docs not matching what they promise, so they are `/codeo:implement`'s. F26 and F27 are the two ways the feature fails to reach existing users, and F28 sends the engineer in a loop on a desktop host; F29 to F33 may be fixed in the same edit or left. Then `/codeo:qc` runs the whole pass again.

**Verdict: back to `/codeo:implement`.**

### Round 6 — 2026-12-04

Graded base: bc6709b4600e8afa57b1ca2ab05ebcfd08fa49da

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, so no `Behind:` line. Graded head: `c1a9615`. Round 5's F26, F27 and F28 (blocking in round 5) are fixed by `5687716`, `e5add39` and `405d828`; F29, F30, F32 and F33 by `8884a4e`, `5b87e6f`, `9cfce10` and `5fbb8e2`.

**Commands and output**

- `overlap.sh 267`: exit 0, nothing printed.
- `scope.sh origin/main HEAD`: `suite.shell=true`.
- Build: the `shell` suite's `build` is `true`; exit 0.
- Test: `bash tests/run.sh` printed `all cases passed`, exit 0 (log `/tmp/claude-1000/s/116096297269/scratchpad/qc6-suite.log`).
- `overlap.sh --outside 267`: printed the same eleven paths as before (F5).
- Independent review (opus, read-only; rendered a project with codename `zeta` and found the volume, image, container, lock path and overlay names consistent; ran the serve, home-launch, host-launch, init-overlay and codeo-command tests, all passing): assessment "With fixes", no Critical, three Important, nine Minor. I checked the three Important against the code and the README before classifying them.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | With the service running, `/codeo:init #<N>` in the home container ends with `codeo-<N>` running on the host and its lock taken, with no host terminal | stubbed tests in `tests/serve.test.sh`, `tests/home-launch.test.sh`, `tests/host-launch.test.sh`; the real start needs the engineer's host (`tests/serve-live.sh`, not run). A fresh setup reaches it; the documented upgrade order does not for a VS Code-made legacy home (F35), and an upgrader who does not refresh the host scripts ends with a home container that lacks the mount (F36) | not met — for an upgrader following the README in order (F35, F36); for a fresh setup in codeo's own repository it is untestable here, the real start needing the engineer's host |
| 2 | Without the service, init behaves as it does today and prints the manual commands | `tests/home-launch.test.sh` `t_no_config_falls_back`, `t_unreachable_falls_back`; `tests/init-overlay.test.sh` | met |
| 3 | The service refuses an unknown or malformed request and runs no other container command | `tests/serve.test.sh` `t_start_rejects_bad_number`, `t_start_rejects_bad_branch`, `t_start_rejects_extra_words`, `t_unknown_verb_refused`, `t_refusal_runs_nothing`, `t_start_runs_only_container_issue` | met |
| 4 | A caller that is not the home container is refused | the forced-command key (`restrict,command=...`); sshd's key check, shown only by the manual `tests/serve-live.sh` (not run) | met — as "no key, no access"; no automated test (F34) |
| 5 | The home container still has no container engine and no Docker socket | `tests/host-launch.test.sh` `t_home_run_mounts_serve_volume_read_only`; `tests/home-launch.test.sh` `t_home_has_no_engine_calls` | met |
| 6 | VS Code can attach to the started container (documented steps) | `.devcontainer/README.md` "Attach to the new container"; the init overlay carries the same steps | met |
| 7 | The service and its docs state the Linux-only scope | `need_linux` in `.devcontainer/codeo-serve.sh`; README first sentence; `codeo.1` (WSL is not refused, F41) | met |
| 8 | Tests cover the request validation, the refusal cases and the no-service fallback | the serve and home-launch tests above; the leak scan covers `serve-` names | met |

**Documentation check.** The README, help, man page, overlays and troubleshooting entry match the code, with these exceptions: the setup steps, followed in order, fail for a VS Code-made legacy `codeo-home` (F35) and never say to refresh the host scripts first (F36); `docs/troubleshooting.md` says `home-launch.sh ping` "says why" the service did not answer, while the client discards ssh's error on exit 255 (F37); one backtick is unbalanced there (F38).

**Findings**

- **F35 — blocking — `/codeo:implement`'s.** `.devcontainer/README.md` setup steps 1 to 2 and 6 (and the die message at `.devcontainer/codeo-serve.sh:391`): a legacy `codeo-home` opened through VS Code's "Clone Repository in Named Container Volume" has an image `vsc-…`, not `codeo-dev:codeo-home`. Step 1 (`codeo home`) finds the running legacy container through `resolve_name` and builds nothing, so step 2 (`codeo serve install`) dies with "the image … is missing; run codeo home first". Only step 6 (`codeo home --rebuild`) produces the image, and step 6 itself says install then "finds its image", which contradicts the numbering. Following the steps in order dead-ends. Change: put the rebuild before the install in the steps (Dockerfile edit, refresh scripts, `codeo home --rebuild`, then `codeo serve install`), or make the install error say `codeo home --rebuild` when a legacy container exists without the image; keep the legacy-image fallback tested.
- **F36 — blocking — `/codeo:implement`'s.** `ensure_home` (`.devcontainer/codeo:850`) downloads only missing scripts. An upgrader who gets the new `codeo` keeps the old `codeo-container.sh` in `~/codeo`; `codeo serve` works (`codeo-serve.sh` is missing, so it is fetched), but `codeo home --rebuild` then runs the old container script and recreates the home container without the serve mount and `--add-host`. `codeo serve check` still reports all three parts present and `/codeo:init` falls back forever. The README setup steps never say to refresh the scripts. Change: a first step "`codeo update`" (and, in another project, refresh the managed files with `containers.sh --force` and commit them to the base branch before the rebuild); ideally `check` also reports whether the home container mounts the volume (see F43).
- **F37 (non-blocking)** — `/codeo:implement`'s: `.devcontainer/scripts/home-launch.sh:138-142` prints "the host service did not answer" and exits 3 on ssh exit 255 before `cat "$err"`, so a host-key mismatch, refusal, auth or DNS failure all look alike, while `docs/troubleshooting.md:30` says `ping` "says why". Print ssh's last error line before the exit-3 line (the helper is a managed file, so stamp and re-render).
- **F38 (non-blocking)** — `docs/troubleshooting.md:30`: an unbalanced backtick ("sits in `gh's hosts file"; 29 backticks on the line) breaks the rendering of the rest of the bullet.
- **F39 (non-blocking)** — `docs/updating.md:166,190`: the example shows `codeo-serve.sh [7.1 kB]` and totals to match; the file is about 22 kB.
- **F40 (non-blocking)** — `changelog.d/267.md:8`: a missing full stop ("or the request fails Its text lives…").
- **F41 (non-blocking)** — `.devcontainer/codeo-serve.sh:376-377`: the message says WSL is unsupported, but `uname -s` is `Linux` on WSL, so `install` proceeds there.
- **F42 (non-blocking)** — init overlay (both copies), timeout branch: a timed-out first start that is still building looks `missing` to `status`, inviting a parallel `codeo issue`; say that `missing` or `running lock not taken` soon after a timeout can mean the start is in progress, and to check again.
- **F43 (non-blocking)** — `codeo serve check` does not compare the volume's key with the `authorized_keys` line and does not check that the home container mounts the volume; a passing check does not prove the service works (carries F25).
- **F44 (non-blocking)** — the service's `status` names only the owner-named container; a legacy `codeo-<N>` for the same issue makes `start` fail with "already exists" while `status` says `missing`.
- **F45 (non-blocking)** — `.devcontainer/codeo:857`: every `codeo` command that calls `ensure_home` now hard-fails when `codeo-serve.sh` cannot be downloaded (a mirror or base branch without it, or offline), though only `codeo serve` uses it; the same pattern as the other scripts.
- **F20, F22, F23, F25, F31, F34 and F5** stand as recorded in rounds 4 and 5 and are not re-raised (F22 re-found by the reviewer: a network failure or the 60-second timeout in `ls-remote` or `fetch` reads as "branch is not on origin").

No issue was filed for this pass.

**Routing.** F35 and F36 are blocking: the README's own order of steps fails for the upgrader the previous round fixed the code for, and one missing first step leaves a home container without its mount while `check` reports success. Both are documentation and ordering corrections, with a small message change in F35's second option; they are `/codeo:implement`'s. F37 to F45 may be done in the same edit (F37, F38 and F39 are one-line changes) or left. Then `/codeo:qc` runs the whole pass again.

**Verdict: back to `/codeo:implement`.**

### Round 7 — 2026-12-05

Graded base: bc6709b4600e8afa57b1ca2ab05ebcfd08fa49da

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, so no `Behind:` line. Graded head: `0af7ef9`. Round 6's F35 and F36 (blocking in round 6) are fixed by `14a6692` and `4bf8921`; F37 to F40 by `00593b5`, `a2490c7`, `9e5f58f` and `43d62d1`; F43 (the mount line in `check`) by `14a6692`.

**Commands and output**

- `overlap.sh 267`: exit 0, nothing printed.
- `scope.sh origin/main HEAD`: `suite.shell=true`.
- Build: the `shell` suite's `build` is `true`; exit 0.
- Test: `bash tests/run.sh` printed `all cases passed`, exit 0 (log `/tmp/claude-1000/s/116096297269/scratchpad/qc7-suite.log`).
- `scripts/containers.sh --check`: exit 0, every file ok (the reviewer ran it too).
- `overlap.sh --outside 267`: printed the same eleven paths as before (F5).
- Independent review (opus, read-only; ran the serve, home-launch, init-overlay, codeo-command and host-launch tests, all passing; followed the README setup in order for a fresh host, an upgrader with an owner-named home and a VS Code-made legacy `codeo-home`, and found all three work): assessment "ready", no Critical findings, nothing in the forced-command path that breaks security. I checked its findings 2 and 5 against `.devcontainer/codeo-container.sh:480-486` and `.devcontainer/codeo:248` and they hold; the total in `docs/updating.md` (F48) I found myself.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | With the service running, `/codeo:init #<N>` in the home container ends with `codeo-<N>` running on the host and its lock taken, with no host terminal | stubbed tests in `tests/serve.test.sh`, `tests/home-launch.test.sh`, `tests/host-launch.test.sh`; the real start needs the engineer's host (`tests/serve-live.sh`, not run) | untestable here — met in code; the README setup now works in order for the three cases above |
| 2 | Without the service, init behaves as it does today and prints the manual commands | `tests/home-launch.test.sh` `t_no_config_falls_back`, `t_unreachable_falls_back`; `tests/init-overlay.test.sh` | met |
| 3 | The service refuses an unknown or malformed request and runs no other container command | `tests/serve.test.sh` `t_start_rejects_bad_number`, `t_start_rejects_bad_branch`, `t_start_rejects_extra_words`, `t_unknown_verb_refused`, `t_refusal_runs_nothing`, `t_start_runs_only_container_issue` | met |
| 4 | A caller that is not the home container is refused | the forced-command key (`restrict,command=...`); sshd's key check, shown only by the manual `tests/serve-live.sh` (not run) | met — as "no key, no access"; no automated test (F34) |
| 5 | The home container still has no container engine and no Docker socket | `tests/host-launch.test.sh` `t_home_run_mounts_serve_volume_read_only`; `tests/home-launch.test.sh` `t_home_has_no_engine_calls` | met |
| 6 | VS Code can attach to the started container (documented steps) | `.devcontainer/README.md` "Attach to the new container"; the init overlay carries the same steps | met |
| 7 | The service and its docs state the Linux-only scope | `need_linux` in `.devcontainer/codeo-serve.sh`; README first sentence; `codeo.1` (WSL is not refused, F41) | met |
| 8 | Tests cover the request validation, the refusal cases and the no-service fallback | the serve and home-launch tests above, `t_check_reports_the_home_container_mount`, `t_unreachable_falls_back` (now checks ssh's own line first) | met |

**Documentation check.** The README setup (now `codeo update`, Dockerfile, `codeo home --rebuild`, `codeo serve install`, `sshd`, `check`, overlay), the troubleshooting entry and the changelog match the code, with the exceptions F46 to F49 below, all non-blocking.

**Findings**

- **F46 (non-blocking)** — `.devcontainer/README.md:362` (setup step 3): says the rebuild of a legacy `codeo-home` builds the owner-named image `codeo-dev:codeo-<owner>-home`. The image is named after the resolved container (`codeo-dev:$name`, `.devcontainer/codeo-container.sh:480-486`), so a legacy `codeo-home` gets `codeo-dev:codeo-home`. `install` still works because `choose_image` accepts it; only the sentence is untrue.
- **F47 (non-blocking)** — `.devcontainer/codeo:248` (the `codeo serve` help) and the man page text built from it say "run codeo home first"; for a home container that lacks the mount, plain `codeo home` reuses it and `codeo home --rebuild` is the command (the README and the install error say so).
- **F48 (non-blocking)** — `docs/updating.md:169,193`: the size example was corrected to `22.3 kB` but the totals still read `184.5 kB`; the six files add up to 199.7 kB.
- **F49 (non-blocking)** — the README setup never tells the engineer that `gh` must work under `sshd` before the first start; the advice (`gh auth login --insecure-storage`) sits later in the section and in troubleshooting, so a desktop Linux host with `gh`'s default keyring storage gets a working `ping` and every `start` falling back (carries F28).
- **F50 (non-blocking)** — `.devcontainer/codeo-serve.sh:179-187`: the branch check reports "not on origin" for a private repository whose credentials do not work under `sshd`, and the blob fetch of the `init.md` check may sit outside the `git_t` timeout (the reviewer reasoned this, did not run it); carries F22.
- **F34 stands, not re-raised, and the reviewer rated it Important** — no automated test refuses a caller without the key. It rests on `sshd` and `tests/serve-live.sh`; I keep it non-blocking as in rounds 4 to 6.
- **F20, F22, F23, F25, F31, F41, F42, F44, F45 and F5** stand as recorded and are not re-raised.

No issue was filed for this pass.

**Routing.** No finding blocks the merge. The round 6 blockers are fixed and the README setup now works in order for a fresh host, an upgrader and a VS Code-made legacy home. What stays with the engineer: `bash tests/serve-live.sh` on a Linux host, then a real `/codeo:init` and a VS Code attach, which no round has run; and the plan's footprint gap (F5).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-04 — round 1: three blocking findings (uninstall fails with the home container's volume, `check` is not a health check, init overlay wording), back to implement · cost: codeo 1.0.14 · 9m · opus-5-5 230k in + 2.6M cached / 19k out · sonnet-5-5 153k in + 865k cached / 6k out
- 2026-12-04 — round 2: four blocking findings (non-default CODEO_HOME, two projects on one host, openssh-client for existing Dockerfiles, first start outlives the init call), back to implement · cost: codeo 1.0.14 · 6m · opus-5-5 347k in + 3.8M cached / 32k out · sonnet-5-5 29k in + 677k cached / 6k out
- 2026-12-04 — round 3: stopped at step 2, conflict with origin/main after #199 merged (8 files), back to implement · cost: codeo 1.0.14 · 0m · opus-5-5 268k in + 897k cached / 3k out
- 2026-12-04 — round 4: one blocking finding (template names the serve volume with a hard-coded codeo, so the feature fails in every other project), back to implement · cost: codeo 1.0.14 · 7m · opus-5-5 454k in + 4.2M cached / 35k out · sonnet-5-5 24k in + 675k cached / 5k out
- 2026-12-04 — round 5: three blocking findings (install fails for a legacy home, adopted projects keep the old init overlay, wrong gh advice), back to implement · cost: codeo 1.0.14 · 9m · opus-5-5 293k in + 4.3M cached / 34k out · sonnet-5-5 25k in + 322k cached / 5k out
- 2026-12-04 — round 6: two blocking findings (setup order dead-ends for a legacy home, host scripts never refreshed), back to implement · cost: codeo 1.0.14 · 9m · opus-5-5 345k in + 3.8M cached / 35k out · sonnet-5-5 124k in + 759k cached / 7k out
- 2026-12-05 — round 7: no blocking findings (five minor documentation items, F46-F50), clear to close · cost: codeo 1.0.14 · 7m · opus-5-5 255k in + 2.7M cached / 26k out · sonnet-5-5 141k in + 658k cached / 4k out
