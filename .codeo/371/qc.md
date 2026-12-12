# Issue #371 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/371 |
| Branch | `fix/371-redact-token-x-bare-40` |
| Updated | 2026-12-12 |

## Where this stands

Round 1 written: back to `/codeo:plan`. One blocking finding (F1, the documentation says more than the code redacts); every other check passed.

## Questions

None.

## Notes

- 2026-12-12 — shellcheck: `shellcheck` exits 1 on both copies of `codeo-track.sh` and on `tests/track.test.sh` on `origin/main` as well. Its messages are identical before and after the change (same sorted-message hash, 11, 11 and 102 findings), so the change adds none. The criterion's "shellcheck is clean" is read as "no new finding".
- 2026-12-12 — for `/codeo:triage`, to be filed with `/codeo:issue` (no issue number yet): a value in quotes after `token` (`token "abc…"`, JSON `"token":"…"`) and an upper-case `BEARER abc123` pass through the cause line; the second was already so before this change. Both are outside the issue's forms.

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

## Log

- 2026-12-12 — qc round 1: back to /codeo:plan · cost: codeo 1.1.1 · 26m · opus-5-5 289k in + 1.7M cached / 12k out · sonnet-5-5 213k in + 1.4M cached / 7k out  · time: model 23m38s · tools 0m22s · network 0m00s · engineer 2m23s · idle 0m00s · wall 26m23s · on linux-x86_64
