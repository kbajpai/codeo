# Issue #371 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/371 |
| Branch | `fix/371-redact-token-x-bare-40` |
| Updated | 2026-12-12 |

## Where this stands

Round 3 done (after plan.md round 3): plan Task 4 built and committed (`8c59516`), the `shell` suite's build (`true`) passes, ready for `/codeo:qc`. Pushed with this dossier.

## Questions

None.

## Notes

- 2026-12-12 — the branch already contained `origin/main` at the start (`sync-main.sh`), and `overlap.sh` printed nothing.
- 2026-12-12 — for `/codeo:triage`, to be filed with `/codeo:issue` (no issue number yet): the final review found that a value in quotes after `token` (`token "abc…"`, `token 'abc…'`, JSON `"token":"…"`) passes through the cause line, because the quote breaks rule 4's character class; a 40-hex value inside quotes is still caught by rule 6. It is outside the six forms the issue and plan name, so it was not fixed here.
- 2026-12-12 — deferred minors (test polish in `tests/track.test.sh`, from the Task 1 review): the `marker-cut-long` assertion (no 201 `x` in a row) cannot fail in its fixture, which holds only 195 `x`; the second cut case does not assert where the cut falls; the `url-pw` row's `user:` check is redundant beside its exact-text check. The secret-absence assertions in the same cases carry criterion 3.

## Outcome

**Built.** `gh_cause` in `templates/containers/.devcontainer/codeo-track.sh` (and `.devcontainer/codeo-track.sh`, refreshed by `containers.sh --force`) redacts with six `sed -E` rules in one program: GitHub token prefixes (as before), `Bearer <x>` (keyword kept), the value after `Authorization: <scheme>`, 20 or more token characters after `token` (any letter case), the userinfo of a URL (`://<redacted>@host`), and any run of 40 or more hex digits. Redaction runs before the cut at 200 characters; the 403/404 hint is still matched on the unredacted line. Template revision 7 to 8, `templates/containers.manifest` rewritten. Commit `59900b2`. Tests: `cause_redacts_every_credential_form` and `cause_cut_never_splits_a_secret` in `tests/track.test.sh`, red first (22 failures) then green. Commit `a45dea4`: the redaction sentence in `.devcontainer/README.md` and `docs/home-checkout.md` lists the forms, and `changelog.d/371.md` is the changelog fragment.

**Documentation pages changed.** `.devcontainer/README.md`, `docs/home-checkout.md` (as the plan names them); no wiki module.

**Build result.** The `shell` suite's `build` is `true`: exit 0. For the implementers' own evidence: `bash tests/run.sh` exit 0, `bash scripts/containers.sh --check` exit 0, `shellcheck` findings the same as before the change. These are `/codeo:qc`'s to grade, not this step's.

**Deviations from the plan.** One ruling the plan left open: `#` is the `sed` delimiter for rule 4 as well as rule 5, because rule 4's bracket expression holds `/`. Task 2 (documentation only) had no separate task review; the final whole-branch review covered it. No lease or deployment (no shared environment is configured).

**Review.** Task 1: reviewed, approved, no Critical or Important findings. Final whole-branch review (Sonnet, as the project's subagent model is never escalated): ready to merge, no Critical or Important findings.

### Round 2 — 2026-12-12
(after plan.md round 2)

**Built.** Plan Task 3, one commit (`a01a7c8`, `fix: redact an Authorization value with no scheme, leave paths after "token" alone (#371)`). In `gh_cause` (template, refreshed into `.devcontainer/codeo-track.sh`): rule 3 is now `([Aa]uthorization: *)(([Bb]earer|[Bb]asic|[Tt]oken) +)?[^ ]+` → `\1\2<redacted>` (the word after `Authorization:` is always redacted; `Bearer`, `Basic` and `token` stay as the scheme), and rule 4's value may not start with `/`, `.` or `~`. Template revision 8 to 9, manifest re-stamped, the comment above `gh_cause` rewritten (no line over 120 columns). `tests/track.test.sh`: eight new rows in `cause_redacts_every_credential_form` (`auth-bare`, `auth-bare-tail`, `auth-nospace`, `auth-lower`, `auth-prose`, `token-b64`, `path-abs`, `path-home`), and the second cut case now asserts `x <red)` present and `x 0123` absent (QC F3). RED before the code: 11 expected failures and none unexpected.

**Answers to the send-back (qc.md round 1).** F1 (blocking): fixed by the widened rule and the matching sentence in both pages. F2: the path after `token:` is left alone; the prose line after `authorization:` loses one word, pinned by `auth-prose`. F3: fixed in the cut test. F4 (not taken by the plan) and F5 (pre-existing) need nothing here.

**Documentation pages changed.** `.devcontainer/README.md` (line 711) and `docs/home-checkout.md` (line 160), the same sentence; `changelog.d/371.md` names revision 9. No wiki module.

**Build result.** The `shell` suite's `build` is `true`: exit 0. For the implementer's own evidence: `bash tests/run.sh track`, `template-manifest` and `containers` pass, `bash scripts/containers.sh --check` exits 0, `bash tests/run.sh` exits 0, shellcheck messages equal to `origin/main`'s (11, 11, 102). Not graded here: that is `/codeo:qc`'s.

**Deviations from the plan.** None in the code. The plan's Task 3 text says the two script copies differ in "five" placeholder lines; they differ in six (`@REPO_SLUG@` twice, `@CODENAME@` four times), as they did before the task, so the task added none. A separate whole-branch review was not dispatched for this round: the round is one task, whose own review (spec compliant, approved, no Critical or Important, two notes that need nothing) covers the whole round-2 diff; round 1's whole-branch review stands for the rest. No deployment (no environment configured).

**Deferred minors.** The test polish listed under Notes for round 1 other than F3 stays deferred.

### Round 3 — 2026-12-12
(after plan.md round 3)

**Built.** Plan Task 4, one commit (`8c59516`, `fix: redact the whole Authorization header, keywords in any letter case, a tab before the value (#371)`). In `gh_cause` (template, refreshed into `.devcontainer/codeo-track.sh`): a tab is turned into a space before the control characters are dropped (QC F7); rule 2 reads `Bearer` in any letter case (F5); rule 3 reads the header name in any letter case, keeps a `Bearer`, `Basic` or `token` scheme word (any case) and redacts everything after it, or after `Authorization:` when there is none, to the end of the line (F6, Q3). Template revision 9 to 10, manifest re-stamped, the comment above `gh_cause` rewritten (no line over 120 columns). `tests/track.test.sh`: rows `auth-token`, `auth-bare-tail`, `auth-prose` changed to the new expected text; nine rows added (`auth-upper`, `auth-negotiate`, `auth-ntlm-tail`, `auth-digest`, `auth-name-upper`, `auth-hinted`, `bearer-upper`, `token-tab`, `bearer-tab`). RED before the code: the three changed and nine new rows failed (22 failures with their secret lines), nothing else.

**Answers to the send-back (qc.md round 2).** F6 (blocking): fixed by the whole-header rule; `Negotiate`, `NTLM`, `Digest` and an upper-case `BEARER` no longer print their credential. F5: fixed by rule 2 and rule 3. F7: fixed by the tab step. F8: the behaviour stays as the plan chose it; both pages now say "the user, and the password when there is one, before the `@` of a URL". F4 needs nothing here.

**Documentation pages changed.** `.devcontainer/README.md` (line 711) and `docs/home-checkout.md` (line 160), the same sentence; `changelog.d/371.md` names revision 10. No wiki module.

**Build result.** The `shell` suite's `build` is `true`: exit 0. For the implementer's own evidence: `bash tests/run.sh track`, `template-manifest` and `containers` pass, `bash scripts/containers.sh --check` exits 0, `bash tests/run.sh` exits 0, shellcheck messages equal to `origin/main`'s (11, 11, 102). Not graded here: that is `/codeo:qc`'s.

**Deviations from the plan.** One, ruled: the plan's row `auth-digest` lists `alice` among the secrets, but `alice` is in the container name `codeo-alice-337` that every row's failure line prints, so the assertion failed on a line whose cause was fully redacted. The row's secrets are `username=` and `6629fae4` instead (the parameter name and value); the plan's text still says `alice`. No change in the code. A separate whole-branch review was not dispatched: the round is one task, whose own review (spec compliant on seven checks, approved, no findings) covers the whole round 3 diff; round 1's whole-branch review stands for the rest. No deployment (no environment configured). The base needed no merge (the branch already contained `origin/main`).

**Deferred minors.** The test polish listed under Notes for round 1 other than F3 stays deferred.

## Log

- 2026-12-12 — implemented: plan tasks 1-2 (commits 59900b2, a45dea4) · cost: codeo 1.1.1 · 33m · sonnet-5-5 299k in + 5.6M cached / 31k out  · time: model 32m35s · tools 0m35s · network 0m00s · engineer 0m00s · idle 0m00s · wall 33m10s · on linux-x86_64
- 2026-12-12 — implemented round 2: plan task 3 (commit a01a7c8) · cost: codeo 1.1.1 · 14m · sonnet-5-5 210k in + 4.4M cached / 19k out · time:  · time: model 11m56s · tools 0m10s · network 0m00s · engineer 1m56s · idle 0m00s · wall 14m02s · on linux-x86_64
- 2026-12-12 — implemented round 3: plan task 4 (commit 8c59516) · cost: codeo 1.1.1 · 45m · sonnet-5-5 209k in + 5.9M cached / 21k out · time:  · time: model 4m48s · tools 0m08s · network 0m00s · engineer 39m49s · idle 0m00s · wall 44m45s · on linux-x86_64
