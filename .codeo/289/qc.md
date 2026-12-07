# Issue #289 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/289 |
| Branch | `fix/289-harden-codeo-update-refuse-any` |
| Updated | 2026-12-07 |

## Where this stands

Round 1 stopped at step 2: `origin/main` gained #292 (`ecbe9ce`) and #299 (`423f6ba`), and merging it into this branch conflicts in the `codeo` templates, their rendered copies and the manifest. The merge was aborted and the tree is unchanged. Sent back to `/codeo:implement` to merge `origin/main` and resolve.

## Questions

None.

## Notes

- `overlap.sh 289` printed one line not yet raised: `293	docs/updating.md`. #293 (`fix/293-fix-open-doctor-ruleset-documentation`, kbajpai, at `qc`, sent back to `/codeo:implement` in its round 1) changed `docs/updating.md`, which its footprint does not list. Not raised here because this round stops at the conflict; `/codeo:implement` step 2a and the next `qc` pass run `overlap.sh` again and raise it if it still prints.

## Outcome

### Round 1 — 2026-12-07

**Commands.**

```
$ bash scripts/sync-main.sh --abort-on-conflict
sync-main: conflict: .devcontainer/codeo
sync-main: conflict: .devcontainer/codeo.1
sync-main: conflict: templates/containers.manifest
sync-main: conflict: templates/containers/.devcontainer/codeo
sync-main: conflict: templates/containers/.devcontainer/codeo.1
(exit 2)
$ git log --oneline c075be9..origin/main
ecbe9ce fix: home builds from the local checkout only on the base branch, and the image check names a working rebuild (#292) (#313)
423f6ba fix: authorize records the login add sends, so a pool host needs no install (#299) (#311)
```

The merge was aborted by the script and the tree is as before. No build, suite, review or documentation check ran: a conflict ends the pass at step 2. Both merged issues were planned beside this one (plan Q6 for #292, implement Q1 for #299, proceed and coordinate), so this conflict is the expected one.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | With the `SHA256SUMS` fetch returning 404, `codeo update` proceeds with the note; returning 500 or timing out, it exits non-zero with "nothing changed" and installs nothing. | not yet checkable — pass stopped at step 2 | — |
| 2 | `codeo update` and `codeo update --check`, run from a directory holding a `.devcontainer/scripts/codeo-root.sh`, never execute that file. | not yet checkable — pass stopped at step 2 | — |
| 3 | A fetch that hangs ends within the timeout. | not yet checkable — pass stopped at step 2 | — |
| 4 | A signal during the last `mv` leaves every installed file unchanged and exits 130. | not yet checkable — pass stopped at step 2 | — |
| 5 | `--check` exits 100 when a completion file is missing or stale. | not yet checkable — pass stopped at step 2 | — |
| 6 | `docs/updating.md` and `changelog.d/262.md` no longer contain the two wording defects above. | not yet checkable — pass stopped at step 2 | — |
| 7 | The documented behaviour of `CODEO_RAW_URL` matches what the code does for a branch. | not yet checkable — pass stopped at step 2 | — |
| 8 | The suite passes. | not yet checkable — pass stopped at step 2 | — |

**Findings.**

- **F1 — blocking, `/codeo:implement`'s.** The branch does not merge with `origin/main`: conflicts in `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `templates/containers.manifest`, `.devcontainer/codeo` and `.devcontainer/codeo.1`. Merge `origin/main` (`/codeo:implement` step 2a), resolve the two templates against both changes' intent, then regenerate rather than hand-merge the generated files: `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, as the plan's Q6 answer says. Then run the suite.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-07 — round 1: stopped at step 2, merge conflict with origin/main (#292, #299) in the codeo templates, back to /codeo:implement · cost: codeo 1.1.0 · 1m · opus-5-5 322k in + 706k cached / 3k out
