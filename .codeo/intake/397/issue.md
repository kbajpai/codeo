# Issue #397 — issue

Title: Correct the stale `prepare` sentence and Mac-failing recovery recipe in docs/release-checklist.md
Labels: documentation, priority: low (medium would also fit; low: a doc follow-up nobody waits on)
Type: none (issue-types printed nothing)

### Description

`docs/release-checklist.md` (the paragraph after "When the release pull request merges on top of a `main` that changed a covered file") says the command `prepare` runs is `printf '%s\n' <covered files> | LC_ALL=C sort | xargs sha256sum > SHA256SUMS`. That is no longer true: `write_sums` in `tools/release.sh` now hashes each covered file through a helper that uses `sha256sum` or else `shasum -a 256`. The manual recovery recipe in the same paragraph ("run `sha256sum` over the covered files, sorted in the `C` locale") fails on a stock Mac, which has no `sha256sum`.

### Motivation / Context

That paragraph is read when a release has already gone wrong (`publish` refused because `SHA256SUMS` no longer matches a covered file), so a recipe that fails on a Mac costs the most there. The output format did not change, so the earlier paragraph saying `sha256sum -c SHA256SUMS` verifies the file stays true.

### Key Requirements

- The page describes what `prepare` does now: it hashes with `sha256sum`, or `shasum -a 256` where that is absent.
- The manual recovery recipe works on a machine with only `shasum`, and still produces the same file (`<hash>  <path>` per line, sorted in the `C` locale).

### Acceptance Criteria
- [ ] `docs/release-checklist.md` no longer says `prepare` runs `… | xargs sha256sum > SHA256SUMS`.
- [ ] The manual recovery recipe names a way to write `SHA256SUMS` that works with `shasum -a 256` as well as `sha256sum`.
- [ ] The paragraph about verifying with `sha256sum -c SHA256SUMS` is unchanged.
- [ ] `bash tests/run.sh` passes.

### Out of Scope

- Any change to `tools/release.sh`.
- `tools/pins.sh`, which has no `shasum` fallback, and the unpadded `wc` uses in other tests (a separate issue).

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** In a home checkout, run `codeo go <N>`. It starts the issue and opens its container.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens it in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- Surfaced in `.codeo/done/365/qc.md` (Notes and Q2, finding F4) on `main`, and in the triage run of 2026-12-13 (`qc:365:release-checklist-sums`).
- #365 changed `write_sums`.
