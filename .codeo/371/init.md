# Issue #371 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/371 |
| Branch | `fix/371-redact-token-x-bare-40` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Branch `fix/371-redact-token-x-bare-40` cut off `main` at `89255cffc2f576b1c8c3e74e27a744cb51c6a635`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-12 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/371 — Redact `token <x>`, bare 40-hex tokens and `user:pass@` URLs from the cause text in `codeo-track.sh` |
| State | open · labels `bug`, `priority: low` |
| Branch | `fix/371-redact-token-x-bare-40` off `main` at `89255cf` |
| Board | Ready → In progress |

**Problem.** `gh_cause` in `.devcontainer/codeo-track.sh` (line 203) prints the first line of `gh`'s error when the tracking comment cannot be read or written, after replacing credentials with `<redacted>`. The `sed` at line 209 covers only the `ghp_`, `gho_`, `ghu_`, `ghs_`, `ghr_` and `github_pat_` prefixes and `Bearer <x>`. `token <x>` (required by #336's plan), an unprefixed 40-character hex string and the `user:pass@` part of a URL pass through, so a credential can land in scrollback, shell logs and a session transcript. The fix redacts those three forms in both copies of the script (`.devcontainer/` and `templates/containers/.devcontainer/`), keeps the keyword and the URL host readable, and updates the docs that describe the cause line.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A test feeds each form in the table above, plus `github_pat_…` and `Bearer …`, through `gh_cause` and shows none of the secrets in the output and `<redacted>` in its place.
- [ ] A cause line with no credential is unchanged, apart from the 40-hex rule.
- [ ] A line of 200 characters or more is still cut at 200, and the secret is not left in a cut that splits it.
- [ ] The 403/404 hint for a fine-grained token still appears.
- [ ] `scripts/containers.sh --check` and `bash tests/run.sh` pass, and `shellcheck` is clean.

**Out of scope.** Redacting the cause in other scripts, or in `gh`'s own stderr elsewhere. Preventing a credential from reaching `gh`'s error output in the first place. Keeping commit SHAs readable in the cause line.

**Open at intake.** Whether the 200-character cut runs before or after the redaction (a secret split by the cut could leave a partial token); the issue leaves it for the plan to settle, and the third criterion requires that no secret survives a split cut. The intake decision (Q1) was to redact every bare 40-hex string and accept that commit SHAs are hidden too. Reference: `.devcontainer/codeo-track.sh` (`gh_cause`, lines 200-215), `templates/containers/.devcontainer/codeo-track.sh`, `docs/plans/2026-12-11-tracking-comment-cause-336.md` (Global Constraints, Redaction), `.codeo/done/336/qc.md` F1, `.devcontainer/README.md`, `docs/home-checkout.md`, #336.

## Log

- 2026-12-12 — initialized: branch fix/371-redact-token-x-bare-40 off main at 89255cffc2f576b1c8c3e74e27a744cb51c6a635 · cost: codeo 1.1.1 · 0m · sonnet-5-5 23k in + 291k cached / 3k out · time: model 0m16s · tools 0m11s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m27s · on linux-x86_64
