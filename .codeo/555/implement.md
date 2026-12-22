# Issue #555 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/555 |
| Branch | `fix/555-only-require-unlocked-macos-login` |
| Updated | 2026-12-22 |

## Where this stands

All five tasks of `docs/plans/2026-12-22-keychain-only-when-needed-555.md` are done and the build passes. Nothing is open. Next is `/codeo:qc`.

## Questions

None.

## Notes

- The plan's File Structure did not name `templates/containers.manifest`; `scripts/containers.sh --stamp` rewrote its two lines (version and sha) for `codeo` and `codeo.1`. #556's footprint names that file too (Q8 of `plan.md`).
- The review rounds were run by subagents on the configured subagent model; no task was escalated.

## Outcome

**Built**, six commits on top of the plan commit `36e1112`:

| Task | Commit | What |
|---|---|---|
| 1 | `310634c` | `cmd_done` no longer calls the keychain check (container and clone mode); two new cases, two `go` cases re-pointed. |
| 2 | `947275c` | `keychain_check` replaced by `keychain_locked`, `keychain_refuse`, `docker_reaches_keychain`, `go_starts_here`, `go_keychain_gate`; `cmd_go` resolves the kind once, picks the home, then gates before `home_sync_entry`. Test matrix and fixture changes (`DOCKER_CONFIG` passed through `cm_run`, a `ping` stub). |
| 3 | `6d7f7e2` | `go` and `done` help text, `codeo.1`, `tools/man-embed.sh`, re-stamp (`codeo` 174, `codeo.1` 80), re-render. |
| 4 | `94e25df`, `20a3ef7`, `9083ce4` | `.devcontainer/README.md` (section, flowchart, keychain section), `docs/setting-up.md`, `docs/troubleshooting.md` (one entry; the page's entry count is now 49), `changelog.d/555.md`. Two fix rounds: the README's order claim ("before any `git`, `gh`, `docker` … call") was wrong because `home_pick` and the ping run first; the `review-docs` entry count. |
| 5 | none | Proof only (below). |

**Documentation pages changed:** `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, the `go` and `done` help text, `codeo.1`, `changelog.d/555.md`.

**Build result.** The one configured suite (`shell`) has `build` = `true`, which exits 0. The full suite and the other checks belong to `/codeo:qc`; as a proof of done, before the hand-off: `bash tests/run.sh` exit 0, `bash tools/shellcheck.sh` 0, `bash tests/mac-check.sh` 0, `bash scripts/containers.sh --check` 0, `bash tools/man-embed.sh --check` 0.

**Deviations from the plan:** none in behaviour. The fix round for `docs/troubleshooting.md`'s entry count and the manifest change above were not named by the plan.

**Deferred minors** (none blocks the merge, per the final whole-branch review):
- The README keychain section names `CODEO_HOME_CLONE` for the `claude on this host` case; a home checkout as the current directory is clone mode too.
- No page states that `CODEO_HOME_CLONE` with `--sandbox` names `claude`, or the non-object and non-string `credsStore` cases.
- A locked keychain with `jq` missing stops with `codeo: go: home: jq is not installed`, which no page mentions.
- The flowchart omits the `ping` exit 1 (request refused) case; `go` then fails by itself at `container`.
- A `die` at the gate leaves the `[1/7] home` progress line neither done nor failed.
- The first commit's trailer reads `Claude Fable 5.2`, the later ones `Claude Sonnet 5.5`.

Nothing was verified on a real Mac; the README says so.

## Log

- 2026-12-22 — implemented: 5 tasks, 6 commits, build ok · cost: codeo 1.6.0 · 26m · sonnet-5-5 548k in + 15.4M cached / 67k out · time: model 18m15s · tools 7m48s · network 0m04s · engineer 0m00s · idle 0m00s · wall 26m07s · on macos-arm64
