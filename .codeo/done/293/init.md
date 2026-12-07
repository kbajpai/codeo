# Issue #293 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/293 |
| Branch | `fix/293-fix-open-doctor-ruleset-documentation` |
| Owner | kbajpai |
| Updated | 2026-12-07 |

## Where this stands

Branch `fix/293-fix-open-doctor-ruleset-documentation` cut off `main` at `c075be9`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/293 — Fix the open doctor, ruleset and documentation findings of #201 and #272 |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/293-fix-open-doctor-ruleset-documentation` off `main` at `c075be9` |
| Board | Ready → In progress |

**Problem.** Doctor, ruleset and documentation findings left open by #201 and #272. The head-run `qc-verdict` job in `ci.yml` lets a PR that edits `scripts/qc-verdict.sh` satisfy the required check through its own run until the standalone workflow replaces it. Ruleset matching ignores `exclude`, `exempt` and wildcard includes and `tools/rulesets.sh check` matches by substring; `doctor` reads the base config without the `origin/HEAD` fallback `plugins.sh` has. A list of doc and message corrections (`ruleset-tags` among `skipped:` rows, the 27-line output, the `plugin-pin` "behind" message) and the #272 `tools` findings (F1-F4) close it.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A pull request that edits `scripts/qc-verdict.sh` cannot satisfy the required check through its own run.
- [ ] `tools/rulesets.sh check` and `doctor` agree on a ruleset using `exclude`, a wildcard include, and `refs/tags/*`.
- [ ] Every documentation and message item above reads correctly against the code.
- [ ] The suite passes.

**Out of scope.** Applying the live rulesets, which is a post-merge host step (see the live-checks issue). Whether refs, not only tags, are allow-listed (a plan decision of #201).

**Open at intake.** Nothing.

**Adopted.** `.codeo/293/issue.md`, from `codeo/intake`.

## Log

- 2026-12-07 — initialized: branch fix/293-fix-open-doctor-ruleset-documentation off main at c075be9 · cost: codeo 1.1.0 · 1m · sonnet-5-5 21k in + 1.1M cached / 5k out
