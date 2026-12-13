# Issue #372 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/372 |
| Branch | `fix/372-review-sh-tell-agy-staged` |
| Updated | 2026-12-13 |

## Where this stands

Planned and approved. No question was raised and no overlap with another workflow was found. The plan is `docs/plans/2026-12-13-agy-staged-paths-372.md` (unstaged, awaiting the engineer's commit). Next: `/codeo:implement`.

## Questions

None.

## Notes

- 2026-12-13 — explored read-only: `scripts/review.sh` (`run` passes the static prompt as `--print=$(cat "$prompt_file")` at line 620 and names no staged file; `export_copy` and `strip_dossiers` build `repo/` and `repos/<name>/`), the six `lib/review/prompt-*.txt` (none forbids shell commands) and `lib/wiki/prompt.txt` (does), `tests/fixtures/agy/stub-agy.sh` (logs the argument list and a `find . | sort` of the scratch directory, but no file's content), `tests/review.test.sh` (one case pins the whole scratch listing with a repository copy; manifest totals are pinned), `tests/fixtures/agy/shapes.sh` (the house form for a recorded real-agy procedure), `docs/review-engine.md`, `docs/troubleshooting.md`, `tests/review-docs.test.sh`, `tests/agy-fixtures.test.sh`.
- 2026-12-13 — decisions taken without a question, each open to the engineer at the gate: the `input/` paths go in the prompt, one per line in argument order; the repository copy's paths go in one file, `repo-files.txt`, at the scratch root, named by one sentence in the prompt (one argument holds at most 131072 bytes on Linux, so a large repository cannot be listed in the prompt); `review.sh` appends the path block at every point, the wiki point included; the manifest is unchanged, lines and totals (the issue says the manifest output stays intact; the list holds only paths of files already counted); a path with a control character is left out of the list and stays in the copy; `lib/wiki/prompt.txt` is not edited; the real-agy proof is a recorded procedure `tests/fixtures/agy/paths.sh` with `paths-result.txt`, run in this container on invented content only (nothing from this repository goes to Google).
- 2026-12-13 — agy in this container: `review.sh status` printed `installed=yes`, `sign-in=yes`, so the real run is a task of this checkout and no task is marked for the engineer's host.
- 2026-12-13 — known limit left as it is: a call with thousands of inputs could still exceed one argument's limit through the `input/` paths; no skill passes more than a few tens.
- 2026-12-13 — skills: `superpowers:brainstorming` and `superpowers:writing-plans` used; `engineering:system-design` and `engineering:architecture` are not installed here and were not needed (no new component, no technology choice), so their structure was not applied.
- 2026-12-13 — other workflows in flight (`inflight.sh --except 372`): #377 (`feat/377-reduce-token-consumption-accumulated-codeo`, kbajpai), #382 (`feat/382-enforce-single-controller-worker-only`, kbajpai) and #364 (`fix/364-fix-github-workflows-qc-verdict`, kbajpai) are all at `init` with no footprint and no changed files, so there is nothing to compare yet; that is not the same as touching nothing. `overlap.sh` runs once this plan's footprint is written. Draft footprint: `scripts/review.sh`, `lib/review/prompt-*.txt`, `tests/review.test.sh`, `tests/review-docs.test.sh`, `tests/agy-fixtures.test.sh`, `tests/fixtures/agy/stub-agy.sh`, `tests/fixtures/agy/paths.sh`, `tests/fixtures/agy/paths-result.txt`, `tests/fixtures/agy/README.md`, `docs/review-engine.md`, `docs/troubleshooting.md`, `changelog.d/372.md`, the plan file; no wiki page; no exclusive resource (nothing under `skills/**` or `tests/*-skill.test.sh`).
- 2026-12-13 — no agy review asked for in this invocation.

- 2026-12-13 — plan approved by the engineer.


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-agy-staged-paths-372.md` (unstaged, awaiting the engineer's commit) |
| Shape | an executable plan under `docs/plans/`, five checkbox tasks each with its proof command; no reference doc (`docs/review-engine.md` is updated by Task 5) |

**Decisions.** `review.sh` composes agy's prompt: the static text, then `input/<name>` for every input in argument order, at every point including wiki. A repository copy's paths (`repo/…`, `repos/<name>/…`) go in one file, `repo-files.txt`, at the scratch root, written only when a copy exists and named by one sentence in the prompt, so a large repository stays clear of the 131072-byte limit of one argument. The six `lib/review/prompt-*.txt` gain the file-reading-tool and no-shell rule the wiki prompt already has. The manifest is unchanged, lines and totals. A path with a control character is left out of the list. The real-agy proof is a recorded procedure, `tests/fixtures/agy/paths.sh`, with `paths-result.txt`, run in this container on invented content only.

**Rejected.** Listing the copy in the prompt (breaks on a large repository); putting the list under `input/` (an input's base name could collide); per-prompt placeholders (seven files to keep in step with the code); a manifest line for the list (changes pinned totals); refusing a run over one odd file name; sending this repository to Google for the real run.

**Documentation the plan changes.** `docs/review-engine.md` (What agy receives, the scratch directory, the manifest, the flow diagram), `docs/troubleshooting.md` (unusable output), `tests/fixtures/agy/README.md`, `tests/review-docs.test.sh` and `tests/agy-fixtures.test.sh` (pins), and the fragment `changelog.d/372.md`. No wiki module.

**Open.** Nothing. No intake question was resolved here, no `/codeo:issue` filed; `engineering:system-design` and `engineering:architecture` were not installed and not needed. No agy review was requested. Known limit left alone: thousands of inputs in one call could still exceed one argument.

### Footprint

```
files:      scripts/review.sh, lib/review/prompt-*.txt, tests/review.test.sh, tests/review-docs.test.sh, tests/agy-fixtures.test.sh, tests/fixtures/agy/stub-agy.sh, tests/fixtures/agy/paths.sh, tests/fixtures/agy/paths-result.txt, tests/fixtures/agy/README.md, docs/review-engine.md, docs/troubleshooting.md, changelog.d/372.md, docs/plans/2026-12-13-agy-staged-paths-372.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-13 — draft at the review gate, no questions raised · cost: codeo 1.1.1 · 5m · fable-5-2 162k in + 1.7M cached / 32k out · time: model 5m06s · tools 0m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 5m16s · on linux-x86_64
- 2026-12-13 — planned: docs/plans/2026-12-13-agy-staged-paths-372.md · cost: codeo 1.1.1 · 8m · fable-5-2 167k in + 2.3M cached / 36k out · sonnet-5-5 158k in + 373k cached / 1k out · time: model 5m47s · tools 0m15s · network 0m00s · engineer 1m42s · idle 0m00s · wall 7m44s · on linux-x86_64
