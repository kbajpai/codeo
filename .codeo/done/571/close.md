# Issue #571 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/571 |
| Branch | `fix/571-timing-sensitive-codeo-go-tests` |
| Updated | 2026-12-23 |

## Where this stands

Pull request #581 is open and waits for review and merge.

## Questions

None.

## Notes

- The pull request lookup sees only the newest pull request for the branch; none existed before #581.
- The `ci` and `qc-verdict` workflows are disabled on GitHub (`gh workflow list --all`: `disabled_manually`), so no check runs on #581. macOS has not been run; `codeo gate` runs `tests/mac-check.sh` on the Mac (`gate.macMode` `required`). `qc.md`, which says CI's macOS job runs the test file, is wrong on that.

## Outcome

### Round 1 — pull request opened

2026-12-23
#581 https://github.com/kbajpai/codeo/pull/581

Opened on `qc.md` round 2: clear — forward to `/codeo:close`. No override.

## Log

- 2026-12-23 — opened PR #581, board: In review on #571 · cost: codeo 1.7.0 · 1m · sonnet-5-6 40k in + 1M cached / 4k out · time: model 0m21s · tools 0m00s · network 0m15s · engineer 0m00s · idle 0m00s · wall 0m36s · on linux-x86_64
