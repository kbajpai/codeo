# Issue #624 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/624 |
| Branch | `fix/624-test-suite-s-result-depends` |
| Updated | 2026-12-25 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-test-git-env-isolation-624.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-test-git-env-isolation-624.md`.

Decisions:

- Add a Bash 3.2-portable `tests/git-env.sh` helper defining and invoking `codeo_isolate_git_env()`, which unsets every caller `GIT_CONFIG`, `GIT_CONFIG_*`, and git repo/override/identity variable, then exports `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1`.
- Apply the same git environment scrub inline inside `tests/run.sh` (keeping `run.sh` self-contained for `tests/run.test.sh`) and extend `tests/run.test.sh` to assert isolation.
- Source `tests/git-env.sh` right after the top-level `set` line in every `tests/*.test.sh`, so direct invocation (`bash tests/<file>.test.sh`) is as hermetic as `tests/run.sh` and `tests/mac-check.sh`.
- Update `tests/script-progress.test.sh` `t_wiki_progress` to set `GIT_CONFIG_GLOBAL="$d/home/.gitconfig"` explicitly so its local `insteadOf` rewrite works regardless of caller `GIT_CONFIG_GLOBAL` (including `/dev/null` or a dev container's `/home/dev/.config/git/config`).
- Add `tests/git-env.test.sh` (wired into `tests/mac-check.sh` and `tests/gnu-free.test.sh`) to verify helper scrubbing with hostile controls, verify ambient `$HOME/.gitconfig` is ignored unless opted in, verify `tests/run.sh` isolation, and enforce that every `tests/*.test.sh` sources `tests/git-env.sh` at startup.
- Leave `.devcontainer/devcontainer.json` untouched (out of scope).

Documentation pages changed under `docs/`: none (only implementation plan under `docs/plans/`).

### Footprint

```
files:      tests/git-env.sh, tests/git-env.test.sh, tests/run.sh, tests/run.test.sh, tests/script-progress.test.sh, tests/mac-check.sh, tests/gnu-free.test.sh, tests/*.test.sh, changelog.d/624.md, docs/plans/2026-12-25-test-git-env-isolation-624.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-test-git-env-isolation-624.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable
