# Issue #303 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/303 |
| Branch | `feat/303-make-tools-release-sh-check` |
| Owner | kbajpai |
| Updated | 2026-12-07 |

## Where this stands

Branch `feat/303-make-tools-release-sh-check` cut off `main` at `472c62ddded64d714625ac643033320075f09099`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/303 — Make tools/release.sh check --stamp support and edit version keys more precisely |
| State | open · labels `enhancement`, `priority: low` |
| Branch | `feat/303-make-tools-release-sh-check` off `main` at `472c62d` |
| Board | Ready → In progress |

**Problem.** Two checks in `tools/release.sh` match more loosely than intended. `release.sh:197` decides whether `scripts/containers.sh` supports stamping with a `grep -q -- '--stamp'` that matches the string anywhere in the file, comments included. `move_versions` (`release.sh:124-125`) rewrites the `"version"` key in `plugin.json` and the `"ref"` key in `.codeo/config.json` with a `sed` that matches the key at any depth, so a second such key would be rewritten too. Both are deferred minor findings F7 and F8 of #265's QC. Only `tools/release.sh` and `tests/release.test.sh` change.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A `scripts/containers.sh` that mentions `--stamp` only in a comment is treated as not supporting it. A test covers this.
- [ ] A `plugin.json` or `config.json` with a second matching key makes `move_versions` refuse. A test covers this.
- [ ] A real release dry run gives the same result as before on the unmodified tree.
- [ ] `bash tests/release.test.sh` passes.

**Out of scope.** Other #265 findings (F4–F6, F9, F10 were folded into round 5; F3 is fixed). Any change outside `tools/release.sh` and `tests/release.test.sh`.

**Open at intake.** Nothing. Note for `/codeo:plan`: #298 and #301 are in flight and touch docs, the man page and README, not these two files.

**Adopted.** `.codeo/303/issue.md`, from `codeo/intake`.

## Log

- 2026-12-07 — initialized: branch feat/303-make-tools-release-sh-check off main at 472c62d · cost: codeo 1.1.0 · 0m · sonnet-5-5 17k in + 580k cached / 3k out
