# Issue #272 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/272 |
| Branch | `feat/272-check-tools-project-declares-present` |
| Owner | kbajpai |
| Updated | 2026-12-03 |

## Where this stands

Branch `feat/272-check-tools-project-declares-present` cut off `main` at `1b72fd4b084c99f6b4b18f7c7474e10499c22386`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-03 — approved by the engineer at the review gate

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/272 — Check the tools a project declares are present in its dev container |
| State | open · labels `enhancement`, `priority: low` |
| Branch | `feat/272-check-tools-project-declares-present` off `main` at `1b72fd4` |
| Board | Ready → In progress |

**Problem.** A dev container can lack a tool the project needs, as `codeo-home` lacked `python3` after #252. #271 detects an image older than the Dockerfile but not the outcome, so it can't name the missing tool or catch one a correct build still failed to install. This is the result-side check: the project declares the command names its dev container must provide, and container start and `/codeo:doctor` check that each resolves.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A `tools` list in `.codeo/config.json` is read, and `doctor`'s config-keys check accepts the key.
- [ ] `devcontainer-start.sh` prints a TODO line for each listed tool that `command -v` cannot find, naming the tool.
- [ ] `/codeo:doctor` reports the same tools as a failure.
- [ ] With all tools present, or no list, neither reports anything.
- [ ] codeo's own `config.json` lists `shellcheck` and `python3`.

**Out of scope.** Installing missing tools, and version checks; the image-versus-Dockerfile check (#271).

**Open at intake.** None.

## Log

- 2026-12-03 — initialized: branch feat/272-check-tools-project-declares-present off main at 1b72fd4b084c99f6b4b18f7c7474e10499c22386 · cost: codeo 1.0.14 · 1m · sonnet-5-5 17k in + 354k cached / 3k out
