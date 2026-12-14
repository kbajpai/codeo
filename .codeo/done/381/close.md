# Issue #381 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/381 |
| Branch | `fix/381-preserve-docker-desktop-cli-plugins` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

No pull request is open: the branch conflicts with `origin/main` after #366 (`35e07b3`) merged. Sent back to `/codeo:implement`; then `/codeo:qc`, then `/codeo:close` again.

## Questions

None.

## Notes

- 2026-12-14 — the lookup sees only the newest pull request for the branch; none exists yet.

## Outcome

### Round 1 — conflicts with main

2026-12-14

`git merge-tree --write-tree --name-only origin/main HEAD` exits 1 with a conflict in:
- `.devcontainer/codeo-serve.sh`
- `templates/containers.manifest`
- `templates/containers/.devcontainer/codeo-serve.sh`

Changes on `main` that touched each (all three the same commit):
- `35e07b3 feat: run shellcheck in CI and add a macOS portability job (#366) (#423)`

qc round at review: 3

## Log

- 2026-12-14 — conflict with main found before opening the pull request; sent back to /codeo:implement · cost: codeo 1.1.1 · 0m · sonnet-5-5 38k in + 1.4M cached / 3k out · time: model 0m19s · tools 0m09s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m28s · on linux-x86_64
