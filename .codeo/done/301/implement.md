# Issue #301 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/301 |
| Branch | `docs/301-document-every-codeo-variable-code` |
| Updated | 2026-12-07 |

## Where this stands

Round 2 is built and committed (`docs/plans/2026-12-07-document-codeo-variables-301-round-2.md`, 2 tasks); the build command (`true`) exits 0. Next: `/codeo:qc`.

## Questions

None.

## Notes

- `bash tests/run.sh` exits 1 on this host in one file, `tests/init.test.sh`, for a reason outside this change: doctor reports `fail image: the image was built from a different Dockerfile than this clone's`. The same file fails identically on the base commit `5dd7935` (run in a detached worktree), and this branch touches no Dockerfile, doctor or image-check file. A rebuild (`codeo home --rebuild`) clears it; it is not this change's to fix.
- Task 4 had no separate task review; its three-line changelog fragment and its verification commands were reviewed with the whole branch.

## Outcome

**Built, in five commits (`79fd329`..`7226fff`).**

- Task 1: `tests/env-docs.test.sh` and `tests/env-allow.tsv`. The test scans `scripts/ lib/ hooks/ tools/ .devcontainer/ .sbx/ install.sh` for `$CODEO_X` and `${CODEO_X…}` reads and requires each name in `docs/*.md`, `README.md`, `.devcontainer/README.md`, `.sbx/README.md` or `codeo.1`, or on the 25-row allowlist; it also fails a malformed, unsorted, duplicate, stale or no-longer-read row. A scratch-tree case proves an undocumented read is caught.
- Task 2: `CODEO_SERVE_HOME` and `CODEO_SERVE_PORT` in `codeo serve --help` and `codeo.1`, made in the templates and regenerated (`codeo` stamp 42 to 43, `codeo.1` 18 to 19, manifest rewritten); `tests/codeo-help.test.sh:234` and a new `case_serve_variables_are_in_help_and_page` in `tests/manpage.test.sh` pin them.
- Task 3: `CODEO_SERVE_DIR` and `CODEO_PLUGIN_URL` documented.
- Task 4: `changelog.d/301.md`; the temporary-variable check (`CODEO_ZZ_TEMP_UNDOCUMENTED` appended to `scripts/usage.sh`) made `tests/env-docs.test.sh` fail naming it, and passed again once reverted.
- After the final review: the allowlist reasons for `CODEO_NO_MAN_PAGE` and `CODEO_ASSUME_YES` now say a user's environment can also set them (`7226fff`).

**Documentation pages changed.** `docs/setting-up.md` (the serve-variables paragraph, now "Four environment variables", and the paragraph after the `codeo-init.sh` command), `.devcontainer/README.md` (the section *Starting an issue's container from the home container*), the man page and `codeo serve --help` (through the templates).

**Build result.** `true` (the `shell` suite's build command): exit 0. The suites themselves are `/codeo:qc`'s; the plan's own checks all passed: `env-docs`, `manpage`, `codeo-help`, `man-embed`, `template-manifest`, `containers`, `links`, `readme`, `skills-doc`, `changelog` and `pipefail-safe`, plus `scripts/containers.sh --check` and `tools/man-embed.sh --check`.

**Deviations from the plan.** None in what was built. The `tests/env-allow.tsv` rows are in `LC_ALL=C` order, which differs from the order of the plan's table in two places (`CODEO_PLUGINS_FILE` before `CODEO_PLUGIN_BASE`, `CODEO_SSHD_KEY` before `CODEO_SSH_DIR`); names and reasons are as the plan has them, apart from the two reasons changed above.

**Parked, non-blocking (for `/codeo:qc` and `/codeo:triage`).** The scan reads only `$CODEO_X` and `${CODEO_X…}`, so a read through `[[ -v CODEO_X ]]`, `${#CODEO_X}` or `${!name}` indirection would not be seen (no such real read is missed today); a `$CODEO_X` inside a comment counts as a read; no assertion that the real tree yields at least one read; the scratch case does not prove `tests/` is excluded; two small tidy-ups in the new man-page case; one README sentence could say the directory is the volume's mount point.

### Round 2

2026-12-07
(after plan.md round 2)

Answers `qc.md` round 1 through `plan.md` round 2: F1 (blocking) and the non-blocking F2, F3 and F5; F4 and F6 left, as `plan.md` records.

**Built, in two commits.**

- Task 1 (`978ecc7`): the `CODEO_PLUGIN_URL` sentence in `docs/setting-up.md` now says the variable is the git URL the newest release tag is looked up in and cloned from, for a mirror that serves the same repository's tags; that a fork sets `CODEO_PLUGIN_REPO` to `<owner>/<name>`, the repository written as `plugin.repo`; and that `/codeo:setup` and `/codeo:doctor` look the plugin pin up at the same URL. Checked against `scripts/codeo-init.sh:28,219,225`, `scripts/setup.sh:67,76`, `scripts/doctor.sh:118` and `lib/codename.sh`.
- Task 2 (`01f838e`): `tests/env-docs.test.sh` gains the header comment naming the read forms the scan does not see and `case_the_scan_sees_the_real_tree` (fails when `reads "$repo"` is empty; with the scan list pointed at nonexistent directories it failed with `FAIL case_the_scan_sees_the_real_tree: reads found no CODEO_* name…`, then the list was restored); `tests/env-allow.tsv` reasons for `CODEO_CONTAINERENV`, `CODEO_DOCKERENV` and `CODEO_EXTENSION_POINTS` name every reader, and the `CODEO_ASSUME_YES` reason says a user's environment can also set it.

**Documentation pages changed.** `docs/setting-up.md`, one sentence. No help text, man page, template or stamp.

**Build result.** `true` (suite `shell`): exit 0. The plan's own proofs: `env-docs`, `links`, `readme` and `pipefail-safe` end `all cases passed`; `shellcheck -x -P tests tests/env-docs.test.sh` exits 0. The suites are `/codeo:qc`'s; `tests/init.test.sh` still fails on this host for the stale-image reason in `## Notes`.

**Deviations from the plan.** None. The two task reviews were clean; the round-wide review was folded into `/codeo:qc`.

**Parked, non-blocking.** The new sentence's last clause ("at the same URL") is exact for `setup` and `doctor` only when `CODEO_PLUGIN_URL` is set; otherwise they use the config's `plugin.repo` first. The header comment's `((n > CODEO_X))` example could be set off in backticks, and arithmetic `$((CODEO_X))` is not named among the unseen forms.

## Log

- 2026-12-07 — implemented: 4 tasks, build `true` exit 0 · cost: codeo 1.1.0 · 15m · sonnet-5-5 377k in + 9.1M cached / 54k out
- 2026-12-07 — implemented round 2: 2 tasks, build `true` exit 0 · cost: codeo 1.1.0 · 3m · sonnet-5-5 193k in + 7.1M cached / 24k out
