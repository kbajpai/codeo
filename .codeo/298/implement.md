# Issue #298 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/298 |
| Branch | `docs/298-correct-stale-doc-statements-left` |
| Updated | 2026-12-07 |

## Where this stands

All seven tasks of `docs/plans/2026-12-07-correct-stale-doc-statements-298.md` are committed. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- Not done here, left as released or reported already correct, per the plan: the #199 `CODEO_OWNER` wording (`CHANGELOG.md:18`), the README's own macOS/WSL2 sentences, `CHANGELOG.md:68` "six files".
- Overlap with #301 (Q1, Q5): man page, `codeo` template, manifest, `docs/setting-up.md`, `.devcontainer/README.md` and `tests/manpage.test.sh`. Whichever pull request merges second rebases, then runs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`.

## Outcome

**Built.** Seven commits, `e4e8f67..224721d`:

| Task | Commit | Change |
|---|---|---|
| 1 | `0324dbc` | Cleanup overlay and its seed stop naming `CODEO_OWNER`; `tests/close-removal.test.sh` pins it (seen failing first) |
| 2 | `93a36a6` | `docs/troubleshooting.md`: entry for the four sandbox name-check refusals; claim-refusal Fix line |
| 3 | `8bd983d` | `docs/container-templates.md`: serve and pool in the two placeholder rows; `docs/installing.md`: completions |
| 4 | `3012972` | `.devcontainer/README.md` sample shows `codeo-dev:codeo-me-home` |
| 5 | `51a92c4` | `docs/setting-up.md` step 3 lists everything `codeo serve check` prints |
| 6 | `aca5097` | `docs/setting-up.md`, `docs/quickstart.md`: "tested with stubs only; `tests/serve-live.sh` has run on a Linux host alone" |
| 7 | `224721d` | man page, README ownership gate and quick start list `list`, `rm`, `shell`, `home`, `issue`, `serve`; new `case_cannot_tell_list_matches_the_code` in `tests/manpage.test.sh` (seen failing first); `codeo` and `codeo.1` re-stamped (43, 19) and re-rendered; `changelog.d/298.md` |

**Documentation pages changed.** `docs/troubleshooting.md`, `docs/container-templates.md`, `docs/installing.md`, `docs/setting-up.md`, `docs/quickstart.md`, `.devcontainer/README.md`, the man page.

**Build.** The `shell` suite's `build` is `true`: exit 0. `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0. `bash tests/run.sh` fails only `init.test.sh` (ruleset reads for `acme-co/shop` and the image's Dockerfile hash), which fails the same way on the base commit `e4e8f67`; every other file passes. `/codeo:qc` grades the suites.

**Deviations.** (1) Task 2's claim Fix line says to run `/codeo:init #<N>` as the claimant (the issue's assignee), which resumes by dossier from any checkout, not "in the claimant's own checkout": `skills/init/SKILL.md` has no per-checkout refusal, only the assignee check. (2) Task reviews were folded into one whole-branch review (sonnet, read-only): no Critical or Important findings, 4 Minor, none acted on: the new test checks substrings and not `serve add`/`serve remove`; `serve hosts`, `authorize`, `deauthorize`, `holds` and `--sandbox` forms of `rm`/`shell`/`issue` do not ask `gh` though the list names the commands whole; `home` and `issue` print the message with a `codeo-container:` prefix the troubleshooting page does not list (as before). (3) The plan's Task 4 grep still prints `.devcontainer/README.md:365`, which names the legacy image `codeo-dev:codeo-home` as a fact and is not sample output; the "real machines" grep still hits `docs/plans/*`.

## Log

- 2026-12-07 — implemented: 7 tasks, e4e8f67..224721d, build ok · cost: codeo 1.1.0 · 49m · sonnet-5-5 375k in + 9.2M cached / 51k out
