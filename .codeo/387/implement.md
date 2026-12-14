# Issue #387 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/387 |
| Branch | `fix/387-close-remaining-gaps-codeo-track` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Round 2 (send-back from `qc.md` round 1) is done and committed: Task 3 answers F1 to F4 and the build passes. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-14 — run with `superpowers:subagent-driven-development`, every implementer and reviewer on `sonnet` (`models.subagent`), one implementer and one task reviewer per task, one whole-branch reviewer, one wording fix wave.
- 2026-12-14 — deferred minors (not fixed, for `/codeo:triage` or QC to weigh): (1) no fixture covers the single-quote branch of rules 3 and 4 (`token='…'`, `Authorization: 'abc'`); (2) `marker-cut-long` assumes the cause holds no `)` before the cut, true for its fixture; (3) `authorization="abc def"` (an `=` instead of the colon) is not redacted, outside the issue's table; (4) a URL password holding a literal `@` (`https://u:p@ss@host`) leaves `ss@host` visible, a rule unchanged by this issue. (3) and (4) are inherited by #373's copy.
- 2026-12-14 — the BSD/macOS `sed` could not be run here; the program uses only POSIX ERE, and the `/re/!s` address form is POSIX (reasoned by the final reviewer, not run).
- 2026-12-14 — round 2: `superpowers:receiving-code-review` applied before any code: F1 and F2 were reproduced in the QC pass and again at plan time (the base program against the branch's), F3 and F4 are pinned by rows that fail on the round-1 program; all four held, none was pushed back. Run with `superpowers:subagent-driven-development`, every dispatch on `sonnet`: one implementer, one task reviewer, one whole-branch reviewer.
- 2026-12-14 — round 2 deferred minors, for `/codeo:triage`: (1) a name with only a leading quote (`"authorization: required for this endpoint`) is kept by the code and the pages' "a quoted name is always redacted" does not say so (no credential is exposed); (2) the comment above `redact_credentials` does not say that a URL with a `:` before its first `/` can lose its host (the pages do); (3) round 1's list stands: no `authorization="…"` (an `=` for the colon) redaction, outside the issue's table, and `marker-cut-long` assumes no `)` before the cut. The round-1 minor about the missing single-quote fixtures is closed (`token-single`, `auth-single`).
- 2026-12-14 — `wiki-fingerprint.test.sh` failed in two whole-suite runs (QC round 1 and this round's implementer), each time on its `fast:` assertion (`want [yes] got [no]`: a walk of 300 ignored files must finish in 8 seconds), and passed alone (3 of 3 on this branch and 2 of 2 on `508162f` in QC's run; again alone in this round). No path this branch changes is a wiki file. Not reproduced alone, so a load-sensitive timing bound; for `/codeo:triage`.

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

### Round 2 — 2026-12-14
(send-back from qc.md round 1)

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-close-redaction-gaps-387.md`, Task 3, committed `0e5a9ba` |
| Base | `0e5a9ba`, already containing `origin/main` (`sync-main.sh`: nothing to merge); `overlap.sh 387` and `overlap.sh --outside 387` printed nothing |
| Build | the `shell` suite `build` is `true` and exits 0; `bash scripts/containers.sh --check` exits 0 |

**Built.** Task 3 (`2a45ff1`): in `redact_credentials` (template, then the rendered copy) rule 5 is `://[^/ ]*(:[^ ]*)?@`, and rule 3 is skipped by three branch lines (the name twice, a lowercase scheme word first, a prose tail) with `:header` and `:rest` labels on their own lines; the comment above the function matches; template revision 11 → 12, the manifest re-stamped. `tests/track.test.sh`: eleven rows added. Before the change seven failed (`url-user-at`, `url-pw-at`, `auth-glued`, `auth-glued-a`, `auth-prose-prefixed`, `auth-scheme-lower`, `auth-scheme-token`) and four were guards that passed (`url-two`, `auth-prose-twice`, `token-single`, `auth-single`); after it `bash tests/run.sh track`, `template-manifest` and `containers` pass. The committed function also passes the 28 rows that predate this issue, round 1's rows and round 2's rows in the controller's scratch harness (`done fail=0`).

**QC round 1 findings answered.** F1 (URL rule to the last `@`), F2 (the exemption needs the name once; the glued-letter leak is closed), F3 (the pages say what the code does: `unauthorized: authorization: required for this endpoint` is kept) and F4 (a lowercase scheme word is not prose) are closed; F5's missing single-quote fixtures are added. The whole-branch reviewer built the base program and the new one and compared about 190 lines: no input the base redacted is printed by the new code outside the plan's accepted limits.

**Whole suite.** `bash tests/run.sh` failed in one file, `wiki-fingerprint.test.sh` (see Notes: a load-sensitive timing assertion, passes alone, unrelated to this change). Every other file passed.

**Documentation pages changed.** `.devcontainer/README.md` and `docs/home-checkout.md` (two clauses of the same sentence, byte-identical, one line each, the phrase `three or more words of lowercase letters` once per page) and `changelog.d/387.md` (revision 12).

**Deviations from the plan.** None. **Shared environment.** None configured. **Rulings made.** None. **Out-of-scope work filed.** None.


## Log

- 2026-12-14 — implemented: Task 1 (f3e349a), Task 2 (123d1e4, 63454b2); build passes · cost: codeo 1.1.1 · 25m · sonnet-5-5 297k in + 7.7M cached / 45k out · time: model 14m02s · tools 1m05s · network 0m00s · engineer 9m23s · idle 0m00s · wall 24m30s · on linux-x86_64
- 2026-12-14 — implemented round 2: Task 3 (2a45ff1); build passes · cost: codeo 1.1.1 · 46m · sonnet-5-5 263k in + 7.2M cached / 41k out · time: model 26m12s · tools 1m01s · network 0m00s · engineer 19m05s · idle 0m00s · wall 46m18s · on linux-x86_64
