# Issue #607 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/607 |
| Branch | `docs/607-remove-wiki-refresh-codeo-close` |
| Owner | kbajpai |
| Updated | 2026-12-25 |

## Where this stands

Branch `docs/607-remove-wiki-refresh-codeo-close` cut off `main` at
`087a6b95e18ea2adb146c98cd0a64ee361e8d67f`. Intake is done; `/codeo:plan` is next.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/607 — Remove wiki refresh from /codeo:close and replace /codeo:wiki with an independent /codeo:docs skill (docs, wiki, and man pages) |
| State | open · labels `documentation`, `enhancement`, `priority: medium` |
| Branch | `docs/607-remove-wiki-refresh-codeo-close` off `main` at `087a6b95e18ea2adb146c98cd0a64ee361e8d67f` |
| Board | Ready → In progress |

**Problem.** `/codeo:close` (step 13a) offers a wiki refresh that pauses closing a merged PR
for minutes while leases and the lock are held. `/codeo:wiki` only regenerates the GitHub Wiki
from `docs/`. There is no standalone skill that audits and refreshes Markdown docs, man pages
and the wiki, together or selectively. The issue asks to remove the refresh from `close` and
replace `/codeo:wiki` with `/codeo:docs`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `skills/close/SKILL.md` no longer mentions, offers, or runs wiki refreshes, and `tests/close-skill.test.sh` passes.
- [ ] `skills/wiki/` is replaced by `skills/docs/SKILL.md` (`/codeo:docs`), capable of independently refreshing (1) project docs, (2) man pages (when present in the repo), and (3) the GitHub Wiki (when `wiki.publish` is `true`, with diff review and explicit confirmation before pushing).
- [ ] Repo-modifying steps (`docs/` and man pages) respect branch protection and role guards (never committing directly to `main`), while wiki-only publishing keeps `wiki.sh`'s confirmation and scratch-fingerprint safety guarantees.
- [ ] All active docs, overlays, `role.sh`, `scripts/doctor.sh`, and skill inventories reference `/codeo:docs` rather than `/codeo:wiki`.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

**Out of scope.** Auto-running `/codeo:docs` on every PR or inside `/codeo:close`; auto-merging
any PR that `/codeo:docs` creates for `docs/` or man-page updates.

**Open at intake.** Left to `/codeo:plan`: the role and branch model for `/codeo:docs` (home
checkout vs. feature branch); config-key compatibility (`wiki.publish`, `review.*.points.wiki`
vs. `docs.*` aliases); man-page discovery for adopter projects; which engine refreshes `docs`
and `man` vs. `wiki`.

## Log
- 2026-12-25 — initialized: branch docs/607-remove-wiki-refresh-codeo-close off main at 087a6b95e18ea2adb146c98cd0a64ee361e8d67f · cost: codeo 1.9.0 · 1m · sonnet-5-6 67k in + 421k cached / 4k out · time:  · time: model 0m26s · tools 0m00s · network 0m09s · engineer 0m00s · idle 0m00s · wall 0m35s · on linux-x86_64
