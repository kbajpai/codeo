# Issue draft — release after #194 and #268

## Request

Cut the next codeo release once #194 (multi-engineer safety, tracking) and #268 (round-robin host pool) are done, and pin this project to it.

## Findings

- Latest tag is v1.0.14; `plugin.ref` names it.
- #194 is open, but all seven child issues (#195-#201) are closed. Only the tracking issue itself is still open.
- #268 depends on #267 (host service), which is open. So in practice the release also waits for #267.
- Since #265, `tools/release.sh prepare` bumps `plugin.ref` in the release PR itself, so the old "second pin PR" step is gone.
- 17 fragments are already waiting in `changelog.d/` (196, 197, 199, 201, 256, 257, 259, 261-265, 271-273).
- Memory: no new issues until Backlog and In progress are clear. The user asked for this one explicitly; confirm at the gate.

## Questions

1. Version: v1.0.15 (patch, as for every release so far), or v1.1.0, since multi-engineer safety and remote host pools are a bigger change? — answered: v1.1.0
2. Gate: "done" means #194 closed, plus #267 and #268 closed? Or is #194 done already, since all its children are closed? — answered: #194, #267 and #268 all closed
3. Contents: everything merged to `main` when the release starts (the list fixed at that point), or only #194/#268 plus what is already merged? — answered: everything merged at start, fixed then
4. The backlog-first rule: file this now, while the Backlog is not clear? — answered: file it now (exception)

## Draft

Title: Release v1.1.0 once #194, #267 and #268 are closed
Type: none (the repository has no Issue Types)
Labels: `priority: medium` (rubric: the default; nothing is blocked and no one is waiting on it yet)
Body: as presented at the review gate (scratchpad body.md).
