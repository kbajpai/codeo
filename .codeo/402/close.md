# Issue #402 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/402 |
| Branch | `feat/402-install-codeo-host-command-man` |
| Updated | 2026-12-16 |

## Where this stands

Pull request #449 conflicts with `main` in `tests/script-help.test.sh`. Sent back to `/codeo:implement`; then `/codeo:qc`, then `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-16 — `overlap.sh 402` printed nothing; the merge with `origin/main` is clean.
- 2026-12-16 — Copilot's review of #449 (reviews 6364434902 and 6372890341). Its callers finding (`install.sh` run without `--plugin-only` by `scripts/codeo-init.sh`, `.claude/hooks/session-start.sh` and `scripts/doctor.sh`'s remedy), the inherited `CODEO_HOME` in `tests/install.test.sh` and the relative documentation path in the shell-setup hint were fixed in implement round 8 (`8e7800b`); the macOS and stale-dossier points were fixed in rounds 5-7. Its launcher finding is answered by documentation (`docs/installing.md`, `docs/updating.md`: an adopted project installs and updates plugins with `--plugin-only`), not by a guard.
- Later work: guard against `install.sh` replacing another project's rendered `codeo` command at `~/.local/bin/codeo` (a plain or `--cli-only` run replaces it today, as `docs/setting-up.md` ~L120 describes): detect a launcher that is not a release `codeo` and refuse or note, with a way to override, and tests. It needs its own design and plan. Copilot r4947232651, r4948005852: <https://github.com/kbajpai/codeo/pull/449#discussion_r4947232651>.

## Outcome

### Round 1 — pull request opened

2026-12-16

#449 https://github.com/kbajpai/codeo/pull/449

Went out on `qc.md` round 4: **Verdict: clear** (quoted: "Verdict: clear — forward to /codeo:close."). No override. Board: In review on #402.

### Round 2 — conflicts with main

2026-12-16

(send-back after pull request #449)

`git merge-tree --write-tree --name-only origin/main HEAD` exit 1: one conflicting file.

- `tests/script-help.test.sh` — changed on `main` by `1dd8383 feat: improve /codeo:meta with pool role, live context, a cheaper skill and polish fixes (#416) (#448)`. This branch changed the same file (the `install.sh` help-text checks). `main` also gained `1d0e5df` (#447) and `7cfb068` (#445); neither conflicts.

qc round at review: 4

## Log

- 2026-12-16 — archived the dossier, opened #449, board: In review on #402 · cost: codeo 1.1.1 · 1m · sonnet-5-5 38k in + 944k cached / 4k out · time: model 0m25s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m39s · on macos-arm64
- 2026-12-16 — #449 conflicts with main in tests/script-help.test.sh; sent back to /codeo:implement, board: In progress on #402 · cost: codeo 1.1.1 · 26m · sonnet-5-5 48k in + 3.4M cached / 11k out · time: model 1m15s · tools 1m07s · network 0m00s · engineer 23m22s · idle 0m00s · wall 25m44s · on macos-arm64
