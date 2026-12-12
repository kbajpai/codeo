# Issue #371 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/371 |
| Branch | `fix/371-redact-token-x-bare-40` |
| Updated | 2026-12-12 |

## Where this stands

Round 1 done: both plan tasks built and committed, the `shell` suite's build (`true`) passes, ready for `/codeo:qc`. Commits are pushed.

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

## Log

- 2026-12-12 — implemented: plan tasks 1-2 (commits 59900b2, a45dea4) · cost: codeo 1.1.1 · 33m · sonnet-5-5 299k in + 5.6M cached / 31k out  · time: model 32m35s · tools 0m35s · network 0m00s · engineer 0m00s · idle 0m00s · wall 33m10s · on linux-x86_64
