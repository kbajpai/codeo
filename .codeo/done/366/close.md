# Issue #366 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/366 |
| Branch | `feat/366-run-shellcheck-ci-add-macos` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Round 2: pull request #423 is open and waiting on review, opened on qc round 4 (clear). Merging is the engineer's; run `/codeo:close` again afterwards.

## Questions

None.

## Notes

- `archive.sh 366` ran once before the conflict check and was undone with `--undo` before anything was committed; the dossier never left `.codeo/366/`.

- Later work, no issue yet: `tests/serve-portable.test.sh` fails on the `macos` job of pull request #423 (CI run 49212892595, head 2fbf4e6). Case `t_the_service_tests_pass_without_hostname_and_pgrep` (`serve.test.sh` without `hostname` and `pgrep`) exits 1 with `sed: 1: "/var/folders/jn/h2s6tv7 ...": invalid command code f`: a `sed` command takes a path under macOS's `$TMPDIR` into a `/`-delimited expression. The failing line and whether the test or a shipped script is at fault are not yet traced. `/codeo:issue` is refused in this checkout (role `issue:366`); file it with `/codeo:issue` in the home checkout, or, if #423 drops the suite from `tests/mac-check.sh` (plan Q7), as the issue that puts it back.
- Later work, no issue yet: `tests/cmd-mode.test.sh` fails on the same `macos` run, 8 cases (`home_creates_builds_clones_and_starts`, `home_says_the_remote_when_there_is_no_local_checkout`, `an_explicit_repo_url_skips_the_local_checkout`, `issue_builds_locally_only_on_the_checkouts_branch`, `remote_build_exports_then_builds_from_the_export`, `identity_is_passed_to_the_start_script_only`, `issue_uses_the_numbered_name_and_the_branch`, `issue_rebuild_and_rerun_follow_home`), each showing only the stubbed container engine's `info` call before stopping. It is the case `qc.md` round 4 N1 anticipated (`sha256sum` with no `shasum -a 256` fallback at lines 127, 172, 186), but the cause is not yet confirmed from the log. File it with `/codeo:issue` in the home checkout.

- Decision, 2026-12-14: the engineer chose to leave pull request #423 as it is, with the `macos` job red on `serve-portable` and `cmd-mode`, and to deal with both suites in a separate issue (the two "Later work" lines above). Nothing is sent back to `/codeo:implement`. Acceptance criterion 3 (`macos` "passes on `main`") is therefore not met by this pull request; the `macos` job is not a required check, so it does not block the merge.

## Outcome

### Round 1 — conflicts with main

2026-12-14

`git merge-tree --write-tree --name-only origin/main HEAD` exited 1 with three conflicts, all from one change on `main`:

- `.devcontainer/codeo-track.sh` — b830b4c fix: close the remaining gaps in the tracker's cause-line credential redaction (#387) (#419)
- `templates/containers/.devcontainer/codeo-track.sh` — b830b4c (same commit)
- `templates/containers.manifest` — b830b4c (same commit; the codeo-track.sh stamp)

This branch's own edits to these files are the shellcheck fixes to `codeo-track.sh` (the `rm` read fields, the dead `e1` and `eff_status` assignments) and the stamp bump 10 → 14. After merging, re-render with `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`, then re-run `bash tools/shellcheck.sh` and `bash scripts/containers.sh --check`. QC's non-blocking findings F2-F5 are still open and may be taken in the same round.

qc round at review: 1

### Round 2 — pull request opened

2026-12-14

#423 https://github.com/kbajpai/codeo/pull/423

Went out on `qc.md` round 4, ``**Verdict: clear — forward to `/codeo:close`.**`` (graded base a970720). The clear round is newer than round 1's `qc round at review: 1`. The branch merges cleanly into `origin/main` (`git merge-tree` exit 0), `overlap.sh 366` printed nothing, and the dossier was archived to `.codeo/done/366/` and pushed before the pull request opened. No override. The lookup sees only the newest pull request for the branch; none was recorded earlier.

## Log

- 2026-12-14 — conflict with main found at step 3; sent back to /codeo:implement; board: not moved · cost: codeo 1.1.1 · 1m · sonnet-5-5 184k in + 624k cached / 4k out · time: model 0m31s · tools 0m24s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m55s · on linux-x86_64
- 2026-12-14 — round 2: archived the dossier and opened pull request #423 on qc round 4 (clear); board: In review on #366 · cost: codeo 1.1.1 · 1m · sonnet-5-5 40k in + 1.4M cached / 4k out · time: model 0m29s · tools 0m21s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m50s · on linux-x86_64
