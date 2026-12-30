# Issue #713 — plan

| | |
|---|---|
| Issue | [#713](https://github.com/kbajpai/codeo/issues/713) — fix(gate): git fails with "dubious ownership" in a container suite when the user IDs differ |
| Branch | `fix/713-fix-gate-git-fails-dubious` |
| Updated | 2026-12-29 |

## Where this stands

Plan written and committed at `docs/plans/713-container-safe-directory.md`. Ready for `/codeo:implement`.

## Questions

None.

## Notes

- Verified `scripts/gate-linux.sh` has the same `docker run` mount shape and is fixed alongside `scripts/gate.sh`.
- Verified under real Docker (`--user 0:0` and `--user 1001:1001` with `--cap-drop=ALL`) that scoped `safe.directory` allows `git status` to pass and leaves zero checkouts behind.
- No overlap with other in-flight workflows.

## Outcome

- **Plan file:** `docs/plans/713-container-safe-directory.md`
- **Shape:** Scoped implementation plan under `docs/plans/`.
- **Decision:** Inject `-e GIT_CONFIG_COUNT=1 -e GIT_CONFIG_KEY_0=safe.directory -e GIT_CONFIG_VALUE_0=/workspaces/<repo>` on `docker run` in both `scripts/gate.sh` and `scripts/gate-linux.sh`. Rejected passing `--user "$(id -u):$(id -g)"` because forcing an arbitrary host UID can break images whose `$HOME` or preinstalled toolchains require the image's configured user.
- **Documentation pages moved:** `docs/gate.md`.

### Footprint

```
files: scripts/gate.sh, scripts/gate-linux.sh, tests/gate-suites.test.sh, tests/gate-linux.test.sh, docs/gate.md, changelog.d/713.md, docs/plans/713-container-safe-directory.md
wiki: none
exclusive: none
sequenced: none
```

## Log

- 2026-12-29 — planned: docs/plans/713-container-safe-directory.md · cost: unavailable · time: unavailable
