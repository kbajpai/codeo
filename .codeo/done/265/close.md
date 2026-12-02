# Issue #265 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/265 |
| Branch | `feat/265-add-release-script-that-bumps` |
| Updated | 2026-12-02 |

## Where this stands

Pull request #274 is open and waiting for review; merging it is the engineer's. Run `/codeo:close` again once it merges.

## Questions

None.

## Notes

Later work, for `/codeo:triage`: `changelog.d/256.md` and `259.md` say `Config schema: none` (other issues' fragments, already on `main`), which `tools/changelog.sh` takes verbatim; the first release's changelog section then opens `Config schema: none`, and the release after cannot read it back unless a fragment names a schema. Out of scope for this change; file it with `/codeo:issue`. The non-blocking QC findings F25-F28 (the numeric-ordering stub in `tests/install.test.sh`, the checklist's missing `changelog.sh` refusals, a brittle assertion and a stale comment) are recorded in `qc.md` round 5.

## Outcome

### Round 1 — pull request opened

2026-12-02

#274 https://github.com/kbajpai/codeo/pull/274

Went out on `qc.md` round 5: **clear**, quoted in plain text as "Verdict: clear — forward to `/codeo:close`." No override.

## Log

- 2026-12-02 — archived the dossier, opened #274, moved the card to In review (`board.sh`: #265 In progress → In review) · cost: codeo 1.0.14 · 1m · sonnet-5-5 173k in + 806k cached / 3k out
