---
name: release
description: Phase-driven, repo-local release skill for kbajpai/codeo — detects the current release phase from Git/GitHub state, drives Phase 1 (inspect changelog.d/, refresh pins, prepare release/vX.Y.Z PR with Refs #<N>) and Phase 3 (verify tag/Release, clean up release worktree, print host update hand-off, post AC proofs, close release issue and move board card to Done). Never merges the release PR and never runs tools/release.sh publish.
argument-hint: "[vX.Y.Z] [#<release-issue-number>]"
---

# Cutting a `kbajpai/codeo` release

This is a **repo-local** release skill for `kbajpai/codeo` (`tools/release.sh`, `tools/pins.sh`, `.claude-plugin/plugin.json`, `templates/containers.manifest`, and `SHA256SUMS` are specific to this repository). It is idempotent and fact-based: re-running it after any step reads Git and GitHub state and resumes at the right phase.

## Non-negotiable invariants

- **Never merge the release PR.** Merging (or queueing it for `codeo gate` with `codeo gate queue <PR#>` / `ready-to-merge`) is always the engineer's action.
- **Never run `tools/release.sh publish`.** Tagging, pushing `vX.Y.Z`, and creating the immutable GitHub Release are always executed by the engineer on the host.
- **Never use `Closes #<N>` in the release PR body.** Always use `Refs #<N>` so merging the release PR does not close the release issue before publishing and post-publish verification complete.
- **Never edit `CHANGELOG.md` by hand.** `tools/release.sh prepare vX.Y.Z` assembles it from `changelog.d/*.md`.

## Phase detection (step 0 — always run first)

Read facts from Git and GitHub (never from memory):

1. `git fetch origin --tags`
2. Current released version: `jq -r .version .claude-plugin/plugin.json` on `origin/main`.
3. Pending fragments: `ls changelog.d/*.md 2>/dev/null || true`.
4. Target version `vX.Y.Z` (from `$ARGUMENTS`, an open `release/v*` branch/PR, or recommended from `changelog.d/*.md` in Phase 1).
5. Remote tag check: `git ls-remote --tags origin "refs/tags/$TAG"`.
6. Release PR state: `gh api -X GET repos/kbajpai/codeo/pulls -f "head=kbajpai:release/$TAG" -f state=all -q '.[0] | {number,html_url,state,merged_at,merge_commit_sha}'`.
7. GitHub Release check: `gh release view "$TAG" --json tagName,url,assets 2>/dev/null || true`.
8. Linked release worktrees: `git worktree list --porcelain`.

Route strictly from those facts:

| Tag on `origin` | Release PR state | GitHub Release | Phase |
|---|---|---|---|
| absent | none | absent | **Phase 1 — Prepare** |
| absent | `open` | absent | **Phase 2a — Wait for PR merge** |
| absent | `closed` (`merged_at` set) | absent | **Phase 2b — Hand off `tools/release.sh publish` to engineer** |
| present | merged | present | **Phase 3 — Verify, host-update hand-off, and close** |
| present | merged | absent | Stop loudly and report the repair command (`gh release create $TAG --verify-tag ...`); never move the tag. |

## Phase 1 — Prepare

1. **Inspect `changelog.d/` and confirm version:**
   - Read every `changelog.d/*.md` fragment (including optional `Config schema:`, `Shared state:`, and `Safe to bump mid-workflow:` headers).
   - Recommend patch (`vX.Y.(Z+1)` for bug/doc/polish fixes), minor (`vX.(Y+1).0` for new features/commands), or major (`v(X+1).0.0` for breaking schema/workflow changes). If `$ARGUMENTS` did not already name `vX.Y.Z`, ask the engineer to confirm the target version before mutating anything.
   - Verify `git ls-remote --tags origin "refs/tags/$TAG"` is empty and no local tag `$TAG` exists.
2. **Check and refresh image pins:**
   - Create the release worktree off `origin/main`:
     ```bash
     git worktree add -b "release/$TAG" "../codeo-release-$TAG" origin/main
     ```
   - Inside that worktree, run `bash tools/pins.sh refresh` and `bash tools/pins.sh check`.
   - If `pins.sh refresh` reports `CHANGED under the same version` or a changed apt key fingerprint (`--accept-key`), **stop and ask the engineer** before proceeding.
   - If the three Dockerfiles changed, commit them separately (`chore: refresh the image pins`) so the tree is clean before `prepare`.
3. **Run `tools/release.sh prepare` and verify:**
   - Run `bash tools/release.sh prepare "$TAG"` in the release worktree.
   - Verify checksums: `sha256sum -c SHA256SUMS` (or `shasum -a 256 -c SHA256SUMS`).
   - Review `git status` and `git diff --stat`, stage everything (`git add -A`), commit with `release $TAG`, and push `git push -u origin "release/$TAG"`.
4. **Open the release PR with `Refs #<N>` (never `Closes #<N>`):**
   - Open the PR targeting `main` referencing the release issue (if one is tracked) with `Refs #<N>` — **never** `Closes #<N>`.
   - Print the PR URL and the single exact next action for the engineer:
     - Queue it for local `codeo gate`: `codeo gate queue <PR#>` (or apply `ready-to-merge` / merge the PR on GitHub).
   - Stop.

## Phase 2 — Publish (Engineer-Triggered Gate)

- **Phase 2a (PR still open):** Report the PR URL and its current `codeo gate` status (`scripts/github.sh pr gate-status <PR#>`). Remind the engineer to run `codeo gate queue <PR#>` (or merge the PR) and re-run this skill once merged. Stop.
- **Phase 2b (PR merged, tag absent):** Print the single exact host command for the engineer to run — **never execute `publish` yourself**:
  ```bash
  bash tools/release.sh publish vX.Y.Z
  ```
  Note that `tools/release.sh publish vX.Y.Z` automatically runs the full clean-clone dry-run verification, prints the release summary (commit SHA, tag, covered files and checksums), prompts once (`[y/N]`) before tagging/pushing/creating the GitHub Release, verifies `git ls-remote --tags` + `gh release view` + downloaded `SHA256SUMS` + raw files, and removes any clean linked `release/vX.Y.Z` worktree. Tell the engineer to re-run this skill after `publish` succeeds. Stop.

## Phase 3 — Verify, host-update hand-off, and close

1. **Verify published artifacts:**
   - Confirm `git ls-remote --tags origin "refs/tags/$TAG"` points to the merged release commit.
   - Confirm `gh release view "$TAG" --json tagName,url,assets` shows the release and its `SHA256SUMS` asset.
2. **Clean up any leftover release worktree:**
   - If `git worktree list --porcelain` still lists a clean linked worktree on `refs/heads/release/$TAG`, remove it with `git worktree remove <path>` (never remove a dirty worktree).
3. **Host update hand-off:**
   - Print the host update steps for the engineer (`codeo update` and updating the installed plugin / rebuilding dev containers if Dockerfiles changed).
4. **Close the release issue & update the board (when a release issue `#<N>` is tracked):**
   - Post structured per-acceptance-criterion proof on `#<N>` (`gh api -X POST repos/kbajpai/codeo/issues/<N>/comments ...`).
   - Close `#<N>` (`gh api -X PATCH repos/kbajpai/codeo/issues/<N> -f state=closed`).
   - Move `#<N>` to **Done** on Project Board #3 (`bash scripts/board.sh set <N> Done`).

## Future generalization note

This three-phase state machine (Prepare → Engineer Publish Gate → Verify & Close) is intentionally structured so a future shipped `/codeo:release` plugin skill can delegate repo-specific steps to `.codeo/config.json` `release.*` hooks once battle-tested on `kbajpai/codeo` releases.
