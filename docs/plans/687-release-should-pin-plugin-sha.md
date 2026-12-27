# Issue #687 — Release should pin `plugin.sha` itself after publishing

## Problem

`tools/release.sh prepare` removes `plugin.sha` from `.codeo/config.json` because a release commit cannot contain its own SHA-1. Restoring it via `tools/release.sh pin-sha <tag>` is currently a separate manual step that `scripts/release.sh` never runs — and because `scripts/release.sh` captures `tools/release.sh publish`'s stdout into a log file that is only printed on failure, the manual reminder is invisible during a normal release. As a result, `main` was left with `plugin.ref` set and `plugin.sha` missing after both `v1.12.0` (#674) and `v1.12.1` (#686), causing `plugins.sh` to refuse installation and `/codeo:doctor` to fail `plugin-allow`.

## Design

### 1. Centralized `post_gate_status` helper in `scripts/release.sh`

Extract all `codeo/gate` commit-status writes in `scripts/release.sh` (`recheck_release_refs`, `refuse_approved_merge`, `merge_release_pr`, release PR merge, and pin PR merge) into a single helper:

```bash
post_gate_status <owner/repo> <sha> <state> <description>
```

The helper truncates `<description>` to GitHub's 140-character limit and posts `context="codeo/gate"` via `gh api -X POST "repos/$full_repo/statuses/$sha"`, providing a single seam for future GitHub App token wiring (#689).

### 2. Automatic post-publish `plugin.sha` pin PR under the single release approval

```mermaid
flowchart TD
  A["Step 6: Single approval (Release Summary notes follow-up pin PR)"] --> B["Merge release PR & verify tree"]
  B --> C["Step 7: tools/release.sh publish (tag + GitHub Release)"]
  C --> D["Step 8: pin-sha — resolve origin tag SHA & verify == merged_sha"]
  D --> E{"Open chore/pin-sha-vX.Y.Z PR?"}
  E -- "Yes" --> F["Fetch & verify diff (.codeo/config.json only, sha == tag_sha)"]
  E -- "No" --> G{"origin/chore/pin-sha-vX.Y.Z exists?"}
  G -- "Yes" --> H["Verify pushed branch & open PR"]
  G -- "No" --> I["Detached worktree -> tools/release.sh pin-sha -> commit -> push -> open PR"]
  F --> J["codeo gate run <pin_pr> --no-merge"]
  H --> J
  I --> J
  J --> K["recheck_release_refs -> recheck_bypass -> recheck_release_refs"]
  K --> L["local mode: post_gate_status success"]
  L --> M["Squash-merge pin PR (with status-lag retry)"]
  M --> N["Fetch origin/base & verify plugin.sha == tag_sha"]
  N --> O["Delete origin/chore/pin-sha-vX.Y.Z"]
  O --> P["Step 9: Cleanup release branch/worktree & ff-only home checkout"]
```

Key properties:
- **Single interactive approval:** The Release Summary shown before the single `[y/N]` prompt explicitly notes that a follow-up `chore/pin-sha-<tag>` PR will pin `plugin.sha` after publishing. After the engineer confirms once, `scripts/release.sh` merges the release PR, publishes `<tag>`, and opens, gates, and merges the pin PR with no second prompt.
- **No rules or gate bypassed:** The pin PR goes through `codeo gate run <pin_pr> --no-merge`, `recheck_release_refs`, `recheck_bypass` (honoring `#677`/`#682` solo-bypass rules and never using a bypass not shown in the summary), `post_gate_status` in `local` mode, and `merge_release_pr` squash-merge with status-lag retry.
- **Verified pin contents:** `verify_pin_commit` proves that the diff against `origin/<base>` touches strictly `.codeo/config.json`, merges cleanly via `git merge-tree --write-tree`, and produces `.plugin.ref == "$tag"` and `.plugin.sha == "$tag_sha"`. After merging, `scripts/release.sh` re-fetches `origin/<base>` and asserts that `origin/<base>:.codeo/config.json` has `.plugin.ref == "$tag"` and `.plugin.sha == "$tag_sha"` before deleting the remote pin branch, fast-forwarding the home checkout, and reporting completion.
- **Detached worktree & cleanup:** Pin creation uses a detached temporary worktree under `$rel_tmp/pin-wt` (tracked in `rel_pin_wt` and removed in `rel_cleanup` on `EXIT`/`INT`/`TERM`), running `tools/release.sh pin-sha "$tag"` from that checked-out `origin/<base>` commit (or `$CODEO_RELEASE_TOOL_CMD` when overridden in tests), so local branches are never clobbered and stale `$root` copies are never executed.
- **Fail-closed on pin failure:** If pin creation, push, PR creation, gate, bypass check, status post, merge, or post-merge verification fails, `scripts/release.sh` exits non-zero (exit `3` on ref movement, exit `1` otherwise), never reports done, states clearly that `<tag>` is already published (and must not be moved), and prints the exact recovery command (`codeo release <tag>`).

### 3. Idempotent pin-only resume without republishing

At Step 2 (`version`), after fetching `origin/<base>` and tags:
- Read `.plugin.ref` and `.plugin.sha` from `origin/<base>:.codeo/config.json`.
- If `.plugin.ref` is a valid `vX.Y.Z` tag AND (`want_tag` is empty OR `want_tag == cur_pin_ref`):
  - Resolve `refs/tags/$cur_pin_ref` on `origin` (handling both annotated `^{}` and lightweight tags via `git ls-remote`).
  - If the tag exists on `origin` at `tag_sha` AND `cur_pin_sha != "$tag_sha"` (missing, empty, or mismatched):
    - Enter **pin-only resume mode** (`run_pin_only_resume`):
      - Never runs pins, docs check, `tools/release.sh prepare`, release PR creation, or `tools/release.sh publish`.
      - Supports `--dry-run` (verifies `pin-sha` locally in a detached worktree without pushing or opening a PR) and `--prepare-only` (opens/resumes pin PR, runs `gate --no-merge`, prints Pin Summary, and hands off `codeo release <tag>` without merging).
      - In live mode: opens (or resumes an existing open `chore/pin-sha-<tag>` PR, or reuses an already-pushed valid `origin/chore/pin-sha-<tag>` branch), runs `check_bypass`, runs `codeo gate run <pin_pr> --no-merge`, prints the Pin Summary (including `Review: required; will be bypassed (...)` when applicable), checks QA sign-off, prompts once (`[y/N]`), re-checks refs & bypass & refs, posts `codeo/gate` `success` in `local` mode, squash-merges, verifies `origin/<base>:.codeo/config.json` has `plugin.sha == tag_sha`, deletes `origin/chore/pin-sha-<tag>`, cleans up any clean leftover `release/<tag>` branch/worktree, and fast-forwards `$root`.
  - If the tag exists on `origin` AND `cur_pin_sha == "$tag_sha"`:
    - The release is already completely pinned. If `want_tag == cur_pin_ref`, normal validation refuses cleanly (`not higher than current version` / `tag already exists`); if `want_tag` is empty, a new release proceeds normally.
- `--preview` (and inside-container preview) also detects an already-published, unpinned `plugin.ref` and prints the host command `codeo release <tag>` to finish the pin instead of failing on empty `changelog.d/`.

### 4. Documentation & Changelog

- `docs/release-checklist.md`: document automatic post-publish `chore/pin-sha-vX.Y.Z` PR gating/merging under the single release approval, failure behavior, and idempotent re-run recovery.
- `skills/release/SKILL.md`: update description, Step 4/5, and Hand-off to reflect automatic post-publish `plugin.sha` pinning under the single approval and resume-without-republishing.
- `docs/skills.md`: update the `## release` section to match.
- `changelog.d/687.md`: record the enhancement.

### 5. Verification & Tests

- `tests/release-runner.test.sh`:
  - Update fixture `make_fixture` (`.codeo/config.json` with `plugin.repo`/`ref`/`sha`, `stub-release-tool.sh` implementing `prepare`/`publish`/`pin-sha` including pushing the tag to bare `origin`, and `stubbin/gh` supporting multiple PRs including `chore/pin-sha-*`).
  - Verify full happy path opens, gates, and merges the pin PR with a single `[y/N]` prompt, deletes `origin/chore/pin-sha-<tag>`, fast-forwards `main` with `plugin.sha == tag_sha`, and passes real `scripts/doctor.sh` `plugin-allow` check on `main`!
  - Verify pin PR gate failure and pin PR merge failure both exit non-zero, never report done, and print recovery instructions naming `codeo release <tag>`.
  - Verify re-running `release.sh <tag>` (and bare `release.sh`) when `<tag>` is published on `origin` and `plugin.sha` is missing or mismatched completes the pin without calling `prepare` or `publish` — both when resuming an existing open `chore/pin-sha-<tag>` PR AND when opening a fresh pin PR (plus `--dry-run`, `--prepare-only`, and already-pinned refusal!).
  - Verify `--preview` reports pending pin recovery when `main` has an unpinned published tag.
- Keep `tools/release.sh` and `tests/release.test.sh` standalone behavior intact.
