# Issue #273 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/273 |
| Branch | `feat/273-build-dev-container-image-local` |
| Owner | kbajpai |
| Updated | 2026-12-03 |

## Where this stands

Branch `feat/273-build-dev-container-image-local` cut off `main` at 59b4c8e and pushed. Approved in advance by the engineer's `/codeo:init #273` request. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-12-03 — approved in advance by the command that started this run
- 2026-12-03 — #201, #262 and #263 were in flight when this started. `/codeo:plan` should check the overlap on `templates/containers.manifest`, which every change to a template restamps, and on the container scripts and their READMEs.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/273 — Build the dev container image from the local checkout's .devcontainer by default |
| State | open · labels `enhancement`, `priority: low` |
| Branch | `feat/273-build-dev-container-image-local` off `main` at 59b4c8e |
| Board | Ready → In progress |

**Problem.** `codeo-container.sh` builds from `<repo_url>#main:.devcontainer`, the remote, unless `CODEO_CONTEXT` is set. A rebuild can therefore use a Dockerfile other than the one in the checkout the engineer is reading, which is one of the paths that left `codeo-home` without `python3`. The Dockerfile the engineer reads and edits should be the one a rebuild uses.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Rebuilding inside a clone with an edited Dockerfile uses the edited file.
- [ ] With no clone, the build uses the remote and the output says so.
- [ ] `CODEO_CONTEXT` wins when set.
- [ ] README and `--help` describe the order of the three sources.

**Out of scope.** Labels and drift checks (#271). Changing which ref the remote default points at.

**Open at intake.** None. Key requirements: when the script runs from, or is pointed at, a codeo clone that has `.devcontainer/Dockerfile`, that directory is the default build context; without such a clone the remote is used as before; `CODEO_CONTEXT` still overrides both; the build says which source it used.

## Log

- 2026-12-03 — initialized: branch feat/273-build-dev-container-image-local off main at 59b4c8e · cost: unavailable (usage.sh not run)
