# Issue #381 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/381 |
| Branch | `fix/381-preserve-docker-desktop-cli-plugins` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Branch `fix/381-preserve-docker-desktop-cli-plugins` cut off `main` at `508162f19444ad90cccc09caeb9152d8c69843bd`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-13 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/381 — Preserve Docker Desktop CLI plugins in macOS docker-config and verify non-interactive Docker/gh health |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/381-preserve-docker-desktop-cli-plugins` off `main` at `508162f` |
| Board | Ready → In progress |

**Problem.** On a macOS host with Docker Desktop, `codeo serve` writes a credential-free `~/codeo/docker-config/config.json` (`{}`) and exports `DOCKER_CONFIG` to it, so `docker-credential-desktop` never touches the locked login Keychain under `sshd`. That also hides Docker CLI plugins (`buildx`, `compose`) from `~/.docker/cli-plugins` and Docker Desktop's app bundle, and `codeo-container.sh` needs BuildKit for its remote `.devcontainer` builds. Separately, `codeo serve check` does not surface non-interactive readiness: a stopped or paused Docker Desktop, or a `gh` token kept in the login keychain (fine in a GUI terminal, failing under `sshd`), only shows up when an issue start fails. The work keeps `config.json` credential-free but adds `cliPluginsExtraDirs` for the plugin directories that exist (paths validated against `codeo-serve.sh`'s character rules, bash 3.2/BSD compatible), makes `serve check` run `docker info` under `serve.conf`'s recorded `PATH`, `DOCKER_HOST` and `DOCKER_CONFIG`, and on macOS detects an unusable-without-keychain `gh` with a diagnostic pointing to `gh auth login --insecure-storage`, on both the controller and worker paths if #382 has split them. `.devcontainer/README.md` (*The keychain over SSH on macOS*, *Per platform -> macOS*) and `docs/troubleshooting.md` are updated.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] On macOS, `codeo serve install` and `codeo serve authorize` write `~/codeo/docker-config/config.json` with no `credsStore` and with `cliPluginsExtraDirs` listing existing Docker CLI plugin directories (such as `~/.docker/cli-plugins` and Docker Desktop's `cli-plugins` directory when present).
- [ ] Under `DOCKER_CONFIG=~/codeo/docker-config`, `docker build` does not invoke `docker-credential-desktop` / macOS Keychain for public base images, and `docker buildx` plugins remain discoverable.
- [ ] `codeo serve check` tests Docker reachability using `serve.conf`'s recorded `PATH`, `DOCKER_HOST`, and `DOCKER_CONFIG`, and fails with a clear message when Docker does not answer.
- [ ] On macOS, `codeo serve check` detects when `gh` authentication is not usable non-interactively (including a token stored only in the login keychain rather than `--insecure-storage`) and reports a clear diagnostic pointing to `gh auth login --insecure-storage`.
- [ ] Existing `serve.test.sh` and `serve-portable.test.sh` cases pass, plus new tests covering `cliPluginsExtraDirs` generation (present vs absent directories, no `credsStore`), `serve check` Docker verification, and the macOS `gh` non-interactive readiness check.
- [ ] `.devcontainer/README.md` and `docs/troubleshooting.md` are updated to match; `bash tests/run.sh`, `containers.sh --check`, and `man-embed.sh --check` pass.

**Out of scope.** Replacing Docker Desktop with Colima or OrbStack (Docker Desktop remains a supported engine on macOS). Private container registry authentication under `sshd`. Enforcing `controller` / `worker` host roles (#382).

**Open at intake.** None. The issue notes it is order-independent with #382 (controller/worker roles): if #382 has already split `codeo serve check`, both checks run on both paths. #382 is already on `main` (commit 56f0b67), so plan should check the split `check` code.

## Log

- 2026-12-13 — initialized: branch fix/381-preserve-docker-desktop-cli-plugins off main at 508162f19444ad90cccc09caeb9152d8c69843bd · cost: codeo 1.1.1 · 0m · sonnet-5-5 22k in + 353k cached / 4k out · time:  · time: model 0m18s · tools 0m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m30s · on linux-x86_64
