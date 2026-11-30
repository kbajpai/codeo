# Issue (new) — issue

| | |
|---|---|
| Issue | not filed yet |
| Branch | none (intake) |
| Updated | 2026-11-30 |

## Where this stands

Drafting. Finding so far: `/codeo:doctor`'s `containers` check failed on `main` for four files
(`.devcontainer/codeo`, `.devcontainer/codeo-container.sh`, `.devcontainer/codeo-track.sh`,
`.sbx/codeo-sandbox.sh`). The check compares them with the templates of the *installed plugin*
(cache 1.0.14). `main` already carries newer versions of these files from #258 (merged after the
v1.0.14 release, which is what `plugin.ref` pins). Running `containers.sh --force` therefore
rolled the four files back to the pre-#258 content (working tree modified, uncommitted).
So the drift is "repo is ahead of the pinned plugin", not "repo forgot to refresh".

## Questions

### Q1 — What should the issue ask for?

**Why it matters:** decides the requirements and acceptance criteria.
**Options:**
- (a) Make the `containers` check not fail when the repo's own managed files are newer than the pinned plugin's templates (e.g. when working in codeo's own repo, compare against `templates/containers/` in the checkout, not the plugin cache).
- (b) Keep the check as is; document that after merging a template change in codeo's own repo, doctor fails until the next release and plugin pin bump, and that `--force` must not be run in the meantime.
- (c) Both: make `containers.sh --force` refuse (or warn loudly) when it would overwrite files that are newer than the plugin's templates.
- (d) No preference, you pick.

**Answer:**

### Q2 — Out of scope?

**Why it matters:** keeps the issue small.
**Options:** release process changes (cutting v1.0.15) · the other managed files under `.devcontainer/scripts/` · none of these, include them · you pick.

**Answer:**

## Notes

Evidence: `git diff` of the four files shows the working tree removing #258's lines (e.g. the `track` rc note in `codeo-container.sh`, the `-X DELETE` and owner-check text in `codeo-track.sh`). The working tree is currently in that regressed state; `git checkout -- <the four files>` restores `main`.

## Outcome

_Pending — written at the hand-off._
