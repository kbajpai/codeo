# Issue #335 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/335 |
| Branch | `fix/335-tests-serve-live-sh-prints` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Round 1, answers in (Q1, Q2). The plan is drafted in `docs/plans/2026-12-12-serve-live-preconditions-335.md` and was approved on 2026-12-12; agy did not run (exit 14) and was skipped on the engineer's say-so.

What exploration found:

- **The gap.** The precondition step is `tests/serve-live.sh:298-313`: `need()` prints one `FAIL precondition: <detail>` line through `fail` and calls `summary`, which exits 1. It checks the platform, the owner, `docker`, `docker info`, `ssh-keygen`, the home image and the two clone scripts, then prints `ok preconditions`. Nothing asks `gh` and nothing looks at the host key.
- **What the service asks.** `.devcontainer/codeo-serve.sh:130` runs `gh api user -q .login` and dies with `cannot tell who you are` when it prints nothing; `:751-752` reads `${CODEO_SSHD_KEY:-/etc/ssh/ssh_host_ed25519_key.pub}` and dies with `the host key … is not readable`. The two new preconditions will ask exactly these, in the same way (the `CODEO_SSHD_KEY` override included), so the precondition and the service cannot disagree.
- **The header.** The `# Needs:` line (`tests/serve-live.sh:7-8`) names a running `sshd` but not `gh`; it gains `gh` signed in. The step list at `:32` and the exit status line at `:62` already cover "a precondition is missing".
- **Order.** `print_platform` (`:280-296`) runs `serve check` before the preconditions and swallows its failure, so the first line stays `platform: …`; the new checks go after `ssh-keygen` and before the image check (see Q1 for why the order matters).
- **The test.** `tests/host-launch.test.sh:516` (`t_serve_live_documents_pool_and_platform`) is the only suite case that runs the live script, and only with `--help` and bad flags. The suite already runs scripts under `env -i` with a stub `docker`, `gh` and `id` on `PATH` (`hl_setup`, `hl_run`), so two new cases can run `serve-live.sh` with a stub `gh` that prints no login, and with `CODEO_SSHD_KEY` pointing at a file that is not there, and assert exactly one `FAIL precondition:` line, no `ok preconditions`, no `serve install`, exit 1.
- **Documentation.** `docs/setting-up.md:103`, `docs/quickstart.md:168` and `.devcontainer/README.md:385-386` mention the live script but say nothing about its preconditions; no page moves. A `changelog.d/335.md` entry follows the existing convention.
- **Other workflows.** #357 (plan, working) touches `scripts/review.sh`, its tests, `docs/review-engine.md`: no shared path. #363 and #371 are at init with no footprint and no changed paths, so there is nothing to compare yet.

## Questions

### Q1 — The live script works out the owner differently from the service. Fix it here, file it, or leave it?

**Why it matters:** `tests/serve-live.sh:233-246` takes the owner from `CODEO_OWNER`, else `owner=` in `serve.conf`, else `id -un`; the service (`.devcontainer/codeo-serve.sh:128-133`) and the launcher take it only from `gh api user` and ignore `CODEO_OWNER`. The script's comment says "keep in step", and it is not. On a host with no install yet, where the Unix user differs from the GitHub login, the script looks for `codeo-dev:codeo-<unix user>-home`, and the engineer gets `FAIL precondition: the image … does not exist; run 'codeo home' once` for an image that exists under the login's name. Since the new precondition already asks `gh` for the login, using that answer as the owner is about ten lines in the same block; it also changes the header's `<owner>` paragraph (`:9-11`) and one more test case. Left alone, the new `gh` precondition goes before the image check and the owner logic stays as it is.
**Options:** fix it here, the owner becomes the login the new precondition reads (recommended: same block, same cause of a misleading precondition) · file it as its own issue through `/codeo:issue` and leave the code alone here · leave it, not a problem in practice.

**Answer:**
Fix it here, the owner becomes the login the new precondition reads (the recommended option; "go with your picks", 2026-12-12).

### Q2 — Is the stubbed suite case the proof, or do you also want a run on a real host?

**Why it matters:** the two acceptance criteria say "on a host with an invalid `gh` token" and "on a host with no `sshd`". The suite case proves both with stubs in this container (`bash tests/run.sh`), and that alone lets `/codeo:qc` grade them. A real-host run adds a task marked `Runs on: the engineer's host`, which the implementation step stops at until you run it and paste the output. That task's commands cannot be shell-neutral (a bad token is `GH_TOKEN=x bash tests/serve-live.sh` in bash but not in PowerShell), so if you want it I also need the shell you type in on that host.
**Options:** the stubbed suite cases only (recommended: the checks are two lines each, and the stubs exercise the same lines a host would) · also one host task; name the host's shell (bash, zsh, PowerShell) · also a host task on each of Linux, macOS and WSL2; name each shell.

**Answer:**
The stubbed suite cases only, no host task (the recommended option; "go with your picks", 2026-12-12).

## Notes

- 2026-12-12 — calls made without asking, to correct at the draft if wrong: the `gh` check is two `need` lines, `gh is not installed` and `gh has no usable login (gh api user printed none); run 'gh auth login'`; the `sshd` check is the service's own test of `${CODEO_SSHD_KEY:-/etc/ssh/ssh_host_ed25519_key.pub}`, readable and a regular file, with the fix named as installing `sshd` and starting it once. Whether `sshd` is running and reachable from a container is not checked: the issue asks only for "not installed", and the ping check already reports the other.
- 2026-12-12 — one pull request; the output is a plan under `docs/plans/`, no reference document.

- 2026-12-12 — agy not run: unusable output (exit 14); the engineer said to go on without agy, and approved the plan as drafted.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-12-serve-live-preconditions-335.md` (unstaged, awaiting the engineer's commit) |
| Shape | a plan under `docs/plans/`, no reference document: three tasks, one pull request |

**Decisions.** Q1: the live script's owner becomes the `gh` login the new precondition reads, replacing its `CODEO_OWNER` / `serve.conf` / `id -un` lookup, so it matches the service. Q2: the proof is stubbed suite cases in `tests/host-launch.test.sh` (`bash tests/host-launch.test.sh`, then `bash tests/run.sh`); no task runs on the engineer's host. Three precondition lines (`gh` installed, `gh` prints a login, the host key from `CODEO_SSHD_KEY` readable) go through the existing `need`, so each missing prerequisite is one `FAIL precondition:` line and a stop.

**Rejected.** Checking that `sshd` runs or is reachable (the issue asks only for "not installed"); installing `gh` or `sshd` (out of scope); filing the owner mismatch as a separate issue (Q1); a real-host task (Q2).

**Documentation.** No page moves; the script's own header and `changelog.d/335.md` are the documentation tasks (Task 3). No intake question was resolved. No `/codeo:issue` filed; the `engineering` skills were not needed (no new component or technology choice). agy did not run (exit 14) and was skipped.

### Footprint

```
files:      tests/serve-live.sh, tests/host-launch.test.sh, changelog.d/335.md, docs/plans/2026-12-12-serve-live-preconditions-335.md
wiki:       none
exclusive:  none
sequenced:  none
```


## Log

- 2026-12-12 — Q1-Q2 raised · cost: codeo 1.1.1 · 1m · fable-5-2 77k in + 785k cached / 8k out · time: model 1m14s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m21s · on linux-x86_64
- 2026-12-12 — Q1-Q2 answered; plan drafted, awaiting approval (agy exit 14) · cost: codeo 1.1.1 · 4m · fable-5-2 80k in + 882k cached / 9k out · sonnet-5-5 99k in + 686k cached / 11k out · time: model 2m42s · tools 0m33s · network 0m00s · engineer 0m58s · idle 0m00s · wall 4m13s · on linux-x86_64
- 2026-12-12 — planned: docs/plans/2026-12-12-serve-live-preconditions-335.md · cost: codeo 1.1.1 · 6m · fable-5-2 80k in + 882k cached / 9k out · sonnet-5-5 103k in + 1.4M cached / 14k out · time: model 3m07s · tools 0m42s · network 0m00s · engineer 1m46s · idle 0m00s · wall 5m35s · on linux-x86_64
