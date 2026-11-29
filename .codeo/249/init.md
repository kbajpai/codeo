# Issue #249 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/249 |
| Branch | `feat/249-add-python-this-repo-s` |
| Owner | kbajpai |
| Updated | 2026-11-29 |

## Where this stands

Branch `feat/249-add-python-this-repo-s` cut off `main` at 0d9592f and pushed. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/249 — Add Python to this repo's dev container as tooling, and document that codeo itself stays plain bash |
| State | open · labels `enhancement`, `priority: low` |
| Branch | `feat/249-add-python-this-repo-s` off `main` at 0d9592f |
| Board | Ready → In progress |

**Problem.** The dev container has no Python, so bulk or scripted changes fall back to many single edits, which is slower, costs more tokens and is easier to get wrong. Add Python to this repository's own dev container as a tool, and record that codeo's committed code stays plain bash. The shipped template stays stack-neutral.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] After rebuilding the container, `python3 --version` succeeds as the `dev` user.
- [ ] The `.devcontainer/Dockerfile` change sits only between the "Project toolchain" markers.
- [ ] `templates/containers/.devcontainer/Dockerfile` and the sbx image are unchanged.
- [ ] `docs/container-templates.md` suggests adding Python in the project toolchain section as an example.
- [ ] `CONTRIBUTING.md` states that committed code and tests stay plain bash and do not require Python.

**Out of scope.** Adding Python to the shipped template or the sbx sandbox image. An automated check that enforces the plain-bash rule. Writing any Python tooling or scripts.

**Open at intake.** Nothing.

## Log

- 2026-11-29 — initialized: branch feat/249-add-python-this-repo-s off main at 0d9592f · cost: 1m · sonnet-5-5 18k in + 631k cached / 3k out
