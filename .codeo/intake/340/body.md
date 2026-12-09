### Description

Cut release v1.1.1 from `main` as it stands when the release starts. `tools/release.sh prepare` makes the release pull request, and `tools/release.sh publish` makes the tag and the GitHub Release. Check the README and `docs/` against what is released. The release pull request also moves this project's codeo pin (`plugin.ref`) to `v1.1.1`.

### Motivation / Context

The latest release is v1.1.0 (#286, 2026-12-06). Since then `main` has gained the fixes and changes recorded in `changelog.d/`: #289, #291, #292, #293, #297, #298, #299, #301, #302, #303, #307, #309, #312 and #314. They do not reach an installed codeo until they are released. They include `codeo update`'s `SHA256SUMS` hardening, pool timeouts, the ruleset matcher, the cue-chosen agy reviewer and the "How to start this issue" section.

None of them changes the config schema, so this is a patch bump.

### Key Requirements

- Release `main` as it is when the release starts. Nothing in flight gates it: #294, #322, #325 and #326, and anything else merged later, ship in a later version.
- The version is v1.1.1, a patch bump.
- Follow `docs/release-checklist.md`. `publish` and the tag push are the engineer's own actions; an agent does not run them.
- The changelog is assembled from the `changelog.d/` fragments. The new section's `Config schema`, `Shared state` and `Safe to bump mid-workflow` lines are correct for everything merged since v1.1.0. In particular, they carry the `containers.sh --force` step that #293, #312 and #314 name for the managed container files.
- The README and the pages under `docs/` are checked against what the release does, and corrected where they differ.

### Acceptance Criteria

- [ ] The release pull request is merged to `main`: `.claude-plugin/plugin.json` says `1.1.1`, `.codeo/config.json` `plugin.ref` is `v1.1.1`, `CHANGELOG.md` has a `## v1.1.1 — <date>` section built from the fragments, and the fragments are removed.
- [ ] The changelog section's `Safe to bump mid-workflow` line names the `containers.sh --force` step.
- [ ] The README and `docs/` match what v1.1.1 does.
- [ ] `bash tools/release.sh publish v1.1.1` completes: the clean-clone suite passes and the `SHA256SUMS` checks pass.
- [ ] `git ls-remote --tags origin` lists `v1.1.1` pointing at the release commit.
- [ ] `gh release view v1.1.1` shows a release built from the changelog section, with `SHA256SUMS` attached.
- [ ] After a dev container rebuild or restart, the installed codeo plugin reports v1.1.1.

### Out of Scope

- Waiting for #294, #322, #325, #326 or any other issue.
- Changing the release checklist or `tools/release.sh`.
- Fixing #338 (`tests/home-launch.test.sh` fails in the full suite in the dev container). If it makes the clean-clone suite fail at `publish`, that is reported on #338, not fixed here.

### Reference

- `docs/release-checklist.md`; `tools/release.sh`; `tools/changelog.sh`; `changelog.d/`; `CHANGELOG.md`.
- Previous release issue: #286 (v1.1.0).
