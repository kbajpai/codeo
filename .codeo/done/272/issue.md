# Issue #272 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/272 |
| Updated | 2026-12-02 |

## Where this stands

Filed as a follow-up to #271. No open questions.

## Draft

### Description

A dev container can lack a tool the project needs, as `codeo-home` lacked `python3` after #252. #271 detects an image older than the Dockerfile. It doesn't check the outcome, so it can't tell you which tool is missing, or catch a tool that a correct build still failed to install.

### Motivation / Context

This is the result-side check that complements #271's input-side check. It works however the image was built.

### Key Requirements

- `.codeo/config.json` accepts a list of command names the dev container must provide.
- Container start and `/codeo:doctor` check that each one resolves in the container, and name every missing one with the fix.
- With no list configured, nothing changes and nothing is reported.
- The list is a second place to update when a package is added. The docs say so.

### Acceptance Criteria

- [ ] A `tools` list in `.codeo/config.json` is read, and `doctor`'s config-keys check accepts the key.
- [ ] `devcontainer-start.sh` prints a TODO line for each listed tool that `command -v` cannot find, naming the tool.
- [ ] `/codeo:doctor` reports the same tools as a failure.
- [ ] With all tools present, or no list, neither reports anything.
- [ ] codeo's own `config.json` lists `shellcheck` and `python3`.

### Out of Scope

- Installing missing tools, and version checks.
- The image-versus-Dockerfile check (#271).

### Reference

- #271, #252, #200

## Outcome

Filed as #272.

## Log

- 2026-12-02 — drafted and filed
