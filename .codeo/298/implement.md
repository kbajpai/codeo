# Issue #298 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/298 |
| Branch | `docs/298-correct-stale-doc-statements-left` |
| Updated | 2026-12-07 |

## Where this stands

Round 3 done: QC round 2's findings F2, F3, F5, F6 and F7 are fixed (`88175b9..2e1be01`). Nothing is open; the next step is `/codeo:qc`.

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

### Round 2

2026-12-07
(send-back from qc.md round 1)

**Answers.** qc round 1 stopped at step 2: #301 merged to `main` (`3299d5a`) and the merge conflicted in `templates/containers.manifest` and `tests/manpage.test.sh`. F1 holds: `sync-main.sh` reproduced both conflicts. No code in this branch changed.

**Resolved** (merge commit `8f6b59f`):
- `tests/manpage.test.sh`: both branches added a case to the same place; both are kept, `case_cannot_tell_list_matches_the_code` and #301's `case_serve_variables_are_in_help_and_page`, in that order in `cases=( … )`.
- `templates/containers.manifest`: main's lines taken, then re-derived: `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` (`codeo` 44, `codeo.1` 20), `bash scripts/containers.sh --force`. `scripts/containers.sh --check` and `tools/man-embed.sh --check` exit 0.
- Merged without conflict and re-checked: `docs/setting-up.md` (step 3 and the "tested with stubs only" sentence), `.devcontainer/README.md` (the `codeo-me-home` sample and the ownership-gate list), `docs/quickstart.md`, the man page's `CODEO_OWNER` entry (our list, #301's neighbouring text).

**Also changed on `origin/main`:** `.devcontainer/README.md`, `.devcontainer/codeo`, `.devcontainer/codeo.1`, `docs/setting-up.md`, `tests/codeo-help.test.sh`, `tests/env-allow.tsv`, `tests/env-docs.test.sh`, `changelog.d/301.md`, and #301's two plans and archived dossier; none overlaps a sentence this branch changed.

**Build.** The `shell` suite's `build` is `true`: exit 0. `bash tests/run.sh` fails only `init.test.sh` (environment: ruleset reads for `acme-co/shop`, image Dockerfile hash), as on the base commit; `manpage` and `man-embed` pass. `/codeo:qc` grades the suites.

### Round 3

2026-12-07
(send-back from qc.md round 2)

**Answers.** F2, F3, F5, F6 and F7 held against the code (each checked by running the script with a stubbed `gh` that exits 1, or by reading `claim.sh` and `skills/init/SKILL.md`); none was declined. F4 (`init.test.sh`) is the engineer's host and pre-existing, not touched.

**Built.** Four commits, `88175b9..2e1be01`:
- `e204710` (F2, F7): the `cannot tell who you are` list is `list`, `home`, `open`, `rm`, `shell`, `issue`, `serve install`, `serve check`, `serve uninstall`, `serve add` and `serve remove`, with the note that `open`, `rm`, `shell` and `issue` ask for no login under `--sandbox` (the `open` clause as the man page words it). Changed in the man page template (re-embedded, stamps 45 and 21, re-rendered), `.devcontainer/README.md`, `docs/quickstart.md`, `changelog.d/298.md`, and the "cannot tell who you are" entry of `docs/troubleshooting.md` (the same wrong list; not named by the finding). `case_cannot_tell_list_matches_the_code` now matches whole `\fBname\fR` tokens on the raw roff, requires `open` and each serve verb and forbids `pool`; `tests/close-removal.test.sh` looks for `CODEO_OWNER` in the whole fallback line.
- `9c3ff46` (F3): the claim-refusal entry splits its Fix by line: after a race the claimant re-runs `/codeo:init #<N>` and it resumes by dossier; for `is claimed by … on <branch>` and the unreadable claim no branch carries `.codeo/<N>/`, so the Fix is to delete the named branch (if it is on origin) and `codeo-claim/<N>`, then run `/codeo:init #<N>` again, or restore the dossier on that branch. The Symptom lists the unreadable-claim line of `claim.sh --claimed`, which exits 1.
- `891838b` (F6): the sandbox lock message is quoted with `<sbx>`, named as `sbx`, `sbx.exe` or what `CODEO_SBX` names.
- `2e1be01` (F5): the `docs/container-templates.md` `@REPO_SLUG@` and `@CODENAME@` rows say what `codeo-serve.sh` and `codeo-pool.sh` build from each.

**Documentation pages changed.** `docs/troubleshooting.md`, `docs/container-templates.md`, `docs/quickstart.md`, `.devcontainer/README.md`, the man page.

**Build.** The `shell` suite's `build` is `true`: exit 0. `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0. `bash tests/run.sh` fails only `init.test.sh` (image Dockerfile hash, the engineer's host; the same on the base commit); every other file passes. `overlap.sh 298`: nothing. `/codeo:qc` grades the suites.

**Deviations.** Task 2's Fix wording from round 1 is replaced by the F3 split (the plan's "claimant's own checkout" wording was not true of the init skill either).

### Round 4 — 2026-12-07

(send-back from qc.md round 3)

Sync: `sync-main.sh` reported the branch already contains `origin/main`; no overlap lines.

Findings checked against the code (`need_login` at `.devcontainer/codeo:1556/1602/1810`) and all three hold:
- F8 (blocking): the "do not ask for a sandbox" parenthetical was untrue. Reworded in the man page (`templates/containers/.devcontainer/codeo.1`), `docs/quickstart.md` and the README ownership gate: `rm` and `shell` skip the login only with `--sandbox`; `open` asks only when neither `--sandbox` nor `--container` is given; `issue` skips it with `--sandbox` or when `codeo default sandbox` saved the sandbox default (added to the README). `changelog.d/298.md` and `docs/troubleshooting.md` did not repeat the parenthetical, so they are unchanged.
- F9: `docs/troubleshooting.md` claim-refusal Fix now names the branch only where the line names one (the unreadable claim names none).
- F10: `docs/setting-up.md` step 3 says `home container: not found` does not fail `codeo serve check`.

Re-rendered with `tools/man-embed.sh`, `containers.sh --stamp` (`codeo` 46, `codeo.1` 22) and `--force`.

Build: `true`, exit 0. `containers.sh --check` and `man-embed.sh --check` exit 0; `tests/run.sh manpage` and `close-removal` pass. The full suite is left to `/codeo:qc`; `init.test.sh` is the known host-image failure (F4).

### Round 5 — 2026-12-07

(send-back from qc.md round 4)

Sync: `sync-main.sh` reported the branch already contains `origin/main`; no overlap lines.

Findings checked against the code, F11 and F12 hold:
- F11 (blocking): `cmd_uninstall` (`.devcontainer/codeo-serve.sh:672-679`) removes the `authorized_keys` line, `serve.conf` and `docker-config/config.json` before `init_names` asks `gh`. `.devcontainer/README.md` (ownership gate) and `docs/troubleshooting.md` (the "cannot tell who you are" Symptom) now say the refusal touches nothing except that `serve uninstall` has already removed those three and leaves only the volume.
- F12: `cmd_list` asks `gh` only when `docker` is installed and `docker ps` answers (`.devcontainer/codeo:1596-1603`). The man page, README, quickstart and troubleshooting now say `list` (when `docker` is installed and answers). Re-embedded and re-rendered; stamps `codeo` 47, `codeo.1` 23.
- F13 (non-blocking, the `pool:` prefix also comes from `rm <N>` and `shell <N>` through `pool_holder`): not changed. The sentence predates this change, and `pool_holder` swallows a holder failure in several branches (`.devcontainer/codeo:1243-1250`), so the claim needs a verified rewrite of its own; left for a later issue.

Build: `true`, exit 0. `containers.sh --check` and `man-embed.sh --check` exit 0; `tests/run.sh manpage` and `close-removal` pass. The full suite is left to `/codeo:qc`; `init.test.sh` is the known host-image failure (F4).

### Round 6 — 2026-12-07

(send-back from qc.md round 5)

Sync: `sync-main.sh` reported the branch already contains `origin/main`; no overlap lines.

Findings checked against `skills/init/SKILL.md` (step 6, `:233-238`, `:257-259`) and `scripts/claim.sh:438`:
- F14 (blocking) holds: after a race the winner's workflow is live, and a second `/codeo:init #<N>` finds no stash and is read as a lost-checkout resume. `docs/troubleshooting.md` now says the work goes on in the checkout or container that holds the named branch, that `/codeo:init` again is for a lost checkout only, and that the losing checkout's draft `.codeo/<N>/` is the engineer's to delete. The start-over half is unchanged.
- F15 holds: `docs/quickstart.md` now carries the `serve uninstall` exception.
- F16 (with F13) and F17 not changed: both are non-blocking and the message prefixes depend on each script's `die` and on `pool_holder`'s swallowed failures, so a correct rewrite needs its own verification; F16's sentence predates this change. Left for a later issue, with the out-of-scope `tests/serve-live.sh` header.

No man-page or template change, so no re-embed or re-stamp. Build: `true`, exit 0. `containers.sh --check` exits 0; `tests/run.sh quickstart` and `manpage` pass. The full suite is left to `/codeo:qc`; `init.test.sh` is the known host-image failure (F4).

## Log

- 2026-12-07 — implemented: 7 tasks, e4e8f67..224721d, build ok · cost: codeo 1.1.0 · 49m · sonnet-5-5 375k in + 9.2M cached / 51k out
- 2026-12-07 — round 2: merged origin/main (#301), resolved manifest and manpage test conflicts, re-stamped, build ok · cost: codeo 1.1.0 · 7m · sonnet-5-5 241k in + 1.8M cached / 5k out
- 2026-12-07 — round 3: fixed QC round 2 findings F2, F3, F5, F6, F7, build ok · cost: codeo 1.1.0 · 15m · sonnet-5-5 120k in + 4.6M cached / 24k out
- 2026-12-07 — round 4: fixed QC round 3 findings F8, F9, F10, build ok · cost: codeo 1.1.0 · 2m · sonnet-5-5 86k in + 539k cached / 3k out
- 2026-12-07 — round 5: fixed QC round 4 findings F11, F12, build ok · cost: codeo 1.1.0 · 0m · sonnet-5-5 14k in + 658k cached / 3k out
- 2026-12-07 — round 6: fixed QC round 5 findings F14, F15, build ok · cost: codeo 1.1.0 · 0m · sonnet-5-5 16k in + 920k cached / 2k out
