# Issue #271 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/271 |
| Updated | 2026-12-02 |

## Where this stands

Drafted from the engineer's brief. Scope fixed: layers 1 and 2. Layer 3 and the local-context default are out of scope. Awaiting review at the gate.

## Questions

None open. The scope was set in the brief: stamp the image (layer 1), check for drift at start and in doctor (layer 2).

## Notes

Evidence: `codeo home --rebuild` built an image whose step 5 installed `shellcheck` only, while `.devcontainer/Dockerfile` on origin/main installs `shellcheck python3` (#252). The container had no python3 and nothing said so.

## Draft

**Title:** Detect when a dev container's image is older than .devcontainer/Dockerfile

### Description

A dev container can run an image built from an older Dockerfile than the one in the repository, and nothing says so. After #252 added `python3` to `.devcontainer/Dockerfile`, `codeo home --rebuild` built an image without it (its build step 5 installed `shellcheck` only), so `python3` was missing in `codeo-home`. The build input can come from a remote ref, `CODEO_CONTEXT` or a stale copy of the scripts in `~/codeo`, and nothing checks the result.

### Motivation / Context

Any package added to the Dockerfile later can go missing the same way. The failure is silent and surfaces only when someone needs the tool. The image should say what it was built from, and the container should flag when that is not the Dockerfile in front of it. #200 added the same kind of check for plugin and config version skew.

### Key Requirements

- A built image records what it was built from: the Dockerfile's content hash and the commit of the source it came from.
- The build prints what it built from, so a wrong source is visible straight away.
- Starting a container, and `/codeo:doctor`, compare the image's recorded Dockerfile hash with the hash of the checkout's `.devcontainer/Dockerfile`, and report a mismatch with the command that fixes it.
- An image built before this change has no record. That is reported as "cannot tell", not as a mismatch.

### Acceptance Criteria

- [ ] An image built by `codeo-container.sh` carries labels `codeo.dockerfile.sha256` and `codeo.ref`.
- [ ] The build prints a line `built from <commit>, Dockerfile <hash>`.
- [ ] `devcontainer-start.sh` prints a TODO line when the image's Dockerfile hash differs from the checkout's, naming `codeo home --rebuild` (or the issue form) as the fix.
- [ ] `/codeo:doctor` reports the same mismatch as a failure with the same fix.
- [ ] With matching hashes, neither reports anything.
- [ ] An image with no labels is reported as unverifiable, and the report says a rebuild adds them.
- [ ] A Dockerfile edited after the image was built is reported as a mismatch, whatever the build source was.

### Out of Scope

- A `tools` list in `.codeo/config.json` checked with `command -v` (follow-up).
- Defaulting the build context to the local checkout's `.devcontainer/` (follow-up).
- Rebuilding automatically. The check reports; the engineer rebuilds.

### Reference

- #252 (python3 added to the Dockerfile), #200 (version-skew checks in doctor)
- `.devcontainer/codeo-container.sh` (`docker build`), `.devcontainer/scripts/devcontainer-start.sh`

**Type:** none (no Issue Types in this repository)
**Labels:** enhancement
**Priority:** priority: medium. The container works, there is a workaround (rebuild), and the effect is limited to a missing tool.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-02 — drafted
