# Issue #746 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/746 |
| Branch | `fix/746-fix-ui-remaining-spinner-stops` |
| Owner | kbajpai |
| Base | `main` @ `ddedb9dd` |
| Updated | 2026-12-31 |

## Where this stands

Initialized on `fix/746-fix-ui-remaining-spinner-stops` off `main` @ `ddedb9dd`. Ready for `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-31 — started autonomously under engineer's `/goal` request to work through backlog issues in order.

## Outcome

| Field | Value |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/746 |
| Branch | `fix/746-fix-ui-remaining-spinner-stops` |
| Base | `main` @ `ddedb9dd` |
| Board | `Ready` → `In progress` |

Fix remaining spinner stop hangs (`inst_spin_stop`, `prog_spin_stop`, `pool_spin_stop`, `cap_spin_stop`), guard six `read -t <> <(:)` tick sites against busy-looping when reopening `<(:)` is refused, and widen the `lib/ui.sh:93` comment beyond Bash 5.2.

## Log

- 2026-12-31 — initialized: branch fix/746-fix-ui-remaining-spinner-stops off main at ddedb9dd · cost: unavailable · time: unavailable
