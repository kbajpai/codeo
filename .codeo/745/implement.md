# Issue #745 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/745 |
| Branch | `feat/745-feat-update-update-pool-workers` |
| Owner | kbajpai |
| Updated | 2026-12-31 |

## Where this stands

All four plan tasks and one final fix pass are committed. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-31 — deferred minor review findings: the failure reason reads `codeo update exited <n>` when a worker's `codeo --version` itself fails; a BusyBox `timeout` has no `--foreground`, so every worker call would fail on such a controller; no tests for temporary-directory removal, `--host local` on an unconfigured host, `--host <worker>` without ssh, or `--check -q` with workers.
- 2026-12-31 — nothing was tried against a real worker or macOS bash 3.2; the tests stub `ssh`.

## Outcome

Built, as `docs/plans/2026-12-30-update-pool-workers-745.md` describes (commits `bb669217`..`3344d5a0`):
- A plain update on a pool controller updates each worker and prints one line per worker and a summary.
- `--host <name>`, with its refusals; `--check` covers the workers, and a failure (1) beats would-change (100).

Documentation: `codeo.1`, `codeo help update`, `docs/updating.md`, `docs/quickstart.md`, `.devcontainer/README.md`, `changelog.d/745.md`.

Build: each suite's build command (`containers`, `shellcheck`, `tests`, `mac`) is `true`, so there is nothing to compile. The implementer agents report `bash tests/run.sh`, `tools/shellcheck.sh` and `scripts/containers.sh --check` exiting 0; grading is `/codeo:qc`'s. No shared environment, so no deployment.

Deviations from the plan:
- Three files outside the footprint (`overlap.sh --outside 745`): `tests/env-allow.tsv` and `tests/codeo-help.test.sh` (guard tests require `CODEO_UPDATE_REMOTE` to be listed), and `docs/quickstart.md` (it described the old behaviour). `qc-verdict` fails a pull request whose footprint omits a changed path, and only a plan round can add them.
- `--host <worker>` is refused from a project that publishes no releases.
- Every remote command sets `CODEO_NO_MAN_PAGE=1`, so `--check` writes no man page on a worker.
- The remote-run test uses a wrapper script instead of changing the shared test fixture.
- The pool drift hint now reads the worker's version through the same login shell and `PATH` as the update.

## Log

- 2026-12-31 — built the four plan tasks and the review fixes · cost: codeo 1.14.1 · 76m · sonnet-5-6 1.4M in + 21.1M cached / 147k out · time: model 66m46s · tools 0m06s · network 0m00s · engineer 9m18s · idle 0m00s · wall 76m10s · on linux-x86_64
