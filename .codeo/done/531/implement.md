# Issue #531 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/531 |
| Branch | `feat/531-release-v1-5-1-main` |
| Updated | 2026-12-21 |

## Where this stands

Part 1 (Tasks 1-4 of `docs/plans/2026-12-21-release-v1-5-1-531.md`) is built, reviewed per task and as a whole branch, and pushed. Next is `/codeo:qc`. Part 2 (Tasks 5-10) is deliberately not run here: it starts from the merged `main`.

## Questions

None.

## Notes

- 2026-12-21 — No other workflow in flight (`inflight.sh`, `overlap.sh` printed nothing); `sync-main.sh`: the branch already contained `origin/main` (`e4779b4`).
- 2026-12-21 — Promise for `/codeo:triage`, not filed: `docs/gate.md:167`'s exit-4 row does not name a failed gate whose queue label could not be removed (`next` and `watch --once`); the final review found it, and Q2 option A leaves the lagging summaries out on purpose.
- 2026-12-21 — Rulings made by the controller: none. Deferred minors: none.

## Outcome

**Built (Part 1, one commit per task, each task reviewed spec + quality by a fresh `sonnet` reviewer):**
- Task 1 (`0c39d62`): `CONTRIBUTING.md:77` says this repository's Mac worker is `gate.macMode` `"required"`, that a Mac failure stops the merge and a Mac with no verdict stops the run with exit 4 and keeps the label, and that in CI only the gate's own Mac check blocks a merge.
- Task 2 (`c3dab2e`): `.devcontainer/README.md:719` (git 2.31 floor; clone and `codeo rm` proof checks use the container's own git credentials first, the host token only as a fallback and never when the clone's config could redirect git; the standalone `scripts/codeo-init.sh` is authenticated, `lib/codename.sh` is not) and `docs/container-templates.md:228` (credentials first).
- Task 3 (`27d1eb1`, fix `1564b8c`): `changelog.d/529.md`, no header line.
- Task 4 (no commit): see the build and proofs below.

**Documentation pages changed:** `CONTRIBUTING.md`, `.devcontainer/README.md`, `docs/container-templates.md`. No wiki module.

**Deviations from the plan, and why:**
- Task 2 edit 4: the plan said to word the `CODEO_NO_GH_AUTH` clause "as it is read at `scripts/codeo-init.sh:51`"; the page says instead that when it is set to anything but empty or `0` the script ignores every token source and uses the public URLs, as `codeo.1` does, so a documentation page carries no line number. The reviewer confirmed it against `scripts/codeo-init.sh:51`.
- Task 3: the plan's sub-bullet 2 said "`next` and `watch` then exit `4`"; the review showed that only `next` and `watch --once` do (continuous `watch` naps and goes on, `scripts/gate.sh` ~1195-1210), so the fragment says that, in a follow-up commit (`1564b8c`).
- Task 4 ran in scratch clones of the branch tip, not in this checkout, to keep the working tree clean; the commands are the plan's.

**Build and proofs:** the configured suite's `build` command (`true`) exits 0. Task 4: `bash tests/run.sh` on the branch tip ended `all cases passed` (exit 0, no `FAIL`); in a scratch clone on `release/v1.5.1`, `bash tools/release.sh prepare v1.5.1 --date 2026-12-21` exited 0, `sha256sum -c SHA256SUMS` was all `OK`, and `bash tests/run.sh` on that release commit ended `all cases passed` (exit 0). No known failure remains from #519. Per-task proofs: Task 1 greps `1/0` then `0/1/0`, Task 2 counts `0, 0, 2, 1` and `K` then `K+1` with `links`, `devcontainer` and `readme` tests passing, Task 3 `#529` count `0` then `1` and the assembled section reading `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes` with the bullets for #475, #476, #519, #529 in that order. The whole-branch review had no Critical or Important findings.

**Environment:** no shared environment is configured; nothing was leased or deployed.

## Log

- 2026-12-21 — implemented: Part 1 of docs/plans/2026-12-21-release-v1-5-1-531.md (Tasks 1-4) · cost: codeo 1.5.0 · 28m · sonnet-5-5 398k in + 10.3M cached / 44k out · time: model 27m44s · tools 0m09s · network 0m05s · engineer 0m00s · idle 0m00s · wall 27m58s · on linux-x86_64
