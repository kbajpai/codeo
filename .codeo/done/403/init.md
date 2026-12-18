# Issue #403 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/403 |
| Branch | `feat/403-auto-fast-forward-home-checkout` |
| Owner | kbajpai |
| Updated | 2026-12-17 |

## Where this stands

Branch `feat/403-auto-fast-forward-home-checkout` cut off `main` at `6d7dad7a456ec3264dcbac334114c1dcd267d034`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-17 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/403 — Auto-fast-forward the home checkout on entry and home skills |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/403-auto-fast-forward-home-checkout` off `main` at `6d7dad7` |
| Board | Ready → In progress |

**Problem.** Engineers must remember to run `git pull` by hand in the home checkout (the `codeo-<owner>-home` container or the host `codeo-home` clone), so scripts, overlays and `.codeo/config.json` pins go stale against `origin/main`. Entering the home checkout (`codeo home`, `codeo shell home`, `codeo go`, `codeo done`) or running a home skill (`/codeo:init`, `/codeo:triage`, `/codeo:wiki`, `/codeo:cleanup`) should do a timeout-bounded `git pull --ff-only`, only on a clean base branch, never discarding, stashing, rebasing or resetting anything. Dirty, ahead, diverged or offline states print one short non-fatal notice; up to date stays quiet; a fast-forward prints one summary line. In the home container, a fast-forward that moves `plugin.ref` or `plugin.sha` runs `.devcontainer/scripts/plugins.sh` and reminds the engineer to restart an open Claude session.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] In a clean home checkout behind `origin/<baseBranch>`, `codeo shell home` (and `codeo home`) fast-forwards to `origin/<baseBranch>` and prints a single concise line.
- [ ] In a clean home checkout already at `origin/<baseBranch>`, the check adds no noisy output.
- [ ] In a dirty, ahead, or diverged home checkout, no files or refs are modified and a single non-fatal notice is printed.
- [ ] When `origin` is unreachable or times out, the command still succeeds (non-fatal notice) within the timeout bound.
- [ ] Inside the home container, when fast-forwarding moves `plugin.ref` or `plugin.sha`, `plugins.sh` runs automatically to sync the container's plugin.
- [ ] Home skills (`/codeo:init`, `/codeo:triage`, `/codeo:wiki`, `/codeo:cleanup`) see the synced base branch without requiring a manual `git pull` first.
- [ ] `scripts/containers.sh --check` and `bash tests/run.sh` pass with tests covering clean fast-forward, already-current, dirty tree, diverged branch, offline failure, and plugin pin refresh.

**Out of scope.** Pulling or touching issue checkouts (`issue:<N>` role); auto-rebuilding the Docker image when `.devcontainer/Dockerfile` changes (a notice/TODO from `image-check.sh` is sufficient); auto-pulling during `codeo update` (tracked in #406).

**Open at intake.** None. Bash 3.2 / macOS portability is required for `devcontainer-start.sh` and `codeo-container.sh`, with the `timeout` → `gtimeout` fallback.

## Log

- 2026-12-17 — initialized: branch feat/403-auto-fast-forward-home-checkout off main at 6d7dad7a456ec3264dcbac334114c1dcd267d034 · cost: codeo 1.3.0 · 0m · sonnet-5-5 60k in + 398k cached / 4k out ·  · time: model 0m24s · tools 0m00s · network 0m07s · engineer 0m00s · idle 0m00s · wall 0m31s · on linux-x86_64
