# Release checklist

The engineer's own actions, in order. Nothing here is done by an agent. The first release followed
exactly these steps.

Rulesets come after the first push: a pull-request rule on the default branch would otherwise block
the very push that creates it. Both rulesets let a repository admin (role id 5) bypass them, so they
constrain other people and accidents, not the owner.

1. Create the public repository, empty:

   ```bash
   gh repo create kbajpai/codeo --public --description "Agent workflow pipeline for Claude Code"
   ```

2. Enable secret scanning and push protection before any code goes up:

   ```bash
   gh api -X PATCH repos/kbajpai/codeo \
     -f 'security_and_analysis[secret_scanning][status]=enabled' \
     -f 'security_and_analysis[secret_scanning_push_protection][status]=enabled'
   ```

3. Connect and push over HTTPS (a dev container has no SSH key for GitHub; `gh` supplies the credentials):

   ```bash
   gh auth setup-git
   git remote add origin https://github.com/kbajpai/codeo.git
   git push -u origin main
   ```

4. Add the default-branch ruleset: pull request required, no force-push, no deletion.

   ```bash
   gh api -X POST repos/kbajpai/codeo/rulesets --input - <<'JSON'
   {
     "name": "default branch: PR only, no force-push, no delete",
     "target": "branch",
     "enforcement": "active",
     "conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
     "rules": [
       {"type": "pull_request", "parameters": {
         "required_approving_review_count": 0,
         "dismiss_stale_reviews_on_push": false,
         "require_code_owner_review": false,
         "require_last_push_approval": false,
         "required_review_thread_resolution": false}},
       {"type": "non_fast_forward"},
       {"type": "deletion"}
     ],
     "bypass_actors": [{"actor_id": 5, "actor_type": "RepositoryRole", "bypass_mode": "always"}]
   }
   JSON
   ```

5. Add the tag ruleset, so only an admin can create, move or delete `v*` tags:

   ```bash
   gh api -X POST repos/kbajpai/codeo/rulesets --input - <<'JSON'
   {
     "name": "release tags: owner only",
     "target": "tag",
     "enforcement": "active",
     "conditions": {"ref_name": {"include": ["refs/tags/v*"], "exclude": []}},
     "rules": [{"type": "creation"}, {"type": "update"}, {"type": "deletion"}],
     "bypass_actors": [{"actor_id": 5, "actor_type": "RepositoryRole", "bypass_mode": "always"}]
   }
   JSON
   gh ruleset list -R kbajpai/codeo
   ```

   The list must show both rulesets as `active` before the next step.

6. Prepare the release in a pull request. From a worktree cut off `origin/main` on the branch
   `release/vX.Y.Z`, run the script, read what it changed, commit, push and open the pull request:

   ```bash
   git fetch origin
   git worktree add -b release/vX.Y.Z ../codeo-release origin/main
   cd ../codeo-release
   bash tools/release.sh prepare vX.Y.Z
   git diff
   ```

   Then commit everything, push the branch and open the pull request:

   ```bash
   git add -A
   git commit -m "release vX.Y.Z"
   git push -u origin release/vX.Y.Z
   ```

   `SHA256SUMS` is a new untracked file on the first release, so `git diff` does not list it and
   `git commit -a` would leave it out; `publish` refuses a release commit without it.

   `--date YYYY-MM-DD` sets the changelog date; it defaults to today's UTC date, which is the day
   the release pull request opens only when it is opened the same UTC day (pass `--date` otherwise;
   `gh pr view --json createdAt` shows the opening time) and can differ by a day from the engineer's
   local date. The branch carries no dossier.

   `prepare` changes only these, and restores the tree to its starting commit when any step fails:
   - `.claude-plugin/plugin.json`'s `version` and `plugin.ref` in `.codeo/config.json`;
   - `CODEO_VERSION` in `templates/containers/.devcontainer/codeo` and the `.TH` line (version and date)
     of `templates/containers/.devcontainer/codeo.1`;
   - `CHANGELOG.md` and the deleted `changelog.d/*.md`, through `bash tools/changelog.sh assemble`;
   - the copy of the man page inside the template `codeo`, through `bash tools/man-embed.sh`, run after
     the `.TH` line moves and before the stamp;
   - the `codeo-template:` revision stamp line of those two templates and `templates/containers.manifest`,
     through `bash scripts/containers.sh --stamp` when that script supports it;
   - the rendered copies that `scripts/containers.sh --force` rewrites, which it then requires
     `--check` to find green;
   - the checksum file `SHA256SUMS` at the repository root.

   `prepare` refuses, writes nothing and exits 1 when the working tree is not clean, the branch is
   not `release/vX.Y.Z`, the tag exists locally or on `origin`, `vX.Y.Z` is not higher than the
   current version, or the plugin's version, `plugin.ref`, either `CODEO_VERSION` or either `.TH`
   version disagree. A malformed version or date exits 2. It does not edit `install.sh`, the pages `docs/installing.md`, `docs/setting-up.md`,
   `docs/troubleshooting.md` and `docs/updating.md`, or `tests/`: the example versions on those pages and in
   `tests/install.test.sh` do not follow releases.

   When a project keeps a golden directory of finished dossiers, replay it in the release worktree
   after `prepare` and before the pull request is opened (the replay reads dossiers and needs no
   tag, so nothing waits on it after the merge):

   ```bash
   CODEO_GOLDEN_DIR=<the project's golden directory> bash tests/replay.test.sh
   ```

   It must end `all as expected`.

   Read the `Shared state:` line the changelog gets against the dossier conventions below, and the
   `Config schema:` line (the newest section's number with `(unchanged)` when no fragment names
   one) against the release's actual schema. A leftover `## Unreleased` heading in `CHANGELOG.md`
   is folded into a fragment (`changelog.d/<N>.md`, its header lines first) before `prepare` runs,
   and a changed schema is said in a fragment.

   `SHA256SUMS` is published with each release so the downloaded files can be verified against it
   with `sha256sum -c`. It is in `sha256sum`'s own format, `<hash>  <path>` per line with paths relative to the repository root,
   sorted in the `C` locale, and it covers `.devcontainer/codeo`, `.devcontainer/codeo-container.sh`,
   `.devcontainer/codeo-host.sh`, `.devcontainer/codeo-track.sh`, `.devcontainer/codeo.1`,
   `.sbx/codeo-sandbox.sh` and `install.sh`. `sha256sum -c SHA256SUMS` run at the root of a checkout
   verifies it. Each `prepare` rewrites it and the release pull request commits it, so it is on `main`
   after every release; between releases it can lag the files, and `publish` refuses a commit where it
   does not match them. It is attached to the GitHub Release.

   The changelog's `Shared state:` line must name every dossier convention a script or a skill
   reads back, today `qc round at review: <k>`, `### Round <n> — stashed|abandoned` and the forms
   the dossier checker reads, since a project mid-workflow carries dossiers written to them.

7. After the release pull request merges, run `publish` right away. Between the merge and the tag
   push `main`'s `plugin.ref` names a tag that does not exist: `plugins.sh` keeps the installed
   codeo and `doctor` fails `plugin-pin`. Check first, then publish, from the repository's own
   checkout:

   ```bash
   bash tools/release.sh publish vX.Y.Z --dry-run
   bash tools/release.sh publish vX.Y.Z
   ```

   `publish` clones `origin` at its tip, which must be the release commit, and refuses
   naming `--commit <sha>` when other commits have merged after it (`--commit` names the release
   commit, an ancestor of `origin/main`). The release pull request reaches `origin/main` as one
   commit (a squash merge or a merge commit), because `publish` takes the first commit of the
   release version as the release commit; a rebase merge that lands several commits needs
   `--commit <the last of them>`. It also refuses with exit 1, before any tag exists,
   when the plugin's version, `plugin.ref` or the template versions disagree or differ from
   `vX.Y.Z`, when `SHA256SUMS` does not list exactly the covered files or does not match them, when
   the tag already exists locally or on `origin`, when `CHANGELOG.md` has no `vX.Y.Z` section opening
   with `Config schema:`, or when the whole suite (`bash tests/run.sh`) fails in that
   clean clone. `--dry-run` runs every one of those checks and prints
   what it would run, creating nothing.

   When the release pull request merges on top of a `main` that changed a covered file, the merged
   `SHA256SUMS` no longer matches that file and `publish` refuses before any tag exists. Land a
   follow-up pull request that regenerates it: from a branch off `origin/main`, run
   `sha256sum` over the covered files, sorted in the `C` locale, into `SHA256SUMS` at the repository
   root (the command `prepare` runs is
   `printf '%s\n' <covered files> | LC_ALL=C sort | xargs sha256sum > SHA256SUMS`), then run
   `bash tools/release.sh publish vX.Y.Z --commit <that tip>`, where the tip is the follow-up's
   merge commit on `origin/main` (`--commit` takes any ancestor of `origin/main`; `publish` checks
   out that commit and tags it).

   Then it tags the commit (a lightweight tag), pushes the tag and checks that `origin` lists it.

8. The same run creates the GitHub Release from the changelog section only (the lines between the
   `## vX.Y.Z` heading and the next version's heading, without the heading), with `SHA256SUMS`
   attached and no generated notes, then downloads `SHA256SUMS` from the Release and fetches each
   covered file at the tag from `raw.githubusercontent.com`, and checks both against the committed
   sums. When `gh release create` fails after the tag is pushed, the tag stays and the script
   prints the command that repairs it, from the clone it left behind:

   ```bash
   gh release create vX.Y.Z --verify-tag --title vX.Y.Z --notes-file <the section> SHA256SUMS
   ```

   Never pass `--generate-notes`. A Release that was created with generated notes is repaired with:

   ```bash
   gh release edit vX.Y.Z --notes-file <the section>
   ```

   When `gh release create` fails, or the Release's `SHA256SUMS` differs from the committed one, the
   tag stays (a pushed tag is never moved) and `publish` prints the repair command: the
   `gh release create` line above, or for a differing asset
   `cd <the clone> && gh release upload vX.Y.Z SHA256SUMS --clobber`.

A pushed tag is never moved. A fix ships as the next version. The tag ruleset's admin bypass would
let the owner move one by mistake, so this rule is a convention that GitHub does not enforce.
`publish` is the engineer's action, never an agent's.
