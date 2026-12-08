# Issue #291 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/291 |
| Branch | `fix/291-fix-open-findings-host-launch` |
| Updated | 2026-12-08 |

## Where this stands

Round 1: stopped at step 2. The merge of `origin/main` conflicts in six files, because #309 (#321) and #314 (#320) merged to `main` after this branch was cut, as `implement.md` Q1 and Q2 foresaw. The merge was aborted and the tree is as it was. Back to `/codeo:implement` to merge `main` and regenerate the man page embed and the manifest.

## Questions

## Notes

- Role check `bash .devcontainer/scripts/role.sh --check qc` exited 0; `lock.sh verify` printed `lock: verified #291 as kbajpai`. No environment and no invariants file are configured.

## Outcome

### Round 1 — 2026-12-08

`bash sync-main.sh --abort-on-conflict` exited 2:

```
sync-main: conflict: .devcontainer/codeo
sync-main: conflict: .devcontainer/codeo.1
sync-main: conflict: docs/setting-up.md
sync-main: conflict: templates/containers.manifest
sync-main: conflict: templates/containers/.devcontainer/codeo
sync-main: conflict: templates/containers/.devcontainer/codeo.1
```

`origin/main` gained, since this branch's base `0cded90`:

```
39013f4 docs: tighten the wording notes left over from the #298 doc corrections (#309) (#321)
16e5836 fix: remove the empty .PP in the codeo man page's ENVIRONMENT section and check for it without a renderer (#314) (#320)
6207949 fix: apply the checked-in rulesets so doctor's ruleset-review, ruleset-bypass and ruleset-branches pass (#319)
```

The pass stopped here: no build, suite, criterion or review was run, and no `Graded base:` line is recorded.

| # | Acceptance criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A pool host whose Docker never answers is abandoned within a stated timeout, and the start continues with the next host. | not yet checkable — pass stopped at step 2 | — |
| 2 | A test refuses a caller without the key. | not yet checkable — pass stopped at step 2 | — |
| 3 | `drop_line` on a symlinked `authorized_keys` leaves the symlink in place. | not yet checkable — pass stopped at step 2 | — |
| 4 | Two same-codename installs with different `CODEO_HOME` keep separate keys. | not yet checkable — pass stopped at step 2 | — |
| 5 | `codeo rm N` for a container held here and for one on a pool host reaches the right holder, including a legacy-named one. | not yet checkable — pass stopped at step 2 | — |
| 6 | The doc corrections listed are made and `bash tests/run.sh` passes on a host without `hostname` and `pgrep`. | not yet checkable — pass stopped at step 2 | — |

**Findings**

- F1 — blocking, `/codeo:implement`'s: the branch conflicts with `origin/main` in the six files above. #309 rewords `docs/setting-up.md` and the man page; #314 removes the empty `.PP` in `codeo.1` and adds a check for it. Resolve each file against both changes' intent, then re-run `bash tools/man-embed.sh` and `bash scripts/containers.sh --stamp --force` (`--check` and `man-embed.sh --check` must pass), so the embedded man page in `codeo` and the manifest hashes are regenerated rather than hand-merged. The coordination was agreed in `implement.md` Q1-Q2.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-08 — round 1 stopped at step 2: merge with origin/main conflicts in six files (#309, #314), back to /codeo:implement · cost: codeo 1.1.0 · 0m · opus-5-5 272k in + 890k cached / 3k out
