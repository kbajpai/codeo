# Release checklist

The engineer's own actions, in order. Nothing here is merged or published by an agent. The first release followed
exactly these steps.

For routine `vX.Y.Z` releases of this repository, run `/codeo:release` (in a host home-checkout session) or `codeo release` (from the host shell). Both share `scripts/release.sh` and automate the full pipeline without requiring a GitHub release issue: inspecting `changelog.d/` and recommending a version bump, refreshing docs and man pages (via `/codeo:docs` in the skill, or `tools/man-embed.sh --check` and `scripts/containers.sh --check` in the CLI, skippable with `--skip-docs`), refreshing image pins (`--skip-pins` skips), running `tools/release.sh prepare`, opening the `release/vX.Y.Z` PR, validating it with `codeo gate run <PR> --no-merge`, pausing once for explicit interactive engineer approval after displaying the full summary (PR URL, gate results, release notes, and `SHA256SUMS`), and then merging (with status-check propagation retry), running `tools/release.sh publish --verified-tree` from the merged commit, verifying the tag/release/raw assets, automatically opening, gating (`codeo gate run <PR> --no-merge`), and merging the follow-up `chore/pin-sha-vX.Y.Z` PR (via `tools/release.sh pin-sha`) under that same single approval so `plugin.sha` on `main` equals the tag's commit without bypassing the gate or branch rules, cleaning up, and handing off the GitHub Wiki refresh (when `wiki.publish` is `true` and `--skip-docs` was not passed: `codeo release` prints to run `/codeo:docs wiki`, and `/codeo:release` runs it). If the post-publish pin PR fails to open, pass the gate, or merge, `codeo release` exits non-zero without reporting completion and names `codeo release vX.Y.Z` to finish; re-running it resumes and merges the pin PR without republishing. In non-TTY agent sessions (`/codeo:release`), `--prepare-only` runs through gate validation and prints the full summary before handing off the interactive `codeo release <vX.Y.Z>` approval step to the engineer's host terminal. Inside a dev container, both refuse to publish and print the release preview (`--preview`) along with the host `codeo release` command. Pass `--dry-run` to run prepare and local gate checks without pushing, merging, or publishing. While running, `codeo release` and `/codeo:release` stream live progress on stderr — animated spinners with elapsed time and completed/total test file counts on a terminal, plain step lines and live test/gate progress off a terminal (`CODEO_PROGRESS=1` explicit), and silent progress with `CODEO_PROGRESS=0` (printing logs only on failure).

Rulesets come after the first push: a pull-request rule on the default branch would otherwise block
the very push that creates it. The default-branch ruleset requires an approving review and
code-owner review, and lets a repository admin (role id 5) bypass it in `pull_request` mode only,
in both gate modes, so the owner's own change still goes through a pull request; with one
collaborator the owner cannot approve their own pull request, so every merge by the owner is a
recorded bypass of the review rule. `main-checks` and `codeo-gate` have no bypass actor. The
issue-branch and tag rulesets let the admin bypass them always, so they constrain other people and
accidents, not the owner.

The token the commands below use needs the `repo` and `project` scopes. Run `gh auth refresh -s project`
once if `gh auth status` does not list `project`; `bash scripts/doctor.sh` checks it in its `gh-scopes`
row.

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

4. Apply the rulesets. `.github/CODEOWNERS` must be on `main` first, because the default-branch
   ruleset requires code-owner review and a path no file owns is not reviewed. The five rulesets are
   the JSON files under `.github/rulesets/`; the script creates each
   one that is missing and updates each one that exists. `apply` and `check` follow the committed
   `gate.mode` of the `.codeo/config.json` in the checkout they run from, never a person's own
   setting, so run them from an up-to-date `main`. `apply` stops at the first failed write.

   **On this repository under `local`, do not run `apply` until the codeo installed on the gatekeeper
   posts `codeo/gate`** ([Turning `codeo-gate` on](#turning-codeo-gate-on)): it activates `codeo-gate`,
   which until then blocks every merge. `apply` cannot leave one ruleset out. On a repository being set
   up for the first time, create the other four by hand with the values `apply` would send under
   `local`; where they already exist, leave them as they are.

   ```bash
   for f in default-branch issue-branches release-tags; do
     gh api -X POST repos/kbajpai/codeo/rulesets --input ".github/rulesets/$f.json"
   done
   jq '.enforcement = "disabled"' .github/rulesets/main-checks.json |
     gh api -X POST repos/kbajpai/codeo/rulesets --input -
   ```

   Under `github`, or under `local` once the gatekeeper posts the status:

   ```bash
   bash tools/rulesets.sh apply
   ```

   - `default branch: PR only, no force-push, no delete` (`default-branch.json`): a pull request with
     an approving review and code-owner review, no force-push, no deletion; the admin role bypasses
     it in `pull_request` mode only.
   - `main-checks` (`main-checks.json`): the default branch requires `tests` and `qc-verdict` from
     GitHub Actions, no force-push, no deletion; nobody bypasses it. Active under `github`, disabled
     under `local`.
   - `codeo-gate` (`codeo-gate.json`): the default branch requires the
     [`codeo/gate` status](gate.md#the-codeogate-status-and-ruleset); nobody bypasses it. Active under
     `local`, disabled under `github`.
   - `issue branches: no force-push, no delete` (`issue-branches.json`): `feat/**`, `fix/**`,
     `docs/**`, `chore/**` and `issue/**`; the admin role bypasses it always.
   - `release tags: owner only` (`release-tags.json`): step 5.
   - The Actions policy `Allow pull_request_target for qc-verdict`
     (`.github/actions-policies/qc-verdict.json`), without which `qc-verdict.yml` ends
     `startup_failure` on a public repository. Create it once with
     `gh api --method POST repos/kbajpai/codeo/actions/policies --input .github/actions-policies/qc-verdict.json`;
     `/codeo:doctor` checks it in its `actions-policy` row (`tools/rulesets.sh check` does not read it).

5. The tag ruleset, so only an admin can create, move or delete `v*` tags, is applied by step 4
   from `.github/rulesets/release-tags.json`. Check the result:

   ```bash
   gh ruleset list -R kbajpai/codeo
   bash tools/rulesets.sh check
   bash scripts/doctor.sh
   ```

   With the committed `gate.mode` `github` (the default), `doctor` includes the ruleset checks, and a person's own `local` setting does not skip them: `ruleset-branches` wants `chore/**` and the label
   prefixes, `ruleset-review` wants the last matching CODEOWNERS line to own `/.github/` and `/.codeo/config.json`, and
   `ruleset-claims` fails when an active branch ruleset that covers all branches, or names
   `codeo-claim/**` or `codeo-live/**` directly, restricts creation, update, deletion or force-push on
   them, or requires signatures. Its `board` row also checks that the gate project's Status field
   has the five column names; another synced project without them is noted and skipped.

   With the committed `gate.mode` `local`, which this repository sets, `doctor` keeps all ruleset rows active, whatever a person's own setting is: `ruleset` verifies `codeo/gate` (and optional `gate.appId`), while `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, `ruleset-claims`, and `commit-signing` remain judged (degrading gracefully to `unverified` only on GitHub Free private repositories where rulesets return HTTP 403).
   On `kbajpai/codeo` under local `codeo gate`, the GitHub Actions workflows (`ci`, `qc-verdict`) are disabled, `main-checks` is `disabled`, and `default branch` preserves its `required_approving_review_count` and `require_code_owner_review` settings (`issue branches` and `release tags` stay `active`). Once `codeo-gate` has been turned on by the [one-time step](#turning-codeo-gate-on), it is `active`, the gate is the only way into `main` and `bash tools/rulesets.sh check` passes; until then `check` reports `codeo-gate: not found live`. `doctor` is run here on the Linux gatekeeper for its other rows (`board`, `gh-scopes`, `gate`):
   on a macOS host checkout of this repository its `gate` row fails (stock macOS has neither `flock`
   nor `setsid`) and `doctor` exits 1 whatever the rulesets are.

   Before the next step, `bash scripts/doctor.sh` must exit 0 (on the Linux gatekeeper under `local`)
   and `bash tools/rulesets.sh check` must show these states:

   - `gate.mode` `github`: `default branch`, `main-checks`, `issue branches` and `release tags` are
     `active`, `codeo-gate` is `disabled`, and `check` exits 0.
   - `gate.mode` `local`: `default branch`, `issue branches` and `release tags` are `active` and
     `main-checks` is `disabled`. Before the [one-time step](#turning-codeo-gate-on), `check` exits 1
     and its only difference is `codeo-gate: not found live`: go on. After it, `codeo-gate` is
     `active` and `check` exits 0.

   Once a second collaborator
   exists, that account force-pushes to and deletes a throwaway `feat/` branch; both must be
   refused.

6. Prepare the release in a pull request. From a worktree cut off `origin/main` on the branch
   `release/vX.Y.Z`, run the script, read what it changed, commit, push and open the pull request:

   ```bash
   git fetch origin
   git worktree add -b release/vX.Y.Z ../codeo-release origin/main
   cd ../codeo-release
   ```

   Refresh the image pins first. `refresh` reads each pin from its vendor and rewrites this
   repository's own Dockerfile, the template's and the example's itself; `bash scripts/containers.sh --force`
   is not needed, since the Dockerfile is a seed file and no managed file changes. `refresh` also reads the
   example's nine pins (the .NET SDK, `kubectl`, the NodeSource and Docker keys, Playwright). Read each `pins:`
   line: a `CHANGED under the same version` line, including one on a .NET or `kubectl` checksum, or a changed
   `gh`, Docker or NodeSource key, is read twice, and a key change needs `--accept-key` and the engineer's say. Then run `check`, read `git diff`, and commit the three
   Dockerfiles as their own commit, because `prepare` refuses a working tree that is not clean:

   ```bash
   bash tools/pins.sh refresh
   bash tools/pins.sh check
   git diff
   git add templates/containers/.devcontainer/Dockerfile .devcontainer/Dockerfile examples/csharp-angular/.devcontainer/Dockerfile
   git commit -m "chore: refresh the image pins"
   ```

   When `git diff` is empty after the refresh, the pins are already current: skip the commit and go on.

   Then prepare the release and read what it changed:

   ```bash
   bash tools/release.sh prepare vX.Y.Z
   git diff
   ```

   Then commit everything, push the branch and open the pull request:

   ```bash
   git add -A
   git commit -m "release vX.Y.Z"
   git push -u origin release/vX.Y.Z
   ```

   Under `gate.mode` `local`, queue it for the gate with `codeo gate queue <PR#>`.

   `SHA256SUMS` is a new untracked file on the first release, so `git diff` does not list it and
   `git commit -a` would leave it out; `publish` refuses a release commit without it.

   `--date YYYY-MM-DD` sets the changelog date; it defaults to today's UTC date, which is the day
   the release pull request opens only when it is opened the same UTC day (pass `--date` otherwise;
   `gh pr view --json createdAt` shows the opening time) and can differ by a day from the engineer's
   local date. The branch carries no dossier.

   `prepare` changes only these, and restores the tree to its starting commit when any step fails:
   - `.claude-plugin/plugin.json`'s `version` and `plugin.ref` in `.codeo/config.json`, and removes `plugin.sha` from it when set, because it names the commit of the previous tag;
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
   current version, `.claude-plugin/plugin.json` or `.codeo/config.json` does not hold exactly one `version` or `ref` key (or holds it as a non-string), or the plugin's version, `plugin.ref`, either `CODEO_VERSION` or either `.TH`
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
   `.devcontainer/codeo-host.sh`, `.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-pool.sh`, `.devcontainer/codeo-track.sh`, `.devcontainer/codeo.1`,
   `.sbx/codeo-sandbox.sh` and `install.sh`. `sha256sum -c SHA256SUMS` run at the root of a checkout
   verifies it. Each `prepare` rewrites it and the release pull request commits it, so it is on `main`
   after every release; between releases it can lag the files, and `publish` refuses a commit where it
   does not match them. It is attached to the GitHub Release.

   The changelog's `Shared state:` line must name every dossier convention a script or a skill
   reads back, today `qc round at review: <k>`, `### Round <n> — stashed|abandoned` and the forms
   the dossier checker reads, since a project mid-workflow carries dossiers written to them.

7. After the release pull request merges, run `publish` right away. Between the merge and the tag
   push `main`'s `plugin.ref` names a tag that does not exist: `plugins.sh` keeps the installed
   codeo and `doctor` fails `plugin-pin`. Run `publish` from the repository's own checkout:

   ```bash
   bash tools/release.sh publish vX.Y.Z
   ```

   On an interactive terminal, `publish` runs every preflight check first (clean clone, version
   agreement, `SHA256SUMS`, full test suite, and `CHANGELOG.md` notes), prints the release summary
   (commit SHA, tag, covered files and checksums), and prompts once (`[y/N]`) before tagging,
   pushing, or creating the GitHub Release; after publishing it verifies `git ls-remote --tags`,
   `gh release view`, `SHA256SUMS`, and the raw files, and removes any clean linked `release/vX.Y.Z`
   worktree. Pass `--dry-run` for a non-interactive check-only run that creates nothing, or `--yes`
   to skip the interactive prompt.

   `publish` accepts `--verified-tree <40-hex-sha>` (used by `scripts/release.sh` right after `codeo gate` passed on the same tree): when the cloned commit's `HEAD^{tree}` matches that exact SHA, `publish` skips re-running `bash tests/run.sh`, failing closed if the tree differs. Standalone `bash tools/release.sh publish vX.Y.Z` (without `--verified-tree`) always runs the full test suite in the clean clone.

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
   follow-up pull request that regenerates it: from a branch off `origin/main`, hash the covered
   files, sorted in the `C` locale, into `SHA256SUMS` at the repository root (using `sha256sum` on
   Linux, or `shasum -a 256` on macOS:
   `printf '%s\n' <covered files> | LC_ALL=C sort | while IFS= read -r f; do (command -v sha256sum >/dev/null && sha256sum "$f" || shasum -a 256 "$f"); done > SHA256SUMS`),
   then run `bash tools/release.sh publish vX.Y.Z --commit <that tip>`, where the tip is the follow-up's
   merge commit on `origin/main` (`--commit` takes any ancestor of `origin/main`; `publish` checks
   out that commit and tags it).

   Then it tags the commit (a lightweight tag), pushes the tag and checks that `origin` lists it.
   Because a release commit cannot contain its own SHA-1, `prepare` clears the old `plugin.sha`.
   When run through `codeo release` (`scripts/release.sh`), the runner immediately opens a follow-up
   `chore/pin-sha-vX.Y.Z` pull request via `tools/release.sh pin-sha vX.Y.Z`, validates it through
   `codeo gate`, and merges it under the same release approval so `main` ends with `plugin.sha`
   pinned to the tag's commit (and re-running `codeo release vX.Y.Z` resumes an incomplete pin
   without republishing). When `tools/release.sh publish` is run standalone, it still prints the
   manual command to pin the new tag's commit SHA in a small follow-up pull request:
   `bash tools/release.sh pin-sha vX.Y.Z`.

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
`publish` is the engineer's action, never an agent's. On an interactive terminal, both `prepare` (`[1/5]`–`[5/5]`) and `publish` (`[1/5]`–`[5/5]` for `--dry-run`, `[1/7]`–`[7/7]` for a live release) show live `lib/ui.sh` step progress on stderr (`NO_COLOR=1`, `CODEO_PROGRESS=0|1`) while leaving stdout, exit codes, and plain non-terminal stderr unchanged.

9. Housekeeping, any time after a release: run `bash scripts/prune.sh`; for an issue held back with
   `no removal record`, run `/codeo:cleanup` (it proves a container is gone first), or for a record
   written by hand `bash scripts/cleanup.sh record <N>` followed by `bash scripts/intake.sh commit cleanup`;
   for one held back with `undecided triage item`, run `/codeo:triage` and decide the item; then run
   `bash scripts/prune.sh --apply`, commit on a `chore/prune-<date>` branch and merge it. See
   [Pruning](dossier.md#pruning).

## Turning `codeo-gate` on

Once, under `gate.mode` `local`, after the first release that posts the `codeo/gate` status is
published (steps 7 and 8). The gatekeeper runs its installed codeo, not the pull request's, so
applying `codeo-gate` before that release is installed there blocks every merge, a release pull
request included. To recover, disable the `codeo-gate` ruleset in the repository settings.

1. Install the release on the gatekeeper by running the install command there again
   ([Updating](updating.md); a first install is in [Installing](installing.md)).
2. Run a pull request through the gate (`codeo gate run <PR#>`).
3. Confirm that `gh api repos/kbajpai/codeo/commits/<head>/statuses` lists `codeo/gate`, where
   `<head>` is that pull request's head commit.
4. From an up-to-date `main`, run `bash tools/rulesets.sh apply`, then `bash tools/rulesets.sh check`,
   which must exit 0.
