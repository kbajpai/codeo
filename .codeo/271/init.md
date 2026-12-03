# Issue #271 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/271 |
| Branch | `feat/271-detect-when-dev-container-s` |
| Owner | kbajpai |
| Updated | 2026-12-03 |

## Where this stands

Draft, awaiting the engineer's approval: branch `feat/271-detect-when-dev-container-s` to be cut off `main` at `1b72fd4b084c99f6b4b18f7c7474e10499c22386`. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/271 — Detect when a dev container's image is older than .devcontainer/Dockerfile |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/271-detect-when-dev-container-s` off `main` at `1b72fd4` |
| Board | Ready → In progress |

**Problem.** A dev container can run an image built from an older Dockerfile than the one in the repository, and nothing says so. After #252 added `python3`, `codeo home --rebuild` built an image without it, because the build input can come from a remote ref, `CODEO_CONTEXT` or a stale copy of the scripts in `~/codeo`. The failure is silent and surfaces only when the tool is needed. The image should record what it was built from, and the container and `/codeo:doctor` should flag when that is not the Dockerfile in front of them.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] An image built by `codeo-container.sh` carries labels `codeo.dockerfile.sha256` and `codeo.ref`.
- [ ] The build prints a line `built from <commit>, Dockerfile <hash>`.
- [ ] `devcontainer-start.sh` prints a TODO line when the image's Dockerfile hash differs from the checkout's, naming `codeo home --rebuild` (or the issue form) as the fix.
- [ ] `/codeo:doctor` reports the same mismatch as a failure with the same fix.
- [ ] With matching hashes, neither reports anything.
- [ ] An image with no labels is reported as unverifiable, and the report says a rebuild adds them.
- [ ] A Dockerfile edited after the image was built is reported as a mismatch, whatever the build source was.

**Out of scope.** A `tools` list in `.codeo/config.json` checked with `command -v` (follow-up); defaulting the build context to the local checkout's `.devcontainer/` (follow-up); rebuilding automatically — the check reports, the engineer rebuilds.

**Open at intake.** None.

## Log

- 2026-12-03 — drafted by /codeo:init; not yet pushed.
