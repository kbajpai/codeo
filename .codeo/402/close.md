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
- 2026-12-16 — Copilot's review of #449 (reviews 6364434902 and 6372890341; inline comments quoted by link). The macOS items (`sed -i`, `wc -l`, `\r`) and the stale-dossier item were fixed in implement rounds 5-7 and are not repeated here. Four points stand and are promised as later work, each with no issue number yet:
  - Later work: `scripts/codeo-init.sh:162` and `.claude/hooks/session-start.sh:29` run `install.sh` with no mode flag, and `scripts/doctor.sh:306` prints a plain `curl … | bash -s -- --version …` remedy. Since a plain run now installs the CLI as well, these plugin-only callers can fail on a CLI prerequisite or a `~/codeo` git checkout (related to F5), and with no `claude` init reports success after the plugins were skipped. Pass `--plugin-only` at all three and assert it in their tests. Copilot rated it high; <https://github.com/kbajpai/codeo/pull/449#discussion_r4940433856>, <https://github.com/kbajpai/codeo/pull/449#discussion_r4947232516>, <https://github.com/kbajpai/codeo/pull/449#discussion_r4947729860>.
  - Later work: an adopted project's rendered launcher is installed at the same `~/.local/bin/codeo` (`docs/setting-up.md` ~L120), so a plain `install.sh` run replaces it with kbajpai/codeo's command and later `codeo issue` calls target the wrong repository. `install.sh` compares and replaces by content only (~L481-497). Preserve a project-specific launcher, or refuse to replace it and point to `--plugin-only`. <https://github.com/kbajpai/codeo/pull/449#discussion_r4947232651>, <https://github.com/kbajpai/codeo/pull/449#discussion_r4948005852>.
  - Later work: `tests/install.test.sh` `in_run` (~L314) forwards an inherited `CODEO_HOME` into `env -i`, so a contributor with it exported has the CLI cases overwrite their real helper scripts. Unset it in fixture setup; the cases that set it explicitly still work. <https://github.com/kbajpai/codeo/pull/449#discussion_r4940433898>.
  - Later work: the shell-setup hint (`install.sh` ~L439, the test at `tests/install.test.sh` ~L2237 and the transcript at `docs/installing.md` ~L62) names `docs/quickstart.md#3-install-the-codeo-command`, a path that does not exist for a `curl … | bash` user with no checkout. Print a full documentation URL and change the three together. <https://github.com/kbajpai/codeo/pull/449#discussion_r4940433960>.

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
