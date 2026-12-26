# Issue #642 — plan

| | |
|---|---|
| Issue | [#642](https://github.com/kbajpai/codeo/issues/642) — init.test.sh fails when the caller environment selects the agy engine |
| Branch | `fix/642-init-test-sh-fails-when` |
| Updated | 2026-12-26 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/642-isolate-init-test-from-caller-agy-env.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/642-isolate-init-test-from-caller-agy-env.md`.

Decisions:

- Scrub caller `CODEO_HOST_MODE`, `CODEO_CROSS_ENGINE`, `CODEO_AGY_PLUGINS_DIR`, and all exported `ANTIGRAVITY_*` variables at startup of `tests/init.test.sh` via a Bash 3.2-portable `scrub_host_mode_env` helper so `doctor.sh` always evaluates the deterministic default (`claude`) mode inside the scratch `HOME`.
- Add a focused regression case `caller_agy_env_is_scrubbed_by_test_harness` in `tests/init.test.sh` verifying that `scrub_host_mode_env` clears both `CODEO_HOST_MODE=agy` and `ANTIGRAVITY_*` variables so `codeo_host_mode` returns `claude`.

### Footprint

```
files:      tests/init.test.sh, changelog.d/642.md, docs/plans/642-isolate-init-test-from-caller-agy-env.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-26 — planned: docs/plans/642-isolate-init-test-from-caller-agy-env.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable
