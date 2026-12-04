# Issue #267 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/267 |
| Branch | `feat/267-host-service-that-starts-issue` |
| Updated | 2026-12-04 |

## Where this stands

Round 3 stopped at step 2: the branch conflicts with `origin/main` after #199 merged. Verdict: back to `/codeo:implement` to merge it. Next: `/codeo:implement`.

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

## Log

- 2026-12-04 — round 1: three blocking findings (uninstall fails with the home container's volume, `check` is not a health check, init overlay wording), back to implement · cost: codeo 1.0.14 · 9m · opus-5-5 230k in + 2.6M cached / 19k out · sonnet-5-5 153k in + 865k cached / 6k out
- 2026-12-04 — round 2: four blocking findings (non-default CODEO_HOME, two projects on one host, openssh-client for existing Dockerfiles, first start outlives the init call), back to implement · cost: codeo 1.0.14 · 6m · opus-5-5 347k in + 3.8M cached / 32k out · sonnet-5-5 29k in + 677k cached / 6k out
- 2026-12-04 — round 3: stopped at step 2, conflict with origin/main after #199 merged (8 files), back to implement · cost: codeo 1.0.14 · 0m · opus-5-5 268k in + 897k cached / 3k out
