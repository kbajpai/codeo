# Issue #555 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/555 |
| Branch | `fix/555-only-require-unlocked-macos-login` |
| Updated | 2026-12-22 |

## Where this stands

Read-only exploration is done; nothing is drafted yet. Q1-Q5 are open: Q1-Q3 are the two points the issue left to this step (clone-mode `done`, and the exact Docker condition for `go`), Q4 is whether a real Mac takes part in the proof, Q5 is an overlap with #554. The plan is drafted once they are answered. The calls I have made myself are under Notes; correct any of them in an answer.

## Questions

### Q1 — Does `codeo done` in clone mode (`CODEO_HOME_CLONE`, or the current directory as the home) still stop on a locked keychain?

**Why it matters:** it decides whether `cmd_done` keeps a `keychain_check` call at all, and one test and one doc sentence with it. In clone mode `done` runs `git fetch`, `cleanup.sh prove` (which calls `gh`), `codeo rm` and `intake.sh commit` on the host. It runs no `claude` and pulls no image. `git` and `gh` read the keychain only when the engineer's own setup keeps their credentials there (`gh`'s default store on macOS, git's `osxkeychain` helper); with `gh auth login --insecure-storage`, which an SSH host needs anyway, they do not.
**Options:**
- **No check in `done`, in either mode (recommended).** Nothing `done` runs is known to need the keychain. If `gh` or `git` cannot read a credential, `done` stops at its `prove` step with that tool's first line (`done: could not fetch …; nothing removed` or `done: could not prove #N finished: …`), before anything is removed.
- **Keep the check in clone mode.** The rule becomes "clone mode checks, container mode does not" for both commands. Simpler to state, but it blocks a clone-mode `done` over SSH that would have worked, which is the kind of refusal this issue removes.

**Answer:**

### Q2 — In container mode, when does `codeo go` count host Docker as needing the keychain?

**Why it matters:** this is the condition the issue asks the plan to settle, and it sets how much code and how many tests the change is. What I found: in container mode the only host Docker call of `go` that can read a credential is the image build of the `container` step, and only when that step falls back to this machine (`home-launch.sh start` exits 3 or 127, then `codeo issue <N> <branch>` runs here). `docker ps -a`, starting the stopped home container and `docker exec` read none. A start through the host service or a pool host runs under `sshd` with the credential-free `docker-config/config.json` from #381.
**Options:**
- **A: a precise check before `init`, worked out only when the keychain is locked (recommended).** An unlocked keychain costs nothing extra. When it is locked, in container mode, `go` refuses at the `home` step only when both hold: (1) the start will be on this machine, which it learns from `home-launch.sh ping` in the home container (exit 3 or a missing script means no service answers); and (2) Docker's active config, `${DOCKER_CONFIG:-~/.docker}/config.json`, can reach the keychain: the file is missing, or `credsStore` or a `credHelpers` value is `desktop` or `osxkeychain`, or it has none of `credsStore`, `credHelpers` and `auths` (the fallback to `docker-credential-osxkeychain` that #381 documented). Otherwise it goes on. The refusal comes before the branch is cut and names Docker, not `claude`. Cost: one `ping` round on a locked run (bounded by `CODEO_POOL_TIMEOUT` per host), and a rare race (the service answers the ping and then not the start) that ends in Docker's own error at the `container` step.
- **B: no check ahead of time in container mode; a hint at the failure.** `go` runs through. When the local `codeo issue` fails at the `container` step on a Mac with a locked keychain, `go` adds one line saying the keychain is locked and Docker may have needed it, with the unlock command and the existing `retry with codeo issue <N> <branch>`. Least code and never a false refusal, but the failure comes after `init` pushed the branch and moved the card.
- **C: the config test of A without the ping.** Refuses whenever the keychain is locked and Docker's config can reach it, even when a pool host would have started the container. Fails the issue's "pool/serve path" example, so I do not recommend it.

**Answer:**

### Q3 — Does a sandbox start (`codeo go <N> --sandbox`, or a saved sandbox default) count as needing the keychain?

**Why it matters:** a sandbox always starts on this machine through `sbx`, never through the service, so Q2's ping does not apply to it. `sbx login` saves its Docker sign-in in the login keychain (`.sbx/README.md`: over SSH it fails with `macOS Keychain denied access` until the keychain is unlocked), so `sbx` very likely reads it when it starts a sandbox. That a start fails on a locked keychain is not verified on a real Mac.
**Options:**
- **Yes: a locked keychain refuses a sandbox `go` before `init` (recommended).** The message says `sbx` reads it. Today's behaviour is kept for this one path, and the README says it is not verified.
- **No: let `sbx` fail or succeed by itself.** One branch less; when `sbx` does need the keychain the failure comes at the `container` step, after the branch is pushed.

**Answer:**

### Q4 — Does a real Mac take part in the proof before the merge?

**Why it matters:** this workflow's container is Linux, so every locked-keychain case is proved with the test stubs (`uname`, `security`, `docker` and `home-launch.sh` are stubbed in `tests/codeo-command-go-done-serve.test.sh`). A task on your Mac would be marked `Runs on: the engineer's host` and `/codeo:implement` would stop there for you to run it. The criteria name `tests/mac-check.sh`; the CI `macos` job runs it on every pull request, but it does not run the `codeo` command suites.
**Options:**
- **A: stubs and CI only (recommended).** No host task. The README keeps saying which behaviour is not verified on a real Mac. The first real run is yours after the next release.
- **B: one host task, `bash tests/mac-check.sh` in a checkout of this branch on the Mac.** Proves the same thing as the CI `macos` job, earlier.
- **C: B, and a live run over SSH with the keychain locked.** `bash .devcontainer/codeo done <a finished N>` from the branch's checkout must get past the keychain, and `CODEO_HOME_CLONE=<a home clone> bash .devcontainer/codeo go <N>` must refuse. It needs a finished issue whose container still exists, so say which number to use.

**Answer:**

### Q5 — #554 is in flight and touches `docs/troubleshooting.md`, `docs/setting-up.md` and `glob:changelog.d/**`. How do the two proceed?

**Why it matters:** this plan edits `docs/troubleshooting.md` (the sentence "On macOS the refusal comes before the keychain check" and the keychain entry), `docs/setting-up.md` (the `codeo go` and `codeo done` paragraph) and adds `changelog.d/555.md`. #554 (`fix/554-skip-host-only-gate-probes`, assignee kbajpai, step `plan`, waiting for `/codeo:implement`) lists `docs/troubleshooting.md`, `docs/setting-up.md` and `changelog.d/**` in its footprint. No `exclusive` resource overlaps. #556 (`feat/556-keep-codeo-progress-output-quiet`, at `init`) has no footprint yet, so there is nothing to compare; its title suggests it will touch `templates/containers/.devcontainer/codeo`, which this plan also changes.
**Options:**
- **Proceed and coordinate (recommended).** #554 edits the doctor and gate passages of the two pages and this plan edits the keychain and `go`/`done` passages; the changelog fragments are separate files. Whichever merges second rebases, and a conflict is unlikely.
- **Sequence after #554.** This plan waits for #554 to merge before `/codeo:implement`.
- **Re-scope.** Drop the two `docs/` pages from this issue; criterion 4 (the docs match the new behaviour) then cannot be met here.

**Answer:**

## Notes

Calls I made myself; each goes into the plan as written unless an answer corrects it.

- **Where the check runs.** `keychain_check` moves to after `home_pick` in `cmd_go`, inside the `home` step. In clone mode `go` refuses a locked keychain as today, before `claude` or any board, lease or `git` call; only the `security` and `role.sh` calls come first.
- **The message.** It keeps its opening and its unlock command, `codeo: the login keychain is locked, and <who> reads it; unlock it, then run this again: security -v unlock-keychain ~/Library/Keychains/login.keychain-db`, and `<who>` names only what applies: `claude` on this host (clone mode), `docker` for the build on this machine (Q2), `sbx` (Q3).
- **`go`'s step list.** The docs and the man page list eight steps starting with `keychain`; the progress output already numbers seven (`[1/7] home`). After the change `keychain` is no longer a step of its own and the list is the seven that are numbered.
- **One pull request.** The code, its tests, the re-stamped templates, the man page and the docs go together; `scripts/containers.sh --check` fails otherwise.
- **Plan shape.** An implementation plan under `docs/plans/`, no separate reference document: the behaviour is described in `.devcontainer/README.md`, which the plan updates.
- **No shared environment** is configured, so no task carries a lease marker. The `skill` resource is not touched (no file under `skills/**` or `tests/*-skill.test.sh`).
- The engineering plugin's skills are available; none was needed for the questions.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-22 — Q1-Q5 raised · cost: codeo 1.6.0 · 3m · fable-5-2 118k in + 1.1M cached / 15k out · time: model 2m38s · tools 0m04s · network 0m01s · engineer 0m00s · idle 0m00s · wall 2m43s · on macos-arm64
