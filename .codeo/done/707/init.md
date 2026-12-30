# Issue #707 — init

| | |
|---|---|
| Issue | [#707](https://github.com/kbajpai/codeo/issues/707) |
| Branch | `feat/707-feat-pool-gate-surface-codeo` |
| Owner | `kbajpai` |
| Base | `main` at `c8f546894dbaf1b5c009701328bd6df29ea8363f` |
| Updated | 2026-12-29 |

## Where this stands

Branch `feat/707-feat-pool-gate-surface-codeo` cut off `main` at `c8f546894dbaf1b5c009701328bd6df29ea8363f` and pushed; workflow lock taken. Handing off to `/codeo:plan`.

## Questions

None.

## Outcome

Close three remaining gaps in pool worker scheduling, controller spillover reporting, and `codeo gate` execution-host visibility when operating from a lower-powered controller host: (1) surface `home-launch.sh` / `codeo-pool.sh` controller-spillover notices on stderr during non-`--verbose` `codeo go` runs when spilling over to `local` (silent when a primary worker is chosen); (2) add a persisted round-robin tie-breaking cursor to `codeo-pool.sh pick` (both single-host and `--all`) while preserving under-threshold, priority, and load-score precedence plus `--host` bypass; (3) record and display active Linux/macOS execution hosts (and `linuxMode=optional` controller fallback reason) across `gate.run`, `codeo gate status`, live `codeo gate` progress lines alongside `[done/total]`, and the PR proof comment, while preserving `linuxMode=required` fail-closed (exit 4) behavior.

**Acceptance criteria (verbatim from #707):**

- [ ] Running `codeo go <N>` (without `--verbose`) when all primary workers are unavailable or over threshold starts on `local` and prints the spillover reason on stderr; when a primary worker is chosen, no spillover notice is printed.
- [ ] Consecutive `codeo-pool.sh pick` and `codeo-pool.sh pick --linux-worker --all` calls across equally loaded, same-priority workers rotate the first-selected worker rather than always returning the first entry in `pool.conf`, while still picking the least-loaded worker whenever load scores differ.
- [ ] While `codeo gate` is running tests, `codeo gate status` from the controller displays which host is running Linux suites (worker name, or `local` with fallback reason) and which host is running macOS suites (when active), updating if failover moves to another worker or falls back to `local`.
- [ ] Live `codeo gate` progress lines continue showing `on <host>` alongside `[done/total]` Linux test counts (matching existing macOS `on <mhost>` behavior).
- [ ] The `codeo gate` PR proof comment names the host(s) that executed the Linux and macOS suites (noting controller fallback when `linuxMode=optional` fell back to `local`).
- [ ] `gate.linuxMode=required` continues to fail closed (exit 4) when no Linux worker is available, and `gate.linuxMode=optional` continues to fall back locally with reporting.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

**Out of scope:** Changing `gate.linuxMode` default semantics or allowing `required` mode to fall back to the controller; changing the composite load scoring formula or adding new `pool.conf` schema keys; remote Linux worker checkout isolation (`#704`) or switching this repository's `.codeo/config.json` suites to `runner: "container"` (`#701`).

**Unresolved questions:** None.

**Board:** `Ready` → `In progress` on `#3 Codeo`.

## Log

- 2026-12-29 — initialized: branch feat/707-feat-pool-gate-surface-codeo off main at c8f546894dbaf1b5c009701328bd6df29ea8363f · cost: unavailable · time: unavailable
