# Issue #314 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/314 |
| Branch | `fix/314-remove-empty-pp-codeo-man` |
| Updated | 2026-12-08 |

## Where this stands

Round 1 done. Build and the full suite pass, all four acceptance criteria are met, the independent review found nothing Critical or Important, and the verdict is clear. Next: `/codeo:close`.

## Questions

None.

## Notes

- Non-blocking, from the reviewer: see F1-F3 in Round 1.
- Not this change's, said once: `dossier-check.sh .codeo/314` reports `issue.md` with no `## Outcome` and a log line without a cost. `issue.md` is `/codeo:issue`'s file from intake, written before this workflow; this pass leaves it alone.

## Outcome

### Round 1 — 2026-12-08

Graded base: 0cded90d491a89efcf5a0f5d62c68726da52443b

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contained origin/main` (exit 0). `overlap.sh 314`: nothing printed, exit 0. `overlap.sh --outside 314`: nothing printed, exit 0 (no path outside the footprint).

`scope.sh origin/main HEAD`:

```
scope: suite shell needed for unclassified paths:
  .codeo/314/implement.md
  .codeo/314/init.md
  .codeo/314/issue.md
  .codeo/314/plan.md
  changelog.d/314.md
  templates/containers.manifest
  templates/containers/.devcontainer/codeo
  templates/containers/.devcontainer/codeo.1
suite.shell=true
```

No shared environment is configured: no `deploy=` line, no `#### Environment` block, no lease.

**Build.** Suite `shell`, build `true`: exit 0.

**Tests.** `bash tests/run.sh`, run whole: `all cases passed`, exit 0.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| `mandoc -T utf8 -W warning` prints nothing for `.devcontainer/codeo.1` and for the template rendered with its placeholders filled | met | In a clean worktree at HEAD: exit 0 and no output for the page, and for the template after the `acme` / `acme/shop` / `trunk` substitution. `case_renders_when_a_renderer_exists` now renders both. |
| `bash tests/manpage.test.sh` passes with mandoc installed, and still skips cleanly with no renderer | met | With mandoc: `all cases passed`. With mandoc, man, nroff and groff off `PATH`: `skip: no man renderer` and `all cases passed`. |
| Re-adding an empty `.PP` to either copy makes `tests/manpage.test.sh` fail | met | A `.PP` inserted before the `.TP` that opens `CODEO_HOME`, in each copy in turn: exit 1 with `<file>:196: empty .PP before .TP` from `case_no_empty_paragraph_macro` and a mandoc failure from `case_renders_when_a_renderer_exists`; the file was restored after each. The reviewer got the same result independently. |
| `bash tests/run.sh` no longer lists `manpage.test.sh` among its failures | met | The full run above: `all cases passed`. |

**Documentation.** The plan says no page moves, and that holds: the rendered page is unchanged (the implement round's `cmp` of the mandoc render before and after printed nothing), and the diff changes no behaviour a page under `docs/` describes. No project documentation rules are configured. The changelog fragment's two bullets are true, and its `containers.sh --force` step matches the template revisions that moved (`codeo.1` 27 to 28, `codeo` 55 to 56).

**Project rules.** No invariants document and no further rules from the overlay (exit 3 each).

**Independent review** (reviewer model `opus`, given the acceptance criteria and the range only). Quoted, in plain text: no Critical, no Important; ready to merge. It re-ran the managed-file checks (`tools/man-embed.sh --check`, `containers.sh --check`, man-embed, template-manifest, containers and changelog tests), the mutation proof in both copies with and without a renderer, and found no false positive from the awk helper under mawk. It declined to judge the whole suite, which this pass ran.

**Findings.**
- F1 (non-blocking) — `tests/manpage.test.sh:142-152`: the renderer-free check does not flag every empty paragraph mandoc warns about: `.PP` followed by `.sp`, `.br`, `.SY`, a blank line, a bare `.` or a `'\"` comment. The helper's comment states its narrower scope, the page has none of these, and mandoc still catches them in the dev container. Whose: neither; a possible later widening.
- F2 (non-blocking) — `tests/manpage.test.sh:3-4`: the header comment says the page "is read as text … not rendered, so no man renderer is needed", which has been untrue since #292 and is more so now that the file renders both copies. It is not on a line this change touched. Whose: a later cleanup.
- F3 (non-blocking) — without a renderer the render case prints `skip: no man renderer` once per copy, so twice. Cosmetic.

No issue was filed for these.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-08 — qc round 1: clear · cost: codeo 1.1.0 · 20m · opus-5-5 364k in + 2.6M cached / 14k out · sonnet-5-5 188k in + 1.5M cached / 4k out
