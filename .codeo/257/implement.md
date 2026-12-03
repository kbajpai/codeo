# Issue #257 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/257 |
| Branch | `docs/257-correct-wording-leftovers-239-243` |
| Updated | 2026-12-03 |

## Where this stands

Round 1 done: all five plan tasks built and committed, the build command passes. Nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

- `sync-main.sh` found the branch already containing `origin/main`; `overlap.sh 257` printed nothing.
- Tasks 1-5 are small same-shape wording edits, so they went to one implementer (a sonnet subagent) and were reviewed as one diff, not one dispatch each.

## Outcome

**Built** (commits `62c2b7a`, `05fcc89`, `142a6a4`, `e316f71`, `bcecaff`, on top of the committed plan at `c8eb950`):
- Task 1: `docs/troubleshooting.md`, `docs/container-templates.md` and `.devcontainer/README.md` say `/codeo:doctor` reports checks (not lines) and that `/codeo:meta` marks the engine, LAN IP, Wi-Fi name and host OS version through its ⚠️ column.
- Task 2: `.devcontainer/README.md` says the shipped template's Dockerfile has no language runtime and that this repository's own image adds `python3`; `CONTRIBUTING.md`'s plain-bash rule names what it covers and puts `examples/` outside it.
- Task 3: the `scripts/intake.sh` comment and `docs/dossier.md` say which commits add every file in the directory and which add only the caller's run files.
- Task 4: the `scripts/inflight.sh` comments (header and the `pr-open` branch) and `docs/handoff.md` say the `/codeo:close` wait ends when `close` writes the pull request record.
- Task 5: `changelog.d/257.md`.

**Documentation pages changed:** `docs/troubleshooting.md`, `docs/container-templates.md`, `.devcontainer/README.md`, `CONTRIBUTING.md`, `docs/dossier.md`, `docs/handoff.md`. No unplanned page.

**Build:** the `shell` suite's `build` is `true`; it exited 0. `bash -n` passes on both edited scripts, and the diff of `scripts/` against the plan's base has 0 changed lines that are not comments. The implementer also ran `bash tests/run.sh`, which ended `all cases passed`; the full suite is `/codeo:qc`'s to run.

**Deviations from the plan:**
- In `scripts/inflight.sh` the plan's re-wrap put `the archive is not on the base branch yet` on one line, which made `tests/inflight.test.sh`'s `waits_comments_say_what_they_do` count it twice. The comment is wrapped so the phrase splits across two lines as before; the wording is unchanged and no test changed.
- There is no local `main` branch, so the comment-only check was run against `origin/main`.

**Deployed revision:** none; there is no shared environment.

## Log

- 2026-12-03 — implemented: plan tasks 1-5, build ok · cost: codeo 1.0.14 · 13m · sonnet-5-5 83k in + 2.1M cached / 12k out
