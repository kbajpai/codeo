# Issue #265 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/265 |
| Branch | `feat/265-add-release-script-that-bumps` |
| Updated | 2026-12-02 |

## Where this stands

Round 1, done. All six tasks of `docs/plans/2026-12-01-release-script-265.md` are built and committed (`9b5aac2` to `704fb2c`), each reviewed, and the whole branch reviewed once; its findings were fixed in one wave and re-reviewed. The configured `shell` build is `true` and exits 0, and `bash tests/run.sh` ends `all cases passed`. Nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-01-release-script-265.md` |
| Build | suite `shell`: `true` exits 0; `bash tests/run.sh` ends `all cases passed` |
| Environment | none configured: no lease, no deployment |
| Base sync | `sync-main.sh`: the branch already contained `origin/main`; `overlap.sh 265` printed nothing |

**Built** (tasks 1-6, every dispatch on the configured subagent model, sonnet):
- `tools/release.sh` with `prepare vX.Y.Z [--date]` and `publish vX.Y.Z [--commit <sha>] [--dry-run]`.
  - `prepare` runs on a `release/<version>` branch with a clean tree and refuses when `plugin.json`'s version and `plugin.ref` disagree, when a template's `CODEO_VERSION` or `.TH` version differs, when the version is not higher, when the tag exists locally or on `origin`, or when `origin` cannot be reached. It then moves the plugin version, `plugin.ref` and the two templates' version lines, assembles the changelog, calls `containers.sh --stamp` only when that command exists, re-renders with `--force`, requires `--check` to pass, and writes `SHA256SUMS` last. Any failure restores the tree exactly.
  - `publish` checks its tools and `gh` login, then in a clean clone of the commit: version agreement, an exact-list `sha256sum -c`, the suite and the changelog section. Only then does it tag (lightweight), push, create the Release with `SHA256SUMS` attached, and check the Release's sums and every covered file fetched at the tag. After the tag is pushed a failure leaves the tag and prints the repair command.
- `tests/release.test.sh`: scratch repositories built from the real tracked files, a bare `origin`, and a stub `gh`; one case keeps `COVERED` equal to `codeo update`'s download list.
- `docs/release-checklist.md` steps 6-8 run through the script; `CONTRIBUTING.md` has "Cutting a release"; `changelog.d/265.md`; `tests/install.test.sh`'s ordering stub is `v99.0.0`.

**Documentation pages changed:** `docs/release-checklist.md`, `CONTRIBUTING.md`. `README.md` and `docs/updating.md` are untouched (plan.md Q7).

**Deviations from the plan, and why**
- `changelog.d/265.md` has no `Config schema:` line (the plan said `none`): `tools/changelog.sh` takes a fragment's value verbatim, so `none` would make the next release's assemble refuse.
- The golden-directory replay is a step before the pull request is opened, not after the merge: it needs no tag and the merge-to-tag window should hold nothing else.
- `publish` also refuses a commit whose version differs from the tag's, and checks `gh`, `curl`, `jq`, `sha256sum` and `gh auth status` before it pushes anything.
- `read_versions` reads four values: `CODEO_VERSION` and the `.TH` version from the templates and from the rendered copies.

**Rulings** (all from the review loop; each with its cost if wrong)
1. `read_versions [dir]` and `check_agreement [dir]` take a directory so `publish` can run them on the clean clone — a small refactor.
2. Task 5, `Config schema:` line dropped, as above — none (the tool then derives `1 (unchanged)`).
3. If a doc test flags the `SHA256SUMS` path form, word it without the path form and do not commit `SHA256SUMS` — none; the test passed without it.
4. The final fix wave moved the replay step before the PR — documentation wording only.

**Found, not fixed (out of scope):** `changelog.d/256.md` also says `Config schema: none`, so the next release's changelog assembly will refuse until that fragment is corrected. Worth filing with `/codeo:issue`.

**Deferred minor findings** (for `/codeo:qc` and `/codeo:triage`): `usage()` is unused; several assertions could name their message (`not higher`, `does not match`, `does not list exactly`) and `refuses_dirty_tree` lacks a porcelain check; the `plugin.json`/`config.json` seds match the key at any indent; no test of a malformed `config.json` (the `jq -e .` path) or of the clone path in `publish`; the dry-run prints a notes path its trap deletes; `fetch --tags` can make an origin-only tag read "exists locally"; the tag is pushed by bare name, not `refs/tags/<tag>`; `release_docs_name_the_script` asserts a one-time edit (no `v1.0.15` in `tests/install.test.sh`); the checklist does not mention `prepare`'s conditional `containers.sh --stamp`, and step 8 omits the `cd <clone> &&` prefix of the printed repair line; the `covered_paths` literal in the tests duplicates `COVERED` (an independent oracle).

**Coordination:** #259's `--stamp` is called only when `scripts/containers.sh` supports it, and the `.TH` line is found by its text; #259 and #261 had not merged when this round ran.

## Log

- 2026-12-02 — implemented: 6 tasks, 8 commits `9b5aac2`..`704fb2c` · cost: codeo 1.0.14 · 40m · sonnet-5-5 792k in + 18.5M cached / 149k out
