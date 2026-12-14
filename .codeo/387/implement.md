# Issue #387 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/387 |
| Branch | `fix/387-close-remaining-gaps-codeo-track` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Both tasks of `docs/plans/2026-12-13-close-redaction-gaps-387.md` are done and committed; the build passes. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-14 — run with `superpowers:subagent-driven-development`, every implementer and reviewer on `sonnet` (`models.subagent`), one implementer and one task reviewer per task, one whole-branch reviewer, one wording fix wave.
- 2026-12-14 — deferred minors (not fixed, for `/codeo:triage` or QC to weigh): (1) no fixture covers the single-quote branch of rules 3 and 4 (`token='…'`, `Authorization: 'abc'`); (2) `marker-cut-long` assumes the cause holds no `)` before the cut, true for its fixture; (3) `authorization="abc def"` (an `=` instead of the colon) is not redacted, outside the issue's table; (4) a URL password holding a literal `@` (`https://u:p@ss@host`) leaves `ss@host` visible, a rule unchanged by this issue. (3) and (4) are inherited by #373's copy.
- 2026-12-14 — the BSD/macOS `sed` could not be run here; the program uses only POSIX ERE, and the `/re/!s` address form is POSIX (reasoned by the final reviewer, not run).

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-close-redaction-gaps-387.md` (committed `5765b79`) |
| Base | `5765b79`, already containing `origin/main` (`sync-main.sh`: nothing to merge); `overlap.sh 387` printed nothing |
| Build | `shell` suite `build` is `true` and exits 0; `bash scripts/containers.sh --check` exits 0 |

**Built.**
- Task 1 (`f3e349a`): `redact_credentials` in `templates/containers/.devcontainer/codeo-track.sh` (stdin to stdout, the six rules; rules 3, 4 and 5 changed), `gh_cause` calls it, the comments name the forms; the rendered `.devcontainer/codeo-track.sh` refreshed; template revision 10 → 11 and the manifest line re-stamped. `tests/track.test.sh`: `auth-prose` now expects the line unchanged, 11 rows added, `marker-cut-long` added. Before the change nine rows failed (`auth-prose`, `auth-json`, `auth-space-colon`, `token-quoted`, `token-json`, `url-slash`, `url-port-query`, `auth-prose-http`, `auth-prose-hinted`); after it `bash tests/run.sh track` passes. Scratch proofs: shortening the `marker-cut` fixture makes `marker-cut-long` and `marker-cut` fail (the cause is then 196 characters); redacting the first 200 characters instead of cutting after redaction makes `marker-cut-secret` fail.
- Task 2 (`123d1e4`, then wording fix `63454b2`): the redaction sentence in `.devcontainer/README.md` and `docs/home-checkout.md` (identical, one line each, each states that three or more lowercase words after `Authorization:` are not recognised, that a quoted name is always redacted, and the URL rule's exact reach) and `changelog.d/387.md` (template revision 11). The whole suite (`bash tests/run.sh`, about 17 minutes) passed on `123d1e4`; after `63454b2`, which changes two lines of prose, `track`, `docs` and `readme` pass.

**Documentation pages changed.** `.devcontainer/README.md`, `docs/home-checkout.md`; fragment `changelog.d/387.md`. `docs/troubleshooting.md` is unchanged, as the plan says.

**Deviations from the plan.** (1) The plan's File Structure says 13 rows added; its Task 1 table lists 11, and 11 were added (the plan text is not edited). (2) The plan's Task 2 sentence was reworded after review (`63454b2`): the task reviewer found the page claimed the prose exemption for quoted names and spaced colons, which the guard does not give, and the URL clause was incomplete; both are now stated as the code does them. No code changed in the fix wave.

**Shared environment.** None configured; no lease, no deploy.
**Rulings made.** None. **Out-of-scope work filed.** None.

## Log

- 2026-12-14 — implemented: Task 1 (f3e349a), Task 2 (123d1e4, 63454b2); build passes · cost: codeo 1.1.1 · 25m · sonnet-5-5 297k in + 7.7M cached / 45k out · time: model 14m02s · tools 1m05s · network 0m00s · engineer 9m23s · idle 0m00s · wall 24m30s · on linux-x86_64
