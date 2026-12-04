# Issue #267 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/267 |
| Branch | `feat/267-host-service-that-starts-issue` |
| Updated | 2026-12-04 |

## Where this stands

Round 1 is finished. Verdict: back to `/codeo:implement` with three blocking findings. Next: `/codeo:implement`.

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

## Log

- 2026-12-04 — round 1: three blocking findings (uninstall fails with the home container's volume, `check` is not a health check, init overlay wording), back to implement · cost: codeo 1.0.14 · 9m · opus-5-5 230k in + 2.6M cached / 19k out · sonnet-5-5 153k in + 865k cached / 6k out
