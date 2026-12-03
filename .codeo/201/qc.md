# Issue #201 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/201 |
| Branch | `feat/201-add-server-side-backstop-issue` |
| Plan | `docs/plans/2026-12-03-server-side-backstop-201.md` |
| Updated | 2026-12-03 |

## Where this stands

Round 1 stopped at step 2 on one overlap question, Q1. No verdict is written until it is answered. The sync merged one commit from `origin/main` (#263's completions, 0082fb8) cleanly.

## Questions

### Q1 — #273 (`feat/273-build-dev-container-image-local`, kbajpai, at qc, PR open) also edits `glob:templates/containers.manifest`, `glob:docs/setting-up.md` and `glob:docs/container-templates.md`; proceed and coordinate, sequence after #273, or re-scope?

`overlap.sh 201` printed:

```
273	docs/container-templates.md
273	docs/setting-up.md
273	glob:docs/container-templates.md
273	glob:docs/setting-up.md
273	glob:templates/containers.manifest
273	templates/containers.manifest
```

#273's own footprint already records `sequenced: beside #201 — templates/containers.manifest (Q4), docs/setting-up.md and docs/container-templates.md, different sentences (Q7)`. #273 has a clear QC verdict and waits on `/codeo:close`, so it will probably merge first.

**Why it matters:** this branch re-stamps the `plugins.sh` line of `templates/containers.manifest` and edits other paragraphs of the same two pages. #273 re-stamps the `codeo` and `codeo-container.sh` lines. Whichever merges second gets a conflict in the manifest. You resolve it by re-running `bash scripts/containers.sh --stamp`, not by hand. QC cannot go past step 2 until this is settled.

**Options:**
- *Proceed and coordinate* (recommended): different manifest lines and different paragraphs. #273 has already agreed to sit beside #201. If #273 merges first, `/codeo:close` or the next sync merges it here and re-stamps.
- *Sequence after #273*: wait for #273 to merge, then run QC on the merged tree.
- *Re-scope*: drop this branch's edits to the two pages and the manifest. That is not a real option, because `plugins.sh` is a managed template and its stamp must move.

**Answer:**

## Notes

- 2026-12-03 — step 2: `sync-main.sh --abort-on-conflict` printed `sync-main: merged origin/main (1 commit(s))` and `also changed on main: docs/container-templates.md`, `docs/setting-up.md`, `templates/containers.manifest`. These are files to re-check against this branch once Q1 is answered.

## Outcome

_Pending_

## Log

- 2026-12-03 — qc round 1 stopped at step 2: Q1 raised (overlap with #273) · cost: codeo 1.0.14 · 1m · opus-5-5 107k in + 531k cached / 3k out
