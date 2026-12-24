# Issue #591 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/591 |
| Branch | `feat/591-phase-1-make-codeo-host` |
| Owner | kbajpai |
| Updated | 2026-12-24 |

## Where this stands

Initialized `#591` on `feat/591-phase-1-make-codeo-host` off `origin/main` in `/home/kbajpai/Source/codeo-591`, claimed via `claim.sh`, and handing off to `/codeo:plan`.

## Questions

None — all requirements and scope were settled in `.codeo/591/issue.md`.

## Notes

- Base branch at init: `origin/main` (`eedbab02`).
- No other workflows in flight and no active leases.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/591 |
| Branch | `feat/591-phase-1-make-codeo-host` |
| Base | `main` |
| Board | `Ready → In progress` on `#3 Codeo` |

### Acceptance Criteria

- [ ] Two or more distinct codeo repositories (including `kbajpai/codeo` and an adopted repo) can be registered and operated (`home`, `issue`, `shell`, `ls`, `rm`, `go`, `done`, `gate`) from one `~/.local/bin/codeo` installation without clobbering binaries, man pages, completions, or state.
- [ ] Running `codeo` inside a registered project checkout automatically targets that project; running outside a checkout uses `--project <codename>`, else the saved default, else the sole registered project, and exits non-zero with a clear message when ambiguous.
- [ ] One `codeo serve install` on a controller and one `codeo serve add` per pool worker can launch issue containers for any registered project without re-enrolling the worker per repository.
- [ ] `codeo gate --project <codename>` (and `codeo gate` inside a project checkout) operates against that project's config, lock, and queue cleanly without colliding with other projects.
- [ ] `scripts/codeo-init.sh` no longer prints the stale warning that private repositories fail with containers, and accepts `--engine claude|agy|both` cleanly on `agy`-only and dual-engine hosts.
- [ ] Existing single-project `codeo` usage, `install.sh`, `codeo update`, and `/codeo:doctor` remain backward compatible and pass the full test suite (Linux and macOS).

## Log

- 2026-12-24 — initialized #591 on feat/591-phase-1-make-codeo-host · cost: codeo 1.8.0 · time: unavailable
