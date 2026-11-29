# Issue #246 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/246 |
| Branch | `feat/246-move-ci-s-actions-checkout` |
| Owner | kbajpai |
| Updated | 2026-11-29 |

## Where this stands

Initialized and claimed. Branch `feat/246-move-ci-s-actions-checkout` was cut off `main` at `851014499c4cd85a136546e2ba37b0a2edb78e26` and pushed create-only; the issue is assigned to `kbajpai` and its card is In progress. Next: `/codeo:plan`, in the issue's container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/246 — Move CI's actions/checkout off the deprecated Node.js 20 runtime |
| State | open · labels `enhancement`, `priority: low` |
| Branch | `feat/246-move-ci-s-actions-checkout` off `main` at `851014499c4cd85a136546e2ba37b0a2edb78e26` |
| Board | Ready → In progress |

**Problem.** CI prints `Node.js 20 is deprecated ... actions/checkout@v4` on every run. GitHub forces Node 24 on Node 20 actions today, so jobs pass with a warning annotation, but when that fallback ends the required `tests` and `qc-verdict` checks could break. Both `actions/checkout` uses in `.github/workflows/ci.yml` (lines 21 and 30) need a release that targets Node 24.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A CI run on a pull request shows no Node.js 20 deprecation annotation.
- [ ] `tests` and `qc-verdict` still pass.

**Out of scope.** A test that rejects Node 20 pins in future workflows.

**Open at intake.** None. Its two questions were answered before filing (dossier `.codeo/246/issue.md`).

## Log

- 2026-11-29 — initialized: branch feat/246-move-ci-s-actions-checkout off main at 8510144 · cost: 1m · sonnet-5-5 19k in + 968k cached / 3k out
