# Issue #681 — issue

| | |
|---|---|
| Issue | not filed yet |
| Branch | none (intake) |
| Updated | 2026-12-27 |

## Where this stands

Filed as approved by the engineer. The local gate failed PR #678 (#676) on the remote Linux worker for a
reason that is in the gate, not in the pull request. Workaround in use for #676: `gate.linuxMode` off.

## Questions

None.

## Notes

### Draft title

fix(gate): tests fail on the remote Linux worker (SIGINT ignored, no origin/main)

### Draft body

### Description

On a remote Linux worker, `tests/run.sh` fails in `gate`, `gnu-free-intake-lease`,
`home-sync-overlays`, `init-overlay`, `intake-lease` and `role-guard`, on `main` as well as on a pull
request. All pass in a normal checkout.

- `linux_remote_cmd` (`scripts/gate.sh`) starts `gate-linux.sh` as a background job of a
  non-interactive shell, so SIGINT stays ignored in every suite. The interrupt tests expect exit 130
  and get 0.
- `unpack_ref` (`scripts/gate-linux.sh`) makes a checkout with no `origin/<base>`, so
  `overlay.sh` cannot read the base branch's overlays.

Reproduced by running those files in an init + fetch + detached checkout with SIGINT ignored. Which
of the two conditions causes each file was not separated.

Also seen, not explained:

- `serve-multiproject.test.sh` failed on the worker ("could not update pool on volume") and passed here.
- The gate's table marked `containers` as failed although the log is `tests/run.sh` output, and
  showed `tests` as skipped.

### Motivation / Context

No pull request whose diff runs the `tests` suite can pass the gate through a remote Linux worker.

### Acceptance Criteria

- [ ] A suite run by `gate-linux.sh` receives SIGINT with its default disposition.
- [ ] `overlay.sh` reads base-branch overlays in the worker's checkout.
- [ ] The gate's table names the suite that failed.

### Reference

- Gate comment: https://github.com/kbajpai/codeo/pull/678#issuecomment-8105369610

## Outcome

_Pending — written at the hand-off._
