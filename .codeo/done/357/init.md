# Issue #357 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/357 |
| Branch | `feat/357-strip-host-credentials-agy-s` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Branch `feat/357-strip-host-credentials-agy-s` cut off `main` at `89255cffc2f576b1c8c3e74e27a744cb51c6a635`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-12 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/357 — Strip host credentials from agy's environment and pass --disable-slash-commands in review.sh run |
| State | open · labels `enhancement`, `priority: medium`, `agy` |
| Branch | `feat/357-strip-host-credentials-agy-s` off `main` at `89255cf` |
| Board | Ready → In progress |

**Problem.** `review.sh run` starts `agy` with the caller's whole environment except `CODEO_*` and `OLDPWD` (`scripts/review.sh:633-640`), and `review.sh status` runs `"$command" usage` (`scripts/review.sh:129`) with no stripping. `CLAUDE_PROJECT_DIR`, `CLAUDE_PLUGIN_ROOT`, `ANTHROPIC_API_KEY`, `GH_TOKEN` and `GITHUB_TOKEN` therefore reach `agy`, and `CLAUDE_PROJECT_DIR` hands it the repository path the `CODEO_*` strip was meant to hide. `run` also omits `--disable-slash-commands`, so slash-like text in a diff or issue draft can be expanded in print mode. `docs/review-engine.md` says `agy` gets nothing beyond the review input and the scratch directory, which this contradicts. The fix is one shared strip helper for `run` and `status`, plus the flag on every `run`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With `CLAUDE_PROJECT_DIR`, `CLAUDE_PLUGIN_ROOT`, `ANTHROPIC_API_KEY`, `GH_TOKEN`, `GITHUB_TOKEN`, `GH_ENTERPRISE_TOKEN`, `GITHUB_ENTERPRISE_TOKEN` and `CODEO_PROJECT_ROOT` exported by the caller, the `agy` process sees none of them in either `review.sh run` or `review.sh status`.
- [ ] `HOME`, `PATH` and an unrelated variable set by the caller are still visible to `agy`.
- [ ] The `agy` argument list contains `--disable-slash-commands` on every `run`.
- [ ] `docs/review-engine.md` (including Limits line 215) reflects the stripped environment and `--disable-slash-commands`.
- [ ] Existing review tests still pass, and the tests pin both changes.
- [ ] `bash tests/run.sh` passes and `shellcheck` is clean.

**Out of scope.** A strict allow-list of variables. Kernel-enforced confinement of `agy` (#342). The `brain/` cleanup race and accumulating `conversations/*.db` files (left to #342). The `status` timeout bug (#355).

**Open at intake.** Whether the strip should later become a strict allow-list (safer on paper, but risks dropping a variable `agy` needs; #342 may make it moot). The intake decision (Q1) was to strip named secrets now and leave the allow-list open. Reference: `scripts/review.sh` (`status` line 129, `strip` block 633-640, argument list 617-620), `tests/fixtures/agy/help.txt`, `docs/review-engine.md` (scratch directory, Privacy, Limits line 215), #342, #355.

## Log

- 2026-12-12 — initialized: branch feat/357-strip-host-credentials-agy-s off main at 89255cffc2f576b1c8c3e74e27a744cb51c6a635 · cost: codeo 1.1.1 · 0m · sonnet-5-5 24k in + 362k cached / 3k out · time: model 0m22s · tools 0m11s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m33s · on linux-x86_64
