# Issue #301 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/301 |
| Branch | none |
| Updated | 2026-12-06 |

## Where this stands

Request restated, no duplicate found (searched issues for env-var and man-page drift; only closed #233/#238/#240 about the man page's creation). The engineer settled scope up front: file one issue covering the docs gaps and the drift test. Draft below awaits review at the gate.

## Questions

No open questions. Settled before drafting:

### Q1 — File as one issue, including the drift test?

**Why it matters:** decides whether the test is a separate issue.

**Answer:**
Yes, same issue.

## Notes

Evidence from a read-only audit of v1.1.0 (2d78fd4):

- `CODEO_SERVE_HOME`, `CODEO_SERVE_PORT` read at `.devcontainer/codeo-serve.sh:85,88,146,569` (`CODEO_SERVE_HOME` also `codeo-pool.sh:77,101`); absent from `codeo serve --help` ENVIRONMENT (`.devcontainer/codeo:243-301`) and the `codeo.1` ENVIRONMENT section. Documented in `docs/setting-up.md:106`.
- `CODEO_SERVE_DIR`: only in `home-launch.sh --help` line 53.
- Undocumented in docs/README: `CODEO_PLUGIN_URL`, `CODEO_PLUGIN_BASE`, `CODEO_ASSUME_YES`, `CODEO_NO_MAN_PAGE`, `CODEO_INIT_FETCHED` (grep diff only; some are probably internal).
- `tests/manpage.test.sh` checks the man page against the help text only, never against what the code reads.

Open for /codeo:plan, not the engineer: which of the vars in the third bullet are user-facing.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-06 — drafted, awaiting review gate
