# Issue #326 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/326 |
| Branch | `feat/326-widen-agy-beyond-review-context` |
| Owner | kbajpai |
| Updated | 2026-12-09 |

## Where this stands

Initialized: branch `feat/326-widen-agy-beyond-review-context` cut off `origin/main` at `7e94a82b6d38c81766338967be84df17273f55de` and pushed. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-12-09 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/326 — Widen agy beyond review: a context map at /codeo:init, blind spec tests, and release-note drafts |
| State | open · labels `enhancement`, `priority: low`, `agy` |
| Branch | `feat/326-widen-agy-beyond-review-context` off `main` at `7e94a82` |
| Board | Ready → In progress |

**Problem.** agy only reviews, at four points. The issue adds three roles the engineer requests by name: a context map written into `init.md` at `/codeo:init` (read-only; a multi-repository project can name further repositories), black-box tests written from `issue.md` and `plan.md` alone and landed only after the engineer approves a diff, and optional release-note drafts from `.codeo/done/<N>/close.md` and `changelog.d` that never write `CHANGELOG.md` directly. The same discipline as #312 applies: only the engineer's words turn a role on, nothing is sent without a manifest, and every failure is named from the failure list in `docs/review-engine.md`. The first and third roles do not depend on the read-only boundary (#325); the spec-test role does if agy needs a writable scratch area.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Each role runs only when the engineer asks for it by name, and a test shows no agy call without that request.
- [ ] Each role's `review.sh manifest` output lists what would be sent, before any call.
- [ ] The context map lands in `init.md` as an editable section marked as agy's, and a project that names a second repository gets that repository's map.
- [ ] Blind spec tests: a test shows the agy input holds no implementation file, and the tests reach the repository only after the engineer approves the diff. The boundary the role relies on is named in the docs.
- [ ] Release notes: a draft is produced for a closed issue and `CHANGELOG.md` is never written by it. If this item is dropped in planning, the decision is recorded in the issue.
- [ ] Each agy failure cause in `docs/review-engine.md` produces its named message without failing the calling skill, tested with agy stubbed.
- [ ] `docs/skills.md`, `docs/review-engine.md` and `docs/skills-inventory.md` describe the roles, and the documentation and inventory tests pass.

**Out of scope.** Whole skills on agy. Reconciling reviewer disagreements. agy-generated wiki pages (#322). Building the read-only boundary (#325).

**Open at intake.** Whether the spec-test role needs a writable scratch area or hands its tests back as text, and which host skill it runs under, are for `/codeo:plan`; if it needs a writable area, that role waits for #325's outcome. Whether release notes are kept is also a planning decision. #325 is in flight on its own branch.

## Log

- 2026-12-09 — initialized: branch feat/326-widen-agy-beyond-review-context off main at 7e94a82 · cost: codeo 1.1.0 · 0m · sonnet-5-5 15k in + 149k cached / 467 out
