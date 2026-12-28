# Issue #708 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/708 |
| Draft | `new-gate-container-tests-run.kbajpai` |
| Updated | 2026-12-28 |

## Where this stands

Filed as #708. No question is open.

## Questions

### Q1 — Include the second `meta.test.sh` case?

`image_freshness_formats_status_and_shortens_sha` inherits `CODEO_IMAGE_*` and fails in a dev container that sets them. It is not one of the gate failures reported.
Recommendation: include it; same file, same kind of fault.

**Answer:** Yes, keep it (2026-12-28). Draft approved as shown: labels bug and priority: high, into the Backlog.

## Notes

- Reproduced on `main` at `88e55c49` and `29da7073`: the four files exit 1 with a dead proxy (`https_proxy=http://127.0.0.1:9`) and 0 without; `meta.test.sh` exits 1 with an empty `CLAUDE_CONFIG_DIR` and exits 1 with `CODEO_IMAGE_DOCKERFILE_SHA256` / `CODEO_IMAGE_REF` set.
- Blocks #701. Related: #704.

## Outcome

- Filed GitHub issue `#708` (`https://github.com/kbajpai/codeo/issues/708`): `fix(tests): make tests/run.sh pass in the gate's container runner, without network or caller environment`.
- Labels: `bug`, `priority: high`.

## Log

- 2026-12-28 — Adopted from `.codeo/intake/708/issue.md` · cost: unavailable
