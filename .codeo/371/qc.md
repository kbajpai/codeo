# Issue #371 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/371 |
| Branch | `fix/371-redact-token-x-bare-40` |
| Updated | 2026-12-12 |

## Where this stands

Round 3 written: clear — forward to `/codeo:close`. Round 2\'s blocking F6 is fixed; the suite, containers check and shellcheck comparison pass; the reviewer found only three Minor edges (F9-F11), recorded as non-blocking.

## Questions

None.

## Notes

- 2026-12-12 — shellcheck: `shellcheck` exits 1 on both copies of `codeo-track.sh` and on `tests/track.test.sh` on `origin/main` as well. Its messages are identical before and after the change (same sorted-message hash, 11, 11 and 102 findings), so the change adds none. The criterion's "shellcheck is clean" is read as "no new finding".
- 2026-12-12 — for `/codeo:triage`, to be filed with `/codeo:issue` (no issue number yet): a value in quotes after `token` (`token "abc…"`, JSON `"token":"…"`) and an upper-case `BEARER abc123` pass through the cause line; the second was already so before this change. Both are outside the issue's forms.

- 2026-12-12 — for `/codeo:triage`, to be filed with `/codeo:issue` (no issue number yet): the control-character drop (`tr -d '\000-\037'`) runs before the redaction, so a tab between `token` or `Bearer` and its value deletes the separator and the value then matches no rule (`token<TAB>abcdefghijklmnopqrstuvwxyz0123` prints as `tokenabcdefghijklmnopqrstuvwxyz0123`). The order is older than this branch; gh does not normally print a tab there.
- 2026-12-12 — for `/codeo:triage`, to be filed with `/codeo:issue` (no issue number yet): the Authorization rule needs `Authorization:` with the colon right after the name, so a JSON-quoted or space-before-colon header (`"Authorization":"Basic …"`) keeps its value; a value after `token` starting with a quote or `/` is not redacted; the URL-userinfo rule hides everything from `://` to the first `@`, wider than the docs' "user and password" (`?q=a@b.com`). All three are non-blocking and out of the issue's table.

## Outcome

### Round 1 — 2026-12-12

Graded base: 89255cffc2f576b1c8c3e74e27a744cb51c6a635

The branch already contained `origin/main` (`sync-main: the branch already contained origin/main`), so there is no `Behind:` line. `overlap.sh 371` printed nothing; `overlap.sh --outside 371` printed nothing.

**Scope** (`scope.sh origin/main HEAD`): `suite.shell=true` (needed for unclassified paths: `.codeo/371/*`, `changelog.d/371.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-track.sh`). No environment is configured, so there is no `deploy=` line and no `#### Environment` block.

**Commands and output.**
- Build: the `shell` suite's `build` is `true`: exit 0.
- Tests: `bash tests/run.sh`: exit 0, `all cases passed` (25m 18s).
- `bash scripts/containers.sh --check`: exit 0, every file `ok`.
- `shellcheck` on the three changed shell files: see Notes; findings identical to `origin/main`.

**Acceptance criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A test feeds each form in the table, plus `github_pat_…` and `Bearer …`, and shows no secret and `<redacted>` in its place | met | `tests/track.test.sh` case `cause_redacts_every_credential_form` (rows `ghp`, `pat`, `bearer`, `auth-token`, `bare40`, `sha256`, `url-pw`, `url-token`, `word-token`, `env-token`, `basic`) |
| 2 | A cause line with no credential is unchanged, apart from the 40-hex rule | met for the lines the tests pin (`prose`, the 403, 404 and 500 causes, the long line); two plausible credential-free lines are changed, see F2 | `prose` and `prose-redacted` assertions; the existing 403/404/500 cases unedited |
| 3 | A line of 200 characters or more is still cut at 200, and the secret is not left in a cut that splits it | met | `cut-200`, `over-long`; `span-200`, `span-200-secret`, `marker-cut-secret`; the order redact-then-cut at `.devcontainer/codeo-track.sh:210-217` |
| 4 | The 403/404 hint for a fine-grained token still appears | met | `redacted-hinted` (a redacted line still gets the hint), `cause-404`, `hint-add` |
| 5 | `scripts/containers.sh --check` and `bash tests/run.sh` pass, and `shellcheck` is clean | met | exit 0 and `all cases passed` above; shellcheck adds no finding (Notes) |

**Documentation check.** Both pages (`.devcontainer/README.md` line 711, `docs/home-checkout.md` line 160) carry the same wording, in the present tense, with no issue number. They say the value of an `Authorization:` header is redacted; the code redacts it only after a scheme word (F1). `docs/troubleshooting.md` says only "credentials replaced by `<redacted>`", which stays true. The plan named exactly these two pages and the changelog fragment, and the diff touches them; `changelog.d/371.md` has the shape of `changelog.d/336.md`.

**Findings.**
- F1 — blocking, `/codeo:plan`'s. `.devcontainer/README.md:711` and `docs/home-checkout.md:160` say the value of an `Authorization:` header is redacted, but rule 3 (`.devcontainer/codeo-track.sh:212`, `([Aa]uthorization: *[A-Za-z]+) +[^ ]+`) fires only when a scheme word comes before the value. Reproduced here: `Authorization: s3cr3tvalue` and `Authorization: abcdefXYZ` pass through unchanged. The code does what the plan's Decisions say ("the value after `Authorization: <scheme>`"); the plan's Task 2 wording ("the value of an `Authorization:` header") says more. Whose it is: the plan's, which has to settle whether the rule widens (a scheme-less value) or the pages narrow to "the value after an `Authorization:` scheme". source: claude.
- F2 — non-blocking, `/codeo:plan`'s. Two plausible lines with no credential are altered, against criterion 2: `authorization: required for this endpoint` becomes `authorization: required <redacted> this endpoint` (rule 3), and `could not read token: /home/alice/.config/gh/hosts.yml` becomes `token: <redacted>` (rule 4, because `/` is in its character class). Reproduced. A fix could be taken in the same plan round as F1. source: claude.
- F3 — non-blocking, `/codeo:implement`'s. `tests/track.test.sh:840-841` (`marker-cut-secret`, `marker-cut-long`): the fixture holds only 195 `x`, so `marker-cut-long` cannot fail, and `marker-cut-secret` would miss a redact-after-cut order (only `0123` would leak). The order is still guarded by `span-200` (line 835). Known as a deferred minor of the implement round. source: claude.
- F4 — non-blocking, `/codeo:plan`'s. A URL password containing an unencoded `/` (`https://user:pa/ss@github.com/x`) is not redacted (rule 5 stops at `/`). Git requires that character to be percent-encoded; low impact. source: claude.
- F5 — non-blocking, pre-existing. `BEARER abc123` in upper case is not redacted; only `[Bb]earer` is matched, as before this change. source: claude.

#### Review

An independent review ran on the issue's criteria and the diff (reviewer model `opus`, description `QC review:`). Its report: no Critical finding; one Important (F1); Minor (F2, F3, F4, F5); assessment "With fixes". It declined to judge: `ssh://git@host` becoming `ssh://<redacted>@host` (expected), hidden commit SHAs (out of scope), `(#371)` in the changelog fragment (the repository's fragments carry issue numbers), a cut inside the `<redacted>` marker (cosmetic, nothing leaks), other scripts and keeping credentials out of `gh`'s stderr (out of scope).

**Routing.** F1 is the plan's: the plan chose a scheme-required rule and wrote a page claim the rule does not meet, so a new plan round settles the rule or the wording, and may take F2 and F4 with it; F3 is a test-polish item for the implement round after it. Everything else passed.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-12

Graded base: 6b4bfb927f60f279c16783504e6811d432e78354

Behind: merged 3 commit(s) from origin/main before grading

`sync-main.sh` merged `origin/main` (merge commit `5db3559`). Files changed on `main` outside archived dossiers: `CONTRIBUTING.md`, `changelog.d/335.md`, `changelog.d/357.md`, `changelog.d/363.md`, the three plan files for #335, #357 and #363, `docs/review-engine.md`, `scripts/review.sh`, `tests/fixtures/agy/stub-agy.sh`, `tests/home-guard.test.sh`, `tests/host-launch.test.sh`, `tests/review-docs.test.sh`, `tests/review.test.sh`, `tests/serve-live.sh`. None is a file of this branch's footprint. `overlap.sh 371` and `overlap.sh --outside 371` printed nothing.

**Scope** (`scope.sh origin/main HEAD`): `suite.shell=true` (unclassified paths: `.codeo/371/*`, `changelog.d/371.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-track.sh`). No environment is configured: no `deploy=` line and no `#### Environment` block. The project has no overlay rules (`invariants-extra`, `wiki-rules` exit 3).

**Commands and output.**
- Build: the `shell` suite's `build` is `true`: exit 0.
- Tests: `bash tests/run.sh` on the merged tree: exit 0, `all cases passed`.
- `bash scripts/containers.sh --check`: exit 0, every file `ok`.
- `shellcheck` on `.devcontainer/codeo-track.sh`, the template and `tests/track.test.sh`: exit 1 as on `origin/main`, with identical sorted messages (11, 11, 102 findings; same hash for each file against `origin/main`'s copy): the change adds none.
- The two script copies differ in 12 diff lines, the placeholder lines only; line 2 of both reads `# codeo-template: 9`.

**Acceptance criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A test feeds each form in the table, plus `github_pat_…` and `Bearer …`, and shows no secret and `<redacted>` in its place | met | `cause_redacts_every_credential_form` rows `ghp`, `pat`, `bearer`, `auth-token`, `basic`, `bare40`, `sha256`, `url-pw`, `url-token`, `word-token`, `env-token`, `auth-bare`, `auth-bare-tail`, `auth-nospace`, `auth-lower`, `token-b64`; the forms outside them, see F6 |
| 2 | A cause line with no credential is unchanged, apart from the 40-hex rule | met for the lines the tests pin (`prose`, `path-abs`, `path-home`, the 403, 404 and 500 causes, the long line); `authorization: required for this endpoint` loses a word (`auth-prose`, the engineer's choice at plan Q2) and `ssh://git@host` becomes `ssh://<redacted>@host` | `prose`, `prose-redacted`, `path-abs`, `path-home`; the existing 403/404/500 cases unedited |
| 3 | A line of 200 characters or more is still cut at 200, and the secret is not left in a cut that splits it | met | `cut-200`, `over-long`; `span-200`, `span-200-secret`, `marker-cut` (`x <red)` present) and `marker-cut-secret` (`x 0123` absent); redaction runs before the cut (`.devcontainer/codeo-track.sh`, `gh_cause`) |
| 4 | The 403/404 hint for a fine-grained token still appears | met | `redacted-hinted`, `cause-404`, `hint-add` |
| 5 | `scripts/containers.sh --check` and `bash tests/run.sh` pass, and `shellcheck` is clean | met | exit 0 and `all cases passed` above; shellcheck adds no finding (see the round 1 note under Notes) |

**Documentation check.** `.devcontainer/README.md` line 711 and `docs/home-checkout.md` line 160 carry the same sentence, in the present tense, with no issue number. It says the value of an `Authorization:` header is "the word after the header or after its `Bearer`, `Basic` or `token` scheme". That matches the code for those three schemes and no others (F6); it does not say the words differ in other schemes or letter case. `docs/troubleshooting.md` says only "credentials replaced by `<redacted>`", which stays true. `changelog.d/371.md` names template revision 9.

**Findings.**
- F1 (blocking in round 1) — fixed by `a01a7c8`: `Authorization: s3cr3tvalue` is redacted.
- F2 (non-blocking in round 1) — fixed by `a01a7c8` for the path case; the prose case is pinned by the engineer's plan choice.
- F3 (non-blocking in round 1) — fixed by `a01a7c8` (`marker-cut`, `marker-cut-secret`).
- F4 — non-blocking, `/codeo:plan`'s, unchanged and not taken by the plan: a URL password with an unencoded `/` is not redacted (git requires it percent-encoded). source: claude.
- F5 — non-blocking, pre-existing, unchanged: a bare upper-case `BEARER abc123` is not redacted.
- F6 — blocking, `/codeo:plan`'s. A regression against round 1 in the header form the pages claim: the widened rule 3 (`.devcontainer/codeo-track.sh`, `gh_cause`, the `[Aa]uthorization:` line) recognises only `[Bb]earer`, `[Bb]asic` and `[Tt]oken` as a scheme, so for any other scheme or letter case it treats the scheme word as the value and prints the credential. Reproduced with the live sed program (round 1 → round 2): `Authorization: BEARER abc123secret` → `Authorization: BEARER <redacted>` → `Authorization: <redacted> abc123secret`; `Authorization: Negotiate YIIsecretblob123` → `Authorization: Negotiate <redacted>` → `Authorization: <redacted> YIIsecretblob123`; `Authorization: NTLM TlRMTVNTUAABsecret` likewise. Round 1's rule `([Aa]uthorization: *[A-Za-z]+) +[^ ]+` redacted the word after any scheme. The code does what the plan's Task 3 and Decisions say (the plan lists the three schemes and accepts "the parameters of a scheme outside the three"), so the plan was wrong: a scheme-less value and an arbitrary scheme cannot be told apart by the first word alone, and the plan has to settle a rule for it that leaks neither (for example: every word after `Authorization:` up to the end of the line, or the first two words, or a scheme-less value only when it is the last word), and write the page claim to match. No test pins a scheme outside the three. source: claude (QC review; reproduced here).
- F7 — non-blocking, `/codeo:plan`'s (the order of the steps, older than this branch). `tr -d '\000-\037'` runs before the redaction, so a tab separator disappears and `token<TAB>abcdefghijklmnopqrstuvwxyz0123` or `Bearer<TAB>x` matches no rule. Noted for `/codeo:triage` under Notes. source: claude.
- F8 — non-blocking, `/codeo:plan`'s, the plan's own choice (row `url-token`): a URL with a user and no password (`ssh://git@github.com/o/r.git`) becomes `ssh://<redacted>@github.com/o/r.git`, a line with no credential changed, against the wording of criterion 2. source: claude.

#### Review

An independent review ran on the issue's criteria and the diff (reviewer model `opus`, description `QC review:`), range `6b4bfb9..5db3559`. Its report: no Critical, no Important; Minor: case-sensitive scheme match (its Minor 1, here F6, which I classified blocking after reproducing the regression against round 1's rule), the tab (F7), `ssh://git@` (F8), the two plan-recorded over-redactions (`authorization: required…` and a relative path after `token:`; the first is pinned by `auth-prose`). Assessment "Ready to merge", recommending its Minor 1. It declined to judge: a value under 20 characters after a bare `token`, a base64 value starting with `/`, the `Digest` parameters, `Bearer token required` (the old code damaged it too), hidden commit SHAs (accepted by the issue), shellcheck in untouched code, the full suite, the changelog line and the manifest re-stamp.

**Routing.** F6 is the plan's: the code is the plan's rule, and the rule leaks. A new plan round settles it and may take F7 and F8 with it; F4 stays as it was. Everything else passed.

**Verdict: back to `/codeo:plan`.**

### Round 3 — 2026-12-12

Graded base: 6b4bfb927f60f279c16783504e6811d432e78354

`sync-main.sh --abort-on-conflict`: the branch already contains `origin/main`, so nothing was merged and no `Behind:` line is written. `overlap.sh 371` and `overlap.sh --outside 371` printed nothing (exit 0).

**Scope** (`scope.sh origin/main HEAD`): `suite.shell=true` (unclassified paths: `.codeo/371/*`, `changelog.d/371.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-track.sh`). No environment is configured: no `deploy=` line and no `#### Environment` block. The `invariants-extra` overlay exits 3. Diff against `origin/main`: 13 files, 728 insertions, 11 deletions.

**Build and suites.** Build `true` (exit 0). `bash tests/run.sh` (the whole `shell` suite): `all cases passed`, exit 0. `bash scripts/containers.sh --check`: exit 0, every managed file `ok`, `.devcontainer/codeo-track.sh` included. The two `codeo-track.sh` copies differ in 12 diff lines, all placeholder lines (`@REPO_SLUG@`, `@CODENAME@`), and both say `# codeo-template: 10`. `shellcheck -f gcc` on both copies and on `tests/track.test.sh`: 11, 11 and 102 findings, with the same sorted-message hashes as `origin/main` (`ac31e343`, `ac31e343`, `51da2726`), so the change adds none (the round 1 note under Notes applies).

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A test feeds each form in the table, plus `github_pat_…` and `Bearer …`, and shows no secret and `<redacted>` in its place | met | `cause_redacts_every_credential_form` rows `ghp`, `pat`, `bearer`, `auth-token`, `basic`, `bare40`, `sha256`, `url-pw`, `url-token`, `word-token`, `env-token`, `auth-bare`, `auth-bare-tail`, `auth-nospace`, `auth-lower`, `auth-upper`, `auth-negotiate`, `auth-ntlm-tail`, `auth-digest`, `auth-name-upper`, `auth-hinted`, `bearer-upper`, `token-tab`, `bearer-tab`, `token-b64` |
| 2 | A cause line with no credential is unchanged, apart from the 40-hex rule | met for the lines the tests pin (`prose`, `path-abs`, `path-home`, the 403, 404 and 500 causes, the long line); `authorization: required for this endpoint` becomes `authorization: <redacted>`, `a Bearer token is required` loses a word, and `ssh://git@host` becomes `ssh://<redacted>@host`, all deliberate and documented | `prose`, `prose-redacted`, `auth-prose`, `path-abs`, `path-home`; the existing 403/404/500 cases unedited |
| 3 | A line of 200 characters or more is still cut at 200, and the secret is not left in a cut that splits it | met | `cut-200`, `over-long`, `span-200`, `span-200-secret`, `marker-cut`, `marker-cut-secret`; redaction runs before the cut in `gh_cause` |
| 4 | The 403/404 hint for a fine-grained token still appears | met | `redacted-hinted`, `auth-hinted`, `cause-404`, `hint-add` (the hint tests the raw line) |
| 5 | `scripts/containers.sh --check` and `bash tests/run.sh` pass, and `shellcheck` is clean | met | both exit 0 above; shellcheck adds no finding |

**Documentation check.** `.devcontainer/README.md` (line 711) and `docs/home-checkout.md` (line 160) carry the same sentence once each, in the present tense, with no issue number. It says everything after `Authorization:` to the end of the line is redacted with a `Bearer`, `Basic` or `token` scheme word kept, which is what the code does (round 3 changed the rule to match; the reviewer found nothing else untrue except the wording in F11). `changelog.d/371.md` names template revision 10, as the script and manifest do.

**Findings.**
- F1 (blocking in round 1) — fixed by `a01a7c8`.
- F2, F3 (non-blocking in round 1) — fixed by `a01a7c8`.
- F5 (non-blocking, pre-existing in round 2) — fixed by `8c59516`: `BEARER abc123` is redacted in any letter case (`bearer-upper`).
- F6 (blocking in round 2) — fixed by `8c59516`: the whole header value is redacted whatever the scheme or letter case (`auth-negotiate`, `auth-ntlm-tail`, `auth-digest`, `auth-upper`, `auth-name-upper`).
- F7 (non-blocking in round 2) — fixed by `8c59516`: a tab becomes a space before the rules run (`token-tab`, `bearer-tab`).
- F8 (non-blocking in round 2) — the wording is fixed by `8c59516`; `ssh://git@host` is still redacted by design.
- F4 — non-blocking, `/codeo:plan`'s, unchanged: a URL password with an unencoded `/` is not redacted (git requires it percent-encoded).
- F9 — non-blocking, `/codeo:plan`'s. A header not written as `Authorization:` keeps its value, because the rule needs the colon right after the name. Reproduced with the live program: `{"Authorization":"Basic dXNlcjpwYXNzd29yZA=="}` and `Authorization : Basic dXNlcjpwYXNzd29yZA==` print unchanged. `gh` prints neither on the first line of its stderr (the JSON body goes to stdout), so the impact is low. source: claude.
- F10 — non-blocking, `/codeo:plan`'s. A value after `token` that starts with a quote or `/` is not redacted (`gh: "token": "AbCdEfGhIjKlMnOpQrStUvWx"`, `token=/bCdEfGhIjKlMnOpQrStUvWx+abc==`, reproduced). The quoted form was already a triage note in round 1, and the `/` exception is stated in the docs. `ghp_`-style tokens are still caught by their prefix. source: claude.
- F11 — non-blocking, `/codeo:plan`'s. The documentation says the rule hides "the user, and the password when there is one, before the `@` of a URL", but it hides everything from `://` to the first `@` before a `/` or space: `https://api.github.com?q=a@b.com failed` prints `https://<redacted>@b.com failed`. Over-redaction only; nothing leaks. source: claude.

**Review.** An independent review ran on the issue's criteria and the diff (reviewer model `opus`, description `QC review:`), range `6b4bfb9..c1c04c3`. Its report: no Critical, no Important; three Minor (F9, F10, F11); assessment "Ready to merge". It confirmed the redaction runs before the 200-character cut, so a cut can split only the marker, and that the 403/404 hint reads the raw line. It also noted that some credential-free prose changes (`a Bearer token is required`, `authorization: required…`), a deliberate departure from criterion 2 that the pull request should say. It declined to judge: tabs now becoming spaces, other control characters joining words, invalid multibyte bytes, `password:` forms (not in the issue's table), values under 20 characters after `token`, the header rule removing a trailing `(HTTP 401)`, the template revision jump, existing shellcheck findings and BSD `sed`.

**Routing.** No blocking finding: round 2's blocking F6 is fixed and everything the criteria name is met. F9, F10 and F11 are polish and are not worth a round; they are recorded for `/codeo:triage`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-12 — qc round 1: back to /codeo:plan · cost: codeo 1.1.1 · 26m · opus-5-5 289k in + 1.7M cached / 12k out · sonnet-5-5 213k in + 1.4M cached / 7k out  · time: model 23m38s · tools 0m22s · network 0m00s · engineer 2m23s · idle 0m00s · wall 26m23s · on linux-x86_64
- 2026-12-12 — qc round 2: back to /codeo:plan · cost: codeo 1.1.1 · 8m · opus-5-5 313k in + 2.1M cached / 12k out · sonnet-5-5 242k in + 823k cached / 8k out · time:  · time: model 8m00s · tools 0m19s · network 0m00s · engineer 0m00s · idle 0m00s · wall 8m19s · on linux-x86_64
- 2026-12-12 — qc round 3: clear — forward to /codeo:close · cost: codeo 1.1.1 · 8m · opus-5-5 530k in + 1.2M cached / 14k out · sonnet-5-5 121k in + 568k cached / 5k out · time:  · time: model 1m52s · tools 5m23s · network 0m00s · engineer 0m51s · idle 0m00s · wall 8m06s · on linux-x86_64
