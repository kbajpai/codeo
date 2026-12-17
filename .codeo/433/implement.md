# Issue #433 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/433 |
| Branch | `fix/433-redact-generic-credential-forms-api` |
| Updated | 2026-12-17 |

## Where this stands

Round 1 is done: all four plan tasks are built, committed and pushed, each passed its own review, and the whole-branch review found nothing Critical or Important. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-17 — later work, no issue yet: `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` in `tests/review.test.sh` fails with exit 127 (want 15) in this container; it fails the same way on the base commit `823a06a`, so it is not from this change. File it with `/codeo:issue`.
- 2026-12-17 — deferred minors from the reviews, left as they are: the tracking-comment entry in `docs/troubleshooting.md` lists the redacted forms as if complete (it opens with "the same rules as the exit-14 log"); the changelog bullet names only some keywords; no test asserts the known-limits sentence; a value that holds `,` or `;` stops there and the docs name only the space case; a keyword that is not the end of a name (`password_hash=`, `passwords=`) is not redacted.

## Outcome

**Built (4 tasks, commits `00a7756`, `ba3b2c4`, `754bd77`):**
- Task 1 (`00a7756`): failing rows first, in `tests/review.test.sh` (`run_unusable_output_redacts_every_credential_form` and its unchanged-lines loop) and `tests/track.test.sh` (`cause_redacts_every_credential_form`). RED: 37 review and 12 track failures, all on the new credential rows. Deviation: the track `url-code` row expects the whole line, `https://x.com/cb?code=<redacted>&state=1`, because `redact_row` asserts `(gh: <whole cause>)`; the plan's shorter text could not match.
- Task 2 (`ba3b2c4`): three rules added to `redact_credentials` after the `token` rule — a `Cookie`/`Set-Cookie` line to its end; the value after `api_key`/`api-key`/`apikey`/`password`/`passwd`/`secret`/`secret_key`/`secret_access_key` (stopping at `]`, `}`, space, quotes, `,`, `;`, `&`); and the `code`, `access_token`, `refresh_token`, `id_token`, `key` parameters of a URL query. The function and its comment are identical in `scripts/review.sh`, the template `codeo-track.sh` and `.devcontainer/codeo-track.sh`; `containers.sh --stamp` took the template to revision 16 and `--force` refreshed the own copy. Each rule was removed in turn from `scripts/review.sh` (and the `secret_access_key` alternative alone): `bash tests/run.sh review.test` failed with the rule's own rows each time, and the file was restored. Added beyond the plan (ruling): rows for `my-api-key`, `apikey`, hyphenated `secret-key`/`secret-access-key`, `&code=` and two secrets on one line.
- Task 3 (`754bd77`): `docs/review-engine.md` (the redaction sentence, and the known limits: a bare `key`, a `code` outside a URL query, a quoted value with a space, a `Cookie` without a colon), `docs/troubleshooting.md` (the unusable-output entry and the tracking-comment cause entry), `tests/review-docs.test.sh` (asserts, red first), and `changelog.d/433.md` (the directory did not exist; created).
- Task 4: `shellcheck -S warning` on the six changed scripts and tests exits 0; `bash scripts/containers.sh --check` exits 0; `bash tests/run.sh` has one failing case, the unrelated one in Notes.

**Documentation changed:** `docs/review-engine.md`, `docs/troubleshooting.md`, `changelog.d/433.md`; no wiki module.

**Build result:** the `shell` suite's `build` is `true` and exits 0. The full suite was not graded here (that is `/codeo:qc`); the one failure above predates the branch.

**Deviations from the plan:** the track `url-code` expected text (above); the extra rows and the limits sentence in the docs (rulings); the three commits were made by the controller because the implementers' sandbox had no git identity.

**Rulings made:** pre-flight scan clean, none needed; add the extra rows in Task 2 (cost if wrong: none, they are test-only); state the limits in the docs (cost if wrong: none).

## Log

- 2026-12-17 — implemented: docs/plans/2026-12-17-redact-generic-credential-forms-433.md, 4 tasks · cost: codeo 1.3.0 · 46m · sonnet-5-5 446k in + 10.5M cached / 56k out · time: model 43m13s · tools 2m17s · network 0m02s · engineer 0m00s · idle 0m00s · wall 45m32s · on linux-x86_64
