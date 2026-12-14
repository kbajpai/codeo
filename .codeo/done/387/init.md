# Issue #387 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/387 |
| Branch | `fix/387-close-remaining-gaps-codeo-track` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Branch `fix/387-close-remaining-gaps-codeo-track` cut off `main` at `508162f19444ad90cccc09caeb9152d8c69843bd`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-13 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/387 — Close the remaining gaps in codeo-track.sh's gh_cause redaction |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/387-close-remaining-gaps-codeo-track` off `main` at `508162f` |
| Board | Ready → In progress |

**Problem.** `gh_cause` in `.devcontainer/codeo-track.sh` (lines 200-222) redacts credentials in the first line of a failed `gh` call before the tracker prints it, but four shapes still leak: a JSON-quoted `"Authorization":"Basic …"` header, `Authorization : Basic …` with a space before the colon, a quoted value after `token`, and a URL password holding an unencoded `/` (the userinfo rule stops at `/`). One line without a credential, `authorization: required for this endpoint`, is altered (everything after the colon becomes `<redacted>`). The work closes these gaps while still redacting whenever a rule cannot tell, decides whether the userinfo rule (`://` up to the next `@`) is wider than the docs' "user and password" and makes the docs match, pins each shape with a test fixture that fails before the change, and keeps the redaction one shared piece of code so #373 can reuse it. `BEARER abc123` and `could not read token: /home/alice/...` are already fixed and are not part of this issue. `.devcontainer/README.md` and `docs/home-checkout.md` must describe what the code redacts.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Each input in the table above prints without the credential, except `authorization: required for this endpoint`, which prints unchanged.
- [ ] The existing redaction cases in `tests/track.test.sh` still pass.
- [ ] A test fixture for each new shape fails against the code before the change.
- [ ] `.devcontainer/README.md` and `docs/home-checkout.md` describe what is redacted as the code does it.
- [ ] The `marker-cut-long` fixture in `tests/track.test.sh` holds enough characters to reach the 200-character cut, so it can fail.

**Out of scope.** Redacting other environments' secrets (cloud keys, npm tokens). Reusing the rules in `review.sh` (#373).

**Open at intake.** None. Related: #371 added the redaction rules, and #373 (already in flight on its own branch) is meant to reuse the same rules, so the redaction should stay one shared piece of code.

## Log

- 2026-12-13 — initialized: branch fix/387-close-remaining-gaps-codeo-track off main at 508162f19444ad90cccc09caeb9152d8c69843bd · cost: codeo 1.1.1 · 0m · sonnet-5-5 21k in + 408k cached / 3k out · time:  · time: model 0m16s · tools 0m13s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m29s · on linux-x86_64
