### Description

Cut release v1.0.12 from `main` once #223 has merged: check `README.md` against the code at the release commit and fix every mismatch, a version bump and changelog pull request, a clean-clone test of the merged commit, the `v1.0.12` tag, and a GitHub Release for it. Then move this project's own codeo pin to the new tag so its sessions and dev containers run it.

### Motivation / Context

The latest release is v1.0.11 (tagged 2026-11-27) and `.codeo/config.json` pins it (`plugin.ref`). Since then #181, #217 and #207 have merged to `main`, and #223 (`/codeo:meta` and the host record) is in progress. None of it reaches this project's sessions or dev containers until it is released and pinned. #207 introduced changelog fragments (`changelog.d/<N>.md`), so the release also folds the fragments into the version section.

### Key Requirements

- Release what is on `main` when work starts, once #223 is closed. #223 is the only gating issue; open issues such as #205, #196 and #199, and anything filed later, ship in a later version.
- The version is v1.0.12, a patch bump as for earlier releases.
- Before tagging, `README.md` is read in full against the code at the release commit (commands, paths, output examples, config keys, links, the new `/codeo:meta` skill) and every mismatch is fixed in the release PR. `tests/readme.test.sh` still passes.
- Follow `docs/release-checklist.md` steps 6-8. Tagging is the engineer's own action; an agent does not push the tag.
- The release PR sets the version where the checklist says (`.claude-plugin/plugin.json`, the `README.md` installer examples, the `tests/install.test.sh` stubs, `docs/updating.md`) and turns `## Unreleased` and the changelog fragments into a `## v1.0.12 — <date>` section, keeping its `Config schema`, `Shared state` and `Safe to bump mid-workflow` lines accurate for everything merged since v1.0.11.
- The merged commit the tag names is tested from a clean clone.
- A GitHub Release exists for the tag.
- Pinning is a second pull request (the tag must exist first), and covers only this project's `.codeo/config.json`.
- After the pin merges, this project's dev container and Claude Code sessions run the installed v1.0.12.

### Acceptance Criteria
- [ ] #223 is closed before the release pull request is opened.
- [ ] Every mismatch between `README.md` and the code at the release commit is fixed in the release PR, and `bash tests/readme.test.sh` passes.
- [ ] `.claude-plugin/plugin.json` says `1.0.12` and `CHANGELOG.md` has a `## v1.0.12 — <date>` section in place of `## Unreleased`, with an entry for each of #181, #207, #217 and #223, merged through a pull request.
- [ ] `bash tests/run.sh` in a clean clone of the merged commit ends `all cases passed`.
- [ ] `git ls-remote --tags origin` lists `v1.0.12` pointing at that merged commit.
- [ ] `gh release view v1.0.12` shows a release for the tag.
- [ ] `.codeo/config.json` `plugin.ref` is `v1.0.12`, merged through its own pull request.
- [ ] After a dev container rebuild or restart, the installed codeo plugin reports v1.0.12.

### Out of Scope

- Waiting for any issue other than #223, and issues filed after this one.
- Pins other than this project's `.codeo/config.json`.
- Changing the release checklist or adding release automation.

### Reference

- `docs/release-checklist.md` (steps 6-8); `CHANGELOG.md` `## Unreleased`; `changelog.d/`.
- Previous releases: #213 (v1.0.11), #182 (v1.0.10), #168 (v1.0.9), #146 (v1.0.8), #100 (v1.0.7).
- Merged since v1.0.11: #181, #217, #207. In progress: #223.
- Run in this issue's request: `/codeo:issue` on 2026-11-28; version and gating chosen by the assistant on the engineer's "go with your picks".
